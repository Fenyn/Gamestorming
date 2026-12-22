using System.Collections.Generic;
using Godot;
using PF2e.Data;

namespace Ungilded.Data;

/// <summary>
/// Maps a creature slug (<see cref="Ungilded.Data.CreatureRef.Slug"/>) to its combat sprite folder,
/// mirroring <see cref="HeroSpriteMap"/> for the enemy team. Data-only and trivially editable — add
/// or repoint a creature by changing one row here.
///
/// The combat token only carries the creature's display name (<see cref="PF2e.Core.ICharacter.Name"/>,
/// e.g. "Dire Wolf"); the file slug never rides through encounter resolution onto the board. Foundry
/// slugs are just the kebab-cased display name, so <see cref="FolderForCreature"/> slugifies the name
/// and looks that up — keeping this table keyed on the same canonical slug as the encounter tables.
/// An "Elite " / "Weak " prefix from CreatureFactory's adjustment naming is stripped first, so an
/// Elite Giant Rat still finds the rat row.
///
/// Rat variants and the goblin, kobold, and wolf bases live under
/// res://assets/sprites/enemies/. Every creature without a row here renders as the size-matched
/// MISSING-ART placeholder (magenta checkerboard with a "?"), so a rat on screen always means rat
/// and a checkerboard always means the creature needs art. Add a row the day art lands; the call
/// site never changes. Each folder's sprite.tres defines its animation library and placement.
/// </summary>
public static class EnemySpriteMap
{
    private const string Root = "res://assets/sprites/enemies/";

    /// <summary>Fallback folder when no size is known. Kept for tooling; play code goes through
    /// <see cref="FolderForCreature(string, CreatureSize)"/>.</summary>
    public const string DefaultFolder = Root + "placeholder_medium";

    // Roles share their unarmed species base until outfit animations are integrated.
    private static readonly Dictionary<string, string> BySlug = new()
    {
        ["giant-rat"] = Root + "rat_v1",
        ["rat-swarm"] = Root + "rat_v2",
        ["wererat"]   = Root + "wererat",
        // Prologue sewer creatures (Ungilded.Content.PrologueBestiary).
        ["sewer-rat"] = Root + "rat_v1",
        ["vicious-sewer-rat"] = Root + "rat_v1",
        ["dire-sewer-rat"] = Root + "rat_v3",
        // Large: rat_v2 frames about two tiles long (PixelSize 0.046 against the Small rats' 0.02).
        ["sewer-tyrant"] = Root + "tyrant_rat_v2",
        ["goblin-warrior"] = Root + "goblin_base",
        ["goblin-commando"] = Root + "goblin_base",
        ["goblin-war-chanter"] = Root + "goblin_base",
        ["kobold-warrior"] = Root + "kobold_base",
        ["kobold-scout"] = Root + "kobold_base",
        ["wolf"] = Root + "wolf_base",
        ["viper"] = Root + "viper_base",
        ["hunting-spider"] = Root + "spider_base",
        ["boar"] = Root + "boar_base",
        ["giant-viper"] = Root + "giant_viper_base",
        ["giant-monitor-lizard"] = Root + "giant_monitor_lizard_base",
        ["dire-wolf"] = Root + "dire_wolf_base",
        ["grizzly-bear"] = Root + "grizzly_bear_base",
        ["giant-stag-beetle"] = Root + "giant_stag_beetle_base",
        ["flash-beetle"] = Root + "flash_beetle",
        ["guard-dog"] = Root + "guard_dog",
        ["skeleton-guard"] = Root + "skeleton_guard",
        ["skeletal-champion"] = Root + "skeletal_champion",
        ["mitflit"] = Root + "mitflit",
        ["halfling-street-watcher"] = Root + "halfling_street_watcher",
        ["sewer-ooze"] = Root + "sewer_ooze",
        ["compsognathus"] = Root + "compsognathus",
        ["grindylow"] = Root + "grindylow",
        ["homunculus"] = Root + "homunculus",
        ["eagle"] = Root + "eagle",
        ["bloodseeker"] = Root + "bloodseeker",
        ["sprigjack"] = Root + "sprigjack",
        ["azarketi-crab-catcher"] = Root + "azarketi_crab_catcher",
        ["giant-centipede"] = Root + "giant_centipede",
        ["crawling-hand"] = Root + "crawling_hand",
        ["animated-broom"] = Root + "animated_broom",
        ["zombie-shambler"] = Root + "zombie_shambler",
        ["soulbound-homunculus"] = Root + "soulbound_homunculus",
        ["orc-scrapper"] = Root + "orc_scrapper",
        ["ort"] = Root + "ort",
        ["riding-pony"] = Root + "riding_pony",
        ["ghoul-stalker"] = Root + "ghoul_stalker",
        ["plague-zombie"] = Root + "plague_zombie",
        ["hobgoblin-soldier"] = Root + "hobgoblin_soldier",
        ["hyena"] = Root + "hyena",
        ["velociraptor"] = Root + "velociraptor",
        ["python"] = Root + "python",
        ["orc-veteran"] = Root + "orc_veteran",
        ["boggard-scout"] = Root + "boggard_scout",
        ["lizardfolk-defender"] = Root + "lizardfolk_defender",
        ["goblin-dog"] = Root + "goblin_dog",
        ["giant-gecko"] = Root + "giant_gecko",
        ["reefclaw"] = Root + "reefclaw",
        ["catfolk-pouncer"] = Root + "catfolk_pouncer",
        ["dwarf-warrior"] = Root + "dwarf_warrior",
        ["elf-ranger"] = Root + "elf_ranger",
        ["halfling-troublemaker"] = Root + "halfling_troublemaker",
        ["xulgath-warrior"] = Root + "xulgath_warrior",
        ["riding-dog"] = Root + "riding_dog",
        ["electric-eel"] = Root + "electric_eel",
        ["lizardfolk-scout"] = Root + "lizardfolk_scout",
        ["merfolk-warrior"] = Root + "merfolk_warrior",
        ["ghoul"] = Root + "ghoul",
        ["hippocampus"] = Root + "hippocampus",
        ["riding-horse"] = Root + "riding_horse",
        ["war-pony"] = Root + "war_pony",
        ["animated-armor"] = Root + "animated_armor",
        ["boggard-warrior"] = Root + "boggard_warrior",
        ["bugbear-prowler"] = Root + "bugbear_prowler",
        ["caligni-skulker"] = Root + "caligni_skulker",
        ["crocodile"] = Root + "crocodile",
        ["deinonychus"] = Root + "deinonychus",
        ["dromaar-mountaineer"] = Root + "dromaar_mountaineer",
        ["envyspawn"] = Root + "envyspawn",
        ["ghast"] = Root + "ghast",
        ["ghoul-soldier"] = Root + "ghoul_soldier",
        ["giant-ant"] = Root + "giant_ant",
        ["giant-bat"] = Root + "giant_bat",
        ["gluttonyspawn"] = Root + "gluttonyspawn",
        ["greedspawn"] = Root + "greedspawn",
        ["hippogriff"] = Root + "hippogriff",
        ["kholo-hunter"] = Root + "kholo_hunter",
        ["leopard"] = Root + "leopard",
        ["lustspawn"] = Root + "lustspawn",
        ["orc-commander"] = Root + "orc_commander",
        ["pridespawn"] = Root + "pridespawn",
        ["pteranodon"] = Root + "pteranodon",
        ["sea-devil-scout"] = Root + "sea_devil_scout",
        ["sedacthy-scout"] = Root + "sedacthy_scout",
        ["skeletal-horse"] = Root + "skeletal_horse",
        ["skum"] = Root + "skum",
        ["slothspawn"] = Root + "slothspawn",
        ["slurk"] = Root + "slurk",
        ["tengu-sneak"] = Root + "tengu_sneak",
        ["war-horse"] = Root + "war_horse",
        ["warg"] = Root + "warg",
        ["wrathspawn"] = Root + "wrathspawn",
        ["xulgath-skulker"] = Root + "xulgath_skulker",
        ["zombie-brute"] = Root + "zombie_brute",
        ["aapoph-serpentfolk"] = Root + "aapoph_serpentfolk",
        ["animated-statue"] = Root + "animated_statue",
        ["ankhrav"] = Root + "ankhrav",
        ["athamaru-hunter"] = Root + "athamaru_hunter",
        ["brine-shark"] = Root + "brine_shark",
        ["bugbear-tormentor"] = Root + "bugbear_tormentor",
        ["bunyip"] = Root + "bunyip",
        ["centaur"] = Root + "centaur",
        ["centaur-herbalist"] = Root + "centaur_herbalist",
        ["chupacabra"] = Root + "chupacabra",
        ["cinder-rat"] = Root + "cinder_rat",
        ["cockatrice"] = Root + "cockatrice",
        ["giant-eagle"] = Root + "giant_eagle",
        ["gelatinous-cube"] = Root + "gelatinous_cube",
        ["giant-mantis"] = Root + "giant_mantis",
        ["giant-scorpion"] = Root + "giant_scorpion",
        ["giant-wasp"] = Root + "giant_wasp",
        ["gorilla"] = Root + "gorilla",
        ["grothlut"] = Root + "grothlut",
        ["hell-hound"] = Root + "hell_hound",
        ["hyaenodon"] = Root + "hyaenodon",
        ["lion"] = Root + "lion",
        ["ogre-warrior"] = Root + "ogre_warrior",
        ["pachycephalosaurus"] = Root + "pachycephalosaurus",
        ["pegasus"] = Root + "pegasus",
        ["river-drake"] = Root + "river_drake",
        ["rust-monster"] = Root + "rust_monster",
        ["sod-hound"] = Root + "sod_hound",
        ["skeletal-giant"] = Root + "skeletal_giant",
        ["snapping-flytrap"] = Root + "snapping_flytrap",
        ["string-slime"] = Root + "string_slime",
        ["twigjack"] = Root + "twigjack",
        ["web-lurker"] = Root + "web_lurker",
        ["werewolf"] = Root + "werewolf",
        ["wight"] = Root + "wight",
        ["winged-chupacabra"] = Root + "winged_chupacabra",
        ["xulgath-leader"] = Root + "xulgath_leader",
    };

    private static readonly Dictionary<string, EnemySpriteDefinition?> Definitions = new();

    /// <summary>The folder's authored animation and placement resource.</summary>
    public static string DefinitionPath(string folder) => $"{folder}/sprite.tres";

    /// <summary>The folder's definition, loaded once and held. A definition loaded, dropped and
    /// reloaded lets the engine free it while its old C# wrapper still waits for the finalizer,
    /// which aborts the process ("gchandle.is_released").</summary>
    public static EnemySpriteDefinition? Definition(string folder)
    {
        if (Definitions.TryGetValue(folder, out var cached)) return cached;
        string path = DefinitionPath(folder);
        var definition = ResourceLoader.Exists(path) ? ResourceLoader.Load<EnemySpriteDefinition>(path) : null;
        Definitions[folder] = definition;
        return definition;
    }

    /// <summary>Resolve the sprite folder for a creature by display name (slugified), else the
    /// missing-art placeholder for its size.</summary>
    public static string FolderForCreature(string displayName, CreatureSize size) =>
        BySlug.TryGetValue(CreatureSlug.Normalize(displayName), out var folder) ? folder : PlaceholderFolder(size);

    /// <summary>The missing-art placeholder folder for a creature size. Size is baked into the
    /// texture height (BillboardSpriteAnimator derives world height from it), so a Large creature
    /// without art still reads large on the board.</summary>
    public static string PlaceholderFolder(CreatureSize size) => size switch
    {
        CreatureSize.Tiny or CreatureSize.Small => Root + "placeholder_small",
        CreatureSize.Medium => Root + "placeholder_medium",
        _ => Root + "placeholder_large",
    };
}
