using System.Collections.Generic;
using Godot;
using PF2e.MapGen;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.World;

/// <summary>
/// The floor the wall cutaway of a <see cref="FieldSegment"/> keeps in view: the lit room, and the
/// first steps past each of its seams, so a passage that runs on into the next room is not shut off
/// at the seam. Walls that hide only other rooms stand at full height.
/// </summary>
public partial class FieldSegment
{
    /// <summary>Walking steps past a seam of the lit room that stay in view.</summary>
    [Export] public int SeamViewTiles { get; set; } = 2;

    private void CutForRoom(string screenId) => Stage.Cutaway?.ShowFloor(FloorInView(screenId));

    private void CutForEveryRoom() => Stage.Cutaway?.ShowFloor(null);

    /// <summary>The open tiles of <paramref name="screenId"/> and the floor within
    /// <see cref="SeamViewTiles"/> steps of it, in the tiles of the stage's skirt layout.</summary>
    private HashSet<(int X, int Y)> FloorInView(string screenId)
    {
        var tiles = new HashSet<(int X, int Y)>();
        var queue = new Queue<(PF2eVec Tile, int Steps)>();
        int margin = Stage.Skirt?.Margin ?? 0;
        bool Add(PF2eVec global)
        {
            var merged = Plan.Merged(global);
            return tiles.Add((merged.x + margin, merged.y + margin));
        }

        var layout = Plan.Screens[screenId].Layout;
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
            {
                if (layout.GetTile(x, y) is TileRole.Wall or TileRole.Empty) continue;
                var global = Plan.Global(screenId, new PF2eVec(x, y));
                Add(global);
                if (Plan.IsFloor(global)) queue.Enqueue((global, 0));
            }
        while (queue.Count > 0)
        {
            var (tile, steps) = queue.Dequeue();
            if (steps >= SeamViewTiles) continue;
            foreach (var side in FloorPlan.Sides)
            {
                var next = new PF2eVec(tile.x + side.x, tile.y + side.y);
                if (Plan.IsFloor(next) && Add(next)) queue.Enqueue((next, steps + 1));
            }
        }
        return tiles;
    }
}
