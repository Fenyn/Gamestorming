using System.Linq;
using Godot;
using PF2e.Utilities;

namespace Ungilded.Combat;

public partial class UnitVisual3D
{
    /// <summary>Hang the hand light on the body: the light item the character holds, or the scripted
    /// lantern of a listed carrier. A scripted lantern's light goes out at 0 HP on the bar (dying or
    /// dead), the state the Dying badge shows, and comes back when the bar rises again. A held item's
    /// light follows its own lit state.</summary>
    private void ConfigureLantern() => GetNode<HandLantern>("%Lantern")
        .Bind(_sprite, _character.Id, () => ShownHp > 0 && _character.Health?.IsDead != true,
            () => CarriedLights.HeldLights(_character).FirstOrDefault());
}
