using System.Collections.Generic;
using System.Linq;
using PF2e.RuleEvents.Features;

namespace Ungilded.Freeplay;

public static partial class FreeplayOptions
{
    private static void AddRogueOptions(List<FreeplayOption> result)
    {
        foreach (var definition in RogueFeatCatalog.Definitions)
        {
            int existing = result.FindIndex(option => option.Id == definition.Id);
            if (existing >= 0 && result[existing].Level == definition.Level)
            {
                var previous = result[existing];
                result[existing] = previous with { Heroes = previous.Heroes.Length == 0 ? previous.Heroes
                    : previous.Heroes.Concat(new[] { "elara" }).Distinct().ToArray() };
                continue;
            }
            var access = RogueFeatCatalog.Access(definition.Id, "rogue");
            result.Add(new(existing >= 0 ? access.Id + "-rogue" : access.Id, Class, ["elara"], access.Level,
                access.CreateFeature, Requires: definition.Requires));
        }
        result.Add(new("pickpocket", Skill, [], 1, () => new PickpocketFeature()));
    }
}
