using System;
using System.Collections.Generic;
using System.Linq;
using System.Threading.Tasks;
using Godot;
using PF2e.MapGen;
using Ungilded.Data;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>One secret way of an authored room while it is shut, with the sign of it. In a wall the sign is two or three straight joints that cut
/// through the stones, scratches on the floor and a draught, and two leaves of the wall slide apart. In the open a growth of its own fills the
/// gap, with a worn trail into it, and parts. The growths are in assets/rooms/secret_&lt;biome&gt;.tres, laid as those of <see cref="ClosedExits"/>.</summary>
public partial class SecretDoorway : Node3D
{
    private const string Folder = "res://assets/rooms/secret_", DraughtPath = "res://scenes/fx/secret_draught.tscn", BurstPath = "res://scenes/fx/secret_dust.tscn";

    /// <summary>Seconds a door takes to open.</summary>
    private const float Seconds = 1.1f;

    /// <summary>Metres a leaf goes back into the wall before it slides, and down, so that it runs behind the stones beside it.</summary>
    private const float Recess = 0.09f, Drop = 0.03f;

    /// <summary>Share of the time the leaves go back in.</summary>
    private const float RecessShare = 0.22f;

    /// <summary>Pieces nearer to the middle of a gap than this share of its half move the least.</summary>
    private const float Lean = 0.5f;

    private readonly List<(Node3D Leaf, Vector3 From, Vector3 Way)> _leaves = new();
    private readonly List<(MultiMesh Drawn, int Index, Transform3D From, Transform3D To)> _grown = new();
    private readonly List<Node3D> _signs = new();
    private MeshInstance3D? _face, _foot;
    private GpuParticles3D? _draught, _burst;
    private TaskCompletionSource? _opening;
    private float _at = -1f;
    private string _biome = "";
    private int _margin;
    private (Vector3 Middle, Vector3 Inward, int Length) _run;
    private float _floor, _top;
    private bool _walled;
    private Vector2I _skirtTile;
    private TerrainCutaway? _cutaway;

    /// <summary>Its squares on the board.</summary>
    public List<Vector2I> Squares { get; private set; } = new();

    /// <summary>What the light of the interact key goes round.</summary>
    public GeometryInstance3D[] Lit { get; private set; } = Array.Empty<GeometryInstance3D>();

    /// <summary>What can be in <see cref="Lit"/>.</summary>
    public IEnumerable<GeometryInstance3D> Outlined => _walled ? new[] { _face!, _foot! } : Lit;

    private Vector3 Along => new(_run.Inward.Z, 0f, -_run.Inward.X);

    /// <param name="layout">The skirt, its board <paramref name="margin"/> tiles in.</param>
    public static IEnumerable<SecretDoorway> Build(BackdropThemeDefinition theme, MapLayout? layout, TerrainHeightMap heights, int margin, TerrainCutaway? cutaway)
    {
        if (layout?.RoomId == null) yield break;
        foreach (var run in ClosedExits.Runs(layout, margin, SquareFeature.SecretDoor))
        {
            var door = new SecretDoorway { Name = $"Secret{(int)run.Middle.X}_{(int)run.Middle.Z}", _biome = theme.BiomeId, _margin = margin, _run = (run.Middle, run.Inward, run.Length), _cutaway = cutaway };
            door.Squares = Enumerable.Range(0, run.Length).Select(i => run.Middle + door.Along * (i + 0.5f - run.Length * 0.5f)).Select(at => new Vector2I(Mathf.FloorToInt(at.X), Mathf.FloorToInt(at.Z))).ToList();
            var own = door.Squares[run.Length / 2];
            door._skirtTile = own + new Vector2I(margin, margin);
            door._floor = RoomScenery.Grounded(run.Middle + run.Inward, heights, margin).Y;
            door._walled = !theme.WallsAreTrees;
            if (door._walled)
            {
                door._top = layout.GetCornerHeights(door._skirtTile.X, door._skirtTile.Y).MaxHeight * heights.HeightScale - door._floor;
                door.SignWall(layout);
            }
            else door.Grow(layout, heights);
            door.Draughts(layout);
            yield return door;
        }
    }

    // ───────────────────────────── in the open ─────────────────────────────

    private void Grow(MapLayout layout, TerrainHeightMap heights)
    {
        string path = $"{Folder}{_biome}.tres";
        if (!ResourceLoader.Exists(path)) return;
        var run = new ClosedExits.Run(_run.Middle, _run.Inward, _run.Length);
        var lit = new List<GeometryInstance3D>();
        foreach (var pieces in ResourceLoader.Load<RoomDressing>(path).Pieces)
        {
            var places = ClosedExits.Fill(pieces, run, layout.Seed).Select(place => place with { Origin = RoomScenery.Grounded(place.Origin, heights, _margin) }).ToList();
            if (places.Count == 0) continue;
            var drawn = pieces.Draw(places);
            AddChild(drawn);
            // The trail stays.
            if (!pieces.Shadow) continue;
            lit.Add(drawn);
            for (int i = 0; i < places.Count; i++) _grown.Add((drawn.Multimesh, i, places[i], Parted(places[i])));
        }
        Lit = lit.ToArray();
    }

    /// <summary>Where a piece lies once the gap is open: at the nearer side, off the way, leaning out and pressed low.</summary>
    private Transform3D Parted(Transform3D place)
    {
        var from = place.Origin - _run.Middle;
        float x = from.Dot(Along), half = _run.Length * 0.5f, side = x < 0f ? -1f : 1f, share = Mathf.Abs(x) / half;
        float outer = half + Lean * 0.5f + share * 0.35f;
        var at = place.Origin + Along * (side * outer - x) + _run.Inward * (-0.25f * (1f - share));
        var tip = new Basis(_run.Inward, -side * (0.12f + 0.16f * (1f - share)));
        return new Transform3D(tip * place.Basis.Scaled(new Vector3(0.8f, 0.5f, 0.8f)), at);
    }

    // ───────────────────────────── in a wall ─────────────────────────────

    /// <summary>The leaves by where each starts and ends along the wall and which way it goes: two that part, or one where there is wall on one side only.</summary>
    private List<(float From, float To, float Way)> LeavesIn(MapLayout layout)
    {
        float half = _run.Length * 0.5f;
        int need = Mathf.CeilToInt(half), before = Masonry(layout, -1), after = Masonry(layout, 1);
        if (before >= need && after >= need) return new() { (-half, 0f, -half), (0f, half, half) };
        return new() { (-half, half, after >= before ? _run.Length : -_run.Length) };
    }

    /// <summary>The squares of wall in line with the door on one side of it.</summary>
    private int Masonry(MapLayout layout, int side)
    {
        int count = 0;
        while (true)
        {
            var at = _run.Middle + Along * side * (_run.Length * 0.5f + count + 0.5f);
            int x = Mathf.FloorToInt(at.X) + _margin, y = Mathf.FloorToInt(at.Z) + _margin;
            if (!layout.IsInBounds(x, y) || layout.GetTile(x, y) != TileRole.Wall) return count;
            count++;
        }
    }

    private List<(float From, float To, float Way)> _plan = new();

    private void SignWall(MapLayout layout)
    {
        _plan = LeavesIn(layout);
        MapThemes.TryGet(_biome, out var theme);
        var turned = new Node3D { Transform = new Transform3D(new Basis(Vector3.Up, Mathf.Atan2(_run.Inward.X, _run.Inward.Z)), _run.Middle with { Y = _floor }) };
        AddChild(turned);
        var (dark, pale) = (new MeshBuffer(withUv: true, withColor: false), new MeshBuffer(withUv: true, withColor: false));
        foreach (float x in _plan.SelectMany(leaf => new[] { leaf.From, leaf.To }).Distinct()) Joint(dark, pale, x, layout.Seed);
        bool wet = Enumerable.Range(0, _run.Length).All(i => RoleIn(layout, i) != TileRole.Ground);
        if (!wet) Scratches(dark, pale, layout);
        var mesh = dark.ToArrayMesh("secret_sign", MapMaterials.TerrainOverlay(new(0.02f, 0.018f, 0.016f, 0.62f), "secret_dark"));
        pale.AppendTo(mesh, MapMaterials.TerrainOverlay(new(0.62f, 0.58f, 0.5f, 0.2f), "secret_pale"));
        turned.AddChild(new MeshInstance3D { Mesh = mesh, CastShadow = GeometryInstance3D.ShadowCastingSetting.Off });
        _signs.Add(turned);
        _face = Outline(turned, _top);
        _foot = Outline(turned, Mathf.Min(_top, CutawayMap.StubUnits * theme.HeightScale));
        ShowOutline();
    }

    private TileRole RoleIn(MapLayout layout, int i)
    {
        var at = _run.Middle + _run.Inward + Along * (i + 0.5f - _run.Length * 0.5f);
        return layout.GetTile(Mathf.FloorToInt(at.X) + _margin, Mathf.FloorToInt(at.Z) + _margin);
    }

    /// <summary>A joint from the floor to the top of the wall that does not step with the stones.</summary>
    private void Joint(MeshBuffer dark, MeshBuffer pale, float x, int seed)
    {
        const int parts = 9;
        float Bend(int i) => (MapHash.Hash01(i, Mathf.RoundToInt(x * 2f), seed + _skirtTile.X) - 0.5f) * 0.05f;
        for (int i = 0; i < parts; i++)
        {
            float low = _top * i / parts, high = _top * (i + 1) / parts, wide = 0.022f + 0.02f * MapHash.Hash01(i, 7, seed + Mathf.RoundToInt(x * 10f));
            Upright(dark, x + Bend(i), x + Bend(i + 1), wide, low, high, 0.512f);
            Upright(pale, x + Bend(i) + wide + 0.012f, x + Bend(i + 1) + wide + 0.012f, 0.014f, low, high, 0.511f);
        }
    }

    private static void Upright(MeshBuffer to, float below, float above, float half, float low, float high, float z) =>
        TerrainGeometry.AddQuad(to, null, new Vector3(above - half, high, z), new Vector3(above + half, high, z), new Vector3(below + half, low, z), new Vector3(below - half, low, z));

    /// <summary>What the leaves have scraped along the foot of the wall.</summary>
    private void Scratches(MeshBuffer dark, MeshBuffer pale, MapLayout layout)
    {
        // Broken lines in bands, thickest by the joints, where a leaf's edge has run.
        int count = _run.Length * 9;
        for (int i = 0; i < count; i++)
        {
            float Roll(int salt) => MapHash.Hash01(i, salt, layout.Seed + _skirtTile.Y);
            float edge = _plan[i % _plan.Count] is var leaf && i % 4 < 2 ? leaf.From : leaf.To;
            float length = 0.08f + 0.34f * Roll(1) * Roll(7), x = edge + leaf.Way * 0.55f * Roll(2) * Roll(8), z = 0.55f + 0.05f * Mathf.Floor(Roll(3) * 5f) + 0.02f * Roll(4), half = 0.004f + 0.008f * Roll(5), skew = (Roll(6) - 0.5f) * 0.03f;
            float left = Mathf.Max(x - length * 0.5f, -_run.Length * 0.5f + 0.05f), right = Mathf.Min(x + length * 0.5f, _run.Length * 0.5f - 0.05f);
            if (right - left < 0.05f || RoleIn(layout, Mathf.Clamp(Mathf.FloorToInt(x + _run.Length * 0.5f), 0, _run.Length - 1)) != TileRole.Ground) continue;
            var to = i % 5 < 3 ? dark : pale;
            float y = 0.014f + 0.001f * (i % 3);
            TerrainGeometry.AddQuad(to, null, new Vector3(left, y, z - half), new Vector3(right, y, z + skew - half), new Vector3(right, y, z + skew + half), new Vector3(left, y, z + half));
        }
    }

    /// <summary>A clear pane over the door for the line of the interact key to go round.</summary>
    private MeshInstance3D Outline(Node3D turned, float height)
    {
        var pane = new MeshInstance3D
        {
            Mesh = new BoxMesh { Size = new Vector3(_run.Length, height, 0.02f), Material = new StandardMaterial3D { Transparency = BaseMaterial3D.TransparencyEnum.Alpha, AlbedoColor = Colors.Transparent, ShadingMode = BaseMaterial3D.ShadingModeEnum.Unshaded } },
            Position = new Vector3(0f, height * 0.5f, 0.52f),
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
        };
        turned.AddChild(pane);
        return pane;
    }

    /// <summary>Round the whole door, or its foot while the camera has the wall cut down.</summary>
    private void ShowOutline()
    {
        if (_face == null || _foot == null) return;
        bool cut = _cutaway?.CutsNow(_skirtTile.X, _skirtTile.Y) == true;
        if (Lit.Length > 0 && _foot.Visible == cut) return;
        (_face.Visible, _foot.Visible) = (!cut, cut);
        Lit = new GeometryInstance3D[] { cut ? _foot : _face };
    }

    /// <summary>Stand the leaves in the way that <paramref name="ahead"/> has open, as the wall they were part of.</summary>
    public void Part(TerrainStage stage, AheadView ahead)
    {
        if (!_walled || stage.Skirt is not { } shut) return;
        var open = ahead.Skirt.Layout;
        int deep = 0;
        while (true)
        {
            var at = _skirtTile - new Vector2I((int)_run.Inward.X, (int)_run.Inward.Z) * deep;
            if (!open.IsInBounds(at.X, at.Y) || open.GetTile(at.X, at.Y) == TileRole.Wall || shut.Layout.GetTile(at.X, at.Y) != TileRole.Wall) break;
            deep++;
        }
        float top = (_cutaway?.LimitNow(_skirtTile.X, _skirtTile.Y) ?? _floor + _top) - _floor;
        foreach (var (from, to, way) in _plan)
        {
            var one = _run.Middle + Along * from + _run.Inward * 0.5f;
            var other = _run.Middle + Along * to + _run.Inward * (0.5f - Math.Max(1, deep));
            var low = one.Min(other) with { Y = 0f };
            var size = (one - other).Abs() with { Y = top };
            var leaf = new GateMasonry { BiomeId = _biome, Surface = shut.Layout.GetSurface(_skirtTile.X, _skirtTile.Y), WallTop = _top, Position = low with { Y = _floor }, TileShift = new Vector2(low.X + _margin, low.Z + _margin) };
            leaf.Blocks.Add(new Aabb(Vector3.Zero, size));
            // Until it moves, the wall itself shows.
            leaf.Visible = false;
            AddChild(leaf);
            _leaves.Add((leaf, leaf.Position, Along * way));
        }
    }

    // ───────────────────────────── both ─────────────────────────────

    private void Draughts(MapLayout layout)
    {
        var turned = new Transform3D(new Basis(Vector3.Up, Mathf.Atan2(_run.Inward.X, _run.Inward.Z)), _run.Middle with { Y = _floor });
        GpuParticles3D Stand(string path, float z)
        {
            var dust = ResourceLoader.Load<PackedScene>(path).Instantiate<GpuParticles3D>();
            dust.Transform = turned * new Transform3D(Basis.Identity, new Vector3(0f, 0.08f, z));
            AddChild(dust);
            return dust;
        }
        _draught = Stand(DraughtPath, 0.55f);
        _burst = Stand(BurstPath, _walled ? 0.5f : 0f);
        _burst.Scale = new Vector3(_run.Length / 3f, 1f, 1f);
    }

    /// <summary>Open the way. Done when it stands open.</summary>
    public Task Open()
    {
        _at = 0f;
        _opening = new TaskCompletionSource();
        foreach (var sign in _signs) sign.Visible = false;
        foreach (var (leaf, _, _) in _leaves) leaf.Visible = true;
        if (_draught != null) _draught.Emitting = false;
        if (_burst != null) _burst.Restart();
        Audio.SoundBoard.Instance?.Play(_walled ? "sluice" : "rustle");
        return _opening.Task;
    }

    public override void _ExitTree() => _opening?.TrySetResult();

    public override void _Process(double delta)
    {
        if (_at < 0f)
        {
            ShowOutline();
            return;
        }
        if (_at >= 1f) return;
        _at = Mathf.Min(1f, _at + (float)delta / Seconds);
        float back = Mathf.SmoothStep(0f, 1f, Mathf.Min(1f, _at / RecessShare)), slid = Mathf.SmoothStep(0f, 1f, Mathf.Max(0f, (_at - RecessShare) / (1f - RecessShare)));
        foreach (var (leaf, from, way) in _leaves) leaf.Position = from - _run.Inward * Recess * back + Vector3.Down * Drop * back + way * slid;
        foreach (var (drawn, index, from, to) in _grown)
        {
            // The middle goes first.
            float share = Mathf.Abs((from.Origin - _run.Middle).Dot(Along)) / (_run.Length * 0.5f), own = Mathf.Clamp(_at * 1.35f - share * 0.35f, 0f, 1f);
            drawn.SetInstanceTransform(index, from.InterpolateWith(to, 1f - Mathf.Pow(1f - own, 3f)));
        }
        if (_at < 1f) return;
        foreach (var (leaf, _, _) in _leaves) leaf.QueueFree();
        _leaves.Clear();
        _opening?.TrySetResult();
    }
}
