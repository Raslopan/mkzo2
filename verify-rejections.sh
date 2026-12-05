#!/bin/bash
set -euo pipefail

# Run on PBX A after baseline calls have passed in both directions.
peer=pbx-b.lab
peer_ip=192.168.56.12
keys=/etc/asterisk/keys
config=/etc/asterisk/pjsip.conf
log=/var/log/asterisk/full
output=$(mktemp -d)
changed=no
cleanup() {
    if [[ $changed == yes ]]; then
        cp -p "$output/original.conf" "$config"
        asterisk -rx 'pjsip reload' >/dev/null || true
    fi
    asterisk -rx 'pjsip set logger off' >/dev/null || true
}
trap cleanup EXIT
trap 'exit 130' INT
trap 'exit 143' TERM HUP

echo "Test evidence directory: $output"
openssl s_client -brief -tls1_2 -connect "$peer:5061" -servername "$peer" \
    -verify_ip "$peer_ip" -verify_return_error -CAfile "$keys/ca.crt" \
    -cert "$keys/pbx.crt" -key "$keys/pbx.key" </dev/null >"$output/trusted.txt" 2>&1
grep -E 'Protocol version|Verification' "$output/trusted.txt"

if openssl s_client -brief -tls1_2 -connect "$peer:5061" -servername "$peer" \
    -verify_ip "$peer_ip" -verify_return_error -CAfile "$keys/ca.crt" \
    </dev/null >"$output/no-client-cert.txt" 2>&1; then
    echo 'Unexpectedly accepted a TLS client without a certificate' >&2
    exit 1
fi
grep -Ei 'handshake failure|certificate required|bad certificate' "$output/no-client-cert.txt"

openssl req -x509 -newkey rsa:2048 -nodes -days 1 -subj '/CN=Unrelated lab CA' \
    -keyout "$output/unrelated.key" -out "$output/unrelated.crt" >"$output/ca-generation.log" 2>&1
if openssl s_client -brief -tls1_2 -connect "$peer:5061" -servername "$peer" \
    -verify_ip "$peer_ip" -verify_return_error -CAfile "$output/unrelated.crt" \
    -cert "$keys/pbx.crt" -key "$keys/pbx.key" </dev/null >"$output/untrusted.txt" 2>&1; then
    echo 'Unexpectedly accepted a certificate issued by an untrusted CA' >&2
    exit 1
fi
grep -Ei 'certificate verify failed|unable to get local issuer' "$output/untrusted.txt"

cp -p "$config" "$output/original.conf"
changed=yes
sed -i 's/^media_encryption=sdes$/media_encryption=no/' "$config"
asterisk -rx 'pjsip reload'
sleep 2
start_line=$(( $(wc -l < "$log") + 1 ))
asterisk -rx 'core set verbose 4' >/dev/null
asterisk -rx 'pjsip set logger on' >/dev/null
asterisk -rx 'channel originate Local/2001@lab-out/n extension tone@lab-source'
sleep 5
tail -n "+$start_line" "$log" |
    sed -E 's/inline:[^[:space:]]+/inline:[REDACTED]/g' >"$output/rtp-rejected.txt"
grep 'm=audio .*RTP/AVP' "$output/rtp-rejected.txt"
grep 'SIP/2.0 488' "$output/rtp-rejected.txt"
cleanup
changed=no
bash "$(dirname "$0")/verify-call.sh" a
