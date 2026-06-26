#!/bin/bash
# =============================================================================
# deploy.sh — Orchestrate zero-downtime slot deployments in Azure App Service
# =============================================================================
set -euo pipefail

# Inputs
WEBAPP_NAME="${1:-}"
RESOURCE_GROUP="${2:-}"
CONTAINER_REGISTRY="${3:-}"
CONTAINER_NAME="${4:-}"
IMAGE_TAG="${5:-}"
SLOT_NAME="${6:-staging-slot}"
HEALTH_CHECK_URL="${7:-}"

# Check arguments
if [ -z "$WEBAPP_NAME" ] || [ -z "$RESOURCE_GROUP" ] || [ -z "$CONTAINER_REGISTRY" ] || [ -z "$CONTAINER_NAME" ] || [ -z "$IMAGE_TAG" ]; then
    echo "❌ Error: Missing required arguments."
    echo "Usage: ./deploy.sh <webapp_name> <resource_group> <container_registry> <container_name> <image_tag> [slot_name] [health_check_url]"
    exit 1
fi

FULL_IMAGE_NAME="${CONTAINER_REGISTRY}/${CONTAINER_NAME}:${IMAGE_TAG}"

echo "🚀 Starting deployment of image [${FULL_IMAGE_NAME}] to slot [${SLOT_NAME}]..."

# 1. Update App Service Slot to use the new container image
az webapp deployment container config \
    --name "$WEBAPP_NAME" \
    --resource-group "$RESOURCE_GROUP" \
    --slot "$SLOT_NAME" \
    --docker-custom-image-name "$FULL_IMAGE_NAME"

echo "✅ App Service slot configured. Waiting for container to initialize..."
sleep 15 # Allow initial start period

# 2. Run Health Check if URL is provided
if [ -n "$HEALTH_CHECK_URL" ]; then
    echo "🔍 Executing health checks against: $HEALTH_CHECK_URL"
    
    # Call external health-check.sh script
    SCRIPT_DIR="$(dirname "$0")"
    if ! "$SCRIPT_DIR/health-check.sh" "$HEALTH_CHECK_URL" 10 5; then
        echo "❌ Health check failed on staging slot [${SLOT_NAME}]. Halting swap."
        exit 1
    fi
fi

# 3. Perform slot swap if this is a production swap deployment
if [ "$SLOT_NAME" != "production" ]; then
    echo "🔄 Swapping staging slot [${SLOT_NAME}] with production slot..."
    az webapp deployment slot swap \
        --name "$WEBAPP_NAME" \
        --resource-group "$RESOURCE_GROUP" \
        --slot "$SLOT_NAME" \
        --target-slot production
    echo "🎉 Zero-downtime deployment swap completed successfully!"
else
    echo "🎉 Direct deployment to production slot completed successfully!"
fi
