# nuimo-mac

Small native macOS menu-bar app that turns a Senic Nuimo Control into a controller for
volume, media and a standing desk. In development, see [docs/PRD.md](docs/PRD.md).

```bash
scripts/setup-signing.sh   # once per Mac: creates the signing certificate
scripts/test.sh
scripts/install.sh         # builds, signs, installs to /Applications, restarts
```

Needs the Command Line Tools, not Xcode. Not affiliated with Senic.
