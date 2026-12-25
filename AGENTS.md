# nuimo-mac

Native macOS menu-bar app for the Senic Nuimo Control. Nothing is implemented yet.
**Read [docs/PRD.md](docs/PRD.md) first**: scope, protocol, milestones, acceptance.

## Rules

- Events, not polling. The keep-awake timer is the only recurring timer.
- No third-party packages, no SwiftUI, no network access.
- **Swipes up and down move a real desk.** Test with a stub script.
- **Never write to BLE characteristic `F29B152A-…`** (reboots into firmware-update mode).
- Facts marked [assumed] in the PRD need a check before you build on them.
- Without Xcode, plain `swift test` fails here. The working call is in PRD section 7.
- The Nuimo accepts one connection. Quit NuimoBar before testing on the device, and start
  it again afterwards.
