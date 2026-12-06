#!/usr/bin/env bash
set -euo pipefail

# Runtime verification helper for both the Regional L4 Network LB and Global L7 HTTP LB.
# Usage:
#   ./scripts/verify_load_balancers.sh
#   ./scripts/verify_load_balancers.sh <NETWORK_LB_IP> <HTTP_LB_IP>

NLB_IP="${1:-$(terraform output -raw network_lb_ip 2>/dev/null || true)}"
HTTP_IP="${2:-$(terraform output -raw http_lb_ip 2>/dev/null || true)}"

if [[ -z "$NLB_IP" || -z "$HTTP_IP" ]]; then
  echo "Usage: $0 <NETWORK_LB_IP> <HTTP_LB_IP>"
  echo "Or run from the Terraform root directory after 'terraform apply'."
  exit 1
fi

echo "=================================================================="
echo "1) Verifying Regional L4 Passthrough Network Load Balancer ($NLB_IP)"
echo "=================================================================="
for i in $(seq 1 8); do
  resp="$(curl -sS --max-time 5 "http://${NLB_IP}/" || echo "ERROR/TIMEOUT")"
  printf "  Request %02d -> %s\n" "$i" "$resp"
done

echo ""
echo "=================================================================="
echo "2) Verifying Global L7 External HTTP Load Balancer ($HTTP_IP)"
echo "   (Note: Global HTTP LB provisioning may take 3-5 minutes)"
echo "=================================================================="
for i in $(seq 1 8); do
  resp="$(curl -sS --max-time 5 "http://${HTTP_IP}/" || echo "ERROR/TIMEOUT")"
  printf "  Request %02d -> %s\n" "$i" "$resp"
done
