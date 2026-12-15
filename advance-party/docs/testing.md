# Advance Party testing standard

Every worker follows this when writing tests, and the reviewer checks against it. The aim is a suite that fails when a rule breaks and stays green when the code is only rearranged. It is adapted from `gemellion/docs/testing.md`, whose sources (section 8 there) apply here too.

## 1. What a test is for

A test earns its place when it:

1. catches a bug someone could plausibly write,
2. survives a refactor that keeps behaviour,
3. runs fast (the unit and integration suites together should take seconds),
4. is cheap to read and to keep.

Before writing a test, name the bug it would catch. If no bug comes to mind, do not write it.

## 2. Levels

| Level | Folder | Scope |
|---|---|---|
| Unit | `tests/unit/test_<file>.gd` | One scaffold file (`GameData`, `Inventory`, `Grid`, `Hands`, `Blueprints`, `Sim`) through its public functions. Runs against module stubs. |
| Integration | `tests/integration/test_<module>.gd` | The golden scenarios for one module, run through `Sim` with the real modules it needs. One file per module, named after it. |
| Sim | `tests/sim/test_<topic>.gd` | Whole-game runs: two runs of one script match, and a run saved halfway ends like one that never stopped. |

Integration and sim tests run on the fixture data in `tests/fixtures/data/`, through `tests/support/fixtures.gd`. The fixture is a frozen copy of an early set of numbers on a small test map, and the goldens' hand working uses those numbers. It no longer matches `data/` or the design (the fixture has a 5 kW solar panel, 8 oxygen a cycle, a 60 s ration and a lander stock of 2,400 oxygen and 400 water), and it should not be refreshed: a tuning pass must never break a golden. For the same reason the fixture's `techs.json` keeps the old Life support row, which needs Fluid handling and unlocks no water extractor; the fixture's `water_extractor` row exists for the pump goldens, which unlock everything. The live `data/` is tested by `tests/unit/test_data_complete.gd` and by the scripted route in `tests/sim/test_route.gd`. Change a fixture value for one test with an override: `Fx.sim(options, {"planet": {"start": {"pressure_kpa": 2.0}}})`.

## 3. Running

```
powershell -File advance-party\tools\test.ps1                      # import pass, then every suite
powershell -File advance-party\tools\test.ps1 -SkipImport          # every suite, no import pass
powershell -File advance-party\tools\test.ps1 -Suite unit          # one level
powershell -File advance-party\tools\test.ps1 -Only belt_net       # one file, test_belt_net.gd
& $godot --headless --path advance-party -s tests/run_core.gd -- --ignore-ready --only=belt_net
```

The runner prints a FAIL line per failed check and a PEND line per pending test, a line per suite, `N checks, M failures, P pending`, then `TEST RESULT: PASS` or `TEST RESULT: FAIL (n)`, and exits 0 or 1. It fails a test that raises a script error, logs an error it did not declare with `expect_errors`, or makes no check and is not pending. Only workers told to run an import pass may run `test.ps1` without `-SkipImport`.

## 4. Pending goldens and READY

Each module file in `core/` has `const READY: bool = false`. A golden test starts with `if needs([BeltNet, Machine]): return`, which marks it pending while any listed module is not ready. The module owner sets READY to true when the file meets its contract, and its goldens then run. `--ignore-ready` runs them early, so an owner can watch them go from red to green. Owners never edit a golden test. If a golden looks wrong, report it with the hand working that shows the right value.

## 5. Rules for every test

1. Test behaviour through the public API: `Sim` commands and queries, or the module functions another module calls. Never check private fields.
2. One behaviour per test, named for the rule and the outcome: `test_a_splitter_skips_an_output_with_no_belt`.
3. Every check carries a message that reads alone, with the hand working: `"ore lands at 70, smelts 71..130, the plate arrives on tick 160"`.
4. Arrange, act, assert, in that order. Shared setup goes in a named helper only when a reader does not need its details.
5. No logic in a test beyond a table of explicit rows, each an input and a hand-written expected value.
6. Expected values are literals worked out by hand from the design doc and `docs/contracts.md`. Never get an expectation by calling the code under test or repeating its formula.
7. Test each limit at the edge and one past it (tick 89 and 90, 2 kPa and 1.998, a backpack slot free and none), and each refusal for unchanged state.
8. Floats: `near(got, want, tol)` with a stated tolerance; `eq` for whole counts and ticks.
9. Deterministic: fixed seeds only, no test depends on another or on run order.

## 6. What not to write

| Fluff | Why |
|---|---|
| Getters and defaults | No plausible bug. |
| Tautologies, such as expecting `3 * rules.x` | The test repeats the code and passes when both are wrong. |
| Change detectors that pin each number in `data/` | They fail on every tuning pass and say nothing about behaviour. |
| Existence checks ("not null", "has method") | The typed language checks these. |
| Full event lists when the rule is about one event | A harmless new event breaks them. Filter with `Fx.of_type`. |
| The same behaviour in two files | One home per behaviour. |

The smoke test `tests/unit/test_core_scripts.gd` is exempt: it loads every script under `core/` so a parse error cannot hide behind a pending golden.

## 7. Property tests

Use one when a rule holds for every input. Run a fixed list of 20 or more seeds, build the input from the seed, and put the seed in every failure message. Needed here: item counts conserved on belts (`test_belt_net.gd`), inventory totals and stack caps (`test_inventory.gd`), save and load round trips, and two runs of one script matching (`tests/sim/`).

## 8. Tick cost

Design section 17 asks for the tick cost at 500 belt cells. Whoever is told to measure it builds that layout in a scratch script, times 1,200 steps with `Time.get_ticks_usec()`, and reports microseconds a tick. No test asserts a time.

## 9. Review checklist

1. Could each test fail for a bug someone might write? Which one?
2. Would it stay green if the module were rewritten with the same behaviour?
3. Does every expected value come from the design doc or the contract, by hand?
4. Is each limit tested at and past the edge, and each refusal for unchanged state?
5. Does each rule the module owns (contracts section 9) have a test named for it?
