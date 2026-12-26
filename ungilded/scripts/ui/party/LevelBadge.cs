using System;
using Godot;

namespace Ungilded.UI;

/// <summary>The small mark on the field that a hero has a level to take in the party menu. A click opens the menu.</summary>
public partial class LevelBadge : CanvasLayer
{
    public event Action? Clicked;

    public override void _Ready() => GetNode<KeyButton>("%Open").Clicked += _ => Clicked?.Invoke();
}
