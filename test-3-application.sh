#!/bin/bash
# ============================================================
# TEST 3: Application-Layer Filtering
# Run from: FIREWALL and INTERNAL containers
# ============================================================
# Tests:
#   3a: Owner-based filtering (meta skuid)
#   3b: Port-based application control
#   3c: Service availability check
# ============================================================

INTERNAL="172.30.0.10"
FIREWALL_EXT="172.20.0.1"
EXTERNAL="172.20.0.10"
RESULTS="/opt/tests/results"
mkdir -p "$RESULTS"

echo "========================================"
echo " TEST 2: Application-Layer Filtering"
echo "========================================"
echo ""

echo "============================================"
echo " Test 3a: Owner-Based Filtering (meta skuid)"
echo "============================================"
echo ""
echo " This test restricts which LOCAL users on the firewall can make outbound HTTP."
echo " Run these commands ON THE FIREWALL container:"
echo ""
echo " Step 1: Add owner-based rule (only www-data can do outbound HTTP):"
echo '   nft add rule inet filter output tcp dport 80 meta skuid != "www-data" counter drop'
echo ""
echo " Step 2: Test as root (should FAIL):"
echo "   curl -s --connect-timeout 5 http://$INTERNAL/"
echo "   Expected: Connection blocked (root is not www-data)"
echo ""
echo " Step 3: Test as www-data (should PASS):"
echo '   su -s /bin/bash -c "curl -s --connect-timeout 5 http://'"$INTERNAL"'/" www-data'
echo "   Expected: Returns web page"
echo ""
echo " Step 4: Remove the test rule after:"
echo "   nft flush chain inet filter output"
echo '   nft add chain inet filter output { type filter hook output priority 0; policy accept; }'
echo ""

echo "============================================"
echo " Test 3b: Port-Based Application Control"
echo "============================================"
echo ""
echo " Block specific application ports from Internal → External."
echo " Run these commands ON THE FIREWALL container:"
echo ""
echo " Step 1: Block DNS (53), FTP (21), and SMTP (25) from internal network:"
echo '   nft insert rule inet filter forward iifname "eth1" tcp dport { 21, 25 } counter drop'
echo '   nft insert rule inet filter forward iifname "eth1" udp dport 53 counter drop'
echo ""
echo " Step 2: Test from INTERNAL container:"
echo "   # DNS query (should FAIL):"
echo "   dig @$EXTERNAL google.com    # or: nslookup google.com $EXTERNAL"
echo ""
echo "   # HTTP (should PASS — not blocked):"
echo "   curl -s --connect-timeout 5 http://$EXTERNAL/"
echo ""
echo " Step 3: Check counters on FIREWALL:"
echo "   nft list chain inet filter forward"
echo ""

echo "============================================"
echo " Test 3c: Service Availability Matrix"
echo "============================================"
echo ""
echo " Comprehensive check of which services are reachable from where."
echo " Run from EXTERNAL container:"
echo ""

echo " [*] Testing service accessibility from External → Internal..."

declare -A PORTS
PORTS[HTTP]=80
PORTS[HTTPS]=443
PORTS[SSH]=22
PORTS[FTP]=21
PORTS[TELNET]=23
PORTS[DNS]=53
PORTS[MYSQL]=3306
PORTS[DNAT-8080]=8080

echo ""
printf " %-12s %-6s %-10s\n" "SERVICE" "PORT" "STATUS"
printf " %-12s %-6s %-10s\n" "-------" "----" "------"

for SERVICE in HTTP HTTPS SSH FTP TELNET DNS MYSQL; do
    PORT=${PORTS[$SERVICE]}
    timeout 3 bash -c "echo '' | nc -w 2 $INTERNAL $PORT" 2>/dev/null
    if [ $? -eq 0 ]; then
        STATUS="OPEN"
    else
        STATUS="FILTERED"
    fi
    printf " %-12s %-6s %-10s\n" "$SERVICE" "$PORT" "$STATUS"
done

# Test DNAT separately (goes to firewall's external IP)
timeout 3 bash -c "echo '' | nc -w 2 $FIREWALL_EXT 8080" 2>/dev/null
if [ $? -eq 0 ]; then
    STATUS="OPEN (DNAT)"
else
    STATUS="FILTERED"
fi
printf " %-12s %-6s %-10s\n" "DNAT-8080" "8080" "$STATUS"

echo ""
echo " Expected results:"
echo "   HTTP(80)=OPEN, HTTPS(443)=OPEN, DNAT-8080=OPEN"
echo "   SSH(22)=FILTERED, FTP(21)=FILTERED, TELNET(23)=FILTERED"
echo "   DNS(53)=FILTERED, MYSQL(3306)=FILTERED"
echo ""

echo "[+] Test 3 complete."
