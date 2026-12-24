using System.Collections.Generic;
using Ungilded.Terrain;
using Ungilded.UI;
using Godot;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Draws the controller-driven targeting highlights (Strike targets, spell and skill targets, the
/// Shielded Stride tiles) and the hovered path preview just above the board surface. Pools its meshes
/// so no per-frame allocation. Thin presentation adapter — no rules, only render state pushed in from
/// the player-turn controller. Marker shapes come from <see cref="HighlightMeshes"/> (flat quad or
/// slope-conforming per tile); colours come from the palette through <see cref="UiColors"/>.
/// The Idle movement bands are a sibling, <see cref="MoveBandOverlay3D"/>.
///
/// A square on a wall the camera cuts away is not drawn, and shows again when the wall stands. Only the
/// drawing leaves it out: the controller still counts it.
///
/// Markers carry NO baked material — colour is a <c>MaterialOverride</c> on the pooled instance,
/// because one mesh is shared by every tile of a given shape. (Terrain meshes are the opposite case
/// and bake their materials; see <see cref="Map.MapMaterials"/>.)
/// </summary>
public partial class GridOverlay3D : Node3D
{
    private const float PathLift = 0.01f;
    private const float AreaLift = 0.005f;
    private const float CornerLift = 0.02f;

    /// <summary>The dot on the grid intersection an aimed burst starts at.</summary>
    private MeshInstance3D? _cornerMarker;
    private StandardMaterial3D _cornerMat = null!;

    private readonly HighlightMeshes _meshes = new();
    private readonly List<MeshInstance3D> _tilePool = new();
    private readonly List<MeshInstance3D> _pathPool = new();
    private readonly List<MeshInstance3D> _areaPool = new();

    /// <summary>The tile each used marker of <see cref="_tilePool"/> and <see cref="_areaPool"/> lies on.</summary>
    private readonly List<PF2eVec> _tileAt = new(), _areaAt = new();
    private PF2eVec? _aimCorner;
    private TerrainCutaway? _cutaway;
    private int _tileUsed;
    private int _pathUsed;
    private int _areaUsed;

    /// <summary>Glowing-rim shader for highlighted tiles. Unset, fills are flat colour.</summary>
    [Export] public Shader? TileShader { get; set; }

    private readonly Dictionary<HighlightKind, Material> _highlightMats = new();
    private StandardMaterial3D _pathMat = null!;
    private readonly Dictionary<int, StandardMaterial3D> _pathBandMats = new();
    private Material _areaTemplateMat = null!;

    /// <summary>The Idle bands, kept so a path dot can take the colour of the band it crosses.</summary>
    private IReadOnlyDictionary<PF2eVec, MoveOption>? _bands;

    /// <summary>After the cutaway's own update, so a square and its wall change in the same frame.</summary>
    private const int AfterCutaway = 101;

    public override void _Ready()
    {
        ProcessPriority = AfterCutaway;
        foreach (HighlightKind kind in System.Enum.GetValues<HighlightKind>())
        {
            if (kind != HighlightKind.None)
                _highlightMats[kind] = HighlightMeshes.TileMaterial(TileShader, UiColors.BoardHighlight(kind));
        }
        _pathMat = HighlightMeshes.FlatMaterial(UiColors.BoardPath);
        _areaTemplateMat = HighlightMeshes.TileMaterial(TileShader, UiColors.BoardArea);
        _cornerMat = HighlightMeshes.FlatMaterial(UiColors.BoardPath);
    }

    private bool IsCutAway(PF2eVec tile) => _cutaway?.CutTopY(tile.x, tile.y) != null;

    /// <summary>The cut changes under markers that stay put, as the camera turns.</summary>
    public override void _Process(double delta)
    {
        if (_cutaway == null) return;
        ShowStanding(_tilePool, _tileAt);
        ShowStanding(_areaPool, _areaAt);
        if (_aimCorner is { } corner) _meshes.PlaceAtCorner(_cornerMarker!, corner, CornerLift, IsCutAway);
    }

    private void ShowStanding(List<MeshInstance3D> pool, List<PF2eVec> tiles)
    {
        for (int i = 0; i < tiles.Count; i++)
        {
            bool shown = !IsCutAway(tiles[i]);
            if (pool[i].Visible != shown) pool[i].Visible = shown;
        }
    }

    /// <summary>Show the dot on the grid intersection an aimed burst starts at; null hides it.</summary>
    public void SetAimCorner(PF2eVec? corner)
    {
        _aimCorner = corner;
        if (corner is not { } at)
        {
            if (_cornerMarker != null) _cornerMarker.Visible = false;
            return;
        }
        if (_cornerMarker == null)
        {
            _cornerMarker = HighlightMeshes.NewMarker();
            _cornerMarker.MaterialOverride = _cornerMat;
            AddChild(_cornerMarker);
        }
        _meshes.PlaceAtCorner(_cornerMarker, at, CornerLift, IsCutAway);
        _cornerMarker.Visible = true;
    }

    /// <summary>
    /// Tell the overlay which surface it is drawing on. Called once per encounter, before any
    /// highlights. Passing <see cref="TerrainHeightMap.Flat"/> (the default) keeps the flat quad path.
    /// <paramref name="cutaway"/> is the wall cut of that surface, or null for none.
    /// </summary>
    public void SetHeightMap(TerrainHeightMap heightMap, TerrainCutaway? cutaway)
    {
        _meshes.SetHeightMap(heightMap);
        _cutaway = cutaway;
    }

    /// <summary>Replace the highlighted tiles and how they render.</summary>
    public void SetHighlights(IReadOnlyCollection<PF2eVec> tiles, HighlightKind kind)
    {
        _tileUsed = 0;
        _tileAt.Clear();
        if (kind != HighlightKind.None)
        {
            var mat = _highlightMats[kind];
            foreach (var t in tiles)
            {
                var mi = Rent(_tilePool, ref _tileUsed);
                mi.MaterialOverride = mat;
                _meshes.Place(mi, t, MarkerShape.Fill, 0f);
                _tileAt.Add(t);
                mi.Visible = !IsCutAway(t);
            }
        }
        HideRest(_tilePool, _tileUsed);
    }

    /// <summary>Replace the area-template highlight (distinct colour) shown while aiming an area spell.</summary>
    public void SetAreaPreview(IReadOnlyCollection<PF2eVec> tiles)
    {
        _areaUsed = 0;
        _areaAt.Clear();
        if (tiles != null)
        {
            foreach (var t in tiles)
            {
                var mi = Rent(_areaPool, ref _areaUsed);
                mi.MaterialOverride = _areaTemplateMat;
                _meshes.Place(mi, t, MarkerShape.Fill, AreaLift);
                _areaAt.Add(t);
                mi.Visible = !IsCutAway(t);
            }
        }
        HideRest(_areaPool, _areaUsed);
    }

    /// <summary>The current Idle bands (empty when hidden); the next path preview colours its dots by them.</summary>
    public void SetPathBands(IReadOnlyDictionary<PF2eVec, MoveOption> bands)
        => _bands = bands.Count > 0 ? bands : null;

    /// <summary>Replace the hovered path-preview markers. A dot past the first Stride takes that
    /// band's colour, so the trail shows where the second action begins.</summary>
    public void SetPathPreview(IReadOnlyList<PF2eVec>? path)
    {
        _pathUsed = 0;
        if (path != null)
        {
            foreach (var node in path)
            {
                var mi = Rent(_pathPool, ref _pathUsed);
                mi.MaterialOverride = PathMaterialFor(node);
                _meshes.Place(mi, node, MarkerShape.Dot, PathLift);
                mi.Visible = true;
            }
        }
        HideRest(_pathPool, _pathUsed);
    }

    private StandardMaterial3D PathMaterialFor(PF2eVec node)
    {
        if (_bands == null || !_bands.TryGetValue(node, out var option) || option.Actions <= 1)
            return _pathMat;
        if (!_pathBandMats.TryGetValue(option.Actions, out var mat))
        {
            var colour = UiColors.BoardStride(option.Actions) with { A = UiColors.BoardPath.A };
            mat = HighlightMeshes.FlatMaterial(colour);
            _pathBandMats[option.Actions] = mat;
        }
        return mat;
    }

    private MeshInstance3D Rent(List<MeshInstance3D> pool, ref int used)
    {
        MeshInstance3D mi;
        if (used < pool.Count) mi = pool[used];
        else { mi = HighlightMeshes.NewMarker(); pool.Add(mi); AddChild(mi); }
        used++;
        return mi;
    }

    private static void HideRest(List<MeshInstance3D> pool, int used)
    {
        for (int i = used; i < pool.Count; i++) pool[i].Visible = false;
    }
}
