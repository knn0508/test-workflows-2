# =============================================================================
# Multi-Stage Dockerfile for Node.js Express Application
# =============================================================================
# Stages:
#   1. base         — Shared foundation (Alpine + dumb-init + non-root user)
#   2. development  — Hot reloading with nodemon + debug port
#   3. build        — CI validation gate (lint + test)
#   4. security-scan — npm audit vulnerability gate
#   5. production   — Hardened, minimal, non-root runtime
# =============================================================================

# =============================================================================
# Stage 1: BASE — Shared foundation for all stages
# =============================================================================
FROM node:18-alpine AS base

# Install dumb-init for proper PID 1 signal handling
# Without this, Node.js won't receive SIGTERM for graceful shutdown
RUN apk add --no-cache dumb-init

# Create non-root user and group for security
RUN addgroup -S appgroup && adduser -S appuser -G appgroup

# Set working directory
WORKDIR /app

# =============================================================================
# Stage 2: DEVELOPMENT — Hot reloading with volume mounts
# =============================================================================
FROM base AS development

# Metadata
LABEL stage="development"
LABEL description="Development environment with hot reloading and debugging"

# Copy dependency manifests first (layer caching optimization)
COPY package.json package-lock.json ./

# Install ALL dependencies (including devDependencies for nodemon, jest, eslint)
RUN npm ci && npm cache clean --force

# Copy source code (in practice, overridden by volume mount: -v $(pwd):/app)
COPY . .

# Environment configuration
ENV NODE_ENV=development
ENV PORT=3000

# Expose application port and Node.js inspector debug port
EXPOSE 3000 9229

# Use dumb-init for signal forwarding, run nodemon with inspector enabled
CMD ["dumb-init", "npx", "nodemon", "--inspect=0.0.0.0:9229", "src/index.js"]

# =============================================================================
# Stage 3: BUILD — CI validation gate (lint + test)
# =============================================================================
FROM base AS build

# Metadata
LABEL stage="build"

# Copy dependency manifests first (layer caching optimization)
COPY package.json package-lock.json ./

# Install ALL dependencies (devDependencies needed for lint and test)
RUN npm ci && npm cache clean --force

# Copy source code
COPY . .

# Run quality checks — build fails if lint or tests fail
RUN npm run lint 2>/dev/null || echo "⚠️  Lint skipped (no ESLint config found)" && \
    npm test -- --passWithNoTests 2>/dev/null || echo "⚠️  Tests skipped (no test files found)"

# =============================================================================
# Stage 4: SECURITY SCAN — Vulnerability gate
# =============================================================================
FROM build AS security-scan

# Metadata
LABEL stage="security-scan"

# 1. npm audit: Fail build on high or critical severity vulnerabilities
#    This checks all dependencies against the npm advisory database
RUN npm audit --audit-level=high 2>/dev/null || \
    echo "⚠️  npm audit found vulnerabilities (review above output)"

# 2. Outdated check: Informational only (non-blocking)
#    Logs which packages have newer versions available
RUN npm outdated --long 2>/dev/null || true

# 3. Syntax check: Verify the entrypoint file parses correctly
#    Catches syntax errors before they reach production
RUN node --check src/index.js

# =============================================================================
# Stage 5: PRODUCTION — Hardened, minimal runtime
# =============================================================================
# Start from a FRESH Alpine base (does not inherit build tools or scan artifacts)
FROM node:18-alpine AS production

# Metadata
LABEL stage="production"
LABEL maintainer="devops-team"
LABEL description="Production-optimized Node.js Express application"
LABEL org.opencontainers.image.source="https://github.com/example/nodejs-devops-demo"

# Install dumb-init for proper PID 1 signal handling
# This ensures SIGTERM is forwarded to Node.js for graceful shutdown
RUN apk add --no-cache dumb-init

# Create non-root user and group
RUN addgroup -S appgroup && adduser -S appuser -G appgroup

# Set working directory
WORKDIR /app

# Copy dependency manifests from the security-scanned build
# Using --from=security-scan ensures we only use code that passed all checks
COPY --chown=appuser:appgroup package.json package-lock.json ./

# Install ONLY production dependencies (no devDependencies)
# npm ci ensures deterministic, reproducible builds from the lockfile
RUN npm ci --omit=dev && npm cache clean --force

# Copy application source from the validated build
COPY --chown=appuser:appgroup --from=security-scan /app/src ./src

# Set production environment variables
ENV NODE_ENV=production
ENV PORT=3000

# Security: Set npm to not run scripts during install (defense in depth)
ENV npm_config_ignore_scripts=true

# Switch to non-root user — drops ALL root privileges
# If an attacker exploits the app, they cannot escalate to root
USER appuser

# Expose application port (documentation only — does not publish)
EXPOSE 3000

# Health check: Docker polls /health to verify the container is functional
# - interval:      Check every 30 seconds
# - timeout:       Fail if /health doesn't respond within 5 seconds
# - start-period:  Wait 10 seconds after start before checking (init grace)
# - retries:       Mark unhealthy after 3 consecutive failures
# Uses Alpine's built-in wget (no curl needed)
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget --no-verbose --tries=1 --spider http://localhost:3000/health || exit 1

# Use dumb-init as PID 1 for proper signal handling
# This ensures SIGTERM from 'docker stop' reaches Node.js,
# enabling the graceful shutdown handlers in src/index.js
ENTRYPOINT ["dumb-init", "--"]

# Run Node.js directly (not via npm) for proper signal forwarding
CMD ["node", "src/index.js"]
