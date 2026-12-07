#!/bin/bash
# Installs or updates RemoteWake.
#   curl -fsSL https://raw.githubusercontent.com/sombolian/remotewake-mac/main/install.sh | bash
# or, from a clone:  ./install.sh
set -euo pipefail

REPO_RAW="https://raw.githubusercontent.com/sombolian/remotewake-mac/main"
LABEL=io.github.sombolian.remotewake
PLIST=/Library/LaunchDaemons/$LABEL.plist
DAEMON=/usr/local/libexec/remotewake-daemon
FILES=(remotewake-daemon remotewake $LABEL.plist)

if [ "$(uname)" != Darwin ]; then echo "RemoteWake only runs on macOS." >&2; exit 1; fi

# Use the files next to this script when run from a clone, otherwise download them.
src="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || true)"
if [ -z "$src" ] || [ ! -f "$src/remotewake-daemon" ]; then
  src="$(mktemp -d)"; trap 'rm -rf "$src"' EXIT
  echo "Downloading RemoteWake…"
  for f in "${FILES[@]}"; do curl -fsSL "$REPO_RAW/$f" -o "$src/$f"; done
fi

if ! pgrep -x remoting_me2me_host >/dev/null; then
  echo "Note: Chrome Remote Desktop's host isn't running. Turn on remote access at"
  echo "      https://remotedesktop.google.com/access, RemoteWake works once it is."
fi

echo "Installing RemoteWake (your Mac password is needed once)…"
sudo mkdir -p /usr/local/libexec /usr/local/bin
sudo install -m 755 -o root -g wheel "$src/remotewake-daemon" "$DAEMON"
sudo install -m 755 -o root -g wheel "$src/remotewake" /usr/local/bin/remotewake
sudo install -m 644 -o root -g wheel "$src/$LABEL.plist" "$PLIST"

if sudo launchctl print "system/$LABEL" >/dev/null 2>&1; then
  # Update in place. Stopping the service normally would let a closed Mac fall asleep
  # in the middle of a remote session, so stop only its process; launchd restarts it
  # with the new version, and the new version takes over the session.
  sudo pkill -9 -f "$DAEMON" 2>/dev/null || true
else
  sudo launchctl bootstrap system "$PLIST"
fi

sleep 2
echo
/usr/local/bin/remotewake status || true
echo
echo "RemoteWake is installed. Your Mac now stays reachable in Chrome Remote Desktop with the lid closed."
echo "See or change the settings with: remotewake settings"
