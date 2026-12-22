using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Terrain;

/// <summary>
/// Applies a <see cref="CutawayMap"/> to the drawn terrain. It writes the map into the shader
/// globals the terrain shaders read (cutaway.gdshaderinc), tracks the camera's view every
/// frame (or holds the one a cutscene shot gives it), draws a stone cap on every stub it may cut and a dark floor under the masonry that drops
/// away, and hides the wall props (torches, pipes) that hang on a wall while that wall is cut. A
/// prop tracked with its lights kept (a torch) hides only its visuals, so its light still falls on
/// the floor while its wall is away. Besides the static cut it drops, frame by frame, a pillar a
/// unit stands behind (<see cref="SetOccupied"/>) and the section of wall that hides a figure from
/// the camera (<see cref="SetFigures"/>, a field's party): a bay opens whole, the way the static
/// rule would cut it, a pillar drops whole. <see cref="TerrainStage"/> configures it per build.
/// </summary>
[Tool]
public partial class TerrainCutaway : Node3D
{
    public const string MapGlobal = "cutaway_map";
    public const string RectGlobal = "cutaway_rect";
    public const string StateGlobal = "cutaway_state";

    /// <summary>The dark floor sits this far under a dropped tile's foot, metres, clear of the
    /// faces that end there.</summary>
    private const float VoidDrop = 0.02f;

    /// <summary>Tiles on the ground a figure's sight line is followed toward the camera for.</summary>
    [Export] public float RevealReach { get; set; } = 6f;

    /// <summary>Seconds an open section stays down after a figure's sight line last crossed one of
    /// its walls, so a line that grazes a wall edge while the figure walks does not flicker it.</summary>
    [Export] public float RevealHoldSeconds { get; set; } = 0.3f;

    /// <summary>Metres a sight line may clear a wall's top by and still keep an open section open.
    /// A standing section needs a line below the top to drop, so the drop and the rise sit apart
    /// and a figure walking along the edge of a wall's shadow does not flicker it.</summary>
    [Export] public float RevealClearance { get; set; } = 0.25f;

    /// <summary>Heights above a figure's feet, metres, its sight lines start from: shins, waist and head.</summary>
    [Export] public float[] FigureHeights { get; set; } = { 0.25f, 0.8f, 1.4f };

    /// <summary>Metres either side of a figure's centre, across the view, its sight lines also start
    /// from: a sprite's shoulders. A line from the centre alone can run along a tile corner and miss
    /// the wall that hides half the sprite.</summary>
    [Export] public float FigureHalfWidth { get; set; } = 0.3f;

    private readonly List<(Node3D Node, (int X, int Y)[] Tiles, bool KeepLights)> _tracked = new();
    private readonly List<MeshInstance3D> _meshes = new();
    private readonly HashSet<(int X, int Y)> _occupied = new();
    private readonly List<Vector3> _figures = new();

    /// <summary>Open sections (<see cref="CutawayMap.SectionOf"/>) by the time their hold runs out.</summary>
    private readonly Dictionary<int, double> _openUntil = new();

    /// <summary>The tiles drawn at their stub this frame beyond the static cut: the open sections
    /// and the pillars units stand behind.</summary>
    private readonly HashSet<(int X, int Y)> _down = new();
    private CutawayMap? _map;
    private Material? _capMaterial, _voidMaterial, _wallMaterial;
    private Image? _image;
    private ImageTexture? _texture;
    private Vector2 _origin;
    private int _view = -1;
    private float _heightScale;
    private bool _occupiedChanged, _held;

    /// <summary>The map in force, or null while the cut is off.</summary>
    public CutawayMap? Map => _map;

    /// <summary>The value last written to <see cref="RectGlobal"/>: world x, z of the map's tile
    /// (0, 0), then its width and height in tiles.</summary>
    public Vector4 WorldRect { get; private set; }

    /// <summary>The camera quadrant the cut was last drawn for, or -1 before the first frame.</summary>
    public int CameraQuadrant => _view < 0 ? -1 : CutawayMap.QuadrantOf(_view);

    /// <summary>The view (<see cref="CutawayMap.View"/>) the cut was last drawn for, or -1 before the first frame.</summary>
    public int CameraView => _view;

    /// <summary>Tiles with a stub cap built: every tile the camera or a reveal can take down to a stub.</summary>
    public int CapTiles { get; private set; }

    /// <summary>Switch the cut on for a built layout. <paramref name="origin"/> is the world XZ of
    /// the layout's tile (0, 0). <paramref name="capMaterial"/> draws the stub tops,
    /// <paramref name="voidMaterial"/> the floor under dropped masonry.</summary>
    public void Configure(CutawayMap map, Vector2 origin, float heightScale, Material? capMaterial, Material? voidMaterial,
        Material? wallMaterial)
    {
        Clear();
        _origin = origin;
        _heightScale = heightScale;
        _capMaterial = capMaterial;
        _voidMaterial = voidMaterial;
        _wallMaterial = wallMaterial;
        Draw(map);
        Apply(ViewNow() ?? 0);
    }

    /// <summary>Rebuild the map in force with each tile of <paramref name="quadrantsByTile"/> left
    /// standing in the quadrants its bits name (<see cref="CutawayMap.WithStanding"/>). Tracked
    /// props and the held view carry over.</summary>
    public void KeepStanding(IReadOnlyDictionary<(int X, int Y), int> quadrantsByTile)
    {
        if (_map == null) return;
        FreeMeshes();
        Draw(_map.WithStanding(quadrantsByTile));
        Reapply();
    }

    /// <summary>Cut walls only for the open floor in <paramref name="tiles"/> (layout tiles), or for
    /// all floor when null (<see cref="CutawayMap.WithFloorInView"/>). The next
    /// <see cref="Configure"/> goes back to all floor.</summary>
    public void ShowFloor(IReadOnlySet<(int X, int Y)>? tiles)
    {
        if (_map == null) return;
        DrawMap(_map.WithFloorInView(tiles));
        Reapply();
    }

    /// <summary>Apply a new map in the view in force, with every reveal found again.</summary>
    private void Reapply()
    {
        _down.Clear();
        _openUntil.Clear();
        Apply(_view >= 0 ? _view : ViewNow() ?? 0);
    }

    private void Draw(CutawayMap map)
    {
        DrawMap(map);
        AddLayer("CutawayCaps", map, _origin, _capMaterial, deep: false, y => y * _heightScale);
        AddLayer("CutawayVoid", map, _origin, _voidMaterial, deep: true, y => y * _heightScale - VoidDrop);
        AddSeams(map, _origin, _heightScale, _wallMaterial);
    }

    /// <summary>Write the map's texels and world rect; the meshes stay.</summary>
    private void DrawMap(CutawayMap map)
    {
        _map = map;
        _image = Image.CreateEmpty(map.Width, map.Height, false, Image.Format.Rgf);
        for (int y = 0; y < map.Height; y++)
            for (int x = 0; x < map.Width; x++)
                _image.SetPixel(x, y, new Color(map.Mask(x, y), map.StubTop(x, y) * _heightScale, 0f));
        _texture = ImageTexture.CreateFromImage(_image);
        RenderingServer.GlobalShaderParameterSet(MapGlobal, _texture);
        WriteRect();
    }

    /// <summary>Switch the cut off and forget the tracked props.</summary>
    public void Clear()
    {
        _map = null;
        _image = null;
        _texture = null;
        _view = -1;
        _held = false;
        _tracked.Clear();
        _occupied.Clear();
        _figures.Clear();
        _openUntil.Clear();
        _down.Clear();
        CapTiles = 0;
        FreeMeshes();
        WriteState(Vector4.Zero);
    }

    /// <summary>The value last written to <see cref="StateGlobal"/>: view in x, enabled in w.</summary>
    public Vector4 State { get; private set; }

    private void WriteState(Vector4 state)
    {
        State = state;
        RenderingServer.GlobalShaderParameterSet(StateGlobal, state);
    }

    /// <summary>Hide <paramref name="node"/> whenever layout tile (<paramref name="x"/>,
    /// <paramref name="y"/>) is cut. With <paramref name="keepLights"/> the node stays and only its
    /// children other than lights hide.</summary>
    public void Track(Node3D node, int x, int y, bool keepLights = false) => Track(node, new[] { (x, y) }, keepLights);

    /// <summary>Hide <paramref name="node"/> whenever any of <paramref name="tiles"/> is cut.</summary>
    public void Track(Node3D node, IEnumerable<(int X, int Y)> tiles, bool keepLights = false)
    {
        var own = tiles.ToArray();
        _tracked.Add((node, own, keepLights));
        if (_map != null && _view >= 0) SetCut(node, keepLights, AnyCut(own, _view));
    }

    /// <summary>False while a wall a tracked prop hangs on is cut; true for anything untracked.</summary>
    public bool IsShown(Node3D node)
    {
        if (_map == null || _view < 0) return true;
        foreach (var (tracked, tiles, _) in _tracked)
            if (tracked == node) return !AnyCut(tiles, _view);
        return true;
    }

    private bool AnyCut((int X, int Y)[] tiles, int view)
    {
        foreach (var (x, y) in tiles)
            if (_map!.IsCutFrom(x, y, view)) return true;
        return false;
    }

    private static void SetCut(Node3D node, bool keepLights, bool cut)
    {
        if (!keepLights)
        {
            node.Visible = !cut;
            return;
        }
        foreach (var child in node.GetChildren())
            if (child is Node3D part && part is not Light3D) part.Visible = !cut;
    }

    /// <summary>The board tiles units stand on now. A pillar on the camera side of one drops to its
    /// stub until the unit moves on.</summary>
    public void SetOccupied(IEnumerable<(int X, int Y)> boardTiles)
    {
        var next = new HashSet<(int X, int Y)>();
        foreach (var (x, y) in boardTiles)
            next.Add((x - Mathf.RoundToInt(_origin.X), y - Mathf.RoundToInt(_origin.Y)));
        if (next.SetEquals(_occupied)) return;
        _occupied.Clear();
        _occupied.UnionWith(next);
        _occupiedChanged = true;
    }

    /// <summary>The figures the cut keeps in view, world positions of their feet: every frame, the
    /// section of any wall that stands between one of them and the camera drops to its stub at
    /// once, and stands again at once <see cref="RevealHoldSeconds"/> after the last line left it.
    /// The field gives its party.</summary>
    public void SetFigures(IEnumerable<Vector3> feet)
    {
        _figures.Clear();
        _figures.AddRange(feet);
    }

    /// <summary>The tiles drawn at their stub beyond the static cut this frame: pillars with a
    /// unit behind them and the sections open for a figure.</summary>
    public IReadOnlyCollection<(int X, int Y)> Revealed => _down;

    /// <summary>True while layout tile (x, y) is drawn below its top this frame, by the map in the
    /// camera's view or by a reveal: the same test the shader makes on the texel.</summary>
    public bool CutsNow(int x, int y)
        => _map != null && _view >= 0 && (_map.IsCutFrom(x, y, _view) || _down.Contains((x, y)));

    /// <summary>The height, local metres, layout tile (x, y) is drawn up to this frame while the cut
    /// takes it down: its stub top, or its foot where it drops away. Null while it stands at full
    /// height.</summary>
    public float? LimitNow(int x, int y)
    {
        if (_map == null || _view < 0 || x < 0 || y < 0 || x >= _map.Width || y >= _map.Height) return null;
        return _map.IsCutFrom(x, y, _view) || _down.Contains((x, y)) ? _map.StubTop(x, y) * _heightScale : null;
    }

    /// <summary>World height a board tile's masonry is drawn up to while the cut takes it down this
    /// frame (its stub top, or its foot where it drops away), or null while it stands at full height.</summary>
    public float? CutTopY(int boardX, int boardY) =>
        LimitNow(boardX - Mathf.RoundToInt(_origin.X), boardY - Mathf.RoundToInt(_origin.Y));

    /// <summary>Draw the cut for a camera on the <paramref name="toward"/> side of its subject (a
    /// floor-plane direction, x and z) and stop following the current camera. A cutscene calls this
    /// as each shot starts, with the shot's end pose, so the cut holds through the blend.</summary>
    public void Hold(Vector2 toward)
    {
        if (_map == null) return;
        int view = ViewFor(toward.Normalized(), _held ? _view : -1);
        _held = true;
        if (view != _view) Apply(view);
    }

    /// <summary>Write the map's world rect. The shader reads world positions, while
    /// <see cref="_origin"/> is local to this node, so the node's own world position is added: a
    /// field segment's stage stands away from the world origin.</summary>
    private void WriteRect()
    {
        if (_map == null) return;
        var at = IsInsideTree() ? GlobalPosition : Position;
        WorldRect = new Vector4(_origin.X + at.X, _origin.Y + at.Z, _map.Width, _map.Height);
        RenderingServer.GlobalShaderParameterSet(RectGlobal, WorldRect);
    }

    public override void _Process(double delta)
    {
        if (_map == null) return;
        if (IsInsideTree() && (WorldRect.X != _origin.X + GlobalPosition.X || WorldRect.Y != _origin.Y + GlobalPosition.Z))
            WriteRect();
        if (!_held && ViewNow() is { } view && view != _view) Apply(view);
        else if (_occupiedChanged || _figures.Count > 0 || _openUntil.Count > 0) Reveal(_view);
    }

    public override void _ExitTree() => Clear();

    private int? ViewNow()
    {
        var camera = GetViewport()?.GetCamera3D();
        if (camera == null) return null;
        return ViewFor(new Vector2(camera.GlobalBasis.Z.X, camera.GlobalBasis.Z.Z).Normalized(), _view);
    }

    private static int ViewFor(Vector2 toward, int previous)
    {
        int quadrant = CutawayMap.Quadrant(toward.X, toward.Y);
        float degrees = Mathf.RadToDeg(Mathf.Atan2(Mathf.Abs(toward.X), Mathf.Abs(toward.Y)));
        int slant = CutawayMap.Slant(degrees);
        if (previous < 0) return CutawayMap.View(quadrant, slant);
        // Near an axis the camera keeps its side, and near the end of a slant its slant, so the cut
        // does not flicker while a turn or a drag passes the line.
        int before = CutawayMap.QuadrantOf(previous);
        if (Mathf.Abs(toward.X) < QuadrantHysteresis) quadrant = (quadrant & ~1) | (before & 1);
        if (Mathf.Abs(toward.Y) < QuadrantHysteresis) quadrant = (quadrant & ~2) | (before & 2);
        int kept = previous % CutawayMap.Slants;
        if (CutawayMap.Slant(degrees - SlantHysteresis) == kept || CutawayMap.Slant(degrees + SlantHysteresis) == kept) slant = kept;
        return CutawayMap.View(quadrant, slant);
    }

    /// <summary>Degrees past the end of a slant the camera turns before the cut takes the next one.
    /// Under <see cref="CutawayMap.SlantOverlap"/>, which the map's slants cover.</summary>
    private const float SlantHysteresis = 4f;

    /// <summary>How far past an axis, as the sine of the angle (about 5 degrees), the camera turns
    /// before the cut switches sides.</summary>
    private const float QuadrantHysteresis = 0.09f;

    private void Apply(int view)
    {
        _view = view;
        WriteState(new Vector4(view, 0f, 0f, 1f));
        if (_map == null) return;
        foreach (var (node, tiles, keepLights) in _tracked)
            if (IsInstanceValid(node)) SetCut(node, keepLights, AnyCut(tiles, view));
        Reveal(view);
    }

    /// <summary>Rewrite the texels of the tiles whose reveal changed. Wanted down are the pillars
    /// units stand behind and every tile of each open section: a section opens the frame a figure's
    /// sight line crosses one of its walls below the top, stays open while a line crosses or grazes
    /// one within the hold, and closes at once after. While a tile is down its texel carries every
    /// view bit and its stub height; one no longer wanted gets the map's own bits back. A tile
    /// the map already cuts in this view keeps the map's texel whatever the reveal wants.</summary>
    private void Reveal(int view)
    {
        _occupiedChanged = false;
        if (_map == null || _image == null || _texture == null) return;
        var down = _map.PillarsInFront(_occupied, view);
        double now = Time.GetTicksMsec() / 1000.0;
        foreach (var (x, y, grazed) in Hidden(view, down))
        {
            int section = _map.SectionOf(x, y, view);
            if (!grazed || _openUntil.ContainsKey(section)) _openUntil[section] = now + RevealHoldSeconds;
        }
        foreach (var (section, until) in _openUntil.ToList())
        {
            if (until < now) _openUntil.Remove(section);
            else down.UnionWith(_map.SectionTiles(section, view));
        }

        bool changed = false;
        foreach (var tile in down.Concat(_down).Distinct().ToList())
        {
            var (x, y) = tile;
            bool wanted = down.Contains(tile) && !_map.IsCutFrom(x, y, view);
            if (wanted == _down.Contains(tile)) continue;
            if (wanted)
            {
                _down.Add(tile);
                _image.SetPixel(x, y, new Color(AllViews, _map.StubTop(x, y) * _heightScale, 0f));
            }
            else
            {
                _down.Remove(tile);
                _image.SetPixel(x, y, new Color(_map.Mask(x, y), _map.StubTop(x, y) * _heightScale, 0f));
            }
            changed = true;
        }
        if (changed) _texture.Update(_image);
    }

    /// <summary>The walls that hide a figure from the camera this frame, in layout tiles, each with
    /// whether the line only grazed it (<see cref="RevealClearance"/>). Pillars in
    /// <paramref name="open"/> count as down; a wall an open section holds down does not, so its
    /// section stays open while it still blocks.</summary>
    private IEnumerable<(int X, int Y, bool Grazed)> Hidden(int view, IReadOnlySet<(int X, int Y)> open)
    {
        if (_map == null || _figures.Count == 0 || GetViewport()?.GetCamera3D() is not { } camera) yield break;
        var at = IsInsideTree() ? GlobalPosition : Position;
        (float X, float Y, float Z) Local(Vector3 world) => (world.X - at.X - _origin.X, world.Y - at.Y, world.Z - at.Z - _origin.Y);
        var eye = Local(camera.GlobalPosition);
        foreach (var feet in _figures)
        {
            var toCamera = (camera.GlobalPosition - feet) with { Y = 0f };
            var side = toCamera.LengthSquared() > Mathf.Epsilon ? toCamera.Normalized().Cross(Vector3.Up) * FigureHalfWidth : Vector3.Zero;
            foreach (float height in FigureHeights)
                foreach (float across in Across)
                    foreach (var hit in _map.Blockers(Local(feet + Vector3.Up * height + side * across), eye, _heightScale, view,
                                 RevealReach, RevealClearance, open))
                        yield return hit;
        }
    }

    private static readonly float[] Across = { -1f, 0f, 1f };

    /// <summary>The red channel with every view bit set.</summary>
    private const float AllViews = (1 << CutawayMap.Views) - 1;
}
