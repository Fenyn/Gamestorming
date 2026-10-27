using Godot;

namespace Ungilded.Freeplay;

/// <summary>One hero on the expedition screen: name and class, an HP bar, the held light, spell
/// resources for a caster, and a row the director fills with the hero's out-of-combat actions.</summary>
public partial class RunHeroCard : PanelContainer
{
    private Label _name = null!, _class = null!, _health = null!, _casting = null!, _light = null!;
    private ProgressBar _bar = null!;

    public HBoxContainer Actions { get; private set; } = null!;

    public override void _Ready()
    {
        _name = GetNode<Label>("%HeroName");
        _class = GetNode<Label>("%HeroClass");
        _health = GetNode<Label>("%HealthText");
        _casting = GetNode<Label>("%Casting");
        _light = GetNode<Label>("%Light");
        _bar = GetNode<ProgressBar>("%HealthBar");
        Actions = GetNode<HBoxContainer>("%Actions");
    }

    /// <summary>Fill the card. An empty <paramref name="casting"/> hides the spell line and an empty
    /// <paramref name="light"/> hides the light line; <paramref name="lightTip"/> is its hover.</summary>
    public void Present(string name, string heroClass, int hp, int maxHp, string casting, string light = "", string lightTip = "")
    {
        _name.Text = name;
        _class.Text = heroClass;
        _health.Text = $"{hp} / {maxHp} HP";
        _bar.MaxValue = maxHp;
        _bar.Value = hp;
        _casting.Text = casting;
        _casting.Visible = casting.Length > 0;
        _light.Text = light;
        _light.TooltipText = lightTip;
        _light.Visible = light.Length > 0;
    }
}
