#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
VENV="$SCRIPT_DIR/.venv-min"
ENV_FILE="$SCRIPT_DIR/.env.vibeproxy"

# ── Banner ────────────────────────────────────────────────────────
echo "╔════════════════════════════════════════════════════════╗"
echo "║  Cyber-AutoAgent: GPT-5.4 + VibeProxy + Ollama       ║"
echo "╚════════════════════════════════════════════════════════╝"
echo

# ── Load env ──────────────────────────────────────────────────────
if [[ -f "$ENV_FILE" ]]; then
  echo "✓ Found .env.vibeproxy configuration file"
  set -a
  source "$ENV_FILE"
  set +a
else
  echo "✗ Missing $ENV_FILE — copy .env.example and customize"
  exit 1
fi

# ── API key ───────────────────────────────────────────────────────
if [[ -z "${OPENAI_API_KEY:-}" ]]; then
  echo "⚠ OPENAI_API_KEY not configured in .env.vibeproxy"
  echo "⚠ You can also set it before running: export OPENAI_API_KEY=your_key"
  read -rp "Enter your VibeProxy API key: " OPENAI_API_KEY
  export OPENAI_API_KEY
fi

# ── Parse args ────────────────────────────────────────────────────
TARGET="${1:?Usage: $0 <target-url> <objective> [iterations]}"
OBJECTIVE="${2:?Usage: $0 <target-url> <objective> [iterations]}"
ITERATIONS="${3:-50}"

# ── Service checks ────────────────────────────────────────────────
echo
echo "Checking services..."

# VibeProxy
if curl -sf "http://localhost:8318" >/dev/null 2>&1 || curl -sf "http://localhost:8318/v1/models" >/dev/null 2>&1; then
  echo "  VibeProxy (localhost:8318)... ✓ Running"
else
  echo "  VibeProxy (localhost:8318)... ✗ Not reachable"
  echo "  Start VibeProxy first: https://github.com/automazeio/vibeproxy"
  exit 1
fi

# Ollama
OLLAMA_HOST="${OLLAMA_HOST:-http://localhost:11434}"
if curl -sf "$OLLAMA_HOST/api/version" >/dev/null 2>&1; then
  echo "  Ollama (localhost:11434)... ✓ Running"
else
  echo "  Ollama (localhost:11434)... ✗ Not reachable"
  echo "  Start Ollama first: ollama serve"
  exit 1
fi

# Embedding model
EMBED_MODEL="qwen3-embedding:0.6b"
if curl -sf "$OLLAMA_HOST/api/show" -d "{\"name\":\"$EMBED_MODEL\"}" >/dev/null 2>&1; then
  echo "  Embedding model ($EMBED_MODEL)... ✓ Available"
else
  echo "  Embedding model ($EMBED_MODEL)... ✗ Not found"
  echo "  Pull it: ollama pull $EMBED_MODEL"
  exit 1
fi

# ── Run ───────────────────────────────────────────────────────────
echo
echo "All services ready!"
echo
echo "Target:     $TARGET"
echo "Objective:  $OBJECTIVE"
echo "Iterations: $ITERATIONS"
echo "LLM:        openai/gpt-5.4 (via VibeProxy)"
echo "Embeddings: ollama/$EMBED_MODEL"
echo
echo "Starting assessment..."
echo

exec "$VENV/bin/python" -m cyberautoagent \
  --provider litellm \
  --model "openai/gpt-5.4" \
  --target "$TARGET" \
  --objective "$OBJECTIVE" \
  --iterations "$ITERATIONS"
