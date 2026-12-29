using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Autoload;
using Ungilded.UI;

namespace Ungilded.Devices;

/// <summary>
/// Keeps something focused while the controller is in use. A switch to it focuses what the pointer
/// was on, and a menu that opened with nothing focused gets its first control. The focused control
/// shows the tooltip the pointer would have shown.
/// </summary>
public partial class PadFocus : CanvasLayer
{
    /// <summary>Menus that hold no modal join this group, so the controller finds them.</summary>
    public const string MenuGroup = "pad_menu";

    [Export] public float TipDelay { get; set; } = 0.35f;
    [Export] public float TipGap { get; set; } = 8f;
    [Export] public float TipWidth { get; set; } = 460f;
    [Export] public float SearchEvery { get; set; } = 0.1f;

    private PanelContainer _tip = null!;
    private Label _tipText = null!;
    private Control? _focused;
    private double _onFocused, _untilSearch;

    public override void _Ready()
    {
        _tip = GetNode<PanelContainer>("%Tip");
        _tipText = GetNode<Label>("%TipText");
        _tip.Hide();
        InputDevice.Changed += OnDevice;
        GetViewport().GuiFocusChanged += OnFocus;
    }

    public override void _ExitTree()
    {
        InputDevice.Changed -= OnDevice;
        GetViewport().GuiFocusChanged -= OnFocus;
    }

    private void OnDevice()
    {
        var owner = GetViewport().GuiGetFocusOwner();
        if (!InputDevice.PadActive)
        {
            _tip.Hide();
            owner?.GrabFocus(true);
            return;
        }
        _untilSearch = 0;
        if (owner is LineEdit or TextEdit) return;
        (FocusableAt(InputDevice.Hovered) ?? owner)?.GrabFocus();
    }

    private void OnFocus(Control control)
    {
        _tip.Hide();
        _focused = control;
        _onFocused = 0;
        if (!InputDevice.PadActive) return;
        for (Node? n = control.GetParent(); n != null; n = n.GetParent())
            if (n is ScrollContainer scroll) scroll.CallDeferred(ScrollContainer.MethodName.EnsureControlVisible, control);
    }

    public override void _Process(double delta)
    {
        if (!InputDevice.PadActive) return;
        var owner = GetViewport().GuiGetFocusOwner();
        if (owner == null)
        {
            _tip.Hide();
            _focused = null;
            _untilSearch -= delta;
            if (_untilSearch > 0) return;
            _untilSearch = SearchEvery;
            if (Scope() is { } scope) First(scope)?.GrabFocus();
            return;
        }
        _onFocused += delta;
        if (!_tip.Visible && _onFocused >= TipDelay && owner == _focused) ShowTip(owner);
    }

    /// <summary>The menu that owns the screen, or null while the party walks or fights.</summary>
    private Node? Scope()
    {
        if (ModalStack.Instance?.Top is { } top) return top is HudRoot ? null : top;
        if (GetTree().GetNodesInGroup(MenuGroup).FirstOrDefault(Shown) is { } menu) return menu;
        return GetTree().CurrentScene is Control or CanvasLayer ? GetTree().CurrentScene : null;
    }

    private static bool Shown(Node node) => node is CanvasLayer layer ? layer.Visible : node is CanvasItem item && item.IsVisibleInTree();

    private static Control? FocusableAt(Control? control)
    {
        for (Node? n = control; n is Control c; n = n.GetParent())
            if (CanFocus(c)) return c;
        return null;
    }

    private static Control? First(Node root) => Walk(root).FirstOrDefault(CanFocus);

    private static IEnumerable<Control> Walk(Node node)
    {
        if (node is CanvasItem { Visible: false } or CanvasLayer { Visible: false }) yield break;
        if (node is Control self) yield return self;
        foreach (var child in node.GetChildren())
            foreach (var found in Walk(child))
                yield return found;
    }

    private static bool CanFocus(Control control)
        => GodotObject.IsInstanceValid(control) && control.FocusMode == Control.FocusModeEnum.All
           && control.IsVisibleInTree() && control is not (BaseButton { Disabled: true } or ScrollBar);

    /// <summary>The right edge of the scrolled list that holds the control, or null.</summary>
    private static float? ListEnd(Control control)
    {
        for (Node? n = control.GetParent(); n is Control; n = n.GetParent())
            if (n is ScrollContainer list) return (list.GetGlobalTransformWithCanvas() * new Rect2(Vector2.Zero, list.Size)).End.X;
        return null;
    }

    private void ShowTip(Control control)
    {
        string text = control.GetTooltip(control.Size / 2f);
        if (text.Length == 0) return;
        _tipText.AutowrapMode = TextServer.AutowrapMode.Off;
        _tipText.CustomMinimumSize = Vector2.Zero;
        _tipText.Text = text;
        if (_tipText.GetCombinedMinimumSize().X > TipWidth)
        {
            _tipText.AutowrapMode = TextServer.AutowrapMode.WordSmart;
            _tipText.CustomMinimumSize = new Vector2(TipWidth, 0f);
        }
        _tip.Show();
        _tip.ResetSize();
        var area = control.GetGlobalTransformWithCanvas() * new Rect2(Vector2.Zero, control.Size);
        var screen = GetViewport().GetVisibleRect().Size;
        // Beside the list, so the rows under the lit one stay in view. Under the control where that has no room.
        float beside = ListEnd(control) ?? area.End.X;
        if (beside + TipGap + _tip.Size.X <= screen.X && control is not PadPanels { TipBelow: true })
        {
            _tip.Position = new Vector2(beside + TipGap, Mathf.Clamp(area.Position.Y, 0f, Mathf.Max(0f, screen.Y - _tip.Size.Y))).Round();
            return;
        }
        float y = area.End.Y + TipGap;
        if (y + _tip.Size.Y > screen.Y) y = area.Position.Y - TipGap - _tip.Size.Y;
        _tip.Position = new Vector2(Mathf.Clamp(area.Position.X, 0f, Mathf.Max(0f, screen.X - _tip.Size.X)), Mathf.Max(0f, y)).Round();
    }
}
