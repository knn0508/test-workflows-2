#!/bin/bash
# =============================================================================
# rollback.sh — Rollback a failed deployment by reversing slot swaps or tags
# =============================================================================
set -euo pipefail

WEBAPP_NAME="${1:-}"
RESOURCE_GROUP="${2:-}"
SLOT_NAME="${3:-staging-slot}"
ROLLBACK_METHOD="${4:-swap}" # "swap" or "image"
STABLE_IMAGE_NAME="${5:-}"

if [ -z "$WEBAPP_NAME" ] || [ -z "$RESOURCE_GROUP" ]; then
    echo "❌ Error: Missing required arguments."
    echo "Usage: ./rollback.sh <webapp_name> <resource_group> [slot_name] [rollback_method] [stable_image_name]"
    exit 1
fi

echo "⚠️  Deployment failed! Initiating rollback..."

if [ "$ROLLBACK_METHOD" = "swap" ]; then
    echo "🔄 Reversing the deployment slot swap (swapping staging slot [${SLOT_NAME}] back with production)..."
    az webapp deployment slot swap \
        --name "$WEBAPP_NAME" \
        --resource-group "$RESOURCE_GROUP" \
        --slot "$SLOT_NAME" \
        --target-slot production
    echo "✅ Slot swap reversed. Production is now running the previous container version."
elif [ "$ROLLBACK_METHOD" = "image" ]; then
    if [ -z "$STABLE_IMAGE_NAME" ]; then
        echo "❌ Error: Rollback method 'image' requested but no stable image was specified."
        exit 1
    fi
    echo "🚀 Redeploying previous stable image [${STABLE_IMAGE_NAME}] directly to production..."
    az webapp deployment container config \
        --name "$WEBAPP_NAME" \
        --resource-group "$RESOURCE_GROUP" \
        --docker-custom-image-name "$STABLE_IMAGE_NAME"
    echo "✅ Direct redeployment of stable image completed."
else
    echo "❌ Error: Invalid rollback method [${ROLLBACK_METHOD}]."
    exit 1
fi

echo "🎉 Rollback executed successfully."
exit 0
