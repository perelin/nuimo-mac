#!/bin/zsh
# Builds and signs build/NuimoMac.app.
set -euo pipefail
cd "${0:A:h:h}"
source scripts/signing-identity.sh

hash=$(signing_hash)
if [[ -z "$hash" ]]; then
    echo "error: certificate '$SIGNING_NAME' is missing, run scripts/setup-signing.sh first." >&2
    echo "       No ad-hoc fallback: it would cost the Accessibility grant on every build." >&2
    exit 1
fi

swift build -c release --product NuimoMac
bin=$(swift build -c release --show-bin-path)/NuimoMac

app=build/NuimoMac.app
rm -rf "$app"
mkdir -p "$app/Contents/MacOS"
cp "$bin" "$app/Contents/MacOS/NuimoMac"
cp Resources/Info.plist "$app/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$(date +%Y%m%d.%H%M%S)" "$app/Contents/Info.plist"
codesign --force --sign "$hash" "$app"
codesign --verify --strict "$app"
echo "Built $app"
