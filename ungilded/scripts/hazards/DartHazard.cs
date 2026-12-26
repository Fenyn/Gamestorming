using System.Collections.Generic;
using Godot;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Hazards;

/// <summary>A plate in the floor and holes in the wall it faces. Darts fly from the holes over the plate.</summary>
public partial class DartHazard : HazardModel
{
    /// <summary>The stone with the holes. It moves to the face of the wall.</summary>
    [Export] public Node3D Holes { get; set; } = null!;
    /// <summary>The darts in the air, their points to +Z.</summary>
    [Export] public Node3D Darts { get; set; } = null!;

    private float Wall => -(Site.Reach - 0.5f);

    protected override void Lay()
    {
        Holes.Position = Holes.Position with { Z = Wall };
        Darts.Visible = false;
    }

    protected override void Spring(Tween tween, IReadOnlyList<PF2eVec> tiles)
    {
        Darts.Position = Darts.Position with { Z = Wall };
        Darts.Visible = true;
        tween.TweenProperty(Darts, "position:z", 0f, HitSeconds);
    }

    protected override void Strike()
    {
        base.Strike();
        Darts.Visible = false;
    }
}
