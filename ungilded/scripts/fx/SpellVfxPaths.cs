using System;
using System.Collections.Generic;
using System.Linq;
using PF2e;
using PF2e.Data;

namespace Ungilded.Fx;

public sealed record SpellVfxPathCue(string Family, Vector2 Start, Vector2 End, float Power);

/// <summary>Line delivery uses the resolved footprint, including an empty line and any terrain clipping.</summary>
public static class SpellVfxPaths
{
    public static IReadOnlyList<SpellVfxPathCue> From(SpellContext? context)
    {
        if (context is not { IsPreview: false, Counteracted: false, SourceAction: not null,
            AreaResult: { AreaType: AreaType.Line, AffectedTiles.Count: > 0 } area })
            return Array.Empty<SpellVfxPathCue>();
        var profile = SpellVfxCatalog.Find(context.SourceAction.SpellId);
        if (profile?.AreaLinkFamily == null) return Array.Empty<SpellVfxPathCue>();
        // A cast that only names a square starts at the edge of the caster, as the rules draw it.
        var aim = area.Aim ?? (context.Caster == null ? null : PF2e.Utilities.AreaTemplates.DefaultLineAim(context.Caster.GridPosition,
            context.Caster.TileWidth, new Vector2(area.Origin.x + 0.5f, area.Origin.y + 0.5f)));
        var start = aim?.Origin ?? new Vector2(area.Origin.x + 0.5f, area.Origin.y + 0.5f);
        var farthest = area.AffectedTiles.OrderByDescending(tile =>
            Math.Pow(tile.x + 0.5f - start.x, 2) + Math.Pow(tile.y + 0.5f - start.y, 2)).First();
        var end = aim?.Target ?? new Vector2(farthest.x + 0.5f, farthest.y + 0.5f);
        float dx = end.x - start.x, dy = end.y - start.y;
        float length = MathF.Sqrt(dx * dx + dy * dy);
        if (length < 0.001f) return Array.Empty<SpellVfxPathCue>();
        dx /= length; dy /= length;
        // The far edge of the last resolved square bounds the beam. Do not use the spell's nominal range.
        float reach = area.AffectedTiles.Max(tile =>
            (tile.x + 0.5f - start.x) * dx + (tile.y + 0.5f - start.y) * dy)
            + 0.5f * (MathF.Abs(dx) + MathF.Abs(dy));
        if (reach <= 0) return Array.Empty<SpellVfxPathCue>();
        return new[] { new SpellVfxPathCue(profile.AreaLinkFamily, start,
            new Vector2(start.x + dx * reach, start.y + dy * reach), profile.Power) };
    }
}
