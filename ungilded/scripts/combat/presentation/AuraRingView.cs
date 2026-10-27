using System;
using System.Collections.Generic;
using Godot;
using PF2e.Core;
using PF2e.RuleEvents.Features.Spells.Auras;
using PF2e.Spellcasting.Zones;
using Ungilded.Terrain;

namespace Ungilded.Combat;

/// <summary>
/// A ring on the ground for each spell aura, at the aura's reach from its anchor's footprint (or from
/// its origin square). The ring follows the anchor's token while it walks and lies on the terrain.
/// It is tinted by the aura's disposition with the zone overlay's colours. Pooled meshes, no rules.
/// </summary>
public partial class AuraRingView : Node3D
{
    [Export] public float RingWidth { get; set; } = 0.08f;
    [Export] public float Lift { get; set; } = 0.03f;
    [Export] public int Segments { get; set; } = 72;
    /// <summary>Most a ring point may rise or fall from the ring's centre height, metres.</summary>
    [Export] public float MaxHeightOffset { get; set; } = 1f;
    [Export] public Color HarmfulColor { get; set; } = new(0.78f, 0.36f, 0.22f, 0.85f);
    [Export] public Color HelpfulColor { get; set; } = new(0.36f, 0.62f, 0.78f, 0.85f);
    [Export] public Color OtherColor { get; set; } = new(0.62f, 0.58f, 0.70f, 0.8f);

    private readonly List<(MeshInstance3D Node, Vector3 Centre, float Radius)> _pool = new();
    private readonly Dictionary<SpellZoneDisposition, StandardMaterial3D> _materials = new();
    private TerrainHeightMap _height = TerrainHeightMap.Flat;

    /// <summary>Rings on the board. Dev spikes read it.</summary>
    public int RingCount { get; private set; }

    public void SetHeightMap(TerrainHeightMap height)
    {
        _height = height;
        for (int i = 0; i < _pool.Count; i++) _pool[i] = (_pool[i].Node, Vector3.Inf, 0f);
    }

    /// <param name="tokenFeet">The anchor's token position this frame, or null without a token.</param>
    public void Draw(IReadOnlyList<SpellAura> auras, Func<ICharacter, Vector3?> tokenFeet)
    {
        int used = 0;
        foreach (var aura in auras)
        {
            if (aura.HasEnded) continue;
            var anchor = aura.Anchor;
            int width = anchor?.TileWidth ?? 1;
            var centre = anchor != null && tokenFeet(anchor) is { } feet
                ? feet
                : GridSpace.CreatureToWorld(aura.Center, width, _height);
            float radius = aura.RadiusFeet / 5f + width * 0.5f;
            Place(used++, centre, radius, aura.Disposition);
        }
        RingCount = used;
        for (int i = used; i < _pool.Count; i++) _pool[i].Node.Visible = false;
    }

    private void Place(int index, Vector3 centre, float radius, SpellZoneDisposition disposition)
    {
        if (index == _pool.Count)
        {
            var node = HighlightMeshes.NewMarker();
            node.RotationDegrees = Vector3.Zero;
            AddChild(node);
            _pool.Add((node, Vector3.Inf, 0f));
        }
        var slot = _pool[index];
        if (!slot.Centre.IsEqualApprox(centre) || !Mathf.IsEqualApprox(slot.Radius, radius))
        {
            slot.Node.Mesh = BuildRing(centre, radius);
            slot.Node.Position = new Vector3(centre.X, 0f, centre.Z);
            _pool[index] = (slot.Node, centre, radius);
        }
        slot.Node.MaterialOverride = MaterialFor(disposition);
        slot.Node.Visible = true;
    }

    /// <summary>An annulus around the node origin whose points sit on the board surface.</summary>
    private ArrayMesh BuildRing(Vector3 centre, float radius)
    {
        var vertices = new Vector3[(Segments + 1) * 2];
        float inner = radius - RingWidth * 0.5f, outer = radius + RingWidth * 0.5f;
        for (int i = 0; i <= Segments; i++)
        {
            float angle = Mathf.Tau * i / Segments;
            var dir = new Vector3(Mathf.Cos(angle), 0f, Mathf.Sin(angle));
            vertices[i * 2] = Surface(centre, dir * inner);
            vertices[i * 2 + 1] = Surface(centre, dir * outer);
        }
        var arrays = new Godot.Collections.Array();
        arrays.Resize((int)Mesh.ArrayType.Max);
        arrays[(int)Mesh.ArrayType.Vertex] = vertices;
        var mesh = new ArrayMesh();
        mesh.AddSurfaceFromArrays(Mesh.PrimitiveType.TriangleStrip, arrays);
        return mesh;
    }

    private Vector3 Surface(Vector3 centre, Vector3 offset)
    {
        var at = centre + offset;
        var tile = GridSpace.WorldToGrid(at);
        float y = _height.SampleY(tile, at.X - tile.x, at.Z - tile.y);
        y = Mathf.Clamp(y, centre.Y - MaxHeightOffset, centre.Y + MaxHeightOffset);
        return new Vector3(offset.X, y + Lift, offset.Z);
    }

    private StandardMaterial3D MaterialFor(SpellZoneDisposition kind)
    {
        if (_materials.TryGetValue(kind, out var material)) return material;
        var color = kind switch
        {
            SpellZoneDisposition.Harmful => HarmfulColor,
            SpellZoneDisposition.Helpful => HelpfulColor,
            _ => OtherColor,
        };
        return _materials[kind] = HighlightMeshes.FlatMaterial(color);
    }
}
