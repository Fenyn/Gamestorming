# HD spell and ability effects

Built by `build.gd` from `recipes.gd` and `kit.gd`. Run `build_noise.gd` once, then `build.gd`, then `../build_spell_effects.gd` to register the scenes.

## References

Eight kept from 48 candidates in `F:/UnityNVME/Art/Reference Material/`: Triangle Strategy fire explosion, FFT Ivalice Chronicles fire, Octopath Icewind, FFT IC crystal, Octopath Luminescence, FFT IC holy pillar, Triangle Strategy ring, Triangle Strategy purple spell. Studied only, no pixels used.

## Rounds

1. Glow washed out the sprites. Pool and halo energy cut.
2. to 4. Timing, erosion and colour on the stage (`stage.gd`).
5. Live casts (`spell_vfx_range.tscn -- --hd-vfx-test --spell=<id>`). Fireball sized to its 20 ft burst. Bolt tails grow from the hand.
6. Rage flame covered the body. The `push` uniform in `puff.gdshader` now moves it behind the sprite from any camera side. Elemental Toss rock and dust brightened.

7. Juice pass, asked for by Anthony on 2026-12-22 so these eight can act as anchors. Weight table, dimmed board, creature flash and shove, floor marks, and a new second layer on every effect. The veil first showed dark screen tiles near units, because it was shaded at the unit; it is now shaded at the lens. Rage and Force Barrage were faint on a bright floor, so bands now cover part of the floor.

8. Rage rebuilt, asked for by Anthony on 2026-12-22 ("Rage needs a revision but the rest look good"). It was loose fire tufts in Fireball's orange and ended in about a second. Five references kept from 32 aura candidates (Unity Asset Store packs 314008 and 315384, the Unreal "Anime Aura VFX" thread) share one shape: a sheet that starts at the feet, wraps the whole body, stands above the head and leaves the body clear. `aura.gdshader` draws that sheet in dark red. Red pulls in for 0.18 s, the aura bursts, then a second swell at 0.80 s with steam. The sheet leans back with height so it never crosses the face, and it covers the floor so it reads on a bright one. Anthony approved it on 2026-12-22 with the flames 25% smaller, so the sheet is now 2.18 by 2.4 m.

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

Approved by Anthony on 2026-12-22 with one change: the arcane sign has eight points, one for each school of magic. The `hex` hoops were lost against a body, so there are now two instead of three, with a pale core and a dark edge (`edge` in `band.gdshader`). These looks are now the fallback for the 83 spells that nobody casts in a fight.

## Parts palette

`looks.txt` holds one line for each of the 214 combat spells: material, main shape, second part, arrival, area. `forms.gd` has the main shapes, `parts.gd` the second parts, `shapes.gd` the materials and the drawing helpers. Anthony approved eight samples on 2026-12-22 ("those all look great"): Paralyze, Grasping Vine, Cave Fangs, Resist Energy, Invisibility, Vampiric Feast, Summon Undead, Unexpected Windfall.

1. To change a spell, edit its line, run `build.gd`, then `../build_spell_effects.gd`. `build.gd` also writes `scripts/fx/SpellVfxLooks.cs`, so rebuild the C# too. `gallery.gd` renders the impacts alone.
2. Do not add a line for a spell that has an anchor. Its scene would replace the approved one.
3. A wall plays where the player places it, in pieces about 4 m long. `SpellWallView` then raises the lasting wall in the spell's material, from 1.1 to 1.45 s.
4. A summon plays on the square where the creature arrives (`PlaySummoning`), not on the caster.
5. A sign over the head is for conditions that have no visible shape, such as fear, blindness or age.

## More shapes, asked for by Anthony on 2026-12-22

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
- Anthony on the first eight samples: "Pretty good for most of them but we could do one more revision pass". The revision was drawn on 2026-12-22. He then said "Courageous anthem was pretty good actually", so it has its first version back. Lingering Composition uses the `anthem` shape.

## Monster breaths, areas and roars

The rows under "Monster areas" and "Roars" in `abilities.txt`, with their shapes in `monsters.gd`. The engine says `AbilityStarted` once the cost is paid. The creature plays its clip, then `PlayMonsterArea` puts the effect down before anyone rolls a save.

- Moments: `around` spreads from the creature, `burst` is thrown at a corner, `line` runs from its edge, `aim` is a cone. A `+` row is what each creature that hears a roar shows, later for those further away.
- `trail` is Trample: the scene plays on each stride, and the `+` row on each creature as the runner enters its space.
- A burst at a corner of the creature's own space has no flying shot.
- When the party has not found the creature, only the `+` rows play, so its place stays secret. Hunted Fear needs this.
- Disgusting Demise starts in the middle of another creature's action. It must not mark that action as already shown.
- Baleful Glow and Light Flash light the board for the length of the effect. The lasting light the rules give the scarecrow is not drawn.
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
- No effect on purpose: Reactive Strike, Scratch, Goblin Scuttle, Swim Away, Swift Leap, Scamper, Elf Step, Tighten Coils (it shows through Constrict) and Swarming Bites.
- Not drawn yet: the scarecrow's lasting light.
- `--probe` on the test board sends the ability's event without its rules, for one the monster will not choose. `--grab`, `--prone`, `--awake`, `--hurt` and `--ally=` set up the others.
- References, for study, all on itch.io: blood-fx (jasontomlee) and Super Pixel Blood (untiedgames) for bites, kiddolink's fourth pack for the holds, pimen and cyberek water for Jet, dreamypixelart for poison, free-game-assets for the trap.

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

## Known gaps


- About 35 spells were never cast in the test fight, because they are reactions or need a special target. A host test checks that their scenes exist.
- A wall one square long plays a small effect, because the scene scales with the length.
- Phantasmal Minion shows the missing-sprite block. It has no creature art.

- Elemental Toss has stone and fire looks only.
- Not checked behind walls.
- No sound.
