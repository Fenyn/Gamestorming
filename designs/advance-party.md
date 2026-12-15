# Advance Party (working title)

Draft for sign-off, 2026-12-12. Every number here is a placeholder until the Gate 3 scripted run tunes it. Figures marked (real) come from published Mars data.

## 1. Pitch

You are the one pioneer sent ahead of an expeditionary force. You land in a crater on a cold planet with thin air, mine ore by hand, and build machines that warm the planet and thicken its air. A research lab opens new machines, and each new tier needs something the planet only gives up after the last terraform stage. Belts, pipes, and later vehicles, rail and drones take over the hauling. First person, 3D, single player.

## 2. Pillars

1. The planet is the scoreboard. Progress shows in the sky and the ground first, and in a number second.
2. The planet gates the tech. Each science pack needs an input that a terraform stage releases.
3. Hands first, then machines. The player does each chore by hand once before automating it.
4. One pioneer. There is no crew and no combat, and scale comes from automation.

## 3. The loop

1. Mine ore by hand, then with drills.
2. Turn ore into parts in smelters and assemblers.
3. Spend parts three ways: place new machines, make science packs for the lab, and feed the terraformers.
4. Terraformers move the planet readings. A reading that crosses a threshold starts a stage, which changes the world and releases a new input.
5. The new input makes the next science pack possible. That research opens the next tier.

## 4. The planet

### 4.1 Readings

| Reading | Unit | Start | Target | In the demo |
|---|---|---|---|---|
| Heat | K | 210 (real, Mars mean) | 288 | Moves |
| Pressure | kPa | 0.6 (real) | 60 | Moves |
| Water | % humidity, then lake level | 0 | Lakes full | Moves |
| Shield | % | 0 | 100 | Locked row |
| Soil | % clean | 0 | 100 | Locked row |
| Life | biomass | 0 | Target | Locked row |
| Oxygen | kPa | 0 | 16 | Locked row |

### 4.2 Rules for the three demo readings

Pressure changes every tick by oven output plus dry ice release minus the leak.

- Each carbonate rock baked in an oven adds 0.007 kPa.
- The basin holds 1.5 kPa of dry ice. While Heat is 240 K or more it turns to gas at 0.5 kPa a minute until it is gone.
- The leak removes 1% of (Pressure - 0.6) each minute. The Shield stops the leak, after the demo.

Heat is computed, not stored: `Heat = 210 + forcing + 11 x log2(Pressure / 0.6)`.

- Each bag of dark dust spread adds 0.006 K of forcing.
- Each unit of PFC gas released adds 0.0025 K of forcing.
- The log term is the greenhouse effect of thicker air. It gives 19.1 K at 2 kPa and 37.3 K at 6.3 kPa.

Water in the demo is humidity from 0 to 100.

- Each ice chunk vaporised adds 0.05 before Thaw and 0.1 after.
- After Thaw the melting ground ice adds 2 a minute with no machines.
- Liquid water needs Heat of 273 K (real) and Pressure above 0.61 kPa (real, the triple point).

### 4.3 Stages

A stage fires once, when its trigger first becomes true. Stages 1 to 5 are the demo.

| # | Stage | Trigger | World change | Releases |
|---|---|---|---|---|
| 1 | Blue sky | Pressure 2 kPa | Sky turns from butterscotch to pale blue, daytime stars fade | Air sampler works. A wind turbine makes 6 kW day and night, and passes a solar panel's 10 kW above 3.3 kPa |
| 2 | Clouds | Heat 240 K | Dry ice vents, first clouds | 1.5 kPa of free Pressure. Solar panels drop from 10 kW to 8 kW |
| 3 | Soft suit | Pressure 6.3 kPa (real, the Armstrong limit) | Visor frost clears | Suit air lasts 360 s, up from 180 s. The trip to the ice field leaves four minutes of work, up from one |
| 4 | Thaw | Heat 273 K | Frost pulls back, ice fields crack, meltwater runs | Vaporisers double. Humidity rises unaided |
| 5 | First rain | Heat 273 K and humidity 100 | Rain, wet ground, the pond fills | Water pump works on the pond. **Demo ends** |
| 6 | Living soil | Soil clean in the basin | Dark patches of microbe crust | Bio packs |
| 7 | Moss | Life threshold | Moss on wet ground | Moss harvest for compost |
| 8 | Lakes | Water threshold | Basin lake, rivers | Hydro power, boats |
| 9 | Shield up | Shield 100% | Aurora | Leak stops. Open-air plants and trees |
| 10 | Trees | Life threshold | Forest | Wood, biomass fuel |
| 11 | Insects | Life threshold | Swarms | Outdoor crops |
| 12 | Open air | Oxygen 16 kPa, low CO2 | Helmet off | Air meter retires |
| 13 | Animals | Life threshold | Herds | |
| 14 | Landing | All readings at target | The fleet lands | End |

## 5. Research

The lab eats science packs at 1 pack of each needed type every 3 s. The player picks one tech at a time from a tree.

### 5.1 Packs

| Pack | Recipe | Planet input | Tier it opens |
|---|---|---|---|
| Survey | 1 gear + 1 wire, 5 s | Ore | Automation, belts, first terraformers, life support |
| Atmosphere | 1 air sample + 1 circuit, 6 s | Air samples, after Blue sky | Fluids, greenhouse gas, ice |
| Hydro | Pumped water + parts | Open water, after First rain | Bacteria vats, hydroponics, rover, steam power |
| Bio | Moss + parts | Moss, after stage 7 | Spreader towers, soil plants, rail |
| Field | Superconductor + parts | Cryogenic coolant from the fluids tier | Shield coils, drones, launch pad |

### 5.2 Demo techs

S is Survey packs and A is Atmosphere packs.

| Tech | Cost | Needs | Gives |
|---|---|---|---|
| Automation | 10 S | | Assembler |
| Logistics | 15 S | | Belt, inserter |
| Life support | 5 S | | Water extractor, pipe, electrolyser, grow box |
| Sorting | 20 S | Logistics | Splitter |
| Power storage | 15 S | Automation | Battery |
| Albedo | 20 S | Automation | Dust spreader, dark dust recipe |
| Air sampling | 25 S | Automation | Air sampler, Atmosphere pack recipe |
| Wind power | 15 S + 10 A | Air sampling | Wind turbine |
| Fluid handling | 20 S + 20 A | Air sampling, Life support | Tank, chemical plant with the melt ice recipe |
| Greenhouse gas | 30 S + 30 A | Fluid handling | PFC recipe, PFC emitter |
| Ice processing | 20 S + 20 A | Fluid handling | Ice vaporiser |
| Hydrology | 40 S + 40 A | Ice processing | Water pump, Hydro pack recipe |

Totals are 235 Survey and 120 Atmosphere packs. The air sampler can be built before Blue sky, but it makes nothing below 2 kPa. The water pump can only stand on the pond. Techs that cost Hydro packs show in the tree with the label "Not in this build".

Known from the start: solar panel, power pole, drill, smelter, crate, lab, regolith oven.

## 6. Logistics ladder

The demo builds steps 0 to 2. The order follows Factorio (belts and inserters, then fluids, then rail, then robots) and Satisfactory (belts, pipes at Tier 3, vehicles, trains at Tier 6, drones late).

| Step | Transport | Why the planet asks for it |
|---|---|---|
| 0 | Hands and a backpack | The first machines |
| 1 | Belts, inserters, splitters | Ore to smelters, rock to ovens |
| 2 | Pipes and tanks | PFC gas, water, oxygen |
| 3 | Rover with cargo and recorded routes | Ice and fluorite lie outside the crater |
| 4 | Rail, stations, cargo and tank wagons | Bulk ice from the polar cap |
| 5 | Drone ports, then a request network | Seed pods to towers across the map |
| 6 | Launch pad | Mirror and shield parts to orbit |

## 7. Building, belts, pipes and power

- The build grid has 1 m cells. Machines sit on whole cells and face one of four ways. The demo allows building on the flat crater floor and the flat ice field only.
- Placing a machine puts down a blueprint. The blueprint holds its cells and lists the parts it needs. Needed parts in the backpack go in at once, so a player who carries everything gets the machine straight away.
- A blueprint that is short of parts waits. The player can add parts from the backpack later, and an inserter can feed it. Drones will too, after the demo.
- Removing a blueprint returns the parts it holds. Removing a machine returns its full cost, and is refused when the backpack cannot hold it.
- Drills must overlap at least one deposit cell. Deposits never run out in the demo.
- Machines that take one bulk input have belt ports. A belt that ends at an input port feeds the machine, and an output port pushes onto the belt that starts there. Section 8 lists the ports.
- Machines that take several inputs, or hand out finished goods, have no ports and need inserters. An inserter takes from the cell behind it and puts into the cell in front, 1 item a second.
- A belt cell holds 2 items and moves them 2 cells a second, so one belt carries 4 items a second. Items stop when the cell ahead is full.
- A splitter takes one belt in and shares items in turn among up to three belts out.
- Connected pipes, tanks and machine ports form one network that holds one fluid. A pipe holds 10 units and a tank 1,000. Machines push output into the network while it has room and pull input while it has stock. Joining two networks that hold different fluids is refused.
- A machine has power when it is within 6 m of a pole. Poles link to poles within 12 m. Each linked network compares supply with demand, and when supply is short every machine on it runs at supply divided by demand.
- A battery charges from spare supply and discharges when supply is short, up to its rate.
- Solar panels make full power by day and nothing at night, with a 30 s ramp at dawn and dusk.

## 8. Demo machines

Belt ports: "in" takes a belt, "out" feeds a belt, "none" means inserters only, and a dash means the machine handles no solid items.

| Machine | Cells | Power | Belt ports | Does | Cost |
|---|---|---|---|---|---|
| Lander | 5x5, fixed | Makes 15 kW, day and night | None | Refills the suit, stores the starting kit, takes oxygen and water by pipe and rations by inserter | |
| Solar panel | 2x2 | Makes 10 kW by day | - | | 4 copper plate, 2 iron plate |
| Wind turbine | 2x2 | Makes 3 kW per kPa, up to 18 kW | - | | 2 frame, 4 gear, 2 circuit |
| Battery | 2x2 | Stores 3,000 kJ, 10 kW in or out | - | | 1 frame, 6 copper plate, 2 circuit |
| Power pole | 1x1 | | - | Links power | 1 iron plate, 2 wire |
| Drill | 2x2 | 4 kW | Out | 1 ore every 2 s | 3 gear, 3 iron plate |
| Smelter | 2x2 | 6 kW | In, out | Ore to plate | 6 iron plate |
| Assembler | 3x3 | 8 kW | None | Part recipes | 2 frame, 4 gear, 3 circuit |
| Crate | 1x1 | | In, out | Holds 20 stacks | 4 iron plate |
| Belt | 1x1 | | - | Moves items | 1 iron plate |
| Inserter | 1x1 | 0.5 kW | - | Moves 1 item a second | 1 iron plate, 1 gear, 1 wire |
| Splitter | 1x1 | | - | Shares a belt three ways | 2 gear, 2 circuit |
| Lab | 3x3 | 10 kW | None | Research | 2 frame, 6 circuit |
| Regolith oven | 3x3 | 12 kW | In | 1 carbonate every 4 s, adds Pressure | 2 frame, 6 iron plate, 4 wire |
| Dust spreader | 2x2 | 3 kW | In | 1 dark dust every 2 s, adds Heat | 1 frame, 4 gear |
| Air sampler | 2x2 | 4 kW | None | 1 air sample every 10 s at 2 kPa, faster with Pressure, at most 1 every 2.5 s | 1 frame, 4 circuit |
| Pipe | 1x1 | | - | Carries one fluid | 1 iron plate |
| Tank | 2x2 | | - | Holds 1,000 units | 2 frame, 8 iron plate |
| Chemical plant | 3x3 | 15 kW | None | Fluid recipes. Solids by inserter, fluids by pipe | 3 frame, 6 circuit, 10 iron plate |
| PFC emitter | 2x2 | 5 kW | - | Releases 5 PFC a second, adds Heat | 2 frame, 4 circuit |
| Ice vaporiser | 2x2 | 10 kW | In | 1 ice every 2 s, adds humidity | 2 frame, 6 copper plate, 2 circuit |
| Water extractor | 2x2 | 2 kW | - | 2 water a second, baked out of the ground under it | 4 iron plate, 2 gear, 1 circuit |
| Electrolyser | 2x2 | 6 kW | - | Water to oxygen | 4 iron plate, 4 copper plate, 2 circuit |
| Grow box | 2x2 | 2 kW | None | Water to rations | 4 iron plate, 2 copper plate, 1 circuit |
| Water pump | 2x2, on the pond | 6 kW | - | 20 water a second | 2 frame, 4 gear, 4 circuit |

At night the lander's 15 kW is the only supply until the player builds batteries or wind turbines. Wind grows with Pressure, so thicker air is what powers the nights.

The plan listed a pump for pipes. It is cut because pooled pipe networks need nothing pushed through them.

## 9. Demo items and recipes

Raw, from deposits: iron ore, copper ore, carbonate rock, basalt, fluorite, ice. Mining by hand gives 1 a second. Every item stacks to 50 and the backpack has 24 slots.

| Recipe | Made in | In | Out | Time |
|---|---|---|---|---|
| Iron plate | Smelter | 1 iron ore | 1 iron plate | 2 s |
| Copper plate | Smelter | 1 copper ore | 1 copper plate | 2 s |
| Gear | Assembler or hands | 2 iron plate | 1 gear | 0.5 s |
| Wire | Assembler or hands | 1 copper plate | 2 wire | 0.5 s |
| Circuit | Assembler or hands | 1 iron plate, 3 wire | 1 circuit | 2 s |
| Frame | Assembler or hands | 4 iron plate, 2 gear | 1 frame | 3 s |
| Dark dust | Assembler or hands | 1 basalt | 2 dark dust | 2 s |
| Survey pack | Assembler or hands | 1 gear, 1 wire | 1 pack | 5 s |
| Atmosphere pack | Assembler or hands | 1 air sample, 1 circuit | 1 pack | 6 s |
| Melt ice | Chemical plant | 1 ice | 10 water | 2 s |
| PFC gas | Chemical plant | 1 fluorite | 20 PFC gas | 4 s |
| Oxygen | Electrolyser | 10 water | 25 oxygen | 2 s |
| Ration | Grow box | 50 water | 1 ration | 400 s |

Hand recipes queue in the inventory screen and run while the player walks.

## 10. Survival

| Meter | Full lasts | Refill | At zero |
|---|---|---|---|
| Air | 180 s, 360 s after Soft suit | At the lander, 1 oxygen per second of air | Blackout after 10 s. The backpack drops where the player fell, and the player wakes in the lander with an empty backpack and full meters. Waking takes nothing from the lander's stock. Walking back and picking up the pack returns everything |
| Water | 10 minutes | At the lander, 100 water for a full meter | No sprint, walk speed down 40% |
| Food | 15 minutes | Eat a ration from the backpack | No sprint, walk speed down 40% |

- Settings has one toggle for each meter, all on by default. A meter that is off is hidden and never drains.
- The lander starts with 1,200 oxygen and 300 water. The starting kit holds 1 ration.
- With nothing built, the lander's air runs out between minutes 20 and 22, depending on how often the player refills. Food runs out near minute 29 and water near minute 30. A player with no air blacks out every few minutes and wakes with a full tank, so the run goes on.
- The Life support tech costs 5 Survey packs. It gives the water extractor, the pipe, the electrolyser and the grow box. One pipe network carries the extractor's water to the lander, to the electrolyser and to the grow box, and a second carries the electrolyser's oxygen to the lander.
- One of each machine covers one player. Over a full day the set makes about 1.6 times the air, 3.7 times the water and 1.6 times the food one player uses. At night it makes less than the player uses, and the lander's tanks cover the gap.
- Later stages add to the supply. Soft suit doubles the suit's air tank, which makes the walk to the ice field easy, and one ice melts into 10 water. The suit still uses 1 oxygen a second. First rain lets the pond pump give 20 water a second.

Starting kit in the lander: 2 solar panels, 6 power poles, 2 drills, 1 smelter, 1 regolith oven, 1 lab, 50 iron plate, 25 copper plate, 1 ration.

## 11. The map

One hand-made map, no generation.

- A crater about 200 m across with a flat floor. The lander stands near the middle.
- On the floor: iron, copper, carbonate and basalt deposits, and patches of dry ice that vent at Clouds. The lowest part of the floor becomes the pond.
- A gap in the rim leads out. Fluorite is 200 m from the lander. The ice field is 465 m from the lander on its own flat shelf. A sprint there and back takes about two minutes of a three-minute tank, so the trip leaves a minute of work before Soft suit and is easy after it.
- The player walks at 5 m/s and sprints at 8 m/s. Gravity is 6 m/s², so jumps are long.
- A day lasts 12 minutes: 8 of light and 4 of dark. The demo starts at dawn, so night first falls at minute 8.

## 12. Controls and screens

Keys: WASD move, mouse look, Space jump, Shift sprint, left mouse mine or place, right mouse remove or cancel, E open a machine or add parts to a blueprint, Q build menu, R rotate, F helmet lamp, Tab inventory, T research, P planet, 1 to 8 hotbar, Esc menu.

Screens carry labels, values and button text only. A rule the player cannot see goes in a hover of one or two plain sentences.

| Screen | Shows |
|---|---|
| HUD | Air, Water and Food bars. Hotbar. Heat, Pressure and Water values. Next stage name with a progress bar. A sun and moon dial for time of day. Power supply and demand while building. A marker for a dropped pack |
| Blueprint | Each part with the count delivered and the count needed |
| Build menu | Unlocked machines with icon, name and cost. Hover gives what the machine does and any hidden rule, such as "Needs Pressure of 2 kPa or more." |
| Machine panel | Recipe picker, input and output slots, progress, power state |
| Inventory | Backpack slots, hand recipe list and queue |
| Research | Tech tree. Each node shows name, pack cost and state |
| Planet | Seven readings with value and target. Four rows read "Locked" in the demo |
| Settings | Air, Water and Food toggles, mouse sensitivity, fog and SSAO quality |
| Stage banner | The stage name |
| Tracker | The current goal and its steps, the tech being researched, parts missing from waiting blueprints, and pinned machines and recipes. Section 12.1 |
| Controls | Every action with its key, opened from the pause menu |

### 12.1 Goals and the tracker

Added 2026-12-13, after the user asked for "basic onboarding/tutorialization and maybe a way to display tracked goals and build requirements similar to satisfactory or factorio". The details below are my picks and the user has not seen them yet.

The game teaches through a chain of goals. One goal is current at a time. Each goal has one to four steps, and a step is done when the game state meets it. Steps are checked only while their goal is current. Work done ahead counts when its goal comes up if it still stands then: a machine still built, a tech researched, a pack still in the backpack. A step stays done once met. The chain is data in `advance-party/data/goals.json` and runs inside the simulation, so the scripted run proves that every goal can be finished.

Step kinds:

| Kind | Done when |
|---|---|
| Kit taken | The lander holds none of the kit's packed machines |
| Have | The backpack holds the count of an item |
| Built | That many machines of one kind stand built. A blueprint does not count |
| Working | One machine of that kind is running a cycle. A lab also counts once no tech is left to research |
| Researched | The tech is done |
| Stage | The stage has fired |
| Lander piped | A pipe network that holds the fluid joins the lander's port for it. A full lander still counts |

The demo chain:

| # | Goal | Steps |
|---|---|---|
| 1 | Unpack the Lander | Kit taken |
| 2 | Power | 2 solar panels built, 1 power pole built |
| 3 | Iron | 1 drill built, 1 smelter built, a smelter working |
| 4 | Thicker air | 1 regolith oven built, an oven working |
| 5 | Research | 1 lab built, have 1 Survey pack, a lab working |
| 6 | Life support | Life support researched, 1 water extractor, 1 electrolyser and 1 grow box built |
| 7 | Lander supply | Water piped to the lander, oxygen piped to the lander, a grow box working |
| 8 | Belts | Logistics researched, 10 belts built, 2 inserters built |
| 9 | Automation | Automation researched, 1 assembler built, an assembler working |
| 10 | Night power | Power storage researched, 1 battery built |
| 11 | Blue sky | 2 regolith ovens built, Blue sky reached |
| 12 | Air samples | Air sampling researched, 1 air sampler built, a sampler working |
| 13 | Warmth | Albedo researched, 2 dust spreaders built, Clouds reached |
| 14 | Soft suit | Wind power researched, 1 wind turbine built, Soft suit reached |
| 15 | Greenhouse gas | Fluid handling and Greenhouse gas researched, 1 chemical plant built, a PFC emitter working |
| 16 | Ice | Ice processing researched, an ice vaporiser working |
| 17 | First rain | Thaw reached, First rain reached |
| 18 | Water pump | Hydrology researched, 1 water pump built |

The tracker is a HUD plate on the right, under the clock. It holds four parts, and each shows only when it has something to show.

- Goal: "Goal 3/18", the goal's name, and one row per step with a tick or a count such as 1/2. The first step not yet done also shows the key that opens the screen it needs (Build, Inventory, Research or Planet) and one line of fact, which is the same hover text the machine or stage already has.
- Research: the tech being researched with packs paid over packs needed. With a lab built and no tech chosen it reads "None".
- Blueprints: the number of blueprints waiting for parts, and each missing part with the count in the backpack over the count still missing.
- Pinned: up to three pinned machines or hand recipes, each with its parts as held over needed. Right mouse on a build menu entry or a hand recipe pins or unpins it. A fourth pin replaces the oldest.

Screens mark what the current goal asks for: the build menu entry, the hand recipe and the tech node each carry a "Goal" tag. World markers with a distance point at the place a step needs: the lander, the nearest deposit of the ore, the machine that is not yet working, or the lander's port for a fluid.

A "running" step whose machine is built and has no power reads "No power" where its count would be, and the look prompt shows the same words under the machine's name. A build menu entry for a machine the backpack holds packed shows the held count, such as x2, in place of its part costs.

A finished step ticks with a short sound, and a finished goal flashes its name before the next one comes in. Settings has a Goals toggle, on by default. Off hides the goal part, the tags and the markers, and the other three parts stay. Pins are saved with the game.

## 13. Look and effects

Three rules: every reading has a sign in the world, every stage plays a moment of 10 to 20 seconds while the player keeps control, and every machine shows what it is doing.

| Reading | Sign in the world |
|---|---|
| Pressure | Sky colour, daytime stars that fade, denser dust haze and dust streaks |
| Heat | Frost cover on ground and machines, wet gloss on ice near 273 K, shimmer above emitters |
| Water | Cloud layers, dark wet ground, rain and splashes, the pond |

- The sun crosses the sky in 8 minutes and throws long shadows at dawn and dusk. At night two moons and a dense star field show, machine lights and the helmet lamp light the base, and frost thickens on the ground and the visor.
- A stage moment that needs daylight waits for the next dawn. A Blue sky reached at night arrives as the first blue sunrise. The stage's unlock still fires at once.
- The player looks through a visor. Frost sits at its edges in the cold, dust collects on it, and rain runs down it.
- Stage moments: Blue sky sweeps in from the horizon. Clouds starts with vapour jets from the dry ice. Soft suit clears the visor frost. Thaw sends a melt line across the ground. First rain dims the light, closes the clouds, wets the ground and raises the pond. Each has a sound sting.
- The build ghost is a hologram, green where it fits and red where it is blocked. A blueprint stays as a hologram until its parts arrive, then the machine builds upward along a dissolve line.
- Every ghost and waiting blueprint has a line round its silhouette and an outline on the ground of the cells it takes, so both its shape and its place read at a glance by day, at night and on frost. (User, 2026-12-13: "a build site or other pending item should show an in world ghost outline of where it will be, similar to other games".)
- Power shows in the world (orchestrator's picks, 2026-12-13, after the onboarding walk left a drill 40 m from a pole with no sign of why it stood idle). A built machine that draws power and has had none for a second carries a blinking amber sign above it, a struck-through bolt. While a pole or a machine with a power role is in hand, each pole's supply reach shows as a violet ring on the ground, and a ghost that no pole reaches carries the sign before it is placed. While a pole is in hand, lines on the ground join linked poles and join the ghost to the poles it would link to. Low power that is above zero gets the flicker and no sign.
- Working machines pulse lit strips in time with recipe progress. Belts scroll, ovens glow, vents puff and the PFC emitter throws a plume. Low power makes lights flicker.
- Finished research sends a pulse of light from the lab, and the new machines glow once in the build menu.
- All shaders read planet values from shader globals set by one driver script.

## 14. Intended demo path

| Minute | Player | Planet |
|---|---|---|
| 0 to 5 | Unpacks the kit. Two drills, a smelter, the oven and the lab run on solar power, fed by hand | Pressure starts to rise |
| 5 to 15 | Makes Survey packs by hand. Researches Automation, Logistics and Life support. Belts and inserters feed two or three ovens. A water extractor, an electrolyser and a grow box are piped to the lander by minute 14 | Blue sky near minute 15 |
| 15 to 26 | Power storage, Albedo and Air sampling. Four dust spreaders on two basalt drills. First Atmosphere packs | Clouds near minute 26, two minutes after the second night ends. Dry ice adds 1.5 kPa |
| 26 to 31 | Wind power and Fluid handling. Four or five ovens | Soft suit near minute 31 |
| 31 to 43 | Greenhouse gas. Walks to the fluorite. Chemical plants and two PFC emitters. Reaches the ice field. Ice processing and the first vaporisers | Thaw near minute 43, before the fourth night |
| 43 to 55 | More vaporisers. Hydrology | First rain near minute 54. The pond fills and the pump can be placed |

These minutes come from the scripted run in `advance-party/tools/balance/` (2026-12-13). A slow player has life support running at minute 16 and reaches First rain near minute 66. Thaw lands a minute and a half before the fourth night, and a player who misses that window reaches First rain near minute 58.

Night falls at minutes 8, 20, 32 and 44 and lasts four minutes. Clouds, Thaw and First rain play in daylight, so a reading met at night waits for dawn. The first night runs on the lander's 15 kW alone, which slows the base to a quarter speed and gives the player a reason to research Power storage.

## 15. Kept and cut for the demo

Cut: pipe pumps, deposits running out, underground belts, belt tiers, combat, hazards, a day and night swing in the Heat reading (Heat is the daily mean).

On paper only: steps 3 to 6 of the logistics ladder, stages 6 to 14, the Hydro, Bio and Field tiers, orbital mirrors, the Shield.

## 16. Build order

| Gate | Playable result |
|---|---|
| 0 | This document signed off |
| 1 | Walk, place a drill, belt, smelter, inserter and crate, feed an oven, watch Pressure rise, and see the Blue sky moment |
| 2 | Research, pipes, survival meters, all demo machines, the visor, machine effects |
| 3 | Landing to First rain in 45 to 60 minutes with all five stage moments, proved by a scripted headless run |

## 17. Risks

- The belt and inserter sim in GDScript may slow past a few hundred belt cells. Gate 1 measures tick cost at 500 cells.
- Models from four packs may not match in scale or style.
- The Ozea models cannot be committed to the public repo.
- Carrying ice 465 m by hand may be dull. If so, the rover moves into the demo or the ice field moves closer.
- Fog, rain, SSAO and the visor together may cost too much frame time.
- Seven readings may be too many to read at a glance.

## 18. Decisions, 2026-12-12

1. The name is Advance Party.
2. Placing a machine puts down a blueprint that takes parts from the backpack or from logistics.
3. Some machines take belts directly and others need inserters. Section 8 lists which.
4. The demo has day and night.
5. Death costs a walk back to the dropped backpack and nothing else.
6. 2026-12-13: the player builds basic life support between landing and First rain. The lander's stock runs out if nothing is built.

How decision 6 is built (my choices; the numbers are in sections 5, 8, 9, 10 and 14):

- Life support becomes an early tech that costs Survey packs only. It gives the water extractor, the pipe, the electrolyser and the grow box.
- The water extractor is new. It is a 2x2 machine that bakes water out of the ground under it, slowly, on power alone.
- One pipe network carries that water to the lander, to an electrolyser that sends oxygen to the lander, and to a grow box that makes rations.
- Later stages improve the supply. Soft suit doubles the suit's air tank and makes the walk to the ice field easy, where one ice melts into 10 water. First rain lets the pond pump give 20 water a second.

Choices of mine that you have not seen yet:

- Bulk single-input machines get belt ports (drill, smelter, crate, oven, dust spreader, ice vaporiser). Multi-input machines and machines that hand out finished goods need inserters (assembler, lab, chemical plant, air sampler, grow box, lander).
- A day is 12 minutes, 8 light and 4 dark.
- The battery arrives with a 15 Survey pack tech, and wind turbines are the planet's answer to dark nights.
- A stage reached at night holds its sky moment until dawn.

## 20. Ids and map layout

Every data file, scene name and test uses these ids.

- Machines: `lander`, `solar_panel`, `wind_turbine`, `battery`, `power_pole`, `drill`, `smelter`, `assembler`, `crate`, `belt`, `inserter`, `splitter`, `lab`, `regolith_oven`, `dust_spreader`, `air_sampler`, `pipe`, `tank`, `chemical_plant`, `pfc_emitter`, `ice_vaporiser`, `water_extractor`, `electrolyser`, `grow_box`, `water_pump`.
- Items: `iron_ore`, `copper_ore`, `carbonate`, `basalt`, `fluorite`, `ice`, `iron_plate`, `copper_plate`, `gear`, `wire`, `circuit`, `frame`, `dark_dust`, `air_sample`, `survey_pack`, `atmosphere_pack`, `ration`.
- Fluids: `water`, `pfc_gas`, `oxygen`.
- Techs: `automation`, `logistics`, `sorting`, `power_storage`, `albedo`, `air_sampling`, `wind_power`, `fluid_handling`, `greenhouse_gas`, `ice_processing`, `life_support`, `hydrology`.
- Stages: `blue_sky`, `clouds`, `soft_suit`, `thaw`, `first_rain`.

Map layout. One grid cell is 1 m. Cell (x, z) covers world x to x+1 and z to z+1. The lander's centre is the world origin, +x is east and +z is south.

| Feature | Where | Height |
|---|---|---|
| Crater floor, buildable | Disc of radius 90 m round the origin | 0 m |
| Lander | Cells -2 to 2 on both axes | 0 m |
| Iron deposit | 12x12 cells centred on (-40, -20) | 0 m |
| Copper deposit | 12x12 cells centred on (-30, 35) | 0 m |
| Carbonate deposit | 14x14 cells centred on (35, -35) | 0 m |
| Basalt deposit | 12x12 cells centred on (45, 30) | 0 m |
| Pond pan, pump only | Radius 18 m round (-5, 62), 0.3 m deep at the middle | Bed below 0 m. The full waterline is 0 m, and a pump floats there |
| Dry ice patches, no building | About 8 m across at (10, 30), (-60, 10) and (20, -60) | 0 m |
| Rim | Crest at radius 120 m, about 25 m high, with a 30 m gap to the east | |
| Fluorite pad, buildable | Radius 20 m round (200, 0), deposit 10x10 cells at its centre | 6 m |
| Ice shelf, buildable | Radius 45 m round (420, -160), deposit 20x20 cells at its centre | 10 m |

## 19. Art sources

Palette, decided 2026-12-12: white and orange hardware with grey trim, as in KayKit Space Base Bits and the Kenney Space Kit.

- The Kenney Factory Kit keeps its models and gets a white and orange copy of its colour atlas.
- Ozea machines have their cyan accents changed to orange by material.
- Ore deposits use Space Kit rocks with coloured crystals. The Ozea ore models are kept for item icons only if they hold up beside the flat-colour parts.
- The inserter, dust spreader and emitter stack are built from kit parts, because no pack has a good model for them.
- Picks and runners-up are in `advance-party/tools/assets/manifest.json`.

| Need | Source | Licence | In git |
|---|---|---|---|
| Belts, factory shells | Kenney Conveyor Kit, Factory Kit | CC0 | Yes |
| Rocks, craters, rover, astronaut | Kenney Space Kit, Space Station Kit, Modular Space Kit | CC0 | Yes |
| Drills, base modules, landing pad | KayKit Space Base Bits | CC0 | Yes |
| Alien plants, rocks | Quaternius Ultimate Space Kit | CC0 | Yes |
| Pipes, ore, ingots, solar, wind, generators | Ozea SciFi Asset Library, on disk | Custom, no redistribution | No |
| Sounds | Kenney sci-fi, interface and impact sounds, on disk | CC0 | Yes |
| UI | Kenney UI Pack Sci-Fi, Kenney input prompts | CC0 | Yes |
| Effects | vfx-studio VFX-Essential port (MIT), PolyBlocks EffectBlocks v4 | MIT, and no licence file | Yes, as Zenith does |
