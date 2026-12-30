using System.Collections.Generic;
using Godot;
using PF2e.MapGen;
using Ungilded.Props;
using PF2eVec = PF2e.Vector2Int;

namespace Ungilded.Terrain;

/// <summary>
/// HD-2D tile dressing: scatters small pixel-art sprites — grass tufts, stones, flowers, mushrooms —
/// over the battlefield's walkable tiles, so the board reads as painted ground rather than bare
/// colour fields. The sprites are Winlu-derived crops (assets/sprites/decor/) rendered exactly like
/// the unit tokens: Y-billboard Sprite3D, nearest filtering, alpha scissor, unshaded. Flower patches
/// are the exception — they lie flat on the tile surface instead of billboarding.
///
/// The sprite lists themselves are content, so they live with the rest of the biome's look on
/// <see cref="BackdropThemeDefinition.Decor"/>; this class only places what the theme names.
///
/// Placement is deterministic (seeded by the layout, hashed per tile) and role-aware: ordinary
/// ground gets a sparse scatter, difficult terrain gets a dense scrub of tall grass and bushes so
/// the mechanical penalty is visible at a glance. Everything is offset away from the tile centre so
/// a unit standing on the tile keeps clear feet. Visual only — no colliders, no rules.
///
/// The layout it walks is the SKIRT (board plus generated halo), so the same tufts and flowers carry
/// on past the board edge; density tapers outward from full at the board to
/// <see cref="RimDensity"/> at the rim, which stops the halo from out-shouting the playfield.
/// </summary>
public static class TileDecor
{
    private const string BasePath = "res://assets/sprites/decor/";

    /// <summary>Chance an ordinary ground tile gets a decor sprite; a fraction get a second.</summary>
    private const float GroundChance = 0.32f;
    private const float GroundSecondChance = 0.10f;

    /// <summary>Chance a water tile gets a sprite, in a biome whose water grows anything.</summary>
    private const float WaterChance = 0.3f;

    /// <summary>Clumps: tiles across one, the noise at its edge and its heart, what still grows between them, and how far one kind spreads.</summary>
    private const float ClumpTiles = 3f, ClumpEdge = 0.56f, ClumpHeart = 0.64f, StrayChance = 0.05f, RoadThin = 0.2f, KindTiles = 5f, KindMix = 0.3f;

    /// <summary>Difficult terrain always gets two, half the time a third — the density IS the tell.</summary>
    private const float DifficultThirdChance = 0.5f;

    /// <summary>Share of the board's decor density left at the halo's outer ring. The scatter thins
    /// outward from 1.0 at the board edge, so the eye keeps reading the playfield as the near thing.</summary>
    private const float RimDensity = 0.4f;

    /// <summary>Placement offset from tile centre, tiles. The floor keeps unit feet clear; the
    /// ceiling keeps sprites visually inside their own tile.</summary>
    private const float OffsetMin = 0.15f;
    private const float OffsetMax = 0.34f;

    /// <summary>In an authored room a dense bush stands in a corner of its square, this far from the middle each way, no taller than a
    /// knee, so that nobody stands in it. One to a square.</summary>
    private const float CornerOffset = 0.37f, CornerHeight = 0.42f;

    /// <summary>Billboards sink slightly so baked ground-contact pixels nestle into the surface.</summary>
    private const float BillboardSink = 0.03f;

    /// <summary>Flat patches hover just off the surface to dodge z-fighting with the tile top.</summary>
    private const float FlatLift = 0.02f;

    // Distinct hash streams per decision so adding a roll never reshuffles unrelated tiles.
    private const int SaltPlace = 101;
    private const int SaltPick = 202;
    private const int SaltOffset = 303;
    private const int SaltAngle = 404;
    private const int SaltFlip = 505;
    private const int SaltTaper = 606;

    /// <summary>
    /// Build the decor scatter for one rendered layout, or null when the theme has no decor set.
    /// <paramref name="layout"/> is the skirt (board plus halo) with <paramref name="gridWidth"/> x
    /// <paramref name="gridHeight"/> its size and <paramref name="heightMap"/> its heights, all in
    /// SKIRT coordinates; <paramref name="margin"/> is the halo width, which both places the result
    /// back on the board's own origin and drives the outward density taper. A null layout (the flat
    /// dev board) treats every tile as ordinary ground at a reduced density. <paramref name="bareRoads"/>
    /// leaves dirt empty: on a walked field it is a road. <paramref name="bare"/> names board tiles that stay empty.
    /// Without <paramref name="bones"/> none of the theme's bones lie about.
    /// </summary>
    public static DecorScatter? Build(
        BackdropThemeDefinition theme,
        MapLayout? layout,
        int gridWidth,
        int gridHeight,
        TerrainHeightMap heightMap,
        int margin = 0,
        System.Func<int, float>? haloShade = null,
        bool bareRoads = false,
        IReadOnlySet<Vector2I>? bare = null,
        bool bones = true)
    {
        if (theme.Decor is not { } set)
            return null;
        if (!bones) set = new DecorSet { Ground = NoBones(set.Ground), Difficult = NoBones(set.Difficult), Deep = set.Deep, Shallow = set.Shallow };
        float density = theme.DecorDensity;

        // The whole scatter is placed in layout tile space and then shifted like the terrain mesh,
        // so a halo tile's sprite lands over the halo tile that carries its height.
        var root = new DecorScatter { Name = "TileDecor", Position = new Vector3(-margin, 0f, -margin) };
        int seed = layout?.Seed ?? 0;
        var textures = new Dictionary<string, Texture2D>();
        var models = new SceneryBatch();

        for (int y = 0; y < gridHeight; y++)
        for (int x = 0; x < gridWidth; x++)
        {
            TileRole role = layout?.GetTile(x, y) ?? TileRole.Ground;
            var surface = layout?.GetSurface(x, y);
            if (surface == SurfaceType.Wood || surface == SurfaceType.Ice || surface == SurfaceType.Stone && !theme.DecorOnStone) continue;
            if (bareRoads && surface == SurfaceType.Dirt) continue;
            if (bare?.Contains(new Vector2I(x - margin, y - margin)) == true) continue;
            if (layout?.Holds(x, y, SquareFeature.Object | SquareFeature.Refuse | SquareFeature.Web) == true) continue;
            if (x < margin && RoomBackdrops.IsOpenWest(layout?.RoomId)) continue;
            float taper = Taper(x, y, gridWidth, gridHeight, margin);
            int count;
            DecorDef[] defs;
            switch (role)
            {
                case TileRole.Ground:
                    defs = set.Ground;
                    float chance = (layout == null ? GroundChance * 0.6f : GroundChance) * density;
                    // Broad patches leave breathing room around the main landforms.
                    float phase = (uint)seed % 997 * 0.017f;
                    float patch = 0.5f + 0.5f * Mathf.Sin(x * 0.41f + y * 0.23f + phase)
                        * Mathf.Sin(y * 0.33f - x * 0.19f - phase);
                    chance *= 0.35f + patch * 1.3f;
                    float roll = MapHash.Hash01(x, y, seed + SaltPlace);
                    if (theme.DecorInClumps)
                    {
                        float thick = SkirtRelief.Noise(x / ClumpTiles, y / ClumpTiles, seed + SaltPlace) - (surface == SurfaceType.Dirt ? RoadThin : 0f);
                        count = thick > ClumpHeart ? 3 : thick > ClumpEdge ? (roll < 0.5f ? 2 : 1) : roll < StrayChance ? 1 : 0;
                        break;
                    }
                    count = roll < chance ? (MapHash.Hash01(x, y, seed + SaltPlace + 1) < GroundSecondChance * density ? 2 : 1) : 0;
                    break;
                case TileRole.DifficultTerrain:
                    var thicket = margin > 0 && Ring(x, y, gridWidth, gridHeight, margin) == 0
                        ? RoomBackdrops.Thicket(layout?.RoomId, gridHeight - margin - 1 - y) : null;
                    defs = thicket ?? set.Difficult;
                    count = thicket != null ? 3 : MapHash.Hash01(x, y, seed + SaltPlace) < DifficultThirdChance ? 3 : 2;
                    break;
                case TileRole.Water when set.Deep.Length + set.Shallow.Length > 0:
                    defs = layout?.Holds(x, y, SquareFeature.DeepWater) == true ? set.Deep : set.Shallow;
                    count = defs.Length > 0 && MapHash.Hash01(x, y, seed + SaltPlace) < WaterChance ? 1 : 0;
                    break;
                default:
                    continue;
            }

            count = Thin(count, taper, MapHash.Hash01(x, y, seed + SaltTaper));
            // Halo decor darkens with the terrain under it (look_halo.gdshaderinc), as halo trees do.
            float shade = haloShade?.Invoke(Ring(x, y, gridWidth, gridHeight, margin)) ?? 1f;
            for (int i = 0; i < count; i++)
                PlaceOne(root, models, defs, textures, layout, heightMap, x, y, seed, i, shade, theme.LitProps, defs != set.Difficult && role == TileRole.DifficultTerrain, theme.DecorInClumps);
        }

        root.Models.AddRange(SceneryGlow.Light(models.Build(root)));
        return root;
    }

    private static DecorDef[] NoBones(DecorDef[] defs) => System.Array.FindAll(defs, def => !def.Bones);

    /// <summary>
    /// Density multiplier for one tile: 1.0 anywhere on the board, falling linearly to
    /// <see cref="RimDensity"/> at the halo's outer ring. Ring distance is Chebyshev from the board
    /// rectangle, which sits inset by <paramref name="margin"/> on every side.
    /// </summary>
    private static float Taper(int x, int y, int gridWidth, int gridHeight, int margin)
        => margin <= 0 ? 1f : Mathf.Lerp(1f, RimDensity, (float)Ring(x, y, gridWidth, gridHeight, margin) / margin);

    /// <summary>Chebyshev distance in tiles from the board rectangle; 0 on the board.</summary>
    private static int Ring(int x, int y, int gridWidth, int gridHeight, int margin)
    {
        if (margin <= 0) return 0;
        int dx = Mathf.Max(Mathf.Max(margin - x, x - (gridWidth - margin - 1)), 0);
        int dy = Mathf.Max(Mathf.Max(margin - y, y - (gridHeight - margin - 1)), 0);
        return Mathf.Max(dx, dy);
    }

    /// <summary>Scale a sprite count by the taper, resolving the fraction with a hashed roll so the
    /// thinning is per-tile rather than a hard step. Taper 1.0 returns the count unchanged.</summary>
    private static int Thin(int count, float taper, float roll)
    {
        float wanted = count * taper;
        int whole = (int)wanted;
        return roll < wanted - whole ? whole + 1 : whole;
    }

    private static void PlaceOne(
        DecorScatter root,
        SceneryBatch models,
        DecorDef[] defs,
        Dictionary<string, Texture2D> textures,
        MapLayout? layout,
        TerrainHeightMap heightMap,
        int x,
        int y,
        int seed,
        int index,
        float shade,
        bool lit,
        bool fill,
        bool clumped)
    {
        float pick = MapHash.Hash01(x + index * 73, y, seed + SaltPick);
        if (clumped) pick = Mathf.PosMod(SkirtRelief.Noise(x / KindTiles, y / KindTiles, seed + SaltPick) * 2f + pick * KindMix, 1f);
        var def = PickWeighted(defs, pick);

        Vector2? corner = null;
        if (def.Dense && layout?.RoomId != null)
        {
            corner = index == 0 ? CornerFor(layout, x, y, seed) : null;
            if (corner == null) def = defs[0];
            else def = def with { Height = CornerHeight };
        }

        // Flat patches need a level surface; on a sloped tile fall back to the first billboard def.
        if (def.Flat && layout != null && layout.GetCornerHeights(x, y).HeightSpan != 0)
            def = defs[0];

        if (!textures.TryGetValue(def.Texture, out var tex))
        {
            tex = GD.Load<Texture2D>(BasePath + def.Texture);
            if (tex == null)
            {
                GD.PushError($"[TileDecor] decor texture missing at {BasePath + def.Texture}; tile is left bare.");
                return;
            }
            textures[def.Texture] = tex;
        }

        // Offset from tile centre: hashed angle, hashed radius inside the keep-clear ring. The
        // radius ceiling shrinks by the sprite's half-width so nothing overhangs the tile — a tuft
        // poking past a cliff lip or over water reads as a glitch, not as ground cover.
        float halfWidth = def.Flat
            ? def.Height * 0.5f * 1.45f // rotated square: corners swing out to the half-diagonal
            : def.Height * tex.GetWidth() / tex.GetHeight() * 0.5f;
        // A thicket fills its square and leans over the edge.
        float maxRadius = fill || clumped ? OffsetMax : Mathf.Min(OffsetMax, 0.5f - halfWidth - 0.04f);
        float minRadius = Mathf.Min(OffsetMin, Mathf.Max(0f, maxRadius));
        float angle = (fill ? index / 3f + 0.3f * MapHash.Hash01(x, y, seed + SaltAngle) : MapHash.Hash01(x + index * 31, y, seed + SaltAngle)) * Mathf.Tau;
        float radius = minRadius
            + MapHash.Hash01(x, y + index * 57, seed + SaltOffset) * Mathf.Max(0f, maxRadius - minRadius);
        var tile = new PF2eVec(x, y);
        Vector3 pos = GridSpace.GridToWorld(tile, heightMap)
            + (corner is { } at ? new Vector3(at.X, 0f, at.Y) : new Vector3(Mathf.Cos(angle) * radius, 0f, Mathf.Sin(angle) * radius));

        pos.Y = heightMap.SampleY(tile, pos.X - x, pos.Z - y);

        if (SceneryCatalog.For(def.Texture, layout?.RoomId != null) is { } model)
        {
            models.Add(model, pos, def.Height, MapHash.Hash01(x + index * 11, y, seed + SaltFlip), MapHash.Hash01(x, y + index * 19, seed + SaltAngle + 1));
            return;
        }

        var sprite = new Sprite3D
        {
            Texture = tex,
            PixelSize = def.Height / tex.GetHeight(),
            CastShadow = GeometryInstance3D.ShadowCastingSetting.Off,
            Modulate = new Color(shade, shade, shade),
        };
        // Same pixel-art draw rules as the unit tokens (see PixelSprite).
        PixelSprite.Configure(sprite);
        sprite.Shaded = lit;

        if (def.Flat)
        {
            sprite.Axis = Vector3.Axis.Y;
            sprite.RotateY(MapHash.Hash01(x, y + index * 19, seed + SaltAngle + 1) * Mathf.Tau);
            sprite.Position = pos + new Vector3(0f, FlatLift, 0f);
        }
        else
        {
            sprite.Billboard = BaseMaterial3D.BillboardModeEnum.FixedY;
            sprite.FlipH = MapHash.Hash01(x + index * 11, y, seed + SaltFlip) < 0.5f;
            sprite.Position = pos + new Vector3(0f, def.Height * 0.5f - BillboardSink, 0f);
        }

        root.AddChild(sprite);
        root.Sprites.Add(sprite);
    }

    /// <summary>A corner of the square where the ground is level all round and the other squares are open too, or null.</summary>
    private static Vector2? CornerFor(MapLayout layout, int x, int y, int seed)
    {
        int first = (int)(MapHash.Hash01(x, y, seed + SaltOffset) * 4f);
        for (int i = 0; i < 4; i++)
        {
            int turn = (first + i) % 4, dx = turn is 0 or 3 ? 1 : -1, dy = turn < 2 ? 1 : -1;
            float level = layout.GetCornerHeights(x, y).MaxHeight;
            if (Level(x, y) && Level(x + dx, y) && Level(x, y + dy) && Level(x + dx, y + dy)) return new Vector2(dx, dy) * CornerOffset;

            bool Level(int at, int down) => layout.IsInBounds(at, down) && (layout.GetTile(at, down) is TileRole.Ground or TileRole.DifficultTerrain)
                && layout.GetCornerHeights(at, down) is { HeightSpan: 0 } heights && heights.MaxHeight == level;
        }
        return null;
    }

    private static DecorDef PickWeighted(DecorDef[] defs, float roll)
    {
        float total = 0f;
        foreach (var d in defs) total += d.Weight;
        float target = roll * total;
        foreach (var d in defs)
        {
            target -= d.Weight;
            if (target <= 0f) return d;
        }
        return defs[^1];
    }
}
