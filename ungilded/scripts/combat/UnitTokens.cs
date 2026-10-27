using System.Collections.Generic;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>The unit tokens on the board of the running encounter, by engine id.</summary>
public sealed class UnitTokens : Dictionary<int, UnitVisual3D>
{
    /// <summary>The unit's token, or null for one without a token.</summary>
    public UnitVisual3D? For(ICharacter character) => this.GetValueOrDefault(character.UniqueId);

    /// <summary>The HP the board shows for a unit, or null for one without a token.</summary>
    public int? ShownHp(ICharacter character) => TryGetValue(character.UniqueId, out var unit) ? unit.ShownHp : null;
}
