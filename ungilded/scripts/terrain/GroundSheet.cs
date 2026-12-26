using System.Collections.Generic;
using Ungilded.Data;
using Godot;
using PF2e.MapGen;

namespace Ungilded.Terrain;

/// <summary>
/// The painted ground of one board, before it is a texture. <see cref="LoadSheets"/> opens the art on
/// the main thread; <see cref="Paint"/> then works on pixels only, so any thread may run it.
/// <see cref="GroundTextureBaker"/> turns <see cref="Board"/> into the material.
/// </summary>
public sealed class GroundSheet
{
    private readonly MapLayout _layout;
    private readonly MapThemeDefinition _theme;
    private readonly SurfaceType[] _surfaces;
    private readonly Dictionary<string, Image> _sources = new();

    /// <param name="surfaces">The effective-surface grid from <see cref="EffectiveSurfaceGrid"/>,
    /// shared with the mesh builder.</param>
    public GroundSheet(MapLayout layout, MapThemeDefinition theme, SurfaceType[] surfaces)
    {
        _layout = layout;
        _theme = theme;
        _surfaces = surfaces;
    }

    /// <summary>The atlas, <see cref="MapThemeDefinition.TilePx"/> pixels a tile. Null until <see cref="Paint"/>.</summary>
    public Image? Board { get; private set; }

    /// <summary>True when the theme textures any surface. Without one there is nothing to paint.</summary>
    public static bool Paints(MapThemeDefinition theme)
    {
        foreach (var style in theme.Surfaces.Values)
            if (style.HasTopTexture || style.HasCapTexture) return true;
        return false;
    }

    private string? Overlay => _theme.GroundOverlays.GetValueOrDefault(_layout.Name.Replace("_skirt", ""));

    /// <summary>Open every sheet the board draws from, yielding after each one.</summary>
    public IEnumerable<string> LoadSheets()
    {
        for (int y = 0; y < _layout.Height; y++)
        for (int x = 0; x < _layout.Width; x++)
        {
            if (Pick(x, y, out float wetness) is not { } pick || _sources.ContainsKey(Key(pick, wetness))) continue;
            LoadWet(pick, wetness);
            yield return pick;
        }
        if (Overlay is not { } overlay) yield break;
        LoadTile(overlay);
        yield return overlay;
    }

    /// <summary>Paint the board from the open sheets.</summary>
    public void Paint()
    {
        var landmarks = new LandmarkTexturePainter(_layout, _theme.LandmarkStoneColor);
        int tilePx = _theme.TilePx;
        var board = Image.CreateEmpty(_layout.Width * tilePx, _layout.Height * tilePx, false, Image.Format.Rgba8);

        for (int y = 0; y < _layout.Height; y++)
        for (int x = 0; x < _layout.Width; x++)
        {
            var origin = new Vector2I(x * tilePx, y * tilePx);
            if (Pick(x, y, out float wetness) is not { } pick)
            {
                // Untextured surface (water, sand, …): flat theme colour keeps the sheet holeless.
                var flat = MapMaterials.ToGodot(_theme.TopColor(_surfaces[y * _layout.Width + x]));
                flat.A = 1f - wetness;
                board.FillRect(new Rect2I(origin, new Vector2I(tilePx, tilePx)), flat);
                continue;
            }

            // A texture larger than one tile is a field that spans several tiles: each tile takes its
            // own window of it by board position, so the painting runs on across tile edges.
            var source = _sources[Key(pick, wetness)];
            var window = new Vector2I(x * tilePx % Mathf.Max(tilePx, source.GetWidth()),
                y * tilePx % Mathf.Max(tilePx, source.GetHeight()));
            board.BlitRect(source, new Rect2I(window, new Vector2I(tilePx, tilePx)), origin);
            landmarks.Paint(board, _layout, x, y, tilePx);
        }

        GroundTextureTransitions.Blend(board, _layout, _surfaces, tilePx, FieldAt);
        // The skirt lies equally wide on every side of the map.
        if (Overlay is { } overlay)
        {
            var dirt = _sources[overlay];
            board.BlendRect(dirt, new Rect2I(Vector2I.Zero, dirt.GetSize()), (board.GetSize() - dirt.GetSize()) / 2);
        }
        Board = board;
    }

    /// <summary>The painting tile (x, y) draws a window of, or null when its sheet is one tile.</summary>
    private Image? FieldAt(int x, int y) =>
        Pick(x, y, out float wetness) is { } pick && _sources[Key(pick, wetness)] is { } sheet
            && sheet.GetWidth() > _theme.TilePx && sheet.GetHeight() > _theme.TilePx ? sheet : null;

    /// <summary>The sheet tile (x, y) draws from, or null for a surface with no texture.</summary>
    private string? Pick(int x, int y, out float wetness)
    {
        var surface = _surfaces[y * _layout.Width + x];
        var style = _theme.Style(surface);
        bool cap = _layout.GetTile(x, y) == TileRole.Wall && style is { HasCapTexture: true };
        // Wall tops are dry; the walkable floor carries the surface's wetness in the atlas alpha.
        wetness = cap ? 0f : style?.Wetness ?? 0f;
        var variants = cap ? style!.CapTextures : style is { HasTopTexture: true } ? style.TopTextures : null;
        if (variants == null) return null;

        string pick = variants[(int)(MapHash.Hash01(x, y, _layout.Seed) * variants.Length) % variants.Length];
        // Bridge decks: slats run crosswise to the direction of travel, so a bridge running
        // along Z uses the plank tile rotated 90° (its boards are painted vertical).
        return _layout.GetTile(x, y) == TileRole.Bridge && BridgeRunsAlongZ(_layout, x, y) ? pick + RotatedSuffix : pick;
    }

    /// <summary>True when the bridge tile continues north/south (its travel axis is world Z).</summary>
    private static bool BridgeRunsAlongZ(MapLayout layout, int x, int y)
    {
        bool along = IsBridge(layout, x, y - 1) || IsBridge(layout, x, y + 1);
        bool across = IsBridge(layout, x - 1, y) || IsBridge(layout, x + 1, y);
        return along && !across;

        static bool IsBridge(MapLayout l, int x, int y) => l.TileAt(x, y) == TileRole.Bridge;
    }

    private static string Key(string path, float wetness) => wetness <= 0f ? path : $"{path}@wet{wetness:0.00}";

    /// <summary>
    /// Open a tile sheet with its alpha set to 1 - <paramref name="wetness"/>. The ground shader reads
    /// the atlas alpha as wetness, so the value travels with the pixels through the transition
    /// blend. Kept per path and wetness, so each source is rewritten once per board.
    /// </summary>
    private void LoadWet(string path, float wetness)
    {
        var dry = LoadTile(path);
        if (wetness <= 0f) return;

        byte alpha = (byte)Mathf.RoundToInt(Mathf.Clamp(1f - wetness, 0f, 1f) * 255f);
        var data = dry.GetData();
        for (int i = 3; i < data.Length; i += 4) data[i] = alpha;
        _sources[Key(path, wetness)] = Image.CreateFromData(dry.GetWidth(), dry.GetHeight(), false, Image.Format.Rgba8, data);
    }

    /// <summary>Suffix on a tile path requesting the source art rotated 90° (bridge slats).</summary>
    private const string RotatedSuffix = "@rot90";

    /// <summary>
    /// Load one tile / fringe sheet as blit-ready pixels. Goes through
    /// <see cref="ResourceLoader"/> so the art comes from the imported resource, which an exported
    /// PCK contains and a raw-file read does not. A <see cref="RotatedSuffix"/> path loads the base
    /// art and rotates it clockwise. Returns a 1px magenta tile and reports the path when the
    /// resource is missing, so a bad path mis-dresses the board instead of crashing the build.
    /// </summary>
    private Image LoadTile(string path)
    {
        if (_sources.TryGetValue(path, out var cached)) return cached;

        Image img;
        if (path.EndsWith(RotatedSuffix))
        {
            img = (Image)LoadTile(path[..^RotatedSuffix.Length]).Duplicate();
            img.Rotate90(ClockDirection.Clockwise);
        }
        else
        {
            img = ResourceLoader.Load<Texture2D>(path)?.GetImage()!;
            if (img == null)
            {
                GD.PushError($"[GroundTextureBaker] ground texture missing at {path}; tile is blank.");
                img = Image.CreateEmpty(_theme.TilePx, _theme.TilePx, false, Image.Format.Rgba8);
                img.Fill(Colors.Magenta);
            }
            else
            {
                // A VRAM-compressed re-import (detect_3d) would hand back block-compressed pixels
                // that GetPixel/BlitRect cannot read. Decompress first, then normalise the format.
                if (img.IsCompressed())
                    img.Decompress();
                img.Convert(Image.Format.Rgba8);
            }
        }
        _sources[path] = img;
        return img;
    }
}
