# Performance baseline, 2026-10-28

The strongest measured gameplay bottleneck is assembly readiness at higher levels. A prepared level-10 starter party spends 124 ms checking choices and allocates 57.1 MiB. Startup content loading is another substantial synchronous cost.

Three `gpt-6.1-sol` agents implemented the host and Core benchmarks and reviewed the call paths. Measurements ran serially. No gameplay or Pf2e.Core source behavior was changed.

## Host measurements

Times below are medians of three process medians. Each process records seven samples after a first observation and one warmup. Allocation is mean managed allocation per operation, not retained memory.

| Operation | Time | Allocation |
|---|---:|---:|
| Prepared four-card construction and readiness, level 1 | 2.98 ms | 0.90 MiB |
| Prepared four-card construction and readiness, level 5 | 29.74 ms | 14.87 MiB |
| Prepared four-card construction and readiness, level 10 | 137.06 ms | 62.09 MiB |
| Prepared party readiness alone, level 5 | 21.41 ms | 11.26 MiB |
| Prepared party readiness alone, level 10 | 124.36 ms | 57.09 MiB |
| Fresh six-starter roster preparation, level 10 | 187.91 ms | 96.86 MiB |

These prepared-party fixtures use the default permanent unlocks and the selected four-member party after `PrepareBuilds()`. They measure character and rules processing used by assembly cards. They exclude UI node creation and rendering. Other unlocks, equipment and saved selections can change the cost.

`FreeplaySession.PrepareBuilds` leaves a slot empty when it has no eligible unlocked option. `FreeplayReadiness.ActionableSlots` constructs another character for each empty slot before checking eligibility. Archetype slots without unlocked dedications are one example. The prepared-party measurement confirms that this work remains after preparation, even when no actionable choice is found. The benchmark does not count individual slot causes.

The separate empty-picks fixtures are stress cases. Their per-hero readiness results must not be treated as normal assembly costs. Character construction there also omits configured feat replay.

## Content loading

The initial application pack stages took 1,714 ms in the content-load process: conditions 80 ms, equipment 878 ms, Monster Core 543 ms and Bestiary 214 ms. These stage times exclude some other startup work. Three repeated application loads took 908 to 1,307 ms and allocated about 368 MiB each. The filesystem cache was not cleared, including before the initial process load.

The standalone Release Core harness measured the following medians across 21 samples:

| Import | Time | Allocation |
|---|---:|---:|
| Conditions | 5.26 ms | 0.92 MiB |
| Equipment and index | 470.10 ms | 147.35 MiB |
| Monster Core creatures | 228.17 ms | 149.80 MiB |
| Bestiary creatures | 88.31 ms | 68.29 MiB |

Counts were stable at 44 conditions, 1,292 equipment records, 492 Monster Core creatures and 167 Bestiary creatures. No creature files were skipped. The standalone creature benchmark pre-enumerates filenames and does not retain the whole catalog. Its timings are not interchangeable with application startup measurements.

## Core rules and AI

Warm goblin construction measured 4.88 microseconds per object. Adjacent goblin strike legality and preview measured 1.57 and 1.34 microseconds. These simple fixtures do not establish costs for configured player characters.

Full goblin AI planning measured 1.19 ms with one foe on a 12 by 12 map, 2.43 ms with four foes on a 24 by 24 map, and 2.44 ms with eight foes on a 40 by 40 map. Allocation was about 183 to 476 KiB per plan. Each full-planning operation constructs fresh context, generates candidates, scores them and selects a plan.

These flat-map fixtures exclude obstacles, spell-heavy actors and encounter execution. Map size and foe count change together, and movement range limits explored tiles. Tiered compilation affected short batches. Do not add independent stage medians or infer scaling from map size alone. AI log sinks are suppressed during the console benchmark.

## Next measurements and changes

1. Reduce repeated construction in readiness and roster preparation. Preserve original-slot prerequisites, earlier picks and permanent unlock semantics. Validate against the prepared-party baseline and choice correctness tests before accepting an optimization.
2. Profile allocations within equipment and creature JSON imports. Compare retained parsed data or a validated content cache against the existing application load benchmark.
3. Measure rendered assembly transitions and spell-heavy enemy turns. Per-frame occupancy sets, equipment detail widget construction and open forecast positioning remain source-review hypotheses, not measured bottlenecks.

## Reproduction and validation

Commands and fixture definitions are in [the performance guide](../tools/performance/README.md) and [the Core benchmark guide](../tools/performance/core/README.md). Raw JSON samples, summaries and content-load data are retained in [the baseline directory](../tools/performance/baselines/2026-10-28/). Full process logs are under `.godot/performance-results/2026-10-28/`.

Machine: AMD Ryzen 7 5800X3D, 16 logical processors, Windows 10 build 19045. Godot measurements used 4.6.2 Mono, Debug and runtime .NET 10.0.6. The console Core harness used Release and .NET 8.0.26. Both projects target .NET 8. These configurations must not be compared as an optimization before-and-after pair. Existing desktop processes were left running; agent builds and measurements did not overlap.

Gamestorming HEAD was `a52f738e1d2df6da5c5ca06f2c9d2cc90f3b9688`; Core HEAD was `f59f95dc77a0d3837dccd43b1ca261e774ecfaef`. Both checkouts contained substantial uncommitted work. The results describe those working trees, not clean revisions.

The final Debug game build passed with 13 existing Core warnings and no Ungilded warnings. Content loading, all three final performance processes and all three Core processes passed their checks. Character construction and charge-query regression spikes also passed.

The additional encounter-lifecycle regression failed after 101 checks with an aggregate cancellation exception in `EncounterLifecycleSpike.World.cs:152`, during `CheckSessionWorldTeardownUnderAnotherRuntime`. That path was not changed by this work. The failure remains unresolved; this is not a clean full-regression result. Its output and error logs are in `.godot/performance-results/2026-10-28/validation/`.

Seven samples make the nearest-rank p95 equal to the maximum. These results support locating expensive synchronous work; they do not provide reliable frame-tail percentiles or GPU measurements. Sewer seed 1708 emits validation warnings during retry, which are included in map timings.
