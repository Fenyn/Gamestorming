using PF2e.Core;
using PF2e.Data;
using PF2e.RuleEvents;
using PF2e.RuleEvents.Features;

namespace Ungilded.Content;

/// <summary>
/// Heritage resistance to one damage type equal to half the character's level (minimum 1), as
/// Wintertouched Human grants for cold. Written into the character's <see cref="PF2e.CharacterComponents.DefenseProfile"/>
/// so the resistance reads like any other. The value is fixed at grant; re-grant after a level up.
/// </summary>
public sealed class HalfLevelResistanceFeature : CharacterFeature
{
    public DamageType ResistanceType { get; init; }

    private readonly ElementalResistanceFeature _resistance = new() { RegisterInDefenseProfile = true };

    public static int ValueAt(int level) => ElementalResistanceFeature.ValueAt(level);

    public override void OnGranted(ICharacter character, RuleEventBus bus)
    {
        _resistance.ResistanceType = ResistanceType;
        _resistance.OnGranted(character, bus);
    }

    public override void OnRevoked(ICharacter character, RuleEventBus bus)
        => _resistance.OnRevoked(character, bus);
}
