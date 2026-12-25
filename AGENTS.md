# nuimo-mac

Native macOS menu-bar app for the Senic Nuimo Control. Milestone 1 (skeleton,
signing) is in progress; there is no connection code yet.
**Read [docs/PRD.md](docs/PRD.md) first**: scope, protocol, milestones, acceptance.

## Rules

- Events, not polling. The keep-awake timer is the only recurring timer.
- No third-party packages, no SwiftUI, no network access.
- **Swipes up and down move a real desk.** Test with a stub script.
- **Never write to BLE characteristic `F29B152A-…`** (reboots into firmware-update mode).
- Facts marked [assumed] in the PRD need a check before you build on them.
- Run tests with `scripts/test.sh`. Plain `swift test` fails here without Xcode.
- Build with `scripts/build.sh`, install and restart with `scripts/install.sh`. Never start
  the bare binary for permission tests, it would use the terminal's grants.
- The signing certificate comes from `scripts/setup-signing.sh`, which the owner runs. Do not
  recreate or delete it: that costs the Accessibility grant.
- The Nuimo accepts one connection. Quit NuimoBar before testing on the device, and start
  it again afterwards.
