# Mutation check

`mutate.py` measures whether the tests notice a bug. It changes one small thing in a module (a comparison flipped, `+` for `-`, `and` for `or`, a number off by one, `true` for `false`, a `bool` or `int` return replaced), runs the suite, and records whether a test failed.

It works on a copy of the project in the system temp folder. The code and tests in the real tree are never modified, and the copy is removed at the end unless you pass `--keep`. The one file the tool writes in the real tree is the report, under `reports/mutation/` (gitignored), or at the path you pass to `--report`.

## Run one module

```
python gemellion/tools/mutation/mutate.py --files core/board.gd --max 60
```

Pass several files to spread the sample across them (`--files core/board.gd core/matcher.gd`). Other options: `--max-defaults`, `--seed`, `--timeout` (seconds per run, default 60), `--runner`, `--runner-args`, `--godot`, `--keep`, `--report`. The report goes to `gemellion/reports/mutation/` by default.

`--runner-args` passes flags to the test runner, for example `--runner-args "--suite=unit"` or `--runner-args=--suite=unit`. Both spellings work: the tool joins the two-token form into the `=` form before argparse sees it.

`python gemellion/tools/mutation/selftest.py` checks the tool against the fixture project and prints `SELFTEST: PASS` or `SELFTEST: FAIL <reason>`.

## Logic and default sites

Every mutation site has a kind.

- `default`: the line is a class-level declaration with a value, `var`, `const` or `static var`, at no indent (one tab inside an inner `class`), plus the continuation lines of a declaration that spans several lines.
- `logic`: everything else, including a `var` inside a function body.

The two kinds are sampled separately, each with its own seeded, proportional split across the files: at most `--max` logic mutants (default 60) and at most `--max-defaults` default mutants (default 10).

## Reading the output

Each mutant prints one line: its status, its kind, `file:line`, and the change. The summary has:

- `LOGIC SCORE: killed/total (pct)`. The 80% target applies to this line.
- `MUTATION SCORE: killed/total (pct)`, the same number as the logic score, kept so existing readers get the meaningful figure.
- `DEFAULTS: killed/total killed`, separate and not part of the target.
- `LOGIC SURVIVORS`, then `DEFAULT SURVIVORS`, each with the original and mutated line. The Markdown report has the same two sections.

A surviving default is usually a value that setup or `from_dict` always overwrites. Read the list once per module and move on, unless a default is a real starting value (for example a fresh seat's status), which then needs a test.

- killed: the suite failed. The tests noticed the change.
- timeout: the run hit the time limit. It counts as killed.
- survived: the suite passed with the bug in place.
- invalid: the change does not parse or compile. It is left out of the score.

The tool exits 0 whenever it ran, whatever the score. It exits 2 on a tool error or when the baseline suite is red.

## Target and survivors

The target is 80% killed or better. Read every survivor. Either the change cannot alter behaviour (an equivalent mutant, for example `<` for `<=` where both branches give the same result at the edge), and you note it in the tracker, or a test is missing, and the module's owner writes it.

## Rules

Run one Godot process at a time. The tool runs mutants one after another and kills the whole process tree on a timeout. Do not start a second mutation run or a suite run in parallel with it.
