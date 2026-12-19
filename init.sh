#!/usr/bin/env bash
# amuni bootstrap: curl -fsSL https://raw.githubusercontent.com/dagyu/amuni/main/init.sh | bash
#
# Gets the repo onto this machine and hands over to `amuni init`.
# Must run on the Bash 3.2 that macOS ships.
set -euo pipefail

# Everything is inside main, called on the last line, so that a download cut
# short runs nothing.
main() {
  local repo="${AMUNI_REPO:-https://github.com/dagyu/amuni.git}"
  local dir="${AMUNI_DIR:-$HOME/.local/share/amuni}"

  # Under `curl | bash` stdin is this script, so read answers from the terminal.
  local input=/dev/null
  if { : </dev/tty; } 2>/dev/null; then input=/dev/tty; fi

  case "$(uname -s)" in
    Darwin) install_homebrew "$input" ;;
    *)
      echo "amuni: only macOS is supported for now" >&2
      exit 1
      ;;
  esac

  if [ ! -e "$dir" ]; then
    echo "==> Cloning amuni into $dir"
    mkdir -p "$(dirname "$dir")"
    git clone --quiet --branch main "$repo" "$dir"
  elif [ ! -x "$dir/bin/amuni" ]; then
    echo "amuni: $dir exists but is not an amuni checkout; move it away and retry" >&2
    exit 1
  fi

  exec "$dir/bin/amuni" init "$@" <"$input"
}

# Homebrew's installer also installs Apple's command line tools, and so git.
install_homebrew() {
  local brew
  for brew in "$(command -v brew || true)" /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -n "$brew" ] && [ -x "$brew" ]; then return; fi
  done

  echo "==> Installing Homebrew (it may ask for your Mac password)"
  local installer
  installer="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  /bin/bash -c "$installer" <"$1"
}

main "$@"
