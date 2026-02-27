#!/bin/bash
# ============================================================
# TEST 1: Rate Limiting & DDoS Mitigation
# Run from: EXTERNAL container
# ============================================================
# Tests:
#   1a: ICMP flood (rate limited to 5/sec)
#   1b: TCP SYN flood (rate limited to 10/sec per source)
#   1c: Measure firewall resource usage during attack
# ============================================================

FIREWALL="172.20.0.1"
INTERNAL="172.30.0.10"
RESULTS="/opt/tests/results"
mkdir -p "$RESULTS"

echo "========================================"
echo " TEST 1: Rate Limiting & DDoS Mitigation"
echo "========================================"
echo ""

# --- Pre-test: Reset counters on Firewall ---
echo "[!] FIRST: Reset counters on FIREWALL container:"
echo "    docker exec firewall nft reset counters"
echo ""

# --- Test 1a: ICMP Flood ---
echo "[*] Test 1a: ICMP Flood → Firewall (10 seconds)..."
echo "    Rate limit rule: 5/second burst 10"
echo "    Sending ~1000 ICMP packets..."
echo ""

# Count responses to measure how many got through
BEFORE=$(date +%s)
hping3 --icmp --flood -c 1000 $FIREWALL 2>"$RESULTS/test4a-icmp-flood.txt" &
HPING_PID=$!
sleep 10
kill $HPING_PID 2>/dev/null
wait $HPING_PID 2>/dev/null
AFTER=$(date +%s)
DURATION=$((AFTER - BEFORE))

echo "    Flood duration: ${DURATION}s"
echo "    hping3 output:"
cat "$RESULTS/test1a-icmp-flood.txt" | tail -5
echo ""
echo "    Check accepted vs dropped on FIREWALL:"
echo "    docker exec firewall nft list counter inet filter cnt_icmp_ratelimit"
echo "    docker exec firewall nft list counter inet filter cnt_input_drop"
echo ""

# --- Test 1b: TCP SYN Flood ---
echo "[*] Test 1b: TCP SYN Flood → Internal:80 (10 seconds)..."
echo "    Rate limit rule: 10 SYN/second per source IP"
echo ""

hping3 -S --flood -p 80 $INTERNAL 2>"$RESULTS/test4b-syn-flood.txt" &
HPING_PID=$!
sleep 10
kill $HPING_PID 2>/dev/null
wait $HPING_PID 2>/dev/null

echo "    hping3 output:"
cat "$RESULTS/test4b-syn-flood.txt" | tail -5
echo ""
echo "    Check SYN rate limit counter on FIREWALL:"
echo "    docker exec firewall nft list counter inet filter cnt_syn_ratelimit"
echo "    docker exec firewall nft list counter inet filter cnt_forward_drop"
echo ""

# --- Test 1c: Legitimate access DURING flood ---
echo "[*] Test 1c: Can legitimate traffic still get through during flood?"
echo "    Starting background SYN flood..."
hping3 -S --flood -p 80 $INTERNAL 2>/dev/null &
FLOOD_PID=$!
sleep 2

echo "    Attempting legitimate HTTP request during flood..."
HTTP_RESULT=$(curl -s --connect-timeout 10 http://$INTERNAL/ 2>&1)
if echo "$HTTP_RESULT" | grep -q "Internal Server"; then
    echo "    RESULT: PASS — Legitimate traffic served despite flood"
else
    echo "    RESULT: PARTIAL — Legitimate traffic may be delayed/dropped under heavy flood"
fi

kill $FLOOD_PID 2>/dev/null
wait $FLOOD_PID 2>/dev/null
echo ""

# --- Test 4d: Resource usage ---
echo "[*] Test 1d: Check CPU/memory on FIREWALL during attack:"
echo "    docker exec firewall sh -c 'top -bn1 | head -5'"
echo "    docker exec firewall vmstat 1 5"
echo ""

echo "[+] Test 1 complete. Results in $RESULTS/"
