"""Summarize CoreBench JSONL runs without first batches."""
import json
import statistics
import sys
from pathlib import Path

folder = Path(sys.argv[1])
runs = []
for path in sorted(folder.glob("run*.jsonl")):
    lines = [json.loads(line) for line in path.read_text(encoding="utf-8-sig").splitlines() if line.startswith("{")]
    if not any(line.get("type") == "complete" for line in lines):
        raise RuntimeError(f"Incomplete run: {path}")
    runs.append((path.name, lines))
names = sorted({row["name"] for _, lines in runs for row in lines if row.get("type") == "sample"})
summary = {"processes": len(runs), "benchmarks": [], "environments": [], "import_diagnostics": []}
for filename, lines in runs:
    summary["environments"].append({"file": filename, **next(row for row in lines if row.get("type") == "environment")})
    summary["import_diagnostics"].extend({"file": filename, **row} for row in lines if row.get("type") == "import_diagnostics")
for name in names:
    samples = [row for _, lines in runs for row in lines if row.get("type") == "sample" and row["name"] == name and row["sample"] >= 0]
    medians = [statistics.median(row["ns_per_op"] for row in lines if row.get("type") == "sample" and row["name"] == name and row["sample"] >= 0) for _, lines in runs]
    summary["benchmarks"].append({"name": name, "samples": len(samples), "median_ns_per_op": statistics.median(row["ns_per_op"] for row in samples),
        "min_ns_per_op": min(row["ns_per_op"] for row in samples), "max_ns_per_op": max(row["ns_per_op"] for row in samples),
        "process_medians_ns_per_op": medians, "median_bytes_per_op": statistics.median(row["bytes_per_op"] for row in samples),
        "checksums": sorted({row["checksum"] for row in samples})})
(folder / "summary.json").write_text(json.dumps(summary, indent=2) + "\n", encoding="utf-8")
for row in summary["benchmarks"]:
    print(f'{row["name"]}: {row["median_ns_per_op"] / 1e6:.6f} ms/op, {row["median_bytes_per_op"]:.1f} B/op, range {row["min_ns_per_op"] / 1e6:.6f}..{row["max_ns_per_op"] / 1e6:.6f}')
