#!/bin/bash
# ============================================================
# wazuh_nat_fix.sh
# Fixes Docker NAT interference for Wazuh agent connections
# within the same subnet (10.30.5.0/24)
#
# Wazuh Server : 10.30.5.10
# Agents       : 10.30.5.20, 10.30.5.40 (add more as needed)
#
# Usage:
#   sudo bash wazuh_nat_fix.sh
# ============================================================

set -euo pipefail

SUBNET="10.30.5.0/24"
SERVER_IP="10.30.5.10"
AGENTS=("10.30.5.20" "10.30.5.40" "10.30.5.30")

# Must run as root
if [[ $EUID -ne 0 ]]; then
  echo "[ERROR] This script must be run as root (use sudo)."
  exit 1
fi

echo "[*] Applying Wazuh NAT bypass rules..."

# --- POSTROUTING: Don't masquerade intra-subnet traffic ---
if iptables -t nat -C POSTROUTING -s "$SUBNET" -d "$SUBNET" -j RETURN 2>/dev/null; then
  echo "[SKIP] POSTROUTING rule already exists for $SUBNET"
else
  iptables -t nat -I POSTROUTING 1 -s "$SUBNET" -d "$SUBNET" -j RETURN
  echo "[OK]   POSTROUTING rule added for $SUBNET"
fi

# --- PREROUTING: Don't DNAT agent-to-server traffic ---
for AGENT_IP in "${AGENTS[@]}"; do
  if iptables -t nat -C PREROUTING -s "$AGENT_IP" -d "$SERVER_IP" -j RETURN 2>/dev/null; then
    echo "[SKIP] PREROUTING rule already exists for $AGENT_IP -> $SERVER_IP"
  else
    iptables -t nat -I PREROUTING 1 -s "$AGENT_IP" -d "$SERVER_IP" -j RETURN
    echo "[OK]   PREROUTING rule added for $AGENT_IP -> $SERVER_IP"
  fi
done

echo ""
echo "[*] Current NAT PREROUTING rules:"
iptables -t nat -L PREROUTING -n --line-numbers | head -20

echo ""
echo "[*] Current NAT POSTROUTING rules:"
iptables -t nat -L POSTROUTING -n --line-numbers | head -20

echo ""
echo "[DONE] All rules applied."
