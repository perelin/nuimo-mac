#!/bin/zsh
# Without Xcode, `swift test` does not find the macro plugin of Swift Testing by itself.
set -euo pipefail
cd "${0:A:h:h}"
plugins=$(xcode-select -p)/usr/lib/swift/host/plugins/testing
if [[ -d "$plugins" ]]; then
    exec swift test -Xswiftc -plugin-path -Xswiftc "$plugins" "$@"
fi
exec swift test "$@"
