using Godot;
using PF2e.Core;
using PF2e.Grid;
using PF2e.Utilities;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Draws a wide body in a gap or on a narrow path nearer the camera (<see cref="UnitVisual3D.Nearer"/>), so the rock beside it
/// doesn't cover its sides. Higher ground on the camera's side still hides it, and it stays behind whoever stands before it.
/// </summary>
public partial class NarrowBodies : Node
{
    /// <summary>Metres nearer where only walls stand beside the body on the camera's side.</summary>
    [Export] public float BesideWalls { get; set; } = 3.5f;

    /// <summary>The same where higher ground lies on that side, which hides what is behind its edge.</summary>
    [Export] public float BesideLedge { get; set; } = 0.8f;

    /// <summary>Metres a body stays behind one in front of it.</summary>
    [Export] public float Apart { get; set; } = 0.1f;

    /// <summary>The share of the camera's side a direction needs to count as on it.</summary>
    private const float Toward = 0.35f;

    private CombatBoard? _board;

    /// <summary>Call once per encounter, after the tokens are placed.</summary>
    public void Begin(CombatBoard board) => _board = board;

    public override void _Process(double delta)
    {
        if (_board == null || GetViewport().GetCamera3D() is not { } camera) return;
        var view = camera.GlobalBasis.Orthonormalized();
        foreach (var unit in _board.Units.Values)
            if (!unit.Riding) unit.Nearer = unit.NarrowAt is { } anchor ? Clear(unit, anchor, view) : 0f;
    }

    private float Clear(UnitVisual3D unit, PF2eVec anchor, Basis view)
    {
        float metres = LedgeBefore(unit.Character, anchor, new Vector2(view.Z.X, view.Z.Z).Normalized()) ? BesideLedge : BesideWalls;
        // Depths are those of the planes the bodies stand in (SpriteStand).
        var plane = view.Z - view.Y * Mathf.Tan(SpriteStand.Board);
        foreach (var other in _board!.Units.Values)
        {
            if (other == unit || other.Carrier == unit || !other.Visible) continue;
            var apart = other.GlobalPosition - unit.GlobalPosition;
            if (Mathf.Abs(apart.Dot(view.X)) > (other.Character.TileWidth + unit.Character.TileWidth) * 0.75f) continue;
            float before = apart.Dot(plane);
            if (before > 0f) metres = Mathf.Min(metres, Mathf.Max(before - Apart, 0f));
        }
        return metres;
    }

    /// <summary>Open ground at least 5 feet higher lies beside the body, on the camera's side.</summary>
    private static bool LedgeBefore(ICharacter unit, PF2eVec anchor, Vector2 camera)
    {
        int width = unit.TileWidth;
        if (CharacterEncounter.GridOf(unit) is not { } grid || NarrowPlaces.BodySquares(grid, anchor, width) is not { } squares) return false;
        var middle = Vector2.Zero;
        float low = float.MaxValue;
        foreach (var at in squares)
        {
            middle += new Vector2(at.x, at.y) / squares.Count;
            low = Mathf.Min(low, grid.GetTile(at)!.CornerHeights.CenterHeight);
        }
        for (int x = -1; x <= width; x++)
            for (int y = -1; y <= width; y++)
            {
                var at = new PF2eVec(anchor.x + x, anchor.y + y);
                if (grid.GetTile(at) is { IsBlocked: false } tile && tile.CornerHeights.CenterHeight - low >= TileCornerHeights.UnitsPerElevation
                    && (new Vector2(at.x, at.y) - middle).Normalized().Dot(camera) > Toward) return true;
            }
        return false;
    }
}
