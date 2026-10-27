using PF2e.Actions;
using PF2e.Core;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>A running player command and the choices made for its Strike so far: the target (picked with the
/// command, or later for Barreling Charge) and the square picked to Strike from. The weapon prompt reads it to
/// forecast each weapon, and the destination and target pickers read it to forecast the hovered square or foe.</summary>
internal sealed class StrikeChoice
{
    public StrikeChoice(ICharacter actor, BaseAction action) { Actor = actor; Action = action; }

    public ICharacter Actor { get; }
    public BaseAction Action { get; }
    public ICharacter? Target { get; set; }

    /// <summary>The destination the player picked before the Strike, or null while none was picked.</summary>
    public PF2eVec? Destination { get; set; }

    /// <summary>True once the action's Strike resolved. A picker after it (Skirmish Strike's Step) forecasts nothing.</summary>
    public bool Struck { get; set; }
}
