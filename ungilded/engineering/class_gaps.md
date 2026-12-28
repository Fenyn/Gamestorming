# Class gaps

Started 2026-12-28. Covers all 18 playable heroes, levels 1 to 10. Monsters and balance are out of scope.

Rules text: the Foundry pf2e packs, newer copy (`G:\ug_orc\part3\repo\packs\pf2e`), ORC entries only.

- Evidence: C = read in the code. I = inferred, not yet confirmed in play.
- Kind: 1 = the rule is missing, simplified or different. 2 = the game picks something the rules give to the player.
- Size: S = under an hour of work. M = a new action or prompt with tests. L = a new subsystem.
- Status: open, fixed, or left (with the reason in the last section).

The first count is from the start of the work. "Works" is the number of printed features, actions and offered feats that match the text. It is a count by reading, so treat it as close and not exact.

## Counts

| Hero | Class | Works | Kind 1 | Kind 2 |
|---|---|---|---|---|
| Aldric (player) | Fighter | 16 | 2 | 0 |
| Elara | Rogue | 17 | 4 | 1 |
| Fenwick | Wizard | 15 | 0 | 0 |
| Tharr | Cleric | 14 | 2 | 0 |
| Arkus | Barbarian | 13 | 1 | 0 |
| Flick | Sorcerer | 14 | 0 | 0 |
| Sera | Magus | 9 | 2 | 3 |
| Hilde | Summoner | 10 | 5 | 6 |
| Vasska | Psychic | 6 | 7 | 2 |
| Sir Garran | Champion | 8 | 5 | 1 |
| Spore | Witch | 6 | 3 | 1 |
| Josen | Monk | 7 | 3 | 1 |
| Thistle | Ranger | 8 | 4 | 0 |
| Grub | Druid | 8 | 2 | 1 |
| Oskar | Oracle | 7 | 3 | 1 |
| Hazel | Thaumaturge | 6 | 6 | 2 |
| Wynn | Bard | 8 | 3 | 0 |
| Raven | Swashbuckler | 7 | 5 | 1 |

## Starters

| Class | Feature | Level | Text | Code today | Missing choice | Size | Ev. | Status |
|---|---|---|---|---|---|---|---|---|
| Fighter | Battlefield Surveyor, Weapon Specialization (7) | 7 | Master Perception, +2 initiative, bonus damage by rank | Nothing after level 5 | | S | C | fixed |
| Fighter | Battle Hardened, Combat Flexibility (9) | 9 | Master Fortitude, success becomes critical. One extra fighter feat each day | Nothing | Daily feat | S / L | C | fixed |
| Rogue | Weapon Specialization, Evasive Reflexes, Perception Mastery (7) | 7 | Bonus damage, master Reflex, success becomes critical, master Perception | Nothing after level 5 | | S | C | fixed |
| Rogue | Rogue Resilience (9) | 9 | Expert Fortitude, success becomes critical | Nothing | | S | C | fixed |
| Rogue | Debilitating Strike (9) | 9 | On a hit against an off-guard foe, pick a debilitation | Core has it, no hero gets it | Which debilitation | M | C | fixed |
| Cleric | Perception Expertise (5), Resolute Faith (9) | 5, 9 | Expert Perception. Master Will, success becomes critical | Nothing | | S | C | fixed |
| Barbarian | Raging Resistance (9) | 9 | Resist damage by instinct while raging | Not granted | | S | I | fixed |

## Magus and Summoner

| Class | Feature | Level | Text | Code today | Missing choice | Size | Ev. | Status |
|---|---|---|---|---|---|---|---|---|
| Magus | Spellstrike (1) | 1 | Any spell of 1 or 2 actions with a spell attack or a save | Always Ignition | Which spell | L | C | fixed |
| Magus | Dimensional Assault (1) | 1 | You choose where you land | Nearest square | Square | M | C | fixed |
| Magus | Arcane Cascade (1) | 1 | Damage type from the last spell | Asked after the action is spent | Back out | S | C | fixed |
| Magus | Studious Spells (7) | 7 | After a studious spell, enter Arcane Cascade as a free action. Two spells join the spellbook | Nothing | | M | C | fixed |
| Magus | Spellstrike hover text | 1 | Names the spell | Says Ignition | | S | C | fixed |
| Summoner | Act Together (1) | 1 | 1 to 3 actions. One side uses 1 action, the other up to 3, each at its own target | 2 actions, Electric Arc plus a Strike at the same foe | Both actions, both targets | L | C | fixed |
| Summoner | Eidolon movement (1) | 1 | Stride where you like | Walks at the chosen foe | Square | M | C | fixed |
| Summoner | Eidolon skill actions (1) | 1 | Shove, Trip, Grapple, Demoralize and the rest | Not offered | Action, target | M | C | fixed |
| Summoner | Manifest Eidolon (1) | 1 | Also sends a present eidolon away | Blocked while present | | S | C | fixed |
| Summoner | Manifest square (1) | 1 | An open space you choose | First free square | Square | S | C | fixed |
| Summoner | Shared runes (1) | 1 | The eidolon's attacks use the runes of your weapon or handwraps, and your armor runes | None | | M | C | fixed |
| Summoner | Evolution Surge (1) | 1 | Pick a benefit | Always +20 feet Speed | Benefit | M | C | fixed |
| Summoner | Beast's Charge (1) | 1 | You choose where the charge ends | Picks the square | Square | M | C | fixed |

## Other classes

| Class | Feature | Level | Text | Code today | Missing choice | Size | Ev. | Status |
|---|---|---|---|---|---|---|---|---|
| Psychic | Unleash Psyche (1) | 1 | Afterward Stupefied 1 for 2 rounds. Not usable while stupefied | Stupefied 2, no check | | S | C | fixed |
| Psychic | Amped Daze (1) | 1 | Amp is a choice when you cast Daze | Separate action, always amped | | S | C | fixed |
| Psychic | Amped Daze rider (1) | 1 | Weakness to mental and a Will penalty on a failure | Damage only | | M | C | fixed |
| Psychic | Clarity of Focus (5) | 5 | A third Focus Point | Two points | | S | C | fixed |
| Psychic | Amped Message (1) | 1 | An ally moves as a reaction | Missing | Ally, square | M | C | fixed |
| Psychic | Shatter Mind (6), Contagious Idea (10) | 6, 10 | Two more psi cantrips | Missing | Target | L | C | fixed |
| Psychic | Subconscious mind action | 1 | One psyche action | Missing | | M | C | fixed |
| Champion | Lay on Hands (1) | 1 | Damages undead. AC bonus only for others | Heals only. You get the AC too | Target kind | M | C | fixed |
| Champion | Shields of the Spirit (1) | 1 | Alternative devotion spell | Not offered | Build choice | M | C | fixed |
| Champion | Retributive Strike (1) | 1 | Protect an ally within 15 feet of you | Adjacent allies only | | M | C | fixed |
| Champion | Blessing of the Devoted (3) | 3 | Armament, shield or swiftness | Missing | Which blessing | M | C | fixed |
| Champion | Sacred Body (9) | 9 | Fortitude success becomes critical | Rank only | | S | C | fixed |
| Witch | Familiar (1) | 1 | You have one | None | | L | C | fixed |
| Witch | Patron's familiar ability (1) | 1 | Icy ground near the familiar when you hex | None | | L | C | fixed |
| Witch | Basic Lesson (2) | 2 | Pick a lesson | Always Life | Lesson | M | C | fixed |
| Monk | Flurry of Blows (1) | 1 | Two Strikes, same or different targets | Both at one target | Second target | M | C | fixed |
| Monk | Flurry damage (1) | 1 | Two hits on one target combine for resistances | Separate | | M | C | fixed |
| Monk | Incredible Movement (3) | 3 | +10 feet, +15 at 7 | Missing | | S | I | fixed |
| Monk | Path to Perfection (7), Metal Strikes (9) | 7, 9 | Will success becomes critical. Strikes count as cold iron and silver | Rank only, none | | S | C | fixed |
| Ranger | Hunt Prey (1) | 1 | No penalty in the second range increment | Missing | | S | C | fixed |
| Ranger | Hunter's Aim (2), Deadly Aim (8) | 2, 8 | Ignores concealed. Flourish trait | Missing | | S | C | fixed |
| Ranger | Nature's Edge (9) | 9 | Foes in difficult terrain are off-guard to you | Missing | | M | C | fixed |
| Ranger | Natural Reflexes, Weapon Specialization (7) | 7 | Reflex success becomes critical | Rank only | | S | C | fixed |
| Druid | Cornucopia (1) | 1 | 2 actions to make food, creatures eat it with Interact | 3 actions, one heal | Who eats | M | C | fixed |
| Druid | Leshy Familiar (1) | 1 | You have one | None | | L | C | fixed |
| Oracle | Oracular Warning (1) | 1 | Your choice, before initiative | Always used | Use or not | S | C | fixed |
| Oracle | Battle spells (1) | 1 | Four granted spells | Not in the repertoire | | M | C | fixed |
| Oracle | Signature spells (3) | 3 | One spell for each rank | Missing | | S | C | fixed |
| Thaumaturge | Exploit Vulnerability (1) | 1 | Mortal weakness or personal antithesis. A critical failure makes you off-guard | Antithesis only, no penalty | Which weakness | M | C | fixed |
| Thaumaturge | Chalice (1) | 1 | Sip for temporary HP, or drain | Drain only | Sip or drain | S | C | fixed |
| Thaumaturge | Root to Life (1) | 1 | 1 or 2 actions | 1 action | | S | C | fixed |
| Thaumaturge | Second Implement (5), Adept (7), Intensify (9) | 5, 7, 9 | New implement benefits | Missing | | L | C | fixed |
| Bard | Counter Performance (1) | 1 | Reaction composition | Missing | | L | C | fixed |
| Bard | Signature spells (3) | 3 | One spell for each rank | Missing | | S | C | fixed |
| Bard | Performer's Heart (9) | 9 | Will success becomes critical | Rank only | | S | C | fixed |
| Swashbuckler | Panache Speed (1), Vivacious Speed (3) | 1, 3 | +5 feet, +10 at 3, +15 at 7. Half without panache from 3 | Always +5 | | S | C | fixed |
| Swashbuckler | Opportune Riposte (3) | 3 | Reaction: Strike or Disarm on a foe's critical miss | Missing | Strike or Disarm | M | C | fixed |
| Swashbuckler | Confident Evasion (7), Exemplary Finisher (9) | 7, 9 | Reflex success becomes critical. Style effect | Missing | | S | C | fixed |
| Swashbuckler | Confident Finisher (1) | 1 | Damage type of the weapon | Always piercing on a miss | | S | C | fixed |

## Found while fixing

These were not in the first list. All of them are fixed and apply from level 1 unless a level is given.

| Class | What was wrong | Now |
|---|---|---|
| 14 of the 18 | Class DC, attack, armor or save ranks started 1 to 2 steps low | The ranks the class prints |
| Several martial classes | No critical specialization | The class gives it at its printed level |
| Swashbuckler | Tumble Through gave no panache | It gives panache |
| Oracle, Psychic, Sorcerer | The class picked the signature spells | The player picks them |
| Oracle, Psychic, Witch | Granted spells were missing from the repertoire | Granted |
| Bard | Focus pool of 1 | 2 |
| All | A readied Strike could stop the fight with an error | Fixed |
| Witch, Druid, Thaumaturge, Wizard | No familiar on the board | A familiar with chosen abilities |
| All | Demoralize took -4 for "no shared language", because no hero has an ancestry | Heroes speak Common |
| All | Grapple and Shove worked on a foe of any size | One size larger, or two with Titan Wrestler |
| All | Class feat and skill feat slots with nothing to pick | Two or more picks in every slot at levels 1 to 5 |
| Psychic | Forbidden Thought, a level 1 psi cantrip, was missing | You pick the foe and the action to lock |
| Psychic (7) | Message at 4th rank only moved the ally | The ally can Strike, Shove or Trip instead |
| Champion (9) | Relentless Reaction was missing | A Retributive Strike that hits also deals persistent spirit damage |
| Thaumaturge (5) | The weapon implement gave no critical specialization | It gives it |
| Champion, Thaumaturge | Resistance from Retributive Strike and the amulet added to the creature's own | The higher one counts |

## Not a gap

- **Extra slots from Studious Spells.** The extra slots are in Secrets of Magic (OGL). The ORC version in Impossible Magic gives none, so Sera's slot table is right.

## Left open

| What | Level | Reason |
|---|---|---|
| Returning and Shifting runes | 3+ | Not built. No hero here throws a weapon often enough, or changes one weapon into another |
| Mindlink | 1 | It has no effect in a fight |
| Weapon Storm for the oracle | 7 | Not in Pf2e.Core yet. The spell is rank 4 |
| Stylish Tricks: extra skill increase | 7 | Not built. The setup has no slot for it |
| Voice of Nature | 1 | It changes talk with animals and plants only |
| Far Shot | 4 | The boards are smaller than a second range increment |
| Aura of Courage | 4 | It needs a holy sanctification, and Garran has none |
| Assurance (Stealth) | 2 | Hide and Sneak share one die between foes, so one fixed result does not fit yet |
| Art for the new psi cantrips | 1, 6, 10 | Forbidden Thought, Shatter Mind and Contagious Idea use the general effect and icon until they have their own |
| Familiar art | 1 | Familiars use the rat sprite until they have their own |

## Open until after the demo

These feat slots have nothing to pick. The printed feats for them are not built. The count covers levels 6 to 10, with every feat learned and the first offered feat taken in each earlier slot.

| Hero | Class feat | Skill feat | Archetype |
|---|---|---|---|
| Aldric, Fighter | - | - | 6, 8, 10 |
| Elara, Rogue | - | - | 8, 10 |
| Fenwick, Wizard | - | 8, 10 | 10 |
| Tharr, Cleric | - | - | 10 |
| Arkus, Barbarian | - | - | 6, 8, 10 |
| Flick, Sorcerer | - | - | 6, 8, 10 |
| Sir Garran, Champion | - | - | 6, 8, 10 |
| Spore, Witch | 10 | - | 10 |
| Josen, Monk | - | - | 10 |
| Grub, Druid | 10 | 10 | 10 |
| Oskar, Oracle | 8, 10 | - | 10 |
| Hazel, Thaumaturge | - | - | 6, 8, 10 |
| Sera, Magus | 8, 10 | 8, 10 | 6, 8, 10 |
| Wynn, Bard | 8, 10 | - | 6, 8, 10 |
| Vasska, Psychic | 10 | - | 6, 8, 10 |
| Hilde, Summoner | 8, 10 | - | 6, 8, 10 |
| Thistle, Ranger | - | 6, 8, 10 | 6, 8, 10 |
| Raven, Swashbuckler | - | 10 | 6, 8, 10 |
