using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>The unit tokens on the board of the running encounter, by engine id.</summary>
public sealed class UnitTokens : Dictionary<int, UnitVisual3D>
{
    /// <summary>The unit's token, or null for one without a token.</summary>
    public UnitVisual3D? For(ICharacter character) => this.GetValueOrDefault(character.UniqueId);

    /// <summary>The HP the board shows for a unit, or null for one without a token.</summary>
    public int? ShownHp(ICharacter character) => Shown(character.UniqueId)?.ShownHp;

    /// <summary>True once the board has shown the unit die.</summary>
    public bool ShownDead(ICharacter character) => Shown(character.UniqueId)?.ShownDead ?? character.Health?.IsDead == true;

    private readonly Dictionary<int, UnitVisual3D> _slain = new();

    /// <summary>The unit's token, or the body of one the engine has removed while its last hit still plays. Null for neither.</summary>
    public UnitVisual3D? Shown(int id) => TryGetValue(id, out var unit) ? unit
        : _slain.TryGetValue(id, out var body) && GodotObject.IsInstanceValid(body) && !body.IsQueuedForDeletion() ? body : null;

    /// <summary>Take a unit's token off the board. The body stays readable through <see cref="Shown"/> until its node is freed.</summary>
    public void Retire(int id)
    {
        foreach (int gone in _slain.Where(s => !GodotObject.IsInstanceValid(s.Value)).Select(s => s.Key).ToArray()) _slain.Remove(gone);
        if (Remove(id, out var unit)) _slain[id] = unit;
    }

    /// <summary>Forget every token and body, as an encounter resets.</summary>
    public void Reset()
    {
        Clear();
        _slain.Clear();
    }
}
