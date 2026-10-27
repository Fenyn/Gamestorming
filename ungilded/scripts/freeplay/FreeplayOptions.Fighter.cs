using System.Collections.Generic;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;

namespace Ungilded.Freeplay;

public static partial class FreeplayOptions
{
    private static void AddRemainingFighterOptions(List<FreeplayOption> result)
    {
        void Add(System.Func<CharacterFeature> factory, string description, string? requires = null)
        {
            var definition = factory();
            var access = new FeatAccess(definition.FeatureId + "-fighter", "fighter", definition.LevelRequirement,
                () => { var feature = factory(); feature.Description = description; return feature; });
            result.Add(new(access.Id, Class, ["player"], access.Level, access.CreateFeature, Requires: requires));
        }
        Add(() => new DevotedGuardianFeature(), "After Raising a Shield, guard an adjacent creature for +1 circumstance AC, or +2 with a tower shield. Ends when adjacency or your raised shield ends.");
        Add(() => new LightningSwapFeature(), "Stow held items and draw up to two carried weapons, or a shield and a weapon, with one Interact action. Flourish.");
        Add(() => new UnitedAssaultFeature(), "Strike with +1 circumstance damage per other creature that damaged the target since its last turn ended, up to +4. Flourish.");
        Add(() => new BarrelingChargeFeature(), "Stride through enemies with one Athletics check against their Fortitude DCs, then optionally Strike. A failed check stops movement before the enemy. Other movement speeds can replace Stride.");
        Add(() => new EverstandStrikeFeature(), "Press. Strike with your two-handed shield. A damaging hit also Raises your Shield.", "everstand-stance-fighter");
        Add(() => new FarabellusFlipFeature(), "React to an enemy's melee Strike for +2 circumstance AC. If it still hits, optionally Step while remaining within that enemy's reach.");
        Add(() => new HaftStrikerStanceFeature(), "Treat your two-handed hammer, spear, or polearm's haft as a second simple 1d4 bludgeoning weapon with agile and finesse. It shares fundamental runes. Abilities requiring two-handed weapons are unavailable.");
        Add(() => new InuredToAlchemyFeature(), "Successful saves against alchemical poisons, drugs, and addictions reduce the stage by 2, or 3 on a critical success. Virulent afflictions reduce these amounts by 1.");
        Add(() => new KnockSenseFeature(), "Make a nonlethal Strike against a confused ally without the usual penalty. A damaging hit automatically ends confusion.");
        Add(() => new PainToleranceFeature(), "Mental resistance equals half your level. Gain +1 circumstance to saves against effects that can cause clumsy, drained, or enfeebled.");
        Add(() => new ShieldWallFeature(), "When an adjacent ally Raises a Shield while your shield is raised, spend a reaction to give both standard cover. Both shields must stay raised and both creatures adjacent. You can Take Cover for greater cover; this cover cannot enable Hide.");
    }
}
