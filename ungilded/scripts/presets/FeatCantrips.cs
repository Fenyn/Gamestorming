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
            var spell=PresetSpells.Get(id)??UtilityCantrips.Get(id);
            if (spell!=null) yield return spell;
        }
    }
    private static string[] ExtraIds(ICharacter c) => Ungilded.Freeplay.FreeplayRoster.ClassId(c.Id) switch
        {
            "fenwick"=>[PresetSpells.DazeId,"feat-caustic-blast"],
            "oskar"=>["feat-void-warp","feat-haunting-hymn"],
            "flick"=>["gouging-claw","feat-caustic-blast"],
            "sera"=>[PresetSpells.TelekineticProjectileId,"gouging-claw"],
            _=>[],
        };
}
