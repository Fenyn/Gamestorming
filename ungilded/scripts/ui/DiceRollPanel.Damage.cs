using Godot;

namespace Ungilded.UI;

/// <summary>The damage a roll led to, in the settled row.</summary>
public partial class DiceRollPanel
{
    private Control _damage = null!;
    private Label _damageAmount = null!;
    private Label _damageTypes = null!;

    /// <summary>The damage of the roll on show, when it is known only after the roll has played.</summary>
    public void SetDamage(RollDamage? damage)
    {
        if (_current == null || _current.Damage == damage) return;
        _current.Damage = damage;
        FillRow(_current.Roll, damage);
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
