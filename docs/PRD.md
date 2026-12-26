# PRD: nuimo-mac

A small native macOS menu-bar app that turns a Senic Nuimo Control into a controller
for volume, media and a standing desk. It replaces NuimoBar on the owner's MacBook.

- **Status:** M1 done (2026-12-26), M2 is next
- **Owner:** Sebastian (GitHub `perelin`), the only user
- **Working title:** `nuimo-mac`, bundle ID `com.p2lab.nuimo-mac`

Facts below are marked **[verified]** (seen on the owner's device or measured on this
Mac), **[source]** (read in Senic's SDK or NuimoBar's code, not tested here) or
**[assumed]**. Check assumptions before building on them.

## 1. Why

The owner uses the third-party app NuimoBar and likes how it behaves, but not what it
costs [verified, 2026-12-25]:

- 107 minutes of CPU time in 31 hours, about 6 % of a core on average.
- 1.5 GB memory footprint with a peak of 24 GB, while only about 5 MB were in use.

The CPU time comes from one feature the owner does not use: every 0.7 s it walks the
whole Notification Center through Accessibility. The memory probably has the same
origin, which is not proven.

The point of this project is therefore **less**: the few functions in daily use, driven
by events. The language is not the lever. Swift was chosen over Rust because every
interface needed here (CoreBluetooth, AppKit, CoreAudio, media keys) is native to it.

## 2. Goals

| # | Goal | Target | How to measure |
|---|------|--------|----------------|
| G1 | Idle CPU, connected, keep-awake on | < 0.1 % of a core | CPU time difference (`ps -o time=`) over 10 min without input |
| G2 | Memory | < 30 MB physical footprint, growth < 5 MB in 24 h | `vmmap -summary <pid>`, not RSS (RSS counts shared frameworks) |
| G3 | The dial feels immediate | < 20 ms from BLE callback to the volume call at the start of a turn; later values never queue up behind a slow device | debug log, category `volume` |
| G4 | Same behaviour as today | every row in section 4 | owner on the device |
| G5 | Rebuilding does not cost permissions | Accessibility survives two rebuilds in a row | section 8 |

A bare prototype (status item, `CBCentralManager`, one 20 s timer) used 11 MB and no
measurable CPU time in 42 s [verified]. It had no connection, so it shows that G1 and
G2 are realistic, not that they are met.

## 3. Non-goals

- Reading notifications, calendar, focus timer, emoji display.
- A settings window. The mapping is a file.
- Per-app profiles, scrolling and keystroke actions. The config format must not rule
  them out, but nothing is built for them.
- Hand gestures above the device: the sensor sends nothing on the owner's Nuimo, also
  after calibration [verified].
- The macOS volume indicator. It was built and rejected: it lagged behind the dial and
  macOS played its click sound [verified].
- Linux, Home Assistant, several Nuimos, distribution to others, auto-update.

## 4. Behaviour

### Default mapping

| Input | Action | Matrix |
|-------|--------|--------|
| Turn | system volume, one full turn = 0–100 % | level bar |
| Press | play / pause | play/pause icon |
| Hold 0.5 s | mute on / off | mute icon, or level when unmuted |
| Swipe left / right | previous / next track | matching icon |
| Swipe up | `~/.local/bin/desk stand1` | arrow up |
| Swipe down | `~/.local/bin/desk sit` | arrow down |
| Edge taps and holds | nothing | nothing |

Edge taps stay off by default: a swipe can also register as a tap [verified].

### Requirements

**Input**
- R1. Press fires on release if held for less than 0.5 s. Hold fires once at 0.5 s and
  suppresses the press.
- R2. Clockwise is louder. Volume is set directly through CoreAudio on the current
  default output device, and keeps working when that device changes.
- R2a. CoreAudio calls never run on the main thread. On the owner's Thunderbolt dock, setting
  the volume takes about 170 ms, checking for the property 46 ms and reading it 14 ms
  [verified]. One call at a time, and only the newest waiting value is sent. The current
  volume comes from a property listener, not from asking before each step.
- R3. If the output device has no software volume, send volume key events instead.
- R4. Do not accumulate rounding errors: keep the target volume locally during a turn
  and read the real value again after 0.5 s without movement.

**Matrix**
- R5. At most one frame every 60 ms; if frames arrive faster, the newest wins.
- R6. Level frames always use the fade flag. Without it the display flickers with every
  frame. The owner compared four variants on the device and chose "all frames, with
  fade" over sending changed frames only [verified].

**Keep awake**
- R7. While connected, send a blank frame 20 s after the last write. Without LED traffic
  the Nuimo stops reporting the dial after a while (seen after about 10 minutes), although
  it stays connected and swipes still work [verified].
- R7a. Only while the Mac's screen is on. When it turns on again, send a frame at once: an LED
  frame wakes a dial that has stopped responding, turning it does not [verified on
  2026-12-26 with a visible picture after 46 minutes of rest; whether a blank frame wakes it
  too is still to be confirmed].
- R8. Never cut off a picture that is still being shown.
- R9. On by default, can be switched off in the menu. It costs battery, and the Nuimo
  does not report whether it is plugged in [verified].
- R10. App Nap must not stretch the interval beyond 25 s. The Mac must still be able to
  sleep.

**Connection**
- R11. Connect by itself after launch, after the Mac wakes and when the Nuimo comes back.
  Do not poll: use a pending CoreBluetooth connection, which has no timeout.
- R12. Remember the peripheral identifier and try it first, so that a reconnect does not
  need a scan. NuimoBar needs about 10 s after launch today [verified].
- R13. Without a connection the Nuimo falls asleep and may need a press before it can be
  found [verified]. The menu says so: "Searching. Press the Nuimo once."

**Desk**
- R14. Only one desk command at a time; further desk gestures are ignored while one is
  running. NuimoBar starts two processes for two quick swipes [verified].
  This does not explain why moves to 0.991 m sometimes stop early: 0.902 m on 2026-12-24
  and 0.910 m on 2026-12-26, the second with a single command [verified]. The `idasen`
  library gives up when the desk stalls, and `desk` still exits with 0. The cause is open.
- R15. A command that runs longer than 60 s is terminated and logged.
- R16. Command failures show an error icon on the matrix and are logged.

**Menu**
- R17. Status and battery, Keep awake (checkbox), Open at login (checkbox), Edit config,
  Reload config, Quit. If Accessibility is missing: one entry to grant it.
- R18. Accessibility is checked when the menu opens and when a media key is sent, not on
  a timer. Volume, mute and desk work without it.

**Config**
- R19. JSON at `~/Library/Application Support/nuimo-mac/config.json`, decoded with
  Foundation. Missing fields get defaults.
- R20. **An unreadable file is never overwritten.** Keep the last good config, or the
  built-in defaults at launch, and show the error with its location in the menu. NuimoBar
  replaces such a file with its defaults [verified].

**Privacy and safety**
- R21. No network access and no analytics. Accessibility is used only to post media keys.
- R22. Never write to characteristic `F29B152A-…`: it reboots the Nuimo into
  firmware-update mode [source]. Do not define a constant for it, only a comment.

## 5. Nuimo protocol

The Nuimo advertises as `Nuimo`. It does not advertise its own services, only battery and
device information, so match by name [verified]. No pairing. One connection at a time.
Owner's device: hardware 1.3, firmware 2.5.0.

| What | Characteristic | Format |
|------|----------------|--------|
| Battery | `2A19` | read/notify, percent |
| LED matrix | `F29B1524-CB19-40F3-BE5C-7241ECB82FD1` | write, 13 bytes |
| Touch | `F29B1527-CB19-40F3-BE5C-7241ECB82FD2` | notify, 1 byte |
| Dial | `F29B1528-…FD2` | notify, signed 16-bit little endian, about 2650 per turn |
| Button | `F29B1529-…FD2` | notify, 1 = down, 0 = up |
| Hand sensor | `F29B1526-…FD2` | not used |
| Heartbeat | `F29B152B-…FD2` | purpose undocumented, not used |

- **Touch codes:** 0–3 swipe left, right, up, down; 4–7 tap left, right, top, bottom;
  8–11 hold left, right, top, bottom. Seen on the device: 0, 1, 2, 3, 5 and 9; the rest
  is [source].
- **Subscribe, never read** touch, dial and button. A read returns 0, which looks like a
  swipe left [verified: the read returns 0].
- **LED frame:** bytes 0–10 hold 81 pixels, row by row from the top left, lowest bit
  first. Byte 10 bit 4 is the fade flag. Byte 11 is brightness 0–255. Byte 12 is the
  display time in 0.1 s, so at most 25.5 s.
- After connecting, the Nuimo plays its own animation. Wait 2 s before the first frame.

## 6. Architecture

Swift 6, Swift Package Manager, AppKit, macOS 15 or later, no third-party packages.

- **`NuimoCore`** (library, no AppKit or CoreBluetooth): decoding, press/hold logic, frame
  encoding, frame queue, keep-awake decision, volume target, config. Time is passed in, so
  tests need no waiting.
- **`NuimoMac`** (executable): CoreBluetooth, CoreAudio, media keys, processes, menu.

`Info.plist` needs `NSBluetoothAlwaysUsageDescription` (without it macOS ends a bundled app
at its first Bluetooth call) and `LSUIElement` (no Dock icon).

Rules:
- Events instead of polling. The keep-awake timer is the only recurring timer, and it runs
  only while connected. Give it a tolerance.
- Log with `os.Logger`. The only file is `battery.csv` next to the config: battery, screen and
  connection changes, to judge the battery over days. Dial movement only at debug level.
- NuimoBar is MIT licensed and may be used as a source, for example for the icons in
  `LEDMatrix.swift`. Keep its copyright notice in `THIRD_PARTY.md`. Reviewed source:
  <https://github.com/perelin/nuimobar>, branch `local/patches` (clone on the MacBook:
  `~/code/third-party/nuimobar`).

## 7. Build environment

This Mac has the Command Line Tools but no Xcode [verified, Swift 6.4]:

- Plain `swift test` fails with a missing `TestingMacros` plugin. It works with
  `SDKROOT=/Library/Developer/CommandLineTools/SDKs/MacOSX26.5.sdk swift test` or, on the
  current SDK, with `-Xswiftc -plugin-path -Xswiftc
  /Library/Developer/CommandLineTools/usr/lib/swift/host/plugins/testing`. Put this into
  a script instead of relying on memory.
- Use Swift Testing (`import Testing`).
- Avoid SwiftUI. It is not needed, and its macros need Xcode with the newest SDK [source].

`scripts/build.sh` creates and signs the `.app`; `scripts/install.sh` copies it to
`/Applications` and restarts it.

## 8. Signing

NuimoBar is signed ad hoc, and its build script says macOS asks for permissions again after
every rebuild [source]. The owner had to grant Accessibility again after each one so far;
the old grant was also reset by hand each time, so this proves nothing by itself.

- Sign with a self-signed code-signing certificate in the login keychain. The owner creates
  it once per Mac with `scripts/setup-signing.sh`. It does not have to be trusted: `codesign`
  accepts it, and two different binaries got the same designated requirement (identifier
  plus certificate), which is what macOS compares [verified in a temporary keychain].
- The build **fails** if the certificate is missing. No silent fallback to ad hoc.
- Permission tests count only for the installed app, started with `open`. A binary started
  from a shell uses the terminal's permissions and hides problems.
- macOS keeps the grant with such a certificate: after one grant, two rebuilds with
  different code hashes both started with "accessibility granted" [verified, 2026-12-26].

## 9. Milestones

| M | Content | Done when |
|---|---------|-----------|
| M1 (done) | Package, scripts, signing, empty menu-bar app | tests run; Accessibility survives two rebuilds (G5) |
| M2 | Connection, battery, dial → volume, matrix, keep awake | the owner finds the dial and the display as good as in NuimoBar |
| M3 | Press, hold, swipes, media keys, desk, config file | every row in section 4 works on the device |
| M4 | Reconnect after sleep, Open at login, measurements | G1–G3 are met with recorded numbers |
| M5 | Switch-over | 48 h of daily use without NuimoBar, G2 checked again |

## 10. Tests

**Automated** (`NuimoCore`, no hardware):
- every touch code, dial values with both signs, unknown codes, empty data
- press and hold on both sides of 0.5 s
- frame bytes compared with fixed examples, including fade, brightness and 25.5 s
- frame queue: rate limit, newest wins, the last frame is always sent
- keep awake: 20 s after the last write, not during a shown picture, not while disconnected
- config: missing fields, broken file stays untouched byte for byte
- desk: the second command is ignored while the first runs, timeout (with a stub script)

**On the device, by the owner:**
- fast and slow turning: display calm, volume immediate
- the dial reacts after 15 min without touch. Done on 2026-12-26: it still worked after
  78 minutes [verified]
- reconnect after sleep, after leaving the range, after restarting the app
- switching between speakers and headphones

**Safety while testing:** swipes up and down move a real desk. Agents use a stub script
instead of `desk` and never start a desk move without announcing it.

## 11. Switch-over and rollback

- The Nuimo accepts one connection, so NuimoBar must be quit while nuimo-mac is tested.
- For M5: turn off "Open at Login" in NuimoBar and quit it, but keep it installed until the
  48 hours are over. Rollback is the reverse.
- Afterwards update `~/agents/home/nuimo/`, the operational documentation.

## 12. Open questions

None of these blocks M1 or M2.

1. Should a swipe during a desk move stop the desk instead of being ignored? That needs a
   test whether the desk stops safely when `desk` is terminated.
2. Should turning while pressed get its own function later?
3. Is one full turn for 0–100 % the right speed? It is a config value in any case.
