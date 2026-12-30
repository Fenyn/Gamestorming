"""Build assets/audio from the CC0 sound library: the sounds, the music and sound_bank.tres.

python tools/audio/build_sounds.py <library folder> [--ffmpeg PATH]
The library folder holds SFX/ and Music/. Each pack in it has a SOURCE.txt or Kenney's License.txt.
Change a sound: edit its row below and run this again, then let Godot import.
"""
import argparse, fnmatch, os, re, subprocess, sys, tempfile, wave
from concurrent.futures import ThreadPoolExecutor
import numpy as np
import mixes

GAME = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
OUT = os.path.join(GAME, "assets", "audio")
RATE = 44100

# Short names for the packs.
PACKS = {
    "rpg": "SFX/OpenGameArt/80-cc0-rpg-sfx",
    "crea": "SFX/OpenGameArt/80-cc0-creature-sfx",
    "crea2": "SFX/OpenGameArt/80-cc0-creture-sfx-2",
    "obj": "SFX/OpenGameArt/100-cc0-sfx",
    "obj2": "SFX/OpenGameArt/100-cc0-sfx-2",
    "metal": "SFX/OpenGameArt/100-cc0-metal-and-wood-sfx",
    "break": "SFX/OpenGameArt/75-cc0-breaking-falling-hit-sfx",
    "wet": "SFX/OpenGameArt/40-cc0-water-splash-slime-sfx",
    "hits": "SFX/OpenGameArt/37-hitspunches",
    "swosh": "SFX/OpenGameArt/swish-bamboo-stick-weapon-swhoshes",
    "swish": "SFX/OpenGameArt/swishes-sound-pack",
    "battle": "SFX/OpenGameArt/battle-sound-effects",
    "artisan": "SFX/OpenGameArt/rpg-sound-pack",
    "cure": "SFX/OpenGameArt/cure-magic",
    "magic": "SFX/OpenGameArt/magic-spell-sfx",
    "dark": "SFX/OpenGameArt/3-dark-magic-spells",
    "drain": "SFX/OpenGameArt/energy-drain",
    "freeze": "SFX/OpenGameArt/freeze-spell-0",
    "teleport": "SFX/OpenGameArt/teleport-spell",
    "quake": "SFX/OpenGameArt/earth-element-magic-spell",
    "stonedoor": "SFX/OpenGameArt/stone-door",
    "lock": "SFX/OpenGameArt/door-lock-sounds",
    "doors": "SFX/OpenGameArt/door-open-door-close-set",
    "smith": "SFX/OpenGameArt/blacksmiths-hammer",
    "anvil": "SFX/BigSoundBank/anvil-2",  # cut by cut_anvil.py
    "dog": "SFX/OpenGameArt/dog-sounds",
    "gear": "SFX/OpenGameArt/fantasy-weapons-and-apparel-sfx-library",
    "scrape": "SFX/OpenGameArt/scrapes",
    "loops": "SFX/OpenGameArt/30-cc0-sfx-loops",
    "hearth": "SFX/OpenGameArt/fireplace-sound-loop",
    "crackle": "SFX/OpenGameArt/fire-crackling",
    "rustle": "SFX/OpenGameArt/20-rustles-dry-leaves",
    "frog": "SFX/OpenGameArt/frog-croaks",
    "ribbit": "SFX/OpenGameArt/ribbit-frog-sounds",
    "caw": "SFX/OpenGameArt/crow-caw",
    "wings": "SFX/OpenGameArt/large-wings-flap",
    "quail": "SFX/OpenGameArt/quail-sound",
    "crickets": "SFX/OpenGameArt/crickets-ambient-noise-loopable",
    "nature": "SFX/OpenGameArt/cc0-nature-rain-water-ambiences-11-long-field-recordings-52-",
    "crowd": "SFX/OpenGameArt/crowd-shoutingspeaking-ambience",
    "moody": "SFX/OpenGameArt/4-atmospheric-ghostly-loops",
    "wind": "SFX/OpenGameArt/windy-ambient-noise",
    "rat": "SFX/OpenGameArt/squeaky-rat",
    "goblin": "SFX/OpenGameArt/goblins-sound-pack",
    "zombie": "SFX/OpenGameArt/zombies-sound-pack",
    "ghost": "SFX/OpenGameArt/ghost-monster-voice-moaning-growling",
    "beast": "SFX/OpenGameArt/monster-sound-effects-pack",
    "beast2": "SFX/OpenGameArt/monster-sound-effects-2",
    "hiss": "SFX/OpenGameArt/monster-sound-pack-volume-1",
    "kcasino": "SFX/Kenney/kenney_casino-audio",
    "kdigital": "SFX/Kenney/kenney_digital-audio",
    "kimpact": "SFX/Kenney/kenney_impact-sounds",
    "kui": "SFX/Kenney/kenney_interface-sounds",
    "krpg": "SFX/Kenney/kenney_rpg-audio",
    "kscifi": "SFX/Kenney/kenney_sci-fi-sounds",
}

# name: takes, then loudness in dB against the common level, the longest it may last, and other SoundSet fields.
S = {}
def snd(names, takes, db=0.0, longest=2.0, **more):
    for name in names.split():
        S[name] = (takes.split(), db, longest, more)

# Menus and story screens
snd("ui_press", "artisan:interface1", -7)
snd("ui_focus", "kui:tick_001", -17, PitchSpread=0.03)
snd("ui_step", "kui:select_001", -11, PitchSpread=0.02)
snd("page", "krpg:bookFlip2 krpg:bookFlip3", -9)
snd("encounter", "mix:fight_start", -1, PitchSpread=0.0)
snd("dice", "kcasino:dice-throw-*", -5)
snd("dice_damage", "kcasino:die-throw-*", -6)
snd("fight_won", "music:medieval-victory-theme/victory_0", -6, 9.0, PitchSpread=0.0)
snd("fight_lost", "music:medieval-defeat-theme/defeat_0", -6, 10.0, PitchSpread=0.0)

# The walked maps
snd("gate_open", "metal:metal_open_01", -2)
snd("gate_locked", "lock:LockedDoorHandleJiggle", -4)
snd("save", "cure:Cure7", -5, 2.5, PitchSpread=0.0)
snd("chest", "krpg:doorOpen_1", -4, GapSeconds=0.5)
snd("lever", "metal:metal_slam_01", -4)
snd("sluice", "stonedoor:stone_door", -4)
snd("pickup", "artisan:coin2 krpg:handleSmallLeather", -7)
snd("ladder", "kimpact:impactMetal_light_00?", -8)
snd("step_stone", "kimpact:footstep_concrete_00?", -13, GapSeconds=0.12)
snd("step_grass", "kimpact:footstep_grass_00?", -13, GapSeconds=0.12)
snd("step_wood", "kimpact:footstep_wood_00?", -13, GapSeconds=0.12)
snd("step_metal", "kimpact:impactPlate_light_00?", -17, GapSeconds=0.12)
snd("step_water", "obj2:sfx100v2_footstep_wet_0?", -11, GapSeconds=0.12)

# The country outside the city
snd("frogs", "ribbit:ribbit_02 ribbit:ribbit_03 frog:croak_04", -15, PitchSpread=0.12)
snd("frog_plop", "obj:plop_01 obj:plop_02", -12, PitchSpread=0.1)
snd("crow_caw", "caw:crow_caw mix:crow_twice", -13, PitchSpread=0.05)
snd("crow_leave", "mix:crow_leave", -8, PitchSpread=0.05)
snd("bird_flush", "mix:bird_flush", -10, PitchSpread=0.1)
snd("duck_flush", "mix:duck_flush", -8, 2.5, PitchSpread=0.05)
snd("heron_croak", "mix:heron_croak", -9, 2.5, PitchSpread=0.04)
snd("rustle", "rustle:rustle02 rustle:rustle09 rustle:rustle10 rustle:rustle12", -12, 0.9, PitchSpread=0.1)

# The lower ward
snd("door_open", "doors:qubodup-DoorOpen05 doors:qubodup-DoorOpen08", -4)
snd("door_shut", "doors:qubodup-DoorClose04 doors:qubodup-DoorClose08", -4)
snd("hatch", "metal:metal_close_01", -4)
snd("forge_hammer", "anvil:blow_*", -2, PitchSpread=0.04, VolumeSpread=1.5)
snd("forge_hammer_light", "anvil:tap_*", -4, PitchSpread=0.05, VolumeSpread=2)
snd("steps_outside", "mix:steps_outside", -8, 3.8)  # ward_2_father.tres plays the file itself
snd("forge_tap", "anvil:tap_*", -17, 1.5, PitchSpread=0.05, VolumeSpread=2)
snd("forge_hammer_old", "smith:blacksmithhammer", -3, PitchSpread=0.03)  # nothing plays it
snd("pump", "mix:pump", -5)
snd("pump_stroke", "mix:pump_stroke", -13, PitchSpread=0.04)
snd("mallet", "mix:mallet_a mix:mallet_b", -10, PitchSpread=0.04)
snd("hide_scrape", "scrape:scrape-1 scrape:scrape-2", -15, 0.45)
snd("vat_stir", "wet:slime_04 wet:slime_09", -17, PitchSpread=0.1)
snd("drain_rake", "scrape:scrape-4 scrape:scrape-5 scrape:scrape-7", -17, 0.8, PitchSpread=0.1)
snd("coal_scoop", "scrape:scrape-3 scrape:scrape-6", -17, 0.5)
snd("coal_throw", "obj2:sfx100v2_stones_*", -15)
snd("wash", "wet:splash_09 wet:splash_12 wet:splash_14", -17, 0.8, PitchSpread=0.1, GapSeconds=0.3)
snd("cough", "crea:cough_01 crea:cough_02", -15, PitchSpread=0.08)
snd("broom", "mix:broom_a mix:broom_b", -12, GapSeconds=0.3)
# The Player at the strongbox, who must not be heard (ClipSounds in w3_forge.tscn)
snd("box_brick", "mix:box_brick", -20, PitchSpread=0.06)
snd("buckle_break", "mix:buckle_break", -9, 0.8, PitchSpread=0.0)
snd("box_unlock", "mix:box_unlock", -18, PitchSpread=0.02)
snd("box_open", "mix:box_open", -20, PitchSpread=0.02)
snd("box_paper", "obj:paper_01 obj:paper_03 obj:paper_04", -20, PitchSpread=0.04)
snd("box_shut", "mix:box_shut", -20, PitchSpread=0.02)

# Strikes
snd("swing", "swish:swish-[1-9]", -9)
snd("shot", "battle:Bow", -4)
snd("throw", "swosh:swosh-1[45] swosh:swosh-22", -7)
snd("miss", "swosh:swosh-0[57] swosh:swosh-36", -9)
snd("hit_slashing", "krpg:knifeSlice krpg:knifeSlice2 krpg:chop", -1)
snd("hit_piercing hit_precision", "hits:hit10.mp3 hits:hit13.mp3 hits:hit14.mp3", -1)
snd("hit_bludgeoning hit_physical", "kimpact:impactPunch_heavy_00?", 0)
snd("hit_bleed", "wet:slime_07 wet:slime_16", -5)
snd("hit_fire", "rpg:spell_fire_06 rpg:spell_fire_07", -3)
snd("hit_cold", "kimpact:impactGlass_light_00?", -4)
snd("hit_electricity", "kdigital:zap1 kdigital:zap2", -7)
snd("hit_acid", "wet:slime_05 rpg:creature_slime_04", -4)
snd("hit_sonic", "kimpact:impactBell_heavy_00[01]", -4, 1.2)
snd("hit_poison", "crea:burble_01 crea:burble_02", -6)
snd("hit_mental", "magic:magical_6_0", -5, 1.0)
snd("hit_vitality", "cure:Cure4", -6, 1.0)
snd("hit_void", "drain:qubodup-PowerDrain", -5, 1.0)
snd("hit_spirit", "magic:magical_5", -5, 1.1)
snd("hit_force", "kscifi:forceField_000 kscifi:forceField_001", -5, 1.0)
snd("hit_blocked", "kimpact:impactMetal_medium_00?", -3)
snd("hit_critical", "hits:hit20.mp3 hits:hit21.mp3 hits:hit22.mp3", 1)
snd("heal", "cure:Cure2 cure:Cure4", -5)
snd("shield", "kimpact:impactPlate_medium_00?", -5)
snd("downed", "kimpact:impactSoft_heavy_00?", 0)
snd("hero_dies", "kimpact:impactBell_heavy_000", 1, 2.2, PitchSpread=0.0)

# Creature voices
def voice(name, hurt, death, db=-3):
    snd("hurt_" + name, hurt, db, 1.2, PitchSpread=0.09, GapSeconds=0.12)
    snd("death_" + name, death, db + 1, 2.2, PitchSpread=0.09, GapSeconds=0.12)
voice("rat", "rat:qubodupSqueakyRatPain rat:qubodupSqueakyRatAttack", "rat:qubodupSqueakyRatDeath", -7)
voice("goblin", "goblin:goblin-[1256] goblin:goblin-11", "goblin:goblin-[349]")
voice("human", "crea:hurt_0[1245]", "crea2:die_0[124]")
voice("undead", "zombie:zombie-[56] zombie:zombie-1[13]", "zombie:zombie-1 zombie:zombie-9 zombie:zombie-19")
voice("ghost", "ghost:qubodup-GhostMoan05", "ghost:qubodup-GhostMoan01", -4)
voice("bones", "metal:wood_cracking_0?", "metal:wood_falling_0[145]")
voice("insect", "crea2:bug_0[789] crea2:bug_13", "crea2:bug_05 crea2:bug_10 crea2:bug_08", -5)
voice("slime", "rpg:creature_slime_0[123]", "wet:slime_03 wet:slime_09")
voice("stone", "rpg:stones_0[14] break:bfh1_rock_hit_01", "break:bfh1_rock_breaking_0?")
voice("plant", "metal:wood_misc_0[1348]", "metal:wood_breaking_0?")
voice("metal", "kimpact:impactMetal_heavy_00?", "break:bfh1_metal_falling_0[123]", -4)
voice("beast", "beast:monster-[2357]", "beast:monster-[168]")
voice("brute", "artisan:giant3 artisan:giant4 crea:troll_0[123]", "crea2:roar_0[456]")
voice("dragon", "crea:monster_03 crea:roar_03 crea2:monster_12", "crea2:roar_0[46] rpg:creature_roar_03")
voice("dog", "crea:barking_0?", "crea:howl")
voice("reptile", "hiss:monster-10 hiss:Monster-[478]", "hiss:Monster-[23]", -4)
voice("bird", "crea:cute_0[45]", "crea:scream_02", -7)
voice("fey", "crea:cute_0[136]", "crea:cute_09", -5)
voice("fish", "crea:burble_0? crea2:misc_18", "wet:splash_0[24]", -4)
voice("flame", "rpg:spell_fire_07 rpg:spell_fire_01", "rpg:spell_fire_04", -4)
voice("wind", "obj2:sfx100v2_air_03 swosh:swosh-19", "obj2:sfx100v2_air_02", -5)

# Magic: the sound of the casting, then of the effect. Kinds are looked for in this order.
KINDS = []
def magic(kinds, cast, spell, db=-4, longest=2.2):
    for kind in kinds.split():
        KINDS.append(kind)
        snd("cast_" + kind, cast, db - 2, 1.6, GapSeconds=0.15)
        snd("spell_" + kind, spell, db, longest, GapSeconds=0.15)
magic("storm electric lightning thunder", "kdigital:phaserUp1", "obj2:sfx100v2_thunder_01", -3, 2.6)
magic("fire flame ignition explosion", "rpg:spell_fire_0[12]", "rpg:spell_fire_0[345]", -3)
magic("frost cold ice freeze", "magic:magical_7_0", "freeze:freeze")
magic("acid slime poison", "artisan:bubble3", "wet:slime_03 wet:slime_05")
magic("water drench tide mist", "artisan:bubble artisan:bubble2", "wet:splash_0[125]")
magic("wind gust air", "obj2:sfx100v2_air_03", "obj2:sfx100v2_air_0[12]", -6)
magic("sand earth stone rock boulder", "rpg:stones_02", "quake:*Spell_3 break:bfh1_rock_falling_0[12]")
magic("metal adamant", "metal:metal_spring_01", "break:bfh1_metal_hit_0[123]", -6)
magic("wood vine", "metal:wood_squeak_0?", "metal:wood_misc_0[13] metal:wood_cracking_03")
magic("silk web", "swosh:swosh-15", "swosh:swosh-19 swosh:swosh-37", -6)
magic("sound sonic shockwave", "magic:magical_2", "kimpact:impactBell_heavy_00?", -5)
magic("blood bone", "dark:fout-02", "drain:qubodup-PowerDrain", -5)
magic("shadow void death harm curse", "dark:fout-02", "dark:fout-0[13]", -5)
magic("heal vitality holy divine bless light", "magic:magical_4", "cure:Cure[1356]", -5)
magic("spirit occult", "magic:magical_5", "artisan:spell", -5)
magic("mind mental illusion", "magic:magical_2", "magic:magical_3", -5)
magic("time force shield", "magic:magical_7_0", "teleport:teleport kscifi:forceField_002", -5)
magic("primal", "metal:wood_misc_07", "magic:magical_1_0", -5)
magic("arcane", "magic:magical_1_0", "artisan:magic1 rpg:spell_0[12]", -5)

# Which voice a creature folder has: the first row with a word that is in its name. Beasts of no other kind are "beast".
VOICES = [
    ("fey", "soulbound_doll"),
    ("human", "duskwalker"),
    ("brute", "shadow_giant"),
    ("rat", "rat_ _rat wererat ratfolk"),
    ("ghost", "ghost poltergeist shadow phantasmal illusory irnakurse voidworm cloaker phade"),
    ("bones", "skelet"),
    ("undead", "zombie ghoul ghast mummy wight revenant shambler vampire_servitor pusk charnel crawling_hand dullahan graveknight one_armed"),
    ("dragon", "dragon drake wyvern"),
    ("flame", "fire_scamp wildfire salamander"),
    ("wind", "air_scamp whirlwind zephyr jaathoom"),
    ("insect", "ant_swarm giant_ant centipede scorpion_swarm giant_scorpion beetle mantis tarantula spider wasp ankhrav web_lurker vescavor bloodseeker gogiteth"),
    ("slime", "ooze slime jelly gelatinous ofalth ort otyugh globster gibbering earthworm slurk grothlut"),
    ("stone", "statue clay stone_bulwark landslide earth_scamp xorn gargoyle kapoacinth roper stone_mauler"),
    ("metal", "animated_armor iron_warden adamantine rust_monster arbiter"),
    ("plant", "leshy arboreal twigjack sprigjack flytrap scarecrow dezullon animated_broom sargassum needler"),
    ("fish", "shark orca dolphin eel crab reefclaw waterfall water_scamp hippocampus octopus merfolk athamaru azarketi "
             "sedacthy sea_devil skum grindylow naiad chuul tidal bogwid boggard krooth"),
    ("dog", "dog wolf warg hound hyena hyaenodon kholo"),
    ("bird", "eagle harpy hippogriff griffon tengu nosoi cockatrice cauthooj pteranodon bat"),
    ("reptile", "viper python gecko lizard basilisk crocodile serpent granitescale xulgath compsognathus deinonychus "
                "velociraptor hadrosaurid pachycephalosaurus chimera medusa bunyip"),
    ("goblin", "goblin_ kobold mitflit pugwampi jinkin imp redcap homunculus gimmerling caligni cacodaemon"),
    ("fey", "sprite pixie draxie tooth_fairy doll lyrakien cassisian dryad satyr"),
    ("brute", "giant troll ogre ettin cyclops minotaur orc_ bugbear yeti spawn hobgoblin_general gigantopithecus gorilla owlbear"),
    ("human", "halfling dwarf elf_ dromaar duskwalker hobgoblin centaur catfolk jann"),
]

# Music and ambience: file name, pack folder and file, loudness in LUFS, ogg quality, longest seconds (0 keeps it all).
LONG = {
    "title": ("Music", "medieval-exploration", "Exploration_0.mp3", -21, 2, 0),
    "prologue": ("Music", "prologue-theme", "*rologue*heme*.*", -22, 2, 0),
    "sewer": ("Music", "dungeon-ambience", "dungeon002_0.ogg", -25, 2, 0),
    "sewer_deep": ("Music", "dark-shrine-loop", "*.flac", -25, 2, 0),
    "crawl": ("Music", "cave-theme", "*.ogg", -23, 2, 0),
    "meadow": ("Music", "the-field-of-dreams", "*.mp3", -23, 2, 0),
    "hill_night": ("Music", "dark-forest-theme", "*.mp3", -23, 2, 0),
    "stranger": ("Music", "contemplation-0", "*.mp3", -23, 2, 0),
    "battle": ("Music", "battle-theme-a", "*.mp3", -20, 2, 0),
    "boss": ("Music", "determined-pursuit-epic-orchestra-loop", "*.wav", -20, 2, 0),
    "court": ("Music", "laments-of-the-war", "*Preview_0.mp3", -23, 2, 0),
    "tavern": ("Music", "medieval-the-old-tower-inn", "Loop_*.wav", -24, 2, 0),
    "sorrow": ("Music", "sadness", "*.ogg", -23, 2, 0),
    "cell": ("Music", "fantasy-lament-for-a-warriors-soul", "Lament_for_a_Warriors_Soul_REUPLOAD.mp3", -23, 2, 0),
    "ward": ("Music", "memories-of-am-town", "Memories of Am Town_3.mp3", -25, 2, 0),
    "camp": ("Music", "medieval-market-day", "Loop_Market_Day_0.mp3", -23, 2, 0),
    "amb_drips": ("SFX", "dripping-water-loop", "*.flac", -33, 1, 0),
    "amb_sewer": ("SFX", "loopable-dungeon-ambience", "*.ogg", -33, 1, 0),
    "amb_water": ("SFX", "40-cc0-water-splash-slime-sfx", "loop_water_02.ogg", -33, 1, 0),
    "amb_morning": ("SFX", "amb-morning-sounds-perfect-loop", "*.ogg", -33, 1, 0),
    "amb_crickets": ("SFX", "crickets-ambient-noise-loopable", "*.mp3", -36, 1, 0),
    "amb_wind": ("SFX", "windy-ambient-noise", "*.ogg", -35, 1, 0),
    "amb_ward": ("mix", "", "amb_ward", -31, 2, 0),
    "amb_market": ("mix", "", "amb_market", -29, 2, 0),
    "amb_foundry": ("mix", "", "amb_foundry", -28, 2, 0),
    "amb_tannery": ("mix", "", "amb_tannery", -31, 2, 0),
    "amb_forge": ("mix", "", "amb_forge", -31, 2, 0),
    "amb_copper": ("SFX", "boiling-water-loops", "cooking_without*", -33, 1, 0),
    "amb_stream": ("mix", "", "amb_stream", -29, 1, 0),
    "amb_evening": ("mix", "", "amb_evening", -35, 1, 0),
    "amb_hearth": ("SFX", "fireplace-sound-loop", "*.wav", -34, 1, 0),
}

# Finished tracks this script leaves as they are: a slide composed for the game, then the whole of the pack's track.
MADE = {"battle_start": "battle-theme-a", "boss_start": "determined-pursuit-epic-orchestra-loop"}
SLIDE = ("Battle Start Slide", "Composed for Ungilded, played with FluidR3 GM by Frank Wen (MIT)", "FluidR3_LICENSE.txt")

# The music and the ambience of a place or beat, then how many dB to change each by, then seconds into the music it starts at.
SCORES = {
    "title": ("title", ""),
    "freeplay": ("camp", ""),
    "dungeon": ("crawl", "amb_drips"),
    "battle": ("battle_start", ""),
    "boss": ("boss_start", ""),
    "evening": ("", "amb_evening"),
    "title_card": ("prologue", ""),
    "beat:tutorial_narrative_intro": ("prologue", ""),
    "beat:o1_wake": ("meadow", "amb_morning"),
    "beat:o4_woman": ("stranger", "amb_wind"),
    "beat:o4_undead": ("", "amb_wind", 0, -5),
    "hill_dread": ("sewer_deep", "amb_wind", 3, -5),
    "hill_dread_grows": ("sewer_deep", "amb_wind", 8, -3),
    "hill_fight": ("boss", "", 0, 0, 17.97),
    "beat:o4_bite": ("hill_night", "amb_crickets"),
    "beat:c1_court": ("court", ""),
    "beat:c2_tavern": ("tavern", "amb_hearth"),
    "beat:c2_after": ("sorrow", ""),
    "beat:c3_cell": ("cell", "amb_drips"),
    **{"room:" + r: ("sewer", "amb_sewer") for r in
       "s1_drop_tunnel s2_ribbed_tunnel s3_lower_walkway s4_junction s5_collector_walk s6_antechamber".split()},
    "room:s7_cistern": ("sewer", "amb_water"),
    "room:s8_approach": ("sewer_deep", "amb_sewer"),
    "room:s9_hall": ("sewer_deep", "amb_sewer"),
    **{"room:" + r: ("meadow", "amb_morning") for r in "o1_hollow o2_meadows o3_ford o4_swing".split()},
    "room:w1_ward": ("ward", "amb_ward"),
    "room:w2_tavern": ("tavern", "amb_hearth"),
    "room:w3_forge": ("ward", "amb_hearth", -6),
    "room:w4_loft": ("ward", "amb_ward", -4, -9),
    "room:w5_neighbour": ("ward", "amb_ward", -4, -9),
    **{"room:" + r: ("hill_night", "amb_crickets") for r in "o7_den o8_graves".split()},
}


def find(folder, pattern):
    """Files in a pack whose name, with or without its ending, fits. One file for each stem, the best kind first."""
    order = [".wav", ".flac", ".ogg", ".mp3"]
    best = {}
    for at, _, names in os.walk(folder):
        for name in names:
            stem, ext = os.path.splitext(name)
            if ext.lower() not in order or name.endswith(".part"):
                continue
            if fnmatch.fnmatchcase(stem, pattern) or fnmatch.fnmatchcase(name, pattern):
                rank = order.index(ext.lower())
                if stem not in best or rank < best[stem][0]:
                    best[stem] = (rank, os.path.join(at, name))
    return [best[s][1] for s in sorted(best)]


def slug(text):
    return re.sub(r"[^a-z0-9]+", "_", text.lower()).strip("_")


def run(args, data=None):
    done = subprocess.run(args, input=data, capture_output=True)
    if done.returncode:
        raise RuntimeError(done.stderr.decode(errors="replace")[-400:])
    return done


def make_sound(ffmpeg, source, target, longest):
    raw = run([ffmpeg, "-v", "error", "-i", source, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"]).stdout
    a = np.frombuffer(raw, np.float32).copy()
    loud = np.abs(a) > np.abs(a).max() * 0.012
    first, last = loud.argmax(), len(a) - loud[::-1].argmax()
    a = a[max(0, first - RATE // 200):min(last + RATE // 50, first + int(longest * RATE))]
    tail = min(len(a) // 3, int(RATE * (0.4 if len(a) >= longest * RATE * 0.98 else 0.02)))
    a[-tail:] *= np.linspace(1, 0, tail)
    window = RATE // 20
    power = np.convolve(a * a, np.ones(window) / window, "same")
    gain = min(0.7 / np.abs(a).max(), 0.25 / np.sqrt(power.max()))
    run([ffmpeg, "-v", "error", "-y", "-f", "f32le", "-ar", str(RATE), "-ac", "1", "-i", "-", "-map_metadata", "-1",
         "-fflags", "+bitexact", "-c:a", "libvorbis", "-q:a", "4", target], (a * gain).astype(np.float32).tobytes())


def make_long(ffmpeg, source, target, lufs, quality, longest):
    log = run([ffmpeg, "-hide_banner", "-nostats", "-i", source, "-vn", "-af", "ebur128", "-f", "null", "-"]).stderr.decode(errors="replace")
    level = float(re.findall(r"I:\s+(-?[\d.]+) LUFS", log)[-1])
    cut = ["-t", str(longest)] if longest else []
    run([ffmpeg, "-v", "error", "-y", "-i", source, *cut, "-vn", "-map_metadata", "-1", "-ar", str(RATE), "-ac", "2",
         "-af", f"volume={lufs - level:.2f}dB,alimiter=limit=0.9:level=false", "-fflags", "+bitexact", "-c:a", "libvorbis", "-q:a", str(quality), target])


def source_note(folder):
    path = os.path.join(folder, "SOURCE.txt")
    if os.path.exists(path):
        text = open(path, encoding="utf8").read()
        return tuple(re.search(rf"^{k}: (.*)$", text, re.M)[1] for k in ("Title", "Author", "Page"))
    if "kenney" in folder.lower():
        name = os.path.basename(folder).replace("kenney_", "").replace("-", " ").title()
        return name, "Kenney", "https://kenney.nl/assets"
    raise SystemExit(f"{folder} has no SOURCE.txt")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("library")
    ap.add_argument("--ffmpeg", default="ffmpeg")
    a = ap.parse_args()
    missing, jobs, sets, credits = [], {}, {}, {}
    made = tempfile.TemporaryDirectory()

    def mixed(name, target):
        """Render a mix to a wav, credit every pack in it, and give the wav's path."""
        mix, found = mixes.MIXES[name], {}
        for take in mixes.takes(mix):
            pack, pattern = take.split(":")
            folder = os.path.join(a.library, PACKS[pack])
            files = find(folder, pattern)
            if not files:
                sys.exit(f"Not in the library: {take}")
            found[take] = files[0]
            credit(folder, target)
        read = lambda take: np.frombuffer(run([a.ffmpeg, "-v", "error", "-i", found[take], "-ac", "1", "-ar", str(RATE),
                                               "-f", "f32le", "-"]).stdout, np.float32).astype(float)
        sound = mixes.render(mix, read)
        path = os.path.join(made.name, name + ".wav")
        with wave.open(path, "wb") as out:
            out.setparams((sound.shape[1], 2, RATE, 0, "NONE", ""))
            out.writeframes((sound * 0.9 / np.abs(sound).max() * 32767).astype("<i2").tobytes())
        return path

    def credit(folder, target):
        credits.setdefault(folder, set()).add(target)

    for name, (takes, db, longest, more) in S.items():
        files = []
        for take in takes:
            pack, pattern = take.split(":")
            if pack == "mix":
                target = f"mix_{pattern}_{int(longest * 10)}.ogg"
                jobs[target] = (mixed(pattern, "sfx/" + target), longest)
                files.append(target)
                continue
            if pack == "music":
                sub, pattern = pattern.split("/")
                folder = os.path.join(a.library, "Music/OpenGameArt", sub)
            else:
                folder = os.path.join(a.library, PACKS[pack])
            found = find(folder, pattern)
            if not found:
                missing.append(f"{name}: {take}")
            for f in found:
                target = f"{pack}_{slug(os.path.splitext(os.path.basename(f))[0])}_{int(longest * 10)}.ogg"
                jobs[target] = (f, longest)
                credit(folder, "sfx/" + target)
                files.append(target)
        sets[name] = (files, db, more)

    longs = {}
    for name, (kind, sub, pattern, lufs, quality, longest) in LONG.items():
        if kind == "mix":
            longs[name] = (mixed(pattern, f"music/{name}.ogg"), lufs, quality, longest)
            continue
        folder = os.path.join(a.library, kind, "OpenGameArt", sub)
        found = find(folder, pattern)
        if not found:
            missing.append(f"{name}: {sub}/{pattern}")
            continue
        longs[name] = (found[0], lufs, quality, longest)
        credit(folder, f"music/{name}.ogg")
    for name, sub in MADE.items():
        longs[name] = None
        credit(os.path.join(a.library, "Music/OpenGameArt", sub), f"music/{name}.ogg")
    if missing:
        sys.exit("Not in the library:\n  " + "\n  ".join(missing))

    os.makedirs(os.path.join(OUT, "sfx"), exist_ok=True)
    os.makedirs(os.path.join(OUT, "music"), exist_ok=True)
    with ThreadPoolExecutor(6) as pool:
        waits = [pool.submit(make_long, a.ffmpeg, row[0], os.path.join(OUT, "music", n + ".ogg"), *row[1:]) for n, row in longs.items() if row]
        waits += [pool.submit(make_sound, a.ffmpeg, f, os.path.join(OUT, "sfx", n), t) for n, (f, t) in jobs.items()]
        for w in waits:
            w.result()
    for folder, keep in (("sfx", set(jobs)), ("music", {n + ".ogg" for n in longs})):
        for f in os.listdir(os.path.join(OUT, folder)):
            if f.removesuffix(".import") not in keep:
                os.remove(os.path.join(OUT, folder, f))

    write_bank(sets, longs)
    with open(os.path.join(OUT, "SOURCES.md"), "w", encoding="utf8", newline="\n") as out:
        out.write("# Sound and music sources\n\nEvery file here is CC0 1.0 (public domain), except the slide that opens `music/battle_start.ogg` and `music/boss_start.ogg`. `tools/audio/build_sounds.py` trims them, "
                  "sets their loudness and writes them as ogg.\n\n| Pack | Author | Page | Files |\n|---|---|---|---|\n")
        rows = [(*source_note(folder), sorted(files)) for folder, files in credits.items()]
        rows.append((*SLIDE, [f"music/{n}.ogg" for n in MADE]))
        for title, author, page, files in sorted(rows):
            out.write(f"| {title} | {author} | {page} | {', '.join(files)} |\n")
    size = sum(os.path.getsize(os.path.join(OUT, d, f)) for d in ("sfx", "music") for f in os.listdir(os.path.join(OUT, d)))
    print(f"{len(sets)} sounds from {len(jobs)} files, {len(longs)} long tracks, {size / 1e6:.1f} MB")


def write_bank(sets, longs):
    enemies = os.path.join(GAME, "assets", "sprites", "enemies")
    voices = {}
    for folder in sorted(os.listdir(enemies)):
        if os.path.isdir(os.path.join(enemies, folder)):
            voices[folder] = next((v for v, words in VOICES if any(w in folder + "_" for w in words.split())), "beast")
    files = sorted({f for takes, _, _ in sets.values() for f in takes})
    ids = {f: f"t{i}" for i, f in enumerate(files)}
    root = "res" + "://"
    L = [f'[gd_resource type="Resource" script_class="SoundBank" format=3]\n']
    L += [f'[ext_resource type="Script" path="{root}scripts/audio/{c}.cs" id="{c}"]' for c in ("SoundBank", "SoundSet", "SceneScore")]
    L += [f'[ext_resource type="AudioStream" path="{root}assets/audio/sfx/{f}" id="{ids[f]}"]' for f in files]
    for name, (takes, db, more) in sets.items():
        L += [f'\n[sub_resource type="Resource" id="s_{name}"]', 'script = ExtResource("SoundSet")',
              "Takes = Array[AudioStream]([" + ", ".join(f'ExtResource("{ids[t]}")' for t in takes) + "])", f"VolumeDb = {float(db)}"]
        L += [f"{k} = {float(v)}" for k, v in more.items()]
    for name, (music, ambience, *db) in SCORES.items():
        L += [f'\n[sub_resource type="Resource" id="c_{slug(name)}"]', 'script = ExtResource("SceneScore")']
        for key, track in (("Music", music), ("Ambience", ambience)):
            if track:
                assert track in longs, track
                L.append(f'{key} = "{root}assets/audio/music/{track}.ogg"')
        L += [f"{key} = {float(v)}" for key, v in zip(("MusicDb", "AmbienceDb", "MusicFrom"), db) if v]
    L += ["\n[resource]", 'script = ExtResource("SoundBank")']
    L.append("Sounds = Dictionary[String, ExtResource(\"SoundSet\")]({\n" + ",\n".join(f'"{n}": SubResource("s_{n}")' for n in sets) + "\n})")
    L.append("Scores = Dictionary[String, ExtResource(\"SceneScore\")]({\n" + ",\n".join(f'"{n}": SubResource("c_{slug(n)}")' for n in SCORES) + "\n})")
    L.append("Voices = Dictionary[String, String]({\n" + ",\n".join(f'"{k}": "{v}"' for k, v in voices.items()) + "\n})")
    L.append("MagicKinds = PackedStringArray(" + ", ".join(f'"{k}"' for k in KINDS) + ")")
    with open(os.path.join(OUT, "sound_bank.tres"), "w", encoding="utf8", newline="\n") as out:
        out.write("\n".join(L) + "\n")


main()
