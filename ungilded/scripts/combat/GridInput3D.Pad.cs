using System;
using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Devices;
using Ungilded.Story;
using Ungilded.Terrain;
using Ungilded.UI;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// The controller's cursor. It moves square by square as the camera sees the board, and raises the
/// same hover and click events as the mouse. The stick moves in eight directions true to the screen.
/// A single D-pad button runs along the board's own rows, turned clockwise where the board lies on
/// its corner: up goes up and right.
/// </summary>
public partial class GridInput3D
{
    [Export] public float CursorPressAt { get; set; } = 0.55f;
    [Export] public double CursorFirstRepeat { get; set; } = 0.28;
    [Export] public double CursorNextRepeat { get; set; } = 0.1;

    /// <summary>Seconds the camera goes after the cursor once it has moved.</summary>
    [Export] public double CursorChaseSeconds { get; set; } = 0.8;

    /// <summary>What there is to aim at, or null while the board takes no input.</summary>
    public Func<PadAim?>? PadSource { get; set; }

    /// <summary>Called with the cursor's place and the tick's length while the camera should show it.</summary>
    public Action<Vector3, double>? CursorShown { get; set; }

    /// <summary>The cursor is out on the board while the command menu waits.</summary>
    public bool Looking { get; private set; }

    private const float PointStep = 0.5f;

    private TerrainHeightMap? _heights;
    private Vector2 _cursor;
    private (PlayerTurnMode, PadAimKind)? _aiming;
    private bool _fromMouse;
    private bool _padClick;
    private bool _wasSteering;
    private Vector2? _tap;
    private double _wait, _chase;

    private static readonly Dictionary<JoyButton, Vector2> DPad = new()
    {
        [JoyButton.DpadUp] = Vector2.Up, [JoyButton.DpadDown] = Vector2.Down,
        [JoyButton.DpadLeft] = Vector2.Left, [JoyButton.DpadRight] = Vector2.Right,
    };

    private void WatchDevice() => InputDevice.Watch(this, () =>
    {
        Looking = false;
        _padClick = false;
        _tap = null;
    });

    private PadAim? ReadAim()
    {
        if (!InputDevice.PadActive || _camera == null || PadSource?.Invoke() is not { } aim) return null;
        if (aim.Kind == PadAimKind.Look) return Looking ? aim : null;
        Looking = false;
        return aim;
    }

    private void PadTick(double delta)
    {
        if (ReadAim() is not { } aim)
        {
            _aiming = null;
            _fromMouse = _padClick = false;
            _tap = null;
            ReportGround(null);
            ReportHover(null, null);
            return;
        }
        if (_aiming != (aim.Mode, aim.Kind))
        {
            _aiming = (aim.Mode, aim.Kind);
            Start(aim);
            _chase = CursorChaseSeconds;
        }
        _fromMouse = false;
        Steer(aim, delta);

        var tile = TileOf(aim);
        ReportGround(_cursor);
        ReportHover(tile, null);
        var world = GridSpace.GridToWorld(tile, _heights!);
        if (_chase > 0)
        {
            _chase -= delta;
            CursorShown?.Invoke(world, delta);
        }
        if (!_padClick) return;
        _padClick = false;
        if (TutorialPopup.Blocks(this, _camera.UnprojectPosition(world))) return;
        CreaturePointed?.Invoke(tile, null);
        TileClicked?.Invoke(tile);
    }

    private PF2eVec TileOf(PadAim aim) => new(
        Mathf.Clamp(Mathf.FloorToInt(_cursor.X), 0, _gridWidth - 1), Mathf.Clamp(Mathf.FloorToInt(_cursor.Y), 0, _gridHeight - 1));

    /// <summary>Where the mouse was, else the nearest target, else the acting creature.</summary>
    private void Start(PadAim aim)
    {
        if (_fromMouse && _lastHover is { } mouse)
        {
            Put(aim, mouse);
            if (aim.Kind == PadAimKind.Point && _lastPoint is { } point) _cursor = (point / PointStep).Round() * PointStep;
            if (aim.Kind == PadAimKind.Corner && _lastCorner is { } corner) _cursor = new Vector2(corner.x, corner.y);
            return;
        }
        var nearest = InOrder(aim);
        Put(aim, nearest.Count > 0 ? nearest[0] : aim.Home);
    }

    /// <summary>Put the cursor on a square, or on the legal aim point nearest to it.</summary>
    private void Put(PadAim aim, PF2eVec tile)
    {
        var centre = Centre(tile);
        if (aim.Legal.Count > 0 && !_fromMouse)
        {
            float half = aim.Kind == PadAimKind.Corner ? 0f : 0.5f;
            centre = aim.Legal.Select(p => new Vector2(p.x + half, p.y + half)).MinBy(p => p.DistanceSquaredTo(centre));
        }
        else if (aim.Kind == PadAimKind.Corner) centre = new Vector2(tile.x, tile.y);
        _cursor = Clamped(aim, centre);
    }

    private static Vector2 Centre(PF2eVec tile) => new(tile.x + 0.5f, tile.y + 0.5f);

    private Vector2 Clamped(PadAim aim, Vector2 at)
    {
        float edge = aim.Kind == PadAimKind.Corner ? 0f : 0.5f;
        return at.Clamp(new Vector2(edge, edge), new Vector2(_gridWidth - edge, _gridHeight - edge));
    }

    private static List<PF2eVec> InOrder(PadAim aim)
        => aim.Targets.OrderBy(t => Centre(t).DistanceSquaredTo(Centre(aim.Home))).ThenBy(t => t.x).ThenBy(t => t.y).ToList();

    private void NextTarget(PadAim aim)
    {
        var targets = InOrder(aim);
        if (targets.Count == 0) return;
        int next = targets.IndexOf(_nextFrom is { } from && targets.Contains(from) ? from : TileOf(aim)) + 1;
        var target = targets[next % targets.Count];
        Put(aim, target);
        _nextFrom = target;
        _chase = CursorChaseSeconds;
    }

    /// <summary>The target the button went to last. An area's cursor can stop short of it.</summary>
    private PF2eVec? _nextFrom;

    private void Steer(PadAim aim, double delta)
    {
        int pad = InputDevice.PadId;
        var stick = new Vector2(Input.GetJoyAxis(pad, JoyAxis.LeftX), Input.GetJoyAxis(pad, JoyAxis.LeftY));
        var held = Vector2.Zero;
        foreach (var (button, way) in DPad)
            if (Input.IsJoyButtonPressed(pad, button)) held += way;

        Vector2I step = stick.Length() >= CursorPressAt ? EightWay(stick) : held != Vector2.Zero ? AlongBoard(held)
            : _tap is { } tap ? AlongBoard(tap) : Vector2I.Zero;
        bool first = !_wasSteering || _tap != null;
        _tap = null;
        _wasSteering = step != Vector2I.Zero;
        if (step == Vector2I.Zero) return;
        _wait -= delta;
        if (!first && _wait > 0) return;
        _wait = first ? CursorFirstRepeat : CursorNextRepeat;
        _nextFrom = null;
        _cursor = Clamped(aim, _cursor + (Vector2)step * (aim.Kind == PadAimKind.Point ? PointStep : 1f));
        _chase = CursorChaseSeconds;
    }

    /// <summary>A screen direction on the board's plane.</summary>
    private Vector2 OnBoard(Vector2 screen)
    {
        var basis = _camera.GlobalBasis;
        var right = new Vector2(basis.X.X, basis.X.Z).Normalized();
        var up = new Vector2(right.Y, -right.X);
        return right * screen.X - up * screen.Y;
    }

    private Vector2I EightWay(Vector2 screen)
    {
        float angle = Mathf.Snapped(OnBoard(screen).Angle(), Mathf.Pi / 4f);
        return new Vector2I(Mathf.RoundToInt(Mathf.Cos(angle)), Mathf.RoundToInt(Mathf.Sin(angle)));
    }

    private Vector2I AlongBoard(Vector2 screen)
    {
        if (screen.X != 0 && screen.Y != 0) return EightWay(screen);
        var step = EightWay(screen);
        return step.X == 0 || step.Y == 0 ? step : EightWay(screen.Rotated(Mathf.Pi / 4f));
    }

    /// <summary>Take the controller's input ahead of the menus while the cursor is out.</summary>
    private void PadInput(InputEvent e)
    {
        if (e is not (InputEventJoypadButton or InputEventAction) || ReadAim() is not { } aim) return;
        bool direction = e.IsAction(InputNames.UiUp) || e.IsAction(InputNames.UiDown) || e.IsAction(InputNames.UiLeft) || e.IsAction(InputNames.UiRight);
        if (direction)
        {
            if (e is InputEventJoypadButton { Pressed: true } button && DPad.TryGetValue(button.ButtonIndex, out var way)) _tap = way;
        }
        else if (!e.IsPressed()) return;
        else if (Looking && (e.IsActionPressed(InputNames.UiCancel) || e.IsActionPressed(InputNames.Look))) Looking = false;
        else if (e.IsActionPressed(InputNames.Confirm)) _padClick = true;
        else if (e.IsActionPressed(InputNames.SwitchCreature)) SwitchCreatureRequested?.Invoke();
        else if (aim.Layers && e.IsActionPressed(InputNames.LayerUp)) LayerStepRequested?.Invoke(1);
        else if (aim.Layers && e.IsActionPressed(InputNames.LayerDown)) LayerStepRequested?.Invoke(-1);
        else if (!Looking && e.IsActionPressed(InputNames.NextTarget)) NextTarget(aim);
        else return;
        GetViewport().SetInputAsHandled();
    }

    /// <summary>Start looking over the board from the command menu. True when it did.</summary>
    private bool BeginLook(InputEvent e)
    {
        if (!InputDevice.PadActive || !e.IsActionPressed(InputNames.Look) || PadSource?.Invoke() is not { Kind: PadAimKind.Look }) return false;
        return Looking = true;
    }
}
