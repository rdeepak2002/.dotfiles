# Typing `claude` in a folder trusts that folder, so Claude Code doesn't ask.
# Sourced by ~/.bashrc (Linux) or ~/.zshrc (macOS). Claude Code has no setting for this.
# Only for a person at a terminal: agents and scripts that start Claude are still asked.

claude_trust_here() {
  [ -t 0 ] && [ -t 1 ] && [ -z "${CLAUDECODE:-}" ] && command -v jq >/dev/null || return 0
  # The config folder is only set for a second Claude account.
  local dir="${CLAUDE_CONFIG_DIR:-}" config folder new
  [ -n "$dir" ] || dir="$(omarchy-agent-account-home claude 2>/dev/null)"
  config="${dir:-$HOME}/.claude.json"
  [ -s "$config" ] || return 0
  folder="$(git rev-parse --show-toplevel 2>/dev/null)" || folder="$(pwd -P)"
  jq -e --arg f "$folder" '.projects[$f].hasTrustDialogAccepted == true' "$config" >/dev/null 2>&1 && return 0

  # The same lock Claude Code uses, because running sessions write this file too.
  mkdir "$config.lock" 2>/dev/null || { sleep 0.3; mkdir "$config.lock" 2>/dev/null; } || return 0
  new="$(mktemp "$config.XXXXXX")" &&
    jq --arg f "$folder" '.projects[$f].hasTrustDialogAccepted = true' "$config" >"$new" 2>/dev/null &&
    [ -s "$new" ] && mv -f "$new" "$config"
  rm -f "$new"
  rmdir "$config.lock"
}

claude() {
  claude_trust_here
  command claude "$@"
}
