using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.UI;

/// <summary>Wrapping, themed tags shared by equipment, actions and spells.</summary>
public partial class TagList : HFlowContainer
{
    [Export] public PackedScene PillScene { get; set; } = null!;

    public void Present(IEnumerable<string> tags, IEnumerable<string>? categories = null)
    {
        foreach (var child in GetChildren()) { RemoveChild(child); child.QueueFree(); }
        var seen = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        void Add(string text, bool category)
        {
            text = text.Trim();
            if (text.Length == 0 || !TagVisibility.IsVisible(text) || !seen.Add(text)) return;
            var pill = PillScene.Instantiate<PanelContainer>();
            pill.ThemeTypeVariation = category ? "TagCategory" : TagStyles.For(text);
            AddChild(pill);
            var label = pill.GetNode<Label>("%TagText");
            label.Text = text;
            label.AddThemeColorOverride("font_color", pill.GetThemeColor("font_color"));
        }
        foreach (var category in categories ?? Enumerable.Empty<string>()) Add(category, true);
        foreach (var tag in tags) Add(tag, false);
        Visible = GetChildCount() > 0;
    }
}
