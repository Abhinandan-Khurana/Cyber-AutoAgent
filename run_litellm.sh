#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
VENV="$SCRIPT_DIR/.venv-min"
ENV_FILE="$SCRIPT_DIR/.env.litellm"

echo "╔════════════════════════════════════════════════════════╗"
echo "║  Cyber-AutoAgent: Universal LiteLLM Launcher          ║"
echo "╚════════════════════════════════════════════════════════╝"
echo

if [[ -f "$ENV_FILE" ]]; then
  echo "✓ Found .env.litellm configuration file"
  set -a; source "$ENV_FILE"; set +a
else
  echo "✗ Missing $ENV_FILE"; exit 1
fi

MODEL="${1:?Usage: $0 <model-id> <target-url> <objective> [iterations]}"
TARGET="${2:?Usage: $0 <model-id> <target-url> <objective> [iterations]}"
OBJECTIVE="${3:?Usage: $0 <model-id> <target-url> <objective> [iterations]}"
ITERATIONS="${4:-50}"

export CYBER_AGENT_LLM_MODEL="$MODEL"

PREFIX="${MODEL%%/*}"

declare -A KEY_MAP=(
  [openai]="OPENAI_API_KEY"
  [anthropic]="ANTHROPIC_API_KEY"
  [gemini]="GEMINI_API_KEY"
  [azure]="AZURE_API_KEY"
  [cohere]="COHERE_API_KEY"
  [zai]="ZAI_API_KEY"
  [minimax]="MINIMAX_API_KEY"
  [moonshot]="MOONSHOT_API_KEY"
)

REQUIRED_KEY="${KEY_MAP[$PREFIX]:-}"

if [[ -n "$REQUIRED_KEY" ]]; then
  if [[ -z "${!REQUIRED_KEY:-}" ]]; then
    echo "✗ $REQUIRED_KEY is required for $PREFIX/ models but not set."
    echo "  Export it first:  export $REQUIRED_KEY=your_key"
    exit 1
  fi
  echo "✓ $REQUIRED_KEY is set"
fi

OLLAMA_HOST="${OLLAMA_HOST:-http://localhost:11434}"
echo
echo "Checking Ollama (needed for embeddings + memory)..."
if curl -sf "$OLLAMA_HOST/api/version" >/dev/null 2>&1; then
  echo "  Ollama server... ✓ Running"
else
  echo "  Ollama server... ✗ Not reachable at $OLLAMA_HOST"
  echo "  Start it: ollama serve"
  exit 1
fi

EMBED_MODEL="${CYBER_AGENT_EMBEDDING_MODEL:-ollama/qwen3-embedding:0.6b}"
EMBED_SHORT="${EMBED_MODEL#ollama/}"
if curl -sf "$OLLAMA_HOST/api/show" -d "{\"name\":\"$EMBED_SHORT\"}" >/dev/null 2>&1; then
  echo "  Embedding model ($EMBED_SHORT)... ✓ Available"
else
  echo "  Embedding model ($EMBED_SHORT)... ✗ Not found"
  echo "  Pull it: ollama pull $EMBED_SHORT"
  exit 1
fi

echo
echo "Target:     $TARGET"
echo "Objective:  $OBJECTIVE"
echo "Iterations: $ITERATIONS"
echo "LLM:        $MODEL"
echo "Embeddings: $EMBED_MODEL"
echo
echo "Starting assessment..."
echo

exec "$VENV/bin/python" -m cyberautoagent \
  --provider litellm \
  --model "$MODEL" \
  --target "$TARGET" \
  --objective "$OBJECTIVE" \
  --iterations "$ITERATIONS"
