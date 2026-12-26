"""What ungilded keeps in art/ (public) and what stays in assets/ (hidden from git). Read by check_public_art.py and move_finished_art.py.

A name belongs in OURS only when its source is written down: drawn by our scripts, or painted from our own briefs and
sprites. Bought packs, closed licences and unknown sources stay in BOUGHT or are left unlisted.
"""

# Creature and hero folders made for this project. A new folder is reported as unclassified until its name is added here.
ENEMIES = set("""
aapoph_granitescale aapoph_serpentfolk adamantine_dragon_young air_scamp alce animated_armor animated_broom
animated_statue ankhrav arbiter arboreal_warden army_ant_swarm athamaru_hunter azarketi_crab_catcher
azarketi_tide_tamer basilisk black_dragon_young bloodseeker boar_base boggard_scout boggard_warrior bogwid
bottlenose_dolphin brine_shark bugbear_prowler bugbear_tormentor bunyip cacodaemon
cacodaemon_lizard cacodaemon_octopus cacodaemon_scorpion caligni_skulker cassisian cassisian_dog cassisian_fish
catfolk_pouncer cauthooj cave_bear centaur centaur_herbalist centipede_swarm charnel_creation chimera chupacabra
chuul cinder_rat clay_effigy cloaker cockatrice compsognathus crawling_hand crocodile cyclops daeodon deinonychus
desert_drake dezullon dire_wolf_base draxie dromaar_mountaineer dryad dullahan duskwalker_ghost_hunter
dwarf_stonecaster dwarf_warrior eagle earth_scamp elananx electric_eel elf_ranger envyspawn ettin fire_giant
fire_scamp flame_drake flash_beetle forest_troll frost_drake frost_giant fungus_leshy gargoyle gelatinous_cube ghast
ghost_commoner ghostly_carrier ghoul ghoul_soldier ghoul_stalker giant_ant giant_bat giant_centipede
giant_crawling_hand giant_eagle giant_frilled_lizard giant_gecko giant_mantis giant_monitor_lizard_base
giant_moray_eel giant_scorpion giant_stag_beetle_base giant_tarantula giant_viper_base giant_wasp gibbering_mouther
gigantopithecus gimmerling globster gluttonyspawn goblin_base goblin_dog gogiteth gorilla gourd_leshy graveknight
great_white_shark greater_hell_hound greedspawn griffon grindylow grizzly_bear_base grothlut guard_dog hadrosaurid
halfling_street_watcher halfling_troublemaker harpy hell_hound hill_giant hippocampus hippogriff hobgoblin_archer
hobgoblin_general hobgoblin_soldier homunculus hyaenodon hyena illusory_creature imp irnakurse iron_warden jaathoom
jann jinkin jungle_drake kapoacinth kholo_hunter kholo_sergeant kobold_base krooth larval_ofalth leaf_leshy leopard
lion living_landslide living_waterfall living_whirlwind living_wildfire lizardfolk_defender lizardfolk_scout
lustspawn lyrakien manticore_quill_tail manticore_scorpion_tail marvelous_mount medusa merfolk_warrior
minotaur_hunter mitflit mummy_guardian mummy_pharaoh naiad nosoi noxious_needler ochre_jelly ofalth ogre_boss
ogre_glutton ogre_warrior orc_commander orc_scrapper orc_veteran orca ort otyugh owlbear pachycephalosaurus pegasus
phade phantasmal_minion pixie plague_zombie poltergeist poracha pridespawn pteranodon pugwampi pusk python
ratfolk_grenadier redcap reefclaw revenant rhinoceros riding_dog riding_horse riding_pony river_drake roper
rust_monster salamander sargassum_heap satyr scarecrow scorpion_swarm sea_devil_baron sea_devil_brute
sea_devil_scout sedacthy_marauder sedacthy_scout sedacthy_speaker sewer_ooze shadow shadow_giant shambler
skeletal_champion skeletal_giant skeletal_horse skeleton_guard skum slothspawn slurk smilodon snapping_flytrap
sod_hound soulbound_doll_brave soulbound_doll_calm soulbound_doll_careful soulbound_doll_cruel soulbound_doll_gentle
soulbound_doll_impish soulbound_doll_jolly soulbound_doll_kind soulbound_doll_rash soulbound_doll_sassy
soulbound_doll_timid soulbound_homunculus spider_base spider_swarm sprigjack sprite stone_bulwark stone_giant
stone_mauler string_slime tengu_sneak tidal_master tiger tomb_jelly tooth_fairy tooth_fairy_swarm troll troll_king
troll_warleader twigjack unicorn vampire_bat_swarm vampire_servitor velociraptor vescavor_queen vescavor_swarm
viper_base voidworm war_horse war_pony warg wasp_swarm water_scamp web_lurker werebear werewolf
white_dragon_young wight winged_chupacabra witchwarg wolf_base woolly_rhinoceros wrathspawn wyvern xorn
xulgath_leader xulgath_skulker xulgath_warrior yeti zecui zephyr_hawk zoaem zombie_brute zombie_carter zombie_farmer
zombie_farmwife zombie_shambler zombie_shepherd zombie_smith
""".split())

HEROES = set("""
arkus elara fenwick flick friend_v2 friend_v3 garran grub hazel hilde josen oskar player_prologue player_v2
player_v3 raven sera slate_eidolon spore tharr thistle vasska wynn
""".split())

# Whole folders that build scripts write as one set. Moved with the parts the game does not load.
UNITS = ("models/props", "shaders/vfx", "ui/kenney", "world")

# Single files and patterns: ours or openly licensed. Only the ones the game loads are moved.
OURS = (
    r"audio/((sfx|music)/[^/]+\.ogg|SOURCES\.md|[^/]+\.tres)",  # CC0, listed in audio/SOURCES.md by tools/audio/build_sounds.py
    r"shaders/.+",                                  # our shaders, and VFX Essential (MIT, licenses/vfx-essential.txt)
    r"fx/(acid_splash|death_dust|flask_throw|spider_net|thrown|treat_wounds)/.+",
    r"story/[^/]+\.tres",
    r"portraits/[^/]+\.tres",                       # frame tables, the pictures they name stay in assets
    r"ui/[^/]+\.tres",
    r"ui/(hud_icons|map_icons)/.+",                 # Kenney, CC0
    r"ui/conditions/((tiles/)?brokenarmor\.png|[^/]+\.tres)",  # tools/art/draw_broken_armor.py, and the icon table
    r"ui/advance_mark\.png",
    r"ui/roll_die\.png",                            # tools/art/draw_roll_die.py, drawn from code
    r"ui/roll_icons\.png",                          # tools/art/draw_roll_icons.py, drawn from code
    r"ui/damage_dice\.png",                         # tools/art/draw_damage_dice.py, drawn from code
    r"fonts/pixeloid/.+",                           # SIL OFL 1.1
    # design/story-characters: painted from our own briefs and sprites, or drawn by our scripts from our own sprites.
    r"sprites/npcs/(glowing_woman|one_armed|garrison_(captain|(falchion|halberd|axe)(_2)?))/.+",
    r"sprites/npcs/(father|father_dead|mother|magistrate|cleric|stranger|friend_captive|player_bound|player_chained)/.+",
    r"sprites/npcs/(kiss|hug_cleric|hug_player|dungeon_merchant|dungeon_trainer)/.+",
    r"sprites/wildlife/(crow|doe|duck|duck_hen|frog|heron|rabbit)/.+",  # shy animals, drawn by our scripts
    r"portraits/stranger\.png",                     # design/story-characters/portraits/hood_portrait.py, drawn from code
    r"sprites/decor/lantern(_n)?\.png",
    r"sprites/decor/sewer/seeker_\w+\.png",
)

# Ours but replaced by later art, and notes about the folder. Stays in assets.
OLD = r"sprites/(heroes/(player|friend)(_64)?|enemies/((goblin|kobold)_64|\w+_refresh))/.+|sprites/(enemies/README|CREDITS)\.md"

# Stays in assets, by source.
BOUGHT = (
    ("Rat sprites (ggoolmool)", r"sprites/enemies/(rat_v\d|tyrant_rat_v2|swarm_rat|rat_swarm)(_refresh)?/.+"),
    ("Mana Seed (Seliel the Shaper)", r"sprites/heroes/(cleric|recruit|rogue|veteran|wizard)/.+"),
    ("Winlu tilesets", r"sprites/decor/.+"),
    ("LimeZu", r"sprites/emotes/.+"),
    ("Raven icons (Clockwork Raven Studios)", r"icons/.+|sprites/fx/spell_glyphs\..+"),
    ("Golden Skull 3D Starter Pack, Stylized Grass and Dirt", r"textures/terrain/gs/.+"),
    ("Pizza Doggy PSX Textures", r"textures/terrain/sewer/sludge\..+"),
    ("Golden Skull 3D Starter Pack", r"textures/terrain/sewer/.+"),
    ("Heroes99 portraits (AU Pixel)", r"portraits/.+\.png"),
    ("2D Medieval Backgrounds Pack", r"story/crawl/.+"),
    ("Condition marker pack, source not recorded", r"ui/conditions/.+"),
    ("Alagard font, licence not confirmed", r"fonts/alagard/.+"),
    ("Other fonts, sharing not allowed or not confirmed", r"fonts/(compass_9|knightwood|pixel_bastarda)/.+"),
    ("Source not recorded", r"title/.+|sprites/enemies/placeholder_\w+/.+|textures/terrain/[^/]+|"
                            r"ui/(combat_check_\w+|d20_outline|folio_\w+|tip_arrow|map_panel_neutral|result_\w+|button_\w+)\..+"),
)
