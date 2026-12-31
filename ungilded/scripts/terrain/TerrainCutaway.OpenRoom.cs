using System;
using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Terrain;

/// <summary>
/// The open room: the terrain shaders cut each wall exactly where it covers the floor in view, from where
/// the camera is now (cutaway.gdshaderinc). This side keeps how much of each floor tile is in view. Floor
/// that comes into view opens in a wave from the first figure, and floor that is no longer needed closes.
/// Pillars take a round hole over each figure behind them (TerrainCutaway.Holes.cs).
/// </summary>
public partial class TerrainCutaway
{
    public const string TilesGlobal = "cutaway_tiles", ShowGlobal = "cutaway_show", HolesGlobal = "cutaway_holes", EyeGlobal = "cutaway_eye";

    /// <summary>Seconds a floor tile takes to come into view, and to go.</summary>
    [Export] public float OpenSeconds { get; set; } = 0.3f;
    [Export] public float CloseSeconds { get; set; } = 0.45f;

    /// <summary>Metres a second the opening spreads from the first figure.</summary>
    [Export] public float OpenSpread { get; set; } = 16f;

    // The march of cutaway.gdshaderinc; keep the two in step.
    private const float MarchFirst = 0.12f, CoverFull = 0.12f;
    private const int MarchTiles = 16;

    /// <summary>What the shader reads in a tile's blue: a wall, a pillar, or a tile dug out to its own height.</summary>
    private const float WallKind = 0f, PillarKind = 1f, DugKind = 2f;

    private bool _openRoom;

    /// <summary>By tile: in view, how far it is open, and the seconds until its turn comes.</summary>
    private bool[] _wanted = Array.Empty<bool>();
    private float[] _open = Array.Empty<float>(), _wait = Array.Empty<float>();

    /// <summary>By tile, the stub top, the ground and the kind, as the shader has them.</summary>
    private float[] _stub = Array.Empty<float>(), _ground = Array.Empty<float>(), _kind = Array.Empty<float>();

    /// <summary>By tile, whether a sight line over it is in the room: floor, or a pillar on it.</summary>
    private bool[] _isRoom = Array.Empty<bool>();
    private Image? _showImage;
    private ImageTexture? _showTexture, _tilesTexture;

    /// <summary>Tiles built over: under an arch, which is cut like the walls it springs from, or under a lid of rock.
    /// Each has the height its stub ends at. None of them is floor in view.</summary>
    private readonly Dictionary<(int X, int Y), float> _roofed = new();

    /// <summary>Openings a figure is close to, whose floor is in view.</summary>
    private readonly HashSet<Opening> _near = new();

    /// <summary>The bays figures stand in (<see cref="CutawayMap.BayAt"/>).</summary>
    private readonly HashSet<int> _bays = new();
    private bool _easing;

    /// <summary>Metres round each party member whose floor is in view, whichever room it is in.</summary>
    [Export] public float PartyReach { get; set; } = 1.3f;

    /// <summary>Seconds that floor stays in view once the party has left it, so it does not close between the
    /// leader and the follower.</summary>
    [Export] public float PartyHoldSeconds { get; set; } = 0.6f;

    /// <summary>Floor of the map in view that lies past the seams of the lit room or in a gap of its wall: in view only
    /// round the party, or a wall's end would be cut to show the gap behind it.</summary>
    public IReadOnlyCollection<(int X, int Y)> Beyond { get; set; } = Array.Empty<(int X, int Y)>();

    private int _party;

    /// <summary>The floor in view round the party, with the seconds each tile has left.</summary>
    private readonly Dictionary<(int X, int Y), float> _partyTiles = new();

    /// <summary>Open floor of a covered passage, not in view while the cover is on.</summary>
    private readonly HashSet<(int X, int Y)> _shut = new();

    /// <summary>True until the first frame of a build: whatever comes into view then is open at once.</summary>
    private bool _fresh = true;

    /// <summary>Cut walls by the open room rule. Off, whole tiles drop by <see cref="CutawayMap"/>'s views.</summary>
    public bool OpenRoom
    {
        get => _openRoom;
        set
        {
            if (value == _openRoom) return;
            _openRoom = value;
            if (_map == null) return;
            _fresh = true;
            BuildOpen(_map);
            ShowSeams();
            ForgetFades();
            foreach (var (node, _, keepLights) in _tracked)
                if (IsInstanceValid(node)) SetCut(node, keepLights, false);
            if (!value) StandAll(_map);
            int view = Mathf.Max(_view, 0);
            _view = -1;
            Apply(view);
        }
    }

    private void ShowSeams()
    {
        foreach (var mesh in _meshes)
            if (mesh.Name == SeamsName) mesh.Visible = !_openRoom;
    }

    /// <summary>Take a new map: its stubs, and the floor it keeps in view.</summary>
    private void BuildOpen(CutawayMap map)
    {
        if (!_openRoom) return;
        int count = map.Width * map.Height;
        if (_fresh || _open.Length != count)
        {
            _wanted = new bool[count];
            _open = new float[count];
            _wait = new float[count];
            _showImage = Image.CreateEmpty(map.Width, map.Height, false, Image.Format.R8);
            _showTexture = ImageTexture.CreateFromImage(_showImage);
            RenderingServer.GlobalShaderParameterSet(ShowGlobal, _showTexture);
        }
        WriteTiles();
        Want();
    }

    /// <summary>Write each tile's stub, ground and kind.</summary>
    private void WriteTiles()
    {
        if (_map == null || !_openRoom) return;
        int count = _map.Width * _map.Height;
        (_stub, _ground, _kind, _isRoom) = (new float[count], new float[count], new float[count], new bool[count]);
        var texels = new float[count * 4];
        for (int i = 0; i < count; i++)
        {
            int x = i % _map.Width, y = i / _map.Width;
            (_stub[i], _ground[i], _kind[i]) = TileOf(x, y);
            _isRoom[i] = _map.IsFloor(x, y) || _kind[i] != WallKind;
            (texels[i * 4], texels[i * 4 + 1], texels[i * 4 + 2], texels[i * 4 + 3]) = (_stub[i], _ground[i], _kind[i], _isRoom[i] ? 1f : 0f);
        }
        var bytes = new byte[texels.Length * sizeof(float)];
        Buffer.BlockCopy(texels, 0, bytes, 0, bytes.Length);
        using var image = Image.CreateFromData(_map.Width, _map.Height, false, Image.Format.Rgbaf, bytes);
        if (_tilesTexture != null && _tilesTexture.GetWidth() == _map.Width && _tilesTexture.GetHeight() == _map.Height) _tilesTexture.Update(image);
        else _tilesTexture = ImageTexture.CreateFromImage(image);
        RenderingServer.GlobalShaderParameterSet(TilesGlobal, _tilesTexture);
    }

    private (float Stub, float Ground, float Kind) TileOf(int x, int y)
    {
        float ground = _map!.GroundOf(x, y) * _heightScale;
        if (_dug.TryGetValue((x, y), out float dug)) return dug < Standing ? (dug, dug, DugKind) : (Standing, ground, WallKind);
        if (_roofed.TryGetValue((x, y), out float roofed)) return (roofed, ground, WallKind);
        if (!_map.CanReveal(x, y)) return (Standing, ground, WallKind);
        return (_map.StubTop(x, y) * _heightScale, ground, _map.IsPillar(x, y) ? PillarKind : WallKind);
    }

    /// <summary>Set which floor is in view. What is new to it waits for the wave from the first figure, or with
    /// <paramref name="atOnce"/> and on a new build it is open now.</summary>
    private void Want(bool atOnce = false)
    {
        if (_map == null || !_openRoom) return;
        atOnce |= _fresh || _figures.Count == 0;
        var wanted = _map.KeptInView(_bays);
        foreach (var (x, y) in Beyond) wanted[y * _map.Width + x] = false;
        foreach (var (x, y) in _partyTiles.Keys) wanted[y * _map.Width + x] = true;
        foreach (var (x, y) in _roofed.Keys.Concat(_shut))
            if (x >= 0 && y >= 0 && x < _map.Width && y < _map.Height) wanted[y * _map.Width + x] = false;
        foreach (var opening in _near)
            foreach (var ((x, y), height) in opening.Heights)
                if (height < Standing) wanted[y * _map.Width + x] = true;
        var from = _figures.Count > 0 ? ToLayout(_figures[0]) : Vector3.Zero;
        for (int i = 0; i < wanted.Length; i++)
        {
            if (atOnce) (_open[i], _wait[i]) = (wanted[i] ? 1f : 0f, 0f);
            else if (_partyTiles.ContainsKey((i % _map.Width, i / _map.Width))) _wait[i] = 0f;
            else if (wanted[i] && !_wanted[i])
                _wait[i] = new Vector2(i % _map.Width + 0.5f - from.X, i / _map.Width + 0.5f - from.Z).Length() / OpenSpread;
        }
        _wanted = wanted;
        _easing = true;
        EaseOpen(0f);
    }

    private void EaseOpen(float delta)
    {
        if (!_easing || _showImage == null || _showTexture == null) return;
        bool more = false;
        var bytes = new byte[_open.Length];
        for (int i = 0; i < _open.Length; i++)
        {
            float to = _wanted[i] ? 1f : 0f;
            if (_open[i] != to)
            {
                float left = delta;
                if (_wanted[i] && _wait[i] > 0f)
                {
                    left = Mathf.Max(0f, delta - _wait[i]);
                    _wait[i] -= delta;
                }
                _open[i] = Mathf.MoveToward(_open[i], to, left / Mathf.Max(0.001f, _wanted[i] ? OpenSeconds : CloseSeconds));
                more |= _open[i] != to;
            }
            bytes[i] = (byte)Mathf.RoundToInt(_open[i] * 255f);
        }
        _easing = more;
        _showImage.SetData(_map!.Width, _map.Height, false, Image.Format.R8, bytes);
        _showTexture.Update(_showImage);
    }

    /// <summary>One frame of the open room, after the camera and the figures have moved.</summary>
    private void StepOpen(float delta)
    {
        _fresh = false;
        if (GetViewport()?.GetCamera3D() is { } camera) RenderingServer.GlobalShaderParameterSet(EyeGlobal, camera.GlobalPosition);
        if (FindParty(delta) | FindBays() | FindNear()) Want();
        EaseOpen(delta);
        StepHoles(delta);
        FadeTracked(delta);
    }

    /// <summary>Find the floor round the party. True when it changed.</summary>
    private bool FindParty(float delta)
    {
        bool changed = false;
        foreach (var (tile, left) in _partyTiles.ToList())
            _partyTiles[tile] = left - delta;
        foreach (var figure in _figures.Take(_party))
        {
            var at = ToLayout(figure);
            for (int y = Mathf.FloorToInt(at.Z - PartyReach); y <= Mathf.FloorToInt(at.Z + PartyReach); y++)
                for (int x = Mathf.FloorToInt(at.X - PartyReach); x <= Mathf.FloorToInt(at.X + PartyReach); x++)
                    if (x >= 0 && y >= 0 && x < _map!.Width && y < _map.Height && _map.IsFloor(x, y))
                    {
                        changed |= !_partyTiles.ContainsKey((x, y));
                        _partyTiles[(x, y)] = PartyHoldSeconds;
                    }
        }
        foreach (var tile in _partyTiles.Where(t => t.Value <= 0f).Select(t => t.Key).ToList()) changed |= _partyTiles.Remove(tile);
        return changed;
    }

    /// <summary>Find the bays figures stand in. True when they changed.</summary>
    private bool FindBays()
    {
        _nextBays.Clear();
        foreach (var figure in _figures)
        {
            var at = ToLayout(figure);
            if (_map!.BayAt(Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Z)) is >= 0 and var bay) _nextBays.Add(bay);
        }
        if (_nextBays.SetEquals(_bays)) return false;
        _bays.Clear();
        _bays.UnionWith(_nextBays);
        return true;
    }

    private readonly HashSet<int> _nextBays = new();

    /// <summary>Find the openings a figure is close to. True when they changed.</summary>
    private bool FindNear()
    {
        bool changed = false;
        foreach (var opening in _openings)
        {
            bool near = IsInstanceValid(opening.Built) && opening.Built.IsVisibleInTree()
                && opening.Sights.Any(s => _figures.Any(f => f.DistanceTo(s.GlobalPosition) < OpeningReach));
            changed |= near ? _near.Add(opening) : _near.Remove(opening);
        }
        return changed;
    }

    /// <summary>Tell the cut that rock lies over <paramref name="tiles"/>, or no longer does. It is cut like a wall over
    /// <paramref name="stub"/>, local metres, and the floor under it is not in view.</summary>
    /// <param name="shut">Open floor that is not in view either while the rock is there.</param>
    public void Roof(IEnumerable<(int X, int Y)> tiles, float stub, bool on = true, IEnumerable<(int X, int Y)>? shut = null)
    {
        if (on) _shut.UnionWith(shut ?? Array.Empty<(int X, int Y)>());
        else _shut.ExceptWith(shut ?? Array.Empty<(int X, int Y)>());
        foreach (var tile in tiles)
            if (on) _roofed[tile] = stub;
            else _roofed.Remove(tile);
        WriteTiles();
        Want();
    }

    /// <summary>How much something at <paramref name="world"/> covers the room in view, 0 to 1: the march of
    /// cutaway.gdshaderinc from there on away from <paramref name="eye"/>.</summary>
    public float Covers(Vector3 world, Vector3 eye)
    {
        if (_map == null || !_openRoom) return 0f;
        var ray = (world - eye).Normalized();
        if (ray.X == 0f) ray.X = 1e-6f;
        if (ray.Z == 0f) ray.Z = 1e-6f;
        var from = ToLayout(world);
        int x = Mathf.FloorToInt(from.X + ray.X * MarchFirst), y = Mathf.FloorToInt(from.Z + ray.Z * MarchFirst);
        int sideX = Mathf.Sign(ray.X), sideY = Mathf.Sign(ray.Z);
        float nextX = (x + Mathf.Max(sideX, 0) - from.X) / ray.X, nextY = (y + Mathf.Max(sideY, 0) - from.Z) / ray.Z;
        float enter = MarchFirst, covers = 0f;
        for (int i = 0; i < MarchTiles && covers < 0.99f; i++)
        {
            if (x < 0 || y < 0 || x >= _map.Width || y >= _map.Height) break;
            int tile = y * _map.Width + x;
            if (from.Y + ray.Y * enter < _ground[tile]) break;
            float leave = Mathf.Min(nextX, nextY);
            if (_isRoom[tile])
            {
                float ends = ray.Y < 0f ? Mathf.Min(leave, (_ground[tile] - from.Y) / ray.Y) : leave;
                covers = Mathf.Max(covers, _open[tile] * Mathf.SmoothStep(0f, CoverFull, ends - enter));
            }
            enter = leave;
            if (nextX <= nextY)
            {
                x += sideX;
                nextX += Mathf.Abs(1f / ray.X);
            }
            else
            {
                y += sideY;
                nextY += Mathf.Abs(1f / ray.Z);
            }
        }
        return covers;
    }

    /// <summary>How far the masonry of layout tile (x, y) is cut away over its stub at <paramref name="world"/>.</summary>
    private float CutAt(int x, int y, Vector3 world, Vector3 eye)
    {
        int i = y * _map!.Width + x;
        if (_stub[i] >= Standing) return 0f;
        return _kind[i] == DugKind ? 1f : _kind[i] == PillarKind ? HoleAt(world, eye) : Covers(world, eye);
    }

    /// <summary>The height the masonry of layout tile (x, y) is cut to where <paramref name="world"/> lies on a sight line
    /// from <paramref name="eye"/>, or null where it stands. The whole-tile cut has one answer a tile.</summary>
    public float? LimitAt(int x, int y, Vector3 world, Vector3 eye)
    {
        if (!_openRoom) return LimitNow(x, y);
        return _map != null && _map.CanReveal(x, y) && CutAt(x, y, world, eye) > 0.5f ? _stub[y * _map.Width + x] : null;
    }

    /// <summary>Whether the top of a tile's masonry, at its middle, is cut away from the camera.</summary>
    private bool TopIsCut(int x, int y)
    {
        if (_stub[y * _map!.Width + x] >= Standing || GetViewport()?.GetCamera3D() is not { } camera) return false;
        return CutAt(x, y, FromLayout(new Vector3(x + 0.5f, _map.WallTop(x, y) * _heightScale, y + 0.5f)), camera.GlobalPosition) > 0.5f;
    }

    /// <summary>Whether the floor of layout tile (x, y) is kept in view by the open room.</summary>
    public bool InView(int x, int y) => _map != null && _openRoom && _wanted[y * _map.Width + x];

    /// <summary>The tiles round a point as text, for dev spikes: # wall, P pillar, o floor in view, + the same past a seam, . other floor.</summary>
    public string Describe(Vector3 world, int reach)
    {
        var at = ToLayout(world);
        var (cx, cy) = (Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Z));
        return string.Join("\n", Enumerable.Range(cy - reach, reach * 2 + 1).Select(y => $"{y,3} " + string.Concat(Enumerable.Range(cx - reach, reach * 2 + 1).Select(x =>
            x < 0 || y < 0 || x >= _map!.Width || y >= _map.Height ? ' ' : (x, y) == (cx, cy) ? '@' : _map.IsPillar(x, y) ? 'P' : !_map.IsFloor(x, y) ? '#'
            : InView(x, y) ? Beyond.Contains((x, y)) ? '+' : 'o' : '.'))));
    }

    private Vector3 FromLayout(Vector3 at) => at + GlobalPosition + new Vector3(_origin.X, 0f, _origin.Y);
}
