#!/usr/bin/env bash
# One-line install: clone (or update) the dotfiles in ~/.dotfiles and run the installer.
set -eu

main() {
  repo=https://github.com/rdeepak2002/.dotfiles.git
  dir="$HOME/.dotfiles"

  if ! git --version >/dev/null 2>&1; then
    echo "git is required. On macOS, run: xcode-select --install" >&2
    exit 1
  fi
  if [ -d "$dir/.git" ]; then
    git -C "$dir" pull --ff-only
  elif [ -e "$dir" ]; then
    echo "$dir already exists and is not a git repo. Move it away and try again." >&2
    exit 1
  else
    git clone "$repo" "$dir"
  fi
  "$dir/install.sh"
}

main
