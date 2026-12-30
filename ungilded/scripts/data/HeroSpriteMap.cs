using System.Collections.Generic;
using Godot;
using Ungilded.Content;
using Ungilded.Freeplay;
using Ungilded.Presets;

namespace Ungilded.Data;

/// <summary>
/// Maps a hero character id (<see cref="PF2e.Core.ICharacter.Id"/>) to its sprite folder.
/// Data-only and trivially editable — add or repoint a preset by changing one row here.
/// Folders live under <c>res://assets/sprites/heroes/&lt;name&gt;/</c>. An authored folder holds a
/// <c>sprite.tres</c> (<see cref="EnemySpriteDefinition"/>) and draws like an enemy, with one facing
/// plus flip. The others hold a baked Mana Seed "page 1" sheet, <c>p1.png</c> (anatomy:
/// <see cref="Ungilded.Data.ManaSeedSheet"/>).
/// </summary>
public static class HeroSpriteMap
{
    private const string Root = "res://assets/sprites/heroes/";

    /// <summary>Fallback folder when a hero id has no explicit entry.</summary>
    public const string DefaultFolder = Root + "veteran";

    private static readonly Dictionary<string, string> ByCharacterId = new()
    {
        // The Prologue pair (PrologueCast.PlayerId is the same "player" id), drawn for the Prologue
        // in the enemies' style: the field clips from design/hero-directions, the combat clips from
        // design/hero-sprites-v2. The earlier versions stay in player, friend, player_v2 and friend_v2.
        [PresetCharacters.PlayerId] = Root + "player_v3",
        [OwnHero.Id] = OwnHeroArt.Folder,
        [OwnHero.Id + "-eidolon"] = Root + "slate_eidolon",
        [PrologueCast.FriendId] = Root + "friend_v3",
        [PresetCharacters.RecruitId] = Root + "recruit",
        [PresetCharacters.TharrId] = Root + "tharr",
        [PresetCharacters.FenwickId] = Root + "fenwick",
        ["arkus"] = Root + "arkus",
        ["flick"] = Root + "flick",
        ["sera"] = Root + "sera",
        ["hilde"] = Root + "hilde",
        ["hilde-eidolon"] = Root + "slate_eidolon",
        [PresetCharacters.ElaraId] = Root + "elara",
        [PresetCharacters.RavenId] = Root + "raven",
        [PresetCharacters.ThistleId] = Root + "thistle",
    };

    /// <summary>The Player's homemade gear, before he owns any armour (design/player-tutorial-gear).</summary>
    private const string PrologueOutfit = Root + "player_prologue";

    /// <summary>No shield and no sword, for the work on the homestead (design/farm-actions).</summary>
    private const string FarmOutfit = Root + "player_farm";

    private static (object Owner, string Folder, string Wearer)? _outfit;

    /// <summary>Dress the Player for the Prologue until <paramref name="owner"/> calls <see cref="EndPrologueOutfit"/>.</summary>
    public static void BeginPrologueOutfit(object owner) => _outfit = (owner, PrologueOutfit, PrologueCast.PlayerId);

    /// <summary>Give the Player his later look back. Does nothing once another outfit has begun.</summary>
    public static void EndPrologueOutfit(object owner) => EndOutfit(owner);

    /// <summary>Dress the Player for the homestead until <paramref name="owner"/> calls <see cref="EndOutfit"/>.</summary>
    public static void BeginFarmOutfit(object owner, string wearer) => 
        _outfit = (owner, wearer == OwnHero.Id ? OwnHeroArt.FarmFolder : FarmOutfit, wearer);

    public static void EndOutfit(object owner)
    {
        if (ReferenceEquals(_outfit?.Owner, owner)) _outfit = null;
    }

    /// <summary>True when the folder holds a <c>sprite.tres</c> instead of a Mana Seed sheet.</summary>
    public static bool IsAuthored(string folder) => OwnHeroArt.Owns(folder) || ResourceLoader.Exists(EnemySpriteMap.DefinitionPath(folder));

    /// <summary>Resolve the sprite folder for a hero id, falling back to the default.</summary>
    public static string FolderFor(string characterId) =>
        _outfit is { } outfit && characterId == outfit.Wearer ? outfit.Folder
            : ByCharacterId.TryGetValue(characterId, out var folder) ? folder
            : BulwarkWayfarers.Find(characterId) is { } spec ? Root + spec.Sprite : DefaultFolder;
}
