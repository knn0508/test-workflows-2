#!/bin/bash
# =============================================================================
# health-check.sh — Poll an endpoint and block until success or timeout
# =============================================================================
set -euo pipefail

URL="${1:-}"
MAX_RETRIES="${2:-12}"
DELAY="${3:-10}"

if [ -z "$URL" ]; then
    echo "❌ Error: Missing health check URL."
    echo "Usage: ./health-check.sh <url> [max_retries] [delay_seconds]"
    exit 1
fi

echo "🔍 Monitoring health of $URL (Max retries: $MAX_RETRIES, Delay: ${DELAY}s)..."

for ((i=1; i<=MAX_RETRIES; i++)); do
    echo "📡 Probe #$i: Sending HTTP request..."
    
    # Run curl and check status code
    STATUS_CODE=$(curl -s -o /dev/null -w "%{http_code}" --max-time 5 "$URL" || true)
    
    if [ "$STATUS_CODE" -eq 200 ]; then
        echo "✅ Success: Endpoint returned HTTP 200 OK!"
        exit 0
    else
        echo "⚠️  Probe #$i failed (HTTP Status: $STATUS_CODE). Retrying in ${DELAY}s..."
        sleep "$DELAY"
    fi
done

echo "❌ Error: Health check timed out after $MAX_RETRIES attempts."
exit 1
