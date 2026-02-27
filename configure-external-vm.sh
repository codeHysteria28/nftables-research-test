#!/bin/bash
# ============================================================
# External VM — Network Configuration
# Run as root on the External VM (Attacker)
# ============================================================
set -e

echo "[*] Configuring External VM networking..."

EXT_IF="eth0"  # Host-Only adapter (vboxnet0)

cat > /etc/network/interfaces.d/ext-net <<EOF
auto ${EXT_IF}
iface ${EXT_IF} inet static
    address 192.168.56.10
    netmask 255.255.255.0
    gateway 192.168.56.1
EOF

ifup ${EXT_IF} 2>/dev/null || {
    ip addr add 192.168.56.10/24 dev ${EXT_IF}
    ip link set ${EXT_IF} up
    ip route add default via 192.168.56.1
}

# Install required tools
echo "[*] Installing required packages..."
apt-get update -qq
apt-get install -y -qq hping3 nmap curl iperf3 tcpdump apache2-utils netcat-openbsd

echo "[+] External VM configured."
echo "    Interface: ${EXT_IF} = 192.168.56.10"
echo "    Gateway: 192.168.56.1 (Firewall)"
