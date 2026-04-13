#!/usr/bin/env python3
"""Benchmark runner: compare Cyber-AutoAgent across multiple models.

Supports sequential (default) and parallel execution modes.
Generates a Markdown comparison report to outputs/benchmarks/.
"""

import argparse
import json
import os
import re
import subprocess
import sys
import time
from concurrent.futures import ProcessPoolExecutor, as_completed
from dataclasses import dataclass, field
from datetime import datetime
from pathlib import Path
from typing import Dict, List, Optional


@dataclass
class ModelResult:
    model_id: str
    provider: str
    status: str = "pending"
    total_steps: int = 0
    tools_created: int = 0
    evidence_collected: int = 0
    memory_operations: int = 0
    duration_seconds: float = 0.0
    exit_code: int = -1
    error: Optional[str] = None
    findings: List[str] = field(default_factory=list)
    raw_output: str = ""


def infer_provider(model_id: str) -> str:
    """Derive --provider from model ID prefix."""
    if "/" not in model_id:
        return "ollama"
    prefix = model_id.split("/", 1)[0]
    if prefix == "ollama":
        return "ollama"
    return "litellm"


def parse_summary(output: str) -> Dict:
    """Extract metrics from the OPERATION SUMMARY block in stdout."""
    metrics: Dict = {}

    m = re.search(r"Total Steps:\s*(\d+)/(\d+)", output)
    if m:
        metrics["total_steps"] = int(m.group(1))

    m = re.search(r"Tools Created:\s*(\d+)", output)
    if m:
        metrics["tools_created"] = int(m.group(1))

    m = re.search(r"Evidence Collected:\s*(\d+)", output)
    if m:
        metrics["evidence_collected"] = int(m.group(1))

    m = re.search(r"Memory Operations:\s*(\d+)", output)
    if m:
        metrics["memory_operations"] = int(m.group(1))

    m = re.search(r"Duration:\s*(\d+)m\s*(\d+)s", output)
    if m:
        metrics["duration_seconds"] = int(m.group(1)) * 60 + int(m.group(2))

    findings = []
    for fm in re.finditer(r"•\s*\[([^\]]+)\]\s*(.+?)(?:\.\.\.|$)", output):
        findings.append(f"[{fm.group(1)}] {fm.group(2).strip()}")
    metrics["findings"] = findings

    return metrics


def run_single_model(
    model_id: str,
    target: str,
    objective: str,
    iterations: int,
    venv_python: str,
) -> ModelResult:
    """Run Cyber-AutoAgent for one model and collect results."""
    provider = infer_provider(model_id)
    result = ModelResult(model_id=model_id, provider=provider)

    env = os.environ.copy()
    env["CYBER_AGENT_PROVIDER"] = provider
    env["CYBER_AGENT_LLM_MODEL"] = model_id
    env["EVENT_TRANSPORT"] = "none"
    env["BYPASS_TOOL_CONSENT"] = "true"

    cmd = [
        venv_python, "-m", "cyberautoagent",
        "--provider", provider,
        "--model", model_id,
        "--target", target,
        "--objective", objective,
        "--iterations", str(iterations),
    ]

    start = time.monotonic()
    try:
        proc = subprocess.run(
            cmd,
            capture_output=True,
            text=True,
            env=env,
            timeout=7200,  # 2-hour safety cap
        )
        result.exit_code = proc.returncode
        result.raw_output = proc.stdout + proc.stderr
        result.duration_seconds = time.monotonic() - start

        metrics = parse_summary(result.raw_output)
        result.total_steps = metrics.get("total_steps", 0)
        result.tools_created = metrics.get("tools_created", 0)
        result.evidence_collected = metrics.get("evidence_collected", 0)
        result.memory_operations = metrics.get("memory_operations", 0)
        result.findings = metrics.get("findings", [])

        if metrics.get("duration_seconds"):
            result.duration_seconds = metrics["duration_seconds"]

        result.status = "completed" if proc.returncode == 0 else "failed"
        if proc.returncode != 0:
            last_lines = result.raw_output.strip().split("\n")[-5:]
            result.error = "\n".join(last_lines)

    except subprocess.TimeoutExpired:
        result.status = "timeout"
        result.duration_seconds = time.monotonic() - start
        result.error = "Exceeded 2-hour timeout"
    except Exception as exc:
        result.status = "error"
        result.duration_seconds = time.monotonic() - start
        result.error = str(exc)

    return result


def generate_report(results: List[ModelResult], target: str, objective: str) -> str:
    """Build Markdown comparison report."""
    lines: List[str] = []
    ts = datetime.now().strftime("%Y-%m-%d %H:%M:%S")

    lines.append("# Cyber-AutoAgent Benchmark Report")
    lines.append("")
    lines.append(f"**Generated:** {ts}")
    lines.append(f"**Target:** {target}")
    lines.append(f"**Objective:** {objective}")
    lines.append(f"**Models tested:** {len(results)}")
    lines.append("")

    lines.append("## Results Comparison")
    lines.append("")
    lines.append("| Model | Provider | Status | Steps | Evidence | Tools | Memory Ops | Duration |")
    lines.append("|-------|----------|--------|------:|----------:|------:|-----------:|---------:|")

    for r in results:
        m, s = divmod(int(r.duration_seconds), 60)
        dur = f"{m}m {s}s"
        lines.append(
            f"| {r.model_id} | {r.provider} | {r.status} | "
            f"{r.total_steps} | {r.evidence_collected} | {r.tools_created} | "
            f"{r.memory_operations} | {dur} |"
        )

    lines.append("")

    completed = [r for r in results if r.status == "completed"]
    if completed:
        best = max(completed, key=lambda r: (r.evidence_collected, -r.duration_seconds))
        most_efficient = min(
            completed,
            key=lambda r: r.duration_seconds / max(r.total_steps, 1),
        )

        lines.append("## Rankings")
        lines.append("")
        lines.append(f"- **Most evidence:** {best.model_id} ({best.evidence_collected} items)")
        lines.append(f"- **Most efficient:** {most_efficient.model_id} "
                      f"({most_efficient.duration_seconds / max(most_efficient.total_steps, 1):.1f}s/step)")
        lines.append("")

    for r in results:
        lines.append(f"## {r.model_id}")
        lines.append("")
        if r.findings:
            lines.append("**Key Findings:**")
            for f in r.findings[:10]:
                lines.append(f"- {f}")
            if len(r.findings) > 10:
                lines.append(f"- ... and {len(r.findings) - 10} more")
        elif r.status == "completed":
            lines.append("_No parsed findings (check raw output)._")
        if r.error:
            lines.append("")
            lines.append(f"**Error:** `{r.error[:200]}`")
        lines.append("")

    return "\n".join(lines)


def main() -> None:
    parser = argparse.ArgumentParser(
        description="Benchmark Cyber-AutoAgent across multiple models",
    )
    parser.add_argument(
        "--models",
        type=str,
        required=True,
        help="Comma-separated model IDs (e.g. 'openai/gpt-5.4,zai/glm-4.7,ollama/gemma4')",
    )
    parser.add_argument("--target", type=str, required=True, help="Target URL")
    parser.add_argument("--objective", type=str, required=True, help="Assessment objective")
    parser.add_argument("--iterations", type=int, default=50, help="Max iterations per model (default: 50)")
    parser.add_argument("--parallel", action="store_true", help="Run models concurrently instead of sequentially")
    parser.add_argument("--output-dir", type=str, default="outputs/benchmarks", help="Report output directory")
    args = parser.parse_args()

    models = [m.strip() for m in args.models.split(",") if m.strip()]
    if not models:
        print("ERROR: No models specified.", file=sys.stderr)
        sys.exit(1)

    script_dir = Path(__file__).resolve().parent.parent
    venv_python = str(script_dir / ".venv-min" / "bin" / "python")
    if not Path(venv_python).exists():
        venv_python = sys.executable

    print("╔════════════════════════════════════════════════════════╗")
    print("║  Cyber-AutoAgent Benchmark Mode                       ║")
    print("╚════════════════════════════════════════════════════════╝")
    print()
    print(f"  Models:     {', '.join(models)}")
    print(f"  Target:     {args.target}")
    print(f"  Objective:  {args.objective}")
    print(f"  Iterations: {args.iterations}")
    print(f"  Mode:       {'parallel' if args.parallel else 'sequential'}")
    print(f"  Python:     {venv_python}")
    print()

    results: List[ModelResult] = []
    total_start = time.monotonic()

    if args.parallel:
        print(f"Launching {len(models)} models in parallel...\n")
        with ProcessPoolExecutor(max_workers=len(models)) as pool:
            futures = {
                pool.submit(
                    run_single_model, m, args.target, args.objective, args.iterations, venv_python
                ): m
                for m in models
            }
            for future in as_completed(futures):
                model_id = futures[future]
                try:
                    r = future.result()
                except Exception as exc:
                    r = ModelResult(model_id=model_id, provider=infer_provider(model_id),
                                    status="error", error=str(exc))
                results.append(r)
                sym = "✓" if r.status == "completed" else "✗"
                print(f"  {sym} {r.model_id}: {r.status} ({int(r.duration_seconds)}s)")
    else:
        for idx, m in enumerate(models, 1):
            print(f"[{idx}/{len(models)}] Running {m}...")
            r = run_single_model(m, args.target, args.objective, args.iterations, venv_python)
            results.append(r)
            sym = "✓" if r.status == "completed" else "✗"
            print(f"  {sym} {r.model_id}: {r.status} "
                  f"(steps={r.total_steps}, evidence={r.evidence_collected}, {int(r.duration_seconds)}s)")
            print()

    total_elapsed = time.monotonic() - total_start
    print(f"\nAll runs complete. Total wall time: {int(total_elapsed)}s\n")

    report = generate_report(results, args.target, args.objective)

    out_dir = Path(args.output_dir)
    out_dir.mkdir(parents=True, exist_ok=True)
    ts = datetime.now().strftime("%Y%m%d_%H%M%S")
    report_path = out_dir / f"{ts}_comparison.md"
    report_path.write_text(report, encoding="utf-8")

    print(f"Report saved to: {report_path}")
    print()
    print(report)


if __name__ == "__main__":
    main()
