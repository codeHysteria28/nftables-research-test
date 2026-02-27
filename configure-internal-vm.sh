#!/bin/bash
# ============================================================
# Internal VM — Network Configuration
# Run as root on the Internal VM (Protected Client/Server)
# ============================================================
set -e

echo "[*] Configuring Internal VM networking..."

INT_IF="eth0"  # Internal Network (intnet)

cat > /etc/network/interfaces.d/int-net <<EOF
auto ${INT_IF}
iface ${INT_IF} inet static
    address 10.0.0.10
    netmask 255.255.255.0
    gateway 10.0.0.1
EOF

ifup ${INT_IF} 2>/dev/null || {
    ip addr add 10.0.0.10/24 dev ${INT_IF}
    ip link set ${INT_IF} up
    ip route add default via 10.0.0.1
}

# Install and configure services
echo "[*] Installing required packages..."
apt-get update -qq
apt-get install -y -qq apache2 openssh-server iperf3 tcpdump curl

# Start web server
systemctl enable apache2
systemctl start apache2

# Create a test page
echo "<h1>Internal Server - NFTables Testbed</h1><p>If you see this, the connection succeeded.</p>" > /var/www/html/index.html

# Start SSH
systemctl enable ssh
systemctl start ssh

echo "[+] Internal VM configured."
echo "    Interface: ${INT_IF} = 10.0.0.10"
echo "    Gateway: 10.0.0.1 (Firewall)"
echo "    Services: Apache2 (80), SSH (22)"
