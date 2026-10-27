# Movement modes audit

Date: 2026-10-26. Scope: fly, burrow, swim, climb, jumping and elevation in Pf2e.Core (`F:\dev\Pf2e.Core`) and the Ungilded host. Rules are the Remaster Player Core and GM Core. The "Before" column is what the code did when this audit started; "Now" is the state after the work listed below the table.

Altitude is `ICharacter.AltitudeFeet`: feet above the terrain under the creature, in 5-foot layers. Positive is flying or climbing, negative is burrowed. Each layer has its own occupancy in `BattleGrid` (ground at 0, `GetAirOccupant(pos, feet)` for any other layer).

## Rules table

| Rule (RAW) | Before | Now | Files | Gap left |
|---|---|---|---|---|
| Fly action: 1 action, move trait, needs a fly Speed | Missing. No Fly action existed. AI context had a `FlyAction` slot that was always null. | Done. `FlyAction` checks fly Speed, conditions and action cost. | `Actions/FlyAction.cs` | None |
| Climbing while flying costs as difficult terrain | Missing. Fly only moved level at the current altitude. | Done. A diagonal climb costs 5 ft extra, a straight climb 10 ft per 5 ft. | `Grid/FlightRules.cs` (`VerticalCostTiles`) | Guess: a horizontal step paired with a climb does not also take the alternating 3D diagonal cost. |
| Descending: straight down 10 ft per 5 ft spent | Missing | Done. A dive rides free along horizontal steps; straight down costs half. | `Grid/FlightRules.cs` | Guess: diving along horizontal steps is free. |
| Fly vs Stride: Stride uses the land Speed, cannot be used airborne | Partial. Host Stride ignored altitude, so an airborne unit could "walk" at altitude. | Done. Host gives an airborne actor no Stride or Step bands; Core paths already refused land moves when airborne. | `Utilities/RogueMovementRules.cs`, `scripts/combat/actions/MovementPlanner.cs` | None |
| Hover: Fly 0 ft | Missing | Done. Fly to your own space at your own altitude. | `Actions/FlyAction.cs` | None |
| Fall at end of turn without a Fly action that round | Missing. The comment in `ConditionTracker` named it; nothing subscribed. | Done. `FlightRules.Watch` subscribes to the turn manager on the first Fly or altitude change. | `Grid/FlightRules.cs` | Guess: "this round" is tracked per turn (reset at the creature's turn start). |
| Knocked prone while flying or climbing: fall | Missing | Done, through the encounter `ConditionApplied` event. A levitating creature (held aloft) stays up. | `Grid/FlightRules.cs` | None |
| Losing flight (effect ends, Earthbind) | Missing | Done. `MovementSpeedGrants` for spell-granted Speeds; `FlightRules.CheckFlightLost` drops a creature with no fly Speed and no hold. | `Utilities/MovementSpeedRules.cs`, `Grid/FlightRules.cs` | Spells must call `CheckFlightLost` when they end (spell chassis agent). |
| Fall damage: half the distance, max 750, prone | Done (`FallExecutor`) | Fixed. The faller now leaves its air layer through the grid before it lands prone. Before, a fall from altitude left a stale air-occupancy entry. | `Utilities/FallExecutor.cs` | Soft landing (water reduces the fall by 20 ft) is not modelled. |
| Landing in an occupied space | Missing | Done. The faller lands in the nearest open space. | `Grid/FlightRules.cs` | GM call, not RAW text. |
| Reach in 3D | Done. Vertical gap counted like a horizontal one; 10-ft reach diagonal exception kept. | Unchanged, plus burrow separation. | `Utilities/ReachRules.cs`, `Utilities/CombatGeometry.cs` | None |
| Range in 3D | Done (`AreaCalculator.GetPF2eDistance` with altitude) | Unchanged | `Utilities/AreaCalculator.cs` | Vertical distance is the larger of horizontal and vertical, not the alternating diagonal in 3D. |
| Flanking with height | Partial. Threat checks use the 3D reach gap; the opposite-sides test is 2D. | Unchanged | `Utilities/FlankingRules.cs` | A flyer directly above a target never flanks it. GM call. |
| Cover from elevation | Done. `GridSpatialRules` traces lines at eye height plus altitude. | Unchanged (lighting agent owns LOS) | `Grid/GridSpatialRules.cs` | None |
| Areas at altitude | Missing. Area squares are 2D; a creature 50 ft up over the square was hit. AI ground bursts skipped flyers. | Helper added: `AreaAltitudeRules.Includes`. Bursts and emanations are spheres; cones and lines reach their length. | `Grid/AreaAltitudeRules.cs` | Not called yet. `SpellCastAction` and `SaveAreaDamageRules` need to filter targets with it (spell chassis agent). |
| Movement reactions in 3D | Partial. Reactions read altitude, but no move changed altitude per step. | Done. `MovementExecutor.WalkLayeredAsync` checks reactions at every 5-ft step, straight climbs and dives included, and `BeforeMoveEventArgs` carries both altitudes. | `Grid/MovementExecutor.cs`, `Events/MovementEvents.cs` | None |
| Step in each mode: land Speed only | Missing. An airborne Step moved the creature at altitude. | Done. Step refuses while flying or burrowed. | `Actions/StepAction.cs` | None |
| Grabbed or immobilized while flying | Partial. Conditions blocked move actions; nothing made the flyer fall. | Done by the end-of-turn rule: it cannot Fly, so it falls when its turn ends. | `Grid/FlightRules.cs` | Guess: a grabber does not hold the flyer up. |
| Burrow action and burrow Speed | Missing | Done. `BurrowAction` digs to any diggable space and can surface at the end. | `Actions/BurrowAction.cs`, `Grid/BurrowRules.cs` | None |
| Burrowed state | Missing | Done. Underground layer at -5 ft with its own occupancy. | `Grid/BattleGrid.cs`, `Grid/BurrowRules.cs` | One depth only. |
| Burrowed creatures untargetable; no reach or reactions with the surface | Missing | Partial. Reach, threat, flanking and movement reactions are blocked (`CombatGeometry` reports a 1000-tile gap; `ReachRules` refuses). | `Utilities/CombatGeometry.cs`, `Utilities/ReachRules.cs` | Ranged and spell targeting still go through line of effect. `CoverHelper.HasLineOfEffectBetween` (lighting agent) and spell targeting (spell chassis agent) should call `BurrowRules.Separates`. |
| Cannot burrow through rock | Missing | Done. `TileData.SolidRock`; water and blocked squares cannot be dug. | `Grid/TileData.cs` | No map generator sets `SolidRock` yet. |
| Tunnelling | Missing | Not built. Burrowers leave no tunnel. | | No current creature has the tunnel ability. |
| Swim with a swim Speed | Done (`SpeedMovementAction` Swim) | Unchanged | `Actions/SpeedMovementAction.cs` | None |
| Swim without a swim Speed, holding breath, sinking | Not modelled. All water is shallow difficult terrain (`SwimHelper`). | Unchanged | `Utilities/SwimHelper.cs` | Deep water does not exist on any map, so Athletics Swim and breath are out of scope until it does. |
| Climb with a climb Speed | Done (`SpeedMovementAction` Climb) | Unchanged | `Actions/SpeedMovementAction.cs` | None |
| Climb with Athletics (no climb Speed) | Missing | Done. `ClimbAction`: both hands free, DC from the face, 5 ft per 20 ft of Speed, 5 ft more on a critical success, a critical failure falls. A climber part way up hangs (held aloft, off-guard) and continues next action. | `Actions/ClimbAction.cs`, `Grid/ClimbRules.cs` | Host has no button for it yet. Medium creatures only (width 1). |
| Leap, Long Jump, High Jump | Done (`JumpAction`) | Fixed an occupancy leak: the jump set altitude without the grid, leaving the creature registered on the ground at its start square. | `Actions/JumpAction.cs` | None |
| Squeezing in other layers | Partial | `UpdateSqueezed` now skips burrowed creatures as well as flyers. | `Grid/MovementRules.cs` | None |
| Pathfinding per mode | Partial. Fly ignored terrain and cliffs at the current altitude only. | Done. `PathfindingRequest.LayerAltitudeFeet` picks the layer; Burrow mode digs at cost 1 under any diggable square. | `Grid/Pathfinder.cs`, `Grid/PathfindingRequest.cs` | None |
| AI movement in 3D | Partial. `ProjectedState` measured altitude, but flyers walked because `FlyAction` was never set. | Done. Flyers get a `FlyAction`, a Fly path map, and an altitude per turn: a melee flyer meets its nearest enemy at that enemy's altitude; a ranged flyer or caster rises one layer above the longest grounded melee reach (10 to 30 ft). An airborne AI with a spare action hovers instead of falling. | `AI/Planning/AIMovementPlanner.cs`, `AI/Planning/ProjectedState.cs`, `AI/AITurnExecutor.cs`, `AI/AIContext.cs` | AI does not burrow or climb with Athletics. A bundled zero-cost move still walks. |
| Snapshot (AI projected state, saves) | `ProjectedState.Altitude` copied, never changed by a planned move | A planned Fly sets the projected altitude. | `AI/Planning/ProjectedState.cs` | Freeplay saves do not store altitude; encounters start grounded. |

## Host (Ungilded)

The move command has a layer. A grounded actor starts on the walk; R raises and F lowers the layer through burrow (-5 ft), walk, and each 5-ft altitude up to what one Fly can climb (cap 100 ft). An airborne actor starts at its own altitude and can pick 0 to land. A burrowed actor picks underground or surface. The pill shows the layer ("Fly 10 ft", "Burrow", "Ground") and the hint row shows the keys; the hover line shows "Fly 10 ft" on a band square.

`UnitVisual3D` has a `%Lift` node (`AltitudeLift`) that carries the sprite, HP bar, plate, crystal, glow, pick area and Dying badge. A flyer rises 0.2 m per foot; the blob shadow stays on the ground and shrinks and fades with height, and `%DropLine` joins it to the body. A burrowed unit sinks 90% of its body height under the ground, so the sprite's see-through outline shows it, and its shadow turns earth brown. The presenter moves the lift with each Fly or Burrow step; between moves the token follows the rules altitude.

## Requests for other owners

- Spell chassis: call `AreaAltitudeRules.Includes(creature, area, originAltitudeFeet)` when collecting area targets, `MovementSpeedGrants.Grant/Revoke` for Fly, Elemental Motion and the wing spells, `FlightRules.HoldAloft/ReleaseAloft` for Levitate, and `FlightRules.CheckFlightLost` when a flight effect ends or Earthbind lands.
- Lighting (LOS): make `CoverHelper.HasLineOfEffectBetween` return false when `BurrowRules.Separates(a, b)`.

## Follow-up batch (2026-10-26)

Tests are in `Pf2e.Core.Tests/Rules/MovementFollowUp/` and `ungilded/tests/Ungilded.HostTests/MovementClimbHostTests.cs`.

| Gap | Now | Files |
|---|---|---|
| Altitude not saved | `GridLayerSnapshot` captures space, altitude (burrowed is negative), Fly used this turn, a climb in progress and rides, keyed by a host key. To save altitude with a character instead, add `public int AltitudeFeet;` to `CharacterLiveState` (persistence agent). | `Grid/GridLayerSnapshot.cs` |
| AI does not burrow | An AI with a burrow Speed at least its land Speed, or one already underground, plans and moves by Burrow and surfaces on its goal. | `AI/Planning/AIMovementPlanner.cs`, `AIContext.BurrowAction`, `AITurnExecutor.ExecuteBurrow`, `ProjectedState` |
| Flyers pay ground terrain | AI stride waypoints used a land search for flyers; they now use the Fly search. A Fly pays only zone terrain whose height reaches its altitude (`TerrainMovementRules.AirExtraCost`). | `AIMovementPlanner.ComputeStrideWaypoints`, `Grid/Pathfinder.cs` |
| No Climb button | A climbable face top is a `MoveKind.Climb` option in the walk bands; a hanging climber's only option is the top. | `MovementPlanner`, `MovePlan`, `LayeredMovementActions`, `PlayerActionExecutor.Layers`, one arm in `PlayerTurnController.Run` |
| Tunnels | `TunnelRules.Kinds` lists the bestiary burrowers that dig rock or leave tunnels (Tunneler: usually; Rock Tunneler: usually not; shuln: always). A Burrow by one marks `TileData.Tunnel`; any burrower can pass tunnel squares, rock included. | `Grid/TunnelRules.cs`, `Actions/BurrowAction.cs` |
| Riding | `MountAction` mounts and dismounts. The rider stands in the mount's space, follows its moves, reaches from every square of it, takes -2 circumstance to Reflex, and cannot Stride, Step, Fly, Burrow or Climb. A mount knocked prone throws the rider prone next to it; a falling mount gives the rider the same fall. Marvelous Mount is rideable. | `Mounted/MountedRules.cs`, `Mounted/MountAction.cs`, `Utilities/ReachRules.cs`, `Actions/MoveLegality.cs` |
| Lotus Walk, Burrow Ward | Lotus Walk uses the Water Walk cost path. Burrow Ward squares cannot be dug (`BurrowRules.CanDig`, `IsWarded`). | `Utilities/TerrainMovementRules.cs`, `Grid/BurrowRules.cs` |
| Natural terrain | `TileData.NaturalTerrain` (plant terrain counts). `TerrainMovementRules.AddEffect` adds a terrain effect; the built-in one reads `Focus2Queries.IgnoresNaturalDifficultTerrain`. | `Grid/TileData.cs`, `Utilities/TerrainMovementRules.cs` |

Still open: the rider and mount do not share the multiple attack penalty (needs an event on `CombatState.IncrementAttackCount`); flanking and area targeting use the rider's own square; a mount with its own initiative entry keeps it; creatures without a burrow Speed cannot walk through tunnels; Lotus Walk lily pads do not carry other creatures; no map generator sets `NaturalTerrain` or `SolidRock`.
