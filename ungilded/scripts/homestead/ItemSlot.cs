using System;
using Godot;

namespace Ungilded.Homestead;

/// <summary>What a slot shows.</summary>
/// <param name="Count">Null for an item that is not counted, such as a tool.</param>
/// <param name="Water">The share of water in it, 0 to 1. Null for all but the can.</param>
public sealed record SlotView(Texture2D? Icon, int? Count = null, float? Water = null)
{
    public static SlotView Empty { get; } = new((Texture2D?)null);
}

/// <summary>One square of the toolbar or the backpack.</summary>
public partial class ItemSlot : Control
{
    /// <summary>How see-through the icon is while its item is being moved.</summary>
    [Export] public float LiftedAlpha { get; set; } = 0.35f;
    [Export] public Color AlertTint { get; set; } = Colors.Red;
    [Export] public float AlertSeconds { get; set; } = 0.35f;

    public event Action? Pressed;

    private TextureRect _icon = null!;
    private Label _key = null!, _count = null!;
    private Godot.Range _water = null!;
    private Control _frame = null!;
    private Tween? _alert;

    /// <summary>The slot is in hand, or lit in the backpack.</summary>
    public bool Lit { set => _frame.Visible = value; }

    public bool Lifted { set => _icon.SelfModulate = Colors.White with { A = value ? LiftedAlpha : 1f }; }

    public override void _Ready()
    {
        _icon = GetNode<TextureRect>("%Icon");
        _key = GetNode<Label>("%Key");
        _count = GetNode<Label>("%Count");
        _water = GetNode<Godot.Range>("%Water");
        _frame = GetNode<Control>("%Frame");
        Show(SlotView.Empty);
        (Lit, _key.Text) = (false, "");
    }

    public void ShowKey(string key) => _key.Text = key;

    public void Show(SlotView view)
    {
        _icon.Texture = view.Icon;
        _count.Text = view.Count is { } count ? count.ToString() : "";
        _water.Visible = view.Water != null;
        _water.Value = view.Water ?? 0f;
    }

    /// <summary>Flash, as when the can is empty.</summary>
    public void Alert()
    {
        _alert?.Kill();
        Modulate = AlertTint;
        _alert = CreateTween();
        _alert.TweenProperty(this, "modulate", Colors.White, AlertSeconds);
    }

    public override void _GuiInput(InputEvent e)
    {
        if (e is not InputEventMouseButton { ButtonIndex: MouseButton.Left, Pressed: true }) return;
        AcceptEvent();
        Pressed?.Invoke();
    }
}
