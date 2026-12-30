using System.Collections.Generic;
using Godot;
using PF2e.Data;
using Ungilded.Combat;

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
        ["one-armed-dead"] = "res://assets/sprites/npcs/one_armed",
        ["giant-rat"] = Root + "rat_v1",
        ["spider-swarm"] = Root + "spider_swarm",
        ["vampire-bat-swarm"] = Root + "vampire_bat_swarm",
        ["centipede-swarm"] = Root + "centipede_swarm",
        ["tooth-fairy-swarm"] = Root + "tooth_fairy_swarm",
        ["scorpion-swarm"] = Root + "scorpion_swarm",
        ["wasp-swarm"] = Root + "wasp_swarm",
        ["army-ant-swarm"] = Root + "army_ant_swarm",
        ["vescavor-swarm"] = Root + "vescavor_swarm",
        ["rat-swarm"] = Root + "rat_swarm",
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
        ["zombie-shambler"] = Root + "zombie_farmer",
        ["zombie-farmer"] = Root + "zombie_farmer",
        ["zombie-smith"] = Root + "zombie_smith",
        ["zombie-farmwife"] = Root + "zombie_farmwife",
        ["zombie-shepherd"] = Root + "zombie_shepherd",
        ["zombie-carter"] = Root + "zombie_carter",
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
        ["owlbear"] = Root + "owlbear",
        ["griffon"] = Root + "griffon",
        ["minotaur-hunter"] = Root + "minotaur_hunter",
        ["gargoyle"] = Root + "gargoyle",
        ["scarecrow"] = Root + "scarecrow",
        ["tiger"] = Root + "tiger",
        ["werebear"] = Root + "werebear",
        ["otyugh"] = Root + "otyugh",
        ["rhinoceros"] = Root + "rhinoceros",
        ["ogre-glutton"] = Root + "ogre_glutton",
        ["kholo-sergeant"] = Root + "kholo_sergeant",
        ["hobgoblin-archer"] = Root + "hobgoblin_archer",
        ["daeodon"] = Root + "daeodon",
        ["gigantopithecus"] = Root + "gigantopithecus",
        ["dwarf-stonecaster"] = Root + "dwarf_stonecaster",
        ["duskwalker-ghost-hunter"] = Root + "duskwalker_ghost_hunter",
        ["sea-devil-brute"] = Root + "sea_devil_brute",
        ["vampire-servitor"] = Root + "vampire_servitor",
        ["alce"] = Root + "alce",
        ["arboreal-warden"] = Root + "arboreal_warden",
        ["kapoacinth"] = Root + "kapoacinth",
        ["larval-ofalth"] = Root + "larval_ofalth",
        ["poracha"] = Root + "poracha",
        ["ratfolk-grenadier"] = Root + "ratfolk_grenadier",
        ["sedacthy-marauder"] = Root + "sedacthy_marauder",
        ["basilisk"] = Root + "basilisk",
        ["cyclops"] = Root + "cyclops",
        ["harpy"] = Root + "harpy",
        ["redcap"] = Root + "redcap",
        ["troll"] = Root + "troll",
        ["aapoph-granitescale"] = Root + "aapoph_granitescale",
        ["adamantine-dragon-young"] = Root + "adamantine_dragon_young",
        ["azarketi-tide-tamer"] = Root + "azarketi_tide_tamer",
        ["black-dragon-young"] = Root + "black_dragon_young",
        ["bogwid"] = Root + "bogwid",
        ["cauthooj"] = Root + "cauthooj",
        ["cave-bear"] = Root + "cave_bear",
        ["charnel-creation"] = Root + "charnel_creation",
        ["chimera"] = Root + "chimera",
        ["chuul"] = Root + "chuul",
        ["clay-effigy"] = Root + "clay_effigy",
        ["cloaker"] = Root + "cloaker",
        ["desert-drake"] = Root + "desert_drake",
        ["dezullon"] = Root + "dezullon",
        ["dullahan"] = Root + "dullahan",
        ["elananx"] = Root + "elananx",
        ["ettin"] = Root + "ettin",
        ["fire-giant"] = Root + "fire_giant",
        ["frost-drake"] = Root + "frost_drake",
        ["frost-giant"] = Root + "frost_giant",
        ["giant-crawling-hand"] = Root + "giant_crawling_hand",
        ["giant-frilled-lizard"] = Root + "giant_frilled_lizard",
        ["giant-moray-eel"] = Root + "giant_moray_eel",
        ["giant-tarantula"] = Root + "giant_tarantula",
        ["gibbering-mouther"] = Root + "gibbering_mouther",
        ["gimmerling"] = Root + "gimmerling",
        ["globster"] = Root + "globster",
        ["gogiteth"] = Root + "gogiteth",
        ["graveknight"] = Root + "graveknight",
        ["greater-hell-hound"] = Root + "greater_hell_hound",
        ["hill-giant"] = Root + "hill_giant",
        ["hobgoblin-general"] = Root + "hobgoblin_general",
        ["irnakurse"] = Root + "irnakurse",
        ["iron-warden"] = Root + "iron_warden",
        ["jungle-drake"] = Root + "jungle_drake",
        ["krooth"] = Root + "krooth",
        ["living-landslide"] = Root + "living_landslide",
        ["living-waterfall"] = Root + "living_waterfall",
        ["living-wildfire"] = Root + "living_wildfire",
        ["manticore-quill-tail"] = Root + "manticore_quill_tail",
        ["manticore-scorpion-tail"] = Root + "manticore_scorpion_tail",
        ["medusa"] = Root + "medusa",
        ["mummy-guardian"] = Root + "mummy_guardian",
        ["mummy-pharaoh"] = Root + "mummy_pharaoh",
        ["noxious-needler"] = Root + "noxious_needler",
        ["ochre-jelly"] = Root + "ochre_jelly",
        ["ofalth"] = Root + "ofalth",
        ["ogre-boss"] = Root + "ogre_boss",
        ["phade"] = Root + "phade",
        ["revenant"] = Root + "revenant",
        ["roper"] = Root + "roper",
        ["salamander"] = Root + "salamander",
        ["sargassum-heap"] = Root + "sargassum_heap",
        ["sea-devil-baron"] = Root + "sea_devil_baron",
        ["sedacthy-speaker"] = Root + "sedacthy_speaker",
        ["shadow-giant"] = Root + "shadow_giant",
        ["shambler"] = Root + "shambler",
        ["smilodon"] = Root + "smilodon",
        ["stone-bulwark"] = Root + "stone_bulwark",
        ["stone-giant"] = Root + "stone_giant",
        ["stone-mauler"] = Root + "stone_mauler",
        ["tidal-master"] = Root + "tidal_master",
        ["tomb-jelly"] = Root + "tomb_jelly",
        ["troll-king"] = Root + "troll_king",
        ["troll-warleader"] = Root + "troll_warleader",
        ["vescavor-queen"] = Root + "vescavor_queen",
        ["white-dragon-young"] = Root + "white_dragon_young",
        ["woolly-rhinoceros"] = Root + "woolly_rhinoceros",
        ["wyvern"] = Root + "wyvern",
        ["xorn"] = Root + "xorn",
        ["zecui"] = Root + "zecui",
        ["flesh-golem"] = Root + "charnel_creation",
        ["alchemical-golem"] = Root + "noxious_needler",
        ["clay-golem"] = Root + "clay_effigy",
        ["stone-golem"] = Root + "stone_bulwark",
        ["iron-golem"] = Root + "iron_warden",
        ["flame-drake"] = Root + "flame_drake",
        ["forest-troll"] = Root + "forest_troll",
        ["witchwarg"] = Root + "witchwarg",
        ["yeti"] = Root + "yeti",
        ["air-scamp"] = Root + "air_scamp",
        ["arbiter"] = Root + "arbiter",
        ["bottlenose-dolphin"] = Root + "bottlenose_dolphin",
        ["cacodaemon"] = Root + "cacodaemon",
        ["cassisian"] = Root + "cassisian",
        ["draxie"] = Root + "draxie",
        ["dryad"] = Root + "dryad",
        ["earth-scamp"] = Root + "earth_scamp",
        ["fire-scamp"] = Root + "fire_scamp",
        ["fungus-leshy"] = Root + "fungus_leshy",
        ["ghost-commoner"] = Root + "ghost_commoner",
        ["ghostly-carrier"] = Root + "ghostly_carrier",
        ["gourd-leshy"] = Root + "gourd_leshy",
        ["great-white-shark"] = Root + "great_white_shark",
        ["hadrosaurid"] = Root + "hadrosaurid",
        ["illusory-creature"] = Root + "illusory_creature",
        ["imp"] = Root + "imp",
        ["jaathoom"] = Root + "jaathoom",
        ["jann"] = Root + "jann",
        ["jinkin"] = Root + "jinkin",
        ["leaf-leshy"] = Root + "leaf_leshy",
        ["living-whirlwind"] = Root + "living_whirlwind",
        ["lyrakien"] = Root + "lyrakien",
        ["marvelous-mount"] = Root + "marvelous_mount",
        ["naiad"] = Root + "naiad",
        ["nosoi"] = Root + "nosoi",
        ["orca"] = Root + "orca",
        ["phantasmal-minion"] = Root + "phantasmal_minion",
        ["pixie"] = Root + "pixie",
        ["poltergeist"] = Root + "poltergeist",
        ["pugwampi"] = Root + "pugwampi",
        ["pusk"] = Root + "pusk",
        ["satyr"] = Root + "satyr",
        ["shadow"] = Root + "shadow",
        ["shadow-spawn"] = Root + "shadow",
        ["soulbound-doll-brave"] = Root + "soulbound_doll_brave",
        ["soulbound-doll-calm"] = Root + "soulbound_doll_calm",
        ["soulbound-doll-careful"] = Root + "soulbound_doll_careful",
        ["soulbound-doll-cruel"] = Root + "soulbound_doll_cruel",
        ["soulbound-doll-gentle"] = Root + "soulbound_doll_gentle",
        ["soulbound-doll-impish"] = Root + "soulbound_doll_impish",
        ["soulbound-doll-jolly"] = Root + "soulbound_doll_jolly",
        ["soulbound-doll-kind"] = Root + "soulbound_doll_kind",
        ["soulbound-doll-rash"] = Root + "soulbound_doll_rash",
        ["soulbound-doll-sassy"] = Root + "soulbound_doll_sassy",
        ["soulbound-doll-timid"] = Root + "soulbound_doll_timid",
        ["sprite"] = Root + "sprite",
        ["tooth-fairy"] = Root + "tooth_fairy",
        ["unicorn"] = Root + "unicorn",
        ["voidworm"] = Root + "voidworm",
        ["water-scamp"] = Root + "water_scamp",
        ["zephyr-hawk"] = Root + "zephyr_hawk",
        ["zoaem"] = Root + "zoaem",
    };

    private static readonly Dictionary<string, EnemySpriteDefinition?> Definitions = new();

    /// <summary>The folder's authored animation and placement resource.</summary>
    public static string DefinitionPath(string folder) => $"{folder}/sprite.tres";

    /// <summary>The folder's definition, loaded once and held. A definition loaded, dropped and
    /// reloaded lets the engine free it while its old C# wrapper still waits for the finalizer,
    /// which aborts the process ("gchandle.is_released").</summary>
    public static EnemySpriteDefinition? Definition(string folder)
    {
        if (OwnHeroArt.Owns(folder)) return OwnHeroArt.Definition(folder);
        if (Definitions.TryGetValue(folder, out var cached)) return cached;
        string path = DefinitionPath(folder);
        var definition = Requested.Remove(folder) ? ResourceLoader.LoadThreadedGet(path) as EnemySpriteDefinition
            : ResourceLoader.Exists(path) ? LoadOnThreads(path) : null;
        if (definition is { Rows.Count: > 0 }) foreach (var row in definition.Rows) SpriteNormalPages.Preload(row.Frames);
        else SpriteNormalPages.Preload(definition?.Frames);
        if (definition?.CoatFrames is { } coat) SpriteNormalPages.Preload(coat);
        Definitions[folder] = definition;
        return definition;
    }

    /// <summary>Folders whose definition a worker thread was asked for and nothing has taken yet.</summary>
    private static readonly HashSet<string> Requested = new();

    /// <summary>Start to load the folder's definition on worker threads, so <see cref="Definition"/> later finds it ready.</summary>
    public static void Request(string folder)
    {
        if (OwnHeroArt.Owns(folder)) { OwnHeroArt.Request(folder); return; }
        string path = DefinitionPath(folder);
        if (!SpriteNormalPages.LoadsOnThreads || Definitions.ContainsKey(folder) || Requested.Contains(folder) || !ResourceLoader.Exists(path)) return;
        if (ResourceLoader.LoadThreadedRequest(path, useSubThreads: true) == Error.Ok) Requested.Add(folder);
    }

    /// <summary>False while a <see cref="Request"/> for the folder is still loading.</summary>
    public static bool IsReady(string folder) => OwnHeroArt.Owns(folder) ? OwnHeroArt.IsReady(folder) : !Requested.Contains(folder)
        || ResourceLoader.LoadThreadedGetStatus(DefinitionPath(folder)) != ResourceLoader.ThreadLoadStatus.InProgress;

    /// <summary>A definition names a hundred or more frame files. Worker threads open them side by side;
    /// one after another they froze the game for a quarter second and more.</summary>
    private static EnemySpriteDefinition? LoadOnThreads(string path) =>
        SpriteNormalPages.LoadsOnThreads && ResourceLoader.LoadThreadedRequest(path, useSubThreads: true) == Error.Ok
            ? ResourceLoader.LoadThreadedGet(path) as EnemySpriteDefinition
            : ResourceLoader.Load<EnemySpriteDefinition>(path);

    /// <summary>Resolve the sprite folder for a creature by display name (slugified), else the
    /// missing-art placeholder for its size.</summary>
    public static string FolderForCreature(string displayName, CreatureSize size) =>
        BySlug.TryGetValue(CreatureSlug.Normalize(displayName), out var folder) ? folder : PlaceholderFolder(size);

    /// <summary>True when a creature of this name has its own sprite.</summary>
    public static bool HasArt(string displayName) => BySlug.ContainsKey(CreatureSlug.Normalize(displayName));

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
