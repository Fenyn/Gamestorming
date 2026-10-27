using System;
using Godot;

namespace Ungilded.Freeplay;

/// <summary>An inspectable spell that starts native Godot drags without changing a build.</summary>
public partial class SpellbookPaletteRow : Button
{
    [Export] public PackedScene DragPreviewScene { get; set; } = null!;
    public string SpellId { get; set; } = "";
    public string ContextToken { get; set; } = "";
    public bool CanDrag { get; set; }
    public event Action<string>? DragStarted;
    public event Action? DragEnded;
    private bool _dragging;
    private Texture2D? _icon;
    private bool _unavailable;
    public string Title => GetNode<Label>("%SpellName").Text;

    public override void _Ready() => Toggled += _ => RefreshColors();

    public void Present(string title, string state, Texture2D? icon, bool selected, string? assignmentTooltip = null,
        bool unavailable = false)
    {
        var name = GetNode<Label>("%SpellName");
        var assignment = GetNode<Label>("%SpellState");
        name.Text = title;
        assignment.Text = state;
        assignment.Visible = true;
        GetNode<TextureRect>("%SpellIcon").Texture = _icon = icon;
        SetPressedNoSignal(selected);
        _unavailable = unavailable;
        BrowseRowStyle.Apply(this, unavailable);
        RefreshColors();
        TooltipText = string.IsNullOrEmpty(assignmentTooltip) ? title : $"{title}\n{assignmentTooltip}";
    }

    private void RefreshColors()
    {
        var color = BrowseRowStyle.TextColor(this, _unavailable);
        GetNode<Label>("%SpellName").AddThemeColorOverride("font_color", color);
        GetNode<Label>("%SpellState").AddThemeColorOverride("font_color", _unavailable ? color
            : GetThemeColor("font_color", "DetailContext"));
        GetNode<TextureRect>("%SpellIcon").Modulate = _unavailable ? color : Colors.White;
    }

    public override Variant _GetDragData(Vector2 atPosition)
    {
        if (!CanDrag || ContextToken.Length == 0) return default;
        var preview = DragPreviewScene.Instantiate<Control>();
        preview.GetNode<Label>("%SpellName").Text = Title;
        preview.GetNode<TextureRect>("%SpellIcon").Texture = _icon;
        SetDragPreview(preview);
        _dragging = true;
        DragStarted?.Invoke(SpellId);
        return new Godot.Collections.Dictionary { ["spellbook"] = ContextToken, ["spell"] = SpellId };
    }

    public override void _Notification(int what)
    {
        if (what != NotificationDragEnd || !_dragging) return;
        _dragging = false;
        DragEnded?.Invoke();
    }
}
