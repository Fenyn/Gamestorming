using Godot;
using Ungilded.UI;

namespace Ungilded.Fishing;

/// <summary>The bars of fishing at the bottom of the screen: the lure with the power of the cast, and the fight.</summary>
public partial class FishingBars : CanvasLayer
{
    [Export] public ItemIconCatalog Icons { get; set; } = null!;

    /// <summary>The player's bar with the fish in it, and without.</summary>
    [Export] public Color OverColor { get; set; } = Colors.Green;
    [Export] public Color OffColor { get; set; } = Colors.Orange;

    private Control _cast = null!, _power = null!, _fill = null!, _fight = null!, _fish = null!, _stamina = null!, _keys = null!;
    private ColorRect _bar = null!;
    private TextureRect _icon = null!, _fishIcon = null!;
    private Label _name = null!, _metres = null!;
    private KeyHintBar _hints = null!;

    public override void _Ready()
    {
        (_cast, _power, _fill, _icon, _name) = (GetNode<Control>("%Cast"), GetNode<Control>("%Power"), GetNode<Control>("%PowerFill"), GetNode<TextureRect>("%LureIcon"), GetNode<Label>("%LureName"));
        (_fight, _bar, _fish, _fishIcon) = (GetNode<Control>("%Fight"), GetNode<ColorRect>("%FightBar"), GetNode<Control>("%Fish"), GetNode<TextureRect>("%FishIcon"));
        (_stamina, _metres, _keys, _hints) = (GetNode<Control>("%Stamina"), GetNode<Label>("%Metres"), GetNode<Control>("%Keys"), GetNode<KeyHintBar>("%Hints"));
        Clear();
    }

    public void Clear() => Hide();

    public void ShowCast(LureData lure, int count, float power)
    {
        ShowLure(lure, count);
        _power.Show();
        _keys.Show();
        _fill.AnchorRight = power;
        _hints.Show(new (StringName, string)[] { (InputNames.Interact, "Throw"), (InputNames.FarmRow, "Lure") });
    }

    public void ShowLure(LureData lure, int count)
    {
        Show();
        _cast.Show();
        _power.Hide();
        _keys.Hide();
        _fight.Hide();
        _icon.Texture = Icons.For(lure.Id);
        _name.Text = lure.Endless ? lure.Name : $"{lure.Name} ({count})";
    }

    public void ShowFight(Fight fight, FishData fish)
    {
        Show();
        _cast.Hide();
        _keys.Hide();
        _fight.Show();
        (_bar.AnchorLeft, _bar.AnchorRight) = (fight.Bar - fight.BarWidth / 2f, fight.Bar + fight.BarWidth / 2f);
        _bar.Color = fight.Over ? OverColor : OffColor;
        (_fish.AnchorLeft, _fish.AnchorRight) = (fight.Fish, fight.Fish);
        _fishIcon.Texture = Icons.For(fish.Id);
        _stamina.AnchorRight = fight.Stamina;
        _metres.Text = $"{fight.Left:0.0} m";
    }
}
