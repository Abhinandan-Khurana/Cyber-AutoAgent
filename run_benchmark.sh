#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
VENV="$SCRIPT_DIR/.venv-min"
PYTHON="$VENV/bin/python"

echo "╔════════════════════════════════════════════════════════╗"
echo "║  Cyber-AutoAgent: Benchmark Launcher                  ║"
echo "╚════════════════════════════════════════════════════════╝"
echo

if [[ ! -x "$PYTHON" ]]; then
  echo "✗ Virtual environment not found at $VENV"
  echo "  Create it first: python3.11 -m venv $VENV && $VENV/bin/pip install -e ."
  exit 1
fi

# ── Load base LiteLLM env if available ──────────────────────────
for env_file in "$SCRIPT_DIR/.env.litellm" "$SCRIPT_DIR/.env.vibeproxy"; do
  if [[ -f "$env_file" ]]; then
    echo "✓ Loading $(basename "$env_file")"
    set -a; source "$env_file"; set +a
    break
  fi
done

# ── Parse named arguments ──────────────────────────────────────
MODELS=""
TARGET=""
OBJECTIVE=""
ITERATIONS=50
PARALLEL_FLAG=""
OUTPUT_DIR=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    --models)     MODELS="$2";     shift 2 ;;
    --target)     TARGET="$2";     shift 2 ;;
    --objective)  OBJECTIVE="$2";  shift 2 ;;
    --iterations) ITERATIONS="$2"; shift 2 ;;
    --parallel)   PARALLEL_FLAG="--parallel"; shift ;;
    --output-dir) OUTPUT_DIR="$2"; shift 2 ;;
    *)            echo "Unknown arg: $1"; exit 1 ;;
  esac
done

if [[ -z "$MODELS" || -z "$TARGET" || -z "$OBJECTIVE" ]]; then
  echo "Usage: $0 --models 'model1,model2' --target URL --objective OBJ [--iterations N] [--parallel] [--output-dir DIR]"
  echo
  echo "Examples:"
  echo "  $0 --models 'openai/gpt-5.4,ollama/gemma4' --target 'https://testfire.net/' --objective 'Security assessment'"
  echo "  $0 --models 'zai/glm-4.7,moonshot/kimi-k2.5,minimax/MiniMax-M2.5' --target 'https://testfire.net/' --objective 'Security assessment' --parallel"
  exit 1
fi

# ── Pre-flight: check Ollama (needed for embeddings in all modes) ──
OLLAMA_HOST="${OLLAMA_HOST:-http://localhost:11434}"
echo
echo "Pre-flight checks..."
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

# ── Check API keys for requested models ────────────────────────
IFS=',' read -ra MODEL_LIST <<< "$MODELS"
for m in "${MODEL_LIST[@]}"; do
  m="$(echo "$m" | xargs)"
  PREFIX="${m%%/*}"
  case "$PREFIX" in
    openai)    [[ -z "${OPENAI_API_KEY:-}"    ]] && echo "⚠ OPENAI_API_KEY not set (needed for $m)" ;;
    anthropic) [[ -z "${ANTHROPIC_API_KEY:-}"  ]] && echo "⚠ ANTHROPIC_API_KEY not set (needed for $m)" ;;
    zai)       [[ -z "${ZAI_API_KEY:-}"        ]] && echo "⚠ ZAI_API_KEY not set (needed for $m)" ;;
    minimax)   [[ -z "${MINIMAX_API_KEY:-}"    ]] && echo "⚠ MINIMAX_API_KEY not set (needed for $m)" ;;
    moonshot)  [[ -z "${MOONSHOT_API_KEY:-}"   ]] && echo "⚠ MOONSHOT_API_KEY not set (needed for $m)" ;;
    gemini)    [[ -z "${GEMINI_API_KEY:-}"     ]] && echo "⚠ GEMINI_API_KEY not set (needed for $m)" ;;
  esac
done

echo
echo "Starting benchmark..."
echo

CMD=("$PYTHON" "$SCRIPT_DIR/src/benchmark_runner.py"
  --models "$MODELS"
  --target "$TARGET"
  --objective "$OBJECTIVE"
  --iterations "$ITERATIONS"
)

[[ -n "$PARALLEL_FLAG" ]] && CMD+=("$PARALLEL_FLAG")
[[ -n "$OUTPUT_DIR" ]]    && CMD+=(--output-dir "$OUTPUT_DIR")

exec "${CMD[@]}"
