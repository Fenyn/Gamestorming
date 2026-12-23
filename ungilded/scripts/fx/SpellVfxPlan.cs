using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Walls;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Fx;

public sealed record SpellVfxCue(string SpellId, string Family, SpellVfxPlacement Placement,
    ICharacter? Target, IReadOnlyList<PF2eVec> Tiles, IReadOnlyList<DamageResult> Damage, int Healing, float Power = 1f,
    SpellVfxBurst? Burst = null, float FootprintRadius = 0, string? Drain = null, SpellVfxStretch? Stretch = null, bool Echo = false);

/// <summary>One straight piece of a wall in world metres. Yaw turns the scene's +x along it.</summary>
public sealed record SpellVfxStretch(float X, float Z, float Yaw, float Length);

/// <summary>A burst by its rules: the grid corner at its centre and its radius.</summary>
public sealed record SpellVfxBurst(PF2eVec Corner, int RadiusTiles);

public sealed record SpellVfxLinkCue(string Family, ICharacter Source, ICharacter Target, float Delay, float Power);

/// <summary>Translates authoritative cast outcomes into cosmetic cues without running any rules.</summary>
public static class SpellVfxPlan
{
    /// <summary>Delivery follows the committed selection order, including a recipient that saves for no damage.</summary>
    public static IReadOnlyList<SpellVfxLinkCue> Links(SpellContext? context)
    {
        if (context is not { IsPreview: false, Counteracted: false, Caster: not null, SourceAction: not null })
            return Array.Empty<SpellVfxLinkCue>();
        var profile = SpellVfxCatalog.Find(context.SourceAction.SpellId);
        if (profile?.LinkFamily == null) return Array.Empty<SpellVfxLinkCue>();
        var resolved = context.TargetResults?.Where(r => !r.IsSecondaryDamage && !r.ConcealmentMiss && r.Target != null)
            .Select(r => r.Target).Distinct().ToArray() ?? Array.Empty<ICharacter>();
        var ordered = (context.Targets ?? new List<ICharacter>()).Where(resolved.Contains)
            .Concat(resolved).Distinct().Where(t => t.UniqueId != context.Caster.UniqueId);
        var links = new List<SpellVfxLinkCue>();
        var source = context.Caster;
        foreach (var target in ordered)
        {
            links.Add(new(profile.LinkFamily, source, target, profile.ChainLinks ? links.Count * profile.LinkStepSeconds : 0, profile.Power));
            if (profile.ChainLinks) source = target;
        }
        return links;
    }

    private const float WallSceneMetres = 4f;
    private const float StraightSlack = 0.8f;

    /// <summary>A wall or a built thing stands where the player placed it, in pieces the scene can stretch over.</summary>
    private static IReadOnlyList<SpellVfxCue> Built(string id, SpellVfxProfile profile, SpellWallPlacement placed, bool large, float power)
    {
        SpellVfxCue Cue(IReadOnlyList<PF2eVec> tiles, SpellVfxStretch? stretch, bool echo, float radius)
            => new(id, profile.Family, SpellVfxPlacement.Area, null, tiles, Array.Empty<DamageResult>(), 0, power,
                FootprintRadius: radius, Stretch: stretch, Echo: echo);
        if (!profile.Wall)
            // A Large structure is staged by its corner square.
            return placed.Tiles.Select((tile, index) => Cue(large ? SpellWallPlacement.Square(tile).ToArray() : new[] { tile },
                null, index > 0, large ? 0.75f : 0.5f)).ToArray();
        var points = placed.Tiles.Select(tile => (X: tile.x + 0.5f, Z: tile.y + 0.5f))
            .Concat(placed.Edges.Select(edge => (X: (edge.A.x + edge.B.x + 1) * 0.5f, Z: (edge.A.y + edge.B.y + 1) * 0.5f))).ToList();
        var cues = new List<SpellVfxCue>();
        var tilesNear = placed.AllSquares().ToArray();
        foreach (var run in Runs(points))
        {
            var (from, to) = Ends(run);
            float dx = to.X - from.X, dz = to.Z - from.Z, span = MathF.Sqrt(dx * dx + dz * dz);
            // Tiles and edges are a metre long, half of it past the end points.
            float length = span + 1f, yaw = span > 0.01f ? MathF.Atan2(-dz, dx)
                : placed.Edges.Count > 0 && placed.Edges[0].IsVertical ? MathF.PI / 2 : 0;
            int pieces = Math.Max(1, (int)MathF.Round(length / WallSceneMetres));
            for (int index = 0; index < pieces; index++)
            {
                float along = (index + 0.5f) / pieces - 0.5f;
                float ux = span > 0.01f ? dx / span : 1, uz = span > 0.01f ? dz / span : 0;
                cues.Add(Cue(tilesNear, new((from.X + to.X) / 2 + ux * along * length, (from.Z + to.Z) / 2 + uz * along * length,
                    yaw, length / pieces), cues.Count > 0, 0));
            }
        }
        return cues;
    }

    private static ((float X, float Z) From, (float X, float Z) To) Ends(IReadOnlyList<(float X, float Z)> run)
    {
        var ordered = run.OrderBy(p => p.X).ThenBy(p => p.Z).ToArray();
        var first = ordered[0];
        var last = ordered.MaxBy(p => (p.X - first.X) * (p.X - first.X) + (p.Z - first.Z) * (p.Z - first.Z));
        return (first, last);
    }

    /// <summary>One run when the points make a line; a bent wall splits at its corners.</summary>
    private static IEnumerable<List<(float X, float Z)>> Runs(List<(float X, float Z)> points)
    {
        while (points.Count > 0)
        {
            var (from, to) = Ends(points);
            float dx = to.X - from.X, dz = to.Z - from.Z, span = MathF.Max(0.01f, MathF.Sqrt(dx * dx + dz * dz));
            if (points.All(p => MathF.Abs((p.X - from.X) * dz - (p.Z - from.Z) * dx) / span < StraightSlack) && points.Count >= span)
            {
                yield return points;
                yield break;
            }
            var longest = points.GroupBy(p => (true, p.Z)).Concat(points.GroupBy(p => (false, p.X)))
                .SelectMany(line => Unbroken(line, line.Key.Item1)).MaxBy(run => run.Count)!;
            points = points.Except(longest).ToList();
            yield return longest;
        }
    }

    private static IEnumerable<List<(float X, float Z)>> Unbroken(IEnumerable<(float X, float Z)> line, bool alongX)
    {
        var run = new List<(float X, float Z)>();
        foreach (var point in line.OrderBy(p => alongX ? p.X : p.Z))
        {
            if (run.Count > 0 && (alongX ? point.X - run[^1].X : point.Z - run[^1].Z) > 1.1f) { yield return run; run = new(); }
            run.Add(point);
        }
        if (run.Count > 0) yield return run;
    }

    public static IReadOnlyList<SpellVfxCue> From(SpellContext? context)
    {
        if (context is not { IsPreview: false, Counteracted: false, Caster: not null, SourceAction: not null, Spell: not null })
            return Array.Empty<SpellVfxCue>();
        string id = context.SourceAction.SpellId;
        var profile = SpellVfxCatalog.For(context.SourceAction, context.Caster);
        // A summon plays where its creature arrives.
        if (profile == null || SpellVfxCatalog.Calls(context.SourceAction)) return Array.Empty<SpellVfxCue>();
        profile = profile.For(context.Spell.DamageType);
        float power = profile.Power;
        var results = context.TargetResults?.Where(result => !result.IsSecondaryDamage && result.Target != null).ToArray()
            ?? Array.Empty<SpellTargetResult>();
        if (context.SourceAction is SpellWallCastAction { Placement: { IsEmpty: false } placed } built)
            return Built(id, profile, placed, built.ShapeAt(context.CastLevel)?.Shape == SpellWallShape.LargeStructures, power);
        // An emanation begins at its caster even when nobody inside fails its save.
        if (profile.Placement == SpellVfxPlacement.Area && context.AreaResult == null
            && context.SourceAction.Area?.Type == AreaType.Emanation)
            return new[] { new SpellVfxCue(id, profile.Family, SpellVfxPlacement.Ground, context.Caster,
                Array.Empty<PF2eVec>(), results.Where(r => r.DamageResult != null)
                    .Select(r => r.DamageResult).Distinct().ToArray(), 0, power) };
        if (profile.Placement == SpellVfxPlacement.Area && context.AreaResult?.AffectedTiles is { Count: > 0 } tiles)
            return new[] { new SpellVfxCue(id, profile.Family, profile.Placement, null, tiles.ToArray(),
                results.Where(r => r.DamageResult != null).Select(r => r.DamageResult).Distinct().ToArray(), 0, power,
                context.AreaResult.AreaType == AreaType.Burst && context.SourceAction.Area is { } burst
                    ? new(context.AreaResult.Origin, burst.SizeInTiles) : null, profile.FootprintRadius) };

        var cues = new List<SpellVfxCue>();
        foreach (var group in results.GroupBy(result => result.Target))
        {
            var affected = group.Where(result => !result.ConcealmentMiss &&
                (result.TargetAffected || result.ConditionApplied || result.HealingApplied > 0
                    || result.DamageResult != null && result.DamageResult.TotalDamage > 0
                    || context.Spell.DefenseType == SpellDefenseType.None)).ToArray();
            if (affected.Length == 0) continue;
            bool damaged = affected.Any(result => result.DamageResult?.TotalDamage > 0);
            cues.Add(new(id, damaged ? profile.DamageFamily ?? profile.Family : profile.Family,
                profile.Placement == SpellVfxPlacement.Area ? SpellVfxPlacement.Ground : profile.Placement,
                group.Key, Array.Empty<PF2eVec>(), affected.Where(r => r.DamageResult != null)
                    .Select(r => r.DamageResult).Distinct().ToArray(), affected.Sum(r => r.HealingApplied), power, Drain: profile.Drain));
        }
        // Something made to roll or stand on the floor has a place and no creatures yet. It fills ten feet from its first square.
        if (results.Length == 0 && context.Targets is not { Count: > 0 } && context.AreaResult is { } place)
            return new[] { new SpellVfxCue(id, profile.Family, SpellVfxPlacement.Area, null, new[] { place.Origin },
                Array.Empty<DamageResult>(), 0, power, new(new(place.Origin.x + 1, place.Origin.y + 1), 1), 1f) };
        // Self-only actions can complete without a per-target entry. A defended spell uses this path only when it
        // chose nobody, as a leap or a rope around its caster does.
        if (cues.Count == 0 && results.Length == 0
            && (context.Spell.DefenseType == SpellDefenseType.None || context.Targets is not { Count: > 0 }))
            foreach (var target in (context.Targets is { Count: > 0 } ? context.Targets : new List<ICharacter> { context.Caster }).Distinct())
                cues.Add(new(id, profile.Family, profile.Placement == SpellVfxPlacement.Area
                    ? SpellVfxPlacement.Ground : profile.Placement, target, Array.Empty<PF2eVec>(), Array.Empty<DamageResult>(), 0, power));
        return cues;
    }
}
