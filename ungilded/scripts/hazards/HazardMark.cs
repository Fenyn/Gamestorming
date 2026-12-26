using System.Collections.Generic;
using System.Linq;
using Godot;
using Ungilded.Combat;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Hazards;

/// <summary>Marks the squares of a hazard the party has seen, on level ground, as a fight marks them.</summary>
public partial class HazardMark : Node3D
{
    [Export] public Shader? TileShader { get; set; }
    [Export] public Color Fill { get; set; } = new(0.78f, 0.36f, 0.22f, 0.08f);
    [Export(PropertyHint.Range, "0,1,0.05")] public float EdgeAlpha { get; set; } = 0.85f;
    [Export] public float EdgeWidth { get; set; } = 0.06f;

    private static readonly PF2eVec[] Sides = { new(1, 0), new(-1, 0), new(0, 1), new(0, -1) };

    /// <param name="at">The square this node stands on.</param>
    public void Draw(PF2eVec at, IReadOnlyList<PF2eVec> tiles)
    {
        var meshes = new HighlightMeshes(EdgeWidth);
        Material fill = HighlightMeshes.TileMaterial(TileShader, Fill), edge = HighlightMeshes.FlatMaterial(Fill with { A = EdgeAlpha });
        // The meshes stand at the middle of a square in board metres, so the node's own square is taken off.
        var home = GridSpace.GridToWorld(at);
        void Add(PF2eVec tile, MarkerShape shape, Material paint)
        {
            var marker = HighlightMeshes.NewMarker();
            meshes.Place(marker, tile, shape, 0f);
            marker.Position -= home;
            marker.MaterialOverride = paint;
            marker.Visible = true;
            AddChild(marker);
        }
        foreach (var tile in tiles)
        {
            Add(tile, MarkerShape.Fill, fill);
            foreach (var side in Sides.Where(side => !tiles.Contains(tile + side))) Add(tile, HighlightMeshes.EdgeToward(side.x, side.y), edge);
        }
    }
}
