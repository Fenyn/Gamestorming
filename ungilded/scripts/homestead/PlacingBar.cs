using System;
using System.Collections.Generic;
using Godot;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>What the player is putting on the farm, its price, and the keys that work.</summary>
public partial class PlacingBar : Control
{
    [Export] public PackedScene AmountScene { get; set; } = null!;
    [Export] public StringName ShortVariation { get; set; } = "";

    /// <summary>A key of the bar was clicked.</summary>
    public event Action<StringName>? Clicked;

    private Label _name = null!;
    private Control _amounts = null!, _plate = null!;
    private KeyHintBar _hints = null!;

    public override void _Ready()
    {
        _name = GetNode<Label>("%Name");
        _amounts = GetNode<Control>("%Amounts");
        _plate = GetNode<Control>("%Plate");
        _hints = GetNode<KeyHintBar>("%Hints");
        _hints.Clicked += key => Clicked?.Invoke(key);
        Hide();
    }

    public void Show(string name, IReadOnlyList<AmountView> price, IEnumerable<(StringName, string)> hints)
    {
        _name.Text = name;
        _plate.Visible = name.Length > 0;
        _hints.Show(hints);
        foreach (var old in _amounts.GetChildren())
        {
            _amounts.RemoveChild(old);
            old.QueueFree();
        }
        foreach (var amount in price)
        {
            var chip = AmountScene.Instantiate<Control>();
            chip.TooltipText = amount.Name;
            chip.GetNode<TextureRect>("%Icon").Texture = amount.Icon;
            var text = chip.GetNode<Label>("%Text");
            text.Text = amount.Text;
            if (amount.Short) text.ThemeTypeVariation = ShortVariation;
            _amounts.AddChild(chip);
        }
    }
}
