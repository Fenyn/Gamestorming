using System.Linq;
using System.Collections.Generic;
using PF2e.CharacterComponents;
using PF2e.Core;

namespace Ungilded.Combat;

/// <summary>What a hit shows: the number on the popup and the HP the bar moves to.</summary>
public sealed partial class GodotPresenter3D
{
    /// <summary>The word before the number when temporary HP soaked the whole hit ("Temp 5").</summary>
    private const string TempHpPopupLabel = "Temp";

    /// <summary>The word before the 0 when resistance took the whole hit.</summary>
    private const string ResistedPopupLabel = "Resisted";

    /// <summary>HP pools whose damage rolls already reach the dice panel.</summary>
    private readonly HashSet<Health> _rolledPools = new();

    /// <summary>The HP the target had right after this hit, or null when the event carries no damage
    /// result. The bar moves to it rather than to the live HP, which may already include a later
    /// hit of the same action.</summary>
    public static int? HpAfter(BattleEvent evt)
    {
        if (evt.Type == BattleEventType.Healed)
            return evt.Outcomes.OfType<HealingOutcome>().LastOrDefault(healing => ReferenceEquals(healing.Pool, evt.Target?.Health))?.HpAfter;
        if (evt.Type != BattleEventType.DamageDealt || evt.Damage is not { } damage) return null;
        if (damage.HpBefore <= 0 && damage.HpAfter <= 0 && evt.Target?.Health?.CurrentHP > 0) return null;
        return damage.HpAfter;
    }

    /// <summary>Damage always shows its number. A spell's degree is the target's save, so a failed save
    /// is a hit; a missed attack gets its callout from AttackRolled.</summary>
    private static DamagePopup3D DamagePopupFor(BattleEvent evt)
    {
        var degree = evt.Degree < PF2e.Data.DegreeOfSuccess.Success ? null : evt.Degree;
        int absorbed = evt.Damage?.TempHpAbsorbed ?? 0;
        if ((evt.IntValue ?? 0) == 0 && absorbed > 0)
            return DamagePopup3D.Create(absorbed, evt.DamageType, degree, TempHpPopupLabel);
        if ((evt.IntValue ?? 0) == 0 && evt.Damage is { ResistanceApplied: > 0 })
            return DamagePopup3D.Create(0, evt.DamageType, degree, ResistedPopupLabel);
        return DamagePopup3D.Create(evt.IntValue ?? 0, evt.DamageType, degree,
            evt.Get<string>(BombEventKeys.PopupLabel));
    }

    /// <summary>Take the last blow's numbers and callouts off the board before the next roll shows.</summary>
    public void ClearPopups()
    {
        if (!Godot.GodotObject.IsInstanceValid(_popupLayer)) return;
        foreach (var child in _popupLayer.GetChildren())
            if (child is DamagePopup3D popup) popup.Clear();
    }

    /// <summary>The token of a unit, retired ones included, while its node is alive.</summary>
    public bool TryGetUnit(int uniqueId, out UnitVisual3D visual)
        => _units.TryGetValue(uniqueId, out visual!) && Godot.GodotObject.IsInstanceValid(visual);
}
