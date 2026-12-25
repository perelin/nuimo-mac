#!/bin/zsh
# Creates the self-signed code-signing certificate in the login keychain. Run once per Mac.
# macOS ties the Accessibility grant to this certificate, so a new one costs a new grant.
set -euo pipefail
source "${0:A:h}/signing-identity.sh"

if [[ -n "$(signing_hash)" ]]; then
    echo "'$SIGNING_NAME' already exists: $(signing_hash)"
    exit 0
fi

dir=$(mktemp -d)
trap 'rm -rf "$dir"' EXIT
cat > "$dir/cert.cnf" <<CNF
[req]
distinguished_name = dn
x509_extensions = ext
prompt = no
[dn]
CN = $SIGNING_NAME
[ext]
basicConstraints = critical,CA:false
keyUsage = critical,digitalSignature
extendedKeyUsage = critical,codeSigning
CNF
pass=$(/usr/bin/openssl rand -hex 16)
/usr/bin/openssl req -x509 -newkey rsa:2048 -nodes -days 7300 -config "$dir/cert.cnf" \
    -keyout "$dir/key.pem" -out "$dir/cert.pem" 2>/dev/null
/usr/bin/openssl pkcs12 -export -inkey "$dir/key.pem" -in "$dir/cert.pem" \
    -name "$SIGNING_NAME" -passout "pass:$pass" -out "$dir/identity.p12"
# Only codesign may use the key without asking.
security import "$dir/identity.p12" -k "$HOME/Library/Keychains/login.keychain-db" -P "$pass" -T /usr/bin/codesign

echo "Created '$SIGNING_NAME': $(signing_hash)"
echo "The first build may ask for your login password. Choose \"Always Allow\"."
