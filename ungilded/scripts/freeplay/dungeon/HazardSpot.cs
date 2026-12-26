using System.Collections.Generic;
using Godot;
using Ungilded.Hazards;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Freeplay;

/// <summary>The spot of a hazard in a dungeon room, with its model and the mark of its squares.</summary>
public partial class HazardSpot : StorySpot
{
    [Export] public CollisionShape3D Shape { get; set; } = null!;
    [Export] public HazardMark Mark { get; set; } = null!;
    [Export] public float Height { get; set; } = 2f;

    private HazardModel _model = null!;

    /// <param name="squares">Squares from the middle that the party can work on it from.</param>
    public void Stand(HazardModel model, HazardSite site, int squares)
    {
        _model = model;
        AddChild(model);
        Shape.Shape = new BoxShape3D { Size = new Vector3(squares * 2 + 1, Height, squares * 2 + 1) };
        Size = Vector2I.One * (squares * 2 + 1);
        Mark.Draw(site.Hazard.At, site.Hazard.Tiles);
        ShowMark(site.Hazard is { Seen: true, Spent: false } && site.Hazard.Kind.Disables.Count > 0);
    }

    public void ShowMark(bool shown) => Mark.Visible = shown;

    /// <summary>Show it disabled.</summary>
    public void Disarm()
    {
        ShowMark(false);
        _model.Show(true, false);
    }

    public float GoOff(IReadOnlyList<PF2eVec> tiles)
    {
        ShowMark(false);
        return _model.GoOff(tiles);
    }
}
