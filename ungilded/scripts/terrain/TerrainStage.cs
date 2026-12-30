using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Ungilded.Data;
using Ungilded.Look;
using Godot;
using PF2e.MapGen;
using PF2e.MapGen.Biomes;

namespace Ungilded.Terrain;

/// <summary>
/// The board's ground, as one component a scene places in its .tscn. Owns the three pieces that
/// together make a surface to stand on — the generated terrain view, the biome backdrop around it,
/// and the flat placeholder floor a board with no layout falls back to — and exposes the single
/// ordered entry point that builds them, <see cref="Build"/>.
///
///     TerrainStage
///       ├─ PlaceholderFloor  (authored MeshInstance3D, shown only on a flat board)
///       ├─ MapView           (built per encounter, absent on a flat board)
///       ├─ Backdrop          (created on first Build, re-applied never duplicated)
///       └─ Look              (the biome's LookScene, swapped when the biome changes)
///
/// Knows nothing about combat: a hub or overworld scene places the same node and calls the same
/// Build. The biome's lighting setup (<see cref="LookScene"/>) is instanced here too, because the
/// biome id that picks it arrives with the build.
/// </summary>
[Tool]
public partial class TerrainStage : Node3D
{
    [Export] public Shader? OutskirtsMistShader { get; set; }

    /// <summary>The ground throws shadows. Off where it hides nothing from a lamp: its shader moves, so the engine draws it into every
    /// lamp's shadow map each frame.</summary>
    [Export] public bool GroundCasts { get; set; } = true;

    /// <summary>Lighting setup per biome id. A biome with no entry gets <see cref="DefaultLook"/>.</summary>
    [Export] public Godot.Collections.Dictionary<string, PackedScene> Looks { get; set; } = new();

    /// <summary>Lighting setup for the flat board and any biome without its own.</summary>
    [Export] public PackedScene? DefaultLook { get; set; }

    private LookScene? _look;
    private PackedScene? _lookSource;

    /// <summary>The lighting setup the last build instanced, or null before the first build.</summary>
    public LookScene? Look => _look;
    /// <summary>Name of the per-build terrain view child.</summary>
    private const string MapViewName = "MapView";

    /// <summary>Name of the backdrop child, created once and reused.</summary>
    private const string BackdropName = "Backdrop";

    /// <summary>Default child name of the placeholder floor.</summary>
    private const string DefaultFloorName = "PlaceholderFloor";

    /// <summary>Tree/wall rise, corner units, for a biome the map-gen registry does not know. Equals
    /// the forest biome's own WallHeight, so an unknown id grows a plausible woodland halo instead
    /// of a flat one.</summary>
    private const int FallbackWallHeightUnits = 8;

    /// <summary>
    /// Path (relative to this node) of the flat checker plane shown when <see cref="Build"/> gets no
    /// layout. Authored in the scene with its mesh and material; this node only sizes, places and
    /// shows/hides it. Empty or unresolvable means the stage runs with no placeholder floor.
    /// </summary>
    [Export] public NodePath PlaceholderFloorPath { get; set; } = new(DefaultFloorName);

    /// <summary>Tree prop scenes the halo's tree spots are dressed with (open biomes), and their
    /// pick weights, index for index. Both are wired where the stage is placed; extra scenes with
    /// no matching weight count as weight 1. Left empty (a bare dev stage) the spots go undressed
    /// and the halo is just rolling ground.</summary>
    [Export] public PackedScene[] HaloTreeScenes { get; set; } = Array.Empty<PackedScene>();

    /// <summary>Pick weight per <see cref="HaloTreeScenes"/> entry.</summary>
    [Export] public float[] HaloTreeWeights { get; set; } = Array.Empty<float>();

    /// <summary>Smallest halo ring each <see cref="HaloTreeScenes"/> entry may stand on (entries
    /// past the array's end count as 0 = anywhere). This is what keeps the clearing's edge low:
    /// tall trees close to the board would screen edge units from the camera's pitch floor, so the
    /// forest grows upward as it recedes — brush by the clearing, canopy behind it, giants deep.</summary>
    [Export] public float[] HaloTreeMinRings { get; set; } = Array.Empty<float>();

    /// <summary>Tree prop scenes for the BOARD's own tree-walls (a biome with
    /// <see cref="BackdropThemeDefinition.WallsAreTrees"/>), and their pick weights. Board trees
    /// keep a tight mix — a giant overhanging three tiles of battlefield is scenery, not a tile.</summary>
    [Export] public PackedScene[] BoardTreeScenes { get; set; } = Array.Empty<PackedScene>();

    /// <summary>Pick weight per <see cref="BoardTreeScenes"/> entry.</summary>
    [Export] public float[] BoardTreeWeights { get; set; } = Array.Empty<float>();

    /// <summary>The resolved <see cref="PlaceholderFloorPath"/>, or null when there is none.</summary>
    private MeshInstance3D? _floor;

    /// <summary>Parent of every spawned tree prop (halo scatter and board tree-walls). Rebuilt with
    /// the terrain.</summary>
    private Node3D? _trees;

    /// <summary>The occluder-fade pass over the spawned trees. Created once, reconfigured per build.</summary>
    private TreeFader? _fader;

    /// <summary>The wall cutaway (a biome with <see cref="BackdropThemeDefinition.Cutaway"/>).
    /// Created on first use, reconfigured per build, switched off by <see cref="Clear"/>.</summary>
    private TerrainCutaway? _cutaway;

    /// <summary>True when the next builds dress a walkable field segment rather than a battle board
    /// (<see cref="DressingContext.Field"/>). Set by the host before <see cref="Build"/>.</summary>
    public bool FieldDressing { get; set; }

    /// <summary>The ground of the next builds where it lies under more than the layout shows, as behind a secret door that is still shut. Null reads the layout.</summary>
    public MapLayout? Walked { get; set; }

    /// <summary>The finds of an authored room (<see cref="RoomDressing"/>) the next builds show as used up.</summary>
    public IReadOnlyCollection<string> UsedFinds { get; set; } = Array.Empty<string>();

    /// <summary>Show a find of the room that stands now as used up.</summary>
    public void UseFind(string find) => _backdrop?.Scenery?.Use(find);

    /// <inheritdoc cref="RoomScenery.Lift"/>
    public IReadOnlyList<(RoomPieces Pieces, Transform3D At)> LiftFind(string find) =>
        _backdrop?.Scenery?.Lift(find) ?? System.Array.Empty<(RoomPieces, Transform3D)>();

    /// <summary>What shows of a find of the room that stands now, or null.</summary>
    public GeometryInstance3D? FindDrawn(string find) => _backdrop?.Scenery?.Shown(find);

    /// <summary>Board tiles of the next builds where no grass, flowers or stones are strewn.</summary>
    public IReadOnlySet<Vector2I>? FieldBareTiles { get; set; }

    /// <summary>Authored torches in board tiles for the next builds, or null to leave torches to the
    /// dressing (<see cref="DressingContext.Torches"/>).</summary>
    public IReadOnlyList<AuthoredTorch>? FieldTorches { get; set; }

    /// <summary>Which fires the next builds burn (<see cref="DressingContext.TorchMode"/>).</summary>
    public TorchMode TorchMode { get; set; }

    /// <summary>Board rects of the rooms that place their torches by hand
    /// (<see cref="DressingContext.AuthoredRooms"/>), or null.</summary>
    public IReadOnlyList<Rect2I>? FieldAuthoredRooms { get; set; }

    /// <summary>Cut walls per pixel, exactly where they cover the room in view (<see cref="TerrainCutaway.OpenRoom"/>).
    /// Off, whole wall tiles drop by the camera's quadrant and slant.</summary>
    [Export] public bool OpenRoomCut { get; set; } = true;

    /// <summary>On a field build, open floor in a bay shallower than this many tiles (a niche behind
    /// a pier, a chest alcove) does not cut the wall in front of it (<see cref="CutawayMap.Build"/>).
    /// The party drops that wall while it stands behind it.</summary>
    [Export] public int FieldMinRevealDepth { get; set; } = 2;

    /// <summary>On a field build, the widest bay, tiles along its mouth, whose walls stand. 2 covers
    /// the chest alcoves; a wider recess is a room and its walls cut as usual.</summary>
    [Export] public int FieldBayWidth { get; set; } = 2;

    /// <summary>On a field build, tiles of masonry in front of a wall cut for facing floor that are
    /// cut with it; beyond, a wall stands (<see cref="CutawayMap.Build"/>). Enough to clear a 2 m wall
    /// from the camera's 42 degree pitch.</summary>
    [Export] public int FieldCutFrontDepth { get; set; } = 3;

    /// <summary>Ladders and stairs in board tiles (<see cref="DressingContext.Climbs"/>), or null.</summary>
    public IReadOnlyList<ClimbSite>? FieldClimbs { get; set; }

    /// <summary>Tiles of basins a flood can fill, in board tiles (<see cref="DressingContext.Basins"/>), or null.</summary>
    public IReadOnlySet<Vector2I>? FieldBasins { get; set; }

    /// <summary>Authored interactables and chests in board tiles (<see cref="DressingContext.Props"/>), or null.</summary>
    public IReadOnlyList<PropSite>? FieldProps { get; set; }

    /// <summary>The wall cutaway of the current build, or null when the biome has none.</summary>
    public TerrainCutaway? Cutaway => _cutaway?.Map != null ? _cutaway : null;

    /// <summary>Generated terrain for the current build. Null on a flat board.</summary>
    private MapView3D? _mapView;

    /// <summary>Where the terrain mesh's own origin lies on the stage: north-west of tile (0, 0) by the
    /// skirt. The water shader's wave runs on mesh coordinates.</summary>
    public Vector3 MeshOrigin => _mapView?.Position ?? Vector3.Zero;

    /// <summary>Biome atmosphere + far scenery around the board. Created on the first
    /// <see cref="Build"/> and re-applied (never duplicated) on any later one.</summary>
    private Backdrop? _backdrop;

    /// <summary>
    /// The board's surface heights — the one instance every elevation-aware view piece reads.
    /// <see cref="TerrainHeightMap.Flat"/> until a layout is built, which makes both paths run the
    /// same code with all-zero heights.
    /// </summary>
    public TerrainHeightMap HeightMap { get; private set; } = TerrainHeightMap.Flat;

    /// <summary>The layout currently on the stage, or null for a flat board.</summary>
    public MapLayout? Layout { get; private set; }

    /// <summary>The board plus its generated halo — what is actually rendered — or null for a flat
    /// board. The board's tile (x, y) is skirt tile (x + Margin, y + Margin).</summary>
    public SkirtResult? Skirt { get; private set; }

    /// <summary>Heights of <see cref="Skirt"/>, in SKIRT tile coordinates. Scenery standing on the
    /// halo reads this; everything on the board reads <see cref="HeightMap"/>.</summary>
    private TerrainHeightMap _skirtHeights = TerrainHeightMap.Flat;

    public override void _Ready() =>
        _floor = PlaceholderFloorPath.IsEmpty ? null : GetNodeOrNull<MeshInstance3D>(PlaceholderFloorPath);

    /// <summary>
    /// Put a surface under the scene and publish its heights into <see cref="HeightMap"/>. The steps
    /// run in this order because each reads the one before it: theme lookup, terrain mesh + collider,
    /// height map, backdrop (which dresses the ground the terrain just defined), placeholder floor.
    ///
    /// With a layout: the terrain mesh and its trimesh collider are built under this node and the
    /// placeholder floor is hidden. Without one: the flat board — the checker plane is sized to
    /// <paramref name="width"/> x <paramref name="height"/> and centred, the height map is the
    /// all-zeros null object, and the backdrop gets the neutral default theme.
    /// </summary>
    /// <param name="layout">Generated map to render, or null for the flat placeholder board.</param>
    /// <param name="biomeId">Biome whose map + backdrop themes dress the board. Unknown ids fall
    /// back to the default theme with a warning; ignored on a flat board.</param>
    /// <param name="width">Board width in tiles.</param>
    /// <param name="height">Board height in tiles.</param>
    /// <param name="halo">The board's authored halo, or null to let the biome synthesize one.</param>
    public void Build(MapLayout? layout, string? biomeId, int width, int height, HaloPlan? halo = null) =>
        new StagedWork(BuildSteps(layout, biomeId, width, height, halo)).Finish();

    /// <summary><see cref="Build"/> in steps, for a host that spreads it over frames. The wall cutaway,
    /// the vertices and the ground painting run on background threads.</summary>
    public IEnumerable<Func<bool>?> BuildSteps(MapLayout? layout, string? biomeId, int width, int height, HaloPlan? halo = null)
    {
        Clear();

        // A biome with no theme is a content bug, not a reason to lose the scene — say so loudly and
        // dress the map in the fallback palette. The resolved id also dresses the backdrop, so the
        // halo the skirt style grows and the ground it runs out onto are always the same biome's.
        string id = biomeId ?? MapThemes.Forest.BiomeId;
        // First, so halo scenery below can take the look's shading.
        ApplyLook(layout == null ? null : layout.RoomId != null && Looks.ContainsKey(layout.RoomId) ? layout.RoomId : id, width, height);
        yield return null;

        if (layout != null)
        {
            if (!MapThemes.TryGet(id, out var theme))
                GD.PushWarning($"[TerrainStage] No map theme for biome '{id}'; using '{theme.BiomeId}'.");

            // The rendered layout is the board plus a halo of synthesized terrain, translated back
            // so the BOARD's tile (0,0) still sits on the world origin: gameplay, camera and input
            // all keep board coordinates and never learn the halo exists.
            var backdrop = BackdropThemes.Get(id);
            int wallHeight = WallHeightFor(id);
            var skirt = Neighbours is { } joined
                ? FieldSkirt.Build(layout, joined, wallHeight)
                : SkirtLayout.Build(layout, RoomBackdrops.SkirtFor(backdrop.Skirt, layout.RoomId), wallHeight, halo);

            // A tree biome's Wall tiles become tree spots on the RENDER copy before the mesh is
            // built: the ground flattens, the crate-shaped block disappears, and a billboard tree
            // stands there instead. The gameplay layout keeps its Wall role untouched — the tile
            // still blocks movement and sight.
            var boardRect = new TileRect(skirt.Margin, skirt.Margin, layout.Width, layout.Height);
            var walked = skirt.OpenLand ? new TileRect(0, 0, skirt.Layout.Width, skirt.Layout.Height) : boardRect;
            var treeWallSpots = backdrop.WallsAreTrees
                ? TreeWalls.Convert(skirt.Layout, boardRect, FieldDressing ? walked : null, wallHeight, backdrop.ClosedGround)
                : new List<(int X, int Y)>();
            if (_look != null)
            {
                treeWallSpots.RemoveAll(t => _look.StandsAt(t.X - skirt.Margin, t.Y - skirt.Margin));
                skirt = skirt with { Trees = skirt.Trees.Where(t => !_look.StaysClear(t.X - skirt.Margin, t.Y - skirt.Margin)).ToList() };
            }

            bool openField = FieldDressing && backdrop.WallsAreTrees;
            var origin = new Vector2(-skirt.Margin, -skirt.Margin);
            // Board y runs along world z.
            var (fx, fy) = halo?.Flow ?? default;
            var flow = new Vector2(fx, fy);

            var options = new TerrainMeshOptions
            {
                WorldOrigin = origin,
                BakeOrigin = origin + WorldXZ,
                GridLineRect = openField ? default(TileRect) : boardRect,
                SlopedShores = openField,
                WaterFlow = flow * (_look?.WaterFlowSpeed ?? 0f),
                SludgeFlow = flow * (_look?.SludgeFlowSpeed ?? 0f),
                Field = FieldDressing,
            };
            _options = options;
            var surfaces = EffectiveSurfaceGrid.Build(skirt.Layout);
            if (openField) ShorePass.PaintBed(skirt.Layout, surfaces);
            var ground = GroundSheet.Paints(theme) ? new GroundSheet(skirt.Layout, theme, surfaces) : null;
            var (cutting, shaping) = (Task.Run(CutWalls(skirt, wallHeight, boardRect, backdrop)),
                Task.Run(() => TerrainMeshBuilder.Shape(skirt.Layout, theme, options)));
            var picking = cutting.ContinueWith(cut => cut.Result == null ? null
                : TerrainMeshBuilder.Shape(cut.Result.PickLayout(skirt.Layout), theme, options).Collision.ToTriangles(), TaskScheduler.Default);
            GroundTextureBaker.LoadShader();
            yield return null;
            foreach (string _ in ground?.LoadSheets() ?? Enumerable.Empty<string>()) yield return null;
            var painting = Task.Run(() => ground?.Paint());
            yield return StagedWork.Until(Task.WhenAll(shaping, picking, painting));

            painting.GetAwaiter().GetResult();
            var shape = shaping.GetAwaiter().GetResult();
            var cutaway = cutting.GetAwaiter().GetResult();
            var collision = picking.GetAwaiter().GetResult() ?? shape.Collision.ToTriangles();
            yield return null;
            _mapView = new MapView3D { Name = MapViewName, GroundCasts = GroundCasts };
            AddChild(_mapView);
            foreach (var step in _mapView.BuildSteps(shape, ground, options, collision)) yield return step;
            yield return null;
            if (cutaway != null)
                foreach (var step in ApplyCutaway(cutaway, origin, theme, backdrop)) yield return step;
            yield return null;

            Layout = layout;
            Skirt = skirt;
            UnitMetres = theme.HeightScale;
            HeightMap = new TerrainHeightMap(Walked ?? layout, theme.HeightScale);
            _skirtHeights = new TerrainHeightMap(skirt.Layout, theme.HeightScale);

            _fader ??= AddFader();
            var woods = _look is { HaloTreeScenes.Length: > 0 } l ? new TreeMix(l.HaloTreeScenes, l.HaloTreeWeights, l.HaloTreeMinRings)
                : new TreeMix(HaloTreeScenes, HaloTreeWeights, HaloTreeMinRings);
            if (CutsTrees && backdrop.WallsAreTrees) _fader.Cut.Fit(skirt, layout, _skirtHeights, origin + WorldXZ, IsInsideTree() ? GlobalPosition.Y : Position.Y);
            else _fader.Cut.Off();
            if (skirt.OpenLand) StartWoods(skirt.Margin);
            _trees = TreeScatter.Build(
                skirt, _skirtHeights, theme.HeightScale, _fader,
                woods,
                _look is { BoardTreeScenes.Length: > 0 } b ? new TreeMix(b.BoardTreeScenes, Array.Empty<float>(), Array.Empty<float>())
                    : new TreeMix(BoardTreeScenes, BoardTreeWeights, Array.Empty<float>()),
                treeWallSpots,
                skirt.OpenLand ? WoodShade : _look == null ? null : ring => _look.HaloShade(ring), _woods);
            if (_trees != null) AddChild(_trees);
            if (skirt.OpenLand) RaiseHills(skirt, woods);
            foreach (var tree in _look?.OwnTrees ?? Array.Empty<Props.TreeProp>()) _fader.TrackPlaced(tree);

            _look?.LightForLantern(TorchMode == TorchMode.RulesOnly || RoomBackdrops.IsSewerRoom(id, layout.RoomId));
            yield return null;
            var dressing = new DressingContext(layout, skirt, _skirtHeights, theme.HeightScale,
                cutaway != null ? _cutaway : null, FieldDressing, FieldTorches, FieldAuthoredRooms,
                FieldClimbs, FieldProps, FieldBasins, TorchMode);
            foreach (var step in _look?.DressSteps(dressing) ?? Enumerable.Empty<Func<bool>?>()) yield return step;
            yield return null;
        }

        ApplyBackdrop(layout != null ? id : null, width, height);
        ApplyFloor(width, height);
    }


    /// <summary>Hide the trees that cover any of <paramref name="units"/> from the camera, or none again with null.</summary>
    public void ClearSight(IReadOnlyList<Vector3>? units)
    {
        _fader?.ClearSight(units);
        KeepClearOfWoods(units);
    }

    /// <summary>On a walked field, fade the trees that hide <paramref name="box"/> (world space) instead of those that hide the whole ground.</summary>
    public void KeepInView(Aabb box)
    {
        _fader?.Retarget(box, FieldGhostAlpha);
        _woods?.KeepInView(box);
    }

    /// <summary>In the open, cut trees cleanly off every square someone can stand on (<see cref="TreeCut"/>). Off, they thin to
    /// a ghost. Set before the build.</summary>
    [Export] public bool CutsTrees { get; set; }

    /// <summary>The feet of everyone the cut trees must leave in sight, each frame.</summary>
    public void SetTreeFigures(IEnumerable<Vector3> feet) => _fader?.Cut.SetFigures(feet);

    /// <summary>On a walked field with <see cref="CutsTrees"/>, cut only what covers the ground within <paramref name="radius"/>
    /// metres of <paramref name="centre"/>. False without the cut.</summary>
    public bool KeepRoundInView(Vector3 centre, float radius)
    {
        if (_fader is not { Cut: { On: true } cut }) return false;
        cut.Round(centre, radius);
        return true;
    }

    /// <summary>Alpha a tree keeps where it hides the party on a walked field. Several trees often stand in one line.</summary>
    [Export] public float FieldGhostAlpha { get; set; } = 0.06f;

    /// <summary>The wall cutaway of a build, ready to run on any thread; null for a biome with none.</summary>
    private Func<CutawayMap?> CutWalls(SkirtResult skirt, int wallHeight, TileRect board, BackdropThemeDefinition backdrop)
    {
        if (!backdrop.Cutaway) return () => null;
        var mass = FieldMass(skirt);
        var (reveal, front, bay) = FieldDressing ? (FieldMinRevealDepth, FieldCutFrontDepth, FieldBayWidth) : (1, int.MaxValue, 1);
        bool open = OpenRoomCut;
        return () => CutawayMap.Build(skirt.Layout, wallHeight, board, stubOnly: mass,
            minRevealDepth: reveal, maxFrontDepth: front, maxBayWidth: bay, blocksArePillars: open);
    }

    /// <summary>On a field build, the masonry the cut takes only down to its stub, never away, in skirt
    /// tiles: every wall, painted, filled between rooms or in the halo. Near the camera thick blocks
    /// read as low rock shelves and never hide the party; away from it they stand. Null on a battle
    /// board, whose deep masonry drops away.</summary>
    private HashSet<(int X, int Y)>? FieldMass(SkirtResult skirt)
    {
        if (!FieldDressing) return null;
        var mass = new HashSet<(int X, int Y)>();
        var layout = skirt.Layout;
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
                if (layout.GetTile(x, y) == TileRole.Wall) mass.Add((x, y));
        return mass;
    }

    /// <summary>
    /// Drop the built terrain and go back to the flat placeholder board. Idempotent and safe before
    /// the first build. The backdrop node stays — Apply is idempotent and rebuilds its own scenery,
    /// so keeping it is what stops a rebuild from stacking backdrops.
    /// </summary>
    public void Clear()
    {
        if (_mapView != null)
        {
            // Clear first, then free the node: the meshes and the collider go away in the same order
            // a rebuild would replace them.
            _mapView.Clear();
            RemoveChild(_mapView);
            _mapView.QueueFree();
            _mapView = null;
        }

        if (_trees != null)
        {
            RemoveChild(_trees);
            _trees.QueueFree();
            _trees = null;
        }
        ClearWoods();
        _fader?.Configure(default);
        _cutaway?.Clear();
        _look?.Undress();

        Layout = null;
        Skirt = null;
        HeightMap = TerrainHeightMap.Flat;
        _skirtHeights = TerrainHeightMap.Flat;
        if (_floor != null) _floor.Visible = true;
    }

}
