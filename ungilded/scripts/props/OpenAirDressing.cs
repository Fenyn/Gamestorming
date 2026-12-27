using System;
using System.Collections.Generic;
using Godot;
using Ungilded.Look;
using Ungilded.Terrain;
using Ungilded.World;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Props;

/// <summary>The props of a field under the open sky: the chests, and the flowers that fill a flower patch.</summary>
[Tool]
public partial class OpenAirDressing : LookDressing
{
    /// <summary>The chest models of the sewer (<see cref="SewerDressing.ChestModel"/>).</summary>
    [Export] public PackedScene? ChestModel { get; set; }
    [Export] public PackedScene? ChestOpenModel { get; set; }
    [Export] public Shader? MeshShader { get; set; }

    [Export] public Godot.Collections.Array<DecorSprite> Flowers { get; set; } = new();

    /// <summary>Flowers on each tile of a patch.</summary>
    [Export] public int FlowersPerTile { get; set; } = 3;

    private const int SaltAt = 0x3F1, SaltAcross = 0x3F2, SaltPick = 0x3F3;

    /// <summary>How far from the middle of its tile a flower stands, tiles.</summary>
    private const float FlowerSpread = 0.42f;

    /// <summary>How far back in its tile a chest stands, tiles, so the party has room before it.</summary>
    private const float ChestBack = 0.25f;

    private Node3D? _props;
    private DecorPainter? _painter;
    private readonly Dictionary<Vector2I, Node3D> _chests = new();

    public override void Dress(DressingContext context, Func<float, float> haloShade)
    {
        Clear();
        _props = new Node3D { Name = "OpenAirProps" };
        AddChild(_props);
        _painter ??= new DecorPainter(null, null, MeshShader);
        foreach (var site in context.Props ?? Array.Empty<PropSite>())
            if (site.Kind == PropKind.Chest && ChestModel != null)
                _chests[site.Tile] = Stand(ChestModel, At(context, site.Tile, new Vector2(0f, -ChestBack)));
        if (Flowers.Count == 0) return;
        var models = new SceneryBatch();
        // The skirt holds the board and what shows of the next maps.
        var land = context.Skirt;
        for (int y = 0; y < land.Layout.Height; y++)
            for (int x = 0; x < land.Layout.Width; x++)
                if (land.Layout.GetFeatureLabel(x, y) == OpenAir.FlowersLabel) Plant(context, models, x - land.Margin, y - land.Margin);
        models.Build(_props);
    }

    public override void Clear()
    {
        _chests.Clear();
        if (_props == null) return;
        RemoveChild(_props);
        _props.QueueFree();
        _props = null;
    }

    public override Node3D? ThingAt(Vector2I tile) => _chests.GetValueOrDefault(tile);

    public override void OpenChest(Vector2I tile)
    {
        if (ChestOpenModel == null || !_chests.Remove(tile, out var closed)) return;
        Stand(ChestOpenModel, closed.Position);
        closed.QueueFree();
    }

    private Node3D Stand(PackedScene model, Vector3 at)
    {
        var node = model.Instantiate<Node3D>();
        // The chest's front faces −Z in the model.
        node.Transform = new Transform3D(Basis.LookingAt(Vector3.Back, Vector3.Up), at);
        _props!.AddChild(node);
        _painter!.PaintModel(node);
        return node;
    }

    private void Plant(DressingContext context, SceneryBatch models, int x, int y)
    {
        int seed = context.Board.Seed;
        for (int i = 0; i < FlowersPerTile; i++)
        {
            var def = Flowers[(int)(MapHash.Hash01(x + i * 31, y, seed + SaltPick) * Flowers.Count) % Flowers.Count];
            if (def.Texture is not { } texture) continue;
            var off = new Vector2(MapHash.Hash01(x + i * 17, y, seed + SaltAt), MapHash.Hash01(x, y + i * 17, seed + SaltAcross)) * 2f - Vector2.One;
            if (SceneryCatalog.For(texture.ResourcePath, authoredRoom: false) is { } model)
            {
                models.Add(model, At(context, new Vector2I(x, y), off * FlowerSpread), def.Size, 0f, MapHash.Hash01(x + i * 13, y, seed + SaltPick + 1));
                continue;
            }
            var sprite = new Sprite3D
            {
                Texture = texture, PixelSize = def.Size / texture.GetHeight(), Modulate = def.Tint,
                Billboard = BaseMaterial3D.BillboardModeEnum.FixedY, CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
                Position = At(context, new Vector2I(x, y), off * FlowerSpread) + Vector3.Up * (def.Size * 0.5f),
            };
            PixelSprite.Configure(sprite);
            _props!.AddChild(sprite);
        }
    }

    private static Vector3 At(DressingContext context, Vector2I tile, Vector2 off)
    {
        int margin = context.Skirt.Margin;
        float height = context.SkirtHeights.SampleY(new PF2eVec(tile.X + margin, tile.Y + margin), 0.5f + off.X, 0.5f + off.Y);
        return new Vector3(tile.X + 0.5f + off.X, height, tile.Y + 0.5f + off.Y);
    }
}
