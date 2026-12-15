# Gemellion

## 1. Pitch

Two players take turns, each matching gems on their own board for mana. They spend the mana on skills that change the other player's board.

It takes its turns and spells from Puzzle Quest and its board attacks from the Puzzle Pirates sword duel. The closest existing game is Panel de Pon / Puzzle League, which runs in real time and has no mana or skills.

### Setting (picked 2026-11-29)

- The game is a game inside the world, played by the people of Aurenthal, the way Tak is in the Kingkiller Chronicle or chess is in ours. The title is the name they call it: Gemellion (jeh-MEL-ee-on), from the Latin for twin. In our world a gemellion is one of a pair of medieval hand-washing basins.
- Aurenthal, the closed city from Ungilded. It has no fixed date and no plot, and its guilds and noble houses are set dressing.
- The duel is a sport of the upper wards. Nobles bet on it, and guild champions play for patronage.
- There is no player character. The classes are the characters, and each belongs to one guild, noble house or branch of the council.
- On screen the setting shows only in portraits, class titles and the backdrop.

| Class | Belongs to | Fit |
|---|---|---|
| Mason | Masons' Guild | They build the city's walls. The Mason builds Stone on the enemy board. |
| Sapper | Alchemy Guild | Fuses are bombs. In Ungilded this guild conscripts the Friend. |
| Thief | the council's informers | They spy on the guilds and the wards and make awkward witnesses vanish. Steal reads as lifted purses and secrets, Hex as blackmail, Slip as vanishing. |
| Fencer | a noble house's sworn blade | The one class from the nobility. |
| Binder (later) | the court's bailiffs | Lock reads as shackles. |
| Seer (later) | the Wall Watch's scryers | They watch beyond the walls by magic and keep what they see from the public. Seeing 2 next gems reads as scrying, Fog as hiding what they saw. |

Ungilded names the Smithing Guild, Merchants' Consortium, Provisions Guild, Adventurers' Guild, Alchemy Guild and the Wall Watch. The Masons' Guild, the informers, the bailiffs and the scryers are new here. Ungilded says witnesses are silenced without saying who does it, so the informers fill that gap, and Ungilded's story should keep to it. Names for people, houses and the sport follow Ungilded's `NAMING_GUIDE.md` (nobles have long Romance house names, guild members have charter names built from trade words).

## 2. Pillars

1. Your board is your weapon. You build it up, then cash it in.
2. The opponent's board is your target, and skills are the main way to reach it.
3. Mana pays for skills, and the mana you hold powers riders. Both players can see every bar.
4. Nothing is left to chance except the gems past the visible next row.
5. Every mark has an answer on the board and an answer in a skill.

## 3. Rules of play

- Two 8x8 boards side by side. Gems: red, blue, green, yellow, skull.
- The next gem for each column shows above the board.
- Your turn: swap two adjacent gems, or cast one skill. Casting ends the turn unless the cast earns an Extra turn, from a rider or from a 4+ match in the cascade it starts on your own board.
- A match gives 1 mana per gem of its colour, +1 per gem if the colour is one of your affinity colours. Mana cap 20, or 30 for affinity colours.
- A skull match deals 1 damage per skull.
- A 4+ match gives an Extra turn.
- Harvest gives you full effects on your own board. Gems that an enemy skill removes or matches on your board score for nobody.
- No legal swap: the board reshuffles. Marks stay.
- The second player starts with 4 mana in each of their affinity colours.
- You win when the opponent's HP reaches 0.
- Every number in this doc is a placeholder at Puzzle Quest's scale. The greybox tunes them.

## 4. Keywords

Each keyword has one line of rules text. That line is also its in-game hover.

### Marks (on a board)

| Keyword | Rule |
|---|---|
| Stone | Can't be swapped or matched. A match next to it cracks it into a gem. Thaws after 3 of its owner's turns. |
| Lock | Can't be swapped, but still matches. Lasts 2 of its owner's turns. |
| Fuse N | Counts down 1 at the end of each of its owner's turns. Match it to defuse it. At 0 it deals 6 damage and Shatters the gems beside it. |
| Fog | Hides gem colours in its area and the next-gem row. Lasts 2 of its owner's turns. |

### Verbs (what skills do)

| Keyword | Rule |
|---|---|
| Convert [area] to [X] | Gems in the area become X: Skull, Stone, Lock or Fuse. |
| Harvest [area] | Destroys gems on your board. You gain their mana and skull damage. |
| Shatter [area] | Destroys gems on the enemy board. Nobody gains anything. |
| Strike N | Deals N damage. Guard takes it first. |
| Mend N | Restores N HP. |
| Guard N | Absorbs the next N damage. |
| Gain / Steal N [colour] | You get mana, or take it from the enemy. |
| Daze | The enemy can't cast skills on their next turn. They can still swap. |
| Extra turn | You take another turn. |
| Ward | Blocks the next enemy skill cast at you or your board. |
| Riposte | The next enemy skill cast at you or your board hits them instead. |
| Hex [colour] | The enemy gains no mana from that colour, and you gain it instead. Lasts 2 turns. |
| Cleanse [area] | Removes Stone, Lock, Fuse and Fog from your board in the area. |

### Riders (modify a skill)

| Keyword | Rule |
|---|---|
| Hold N [colour]: | Applies if you still have N of that colour after paying. |
| Per N [colour] held: +1 | +1 for every N of that colour you have after paying. |
| Per [thing] on [board] | Scales with marks or gems on a board. |
| Lasts N | N of the target owner's turns. |
| Cooldown N | You can't cast it again for N of your turns. |

Only keywords that a skill uses are listed. Swap Any, Burn, Big Skull, colour Convert and Free wait for the alternates.

### Trigger and areas

- Surge: a 5-match, or a turn whose cascade reaches 3 waves. Passives marked "Surge:" fire once per turn.
- Pattern: the class shape, placed on a cell you pick. Other areas: one gem, a row, a column, every gem of a colour.

## 5. Design rules

Every class and skill must pass these.

1. Skill text is keywords and numbers only, at most about 12 words. The hover explains the keywords.
2. A kit has 4 skills in fixed slots: Engine (sets up), Payoff (cashes in), Defence, Flex.
3. At least 2 of the 4 skills reach the enemy board or the enemy.
4. Each skill costs two colours, one of them an affinity colour. A kit's costs cover all four colours, so every class matches every colour sometimes.
5. Payoffs scale with something both players can see: mana held, marks on a board, gems on your own board.
6. Each mark belongs to one class (Stone: Mason, Fuse: Sapper, Hex: Thief, Lock: Binder, Fog: Seer). Seeing the mark tells you who you face.
7. Every mark has a board answer (match beside it or match it) and a skill answer somewhere in the launch roster.
8. Passives never ask for a target.
9. An Extra turn from a passive can't trigger the same passive again.
10. Daze, Steal, Hex and Convert-to-Skull always carry a cooldown.
11. No chance rolls anywhere.
12. A skill that grants an Extra turn can't be cast again in the same run. A run is one player's turns in a row, Extra turns included. (Added 2026-11-30: without it the Fencer chained Lunge three or four times a run and beat the Mason 93 to 7 in AI duels.)

## 6. Class template

| Part | Sets |
|---|---|
| Plan | One line: how it wins. |
| Weakness | One line: what beats it. |
| HP | 50, 60 or 70. |
| Affinity | Two colours. Each class has a different pair. |
| Pattern | Its shape. Each class has a different one. |
| Passive | One rule, usually a Surge. |
| Kit | Engine, Payoff, Defence, Flex. Two alternates per class come after launch, and then the player picks 4 of 6. |

## 7. Classes

★ marks the launch four. The first greybox uses Mason and Fencer. A cost of 6G 4R means 6 green and 4 red. Skill text is card text: keywords and numbers, per design rule 1.

| Class | HP | Affinity | Pattern | Mark | Passive |
|---|---|---|---|---|---|
| ★ Mason | 70 | green, yellow | a column of 3 from the bottom | Stone | Surge: every enemy Stone's thaw count resets. |
| ★ Sapper | 60 | red, green | an X of 5 | Fuse | Surge: your next Plant costs nothing. |
| ★ Thief | 50 | blue, yellow | a 2x2 square (used by the alternates) | Hex | Surge: Steal 2 of the enemy's largest mana. |
| ★ Fencer | 60 | red, yellow | one full row | none | Surge: Extra turn. |
| Binder | 70 | blue, green | a plus of 5 | Lock | Surge: every enemy Lock lasts 1 more turn. |
| Seer | 50 | red, blue | a ring of 8 | Fog | Always sees 2 next gems per column. |

### ★ Mason

- Plan: stack Stone on the enemy board, then cash it in for damage.
- Weakness: a slow start, and matches beside its Stone or a Cleanse undo its work.

| Slot | Skill | Text | Cost |
|---|---|---|---|
| Engine | Wall | Convert Pattern to Stone. Per 10 green held: +1 Stone. | 6G 4R |
| Payoff | Rubble | Shatter every enemy Stone. Strike 3 each. | 8Y 4B |
| Defence | Bulwark | Guard 8. Per 5 yellow held: +1. | 5Y 3G |
| Flex | Quarry | Harvest every green gem. Hold 15 green: Extra turn. Cooldown 2. | 4G 4B |

### ★ Sapper

- Plan: plant Fuses so the enemy spends their matches defusing instead of building.
- Weakness: a single match defuses a Fuse, and Ward or Riposte stops Plant.

| Slot | Skill | Text | Cost |
|---|---|---|---|
| Engine | Plant | Convert 1 gem to Fuse 3. Per 10 red held: +1 Fuse in Pattern. Cooldown 1. | 5R 3B |
| Payoff | Short Fuse | Every enemy Fuse counts down 1. Hold 15 red: Extra turn. | 4R 4Y |
| Defence | Salvage | Cleanse Pattern. Gain 1 red per mark removed. | 4G 4Y |
| Flex | Blast | Harvest Pattern. | 6R 4G |

### ★ Thief

- Plan: take the enemy's mana before they spend it, then turn the stolen bank into damage.
- Weakness: it puts little on the enemy board and has low HP, so a skull race beats it.

| Slot | Skill | Text | Cost |
|---|---|---|---|
| Engine | Pickpocket | Steal 5 of one colour. Hold 15 blue: Extra turn. Cooldown 2. | 4B 4Y |
| Payoff | Cash Out | Strike 1 per 3 mana you hold, then lose all mana. | 4Y 4R |
| Defence | Slip | Ward. | 4B 4G |
| Flex | Hex | Hex one colour. Cooldown 3. | 6B 3R |

### ★ Fencer

- Plan: turn its own gems into skulls and string extra turns together.
- Weakness: Guard soaks its small hits, and Stone on its rows blocks Edge.

| Slot | Skill | Text | Cost |
|---|---|---|---|
| Engine | Edge | Convert red gems in Pattern to Skull. Cooldown 2. | 6R 3G |
| Payoff | Lunge | Strike 4. Per 8 red held: +1. Hold 15 yellow: Extra turn. | 5R 4Y |
| Defence | Riposte | Riposte. Lasts 3. | 5Y 4B |
| Flex | Feint | Daze. Cooldown 3. | 6Y 4G |

### Binder (later)

- Plan: lock the enemy's best gems and outlast them.
- Weakness: low damage, and Cleanse undoes its Locks.

| Slot | Skill | Text | Cost |
|---|---|---|---|
| Engine | Shackle | Convert Pattern to Lock. Per 8 green held: Lasts +1. | 5B 4G |
| Payoff | Constrict | Strike 2 per enemy Lock, and Mend the same. | 6G 4Y |
| Defence | Unbind | Cleanse Pattern. Mend 2 per mark removed. | 4R 3B |
| Flex | Seal | Daze. Cooldown 3. | 6B 4R |

### Seer (later)

- Plan: see further than the enemy, blind them, and stock skulls on its own board for one big hit.
- Weakness: low HP, and its payoff needs skulls sitting unmatched, which a skull match on its own board spends.

| Slot | Skill | Text | Cost |
|---|---|---|---|
| Engine | Portent | Convert 2 gems you pick to Skull. Cooldown 2. | 6R 4B |
| Payoff | Omen | Strike 2 per Skull on your board. Hold 15 blue: Extra turn. | 5B 3Y |
| Defence | Clear Sight | Cleanse Pattern, then Ward. | 4G 4R |
| Flex | Fog | Fog the Pattern on the enemy board. Cooldown 2. | 5B 4G |

Alternate planned for later: Swap Any.

## 8. Counter map (launch)

| Threat | Board answer | Skill answers |
|---|---|---|
| Stone (Mason) | Match beside it. It thaws after 3 turns. | Salvage, Riposte, Slip |
| Fuse (Sapper) | Match it. | Salvage, Riposte, Slip, Bulwark (soaks the blast) |
| Hex (Thief) | Match other colours for 2 turns. | Riposte, Slip |
| Steal (Thief) | Spend mana before banking it. | Riposte, Slip |
| Skull damage and Strike (Fencer, all) | Break up enemy skull lines with your own skills. | Bulwark, Riposte |
| Daze (Fencer) | You can still swap. | Slip, Riposte |

## 9. Greybox gates

The AI plays itself, and these are measured before any art goes in.

- Duel length: 20-30 turns per player.
- The first player wins 45-55%.
- Every launch class wins 42-58% against the field.
- Players cast a skill on at least 30% of turns.
- At least 70% of changes to the enemy board come from skills, not Surges. This checks pillar 2.
- No duel passes 80 turns, and no duel gets stuck.

## 10. Kept and cut from Puzzle Quest

- Kept: two-colour costs, "turn continues if you hold N", "+1 per N held", power that scales with the board, convert and destroy as the main spell families, cooldowns on strong spells.
- Cut: levels and stat growth, every chance roll (spell resistance, % procs), XP and gold gems, full lost turns (Daze instead), a second resource for gear. Puzzle Quest 2's action gems were that second resource, and reviewers say both players hoarded them.

## 11. Scope, tech, build order

- Local 2P, AI duels, then online. No campaign. The AI sees only what a player sees.
- Godot 4.6, GDScript. A pure deterministic rules core with a seeded refill per board, so online play only adds transport. Same server pattern as Zenith, written fresh. Turn clock with a time bank, and a timeout loses.
- Skills are data (family, target, area, numbers, riders). The core has one resolver per keyword.
- Build order, each step approved before it starts:
  1. Greybox: rules core, hot-seat, simple AI, Mason and Fencer, coloured squares, and a headless AI-vs-AI run against section 9.
  2. Sapper and Thief, then pack art, then juice.
  3. Online: room codes, queue, clock, reconnect.
  4. itch release.

## 12. Risks

- Fencer's Surge Extra turn plus Edge could snowball the way Puzzle Quest's Warrior did. Rule 9 and Edge's cooldown are the brakes. Its win rate is the first to watch.
- The Thief can starve a slow opponent. Pickpocket and Hex carry cooldowns. Watch its win rate too.
- Riders that read held mana make every bar part of the read, so the bars must be large and clear.
- The full roster has five mark types. Launch has three (Stone, Fuse, Hex), and each needs its own clear mark.
- Skull cascades still carry luck. The visible next gems cut it down.
- Captainskeleto portraits carry more detail per pixel than Raven's 16 px icons. The mock duel screen shows whether they sit together.
- Sapper's portrait is a scarred grey-haired man in a leather coat, since nothing in the packs holds a bomb. It has one frame, so it gets no expression swap on hit or cast. The class reads from its kit and marks more than from the face.
- Six packs have no licence file in their folder. They count as unconfirmed for release until each store page is checked.

## 13. Open questions

- Setting and name picked 2026-11-29 (section 1). Web searches on 2026-11-29 found no game, app or trademark called Gemellion. The nearest marks are Gemelle (cosmetics), Gemellii (drinks) and Gemelli (clothing, medical tests), and the nearest games are Gemelli (an itch.io card game) and Gemino (a board game). This was not a formal trademark search.
- In-world terms. A game played in the world may want its own words for mana, HP and skills, the way chess has check and castling. Sources: `UNGILDED_LORE.md` and `NAMING_GUIDE.md` in `F:\UnityNVME\Projects\P2eCombatSim\Tactics\Documentation\CombatSim\`.
- Blind class pick? Once alternates exist, is the 4-of-6 loadout picked before or after seeing the opponent's class?
- Board size 7x7 or 8x8.

Settled 2026-11-29: Captainskeleto portraits, the scarred man from the Viking Men sheet for Sapper (the bandana pirate and a Magic Heroes fire mage were dropped), Alagard for titles, Kenney CC0 audio packs for the SFX gaps.

## 14. Art direction

### Rules

1. Clockwork Raven Studios draws everything the player reads on the board and in the kits: gems, marks and skill icons. It is 16 px pixel art with a 1 px dark navy outline and 3-4 tone cel shading.
2. UI chrome is Kenney Fantasy UI Borders (CC0) on flat fills: the plain rule (panel-border-015) for every panel, button, frame and cursor, and the fade divider (divider-fade-002) beside the turn label. No textured, stitched or ornate panels. The user rejected the Raven GUI Starter Set panels (2026-11-29).
3. One pixel scale. The game renders into a 640x360 viewport with integer scaling (3x at 1080p), and every sprite draws at its native pixel size. Raven's 32 and 64 px folders are 2x and 4x enlargements of the 16 px art, so only the 16 px files are used.
4. Pack art first. Crop authored pieces and compose them. Never recolour pack art by code. The one exception is Kenney's white line art, which is made to be tinted, and it takes only UI palette colours. Audit every crop: no opaque pixel on the crop edge, one object per crop.
5. UI palette: ten colours, all present in the Raven sheets. Ink #181425, panel #262b44, raised #323353, hover #484a77, mark #3e3546, dim rule #625565, rule #7f708a, lit rule #9babb2, text #c7dcd0, bright #ffffff. Fills, tints and text use only these. The Raven sheets mix Resurrect 64 with other colours (#181425 and #262b44 are not Resurrect 64), so the palette check runs against the sheets themselves.
6. Each mana colour gets its own gem shape as well as its own colour, so colour-blind players can read the board.
7. Mana colours appear only on gems, mana bars and cost pips. Marks, cursors and warnings use fixed palette colours that no class changes.
8. Pixel fonts only, rendered in the viewport: Pixeloid Sans and Pixeloid Bold at 9 px, the title font at 16 px.
9. Plain cells are a flat checkerboard of panel and raised, with no frames. A marked cell (Stone, Lock, Fuse, Fog) is the mark fill with a plain rule, so it reads as "not a gem" before its icon does.
10. Bars are flat: an ink border, a panel track, and a fill of four 1 px rows (light, mid, mid, dark) taken from the gem's own colours. HP takes the Raven heart's colours.

### Mock layout (640x360)

- Each board is 8x8 cells of 24 px (192 px) inside a 200 px ink panel with a hover-colour rule, and the next-gem row sits on an ink strip above it.
- A player panel (portrait in a ruled ink frame, name, HP, four mana bars) sits above each board.
- The centre column holds the turn label between two fade dividers, the hover panel (ink fill, lit rule) and both kits.
- Button states: raised fill with a rule when castable, hover fill with a text-colour rule on hover, panel fill with dim text when it can't be cast.
- The cursor is a bright plain rule around the cell.
- The art sheet and mock were built by `build_sheet.py` in the session scratchpad from pack crops and Kenney rules only. Every drawn colour comes from the Raven sheets.

### Asset map

Paths are under `F:\UnityNVME\Art`.

| Slot | Source | Notes |
|---|---|---|
| Gems | `Sprites\Raven Megapack\Gems and Jewels\With Outline\16x16.png` (16 columns of shapes, 11 colour rows) | Set B (user pick): red round (row 0, column 6), blue shard (row 4, column 9), green cushion (row 6, column 10), amber diamond (row 8, column 4). |
| Yellow mana | Amber row | No pure yellow exists. Amber reads yellow-gold next to red. If players read it as orange, yellow becomes gold on every surface in one pass. |
| Skull | White skull gem (row 10, column 8) | No mana uses white. |
| Stone | `Crafting Materials` light grey ore cluster (tile 34) on a marked cell | The dark cluster (tile 130) was too dim on the mark fill. |
| Lock | Starter Set small padlock (x132 y82) over the gem's corner, on a marked cell | The gem stays visible because it still matches. The 16 px padlock (General Itens tile 105) covers too much of the gem. |
| Fuse | `Attributes, Skills, Spells and Scores` bomb (S291) on a marked cell with a Pixeloid Bold countdown digit | |
| Fog (later) | `Attributes, Menu and States` cloud (tile 049) on a marked cell | |
| Hex | `Magic and Enchantment Items` rune stone on the hexed mana bar | |
| Panels, buttons, frames, cursor, hover panel | `Sprites\UI\kenney_fantasy-ui-borders\PNG\Default\Border\panel-border-015.png`, tinted, on flat palette fills | 9-sliced with a 4 px margin. A 2 px shadow in ink sits under panels that float over the backdrop. |
| Turn label divider | `...\Divider Fade\divider-fade-002.png`, tinted lit rule, mirrored on the left | |
| HP and cooldown icons | Raven Starter Set heart (x0 y96) and hourglass (x163 y50) | Icons only; none of the Starter Set panels. |
| Skill and keyword icons | `Attributes, Skills, Spells and Scores`, `Skills and Spells`, `Attributes, Menu and States\Outline`, `General Itens and Tools` | About 22-25 of the ~30 verbs. Mock picks: Wall = Crafting Materials tile 37 (grey bricks); from the spells set, Rubble S158, Bulwark S8, Quarry S609, Edge S74, Lunge S15, Riposte S65, Feint S68, Plant S291. Keywords: Ward and Daze from Attributes, Menu and States (tiles 113, 30), Cooldown is the Starter Set hourglass. `Icons` and `Icons Premium` (not yet searched, very large) likely fill the rest. Expanded Skills and Status is a different style and stays out. |
| Portraits | `Sprites\Portraits\` Captainskeleto, 64x64 with expression frames | Mason: Blacksmith pack. Fencer: Knight or Women Knight. Thief: the hooded figure in Magic Heroes 3 (x64 y0). Seer: Wise Wizard. Sapper: the scarred grey-haired man in `Viking Men Portrait Pack by Captainskeleto\Viking Portrait male.png` (x192 y128), one frame. Binder (later): nothing fits yet. Expression frames swap in for hit and cast where a pack has them. |
| Backdrop | `Backgrounds\2D Medieval Backgrounds Pack`, 320x180 layers | Dim flat silhouettes behind the boards. At 2x in the viewport its pixels are twice the sprites' size. |
| Fonts | `Fonts\Pixeloid_Font_1_0` for body and numbers (OFL). Title: `Fonts\alagard\alagard.ttf` at 16 px | |
| Music | `Music\Medieval Music Pack The Old Kingdom` (AlkaKrab, royalty-free) | Picked by title and not yet heard: menu "The Last King"; duel "March of Thorns", "Stone and Flame". |
| SFX | `SFX\Kenney\` (downloaded 2026-11-29, CC0): `kenney_interface-sounds`, `kenney_impact-sounds`, `kenney_rpg-audio`, `kenney_music-jingles` | Stone placed and cracked: `impactMining_*`. Cast: `glass_*`, big casts `impactBell_heavy_*`. Cascade: `pluck_*` or `maximize_*`, pitch raised per wave. Swap: `select_*` or `switch_*`. Skull hit: `impactPunch_*`. Guard: `impactMetal_heavy_*`. Steal: `handleCoins*`. Fencer: `drawKnife*`, `knifeSlice*`. Lock: `metalLatch`. UI: `click_*`, can't cast `error_*`. Win and lose: a `jingles_PIZZI` or `jingles_STEEL` pair, picked by ear. |
| SFX, heavy | `PSX\Echoes - Audio Super Kit v1.9.9` OGG | Fuse blast only: `explosion_1`. The rest of the kit is too gritty next to Kenney's sounds. |
| VFX | `GodotVFX\PolyBlocks_EffectBlocks_PixelRenderer_v2` renders the 3D EffectBlocks into pixel sheets | Match pop, sparkle, Fuse blast. Rendered sheets get the palette check. |

Not used: Raven GUI Starter Set and Classic HUD panels (rejected as too busy), Ornate Fantasy UI, Kenney board-game icons (flat vector), P2e condition markers (silhouettes), FF Portraits and Winlu (painted or high resolution), Nature Landscapes (too bright behind gems).

### Licences

Checked before release. Credits go in a CREDITS.md like Zenith's.

- Clear: Kenney Fantasy UI Borders and the four Kenney audio packs (CC0), Pixeloid (OFL), Old Kingdom music.
- No licence file in the folder, so the store page terms need confirming: Raven Megapack, Captainskeleto portraits, 2D Medieval Backgrounds, Echoes audio, EffectBlocks, Alagard.
