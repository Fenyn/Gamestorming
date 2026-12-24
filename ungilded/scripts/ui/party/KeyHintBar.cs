using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>The keys that work now. A click on one counts as the key.</summary>
public partial class KeyHintBar : HBoxContainer
{
    [Export] public PackedScene HintScene { get; set; } = null!;

    public event Action<StringName>? Clicked;

    private List<(StringName Action, string Caption)> _shown = new();

    public IReadOnlyList<string> Captions => _shown.Select(h => h.Caption).ToList();

    public void Show(IEnumerable<(StringName Action, string Caption)> hints)
    {
        var next = hints.ToList();
        if (next.SequenceEqual(_shown)) return;
        _shown = next;
        foreach (var child in GetChildren())
        {
            RemoveChild(child);
            child.QueueFree();
        }
        foreach (var (action, caption) in next)
        {
            var hint = HintScene.Instantiate<KeyButton>();
            (hint.Action, hint.Caption) = (action, caption);
            hint.Clicked += key => Clicked?.Invoke(key);
            AddChild(hint);
        }
    }
}
