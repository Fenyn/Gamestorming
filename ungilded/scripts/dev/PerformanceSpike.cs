using System;
using System.Diagnostics;
using System.Linq;
using System.Text.Json;
using System.Threading.Tasks;
using Godot;
using PF2e.MapGen;
using Ungilded.Autoload;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Dev;

/// <summary>Opt-in synchronous host benchmarks. Results describe this process, build and data set.</summary>
public partial class PerformanceSpike : SpikeBase
{
    [Export] public int Samples { get; set; } = 7;
    [Export] public int Warmups { get; set; } = 1;
    [Export] public int Seed { get; set; } = 1701;
    [Export] public int[] Levels { get; set; } = [1, 5, 10];
    private static FreeplayRules Rules => new(160, 1200, 10, 3, 8, 4, 8, 35, 8, 4);

    protected override Task RunSpikeAsync(DataManager data)
    {
        Check("sample configuration is valid", Samples > 0 && Warmups >= 0 && Levels.Length > 0);
        if (Failures > 0) return Task.CompletedTask;
        GD.Print("PERF-METADATA " + JsonSerializer.Serialize(new
        {
            runtime = System.Environment.Version.ToString(),
            godot = Engine.GetVersionInfo()["string"].AsString(),
            debug_build = OS.IsDebugBuild(), headless = Headless,
            seed = Seed, samples = Samples, warmups = Warmups,
            engine_ms_at_spike = Time.GetTicksMsec(),
            creatures = data.CreatureCount, equipment = data.EquipmentCount,
            managed_bytes = GC.GetTotalMemory(false),
            working_set_bytes = Process.GetCurrentProcess().WorkingSet64,
        }));

        Measure("freeplay.eligible_creatures", () => FreeplayEncounters.EligibleCreatures(data));
        foreach (var hero in FreeplayRoster.All)
        {
            var build = new FreeplayBuild { HeroId = hero.Id, Weapon = hero.Weapon, Armor = hero.Armor };
            foreach (int level in Levels)
            {
                Measure($"hero.{hero.Id}.level_{level}", () => PresetCharacters.BuildFreeplay(build, level));
                var progress = new FreeplayProgress();
                Measure($"readiness.{hero.Id}.level_{level}.empty_picks",
                    () => FreeplayReadiness.ActionableSlots(build, level, progress.Unlocked));
            }
        }

        foreach (int level in Levels)
        {
            Measure($"freeplay.prepare_builds.starter_roster.level_{level}", () =>
            {
                var session = new FreeplaySession(new FreeplayProgress { StartingLevel = level }, Rules);
                session.PrepareBuilds();
                return session;
            });
            var prepared = new FreeplaySession(new FreeplayProgress { StartingLevel = level }, Rules);
            prepared.PrepareBuilds();
            var selected = prepared.Progress.Party.Select(prepared.Progress.BuildFor).ToArray();
            Measure($"assembly.prepared_party.level_{level}.readiness", () => selected
                .Select(build => FreeplayReadiness.ActionableSlots(build, level, prepared.Progress.Unlocked)).ToArray());
            Measure($"assembly.prepared_party.level_{level}.build_and_readiness", () => selected.Select(build =>
                (Character: PresetCharacters.BuildFreeplay(build, level),
                    Slots: FreeplayReadiness.ActionableSlots(build, level, prepared.Progress.Unlocked))).ToArray());
        }
        Measure("freeplay.start.starter_party", () =>
        {
            var session = NewSession();
            session.Start(Seed);
            return session;
        });

        var active = NewSession();
        active.Start(Seed);
        Measure("freeplay.rebuild.starter_party", () => { active.Rebuild(); return active.Heroes; });
        var battle = active.Run.Frontier.First(n => n.Kind == FreeplayNodeKind.Battle);
        Check("benchmark enters a battle", active.Travel(battle.Id));
        Measure("freeplay.encounter.build", () => FreeplayEncounters.Build(data, active.Run, active.Heroes));

        foreach (string biome in new[] { "forest", "sewer" })
        {
            Measure($"map.{biome}.fixed_seed", () => MapGenerator.GenerateValidated(biome, Seed)
                ?? throw new InvalidOperationException($"Map generation failed: {biome}, {Seed}"));
            int nextSeed = Seed;
            Measure($"map.{biome}.varying_seed", () => MapGenerator.GenerateValidated(biome, nextSeed++)
                ?? throw new InvalidOperationException($"Map generation failed: {biome}, {nextSeed - 1}"));
        }
        Check("benchmark operations completed", true);
        return Task.CompletedTask;
    }

    private static FreeplaySession NewSession() => new(new FreeplayProgress(), Rules);

    private void Measure(string operation, Func<object> action)
    {
        // Each operation has a first observation. Shared code may already have been JIT compiled.
        var first = Observe(action);
        for (int i = 0; i < Warmups; i++) GC.KeepAlive(action());
        var observations = Enumerable.Range(0, Samples).Select(_ => Observe(action)).ToArray();
        var times = observations.Select(o => o.Milliseconds).OrderBy(ms => ms).ToArray();
        GD.Print("PERF-SAMPLE " + JsonSerializer.Serialize(new
        {
            operation, samples = Samples, warmups = Warmups,
            first_ms = first.Milliseconds, first_allocated_bytes = first.AllocatedBytes,
            min_ms = times[0], median_ms = Percentile(times, 0.5),
            p95_ms = Percentile(times, 0.95), max_ms = times[^1],
            mean_ms = times.Average(),
            mean_allocated_bytes = observations.Average(o => o.AllocatedBytes),
            gc0 = observations.Sum(o => o.Gen0), gc1 = observations.Sum(o => o.Gen1),
            gc2 = observations.Sum(o => o.Gen2),
            elapsed_ms = observations.Select(o => o.Milliseconds),
            allocated_bytes = observations.Select(o => o.AllocatedBytes),
        }));
    }

    private static double Percentile(double[] sorted, double fraction) =>
        sorted[Math.Clamp((int)Math.Ceiling(sorted.Length * fraction) - 1, 0, sorted.Length - 1)];

    private static Observation Observe(Func<object> action)
    {
        int gen0 = GC.CollectionCount(0), gen1 = GC.CollectionCount(1), gen2 = GC.CollectionCount(2);
        long allocated = GC.GetAllocatedBytesForCurrentThread();
        long start = Stopwatch.GetTimestamp();
        object result = action();
        double milliseconds = Stopwatch.GetElapsedTime(start).TotalMilliseconds;
        long bytes = GC.GetAllocatedBytesForCurrentThread() - allocated;
        GC.KeepAlive(result);
        return new(milliseconds, bytes, GC.CollectionCount(0) - gen0,
            GC.CollectionCount(1) - gen1, GC.CollectionCount(2) - gen2);
    }

    private sealed record Observation(double Milliseconds, long AllocatedBytes, int Gen0, int Gen1, int Gen2);
}
