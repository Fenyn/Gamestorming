using System.Linq;
using System.Collections.Generic;
using PF2e.Actions;
using PF2e.RuleEvents.Features;
using Ungilded.Data;
using PF2e.Core;

namespace Ungilded.Presets;

/// <summary>Two fixed, tradition-legal additional cantrips for the authored Expansion selections.</summary>
internal static class FeatCantrips
{
    internal static void Apply(PF2eCharacter c)
    {
        foreach (var feature in c.Features.ActiveFeatures.OfType<CantripExpansionFeature>())
            feature.RefreshSelections(c);
    }
    internal static IEnumerable<SpellAction> Choices(ICharacter c)
    {
        foreach(var id in ExtraIds(c))
        {
            var spell=id.StartsWith("feat-")?UtilityCantrips.Get(id):PresetSpells.Get(id);
            if (spell!=null) yield return spell;
        }
    }
    private static string[] ExtraIds(ICharacter c) => c.Id switch
        {
            "fenwick"=>[PresetSpells.DazeId,"feat-caustic-blast"],
            "sera"=>[PresetSpells.IgnitionId,PresetSpells.TelekineticProjectileId],
            "oskar"=>["feat-void-warp","feat-haunting-hymn"],
            "flick"=>["feat-timber","feat-caustic-blast"],
            _=>[],
        };
}
