# Gemellion rulings

Status: the user ruled on M2, M5, T1 and E4 on 2026-11-29. The other rows are the orchestrator's answers, drawn from the two principles below, and the user can change any of them before Wave 1A starts. The design doc (`../../designs/gemellion.md`) leaves these rules open. This file is the law for every worker, and the contracts freeze against it.

Two principles settle most rows:

- **Runs.** A run is one seat's turns in a row, from the moment play passes to it until play passes back. A seat with no Extra turns has runs of one turn. Every count that says "turns" (Cooldown, Lasts, Stone, Lock, Fuse, Hex, Daze) ticks once, at the end of its owner's run, and never at the end of the run it was applied in. Extra turns inside a run tick nothing (user ruling T1).
- **Scoring.** A cascade scores for the seat whose action started it, and only on that seat's own board. Everything else scores for nobody: enemy skills, Fuse blasts, thaws, and every wave they cause.

## Runs and counts

| Id | Question | Ruling |
|---|---|---|
| T1 | Do counts tick on Extra turns? | No. They tick when play passes to the other player. A run of Extra turns is one tick. (User, 2026-11-29.) |
| T2 | What still counts per turn? | One action per turn, one Extra turn granted per turn, one Surge per turn, the 300-turn safety stop, and the turn counts the sims report. |

## Matching and cascades

| Id | Question | Ruling |
|---|---|---|
| M1 | What is a match? | A straight line of 3 or more gems of one colour. Its size is the line's length. |
| M2 | L, T and cross shapes | Lines of one colour that share a gem clear together and each gem scores once. The size for Extra turn and Surge is the longest line, so an L of five gems is not a 5-match. (User, 2026-11-29.) |
| M3 | Legal swap | Two orthogonally adjacent cells, and the swap must make a match. |
| M4 | Waves | Wave 1 is the matches right after the swap. Each fall and refill that makes new matches is the next wave. After a skill, the first matches that form are wave 1. |
| M5 | Extra turn from cascades | A line of 4 or more in any wave of your own action gives the Extra turn. (User, 2026-11-29.) |
| M6 | Several Extra turn sources | A turn grants at most one Extra turn. |
| M7 | Surge | A line of 5 or more in any wave, or a cascade that reaches wave 3, on your own board in your own turn, from a swap or your own skill. Once per turn. |
| M8 | Design rule 9 | A passive that grants an Extra turn can't fire on the turn right after a turn in which it fired. |
| M9 | Reshuffle | Checked at the start of each turn, Extra turns included, for the active seat's board. If no swap is legal, the gems without marks trade places (seeded) until a swap is legal and no match stands. Marked cells stay where they are. |
| M10 | Safety stop | A duel that reaches 300 turns ends as a draw. The sims flag any duel past 80. |

## Marks

| Id | Question | Ruling |
|---|---|---|
| K1 | Whose turns does a mark count? | The owner of the board it sits on. Stone 3, Lock 2 and Fuse 3 count down at the end of that seat's runs. |
| K2 | Gravity | Every cell's content falls: gems, Stones, and gems carrying a Lock or Fuse. |
| K3 | What is under a Stone? | The gem it covered. A crack or a thaw turns it back into that gem. No random draw. |
| K4 | When does a Stone crack? | When a match in any wave, on that board, includes a cell orthogonally next to it. The cracked gem can match from the next wave on. |
| K5 | Lock | The gem can't be picked as either half of a swap. It matches and falls as usual. |
| K6 | Fuse | It sits on a gem that keeps its colour, swaps, falls and matches. Matching that gem defuses it. The Fuse art must show the gem's colour, as the Lock's does. |
| K7 | Fuse blast | At 0 it deals 6 damage to the board's owner (Guard first), removes its own gem, and Shatters the four orthogonal neighbours. A Fuse shattered this way is removed without a blast. |
| K8 | Several Fuses at 0 | They blast in reading order: top row first, left to right. |
| K9 | Convert onto a marked cell | A cell holds one mark. Convert to Stone, Lock or Fuse replaces the mark that is there. Convert to Skull changes a gem's colour and leaves its Lock or Fuse; it does nothing to a Stone. |
| K10 | Harvest and Shatter on marked cells | They remove whatever is in the cell. A Stone gives nothing. A Locked or Fused gem gives its mana to a Harvest. No blast. |
| K11 | Matches made by a thaw or a blast | They clear as a cascade that scores for nobody and gives no Extra turn and no Surge. |

## Economy and statuses

| Id | Question | Ruling |
|---|---|---|
| E1 | Mana per gem | 1, or 2 for an affinity colour. Mana over the cap (20, or 30 for affinity) is lost. |
| E2 | Skulls | They match like a colour, give no mana, and deal 1 damage each to the scorer's opponent. |
| E3 | Damage and Guard | Guard absorbs all damage first: skull matches, Strike, Fuse blasts. |
| E4 | Guard stacking | Guard has no time limit and does not stack. A new Guard replaces the old one if it is larger. (User, 2026-11-29.) |
| E5 | Cooldown N | The skill can't be cast for the rest of the run it was cast in, or during your next N runs. Cast in run R with Cooldown 2: blocked in R+1 and R+2, open in R+3. |
| E6 | Lasts N on yourself | Riposte, Lasts 3: it covers the enemy's next three runs unless it is used first. |
| E7 | Daze | The dazed seat can't cast during its next run, Extra turns included. Passives still fire. |
| E8 | Ward | One Ward at most, no time limit. It is used up by the first enemy skill it blocks. |
| E9 | What can be blocked or reflected? | A skill with any step aimed at the enemy or the enemy board. Passives and Fuse blasts are not skills. |
| E10 | A blocked or reflected skill | The caster still pays and starts the cooldown. Ward: nothing else happens. Riposte: the steps aimed at the enemy hit the caster and the caster's board at the same cells, steps aimed at the caster resolve as usual, and riders read the caster's mana. A reflected skill can't be blocked or reflected again. |
| E11 | Ward and Riposte both up | Ward is used first. |
| E12 | Harvest | Each gem gives mana as in a match, and each skull deals 1 damage. The removal is not a match, so it gives no Extra turn or Surge. The cascade after it does, counted from wave 1. |
| E13 | Per N held | Round down, after paying. |
| E14 | Extra Stones from Wall | They continue up the column from the Pattern. |
| E15 | Pattern at the edge | Cells off the board are dropped. Nothing wraps. |
| E16 | Mason's Surge | Every Stone on the enemy board goes back to 3. |
| E17 | Winning | Checked after every damage event. The duel ends at once. |
| E18 | First player | Chosen by the duel seed. The second player starts with 4 mana in each affinity colour. |

## Refill

| Id | Question | Ruling |
|---|---|---|
| N1 | Next-gem row | Each column has its own seeded stream. The row shows each column's next gem, and both players see both rows. |
| N2 | Gem mix | Red, blue, green and yellow 22% each, skull 12%. A placeholder in `data/rules.json` for the sims to tune. |
| N3 | Starting boards | No standing match and at least one legal swap. |

## Readings fixed in task 0C

The stubs and golden tests needed these answers. They follow from the rows above, and the golden tests pin them.

| Id | Question | Ruling |
|---|---|---|
| E13a | Does mana a skill gains count toward its own riders? | No. Riders read the caster's mana right after paying. Quarry's Harvest does not help its own "Hold 15 green". |
| M6a | Which source does the Extra turn report? | The first one to fire in that turn. |
| M8a | Which passives does M8 bind? | Only a passive with an Extra turn step. Mason's can fire on turns in a row. When M8 stops a passive, no Surge is shown for that turn. |
| E7a | A Daze reflected onto its caster | It lands in the caster's own run, so it lasts the rest of that run and all of the next. |
| E10a | A reflected skill with a whole-board area | It reads the caster's own board. A reflected Rubble shatters the caster's own Stones and strikes the caster for each. |
| M10a | The 300-turn stop | When turn 300 ends, the active seat's run ends there too, even if that turn earned an Extra turn. Its end-of-run ticks resolve, and then the duel is a draw. |
| E17a | The board after a lethal wave | The matched cells are gone and nothing falls. The duel is over. |
| T1a | A count that is reset | It does not tick at the end of the run it was reset in. |
| N4 | Refill order in one column | The shown gem is drawn first and lands lowest. |

## Readings fixed after review 0R

| Id | Question | Ruling |
|---|---|---|
| P1 | Mason's Pattern, "a column of 3 from the bottom" | The player picks any cell. The Pattern is that cell and the two cells above it. Cells above the top edge are dropped (E15), and extra Stones continue upward (E14). (User, 2026-11-29.) |
| K7a | Order of the end-of-run mark ticks | Two passes. Every mark counts down first, in reading order, and a Stone or Lock at 0 expires. Then each Fuse at 0 blasts, in reading order, skipping any Fuse an earlier blast removed. |
| E1a | A mana gain at the cap | A gain of nothing emits no event. A gain that the cap cuts emits one event with the amount kept, which may be 0, and the amount lost. |
| R1 | A rider that adds turns to a step | The class file must write `turns` on that step. The class loader refuses a file where a rider adds turns to a step without them. |
| C1 | The cause on `surge`, `passive` and `extra_turn` events | The cause of the action that set them off: `swap` or the skill id. |
| X1 | Casting an Extra turn skill twice in a run (design rule 12) | A skill with an Extra turn step can be cast once per run, whether or not that cast earned the Extra turn. It opens again when the seat's next run starts, unless its cooldown still holds it. Extra turns from a 4+ match are not limited. (User, 2026-11-30.) |
| E6a | Casting a status that is already up | The new one replaces the old. A second Riposte goes back to its full count, and a second Daze replaces the first. |
| M9a | A reshuffle that can find no playable arrangement | The board stays as it is, with no error, and the seat plays on. It may cast. If it can neither swap nor cast, its only option is to pass. A pass is a turn: it earns nothing, and the run ends as usual, so Stones thaw and Locks expire. |

## Waiting for later classes

- Fog: who sees through it. Decided with the Seer.
- Plant's extra Fuses, Short Fuse and Hex details. Decided with the Sapper and Thief wave, from these principles.
