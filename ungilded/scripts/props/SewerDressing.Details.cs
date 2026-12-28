using System.Linq;
using Godot;
using Ungilded.Look;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Props;

/// <summary>The room details a screen names by hand (<see cref="PropKind.Detail"/>): what the people who use a room
/// left in it. Each keeps its tiles clear of scattered bones, puddles and rubble, and hides its wall part with the wall.</summary>
public partial class SewerDressing
{
    /// <summary>The <see cref="RoomDetail"/> scenes by the name a room file uses.</summary>
    [Export] public Godot.Collections.Dictionary<string, PackedScene> Details { get; set; } = new();

    public override Node3D? DetailAt(Vector2I tile) => _props?.GetChildren().OfType<RoomDetail>().FirstOrDefault(detail => detail.Tile == tile);

    private void PlaceDetails(Pass pass)
    {
        foreach (var prop in pass.Context.Props ?? System.Array.Empty<PropSite>())
        {
            if (prop.Kind != PropKind.Detail) continue;
            if (!Details.TryGetValue(prop.Detail, out var scene) || scene.Instantiate() is not RoomDetail detail)
            {
                GD.PushWarning($"SewerDressing: no detail '{prop.Detail}' for tile {prop.Tile}");
                continue;
            }
            var face = prop.Side == ClimbSite.NoWall ? null : FaceBeside(pass, prop.Tile, prop.ToWall);
            if (prop.Side != ClimbSite.NoWall && face == null) GD.PushWarning($"SewerDressing: detail '{prop.Detail}' at {prop.Tile} has no wall on its side");
            detail.Name = $"Detail_{prop.Detail}_{prop.Tile.X}_{prop.Tile.Y}";
            detail.Tile = prop.Tile;
            detail.Transform = face is { } wall
                ? new Transform3D(wall.Facing, wall.Foot(pass.Margin))
                : new Transform3D(Basis.Identity, TileCentre(pass, prop.Tile));
            _props!.AddChild(detail);
            _painter?.PaintModel(detail);
            if (face is { } hung && detail.OnWall is { } onWall) pass.Context.Cutaway?.Track(onWall, hung.Wall.x, hung.Wall.y);
            var along = new Vector2I(Mathf.RoundToInt(detail.Basis.X.X), Mathf.RoundToInt(detail.Basis.X.Z));
            for (int i = 0; i < detail.TilesWide; i++)
            {
                var tile = Skirt(pass, prop.Tile + along * i);
                var kept = new PF2eVec(tile.X, tile.Y);
                if (pass.Reserved.Add(kept) && detail.LeavesPipes) pass.UnderPipes.Add(kept);
                // Drain pipes and wall grates the rules hang keep their gap from it.
                if (detail.OnWall != null && !detail.LeavesPipes) pass.Taken.Add(TileCentre(pass, prop.Tile + along * i));
            }
        }
    }
}
