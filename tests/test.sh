#!/usr/bin/env bash
# Runs amuni in a throwaway home folder, with fake `brew` and `curl` commands,
# so it installs nothing and does not touch your setup. Needs macOS.
set -euo pipefail

SOURCE="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(cd -P "$(mktemp -d)" && pwd)"
trap 'rm -rf "$TMP"' EXIT

export HOME="$TMP/home dir" # the space is on purpose
export AMUNI_REPO="$TMP/origin" AMUNI_WORKFLOW_REPO="$TMP/workflow"
export AMUNI_APPLICATIONS="$TMP/Applications"
export PATH="$TMP/stubs:/usr/bin:/bin:/usr/sbin:/sbin"
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.invalid
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.invalid
unset XDG_CONFIG_HOME ZDOTDIR GIT_CONFIG_GLOBAL AMUNI_DIR
CHECKOUT="$HOME/.local/share/amuni"
OUT="$TMP/out"

ok() { printf 'ok   %s\n' "$1"; }
fail() {
  printf 'FAIL %s\n--- last output\n' "$1"
  cat "$OUT"
  exit 1
}
check() { # check NAME COMMAND...
  local name="$1"
  shift
  if "$@"; then ok "$name"; else fail "$name"; fi
}
check_not() {
  local name="$1"
  shift
  if "$@"; then fail "$name"; else ok "$name"; fi
}
said() { grep -qF -- "$1" "$OUT"; }
links_to() { [ "$(readlink "$1")" = "$2" ]; }
snapshot() { # every file, link and modification time, except git's own
  (cd "$HOME" && find . -path '*/.git' -prune -o -print0 | sort -z |
    xargs -0 stat -f '%N %Y %m %z')
}
amuni() { "$HOME/.local/bin/amuni" "$@" >"$OUT" 2>&1 </dev/null; }
# with_terminal ANSWER COMMAND: run in a real terminal. Claude Code gets ANSWER,
# every other question gets "n".
with_terminal() { expect "$TMP/terminal.exp" "$1" "$2" >"$OUT" 2>&1; }

# ---- fakes ------------------------------------------------------------------
mkdir -p "$HOME/.oh-my-zsh" "$AMUNI_APPLICATIONS/kitty.app" "$TMP/stubs"
cat >"$TMP/stubs/brew" <<STUB
#!/bin/bash
echo "\$* skip=\${HOMEBREW_BUNDLE_CASK_SKIP-}" >>"$TMP/brew.log"
case "\$1 \${2-}" in
  "bundle check") [ -e "$TMP/installed" ] ;;
  "bundle install") [ ! -e "$TMP/broken" ] && touch "$TMP/installed" ;;
esac
STUB
cat >"$TMP/stubs/curl" <<'STUB'
#!/bin/bash
cat <<'INSTALLER'
mkdir -p "$HOME/.local/bin"
printf '#!/bin/bash\necho "$*" >>"%s/claude.log"\n' "$(dirname "$HOME")" >"$HOME/.local/bin/claude"
chmod +x "$HOME/.local/bin/claude"
INSTALLER
STUB
chmod +x "$TMP/stubs/"*
cat >"$TMP/terminal.exp" <<'EXPECT'
set timeout 60
spawn -noecho bash -c [lindex $argv 1]
expect {
  -re {Install Claude Code\? \[y/N\] } { send "[lindex $argv 0]\r"; exp_continue }
  -re {Install [A-Za-z]+\? \[y/N\] } { send "n\r"; exp_continue }
  timeout { exit 99 }
  eof
}
exit [lindex [wait] 3]
EXPECT

mkdir "$AMUNI_REPO"
(cd "$SOURCE" && tar cf - --exclude .git .) | tar xf - -C "$AMUNI_REPO"
git -C "$AMUNI_REPO" init --quiet -b main
git -C "$AMUNI_REPO" add -A
git -C "$AMUNI_REPO" commit --quiet -m initial

mkdir -p "$AMUNI_WORKFLOW_REPO/src"
echo cli >"$AMUNI_WORKFLOW_REPO/src/index.ts"
git -C "$AMUNI_WORKFLOW_REPO" init --quiet -b main
git -C "$AMUNI_WORKFLOW_REPO" add -A
git -C "$AMUNI_WORKFLOW_REPO" commit --quiet -m initial

# ---- a machine that already has some setup ----------------------------------
mkdir -p "$HOME/.config/helix"
echo 'theme = "old"' >"$HOME/.config/helix/config.toml"
echo 'mine' >"$HOME/.config/helix/mine.toml"
printf 'export SECRET=keep-me\n' >"$HOME/.zshrc"
chmod 600 "$HOME/.zshrc"
printf '[init]\n\tdefaultBranch = local\n' >"$HOME/.gitconfig"

# ---- first run, piped as with curl, and without a terminal ------------------
if ! bash >"$OUT" 2>&1 <"$SOURCE/init.sh"; then fail "first init"; fi
ok "first init"
check "packages installed" grep -q '^bundle install' "$TMP/brew.log"
check "existing apps are skipped" grep -q '^bundle install.*skip=kitty$' "$TMP/brew.log"
check "helix linked" links_to "$HOME/.config/helix/config.toml" "$CHECKOUT/config/helix/config.toml"
check "nested theme linked" links_to "$HOME/.config/helix/themes/vague.toml" "$CHECKOUT/config/helix/themes/vague.toml"
check "old config backed up" grep -rqs 'theme = "old"' "$HOME/.local/state/amuni/backups"
check "unrelated file kept" grep -q mine "$HOME/.config/helix/mine.toml"
check "zshrc keeps local lines" grep -q '^export SECRET=keep-me$' "$HOME/.zshrc"
check "zshrc keeps its permissions" [ "$(stat -f %Lp "$HOME/.zshrc")" = 600 ]
check "zshrc loads the shared one" zsh -f -c 'source "$HOME/.zshrc" && [[ $EDITOR == hx && $SECRET == keep-me ]]'
check "git aliases available" git config --global --includes alias.template
check "local git settings win" [ "$(git config --global --includes init.defaultBranch)" = local ]
check "questions skipped without a terminal" said "Claude Code was skipped"
check "no choice recorded" [ ! -e "$HOME/.config/amuni/choices" ]
check "no workflow without Claude Code" [ ! -e "$HOME/.local/bin/workflow" ]
check "zen explained" said "Zen: open it once"

# ---- second run changes nothing ---------------------------------------------
before="$(snapshot)"
amuni init || fail "second init"
check "second init changes nothing" [ "$before" = "$(snapshot)" ]
check "and says so" said "Nothing to change"
check "and lists what it checked" said "= $HOME/.config/helix/config.toml"
amuni update || fail "update"
check "update changes nothing" [ "$before" = "$(snapshot)" ]

# ---- questions --------------------------------------------------------------
with_terminal n "bash < '$SOURCE/init.sh'" || fail "init in a terminal"
check "piped script can ask" said "Install Claude Code?"
check "no is remembered" grep -qx claude=no "$HOME/.config/amuni/choices"
with_terminal y "'$HOME/.local/bin/amuni' update" || fail "update in a terminal"
check_not "not asked twice" said "Install "
with_terminal y "'$HOME/.local/bin/amuni' init --ask" || fail "init --ask"
check "--ask asks again" said "Install Claude Code?"
check "yes installs" [ -x "$HOME/.local/bin/claude" ]
check "workflow command linked" links_to "$HOME/.local/bin/workflow" "$HOME/.local/share/workflow/src/index.ts"
check "workflow skills installed" grep -q '^plugin install workflow ' "$TMP/claude.log"
with_terminal y "'$HOME/.local/bin/amuni' init --ask" || fail "init --ask again"
check_not "installed tools are never asked" said "Install Claude Code?"

# ---- workflow ---------------------------------------------------------------
: >"$TMP/claude.log"
before="$(snapshot)"
amuni update || fail "update with workflow"
check "workflow left alone when current" [ "$before" = "$(snapshot)" ]
check_not "skills not reinstalled when current" [ -s "$TMP/claude.log" ]
echo new >"$AMUNI_WORKFLOW_REPO/src/index.ts"
git -C "$AMUNI_WORKFLOW_REPO" commit --quiet -am new
amuni update || fail "update with a new workflow"
check "new workflow command" grep -qx new "$HOME/.local/bin/workflow"
check "new workflow skills" grep -q '^plugin install workflow ' "$TMP/claude.log"
rm "$HOME/.local/bin/workflow"
ln -s "$AMUNI_WORKFLOW_REPO/src/index.ts" "$HOME/.local/bin/workflow"
amuni update || fail "update with another workflow"
check "another copy of workflow is kept" links_to "$HOME/.local/bin/workflow" "$AMUNI_WORKFLOW_REPO/src/index.ts"

# ---- zen, once it has a profile ---------------------------------------------
zen="$HOME/Library/Application Support/zen"
mkdir -p "$zen/Profiles/abc.Default (release)"
printf '[123]\nDefault=Profiles/abc.Default (release)\nLocked=1\n' >"$zen/installs.ini"
amuni update || fail "update with zen"
check "zen preferences linked" links_to "$zen/Profiles/abc.Default (release)/user.js" "$CHECKOUT/config/zen/user.js"

# ---- updates arrive ---------------------------------------------------------
git -C "$AMUNI_REPO" mv config/helix/themes/vague.toml config/helix/themes/new.toml
git -C "$AMUNI_REPO" commit --quiet -m rename
amuni update || fail "update with a new commit"
check "new file linked" [ -e "$HOME/.config/helix/themes/new.toml" ]
check "link to a deleted file removed" [ ! -L "$HOME/.config/helix/themes/vague.toml" ]

# ---- refusals ---------------------------------------------------------------
echo '# edit' >>"$HOME/.config/helix/config.toml"
check_not "stops on uncommitted edits" amuni update
check "and explains" said "uncommitted changes"
check "the edit survives" grep -q '^# edit$' "$CHECKOUT/config/helix/config.toml"
git -C "$CHECKOUT" checkout --quiet -- .

cp "$HOME/.zshrc" "$TMP/zshrc"
grep -v '^# <<< amuni <<<$' "$TMP/zshrc" >"$HOME/.zshrc"
check_not "reports a broken zshrc block" amuni update
check "and leaves the file alone" grep -q '^export SECRET=keep-me$' "$HOME/.zshrc"
cp "$TMP/zshrc" "$HOME/.zshrc"

rm "$TMP/installed" "$HOME/.config/kitty/kitty.conf"
touch "$TMP/broken"
check_not "reports failed packages" amuni update
check "but still applies configs" [ -L "$HOME/.config/kitty/kitty.conf" ]

echo "All tests passed."
