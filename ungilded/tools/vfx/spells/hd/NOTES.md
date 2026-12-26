# HD spell and ability effects

Built by `build.gd` from `recipes.gd` and `kit.gd`. Run `build_noise.gd` once, then `build.gd`, then `../build_spell_effects.gd` to register the scenes.

## References

Eight kept from 48 candidates in `F:/UnityNVME/Art/Reference Material/`: Triangle Strategy fire explosion, FFT Ivalice Chronicles fire, Octopath Icewind, FFT IC crystal, Octopath Luminescence, FFT IC holy pillar, Triangle Strategy ring, Triangle Strategy purple spell. Studied only, no pixels used.

## Rounds

1. Glow washed out the sprites. Pool and halo energy cut.
2. to 4. Timing, erosion and colour on the stage (`stage.gd`).
5. Live casts (`spell_vfx_range.tscn -- --hd-vfx-test --spell=<id>`). Fireball sized to its 20 ft burst. Bolt tails grow from the hand.
6. Rage flame covered the body. The `push` uniform in `puff.gdshader` now moves it behind the sprite from any camera side. Elemental Toss rock and dust brightened.

7. Juice pass, asked for by the designer on 2026-12-22 so these eight can act as anchors. Weight table, dimmed board, creature flash and shove, floor marks, and a new second layer on every effect. The veil first showed dark screen tiles near units, because it was shaded at the unit; it is now shaded at the lens. Rage and Force Barrage were faint on a bright floor, so bands now cover part of the floor.

8. Rage rebuilt, asked for by the designer on 2026-12-22 ("Rage needs a revision but the rest look good"). It was loose fire tufts in Fireball's orange and ended in about a second. Five references kept from 32 aura candidates (Unity Asset Store packs 314008 and 315384, the Unreal "Anime Aura VFX" thread) share one shape: a sheet that starts at the feet, wraps the whole body, stands above the head and leaves the body clear. `aura.gdshader` draws that sheet in dark red. Red pulls in for 0.18 s, the aura bursts, then a second swell at 0.80 s with steam. The sheet leans back with height so it never crosses the face, and it covers the floor so it reads on a bright one. The designer approved it on 2026-12-22 with the flames 25% smaller, so the sheet is now 2.18 by 2.4 m.

## Anchor rules for new effects

Pick the closest anchor, copy its recipe, change the shapes and the palette, then set its row in `WEIGHT` (`build.gd`).

| Strength | Anchor | Shake | Hold | Shove | Veil |
|---|---|---|---|---|---|
| Large area | Fireball | 0.75 | 0.10 s | 0.42 m | 0.75 |
| Single heavy hit | Elemental Toss | 0.42 | 0.08 s | 0.34 m | 0.45 |
| Several light hits | Force Barrage | 0.16 each, 0.34 last | 0.07 s | 0.26 m | 0.50 |
| Hold, then release | Frostbite | 0.20, then 0.30 | none | none | 0.55 |
| Self power-up | Rage | 0.45 at 0.18 s, then 0.28 at 0.80 s | 0.08 s from 0.23 s | none | 0.60 |
| Healing or boon | Heal, Lay on Hands, Haste | none | none | none | 0.40 to 0.50 |

1. A cast has four parts: light gathers for 0.36 s, the hand lets go, the bolt flies (if any), the impact lands.
2. The brightest frame comes in the first 0.06 s of the impact, and the hold keeps that frame on screen.
3. Every blow colours the creature, moves it away from the source, and leaves a mark on the floor that fades within 3 s.
4. Boons never shake the camera or push anyone. Each has one fast thin ring (`ripple`) and its own shape on the body.
5. One light per effect and at most 220 particles, except Fireball.
6. Shards are stretched slivers, not even diamonds.
7. Check every effect with `--hd-vfx-test` on the dark floor, with `--day`, and with `--ai`.

## Default looks

A spell with no effect of its own gets one of four, chosen in `SpellVfxCatalog.For`: `boon` (no defense), `hex` (a defense, no damage), `strike` (damage or a spell attack), `circle` (an area). The colour and the floor sign come from the caster's tradition; a strike takes the colour of its damage type when that has one. They stay weaker than the seven anchors, because a spell that matters should get its own effect. The references are the same aura candidates as Rage (floor rings, light at the rim). `sigil.gdshader` keeps its line width and pixel grid at any size.

Approved by the designer on 2026-12-22 with one change: the arcane sign has eight points, one for each school of magic. The `hex` hoops were lost against a body, so there are now two instead of three, with a pale core and a dark edge (`edge` in `band.gdshader`). These looks are now the fallback for the 83 spells that nobody casts in a fight.

## Parts palette

`looks.txt` holds one line for each of the 214 combat spells: material, main shape, second part, arrival, area. `forms.gd` has the main shapes, `parts.gd` the second parts, `shapes.gd` the materials and the drawing helpers. The designer approved eight samples on 2026-12-22 ("those all look great"): Paralyze, Grasping Vine, Cave Fangs, Resist Energy, Invisibility, Vampiric Feast, Summon Undead, Unexpected Windfall.

1. To change a spell, edit its line, run `build.gd`, then `../build_spell_effects.gd`. `build.gd` also writes `scripts/fx/SpellVfxLooks.cs`, so rebuild the C# too. `gallery.gd` renders the impacts alone.
2. Do not add a line for a spell that has an anchor. Its scene would replace the approved one.
3. A wall plays where the player places it, in pieces about 4 m long. `SpellWallView` then raises the lasting wall in the spell's material, from 1.1 to 1.45 s.
4. A summon plays on the square where the creature arrives (`PlaySummoning`), not on the caster.
5. A sign over the head is for conditions that have no visible shape, such as fear, blindness or age.

## More shapes, asked for by the designer on 2026-12-22

He wrote "lets try and add even more patterns and effect styles and types to reduce repetition". Before this, 71 of the 214 spells used one of four shapes (orbit, waves, crest, coil) and almost every spell had the same round light on the floor.

- `styles.gd` adds 26 main shapes that do not circle the body: tethers, cage, lances, drop, sky, bloom, panes, dial, script, tide, flock, tree, stars, bubbles, crown, flames, rift, loom, curtains, slabs, net, blast, fountain, shafts, solid, stack.
- A seventh column in `looks.txt` names a floor pattern: squares, spiral, circles, zigzag, rays, petals, hexes, ripples, heptagram (all in `sigil.gdshader`), cracks or stain (`mark.gdshader`). Without it the floor light is round.
- No main shape is on more than nine spells. Look at the counts before adding a line, and take a shape with a low one.
- The eight anchors and the eight approved samples did not change.

References: 132 candidates (72 effect pack pictures, 60 pixel effect pictures from itch.io), eight kept. Studied only, no pixels used.

| Reference | Taken |
|---|---|
| Chain effect on a body (Unity Asset Store) | Lines that hold the body from fixed points |
| Flower circles (Unity Asset Store) | Flowers as separate shapes on the floor |
| Skull cloud (Unity Asset Store) | A face larger than the creature, half smoke |
| Lightning set (Unity Asset Store) | Thin forked bolts from the top of the picture |
| Splash (Unity Asset Store) | A torn crown that leans outward |
| Thundersnow, Magic VFX Pack 1 | A sword that falls, a tear in the air, slanted stones |
| CreativeKind, Holy Spell Effects | Script ribbon, square seal, joined stars |
| CreativeKind, Magic Spell Effects 15 | Spiral, linked circles, broken rays, line solids |

## Class abilities

`abilities.txt` holds one line per hero ability: material, main shape, second part, moment, floor pattern. A row ending in `+` is the scene the target shows. Moments: `hit` on the blow, `hit2` in turns on several blows, `self`, `target`, `reach` on the target and turned away from the user, `aim` from the user toward the target.

- `feats.gd` has the shapes of the eight samples, `moves.gd` the shapes for the rest.
- `GodotPresenter3D.Abilities.cs` plays them. Blows find their ability through the damage outcome. Other abilities use the id on `ActionUsed`, or the last action the creature paid for on autobattle and enemy turns.
- A blow is over in a third of a second, so check it with `gallery.gd --file=abilities --blows`.
- Plain movement, drawing, reloading, hiding, sneaking and sustaining have no effect. Rage, Lay on Hands and Battle Medicine keep their own.
- The designer on the first eight samples: "Pretty good for most of them but we could do one more revision pass". The revision was drawn on 2026-12-22. He then said "Courageous anthem was pretty good actually", so it has its first version back. Lingering Composition uses the `anthem` shape.

## Monster breaths, areas and roars

The rows under "Monster areas" and "Roars" in `abilities.txt`, with their shapes in `monsters.gd`. The engine says `AbilityStarted` once the cost is paid. The creature plays its clip, then `PlayMonsterArea` puts the effect down before anyone rolls a save.

- Moments: `around` spreads from the creature, `burst` is thrown at a corner, `line` runs from its edge, `aim` is a cone. A `+` row is what each creature that hears a roar shows, later for those further away.
- `trail` is Trample: the scene plays on each stride, and the `+` row on each creature as the runner enters its space.
- A burst at a corner of the creature's own space has no flying shot.
- When the party has not found the creature, only the `+` rows play, so its place stays secret. Hunted Fear needs this.
- Disgusting Demise starts in the middle of another creature's action. It must not mark that action as already shown.
- Baleful Glow and Light Flash light the board for the length of the effect. The scarecrow's lasting light is a lamp (see Lamps).
- A line is stretched to the squares it covers. Nodes named `Even...` keep their shape.
- Roars reach 30 to 100 feet in the rules and all draw 30 feet.
- `spell_effects.tres` needs `build_spell_effects.gd` again after a new row, or the effect does not play and nothing says so.
- Play one on the test board: `spell_vfx_range.tscn -- --hd-vfx-test --monster=ankhrav --spell=spray-acid`, with `--gap=` for the distance and `--bestiary` for the older pack. The other flags are listed at the top of `SpellVfxRange.Monsters.cs`.
- References, for study: Pixel Fire (horneonne) for the breath with a narrow hot start and a wide ragged front, Pixel Burst (dotplays) for the splash and the shock ring, Pixel VFX (riclmbr) for liquids and debris, all on itch.io, and pimen's earth effect for ground that breaks before the dust.

## Monster bites, holds, moves and tricks

The rows under "Monster tricks" in `abilities.txt`, with their shapes in `tricks.gd`. `PlayMonsterTrick` plays the ones that sit on a creature (`self`, `target`, `reach`). Blows go through `PlayBlow` like the class abilities.

- `tile` puts the scene on the square the ability is laid on (Construct Trap). The effect ends; no trap stays on the board.
- `quick-grenadier` has a fire, an acid (`-acid`) and a cold (`-cold`) row. `BlowLook` picks one from the damage type.
- `Throws` lists the abilities that fly a flask first. `Drinks` lists those whose blood flies back to the monster.
- Jaunt has a `+` row for where the creature comes out. The rules send no movement event for it, so it plays on `ActionUsed`.
- Reactions and free abilities send `AbilityStarted` but no `ActionUsed`.
- No effect on purpose: Reactive Strike, Scratch, Goblin Scuttle, Swim Away, Swift Leap, Scamper, Elf Step and Tighten Coils (it shows through Constrict).
- `scenes/dev/monster_ability_vfx_spike.tscn` starts every monster ability that has a look and checks that its scene plays.
- `--probe` on the test board sends the ability's event without its rules, for one the monster will not choose. `--grab`, `--prone`, `--awake`, `--hurt` and `--ally=` set up the others.
- References, for study, all on itch.io: blood-fx (jasontomlee) and Super Pixel Blood (untiedgames) for bites, kiddolink's fourth pack for the holds, pimen and cyberek water for Jet, dreamypixelart for poison, free-game-assets for the trap.

## Swarms

The rows under "Swarms" in `abilities.txt`, with their shapes in `swarms.gd`.

- `creature:ability` is one creature's own look for an ability it shares with others. `AbilityLook(id, by)` tries it first. The scene's name has a dash in place of the colon.
- `space` is a moment and a footprint. The scene is built 2 m wide, and the game scales it to the swarm's space. The `+` row shows on each creature caught.
- The animals are cells 48 to 63 of the glyph atlas: a leap and a bite for each, cut from the approved swarm sprites.
- `pry` shows on the one creature it hits. `cling` is a reaction. `plaque-burst` plays when the swarm dies. `devour-all` plays with each stride.
- To film one with the swarm on top of two heroes: `--monster=wasp-swarm --spell=swarming-stings --gap=-1`.
- References and what each was used for: `design/vfx/swarm_refs/PICKS.md`.

## Shouts across the board

`shouts.gd` holds Baleful Shriek (60 feet) and Primordial Roar (100 feet). Both build on `Monsters.roar`. Their rings run the full distance. The rest stays within 5 m of the creature, which is about what the screen shows.

## Lasting auras

`AuraFieldView` (`scenes/fx/auras/aura_fields.tscn`, in `combat.tscn`) draws every aura that is on. It reads the creatures' active features (`ISaveAuraProvider`, `IAuraProvider`, `LuminescentAuraFeature`) and `SpellAuras`.

- The squares are the ones `AuraSystem` tests: `AreaCalculator.GetPF2eDistance` from the source's square. The aura follows the token square by square while it walks.
- Looks are in `aura_looks.tres`, keyed by aura or spell id, then `trait:fear` and so on, then `helpful`, `harmful` or `other`. `Motion` is 0 for haze, 1 for rings, 2 for light.
- Auras with the same look are drawn as one field, so two ghouls make one patch.
- A hidden or swallowed creature shows no aura. An aura wider than 300 feet, one that only touches its owner, and one that fits nobody on the board stay off.
- `SpellZoneMesh3D` no longer fills the squares of a spell aura. It still draws other zones.
- The shader reads the board behind it and dims the aura in dark places.
- To film one: `spell_vfx_range.tscn -- --hd-vfx-test --monster=harpy --spell=name --aura=stench`, or `--cast=bless,15`. `--start` is for an aura the monster has to begin, `--map=sewer` for a generated map.
- References, for study, on itch.io: sanctumpixel (aura rings), ashishlko11 (haze), fellor and cyberek (poison motes).

## Elemental Toss by element

`elements.gd` holds the air, water, metal and wood versions: a thrown chunk (`BOLTS` gust, blob, spike, log) and what it does on contact (`hd-toss-*`). Weight, timing and length match the stone version.

- The look follows the sorcerer's elemental choice (`SpellVfxProfile.For(caster)`), because earth, water and wood all deal bludgeoning damage.
- To film one: `spell_vfx_range.tscn -- --hd-vfx-test --spell=elemental-toss --element=wood`.
- References, for study, on itch.io: pimen (earth and wood), nyknck (wind), codemanu (hits), cyberek (water).

The scarecrow's light uses the lasting auras: `BalefulGlowFeature.IsLit` turns it on, and the look is `baleful-glow` in `aura_looks.tres`. To film it add `--use=baleful-glow --rolled`.

## Lamps

`BoardLightView` (`scenes/combat/board_lights.tscn`) puts a lamp on the board for every light in the rules: `EncounterLighting.AllSources()` and the spell zones of bright or dim light. An effect scene should not carry its own lasting light.

- The bright and dim radii come from the rules, so a new light needs no work here. Its colour comes from `Tints`, by the light's name in kebab case.
- Wall torches and the scripted lantern bring their own lamps and get none here (`SetDrawnElsewhere`).
- The two widest lamps cast shadows. One lamp costs about 0.4 ms a frame.
- To film one: `spell_vfx_range.tscn -- --hd-vfx-test --spell=name --light=light --map=sewer --near --no-torch`. `--light` also takes `field`, `aura` and `monster` (with `--monster=flash-beetle`).
- `board_lighting_spike.tscn` checks that a lamp comes and goes with its light.

## Breaths, cries and the ground they leave

- `breaths.gd` has the cones and the line, `clouds.gd` has what fills a place, `dins.gd` has cries, songs and threats.
- The moment `arrive` in `abilities.txt` is for an area at the end of the monster's own Stride. It waits for the Stride.
- A burst flies as the bolt of its material (`LOBBED` in `build.gd`). The rest fly as acid.
- Squares that a breath leaves behind are drawn by `AuraFieldView` when `aura_looks.tres` has a look named `zone:` and the key of the zone. Other zones keep their plain squares.
- `draw_wail.py` draws the wailing face into cell 39 of `spell_glyphs.png`. Run `build_glyphs.gd` after it.
- References: `design/vfx/breath_refs/PICKS.md`.

## Heavy blows, rushes and thrown things

- `blows.gd` has what lands: axe and club swings, rocks, claws, quills, stingers, the boot. `rushes.gd` has lashes, the chain, dives, charges and strides.
- A `+` row under a `hit` row is what the user shows before the blow: `around` as it starts, or `trail` on each stride.
- `ability@strike` is the look of one Strike of an ability, for example `unstoppable-charge@jaws`. `creature:strike@name` is the look of a plain Strike, for example `roper:strike@strand`. A Strike that deals 0 damage can use it too.
- The footprint `fly:rock` sends `hd-bolt-rock` to the target before the blow. The new bolts are rock, marble, adamant, boulder and quill.
- The needler's bomb goes by its damage type: `generate-bomb-fire` and so on. The plain row is for poison and for the sickness, which deals no damage.
- `draw_boot.py` draws the boot into cell 20 of `spell_glyphs.png`. Run `build_glyphs.gd` after it.
- To film an ability whose conditions are hard to meet, let the creature's plain Strike wear its look: `--monster=krooth --spell=aquatic-ambush --as=jaws`. `--hp=30` sets the monster's Hit Points and `--before=50` keeps more frames from before the blow.
- References: `design/vfx/strike_refs/PICKS.md`.

## Extras on a hit

- `riders.gd` has what a Strike leaves on the creature it hits: the mind lash, the slime slap, the shroud, the injection, the gravestone, the larvae, the burned eyes, the pheromones. `sever` is for Cut Free.
- The monster's own clip already shows its limb or weapon. Draw only the mark it makes.
- `creature:strike@name-acid` is the look of a hit that adds acid damage. The plain row is for a hit that adds none.
- Cut Free plays its look only when a limb lets go.
- Lines on the body are `cut`s. A `cord` is a mesh and the sprite hides it.
- `draw_riders.py` draws the gravestone and the larvae into cells 21 to 23 of `spell_glyphs.png`. Run `build_glyphs.gd` after it.
- `--as` lends a creature's look too: `--monster=noxious-needler --spell=strike@syringe-acid --as=syringe`. `--friend=goblin-warrior` puts a creature in place of the second hero.
- References: `design/vfx/onhit_refs/PICKS.md`.

## Ordinary hits

- `hits.gd` has one look for each kind of damage: `slit` for slashing, `prick` for piercing, `thump` for bludgeoning, `weep` for bleed, and `singe` for the rest in the colours of the element.
- The rows are `hit-<damage>` and `hit-<damage>-critical`. Bleed has no critical row. Acid keeps the `AcidSplash` scene. Precision and untyped damage use the bludgeoning look.
- `SpellVfxCatalog.HitLook` picks the row. `ShowHit` in the presenter plays it in place of `HitSpark`.
- They play on almost every attack, so each one ends in half a second and stays smaller than an ability.
- To film one: `--spell=hit-fire-critical --probe --held`. `--back --gap=0` puts it on the monster.

## Follow-ups on a creature just hit or still held

- `holds.gd` has the tooth left in the wound (`lodged`), the second jaws (`gullet`) and the fangs through armour (`prise`). The other rows reuse shapes from the other libraries.
- `--grab` starts a hero in the monster's hold. `--as=claws` lets a plain Strike wear a look that needs rare conditions, such as the chuul's mandibles.

## Reactions

- `answers.gd` has what a monster does on somebody else's turn. Each one is over in about a second. The Strikes among them reuse older shapes.
- `ricochet` turns a blow. `wing` in `TUNED` sweeps a web up first, `rock` breaks a stone in the hand. `cover` with `struck` also turns the blow.
- `founder` drops the body as rubble. `tone` in `TUNED` darkens the rocks for a material that is already pale.
- The cloud that Cinder Dispersal leaves is the look `zone:cinder-dispersal` in `aura_looks.tres`.
- The mummy pharaoh's and the chimera's extra Reactive Strikes have no row, because the weapon hits cover them.
- References: `design/vfx/react_refs/PICKS.md`.

## Auras that raise the floor, and gazes

- `tools/vfx/auras/build_growths.gd` writes the spikes, roots and marble rocks (`growth_*.res`). `AuraLook.Growth` lists the pieces and `GrowthPerSquare` says how many stand in a square. Less than one leaves some squares empty.
- `AuraGrowth.cs` raises the pieces when the aura reaches a square and sinks them when it leaves. The monster's own squares stay clear.
- Many small pieces read as litter. Fewer and larger ones read as spikes.
- `stare` in `answers.gd` opens an eye over the monster. `brief` in `TUNED` makes it shorter. `petrify` climbs the target as stone plates and drops off.
- Statuary Aura starts at the bulwark's own first turn, so it needs that turn in a test.
- References: `design/vfx/gaze_refs/PICKS.md`.

## Help, answers and arrivals

- `helps.gd` has what a monster does for itself or its side, three answers that are always on, and two creatures that join a fight.
- `regrow` with `armor` in `TUNED` also throws off armour plates. `mire` is mud at the feet. The mud that stays is the look `zone:ground-manipulation`.
- Hush stays as the look `hush-on`. The phade is invisible, so neither part shows until the party finds it.
- `charger` and `bud` are drawn for a creature two squares wide. The presenter puts them in the middle of the squares the rules name.
- `GodotPresenter3D.Arrivals.cs` keeps a newcomer out of sight until its effect opens. A split jelly joins before its effect plays, and a steed after.
- Slime drawn with faceted chunks reads as rock. Round puffs with no glow read as slime.
- Play an effect in the test fight with `--probe`. The ochre jelly splits only when a blade or lightning hurts it.
- `build.gd` stops when an effect draws nothing. Run `build_spell_effects.gd -- --hd-only` to list new effects. Without that option it saves the older stock scenes again.
- References: `design/vfx/help_refs/PICKS.md`.

## The common spells and the smaller monsters

- `staples.gd` draws the spells cast most often. `prowls.gd` draws the strides and wing beats before a small monster's Strike.
- `crest.gdshader` draws a shield or a moon that faces the camera. `stroke.gdshader` is lightning, `slick.gdshader` is a wet pool, and `print.gdshader` is a foot print or a feather.
- `save_link` writes `bolt-link-arc` and `bolt-link-line`, the lightning between two points. They are drawn at the length they are mostly seen at. A short one that is stretched loses its kinks.
- In `looks.txt`, the arrival `bolt:name` picks what flies. In `TUNED`, `"aimed": true` turns an effect along the cast.
- `Feats.spark` shows faintly before its moment. Use `Staples.glint` for a flash that must not show early.
- Grease in the colour of its material reads as holy light. It needs a dark body and a few curved highlights.
- The test fight casts a spell that picks squares in its area form, on four squares by the target.
- More setups for a monster in the test fight: `--frail` (the friend has 1 HP), `--burning` (the monsters burn), `--flood` (every square is water).
- References: `design/vfx/common_refs/PICKS.md`.

## Monster moves drawn from the monster's own body

- Every monster effect starts from that monster's body, lore and ability. A leopard's pounce lands four paws and rakes, and a rhino's charge shows one horn.
- `packs.gd` has the smaller monsters' moves. `prey.gd` has nests, insects, thorns and what the dead leave. `marks.gd`, `scars.gd` and `sins.gd` have the extras that some monsters add to a hit.
- `bodies.gd` has whole parts of one monster: wings, a head, a claw, loose hide. Inside `plane()` x is right, y is up and z comes toward the viewer.
- `Styles.blade` is drawn from one side only. Turn it round with `PI` on y, or a feather or plate that faces the viewer is invisible.
- `"clear": true` in `TUNED` keeps the middle of `glassburst` open, so the target can be seen.
- `extras.txt` lists those extras, one line each: `mark <monsters> <ability> <material> <hexes or -> <shape>`.
- `Packs.chest(across, up, out)` gives a point on the body. The head is at about 0.27 up.
- Shapes from these five libraries turn with the camera (`TowardViewer` on `StockSpellFx`). The rest turn with the blow.
- In `abilities.txt`, own colours can follow the material: `mucus:a0b060,506020`.
- An area look can depend on the damage: `alchemical-rupture-acid` and so on.
- The `strand` shader draws nothing until `head` is set. Use 1.2 for a whole strand.
- Two libraries must not share a function name. `solid` in `marks.gd` broke the shape `solid` in `styles.gd`.
- `shelf.gd` makes a contact sheet of many scenes in one run. `--film` gives 20 moments a row.
- The spells in this set that never cast in the test fight are Forbidding Ward, Sacred Beasts and Hippocampus Retreat.

## Late abilities (three groups, installed 2026-12-24)

- `gusts.gd` has breaths, bursts and strides. `maws.gd` has heads, arms and tails that face the viewer. `choirs.gd` has the zoaem, nosoi and jann. `haunts.gd` has the poltergeist's room, the shadow, the whirlwind, the draxie, the satyr and the cacodaemon's soul lock. `pranks.gd` has what faces the viewer in that group.
- An ability whose name ends in brackets picks its own row: "All Made One (Fire)" plays `all-made-one-fire`, "Play the Pipes (Sleep)" plays `play-the-pipes-sleep`. An area aimed away from its user picks `<id>-far`. `ShapeLook` in `GodotPresenter3D.Abilities.cs` does this.
- Draxie Dust has one look, because the outcome is rolled after the effect starts.
- The poltergeist's body clip throws the chair, jug and knife, so Telekinetic Storm and Telekinetic Defense only show what they do on landing.
- Frighten needs two changes to be seen. Core must call `Effect.Begins` before the ability's start event, and `PlayMonsterArea` waits 0.3 s for the board to show a creature that has just become visible.
- Disperse has no effect for the return, because no event is raised for it.
- `caco_head` opens and shuts with `caco_bite`, keys `[time, how open]`. `dark_man` is a figure in x and y with its feet at the origin. `oddment` is one thing out of a house.
- Fired in a test fight without drawing: 22 of 28 tried in groups 1 and 2, and 7 of 10 tried in group 3. Never came up: Ramming Speed, Fiendish Healing, Sprint, Tooth Tug, Hurricane Blast, Jet, Cacodaemonia, Soul Lock, Telekinetic Defense. Not tried: Eat Soul Gem, Shadow Spawn, the scree, flame and acid breaths, Verdant Burst, Archon's Protection.

## Last gaps (installed 2026-12-24)

- `rusts.gd` faces the viewer: the rust monster's feelers and rust, Divine Weapon, Lightning Swap and Scoundrel's Surprise. `carries.gd` is one stride per call: Carry Off Prey, Barreling Charge, Bashing Charge, Shielded Stride, Tap into Blood (Step) and Burrow.
- Lightning Swap always shows a sword and an axe, and Antenna Disarm always shows a sword, whatever the creature holds.
- In a test fight without drawing, Antenna Disarm fired. Rust and Carry Off Prey never came up. The hero actions have not been tried in a fight.
- The otyugh's Reposition has its own row, `otyugh:reposition` (`tentacle_haul` in `rusts.gd`). A hero's Reposition keeps the push.
- Caustic Mucus and Spit Venom fly as a ball of slime (`SPAT` in `build.gd`, `spat_head` in `carries.gd`). They flew as the plain acid spark before.
- Later fights without drawing: Reposition, Frighten, Soul Lock and Telekinetic Defense fired. Cacodaemonia did not come up in two tries.
- `stands.gd` has Ferocity, Nimble Dodge (wererat) and Glide (leaf leshy). Orcs and the cyclops use `heart_stands`; the boar, daeodon and woolly rhinoceros have rows of their own with `bristle_stands`.
- Ferocity fired in a test fight without drawing for the orc scrapper and the boar, and Nimble Dodge for the wererat. Glide was not tried, because it needs a ledge.
- Tangle Prey was an approved net and played on the target only. It is now a bola: `bola` flies there and `bola_wrap` winds round the legs on a hit. A miss shows only the flight.
- Final Night (caligni skulker) is `final_night` in `nights.gd` over the area and `flame_pinch` in `stands.gd` on each creature that carries a light. The lights themselves go out through `HandLantern` and `RuleLight`.
- Force Open and Agile Shield Grip still have no look. The other monster abilities without one only change numbers, and Core raises no event for them.
- The range prints FAIL for an ability used twice in one fight, because it expects one.

## Lighting up again (installed 2026-12-24)

- `lamps.gd`: `firefly_lamp` (sprite, Luminous Fire) and `mantle_glow` (quatoid, Calming Bioluminescence). Both play when the creature sets its own light going again.
- The sprite's lamp sits over the lamp in its tail sprite. It shows two other colours first, because a sprite can change the colour of its light.
- The quatoid has no sprite yet, so the arms and the face were drawn from its rules text. Fit them to the sprite when there is one.
- Both were set off by hand on the test range. Neither was seen after a light really went out.

## Known gaps

- About 35 spells were never cast in the test fight, because they are reactions or need a special target. A host test checks that their scenes exist.
- A wall one square long plays a small effect, because the scene scales with the length.
- Phantasmal Minion shows the missing-sprite block. It has no creature art.
- Not checked behind walls.
- No sound.

## Riding and lairs (installed 2026-12-24)

- `lairs.gd`: buck_off, wing_stair, grave_steed, ice_shaped, undertow, web_line, heap_wakes, bark_closes, stone_closes. Rows are in `abilities.txt` under "Riding and lurking (set 77)".
- `build.gd -- --only=` takes a list with commas.
