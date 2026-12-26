# nuimo-mac

A small native macOS menu-bar app that puts the discontinued Senic Nuimo Control back to
work: turn it for the volume, press it for play/pause, swipe to change tracks or run your
own commands.

It is built to do little in the background: about 13 MB of memory after launch and
around 0.02 % of a CPU core when idle. It has no dependencies and no network access.

Not affiliated with Senic. Tested with one Nuimo (hardware 1.3, firmware 2.5.0) on macOS 27.

## Thanks

This app would not exist without
**[NuimoBar](https://github.com/jeanmichel-png/nuimobar)** by Jean-Michel Massey. It brought
my Nuimo back to life and showed how everything works; the icons here come from it. NuimoBar
does more: a settings window, profiles per app, a focus timer, notifications and hover
gestures. If you want those, use NuimoBar.

The Bluetooth protocol is documented by Senic's own
[nuimo-swift](https://github.com/getsenic/nuimo-swift).

## Install

There is no download, you build it yourself. You need macOS 15 or later and the Command Line
Tools (`xcode-select --install`), not Xcode.

```bash
git clone https://github.com/perelin/nuimo-mac
cd nuimo-mac
scripts/setup-signing.sh   # once: creates a signing certificate in your login keychain
scripts/install.sh         # builds, installs to /Applications and starts the app
```

- macOS asks for **Bluetooth** on the first start.
- Media keys need **Accessibility**: choose "Grant Accessibility Access…" in the menu. Volume,
  mute and commands work without it.
- The certificate is only for this. It lets macOS recognise the app after a rebuild, so that
  you grant Accessibility once and not after every build.

Press the Nuimo once if it is not found. Do not pair it in the Bluetooth settings, and quit
other apps that use it.

## Controls

| Input | Default |
|-------|---------|
| Turn | volume, one full turn is the whole range |
| Press | play / pause |
| Hold | mute |
| Swipe left / right | previous / next track |
| Swipe up / down | nothing |

"Edit Config…" in the menu opens `~/Library/Application Support/nuimo-mac/config.json`,
"Reload Config" applies it. This example moves a desk with swipes and makes the dial slower:

```json
{
  "dialSpeed": 0.5,
  "actions": {
    "swipeUp": { "command": "~/.local/bin/desk stand" },
    "swipeDown": { "command": "~/.local/bin/desk sit" }
  }
}
```

- **Settings:** `dialSpeed`, `holdSeconds`, `commandTimeoutSeconds`, `actions`. What is
  missing keeps its default.
- **Gestures:** `press`, `hold`, `swipeLeft`, `swipeRight`, `swipeUp`, `swipeDown`, `tapLeft`,
  `tapRight`, `tapTop`, `tapBottom`, `edgeHoldLeft`, `edgeHoldRight`, `edgeHoldTop`,
  `edgeHoldBottom`. A swipe can also register as a tap.
- **Actions:** `none`, `playPause`, `nextTrack`, `previousTrack`, `mute` or a `command`, which
  zsh runs. One command runs at a time, gestures during that time are ignored. An exclamation
  mark on the Nuimo means that it failed.
- A file with an error is never overwritten. The menu shows the error, and the last working
  settings stay in effect.

## Good to know about the Nuimo

- **The dial falls asleep.** After some minutes without use it stops responding until you
  touch the surface. "Keep awake" prevents that by sending an invisible picture about every
  20 seconds while the Mac's screen is on. It uses more battery.
- **Hand gestures** above the device are not supported.
- **Old batteries can swell**, especially when always plugged in. Stop using the Nuimo if its
  surface lifts or it gets warm.
- The app records battery, screen and connection changes in `battery.csv` next to the config.
  The file stays on your Mac.

## Development

`scripts/test.sh` runs the tests, which need no Nuimo. [docs/PRD.md](docs/PRD.md) has the
protocol, the requirements and the reasons behind them.

## License

[MIT](LICENSE). Parts come from NuimoBar, also MIT, see [THIRD_PARTY.md](THIRD_PARTY.md).
