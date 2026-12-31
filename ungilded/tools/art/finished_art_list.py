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
arkus elara fenwick flick friend_v2 friend_v3 garran grub hazel hilde josen oskar own player_farm player_prologue player_v2
player_v3 raven sera slate_eidolon spore tharr thistle vasska wynn
""".split())

# Models our own scripts build, by folder under models/scenery. Code draws their textures too, in an atlas.png
# beside the script or in the script itself. The models cut from bought sprites are in models/room_cuts, which git hides.
# One name per model, so that a strange file in these folders is still reported.
SCENERY = {
    # build_scenery.gd, build_room_nature.gd, build_room_trees.gd, save_rooms.gd in tools/art/scenery, and tools/art/outer
    "": """
atlas boulder_[ab] bush bush_low conifer_[ab] den_crag den_mouth fireweed flowers_mixed flowers_red grass_low_[ab]
grass_tall_[ab] life_apple_[abc] life_atlas_low life_beams life_bee_tree life_bench life_birch_[ab] life_bough_shelter
life_bramble_[ab] life_bridge_foot life_cairn life_cart life_deer_bones life_den_apron life_den_bed life_den_bramble
life_den_drag life_den_roots life_den_snag life_driftwood life_eel_trap life_farm_low_[123] life_farm_north_[ab]
life_farm_west life_fence_[ab] life_field_gate_[ab] life_fern_[abc] life_field_wall_[abc] life_foam life_foam_ring life_gate_leaf
life_gate_pier_[ab] life_hearth life_iris_[ab] life_ivy_[ab] life_leaf_drift life_lily_[abc] life_log_old
life_log_pile life_meadow_[abcd] life_nettle_[ab] life_oak_dead life_oak_fallen life_puddle_[ab] life_reed_[abc] life_ring_post
life_road_grass_[ab] life_rush_[abc] life_ruts_[ab] life_ruts_stone life_sapling_[ab] life_shells life_shrine
life_slabs_lifted life_slabs_loose life_stage life_stone_fallen life_thicket life_thorn_[ab] life_tile_heap life_tiles life_tower_blocks life_tower_foot life_tower_stair
life_trough life_turf_dug_[ab] life_wallow life_well life_willow life_windfalls life_yew mushroom outer_banner_cloth
outer_banner_pole outer_bridge_east outer_bridge_fallen outer_bridge_west outer_cart outer_column outer_column_broken
outer_crypt outer_grave_[abc] outer_grave_cross outer_grave_slab outer_road_arrow outer_road_marker outer_rubble
outer_run_back_[ab] outer_run_cross_a outer_run_low_[235] outer_run_side_[ab] outer_step_stone pebble rock rooms_atlas
rooms_block rooms_cave_web_[ab] rooms_cave_web_strand rooms_cave_web_tuft rooms_coffin rooms_coffin_broken
rooms_coffin_open rooms_column rooms_column_broken rooms_dead_bare rooms_dead_snag_[ab] rooms_desert_bare
rooms_desert_dry_[ab] rooms_desert_grass_[abc] rooms_desert_red_flower rooms_desert_rock_[ab] rooms_desert_stone_[ab]
rooms_drift_[abc] rooms_embalming_table rooms_glow_shroom_[ab] rooms_nature_atlas rooms_rubble rooms_sand_rubble
rooms_sewer_skulls rooms_skull rooms_skull_pile rooms_skull_ribs rooms_snow_bare_[ab] rooms_snow_barrel
rooms_snow_barrels rooms_snow_bush_[ab] rooms_snow_crate rooms_snow_crate_low rooms_snow_pine_[abc]
rooms_snow_pine_far_[abc] rooms_snow_rock_[abc] rooms_snow_rock_low rooms_snow_round_[ab] rooms_snow_wagon
rooms_snow_woodpile rooms_swamp_dead_[abc] rooms_swamp_rock rooms_urns standing_stone tree_great tree_round_[ab]
tree_swing tree_swing_limb
life_bee_hole life_crypt_door life_hearth_mouth
life_barn_back life_barn_door life_barn_door_flat life_barn_hay_a life_barn_hay_b life_barn_hay_c life_barn_loft_front
life_barn_low life_barn_post life_barn_rafters life_barn_rail life_barn_side life_barn_stall_a life_barn_stall_b
life_barn_stub life_crop_carrot_1 life_crop_carrot_2 life_crop_carrot_3 life_crop_carrot_4 life_crop_potato_1
life_crop_potato_2 life_crop_potato_3 life_crop_potato_4 life_crop_turnip_1 life_crop_turnip_2 life_crop_turnip_3
life_crop_turnip_4 life_mill_house life_mill_stones life_look_(branch|path|stone|weeds) life_mill_wheel life_tunnel_open
life_tunnel_shut life_yard_board life_yard_bridge_east life_yard_bridge_west life_yard_chop life_yard_damp_a
life_yard_damp_b life_yard_footing_a life_yard_footing_b life_yard_footing_c life_yard_furrow_a life_yard_furrow_b
life_yard_furrow_c life_yard_leanto life_yard_plough life_yard_ruts life_yard_scarecrow life_yard_straw_a
life_yard_straw_b life_yard_stump life_yard_tent
life_field_mushroom life_wild_berries life_wild_berries_bare life_wild_herb life_wild_leek life_wood_rail
life_clay_bank life_clay_ground_[ab] life_clay_lump life_quarry_block life_quarry_blocks life_quarry_face_[abc]
life_quarry_face_low life_quarry_frame life_quarry_ground_[ab] life_quarry_ladder life_quarry_props life_quarry_rock_[abc]
life_quarry_rubble life_quarry_slab_[abc] life_rockfall
life_duck_eggs life_duck_nest life_lake_boat life_lake_dock life_lake_sand life_reed_stand
""",
    # tools/art/homestead: build_houses.gd, houses.gd and build_farm_pieces.gd, textured by draw_house_atlas.py
    "homestead/": """
apple atlas_houses barn barn_lit bread_oven coop coop_lit cut_stones egg farmhouse_1 farmhouse_1_lit farmhouse_2
farmhouse_2_lit frame_barn frame_farmhouse frame_kitchen frame_smithy frame_trading_post hen_fence hen_gate hen_post
houses_glow houses_solid kitchen kitchen_lit lumber market_cart market_wheel scaffold smithy smithy_lit trading_post
trading_post_lit yard_gate yard_rail
""",
    # tools/art/room_life
    "rooms/": """
ash atlas bale bale_open beaver_dam bedroll bell_cord bier bone_[ab] bone_shelf broken_axle cairn canopic carpet_[ab]
carpet_end catch chips clawed_trunk climb_rope cloth_rolls cocoon cocoon_small coffin_burst column_cracked
column_fall_[abc] column_foot column_shaft crack_[01] dart_holes darts darts_spent dead_weed decoy doll dug dust
earth_fall fence_post film film_afloat fire_ring gap gap_dry gas_bubble gas_plug gas_vent gauge_post gifts_small
grave_new harness_rail ice_crack_[01] ice_hole ice_rim kerb_[abc] lantern_out lid_thrown litter long_pole mail_bag
marker_staff marker_stones monument moss_edge_[012] moss_patch_[01] mural niche niche_bars niche_bars_up niche_casket
offering_table paint_pots plate_down plate_up prints prop prop_desert prop_snow prop_swamp rails reed_knot rock_door
roof_ice rope_line rule_stone rust_run salt_heap sand_heap scaffold scorch skull_row sled sluice snare_bent
snare_floor snare_up spoil spoil_sand stain_[ab] stakes stook strong_niche stubs tea_mat tent_cloth tideline toolbox
tuft urn_round urn_shelf urn_smashed urn_tall wreath wreath_flat
""",
    # tools/art/sewer_details, and draw_pipe_wet.py in tools/art/room_life
    "sewer/": """
atlas branch brick_fall brick_stack cask_half deep deep_atlas depth_post detail drag_shreds drift_branch film
film_afloat foam foam_line gilt_corner grease lime_floor lime_tub lime_wall loose_bricks lye_stain nest old_barrow
old_wall old_wall_b pier_chunk pipe_wet punt rag_crumbs rail_stumps rat_hole root_strand rubbish_wad scoops scrap_bark
scrap_rag scrap_straw shoring shovel sieve silt_bar silt_heap stop_boards tally vault_roots ward_dried ward_household
ward_rooms ward_street web_corner web_strand weed worn_path
""",
    # tools/art/story_sets
    "story/": """
atlas belongings bottle candle cell_bucket cell_chains cell_gate cell_room cell_straw court_bench court_candlestick
court_chair court_clerk_desk court_door court_hearth court_map court_pew court_quill court_rail court_room court_table
dagger jug player_pack store_room store_shelf story_glow story_set tankard tavern_bar tavern_barrel_table tavern_bench
tavern_door tavern_door_arch tavern_door_frame tavern_hearth tavern_lamp tavern_lamp_short tavern_lantern
tavern_lantern_short tavern_room tavern_shelf tavern_stool tavern_table tavern_window
tavern_helmet tavern_notice
""",
    # tools/art/title: chapel_ceiling.gd, chapel_ends.gd, and build_title_statue.py with save_title_statue.gd
    "title_chapel/": """
aveline aveline_stone ceiling ceiling_cracks ends_east ends_north ends_west house_e_wall lamp_shaft room_above
""",
    # tools/art/lower_ward. forge_hammer, forge_things*, log_seat and low_stool come from a script beside the reference work, outside the repo
    "ward/": """
anvil ash_heap atlas_chapel atlas_dirt atlas_forge_ground atlas_forge_things atlas_gate atlas_household atlas_laundry
atlas_opening atlas_rooms atlas_stone atlas_street atlas_timber atlas_trades awning_[ab] bank_edge barrel barrel_[abc]
barrow basket_[ab] bellows blanket_folded blanket_thrown boots bottles_[ab] bowl_[ab] bowl_set bread_board broom
bucket burner_cracked burner_mended cable_[35] candle candle_rack candle_stub cart_wheel carved_toy chain_[35ab]
chamber_pot chapel_altar chapel_candles chapel_dais chapel_east chapel_fall chapel_floor chapel_gifts chapel_glow
chapel_ivy chapel_lamp chapel_light chapel_light_b chapel_north chapel_pew_[abcdef] chapel_post chapel_rubble
chapel_runner chapel_solid chapel_south chapel_stand chapel_stand_b chapel_step chapel_weeds chapel_west chimney_vent
cleric_lantern_old clothes_cord coal_bin coal_hatch coal_heap coal_sack_[ab] cooper copper covered_bridge crate_[abc]
dirt_gap dirt_grime dirt_puddle dirt_solid dirt_soot dirt_track drain_mouth drip_pot drop_face edge_bar_gate edge_cart
edge_drop_rail edge_fallen_stair_lower edge_fallen_stair_upper edge_rope_rail edge_stair_gate far_gate file_tray
foot_shade forge_bench forge_door forge_east forge_floor forge_ground forge_hammer forge_hood forge_north
forge_shelves forge_step forge_things forge_things_glow forge_west foundry_gate game_board garden_wall gate_glow
gate_solid grime_edge grime_edge_corner grime_edge_corner_out grindstone gutter gutter_run hand_lantern handcart
hang_rope harness herb_bundle_[ab] hide_beam hide_frame high_sky high_town high_town_tiles hoist home_bed home_bench
home_chain home_coal home_cord home_drying home_east home_floor home_north home_south home_step home_table home_west
hoop_fire hoops horseshoe horseshoe_heap household_solid iron_bars iron_plates iron_scrap jar_[abc] junk_pile_[ab]
kerb_[ab] kerb_corner kettle key_on_nail kings_road ladder ladle_bucket lamps_gate lamps_stone lamps_street
lamps_timber lantern lantern_mended laundry_arm laundry_basket_[abc] laundry_bats laundry_bundle_[ab] laundry_butt
laundry_coal laundry_copper laundry_cord laundry_east laundry_floor laundry_glow laundry_heap laundry_ladder
laundry_lye laundry_mangle laundry_north laundry_rack laundry_rail laundry_soap laundry_solid laundry_south
laundry_step laundry_table laundry_trough laundry_tub laundry_west leak_bucket lean_shed loaf loft_bed loft_boards
loft_box loft_cord loft_east loft_floor loft_hatch_lid loft_ladder loft_north loft_planks loft_stool loft_table loft_ties
loft_view loft_west log_seat loose_board low_rack low_stair low_stool lower_roofs meal mending_pot_[abcde] mud_track
mug_[ab] neighbour notes_table old_road onion_string opening_solid oven pan paper_rolls patched_curtain
paving_gap_[ab] pegs_apron pegs_clothes pipe_thick_elbow pipe_thick_straight pipe_thick_valve pipe_thick_vent
pipe_thin_elbow pipe_thin_straight pipe_thin_valve pipe_thin_vent plank_bridge plank_walk plank_walk_drain porch
porch_small post_barrel post_bed post_bottle post_candle post_hide post_lamp post_loaf post_sack post_seal post_shirt
pot_[ab] privy prop_beam puddle_[abc] pump pump_bare quench_tub rag_heap raker_gate rakes refuse_heap road_solid
rooms_glow rooms_solid rope_coil rubbish_sack_[abc] rug runoff_gutter runoff_gutter_corner runoff_gutter_drain
sack_[ab] sewing_box shave_horse sheets shelf_goods_[abc] shelf_jars sick_bench sign_barrel sign_bed sign_bottle
sign_candle sign_hide sign_lamp sign_loaf sign_sack sign_seal sign_shirt slats small_forge soot_streak_[ab] stack
stair_pipe stall_[ab] stone_glow stone_glow_far stone_solid stone_solid_far store_in_beams store_in_east
store_in_floor store_in_north store_in_west straw_bed_b street street_glow street_lamp strongbox strongbox_open tavern
tavern_board tavern_board_text tavern_door_street tavern_floor_[0123] tavern_foot tavern_in_beams tavern_in_east
tavern_in_floor tavern_in_north tavern_in_west tavern_roof tavern_sign tavern_window_street timber_glow
timber_glow_far timber_solid timber_solid_far tip tool_rack tool_roll trades trestle_[ab] vat_[abc] wall_lamp
wall_lantern wall_peg wall_pegs wall_shelf wall_stub wall_vent ward_oven wash_trough washbasin washing_line_4a
washing_line_4b washing_line_4c washing_line_5a washing_line_5b washing_line_5c wide_stair wood_stack
bedroll candle_wax height_notches mushroom_tray nail_board chapel_door hang_sheet hidden_key house_t_door loose_brick muck_heap pump_lever sewer_mouth sick_blanket strongbox_box strongbox_lid
""",
}

# Whole folders that build scripts write as one set. Moved with the parts the game does not load.
UNITS = ("models/props", "shaders/vfx", "ui/kenney", "world")

# Single files and patterns: ours or openly licensed. Only the ones the game loads are moved.
OURS = (
    r"audio/((sfx|music)/[^/]+\.ogg|SOURCES\.md|[^/]+\.tres)",  # CC0, listed in audio/SOURCES.md by tools/audio/build_sounds.py
    r"shaders/.+",                                  # our shaders, and VFX Essential (MIT, licenses/vfx-essential.txt)
    r"fx/(acid_splash|death_dust|flask_throw|spider_net|thrown|treat_wounds)/.+",
    r"fx/living/[^/]+\.(res|tres)",                 # tools/vfx/living_room: art.gd draws the moth and cobwebs, build.py writes the rest
    r"story/[^/]+\.tres",
    r"portraits/[^/]+\.tres",                       # frame tables, the pictures they name stay in assets
    r"ui/[^/]+\.tres",
    r"ui/(hud_icons|map_icons|dungeon_map)/.+",          # Kenney, CC0
    r"ui/conditions/((tiles/|pixel/own/)?[a-z]+\.png|[^/]+\.tres|SOURCES\.md)",  # tools/art/draw_condition_badges.py, draw_broken_armor.py, draw_pixel_badges.py, and the icon table
    r"ui/advance_mark\.png",
    r"ui/roll_die\.png",                            # tools/art/draw_roll_die.py, drawn from code
    r"ui/roll_icons\.png",                          # tools/art/draw_roll_icons.py, drawn from code
    r"ui/damage_dice\.png",                         # tools/art/draw_damage_dice.py, drawn from code
    r"fonts/pixeloid/.+",                           # SIL OFL 1.1
    r"fonts/input_prompts/.+",                      # Kenney Input Prompts Pixel, CC0, made into a font by tools/input_prompts/build_font.py
    # design/story-characters: painted from our own briefs and sprites, or drawn by our scripts from our own sprites.
    r"sprites/npcs/(glowing_woman|one_armed|garrison_(captain|(falchion|halberd|axe)(_2)?))/.+",
    r"sprites/npcs/(father|father_dead|mother|magistrate|cleric|stranger|friend_captive|player_bound|player_chained)/.+",
    r"sprites/npcs/(kiss|hug_cleric|hug_player|dungeon_merchant|dungeon_trainer)/.+",
    r"sprites/npcs/(bite|tie|shove_in|lead_off|hold_back|hold_mother|hold_player|hold_player_rope|hold_player_irons|mother_player|help_up|kneel_rope|kneel_watch|hand_over|court_clerk|townsfolk_[123])/.+",
    r"sprites/npcs/ward_(beggar|blind|carrier|child|coalman|cooper|cooper_helper|foundry_[12]|girl|goodwife|idler)/.+",
    r"sprites/npcs/ward_(pass_man|pass_gran|pass_elder|mate|storeman|foodseller|washer_2|customer|porter_2|dough_girl|neighbour|home_child|tip_girl|bride|tooth_child|rope_beggar|blind_man|rope_cowl|rope_founder|rope_smith|rope_maid|rope_wife|rope_child|rope_widow|rope_woman|rope_aunt|rope_trader|rope_girl|tanner_2|mop_woman|tavern_gran|patron_[123])/.+",  # design/story-characters/ward/looks
    r"sprites/npcs/ward_(laundress|oven_woman|porter|raker|sick|stallholder|tanner|washer)/.+",
    r"sprites/npcs/folk_[a-z0-9_]+/.+",
    r"sprites/wildlife/(crow|doe|duck|duck_hen|frog|heron|insects|rabbit)/.+",  # shy animals, drawn by our scripts
    r"portraits/stranger\.png",                     # design/story-characters/portraits/hood_portrait.py, drawn from code
    r"sprites/decor/lantern(_mended|_out)?(_n)?\.png",  # tools/art/draw_lantern.py and draw_mended_lantern.py
    r"sprites/decor/sewer/seeker_\w+\.png",
    *(rf"models/scenery/{folder}({'|'.join(names.split())})\.(res|tres|tscn|json|png)" for folder, names in SCENERY.items()),
    r"models/scenery/(palette_\w+\.res|scenery_\w+\.tres|NOTES\.md)",  # colours and materials of the same scripts
    r"models/scenery/ward/(house_[a-z]|outer_wall_[abc])(_far|_foot|_high|_low|_roof|_floor_\d)?\.(res|tscn)",
    r"homestead/(farm|buildings|trips|schedules|talks)\.json",  # the homestead's own rules data, no art
    r"homestead/farm_ground\.txt",                  # tools/world/homestead/draw_farm.py, text only
    r"homestead/map_marks\.json",                   # the small pictures of the homestead map, drawn as rows of letters
    r"fishing/fishing\.json",                # the numbers of the rod and the fish, text only
    r"fishing/bite_mark\.png",                     # tools/ui/bite_mark.py, drawn from code
    r"fishing/hanging/(fish_(roach|perch|trout|carp|eel|pike)\.png|hang_points\.json)",  # tools/art/farm_tools/hanging_fish.py, drawn from code
    r"gathering/spots\.json",                       # what can be gathered and with which tool, text only
    r"icons/homestead/(fiber|ironwork|grave_moss|pale_mushroom)\.png",  # tools/ui/goods_icons.py, drawn from code
    r"rooms/[a-z_]+\.tres",                         # tools/world/room_life, text only
    r"story/freeplay/[^/]+\.tres",                  # the talks that open Freeplay, text only
    r"story/outside/[^/]+\.tres",                   # the talks on the outside maps, text only
    r"audio/sfx/bees_hum\.res",                     # tools/art/outer/build_insects.gd, made by code
    r"story/ward/(steps/)?[^/]+\.tres",             # the ward's talks, text only
    # tools/art/lower_ward/ground/paint_ground.py, painted by code from the map
    r"textures/terrain/ward/(SOURCES\.md|(cobble_field|cut_planks|drain_scum|fill_stone|mud_field|smoke_puff|w1_dirt|w1_reach)\.png)",
    # tools/art/ground_sides.py, ground_fields.py, cave_wall.py and cave_floor.py, drawn from code
    r"textures/terrain/((swamp/)?bank/earth(_top|_turf)?|cave/rock_(face|face_top|ground|top)|(crypt|sewer|tomb)/rock_top)\.png",
    r"textures/terrain/(desert/canyon(_top)?|farm/loft_boards|snow/(ice_sheet|ledge(_top)?))\.png",
    # design/ui/party-menu: pixel grids in status/icons.py and key_items/icons.py. key_dagger, key_key and key_letter are cut from the seeker's props
    # key_bread and ward_map: tools/art/lower_ward/key_bread.py and map/draw_ward_map.py, drawn from code
    r"ui/party/(ac_shield|fortitude|reflex|will|perception|key_(book|bread|dagger|key|lantern|letter|map|piece)|ward_map(_lit)?)\.png",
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
    ("Raven Premium, shipped in the game but not shared", r"ui/conditions/pixel/raven/.+"),
    ("Alagard font, licence not confirmed", r"fonts/alagard/.+"),
    ("Other fonts, sharing not allowed or not confirmed", r"fonts/(compass_9|knightwood|pixel_bastarda)/.+"),
    ("Source not recorded", r"title/.+|sprites/enemies/placeholder_\w+/.+|textures/terrain/[^/]+|"
                            r"ui/(combat_check_\w+|d20_outline|folio_\w+|tip_arrow|map_panel_neutral|result_\w+|button_\w+)\..+"),
)
