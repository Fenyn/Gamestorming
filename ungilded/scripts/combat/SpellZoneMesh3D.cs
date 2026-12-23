using System.Collections.Generic;
using Godot;
using PF2e.RuleEvents.Features.Spells.Auras;
using PF2e.Spellcasting.Zones;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// The footprint of every live spell zone: a tinted fill on each square and a strip along each edge
/// where the zone ends, placed through <see cref="HighlightMeshes"/> like the movement bands. The
/// tint follows the zone's AI reading (harmful, helpful, other). It polls the running encounter's
/// <see cref="Bridge"/> and redraws only when the bridge or its version changes. Pooled meshes, no rules.
/// </summary>
public partial class SpellZoneMesh3D : Node3D
{
    [Export] public float EdgeWidth { get; set; } = 0.06f;
    [Export(PropertyHint.Range, "0,1,0.05")] public float EdgeAlpha { get; set; } = 0.85f;
    [Export] public Shader? TileShader { get; set; }
    [Export] public Color HarmfulColor { get; set; } = new(0.78f, 0.36f, 0.22f, 0.35f);
    [Export] public Color HelpfulColor { get; set; } = new(0.36f, 0.62f, 0.78f, 0.35f);
    [Export] public Color OtherColor { get; set; } = new(0.62f, 0.58f, 0.70f, 0.3f);
    /// <summary>Height above the other board markers, so zone fills never z-fight them.</summary>
    [Export] public float Lift { get; set; } = 0.001f;
    [Export] public float EdgeLift { get; set; } = 0.004f;

    private static readonly (int dx, int dy)[] Cardinals = { (1, 0), (-1, 0), (0, 1), (0, -1) };

    private HighlightMeshes _meshes = null!;
    private readonly List<MeshInstance3D> _fillPool = new();
    private readonly List<MeshInstance3D> _edgePool = new();
    private int _fillUsed;
    private int _edgeUsed;
    private readonly Dictionary<SpellZoneDisposition, Material> _fills = new();
    private readonly Dictionary<SpellZoneDisposition, StandardMaterial3D> _edges = new();
    private SpellZoneBridge? _drawnBridge;
    private int _drawnVersion = -1;

    public override void _Ready() => _meshes = new HighlightMeshes(EdgeWidth);

    /// <summary>Which surface to draw on. Called once per encounter.</summary>
    public void SetHeightMap(TerrainHeightMap heightMap)
    {
        _meshes.SetHeightMap(heightMap);
        _drawnVersion = -1;
    }

    /// <summary>The running encounter's spell zones, set by the scene; null between encounters.</summary>
    public SpellZoneBridge? Bridge { get; set; }

    /// <summary>How many zone squares show. Dev spikes read it.</summary>
    public int TileCount => _fillUsed;

    public override void _Process(double delta)
    {
        var bridge = Bridge is { Released: false } live ? live : null;
        int version = bridge?.Version ?? -1;
        if (ReferenceEquals(bridge, _drawnBridge) && version == _drawnVersion) return;
        _drawnBridge = bridge;
        _drawnVersion = version;
        Redraw(bridge?.Registry.Zones);
    }

    private void Redraw(IReadOnlyList<SpellZone>? zones)
    {
        _fillUsed = 0;
        _edgeUsed = 0;
        if (zones != null)
            // Auras have their own, fainter look (AuraFieldView).
            foreach (var zone in zones) if (SpellAuras.For(zone) == null) Draw(zone);
        for (int i = _fillUsed; i < _fillPool.Count; i++) _fillPool[i].Visible = false;
        for (int i = _edgeUsed; i < _edgePool.Count; i++) _edgePool[i].Visible = false;
    }

    private void Draw(SpellZone zone)
    {
        var kind = zone.AiInfo.Disposition;
        foreach (var tile in zone.Tiles)
        {
            var fill = Rent(_fillPool, ref _fillUsed);
            fill.MaterialOverride = FillFor(kind);
            _meshes.Place(fill, tile, MarkerShape.Fill, Lift);
            fill.Visible = true;
            foreach (var (dx, dy) in Cardinals)
            {
                if (zone.Contains(new PF2eVec(tile.x + dx, tile.y + dy))) continue;
                var edge = Rent(_edgePool, ref _edgeUsed);
                edge.MaterialOverride = EdgeFor(kind);
                _meshes.Place(edge, tile, HighlightMeshes.EdgeToward(dx, dy), EdgeLift);
                edge.Visible = true;
            }
        }
    }

    private Color ColorFor(SpellZoneDisposition kind) => kind switch
    {
        SpellZoneDisposition.Harmful => HarmfulColor,
        SpellZoneDisposition.Helpful => HelpfulColor,
        _ => OtherColor,
    };

    private Material FillFor(SpellZoneDisposition kind)
    {
        if (!_fills.TryGetValue(kind, out var material))
            _fills[kind] = material = HighlightMeshes.TileMaterial(TileShader, ColorFor(kind));
        return material;
    }

    private StandardMaterial3D EdgeFor(SpellZoneDisposition kind)
    {
        if (!_edges.TryGetValue(kind, out var material))
            _edges[kind] = material = HighlightMeshes.FlatMaterial(ColorFor(kind) with { A = EdgeAlpha });
        return material;
    }

    private MeshInstance3D Rent(List<MeshInstance3D> pool, ref int used)
    {
        MeshInstance3D mi;
        if (used < pool.Count) mi = pool[used];
        else { mi = HighlightMeshes.NewMarker(); pool.Add(mi); AddChild(mi); }
        used++;
        return mi;
    }
}
