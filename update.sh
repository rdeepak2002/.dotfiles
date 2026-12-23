#!/usr/bin/env bash
# Pull the latest dotfiles, and reinstall if anything changed. Run by the timer
# that autoupdate.sh sets up, or by hand. Never overwrites local changes: if
# they conflict with the incoming ones, git refuses and nothing is changed.
set -eu

main() {
  cd "$(dirname "$0")"
  export GIT_TERMINAL_PROMPT=0
  before="$(git rev-parse HEAD)"
  git fetch --quiet origin main
  git merge --ff-only --quiet origin/main
  after="$(git rev-parse HEAD)"
  if [ "$before" = "$after" ]; then
    echo "Already up to date."
  else
    echo "Updated $before -> $after"
    DOTFILES_UPDATING=1 ./install.sh
  fi
}

main
exit
