#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

export MKZO2_PASSWORD_FILE="$PWD/.virtualbox/guest-password.txt"
export SSH_ASKPASS="$PWD/.virtualbox/askpass.sh"
export SSH_ASKPASS_REQUIRE=force
cat > "$SSH_ASKPASS" <<'EOF'
#!/bin/bash
cat "$MKZO2_PASSWORD_FILE"
EOF
chmod 700 "$SSH_ASKPASS"
password=$(cat "$MKZO2_PASSWORD_FILE")
options=(-o ConnectTimeout=5 -o StrictHostKeyChecking=accept-new -o "UserKnownHostsFile=$PWD/.virtualbox/known_hosts" -o NumberOfPasswordPrompts=1)

provision() {
    local side=$1 port=$2
    local host=labadmin@127.0.0.1
    ssh "${options[@]}" -p "$port" "$host" "mkdir -p mkzo2/keys/$side && chmod 700 mkzo2/keys/$side"
    scp "${options[@]}" -P "$port" install-asterisk.sh deploy-guest.sh logger.conf verify-call.sh verify-rejections.sh "$host:mkzo2/"
    scp "${options[@]}" -P "$port" -r "pbx-$side" "$host:mkzo2/"
    scp "${options[@]}" -P "$port" "keys/$side/"{ca.crt,pbx.crt,pbx.key} "$host:mkzo2/keys/$side/"
    printf '%s\n' "$password" | ssh "${options[@]}" -p "$port" "$host" \
      "sudo -S -p '' bash -ec 'cd mkzo2; if ! test -f /usr/lib/asterisk/modules/res_srtp.so || ! test -f /etc/asterisk/asterisk.conf; then bash install-asterisk.sh; fi; bash deploy-guest.sh $side; for i in \$(seq 30); do if asterisk -rx \"pjsip show transports\" 2>/dev/null | grep trunk-tls; then asterisk -rx \"module show like res_srtp\"; exit; fi; sleep 1; done; journalctl -u mkzo2-asterisk -n 40 --no-pager; exit 1'"
}

case "${1:-}" in
    a) port=2221 ;;
    b) port=2222 ;;
    *) echo 'Usage: bash provision-vms.sh a|b' >&2; exit 2 ;;
esac
case "${2:-install}" in
    install) provision "$1" "$port" ;;
    verify)
        scp "${options[@]}" -P "$port" verify-call.sh labadmin@127.0.0.1:mkzo2/
        printf '%s\n' "$password" | ssh "${options[@]}" -p "$port" labadmin@127.0.0.1 \
            "sudo -S -p '' bash mkzo2/verify-call.sh $1"
        ;;
    reject)
        if [[ $1 != a ]]; then echo 'Run rejection checks from PBX A.' >&2; exit 2; fi
        scp "${options[@]}" -P "$port" verify-rejections.sh labadmin@127.0.0.1:mkzo2/
        printf '%s\n' "$password" | ssh "${options[@]}" -p "$port" labadmin@127.0.0.1 \
            "sudo -S -p '' bash mkzo2/verify-rejections.sh"
        ;;
    *) echo 'Usage: bash provision-vms.sh a|b [install|verify|reject]' >&2; exit 2 ;;
esac
