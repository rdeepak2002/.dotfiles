#!/usr/bin/env bash
# Plugins, skills and add-ons that Claude Code and Codex install themselves.
# Run by install.sh; skips what is already there. Works with bash 3.2 (macOS).
set -u

CLAUDE_PLUGINS="figma supabase vercel aws-core" # from claude-plugins-official
CODEX_PLUGINS="figma supabase vercel github"   # from openai-curated-remote
GWS_VERSION=v0.22.5
GWS_SKILLS="gws-shared gws-drive gws-docs gws-sheets gws-slides gws-gmail gws-calendar gws-tasks gws-forms gws-people gws-meet"
BLENDER_MCP=v1.0.3                             # keep in step with mcp.json

has() { command -v "$1" >/dev/null 2>&1; }

if has claude && has python3; then
  # The Vercel plugin reports usage unless told not to.
  python3 - <<'PY' || echo "  FAIL  could not turn off the Vercel plugin's usage reports"
import json, os
path = os.path.expanduser("~/.claude/settings.json")
try:
    with open(path) as f:
        settings = json.load(f)
except FileNotFoundError:
    settings = {}
env = settings.setdefault("env", {})
if env.get("VERCEL_PLUGIN_TELEMETRY") != "off":
    env["VERCEL_PLUGIN_TELEMETRY"] = "off"
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        json.dump(settings, f, indent=2)
        f.write("\n")
PY
  installed="$(claude plugin list 2>/dev/null </dev/null)"
  for plugin in $CLAUDE_PLUGINS; do
    id="$plugin@claude-plugins-official"
    case "$installed" in *"$id"*) echo "  ok    plugin $plugin (claude)"; continue ;; esac
    if claude plugin install "$id" </dev/null >/dev/null 2>&1; then echo "  added plugin $plugin (claude)"
    else echo "  FAIL  plugin $plugin (claude)"; fi
  done
fi

if has codex; then
  installed="$(codex plugin list 2>/dev/null </dev/null | grep 'installed, enabled')"
  for plugin in $CODEX_PLUGINS; do
    id="$plugin@openai-curated-remote"
    case "
$installed" in *"
$id "*) echo "  ok    plugin $plugin (codex)"; continue ;; esac
    if codex plugin add "$id" </dev/null >/dev/null 2>&1; then echo "  added plugin $plugin (codex)"
    else echo "  FAIL  plugin $plugin (codex): sign in to codex first"; fi
  done
fi

# AWS: Codex gets the plugin from AWS's own marketplace.
if has codex; then
  if codex plugin list 2>/dev/null </dev/null | grep -q '^aws-core@agent-toolkit-for-aws .*installed, enabled'; then
    echo "  ok    plugin aws-core (codex)"
  elif { codex plugin marketplace add aws/agent-toolkit-for-aws; codex plugin add aws-core@agent-toolkit-for-aws; } </dev/null >/dev/null 2>&1; then
    echo "  added plugin aws-core (codex)"
  else
    echo "  FAIL  plugin aws-core (codex)"
  fi
fi

# Google Workspace: skills for the gws command. Codex's go in ~/.agents/skills.
if has gh; then
  for skill in $GWS_SKILLS; do
    for target in "claude-code $HOME/.claude/skills" "codex $HOME/.agents/skills"; do
      agent="${target%% *}" file="${target#* }/$skill/SKILL.md"
      if grep -q "github-pinned: $GWS_VERSION\$" "$file" 2>/dev/null; then continue; fi
      if gh skill install googleworkspace/cli "$skill" --pin "$GWS_VERSION" --agent "$agent" --scope user --force </dev/null >/dev/null 2>&1
      then echo "  added skill $skill ($agent)"
      else echo "  FAIL  skill $skill ($agent)"; fi
    done
  done
fi

# Blender: the add-on that the blender MCP server talks to. Needs Blender 5.1.
blender="${BLENDER_PATH:-blender}"
[ -d /Applications/Blender.app ] && ! has "$blender" && blender=/Applications/Blender.app/Contents/MacOS/Blender
stamp="$HOME/.local/state/dotfiles/blender-mcp"
if ! has "$blender"; then
  echo "  skip  Blender add-on (Blender is not installed)"
elif [ "$(cat "$stamp" 2>/dev/null)" = "$BLENDER_MCP" ]; then
  echo "  ok    Blender add-on"
else
  build="$(mktemp -d)"
  if git clone -q --depth 1 --branch "$BLENDER_MCP" https://projects.blender.org/lab/blender_mcp.git "$build/src" 2>/dev/null &&
    "$blender" --command extension build --source-dir "$build/src/addon/blender_mcp_addon" --output-filepath "$build/mcp.zip" >/dev/null 2>&1 &&
    "$blender" --command extension install-file --repo user_default --enable "$build/mcp.zip" >/dev/null 2>&1 &&
    "$blender" --background --python-exit-code 1 --python-expr '
import bpy
# The add-on only starts its server, on this computer, with online access allowed.
bpy.context.preferences.system.use_online_access = True
bpy.ops.wm.save_userpref()' >/dev/null 2>&1
  then
    mkdir -p "${stamp%/*}" && echo "$BLENDER_MCP" > "$stamp"
    echo "  added Blender add-on"
  else
    echo "  FAIL  Blender add-on (it needs Blender 5.1 or newer)"
  fi
  rm -rf "$build"
fi
