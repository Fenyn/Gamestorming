using System;
using System.Collections.Generic;
using System.Linq;
using PF2e.Grid;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// Which wall tiles of a rendered layout the camera cuts down, for each of the four camera
/// quadrants (the camera sits on the +x or -x side and the +z or -z side of what it looks at).
///
/// The rule follows wall faces. An outline wall (halo masonry, or a board wall joined to it) is cut
/// while the floor it bounds lies on its far side from the camera: open floor next to it, straight
/// or diagonally, away from the camera. So the camera-facing walls of a room or a passage come down
/// along their whole run, and the walls that face the camera stand along theirs. Masonry in front of
/// a cut wall (further toward the camera) is cut with it; on a field only where it would hide floor
/// from the camera's own side of the quadrant (CutawayMap.Views.cs). Where a cut tile meets a standing one the
/// standing wall gets a masonry end face (<see cref="Seams"/>). A cut wall
/// draws up to a stub <see cref="StubUnits"/> above its foot if it touches open floor, and drops away
/// entirely if it lies deeper in the masonry. Never cut by this rule: a free-standing wall inside
/// the board (on a field it drops whole, like a pillar, while it hides the party), and any wall lower than three quarters of the wall height above the floor beside it
/// (a pillar). A pillar drops to its stub only while a unit stands right behind it
/// (<see cref="PillarsInFront"/>). On a field the wall in front of a shallow bay (<see cref="FindBays"/>)
/// stands as well, and the floor of the bay does not count as floor for the rule. A field also names
/// the floor in view (<see cref="WithFloorInView"/>): a wall then comes down only for that floor, so
/// the wall between the party's room and another room behind it stands.
///
/// Whatever the rule leaves standing can still hide a figure the host names, and then it drops by
/// the same rule, in sections (<see cref="Blockers"/>, <see cref="SectionOf"/>,
/// <see cref="SectionTiles"/>): a bay whose wall hides a figure opens the way the rule would cut it
/// if the bay were ordinary floor, with the masonry in front; a pillar drops whole; any other tile
/// drops with the masonry in front of it. Tiles can be pinned standing in chosen quadrants (the
/// jambs of a culvert arch, <see cref="WithStanding"/>). Engine-free.
/// </summary>
public sealed partial class CutawayMap
{
    /// <summary>Height of a cut wall's stub above its foot, in corner units (0.375 m).</summary>
    public const int StubUnits = 3;

    /// <summary>Rings of masonry next to open floor that stay as a stub when cut. A cut tile
    /// further from any open floor drops away entirely, so the cut reads as a wall in section with
    /// darkness beyond it.</summary>
    public const int StubRings = 1;

    private readonly int[] _masks;
    private readonly int[] _stubTops;
    private readonly bool[] _deep;

    /// <summary>Outline walls of full height: the tiles the static rule may cut and the party may
    /// drop (<see cref="Blockers"/>).</summary>
    private readonly bool[] _cuttable;

    /// <summary>Low walls (pillars) by the pillar they belong to; -1 for any other tile.</summary>
    private readonly int[] _lowWall;

    /// <summary>Full-height tiles of a field's free-standing blocks: grouped and dropped like pillars.</summary>
    private readonly bool[] _block;
    private readonly List<List<(int X, int Y)>> _pillars = new();

    /// <summary>Open tiles of each bay by bay number; -1 for any tile outside one.</summary>
    private readonly int[] _bay;
    private int _bayCount;

    /// <summary>Per bay and view, the tiles the static rule cuts once that bay counts as
    /// ordinary floor and does not cut otherwise: the bay's walls that face away from the camera
    /// and the masonry in front of them.</summary>
    private List<(int X, int Y)>[][] _bayCuts = Array.Empty<List<(int X, int Y)>[]>();

    /// <summary>Per view, the bay whose opening cuts each tile; -1 for none.</summary>
    private int[][] _bayOfCut = Array.Empty<int[]>();

    private readonly MapLayout _layout;
    private readonly TileRect _board;
    private readonly int _wallHeightUnits;
    private IReadOnlyDictionary<(int X, int Y), int>? _standing;
    private IReadOnlySet<(int X, int Y)>? _stubOnly;
    private IReadOnlySet<(int X, int Y)>? _floorInView;

    /// <summary>Open floor in view, by tile.</summary>
    private bool[] _shown = Array.Empty<bool>();
    private (int X, int Y)[][] _steps = Array.Empty<(int X, int Y)[]>();

    /// <summary>Height of the sunken floor each wall can hide, or <see cref="NotSunk"/> (CutawayMap.Sunken.cs).</summary>
    private readonly int[] _sunkFloor;
    private int _minRevealDepth = 1;
    private int _maxFrontDepth = int.MaxValue;
    private int _maxBayWidth = 1;

    /// <summary>Free-standing blocks inside a battle board count as pillars, as they do on a field.</summary>
    private bool _blocksArePillars;

    private CutawayMap(MapLayout layout, int wallHeightUnits, TileRect board)
    {
        int width = layout.Width, height = layout.Height;
        _layout = layout;
        _board = board;
        _wallHeightUnits = wallHeightUnits;
        Width = width;
        Height = height;
        _masks = new int[width * height];
        _stubTops = new int[width * height];
        _deep = new bool[width * height];
        _cuttable = new bool[width * height];
        _lowWall = new int[width * height];
        _block = new bool[width * height];
        _bay = new int[width * height];
        _sunkFloor = new int[width * height];
        Array.Fill(_sunkFloor, NotSunk);
        Array.Fill(_lowWall, -1);
        Array.Fill(_bay, -1);
    }

    /// <summary>A copy that shares everything read from the layout and has no cuts yet.</summary>
    private CutawayMap(CutawayMap other)
    {
        _layout = other._layout;
        _board = other._board;
        _wallHeightUnits = other._wallHeightUnits;
        Width = other.Width;
        Height = other.Height;
        _masks = new int[Width * Height];
        _stubTops = other._stubTops;
        _deep = other._deep;
        _cuttable = other._cuttable;
        _lowWall = other._lowWall;
        _block = other._block;
        _pillars = other._pillars;
        _bay = other._bay;
        _sunkFloor = other._sunkFloor;
        _bayCount = other._bayCount;
        _seams = other._seams;
        _standing = other._standing;
        _stubOnly = other._stubOnly;
        _minRevealDepth = other._minRevealDepth;
        _maxFrontDepth = other._maxFrontDepth;
        _maxBayWidth = other._maxBayWidth;
        _flooded = other._flooded;
        _blocksArePillars = other._blocksArePillars;
    }

    public int Width { get; }
    public int Height { get; }

    /// <summary>The quadrant of a camera, from the horizontal direction that points from the scene
    /// toward it.</summary>
    public static int Quadrant(float towardCameraX, float towardCameraZ)
        => (towardCameraX < 0f ? 1 : 0) | (towardCameraZ < 0f ? 2 : 0);

    /// <summary>One bit per view (<see cref="View"/>) in which the tile is cut; 0 for a tile never cut.</summary>
    public int Mask(int x, int y) => _masks[y * Width + x];

    /// <summary>Whether any view of the quadrant cuts the tile.</summary>
    public bool IsCut(int x, int y, int quadrant)
        => x >= 0 && y >= 0 && x < Width && y < Height && ((_masks[y * Width + x] >> View(quadrant, 0)) & AllSlants) != 0;

    /// <summary>Whether the tile is cut in one view (<see cref="View"/>).</summary>
    public bool IsCutFrom(int x, int y, int view)
        => x >= 0 && y >= 0 && x < Width && y < Height && ((_masks[y * Width + x] >> view) & 1) != 0;

    /// <summary>Corner height of a cut tile's stub top; for a <see cref="IsDeep"/> tile, its foot.</summary>
    public int StubTop(int x, int y) => _stubTops[y * Width + x];

    /// <summary>Corner height of a wall tile's top as built, where its cut starts from.</summary>
    public int WallTop(int x, int y) => _layout.GetCornerHeights(x, y).MaxHeight;

    /// <summary>True for a tile more than <see cref="StubRings"/> from open floor: cut, it draws
    /// nothing above its foot.</summary>
    public bool IsDeep(int x, int y) => _deep[y * Width + x];

    /// <summary>True for a low wall (a pillar). The static rule never cuts one; it drops to its
    /// stub only while a unit stands right behind it (<see cref="PillarsInFront"/>).</summary>
    public bool IsLowWall(int x, int y) => _lowWall[y * Width + x] >= 0 && !_block[y * Width + x];

    /// <summary>True for any tile of a pillar: a low wall, or a free-standing block of full height. Both
    /// drop to their stubs while a unit stands right behind them (<see cref="PillarsInFront"/>).</summary>
    public bool IsPillar(int x, int y) => _lowWall[y * Width + x] >= 0;

    /// <summary>Every low-wall tile of each pillar that stands on the camera side of a tile in
    /// <paramref name="occupied"/> (layout coordinates), touching it straight or diagonally. A
    /// pillar there is the only masonry that can hide a unit the static cut leaves standing.</summary>
    public HashSet<(int X, int Y)> PillarsInFront(IEnumerable<(int X, int Y)> occupied, int quadrant)
    {
        int sx = (quadrant & 1) != 0 ? -1 : 1, sz = (quadrant & 2) != 0 ? -1 : 1;
        var tiles = new HashSet<(int X, int Y)>();
        foreach (var (x, y) in occupied)
            foreach (var (nx, ny) in new[] { (x + sx, y), (x, y + sz), (x + sx, y + sz) })
                if (nx >= 0 && ny >= 0 && nx < Width && ny < Height && _lowWall[ny * Width + nx] >= 0)
                    tiles.UnionWith(_pillars[_lowWall[ny * Width + nx]]);
        return tiles;
    }

    /// <summary>This map rebuilt with each tile of <paramref name="quadrantsByTile"/> left standing
    /// in the quadrants its bits name, so the masonry in front of it stands too unless its own
    /// faces cut it.</summary>
    public CutawayMap WithStanding(IReadOnlyDictionary<(int X, int Y), int> quadrantsByTile)
        => Build(_layout, _wallHeightUnits, _board, quadrantsByTile, _stubOnly, _minRevealDepth, _maxFrontDepth, _maxBayWidth, _floorInView, _flooded, _blocksArePillars);

    /// <summary>This map with its cuts found again so that only walls in front of
    /// <paramref name="tiles"/> (layout coordinates) are cut. Any other floor hides behind its walls.
    /// Null cuts for all floor. Which tiles can be cut, their stubs and the seams stay the same, so
    /// the drawn meshes hold for both maps.</summary>
    public CutawayMap WithFloorInView(IReadOnlySet<(int X, int Y)>? tiles)
    {
        var map = new CutawayMap(this) { _floorInView = tiles };
        map.FindCuts();
        return map;
    }

    /// <summary>True for a tile a reveal may lower: an outline wall of full height, or a pillar.
    /// Any other masonry (a free-standing wall inside the board) has no stub to drop to.</summary>
    public bool CanReveal(int x, int y)
        => x >= 0 && y >= 0 && x < Width && y < Height && (_cuttable[y * Width + x] || _lowWall[y * Width + x] >= 0);

    /// <summary>
    /// The standing walls that hide <paramref name="from"/> from <paramref name="camera"/>: the
    /// tiles the line between them crosses below their drawn top, walked from the point toward the
    /// camera for <paramref name="reach"/> tiles on the ground or until it leaves the map. A tile
    /// cut in <paramref name="view"/> or in <paramref name="revealed"/> is already down and is
    /// passed. A tile the line clears by less than <paramref name="clearance"/> is reported as
    /// grazed: a section already open stays open for it, a standing one does not drop. A blocker
    /// nothing can lower ends the walk, since the view is shut whatever else drops. Positions are
    /// in layout space: tile (x, y) spans x..x+1 and y..y+1, heights in metres above the layout's
    /// zero, <paramref name="heightScale"/> metres per corner unit.
    /// </summary>
    public List<(int X, int Y, bool Grazed)> Blockers((float X, float Y, float Z) from, (float X, float Y, float Z) camera,
        float heightScale, int view, float reach, float clearance, IReadOnlySet<(int X, int Y)> revealed)
    {
        var hits = new List<(int X, int Y, bool Grazed)>();
        float dx = camera.X - from.X, dy = camera.Y - from.Y, dz = camera.Z - from.Z;
        float length = MathF.Sqrt(dx * dx + dy * dy + dz * dz);
        if (length < BlockerStep) return hits;
        dx /= length; dy /= length; dz /= length;
        float flat = MathF.Sqrt(dx * dx + dz * dz);
        int ownX = (int)MathF.Floor(from.X), ownY = (int)MathF.Floor(from.Z);
        (int X, int Y) last = (ownX, ownY);
        for (float t = BlockerStep; t * flat < reach && t < length; t += BlockerStep)
        {
            int x = (int)MathF.Floor(from.X + dx * t), y = (int)MathF.Floor(from.Z + dz * t);
            if (x < 0 || y < 0 || x >= Width || y >= Height) break;
            if ((x, y) == last || (x == ownX && y == ownY)) continue;
            last = (x, y);
            if (_layout.GetTile(x, y) != TileRole.Wall) continue;
            if (IsCutFrom(x, y, view) || revealed.Contains((x, y))) continue;
            float top = _layout.GetCornerHeights(x, y).MaxHeight * heightScale;
            float at = from.Y + dy * t;
            if (at >= top + clearance) continue;
            if (!CanReveal(x, y))
            {
                if (at < top) break;
                continue;
            }
            hits.Add((x, y, at >= top));
        }
        return hits;
    }

    /// <summary>Metres between the points the blocker walk samples: under a quarter tile, so no
    /// wall tile is stepped over.</summary>
    private const float BlockerStep = 0.2f;

    /// <summary>The section that drops when wall tile (x, y) hides a figure in
    /// <paramref name="view"/>: the bay whose opening cuts the tile, else the pillar it is part
    /// of, else the wall that drops whole (CutawayMap.SideWalls.cs), else the tile on its own.
    /// Sections number bays first, then pillars, tiles and those walls.</summary>
    public int SectionOf(int x, int y, int view)
    {
        int i = y * Width + x;
        if (_bayOfCut[view][i] >= 0) return _bayOfCut[view][i];
        if (_lowWall[i] >= 0) return _bayCount + _lowWall[i];
        if (SideWallOf(i, view) is >= 0 and var side) return _bayCount + _pillars.Count + Width * Height + side;
        return _bayCount + _pillars.Count + i;
    }

    /// <summary>The first section number that means another wall in another view or another map of the floor.</summary>
    public int FirstWholeWall => _bayCount + _pillars.Count + Width * Height;

    /// <summary>The tiles of a section in <paramref name="view"/>: what the static rule cuts
    /// for a bay once it counts as ordinary floor, every tile of a pillar, or a tile with the
    /// masonry in front of it (<see cref="FrontChain"/>).</summary>
    public IEnumerable<(int X, int Y)> SectionTiles(int section, int view)
    {
        if (section < _bayCount) return _bayCuts[section][view];
        if (section < _bayCount + _pillars.Count) return _pillars[section - _bayCount];
        int i = section - _bayCount - _pillars.Count;
        if (i >= Width * Height) return _sideWalls[view][i - Width * Height];
        return FrontChain(new[] { (i % Width, i / Width) }, QuadrantOf(view), -1);
    }

    /// <summary>The map for <paramref name="layout"/>, whose playable board is
    /// <paramref name="board"/>. A tile in <paramref name="standing"/> is never cut in the quadrants
    /// its bits name.</summary>
    /// <param name="stubOnly">Masonry that never drops away (a field's walls). A tile in it that the
    /// camera side cuts comes down to its stub like the first ring, however deep it lies, so thick
    /// walls and the gaps between rooms read as low rock shelves on the near side and stand at full
    /// height away from the camera.</param>
    /// <param name="minRevealDepth">Open floor in a bay shallower than this many tiles (a niche
    /// behind a pier, a chest alcove off a corridor, <see cref="FindBays"/>) does not cut the wall in
    /// front of it; the party opens the bay when it stands behind that wall (<see cref="Blockers"/>).
    /// 1 lets every open tile cut, as on a battle board.</param>
    /// <param name="maxFrontDepth">How many tiles of masonry in front of a wall cut for facing floor
    /// are cut with it. Unlimited on a battle board; a field limits it, so one cut does not run the
    /// whole length of a long wall toward the camera.</param>
    /// <param name="maxBayWidth">Widest bay, tiles along its mouth, that keeps its walls. 1 is a
    /// one-tile niche only.</param>
    /// <param name="floorInView">The open floor walls are cut for, or null for all of it
    /// (<see cref="WithFloorInView"/>).</param>
    /// <param name="flooded">Floor under standing water (<see cref="WithFlood"/>).</param>
    /// <param name="blocksArePillars">Free-standing full-height blocks count as pillars on a battle board too.</param>
    public static CutawayMap Build(MapLayout layout, int wallHeightUnits, TileRect board,
        IReadOnlyDictionary<(int X, int Y), int>? standing = null, IReadOnlySet<(int X, int Y)>? stubOnly = null,
        int minRevealDepth = 1, int maxFrontDepth = int.MaxValue, int maxBayWidth = 1,
        IReadOnlySet<(int X, int Y)>? floorInView = null, IReadOnlySet<(int X, int Y)>? flooded = null,
        bool blocksArePillars = false)
    {
        ArgumentNullException.ThrowIfNull(layout);
        int w = layout.Width, h = layout.Height;
        var map = new CutawayMap(layout, wallHeightUnits, board)
        {
            _standing = standing, _stubOnly = stubOnly, _minRevealDepth = minRevealDepth, _maxFrontDepth = maxFrontDepth,
            _maxBayWidth = maxBayWidth, _floorInView = floorInView, _flooded = flooded, _blocksArePillars = blocksArePillars,
        };
        var outline = Outline(layout, board);
        map.FindLowWalls(layout, wallHeightUnits, outline);
        map.FindBays(minRevealDepth - 1, maxBayWidth);
        var rings = RingsFromOpen(layout);
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                if (!outline[y * w + x]) continue;
                int i = y * w + x;
                int top = layout.GetCornerHeights(x, y).MaxHeight;
                int? ground = LowestOpenBeside(layout, x, y);
                map._cuttable[i] = ground == null || top - ground.Value >= wallHeightUnits * 3 / 4;
                map._deep[i] = rings[i] > StubRings;
                if (stubOnly != null && stubOnly.Contains((x, y))) map._deep[i] = false;
                map._stubTops[i] = top - wallHeightUnits + (map._deep[i] ? 0 : StubUnits);
            }
        if (map.LimitedDepth) map.LowerStubs();
        map.FindCuts();
        map.FindSeams(layout, wallHeightUnits);
        return map;
    }

    private void FindCuts()
    {
        _shown = new bool[Width * Height];
        for (int y = 0; y < Height; y++)
            for (int x = 0; x < Width; x++)
                _shown[y * Width + x] = Open(_layout, x, y) && (_floorInView == null || _floorInView.Contains((x, y)));
        if (LimitedDepth) _steps = StepsFor(_maxFrontDepth);
        CutMasks();
        if (LimitedDepth)
        {
            CutLeftovers();
            CutWholeRuns();
        }
        FindSideWalls();
        FindBayCuts();
    }

    /// <summary>The static rule, one bit per view into <see cref="_masks"/>.</summary>
    private void CutMasks()
    {
        // Tiles from the nearest wall cut for facing floor, per quadrant, where the depth has no limit.
        var front = LimitedDepth ? Array.Empty<bool>() : new bool[Width * Height];
        // Tiles the cut still runs on toward the camera from the long run straight behind, per axis, this one counted; 0 for none.
        int[] alongX = new int[Width * Height], alongZ = new int[Width * Height];
        for (int q = 0; q < 4; q++)
        {
            int sx = (q & 1) != 0 ? -1 : 1, sz = (q & 2) != 0 ? -1 : 1;
            Array.Clear(front);
            Array.Clear(alongX);
            Array.Clear(alongZ);
            // Sweep away from the far corner, so the tiles behind a tile are decided before it.
            for (int j = 0; j < Height; j++)
            {
                int y = sz > 0 ? j : Height - 1 - j;
                for (int i = 0; i < Width; i++)
                {
                    int x = sx > 0 ? i : Width - 1 - i;
                    int at = y * Width + x;
                    if (!_cuttable[at] || Pinned(x, y, 1 << q)) continue;
                    bool facesX = Hides(x, y, sx, 0), facesZ = Hides(x, y, 0, sz);
                    bool corner = Hides(x, y, sx, sz) && !Open(_layout, x + sx, y) && !Open(_layout, x, y + sz);
                    if (!facesX && !facesZ && !corner && SheltersBay(x, y, sx, sz, -1)) continue;
                    if (LimitedDepth)
                    {
                        alongX[at] = facesX && LongFace(x, y, sx, 0) ? FrontDepth(x, y) + 1 : InFront(alongX, x - sx, y);
                        alongZ[at] = facesZ && LongFace(x, y, 0, sz) ? FrontDepth(x, y) + 1 : InFront(alongZ, x, y - sz);
                        bool alongEdgeX = facesX || alongX[at] > 0, alongEdgeZ = facesZ || alongZ[at] > 0;
                        for (int slant = 0; slant < Slants; slant++)
                        {
                            int view = View(q, slant);
                            // A tile of a straight wall is at the diagonal of floor too; only an outer corner has nothing beside it.
                            bool lengthwise = (alongEdgeX || alongEdgeZ)
                                && (!alongEdgeX || SideOn(slant, facesX: true)) && (!alongEdgeZ || SideOn(slant, facesX: false));
                            if (lengthwise && !EndsView(x, y, sx, sz, slant, view)) continue;
                            bool run = corner || (alongX[at] > 0 && !SideOn(slant, facesX: true)) || (alongZ[at] > 0 && !SideOn(slant, facesX: false));
                            if (run || (ReachesFloor(x, y, sx, sz, slant) && (DownOrFloor(x - sx, y, view) || DownOrFloor(x, y - sz, view))))
                                _masks[at] |= 1 << view;
                        }
                    }
                    else if (facesX || facesZ || corner || Behind(front, x - sx, y) || Behind(front, x, y - sz) || Behind(front, x - sx, y - sz))
                    {
                        front[at] = true;
                        _masks[at] |= AllSlants << View(q, 0);
                    }
                }
            }
        }
    }

    /// <summary>What a tile in front of (x, y) has left in <paramref name="along"/>: one less.</summary>
    private int InFront(int[] along, int x, int y)
        => _layout.IsInBounds(x, y) && along[y * Width + x] is > 1 and var left ? left - 1 : 0;

    /// <summary>A field limits how far in front of its floor masonry is cut; a battle board does not.</summary>
    private bool LimitedDepth => _maxFrontDepth < Math.Max(Width, Height);

    private bool Behind(bool[] cut, int x, int y) => _layout.IsInBounds(x, y) && cut[y * Width + x];

    /// <summary>Tile (x, y) is open, or cut in <paramref name="view"/>. Masonry with neither behind it
    /// stands, or the cut would be a trench behind a wall that hides the same floor.</summary>
    private bool DownOrFloor(int x, int y, int view)
        => _layout.IsInBounds(x, y) && (Open(_layout, x, y) || (_masks[y * Width + x] >> view & 1) != 0);

    private bool Pinned(int x, int y, int bit)
        => _standing != null && _standing.TryGetValue((x, y), out int keep) && (keep & bit) != 0;

    private bool InBay(int x, int y, int openBay)
        => _layout.IsInBounds(x, y) && _bay[y * Width + x] >= 0 && _bay[y * Width + x] != openBay;

    /// <summary>Tile (x, y) is open floor walls are cut for.</summary>
    private bool ShowsFloor(int x, int y) => _layout.IsInBounds(x, y) && _shown[y * Width + x] && !InBay(x, y, -1);

    /// <summary>Wall tile (x, y) bounds ordinary floor in view one step away from the camera along (dx, dy).</summary>
    private bool Hides(int x, int y, int dx, int dy)
        => ShowsFloor(x - dx, y - dy) && HidesFloor(_layout, _board, x, y, dx, dy);

    /// <summary>Wall tile (x, y) stands in front of a bay: the chain of masonry cut toward the
    /// camera stops at it.</summary>
    private bool SheltersBay(int x, int y, int sx, int sz, int openBay)
        => Shelters(x, y, sx, 0, openBay) || Shelters(x, y, 0, sz, openBay) || Shelters(x, y, sx, sz, openBay);

    private bool Shelters(int x, int y, int dx, int dy, int openBay)
        => InBay(x - dx, y - dy, openBay) && HidesFloor(_layout, _board, x, y, dx, dy);

    /// <summary>Per bay and view, the tiles its opening adds to the static cut
    /// (<see cref="_bayCuts"/>), and the bay each such tile belongs to (<see cref="_bayOfCut"/>).</summary>
    private void FindBayCuts()
    {
        _bayCuts = new List<(int X, int Y)>[_bayCount][];
        _bayOfCut = new int[Views][];
        for (int view = 0; view < Views; view++)
        {
            _bayOfCut[view] = new int[Width * Height];
            Array.Fill(_bayOfCut[view], -1);
        }
        for (int b = 0; b < _bayCount; b++)
        {
            _bayCuts[b] = new List<(int X, int Y)>[Views];
            for (int q = 0; q < 4; q++)
            {
                var chain = FrontChain(BayWalls(b, q), q, b);
                for (int view = View(q, 0); view < View(q, 0) + Slants; view++)
                {
                    var cuts = _bayCuts[b][view] = WithSideWalls(chain, view).Where(t => (Mask(t.X, t.Y) >> view & 1) == 0).ToList();
                    foreach (var (x, y) in cuts)
                        if (_bayOfCut[view][y * Width + x] < 0) _bayOfCut[view][y * Width + x] = b;
                }
            }
        }
    }

    /// <summary>The walls of bay <paramref name="b"/> that face away from a camera in
    /// <paramref name="quadrant"/>, straight or at an outer corner.</summary>
    private IEnumerable<(int X, int Y)> BayWalls(int b, int quadrant)
    {
        int sx = (quadrant & 1) != 0 ? -1 : 1, sz = (quadrant & 2) != 0 ? -1 : 1;
        for (int i = 0; i < _bay.Length; i++)
        {
            if (_bay[i] != b) continue;
            int x = i % Width, y = i / Width;
            if (Bounds(x + sx, y, sx, 0)) yield return (x + sx, y);
            if (Bounds(x, y + sz, 0, sz)) yield return (x, y + sz);
            if (Bounds(x + sx, y + sz, sx, sz) && !Open(_layout, x + 2 * sx, y + sz) && !Open(_layout, x + sx, y + 2 * sz))
                yield return (x + sx, y + sz);
        }

        bool Bounds(int x, int y, int dx, int dy) => _layout.IsInBounds(x, y) && _cuttable[y * Width + x]
            && !Pinned(x, y, 1 << quadrant) && HidesFloor(_layout, _board, x, y, dx, dy);
    }

    /// <summary><paramref name="walls"/> and the masonry a reveal takes down in front of them in
    /// <paramref name="quadrant"/>: up to <see cref="_maxFrontDepth"/> steps toward the camera, straight
    /// or diagonal, stopping at pinned tiles and at the wall in front of a bay other than
    /// <paramref name="openBay"/>. The whole block opens, so a figure behind a wall does not stand at
    /// the end of a slot.</summary>
    private List<(int X, int Y)> FrontChain(IEnumerable<(int X, int Y)> walls, int quadrant, int openBay)
    {
        int sx = (quadrant & 1) != 0 ? -1 : 1, sz = (quadrant & 2) != 0 ? -1 : 1;
        var depth = new Dictionary<(int X, int Y), int>();
        var queue = new Queue<(int X, int Y)>();
        foreach (var wall in walls)
            if (depth.TryAdd(wall, 0)) queue.Enqueue(wall);
        while (queue.Count > 0)
        {
            var (cx, cy) = queue.Dequeue();
            int d = depth[(cx, cy)];
            if (d >= FrontDepth(cx, cy)) continue;
            foreach (var (nx, ny) in new[] { (cx + sx, cy), (cx, cy + sz), (cx + sx, cy + sz) })
            {
                if (!_layout.IsInBounds(nx, ny) || depth.ContainsKey((nx, ny))) continue;
                if (!_cuttable[ny * Width + nx] || Pinned(nx, ny, 1 << quadrant) || SheltersBay(nx, ny, sx, sz, openBay)) continue;
                depth[(nx, ny)] = d + 1;
                queue.Enqueue((nx, ny));
            }
        }
        return depth.Keys.ToList();
    }

    /// <summary>
    /// True when wall tile (x, y) stands in front of open floor one step away from the camera along
    /// (dx, dy). Board floor always counts: a unit may stand there. Halo floor counts only when the
    /// tile has masonry on its camera side along that step, so a wall bounding a passage comes down,
    /// while a pier or rib standing in open floor on both sides keeps its height.
    /// </summary>
    private static bool HidesFloor(MapLayout layout, TileRect board, int x, int y, int dx, int dy)
    {
        if (!Open(layout, x - dx, y - dy)) return false;
        return board.Contains(x - dx, y - dy) || !Open(layout, x + dx, y + dy);
    }

    /// <summary>Numbers the bays (<see cref="_bay"/>): rectangles of open floor at most
    /// <paramref name="maxWidth"/> wide and <paramref name="maxDepth"/> deep with wall along the back
    /// and both sides and, along the whole front, open floor or a pillar. A one-tile niche between
    /// piers, a two-tile chest alcove off a corridor and the last rows of a dead-end passage are
    /// bays; a room corner, whose sides run on, is not. Touching bay tiles are one bay. None when
    /// <paramref name="maxDepth"/> is 0. Runs after <see cref="FindLowWalls"/>.</summary>
    private void FindBays(int maxDepth, int maxWidth)
    {
        _bayCount = 0;
        if (maxDepth <= 0 || maxWidth <= 0) return;
        int w = Width, h = Height;
        var inBay = new bool[w * h];
        foreach (var (mx, my) in Directions)
        {
            // Across the mouth, left to right as seen from inside the bay.
            int lx = -my, ly = mx;
            for (int y = 0; y < h; y++)
                for (int x = 0; x < w; x++)
                    for (int depth = 1; depth <= maxDepth; depth++)
                        for (int width = 1; width <= maxWidth; width++)
                        {
                            if (!IsBay(x, y, mx, my, lx, ly, width, depth)) continue;
                            for (int i = 0; i < width; i++)
                                for (int j = 0; j < depth; j++)
                                    inBay[(y + i * ly + j * my) * w + x + i * lx + j * mx] = true;
                        }
        }
        var queue = new Queue<(int X, int Y)>();
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                if (!inBay[y * w + x] || _bay[y * w + x] >= 0) continue;
                _bay[y * w + x] = _bayCount;
                queue.Enqueue((x, y));
                while (queue.Count > 0)
                {
                    var (cx, cy) = queue.Dequeue();
                    foreach (var (nx, ny) in new[] { (cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1) })
                    {
                        if (!_layout.IsInBounds(nx, ny) || !inBay[ny * w + nx] || _bay[ny * w + nx] >= 0) continue;
                        _bay[ny * w + nx] = _bayCount;
                        queue.Enqueue((nx, ny));
                    }
                }
                _bayCount++;
            }
    }

    private static readonly (int X, int Y)[] Directions = { (0, -1), (1, 0), (0, 1), (-1, 0) };

    /// <summary>True for the bay whose back-row first tile is (x, y), whose mouth lies
    /// <paramref name="depth"/> tiles along (mx, my) and whose width runs along (lx, ly).</summary>
    private bool IsBay(int x, int y, int mx, int my, int lx, int ly, int width, int depth)
    {
        for (int i = 0; i < width; i++)
        {
            int bx = x + i * lx, by = y + i * ly;
            if (!Wall(bx - mx, by - my) || !OpenOrLow(bx + depth * mx, by + depth * my)) return false;
            for (int j = 0; j < depth; j++)
                if (!Open(_layout, bx + j * mx, by + j * my)) return false;
        }
        for (int j = 0; j < depth; j++)
            if (!Wall(x - lx + j * mx, y - ly + j * my) || !Wall(x + width * lx + j * mx, y + width * ly + j * my))
                return false;
        return true;
    }

    /// <summary>A wall tile, or the edge of the layout.</summary>
    private bool Wall(int x, int y) => !_layout.IsInBounds(x, y) || _layout.GetTile(x, y) == TileRole.Wall;

    /// <summary>Open floor, or a pillar (the piers' niches have one in their mouth).</summary>
    private bool OpenOrLow(int x, int y) => _layout.IsInBounds(x, y) && (Open(_layout, x, y) || IsLowWall(x, y));

    /// <summary>Wall tiles of the room's outline: every halo wall, and every board wall joined to one
    /// through other walls. A free-standing wall inside the board is not part of it.</summary>
    private static bool[] Outline(MapLayout layout, TileRect board)
    {
        int w = layout.Width, h = layout.Height;
        var outline = new bool[w * h];
        var queue = new Queue<(int X, int Y)>();
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
                if (!board.Contains(x, y) && layout.GetTile(x, y) == TileRole.Wall)
                {
                    outline[y * w + x] = true;
                    queue.Enqueue((x, y));
                }
        while (queue.Count > 0)
        {
            var (x, y) = queue.Dequeue();
            foreach (var (nx, ny) in new[] { (x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1) })
            {
                if (!layout.IsInBounds(nx, ny) || outline[ny * w + nx] || layout.GetTile(nx, ny) != TileRole.Wall) continue;
                outline[ny * w + nx] = true;
                queue.Enqueue((nx, ny));
            }
        }
        return outline;
    }

    /// <summary>Numbers each pillar: a four-way connected group of walls that stand less than three
    /// quarters of the wall height above the floor beside them, and on a field a free-standing block of
    /// full height, which would hide the party behind it. Their stub is the usual height above that
    /// floor.</summary>
    private void FindLowWalls(MapLayout layout, int wallHeightUnits, bool[] outline)
    {
        int w = Width, h = Height;
        bool Low(int x, int y)
        {
            if (!layout.IsInBounds(x, y) || layout.GetTile(x, y) != TileRole.Wall || LowestOpenBeside(layout, x, y) is not { } ground) return false;
            if (layout.GetCornerHeights(x, y).MaxHeight - ground < wallHeightUnits * 3 / 4) return true;
            return _block[y * w + x] = (LimitedDepth || _blocksArePillars) && !outline[y * w + x];
        }
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                if (_lowWall[y * w + x] >= 0 || !Low(x, y)) continue;
                int next = _pillars.Count;
                var queue = new Queue<(int X, int Y)>();
                var pillar = new List<(int X, int Y)>();
                queue.Enqueue((x, y));
                _lowWall[y * w + x] = next;
                int ground = int.MinValue;
                while (queue.Count > 0)
                {
                    var (cx, cy) = queue.Dequeue();
                    pillar.Add((cx, cy));
                    ground = Math.Max(ground, LowestOpenBeside(layout, cx, cy)!.Value);
                    foreach (var (nx, ny) in new[] { (cx + 1, cy), (cx - 1, cy), (cx, cy + 1), (cx, cy - 1) })
                    {
                        if (!Low(nx, ny) || _lowWall[ny * w + nx] >= 0) continue;
                        _lowWall[ny * w + nx] = next;
                        queue.Enqueue((nx, ny));
                    }
                }
                // One stub height per pillar, above the highest floor around it, so a pillar beside a
                // sunken channel does not break into two steps.
                foreach (var (px, py) in pillar)
                {
                    // A block stands beside a channel as often as beside floor, so its foot is the floor
                    // beside it, or its own where it has none.
                    if (_block[py * w + px]) ground = Math.Max(ground, HighestDryBeside(px, py) ?? layout.GetCornerHeights(px, py).MaxHeight - wallHeightUnits);
                }
                foreach (var (px, py) in pillar) _stubTops[py * w + px] = ground + StubUnits;
                _pillars.Add(pillar);
            }
    }

    /// <summary>Rings from the nearest open tile, eight-way through masonry: 1 for a wall touching
    /// open floor, 0 for open floor itself.</summary>
    private static int[] RingsFromOpen(MapLayout layout)
    {
        int w = layout.Width, h = layout.Height;
        var rings = new int[w * h];
        Array.Fill(rings, int.MaxValue);
        var queue = new Queue<(int X, int Y)>();
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
                if (Open(layout, x, y))
                {
                    rings[y * w + x] = 0;
                    queue.Enqueue((x, y));
                }
        while (queue.Count > 0)
        {
            var (x, y) = queue.Dequeue();
            int next = rings[y * w + x] + 1;
            for (int oy = -1; oy <= 1; oy++)
                for (int ox = -1; ox <= 1; ox++)
                {
                    int nx = x + ox, ny = y + oy;
                    if (!layout.IsInBounds(nx, ny) || rings[ny * w + nx] <= next) continue;
                    rings[ny * w + nx] = next;
                    queue.Enqueue((nx, ny));
                }
        }
        return rings;
    }

    private static bool Open(MapLayout layout, int x, int y)
        => layout.IsInBounds(x, y) && layout.GetTile(x, y) is not (TileRole.Wall or TileRole.Empty);

    private static int? LowestOpenBeside(MapLayout layout, int x, int y)
    {
        int? lowest = null;
        for (int oy = -1; oy <= 1; oy++)
            for (int ox = -1; ox <= 1; ox++)
                if (Open(layout, x + ox, y + oy))
                {
                    int floor = layout.GetCornerHeights(x + ox, y + oy).MinHeight;
                    lowest = lowest == null ? floor : Math.Min(lowest.Value, floor);
                }
        return lowest;
    }
}
