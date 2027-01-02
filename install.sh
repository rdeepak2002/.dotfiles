#!/usr/bin/env bash
# Link these dotfiles into place. Safe to run again at any time.
# Kept compatible with bash 3.2, which is what macOS ships.
set -eu

DOTFILES="$(cd "$(dirname "$0")" && pwd)"
STAMP="$(date +%s)"

case "$(uname -s)" in
  Darwin) PLATFORM=macos ;;
  *) if [ -d /usr/share/omarchy ]; then PLATFORM=omarchy; else PLATFORM=linux; fi ;;
esac

has() { command -v "$1" >/dev/null 2>&1; }

# link <target> <link path>: an existing real file is kept as a .bak
link() {
  mkdir -p "$(dirname "$2")"
  if [ -L "$2" ]; then
    if [ "$(readlink "$2")" = "$1" ]; then echo "  ok    $2"; return; fi
    echo "  was   $2 -> $(readlink "$2")"
    rm "$2"
  elif [ -e "$2" ]; then
    mv "$2" "$2.bak.$STAMP"
    echo "  saved $2.bak.$STAMP"
  fi
  ln -s "$1" "$2"
  echo "  link  $2"
}

# Codex reads ~/.agents/skills itself; Claude Code needs its own links.
link_skills() {
  for skill in "$1"/*/; do
    [ -f "${skill}SKILL.md" ] || continue
    skill="${skill%/}"
    link "$skill" "$HOME/.agents/skills/$(basename "$skill")"
    link "$skill" "$HOME/.claude/skills/$(basename "$skill")"
  done
}

echo "Platform: $PLATFORM"

echo "Agent rules and skills"
link "$DOTFILES/agents/AGENTS.md" "$HOME/.agents/AGENTS.md"
link "$HOME/.agents/AGENTS.md" "$HOME/.claude/CLAUDE.md"
link "$HOME/.agents/AGENTS.md" "$HOME/.codex/AGENTS.md"
link_skills "$DOTFILES/agents/skills"

# Typing `claude` in a folder trusts it. Added to the shell's own file, which isn't in this repo.
if [ "$PLATFORM" = macos ]; then shell_rc="$HOME/.zshrc"; else shell_rc="$HOME/.bashrc"; fi
if ! grep -qs 'agents/claude-trust.sh' "$shell_rc"; then
  printf '\n# From ~/.dotfiles: no folder trust question when I start Claude Code myself.\n[ -r "%s" ] && . "%s"\n' \
    "$DOTFILES/agents/claude-trust.sh" "$DOTFILES/agents/claude-trust.sh" >>"$shell_rc"
  echo "  set   $shell_rc"
fi

if [ "$PLATFORM" = omarchy ]; then
  echo "Omarchy"
  link_skills "$DOTFILES/omarchy/skills"
  . "$DOTFILES/omarchy/install.sh"
fi

echo "MCP servers"
if has python3; then
  python3 "$DOTFILES/agents/sync-mcps.py" "$PLATFORM" || echo "  FAIL  some MCP servers were not registered"
else
  echo "  skip  python3 is not installed"
fi

echo "Shared keys"
"$DOTFILES/secrets.sh" sync || true

echo "Agent plugins and skills"
"$DOTFILES/agents/tools.sh" || echo "  FAIL  some agent plugins or skills were not installed"

if [ -z "${DOTFILES_UPDATING:-}" ] && [ -z "${DOTFILES_NO_AUTOUPDATE:-}" ]; then
  echo "Automatic updates"
  . "$DOTFILES/autoupdate.sh"
fi

echo "Done. Restart Claude Code and Codex to pick up changes."
