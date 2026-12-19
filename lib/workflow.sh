# shellcheck shell=bash
# The workflow CLI and its Claude Code skills, for machines with Claude Code.
# Both come from one checkout, so they always match.

WORKFLOW_REPO="${AMUNI_WORKFLOW_REPO:-https://github.com/dagyu/skills-marketplace.git}"
WORKFLOW_DIR="$HOME/.local/share/workflow"
WORKFLOW_LINK="$HOME/.local/bin/workflow"
WORKFLOW_INSTALLED="$HOME/.local/state/amuni/workflow-commit" # the skills' commit

install_workflow() {
  local cli="$WORKFLOW_DIR/src/index.ts" commit

  step "Checking workflow"
  if ! find_claude; then
    already "workflow: not needed without Claude Code"
    return
  fi
  if [ -e "$WORKFLOW_LINK" ] && [ "$(readlink "$WORKFLOW_LINK")" != "$cli" ]; then
    already "workflow: using your own copy"
    return
  fi

  if [ ! -d "$WORKFLOW_DIR" ]; then
    git clone "$WORKFLOW_REPO" "$WORKFLOW_DIR" || {
      failed "workflow could not be downloaded"
      return
    }
  else
    git -C "$WORKFLOW_DIR" pull --ff-only ||
      failed "workflow could not be updated: check $WORKFLOW_DIR"
  fi
  link "$cli" "$WORKFLOW_LINK" # bun runs it from source

  commit="$(git -C "$WORKFLOW_DIR" rev-parse HEAD)"
  if [ "$(cat "$WORKFLOW_INSTALLED" 2>/dev/null)" = "$commit" ]; then
    already "workflow skills"
  elif install_workflow_skills; then
    mkdir -p "$(dirname "$WORKFLOW_INSTALLED")"
    echo "$commit" >"$WORKFLOW_INSTALLED"
    changed "installed the workflow skills (restart Claude Code to use them)"
  else
    failed "the workflow skills could not be installed"
  fi
}

# `claude plugin update` does nothing unless the plugin's version number changes,
# so reinstall it instead.
install_workflow_skills() {
  local claude
  claude="$(command -v claude || echo "$HOME/.local/bin/claude")"
  if [ -e "$WORKFLOW_INSTALLED" ]; then
    "$claude" plugin uninstall workflow@workflow --scope user --keep-data </dev/null || true
  fi
  "$claude" plugin install workflow --marketplace "$WORKFLOW_DIR" --scope user </dev/null
}
