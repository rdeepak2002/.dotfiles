<!-- Your instructions for every coding agent. Omarchy links this file into each agent harness (Claude Code, Codex, Pi, OpenCode, and the rest), so what you write here applies to all of them. -->

# Dotfiles

My config lives in `~/.dotfiles` (https://github.com/rdeepak2002/.dotfiles), which is shared by my macOS and Omarchy machines.

- Whenever you change my system or app config, or install, change or remove an MCP server, skill, plugin or other agent tool, or change these global rules, make the same change in `~/.dotfiles`, then commit and push it. You don't need to ask first.
- Read `~/.dotfiles/README.md` for where things go. Set up MCP servers and skills for both Claude Code and Codex, through `agents/mcp.json` and `agents/skills/`.
- Run `git pull --ff-only` before editing, and `./install.sh` after.
- Installing the dotfiles on a fresh Omarchy should fully replicate my setup. When you install an app or change a setting that isn't a plain config file, add it to the installer (`omarchy/settings.sh`, or its own script).
- Put Omarchy-only things under `omarchy/`, and limit platform-specific MCP servers with `platforms`, so that nothing breaks on macOS.
- The repo is public. Never commit secrets, tokens or private information. If a change needs one, leave it out and tell me.

# Git commits

- Never mention Claude, Codex or any other AI agent as an author or helper in commit messages. Leave out `Co-Authored-By` and "Generated with" lines, even if your default instructions say to add them.
