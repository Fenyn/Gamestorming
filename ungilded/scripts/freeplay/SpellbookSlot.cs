using System;
using Godot;

namespace Ungilded.Freeplay;

/// <summary>A numbered assignment target. Rules and persistence stay with its caller.</summary>
public partial class SpellbookSlot : Button
{
    [Export] public float FeedbackSeconds { get; set; }
    [Export] public float FeedbackOpacity { get; set; }
    [Export] public float MinimumHeight { get; set; }
    [Export] public float MinimumWidth { get; set; }
    public int SlotIndex { get; set; }
    public string ContextToken { get; set; } = "";
    public string AssignedId { get; private set; } = "";
    public string Title => GetNode<Label>("%SlotName").Text;
    public bool IsDropTarget { get; private set; }
    public bool IsDropHovered { get; private set; }
    public Func<string, bool>? CanAssign { get; set; }
    public event Action<string>? DropRequested;
    public event Action<string>? DropHovered;
    public event Action? DropExited;
    private Tween? _feedback;

    public override void _Ready()
    {
        MouseExited += ClearHover;
        GetNode<Container>("%Content").MinimumSizeChanged += SyncMinimumSize;
        GetNode<Control>("%TargetFrame").Modulate = GetThemeColor("accent", "Palette");
        GetNode<Control>("%SavedFlash").Modulate = GetThemeColor("accent", "Palette") with { A = 0 };
        GetNode<Label>("%SlotNumber").AddThemeColorOverride("font_color", GetThemeColor("accent", "Palette"));
    }

    public void Present(string id, string title, Texture2D? icon, bool selected)
    {
        Disabled = false; FocusMode = FocusModeEnum.All;
        AssignedId = id;
        GetNode<Label>("%SlotNumber").AddThemeColorOverride("font_color", GetThemeColor("accent", "Palette"));
        GetNode<Label>("%SlotName").RemoveThemeColorOverride("font_color");
        GetNode<Label>("%SlotNumber").Text = $"{SlotIndex + 1:00}";
        GetNode<Label>("%SlotName").Text = title;
        GetNode<TextureRect>("%SpellIcon").Texture = icon;
        GetNode<TextureRect>("%SpellIcon").Visible = true;
        SetPressedNoSignal(selected);
        TooltipText = $"Slot {SlotIndex + 1:00}: {title}";
        SyncMinimumSize();
    }

    public void PresentUnavailable(string title, string tooltip)
    {
        AssignedId = ""; CanAssign = null;
        Disabled = true; FocusMode = FocusModeEnum.None;
        SetPressedNoSignal(false); ClearHover(); SetTarget(false);
        GetNode<Label>("%SlotNumber").Text = $"{SlotIndex + 1:00}";
        GetNode<Label>("%SlotName").Text = title;
        GetNode<TextureRect>("%SpellIcon").Texture = null;
        GetNode<TextureRect>("%SpellIcon").Visible = false;
        foreach (string name in new[] { "%SlotNumber", "%SlotName" })
            GetNode<Label>(name).AddThemeColorOverride("font_color", GetThemeColor("text_disabled", "Palette"));
        TooltipText = tooltip;
        SyncMinimumSize();
    }

    public void SetTarget(bool valid)
    {
        IsDropTarget = valid && !Disabled;
        GetNode<Control>("%TargetFrame").Visible = IsDropTarget || (!Disabled && ButtonPressed);
    }

    public override bool _CanDropData(Vector2 atPosition, Variant data)
    {
        if (Disabled) { ClearHover(); return false; }
        bool valid = ReadPayload(data, out string id) && CanAssign?.Invoke(id) == true;
        if (!valid) { ClearHover(); return false; }
        if (!IsDropHovered)
        {
            IsDropHovered = true;
            GetNode<Label>("%DropHint").Visible = true;
            GetNode<Control>("%TargetFrame").Visible = true;
            DropHovered?.Invoke(id);
        }
        return true;
    }

    public override void _DropData(Vector2 atPosition, Variant data)
    {
        if (!Disabled && ReadPayload(data, out string id) && CanAssign?.Invoke(id) == true) DropRequested?.Invoke(id);
        ClearHover();
    }

    public override void _Notification(int what)
    {
        if (what == NotificationDragEnd && IsInsideTree()) ClearHover();
    }

    public void Pulse()
    {
        if (Disabled) return;
        _feedback?.Kill();
        var flash = GetNode<Control>("%SavedFlash");
        flash.Modulate = GetThemeColor("accent", "Palette") with { A = FeedbackOpacity };
        _feedback = CreateTween();
        _feedback.TweenProperty(flash, "modulate:a", 0.0f, FeedbackSeconds);
    }

    private bool ReadPayload(Variant data, out string id)
    {
        id = "";
        if (data.VariantType != Variant.Type.Dictionary) return false;
        var payload = data.AsGodotDictionary();
        if (!payload.TryGetValue("spellbook", out var token) || token.VariantType != Variant.Type.String
            || token.AsString() != ContextToken || !payload.TryGetValue("spell", out var spell)
            || spell.VariantType != Variant.Type.String) return false;
        id = spell.AsString();
        return id.Length > 0;
    }

    private void ClearHover()
    {
        if (!IsDropHovered) return;
        IsDropHovered = false;
        GetNode<Label>("%DropHint").Visible = false;
        GetNode<Control>("%TargetFrame").Visible = IsDropTarget || ButtonPressed;
        DropExited?.Invoke();
    }

    private void SyncMinimumSize() => CustomMinimumSize = new(MinimumWidth,
        Mathf.Max(MinimumHeight, GetNode<Container>("%Content").GetCombinedMinimumSize().Y));
}
