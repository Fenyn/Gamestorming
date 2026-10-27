using System.Collections.Generic;
using System.Linq;
using PF2e.RuleEvents.Features;

namespace Ungilded.Freeplay;

public static partial class FreeplayOptions
{
    /// <summary>Catalog feats whose rules need host support that does not exist yet. None are pending.</summary>
    private static bool SorcererHostPending(string id) => false;

    /// <summary>Freeplay offers Remaster feats only (user ruling 2026-10-26).</summary>
    private static bool SorcererLegacy(string id) => SorcererFeatCatalog.LegacyLevel6.Contains(id);

    private static void AddSorcererOptions(List<FreeplayOption> result)
    {
        foreach (string id in SorcererFeatCatalog.Ids)
        {
            if (SorcererHostPending(id) || SorcererLegacy(id)) continue;
            string optionId = id switch { "widen-spell" => "widen-spell-flick", "steady-spellcasting" => "steady-spellcasting-flick",
                "quickened-casting" => "quickened-casting-flick", _ => id };
            int existing = result.FindIndex(option => option.Id == optionId);
            if (existing >= 0)
            {
                var previous = result[existing];
                result[existing] = previous with { Heroes = previous.Heroes.Concat(new[] { "flick" }).Distinct().ToArray() };
                continue;
            }
            var access = SorcererFeatCatalog.Access(id, "sorcerer");
            result.Add(new(optionId, Class, ["flick"], access.Level, access.CreateFeature));
        }
        if (result.All(option => option.Id != "quickened-casting-flick"))
            result.Add(new("quickened-casting-flick", Class, ["flick"], 10, () => Spellshape("quickened-casting-flick", "Quickened Casting",
                "Once per day, reduce the actions needed for your next eligible spell by 1.",
                new PF2e.Actions.QuickenedCastingAction { ActionId = "quickened-casting", ActionName = "Quickened Casting", ActionCostCount = 0, IsFreeAction = true }, 10)));
    }
}
