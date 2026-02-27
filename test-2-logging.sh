#!/bin/bash
# ============================================================
# TEST 1: Logging & Traffic Monitoring
# Run from: EXTERNAL container (generate traffic)
# Verify on: FIREWALL container (check logs)
# ============================================================
# Tests:
#   2a: Verify dropped packets are logged with prefix
#   2b: Verify log contains correct metadata (IP, port, protocol)
#   2c: Count logged events vs actual events
# ============================================================

INTERNAL="172.30.0.10"
FIREWALL="172.20.0.1"
RESULTS="/opt/tests/results"
mkdir -p "$RESULTS"

echo "========================================"
echo " TEST 2: Logging & Traffic Monitoring"
echo "========================================"
echo ""

echo "[!] PREPARATION: On FIREWALL, start monitoring logs:"
echo "    docker exec firewall bash -c 'dmesg -w | grep NFT &'"
echo "    or: docker exec firewall tail -f /var/log/syslog | grep NFT"
echo ""

# --- Test 2a: Generate traffic that will be DROPPED (and logged) ---
echo "[*] Test 2a: Sending traffic to blocked ports (should be logged)..."
echo "    Sending to port 23 (telnet)..."
timeout 3 bash -c "echo '' | nc -w 2 $INTERNAL 23" 2>/dev/null
echo "    Sending to port 3306 (MySQL)..."
timeout 3 bash -c "echo '' | nc -w 2 $INTERNAL 3306" 2>/dev/null
echo "    Sending to port 8443..."
timeout 3 bash -c "echo '' | nc -w 2 $INTERNAL 8443" 2>/dev/null
echo "    Sending UDP to port 53 (DNS)..."
timeout 3 bash -c "echo 'test' | nc -u -w 2 $INTERNAL 53" 2>/dev/null
echo ""

echo "    Expected log entries on FIREWALL:"
echo '    NFT-FORWARD-DROP: IN=eth0 OUT=eth1 SRC=172.20.0.10 DST=172.30.0.10 ... DPT=23'
echo '    NFT-FORWARD-DROP: IN=eth0 OUT=eth1 SRC=172.20.0.10 DST=172.30.0.10 ... DPT=3306'
echo '    NFT-FORWARD-DROP: IN=eth0 OUT=eth1 SRC=172.20.0.10 DST=172.30.0.10 ... DPT=8443'
echo ""

# --- Test 2b: Generate traffic that will be ACCEPTED ---
echo "[*] Test 2b: Sending traffic to allowed port 80 (should NOT be logged as drop)..."
curl -s --connect-timeout 2 http://$INTERNAL/ > /dev/null 2>&1
echo "    HTTP request sent. This should NOT appear in NFT-DROP logs."
echo ""

# --- Test 2c: Port scan to generate multiple log entries ---
echo "[*] Test 2c: Running port scan (generates many logged drops)..."
nmap -sS -Pn -p 1-100 $INTERNAL 2>/dev/null | tail -2
echo ""

echo "========================================"
echo " VERIFY ON FIREWALL CONTAINER:"
echo "========================================"
echo ""
echo "  1. Count logged drops:"
echo "     dmesg | grep 'NFT-FORWARD-DROP' | wc -l"
echo ""
echo "  2. View log entries with details:"
echo "     dmesg | grep 'NFT-FORWARD-DROP' | tail -20"
echo ""
echo "  3. Compare log count vs nft counter:"
echo "     nft list counter inet filter cnt_forward_drop"
echo ""
echo "  4. Verify log entries contain correct metadata:"
echo "     dmesg | grep 'NFT-FORWARD-DROP' | head -2"
echo "     (Should show: IN, OUT, SRC, DST, PROTO, SPT, DPT)"
echo ""

echo "[+] Test 2 complete."
