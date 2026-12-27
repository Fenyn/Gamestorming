using System.Collections.Generic;
using System.Linq;
using Godot;

namespace Ungilded.Terrain;

/// <summary>The deep land round a walked map in the open: the woods past the first few rings, the hills past those, and the
/// haze over both.</summary>
public partial class TerrainStage
{
    /// <summary>The maps that join the next builds at their roads, for a walked map in the open; it then stands in deep woods
    /// (<see cref="FieldSkirt"/>). Null for the halo of a battle board.</summary>
    public IReadOnlyList<NeighbourMap>? Neighbours { get; set; }

    /// <summary>Metres from the camera where the haze begins and where it is full, and the share it then hides.</summary>
    [Export] public float HazeBeginMetres { get; set; } = 8f;
    [Export] public float HazeEndMetres { get; set; } = 115f;
    [Export(PropertyHint.Range, "0,1,0.05")] public float HazeShare { get; set; } = 0.5f;

    /// <summary>Light on the trees round the map, so the open ground and the gaps stand out. A neighbour's own trees keep theirs.</summary>
    [Export(PropertyHint.Range, "0,1,0.05")] public float WoodsLight { get; set; } = 0.8f;

    /// <summary>The grass of the far hills.</summary>
    [Export] public Color HillGrass { get; set; } = new(0.36f, 0.47f, 0.2f);

    /// <summary>Metres round the units of a fight, and over them, that the woods leave in view.</summary>
    private const float SightMetres = 1.5f, SightHeight = 2f;

    /// <summary>Metres of made land on every side of a map in the open.</summary>
    public int LandMetres => FieldSkirt.Margin;

    /// <summary>World metres of one corner unit on the current build.</summary>
    public float UnitMetres { get; private set; }

    private WoodsBatch? _woods;
    private MeshInstance3D? _hills;

    private float WoodShade(int ring) => WoodsLight;

    /// <summary>World height of the drawn ground under <paramref name="at"/>, on the board or in the land round it.</summary>
    public float GroundAt(Vector3 at)
    {
        if (Skirt is not { } skirt) return at.Y;
        var local = ToLocal(at) + new Vector3(skirt.Margin, 0f, skirt.Margin);
        var tile = GridSpace.WorldToGrid(local);
        return GlobalPosition.Y + _skirtHeights.SampleY(tile, local.X - tile.x, local.Z - tile.y);
    }

    private void StartWoods(int margin)
    {
        _woods = new WoodsBatch { Name = "Woods", Cut = _fader?.Cut, Position = new Vector3(-margin, 0f, -margin) };
        AddChild(_woods);
    }

    private void RaiseHills(SkirtResult skirt, TreeMix mix)
    {
        var hills = new FarHills(skirt, _skirtHeights);
        TreeScatter.Wood(hills, mix, WoodsLight, _woods!);
        _woods!.Build();
        _hills = hills.Build(new StandardMaterial3D { AlbedoColor = HillGrass, VertexColorUseAsAlbedo = true, Roughness = 1f, SpecularMode = BaseMaterial3D.SpecularModeEnum.Disabled }, skirt.Margin);
        AddChild(_hills);
    }

    private void KeepClearOfWoods(IReadOnlyList<Vector3>? units)
    {
        if (_woods == null || units is not { Count: > 0 }) return;
        var box = units.Aggregate(new Aabb(units[0], Vector3.Zero), (all, unit) => all.Expand(unit)).Grow(SightMetres);
        _woods.KeepInView(new Aabb(box.Position with { Y = box.Position.Y + SightMetres }, box.Size with { Y = box.Size.Y - 2f * SightMetres + SightHeight }));
    }

    private void ClearWoods()
    {
        foreach (var node in new Node3D?[] { _woods, _hills })
        {
            if (node == null) continue;
            RemoveChild(node);
            node.QueueFree();
        }
        _woods = null;
        _hills = null;
    }
}
