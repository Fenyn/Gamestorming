using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Fx;

public sealed record SpellVfxCue(string SpellId, string Family, SpellVfxPlacement Placement,
    ICharacter? Target, IReadOnlyList<PF2eVec> Tiles, IReadOnlyList<DamageResult> Damage, int Healing, float Power = 1f);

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

    public static IReadOnlyList<SpellVfxCue> From(SpellContext? context)
    {
        if (context is not { IsPreview: false, Counteracted: false, Caster: not null, SourceAction: not null, Spell: not null })
            return Array.Empty<SpellVfxCue>();
        string id = context.SourceAction.SpellId;
        var profile = SpellVfxCatalog.Find(id);
        if (profile == null) return Array.Empty<SpellVfxCue>();
        float power = profile.Power;
        var results = context.TargetResults?.Where(result => !result.IsSecondaryDamage && result.Target != null).ToArray()
            ?? Array.Empty<SpellTargetResult>();
        // An emanation begins at its caster even when nobody inside fails its save.
        if (profile.Placement == SpellVfxPlacement.Area && context.AreaResult == null
            && context.SourceAction.Area?.Type == AreaType.Emanation)
            return new[] { new SpellVfxCue(id, profile.Family, SpellVfxPlacement.Ground, context.Caster,
                Array.Empty<PF2eVec>(), results.Where(r => r.DamageResult != null)
                    .Select(r => r.DamageResult).Distinct().ToArray(), 0, power) };
        if (profile.Placement == SpellVfxPlacement.Area && context.AreaResult?.AffectedTiles is { Count: > 0 } tiles)
            return new[] { new SpellVfxCue(id, profile.Family, profile.Placement, null, tiles.ToArray(),
                results.Where(r => r.DamageResult != null).Select(r => r.DamageResult).Distinct().ToArray(), 0, power) };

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
                    .Select(r => r.DamageResult).Distinct().ToArray(), affected.Sum(r => r.HealingApplied), power));
        }
        // Self-only actions can complete without a per-target entry. A defended spell never uses this path.
        if (cues.Count == 0 && results.Length == 0 && context.Spell.DefenseType == SpellDefenseType.None)
            foreach (var target in (context.Targets is { Count: > 0 } ? context.Targets : new List<ICharacter> { context.Caster }).Distinct())
                cues.Add(new(id, profile.Family, profile.Placement == SpellVfxPlacement.Area
                    ? SpellVfxPlacement.Ground : profile.Placement, target, Array.Empty<PF2eVec>(), Array.Empty<DamageResult>(), 0, power));
        return cues;
    }
}
