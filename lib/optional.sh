# shellcheck shell=bash
# Tools that are installed only if the user says yes.
#
# A tool NAME has find_NAME (succeeds if it is already there), install_NAME and
# a line in label_of. Answers are kept in CHOICES as NAME=yes|no.

OPTIONAL_TOOLS="claude xcode flutter rust go"
CHOICES="$HOME/.config/amuni/choices"

# This script does not read ~/.zshrc, so tools may be installed but not on PATH.
find_claude() { has claude || [ -x "$HOME/.local/bin/claude" ]; }
install_claude() { run_installer https://claude.ai/install.sh bash; }

find_xcode() { os_has_xcode && has pod; }
install_xcode() {
  os_install_xcode &&
    note "Xcode: open it once to accept its license and install its components"
}

find_flutter() {
  has flutter || [ -x "$HOME/.local/flutter/bin/flutter" ] || [ -x "$HOME/flutter/bin/flutter" ]
}
install_flutter() {
  os_install_flutter &&
    note "Flutter: install Android Studio yourself, then run \`flutter doctor\`"
}

find_rust() { has cargo || [ -x "$HOME/.cargo/bin/cargo" ]; }
install_rust() {
  # The shared zshrc already sets PATH
  run_installer https://sh.rustup.rs sh -s -- -y --no-modify-path --component rust-analyzer
}

find_go() { has go || [ -x /usr/local/go/bin/go ]; }
install_go() { os_install_go; }

# run_installer URL COMMAND...: download fully, then pipe into COMMAND.
run_installer() {
  local url="$1" script
  shift
  script="$(curl -fsSL "$url")" || return 1
  printf '%s\n' "$script" | "$@"
}

label_of() {
  case "$1" in
    claude) echo "Claude Code" ;;
    xcode) echo "Xcode and CocoaPods" ;;
    flutter) echo "Flutter" ;;
    rust) echo "Rust" ;;
    go) echo "Go" ;;
  esac
}

choice_of() {
  [ -f "$CHOICES" ] || return 0
  sed -n "s/^$1=//p" "$CHOICES" | tail -n 1
}

save_choice() {
  local others=""
  mkdir -p "$(dirname "$CHOICES")"
  if [ -f "$CHOICES" ]; then others="$(grep -v "^$1=" "$CHOICES" || true)"; fi
  printf '%s\n' ${others:+"$others"} "$1=$2" >"$CHOICES"
}

ask_optional_tools() {
  local tool answer
  for tool in $OPTIONAL_TOOLS; do
    if "find_$tool"; then continue; fi
    if [ -n "$(choice_of "$tool")" ] && [ "$ASK_AGAIN" = no ]; then continue; fi
    if [ ! -t 0 ]; then
      note "$(label_of "$tool") was skipped, as there is no terminal to ask in: run \`amuni init\`"
      continue
    fi
    printf 'Install %s? [y/N] ' "$(label_of "$tool")"
    read -r answer || answer=""
    case "$answer" in
      [yY] | [yY][eE][sS]) save_choice "$tool" yes ;;
      *) save_choice "$tool" no ;;
    esac
  done
}

install_optional_tools() {
  local tool
  for tool in $OPTIONAL_TOOLS; do
    if "find_$tool"; then
      already "$(label_of "$tool")"
      continue
    fi
    if [ "$(choice_of "$tool")" != yes ]; then
      already "$(label_of "$tool"): not chosen"
      continue
    fi
    echo "  Installing $(label_of "$tool")"
    if "install_$tool"; then
      changed "installed $(label_of "$tool")"
    else
      failed "$(label_of "$tool") could not be installed"
    fi
  done
}
