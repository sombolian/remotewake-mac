<p align="center">
  <img src="assets/icon-1024.png" width="160" alt="RemoteWake icon">
</p>

<h1 align="center">RemoteWake for macOS</h1>

<p align="center">
  <b>Keep your MacBook reachable in Chrome Remote Desktop with the lid closed.</b>
</p>

<p align="center">
  A small open-source background service that keeps a closed MacBook online, wakes the screen when you connect, and protects your battery.
</p>

<p align="center">
  <img alt="macOS 14+" src="https://img.shields.io/badge/macOS-14%2B-3d3f9e">
  <img alt="Apple Silicon" src="https://img.shields.io/badge/Apple%20Silicon-native-1a1c45">
  <a href="https://github.com/sombolian/lidawake-mac"><img alt="Works with LidAwake" src="https://img.shields.io/badge/works%20with-LidAwake-f08a4b"></a>
  <a href="LICENSE"><img alt="MIT" src="https://img.shields.io/badge/license-MIT-lightgrey"></a>
</p>

---

You close your MacBook and leave. Later you open Chrome Remote Desktop on your phone and one of these happens:

- The Mac is listed, but connecting says **"The remote computer is offline"**, and then it disappears from the list.
- You get in, but the screen is **black with only a mouse pointer**.

Both happen because the Mac is asleep. RemoteWake keeps it in a light idle instead of deep sleep, so it stays online, and when you connect it switches the screen on.

## What it does

- **Keeps the Mac online with the lid closed.** The screen is off and the Mac idles, so Chrome Remote Desktop can always reach it. This applies on the charger, and on battery above 30%.
- **Protects your battery.** Below 30% on battery, the Mac sleeps normally again. With the lid closed, Low Power Mode is on.
- **Wakes the screen when you connect.** No black screen, and no external display needed.
- **Works with [LidAwake](https://github.com/sombolian/lidawake-mac).** Whatever LidAwake keeps awake stays awake.
- **No app, no menu bar icon.** A background service and one Terminal command, `remotewake`.

## Install

### One line (recommended)

Paste this into Terminal. It asks for your Mac password once:

```bash
curl -fsSL https://raw.githubusercontent.com/sombolian/remotewake-mac/main/install.sh | bash
```

You need Chrome Remote Desktop's remote access turned on for this Mac at [remotedesktop.google.com/access](https://remotedesktop.google.com/access).

### From source

```bash
git clone https://github.com/sombolian/remotewake-mac.git
cd remotewake-mac
./install.sh
```

Running the installer again updates RemoteWake. Your settings are kept, and a remote session in progress stays connected.

## Use it

There's nothing to turn on. Close the lid, go, and connect with Chrome Remote Desktop when you need the Mac.

To see what RemoteWake is doing:

```bash
remotewake status
```

```
RemoteWake is running.
Remote session: none
Reachable with the lid closed: yes
Low Power Mode on battery: on

Last events:
  2026-12-07 21:40:02 lid sleep off: on battery, 64%
  2026-12-07 21:40:02 Low Power Mode on (battery)
```

`remotewake log` shows the full history.

## How it works

A sleeping MacBook isn't fully offline, which is what makes this confusing. Wi-Fi stays connected and the Mac wakes for a few seconds every few minutes, called a *dark wake*, to check mail and notifications. During those seconds Chrome Remote Desktop checks in with Google, so the Mac can still show up in your list. But when you connect, the Mac is usually asleep again, nothing on it can answer, and you get "The remote computer is offline". If you happen to connect during a dark wake, you get in, but macOS keeps the display asleep and you see a black screen.

Nothing can make a sleeping Mac answer Chrome Remote Desktop. RemoteWake keeps it from falling into deep sleep in the first place. Every 2 seconds it checks:

1. **Should the Mac stay reachable?** Yes on the charger, and on battery above 30%. Then RemoteWake switches off lid-close sleep (`pmset disablesleep`). The screen still turns off and the Mac idles, but Chrome Remote Desktop keeps running. Below 30% on battery, lid sleep is switched back on and the Mac sleeps normally.
2. **Is a remote session starting?** The Chrome Remote Desktop host opens several extra network connections for video and input. When RemoteWake sees them, it reports user activity (`caffeinate -u`), which switches the screen on, and keeps the Mac awake until 45 seconds after you disconnect.
3. **Is the lid closed or a session running?** Then Low Power Mode is on for battery. When you open the lid, it goes back to how it was.

RemoteWake only switches back settings that it changed itself.

## Battery

| State | Battery use |
| --- | --- |
| Asleep (normal macOS) | About 0.4–0.5% an hour, but not reachable |
| Reachable idle, lid closed, Low Power Mode | More than sleep, depending on what's running in the background; expect a full battery to reach the 30% floor in about a day |
| On the charger | No battery cost |

If you mostly need remote access at home, plug the Mac in and turn off battery reachability:

```bash
remotewake set REACHABLE_ON_BATTERY 0
```

## Settings

See the current settings with `remotewake settings`, and change one with `remotewake set NAME VALUE`:

| Setting | Default | What it does |
| --- | --- | --- |
| `REACHABLE_ON_CHARGER` | 1 | Stay reachable while plugged in (1 = yes, 0 = no) |
| `REACHABLE_ON_BATTERY` | 1 | Stay reachable on battery (1 = yes, 0 = no) |
| `REACHABLE_MIN_BATTERY` | 30 | On battery, sleep normally below this % |
| `LOW_POWER_WHEN_CLOSED` | 1 | Low Power Mode on battery while the lid is closed or in a session |
| `GRACE` | 45 | Seconds after a session ends before it counts as over |
| `MIN_BATTERY` | 10 | Below this %, not even a session keeps the Mac awake |

For example, to keep it reachable down to 50%:

```bash
remotewake set REACHABLE_MIN_BATTERY 50
```

With both reachability settings off, RemoteWake only wakes the screen for sessions that get through on their own, which mostly works when the Mac is already awake.

## Works with LidAwake

[LidAwake](https://github.com/sombolian/lidawake-mac) keeps a MacBook awake with the lid closed. RemoteWake reads LidAwake's status, so the two don't fight over the same setting:

- If LidAwake is **on**, or **armed while a Claude Code or Codex job runs**, the Mac stays awake, even below RemoteWake's battery floor.
- If LidAwake is off or paused for heat, RemoteWake's own rules apply.
- If LidAwake gets turned off during a remote session, RemoteWake keeps the Mac awake so you don't lose the connection.

## Uninstall

```bash
remotewake uninstall
```

This stops the service, puts back any setting RemoteWake changed, and removes its files.

## Frequently asked questions

### Why does Chrome Remote Desktop say "The remote computer is offline" when the Mac shows in the list?

The list shows the last time the Mac checked in, which can be from a few seconds of dark wake a while ago. When you connect, the Mac is asleep again. RemoteWake prevents this by keeping the Mac from deep sleep.

### Why do I get a black screen with just a mouse pointer?

You connected during a dark wake: the Mac was awake enough to accept the connection, but the display was asleep. RemoteWake switches the display on when a session starts.

### Can't Chrome Remote Desktop just wake the Mac when I connect?

No. In deep sleep the Mac only wakes for its own scheduled dark wakes and for Apple's push notifications, not for Chrome Remote Desktop. That's why RemoteWake keeps the Mac from sleeping deeply instead.

### Does the Mac still sleep when I use it normally?

Not while it's reachable. With the lid open, the screen still turns off when idle, but the Mac stays awake. Use the Apple menu to lock the screen, or close the lid. Below the battery floor, or with reachability turned off, it sleeps as usual.

### Does it need an external display or a charger?

No. It works with the lid closed, with no display attached, on battery or plugged in.

### Is this made by Google?

No. RemoteWake is an independent open-source project. Chrome Remote Desktop is a product of Google LLC.

## Good to know

- RemoteWake recognizes a session by its network connections. A future Chrome Remote Desktop version could change that; if the screen stops waking, `remotewake status` shows whether it still sees the session.
- A closed MacBook gets rid of heat less well than an open one. Idling is cool, but avoid long, heavy remote work with the Mac in a bag. LidAwake's heat protection helps here.

## How it's built

- **`remotewake-daemon`** is the service, a bash script run by `launchd` as root, because changing lid sleep needs admin rights. Settings live in `/usr/local/etc/remotewake.conf`.
- **`remotewake`** is the command for status, settings, log and uninstall.
- **`install.sh`** installs or updates both, plus the `launchd` file.
- **`MakeIcon.swift`** draws the icon in code.
- **`tests/test.sh`** runs the service's logic against a simulated Mac (no password, no real settings touched):

```bash
./tests/test.sh
```

## License

[MIT](LICENSE)
