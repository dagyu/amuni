# shellcheck shell=bash
# Helpers shared by every part of amuni.

CHANGES=0  # things this run changed
FAILURES=0 # steps that failed without stopping the run
NOTES=""   # things left for the user to do, printed at the end
BACKUP_DIR="$HOME/.local/state/amuni/backups/$(date +%Y%m%d-%H%M%S)-$$"

step() { printf '==> %s\n' "$*"; }
already() { printf '  = %s\n' "$*"; } # nothing to do
changed() {
  CHANGES=$((CHANGES + 1))
  printf '  + %s\n' "$*"
}
failed() {
  FAILURES=$((FAILURES + 1))
  printf '  ! %s\n' "$*" >&2
}
note() { NOTES="$NOTES  - $*"$'\n'; }
die() {
  printf 'amuni: %s\n' "$*" >&2
  exit 1
}
has() { command -v "$1" >/dev/null 2>&1; }

# Fast-forward the checkout, never touching local work.
sync_repo() {
  step "Getting the latest amuni"
  if [ -n "$(git -C "$ROOT" status --porcelain --untracked-files=no)" ]; then
    git -C "$ROOT" status --short --untracked-files=no >&2
    die "$ROOT has uncommitted changes: commit or discard them, then retry"
  fi
  git -C "$ROOT" pull --ff-only ||
    die "could not update $ROOT (no network, or local commits that diverged)"
}

# Where the backup of a file under $HOME goes.
backup_path() { printf '%s/%s' "$BACKUP_DIR" "${1#"$HOME"/}"; }

# link SOURCE TARGET: make TARGET a symlink to SOURCE, backing up what is there.
link() {
  local source="$1" target="$2" backup
  if [ -L "$target" ] && [ "$(readlink "$target")" = "$source" ]; then
    already "$target"
    return
  fi

  if [ -e "$target" ] || [ -L "$target" ]; then
    backup="$(backup_path "$target")"
    mkdir -p "$(dirname "$backup")"
    mv "$target" "$backup"
    changed "backed up $target to $backup"
  fi
  mkdir -p "$(dirname "$target")"
  ln -s "$source" "$target"
  changed "linked $target"
}

# link_tree SOURCE_DIR TARGET_DIR: link each file, leaving other files in
# TARGET_DIR alone, and remove links to files that have left the repo.
link_tree() {
  local source="$1" target="$2" file
  while IFS= read -r file; do
    link "$file" "$target/${file#"$source"/}"
  done < <(find "$source" -type f ! -name .DS_Store | sort)

  [ -d "$target" ] || return 0
  while IFS= read -r file; do
    case "$(readlink "$file")" in
      "$source"/*)
        if [ ! -e "$file" ]; then
          rm "$file"
          changed "removed stale link $file"
        fi
        ;;
    esac
  done < <(find "$target" -type l)
}

# managed_block FILE TEXT: keep TEXT between markers at the top of FILE. The rest
# of FILE belongs to the user and, coming later, overrides the shared settings.
managed_block() {
  local file="$1" text="$2"
  local begin="# >>> amuni >>>" end="# <<< amuni <<<"
  local rest="" wanted current="" backup

  if [ -e "$file" ]; then
    current="$(cat "$file")"
    if [ "$(grep -cxF "$begin" "$file")" != "$(grep -cxF "$end" "$file")" ]; then
      failed "$file has a broken amuni block: delete its marker lines, then retry"
      return
    fi
    rest="$(awk -v b="$begin" -v e="$end" '
      $0 == b { skip = 1; next }
      $0 == e { skip = 0; next }
      !skip' "$file")"
  fi

  wanted="$begin"$'\n'"$text"$'\n'"$end"
  if [ -n "$rest" ]; then wanted="$wanted"$'\n'"$rest"; fi
  if [ "$wanted" = "$current" ]; then
    already "$file"
    return
  fi

  if [ -e "$file" ]; then
    backup="$(backup_path "$file")"
    mkdir -p "$(dirname "$backup")"
    cp -p "$file" "$backup"
    changed "backed up $file to $backup"
  fi
  # Written in place, which keeps the permissions and any symlink.
  printf '%s\n' "$wanted" >"$file"
  changed "updated the amuni block in $file"
}

# version_at_least HAVE WANT
version_at_least() {
  [ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n 1)" = "$2" ]
}
