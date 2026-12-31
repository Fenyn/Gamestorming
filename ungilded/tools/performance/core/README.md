# Core benchmarks

This console harness uses the checked-out Pf2e.Core project and .NET 10. It measures condition import, equipment import and indexing, both Ungilded creature packs, goblin creation, Strike legality, Strike preview, and AC with speed queries. It does not require Godot.

From the repository root:

```powershell
dotnet build ungilded/tools/performance/core/CoreBench.csproj -c Release --artifacts-path G:/Godot/Gamestorming/ungilded/.godot/performance-build/core
dotnet ungilded/.godot/performance-build/core/bin/CoreBench/release/CoreBench.dll F:/dev/Pf2e.Core/Data/pf2e-source/packs/pf2e 7
```

The final arguments are the pack directory, measured sample count, and optional iteration multiplier. The build redirects Core outputs into the workspace. `Program.cs.in` is compiled explicitly by this project. Ungilded excludes this directory from compilation.

Each output line is JSON. Sample -1 records the first batch and is excluded from measured samples. Every batch starts after a full GC. Elapsed time includes the operation loop and allocation measurement excludes the forced GC. Allocation is process-wide managed allocation, not retained memory or native allocation. `ns_per_op` and `bytes_per_op` divide by batch operations. AC and speed form one operation.

Imports run once per sample. Creature packs use file enumeration before timing and skip files that throw, matching the application's tolerance for malformed creatures. Their checksum is the loaded record count. Equipment includes its slug index. Spells are excluded because Ungilded does not import that pack. Filesystem cache is not cleared, so these are cached-file measurements after the first pass.

The goblin definition is imported before construction timing. Its action catalog is populated by the first creation. The action and stat samples share one seeded two-goblin encounter on adjacent tiles. Legality is checked before timing. Preview runs the public attack preview pipeline without applying damage.

AI fixtures use flat 12 by 12, 24 by 24 and 40 by 40 maps with one, four and eight enemy goblins. Each fixture measures context with strategy, plan generation, scoring with selection, and the full planning sequence. Isolated generation and scoring reuse snapshots; full planning builds a fresh context. The fixture checks enemy counts, paths and usable plans. It suppresses the engine's log sinks during planning and throws on engine errors. Logging strings still allocate. Goblins have no spell or complex hero actions, and the maps have no obstacles. These samples do not measure encounter execution or Godot rendering.

Run without competing builds, test suites, or other benchmark processes. Keep sample rows and inspect their spread before comparing results. The runtime uses its default tiered compilation and dynamic PGO settings, so short samples can include optimization transitions.

Summarize completed process runs with:

```powershell
python ungilded/tools/performance/core/summarize.py ungilded/.godot/performance-results/2026-10-28/core
```

The summary contains medians and ranges across measured samples and the median of each process. First batches are omitted. The summarizer rejects a file without a completion marker.
