# Runs update.sh every 6 hours. Sourced by install.sh.
# PATH is saved so the background job can find the claude and codex commands.

if [ "$PLATFORM" = macos ]; then
  LABEL=com.github.rdeepak2002.dotfiles-update
  PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"
  mkdir -p "$HOME/Library/LaunchAgents" "$HOME/Library/Logs"
  cat > "$PLIST" <<PLIST_END
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>$LABEL</string>
  <key>ProgramArguments</key>
  <array><string>/bin/bash</string><string>$DOTFILES/update.sh</string></array>
  <key>EnvironmentVariables</key>
  <dict><key>PATH</key><string>$PATH</string></dict>
  <key>StartInterval</key><integer>21600</integer>
  <key>RunAtLoad</key><true/>
  <key>StandardOutPath</key><string>$HOME/Library/Logs/dotfiles-update.log</string>
  <key>StandardErrorPath</key><string>$HOME/Library/Logs/dotfiles-update.log</string>
</dict>
</plist>
PLIST_END
  launchctl unload "$PLIST" 2>/dev/null || true
  launchctl load "$PLIST" && echo "  ok    every 6 hours (launchd)"
elif has systemctl && systemctl --user show-environment >/dev/null 2>&1; then
  UNITS="$HOME/.config/systemd/user"
  mkdir -p "$UNITS"
  cat > "$UNITS/dotfiles-update.service" <<UNIT_END
[Unit]
Description=Update dotfiles from GitHub

[Service]
Type=oneshot
Environment="PATH=$PATH"
ExecStart=/usr/bin/env bash "$DOTFILES/update.sh"
UNIT_END
  cat > "$UNITS/dotfiles-update.timer" <<UNIT_END
[Unit]
Description=Update dotfiles from GitHub every 6 hours

[Timer]
OnCalendar=00/6:00
RandomizedDelaySec=10m
Persistent=true

[Install]
WantedBy=timers.target
UNIT_END
  systemctl --user daemon-reload
  systemctl --user enable --now --quiet dotfiles-update.timer && echo "  ok    every 6 hours (systemd)"
else
  echo "  skip  no systemd user session; run update.sh yourself"
fi
