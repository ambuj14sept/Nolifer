#!/usr/bin/env bash
set -euo pipefail

# NoLifer Honcho Embedding Setup Wizard
# ======================================
# Interactive script that helps users configure embeddings for NoLifer's
# memory system. Supports three modes:
#   1. LOCAL — self-hosted sentence-transformers server
#   2. LITELLM — use embedding model on LiteLLM proxy
#   3. NONE — file-based memory only (no embeddings)

set -u

NOLIFER_HOME="${HOME}/.nolifer"
NOLIFER_ENV="${NOLIFER_HOME}/.env"
NOLIFER_REPO="${NOLIFER_HOME}/repo"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

banner() {
    echo -e "${CYAN}"
    echo "╔═══════════════════════════════════════════════════╗"
    echo "║  NoLifer — Embedding Setup Wizard                ║"
    echo "╚═══════════════════════════════════════════════════╝"
    echo -e "${NC}"
}

info()  { echo -e "${GREEN}[INFO]${NC} $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; }
ask()   { read -rp "$1 " "$2"; }

# ─── Check prerequisites ─────────────────────────────────────────────────────

check_prereqs() {
    local missing=()

    if ! command -v python3 &>/dev/null; then
        missing+=("python3")
    fi

    if ! command -v pip3 &>/dev/null; then
        missing+=("pip3")
    fi

    if [ ${#missing[@]} -gt 0 ]; then
        error "Missing prerequisites: ${missing[*]}"
        echo "Install them first:"
        echo "  macOS:  brew install python3"
        echo "  Ubuntu: sudo apt install python3 python3-pip"
        exit 1
    fi
}

# ─── Ensure directories ──────────────────────────────────────────────────────

ensure_dirs() {
    mkdir -p "${NOLIFER_HOME}/vault/reviews"
    mkdir -p "${NOLIFER_HOME}/vault/patterns"
    info "Created vault at ${NOLIFER_HOME}/vault"
}

# ─── Local mode setup ────────────────────────────────────────────────────────

setup_local() {
    echo
    echo -e "${CYAN}Local Embedding Server Setup${NC}"
    echo "Choose a model tier:"
    echo
    echo "  1) ${GREEN}nomic-ai/nomic-embed-text-v1.5${NC} (Recommended)"
    echo "     550MB, 768 dims, 8K context, Apache 2.0"
    echo "     Best balance of quality, size, and context length"
    echo
    echo "  2) BAAI/bge-small-en-v1.5 (Lightweight)"
    echo "     130MB, 384 dims, 512 context, MIT"
    echo "     Good for machines with limited RAM"
    echo
    echo "  3) BAAI/bge-large-en-v1.5 (Maximum quality)"
    echo "     1.3GB, 1024 dims, 512 context, MIT"
    echo "     Highest benchmark scores but 2.4x larger"
    echo
    ask "Choice [1-3] (default: 1): " model_choice
    model_choice=${model_choice:-1}

    case $model_choice in
        1) LOCAL_MODEL="nomic-ai/nomic-embed-text-v1.5"; LOCAL_DIMS=768 ;;
        2) LOCAL_MODEL="BAAI/bge-small-en-v1.5"; LOCAL_DIMS=384 ;;
        3) LOCAL_MODEL="BAAI/bge-large-en-v1.5"; LOCAL_DIMS=1024 ;;
        *) error "Invalid choice"; exit 1 ;;
    esac

    info "Selected model: ${LOCAL_MODEL} (${LOCAL_DIMS} dims)"

    # Install Python dependencies
    echo
    info "Installing Python dependencies..."
    pip3 install --user sentence-transformers fastapi uvicorn pydantic 2>/dev/null || {
        warn "pip install --user failed, trying with --break-system-packages"
        pip3 install --break-system-packages sentence-transformers fastapi uvicorn pydantic
    }

    # Pre-download model (so first review isn't slow)
    echo
    info "Pre-downloading model (this may take a few minutes)..."
    python3 -c "
from sentence_transformers import SentenceTransformer
model = SentenceTransformer('${LOCAL_MODEL}')
dims = model.get_sentence_embedding_dimension()
print(f'Model loaded: {dims} dimensions')
" || {
        error "Failed to download model. Check your internet connection."
        exit 1
    }

    # Start server
    echo
    info "Starting embedding server on localhost:8082..."
    python3 "${SCRIPT_DIR}/embedding_server.py" --model "${LOCAL_MODEL}" --port 8082 &
    local server_pid=$!
    sleep 3

    # Test
    if curl -s http://127.0.0.1:8082/health | python3 -c "import json,sys; d=json.load(sys.stdin); print(d['status'])" 2>/dev/null | grep -q "ok"; then
        info "Embedding server is running ✅"
    else
        warn "Server might still be loading. Will verify later."
    fi

    # Install as system service
    install_service "${LOCAL_MODEL}"

    # Write config
    write_env "local" "${LOCAL_MODEL}" "${LOCAL_DIMS}" "http://127.0.0.1:8082/v1" "" ""

    echo
    info "Local embedding setup complete ✅"
    echo
    echo -e "  Model:    ${GREEN}${LOCAL_MODEL}${NC}"
    echo -e "  Dimensions: ${LOCAL_DIMS}"
    echo -e "  Endpoint: ${GREEN}http://127.0.0.1:8082/v1${NC}"
    echo -e "  Service:  auto-starts on boot"
    echo
}

# ─── LiteLLM mode setup ──────────────────────────────────────────────────────

setup_litellm() {
    echo
    echo -e "${CYAN}LiteLLM Proxy Embedding Setup${NC}"
    echo

    # Get proxy URL
    local default_url="https://grid.ai.juspay.net/v1"
    ask "LiteLLM proxy URL (default: ${default_url}): " litellm_url
    litellm_url=${litellm_url:-$default_url}

    # Get API key
    local api_key="${OPENCODE_AUTH_TOKEN:-}"
    if [ -z "$api_key" ]; then
        ask "API key (or set OPENCODE_AUTH_TOKEN env): " api_key
    else
        info "Using OPENCODE_AUTH_TOKEN from environment"
    fi

    # Detect available models
    echo
    info "Detecting available embedding models on proxy..."
    echo

    python3 "${SCRIPT_DIR}/detect_litellm_embeds.py" \
        --base-url "${litellm_url}" \
        --api-key "${api_key}" \
        2>/dev/null || {
            error "Failed to probe proxy. Check URL and API key."
            exit 1
        }

    # Let user pick
    echo
    ask "Enter the model name to use (from the list above): " chosen_model

    if [ -z "$chosen_model" ]; then
        error "No model selected."
        exit 1
    fi

    # Determine dimensions by testing
    info "Testing selected model..."
    local dims
    dims=$(python3 -c "
import requests, json
resp = requests.post(
    '${litellm_url}/embeddings',
    headers={'Authorization': 'Bearer ${api_key}', 'Content-Type': 'application/json'},
    json={'input': 'test', 'model': '${chosen_model}'},
    timeout=15
)
data = resp.json()
if 'data' in data and len(data['data']) > 0:
    print(len(data['data'][0]['embedding']))
else:
    print(0)
" 2>/dev/null || echo "0")

    if [ "$dims" = "0" ]; then
        error "Failed to get embedding dimensions. Model may not be working."
        exit 1
    fi

    info "Model: ${chosen_model} (${dims} dims) ✅"

    # Write config
    write_env "litellm" "${chosen_model}" "${dims}" "${litellm_url}" "${api_key}" "${chosen_model}"

    echo
    info "LiteLLM embedding setup complete ✅"
    echo
    echo -e "  Model:    ${GREEN}${chosen_model}${NC}"
    echo -e "  Dimensions: ${dims}"
    echo -e "  Endpoint: ${GREEN}${litellm_url}${NC}"
    echo
}

# ─── None mode (skip) ───────────────────────────────────────────────────────

setup_none() {
    echo
    info "Skipping embeddings. NoLifer will use file-based memory only."
    echo
    write_env "none" "" "0" "" "" ""
    info "Setup complete. NoLifer will use file-based memory (grep/glob search)."
    echo
    echo "  To enable embeddings later: nolifer honcho setup"
    echo
}

# ─── Write .env file ─────────────────────────────────────────────────────────

write_env() {
    local backend="$1"
    local model="$2"
    local dims="$3"
    local base_url="$4"
    local api_key="$5"
    local litellm_model="$6"

    mkdir -p "${NOLIFER_HOME}"

    cat > "${NOLIFER_ENV}" <<EOF
# NoLifer Embedding Configuration
# ════════════════════════════════════════════════════
# USER-EDITABLE SECTION (edit these)
# ════════════════════════════════════════════════════

# Embedding backend: "local" | "litellm" | "none"
EMBEDDING_BACKEND=${backend}

# --- LOCAL MODE (when EMBEDDING_BACKEND=local) ---
LOCAL_EMBEDDING_MODEL=${model}
LOCAL_EMBEDDING_HOST=127.0.0.1
LOCAL_EMBEDDING_PORT=8082

# --- LITELLM MODE (when EMBEDDING_BACKEND=litellm) ---
LITELLM_BASE_URL=${base_url}
LITELLM_API_KEY=\${OPENCODE_AUTH_TOKEN}
LITELLM_EMBEDDING_MODEL=${litellm_model}

# ════════════════════════════════════════════════════
# AUTO-GENERATED SECTION (don't edit — run 'nolifer honcho setup')
# ════════════════════════════════════════════════════
EMBEDDING_DIMS=${dims}
HONCHO_EMBEDDING_BASE_URL=$(if [ "$backend" = "local" ]; then echo "http://127.0.0.1:8082/v1"; elif [ "$backend" = "litellm" ]; then echo "${base_url}"; else echo ""; fi)
HONCHO_EMBEDDING_MODEL=${model}
HONCHO_EMBEDDING_API_KEY=$(if [ "$backend" = "local" ]; then echo "local-no-key-needed"; elif [ "$backend" = "litellm" ]; then echo "\${OPENCODE_AUTH_TOKEN}"; else echo ""; fi)
EOF

    info "Configuration written to ${NOLIFER_ENV}"
}

# ─── Install system service ──────────────────────────────────────────────────

install_service() {
    local model="$1"
    local script_path="${SCRIPT_DIR}/embedding_server.py"

    if [[ "$(uname)" == "Darwin" ]]; then
        # macOS — launchd
        local plist_path="${HOME}/Library/LaunchAgents/com.nolifer.embeddings.plist"
        mkdir -p "$(dirname "$plist_path")"

        cat > "$plist_path" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.nolifer.embeddings</string>
    <key>ProgramArguments</key>
    <array>
        <string>python3</string>
        <string>${script_path}</string>
        <string>--model</string>
        <string>${model}</string>
        <string>--port</string>
        <string>8082</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
    <key>StandardOutPath</key>
    <string>/tmp/nolifer-embeddings.log</string>
    <key>StandardErrorPath</key>
    <string>/tmp/nolifer-embeddings.error.log</string>
</dict>
</plist>
PLIST
        launchctl load "$plist_path" 2>/dev/null || true
        info "Installed launchd service (auto-starts on boot)"

    elif [[ "$(uname)" == "Linux" ]]; then
        # Linux — systemd user service
        local service_dir="${HOME}/.config/systemd/user"
        local service_path="${service_dir}/nolifer-embeddings.service"
        mkdir -p "$service_dir"

        cat > "$service_path" <<SERVICE
[Unit]
Description=NoLifer Embedding Server
After=network.target

[Service]
Type=simple
ExecStart=python3 ${script_path} --model ${model} --port 8082
Restart=always
RestartSec=5
Environment=PYTHONUNBUFFERED=1

[Install]
WantedBy=default.target
SERVICE
        systemctl --user daemon-reload
        systemctl --user enable nolifer-embeddings
        systemctl --user start nolifer-embeddings 2>/dev/null || true
        info "Installed systemd service (auto-starts on boot)"
    else
        warn "Unknown OS. You'll need to start the server manually:"
        warn "  python3 ${script_path} --model ${model} --port 8082"
    fi
}

# ─── Main ─────────────────────────────────────────────────────────────────────

main() {
    banner
    check_prereqs
    ensure_dirs

    echo "How do you want embeddings for NoLifer's memory system?"
    echo
    echo -e "  ${GREEN}1) LOCAL${NC} — Self-hosted embedding model"
    echo "     Download a model (nomic-embed, bge-small, bge-large)"
    echo "     Runs a local server on localhost:8082"
    echo "     No network dependency, no API costs, works offline"
    echo
    echo -e "  ${GREEN}2) LITELLM${NC} — Use embedding model on LiteLLM proxy"
    echo "     Probes proxy for available models"
    echo "     No local resources needed, uses existing infra"
    echo
    echo -e "  ${GREEN}3) SKIP${NC} — File-based memory only"
    echo "     No embeddings, no Honcho"
    echo "     Still functional — just no semantic search"
    echo
    ask "Choice [1-3] (default: 1): " choice
    choice=${choice:-1}

    case $choice in
        1) setup_local ;;
        2) setup_litellm ;;
        3) setup_none ;;
        *) error "Invalid choice"; exit 1 ;;
    esac

    echo -e "${GREEN}NoLifer embedding setup complete!${NC}"
    echo
    echo "Next steps:"
    echo "  nolifer honcho status   — Verify setup"
    echo "  nolifer review           — Run a code review"
    echo
}

main "$@"
