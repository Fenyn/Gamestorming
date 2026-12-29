using System;
using System.Linq;
using Godot;
using Ungilded.UI;

namespace Ungilded.Homestead;

/// <summary>How the keys, the stick and the mouse move the square.</summary>
public partial class FarmPlacing
{
    /// <summary>Seconds until a held walk key goes on to the next square, first and then.</summary>
    [Export] public float FirstStepSeconds { get; set; } = 0.25f;
    [Export] public float NextStepSeconds { get; set; } = 0.07f;

    /// <summary>The camera moves while the mouse is this near the edge of the window, in pixels, at this many metres a second.</summary>
    [Export] public float EdgePixels { get; set; } = 28f;
    [Export] public float EdgeSpeed { get; set; } = 14f;

    /// <summary>A right click that moves the mouse further than this turns the camera, in pixels.</summary>
    [Export] public float ClickPixels { get; set; } = 6f;

    private Vector2I _way;
    private float _wait, _rightTravel;
    private bool _byMouse, _down;
    private Vector2 _mouse;

    public override void _Input(InputEvent e)
    {
        if (!Active || GetTree().Paused) return;
        var key = new[] { InputNames.Interact, InputNames.FarmTurn, InputNames.UiCancel }.FirstOrDefault(name => e.IsActionPressed(name));
        if (e.IsActionReleased(InputNames.Interact)) _down = false;
        if (key == null) return;
        GetViewport().SetInputAsHandled();
        if (key == InputNames.Interact) _down = true;
        Press(key);
    }

    /// <summary>The mouse, where no button of the screen took it.</summary>
    public override void _UnhandledInput(InputEvent e)
    {
        if (!Active) return;
        switch (e)
        {
            case InputEventMouseMotion motion:
                _rightTravel += motion.Relative.Length();
                (_byMouse, _mouse) = (true, motion.Position);
                Point();
                break;
            case InputEventMouseButton { ButtonIndex: MouseButton.Left } left:
                _down = left.Pressed;
                if (!left.Pressed) break;
                (_byMouse, _mouse) = (true, left.Position);
                Point();
                Act();
                GetViewport().SetInputAsHandled();
                break;
            case InputEventMouseButton { ButtonIndex: MouseButton.Right } right:
                if (right.Pressed) _rightTravel = 0f;
                else if (_rightTravel < ClickPixels) Back();
                break;
        }
    }

    public override void _Process(double delta)
    {
        if (!Active) return;
        Step((float)delta);
        if (_byMouse) Edge((float)delta);
    }

    /// <summary>Go square by square while a walk key or the stick is held.</summary>
    private void Step(float delta)
    {
        var push = Input.GetVector(InputNames.WalkLeft, InputNames.WalkRight, InputNames.WalkUp, InputNames.WalkDown);
        if (push.Length() < 0.5f)
        {
            _way = Vector2I.Zero;
            return;
        }
        var world = push.Rotated(-Mathf.DegToRad(Field.Camera.Yaw));
        var way = Mathf.Abs(world.X) >= Mathf.Abs(world.Y) ? new Vector2I(Math.Sign(world.X), 0) : new Vector2I(0, Math.Sign(world.Y));
        _wait -= delta;
        if (way == _way && _wait > 0f) return;
        _wait = way == _way ? NextStepSeconds : FirstStepSeconds;
        (_way, _byMouse) = (way, false);
        GoTo(_square.X + way.X, _square.Y + way.Y);
        Eye.Position = MiddleOf(_square);
    }

    private void Edge(float delta)
    {
        var view = GetViewport().GetVisibleRect();
        if (!GetWindow().HasFocus() || !view.HasPoint(_mouse)) return;
        var push = new Vector2(_mouse.X < EdgePixels ? -1 : _mouse.X > view.Size.X - EdgePixels ? 1 : 0, _mouse.Y < EdgePixels ? -1 : _mouse.Y > view.Size.Y - EdgePixels ? 1 : 0);
        if (push == Vector2.Zero) return;
        var way = push.Normalized().Rotated(-Mathf.DegToRad(Field.Camera.Yaw)) * EdgeSpeed * delta;
        var (wide, deep) = _state.Farm.Size;
        var to = Eye.Position + new Vector3(way.X, 0f, way.Y);
        Eye.Position = new(Mathf.Clamp(to.X, 0f, wide), 0f, Mathf.Clamp(to.Z, 0f, deep));
        Point();
    }

    /// <summary>Take the square under the mouse.</summary>
    private void Point()
    {
        if (GetViewport().GetCamera3D() is not { } camera) return;
        var ground = new Plane(Vector3.Up, GlobalPosition.Y);
        if (ground.IntersectsRay(camera.ProjectRayOrigin(_mouse), camera.ProjectRayNormal(_mouse)) is not { } hit) return;
        var here = ToLocal(hit);
        GoTo(Mathf.FloorToInt(here.X), Mathf.FloorToInt(here.Z));
    }
}
