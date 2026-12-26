# nuimo-mac

Native macOS menu-bar app for the Senic Nuimo Control. Usage is in [README.md](README.md),
requirements, protocol and measurements are in [docs/PRD.md](docs/PRD.md).

## Rules

- Events, not polling. The keep-awake timer is the only recurring timer.
- No third-party packages, no SwiftUI, no network access.
- CoreAudio calls never run on the main thread; USB docks take over 100 ms to answer.
- **Never write to BLE characteristic `F29B152A-…`** (reboots into firmware-update mode).
- **Commands in the config can move real things**, such as a desk. Test with a stub script.
- Facts marked [assumed] in the PRD need a check before you build on them.
- Run tests with `scripts/test.sh`. Plain `swift test` fails without Xcode.
- Build with `scripts/build.sh`, install and restart with `scripts/install.sh`. Never start
  the bare binary for permission tests, it would use the terminal's grants.
- The signing certificate comes from `scripts/setup-signing.sh`. Do not recreate or delete
  it: that costs the Accessibility grant.
