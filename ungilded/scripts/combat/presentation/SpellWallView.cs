using System.Collections.Generic;
using System.Linq;
using Godot;
using PF2e.Spellcasting.Walls;
using Ungilded.Fx;
using Ungilded.Terrain;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Combat;

/// <summary>
/// Spell walls and spell objects on the board. Each intact wall section is a box per square it fills
/// and a slab per square edge it runs along; a section at its broken threshold or 0 HP drops to a
/// jagged stub. A wall that deals damage to creatures passing through takes that damage type's
/// colour and glows; a wall whose spell has its own material takes that; any other wall is stone.
/// A new wall comes up as its cast effect fades. Redraws when the registry or its version changes.
/// </summary>
public partial class SpellWallView : Node3D
{
    [Export] public float MetresPerFoot { get; set; } = 0.2f;
    [Export] public float DefaultHeightMetres { get; set; } = 1.6f;
    [Export] public float MaxHeightMetres { get; set; } = 2.4f;
    /// <summary>Gap left on each side of a square-filling section, metres.</summary>
    [Export] public float TileInset { get; set; } = 0.06f;
    [Export] public float EdgeThickness { get; set; } = 0.18f;
    /// <summary>Heights of the two halves of a broken section, as shares of the whole wall.</summary>
    [Export] public Vector2 BrokenHeights { get; set; } = new(0.4f, 0.22f);
    [Export] public Color StoneColor { get; set; } = new(0.56f, 0.53f, 0.49f);
    [Export(PropertyHint.Range, "0,1,0.05")] public float BrokenShade { get; set; } = 0.6f;
    [Export(PropertyHint.Range, "0,1,0.05")] public float EnergyAlpha { get; set; } = 0.6f;
    [Export] public float ObjectSize { get; set; } = 0.45f;
    /// <summary>When a new wall starts to come up and when it stands, in seconds after it is made.</summary>
    [Export] public Vector2 RiseSeconds { get; set; } = new(1.1f, 1.45f);
    [Export] public float TrenchHeight { get; set; } = 0.03f;
    [Export] public Color TrenchColor { get; set; } = new(0.05f, 0.035f, 0.03f);

    /// <summary>What a spell's material leaves standing. Air, shadow and light can be seen through.</summary>
    private static readonly Dictionary<string, Color> Materials = new()
    {
        ["wind"] = new(0.72f, 0.9f, 0.88f, 0.2f), ["shadow"] = new(0.1f, 0.08f, 0.2f, 0.6f),
        ["wood"] = new(0.2f, 0.34f, 0.15f, 0.75f), ["earth"] = new(0.43f, 0.35f, 0.27f),
        ["divine"] = new(1f, 0.87f, 0.5f, 0.25f), ["metal"] = new(0.42f, 0.46f, 0.53f),
    };

    private const int RiseSteps = 10;
    private readonly Dictionary<SpellWall, double> _made = new();
    private double _clock;
    private bool _rising;

    private BoardBlocks _blocks = null!;
    private SpellWallRegistry? _drawn;
    private int _drawnVersion = -1;
    private TerrainHeightMap _height = TerrainHeightMap.Flat;

    /// <summary>Boxes on the board. Dev spikes read it.</summary>
    public int BlockCount => _blocks.Count;

    public override void _Ready() => _blocks = new BoardBlocks(this);

    public void SetHeightMap(TerrainHeightMap height)
    {
        _height = height;
        _drawnVersion = -1;
    }

    public void Tick(SpellWallRegistry? registry, double delta = 0)
    {
        _clock += delta;
        int version = registry?.Version ?? -1;
        if (ReferenceEquals(registry, _drawn) && version == _drawnVersion && !_rising) return;
        _drawn = registry;
        _drawnVersion = version;
        _rising = false;
        foreach (var gone in _made.Keys.Where(wall => wall.Ended || registry == null).ToArray()) _made.Remove(gone);
        if (registry != null)
        {
            foreach (var wall in registry.Walls)
                if (!wall.Ended) DrawWall(wall);
            foreach (var obj in registry.Objects)
                if (obj.IsActive && obj.Tile is { } tile)
                    _blocks.Place(GridSpace.GridToWorld(tile, _height), Vector3.One * ObjectSize,
                        obj.Durability.IsBroken ? Shade(StoneColor) : StoneColor);
        }
        _blocks.Finish();
    }

    private void DrawWall(SpellWall wall)
    {
        var definition = wall.Definition;
        float height = definition.HeightFeet > 0
            ? Mathf.Min(definition.HeightFeet * MetresPerFoot, MaxHeightMetres)
            : DefaultHeightMetres;
        bool energy = definition.PassDamage != null;
        bool trench = wall.SpellId == "dividing-trench";
        if (trench) height = TrenchHeight;
        _made.TryAdd(wall, wall.CarriedOver ? double.NegativeInfinity : _clock);
        float up = (float)Mathf.Clamp((_clock - _made[wall] - RiseSeconds.X) / (RiseSeconds.Y - RiseSeconds.X), 0, 1);
        if (up < 1) _rising = true;
        height *= Mathf.Max(0.01f, Mathf.Floor(up * RiseSteps) / RiseSteps);
        Color? material = trench ? TrenchColor
            : SpellVfxCatalog.Find(wall.SpellId ?? "")?.Cast is { } cast && Materials.TryGetValue(cast, out var own) ? own : null;
        if (material != null) energy = false;
        var baseColor = material ?? (energy ? (DamageColors.For(definition.PassDamageType) ?? StoneColor) with { A = EnergyAlpha } : StoneColor);
        foreach (var section in wall.Sections)
        {
            if (section.Removed) continue;
            bool broken = section.Durability is { } d && (d.IsBroken || d.IsDestroyed);
            var color = broken ? Shade(baseColor) : baseColor;
            foreach (var tile in section.Tiles)
                DrawSquare(tile, height, broken, color, energy);
            foreach (var edge in section.Edges)
                DrawEdge(edge, height, broken, color, energy);
        }
    }

    private void DrawSquare(PF2eVec tile, float height, bool broken, Color color, bool glow)
    {
        var foot = GridSpace.GridToWorld(tile, _height);
        float side = 1f - TileInset * 2f;
        if (!broken)
        {
            _blocks.Place(foot, new Vector3(side, height, side), color, glow);
            return;
        }
        float half = side * 0.5f;
        _blocks.Place(foot + new Vector3(-half * 0.5f, 0f, 0f), new Vector3(half, height * BrokenHeights.X, side), color, glow);
        _blocks.Place(foot + new Vector3(half * 0.5f, 0f, 0f), new Vector3(half, height * BrokenHeights.Y, side), color, glow);
    }

    private void DrawEdge(WallEdge edge, float height, bool broken, Color color, bool glow)
    {
        var (from, to) = edge.Segment;
        // Segment points put a square's centre at its grid position; world squares centre on +0.5.
        var a = new Vector3(from.x + 0.5f, 0f, from.y + 0.5f);
        var b = new Vector3(to.x + 0.5f, 0f, to.y + 0.5f);
        float y = Mathf.Max(_height.CenterY(edge.A), _height.CenterY(edge.B));
        var centre = ((a + b) * 0.5f) with { Y = y };
        bool alongZ = Mathf.IsEqualApprox(a.X, b.X);
        float length = alongZ ? Mathf.Abs(b.Z - a.Z) : Mathf.Abs(b.X - a.X);
        Vector3 Size(float l, float h) => alongZ ? new Vector3(EdgeThickness, h, l) : new Vector3(l, h, EdgeThickness);
        if (!broken)
        {
            _blocks.Place(centre, Size(length, height), color, glow);
            return;
        }
        float half = length * 0.5f;
        var step = alongZ ? new Vector3(0f, 0f, half * 0.5f) : new Vector3(half * 0.5f, 0f, 0f);
        _blocks.Place(centre - step, Size(half, height * BrokenHeights.X), color, glow);
        _blocks.Place(centre + step, Size(half, height * BrokenHeights.Y), color, glow);
    }

    private Color Shade(Color c) => new(c.R * BrokenShade, c.G * BrokenShade, c.B * BrokenShade, c.A);
}
