#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

side=${1:-}
case "$side" in
  a) address=192.168.56.11 ;;
  b) address=192.168.56.12 ;;
  *) echo "Usage: sudo bash deploy-guest.sh a|b HOST_ONLY_INTERFACE" >&2; exit 2 ;;
esac
iface=${2:-enp0s8}
ip link show "$iface" >/dev/null
test -f "keys/$side/pbx.key"
id asterisk >/dev/null 2>&1 || useradd --system --no-create-home --shell /usr/sbin/nologin asterisk
install -d -m 750 -o root -g asterisk /etc/asterisk/keys
install -m 640 -o root -g asterisk "keys/$side/"{ca.crt,pbx.crt,pbx.key} /etc/asterisk/keys/
install -m 644 "pbx-$side/"{pjsip,extensions,rtp}.conf /etc/asterisk/
install -m 644 logger.conf /etc/asterisk/logger.conf
for dir in /var/lib/asterisk /var/log/asterisk /var/spool/asterisk; do
    install -d -o asterisk -g asterisk "$dir"
    chown -R asterisk:asterisk "$dir"
done
if ! grep -q '^# MKZO2 lab PBXs$' /etc/hosts; then
    printf '\n# MKZO2 lab PBXs\n192.168.56.11 pbx-a.lab\n192.168.56.12 pbx-b.lab\n' >> /etc/hosts
fi
if systemctl is-active --quiet NetworkManager; then
    install -d /etc/NetworkManager/conf.d
    printf '[device-mkzo2-hostonly]\nmatch-device=interface-name:%s\nmanaged=0\n' "$iface" \
      > /etc/NetworkManager/conf.d/90-mkzo2-hostonly.conf
    nmcli general reload conf
    nmcli device set "$iface" managed no
fi

cat > /etc/systemd/system/mkzo2-hostonly.service <<EOF
[Unit]
Description=MKZO2 host-only network
BindsTo=sys-subsystem-net-devices-${iface}.device
After=sys-subsystem-net-devices-${iface}.device
Before=mkzo2-asterisk.service

[Service]
Type=oneshot
ExecStart=/usr/sbin/ip link set dev $iface up
ExecStart=/usr/sbin/ip -4 address flush dev $iface scope global
ExecStart=/usr/sbin/ip address replace $address/24 dev $iface
RemainAfterExit=yes

[Install]
WantedBy=multi-user.target
EOF
cat > /etc/systemd/system/mkzo2-asterisk.service <<'EOF'
[Unit]
Description=MKZO2 Asterisk PBX
Requires=mkzo2-hostonly.service
After=mkzo2-hostonly.service

[Service]
Type=simple
User=asterisk
Group=asterisk
RuntimeDirectory=asterisk
ExecStart=/usr/sbin/asterisk -f -C /etc/asterisk/asterisk.conf
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF
systemctl daemon-reload
systemctl enable mkzo2-hostonly.service
systemctl restart mkzo2-hostonly.service
systemctl enable mkzo2-asterisk.service
systemctl restart mkzo2-asterisk.service
