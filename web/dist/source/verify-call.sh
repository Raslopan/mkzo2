#!/bin/bash
set -euo pipefail

case "${1:-}" in
    a) target=2001; peer=192.168.56.12 ;;
    b) target=1001; peer=192.168.56.11 ;;
    *) echo 'Usage: sudo bash verify-call.sh a|b [host-only-interface]' >&2; exit 2 ;;
esac
iface=${2:-enp0s8}
capture=$(mktemp -d)
capture_pid=
cleanup() {
    asterisk -rx 'pjsip set logger off' >/dev/null || true
    if [[ -n $capture_pid ]]; then kill -INT "$capture_pid" 2>/dev/null || true; fi
}
trap cleanup EXIT

echo "Test evidence directory: $capture"
asterisk -V
asterisk -rx 'pjsip show transports'
asterisk -rx 'module show like res_srtp'
systemctl restart mkzo2-asterisk
for ((i=0;i<30;i++)); do
    if asterisk -rx 'pjsip show transports' 2>/dev/null | sed -n '/trunk-tls/p' | grep -q trunk-tls; then break; fi
    sleep 1
done
log=/var/log/asterisk/full
start_line=$(( $(wc -l < "$log") + 1 ))
asterisk -rx 'core set verbose 4' >/dev/null
asterisk -rx 'pjsip set logger on' >/dev/null
tcpdump -ni "$iface" -s 0 -U -Z root -w "$capture/trunk.pcap" \
    "host $peer and (tcp port 5061 or udp portrange 10000-10100)" >"$capture/tcpdump.log" 2>&1 &
capture_pid=$!
sleep 1
kill -0 "$capture_pid"
asterisk -rx "channel originate Local/$target@lab-out/n extension tone@lab-source"
sleep 3
asterisk -rx 'core show channels' | tee "$capture/channels.txt"
sleep 9
kill -INT "$capture_pid"
wait "$capture_pid"
capture_pid=
asterisk -rx 'pjsip set logger off' >/dev/null
tail -n "+$start_line" "$log" |
    sed -E 's/inline:[^[:space:]]+/inline:[REDACTED]/g' >"$capture/sip-redacted.txt"
grep -E 'SIP/2.0 200 OK|m=audio .*RTP/SAVP|a=crypto:' "$capture/sip-redacted.txt" || true
tcpdump -nnr "$capture/trunk.pcap" "udp and src host $peer" 2>/dev/null | wc -l | awk '{print "UDP from peer: " $1}'
tcpdump -nnr "$capture/trunk.pcap" "udp and dst host $peer" 2>/dev/null | wc -l | awk '{print "UDP to peer: " $1}'
grep -q 'PJSIP/trunk-' "$capture/channels.txt"
grep -q 'SIP/2.0 200 OK' "$capture/sip-redacted.txt"
test "$(grep -c 'm=audio .*RTP/SAVP' "$capture/sip-redacted.txt")" -ge 2
test "$(grep -c 'a=crypto:' "$capture/sip-redacted.txt")" -ge 2
test "$(tcpdump -nnr "$capture/trunk.pcap" "udp and src host $peer" 2>/dev/null | wc -l)" -gt 0
test "$(tcpdump -nnr "$capture/trunk.pcap" "udp and dst host $peer" 2>/dev/null | wc -l)" -gt 0
