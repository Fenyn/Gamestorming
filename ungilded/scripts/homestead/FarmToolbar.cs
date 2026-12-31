using System;
using System.Linq;
using Godot;

namespace Ungilded.Homestead;

/// <summary>One row of the backpack along the bottom of the screen. The name of the item comes up for a moment when it is taken in hand.</summary>
public partial class FarmToolbar : Control
{
    [Export] public PackedScene SlotScene { get; set; } = null!;

    /// <summary>The key of each slot, as drawn on it.</summary>
    [Export] public string[] Keys { get; set; } = Array.Empty<string>();
    [Export] public float NameSeconds { get; set; } = 1.2f;
    [Export] public float NameFadeSeconds { get; set; } = 0.3f;

    /// <summary>A click on a slot.</summary>
    public event Action<int>? Picked;

    private ItemSlot[] _slots = null!;
    private Control _name = null!;
    private Label _nameText = null!, _gain = null!;
    private Tween? _fade;
    private string? _held;
    private bool _shown;

    public override void _Ready()
    {
        _name = GetNode<Control>("%Name");
        _nameText = GetNode<Label>("%NameText");
        _gain = GetNode<Label>("%Gain");
        _name.Modulate = Colors.Transparent;
        var row = GetNode<Control>("%Slots");
        _slots = Enumerable.Range(0, Backpack.RowSlots).Select(place =>
        {
            var slot = SlotScene.Instantiate<ItemSlot>();
            slot.FocusMode = FocusModeEnum.None;
            row.AddChild(slot);
            slot.ShowKey(Keys.ElementAtOrDefault(place) ?? "");
            slot.Pressed += () => Picked?.Invoke(place);
            return slot;
        }).ToArray();
    }

    public void Show(Backpack pack, PackView view)
    {
        for (int i = 0; i < _slots.Length; i++)
        {
            _slots[i].Show(view.Of(pack.At(i)));
            _slots[i].Lit = i == pack.Place;
        }
        if (_shown && pack.Held != _held) ShowName(view.NameOf(pack.Held), view.GainOf(pack.Held));
        (_held, _shown) = (pack.Held, true);
    }

    public void Alert(int place) => _slots[place].Alert();

    private void ShowName(string name, string gain)
    {
        _fade?.Kill();
        _nameText.Text = name;
        (_gain.Text, _gain.Visible) = (gain, gain.Length > 0);
        _name.Modulate = name.Length > 0 ? Colors.White : Colors.Transparent;
        if (name.Length == 0) return;
        _fade = CreateTween();
        _fade.TweenProperty(_name, "modulate", Colors.Transparent, NameFadeSeconds).SetDelay(NameSeconds);
    }
}
