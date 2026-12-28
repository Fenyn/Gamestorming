using System.Collections.Generic;
using System.Linq;
using PF2e.Classes;
using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents.Features;
using PF2e.Spellcasting;
using Ungilded.Presets;

namespace Ungilded.Freeplay;

public static class FreeplayDoctrines
{
    public static IReadOnlyList<string> Available => ClericDoctrineCatalog.Ids;
    public static string Normalize(string? doctrine) => Available.Contains(doctrine ?? "") ? doctrine! : "warpriest";
    public static string Name(string doctrine) => ClericDoctrineCatalog.Name(Normalize(doctrine));
    public static string Domain(string? domain) => ClericDomainCatalog.Ids.Contains(domain ?? "") ? domain! : "healing";
    public static SubclassDefinition Subclass(FreeplayBuild build) => ClericDoctrineCatalog.Create(Normalize(build.Doctrine),
        Normalize(build.Doctrine) == "cloistered-cleric" ? ClericDomainCatalog.Create(FreeplayFaith.Domain(build, build.DoctrineDomain)) : null);

    public static FreeplayBuild Change(FreeplayBuild build, string doctrine, string domain, int level)
    {
        var replacement = build.Copy(); replacement.Doctrine = Normalize(doctrine); replacement.DoctrineDomain = FreeplayFaith.Domain(build, domain);
        return FreeplayBuildEdit.Settle(replacement, level);
    }
    public static bool Granted(PF2eCharacter hero, FreeplayOption option) => (option.Id == "deadly-simplicity" || option.Id.StartsWith("domain-initiate-"))
        && hero.Features.ActiveFeatures.Any(feature => feature.FeatureId == option.Id);
}
