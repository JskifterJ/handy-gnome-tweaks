# handy-gnome-tweaks

Small scripts that make [Handy](https://github.com/cjpais/Handy) (offline
speech-to-text) feel smooth on **Ubuntu / GNOME Wayland with Bluetooth
headphones such as AirPods**.

Tested with Handy 0.10.2, Ubuntu 26.04, GNOME (Wayland), PipeWire 1.x with
WirePlumber 0.5, and AirPods Pro.

## What you get

- **Headset mic only while dictating.** Bluetooth headphones play in hi-fi
  (A2DP) but only have a mic in headset mode (HFP). Pressing the dictation
  shortcut switches the headset to HFP, waits until the mic is live (so your
  first words aren't lost), then starts Handy. When you stop, it switches back
  to A2DP 1.5 s later.
- **Music pauses and resumes.** Whatever is playing (Spotify, YouTube in a
  browser, anything that supports MPRIS) is paused when you start and resumed
  once the headset is back in hi-fi mode.
- **A small progress pill** (Wispr Flow style) at the bottom of the screen: a
  red dot and timer while recording, then a thin bar that fills over the
  estimated transcription time. The estimate learns from your machine's speed
  (median of the last 10 runs). It never takes keyboard focus, so pasting still
  goes to your window.
- **Use the shortcut you set in Handy.** On Wayland, apps can't grab global
  hotkeys, so a GNOME custom shortcut does the work. A systemd path unit
  watches Handy's settings and keeps that GNOME shortcut in sync with Handy's
  "Transcribe" binding. Nothing polls.
- **Pasting without the Remote Desktop popup**, as long as `ydotoold` is
  running. Handy runs under XWayland and types through `ydotool`. See [Why XWayland?](#why-xwayland).

## Install

```bash
sudo apt install ydotool wl-clipboard python3-gi gir1.2-gtk-3.0
# plus Handy itself: the .deb from https://github.com/cjpais/Handy/releases
git clone https://github.com/JskifterJ/handy-gnome-tweaks
cd handy-gnome-tweaks && ./install.sh
```

`ydotool` needs write access to `/dev/uinput`. On many desktops your login
session already has it (check with `getfacl /dev/uinput`). If not,
`install.sh` prints the udev rule to add.

Then set your shortcut in Handy (Settings → Shortcuts → Transcribe). Use
**toggle** activation: GNOME shortcuts only report key presses, so
hold-to-talk isn't possible.

## Files

| File | Purpose |
| --- | --- |
| `bin/handy-bt-toggle` | Run by the shortcut. Switches the Bluetooth profile, pauses and resumes media, toggles Handy via `SIGUSR2`, and drives the pill. Debounces key repeat and recovers from stale state (Escape, Handy restarts). |
| `bin/handy-pill` | The GTK 3 progress pill. It follows Handy's log to know when transcription finishes or is cancelled. |
| `bin/handy-shortcut-sync` | Copies Handy's "Transcribe" binding into a GNOME custom shortcut. |
| `systemd/handy-shortcut-sync.{path,service}` | Run the sync whenever Handy's settings file changes. |
| `systemd/ydotoold.service` | User service for the `ydotool` daemon. |
| `desktop/*.desktop` | Start Handy under XWayland (autostart and app menu). |

Logs go to `$XDG_RUNTIME_DIR/handy-bt-toggle.log`.

Settings you can change through environment variables: `HANDY_BT_RESTORE_DELAY`
(seconds before switching back to A2DP, default 1.5) and `HANDY_PILL_GAP`
(pixels between the pill and the bottom of the screen, default 28).

## Why XWayland?

On GNOME Wayland, Handy 0.10.2 has three problems these scripts work around:

1. At every launch it sets up its `enigo` input backend through the
   RemoteDesktop portal, so GNOME asks for "Remote Desktop" access each time,
   even when typing goes through `ydotool`
   ([cjpais/Handy#2601](https://github.com/cjpais/Handy/issues/2601)).
2. `handy --toggle-transcription` starts a second process to pass the
   message on. In my testing that took 5–20 s or hung after a few calls, so
   the scripts use `SIGUSR2`, which Handy handles directly.
3. With `wl-clipboard` installed, a `wl-copy --primary` that never exits holds
   Handy's paste lock forever, and every later paste queues behind it
   (fixed by [cjpais/Handy#2561](https://github.com/cjpais/Handy/pull/2561), not yet merged).

Starting Handy with `env -u WAYLAND_DISPLAY -u XDG_SESSION_TYPE GDK_BACKEND=x11`
makes it a plain X11 app: X11 input for `enigo`, the X11
clipboard (GNOME keeps it in sync with Wayland apps), and `ydotool` for key
presses. Unset **both** variables: with only `WAYLAND_DISPLAY` removed, Handy
still thinks it's on Wayland and hits problem 3.

This does not remove the prompt completely: if `ydotoold` isn't running, Handy
falls back to `enigo` when it pastes, and GNOME asks for Remote Desktop access
even under XWayland. Check `systemctl --user status ydotoold` if it appears.

## Limits

- One Bluetooth headset at a time (the first connected `bluez5` device).
- The pill's progress is an estimate. Handy's models don't report progress.
- GNOME-specific (custom shortcuts via `gsettings`).

MIT licensed. Not affiliated with Handy.
