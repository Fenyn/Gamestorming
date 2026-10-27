using System.Collections.Generic;
using System.Linq;
using PF2e.RuleEvents.Features;

namespace Ungilded.Freeplay;

public static partial class FreeplayOptions
{
    private static void AddBarbarianOptions(List<FreeplayOption> result)
    {
        foreach (string id in BarbarianFeatCatalog.Ids)
        {
            string optionId = id switch { "second-wind" => "second-wind-barbarian",
                "reactive-strike" => "reactive-strike-barbarian", "pain-tolerance" => "pain-tolerance-fighter",
                "swipe" or "barreling-charge" or "farabellus-flip" or "inured-to-alchemy" => id + "-fighter", _ => id };
            int existing = result.FindIndex(option => option.Id == optionId);
            if (existing >= 0)
            {
                var previous = result[existing];
                result[existing] = previous with { Heroes = previous.Heroes.Concat(new[] { "arkus" }).Distinct().ToArray(),
                    Factory = () => BarbarianFeatCatalog.Create(id) };
                continue;
            }
            var access = BarbarianFeatCatalog.Access(id, "barbarian");
            result.Add(new(optionId, Class, ["arkus"], access.Level, access.CreateFeature));
        }
    }
}
