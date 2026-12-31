# Build and test Ungilded

This page lists the commands that build Ungilded, run the Core and host tests, and run the headless spikes. Run them from the Gamestorming root in PowerShell.

## Prerequisites

- .NET 10 SDK. `tools/ci/check_versions.py` checks that the projects, CI, the scripts and the export presets name the same .NET and Godot versions. Run it after you change either one.
- Godot 4.6.2 Mono. The spike script uses `G:/Godot/Godot_v4.6.2-stable_mono_win64/Godot_v4.6.2-stable_mono_win64_console.exe` unless `GODOT_BIN` is set.
- A Pf2e.Core checkout (`https://github.com/Fenyn/PF2e.Core`).
- The Foundry pf2e packs in the Core checkout at `Data/pf2e-source/packs/pf2e`. The pinned commit is `Pf2eDataCommit` in `ungilded/Directory.Build.props`. Only the pack folders are needed: `ancestries`, `ancestry-features`, `backgrounds`, `class-features`, `classes`, `conditions`, `deities`, `equipment`, `feats`, `heritages`, `pathfinder-bestiary`, `pathfinder-monster-core` and `spells`.
- The local art in `ungilded/assets`. Git does not track it. The Godot spikes need it; the .NET build and tests do not.

To get the packs into a new Core checkout:

```powershell
git clone --filter=blob:none --no-checkout https://github.com/foundryvtt/pf2e.git <core>/Data/pf2e-source
git -C <core>/Data/pf2e-source sparse-checkout set packs/pf2e/conditions packs/pf2e/equipment packs/pf2e/spells packs/pf2e/feats packs/pf2e/classes packs/pf2e/class-features packs/pf2e/ancestries packs/pf2e/ancestry-features packs/pf2e/backgrounds packs/pf2e/heritages packs/pf2e/deities packs/pf2e/pathfinder-bestiary packs/pf2e/pathfinder-monster-core
git -C <core>/Data/pf2e-source checkout <Pf2eDataCommit>
```

## Core location

`ungilded/Directory.Build.props` sets `Pf2eCoreRoot`, the folder that holds `Pf2e.Core/Pf2e.Core.csproj`. The first source that has a value wins:

1. `-p:Pf2eCoreRoot=<path>` on the `dotnet` command line.
2. `ungilded/Directory.Build.local.props`, which git ignores, for example:
   ```xml
   <Project>
     <PropertyGroup>
       <Pf2eCoreRoot>D:\src\Pf2e.Core</Pf2eCoreRoot>
     </PropertyGroup>
   </Project>
   ```
3. The `PF2E_CORE_ROOT` environment variable.
4. The default, `F:\dev\Pf2e.Core`.

The build stops with "Pf2e.Core project not found at ..." when the path is wrong. The Godot editor uses the same rules, so a machine with Core at `F:\dev\Pf2e.Core` needs no setup. `Ungilded.sln` lists only `Ungilded.csproj`; the project reference builds Core in Debug, as the old solution mapping did. Open `<core>/Pf2e.Core.slnx` to edit Core.

`Pf2eCoreCommit` in the same file is the Core commit that CI builds against. Update it after each Core push. `python tools/ci/check_versions.py` prints the new value when it is behind, and CI fails on the same check.

## Test data

Core tests and host tests read the packs from one setting, the `PF2E_TEST_DATA` environment variable:

- Unset: the tests use `<core>/Data/pf2e-source/packs/pf2e` and fail when it is missing.
- A path: the tests use that packs folder and fail when it is missing.
- `optional`: the tests use the default folder and skip data tests when files are missing.

When data is required and missing, every Core test fails with one message that lists the missing folders and files. The list is `TestDataSetup.RequiredEntries` in `Pf2e.Core.Tests/TestDataSetup.cs`. To skip data tests on a machine without the packs, set `PF2E_TEST_DATA=optional` or pass `--settings F:/dev/Pf2e.Core/Pf2e.Core.Tests/optional-data.runsettings`. A new data test needs a guard, such as `TestData.RequireDirectory` or `TestData.RequireFile`, so that optional mode skips it.

The Godot game reads its pack path from `ungilded/pf2e_pack_path` in `project.godot`. To use another path without editing `project.godot`, put an `override.cfg` in `ungilded/` (git ignores it):

```ini
[ungilded]
pf2e_pack_path="D:/src/Pf2e.Core/Data/pf2e-source/packs/pf2e"
```

## Commands

Use separate `--artifacts-path` folders when other builds run at the same time. Godot game binaries still go to `ungilded/.godot/mono/temp`.

```powershell
dotnet build ungilded/Ungilded.csproj -c Debug --no-incremental --artifacts-path "$env:TEMP/ungilded-build" -p:NuGetAudit=false
dotnet test F:/dev/Pf2e.Core/Pf2e.Core.Tests/Pf2e.Core.Tests.csproj --artifacts-path "$env:TEMP/ungilded-core" -p:NuGetAudit=false
dotnet test ungilded/tests/Ungilded.HostTests/Ungilded.HostTests.csproj --artifacts-path "$env:TEMP/ungilded-host" -p:NuGetAudit=false
ungilded/tools/ci/run_spikes.ps1 -LogDir "$env:TEMP/ungilded-spikes"
```

Expected results: the build has 0 errors and no Ungilded warnings. Core still emits the CS0649 and CS0169 warnings tracked under R04. Both test runs report 0 failed and 0 skipped.

`NuGetAudit=false` skips the vulnerability lookup when the network is blocked. Compilation is not affected.

## Host tests

`ungilded/tests/Ungilded.HostTests` is a plain NUnit project. It references `Ungilded.csproj` and runs Ungilded types without the Godot engine. It covers `EngineEncounterScope` ownership and teardown, and `PlayerActionExecutor` Strike, Step, Stride and Raise Shield outcomes with the Prologue pregens. The tests must not touch Godot objects (`Node`, `GD`, resources), because the engine is not loaded. The project removes the Godot source generators from its own compile. Godot does not scan `ungilded/tests` (`.gdignore`), and `Ungilded.csproj` does not compile it.

## Spikes

`run_spikes.ps1` runs each spike headless with a time limit (`-TimeoutSeconds`, default 300). A spike passes when Godot exits 0 and prints `SPIKE RESULT: PASS`. The default list is the fourteen engineering regressions: `action_catalog`, `action_execution`, `skill_outcome`, `spell_outcome`, `class_bomb_results`, `spell_isolation`, `character_construction`, `charge_query`, `encounter_lifecycle`, `turn_rows`, `combat_events`, `combat_components`, `spatial_rules` and `spell_coverage`. Pass `-Spikes` to run others. Build first; the script does not build. Godot prints "Failed to read the root certificate store" at startup. That message is expected.

## CI

`.github/workflows/ungilded-ci.yml` runs on changes under `ungilded/`.

- `build-and-test` runs on a GitHub-hosted Windows runner. It checks out `Pf2eCoreRepository` at `Pf2eCoreCommit`, does a sparse checkout of the packs at `Pf2eDataCommit`, builds `Ungilded.sln`, and runs the Core tests and the host tests. If the Core repository is private, add a `PF2E_CORE_TOKEN` secret with read access to it.
- `godot-spikes` needs the local art, so it runs only on a self-hosted runner with the labels `self-hosted`, `windows` and `ungilded`, and only when the repository variable `UNGILDED_SPIKES` is `true`. The runner must set `UNGILDED_ASSETS_DIR` (a copy of `ungilded/assets`), `PF2E_TEST_DATA` and `GODOT_BIN`. The job links the art into the checkout, writes `override.cfg`, imports resources and runs `run_spikes.ps1`.

Delve is not built in CI.
