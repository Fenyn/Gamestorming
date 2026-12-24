using Godot;

namespace Ungilded.UI;

/// <summary>Damage dice for the roll they belong to. The engine applies a Strike's damage in the same
/// frame it logs the attack roll, so the newest roll owns it when it is an attack that hit and has
/// no damage yet.</summary>
public partial class DiceRollPanel
{
    private Control _damage = null!;
    private Label _damageAmount = null!;
    private Label _damageTypes = null!;

    /// <summary>True from the start of a full beat until its outcome hold ends; damage arriving later
    /// shows only in the settled row.</summary>
    private bool _awaitingDamage;

    /// <summary>The damage the engine just applied, for the newest roll if it is an attack that hit.</summary>
    public void ShowDamage(DamageRoll damage)
    {
        var latest = _pending.Count > 0 ? _pending.ToArray()[^1] : _current;
        if (latest is not { Damage: null } || !latest.Roll.IsAttack || latest.Roll.DegreeIndex < DegreeZones.Success) return;
        if (latest == _current && _phase != Phase.Beat && Beat?.Pace != RollPace.Settled) return;
        latest.Dice = damage;
        latest.Damage = RollDamage.From(damage);
        if (latest != _current) return;
        FillRow(latest.Roll, latest.Damage);
        if (_awaitingDamage) Hero?.SetDamage(damage);
    }

    /// <summary>The damage <paramref name="target"/> just took after a save. It belongs to the newest roll when that
    /// is this creature's save, which may have settled while a reaction prompt was open.</summary>
    public void ShowSaveDamage(string target, RollDamage damage)
    {
        var latest = _pending.Count > 0 ? _pending.ToArray()[^1] : _current;
        if (latest is not { Damage: null, Roll: { IsSave: true, HasDie: true } roll }
            || !roll.Prefix.StartsWith(target + ":", System.StringComparison.Ordinal)) return;
        latest.Damage = damage;
        if (latest == _current) FillRow(roll, damage);
    }

    private void FillDamage(RollDamage? damage)
    {
        _damage.Visible = damage != null;
        if (damage == null) return;
        _damageAmount.Text = damage.Amount.ToString();
        _damageTypes.Text = damage.Types.Length > 0 ? damage.Types : "damage";
    }
}
