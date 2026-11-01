using System.Collections.Generic;
using System.Linq;
using PF2e.RuleEvents.Features;

namespace Ungilded.Freeplay;

public static partial class FreeplayOptions
{
    private const string Fenwick = "fenwick";

    /// <summary>
    /// Option ids that differ from the Core feat id. Saved builds keep "widen-spell-fenwick"; Bespell Strikes needs
    /// the wizard's arcane version, so it cannot share the sorcerer's option.
    /// </summary>
    private static string WizardOptionId(string id) => id switch
    {
        "widen-spell" => "widen-spell-fenwick",
        "bespell-strikes" => "bespell-strikes-fenwick",
        _ => id,
    };

    /// <summary>
    /// Every Core wizard feat of levels 1 to 6. The catalog holds Remaster feats only (user ruling 2026-10-26), so
    /// Spell Penetration and Advanced School Spell are no longer offered.
    /// </summary>
    private static void AddWizardOptions(List<FreeplayOption> result)
    {
        foreach (string id in WizardFeatCatalog.Ids)
        {
            string optionId = WizardOptionId(id);
            int existing = result.FindIndex(option => option.Id == optionId);
            if (existing >= 0)
            {
                var previous = result[existing];
                result[existing] = previous with { Heroes = previous.Heroes.Concat(new[] { Fenwick }).Distinct().ToArray() };
                continue;
            }
            var access = WizardFeatCatalog.Access(id, "wizard");
            result.Add(new(optionId, Class, [Fenwick], access.Level, access.CreateFeature));
        }
    }
}
