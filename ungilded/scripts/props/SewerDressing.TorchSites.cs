using System.Linq;
using Godot;
using PF2e.MapGen;

namespace Ungilded.Props;

/// <summary>Where the torch rules may not hang a torch: in a room whose screen places its torches
/// by hand, and on a channel wall away from any crossing.</summary>
public partial class SewerDressing
{
    /// <summary>A wall whose foot stands in a channel takes a torch only where a plank, a bend in
    /// the channel or the channel leaving the board (a seam) lies within one tile of the water in
    /// front of it. Off, it is any wall.</summary>
    [Export] public bool ChannelTorchesAtCrossings { get; set; }

    /// <summary>The floor in front of the face lies in a room whose screen places its torches by hand.</summary>
    private static bool InAuthoredRoom(Pass pass, WallFace face)
    {
        if (pass.Context.AuthoredRooms is not { } rooms) return false;
        var open = pass.Board(face.Open);
        return rooms.Any(r => r.HasPoint(open));
    }

    /// <summary>The face's foot stands in a channel and no plank, bend or seam lies within one tile
    /// of the water in front of it.</summary>
    private bool ChannelSideWithoutCrossing(Pass pass, WallFace face)
    {
        if (!ChannelTorchesAtCrossings) return false;
        var layout = pass.Layout;
        var open = new Vector2I(face.Open.x, face.Open.y);
        if (SewerSites.Role(layout, open) != TileRole.Water) return false;
        for (int dy = -1; dy <= 1; dy++)
            for (int dx = -1; dx <= 1; dx++)
            {
                var t = open + new Vector2I(dx, dy);
                var role = SewerSites.Role(layout, t);
                if (role == TileRole.Bridge) return false;
                if (role == TileRole.Water && (IsBend(layout, t) || OnBoardEdge(pass, t))) return false;
            }
        return true;
    }

    /// <summary>The tile lies on the board's outer row or column: where a channel runs off a
    /// screen, the seam to the next one.</summary>
    private static bool OnBoardEdge(Pass pass, Vector2I skirt)
    {
        var b = pass.Board(skirt);
        var board = pass.Context.Board;
        return (b.X == 0 || b.Y == 0 || b.X == board.Width - 1 || b.Y == board.Height - 1)
            && b.X >= 0 && b.Y >= 0 && b.X < board.Width && b.Y < board.Height;
    }

    /// <summary>A water tile with water on two sides that meet and dry ground on the diagonal
    /// between them: the inside of a turn. A wide straight channel has water on that diagonal.</summary>
    private static bool IsBend(MapLayout layout, Vector2I t)
    {
        var wet = SewerSites.Cardinals.Where(d => SewerSites.Role(layout, t + d) == TileRole.Water).ToList();
        return wet.Any(a => wet.Any(b => a.X * b.X + a.Y * b.Y == 0 && SewerSites.Role(layout, t + a + b) != TileRole.Water));
    }
}
