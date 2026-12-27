# Startup file for terminals that session-restore.py reopens: a normal shell
# that first runs what was open in it, such as `claude --resume <id>`.
[ -r ~/.bashrc ] && . ~/.bashrc

# Ghostty only adds its shell integration to shells it starts by itself.
if [ -n "${GHOSTTY_RESOURCES_DIR:-}" ] && [ -r "$GHOSTTY_RESOURCES_DIR/shell-integration/bash/ghostty.bash" ]; then
  . "$GHOSTTY_RESOURCES_DIR/shell-integration/bash/ghostty.bash"
fi

# Run at the first prompt rather than here, so that Ctrl+C and Ctrl+Z work as usual.
__session_restore() {
  [ -n "${SESSION_RESTORE_COMMAND:-}" ] || return 0
  local command=$SESSION_RESTORE_COMMAND leave=${SESSION_RESTORE_EXIT:-}
  unset SESSION_RESTORE_COMMAND SESSION_RESTORE_EXIT
  history -s -- "$command"
  eval "$command"
  [ -z "$leave" ] || exit
}
PROMPT_COMMAND+=(__session_restore)
