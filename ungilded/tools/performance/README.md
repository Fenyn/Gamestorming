# Performance measurements

The Godot scenes measure synchronous content and host processing. They print JSON records and finish with `SPIKE RESULT: PASS` when their checks pass. Prerequisites and pack configuration are in [engineering/build.md](../../engineering/build.md).

## Run the Godot scenes

Run these commands from the Gamestorming root in PowerShell. Keep measurements serial and stop other builds and benchmarks first.

```powershell
dotnet build ungilded/Ungilded.sln -c Debug --no-incremental --artifacts-path G:/Godot/Gamestorming/ungilded/.godot/performance-build/game -p:NuGetAudit=false

$gameLogs = 'G:/Godot/Gamestorming/ungilded/.godot/performance-results/2026-10-28/game'
& ungilded/tools/ci/run_spikes.ps1 -Spikes @('content_load') -LogDir "$gameLogs/content"
foreach ($pass in 1..3) {
    & ungilded/tools/ci/run_spikes.ps1 -Spikes @('performance') -LogDir "$gameLogs/run$pass"
}
```

Use a new dated log directory for another baseline. The build redirects intermediate artifacts; Godot game binaries still go to `ungilded/.godot/mono/temp`. The spike runner uses Godot 4.6.2 Mono at the path in the build guide. Set `GODOT_BIN` or pass its `-Godot` parameter to use another executable.

Each invocation starts a fresh Godot process. The runner saves `.log`, `.out.txt` and `.err.txt` files for each scene. JSON output is in the `.out.txt` files. `CONTENT-LOAD` contains repeated content imports and retained-memory measurements; `PERF-METADATA` records the runtime and fixture settings; `PERF-SAMPLE` contains each host operation's measurements.

## Fixtures

`scenes/dev/performance_spike.tscn` exports the sample count, warmup count, seed and character levels. Its defaults are seven samples, one warmup, seed 1701 and levels 1, 5 and 10.

Every hero in `FreeplayRoster.All` gets a separate character-construction and readiness measurement at each level. These builds use the hero's default weapon and armor and have no feat picks. Readiness uses the default permanent unlocks and checks all unassigned slots. This fixture represents an unconfigured build. The normal director prepares builds before opening camp, so this scenario does not establish normal assembly cost.

Roster preparation creates fresh progress for each observation and calls `PrepareBuilds` for the six starter heroes at the measured level. It fills choices during that observation. Session start creates a fresh default four-member party at level 1, while reconstruction repeatedly rebuilds one active default party. Encounter construction repeatedly builds the first battle reached from that run's frontier.

The `assembly.prepared_party` operations prepare the six starter builds outside measurement, then query the selected four-member party at levels 1, 5 and 10. One operation measures their combined readiness queries; the other also constructs each character, matching the processing used to create the four assembly cards. UI node creation and rendering are outside this measurement.

Preparation can leave slots empty when no unlocked option is eligible. Before the 2026-10-29 optimization, `FreeplayReadiness.ActionableSlots` constructed a character for every empty slot. It now rejects slots without catalog candidates first. Remaining candidates still require a character for runtime prerequisite checks. The benchmark does not record individual remaining-slot counts.

The eligible-creature query returns a materialized array. Readiness returns a materialized list. Forest and sewer map measurements use both the fixed seed and sequential seeds. The varying-seed operation advances its seed for the first observation, warmup and measured samples. Sewer seed 1708 emits a validation warning; generation retries and logging are included in the measured call.

`content_load_spike` measures three repeated content loads after the autoload's initial load. Its initial stage timings appear earlier in the same log. Windows file caches are left intact between processes, so these initial loads do not measure uncached disk access.

## Interpreting results

Each host operation records its first observation separately, performs its warmups and then records the measured samples. Shared code can already be compiled or cached before an operation's first observation. Timings include production logging and garbage collection; allocations count bytes allocated on the synchronous calling thread. Retained memory and allocation volume describe different quantities.

With seven samples, the nearest-rank p95 is the maximum. Use the median across the three process medians to compare typical cost, and inspect the raw samples for variation. These headless scenes do not measure rendered frame time, GPU time or input latency.

The 2026-10-28 baseline used a Debug build, Godot 4.6.2 Mono and runtime .NET 10.0.6. Ungilded's target framework remains `net8.0`. Record the runtime printed by `PERF-METADATA` when comparing another machine or build.

The retained host summary is [baselines/2026-10-28/game-summary.json](baselines/2026-10-28/game-summary.json). Raw logs for that run are under `ungilded/.godot/performance-results/2026-10-28/game/` and are ignored by Git. The summary records the median of process medians, their range, mean allocation and maximum observed sample for each operation.

The same baseline directory retains `game-run1.jsonl`, `game-run2.jsonl` and `game-run3.jsonl`, with metadata and raw sample records wrapped by `record_type` and `data`. `content-load.json` retains the content-loading JSON record. Full engine logs remain in `.godot`.

The [2026-10-29 summary](baselines/2026-10-29/game-summary.json) repeats the same fixtures after candidate filtering was added before character construction. It includes comparisons with the previous day's baseline and retains three fresh-process JSONL files beside it. This comparison spans two days and is not an interleaved A/B measurement.

Prepared level 10 party readiness fell from 124.36 ms to 1.90 ms, and the four-card construction plus readiness measurement fell from 137.06 ms to 13.74 ms. Their mean allocation fell from 57.1 MiB to 0.97 MiB and from 62.1 MiB to 4.51 MiB respectively. Six-starter level 10 preparation fell from 187.91 ms to 39.07 ms. These are medians of three process medians; UI creation and rendering remain outside the measurements.

Validation for the change passed all 16 new readiness parity cases and all 123 host tests, with no skipped tests. The parity tests compare independent copies of the original algorithms across all 18 heroes, levels 1/5/10, unlock sets, pick ordering and granted feats. The Debug build passed with 13 existing Core warnings and no Ungilded warnings. Three performance processes, the character-construction spike and the freeplay spike passed. The freeplay spike required filesystem access for its dedicated user-data test save after the sandbox blocked its first run. Logs and test results are under `.godot/performance-results/2026-10-29/validation/`.
