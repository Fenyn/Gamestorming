using System;
using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>Whose page this is, between the two keys that change it. Alone in the party, a hero shows
/// no keys.</summary>
public partial class PartyHeader : HBoxContainer
{
    /// <summary>Most names shown side by side. A larger party shows only the current one.</summary>
    [Export] public int MostNames { get; set; }

    public event Action<StringName>? KeyClicked;

    private Container _names = null!;
    private KeyButton _previous = null!, _next = null!;

    public override void _Ready()
    {
        _names = GetNode<Container>("%Names");
        _previous = GetNode<KeyButton>("%Previous");
        _next = GetNode<KeyButton>("%Next");
        foreach (var key in new[] { _previous, _next }) key.Clicked += action => KeyClicked?.Invoke(action);
    }

    public void Show(IReadOnlyList<string> names, int current)
    {
        foreach (var child in _names.GetChildren())
        {
            _names.RemoveChild(child);
            child.QueueFree();
        }
        for (int i = 0; i < names.Count; i++)
            if (i == current || names.Count <= MostNames)
                _names.AddChild(new Label
                {
                    Text = names[i],
                    ThemeTypeVariation = i == current ? ThemeNames.PartyName : ThemeNames.PartyNameDim,
                });
        _previous.Visible = _next.Visible = names.Count > 1;
    }
}
