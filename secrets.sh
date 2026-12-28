#!/usr/bin/env bash
# Share keys between machines through a private repo, encrypted with age.
#
#   secrets.sh sync                         ask about each key, then get it (install.sh runs this)
#   secrets.sh add <file> "<description>"   encrypt a file from your home folder and upload it
#   secrets.sh list                         show what is stored
#   secrets.sh passphrase                   set or change the passphrase
#
# Files are encrypted to one age key. Each machine keeps that key in ~/.config,
# and the repo has a copy locked with a passphrase, asked for once per machine.
# Nothing is used without a yes, so runs without a terminal change nothing.
# Works with bash 3.2 (macOS).
set -eu
umask 077

REPO=rdeepak2002/dotfiles-secrets
DIR="$HOME/.local/share/dotfiles-secrets"
KEY="$HOME/.config/dotfiles-secrets/key.txt"

skip() { echo "  skip  shared keys: $1"; exit 0; }
fail() { echo "  FAIL  shared keys: $1" >&2; exit 1; }

command -v age >/dev/null 2>&1 || skip "install age first"
command -v gh >/dev/null 2>&1 || skip "install gh first"

git_() { git -C "$DIR" -c credential.helper= -c credential.helper='!gh auth git-credential' "$@"; }

update() {
  gh auth status >/dev/null 2>&1 || skip "sign in with gh auth login, then run ~/.dotfiles/secrets.sh sync"
  if [ -d "$DIR/.git" ]; then
    git_ pull --quiet --ff-only || fail "could not update $DIR"
  else
    gh repo clone "$REPO" "$DIR" -- --quiet 2>/dev/null || skip "this GitHub account has no access to $REPO"
  fi
}

unlock() {
  [ -s "$KEY" ] && return
  [ -s "$DIR/key.age" ] || fail "the repo has no key yet"
  [ -t 0 ] || skip "run ~/.dotfiles/secrets.sh sync in a terminal to enter the passphrase"
  mkdir -p "${KEY%/*}"
  echo "  Enter the passphrase for your shared keys."
  age -d -o "$KEY.new" "$DIR/key.age" || { rm -f "$KEY.new"; fail "wrong passphrase"; }
  mv "$KEY.new" "$KEY"
}

# describe <name>: its description, from the private repo
describe() {
  text="$(awk -F '\t' -v name="$1" '$1 == name { print $2 }' "$DIR/descriptions" 2>/dev/null)"
  echo "${text:-~/$1}"
}

ask() {
  [ -t 0 ] && [ -z "${DOTFILES_UPDATING:-}" ] || return 1
  printf '  %s [y/N] ' "$1"
  read -r answer || return 1
  case "$answer" in [Yy]*) ;; *) return 1 ;; esac
}

upload() {
  git_ add -A
  git_ diff --cached --quiet && return
  git_ commit --quiet -m "$1"
  git_ push --quiet || fail "could not upload"
}

case "${1:-sync}" in
  sync)
    update
    # On another descriptor, because the questions read the terminal.
    while IFS= read -r file <&3; do
      name="${file#"$DIR/home/"}"
      name="${name%.age}"
      dest="$HOME/$name"
      new=
      if [ -s "$KEY" ]; then
        new="$(mktemp)"
        age -d -i "$KEY" "$file" > "$new" 2>/dev/null || { rm -f "$new"; echo "  FAIL  could not decrypt ~/$name"; continue; }
        if cmp -s "$new" "$dest"; then rm -f "$new"; echo "  ok    $(describe "$name")"; continue; fi
      fi
      question="Use this shared key here: $(describe "$name")?"
      [ ! -e "$dest" ] || question="$question This machine has a different one, which would be kept as a .bak."
      if ask "$question"; then
        if [ -z "$new" ]; then
          unlock
          new="$(mktemp)"
          age -d -i "$KEY" "$file" > "$new" || { rm -f "$new"; fail "could not decrypt ~/$name"; }
        fi
        mkdir -p "$(dirname "$dest")"
        [ ! -e "$dest" ] || mv "$dest" "$dest.bak.$(date +%s)"
        cp "$new" "$dest"
        echo "  added ~/$name"
      else
        echo "  skip  $(describe "$name")"
      fi
      [ -z "$new" ] || rm -f "$new"
    done 3< <(find "$DIR/home" -type f -name '*.age' 2>/dev/null | sort)
    ;;
  add)
    [ -f "${2:-}" ] && [ -n "${3:-}" ] || fail 'usage: secrets.sh add <file> "<description>"'
    file="$(cd "$(dirname "$2")" && pwd)/$(basename "$2")"
    case "$file" in "$HOME"/*) name="${file#"$HOME"/}" ;; *) fail "the file must be in your home folder" ;; esac
    update
    unlock
    mkdir -p "$(dirname "$DIR/home/$name")"
    age -R "$DIR/recipient.txt" -o "$DIR/home/$name.age" "$file"
    { grep -v "^$name	" "$DIR/descriptions" 2>/dev/null || true; printf '%s\t%s\n' "$name" "$3"; } > "$DIR/descriptions.new"
    mv "$DIR/descriptions.new" "$DIR/descriptions"
    upload "Update $name"
    echo "  added ~/$name to $REPO"
    ;;
  list)
    update
while IFS='	' read -r name text; do echo "  ~/$name  ($text)"; done < "$DIR/descriptions"
    ;;
  passphrase)
    update
    unlock
    echo "Choose a passphrase, or press Enter to have a strong one made for you."
    echo "Save it in your password manager: without it, a new machine can't open the keys."
    rm -f "$DIR/key.age.new"
    age -p -o "$DIR/key.age.new" "$KEY" || fail "the passphrase was not set"
    mv "$DIR/key.age.new" "$DIR/key.age"
    upload "Set the passphrase"
    echo "  set   the passphrase"
    ;;
  *) sed -n '2,13s/^# \{0,1\}//p' "$0"; exit 1 ;;
esac
