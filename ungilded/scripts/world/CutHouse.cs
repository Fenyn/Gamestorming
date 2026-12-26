using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.World;

/// <summary>A house that stands in floors, so that <see cref="HouseCutaway"/> can take off the ones that hide the party.
/// Its origin is the north-west corner of its footprint on the ground.</summary>
public partial class CutHouse : Node3D
{
    /// <summary>Footprint, and the height of the ridge.</summary>
    [Export] public Vector3 Size { get; set; }

    /// <summary>From the ground up. The first is the low foot that always stays.</summary>
    [Export] public Node3D[] Floors { get; set; } = System.Array.Empty<Node3D>();

    /// <summary>What closes each floor once everything above it is off. <see cref="CloseTops"/> puts a plain top in place of the rooms
    /// the scene has there.</summary>
    [Export] public Node3D[] Lids { get; set; } = System.Array.Empty<Node3D>();

    /// <summary>Metres above the origin at which each floor ends.</summary>
    [Export] public float[] Tops { get; set; } = System.Array.Empty<float>();

    [Export] public Node3D? Roof { get; set; }

    /// <summary>Drawn over the foot while nothing else of the house stands, so its ledges do not shine beside the black.</summary>
    [Export] public Material? FootShade { get; set; }

    /// <summary>True for a thing that hangs over the street. <see cref="HouseCutaway"/> switches it off with a
    /// cut house and touches nothing else of it.</summary>
    [Export] public bool Hangs { get; set; }

    /// <summary>The houses a hanging thing is fixed to. A house holds it while it is not cut below it.</summary>
    [Export] public CutHouse[] HeldBy { get; set; } = System.Array.Empty<CutHouse>();

    /// <summary>Metres that stand above the ground now.</summary>
    public float Shown { get; private set; } = float.PositiveInfinity;

    /// <summary>True for a bridge, which goes when one of its houses is cut. A line stays while one end holds.</summary>
    [Export] public bool NeedsAll { get; set; }

    /// <summary>True while the houses that hold this thing still stand up to it.</summary>
    public bool Held => NeedsAll ? System.Array.TrueForAll(HeldBy, Holds) : System.Array.Exists(HeldBy, Holds);

    private bool Holds(CutHouse house) => house.Position.Y + house.Shown > Position.Y;

    private readonly Dictionary<Node3D, GeometryInstance3D[]> _meshes = new();

    /// <summary>Show no more than <paramref name="height"/> metres above the origin. The foot stays. What is taken off
    /// goes on casting its shadow, so the light in the street does not change.</summary>
    public void CutTo(float height)
    {
        CloseTops();
        bool whole = height >= Size.Y;
        int top = Floors.Length - 1;
        while (!whole && top > 0 && Tops[top] > height) top--;
        for (int i = 0; i < Floors.Length; i++)
        {
            Stand(Floors[i], i <= top);
            Lids[i].Visible = !whole && i == top;
        }
        if (Roof != null) Stand(Roof, whole);
        if (FootShade != null)
            foreach (var mesh in Meshes(Floors[0])) mesh.MaterialOverlay = !whole && top == 0 ? FootShade : null;
        Shown = whole ? Size.Y : Tops[top];
    }

    private void Stand(Node3D part, bool stands)
    {
        foreach (var mesh in Meshes(part))
            mesh.CastShadow = stands ? GeometryInstance3D.ShadowCastingSetting.On : GeometryInstance3D.ShadowCastingSetting.ShadowsOnly;
    }

    private GeometryInstance3D[] Meshes(Node3D part)
    {
        if (_meshes.TryGetValue(part, out var known)) return known;
        var found = part.FindChildren("*", nameof(GeometryInstance3D), owned: false).Cast<GeometryInstance3D>();
        return _meshes[part] = (part is GeometryInstance3D self ? found.Prepend(self) : found).ToArray();
    }
}
