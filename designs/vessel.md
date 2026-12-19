# Vessel (working title)

Draft for review, 2026-12-19. Every number is a placeholder until a scripted run tunes it. Nothing gets built until this doc is signed off.

Other title ideas: Homunculus, The Second Distillation, Opus.

## 1. Pitch

An alchemist dies, and the homunculus he built is left alone in his workshop. The homunculus is an alchemical construct: a brass and glass frame driven by a core, a sealed glass heart that holds its mind. It wants to become human. You play the homunculus in first person, walking a 3D lab that you build out on a grid: furnaces, alembics, crucibles and vats, joined by belts and glass pipes that show the coloured fluids running through them. You grow herbs, draw water, buy ore from a supplier, sell bottled goods for coin, and research new processes.

When you choose to, you **Transfer**: the lab is broken down to cast a better frame at the cradle, and the core moves into it. What the last frame made becomes Quintessence, which buys upgrades that the new frame is built with. Most of those upgrades are automation, so each frame does less by hand than the last. Across many frames the homunculus works toward its humanity, one Great Work at a time.

## 2. Pillars

1. **Flow you can see.** Every fluid shows through glass and every item rides in the open. A working lab is the reward.
2. **Hands first, then machines.** Each chore is done by hand before it can be automated, and most automation is bought with Quintessence.
3. **Each frame is quicker than the last.** Legacy upgrades cut the manual early game, so each run reaches the new content sooner.
4. **Every mechanic works end to end.** The prototype ships each system with a few pieces of content. Later work adds content and should not need new code paths.

## 3. Story frame

- The master, an alchemist, dies before the game starts. His notes, the grimoire, are the recipe book and the research tree.
- The homunculus wakes on the cradle, the master's casting bench, in a small first frame. It has the master's notes and none of his knowledge.
- **Humanity** is the long goal. It is split into four Great Works, one per Magnum Opus stage (section 12). Each Great Work gives the homunculus one human trait: Breath, Blood, Heartbeat, then a Name.
- **A frame** is one run. Transfer ends it. The core, the cradle, the grimoire, Quintessence, finished Great Works and opened rooms carry over.
- Upgrades are modules: parts the homunculus installs in the new frame, or engravings on the core. The legacy tree (section 11) is drawn as the frame's schematic with module slots.

Tone is cozy and a little sad. There is no combat and no death screen. Transfer is always the player's choice.

## 4. The loop

1. Gather: pick herbs in the garden, draw water at the well, and order ore and charcoal from the supplier.
2. Process: grind by hand at the mortar, then feed machines by hand, then build belts and pipes between them.
3. Sell: bottle products at the bottler and sell them at the hatch for coin.
4. Spend coin on supplier orders, machines, rooms and research.
5. Research opens new machines and recipes for this frame.
6. Build toward the current Great Work, or Transfer early when the Quintessence on offer is worth it.
7. Spend Quintessence on modules, move the core into the new frame, and start again with more automation.

Targets for a new player: first Transfer at 25 to 35 minutes, the first Great Work (Breath) in the third or fourth frame, about 90 minutes in.

## 5. The player

- First person, full collision with walls, machines, belts and pipes. Walk, crouch, jump, climb ladders and stairs.
- **Hands.** The first frame has two hands, and each holds one stack (10 solids, or one flask of fluid). The hotbar holds building pieces only.
- **Interact.** Pick up, put into a machine, take out, harvest, crank the well, open the order board.
- **Inspect.** Looking at a machine, belt or pipe shows its contents and state in a small panel. Rates and throughput are shown only after the first Lenses module.
- **Hand work.** The mortar takes a hold of the interact key for 2 seconds per item. The well crank takes 3 seconds per flask.

## 6. Building

### 6.1 The grid

- The lab is a 3D grid of 1 m cells. Floors are 3 cells apart in height.
- Machines, tanks, crates, stands and supports snap to the grid and rotate in 90° steps.
- Placement shows a ghost: green fits, red blocked. Removing a piece refunds 100% of its cost and drops its contents as crates.
- Pieces cost coin and sometimes materials (copper pipe needs copper, glass needs salt and ash).

### 6.2 Belts and pipes

Belts and pipes are placed freely between two anchors.

- An anchor is a machine port, a tank or crate port, a support post, a wall bracket, or another belt or pipe end.
- Placing works as click the start anchor, optionally click bend points, then click the end anchor. The path is a curve through those points, with a minimum bend radius and a maximum slope (belts 30°, pipes any).
- A placed belt or pipe builds collision along its length. Pipes above head height do not block the player.
- Ports have a direction. A belt from an output can end only at an input.

### 6.3 Pieces in the prototype

| Piece | Footprint | Notes |
|---|---|---|
| Wooden belt | free | 1 item a second |
| Belt splitter, belt merger | 1x1x1 | alternates outputs or inputs |
| Copper pipe | free | 2 flasks a second, opaque |
| Glass pipe | free | 2 flasks a second, shows the fluid |
| Pipe junction | 1x1x1 | up to 4 connections, one fluid at a time |
| Valve | inline | open or closed, by hand |
| Tank | 1x1x2 | holds 50 flasks of one fluid, glass |
| Crate | 1x1x1 | holds 50 solids, any mix, has a belt input and output |
| Support post, wall bracket | 1x1x1 | anchors only |
| Feeder arm | 1x1x1 | moves one item from a belt or crate into a machine, legacy unlock |

## 7. Substances

A substance is a solid or a fluid. Each has a name, an alchemical symbol used as its icon, a colour for pipes and glass, and a sale price if it can be sold.

Solids move in hands, crates and on belts. Fluids move in flasks, tanks and pipes. One flask is the fluid unit.

### 7.1 Starting set

| Substance | Kind | Symbol | Comes from |
|---|---|---|---|
| Herb | solid | | garden, free |
| Water | fluid | 🜄 | well, free |
| Charcoal | solid | | supplier |
| Rock salt | solid | 🜔 | supplier |
| Lead ore | solid | ♄ | supplier |
| Cinnabar | solid | 🜓 | supplier |
| Crushed herb | solid | | mortar or mill |
| Plant ash | solid | | calcinator |
| Brine | fluid | | dissolver |
| Salt | solid | 🜔 | alembic |
| Must | fluid | | fermenter |
| Spirit of wine | fluid | 🜈 | alembic |
| Sulphur | solid | 🜍 | calcinator |
| Mercury | fluid | ☿ | calcinator, then condenser |
| Calx of lead | solid | | calcinator |
| Tonic | bottled | | bottler |
| Rebis | solid | | crucible |
| Gold | solid | ☉ | crucible |

Symbols come from the Unicode Alchemical Symbols block and need a font check in Godot (section 14). The "Comes from" column is the default route; some substances have a second route behind research.

### 7.2 Recipes

| Machine | In | Out | Heat | Time |
|---|---|---|---|---|
| Mortar (hand) | 1 Herb | 1 Crushed herb | none | 2 s hold |
| Calcinator | 2 Herb | 1 Plant ash | 1 | 4 s |
| Calcinator | 1 Lead ore | 1 Calx of lead | 2 | 6 s |
| Calcinator | 1 Cinnabar | 1 Sulphur, 1 Mercury vapour | 2 | 6 s |
| Condenser | 1 Mercury vapour | 1 Mercury | none | 3 s |
| Dissolver | 1 Rock salt, 2 Water | 2 Brine | none | 4 s |
| Alembic | 2 Brine | 1 Salt, 1 Water | 1 | 5 s |
| Fermenter | 2 Crushed herb, 2 Water | 2 Must | none | 20 s |
| Alembic | 2 Must | 1 Spirit of wine | 1 | 5 s |
| Bottler | 1 Spirit of wine, 1 Salt | 1 Tonic | none | 3 s |
| Crucible | 1 Salt, 1 Sulphur, 1 Mercury | 1 Rebis | 3 | 10 s |
| Crucible | 1 Rebis, 4 Calx of lead | 2 Gold | 3 | 15 s |

Tonic is the first money product. Gold is the big one. Rebis is the input to the first Great Work.

## 8. Machines

Each machine does one alchemical process. A machine holds one recipe at a time, picked from its panel, and has fixed input and output ports. All machines can be fed and emptied by hand.

| Machine | Process | Footprint | Ports |
|---|---|---|---|
| Mortar bench | grinding (by hand only) | 1x2x1 | none |
| Grinding mill | grinding | 2x2x2 | belt in, belt out |
| Calcinator | calcination | 2x2x2 | belt in, belt out, pipe out |
| Dissolver | dissolution | 2x2x2 | belt in, pipe in, pipe out |
| Fermenter | fermentation | 2x2x3 | belt in, pipe in, pipe out |
| Alembic | distillation | 2x3x3 | pipe in, pipe out, belt out |
| Condenser | condensation | 1x2x2 | pipe in, pipe out |
| Crucible | conjunction | 2x2x2 | belt in x2, pipe in, belt out |
| Bottler | bottling | 2x2x2 | pipe in, belt in, belt out |
| Athanor | heat | 2x2x3 | belt in (fuel) |
| Research desk | research | 2x1x2 | belt in, pipe in |

Machine states, shown by a small lamp and in the inspect panel: Working, Needs input, Output full, Too cold, Blocked pipe. A machine with a full output stops and waits.

## 9. Heat

Heat follows the alchemists' four degrees of fire.

- An **Athanor** burns fuel and heats every grid cell within 4 cells of it. Charcoal gives degree 2. Sulphur gives degree 3. A fourth degree exists in data and is used from Albedo on.
- Heat falls by one degree at 3 cells and at 4 cells from the athanor, then stops.
- A machine needs its recipe's degree to run. Above the needed degree it runs 25% faster per extra degree.
- One charcoal burns for 30 seconds. The athanor has a 20-item fuel slot and a belt input.
- **Flues** carry heat further: a flue is a free-placed pipe from an athanor that heats cells within 2 of its far end at one degree less. Flues are the Albedo stretch goal and are listed here so the heat system is built to allow them.

Heat is shown in the world: the athanor glows by degree, and machines in range show a coloured ring at their base.

## 10. The economy

### 10.1 Free inputs

- **Herb garden.** Six planter beds in the courtyard. A bed regrows 3 herbs every 40 seconds. Harvest by hand.
- **Well.** Crank by hand for one flask of water every 3 seconds. A pump unlock (legacy) turns it into a pipe source of 1 flask a second.

### 10.2 The supplier

- An order board by the front door lists goods and prices: Charcoal 2 coin, Rock salt 3, Lead ore 5, Cinnabar 8, plus machine kits when a machine needs parts.
- An order arrives at the delivery hatch after 20 seconds, as crates.
- The Signal branch adds standing orders: the supplier repeats an order every N seconds while coin lasts. This is how raw inputs get automated.

### 10.3 Selling

- The sale hatch takes items by hand or by belt and pays the listed price.
- Starting prices: Tonic 12, Salt 4, Spirit of wine 6, Sulphur 5, Gold 80.
- Each item sold of one type drops its price by 0.5%, and prices recover 1% a second toward base. This pushes the player to sell a mix and keeps one product from carrying a whole run. It is one rule, so it can be tuned or switched off.

## 11. Frames, Transfer and the legacy tree

### 11.1 Transfer

- The cradle sits in the workshop. Use it and confirm to Transfer.
- The cradle shows the Quintessence you would get now: `floor(sqrt(coin earned this frame / 50))`, plus any bonus from Great Works finished this frame.
- Transfer breaks down all machines, belts, pipes, items and coin to cast the new frame, and the frame's research is lost. Opened rooms stay. A 5 second scene shows the new frame cast on the cradle and the core lifted into it.

### 11.2 The legacy tree

Spent between frames, in a screen drawn as the new frame's schematic. Each branch is a set of module slots, plus engravings on the core.

| Branch | Unlocks (prototype) |
|---|---|
| Manipulators | Carry 2 stacks per hand; a third arm; feeder arms unlocked at start |
| Drive | Walk 25% faster; sprint |
| Lenses | Rates and throughput in the inspect panel; see fluid through copper pipes |
| Core engravings | Keep one research node per frame; start with belts and glass pipes researched; Blueprint memory (below) |
| Signal | Standing orders; 10% lower supplier prices; 50 starting coin |
| Workshop constructs | Helper constructs (below); garden auto-harvest; well pump |

Costs are 1 to 8 Quintessence per node. A full first-pass tree is about 20 nodes, so the prototype needs about 6 frames to fill it.

**Blueprint memory.** When you Transfer, the lab layout is engraved on the core as a ghost. In the next frame, ghosts show where every piece was, and paying for a ghost places the piece. This is the main tool for keeping resets short in a factory game.

**Helper constructs.** Small clockwork helpers. You give each one a source and a target (a crate, a machine, a tank) and it carries items between them on foot, along a navmesh. They are slower than a belt and need no building, so they fit the gap between hands and belts. The prototype has one helper type with a cap of 3.

## 12. Humanity and the Magnum Opus

The long goal is a chain of four Great Works. Each Great Work is a large order of one product, delivered to the cradle in a single frame. Finishing one is permanent, moves the game to the next Opus stage, gives a human trait, and opens a new room.

| Stage | Great Work | Delivers | Trait | Opens | Stage rule |
|---|---|---|---|---|---|
| Nigredo | Breath | 20 Rebis | Breath | Cellar | none |
| Albedo | Blood | data stub | Blood | Tower | fourth degree of fire; white-stage substances |
| Citrinitas | Heartbeat | data stub | Heartbeat | Observatory | data stub |
| Rubedo | Name | Philosopher's Stone | a Name, ending | none | data stub |

The prototype plays Nigredo fully and the first few minutes of Albedo, so the stage switch, the new room and a stage rule are all proven. Later stages are content.

A **stage rule** is a modifier that applies from that stage on. Examples for later: some fluids go bad if left in a tank, the supplier closes for part of each day, heat spreads one cell further.

## 13. Research

- The research desk takes substances by hand, belt or pipe. Each node lists its cost, such as 10 Plant ash and 5 Brine.
- Research is per frame. The Core engravings branch keeps some of it.
- The tree is a graph with tiers, as in Factorio. A node needs its parent nodes and, for some, a finished Great Work.

### 13.1 Prototype nodes

| Tier | Node | Cost | Opens |
|---|---|---|---|
| 0 | (start) | | Mortar, Calcinator, Athanor, Crate, Wooden belt |
| 1 | Dissolution | 10 Plant ash | Dissolver, Copper pipe, Tank |
| 1 | Distillation | 10 Brine | Alembic, Glass pipe, Valve |
| 2 | Fermentation | 10 Salt | Fermenter, Bottler |
| 2 | Grinding | 20 Crushed herb | Grinding mill, Belt splitter and merger |
| 2 | Roasting | 10 Calx of lead | Cinnabar recipe, Condenser |
| 3 | Conjunction | 10 Sulphur, 10 Mercury | Crucible, Rebis |
| 3 | Projection | 5 Rebis | Gold recipe |

## 14. Rooms

- **Workshop.** Start room, about 16x12 cells, one floor. Holds the cradle, the order board, the sale hatch and the research desk.
- **Courtyard.** Open sky, the garden and the well. Open from the start.
- **Cellar.** Below the workshop, 16x16, reached by stairs. Opened by Breath.
- **Store room.** 8x12, beside the workshop. Bought with 300 coin per frame, or permanently through a legacy node.
- **Tower.** Three floors, 8x8. Opened by Blood. The prototype ships the room empty to prove vertical building.

Rooms are scenes with a grid volume and door markers. Adding a room is content.

## 15. Fail state

**Default: the lab stalls.** A machine with a full output stops. A pipe that receives a second fluid refuses it, and the machine pushing into it shows Blocked pipe. Nothing breaks and nothing spills. The player fixes it by emptying a tank, opening a drain valve, or rebuilding the pipe.

The other option is cozy mess: a blocked machine boils over after 30 seconds and leaves a puddle that slows walking until mopped. This is open question 1.

## 16. Screens and UI

Per the repo rule, screens show labels, values and buttons. Rules the player cannot see go in hovers.

- HUD: coin, the two hand slots, the hotbar, a crosshair, and the inspect panel when looking at something.
- Build menu: tabs for Machines, Logistics, Storage, Rooms. Each piece shows its cost.
- Machine panel: recipe picker, inputs, outputs, heat needed and heat here, state.
- Grimoire: the research tree, and a recipe list with symbols.
- Order board, sale hatch: lists with prices.
- Cradle: Quintessence on offer and the Transfer button. Between frames: the legacy tree.
- Hovers carry the hidden rules: heat falloff, the price drop rule, the Quintessence formula.

## 17. Look

- Cozy, clean and modern: stylized mid-poly with soft PBR materials, warm interior light, bloom on fluids and on athanor fire. Godot 4.6 Forward+.
- Wood, brass, copper, stone and glass. Glass pipes and tanks carry the colour.
- **Fluids in glass.** A shader on glass pipes and tanks draws the fluid colour with a scrolling band whose speed matches the flow rate, plus small bubbles. An empty pipe is clear glass. A stalled pipe holds still. This shader is the signature effect and is built in milestone 2.
- Items on belts are small models with the substance colour. Fluids in hand are a corked flask.

## 18. Asset shortlist

Licences and contents need checking before download. CC0 packs can go in git. Paid packs with a no-redistribution licence stay on Anthony's PC and out of git, as Advance Party does with Ozea.

| Need | First pick | Licence | Backup |
|---|---|---|---|
| Walls, floors, stairs, doors | [KayKit Dungeon Remastered](https://kaylousberg.itch.io/kaykit-dungeon-remastered) | CC0 | Kenney Furniture Kit, Quaternius modular dungeon |
| Cauldrons, potions, bottles, candles | [KayKit Halloween Bits](https://kaylousberg.itch.io/halloween-bits) | CC0 | KayKit Furniture Bits |
| Alembic, crucible, glassware | [Dark Fantasy Alchemical Lab](https://cirilxd.itch.io/dark-fantasy-alchemical-lab) (style to check) | to check | built from primitives with our glass shader |
| Belts, rollers | Kenney Conveyor Kit | CC0 | Kenney Factory Kit |
| Garden, plants, well | Quaternius Stylized Nature, KayKit Forest | CC0 | Kenney Nature Kit |
| Higher-detail surfaces | Poly Haven textures and HDRIs | CC0 | AmbientCG |
| Paid upgrade if the free set looks too plain | Synty POLYGON Dungeon or a Fab alchemy lab pack | paid, no redistribution | |
| Sounds | Kenney RPG and impact audio, freesound CC0 bubbling and fire | CC0 | |
| UI | Kenney UI Pack (RPG expansion) | CC0 | |

Pipes, tanks and flasks are built in Godot from primitives so the glass shader works on all of them. The homunculus frame is needed only for the Transfer scene, the hands in first person, and the helper constructs. A robot from the Quaternius or KayKit packs with brass materials can stand in.

The KayKit and Kenney packs are low poly. To reach "relatively high definition" the plan is to keep their shapes, swap in Poly Haven PBR materials on large surfaces, and spend effort on light, bloom and the glass shader. If that still looks too plain after milestone 2, the paid route is the fallback.

## 19. Code structure

- New project `vessel/`, copied from `godot-base`, GDScript, Godot 4.6. The F1 bug reporter addon comes with it.
- **Data first.** Substances, recipes, machines, research nodes, legacy nodes, Great Works, rooms and stage rules are each a Resource type in `vessel/data/`. Adding content means adding a `.tres` file.
- **Sim apart from view.** The factory runs on a fixed 10 Hz tick in plain objects with no nodes. Machines, belts, pipes and heat read and write sim state. Scenes only display it. This lets tests and a scripted balance run work headless.
- Belts carry items in slots along their length. Pipes are segments with a fluid id and an amount, and flow moves fluid toward lower fill.
- Save and load cover the lab, the legacy state and the Opus stage. One save slot.
- Tests: a headless test runner as in other prototypes. Each mechanic gets a test that runs it with data, such as "a calcinator fed 2 Herb at heat 1 makes 1 Plant ash in 4 s".

## 20. Milestones

| # | Playable result |
|---|---|
| 0 | This doc signed off. Asset packs downloaded and checked for licence and scale. |
| 1 | Walk the workshop with collision. Place and remove machines on the grid. Grind at the mortar, feed a calcinator by hand from an athanor, take out ash. |
| 2 | Belts and pipes placed freely between anchors, with collision. Glass pipe shader showing flow. Dissolver, alembic, tanks, valves. Stall states. |
| 3 | Garden, well, order board, delivery hatch, sale hatch, coin, price drop. Fermenter and bottler. A full Tonic line from garden to coin. |
| 4 | Research desk and the prototype tree. Calcinator roasting, condenser, crucible, Rebis and Gold. |
| 5 | Transfer, Quintessence, the legacy tree, Blueprint memory, helper constructs, standing orders, well pump. |
| 6 | Breath delivered, Albedo stage starts, Cellar and Tower open. Save and load. Scripted headless run from a new game to Breath. |

## 21. Risks

- Free-placed belts and pipes with collision are the hardest code in the project: curve placement, clean meshes and collision on curves. Milestone 2 is the place to find out.
- Clearing a factory on every Transfer can feel bad. Blueprint memory is the answer, and it needs to arrive early in the legacy tree.
- The low-poly CC0 packs may not reach the high-definition look Anthony wants.
- Helper constructs need pathfinding through a lab that the player keeps rebuilding. Navmesh rebakes may be slow.
- Alchemical Unicode symbols may be missing from Godot's default font. A symbol font (such as Noto Sans Symbols) may be needed, or symbols drawn as icons.
- The GDScript sim may slow with many belts. Milestone 2 measures tick cost at 300 belt slots and 100 pipe segments.

## 22. Open questions

1. When a mix goes wrong or a pipe backs up, should the lab only stall (default), or should it boil over and leave a mess to mop up?
2. Is Vessel the working title, or another?
3. Should Transfer keep the opened rooms (this doc says yes), or clear those too?
4. Should the lab keep producing while the game is closed?
5. Is there a frame lifespan that forces Transfer, or is Transfer always the player's choice (this doc says always)?
6. Are paid packs (Synty, Fab) fine if they stay out of git?
