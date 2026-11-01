# Area templates

Every area in Pf2e.Core and Ungilded comes from one geometry: `F:\dev\Pf2e.Core\Pf2e.Core\Utilities\AreaTemplates.cs`. `AreaCalculator` delegates to it, and spells, zones, auras, AI planning, the host preview and the host cast all call `AreaCalculator.GetAreaTiles` or the shape methods behind it.

Sources:

- Player Core p. 428, "Areas" (Archives of Nethys: Area https://2e.aonprd.com/Rules.aspx?ID=2384, Burst ID=2385, Cone ID=2386, Emanation ID=2387, Line ID=2388). Areas are measured like movement: diagonals alternate 5 and 10 feet. A creature is in an area when any square of its space is in it.
- The Player Core area diagram, supplied by the user: `ungilded/engineering/area-templates-reference.png`. Every template on it is an exact square-set test in `Pf2e.Core.Tests/Rules/Areas/AreaSheetTests.cs`.

Other Core tests: `Pf2e.Core.Tests/Rules/Areas/AreaTemplateTests.cs` (Large casters and targets, range, walls, AI). Host tests: `ungilded/tests/Ungilded.HostTests/AreaAimHostTests.cs`. Capture: `combat_smoke_spike` with `UNGILDED_SMOKE_AREA_TEMPLATES=1`.

## Coordinates

Square (x, y) spans x..x+1 and y..y+1 in grid units, world (x, z = y) on the board.

- A corner is a grid intersection. Corner (x, y) is the minimum corner of square (x, y). Every API that takes a burst origin takes this corner as a `Vector2Int`. A host that picks a square without a pointer position aims at that square's minimum corner.
- A cone or line has an exact aim, `AreaAim`: an origin point on the boundary of the caster's space (a corner, or the midpoint of a square's edge) and a target point. `AreaTargetResult.Aim`, `SpellZonePlacement.Aim`, `AIActionNode.AreaAim` and `AreaPlacement.Aim` carry it. Without one, the aim is the centre of the target square.

## Burst

RAW: "A burst effect issues forth in all directions from a single corner of a square within the range of the effect, spreading in all directions to a specified radius."

Engine: `AreaTemplates.Burst(corner, radius)`. A square is in the burst when the movement from the corner to the square's far side is within the radius (the square next to the corner is 5 feet away). All match the sheet.

| Size | Squares | Rows |
|---|---|---|
| 5 ft | 4 | 2, 2 |
| 10 ft | 12 | 2, 4, 4, 2 |
| 15 ft | 24 | 2, 4, 6, 6, 4, 2 |
| 20 ft | 44 | 2, 6, 6, 8, 8, 6, 6, 2 |
| 30 ft | 96 | 2, 6, 8, 10, 10, 12, 12, 10, 10, 8, 6, 2 |

Range to the origin: `AreaTemplates.DistanceToCorner`, the distance from the caster's space to the nearest square that touches the corner. `ReachSpellRules.IsWithinRange` and `SpellRelayRules.IsWithinRange` use it when the cast's area is a burst.

Line of effect: the caster's space needs line of effect to an open square on the board that touches the corner (`AreaLineOfEffect.CanPlaceCorner`). The burst reaches a square when an open square touching the corner is that square or has line of effect to it (`AreaLineOfEffect.FromCorner`). A corner on the face of a wall therefore reaches only the open side.

A pull "toward the centre" of a burst (Antlion Trap, area-origin pulls) ends on the square touching the corner nearest the creature (`AreaTemplates.NearestCornerSquare`).

Tests: `A5FootBurstIsTheFourSquaresAroundItsCorner`, `A10FootBurstIsFourByFourLessItsCorners`, `A15FootBurstHasRowsOfTwoFourSixSixFourTwo`, `A20FootBurstIsTheFireballTemplate`, `SheetBurst30FeetIs96SquaresInRowsOf2To12`, `ABurstIsMeasuredFromItsCornerNotASquareCentre`, `RangeToABurstCornerIsMeasuredToTheNearestSquareItTouches`, `ABurstCornerOnAWallFaceReachesOnlyTheOpenSide`, `ALargeCreatureIsInABurstWhenOneOfItsSquaresIs`.

## Emanation

RAW: "An emanation issues forth from each side of your space, extending out to a specified number of feet in all directions." The creature at the centre is affected or not as the effect says, else as its creator chooses.

Engine: `AreaTemplates.Emanation(anchor, width, radius, excludeSpace)`: each square whose distance to the space is within the radius. `AreaDefinition.ExcludeCaster` leaves the space out. All four match the sheet.

| Space | Size | Squares (space included) |
|---|---|---|
| Medium | 5 ft | 9 |
| Medium | 10 ft | 21 |
| Large | 5 ft | 16 |
| Large | 10 ft | 32 |

Tests: `AMediumCreatures5FootEmanationIsTheEightSquaresAroundIt`, `AMediumCreatures10FootEmanationIsFiveByFiveLessCorners`, `ALargeCreaturesEmanationGrowsFromEverySideOfItsSpace`.

## Cone

RAW: "A cone shoots out from you in a quarter circle on the grid. When you aim a cone, the first square of that cone must share an edge with your space if you're aiming orthogonally, or it must touch a corner of your space if you're aiming diagonally. If you're Large or larger, the first square can run along the edge of any square of your space. You can't aim a cone so that it overlaps your space."

Engine: `AreaTemplates.ConeFrom(origin point, direction, length)` in one of eight directions.

- Diagonal: the origin is a corner of the space and the cone is the quarter of a burst from it. 15 ft is 6 squares (rows 3, 2, 1), 30 ft is 24, 60 ft is 96. The sheet shows two 15-foot placements: past the outer corner, and from a corner along the caster's side (first square beside the caster). Both are legal (`AreaTemplates.ConeAims` lists every corner whose quarter does not overlap the space).
- Orthogonal from an edge midpoint: the 90-degree wedge centred on the first square's column. 15 ft is rows 1, 3, 3 (the sheet's 15-foot cone).
- Orthogonal from a corner: the squares of the burst from that corner inside the 90-degree wedge. 30 ft is rows 2, 4, 6, 8, 6, 2 (28 squares) and 60 ft is rows 2, 4, ..., 16, 14, 10, 6, 2 (104 squares), as on the sheet.

Default aim (`AreaTemplates.DefaultConeAim`, used for a square or a pointer point): `AreaTemplates.Aim` sets the direction and first square (a square next to the space is itself the first square; a farther one sets the direction from the space's centre, snapped to eight). A diagonal cone starts at the outer corner. An orthogonal cone starts on the edge between the space and the first square: at its midpoint for an odd number of squares, else at the corner nearer the aim point.

Tests: `SheetCone15FootOrthogonal`, `SheetCone15FootDiagonalPastTheCorner`, `SheetCone15FootDiagonalBesideTheCaster`, `SheetCone30FootOrthogonal`, `SheetCone30FootDiagonal`, `SheetCone60FootOrthogonal`, `SheetCone60FootDiagonal`, `A15FootStraightConeIsRowsOfOneThreeThree`, `A30FootConeCovers28SquaresStraightAnd24Diagonally`, `ALargeCastersStraightConeStartsAlongTheSideSquareItIsAimedFrom`, `ALargeCastersDiagonalConeStartsPastTheCornerOfItsSpace`, `ACasterNeverAimsAConeOverItsOwnSpace`.

## Line

RAW: "A line shoots forth from you, following a straight path in a direction of your choosing. The line affects each creature whose space it overlaps. Unless a line effect says otherwise, it is 5 feet wide." User ruling (2026-10-27): lines aim in any direction, and the covered squares are calculated from the aim.

Engine: `AreaTemplates.Line(AreaAim, length, width, space)`. Along the axis the line moves farther on, each column takes the square the centre line crosses at that column's centre. The length is the movement along those squares: the first square is 5 feet, each next square 5 feet, and each sideways step is a diagonal (5 and 10 feet alternating). A 30-foot line is 6 squares straight, 6 at one square across per three along (rows 3, 3), 5 at one across per two along (2, 2, 1) and 4 diagonally. A 60-foot line is 12, 11 (3, 3, 3, 2), 10 (2, 2, 2, 2, 2) and 8. Those are the sheet's lines, drawn from a corner origin. A wider line adds squares across its centre line (a 10-foot line is 2 squares across). Squares of the caster's space are never in the line.

Default aim (`AreaTemplates.DefaultLineAim`): the line starts where the ray from the space's centre to the aim point leaves the space, snapped to the nearest corner or edge midpoint, and runs toward the point.

Tests: `SheetLines30Feet`, `SheetLines60Feet`, `ALineAimsInAnyDirection`, `ALargeCastersLineStartsOnTheEdgeItLeaves`, `A30FootLineIsSixSquaresStraightAndFourDiagonally`, `ALargeCastersLineStartsFromTheSideSquareInLineWithTheTarget`, `A10FootWideLineIsTwoSquaresAcross`, host `ALineFollowsThePointersExactPoint`.

## Other shapes

- Cube (`AreaType.Cube`, Spout and the 5-foot cube spells): a square of side N whose north-west square is the origin. Not a Player Core area type, and not on the sheet; kept as it was.
- Chosen squares (`AreaType.Squares`, Grease): `ContiguousSquares`, unchanged.
- Walls: `SpellWallPlacement` edges and squares, unchanged. Range to a wall square is square distance.
- Zones (`SpellZoneFootprint`), auras (cast-point auras are bursts, anchored auras are emanations) and moving zones use the same templates. A zone cone or line keeps the cast's exact aim while its anchor stays where it cast from, and keeps the anchor's width (`SpellZonePlacement.AnchorWidth` when no anchor creature is set). Gust of Wind pushes along the aim's direction.
- Splash (bombs, Dive and Breach): "within 5 feet of the target", an emanation from the target's square. Not a burst.

## AI

`AIAreaTargeting` searches:

- burst corners near each foe's squares (`BurstCorners`: the square's own minimum corner first, then the other corners within 2 squares whose burst still covers it, in range and placeable);
- every cone origin and direction (`AreaTemplates.ConeAims`);
- lines from every corner and edge midpoint of the caster's space toward the centre of each foe square, the point between each pair of foe squares, and the eight grid directions (`AIAreaTargeting.ExactAims`).

A cone or line placement carries its `AreaAim`, and `AITurnExecutor` places the area with it. Zone lines also aim at every creature square. Vitality and void cones and Directed Channel search `ConeAims`.

## Host

- Burst aim: `GridInput3D.CornerHovered` reports the intersection nearest the pointer's ground point. `PlayerTurnController.AimFor` aims at that corner when it touches the hovered square and is legal, else at the square's first legal corner. A dot marks the corner (`GridOverlay3D.SetAimCorner`), and the preview is Core's template for that corner. Highlights show every square that touches a legal corner.
- Cone and line aim: `GridInput3D.PointHovered` reports the pointer's ground point. A cone or line aims at that exact point (`PlayerTurnController.PointFor`); the preview, the forecast and the cast use the same `AreaAim`. A line follows the pointer in any direction. A cone's direction snaps to eight, and for an even length the pointer's side of the first square picks the corner it starts from.
- Spell Protection Array keeps its square pick: the picked square is the north-west square of the circle, and the burst starts at its south-east corner.
- A readied burst picks a square from the destination picker and aims at its minimum corner. A readied cone or line aims at the centre of the picked square.
- No keyboard or gamepad aim exists.

## Readings and guesses

- The sheet draws the 15-foot orthogonal cone from an edge midpoint and the 30-foot and 60-foot ones from a corner. The engine's default follows that by length (odd from the midpoint, even from a corner). Both origins are legal for any length; the AI searches both.
- The sheet draws its lines from a corner. The default host and AI origin is the corner or edge midpoint where the aim leaves the caster's space.
- A Large creature's default diagonal cone starts at an outer corner. The other corners along its sides are in `ConeAims` for the AI; the host does not offer them.
- A burst's vertical reach on terrain uses the nearest of the four squares touching the corner as its ground height.
