# Living room: dust, smoke, flames, haze, draught

First used on the title screen (`scenes/story/title_backgrounds/chapel.tscn`, node `Air`). References: `G:\ug_title\round15_living\refs\NOTES.md`.

- Turn it up or down on `Air` (`RoomAir`): Dust, Shaft, Smoke, Haze, Draught, 0 to 2. 1 is as made.
- Looks: edit `tune.json` or `build.py`, then `python tools/vfx/living_room/build.py`. The lights that dust can catch (`LAMPS`), the
  beam (`BEAM`) and the wicks (`WICKS`) are the chapel's places in world space. Another room needs its own.
- `art.gd` draws the moth and the cobwebs to `assets/fx/living/*.res`.
- `air.gdshaderinc` holds the draught and the candle gutters. `AirMath.cs` has the same sums for lights: change both.
- Dust has no births and no loop. A mote's place comes from its number and the clock.
- The clock is a uniform. With `TIME`, moving leaves and cloth would make Godot draw the shadow maps again every frame.
- `.tres` colours written as `Col` are sRGB; `LAMPS` colours are linear.

Rounds, 2026-12-26
1. Shaft twice too strong, haze greyed the pews, web in mid air.
2. Falling dust read as gold glitter: finer, dimmer, plus the powder streak (`dust_plume`). Hanging threads looked like chains: out.
3. Right half and near space were dead: own light for room and near motes. Smoke thinned by a third.
4. Anthony: "a little too numerous and fast moving ... gentle floating dust motes ... than falling sand". Under half the motes, a third of the
   speed, and a step upstairs now loosens 16 dim motes and a breath of powder that stop within half a metre and hang.
   Steps come every 35 to 80 s, not 15 to 40.
5. Anthony: "make sure the candle smoke connects to the right part of the candles". The smoke stood at a fixed place, faded in from nothing and
   used flame heights a third too low. flame_move() in air.gdshaderinc now moves both the flame and the smoke's foot.
6. The walkable chapel (scenes/world/landmarks/w7_chapel.tscn) has the same parts under Room/Air. Places in the looks are the room's own: RoomAir
   sets "room". Shaft and haze have a "turns" look for a camera that goes round. No near motes there, one gap for loose motes, no powder.
   Look: scenes/dev/ward/w7_chapel_look.tscn, with the argument "study" for timing, near and far views and a film.
7. In the walkable chapel the beam goes with the ceiling piece round it. LampWalker reads CutHouse.GoneAt(BeamFrom) each frame and writes the
   shaders' "boards" (1 stands, 0 off). The room's lights stay on. Look: the same scene with the argument "turns" films the camera going round.
8. Anthony: "the same dusky gloom from the lower ward should reflect here", then "less light beam from the cieling and more emphasis on candle glow".
   The beam is a hint (Air/Shaft 0.22, cooler; put it under the `script` line or Godot ignores it), its dust half as bright. The room's light comes from the candles' own lights.
   Overall light: `Gloom` (RoomGloom.cs). Glowing rings round the flames were tried and taken out: "I want the same look and glow for the candles from before".
