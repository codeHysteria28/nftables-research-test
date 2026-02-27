#!/bin/bash
# ============================================================
# Firewall VM — Network Configuration
# Run as root on the Firewall VM
# ============================================================
set -e

echo "[*] Configuring Firewall VM networking..."

# Identify interfaces (adjust if your interface names differ)
EXT_IF="eth0"   # Host-Only adapter (vboxnet0) — external side
INT_IF="eth1"   # Internal Network (intnet) — internal side

# Configure external interface
cat > /etc/network/interfaces.d/ext-net <<EOF
auto ${EXT_IF}
iface ${EXT_IF} inet static
    address 192.168.56.1
    netmask 255.255.255.0
EOF

# Configure internal interface
cat > /etc/network/interfaces.d/int-net <<EOF
auto ${INT_IF}
iface ${INT_IF} inet static
    address 10.0.0.1
    netmask 255.255.255.0
EOF

# Enable IP forwarding (persistent)
echo "net.ipv4.ip_forward = 1" > /etc/sysctl.d/99-forwarding.conf
sysctl -w net.ipv4.ip_forward=1

# Bring interfaces up
ifup ${EXT_IF} 2>/dev/null || ip addr add 192.168.56.1/24 dev ${EXT_IF} && ip link set ${EXT_IF} up
ifup ${INT_IF} 2>/dev/null || ip addr add 10.0.0.1/24 dev ${INT_IF} && ip link set ${INT_IF} up

# Install required packages
echo "[*] Installing required packages..."
apt-get update -qq
apt-get install -y -qq nftables conntrack ulogd2 tcpdump squid suricata iperf3

# Enable nftables service
systemctl enable nftables
systemctl start nftables

echo "[+] Firewall VM configured."
echo "    External: ${EXT_IF} = 192.168.56.1"
echo "    Internal: ${INT_IF} = 10.0.0.1"
echo "    IP forwarding: enabled"
