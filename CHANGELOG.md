# Changelog

All notable changes to Cyber-AutoAgent are documented in this file.

## [Unreleased] - 2026-04-13

### Added

#### Multi-Model & Cloud Provider Support
- **Z.AI (Zhipu)** support via LiteLLM — use `zai/glm-4.7` with `ZAI_API_KEY`
- **MiniMax** support via LiteLLM — use `minimax/MiniMax-M2.5` with `MINIMAX_API_KEY`
- **Moonshot/Kimi** support via LiteLLM — use `moonshot/kimi-k2.5` with `MOONSHOT_API_KEY`
- API key validation in `_validate_litellm_requirements()` for all three new providers
- `MEM0_PROVIDER_MAP` entries for `zai`, `minimax`, `moonshot` (fall back to Ollama for memory operations)

#### Ollama-Only Mode
- `.env.ollama` configuration for fully local mode with `gemma4` LLM and `qwen3-embedding:0.6b` embeddings
- `run_ollama.sh` launcher with pre-flight checks for Ollama server and model availability

#### Universal LiteLLM Launcher
- `.env.litellm` base configuration for any LiteLLM-supported model
- `run_litellm.sh` universal launcher — accepts any model ID as the first argument, auto-detects provider prefix, validates API keys, and checks Ollama for embeddings

#### VibeProxy + GPT-5.4 Support (prior session)
- `.env.vibeproxy` configuration for GPT-5.4 via VibeProxy (`localhost:8318`)
- `run_vibeproxy.sh` launcher with VibeProxy and Ollama service checks
- `strands` SDK patch for GPT-5.4 reasoning content (missing `signature` field)
- GPT-5 family temperature enforcement (`temperature=1.0`, no `top_p`)
- `EVENT_TRANSPORT=none` support to suppress `__CYBER_EVENT__` JSON in CLI mode
- `NullEmitter` in event system for clean CLI output
- Ollama embedding support in `get_mem0_service_config()` with correct dimensions (1024 for `qwen3-embedding:0.6b`)

#### Benchmark / Comparison Mode
- `src/benchmark_runner.py` — orchestrator that runs the same assessment across multiple models
  - Sequential mode (default): runs models one-by-one
  - Parallel mode (`--parallel`): runs all models concurrently via `ProcessPoolExecutor`
  - Parses `OPERATION SUMMARY` block from each run for metrics
  - Generates Markdown comparison reports with results table, rankings, and per-model findings
- `run_benchmark.sh` — launcher with named arguments, pre-flight checks, and API key warnings
- Reports output to `outputs/benchmarks/YYYYMMDD_HHMMSS_comparison.md`

### Changed

#### Reasoning Model Handling
- Renamed `is_gpt5` to `is_reasoning_model` in `_create_litellm_model()` — now also covers `kimi-k2.5`, `glm-4.7`, and `MiniMax-M2.5` for proper temperature/parameter handling
- `litellm.drop_params = True` set globally as safety net for unsupported model parameters

#### Configuration
- `EMBEDDING_DIMENSIONS` updated with `qwen3-embedding:0.6b: 1024` and `ollama/qwen3-embedding:0.6b: 1024`
- `MEM0_PROVIDER_MAP` expanded with `ollama`, `zai`, `minimax`, `moonshot` entries
- Mem0 embedder config correctly strips `ollama/` prefix and sets `ollama_base_url`
- Mem0 LLM config correctly strips `openai/` prefix when LiteLLM is the server

### Documentation

- **README.md**: Added Cloud Provider Quick Reference table, Launcher Scripts section, Benchmark Mode section, updated project structure and key files table, expanded LiteLLM prerequisites with Z.AI/MiniMax/Moonshot examples
- **`.env.example`**: Added Z.AI, MiniMax, Moonshot examples; added Ollama-only and cloud+local-embeddings example configs; added `EVENT_TRANSPORT` documentation
- **`docs/user-instructions.md`**: Added Launcher Scripts section (Ollama, LiteLLM, VibeProxy, Benchmark), expanded LiteLLM provider credentials list
- **`docs/README.md`**: Added Quick Navigation entries for multi-model comparison and launcher scripts
- **`CHANGELOG.md`**: Created this file

### Files Added

| File | Purpose |
|------|---------|
| `.env.ollama` | Ollama-only mode configuration |
| `.env.litellm` | Universal LiteLLM base configuration |
| `.env.vibeproxy` | VibeProxy + GPT-5.4 configuration |
| `run_ollama.sh` | Ollama-only launcher |
| `run_litellm.sh` | Universal LiteLLM launcher |
| `run_vibeproxy.sh` | VibeProxy launcher |
| `run_benchmark.sh` | Benchmark mode launcher |
| `src/benchmark_runner.py` | Benchmark orchestrator module |
| `CHANGELOG.md` | This changelog |

### Files Modified

| File | Changes |
|------|---------|
| `src/modules/config/manager.py` | Added provider validation, MEM0_PROVIDER_MAP entries, embedding dimensions |
| `src/modules/agents/cyber_autoagent.py` | Reasoning model temperature handling, `litellm.drop_params` |
| `src/modules/handlers/events/emitters.py` | NullEmitter for `EVENT_TRANSPORT=none` |
| `src/modules/config/environment.py` | Guarded `__CYBER_EVENT__` print statements |
| `README.md` | Multi-model docs, launcher scripts, benchmark mode |
| `.env.example` | New provider examples, new config sections |
| `docs/user-instructions.md` | Launcher scripts, benchmark mode, provider credentials |
| `docs/README.md` | Quick navigation updates |
