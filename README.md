# dotfiles

Works on macOS and [Omarchy](https://omarchy.org). The installer detects which one it is on.

## Install

```bash
curl -fsSL https://raw.githubusercontent.com/rdeepak2002/.dotfiles/main/bootstrap.sh | bash
```

This clones the repo to `~/.dotfiles`, links everything into place and turns on automatic updates.
It needs `git` (on macOS: `xcode-select --install`). It is safe to run again, and files it replaces
are kept next to the original as `.bak.<timestamp>`.

## Automatic updates

For a Mac with existing prompts or editor settings, see [Mac LazyVim and limited updates](macos/README.md). That optional six-hour job skips the installer. The following instructions describe the full installer.

Every 6 hours `update.sh` pulls the latest version from GitHub and reinstalls if anything changed.
That means new commits here run on your machine without asking, so fork the repo if it isn't yours.
Local edits are never overwritten; if they conflict with an update, the update is skipped.

| | Omarchy / Linux | macOS |
|---|---|---|
| Update now | `~/.dotfiles/update.sh` | `~/.dotfiles/update.sh` |
| See the log | `journalctl --user -u dotfiles-update` | `cat ~/Library/Logs/dotfiles-update.log` |
| Turn off | `systemctl --user disable --now dotfiles-update.timer` | `launchctl unload -w ~/Library/LaunchAgents/com.github.rdeepak2002.dotfiles-update.plist` |

To install without them:

```bash
curl -fsSL https://raw.githubusercontent.com/rdeepak2002/.dotfiles/main/bootstrap.sh | DOTFILES_NO_AUTOUPDATE=1 bash
```

Updates only go one way. To publish your own changes, commit and push from `~/.dotfiles`.

## What's here

| Path | Used on | What it is |
|---|---|---|
| `secrets.sh` | everywhere | Shares keys between machines, encrypted, through a private repo. See [below](#shared-keys) |
| `agents/AGENTS.md` | everywhere | Global rules for both Claude Code and Codex |
| `agents/skills/<name>/SKILL.md` | everywhere | Skills for both agents |
| `agents/claude-trust.sh` | everywhere | Typing `claude` in a folder trusts that folder, so Claude Code doesn't ask. Agents and scripts are still asked |
| `agents/mcp.json` | everywhere | MCP servers for both agents |
| `agents/tools.sh` | everywhere | Official plugins (Figma, Supabase, Vercel, GitHub, AWS), Google Workspace skills for `gws`, and the Blender add-on |
| `omarchy/skills/<name>/SKILL.md` | Omarchy | Skills that only make sense on Omarchy |
| `omarchy/skills/keep-awake/` | Omarchy | Skill that keeps the laptop running with the lid closed, for a set time or until turned off |
| `omarchy/hypr/input.lua` | Omarchy | Pointer speed, touchpad scrolling, no tap to click, Control and Command swapped on the MacBook keyboard, and swipe gestures turned off |
| `omarchy/hypr/monitors.lua` | Omarchy | Runs the Samsung Odyssey Neo G9 57" at its widest mode, so it isn't stretched |
| `omarchy/monitor-text-size.sh` | Omarchy | 14px text while that monitor is connected, and the earlier size when it isn't |
| `omarchy/hypr/looknfeel.lua` | Omarchy | Rounded corners and gaps |
| `omarchy/backgrounds` | Omarchy | Extra wallpapers for a theme |
| `omarchy/hypr/after-toggles.lua` | Omarchy | Solid websites, pictures and videos; glassy Google search and new tabs; the agents' desktop is tiled |
| `omarchy/uwsm-screenshots.sh` | Omarchy | Saves screenshots to `~/Documents/Screenshots` |
| `omarchy/hypr/bindings.lua` | Omarchy | Extra keyboard shortcuts, and Option or Control with the arrows to move by word or line, as on macOS. In Neovim, Control with the arrows resizes splits |
| `omarchy/dbus-services/` | Omarchy | Stops a portal crash each time the agents' desktop closes |
| `omarchy/usb-wake.sh`, `omarchy/udev/` | Omarchy | Lets USB hubs and keyboards wake the computer, so a closed laptop comes back on an external monitor. Needs `sudo` once |
| `omarchy/blender/` | Omarchy | Blender. On ARM, which Arch has no package for, it runs from a Fedora container; `omarchy/blender/install.sh --update` gets the newest version |
| `omarchy/usb-boot.sh`, `omarchy/mkinitcpio/` | Omarchy | On Apple Silicon, lets a keyboard on a USB-C hub or dock type the disk password at startup. Needs `sudo` once |
| `omarchy/blueferry.sh` | Omarchy | Installs [BlueFerry](https://github.com/erikwb/blueferry), for iMessage and SMS from an iPhone over Bluetooth. Needs `sudo` once, then pair the iPhone in the app. `omarchy/install.sh` adds its bar panel |
| `omarchy/bluetooth-privacy.sh` | Omarchy | On Apple Silicon, turns off Bluetooth LE privacy, which [crashes the laptop](https://github.com/omacom/linux-aurora/issues/644) while BlueFerry runs. Needs `sudo` once |
| `omarchy/blueferry-settings.json` | Omarchy | BlueFerry's notification and media choices. Never add the rest of its settings file, which has the iPhone's address |
| `omarchy/session-restore/` | Omarchy | Reopens apps, window layouts, browser tabs and agent sessions after a restart or crash. See [below](#session-restore) |
| `omarchy/ssh/hermes.conf` | Omarchy | `ssh hermes` opens the Hermes agent's server over Tailscale. A new machine makes its own key, which has to be added on the server once |
| `omarchy/lock-screensaver.sh` | Omarchy | Super+Alt+Escape: lock with the screensaver playing on top |
| `omarchy/nvim/` | Omarchy | Neovim config, based on Omarchy's LazyVim setup. It follows the current theme |
| `omarchy/shell/shell.json` | Omarchy | Bar and dock layout |
| `omarchy/theme` | Omarchy | Current theme, updated by itself when you switch |
| `omarchy/themes` | Omarchy | Built-in themes to show in the Theme menu, and extra themes to install |
| `omarchy/menu.jsonc` | Omarchy | Changes to the Omarchy menu |
| `omarchy/settings.sh` | Omarchy | Glass effect, agent CLIs to install, default agent and Claude model, no swipe navigation in Chrome, and no crash pop-ups for `probe` test programs |

The theme, glass effect, default agent, Claude model and BlueFerry settings are applied once, and again only when they change here, so
an update doesn't undo a different choice made on one machine.

Configs are symlinked, so editing the live file edits the repo. Run `install.sh` again after adding
a skill or changing `mcp.json`.

## Session restore

On Omarchy, `session-restore.service` saves the open windows every few seconds, and reopens them at the
next login or after Hyprland crashes: apps, web apps, workspaces, splits and sizes, groups, floating windows, and
browser windows with their tabs. Terminals reopen in the same folder. Claude Code and Codex resume the
same conversation, but wait for you before doing anything; Grok, Agy and Muse continue their latest one.

- Neovim reopens its files, splits, tabs, cursor positions and file tree, with unsaved edits put back as an
  edit you can undo. If the file changed in the meantime, the edits go to a separate copy instead, and a
  message says where. `omarchy/nvim/plugin/session-restore.lua` keeps the record.
- Of other terminal programs, only ones that are safe to start twice come back, such as `btop` and `ssh`.
  The list is `RERUN` in `session-restore.py`.
- Ghostty tabs and splits come back as separate windows. Scrollback, and unsaved work in apps that don't
  save it themselves, are lost.
- A window has to be closed for 10 seconds before it is forgotten.
- After three restores in a row that end in a crash, it starts empty instead.

| | |
|---|---|
| See what would be reopened | `~/.dotfiles/omarchy/session-restore/session-restore.py status` |
| Reopen an earlier session | `~/.dotfiles/omarchy/session-restore/session-restore.py restore <file>`, from `~/.local/state/session-restore/history` |
| See the log | `journalctl --user -u session-restore` |
| Turn off | `systemctl --user disable --now session-restore` |

The saved session stays in `~/.local/state/session-restore` on that machine. It holds folder names,
session ids and browser tabs, so never add it here.

## Adding an MCP server

```json
"example": { "url": "https://example.com/mcp" }
```

or `"command"` and `"args"` for a local one (`$HOME` is expanded). Two optional filters:
`"platforms": ["macos", "omarchy", "linux"]` and `"agents": ["claude", "codex"]`. Leaving one out means all.
Removing an entry does not unregister it; use `claude mcp remove` or `codex mcp remove`.

`agentdesk` is listed for Codex only because Claude Code gets it from a plugin, which
`omarchy/install.sh` installs.
The agents' desktop starts on a hidden workspace; `agentdesk show` or the plugin's bar widget brings it up.

`blender` needs `uv` and Blender 5.1 or newer. `agents/tools.sh` installs its add-on once Blender is there;
the server starts with Blender. On macOS, install Blender first: `brew install --cask blender`.
GitHub has no server for Claude Code, which uses `gh`.

## After installing on a new machine

Sign in to what can't be stored here: `claude`, `codex`, the other agent CLIs, `gh auth login`,
and `omarchy setup git` for your Git name and email.

In Claude Code, `/mcp` signs in to Figma, Supabase and Vercel; Codex uses its ChatGPT connectors.
`aws login` signs in to AWS in the browser; the agents use that login.
On macOS, get both tools with `brew install googleworkspace-cli awscli`.

`gws` needs a Google Cloud OAuth client of your own (type: desktop app) saved as
`~/.config/gws/client_secret.json` (mine is in the [shared keys](#shared-keys)), with the APIs it uses turned on in that project. Then sign in with
only the access it needs (full Drive access includes creating, editing and sharing files):

```bash
b=https://www.googleapis.com/auth
gws auth login --scopes "$b/drive,$b/gmail.modify,$b/calendar,$b/documents,$b/spreadsheets,$b/presentations,$b/tasks,$b/forms.body,$b/forms.responses.readonly"
```

## Shared keys

`secrets.sh` keeps keys in the private repo `dotfiles-secrets`, encrypted with [age](https://age-encryption.org).
In a terminal, `install.sh` asks about each one and uses none without a yes, so on a work machine say no
and set up that account instead. The first yes on a machine asks for the passphrase, which is in my password manager.

```bash
~/.dotfiles/secrets.sh add ~/.config/example/key.json "Example, personal account"
~/.dotfiles/secrets.sh list
```

Store app keys and API keys, not logins: sign in separately on each machine, so that one can be cut off alone.
On macOS, `brew install age` first.

## Not included

- **Secrets.** This repo is public. Keep tokens out of it, `mcp.json` included; use `secrets.sh`.
- **Account connectors** (Gmail, Figma, Supabase and so on). They belong to the claude.ai and ChatGPT
  accounts, and come back when you sign in.
