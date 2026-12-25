# Sourced by the other scripts.
SIGNING_NAME="p2lab Local Signing"

# Prints the certificate hash, or nothing. The certificate is self-signed, so it is never
# listed as "valid"; codesign accepts it anyway.
signing_hash() {
    security find-identity -p codesigning | awk -v name="\"$SIGNING_NAME\"" 'index($0, name) { print $2; exit }'
}
