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
/// rule would cut it, a pillar drops whole. A camera turn changes each
/// wall at most once (TerrainCutaway.Turns.cs). All of that is the whole-tile rule. With <see cref="OpenRoom"/> on,
/// the shaders cut per pixel instead (TerrainCutaway.OpenRoom.cs). <see cref="TerrainStage"/> configures it per build.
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
    /// its walls, so a wall does not rise between two piers the figure passes.</summary>
    [Export] public float RevealHoldSeconds { get; set; } = 0.6f;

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

    /// <summary>Tracked nodes that hide only while their wall is cut to sunken floor.</summary>
    private readonly HashSet<Node3D> _overSunk = new();
    private readonly List<MeshInstance3D> _meshes = new();
    private HashSet<(int X, int Y)> _occupied = new(), _nextOccupied = new();
    private readonly List<Vector3> _figures = new();

    /// <summary>Open sections (<see cref="CutawayMap.SectionOf"/>) by the time their hold runs out.</summary>
    private readonly Dictionary<int, double> _openUntil = new();

    /// <summary>The tiles drawn at their stub this frame beyond the static cut: the open sections
    /// and the pillars units stand behind.</summary>
    private HashSet<(int X, int Y)> _revealed = new();
    private CutawayMap? _map;
    private Material? _capMaterial, _voidMaterial, _wallMaterial;
    private Image? _image;
    private ImageTexture? _texture;
    private Vector2 _origin;
    private int _view = -1;
    private float _heightScale;

    /// <summary>Seconds the cut has run, for the reveal hold.</summary>
    private double _clock;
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

    /// <summary>Draw <paramref name="map"/>, the map in force rebuilt with other stubs
    /// (<see cref="CutawayMap.WithFlood"/>), its meshes with it.</summary>
    public void Redraw(CutawayMap map)
    {
        if (_map == null) return;
        FreeMeshes();
        Draw(map);
        Reapply();
    }

    /// <summary>Draw <paramref name="map"/>, a copy of the map in force that cuts for other floor
    /// (<see cref="CutawayMap.WithFloorInView"/>), until the next <see cref="Configure"/>.</summary>
    /// <param name="atOnce">The open room is there at once, with no wave: the party has just been put there.</param>
    public void Show(CutawayMap map, bool atOnce = false)
    {
        if (_map == null) return;
        _map = map;
        if (_openRoom)
        {
            Want(atOnce);
            return;
        }
        ForgetWholeWalls();
        Reapply();
    }

    /// <summary>Apply a new map in the view the camera has or turns to. Sections a figure holds open stay open.</summary>
    private void Reapply() => Apply(!_held && ViewNow() is { } view ? view : Mathf.Max(_view, 0));

    private void Draw(CutawayMap map)
    {
        DrawMap(map);
        CapTiles = AddLayer("CutawayCaps", map, _origin, _capMaterial, deep: false, y => y * _heightScale);
        AddLayer("CutawayVoid", map, _origin, _voidMaterial, deep: true, y => y * _heightScale - VoidDrop);
        AddSeams(map, _origin, _heightScale, _wallMaterial);
    }

    /// <summary>Take a new map, every wall standing, and write its world rect; the meshes stay.</summary>
    private void DrawMap(CutawayMap map)
    {
        _map = map;
        _revealed.Clear();
        _openUntil.Clear();
        StandAll(map);
        WriteRect();
        BuildOpen(map);
    }

    /// <summary>Switch the cut off and forget the tracked props.</summary>
    public void Clear()
    {
        _map = null;
        _image = null;
        _texture = null;
        _view = -1;
        _kept = null;
        _held = _frozen = false;
        _tracked.Clear();
        _overSunk.Clear();
        _occupied.Clear();
        _figures.Clear();
        _openUntil.Clear();
        _revealed.Clear();
        _openings.Clear();
        _dug.Clear();
        _roofed.Clear();
        _arches.Clear();
        _near.Clear();
        _bays.Clear();
        _partyTiles.Clear();
        _shut.Clear();
        Beyond = System.Array.Empty<(int X, int Y)>();
        _fades.Clear();
        _holes.Clear();
        _open = System.Array.Empty<float>();
        _fresh = true;
        CapTiles = 0;
        FreeMeshes();
        WriteState(Vector4.Zero);
    }

    /// <summary>The value last written to <see cref="StateGlobal"/>: the camera's side
    /// along x and z (-1 or 1) in x and y, enabled in w.</summary>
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

    /// <summary>Hide <paramref name="node"/> whenever any of <paramref name="tiles"/> is down.</summary>
    public void Track(Node3D node, IEnumerable<(int X, int Y)> tiles, bool keepLights = false)
    {
        var own = tiles.ToArray();
        _tracked.Add((node, own, keepLights));
        if (_map != null && _view >= 0 && !_openRoom) SetCut(node, keepLights, Hides(node, own));
    }

    /// <summary>Hide <paramref name="node"/> while layout tile (<paramref name="x"/>, <paramref name="y"/>) is
    /// cut down to sunken floor (<see cref="CutawayMap.IsSunk"/>). Over any other stub it stays.</summary>
    public void TrackOverSunk(Node3D node, int x, int y)
    {
        _overSunk.Add(node);
        Track(node, x, y);
    }

    /// <summary>Hide an arch over <paramref name="mouth"/> whenever one of its <paramref name="jambs"/> is down. In the open
    /// room its own shader cuts it, like the walls it springs from.</summary>
    public void TrackArch(Node3D arch, IReadOnlyList<(int X, int Y)> mouth, IReadOnlyList<(int X, int Y)> jambs)
    {
        if (_map == null || jambs.Count == 0) return;
        _arches.Add(arch);
        Track(arch, jambs);
        Roof(mouth, jambs.Min(j => _map.StubTop(j.X, j.Y)) * _heightScale);
    }

    private readonly HashSet<Node3D> _arches = new();

    private bool Hides(Node3D node, (int X, int Y)[] tiles)
        => AnyDown(tiles) && (!_overSunk.Contains(node) || System.Array.Exists(tiles, t => _map!.IsSunk(t.X, t.Y)));

    /// <summary>False while a wall a tracked prop hangs on is cut; true for anything untracked.</summary>
    public bool IsShown(Node3D node)
    {
        if (_map == null || _view < 0) return true;
        if (_openRoom) return !_fades.TryGetValue(node, out var fade) || !fade.Gone;
        foreach (var (tracked, tiles, _) in _tracked)
            if (tracked == node) return !Hides(node, tiles);
        return true;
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
        _nextOccupied.Clear();
        foreach (var (x, y) in boardTiles)
            _nextOccupied.Add((x - Mathf.RoundToInt(_origin.X), y - Mathf.RoundToInt(_origin.Y)));
        if (_nextOccupied.SetEquals(_occupied)) return;
        (_occupied, _nextOccupied) = (_nextOccupied, _occupied);
        _occupiedChanged = true;
    }

    /// <summary>The figures the cut keeps in view, world positions of their feet: every frame, the
    /// section of any wall that stands between one of them and the camera drops to its stub at
    /// once, and stands again <see cref="RevealHoldSeconds"/> after the last line left it.
    /// The field gives its party.</summary>
    /// <param name="party">How many of the first ones are the party: the floor round each is in view, whichever room it is in.</param>
    public void SetFigures(IEnumerable<Vector3> feet, int party = 0)
    {
        _party = party;
        _figures.Clear();
        _figures.AddRange(feet);
    }

    /// <summary>The tiles taken down beyond the static cut: pillars with a
    /// unit behind them and the sections open for a figure.</summary>
    public IReadOnlyCollection<(int X, int Y)> Revealed => _revealed;

    /// <summary>True while layout tile (x, y) is down: the map cuts it in the
    /// camera's view, or a reveal does. In the open room, while the middle of its top is cut away.</summary>
    public bool CutsNow(int x, int y)
        => _map != null && _view >= 0 && x >= 0 && y >= 0 && x < _map.Width && y < _map.Height
            && (_openRoom ? TopIsCut(x, y) : _down[y * _map.Width + x]);

    /// <summary>The height, local metres, layout tile (x, y) is drawn up to this frame while it is
    /// down: its stub top, or its foot where it drops away. Null while it stands at full height.</summary>
    public float? LimitNow(int x, int y)
        => CutsNow(x, y) ? _map!.StubTop(x, y) * _heightScale : null;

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

    /// <summary>Hold the cut the camera has now, sections open for a figure included, while the camera
    /// flies off and comes back to this pose, or follow the camera again. A new map still shows.</summary>
    public void HoldView(bool hold)
    {
        if (hold == _frozen) return;
        if (hold && _map != null) Apply(ViewNow() ?? Mathf.Max(_view, 0));
        _held = _frozen = hold;
    }

    private bool _frozen;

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

    /// <summary>Runs after the camera and the party have moved.</summary>
    public override void _Ready() => ProcessPriority = 100;

    public override void _Process(double delta)
    {
        if (_map == null) return;
        if (IsInsideTree() && (WorldRect.X != _origin.X + GlobalPosition.X || WorldRect.Y != _origin.Y + GlobalPosition.Z))
            WriteRect();
        _clock += delta;
        if (!_held && ViewNow() is { } view && view != _view) Apply(view);
        else if (!_openRoom && (EndKeep() || _occupiedChanged || _figures.Count > 0 || _openUntil.Count > 0)) Reveal();
        if (_openRoom) StepOpen((float)delta);
    }

    public override void _ExitTree() => Clear();

    /// <summary>The view the camera has, or the one it is turning to: a turn moves each wall once.</summary>
    private int? ViewNow()
    {
        var camera = GetViewport()?.GetCamera3D();
        if (camera == null) return null;
        var toward = camera.GlobalBasis.Z.Rotated(Vector3.Up, TurnLeft(camera));
        return ViewFor(new Vector2(toward.X, toward.Z).Normalized(), _view);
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

    /// <summary>Let go of the walls that drop whole: their numbers hold for one view of one map. One that still
    /// hides a figure opens again in the same frame.</summary>
    private void ForgetWholeWalls()
    {
        if (_map == null) return;
        foreach (int section in _openUntil.Keys.Where(s => s >= _map.FirstWholeWall).ToList()) _openUntil.Remove(section);
    }

    private void Apply(int view)
    {
        if (_openRoom)
        {
            // Only the mist and the backs of openings still go by the view.
            bool turned = view != _view;
            _view = view;
            WriteState(SideOf(view) with { Z = _holes.Count, W = 2f });
            if (!turned || _openings.Count == 0) return;
            DigForView();
            WriteTiles();
            Want();
            return;
        }
        if (view != _view)
        {
            KeepForTurn();
            ForgetWholeWalls();
        }
        _view = view;
        WriteState(SideOf(view));
        DigForView();
        if (_map == null) return;
        Reveal();
    }

    private static Vector4 SideOf(int view)
    {
        int quadrant = CutawayMap.QuadrantOf(view);
        return new Vector4((quadrant & 1) != 0 ? -1f : 1f, (quadrant & 2) != 0 ? -1f : 1f, 0f, 1f);
    }

    /// <summary>Find which tiles are wanted down: those the map cuts in this view, the pillars units
    /// stand behind and every tile of each open section. A section opens the frame a figure's sight
    /// line crosses one of its walls below the top, stays open while a line crosses or grazes one
    /// within the hold, and closes after.</summary>
    private void Reveal()
    {
        _occupiedChanged = false;
        if (_map == null) return;
        if (_frozen)
        {
            DrawTiles();
            return;
        }
        var down = _map.PillarsInFront(_occupied, CutawayMap.QuadrantOf(_view));
        foreach (var (x, y, grazed) in Hidden(_view, _dug.Count == 0 ? down : down.Concat(_dug.Where(d => d.Value < Standing).Select(d => d.Key)).ToHashSet()))
        {
            int section = _map.SectionOf(x, y, _view);
            if (!grazed || _openUntil.ContainsKey(section)) _openUntil[section] = _clock + RevealHoldSeconds;
        }
        foreach (var (section, until) in _openUntil.ToList())
        {
            if (until < _clock) _openUntil.Remove(section);
            else down.UnionWith(_map.SectionTiles(section, _view));
        }
        _map.AddLeftovers(down, _view);
        down.RemoveWhere(tile => _map.IsCutFrom(tile.X, tile.Y, _view));
        _revealed = down;
        DrawTiles();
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
        foreach (var (seenFrom, passing) in Eyes(camera))
        {
            var eye = Local(seenFrom);
            foreach (var feet in Seen())
            {
                var toCamera = (seenFrom - feet) with { Y = 0f };
                var side = toCamera.LengthSquared() > Mathf.Epsilon ? toCamera.Normalized().Cross(Vector3.Up) * FigureHalfWidth : Vector3.Zero;
                foreach (float height in FigureHeights)
                    foreach (float across in Across)
                        foreach (var hit in _map.Blockers(Local(feet + Vector3.Up * height + side * across), eye, _heightScale, view,
                                     RevealReach, RevealClearance, open))
                            // A wall the turn ends up looking along stands: dropping it for a camera on its way past would raise it again at once.
                            if (_kept?[hit.Y * _map.Width + hit.X] != true && !(passing && _map.IsSideWall(hit.X, hit.Y, view))) yield return hit;
            }
        }
    }

    private static readonly float[] Across = { -1f, 0f, 1f };
}
