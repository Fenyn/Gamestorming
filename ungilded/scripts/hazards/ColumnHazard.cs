using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Hazards;

/// <summary>A column that tips over from its foot and breaks along the squares it falls on.</summary>
public partial class ColumnHazard : HazardModel
{
    /// <summary>The part that tips, its foot at its own origin.</summary>
    [Export] public Node3D Shaft { get; set; } = null!;
    /// <summary>The broken pieces, one child for each square, along +Z.</summary>
    [Export] public Node3D Pieces { get; set; } = null!;

    private List<PF2eVec> _line = new();

    protected override void Lay()
    {
        if (Site.Hazard.Rubble.Count > 1) LayPieces(Site.Hazard.Rubble.Skip(1).ToList());
        else if (Site.Hazard.Spent) LayPieces(new());
    }

    private void LayPieces(List<PF2eVec> line)
    {
        _line = line;
        if (line.Count > 0)
        {
            var way = line[0] - Site.Hazard.At;
            Pieces.Rotation = new Vector3(0f, Mathf.Atan2(way.x, way.y), 0f);
            // A square on the slant is longer from corner to corner.
            Pieces.Scale = new Vector3(1f, 1f, new Vector2(way.x, way.y).Length());
        }
        for (int i = 0; i < Pieces.GetChildCount(); i++) Pieces.GetChild<Node3D>(i).Visible = i < line.Count;
    }

    protected override void Spring(Tween tween, IReadOnlyList<PF2eVec> tiles)
    {
        LayPieces(tiles.ToList());
        if (_line.Count == 0) { tween.TweenInterval(HitSeconds); return; }
        var way = Pieces.Basis.Z.Normalized();
        var axis = Vector3.Up.Cross(way).Normalized();
        var from = Shaft.Basis;
        tween.TweenMethod(Callable.From<float>(turn => Shaft.Basis = new Basis(axis, turn) * from), 0f, Mathf.Pi * 0.48f, HitSeconds)
            .SetTrans(Tween.TransitionType.Quad).SetEase(Tween.EaseType.In);
    }

    protected override void Strike()
    {
        base.Strike();
        foreach (var at in _line) Blast(new Vector3(at.x - Site.Hazard.At.x, 0f, at.y - Site.Hazard.At.y));
    }
}
