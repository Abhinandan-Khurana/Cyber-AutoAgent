#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
VENV="$SCRIPT_DIR/.venv-min"
ENV_FILE="$SCRIPT_DIR/.env.ollama"

echo "╔════════════════════════════════════════════════════════╗"
echo "║  Cyber-AutoAgent: Local Ollama Mode (gemma4)          ║"
echo "╚════════════════════════════════════════════════════════╝"
echo

if [[ -f "$ENV_FILE" ]]; then
  echo "✓ Found .env.ollama configuration file"
  set -a; source "$ENV_FILE"; set +a
else
  echo "✗ Missing $ENV_FILE"; exit 1
fi

TARGET="${1:?Usage: $0 <target-url> <objective> [iterations]}"
OBJECTIVE="${2:?Usage: $0 <target-url> <objective> [iterations]}"
ITERATIONS="${3:-50}"

OLLAMA_HOST="${OLLAMA_HOST:-http://localhost:11434}"
LLM_MODEL="${CYBER_AGENT_LLM_MODEL:-gemma4}"
EMBED_MODEL="${CYBER_AGENT_EMBEDDING_MODEL:-qwen3-embedding:0.6b}"

echo "Checking Ollama services..."

if curl -sf "$OLLAMA_HOST/api/version" >/dev/null 2>&1; then
  echo "  Ollama server... ✓ Running"
else
  echo "  Ollama server... ✗ Not reachable at $OLLAMA_HOST"
  echo "  Start it: ollama serve"
  exit 1
fi

for model in "$LLM_MODEL" "$EMBED_MODEL"; do
  if curl -sf "$OLLAMA_HOST/api/show" -d "{\"name\":\"$model\"}" >/dev/null 2>&1; then
    echo "  Model $model... ✓ Available"
  else
    echo "  Model $model... ✗ Not found"
    echo "  Pull it: ollama pull $model"
    exit 1
  fi
done

echo
echo "All models ready!"
echo
echo "Target:     $TARGET"
echo "Objective:  $OBJECTIVE"
echo "Iterations: $ITERATIONS"
echo "LLM:        $LLM_MODEL (local)"
echo "Embeddings: $EMBED_MODEL (local)"
echo
echo "Starting assessment..."
echo

exec "$VENV/bin/python" -m cyberautoagent \
  --provider ollama \
  --model "$LLM_MODEL" \
  --target "$TARGET" \
  --objective "$OBJECTIVE" \
  --iterations "$ITERATIONS"
