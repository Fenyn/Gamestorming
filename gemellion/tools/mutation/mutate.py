#!/usr/bin/env python3
"""Mutation check for Gemellion GDScript modules. See README.md in this folder."""

import argparse
import datetime
import os
import random
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

DEFAULT_GODOT = r"G:\Godot\Godot_v4.6.2-stable_win64_GDSCRIPTONLY.exe"
GEMELLION = Path(__file__).resolve().parents[2]

COPY_SKIP = {"tools/shots", "tools/mutation/fixture", "build", "reports"}

SKIP_PREFIXES = ("class_name", "extends", "signal", "@", "func ", "static func ")
CALL_SKIP = re.compile(r"\b(push_error|push_warning|print|printerr|printraw|print_rich|assert)\s*\(")
PARSE_ERR = re.compile(r"Parse Error|Compile Error|Failed to compile")
KEYWORDS = {"return", "and", "or", "not", "in", "if", "elif", "while", "else", "match",
			"is", "as", "await", "for", "when"}
PLACEHOLDER = "\x01"

OP_RE = re.compile(r"->|<<=?|>>=?|<=|>=|==|!=|<|>|\+=|-=|\+|-|\*\*=?|\*=|\*")
INT_RE = re.compile(r"(?<![\w.\x01])\d+(?![\w.])")
WORD_RE = re.compile(r"\b(and|or|true|false)\b")
NOT_RE = re.compile(r"\bnot\s+")

DECL_RE = re.compile(r"(static\s+)?(var|const)\s")

REL_MAP = {"<": "<=", "<=": "<", ">": ">=", ">=": ">", "==": "!=", "!=": "=="}


class Mutant:
	def __init__(self, file: str, line_no: int, start: int, end: int, repl: str, desc: str,
			original: str, mutated: str) -> None:
		self.file = file
		self.line_no = line_no
		self.start = start
		self.end = end
		self.repl = repl
		self.desc = desc
		self.original = original
		self.mutated = mutated
		self.status = ""
		self.kind = "logic"


def mask_line(line: str, in_triple: str) -> tuple:
	"""Return (masked code, code_end, triple state after the line). Strings become placeholders,
	comments are cut off."""
	out: list = []
	i = 0
	n = len(line)
	triple = in_triple
	while i < n:
		c = line[i]
		if triple:
			if line.startswith(triple, i):
				out.append(PLACEHOLDER * 3)
				i += 3
				triple = ""
			else:
				out.append(PLACEHOLDER)
				i += 1
			continue
		if c == "#":
			return "".join(out), i, triple
		if c in "\"'":
			if line.startswith(c * 3, i):
				triple = c * 3
				out.append(PLACEHOLDER * 3)
				i += 3
				continue
			j = i + 1
			while j < n and line[j] != c:
				if line[j] == "\\":
					j += 1
				j += 1
			j = min(j + 1, n)
			out.append(PLACEHOLDER * (j - i))
			i = j
			continue
		out.append(c)
		i += 1
	return "".join(out), n, triple


def paren_depth(masked: str) -> int:
	return sum(masked.count(c) for c in "([{") - sum(masked.count(c) for c in ")]}")


def is_binary_at(masked: str, pos: int) -> bool:
	j = pos - 1
	while j >= 0 and masked[j] in " \t":
		j -= 1
	if j < 0:
		return False
	c = masked[j]
	if c in ")]}" or c == PLACEHOLDER:
		return True
	if c.isalnum() or c == "_":
		k = j
		while k >= 0 and (masked[k].isalnum() or masked[k] == "_"):
			k -= 1
		return masked[k + 1:j + 1] not in KEYWORDS
	return False


def find_sites(rel: str, text: str) -> list:
	lines = text.split("\n")
	sites: list = []
	triple = ""
	sig_depth = 0
	ret_type = ""
	sig_text = ""
	in_sig = False
	inner = False
	decl_cont = 0
	for idx, line in enumerate(lines):
		line_no = idx + 1
		masked, code_end, triple = mask_line(line, triple)
		stripped = line.strip()
		code = masked.strip()
		if in_sig:
			sig_text += " " + code
			sig_depth += paren_depth(masked)
			if sig_depth <= 0:
				in_sig = False
				m = re.search(r"->\s*(\w+)", sig_text)
				ret_type = m.group(1) if m else ""
			continue
		if not code:
			continue
		indent = len(line) - len(line.lstrip("\t"))
		if indent == 0:
			inner = stripped.startswith("class ")
		kind = "logic"
		if decl_cont > 0:
			kind = "default"
			decl_cont = max(0, decl_cont + paren_depth(masked))
		elif indent == (1 if inner else 0) and DECL_RE.match(stripped):
			kind = "default"
			decl_cont = max(0, paren_depth(masked))
		first = len(sites)
		if stripped.startswith(("func ", "static func ")):
			sig_text = code
			sig_depth = paren_depth(masked)
			if sig_depth > 0:
				in_sig = True
			else:
				m = re.search(r"->\s*(\w+)", sig_text)
				ret_type = m.group(1) if m else ""
			continue
		if stripped.startswith(SKIP_PREFIXES) or CALL_SKIP.search(masked):
			continue
		code_part = line[:code_end]

		def add(s: int, e: int, repl: str, desc: str) -> None:
			mutated = line[:s] + repl + line[e:]
			sites.append(Mutant(rel, line_no, s, e, repl, desc, line, mutated))

		for m in OP_RE.finditer(masked):
			op = m.group(0)
			s, e = m.span()
			if op in REL_MAP:
				add(s, e, REL_MAP[op], "'%s' -> '%s'" % (op, REL_MAP[op]))
			elif op in ("+", "-") and is_binary_at(masked, s):
				other = "-" if op == "+" else "+"
				add(s, e, other, "'%s' -> '%s'" % (op, other))
			elif op == "+=":
				add(s, e, "-=", "'+=' -> '-='")
			elif op == "-=":
				add(s, e, "+=", "'-=' -> '+='")
			elif op == "*" and is_binary_at(masked, s):
				add(s, e, "+", "'*' -> '+'")
		for m in WORD_RE.finditer(masked):
			w = m.group(0)
			other = {"and": "or", "or": "and", "true": "false", "false": "true"}[w]
			add(m.start(), m.end(), other, "'%s' -> '%s'" % (w, other))
		for m in NOT_RE.finditer(masked):
			add(m.start(), m.end(), "", "'not' removed")
		for m in INT_RE.finditer(masked):
			v = int(m.group(0))
			new = "1" if v == 0 else "0" if v == 1 else str(v + 1)
			add(m.start(), m.end(), new, "'%s' -> '%s'" % (m.group(0), new))
		if ret_type in ("bool", "int") and re.match(r"return\s+\S", code) and paren_depth(masked) == 0:
			expr = code[len("return"):].strip()
			choices = ["false", "true"] if ret_type == "bool" else ["0"]
			indent = line[:len(line) - len(line.lstrip())]
			for ch in choices:
				if expr != ch:
					mutated = indent + "return " + ch + line[code_end:]
					sites.append(Mutant(rel, line_no, 0, len(line), mutated, "'%s' -> 'return %s'" % (code_part.strip(), ch),
							line, mutated))
		for s in sites[first:]:
			s.kind = kind
	seen: set = set()
	unique: list = []
	for s in sites:
		key = (s.line_no, s.mutated)
		if key in seen or s.mutated == s.original:
			continue
		seen.add(key)
		unique.append(s)
	return unique


def apply_mutant(text: str, m: Mutant) -> str:
	lines = text.split("\n")
	if m.start == 0 and m.end == len(m.original) and m.repl == m.mutated:
		lines[m.line_no - 1] = m.mutated
	else:
		lines[m.line_no - 1] = m.original[:m.start] + m.repl + m.original[m.end:]
	return "\n".join(lines)


def allocate(counts: dict, total_max: int) -> dict:
	files = [f for f in counts if counts[f] > 0]
	if not files:
		return {}
	total_sites = sum(counts[f] for f in files)
	if total_sites <= total_max:
		return {f: counts[f] for f in files}
	quota = {f: min(counts[f], max(1, round(total_max * counts[f] / total_sites))) for f in files}
	while sum(quota.values()) > total_max:
		big = max((f for f in files if quota[f] > 1), key=lambda f: quota[f], default=None)
		if big is None:
			break
		quota[big] -= 1
	while sum(quota.values()) < total_max:
		room = [f for f in files if quota[f] < counts[f]]
		if not room:
			break
		pick = max(room, key=lambda f: counts[f] - quota[f])
		quota[pick] += 1
	return quota


def kill_tree(proc: subprocess.Popen) -> None:
	try:
		if os.name == "nt":
			subprocess.run(["taskkill", "/F", "/T", "/PID", str(proc.pid)],
					stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
		else:
			proc.kill()
	except Exception:
		pass


class Runner:
	def __init__(self, godot: str, project: Path, runner: str, runner_args: str, timeout: int) -> None:
		self.godot = godot
		self.project = project
		self.runner = runner
		self.runner_args = runner_args.split() if runner_args else []
		self.timeout = timeout
		self.proc = None

	def run(self, args: list, timeout: int) -> tuple:
		"""Return (exit code, combined output, timed_out)."""
		flags = subprocess.CREATE_NO_WINDOW if os.name == "nt" else 0
		self.proc = subprocess.Popen([self.godot] + args, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
				stdin=subprocess.DEVNULL, creationflags=flags)
		try:
			try:
				out, _ = self.proc.communicate(timeout=timeout)
				return self.proc.returncode, out.decode("utf-8", errors="replace"), False
			except subprocess.TimeoutExpired:
				kill_tree(self.proc)
				try:
					out, _ = self.proc.communicate(timeout=10)
				except Exception:
					out = b""
				return -1, out.decode("utf-8", errors="replace"), True
		except BaseException:
			kill_tree(self.proc)
			raise
		finally:
			self.proc = None

	def suite(self, timeout: int) -> tuple:
		args = ["--headless", "--path", str(self.project), "-s", self.runner]
		if self.runner_args:
			args += ["--"] + self.runner_args
		return self.run(args, timeout)

	def import_project(self) -> tuple:
		return self.run(["--headless", "--path", str(self.project), "--import"], 300)


def classify(rc: int, out: str, timed_out: bool, rel: str) -> str:
	if timed_out:
		return "timeout"
	if PARSE_ERR.search(out) and Path(rel).name in out:
		return "invalid"
	if rc == 0 and "TEST RESULT: PASS" in out:
		return "survived"
	return "killed"


def tail(out: str, n: int = 15) -> str:
	return "\n".join(out.strip().splitlines()[-n:])


def copy_project(src: Path, dst: Path) -> None:
	def ignore(dirpath: str, names: list) -> list:
		rel = Path(dirpath).relative_to(src).as_posix()
		skipped = []
		for nm in names:
			r = nm if rel == "." else rel + "/" + nm
			if r in COPY_SKIP:
				skipped.append(nm)
		return skipped
	shutil.copytree(src, dst, ignore=ignore)


def join_runner_args(argv: list) -> list:
	"""argparse refuses `--runner-args "--suite=unit"` because the value starts with `--`.
	Rewrite the two-token form into `--runner-args=--suite=unit` before parsing."""
	out: list = []
	i = 0
	while i < len(argv):
		if argv[i] == "--runner-args" and i + 1 < len(argv):
			out.append("--runner-args=" + argv[i + 1])
			i += 2
		else:
			out.append(argv[i])
			i += 1
	return out


def main() -> int:
	try:
		sys.stdout.reconfigure(encoding="utf-8", errors="replace")
	except Exception:
		pass
	ap = argparse.ArgumentParser()
	ap.add_argument("--project", default=str(GEMELLION))
	ap.add_argument("--files", nargs="+", required=True)
	ap.add_argument("--max", type=int, default=60, help="most logic mutants to run")
	ap.add_argument("--max-defaults", type=int, default=10, help="most default-declaration mutants to run")
	ap.add_argument("--seed", type=int, default=1)
	ap.add_argument("--timeout", type=int, default=60)
	ap.add_argument("--godot", default=DEFAULT_GODOT)
	ap.add_argument("--runner", default="tests/run_core.gd")
	ap.add_argument("--runner-args", default="")
	ap.add_argument("--keep", action="store_true")
	ap.add_argument("--report", default="")
	a = ap.parse_args(join_runner_args(sys.argv[1:]))

	project = Path(a.project).resolve()
	stamp = time.strftime("%Y%m%d-%H%M%S")
	scratch = Path(tempfile.gettempdir()) / "gemellion-mutation" / ("%s-%d" % (stamp, os.getpid()))
	report_path = Path(a.report) if a.report else (
			GEMELLION / "reports" / "mutation" / ("%s_%s.md" % (Path(a.files[0]).stem, stamp)))
	runner: Runner = None
	copy = scratch / "project"
	current = None  # (path, original bytes) of a file under mutation
	code = 0
	try:
		if not Path(a.godot).exists():
			print("tool error: godot not found: " + a.godot)
			return 2
		rels = [f.replace("\\", "/") for f in a.files]
		for r in rels:
			if not (project / r).is_file():
				print("tool error: no such file in project: " + r)
				return 2
		scratch.mkdir(parents=True, exist_ok=True)
		copy_project(project, copy)
		runner = Runner(a.godot, copy, a.runner, a.runner_args, a.timeout)
		if not (copy / ".godot").is_dir():
			print("importing the scratch copy")
			rc, out, _ = runner.import_project()
			if rc != 0:
				print("tool error: import failed\n" + tail(out))
				return 2

		print("baseline run")
		rc, out, to = runner.suite(max(a.timeout * 2, 120))
		if to or rc != 0 or "TEST RESULT: PASS" not in out:
			print("baseline is red\n" + tail(out))
			return 2
		summary = [l for l in out.splitlines() if "checks," in l]
		print("baseline green" + (": " + summary[-1].strip() if summary else ""))

		per_file: dict = {}
		originals: dict = {}
		for r in rels:
			raw = (copy / r).read_bytes()
			originals[r] = raw
			per_file[r] = find_sites(r, raw.decode("utf-8"))
		rng = random.Random(a.seed)
		chosen: list = []
		for kind, limit in (("logic", a.max), ("default", a.max_defaults)):
			pools = {r: [m for m in per_file[r] if m.kind == kind] for r in rels}
			counts = {r: len(pools[r]) for r in rels}
			print("%s sites: %s" % (kind, ", ".join("%s=%d" % (r, counts[r]) for r in rels)))
			quota = allocate(counts, limit)
			for r in rels:
				pool = list(pools[r])
				rng.shuffle(pool)
				picked = pool[:quota.get(r, 0)]
				picked.sort(key=lambda m: (m.line_no, m.start, m.repl))
				chosen += picked
		print("running %d mutants" % len(chosen))

		results: list = []
		for m in chosen:
			target = copy / m.file
			original = originals[m.file]
			current = (target, original)
			try:
				mutated_text = apply_mutant(original.decode("utf-8"), m)
				target.write_bytes(mutated_text.encode("utf-8"))
				rc, out, to = runner.suite(a.timeout)
				m.status = classify(rc, out, to, m.file)
			finally:
				target.write_bytes(original)
				current = None
			results.append(m)
			print("%-8s %-7s %s:%d  %s" % (m.status, m.kind, m.file, m.line_no, m.desc), flush=True)

		write_report(a, results, report_path, stamp)
	except KeyboardInterrupt:
		print("interrupted; cleaning up")
		code = 130
	except Exception as ex:
		print("tool error: %r" % ex)
		code = 2
	finally:
		if runner is not None and runner.proc is not None:
			kill_tree(runner.proc)
		if current is not None:
			try:
				current[0].write_bytes(current[1])
			except Exception:
				pass
		if not a.keep:
			shutil.rmtree(scratch, ignore_errors=True)
		else:
			print("scratch kept: " + str(scratch))
	return code


def summarize(results: list) -> tuple:
	"""(status counts, killed, scored, percent text) for a list of mutants."""
	c = {k: 0 for k in ("killed", "timeout", "invalid", "survived")}
	for m in results:
		c[m.status] += 1
	den = c["killed"] + c["timeout"] + c["survived"]
	num = c["killed"] + c["timeout"]
	pct = "%.1f%%" % (100.0 * num / den) if den else "n/a"
	return c, num, den, pct


def write_report(a, results: list, report_path: Path, stamp: str) -> None:
	logic = [m for m in results if m.kind == "logic"]
	defaults = [m for m in results if m.kind == "default"]
	lc, lnum, lden, lpct = summarize(logic)
	dc, dnum, dden, _dpct = summarize(defaults)
	logic_line = "LOGIC SCORE: %d/%d (%s)" % (lnum, lden, lpct)
	score_line = "MUTATION SCORE: %d/%d (%s)" % (lnum, lden, lpct)
	defaults_line = "DEFAULTS: %d/%d killed" % (dnum, dden)
	logic_surv = [m for m in logic if m.status == "survived"]
	default_surv = [m for m in defaults if m.status == "survived"]
	print("")
	print("logic: killed=%d timeout=%d invalid=%d survived=%d" % (lc["killed"], lc["timeout"], lc["invalid"], lc["survived"]))
	print("defaults: killed=%d timeout=%d invalid=%d survived=%d" % (dc["killed"], dc["timeout"], dc["invalid"], dc["survived"]))
	print(logic_line)
	print(score_line)
	print(defaults_line)
	print("LOGIC SURVIVORS")
	for m in logic_surv:
		print("SURVIVOR %s:%d" % (m.file, m.line_no))
		print("  original: " + m.original.strip())
		print("  mutated:  " + m.mutated.strip())
	print("DEFAULT SURVIVORS")
	for m in default_surv:
		print("SURVIVOR %s:%d" % (m.file, m.line_no))
		print("  original: " + m.original.strip())
		print("  mutated:  " + m.mutated.strip())
	md = ["# Mutation report", "",
			"- Project: `%s`" % a.project,
			"- Files: " + ", ".join("`%s`" % f for f in a.files),
			"- Seed: %d, max: %d, max-defaults: %d, timeout: %ds" % (a.seed, a.max, a.max_defaults, a.timeout),
			"- Run: " + stamp, "",
			"logic: killed %d, timeout %d, invalid %d, survived %d" % (lc["killed"], lc["timeout"], lc["invalid"], lc["survived"]),
			"defaults: killed %d, timeout %d, invalid %d, survived %d" % (dc["killed"], dc["timeout"], dc["invalid"], dc["survived"]), "",
			"**%s**" % logic_line, "", "**%s**" % defaults_line, "", "## Logic survivors", ""]
	if not logic_surv:
		md.append("None.")
	for m in logic_surv:
		md += ["### %s:%d  %s" % (m.file, m.line_no, m.desc), "",
				"- original: `%s`" % m.original.strip(), "- mutated: `%s`" % m.mutated.strip(), ""]
	md += ["", "## Default survivors", ""]
	if not default_surv:
		md.append("None.")
	for m in default_surv:
		md += ["### %s:%d  %s" % (m.file, m.line_no, m.desc), "",
				"- original: `%s`" % m.original.strip(), "- mutated: `%s`" % m.mutated.strip(), ""]
	md += ["", "## All mutants", "", "| status | kind | location | change |", "| --- | --- | --- | --- |"]
	for m in results:
		md.append("| %s | %s | %s:%d | %s |" % (m.status, m.kind, m.file, m.line_no, m.desc.replace("|", "\\|")))
	try:
		report_path.parent.mkdir(parents=True, exist_ok=True)
		report_path.write_text("\n".join(md) + "\n", encoding="utf-8", newline="\n")
		print("report: " + str(report_path))
	except Exception as ex:
		print("could not write report: %r" % ex)


if __name__ == "__main__":
	sys.exit(main())
