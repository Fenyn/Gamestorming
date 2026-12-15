#!/usr/bin/env python3
"""Self-test for mutate.py. Runs it on the fixture project and checks the outcome."""

import hashlib
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
FIXTURE = HERE / "fixture"
LINE_RE = re.compile(r"^(killed|survived|invalid|timeout)\s+(logic|default)\s+(\S+):(\d+)\s+(.*)$")

STRONG = {"tier", "capped_sum", "can_cast", "damage_after_armor", "count_to"}
LOOP_FUNC = "count_to"
WEAK = "is_lethal"
INVALID_FUNC = "label"
LOGIC_MUTANTS = 34
# calc.gd lines 4 to 6: `const TIER_EDGES = [10, 50,` / `100]` / `var floor_hp = 1`. One mutant each for 10, 50, 100 and 1.
DEFAULT_LINES = [4, 4, 5, 6]


def fail(reason: str) -> int:
	print("SELFTEST: FAIL " + reason)
	return 1


def snapshot(root: Path) -> dict:
	snap: dict = {}
	for p in sorted(root.rglob("*")):
		if p.is_file():
			snap[p.relative_to(root).as_posix()] = hashlib.sha256(p.read_bytes()).hexdigest()
		else:
			snap[p.relative_to(root).as_posix() + "/"] = ""
	return snap


def function_map(path: Path) -> dict:
	"""Line number to function name for calc.gd."""
	out: dict = {}
	name = ""
	for i, line in enumerate(path.read_text(encoding="utf-8").split("\n")):
		m = re.match(r"(?:static )?func (\w+)", line)
		if m:
			name = m.group(1)
		elif line and not line.startswith(("\t", " ")) and not line.startswith("#"):
			name = ""
		out[i + 1] = name
	return out


def stray_processes() -> list:
	cmd = ("Get-CimInstance Win32_Process | Where-Object { $_.CommandLine -like '*gemellion-mutation*' "
			"-and $_.Name -like '*Godot*' } | ForEach-Object { $_.ProcessId }")
	r = subprocess.run(["powershell", "-NoProfile", "-Command", cmd], capture_output=True, text=True)
	return [x for x in r.stdout.split() if x.strip()]


def baseline_checks(out: str) -> int:
	m = re.search(r"baseline green: (\d+) checks", out)
	return int(m.group(1)) if m else -1


def runner_args_problem(full_checks: int) -> str:
	"""Empty when both spellings of --runner-args reach the fixture run, else the reason."""
	report = Path(tempfile.gettempdir()) / "gemellion-mutation-selftest-args.md"
	base = [sys.executable, str(HERE / "mutate.py"), "--project", str(FIXTURE), "--files", "core/calc.gd",
			"--max", "1", "--timeout", "8", "--report", str(report)]
	for spelling in (["--runner-args", "--only=strong"], ["--runner-args=--only=strong"]):
		r = subprocess.run(base + spelling, capture_output=True, text=True, encoding="utf-8", errors="replace")
		got = baseline_checks(r.stdout)
		if r.returncode != 0 or got < 1:
			return "runner args %s: exit %d\n%s" % (spelling, r.returncode, r.stdout[-800:])
		if got >= full_checks:
			return "runner args %s did not narrow the fixture run (%d checks, full run %d)" % (spelling, got, full_checks)
	r = subprocess.run(base + ["--runner-args=--only=nosuch"], capture_output=True, text=True, encoding="utf-8", errors="replace")
	if r.returncode != 2 or "baseline is red" not in r.stdout:
		return "a runner argument the fixture refuses should turn the baseline red (exit %d)\n%s" % (r.returncode, r.stdout[-800:])
	return ""


def main() -> int:
	before = snapshot(FIXTURE)
	report = Path(tempfile.gettempdir()) / "gemellion-mutation-selftest-report.md"
	cmd = [sys.executable, str(HERE / "mutate.py"), "--project", str(FIXTURE), "--files", "core/calc.gd",
			"--max", "1000", "--seed", "1", "--timeout", "8", "--keep", "--report", str(report)]
	r = subprocess.run(cmd, capture_output=True, text=True, encoding="utf-8", errors="replace")
	out = r.stdout
	if r.returncode != 0:
		return fail("mutate.py exit %d\n%s" % (r.returncode, out[-1500:] + r.stderr[-500:]))
	if "baseline green" not in out:
		return fail("baseline is not green\n" + out[-1500:])

	funcs = function_map(FIXTURE / "core" / "calc.gd")
	rows: list = []
	default_rows: list = []
	for line in out.splitlines():
		m = LINE_RE.match(line)
		if m:
			row = (m.group(1), m.group(3), int(m.group(4)), m.group(5).strip())
			(default_rows if m.group(2) == "default" else rows).append(row)
	if not rows:
		return fail("no mutant lines parsed\n" + out[-1500:])
	if len(rows) != LOGIC_MUTANTS:
		return fail("logic mutants: %d, want %d (the declarations must not change the logic sample)" % (len(rows), LOGIC_MUTANTS))
	if sorted(x[2] for x in default_rows) != DEFAULT_LINES:
		return fail("default mutants on lines %r, want %r (calc.gd lines 4 to 6 hold the declarations)" % (
				sorted(x[2] for x in default_rows), DEFAULT_LINES))
	if "DEFAULTS: %d/%d killed" % (sum(1 for x in default_rows if x[0] in ("killed", "timeout")),
			sum(1 for x in default_rows if x[0] != "invalid")) not in out:
		return fail("DEFAULTS line is missing or wrong")
	if "LOGIC SCORE:" not in out:
		return fail("no LOGIC SCORE line")
	if out.find("LOGIC SURVIVORS") < 0 or out.find("DEFAULT SURVIVORS") < out.find("LOGIC SURVIVORS"):
		return fail("survivor headings missing or out of order")

	strong_rows = [x for x in rows if funcs.get(x[2]) in STRONG]
	if len(strong_rows) < 15:
		return fail("too few mutants in strong functions: %d" % len(strong_rows))
	for status, _f, ln, desc in strong_rows:
		if status == "killed" or (status == "timeout" and funcs.get(ln) == LOOP_FUNC):
			continue
		return fail("strong mutant not killed: %s line %d %s" % (status, ln, desc))

	timeouts = [x for x in rows if x[0] == "timeout"]
	if not timeouts:
		return fail("no mutant was classed timeout")
	for status, _f, ln, desc in timeouts:
		if funcs.get(ln) != LOOP_FUNC:
			return fail("timeout outside the loop function: line %d %s" % (ln, desc))
		print("seen: %s %s:%d %s" % (status, _f, ln, desc))
	last_timeout = max(i for i, x in enumerate(rows) if x[0] == "timeout")
	if last_timeout == len(rows) - 1:
		return fail("run did not continue after the timeout")
	counts: dict = {}
	for x in rows:
		counts[x[0]] = counts.get(x[0], 0) + 1
	num = counts.get("killed", 0) + counts.get("timeout", 0)
	den = num + counts.get("survived", 0)
	if "MUTATION SCORE: %d/%d" % (num, den) not in out:
		return fail("score line does not count timeouts as killed (want %d/%d)" % (num, den))

	m = re.search(r"scratch kept: (.+)", out)
	if not m:
		return fail("scratch path not printed")
	scratch = Path(m.group(1).strip())
	copied = scratch / "project" / "core" / "calc.gd"
	same = copied.is_file() and copied.read_bytes() == (FIXTURE / "core" / "calc.gd").read_bytes()
	if os.name == "nt":
		left = stray_processes()
		if left:
			return fail("godot processes left running: " + ", ".join(left))
	shutil.rmtree(scratch, ignore_errors=True)
	if not same:
		return fail("the copy's calc.gd was not restored after the run")

	weak_rows = [x for x in rows if funcs.get(x[2]) == WEAK]
	survivors = [(ln, desc) for status, _f, ln, desc in weak_rows if status == "survived"]
	if len(survivors) != 1 or survivors[0][1] != "'>=' -> '>'":
		return fail("weak function survivors are %r, want exactly the '>=' -> '>' mutant" % survivors)
	for status, _f, ln, desc in weak_rows:
		if status not in ("killed", "survived"):
			return fail("unexpected weak status %s %s" % (status, desc))
	all_survivors = [x for x in rows if x[0] == "survived"]
	if len(all_survivors) != 1:
		return fail("expected 1 survivor in total, got %d" % len(all_survivors))

	invalid_rows = [x for x in rows if x[0] == "invalid"]
	if not invalid_rows:
		return fail("no mutant was classed invalid")
	for status, _f, ln, desc in invalid_rows:
		if funcs.get(ln) != INVALID_FUNC:
			return fail("invalid mutant outside the parse-breaking function: line %d" % ln)

	if "MUTATION SCORE:" not in out:
		return fail("no score line")
	if not report.is_file():
		return fail("report file not written")

	problem = runner_args_problem(baseline_checks(out))
	if problem:
		return fail(problem)

	if snapshot(FIXTURE) != before:
		return fail("fixture folder changed")
	if os.name == "nt":
		left = stray_processes()
		if left:
			return fail("godot processes left running: " + ", ".join(left))
	print("SELFTEST: PASS")
	return 0


if __name__ == "__main__":
	sys.exit(main())
