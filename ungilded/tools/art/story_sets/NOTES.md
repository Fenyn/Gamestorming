# The court, the tavern, the back room and the cell

These are the four indoor scenes that end the Prologue.

| Part | File |
|---|---|
| Rooms and lights | `scenes/story/cutscene/rooms/*.tscn` (first written by `write_sets.py`) |
| Staging | the stage cues in `assets/story/c1_court.tres`, `c2_tavern.tres`, `c2_after.tres`, `c3_cell.tres` (first written by `stage.py`) |
| Who draws each person | `assets/story/story_cast.tres`. One row per person, used in all four scenes |
| The execution | `scenes/story/cutscene/execution_cut.tscn`: the black, the slash, the sound and their times |
| The title card | `scenes/story/title_card.tscn` |
| Order of the scenes | `Beats` in `scenes/story/prologue.tscn`, from `b_court` to `b_title_card` |

To play them, open `scenes/dev/court_play.tscn` and press F6. In the game, press F9 and choose Jump, then `c1_court`.

`write_sets.py` and `stage.py` replace what they write. After a change in the editor, do not run them again. Both need the names to write, such as `write_sets.py tavern` and `stage.py c2_tavern`. `build_sets.gd` builds only the models whose names begin with what follows `--`.

To build the models again:

1. `python tools/art/story_sets/draw_atlas.py` paints the textures.
2. `Godot --headless --path . -s tools/art/story_sets/build_sets.gd` builds the models into `assets/models/scenery/story`.
3. `python tools/art/story_sets/blade_sound.py` makes the blade's sound, `assets/audio/blade_cut.tres`.

All of it is our own work. The barrels, crates and sacks marked `rooms_rooms_*` come from the room palette (`assets/models/room_cuts`), which git does not track.
The references are in `design/world/refs_court_tavern_cell`.

The court's staging: `design/world/refs_court_tavern_cell/COURT_NOTES.md`. Change it in `court()` of `stage.py`, then run `stage.py c1_court`.

## Characters and clips

`story_cast.tres`: `Folders` holds each person's sprite folder. While a folder has no `sprite.tres`, `StandIns` draws the person. `WalkSpeeds` gives the guards the clip `walk` in these scenes only.

| Cue | What it does |
|---|---|
| `PoseCue` | Plays a clip of the actor's own (`pour`, `drink`, `nod`, `cover_eyes`, `grief`). `Otherwise` plays while the art lacks the clip |
| `PoseCue`, `Stays` | The clip keeps its last picture. `stage.py` sets it by itself when a mark at the end poses the same person again, or the plain stand would flash between the two clips |
| `PoseCue`, `From` and `Still` | Starts at a later picture, or stands on that picture |
| `PoseMark` | Cues for one picture of a clip, such as the loose cup that goes as the hand takes it. Frame -1 is the end of the clip |
| `PairCue` | Shows a joined picture (`kiss`, `hug_cleric`, `hug_player`, `hold_mother`, `hold_player`, `mother_player`, `help_up`) in place of two people. Nothing shows until `story_cast.tres` has its row and its folder has a sprite. The two must stand where the first picture has them |
| `WalkCue`, `Points` | A way in metres that misses the furniture |
| `PieceCue`, `Swing` | A lamp that swings and comes to rest |
| `ShotCue`, `BlurPast` | Everything further than this from the camera is out of focus |
| `BlackCutCue`, `Behind` | Cues in the black. Their delays count from the moment the view comes back |

A line clicked on early: what is left of its cues plays in the order of its times, people still on the way hurry to their mark, and only then does the next line move them (`CutsceneSet.Late.cs`).

`father_dead` is a row of its own, and takes the Father's place in the black.
Where the text stands: `design/cinema-text/NOTES.md`.

Walks: `SPEED` in `stage.py` holds each walk's metres per second. A walk without a pace of its own moves at it. Nobody is put somewhere else at a cut. Everyone is placed once and walks from then on.

Drinks: the Father and the Magistrate stand before the bar, not across it, and the camera looks straight at it (yaw 0). People are flat pictures turned to the camera. Seen from the end of the bar (yaw 84), their arms and waists reached into it. The cups and the bottle stand in the middle of the bar, where the hands reach them in the picture. The clips `pour_two`, `cup` (Father, Magistrate) and `blade` (Magistrate) come from `design/story-characters/acts/bar.py`, then `install_cast.py father magistrate`. While a cup or the dagger is in a hand, the loose one is hidden. The Magistrate keeps his cup in his hand from the toast to "It is time", so the Father fills only his own for the last round (`pour`). After line 11 the Magistrate walks off at the left and round behind the camera to (6.4, 6.1), so he never crosses the Father's face. Line 12 holds the bar picture for 1.5 s, so that a quick click does not show him on that way.

Toast: the two stand 0.96 m apart and the cups touch 0.24 s into `toast`. `clink_sound.py` makes the sound, `assets/audio/cup_clink.tres`, and `SoundCue` plays it.

Light: every lamp in the four rooms has a source, listed in `design/world/refs_court_tavern_cell/LIGHTS.md`. In the cell the barred gate is the only way in, and all light comes from its side. `ActorRim` on a room's root sets how strongly a lamp behind or beside a person lights their edge. `Outlines` names the people no lamp lights, such as the Stranger.

Judge light only in pictures saved through `ScreenPicture` (`CourtPlay`, `SpikeBase`). The game draws with `hdr_2d` on, so the view's image is linear half floats. Turning it into bytes before sRGB makes rings and coloured patches in the darks that the game does not have.

Portraits: `PORTRAITS` in `stage.py` lists the scenes whose box shows the speaker's face. All four do.

The killing: a guard kills the Father on the Magistrate's order. It is the falchion soldier, "The Guard" of line 4.

The tavern's street door and window, in metres in the room's own coordinates: door opening x 1.0 to 2.4 with sides 1.25 high and a half circle to 1.95; glass x 2.84 to 4.16, from 0.84 to 1.69 high. The wall is 0.3 thick with its inner face at z 0. Meshes: `tavern_door_arch` (one leaf), `tavern_door_frame`, `tavern_window`, finished on both sides so that the street can use them. The back room's door keeps the square leaf `tavern_door`. The tavern has six-sided `tavern_lantern` meshes; the cell and the court keep `tavern_lamp`.

The glass of the window and the door's round pane: `GLASS` and `PANES` in `draw_atlas.py`, twelve straight-edged panes that shine as painted. Keep them dimmer than the lanterns.

The Stranger's offered hand has a thin warm edge, painted into `offer` by `hand_edge.py`. Run that again after `install_cast.py stranger`.

Joined pictures (`PairCue`): a new one ends only a picture that shares its two people or its sprite, so two can show at once.

Checks: `continuity.py` reads a track written by `CourtPlay` and lists who jumps, walks through things or stands in front of the speaker. Its head has the commands. Play each scene with `line=0.15` too, which clicks on as fast as the game allows.

Framing: more room before a face than behind the head. The Stranger's shots have the lit wall behind the bars at the Stranger's back.

Tavern floor and layout (2026-12-27): `plank_floor` in `build_sets.gd` lays one set of boards over the whole room, in the tavern and the back room. The middle table stands by the east table by day (`make_tavern.py`) and on the south side in the death scene (`write_sets.py`), where it stays out of the shots. Do not rerun `draw_atlas.py` over the shipped atlas: it draws `ashlar_a` differently each time. The new pictures were pasted in below y 352.

The court's windows (2026-12-27): `draw_skyline.py` paints one night city 29 by 10 m and the windows' lead lattice. `build_sets.gd -- court_lattice court_skyline` puts them in two meshes. The city stands 3 m behind the wall's inner face, so each window shows its own part and it shifts as the camera moves. The palace is behind the west window, the clock tower and the dome behind the middle one, the foundries behind the east one. `picture()` dims it to half its painted light; keep it dimmer than the faces. The `window` picture in the atlas is no longer used.

The mugs' warm grey (2026-12-27): the taverns' blue room light made cold grey pewter look blue, so the `pewter` picture in the atlas now has the `mug` colours. The dagger has the old cold steel as `blade`.
