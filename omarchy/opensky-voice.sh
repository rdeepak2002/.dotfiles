#!/usr/bin/env bash
# Local speech recognition for Opensky, which its Linux version doesn't include.
# https://github.com/saadkamal/opensky/blob/main/docs/local.md#add-voice-with-whisper
# Runs as a user service instead of in a terminal, on 127.0.0.1:8178 only.
set -eu

COMMIT=9354c76cae5643f236178c76da2d2010acc44f07
REPO=https://github.com/saadkamal/monstarx-studio.git
ROOT="$HOME/.monstarx-studio/opensky/whisper-v1"
UNIT="$HOME/.config/systemd/user/opensky-whisper.service"

if [ "$(cat "$ROOT/.commit" 2>/dev/null)" != "$COMMIT" ]; then
  echo "  build Whisper for Opensky (downloads 148 MB)"
  src="$(mktemp -d "${XDG_CACHE_HOME:-$HOME/.cache}/opensky-whisper.XXXXXX")"
  trap 'rm -rf "$src"' EXIT
  git -C "$src" init -q
  git -C "$src" fetch -q --depth 1 "$REPO" "$COMMIT"
  git -C "$src" checkout -q FETCH_HEAD
  (cd "$src" && mise exec node@24 -- node scripts/setup-opensky.mjs whisper)
  echo "$COMMIT" > "$ROOT/.commit"
  systemctl --user stop opensky-whisper.service 2>/dev/null || true
fi

# Same options as the project's own scripts/run-opensky.mjs.
mkdir -p "$(dirname "$UNIT")"
cat > "$UNIT" <<UNIT_END
[Unit]
Description=Local speech recognition for Opensky

[Service]
WorkingDirectory=$ROOT
ExecStart="$ROOT/whisper-server" --host 127.0.0.1 --port 8178 -m "$ROOT/models/ggml-base.bin" -nt -t 4 --language auto
Restart=on-failure
RestartSec=5

[Install]
WantedBy=default.target
UNIT_END
systemctl --user daemon-reload
systemctl --user enable --now --quiet opensky-whisper.service
echo "  ok    Opensky voice"
