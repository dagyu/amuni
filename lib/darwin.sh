# shellcheck shell=bash
# macOS. A port to another system provides the same os_* functions and
# ZEN_ROOT in lib/<name>.sh, where <name> is `uname -s` in lower case.

# shellcheck disable=SC2034 # used by apply.sh
ZEN_ROOT="$HOME/Library/Application Support/zen"
APPLICATIONS="${AMUNI_APPLICATIONS:-/Applications}" # changed by the tests
export HOMEBREW_NO_ENV_HINTS=1

os_setup() {
  local brew
  for brew in "$(command -v brew || true)" /opt/homebrew/bin/brew /usr/local/bin/brew; do
    if [ -n "$brew" ] && [ -x "$brew" ]; then
      eval "$("$brew" shellenv bash)"
      return
    fi
  done
  die "Homebrew is missing: run init.sh, which installs it"
}

# Installs what is missing without upgrading the other packages in the Brewfile.
# Homebrew may still upgrade the dependencies of what it installs.
os_install_packages() {
  local brewfile="$ROOT/packages/Brewfile" pair skip="" report

  # Homebrew refuses to install over apps that were downloaded by hand.
  for pair in kitty:kitty zen:Zen docker-desktop:Docker; do
    if [ -d "$APPLICATIONS/${pair#*:}.app" ]; then
      skip="$skip ${pair%%:*}"
      already "${pair#*:}.app"
    fi
  done
  export HOMEBREW_BUNDLE_CASK_SKIP="${skip# }"

  if report="$(HOMEBREW_NO_AUTO_UPDATE=1 brew bundle check --verbose --no-upgrade --file="$brewfile" 2>&1)"; then
    already "everything in packages/Brewfile"
    return
  fi
  echo "  Missing:"
  printf '%s\n' "$report" | grep '^→' || printf '%s\n' "$report"
  if brew trust --help >/dev/null 2>&1; then # Homebrew 7 and later
    if ! { brew tap oven-sh/bun && brew trust --formula oven-sh/bun/bun; }; then
      failed "Homebrew could not trust the bun tap"
    fi
  fi
  if brew bundle install --verbose --no-upgrade --file="$brewfile"; then
    changed "installed the missing packages"
  else
    failed "some packages could not be installed (see above)"
  fi
}

os_install_go() { brew install go gopls; }
os_install_flutter() { brew install --cask flutter; }

# Xcode comes from the App Store, through `mas`, so you must be signed in to it.
XCODE_APP_STORE_ID=497799835
os_has_xcode() { [ -d "$APPLICATIONS/Xcode.app" ]; }
os_install_xcode() {
  if ! os_has_xcode; then
    has mas || brew install mas || return 1
    if ! mas install "$XCODE_APP_STORE_ID"; then
      note "Xcode: sign in to the App Store, then run \`amuni update\`"
      return 1
    fi
  fi
  has pod || brew install cocoapods
}
