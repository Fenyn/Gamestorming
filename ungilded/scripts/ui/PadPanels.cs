using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Devices;
using Ungilded.Story;

namespace Ungilded.UI;

/// <summary>
/// The controller's way to the parts of the fight screen the mouse points at: the hero faces and
/// their buttons, the timeline, the acting hero's card and the log. One frame moves over them, shows
/// the hover of what it is on, and presses it. A shoulder button opens it and goes to the next part.
/// </summary>
public partial class PadPanels : Control
{
    [Export] public HeroFaceStrip Faces { get; set; } = null!;
    [Export] public TurnOrderBar Timeline { get; set; } = null!;
    [Export] public UnitInspectPanel HeroCard { get; set; } = null!;
    [Export] public CombatLogPanel Log { get; set; } = null!;
    [Export] public float FrameGap { get; set; } = 4f;

    /// <summary>False while the player aims, or while a prompt or another screen has the input.</summary>
    public Func<bool>? CanOpen { get; set; }

    /// <summary>The hero faces stand in a row, so a hover beside one would cover the next.</summary>
    public bool TipBelow => _part == 0;

    /// <summary>True while the frame is on one of the panels.</summary>
    public bool IsOpen => Visible;

    /// <summary>A place the frame can stand. <see cref="Area"/> is null once the thing is gone.</summary>
    private sealed record Stop(Func<Rect2?> Area, Func<string> Text, Action? Press = null, Action? Shown = null);

    private const float Sideways = 3f, SamePlace = 2f;

    private int _part;
    private Stop? _stop;
    private Rect2 _at;

    public override void _Ready()
    {
        MouseFilter = MouseFilterEnum.Ignore;
        Hide();
    }

    public override string _GetTooltip(Vector2 atPosition) => _stop?.Text() ?? "";

    public override void _Draw() => DrawStyleBox(GetThemeStylebox("focus", "Button"), new Rect2(Vector2.Zero, Size));

    public override void _UnhandledInput(InputEvent e)
    {
        if (Visible || !InputDevice.PadActive || !e.IsActionPressed(InputNames.NextTarget) || CanOpen?.Invoke() != true) return;
        if (OpenPart(0)) GetViewport().SetInputAsHandled();
    }

    public override void _GuiInput(InputEvent e)
    {
        if (e.IsActionPressed(InputNames.UiCancel) || e.IsActionPressed(InputNames.Look)) Close();
        else if (e.IsActionPressed(InputNames.NextTarget)) OpenPart(_part + 1);
        else if (e.IsActionPressed(InputNames.UiAccept)) Press();
        else if (e.IsActionPressed(InputNames.UiLeft)) Step(Vector2.Left);
        else if (e.IsActionPressed(InputNames.UiRight)) Step(Vector2.Right);
        else if (e.IsActionPressed(InputNames.UiUp)) Step(Vector2.Up);
        else if (e.IsActionPressed(InputNames.UiDown)) Step(Vector2.Down);
        else return;
        AcceptEvent();
    }

    public override void _Process(double delta)
    {
        if (!Visible) return;
        if (!InputDevice.PadActive || !HasFocus() || CanOpen?.Invoke() != true)
        {
            Close();
            return;
        }
        if (_stop?.Area() is not { } area)
        {
            // The thing under the frame was redrawn or has gone.
            if (Stops(_part).MinBy(stop => Middle(stop).DistanceSquaredTo(_at.GetCenter())) is { } near) MoveTo(near);
            else Close();
            return;
        }
        Place(area);
        _stop.Shown?.Invoke();
    }

    /// <summary>Go to the first part from <paramref name="from"/> on that has something to show.</summary>
    private bool OpenPart(int from)
    {
        for (int i = 0; i < Parts; i++)
        {
            int part = (from + i) % Parts;
            if (Stops(part).FirstOrDefault() is not { } first) continue;
            _part = part;
            MoveTo(first);
            return true;
        }
        return false;
    }

    private void Close()
    {
        Log.Point(null, null);
        _stop = null;
        ReleaseFocus();
        FocusMode = FocusModeEnum.None;
        Hide();
    }

    private void MoveTo(Stop stop)
    {
        if (stop.Area() is not { } area) return;
        Log.Point(null, null);
        _stop = stop;
        Place(area);
        Show();
        FocusMode = FocusModeEnum.All;
        // Taking the focus again tells the tooltip that the frame has moved.
        ReleaseFocus();
        GrabFocus();
        _stop.Shown?.Invoke();
    }

    private void Place(Rect2 area)
    {
        _at = area;
        var framed = area.Grow(FrameGap);
        if (GlobalPosition == framed.Position && Size == framed.Size) return;
        GlobalPosition = framed.Position;
        Size = framed.Size;
        QueueRedraw();
    }

    private void Step(Vector2 way)
    {
        var from = _at.GetCenter();
        float Cost(Stop stop)
        {
            var gap = Middle(stop) - from;
            float along = gap.Dot(way);
            return along <= SamePlace ? float.MaxValue : along + Sideways * Mathf.Abs(gap.Dot(way.Orthogonal()));
        }
        if (Stops(_part).MinBy(Cost) is { } next && Cost(next) < float.MaxValue) MoveTo(next);
    }

    private void Press()
    {
        if (_stop?.Press is { } press && !TutorialPopup.Blocks(this, _at.GetCenter())) press();
    }

    private static Vector2 Middle(Stop stop) => stop.Area()?.GetCenter() ?? Vector2.Inf;

    private const int Parts = 4;

    /// <summary>The places of a part, the one to start on first.</summary>
    private List<Stop> Stops(int part) => (part switch
    {
        0 => Faces.Buttons.Select(button => On(button, () => Click(button))),
        1 => Timeline.Tiles.Select(tile => On(tile.Tile, () => Timeline.Pick(tile.Id))),
        2 => HeroCard.IsVisibleInTree() ? WithHover(HeroCard).Select(control => On(control)) : [],
        _ => LogStops(),
    }).Where(stop => stop.Area() != null).ToList();

    private static Stop On(Control control, Action? press = null) => new(
        () => IsInstanceValid(control) && control.IsVisibleInTree() ? control.GetGlobalRect() : null,
        () => IsInstanceValid(control) ? control.GetTooltip(control.Size / 2f) : "", press);

    private static void Click(Button button)
    {
        if (button.Disabled) return;
        if (button.ToggleMode) button.ButtonPressed = !button.ButtonPressed;
        else button.EmitSignal(BaseButton.SignalName.Pressed);
    }

    private static IEnumerable<Control> WithHover(Node node)
    {
        foreach (var child in node.GetChildren())
        {
            if (child is Control { TooltipText.Length: > 0 } control) yield return control;
            foreach (var inner in WithHover(child)) yield return inner;
        }
    }

    /// <summary>Every figure with a breakdown, newest first, else the log as a whole. A press opens or closes the log.</summary>
    private IEnumerable<Stop> LogStops()
    {
        var figures = Log.ShownFigures().Select(f => new Stop(() => Log.AreaOf(f.Row, f.Tip), () => "", Log.ToggleExpanded,
            () => Log.Point(f.Row, f.Tip))).Reverse().ToList();
        if (figures.Count > 0) return figures;
        return Log.ShownRect.Size.Y > 0 ? [new Stop(() => Log.ShownRect, () => "", Log.ToggleExpanded)] : [];
    }
}
