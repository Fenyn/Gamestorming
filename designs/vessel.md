# Vessel (working title)

Draft for review, 2026-12-19. Every number is a placeholder until a scripted run tunes it. Nothing gets built until this doc is signed off.

Other title ideas: Homunculus, The Second Distillation, Opus.

## 1. Pitch

An alchemist dies, and the homunculus he built is left alone in his workshop. The homunculus is an alchemical construct: a brass and glass frame driven by a core, a sealed glass heart that holds its mind. It wants to become human. You play the homunculus in first person, walking a 3D lab that you build out on a grid: furnaces, alembics, crucibles and vats, joined by belts and glass pipes that show the coloured fluids running through them. You grow herbs, draw water, buy ore from a supplier, sell bottled goods for coin, and research new processes.

The town does not know the alchemist is dead. Orders go out by letter, deliveries come to a hatch in the alley, and buyers pay through a turning hatch in the wall, so nobody ever sees who works inside. Behind that, the homunculus passes as the master and carries on his work.

When you choose to, you **Transfer**: the lab is broken down to cast a better frame at the cradle, and the core moves into it. What the last frame made becomes Quintessence, which buys upgrades that the new frame is built with. Most of those upgrades are automation, so each frame does less by hand than the last. Across many frames the homunculus works toward its humanity, one Great Work at a time.

## 2. Pillars

1. **Flow you can see.** Every fluid shows through glass and every item rides in the open. A working lab is the reward.
2. **Hands first, then machines.** Each chore is done by hand before it can be automated, and most automation is bought with Quintessence.
3. **Each frame is quicker than the last.** Legacy upgrades cut the manual early game, so each run reaches the new content sooner.
4. **Every mechanic works end to end.** The prototype ships each system with a few pieces of content. Later work adds content and should not need new code paths.

## 3. Story frame

- The master, an alchemist, dies before the game starts. His notes, the grimoire, are the recipe book and the research tree.
- **Nobody in town knows he died.** He was a recluse who dealt with the town through letters and hatches, and the homunculus keeps it that way. Every trade in the game happens without a face: order slips in the post box, crates left at the alley hatch, coin and goods swapped in the turning hatch, commissions pushed under the door. Letters to the master are how townsfolk speak in the game.
- Being found out is the one thing the homunculus fears. In the prototype this is lore only. A suspicion mechanic is open question 7.
- The homunculus wakes on the cradle, the master's casting bench, in a small first frame. It has the master's notes and none of his knowledge.
- **Humanity** is the long goal. It is split into four Great Works, one per Magnum Opus stage (section 12). Each Great Work gives the homunculus one human trait: Breath, Blood, Heartbeat, then a Name.
- **A frame** is one run. Transfer ends it. The core, the cradle, the grimoire, Quintessence, finished Great Works and opened rooms carry over.
- Upgrades are modules: parts the homunculus installs in the new frame, or engravings on the core. The legacy tree (section 11) is drawn as the frame's schematic with module slots.

Tone is cozy and a little sad. There is no combat and no death screen. Transfer is always the player's choice.

## 4. The loop

1. Gather: pick herbs in the walled garden, draw water at the well, and order wood, charcoal and ore by letter.
2. Process: grind by hand at the mortar, then feed machines by hand, then build belts and pipes between them. Keep each heated machine's fire in its temperature band.
3. Sell: bottle products and sell them through the turning hatch for coin, or fill commission letters for coin and gold.
4. Spend coin on orders, machines, rooms and research. Spend gold on town unlocks: new catalogue pages and ingredients.
5. Research opens new machines and recipes for this frame.
6. Build toward the current Great Work, or Transfer early when the Quintessence on offer is worth it.
7. Spend Quintessence on modules, move the core into the new frame, and start again with more automation.

Targets for a new player: first Transfer at 25 to 35 minutes, the first Great Work (Breath) in the third or fourth frame, about 90 minutes in.

## 5. The player

- First person, full collision with walls, machines, belts and pipes. Walk, crouch, jump, climb ladders and stairs.
- **Hands.** The first frame has two hands, and each holds one stack (10 solids, or one flask of fluid). The hotbar holds building pieces only.
- **Interact.** Pick up, put into a machine, take out, harvest, crank the well, open the order board.
- **Inspect.** Looking at a machine, belt or pipe shows its contents and state in a small panel. Rates and throughput are shown only after the first Lenses module.
- **Hand work.** Working a machine by hand locks the view on the part being worked, as Green Bean's stations do, and the mouse moves the part. At the mortar the player circles the mouse to sweep the pestle round the bowl, 4 turns per herb. A firebox's damper is a plate the player slides sideways. At the well the player circles the mouse to turn the crank, 3 turns per flask. At a garden bed the player pulls the mouse up to lift a herb out. At the bellows the player pushes the mouse down to close the boards, one pump per stroke.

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
| Wood | solid | | supplier |
| Charcoal | solid | | supplier |
| Rock salt | solid | 🜔 | supplier |
| Lead ore | solid | ♄ | supplier |
| Cinnabar | solid | 🜓 | supplier, Minerals page |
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

Temperatures are in °C. A heated recipe runs only while the vessel is inside its band. The bands follow the real chemistry where there is one: spirit of wine boils off at 78 °C and water at 100 °C, mercury boils at 357 °C, and gold melts at 1064 °C.

| Machine | In | Out | Band °C | Time |
|---|---|---|---|---|
| Mortar (hand) | 1 Herb | 1 Crushed herb | | 4 pestle turns |
| Calcinator | 2 Herb | 1 Plant ash | 400 to 700 | 4 s |
| Calcinator | 1 Lead ore | 1 Calx of lead | 600 to 850 | 6 s |
| Calcinator | 1 Cinnabar | 1 Sulphur, 1 Mercury vapour | 450 to 700 | 6 s |
| Condenser | 1 Mercury vapour | 1 Mercury | needs cooling water | 3 s |
| Dissolver | 1 Rock salt, 2 Water | 2 Brine | | 4 s |
| Alembic | 2 Brine | 1 Salt, 1 Water | 100 to 130 | 5 s |
| Fermenter | 2 Crushed herb, 2 Water | 2 Must | 18 to 35 | 20 s |
| Alembic | 2 Must | 1 Spirit of wine | 78 to 100 | 5 s |
| Bottler | 1 Spirit of wine, 1 Salt | 1 Tonic | | 3 s |
| Crucible | 1 Salt, 1 Sulphur, 1 Mercury | 1 Rebis | 800 to 1000 | 10 s |
| Crucible | 1 Rebis, 4 Calx of lead | 2 Gold | 1065 to 1250 | 15 s |

Tonic is the first money product. Gold is the big one, and it is also the currency for town unlocks. Rebis is the input to the first Great Work.

## 8. Machines

Each machine does one alchemical process. A machine holds one recipe at a time, picked from its panel, and has fixed input and output ports. All machines can be fed and emptied by hand.

| Machine | Process | Footprint | Ports |
|---|---|---|---|
| Mortar bench | grinding (by hand only) | 1x2x1 | none |
| Grinding mill | grinding | 2x2x2 | belt in, belt out |
| Calcinator | calcination | 2x2x2 | belt in, belt out, pipe out |
| Dissolver | dissolution | 2x2x2 | belt in, pipe in, pipe out |
| Fermenter | fermentation | 2x2x3 | belt in, pipe in, pipe out |
| Alembic | distillation | 2x3x3 | pipe in, pipe out, belt out, cooling in and out |
| Condenser | condensation | 1x2x2 | pipe in, pipe out, cooling in and out |
| Crucible | conjunction | 2x2x2 | belt in x2, pipe in, belt out |
| Bottler | bottling | 2x2x2 | pipe in, belt in, belt out |
| Research desk | research | 2x1x2 | belt in, pipe in |

Heat sources (firebox, spirit lamp, water bath, athanor, bellows) are in section 9.

Machine states, shown by a small lamp and in the inspect panel: Working, Needs input, Output full, Too cold, Too hot, No cooling, Blocked pipe. A machine with a full output stops and waits.

## 9. Heat

Every heated vessel has its own temperature, and the player keeps it in the recipe's band by choosing a heat source, a fuel and a damper setting. The model is simple physics: a fire pushes the vessel toward a target temperature, and the vessel gets there slowly because of its own mass.

### 9.1 The model

- Each heated vessel stores a temperature T. It starts at the room's air temperature.
- Each tick, T moves toward a target: `T += (target - T) x dt / lag`. Lag is the vessel's thermal mass in seconds: alembic 20, calcinator 30, crucible 45. A bigger lag warms slower and holds steadier.
- With no fire the target is the room temperature, so a vessel left alone cools down.
- With a fire, `target = room + (fuel max - room) x damper`. The damper is set by hand from 0 to 100%. Fuel burns in proportion to the damper.
- Inside the band the recipe runs at full speed. Below it the machine shows Too cold and waits. Above it the machine shows Too hot and waits. Nothing is ruined, in keeping with the stall rule in section 15.
- Rooms have their own temperature: Workshop 18 °C, Cellar 10 °C, Tower 15 °C. A fermenter in the cellar needs gentle heat.

### 9.2 Heat sources

| Source | Placed | Fuel | Max °C | Notes |
|---|---|---|---|---|
| Firebox | the cell under a vessel | Wood, by hand or belt | 700 | 20 s per wood. Start piece. |
| Firebox | the cell under a vessel | Charcoal | 950 | 40 s per charcoal |
| Bellows | beside a firebox | none | +30% of max | Hand pumped: hold interact, each pump adds 10 s of boost. Gold needs it. |
| Spirit lamp | the cell under a vessel | Spirit of wine, by pipe | 150 | 0.05 flask a second at full damper. Clean, easy to hold steady, and it burns a product you could sell. |
| Water bath | between a heat source and a vessel | Water, by pipe | caps the vessel at 100 | Doubles lag. The alchemists' bain-marie, the safe way to distil spirit without boiling water over. The spirit band runs 78 to 100, so a full bath holds spirit distillation with no damper work. |
| Athanor | a 2x2x4 tower | Charcoal, from a 100-slot hopper | 950 | Feeds itself. Up to 4 vessels sit in its side sockets. Lag x3, half the fuel per degree held. Research unlock. |

Fuel max is the target at 100% damper. The bellows raises it while it is working. The hopper and belt inputs mean every heat source can be automated, and the bellows can be later through a water wheel (Albedo content).

### 9.3 Cooling

- Distillation and condensation need cooling water: 0.5 flask a second of Water in through the cooling port. Without it the machine shows No cooling.
- Warm water comes out of the cooling outlet. It can be piped to a drain, a tank or a dissolver.
- A **Drain** is a floor piece that destroys any fluid piped into it, at 2 flasks a second. It is the release valve for every pipe network.

### 9.4 What the player sees

- Each heated vessel has a dial thermometer modelled on it, with the recipe band marked. The inspect panel shows the number.
- Fire size and glow follow the burn rate. Vessels above 600 °C glow dull red, above 900 orange.
- Steam and vapour puffs show when a distillation is running.

## 10. The economy

All trade goes through hatches and letters, so the homunculus is never seen. The street side of the house has a post box, a turning hatch and a letter slot. The alley side has the delivery hatch.

### 10.1 Free inputs

- **Herb garden.** Six planter beds in the walled courtyard. A bed regrows 3 herbs every 40 seconds. Harvest by hand.
- **Well.** Crank by hand for one flask of water every 3 turns. The flasks go to the hand or, through the well's pipe outlet, into a pipe. A pump unlock (legacy) turns it into a pipe source of 1 flask a second. Cranking gives about 0.33 flask a second, less than an alembic's 0.5 flask a second of cooling, so the prototype's cooling water loops round a tank and back instead of coming fresh from the well.

### 10.2 Ordering

- At the order desk the homunculus writes an order slip from the supplier's catalogue and drops it in the post box. The cost comes out of coin at once, as coin left in the hatch tray.
- The carter leaves the order as crates at the alley delivery hatch after 20 seconds.
- The catalogue starts with one page, General goods: Wood 1 coin, Charcoal 3, Rock salt 3, Lead ore 5. Other pages are town unlocks (10.5).
- The Signal branch adds standing orders: the supplier repeats an order every N seconds while coin lasts. This is how raw inputs get automated.

### 10.3 Selling

- The turning hatch is a revolving box in the street wall. Goods go in by hand or by belt, the box turns, and coin comes back.
- Starting prices: Tonic 12, Salt 4, Spirit of wine 6, Sulphur 5, Gold 80.
- Each item sold of one type drops its price by 0.5%, and prices recover 1% a second toward base. This pushes the player to sell a mix. It is one rule, so it can be tuned or switched off.

### 10.4 Commissions

- Letters to the master come through the letter slot. Each asks for a set of goods, such as "12 Tonic for the apothecary, before the fair". They are the townsfolk's voices in the game.
- Up to 3 are open at once, and a new one arrives every 3 minutes. There is no deadline in the prototype.
- The player fills a commission by loading its goods into the turning hatch with the letter pinned to it. It pays coin and gold.
- Commissions are the first source of gold. Projection is the second, and it arrives at tier 3 of research.

### 10.5 Town unlocks

Gold buys standing arrangements with the town. They survive Transfer because they are agreements with people outside the lab. Gold left unspent at Transfer adds to Quintessence (section 11.1).

| Unlock | Gold | Gives |
|---|---|---|
| Minerals page | 3 | Cinnabar 8 coin, Vitriol (content stub) |
| Metals page | 5 | Copper 6 coin (for copper pipe), Tin |
| Bulk crates | 4 | orders of 20 at 15% off |
| Night carter | 6 | deliveries in 8 seconds |
| Coal from the mines | 10 | Coal fuel: firebox max 1300 °C |
| Apothecary contract | 8 | a crate by the turning hatch sells its contents at 80% price, 1 item every 2 seconds |
| Silver ore | 12 | a new ingredient for Albedo content |

The prototype needs Minerals page, Bulk crates and Apothecary contract to work. The others prove that the same mechanic covers fuel, delivery speed and new ingredients.

## 11. Frames, Transfer and the legacy tree

### 11.1 Transfer

- The cradle sits in the workshop. Use it and confirm to Transfer.
- The cradle shows the Quintessence you would get now: `floor(sqrt((coin earned this frame + 50 x gold unspent) / 50))`, plus any bonus from Great Works finished this frame.
- Transfer breaks down all machines, belts, pipes, items, coin and gold to cast the new frame, and the frame's research is lost. Opened rooms and town unlocks stay. A 5 second scene shows the new frame cast on the cradle and the core lifted into it.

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
| Albedo | Blood | data stub | Blood | Tower | white-stage substances; water-wheel bellows |
| Citrinitas | Heartbeat | data stub | Heartbeat | Observatory | data stub |
| Rubedo | Name | Philosopher's Stone | a Name, ending | none | data stub |

The prototype plays Nigredo fully and the first few minutes of Albedo, so the stage switch, the new room and a stage rule are all proven. Later stages are content.

A **stage rule** is a modifier that applies from that stage on. Examples for later: some fluids go bad if left in a tank, the carter comes only at night, winter drops every room's temperature by 8 °C.

## 13. Research

- The research desk takes substances by hand, belt or pipe. Each node lists its cost, such as 10 Plant ash and 5 Brine.
- Research is per frame. The Core engravings branch keeps some of it.
- The tree is a graph with tiers, as in Factorio. A node needs its parent nodes and, for some, a finished Great Work.

### 13.1 Prototype nodes

| Tier | Node | Cost | Opens |
|---|---|---|---|
| 0 | (start) | | Mortar, Calcinator, Firebox, Crate, Wooden belt |
| 1 | Dissolution | 10 Plant ash | Dissolver, Copper pipe, Tank, Drain |
| 1 | Distillation | 10 Brine | Alembic, Glass pipe, Valve |
| 1 | Bellows | 15 Plant ash | Bellows |
| 2 | Fermentation | 10 Salt | Fermenter, Bottler |
| 2 | Gentle fire | 5 Spirit of wine | Spirit lamp, Water bath |
| 2 | Grinding | 20 Crushed herb | Grinding mill, Belt splitter and merger |
| 2 | Roasting | 10 Calx of lead | Cinnabar recipe, Condenser. Cinnabar also needs the Minerals page. |
| 3 | Athanor | 20 Charcoal, 10 Salt | Athanor |
| 3 | Conjunction | 10 Sulphur, 10 Mercury | Crucible, Rebis |
| 3 | Projection | 5 Rebis | Gold recipe |

## 14. Rooms

- **Workshop.** Start room, about 16x12 cells, one floor, 3 cells high. Holds the cradle, the order desk, the turning hatch, the letter slot and the research desk. The delivery hatch opens on the alley behind it.
- **High ceiling.** An upgrade in the build menu's Rooms tab (placeholder 80 coin) that raises the workshop to 4 cells. The alembic is 3 high and stands on a firebox, so it needs it. A machine that needs an upgrade stays locked in the build menu until the upgrade is bought, and goals never ask for that machine before a goal has the player buy the upgrade.
- **Vaulted ceiling.** A second room upgrade after the High ceiling (placeholder 150 coin) that raises the workshop to 5 cells. An alembic on a water bath on a firebox is 5 cells tall, so it needs it.
- **Courtyard.** Walled, open sky, the garden and the well. Open from the start.
- **Cellar.** Below the workshop, 16x16, reached by stairs. Opened by Breath.
- **Store room.** 8x12, beside the workshop. Bought with 300 coin per frame, or permanently through a legacy node.
- **Tower.** Three floors, 8x8. Opened by Blood. The prototype ships the room empty to prove vertical building.

Rooms are scenes with a grid volume and door markers. Adding a room is content.

## 15. Fail state

**Default: the lab stalls.** A machine with a full output stops. A pipe that receives a second fluid refuses it, and the machine pushing into it shows Blocked pipe. Nothing breaks and nothing spills. The player fixes it by emptying a tank, opening a drain valve, or rebuilding the pipe.

The other option is cozy mess: a blocked machine boils over after 30 seconds and leaves a puddle that slows walking until mopped. This is open question 1.

## 16. Screens and UI

Per the repo rule, screens show labels, values and buttons. Rules the player cannot see go in hovers.

- HUD: coin, gold, the two hand slots, the hotbar, a crosshair, and the inspect panel when looking at something.
- Build menu: tabs for Machines, Logistics, Storage, Rooms. Each piece shows its cost.
- Machine panel: recipe picker, inputs, outputs, temperature with the band marked, state. Heat source panel: fuel, damper slider, burn time left.
- Grimoire: the research tree, and a recipe list with symbols.
- Order desk: the catalogue, one tab per page, and the order slip. Turning hatch: prices. Commission letters: read in the world, pinned on a board by the letter slot, with the goods asked for and the pay.
- Town unlocks: a ledger at the order desk, listing gold costs.
- Cradle: Quintessence on offer and the Transfer button. Between frames: the legacy tree.
- Hovers carry the hidden rules: how the damper sets the target, the price drop rule, the Quintessence formula.
- Goals: a list top left under the coin. Each goal is a title with checkable steps and a count where there is one ("Grind 2 herbs 0/2"). The first frame opens with a chain of tutorial goals, one at a time, that runs from the mortar to a piped salt line in about 15 minutes. After that, three larger goals are open at once and new ones replace them as they finish. Steps check against results, not the way the player got there, and stay checked. A finished goal pays coin and shows a short notice. A step's one-sentence rule shows beside the machine it is about while the player looks at that machine, and as a hover on the step. Small markers show what the next step is about: a diamond over each machine to use, a ring on each port to join. The tutorial has no skip; it is the opening of normal play. G folds the list.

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
- **Sim apart from view.** The factory runs on a fixed 10 Hz tick in plain objects with no nodes. Machines, belts, pipes and vessel temperatures read and write sim state. Scenes only display it. This lets tests and a scripted balance run work headless.
- Belts carry items in slots along their length. Pipes are segments with a fluid id and an amount, and flow moves fluid toward lower fill.
- Save and load cover the lab, the legacy state and the Opus stage. One save slot.
- Tests: a headless test runner as in other prototypes. Each mechanic gets a test that runs it with data, such as "a calcinator at 500 °C fed 2 Herb makes 1 Plant ash in 4 s" and "an alembic on a water bath never passes 100 °C".

## 20. Milestones

| # | Playable result |
|---|---|
| 0 | This doc signed off. Asset packs downloaded and checked for licence and scale. |
| 1 | Walk the workshop with collision. Place and remove machines on the grid. Grind at the mortar. Put a firebox under a calcinator, feed wood, set the damper, watch the thermometer climb, and take out ash. |
| 2 | Belts and pipes placed freely between anchors, with collision. Glass pipe shader showing flow. Dissolver, alembic with cooling water, tanks, valves, drain. Stall states. |
| 3 | Garden, well, order desk, alley hatch, turning hatch, coin, price drop, commissions, gold, town unlocks. Fermenter, bottler, spirit lamp, water bath, bellows. A full Tonic line from garden to coin. |
| 4 | Research desk and the prototype tree. Calcinator roasting, condenser, athanor, crucible, Rebis and Gold. |
| 5 | Transfer, Quintessence, the legacy tree, Blueprint memory, helper constructs, standing orders, well pump. |
| 6 | Breath delivered, Albedo stage starts, Cellar and Tower open. Save and load. Scripted headless run from a new game to Breath. |

## 21. Risks

- Free-placed belts and pipes with collision are the hardest code in the project: curve placement, clean meshes and collision on curves. Milestone 2 is the place to find out.
- Clearing a factory on every Transfer can feel bad. Blueprint memory is the answer, and it needs to arrive early in the legacy tree.
- The low-poly CC0 packs may not reach the high-definition look Anthony wants.
- Helper constructs need pathfinding through a lab that the player keeps rebuilding. Navmesh rebakes may be slow.
- Alchemical Unicode symbols may be missing from Godot's default font. A symbol font (such as Noto Sans Symbols) may be needed, or symbols drawn as icons.
- Holding temperature bands could turn into damper babysitting. The water bath and athanor are there to make steady heat easy, and band widths are the tuning knob.
- Some commissions or unlocks could be unreachable if gold is too scarce before Projection. The scripted run checks gold income per frame.
- The GDScript sim may slow with many belts. Milestone 2 measures tick cost at 300 belt slots and 100 pipe segments.

## 22. Open questions

1. When a mix goes wrong or a pipe backs up, should the lab only stall (default), or should it boil over and leave a mess to mop up?
2. Is Vessel the working title, or another?
3. Should Transfer keep the opened rooms (this doc says yes), or clear those too?
4. Should the lab keep producing while the game is closed?
5. Is there a frame lifespan that forces Transfer, or is Transfer always the player's choice (this doc says always)?
6. Are paid packs (Synty, Fab) fine if they stay out of git?
7. Should anonymity be a mechanic? For example a suspicion meter that rises when the house smokes all night or sells too much at once, and pauses commissions when it is high.
8. Should town unlocks survive Transfer (this doc says yes), or reset with the frame?
