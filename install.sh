#!/usr/bin/env bash
# Install handy-gnome-tweaks for the current user. Safe to re-run.
# Needs (system packages): handy, ydotool, wl-clipboard, pipewire + wireplumber,
# python3-gi (GTK 3), libglib2.0-bin (gdbus/gsettings).
set -euo pipefail
cd "$(dirname "$0")"

BIN="$HOME/.local/bin"
UNITS="$HOME/.config/systemd/user"
AUTOSTART="$HOME/.config/autostart"
APPS="$HOME/.local/share/applications"
HANDY_SETTINGS="$HOME/.local/share/com.pais.handy/settings_store.json"

missing=()
for cmd in handy ydotool ydotoold pw-dump wpctl gdbus gsettings python3 flock; do
  command -v "$cmd" >/dev/null || missing+=("$cmd")
done
python3 -c 'import gi; gi.require_version("Gtk", "3.0")' 2>/dev/null || missing+=("python3-gi (GTK 3)")
if ((${#missing[@]})); then
  echo "Missing: ${missing[*]}" >&2
  echo "On Ubuntu: sudo apt install ydotool wl-clipboard python3-gi gir1.2-gtk-3.0 (plus Handy's .deb)" >&2
  exit 1
fi

if [ ! -w /dev/uinput ]; then
  echo "Note: /dev/uinput isn't writable for you, so ydotool can't type." >&2
  echo "  echo 'KERNEL==\"uinput\", GROUP=\"input\", MODE=\"0660\"' | sudo tee /etc/udev/rules.d/80-uinput.rules" >&2
  echo "  sudo udevadm control --reload && sudo udevadm trigger /dev/uinput && sudo usermod -aG input \$USER  # then log out/in" >&2
fi

mkdir -p "$BIN" "$UNITS" "$AUTOSTART" "$APPS"
install -m 755 bin/handy-bt-toggle bin/handy-pill bin/handy-shortcut-sync "$BIN/"
install -m 644 systemd/*.service systemd/*.path "$UNITS/"
install -m 644 desktop/handy-xwayland.desktop "$AUTOSTART/"
install -m 644 desktop/handy.desktop "$APPS/Handy.desktop"

# Handy's own autostart entry is rewritten on every launch and starts it under
# native Wayland; turn it off so only the XWayland entry above runs.
if pgrep -x handy >/dev/null; then
  echo "Quitting Handy to update its settings..."
  pkill -x handy; sleep 2
fi
if [ -f "$HANDY_SETTINGS" ]; then
  python3 - "$HANDY_SETTINGS" <<'EOF'
import json, os, sys
p = sys.argv[1]
d = json.load(open(p))
s = d.get("settings", d)
s["autostart_enabled"] = False
json.dump(d, open(p + ".tmp", "w"), indent=2)
os.replace(p + ".tmp", p)
EOF
fi
rm -f "$AUTOSTART/Handy.desktop"

systemctl --user daemon-reload
systemctl --user enable --now ydotoold.service handy-shortcut-sync.path
[ -f "$HANDY_SETTINGS" ] && "$BIN/handy-shortcut-sync" --once || true

env -u WAYLAND_DISPLAY -u XDG_SESSION_TYPE GDK_BACKEND=x11 setsid /usr/bin/handy </dev/null >/dev/null 2>&1 &
echo "Done. Handy restarted under XWayland; press Handy's Transcribe shortcut to dictate."
