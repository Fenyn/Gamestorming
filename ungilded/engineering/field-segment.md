# The parts of FieldSegment

Status: built 2026-12-30. Claude and Astra wrote the design in two separate drafts and argued it into one, and Anthony approved it. Tracker item: R13.

- Choice: `FieldSegment` stays the scene root and the one door for other code. Its systems are 15 child nodes and a few plain classes with one-way dependencies.
- Where: the components in `scripts/world/field/`, the root in `scripts/world/FieldSegment*.cs`. `FieldSegment.Wiring.cs` gives each component what it needs and answers its events.
- Sources: [Godot docs, scene organization](https://docs.godotengine.org/en/stable/tutorials/best_practices/scene_organization.html), [Godot docs, Node](https://docs.godotengine.org/en/stable/classes/class_node.html) and the R08 split of `CombatScene` in this repo.
- Rejected: a base class or interface for all components, a shared context that holds every component, a dungeon subclass, and a rewrite in one step.
- Guard: three host tests (see "Guards").

## The problem it solved

`FieldSegment` was one class in 59 files, about 6,600 lines, with 128 exports and one shared pool of private fields. The 300-line file rule passed, but any part could change any other part's state.

State with three different lifetimes sat in that pool:

| Lifetime | Examples | How it ended |
|---|---|---|
| The whole field | definitions, world plan, story state, camera | with the scene |
| One built floor | screens, exits, spots, people, gates, cuts | by hand, in at least three places: `TearDownFloor`, `PlaceLandmarks` and `FindRoomCuts` |
| One moment | the hold, a talk, a scene, a move | by each part |

## Rules

1. A component gets what it needs from the root when it is wired. It never receives `FieldSegment` and never looks up its parent. `FloorTransition` keeps its reference, because it is a step of the root and not a component.
2. A component may call a component above it in the table below. It tells anything else by a C# event, and the root handles that event at once, in the same call.
3. One component owns each field. Others read it through the owner.
4. State that belongs to one floor ends in one place, `FloorBuilder.TearDownFloor`, which asks each component to drop its own.
5. No component has its own `_Process`. The root calls each `Tick` in one visible list, because the order and the early return while moving matter, and because parking for a rebuilt floor stops only the root's own processing.
6. A class is a Node when it has exports or owns nodes. Otherwise it is a plain class.

## The classes

Each row may use only the rows above it, and only those named. All of them may read `FieldInputs`: the stage, the camera, the room layer, the story state and `IMadeRooms`. A row whose kind is a node stands in the field scenes with its own settings.

| Class | Kind | Alone owns | Uses | Was in these parts |
|---|---|---|---|---|
| `PartyHold` | plain | `Held`, `Moving`, `Blocked` | none | state of Moves |
| `BuiltFloor` | plain | plan, screens, links, exits, spots, room rectangles and ground of the floor that is built now. Others read it; only its named methods change it. | none | state of Core and Exits |
| `GateRules` | plain | nothing. Answers `IsGated`, `WorksGate`, `IsOpen` from the story state and the definitions. | floor | rules from Gates |
| `FieldParty` | Node on `%Party` | leader, walker, followers, lantern, placement, `ClearFloor` | floor | Party, PartySteps, Figures of the party, placement from Moves and MadeRooms |
| `FieldDressing` | Node | landmarks, details, neighbours, solid tiles, road mouths | floor, party | OpenAir, Details, Neighbours, mouths from Roads |
| `FieldRoamers` | Node on `%Roamers` | roamers, packs, the pending fight, pack creature names | floor, party, dressing, the definitions | Roamers, Packs |
| `FieldPeople` | Node3D | people, figures, moments, guests, swaps, tints, `TalkOf` | hold, floor, party | People (registry), Figures, Moments, Guests, Tints |
| `FieldWater` | Node | floods, spills, sluices | hold, floor, gate rules, party | Water |
| `FieldGates` | Node | walls, bars, stays, a gate that waits for lines | hold, floor, gate rules, party, water | Gates, Stay |
| `FieldCutaway` | Node | cuts, sight, covers, secret doors | floor, party | Cutaway, Sight, Cover, Secrets |
| `FieldOverhead` | Node | faded pieces, houses | hold, floor, party, people | Overhead, Houses, ViewChanges |
| `FieldRooms` | Node | active room, dim, torches, room views, day | floor, party | Rooms, RoomViews, Day |
| `FieldInteractions` | Node | the key's target, deferred spots, one press per frame, glints, save points | hold, floor, party, dressing, people | target choice from Cue, spot rules from Exits, SavePoints, Looted |
| `FieldCue` | Node3D | the words, the light and the marks | hold, floor, gate rules, party, people, cutaway, interactions | Cue, CueClear, CueTarget, Marks |
| `FieldActors` | Node | who a name means, walks to a point, arrivals, clip queues | hold, floor, party, roamers, people | Cast, Approach, Reach, Runs, Acts, Things |
| `FieldScenes` | Node3D | the map scene now playing, fight results, stands | floor, party, roamers, people, actors | Scenes, Ground, Stands, Burst, Sigil |
| `FieldFraming` | Node3D | dialogue camera, contact cut, view of a flooded climb, flight | hold, floor, party, roamers, people, overhead, actors, scenes | Staging, TalkView, SoftStart, Refusal, view from TurnBack, Flyby |
| `FieldTalk` | Node | the talk under way | hold, floor, party, people, actors, scenes, framing | People (talks), Meet, Beside, TurnBack |
| `FieldCast` | plain | nothing. It is the field as the stage cues of a dialogue see it, and passes each cue on. | people, interactions, actors, scenes, framing | Cast |
| `FloorBuilder` | plain | world plan, order of build and teardown | all above but the cast and framing | Core build, MadeRooms planning |
| `FieldSegment` | root | the definitions, story state, start settings, moves and parking | all above | public API, events, frame order, release order, what an exit or spot does, Moves, Suspend, Doors, PartyHp, Feet |

- In `FieldActors`, walks, arrivals and clip queues start and stop each other, so they are one component.
- `BuiltFloor` and `PartyHold` can be read by any component. The builder fills the first, except that the interactions add the exits and spots they wire and the root sets the active screen. Only the root changes the second.
- `CurrentTalk` says who talks now. `FieldTalk` sets it and hands a copy to the actors and the framing.
- The node of `FieldRooms` is called `RoomViews`, because the scenes already have a node called `Rooms`.
- `FieldSounds` and other code outside the split still take the segment. They read it from outside, as the HUD does.

## How the cycles ended

| Cycle | Break |
|---|---|
| Cue and Exits both ask `KeyTarget` | `FieldInteractions` picks the target. The cue draws it, and the root tells the choice which target is on screen, because that one counts as 0.3 m nearer. A press works without a cue scene, as now. |
| Gates and Water ask each other | Both ask `GateRules`. Gates may call Water, and Water raises "refused" and "drained". |
| Exits, People and Cue | People raises "person added" and "person removed". The root registers the reach area and forgets the cue first. |
| Moves calls seven parts when the hold ends | The root runs the same ordered list: open gates that waited, settle story steps, play deferred spots, show the cue. |
| Rooms shades roamers and cuts walls | `SetActiveRoom` stays a method of the root. It calls each component in today's order and raises `ActiveRoomChanged` last, and not for the first room, as now. |
| Party asks People and Moments who stands where | The root settles story steps. Party gets one "is this place taken" function when it is wired. |
| Secret doors hide the cue and prepare it | The cutaway raises an event before and after. The root calls the cue. |
| Talk and Framing | Talk hands Framing its speakers when it starts. Framing never asks for the talk. The settings that both need for standing side by side belong to Framing. |
| Scenes and dialogue release | Scenes raises "closed". The root calls `Framing.Release`. |

## Build, frame, park

- Build: `FloorBuilder` keeps one iterator with every pause where it is now. Each component adds its own steps at its present position.
- Teardown: the builder frees nodes and stops tweens in today's order. `BuiltFloor` is one object for the life of the field and is emptied and filled again, so the components keep the reference they were wired with.
- `BuiltFloor` is filled in stages, because the ground exists only after the terrain.
- Frame: the root's `_Process` keeps its order and its early return.
- Park: both ways stay, the kept floor and the rebuilt one.
- `Held = false` runs the release list even when the party was already free, as now. This is why the root has a method for it and not a "changed" event.

## Other code

Code outside asks the component by name, for example `Field.Party.HeroIds`. What a host sets before the scene enters the tree stays on `FieldSegment`. No old member forwards to a component.

## Scene settings

Ten scenes hold a field, and none of them inherits from another. The components are nodes placed directly in each scene, and the root has an exported reference to each. `Party` and `Roamers` are nodes the scenes had before.

`tools/world/move_field_settings.py` moves the settings of an old scene from the root to the components and stops if a value would be lost. Run it on a field scene that comes from an older branch.

## Guards

1. Scene settings: a host test reads every `.tscn` and fails when a node sets a property that its script does not export. Godot drops such a value without an error.
2. Size: a host test adds up all parts of each class. A class over 1,000 lines is listed with its size and may only shrink. A new one fails.
3. Direction: a host test fails when a component names `FieldSegment` or has its own `_Process`.

All three are in `tests/Ungilded.HostTests/ComponentStaticGuardTests.cs` and read files only.

## Not split

- The frame order, the release order and the build order. Each is one list in one place.
- `IMadeRooms`. The dungeon stays an input to the builder and to the components that ask it.

## Risks

1. Order of calls. A spot played at the end of a hold can start a new hold before the first release has finished. Events must run at once, and the live checks must stay.
2. `BuiltFloor` could become the new shared pool. It holds only what the table lists, and features keep their own state.

