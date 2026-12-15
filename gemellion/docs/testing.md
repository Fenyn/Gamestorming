# Gemellion testing standard

Every worker follows this when writing tests, and the reviewer checks against it. The aim is a suite that fails when a rule breaks and stays green when the code is only rearranged.

## 1. What a test is for

A test earns its place if it scores well on four counts (Khorikov's four pillars, section 8):

1. It catches a bug someone could plausibly write.
2. It survives a refactor that keeps behaviour.
3. It runs fast. The whole core suite should take seconds.
4. It is cheap to read and to keep.

Before writing a test, name the bug it would catch. If no bug comes to mind, the test is fluff and is not written.

## 2. Levels

Many small tests at the bottom, fewer as the scope widens (the test pyramid).

| Level | Folder | Scope | Count |
|---|---|---|---|
| Unit | `tests/unit/test_<module>.gd` | One module through its public functions, on small boards from the DSL. Other modules it needs are the real ones, since `core/` is pure and fast. | Most tests |
| Integration | `tests/integration/test_<topic>.gd` | Several modules through `Duel` or `Referee`: the golden scenarios, one per ruling where modules meet. | One or two per cross-module ruling |
| Property | `tests/property/test_<topic>.gd` | A rule that holds for every input, checked over a fixed list of seeds. | A few per module |
| End to end | `tests/property/test_fuzz_duels.gd`, `tests/sim/` | Whole duels played by the random player or the AI: no errors, no stuck duel, every invariant holds each turn. | One fuzz test, plus the sims |
| Scene smoke | `tests/scenes/` (from Phase 1B) | A screen loads, shows a view, and plays an update with no error. | One per screen |

`tests/run_core.gd` runs the first three levels and the fuzz test. `-- --suite=unit` narrows it to one level and `-- --only=<name>` to one file.

## 3. Rules for every test

1. **Test behaviour through the public API.** Call what another module would call and check what it would see: return values, state another module reads, events. Never check private helpers, field layout or call order inside a module.
2. **One behaviour per test.** The name gives the rule and the outcome: `test_k4_stone_cracks_beside_match`, `test_cap_drops_mana_over_20`. Lead with the ruling id when one applies. Several checks are fine when they describe that one behaviour.
3. **Every check carries a message that reads alone.** `eq(seat.mana[Gem.RED], 6, "three red gems, affinity, give 6")`. A failure line must say what was expected without opening the file.
4. **Arrange, act, assert, in that order, and all visible.** Build the board with the DSL inside the test. Shared setup goes in a named fixture function only when a reader does not need its details to follow the test.
5. **No logic in a test.** No `if`, no loop over computed cases. A table of explicit rows for one behaviour is fine: each row is an input and a hand-written expected value.
6. **Expected values are literals worked out by hand** from the design doc and the rulings. Never get an expectation by calling the code under test or by repeating its formula.
7. **Edges and refusals.** For every limit, test at the limit and one past it: a line of 2 and of 3, mana at the cap and over it, a cost met exactly and one short, a count at 1 and at 0, a Pattern on the board edge. For every refusal, check that state is unchanged afterwards.
8. **Deterministic.** Fixed seeds only. No test depends on another test or on run order.
9. **A test of unfinished work is `pending("needs X")`,** with its full body written, so it turns on when X lands.

## 4. What not to write

These add run time and upkeep and catch nothing. The reviewer rejects them.

| Fluff | Example | Why |
|---|---|---|
| Trivial getters and defaults | "a new Cell has gem NONE" | No plausible bug. |
| Tautologies | expecting `Economy.gain_for(3)` to equal `Economy.gain_for(3)`, or `3 * rules.mana_per_gem` | The test repeats the code, so it passes when both are wrong. |
| Change detectors | pinning each number in `rules.json` or each field of a class file | It fails on every tuning pass and says nothing about behaviour. |
| Existence checks | "is not null", "has method", "returns an Array" | The typed language already checks these. |
| Checks with nothing to say | a test that calls a function and asserts nothing about the result | The runner fails a test with no checks, so do not pad one with a check that cannot fail. |
| Over-specified integration tests | comparing the full event list when the rule is about two events | A harmless new event breaks it. Check the events of interest, in order. |
| Duplicates | the same behaviour pinned in three files | One home per behaviour: unit if one module decides it, integration if several do. |

One smoke test is exempt: the test that loads every script under `core/` and `ai/`, because a parse error anywhere would otherwise hide.

## 5. Property tests

Use one when a rule is true for all inputs. Run a fixed list of seeds (20 to 50), generate the input from the seed, and put the seed in every failure message so the case can be replayed. Kinds of property, with the ones this game needs:

| Kind | Here |
|---|---|
| Round trip | `from_dict(to_dict(x))` equals `x`; `dump(parse(text))` equals `text`. |
| Invariant | After any cascade: no standing match, no empty cell, every cell on the board. Mana stays between 0 and the cap, HP never above max, counts never below 0. |
| Oracle | `Matcher.find` against a slow brute-force scan written in the test file. `legal_swaps` against trying every adjacent pair with `can_swap`. |
| Same result by two paths | A duel replayed from its seed and command list gives the same events. A clone that takes the same commands gives the same events as the original. |
| Independence | Changing a clone never changes the original, and the reverse. |
| Idempotence | Ticking a finished status, or collapsing a full board, changes nothing. |
| No leak | A `SeatView` or a `sim_for` duel never holds a refill gem past the next-gem row. Two sims with different sample seeds agree on the shown row and differ after it. |

Generators live in `tests/support/gen.gd` and are themselves seeded. A generator that could build an invalid input (a board with a standing match) filters it out and says so.

## 6. Proving the tests are not fluff: mutation checks

Line coverage shows that code ran, and a test with no useful check still runs code. A mutation check measures detection: change the code slightly and see whether a test fails.

- `tools/mutation/mutate.py` copies the project to a scratch folder, applies one small change at a time to the chosen files (a comparison flipped, `+` for `-`, `and` for `or`, a number off by one, `true` for `false`), runs the suite, and reports each mutant as killed or survived.
- It runs at the end of a wave on each module that wave finished, one Godot process at a time, on a sample of at most 60 mutants per module.
- Target: at least 80% killed. Every survivor is read. It is either an equivalent mutant (the change cannot alter behaviour, noted in the tracker) or a missing test, which the module's owner writes.
- The tool never touches the real tree.

## 7. Review checklist

For each test file the reviewer asks:

1. Could each test fail for a bug someone might write? Which one?
2. Would it stay green if the module were rewritten with the same behaviour?
3. Does every expected value come from the design doc or a ruling, by hand?
4. Is each limit tested at and past the edge, and each refusal for unchanged state?
5. Does each ruling this module owns have a test named for it?
6. Is anything from section 4 present?
7. What did the mutation check kill, and what survived?

## 8. Where this comes from

- Kent Beck, Test Desiderata: tests should be behavioural, structure-insensitive, specific, deterministic, fast, readable. https://medium.com/@kentbeck_7670/test-desiderata-94150638a4b3
- Google Testing Blog: Test Behavior, Not Implementation (2013); Change-Detector Tests Considered Harmful (2015); Tests Too DRY? Make Them DAMP (2019). https://testing.googleblog.com/2013/08/testing-on-toilet-test-behavior-not.html
- Vladimir Khorikov, Unit Testing: Principles, Practices, and Patterns, chapter 4: protection against regressions, resistance to refactoring, fast feedback, maintainability. https://livebook.manning.com/book/unit-testing/chapter-4
- The Open Catalog of Test Smells: assertion roulette, assertion-free tests, over-checking, redundant assertions. https://test-smell-catalog.readthedocs.io/
- Martin Fowler and Ham Vocke, The Practical Test Pyramid. https://martinfowler.com/articles/practical-test-pyramid.html
- Scott Wlaschin, Choosing properties for property-based testing: round trips, invariants, idempotence, oracles, different paths to the same result. https://fsharpforfunandprofit.com/posts/property-based-testing-2/
- Petrović and others, Practical Mutation Testing at Scale (Google). https://arxiv.org/pdf/2102.11378
- Deterministic simulation testing: a seed reproduces a run, and a replay must give identical state. https://dzone.com/articles/deterministic-simulation-testing
- GUT and GdUnit4, the two Godot test frameworks: unit and integration tests in separate folders, parameterised cases as explicit rows. https://gut.readthedocs.io/en/latest/Quick-Start.html
