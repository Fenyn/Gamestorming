using System.Threading.Tasks;
using Godot;

namespace Ungilded.UI;

/// <summary>The damage a roll led to, in the settled row.</summary>
public partial class DiceRollPanel
{
    private Control _damage = null!;
    private Label _damageAmount = null!;
    private Label _damageTypes = null!;

    /// <summary>The damage dice that have landed and still show.</summary>
    public System.Collections.Generic.IReadOnlyList<DamageDie> DamageDice => _dice.Landed;

    /// <summary>True while the row prints the damage.</summary>
    public virtual bool DamageShown => _damage.Visible && _damage.Modulate.A >= 1;

    /// <summary>What joins the damage dice on show, or "".</summary>
    public string DamageBonus => _current?.Damage?.Bonus ?? "";

    /// <summary>The damage of the roll on show, when it is known only after the roll has played: its dice roll then.</summary>
    public void SetDamage(RollDamage? damage)
    {
        if (_current == null || (_current.Damage?.Amount, _current.Damage?.Types) == (damage?.Amount, damage?.Types)) return;
        bool roll = _current.Damage == null && damage?.Dice.Count > 0 && Settled && AnimationsEnabled && !Held;
        _current.Damage = damage;
        FillRow(_current.Roll, damage);
        if (!roll) return;
        _tween?.Kill();
        _current.Result = new TaskCompletionSource(TaskCreationOptions.RunContinuationsAsynchronously);
        _current.DiceDone = _resting = _fading = ResultShowing = false;
        _phase = Phase.Beat;
        KeepUp();
        ShowSettledRow();
        RollDamageDice(_current);
    }

    private void FillDamage(RollDamage? damage)
    {
        _damage.Visible = damage != null;
        if (damage == null) return;
        _damageAmount.Text = damage.Amount.ToString();
        _damageTypes.Text = damage.Types.Length > 0 ? damage.Types : "damage";
        FitText(_damageTypes);
    }
}
