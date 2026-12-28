using System.Collections.Generic;
using Godot;

namespace Ungilded.UI;

/// <summary>The condition icons. A 16x16 pixel badge comes first (tools/art/draw_pixel_badges.py). Without one,
/// <see cref="Find"/> gives the art region of the older source icon and <see cref="Tile"/> its baked HUD tile
/// (tools/art/bake_condition_tiles.py). The public repo has no Raven badges, so a clone shows the older ones for those.</summary>
[GlobalClass]
public partial class ConditionIconSet : Resource
{
    [Export] public string[] Names { get; set; } = System.Array.Empty<string>();
    [Export] public Godot.Collections.Array<Texture2D> Textures { get; set; } = new();
    [Export] public Godot.Collections.Array<Texture2D> Tiles { get; set; } = new();
    [Export] public Texture2D? Fallback { get; set; }

    /// <summary>Empty texels around the art in each source icon.</summary>
    [Export] public int ArtMargin { get; set; } = 14;

    /// <summary>Side of the art region: 22 cells of 22 texels.</summary>
    [Export] public int ArtSize { get; set; } = 484;

    /// <summary>Folders of pixel badges, loaded by name so that a missing file is not a broken reference.</summary>
    [Export] public string[] PixelFolders { get; set; } = { "res://assets/ui/conditions/pixel/own/", "res://assets/ui/conditions/pixel/raven/" };

    private readonly Dictionary<string, Texture2D?> _pixels = new();
    private readonly Dictionary<Texture2D, AtlasTexture> _regions = new();

    /// <summary>The 16x16 badge for a condition, the one for "magic" when the set does not know the name, or null.</summary>
    public Texture2D? Pixel(string name)
    {
        string key = Key(name);
        return Load(key) ?? (IndexOf(name) < 0 ? Load("magic") : null);
    }

    private Texture2D? Load(string key)
    {
        if (_pixels.TryGetValue(key, out var known)) return known;
        Texture2D? found = null;
        foreach (string folder in PixelFolders)
            if (found == null && key.Length > 0 && ResourceLoader.Exists($"{folder}{key}.png")) found = GD.Load<Texture2D>($"{folder}{key}.png");
        return _pixels[key] = found;
    }

    /// <summary>The pixel badge, or the source icon cut to its art region.</summary>
    public Texture2D? Find(string name)
    {
        if (Pixel(name) is { } pixel) return pixel;
        int index = IndexOf(name);
        var source = index >= 0 && index < Textures.Count ? Textures[index] : Fallback;
        if (source == null) return null;
        if (!_regions.TryGetValue(source, out var region))
        {
            region = new AtlasTexture { Atlas = source, Region = new Rect2(ArtMargin, ArtMargin, ArtSize, ArtSize) };
            _regions[source] = region;
        }
        return region;
    }

    /// <summary>The pixel badge, the baked HUD tile, or the art region when neither exists.</summary>
    public Texture2D? Tile(string name)
    {
        if (Pixel(name) is { } pixel) return pixel;
        int index = IndexOf(name);
        if (index < 0) index = Fallback == null ? -1 : Textures.IndexOf(Fallback);
        return index >= 0 && index < Tiles.Count ? Tiles[index] : Find(name);
    }

    /// <summary>True for any texture this set hands out: a pixel badge, a source icon, its art region or a tile.</summary>
    public bool Owns(Texture2D texture)
        => _pixels.ContainsValue(texture) || Textures.Contains(texture) || Tiles.Contains(texture) || texture is AtlasTexture atlas && _regions.ContainsValue(atlas);

    public bool Has(string name) => IndexOf(name) >= 0 || Load(Key(name)) != null;

    private int IndexOf(string name) => System.Array.IndexOf(Names, Key(name));

    private static string Key(string name)
    {
        string key = name.Replace("-", "").Replace(" ", "").Replace("_", "").ToLowerInvariant();
        key = key switch { "stupefied" => "stupified", "concealed" => "obscured", "electricity" => "lightning", "feinted" => "offguard", _ => key };
        if (key.StartsWith("persistent")) key = key[10..].Replace("damage", "");
        return key;
    }
}
