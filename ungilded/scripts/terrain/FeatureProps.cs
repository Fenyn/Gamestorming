using System.Collections.Generic;
using Godot;
using PF2e.MapGen;
using Ungilded.Props;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>Stands the props of a room's square features (webs, refuse, boulders, crates) on their squares, as the theme's
/// <see cref="BackdropThemeDefinition.Features"/> names them. Visual only: the rules read the same features from the grid.</summary>
public static class FeatureProps
{
    private const string BasePath = "res://assets/sprites/decor/";
    private const float FlatLift = 0.02f, Sink = 0.03f, ScatterRadius = 0.34f;
    private const int SaltPiece = 911, SaltScatter = 922, SaltAngle = 933, SaltFlip = 944;

    /// <summary>The props of <paramref name="layout"/>, or null when none of its squares holds one. The layout is the skirt, its
    /// board <paramref name="margin"/> tiles in. Nothing stands on the board squares in <paramref name="own"/>.</summary>
    public static Node3D? Build(BackdropThemeDefinition theme, MapLayout? layout, TerrainHeightMap heights, int margin, IReadOnlySet<Vector2I>? own = null)
    {
        if (theme.Features == null || layout?.Features == null) return null;
        var looks = RoomBackdrops.LooksFor(theme.Features, layout.RoomId);
        var root = new Node3D { Name = "FeatureProps", Position = new Vector3(-margin, 0f, -margin) };
        var models = new SceneryBatch();
        for (int y = 0; y < layout.Height; y++)
            for (int x = 0; x < layout.Width; x++)
                foreach (var (feature, look) in looks)
                    if (layout.Holds(x, y, feature) && own?.Contains(new Vector2I(x - margin, y - margin)) != true && !(feature == SquareFeature.Object && layout.Holds(x, y, SquareFeature.Tall | SquareFeature.Covered))) Dress(root, models, theme, look, layout, heights, x, y, RoomBackdrops.OwnSquare(layout.RoomId, x - margin, layout.Height - margin - 1 - y));
        models.Build(root);
        if (root.GetChildCount() > 0) return root;
        root.QueueFree();
        return null;
    }

    private static void Dress(Node3D root, SceneryBatch models, BackdropThemeDefinition theme, FeatureLook look, MapLayout layout, TerrainHeightMap heights, int x, int y, DecorDef? own)
    {
        int seed = layout.Seed;
        if (own is { } prop)
        {
            Place(prop, 0f, SaltAngle);
            return;
        }
        Place(Pick(look.Pieces, MapHash.Hash01(x, y, seed + SaltPiece)), look.Jitter * MapHash.Hash01(y, x, seed + SaltPiece), SaltAngle);
        if (look.Scatter.Length > 0 && MapHash.Hash01(x, y, seed + SaltScatter) < look.ScatterChance)
            Place(Pick(look.Scatter, MapHash.Hash01(y, x, seed + SaltScatter)), ScatterRadius, SaltAngle + 1);

        void Place(DecorDef def, float radius, int salt)
        {
            float angle = MapHash.Hash01(x, y, seed + salt) * Mathf.Tau;
            var tile = new PF2eVec(x, y);
            var at = GridSpace.GridToWorld(tile, heights) + new Vector3(Mathf.Cos(angle) * radius, 0f, Mathf.Sin(angle) * radius);
            at.Y = heights.SampleY(tile, at.X - x, at.Z - y);
            if (SceneryCatalog.For(def.Texture, layout.RoomId != null) is { } model)
            {
                models.Add(model, at, def.Height, MapHash.Hash01(x, y, seed + SaltFlip + salt), MapHash.Hash01(x, y, seed + salt));
                return;
            }
            var texture = GD.Load<Texture2D>(BasePath + def.Texture);
            if (texture == null) return;
            var sprite = new Sprite3D { Texture = texture, PixelSize = def.Height / texture.GetHeight(), CastShadow = GeometryInstance3D.ShadowCastingSetting.Off };
            PixelSprite.Configure(sprite);
            sprite.Shaded = theme.LitProps;
            if (def.Flat)
            {
                sprite.Axis = Vector3.Axis.Y;
                sprite.RotateY(angle);
                sprite.Position = at + new Vector3(0f, FlatLift, 0f);
            }
            else
            {
                sprite.Billboard = BaseMaterial3D.BillboardModeEnum.FixedY;
                sprite.FlipH = own == null && MapHash.Hash01(x, y, seed + SaltFlip + salt) < 0.5f;
                sprite.Position = at + new Vector3(0f, def.Height * 0.5f - Sink, 0f);
            }
            root.AddChild(sprite);
        }
    }

    private static DecorDef Pick(DecorDef[] defs, float roll)
    {
        float total = 0f;
        foreach (var def in defs) total += def.Weight;
        float target = roll * total;
        foreach (var def in defs)
            if ((target -= def.Weight) <= 0f) return def;
        return defs[^1];
    }
}
