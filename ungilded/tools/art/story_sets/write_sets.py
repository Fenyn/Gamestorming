"""First draft of the four story sets: writes scenes/story/cutscene/rooms/*.tscn. Running it again replaces them,
so once a scene has been changed in the editor, change it there and leave this alone.
Run: python tools/art/story_sets/write_sets.py"""
import pathlib, sys
ROOT = pathlib.Path(__file__).parents[3]
OUT = ROOT / "scenes/story/cutscene/rooms"
STORY = "res://assets/models/scenery/story/"
CUTS = "res://assets/models/room_cuts/"
SPEAKERS = {"The Player": "player_bound", "The Friend": "friend_captive", "The Magistrate": "magistrate", "The Guard": "guard",
            "The Father": "father", "The Stranger": "stranger"}


def v(*xs): return f"Vector3({', '.join(f'{x:g}' for x in xs)})"
def col(h): return "Color({:.3f}, {:.3f}, {:.3f}, 1)".format(*(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)))


class Scene:
    def __init__(self, name, note, ambient, energy, back, exposure, vignette, platforms="", rim=0., outlines=()):
        self.name, self.note, self.nodes, self.ext, self.platforms = name, note, [], {}, platforms
        self.tint = "FFFFFF"
        self.rim, self.outlines = rim, outlines
        self.player = "player_bound" if name == "CourtRoom" else "player_chained"
        self.look = ambient, energy, back, exposure, vignette
        for key, kind, path in [("set", "Script", "res://scripts/story/cutscene/RoomSet.cs"), ("camera", "Script", "res://scripts/story/cutscene/CutsceneCamera.cs"),
                ("terrain", "Script", "res://scripts/terrain/TerrainStage.cs"), ("actor", "PackedScene", "res://scenes/story/cutscene/cutscene_actor.tscn"),
                ("cast", "Resource", "res://assets/story/story_cast.tres"), ("overlay", "Script", "res://scripts/look/ScreenOverlay.cs"),
                ("look", "Script", "res://scripts/look/LookScene.cs"), ("post", "Shader", "res://assets/shaders/post_grain_vignette.gdshader"),
                ("flicker", "Script", "res://scripts/props/FlickerLight.cs")]:
            self.ext[key] = (kind, path)

    def mesh(self, node, model, at, turn=0., parent="Room", root=STORY, scale=1., extra=""):
        self.ext[model] = ("ArrayMesh", f"{root}{model}.res")
        lines = [f'[node name="{node}" type="MeshInstance3D" parent="{parent}"]', f"position = {v(*at)}"]
        if turn: lines.append(f"rotation_degrees = {v(0, turn, 0)}")
        if scale != 1: lines.append(f"scale = {v(scale, scale, scale)}")
        self.nodes.append("\n".join(lines) + f'\nmesh = ExtResource("{model}")\n{extra}')

    def omni(self, node, at, colour, energy, reach, flicker=0., shadow=False, parent="Lights", size=0.):
        s = f'[node name="{node}" type="OmniLight3D" parent="{parent}"]\nposition = {v(*at)}\nlight_color = {col(colour)}\nlight_energy = {energy:g}\n'
        s += "light_specular = 0.0\n" + ("shadow_enabled = true\nshadow_blur = 1.5\n" if shadow else "") + (f"light_size = {size:g}\n" if size else "") + self.mask() + f"omni_range = {reach:g}\nomni_attenuation = 1.2\n"
        if flicker: s += f'script = ExtResource("flicker")\nEnergySwing = {flicker:g}\nRate = 1.3\n'
        self.nodes.append(s)

    def motes(self, node, at):
        """Dust that shows in a lamp's light."""
        self.ext["motes"] = ("PackedScene", "res://scenes/story/cutscene/torch_motes.tscn")
        self.nodes.append(f'[node name="{node}" parent="Room" instance=ExtResource("motes")]\nposition = {v(*at)}\ntransparency = 0.6\namount = 9\n')

    def spot(self, node, at, turn, colour, energy, reach, angle, parent="Lights", shadow=True):
        self.nodes.append(f'[node name="{node}" type="SpotLight3D" parent="{parent}"]\nposition = {v(*at)}\nrotation_degrees = {v(*turn)}\n'
            f"light_color = {col(colour)}\nlight_energy = {energy:g}\nlight_specular = 0.0\n" + ("shadow_enabled = true\n" if shadow else "") + self.mask() +
            f"spot_range = {reach:g}\nspot_angle = {angle:g}\nspot_angle_attenuation = 0.7\n")

    def mask(self):
        """Lamps leave out the layer of the people who stay outlines (RoomSet.OutlineLayer 6)."""
        return f"light_cull_mask = {(1 << 20) - 1 - (1 << 5)}\n" if self.outlines else ""

    def sun(self, node, turn, colour, energy):
        self.nodes.append(f'[node name="{node}" type="DirectionalLight3D" parent="Lights"]\nrotation_degrees = {v(*turn)}\n'
            f"light_color = {col(colour)}\nlight_energy = {energy:g}\nlight_specular = 0.0\n")

    def write(self):
        amb, energy, back, exposure, vignette = self.look
        head = "[gd_scene format=3]\n\n" + "".join(f"; {l}\n" for l in self.note) + "\n"
        head += "".join(f'[ext_resource type="{k}" path="{p}" id="{i}"]\n' for i, (k, p) in self.ext.items())
        head += f'''
[sub_resource type="CameraAttributesPractical" id="camera_attributes"]

[sub_resource type="CanvasItemMaterial" id="grade_material"]
blend_mode = 3

[sub_resource type="Environment" id="environment"]
resource_local_to_scene = true
background_mode = 1
background_color = {col(back)}
ambient_light_source = 2
ambient_light_color = {col(amb)}
ambient_light_energy = {energy:g}
tonemap_mode = 2
tonemap_exposure = {exposure:g}
ssao_enabled = true
ssao_radius = 0.8
ssao_intensity = 1.0
glow_enabled = true
glow_intensity = 0.6
glow_bloom = 0.0
glow_hdr_threshold = 0.95

[sub_resource type="ShaderMaterial" id="post_material"]
shader = ExtResource("post")
shader_parameter/vignette_color = Color(0, 0, 0, 1)
shader_parameter/vignette_strength = {vignette:g}
shader_parameter/vignette_radius = 0.42
shader_parameter/vignette_softness = 0.6
shader_parameter/grain_strength = 0.0
shader_parameter/grain_size = 1.5
shader_parameter/grain_fps = 8.0

[node name="{self.name}" type="Node3D"]
script = ExtResource("set")
{self.platforms}ActorScene = ExtResource("actor")
Cast = ExtResource("cast")
Speakers = Dictionary[String, StringName]({{
{(","+chr(10)).join(f'"{a}": &"{b}"' for a, b in {**SPEAKERS, "The Player": self.player}.items())}
}})
ShowsAccessories = false
{f"ActorRim = {self.rim:g}"+chr(10) if self.rim else ""}{"Outlines = Array[StringName](["+", ".join(f'&"{o}"' for o in self.outlines)+"])"+chr(10) if self.outlines else ""}
[node name="Stage" type="Node3D" parent="."]
unique_name_in_owner = true
script = ExtResource("terrain")

[node name="Camera" type="Camera3D" parent="."]
unique_name_in_owner = true
attributes = SubResource("camera_attributes")
fov = 26.0
far = 120.0
script = ExtResource("camera")

[node name="Look" type="Node3D" parent="." node_paths=PackedStringArray("Environment", "Post")]
script = ExtResource("look")
Environment = NodePath("WorldEnvironment")
SpriteTint = {col(self.tint)}
Post = NodePath("Post")

[node name="WorldEnvironment" type="WorldEnvironment" parent="Look"]
environment = SubResource("environment")

[node name="Post" type="CanvasLayer" parent="Look"]
layer = 0

[node name="Overlay" type="Node2D" parent="Look/Post"]
material = SubResource("post_material")
script = ExtResource("overlay")

[node name="Lights" type="Node3D" parent="."]

[node name="Room" type="Node3D" parent="."]

[node name="Pieces" type="Node3D" parent="."]
unique_name_in_owner = true

[node name="Actors" type="Node3D" parent="."]
unique_name_in_owner = true

[node name="Props" type="Node3D" parent="."]
unique_name_in_owner = true

[node name="GradeLayer" type="CanvasLayer" parent="."]
layer = 0

[node name="Grade" type="Node2D" parent="GradeLayer"]
unique_name_in_owner = true
visible = false
material = SubResource("grade_material")
script = ExtResource("overlay")

'''
        OUT.mkdir(parents=True, exist_ok=True)
        (OUT / f"{self.file}.tscn").write_text(head + "\n".join(self.nodes), encoding="utf8", newline="\n")
        print(self.file, len(self.nodes), "nodes")


def court():
    s = Scene("CourtRoom", ["The Magistrate's court at night, 13 x 11 m. The doors are in the west wall at z 6.2 to 7.4. The platform is north of z 3.9, its steps from x 4.6 to 8.4.",
        "The Magistrate's desk stands at x 5.0 to 8.0, the window behind it. The clerk's desk is at (2.6, 5.1), the evidence table at (10.2, 5.0). The captive's mark is (6.5, 6.0).",
        "Light: the three windows, the hearth, and a candle on each of the two desks and the table."],
        "7084B4", .26, "050608", 1.1, .42, 'Platforms = Dictionary[Rect2i, float]({\nRect2i(0, 0, 13, 4): 0.3\n})\n', rim=1.2)
    s.file = "court_room"
    s.sun("Fill", (-38, -24, 0), "94A8D6", .24)
    for i, x in enumerate((2.4, 6.5, 10.6)):
        s.spot(f"Window{i + 1}", (x, 3.9, .35), (-42, 180, 0), "9DB4DC", 6, 11, 36, shadow=i == 1)
    s.omni("Embers", (11.9, .55, 6.25), "FFB47E", 2.8, 7.5, .22, True, size=.15)
    s.omni("DeskLight", (5.45, 1.75, 3.1), "FFB765", 2.4, 4.6, .1, parent="Pieces")
    s.omni("TableCandle", (10.98, 1.05, 4.85), "FFB765", 1.2, 3.6, .1)
    s.omni("ClerkCandle", (3.05, 1.28, 5.15), "FFB765", 1.5, 3.8, .1)
    s.mesh("Walls", "court_room", (0, 0, 0))
    s.mesh("Bench", "court_bench", (6.5, .3, 2.75))
    s.mesh("Chair", "court_chair", (7.75, .3, 1.35), -18)
    s.mesh("Table", "court_table", (10.2, 0, 5.0))
    s.mesh("Hearth", "court_hearth", (13, 0, 6.25))
    s.mesh("Candle", "candle", (10.98, .54, 4.8))
    s.mesh("ClerkDesk", "court_clerk_desk", (2.6, 0, 5.1))
    s.mesh("ClerkCandlestick", "candle", (3.08, .75, 5.18))
    for i in range(4):
        s.mesh(f"RailWest{i + 1}", "court_rail", (.5 + i, .3, 3.72))
    s.mesh("RailEast1", "court_rail", (8.5, .3, 3.72))
    s.mesh("PewWest1", "court_pew", (.35, 0, 9.3))
    s.mesh("PewEast", "court_pew", (12.7, 0, 9.4), 180)
    # Shut; a leaf opens outward, into the passage.
    s.mesh("DoorNorth", "court_door", (-.12, 0, 6.2), -90, parent="Pieces")
    s.mesh("DoorSouth", "court_door", (-.12, 0, 7.4), 90, parent="Pieces")
    # The lamp in the passage. It lights the hall only while the doors stand open.
    s.mesh("PassageLamp", "tavern_lamp_short", (-1.0, 1.95, 6.42), extra="cast_shadow = 0\n")
    s.spot("DoorLight", (-1.0, 1.45, 6.5), (-13, -94, 0), "FFC07A", 0, 9, 40, parent="Pieces")
    s.mesh("DeskCandle", "court_candlestick", (5.45, 1.05, 2.75), parent="Pieces")
    s.mesh("Quill", "court_quill", (2.2, .785, 5.1), parent="Pieces", extra="visible = false\n")
    # Laid down during the scene, so both start out of sight.
    s.mesh("Map", "court_map", (9.8, .545, 4.75), 4, parent="Pieces", extra="visible = false\n")
    s.mesh("Dagger", "dagger", (9.61, .55, 5.16), 176, parent="Pieces", extra="visible = false\n")
    s.write()


def tavern():
    s = Scene("TavernRoom", ["The Father's tavern in the Lower Ward, 10 x 8 m. The street door is in the north wall at x 1.0 to 2.4 and the back room's",
        "door in the west wall at z 4.6 to 5.3. The bar runs from x 4.7 to 8.9 with the Father's side to the north. The lamp hangs over the",
        "Father's mark at (4.6, 4.7), and nothing stands within 1.5 m of it. Seats 0.32 m, tables 0.50 m, bar 0.68 m high."],
        "A88C78", .17, "060505", 1.1, .42, rim=1.)
    s.file, s.tint = "tavern_room", "FFFFFF"
    s.sun("Fill", (-42, -22, 0), "FFD9B4", .1)
    for i, (x, sh) in enumerate(((2.9, False), (7.2, True))):
        s.mesh(f"Lamp{i + 1}", "tavern_lantern", (x, 2.55, 2.55))
        s.omni(f"LampLight{i + 1}", (x, 2.0, 2.85), "FFC58C", .55, 6, .07, sh)
    # Over the open floor, on an arm from the post. Its own iron casts no shadow, or the cage would stripe the room.
    s.mesh("Lamp3", "tavern_lantern_short", (4.5, 2.51, 4.7), extra="cast_shadow = 0\n", parent="Pieces")
    s.omni("LampLight3", (0, -.53, 0), "FFC58C", 2, 5.5, .07, True, size=.12, parent="Pieces/Lamp3")
    s.omni("Fire", (9.0, .6, 4.6), "FF8B46", 2.2, 5.5, .2, True, parent="Pieces")
    s.mesh("BarCandle", "candle", (4.95, .68, 2.45))
    s.omni("BarCandleLight", (4.95, 1.15, 2.35), "FFC48A", 1.2, 3.8, .1)
    s.omni("TableCandleLight", (1.6, .95, 6.85), "FFC48A", .7, 2.6, .1)
    s.spot("Street", (1.7, 2.2, -1.9), (-28, 180, 0), "7F9AD0", 9, 8, 32)
    s.motes("Dust", (4.5, 1.1, 4.3))
    # The street lamp outside, through the coloured glass.
    s.omni("WindowGlow", (3.5, 1.1, .4), "FFB878", .3, 1.8)
    s.mesh("Walls", "tavern_room", (0, 0, 0))
    s.mesh("DoorFrame", "tavern_door_frame", (1.7, 0, 0))
    s.mesh("Window", "tavern_window", (3.5, .84375, 0))
    s.mesh("Bar", "tavern_bar", (6.8, 0, 2.3))
    s.mesh("ShelfWest", "tavern_shelf", (5.6, 0, .02))
    s.mesh("ShelfEast", "tavern_shelf", (7.75, 0, .02))
    s.mesh("Hearth", "tavern_hearth", (10, 0, 4.6))
    s.mesh("TableEast", "tavern_table", (7.9, 0, 4.8), -3)
    s.mesh("BenchEastFar", "tavern_bench", (7.9, 0, 4.2), 2)
    s.mesh("BenchEastNear", "tavern_bench", (7.95, 0, 5.42), -5)
    s.mesh("TableWest", "tavern_table", (1.55, 0, 6.9), 7)
    s.mesh("BenchWestFar", "tavern_bench", (1.5, 0, 6.3), 4)
    s.mesh("StoolWest", "tavern_stool", (2.65, 0, 6.95))
    s.mesh("StoolEast1", "tavern_stool", (6.81, 0, 4.8))
    s.mesh("StoolEast2", "tavern_stool", (8.99, 0, 4.85))
    s.mesh("BarrelSouth", "tavern_barrel_table", (7.5, 0, 7.2))
    s.mesh("BarrelCandle", "candle", (7.62, .5, 7.24))
    s.omni("BarrelCandleLight", (7.62, .95, 7.2), "FFC48A", 1.5, 3.4, .1)
    s.mesh("StoolSouth1", "tavern_stool", (6.85, 0, 7.35))
    s.mesh("StoolSouth2", "tavern_stool", (8.1, 0, 7.0))
    s.mesh("BarStool1", "tavern_stool", (8.0, 0, 2.98))
    s.mesh("BarStool2", "tavern_stool", (8.6, 0, 3.0))
    s.mesh("Barrels", "rooms_rooms_barrel_stack", (9.4, 0, 1.0), root=CUTS)
    s.mesh("Crate", "rooms_rooms_crate", (.45, 0, 7.55), 12, root=CUTS)
    s.mesh("Barrel", "rooms_rooms_barrel", (5.2, 0, .45), root=CUTS)
    s.mesh("DoorWest", "tavern_door_arch", (1.0, 0, -.02), 0, parent="Pieces")
    s.mesh("DoorEast", "tavern_door_arch", (2.4, 0, -.02), 180, parent="Pieces")
    s.mesh("BackDoor", "tavern_door", (-.02, 0, 5.3), 90, parent="Pieces")
    s.mesh("Bottle", "bottle", (5.99, .68, 2.04), 0, parent="Pieces")
    s.mesh("CupFather", "tankard", (6.05, .68, 2.19), 90, parent="Pieces")
    s.mesh("CupMagistrate", "tankard", (6.02, .68, 2.33), -90, parent="Pieces")
    # The guests' own cups, in their hands until they get up.
    for name, at, turn in (("CupOne", (2.29, .5, 6.95), 0), ("CupTwo", (7.18, .5, 4.8), 180), ("CupThree", (8.62, .5, 4.85), 0)): s.mesh(name, "tankard", at, turn, parent="Pieces", extra="visible = false\n")
    s.mesh("CupTable", "tankard", (2.1, .5, 6.7), 0, parent="Pieces")
    s.write()


def store():
    s = Scene("BackRoom", ["The back room of the tavern. Its door to the tavern is in the north wall by tile (1, 0)."],
        "80788C", .3, "040405", 1.1, .45, rim=.5)
    s.file = "back_room"
    s.sun("Fill", (-40, -20, 0), "B4B0C8", .2)
    s.omni("Candle", (4.7, 1.05, 1.85), "FFB05E", 2.4, 6.5, .12, True, size=.3)
    s.omni("Doorway", (1.35, 1.5, -.75), "FFA855", .8, 2.6)
    s.spot("Tavern", (1.35, 1.9, -1.4), (-26, 180, 0), "FFA855", 8, 8, 32)
    # What the floor throws back of the doorway's light, low, or the round table's barrel is a black shape under its own top.
    s.omni("FloorBounce", (3.75, .35, 2.75), "D99058", .45, 1.7)
    s.mesh("Walls", "store_room", (0, 0, 0))
    s.mesh("Shelf", "store_shelf", (5.55, 0, .12))
    s.mesh("Table", "tavern_barrel_table", (4.6, 0, 1.6))
    s.mesh("CandleStick", "candle", (4.72, .51, 1.8))
    s.mesh("Barrels", "rooms_rooms_barrel_stack", (.7, 0, 4.7), 90, root=CUTS)
    s.mesh("Sacks", "rooms_rooms_sacks", (5.7, 0, 3.3), -70, root=CUTS)
    s.mesh("Crate", "rooms_rooms_crate", (3.0, 0, .6), 6, root=CUTS)
    s.mesh("Barrel", "rooms_rooms_barrel", (5.9, 0, 2.2), root=CUTS)
    s.write()


def cell():
    s = Scene("CellRoom", ["A cell underground. The gate in the bars is the only way in: hinges at x 4.75, lock at x 3.55, and it swings into the cell. The lamp on the passage's far wall shows",
        "the Stranger's outline. GateLight is a door further along the passage, out of sight, that lets light in ahead of him. FriendLight is what comes through the gate:",
        "it stands in the gate's mouth, low when the gate is shut and brighter when it is open. The Stranger is an outline: no lamp lights him."],
        "6C7078", .32, "020203", 1.1, .5, rim=.8, outlines=("stranger",))
    s.file = "cell_room"
    s.spot("GateLight", (7.3, 1.7, -1.45), (-10, 112.4, 0), "FFD9A0", 0, 12, 16, parent="Pieces")
    s.spot("FriendLight", (3.55, 1.35, .05), (-17, 118, 0), "FFC88A", 1.2, 6, 42, parent="Pieces")
    s.mesh("Walls", "cell_room", (0, 0, 0))
    s.mesh("Straw", "cell_straw", (1.6, .01, 1.45))
    s.mesh("Chains", "cell_chains", (2.12, .1, .0))
    s.mesh("PassageLamp", "tavern_lamp", (3.75, 2.1, -2.32))
    s.omni("Passage", (3.75, 1.45, -2.05), "FFB066", 7, 7, .05, True)
    s.mesh("Gate", "cell_gate", (4.75, 0, -.15), parent="Pieces")
    s.mesh("Bucket", "cell_bucket", (.5, 0, 3.0))
    s.write()


# Name the rooms to write: "write_sets.py court". Without a name it stops, so nobody writes over another room by accident.
ROOMS = {"court": court, "tavern": tavern, "store": store, "cell": cell}
if not sys.argv[1:] or any(name not in ROOMS for name in sys.argv[1:]): sys.exit("write_sets.py " + " | ".join(ROOMS))
for name in sys.argv[1:]: ROOMS[name]()
