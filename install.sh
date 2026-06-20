#!/usr/bin/env bash
set -euo pipefail

# NoLifer Installer
# =================
# One-command installer for NoLifer code review agent.
#
# Usage:
#   git clone https://github.com/ambujkumar/nolifer.git ~/.nolifer/repo
#   bash ~/.nolifer/repo/install.sh

NOLIFER_HOME="${HOME}/.nolifer"
NOLIFER_REPO="${NOLIFER_HOME}/repo"
OPENCODE_AGENTS_DIR="${HOME}/.config/opencode/agents"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
NC='\033[0m'

info()  { echo -e "${GREEN}[INFO]${NC} $1"; }
warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; }
error() { echo -e "${RED}[ERROR]${NC} $1"; }

echo -e "${CYAN}"
echo "╔═══════════════════════════════════════════════════╗"
echo "║  NoLifer — Code Review Agent Installer            ║"
echo "╚═══════════════════════════════════════════════════╝"
echo -e "${NC}"

# ─── Check prerequisites ──────────────────────────────────────────────────────

info "Checking prerequisites..."

missing=()

if ! command -v git &>/dev/null; then
    missing+=("git")
fi

if ! command -v python3 &>/dev/null; then
    missing+=("python3")
fi

if ! command -v opencode &>/dev/null; then
    warn "opencode not found in PATH. NoLifer requires opencode to run reviews."
    echo "  Install opencode: https://opencode.ai/docs/install/"
fi

if [ ${#missing[@]} -gt 0 ]; then
    error "Missing prerequisites: ${missing[*]}"
    echo "Install them first:"
    echo "  macOS:  brew install ${missing[*]}"
    echo "  Ubuntu: sudo apt install ${missing[*]}"
    exit 1
fi

info "Prerequisites OK ✅"

# ─── Setup repo location ──────────────────────────────────────────────────────

# If running from within the cloned repo, symlink it
if [ -f "${SCRIPT_DIR}/bin/nolifer" ]; then
    info "Running from ${SCRIPT_DIR}, symlinking to ${NOLIFER_REPO}"
    mkdir -p "${NOLIFER_HOME}"
    ln -sf "${SCRIPT_DIR}" "${NOLIFER_REPO}"
else
    if [ ! -d "${NOLIFER_REPO}" ]; then
        error "NoLifer repo not found at ${NOLIFER_REPO}"
        echo "Clone it first:"
        echo "  git clone https://github.com/ambujkumar/nolifer.git ${NOLIFER_REPO}"
        exit 1
    fi
fi

info "Repo location: ${NOLIFER_REPO} ✅"

# ─── Create vault ─────────────────────────────────────────────────────────────

info "Creating vault..."
mkdir -p "${NOLIFER_HOME}/vault/reviews"
mkdir -p "${NOLIFER_HOME}/vault/patterns"

# Copy templates if they don't exist
if [ ! -f "${NOLIFER_HOME}/vault/MEMORY.md" ]; then
    cp "${NOLIFER_REPO}/templates/MEMORY.template.md" "${NOLIFER_HOME}/vault/MEMORY.md"
    info "Created vault/MEMORY.md ✅"
fi

if [ ! -f "${NOLIFER_HOME}/vault/USER.md" ]; then
    cp "${NOLIFER_REPO}/templates/USER.template.md" "${NOLIFER_HOME}/vault/USER.md"
    info "Created vault/USER.md ✅"
fi

# ─── Install CLI ──────────────────────────────────────────────────────────────

info "Installing nolifer CLI..."
chmod +x "${NOLIFER_REPO}/bin/nolifer"

# Try /usr/local/bin first, fall back to ~/.local/bin
if [ -w /usr/local/bin ]; then
    ln -sf "${NOLIFER_REPO}/bin/nolifer" /usr/local/bin/nolifer
    info "CLI installed to /usr/local/bin/nolifer ✅"
elif [ -d "${HOME}/.local/bin" ]; then
    ln -sf "${NOLIFER_REPO}/bin/nolifer" "${HOME}/.local/bin/nolifer"
    info "CLI installed to ~/.local/bin/nolifer ✅"
    warn "Ensure ~/.local/bin is in your PATH"
else
    mkdir -p "${HOME}/.local/bin"
    ln -sf "${NOLIFER_REPO}/bin/nolifer" "${HOME}/.local/bin/nolifer"
    info "CLI installed to ~/.local/bin/nolifer ✅"
    warn "Add ~/.local/bin to your PATH:"
    echo '  export PATH="$HOME/.local/bin:$PATH"'
fi

# ─── Register agents in opencode ──────────────────────────────────────────────

info "Registering agents in opencode..."
mkdir -p "${OPENCODE_AGENTS_DIR}"

cp "${NOLIFER_REPO}/agents/nolifer.md" "${OPENCODE_AGENTS_DIR}/nolifer.md"
cp "${NOLIFER_REPO}/agents/nolifer-worker.md" "${OPENCODE_AGENTS_DIR}/nolifer-worker.md"
info "Agents registered ✅"

# ─── Run embedding setup ──────────────────────────────────────────────────────

echo
echo -e "${CYAN}Embedding Setup${NC}"
echo "NoLifer needs an embedding model for semantic memory."
echo "You can choose:"
echo "  1. LOCAL — self-hosted model (no cost, works offline)"
echo "  2. LITELLM — use a model on your LiteLLM proxy"
echo "  3. SKIP — file-based memory only"
echo
read -rp "Run embedding setup now? [Y/n] " run_setup
run_setup=${run_setup:-Y}

if [[ "${run_setup,,}" == "y" ]]; then
    bash "${NOLIFER_REPO}/honcho-bridge/setup_embeds.sh"
else
    info "Skipping embedding setup. Run 'nolifer honcho setup' later."
    # Create a minimal .env with none backend
    mkdir -p "${NOLIFER_HOME}"
    cat > "${NOLIFER_HOME}/.env" <<EOF
EMBEDDING_BACKEND=none
EMBEDDING_DIMS=0
HONCHO_EMBEDDING_BASE_URL=
HONCHO_EMBEDDING_MODEL=
HONCHO_EMBEDDING_API_KEY=
EOF
fi

# ─── Done ────────────────────────────────────────────────────────────────────

echo
echo -e "${GREEN}╔═══════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║  NoLifer installed successfully!                  ║${NC}"
echo -e "${GREEN}╚═══════════════════════════════════════════════════╝${NC}"
echo
echo "Quick start:"
echo "  nolifer honcho status   # Check your setup"
echo "  nolifer honcho health   # Full health check"
echo "  nolifer review          # Run a code review"
echo
echo "To update NoLifer later:"
echo "  cd ${NOLIFER_REPO} && git pull"
echo "  cp agents/*.md ${OPENCODE_AGENTS_DIR}/"
echo
echo "To contribute review rules:"
echo "  Edit skills/*/SKILL.md and submit a PR"
echo
