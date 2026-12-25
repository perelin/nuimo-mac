#!/bin/zsh
# Builds, copies the app to /Applications, restarts it and shows its start line.
set -euo pipefail
cd "${0:A:h:h}"
scripts/build.sh

pkill -x NuimoMac || true
for _ in {1..20}; do pgrep -x NuimoMac >/dev/null || break; sleep 0.25; done
rsync -a --delete build/NuimoMac.app/ /Applications/NuimoMac.app/

# `open`, never the bare binary: a shell child would run with the terminal's permissions.
open /Applications/NuimoMac.app
build=$(plutil -extract CFBundleVersion raw build/NuimoMac.app/Contents/Info.plist)
for _ in {1..10}; do
    sleep 1
    line=$(/usr/bin/log show --last 1m --style compact --predicate 'subsystem == "com.p2lab.nuimo-mac"' 2>/dev/null | grep "started build $build" | tail -1 || true)
    [[ -n "$line" ]] && { echo "${line#*] }"; exit 0; }
done
echo "error: no start line from build $build in the log" >&2
exit 1
