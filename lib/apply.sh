# shellcheck shell=bash
# Makes this machine match the checkout. Every step first looks at what is
# there, so running it again changes nothing.

OS="$(uname -s | tr '[:upper:]' '[:lower:]')"
[ -f "$ROOT/lib/$OS.sh" ] || die "$OS is not supported yet"
# shellcheck source=lib/darwin.sh
. "$ROOT/lib/$OS.sh"
# shellcheck source=lib/optional.sh
. "$ROOT/lib/optional.sh"
# shellcheck source=lib/workflow.sh
. "$ROOT/lib/workflow.sh"

apply() {
  os_setup
  ask_optional_tools

  step "Checking packages"
  os_install_packages
  install_oh_my_zsh
  step "Checking optional tools"
  install_optional_tools
  install_workflow

  step "Checking configs"
  apply_configs
  apply_zen
  check_setup

  finish
}

install_oh_my_zsh() {
  step "Checking oh-my-zsh"
  if [ -d "$HOME/.oh-my-zsh" ]; then
    already "oh-my-zsh"
    return
  fi
  if git clone --depth 1 https://github.com/ohmyzsh/ohmyzsh.git "$HOME/.oh-my-zsh"; then
    changed "installed oh-my-zsh"
  else
    failed "oh-my-zsh could not be installed"
  fi
}

apply_configs() {
  local app
  for app in helix zellij kitty; do
    link_tree "$ROOT/config/$app" "$HOME/.config/$app"
  done
  link "$ROOT/config/git/ignore" "$HOME/.config/git/ignore"
  link "$ROOT/bin/amuni" "$HOME/.local/bin/amuni"

  # Installers and secrets write to these two, so they stay local files.
  managed_block "$HOME/.zshrc" "source \"$ROOT/config/zsh/zshrc\""
  managed_block "$HOME/.gitconfig" "[include]
	path = \"$ROOT/config/git/gitconfig\""
}

# Zen picks a random name for its profile folder the first time it is opened.
apply_zen() {
  local profile=""
  if [ -f "$ZEN_ROOT/installs.ini" ]; then
    profile="$(sed -n 's/^Default=//p' "$ZEN_ROOT/installs.ini" | head -n 1)"
  fi
  case "$profile" in
    "") ;;
    /*) ;;
    *) profile="$ZEN_ROOT/$profile" ;;
  esac
  if [ -n "$profile" ] && [ -d "$profile" ]; then
    link "$ROOT/config/zen/user.js" "$profile/user.js"
  else
    note "Zen: open it once, then run \`amuni update\` to apply its preferences"
  fi
}

check_setup() {
  local version
  if [ -z "$(git config --global --includes user.email || true)" ]; then
    note "git: set your identity with \`git config --global user.name\` and \`user.email\`"
  fi
  if has zellij; then
    version="$(zellij --version | awk '{ print $2 }')"
    version_at_least "$version" 0.44.2 ||
      note "zellij $version cannot follow light/dark mode: run \`brew upgrade zellij\`"
  fi
}

finish() {
  echo
  if [ -n "$NOTES" ]; then printf 'Left for you:\n%s\n' "$NOTES"; fi
  if [ "$FAILURES" -gt 0 ]; then
    die "finished with $FAILURES problem(s): fix them, then run \`amuni update\`"
  fi
  if [ "$CHANGES" -eq 0 ]; then
    echo "Nothing to change. Amunì!"
  else
    echo "Done, $CHANGES change(s). Open a new terminal to use them. Amunì!"
  fi
}
