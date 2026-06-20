#!/usr/bin/env bash
set -euo pipefail

# NoLifer Honcho Health Check
# ============================
# Verifies that all components are running correctly.

NOLIFER_HOME="${HOME}/.nolifer"
NOLIFER_ENV="${NOLIFER_HOME}/.env"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

ok()   { echo -e "  ${GREEN}✅${NC} $1"; }
fail() { echo -e "  ${RED}❌${NC} $1"; }
warn() { echo -e "  ${YELLOW}⚠️${NC} $1"; }

echo "NoLifer Health Check"
echo "═══════════════════════════════════════════════════"
echo

# Check 1: .env file exists
if [ -f "$NOLIFER_ENV" ]; then
    ok "Config file found: $NOLIFER_ENV"
    # shellcheck disable=SC1090
    source "$NOLIFER_ENV"
else
    fail "Config file not found: $NOLIFER_ENV"
    echo "    Run: nolifer honcho setup"
    exit 1
fi

# Check 2: Backend configured
if [ -z "${EMBEDDING_BACKEND:-}" ]; then
    fail "EMBEDDING_BACKEND not set"
    exit 1
fi

if [ "$EMBEDDING_BACKEND" = "none" ]; then
    warn "EMBEDDING_BACKEND=none — file-based memory only"
    echo
    echo "Vault check:"
    if [ -d "${NOLIFER_HOME}/vault" ]; then
        ok "Vault directory exists"
    else
        fail "Vault directory missing: ${NOLIFER_HOME}/vault"
        echo "    Run: nolifer honcho setup"
    fi
    exit 0
fi

echo
echo "Backend: $EMBEDDING_BACKEND"
echo "Model:   ${HONCHO_EMBEDDING_MODEL:-unknown}"
echo "Dims:    ${EMBEDDING_DIMS:-unknown}"
echo "URL:     ${HONCHO_EMBEDDING_BASE_URL:-unknown}"
echo

# Check 3: Embedding server reachable
EMBED_URL="${HONCHO_EMBEDDING_BASE_URL:-}"
if [ -n "$EMBED_URL" ]; then
    # Try health endpoint
    HEALTH_URL="${EMBED_URL%/v1}/health"
    if curl -s --max-time 5 "$HEALTH_URL" >/dev/null 2>&1; then
        HEALTH=$(curl -s --max-time 5 "$HEALTH_URL" 2>/dev/null)
        if echo "$HEALTH" | python3 -c "import json,sys; d=json.load(sys.stdin); sys.exit(0 if d.get('status')=='ok' else 1)" 2>/dev/null; then
            ok "Embedding server is healthy"
            echo "    $HEALTH"
        else
            warn "Embedding server responded but not healthy"
            echo "    Response: $HEALTH"
        fi
    else
        # Try the embeddings endpoint directly (LiteLLM mode)
        if curl -s --max-time 5 "${EMBED_URL%/v1}/models" -H "Authorization: Bearer ${OPENCODE_AUTH_TOKEN:-}" >/dev/null 2>&1; then
            ok "LiteLLM proxy is reachable"
        else
            fail "Embedding server not reachable at $EMBED_URL"
            if [ "$EMBEDDING_BACKEND" = "local" ]; then
                echo "    Start it: nolifer honcho start"
            else
                echo "    Check your network connection"
            fi
        fi
    fi
else
    fail "HONCHO_EMBEDDING_BASE_URL not set"
fi

echo

# Check 4: Test embedding request
if [ -n "$EMBED_URL" ] && [ -n "${HONCHO_EMBEDDING_MODEL:-}" ]; then
    echo "Testing embedding request..."
    TEST_RESULT=$(curl -s --max-time 10 \
        -X POST "${EMBED_URL}/embeddings" \
        -H "Authorization: Bearer ${OPENCODE_AUTH_TOKEN:-${HONCHO_EMBEDDING_API_KEY:-}}" \
        -H "Content-Type: application/json" \
        -d "{\"input\": \"test\", \"model\": \"${HONCHO_EMBEDDING_MODEL}\"}" 2>/dev/null || echo "")

    if echo "$TEST_RESULT" | python3 -c "import json,sys; d=json.load(sys.stdin); assert 'data' in d and len(d['data'])>0" 2>/dev/null; then
        ok "Embedding request successful"
        ACTUAL_DIMS=$(echo "$TEST_RESULT" | python3 -c "import json,sys; d=json.load(sys.stdin); print(len(d['data'][0]['embedding']))" 2>/dev/null)
        if [ -n "${EMBEDDING_DIMS:-}" ] && [ "$ACTUAL_DIMS" != "$EMBEDDING_DIMS" ]; then
            warn "Dimension mismatch: config says $EMBEDDING_DIMS, actual is $ACTUAL_DIMS"
            echo "    Run: nolifer honcho migrate"
        fi
    else
        fail "Embedding request failed"
        echo "    Response: $(echo "$TEST_RESULT" | head -c 200)"
    fi
fi

echo

# Check 5: Vault directory
echo "Vault check:"
if [ -d "${NOLIFER_HOME}/vault" ]; then
    ok "Vault directory exists: ${NOLIFER_HOME}/vault"
    REVIEW_COUNT=$(find "${NOLIFER_HOME}/vault/reviews" -name "*.md" 2>/dev/null | wc -l)
    ok "Past reviews: $REVIEW_COUNT"
else
    fail "Vault directory missing: ${NOLIFER_HOME}/vault"
    echo "    Run: nolifer honcho setup"
fi

echo

# Summary
echo "═══════════════════════════════════════════════════"
if [ "$EMBEDDING_BACKEND" = "local" ]; then
    echo -e "  Status: ${GREEN}Local Honcho${NC} — ${HONCHO_EMBEDDING_MODEL} (${EMBEDDING_DIMS} dims)"
elif [ "$EMBEDDING_BACKEND" = "litellm" ]; then
    echo -e "  Status: ${GREEN}LiteLLM Honcho${NC} — ${HONCHO_EMBEDDING_MODEL} (${EMBEDDING_DIMS} dims)"
else
    echo -e "  Status: ${YELLOW}File-based${NC} — no embeddings"
fi
echo "═══════════════════════════════════════════════════"
