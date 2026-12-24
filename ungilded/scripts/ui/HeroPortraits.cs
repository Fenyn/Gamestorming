using System.Collections.Generic;
using Ungilded.Data;
using Godot;

namespace Ungilded.UI;

/// <summary>
/// Card-sized portraits cut from the frame the board draws while a hero idles, so a card and its
/// token show the same character in the same pose. An authored hero folder crops its first idle
/// frame (<see cref="UnitPortraits"/>); a Mana Seed hero crops the south-facing stand frame
/// (row <see cref="ManaSeedSheet.RowSouth"/>, column 0) of its movement page.
///
/// One <see cref="AtlasTexture"/> per sprite folder, cached, so a hero who changes outfit changes face: the party strip and the roster card both ask
/// for the same portrait, and neither should re-read the page.
/// </summary>
public static class HeroPortraits
{
    private static readonly Dictionary<string, Texture2D?> Cache = new();
    private static readonly Dictionary<string, Texture2D?> Faces = new();

    /// <summary>Head-and-shoulders square of the same stand frame, for timeline tiles and unit
    /// cards; null when the sheet is missing.</summary>
    public static Texture2D? Face(string characterId)
    {
        string folder = HeroSpriteMap.FolderFor(characterId);
        if (Faces.TryGetValue(folder, out var cached)) return cached;
        if (HeroSpriteMap.IsAuthored(folder)) return Faces[folder] = UnitPortraits.SpriteFace(folder);
        string path = ManaSeedSheet.SheetPath(folder, ManaSeedSheet.WalkPage);
        var page = ResourceLoader.Exists(path) ? GD.Load<Texture2D>(path) : null;
        Texture2D? face = page == null ? null : new AtlasTexture
        {
            Atlas = page,
            Region = new Rect2(
                ManaSeedSheet.FaceX,
                ManaSeedSheet.RowSouth * ManaSeedSheet.CellPx + ManaSeedSheet.FaceY,
                ManaSeedSheet.FaceSize, ManaSeedSheet.FaceSize),
        };
        Faces[folder] = face;
        return face;
    }

    /// <summary>Portrait for a hero id, or null when its sheet is missing.</summary>
    public static Texture2D? For(string characterId)
    {
        string folder = HeroSpriteMap.FolderFor(characterId);
        if (Cache.TryGetValue(folder, out var cached)) return cached;

        if (HeroSpriteMap.IsAuthored(folder)) return Cache[folder] = UnitPortraits.FigurePortrait(folder);
        string path = ManaSeedSheet.SheetPath(folder, ManaSeedSheet.WalkPage);
        var page = ResourceLoader.Exists(path) ? GD.Load<Texture2D>(path) : null;
        Texture2D? portrait = page == null ? null : new AtlasTexture
        {
            Atlas = page,
            Region = new Rect2(
                ManaSeedSheet.PortraitX,
                ManaSeedSheet.RowSouth * ManaSeedSheet.CellPx + ManaSeedSheet.PortraitY,
                ManaSeedSheet.PortraitWidth, ManaSeedSheet.PortraitHeight),
        };

        Cache[folder] = portrait;
        return portrait;
    }
}
