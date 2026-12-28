using PF2e.Actions;
using PF2e.Companions;
using PF2e.Core;
using PF2e.Data;
using PF2e.Spellcasting;
using PF2e.Spellcasting.Zones;

namespace Ungilded.Rules;

/// <summary>Ice the witch can form around the familiar each time a hex is Cast or Sustained.</summary>
internal sealed class FreezingRime : SustainEffect
{
    private const string Name = "Familiar of Freezing Rime";
    private const int BurstFeet = 5;

    public override void OnSustain(ICharacter caster, SpellAction spellAction) => Offer(caster);

    internal static void Offer(ICharacter witch)
    {
        if (witch.Features?.HasFeature<PatronFamiliar>() != true || EncounterRuntime.Of(witch) is not { } runtime
            || FamiliarBond.For(witch) is not { CanJoinEncounter: true, Companion.IsAttached: true } bond) return;
        runtime.Start(async () =>
        {
            if (await runtime.Choices.RequestEffect(witch, bond.Creature, Name, "Squares within 5 feet of the familiar are difficult terrain until your next turn starts."))
                Freeze(runtime, witch, bond.Creature);
        });
    }

    private static void Freeze(EncounterRuntime runtime, ICharacter witch, ICharacter familiar)
        => SpellZoneRegistry.For(runtime).Create(
            new SpellZoneDefinition { Key = "freezing-rime", Name = "Ice", Terrain = SpellZoneTerrain.Difficult, HeightFeet = 0, ReplacesPrevious = true },
            new SpellZonePlacement { Shape = SpellZoneShapeKind.Emanation, AnchorTile = familiar.GridPosition, SizeFeet = BurstFeet },
            witch, new SpellZoneCast { DurationRounds = 1, DurationKind = SpellDuration.Rounds });
}
