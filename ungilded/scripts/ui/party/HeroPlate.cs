using Godot;
using PF2e.Conditions;
using PF2e.Core;

namespace Ungilded.UI;

/// <summary>A hero's name, HP and bar, with the HP an item can restore drawn past the end of the bar.
/// Handing an item over puts the item and its count in place of "HP".</summary>
public partial class HeroPlate : PanelContainer
{
    private Label _name = null!, _mark = null!, _left = null!;
    private RollLabel _hp = null!;
    private ICharacter? _shown;
    private TextureRect _icon = null!;
    private ProgressBar _bar = null!, _gain = null!;

    public string MarkText => _mark.Text;
    public string LeftText => _left.Text;
    public string HpText => _hp.Target;
    public double GainTo => _gain.Value;

    public override void _Ready()
    {
        _name = GetNode<Label>("%Name");
        _mark = GetNode<Label>("%Mark");
        _left = GetNode<Label>("%Left");
        _hp = GetNode<RollLabel>("%Hp");
        _icon = GetNode<TextureRect>("%Icon");
        _bar = GetNode<ProgressBar>("%Bar");
        _gain = GetNode<ProgressBar>("%Gain");
    }

    public bool Lit { set => ThemeTypeVariation = value ? ThemeNames.PartyPlateLit : ThemeNames.PartyPlate; }

    /// <param name="gain">HP an item can restore, drawn on the bar.</param>
    /// <param name="count">An item count to show in place of "HP", or null.</param>
    /// <param name="mark">A word at the end of the name row, or empty.</param>
    public void Show(ICharacter hero, int gain, Texture2D? icon, string? count, string mark)
    {
        int hp = Mathf.Max(0, hero.Health.CurrentHP), max = hero.Health.MaxHP;
        bool roll = ReferenceEquals(_shown, hero) && IsVisibleInTree();
        _shown = hero;
        int dying = hero.Conditions?.GetConditionValue(Condition.Dying) ?? 0;
        _name.Text = hero.Name;
        _mark.Text = mark;
        _left.Text = count ?? (dying > 0 ? $"Dying {dying}" : "HP");
        _left.ThemeTypeVariation = count == null && dying > 0 ? ThemeNames.PartyAlert : count == null ? ThemeNames.PartyMuted : ThemeNames.PartyText;
        _icon.Texture = icon;
        _icon.Visible = count != null && icon != null;
        _hp.Set($"{hp}/{max}", roll);
        _bar.MaxValue = _gain.MaxValue = max;
        MenuMotion.Fill(_bar, hp, roll);
        _bar.ThemeTypeVariation = ThemeNames.HpBarFor(max > 0 ? hp / (float)max : 0f);
        _gain.Value = gain > 0 ? hp + gain : 0;
    }
}
