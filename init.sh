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
    git clone --branch main "$repo" "$dir"
  elif [ ! -x "$dir/bin/amuni" ]; then
    echo "amuni: $dir exists but is not an amuni checkout; move it away and retry" >&2
    exit 1
  fi

  exec "$dir/bin/amuni" init "$@" <"$input"
}

install_homebrew() {
  local brew
  for brew in "$(command -v brew || true)" /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -n "$brew" ] && [ -x "$brew" ]; then return; fi
  done

  install_command_line_tools ||
    echo "  ! That did not work: Homebrew will now try its own way" >&2

  echo "==> Installing Homebrew (it may ask for your Mac password)"
  local installer
  installer="$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  /bin/bash -c "$installer" <"$1"
}

# Apple's command line tools provide git. Homebrew's installer would get them
# too, but without showing any progress, and they are a big download.
install_command_line_tools() {
  local tools=/Library/Developer/CommandLineTools label
  # Makes softwareupdate list the tools
  local placeholder=/tmp/.com.apple.dt.CommandLineTools.installondemand.in-progress
  if [ -e "$tools/usr/bin/git" ]; then return; fi

  echo "==> Installing Apple's command line tools (it may ask for your Mac password)"
  sudo -v || return 1

  echo "  Looking for the latest version"
  touch "$placeholder"
  label="$(with_heartbeat softwareupdate --list |
    sed -n 's/^ *\* *Label: *\(Command Line Tools[^0-9]*\([0-9.]*\).*\)$/\2|\1/p' |
    sort -V | tail -n 1 | cut -d '|' -f 2-)"
  if [ -z "$label" ]; then
    rm -f "$placeholder"
    return 1
  fi

  echo "  Downloading and installing $label: this can take a while"
  echo "  For Apple's own log, run in another terminal: tail -f /var/log/install.log"
  with_heartbeat sudo softwareupdate --install --verbose "$label" || true
  rm -f "$placeholder"
  [ -e "$tools/usr/bin/git" ] && sudo xcode-select --switch "$tools"
}

# with_heartbeat COMMAND...: run COMMAND, printing the elapsed time every 15
# seconds so that a slow step does not look stuck.
with_heartbeat() {
  local beat status=0
  (
    start=$SECONDS
    # Stops by itself if the script is interrupted
    while sleep 15 && kill -0 $$ 2>/dev/null; do
      elapsed=$((SECONDS - start))
      printf '  ... still working (%dm %02ds)\n' $((elapsed / 60)) $((elapsed % 60)) >&2
    done
  ) >/dev/null &
  beat=$!
  "$@" || status=$?
  kill "$beat" 2>/dev/null || true
  wait "$beat" 2>/dev/null || true
  return "$status"
}

main "$@"
