using System.Collections.Generic;
using System.Linq;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;

namespace Ungilded.Freeplay;

public static partial class FreeplayOptions
{
    private static void AddClericOptions(List<FreeplayOption> result)
    {
        foreach (string id in ClericFeatCatalog.Ids)
        {
            if (id is "domain-initiate" or "expanded-domain-initiate") continue;
            var access = ClericFeatCatalog.Access(id, "cleric");
            string optionId = id == "steady-spellcasting" ? "steady-spellcasting-tharr" : id;
            int existing = result.FindIndex(option => option.Id == optionId);
            if (existing >= 0)
            {
                var previous = result[existing];
                result[existing] = previous with { Heroes = previous.Heroes.Append("tharr").Distinct().ToArray(),
                    Level = access.Level, Factory = access.CreateFeature };
            }
            else result.Add(new(id, Class, ["tharr"], access.Level, access.CreateFeature));
        }
        foreach (string domain in ClericDomainCatalog.PrimaryIds)
            result.Add(new("domain-initiate-" + domain, Class, ["tharr"], 1,
                () => new DomainInitiateFeature(ClericDomainCatalog.Create(domain))));
        foreach (string domain in ClericDomainCatalog.AlternateIds)
            result.Add(new("expanded-domain-initiate-" + domain, Class, ["tharr"], 4,
                () => new ExpandedDomainInitiateFeature(ClericDomainCatalog.Create(domain))));
    }
}
