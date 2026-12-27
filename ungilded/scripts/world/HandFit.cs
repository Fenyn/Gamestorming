using System;
using System.Linq;
using Godot;
using Ungilded.Story.Cutscene;

namespace Ungilded.World;

/// <summary>A point of the map that someone's drawn hands rest on. A picture is flat and always faces the camera, so its hands slide off a
/// model as the view changes. While one of <see cref="Clips"/> plays, the figure stands where <see cref="Pixel"/> meets this point on screen.</summary>
public partial class HandFit : Node3D
{
    [Export] public StringName PersonId { get; set; } = "";
    [Export] public StringName[] Clips { get; set; } = Array.Empty<StringName>();

    /// <summary>The pixel of the picture that lies on this point, from the top left, unflipped.</summary>
    [Export] public Vector2I Pixel { get; set; }

    /// <summary>Move them only across the picture, for one who faces their work from the side. Seen from the front or from behind, they stand in their place.</summary>
    [Export] public bool AcrossOnly { get; set; }

    /// <summary>Seconds the figure takes to its place, and back to its own.</summary>
    [Export] public float Seconds { get; set; } = 0.35f;

    private const int BeforeTheTools = 900;

    /// <summary>How far across the picture the one faces, 0 to 1, for no shift and for the whole of it.</summary>
    private const float SeenFromFront = 0.1f, SeenFromSide = 0.35f;

    /// <summary>Metres before the camera under which the shift stays as it was: level with the camera the line through this point runs off without limit.</summary>
    private const float Near = 1f;

    /// <summary>The most metres they move.</summary>
    private const float Farthest = 1.5f;

    private WardPerson? _owner;
    private float _share;
    private Vector3 _shift;

    public override void _Ready() => ProcessPriority = BeforeTheTools;

    public override void _Process(double delta)
    {
        if (!IsInstanceValid(_owner))
            _owner = GetTree().GetNodesInGroup(WardPerson.Group).OfType<WardPerson>().FirstOrDefault(p => p.PersonId == PersonId);
        if (_owner?.Actor is not { } actor || GetViewport()?.GetCamera3D() is not { } camera) return;
        bool rests = Clips.Contains(actor.Sprite.DrawnClip);
        if (!rests && _share == 0f) return;
        _share = Mathf.MoveToward(_share, rests ? 1f : 0f, (float)delta / Mathf.Max(Seconds, 0.01f));
        if (rests && -camera.ToLocal(GlobalPosition).Z > Near) _shift = ShiftFor(actor, camera).LimitLength(Farthest);
        actor.Position = _shift * Mathf.SmoothStep(0f, 1f, _share);
    }

    /// <summary>Metres along the floor that bring the pixel onto the line from the camera through this point.</summary>
    private Vector3 ShiftFor(CutsceneActor actor, Camera3D camera)
    {
        var basis = camera.GlobalBasis;
        var from = camera.GlobalPosition;
        var drawn = _owner!.GlobalPosition + actor.Sprite.PointOf(Pixel);
        var view = GlobalPosition - from;
        var gap = from + view * ((drawn - from).Dot(basis.Z) / view.Dot(basis.Z)) - drawn;
        if (AcrossOnly)
        {
            float side = Mathf.Abs(new Vector3(_owner.Facing.X, 0f, _owner.Facing.Y).Normalized().Dot(basis.X));
            return basis.X * (gap.Dot(basis.X) * Mathf.SmoothStep(SeenFromFront, SeenFromSide, side));
        }
        var away = (-basis.Z with { Y = 0f }).Normalized();
        return basis.X * gap.Dot(basis.X) + away * (gap.Dot(basis.Y) / Mathf.Max(basis.Z.Y, 0.1f));
    }
}
