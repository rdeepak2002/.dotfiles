# Mac editor and limited updates

The Mac LazyVim profile shares the Omarchy plugin lock, keymaps, Neo-tree, theme collection, completion behavior and transparency through relative links. It uses the native clipboard and chooses the VS Code palette from macOS appearance on startup. Linux desktop integration, session recovery and file watching are omitted.

For a fresh profile, use a compatible Neovim and copy the directory with `cp -RL macos/nvim "$XDG_CONFIG_HOME/nvim"` after setting XDG_CONFIG_HOME and checking that the destination is absent. Dereference links so plugin updates cannot write into the shared lockfile. After initial plugin installation, copy the shared lockfile again and run `:Lazy restore`. Back up any existing configuration first.

## Limited six-hour updates

This is an opt-in alternative to the full installer. Keep a reviewed copy of `limited-update.py` and a private JSON manifest outside Git. Use Python 3.9 or newer. The manifest has three keys:

- `checkout` is the absolute directory of the current clone.
- `origin` is its exact expected remote URL.
- `copies` is a list of records with a repo-relative `source`, absolute local `target`, and `digest` (SHA-256 hex of the last approved file). Start with identical files only.

Use a per-user LaunchAgent with `RunAtLoad`, a `StartInterval` of 21600 seconds and program arguments for the Python interpreter, reviewed script and manifest. Run only one updater. Keep machine paths and the generated property list local.

The job fast-forwards a clean main checkout. It refreshes only the selected copies, skips local edits and missing targets, and does not run the installer, sync keys, register tools or replace custom prompt files. Updates to editor code and skill instructions can affect later sessions. Review changes before use. New files, new plugin versions and changes to the updater itself require separate review. If a job reports skipped files, compare local changes before reconciling them. Stop the job before restoring backups.

For the limited job named `local.dotfiles.limited`, run these commands in order to inspect it, request a check, or stop it for this login session:

```sh
launchctl print "gui/$(id -u)/local.dotfiles.limited"
launchctl kickstart "gui/$(id -u)/local.dotfiles.limited"
launchctl bootout "gui/$(id -u)/local.dotfiles.limited"
```

To keep it off after logout, also move its plist out of the LaunchAgents directory.
