using System.Collections.Generic;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;

namespace Ungilded.Freeplay;

public static partial class FreeplayOptions
{
    private static void AddRemainingFighterOptions(List<FreeplayOption> result)
    {
        void Add(System.Func<CharacterFeature> factory, string description)
        {
            var definition = factory();
            var access = new FeatAccess(definition.FeatureId + "-fighter", "fighter", definition.LevelRequirement,
                () => { var feature = factory(); feature.Description = description; return feature; });
            result.Add(new(access.Id, Class, ["player"], access.Level, access.CreateFeature));
        }
        Add(() => new LightningSwapFeature(), "Stow held items and draw up to two carried weapons, or a shield and a weapon, with one Interact action. Flourish.");
        Add(() => new BarrelingChargeFeature(), "Stride through enemies with one Athletics check against their Fortitude DCs, then optionally Strike. A failed check stops movement before the enemy. Other movement speeds can replace Stride.");
        Add(() => new HaftStrikerStanceFeature(), "Treat your two-handed hammer, spear, or polearm's haft as a second simple 1d4 bludgeoning weapon with agile and finesse. It shares fundamental runes. Abilities requiring two-handed weapons are unavailable.");
    }
}
