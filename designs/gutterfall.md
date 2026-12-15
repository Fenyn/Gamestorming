# Gutterfall

## 1. Pitch

Gutterfall is a peg-shooter roguelike with an optional duel mode. Each throw scores Base x Mult, and score buys the balls you need to keep throwing through 10 boards. Between boards, coin buys forges that turn plain pegs into new types and charms that add passive rules, and each of five classes plays the board its own way. The game has its own name, cast, boards, peg types, art and sound, and it takes mechanics from the genre without copying any one game.

### Setting (2026-12-10)

Decided by the owner:

- The game is called Gutterfall. A web search of game titles found none with that name. The closest is GUTTERGLOW, a bowling roguelike. It was not a trademark search. The working title was Pegrun.
- Gutterfall is a tavern game of the lower wards of Aurenthal, the walled city of Ungilded.
- No smith has a part in it.
- Classes are named after city jobs, and each job has to match what its class does on the board.

Proposed, and the owner's to change:

- The board hangs on a tavern wall. It is a slanted plank of round pegs above a trough the players call the gutter, with a lead ball and a tin cup that slides along a rail to catch it.
- The tavern keeper owns the board and runs the stall, and sells pegs and charms over the bar.
- Regulars play after their shifts and go by their trades. In a duel the rival is a regular from another tavern, who brings their own board.
- Guild prices keep the lower wards out of the shops, so neighbours pay each other in goods and work. A Favour is a neighbour putting up a hot meal, a mended coat or a sack of coal for a feat on the board.

The lore supports a working tavern in the lower wards, guild markups that shut commoners out, and market stalls. The game itself, the plank, the gutter trough, the tin cup, Favours as a ward custom, more than one tavern and rivals from other taverns are new and have not been approved line by line.

Sources are `UNGILDED_LORE.md` and `NAMING_GUIDE.md` in `F:\UnityNVME\Projects\P2eCombatSim\Tactics\Documentation\CombatSim\`. The class, peg and system names in this doc are working labels.

## 2. Pillars

These pillars are proposed from the plan and are the owner's to change.

| Pillar | Rules out |
|---|---|
| A throw is the hand, and where you aim it decides what it scores. | Layouts and bounce numbers where a greedy aim scores under 1.5x a random one. |
| One chain of numbers runs from Base x Mult to the Meter, to balls, to coin. | A second track such as HP or a run-long Tally. |
| The peg pool is the deck. | Typed balls, and charge sources that the layout supplies in place of the pool. |
| The player presses most abilities while the ball falls, so the fall is part of play. | A class with nothing to press once the ball is thrown. |
| Content plugs into named hooks as data, in one vocabulary of triggers, conditions and verbs. | Code that names a class, peg type or charm, and data that nests one verb or condition inside another. |

## 3. The core

The core is one loop and five rules. Everything else is content that plugs into named hooks, which is how Balatro grows.

### The loop

Throw a ball. The throw scores Base x Mult. Score fills the Meter. A full Meter gives you a ball. Balls are how you keep throwing.

### The five rules

1. **The throw.** Aim from the top and throw. Base starts at 0 and Mult at 1. Each peg does what its type says the first time the ball hits it, in the order the ball hits them. Throw score = Base x Mult. Hit pegs clear when the throw ends.
2. **Balls.** You hold up to 10 and start with 10. A throw uses one. A catch in the moving catcher returns it. With no ball to throw, the run ends.
3. **The Meter.** Score fills it. Each time it fills you gain a ball. If you already hold 10, you gain a coin. A fill costs more score on each later board.
4. **Keys.** Every board has Key pegs. Clear them all to finish the board. Finish board 10 to win the run.
5. **The stall.** After each board you are paid coin and visit a stall. Coin buys forges (turn plain pegs in your pool into a type) and charms (passive rules, 5 slots).

Each throw has three pulls: aim at Keys to finish, aim at rich pegs to earn balls, or aim for the catcher to save one. Build power shows up as income, since a strong build fills the Meter several times a throw and the surplus becomes coin.

## 4. Peg types and keywords

### Peg types

One line each, and that line is the hover. Every number is a placeholder.

| Type | Comes from | Rule |
|---|---|---|
| Plain | your pool, 60 at the start | +10 Base. |
| Bell | forged | +2 Mult. |
| Glass | forged | x2 Mult. Each hit wears it. After 3 hits in a run it turns back to plain. |
| Iron | forged | Never clears. +5 Base on every hit, more than once a throw. |
| Brass | forged | +1 coin. |
| Signature | your class, 3 at the start | Sets off the class effect and loads 1 charge. See Classes. |
| Key | the layout | +25 Base. Clear them all to finish the board. |
| Stone | a twist or an attack | Covers a peg. Takes 2 hits to clear and gives nothing. |
| Bramble | an attack | Covers a peg. Gives nothing. Spreads to a neighbouring peg after each throw until cleared. |

Stone and Bramble always cover a peg that is already on the board. A covered peg gives nothing and clears together with its cover. Its entry in the pool is unchanged, so it comes back on the next board. A cover never lands on a Key or an Iron peg.

The pool starts with 63 pegs: 60 plain and 3 signature. Keys belong to the layout and are not in the pool. The Key count is a placeholder of 10 a board until the bots set it in step F, which puts about 73 pegs on a board. A forge changes a peg's type and never the pool's size. If a layout has more slots than the pool has pegs, the spare slots stay empty. If it has fewer, a seeded draw picks which pegs are dealt.

### Keywords

Each keyword has one line of rules text, and that line is also its hover.

| Keyword | Rule |
|---|---|
| Base | Starts at 0 each throw. Pegs add to it, and the throw scores Base x Mult. |
| Mult | Starts at 1 each throw. The throw scores Base x Mult. |
| Meter | Throw score fills it. Each fill gives a ball, or a coin if you already hold 10 balls. |
| Key | Clear every Key on the board to finish it. Each Key gives +25 Base. |
| Charge | Hitting your signature peg loads 1, and your ability spends 1. You hold up to 3 and start each board with 1. |
| Forge | Turns plain pegs in your pool into another type. You buy forges at the stall. |
| Charm | A passive rule you buy at the stall. You have 5 slots, and charms apply left to right. |
| Favour | An NPC's optional ask on this board, and what they pay if you meet it. |
| Twist | One rule change for this board. Boards 3, 6, 9 and 10 carry one. |
| Stall | Comes after each board. Coin buys forges, charms and rerolls, and you can sell a charm or move one to another slot. |
| Attack | In a duel, a throw that fills the Meter twice or more sends one to the other board, sized by the number of fills, up to 5. It lands after that player's next throw. |
| Stone | Covers a peg. Takes 2 hits to clear and gives nothing. |
| Bramble | Covers a peg and gives nothing. After each throw it spreads to a neighbouring peg that is not a Key or an Iron peg, until cleared. |
| Draft | Pushes the ball sideways from one side as it falls. Lasts 1 throw per size. |
| Crater | Removes the pegs in a circle without scoring them. Keys stay, and a larger attack makes a wider circle. |
| Shrapnel | Covers 2 pegs per size in Stone, scattered. |
| Rope | A line between two pegs. A ball that touches it loses its speed, and the Rope goes when either end peg is hit. |

## 5. Design rules

The build must hold to these.

1. Every number on screen is readable and has a label. Base and Mult show live during the throw.
2. Every piece has one line of rules, and that line is its hover. A new peg type is one line of rules.
3. Peg, class, Favour, ruling and gate numbers are placeholders until they have been played. The bots set the Meter costs and Key counts in greybox step F.

### Lessons from peg games

Research covered the peg roguelikes (Peglin, Roundguard, Ballionaire, Nubby's Number Factory, Peg'Gul) and the wider roguelike set (Balatro, Luck be a Landlord, Slay the Spire, Puzzle Quest and eight others). The catalogue in build step 1 will list the peg-genre lessons in full.

| Lesson | Where this design holds to it |
|---|---|
| Control against luck | A guide line shows the path to the first bounce, and Tilt's trait shows 2. The greedy bot must score at least 1.5x the random bot. |
| Readable numbers | Every number on screen has a label, Base and Mult show live through the throw, and each piece has one line of rules. |
| Balanced late scaling | A fill costs more score on each later board, which is the knob against a strong build that sits at 10 balls. Surplus turns to coin, and Base x Mult stops at a ceiling. |
| Content breadth | Each surface in the Room to grow table (section 13) takes new entries as data, and a new entry needs code only when it needs a verb the vocabulary lacks. |
| Fair punishment | A last ball that clears the last Key finishes the board and is not a loss, and an attack never lands on a finished board. If the bots show runs dying by board 2, each new board can deal a few balls as a floor. |

### How it lines up with Balatro

| Balatro | Here | Hooks a piece can key on |
|---|---|---|
| A hand | A throw | Wall bounce, catch, long drop, peg count, pegs in a row |
| Chips x Mult | Base x Mult | +Base, +Mult, xMult, rings twice |
| Deck with Enhancements on cards | Peg pool with typed pegs | Type, count on board, position, order hit |
| The draw | The deal: your pool lands on the layout at random | Layout shape, where a type lands |
| Blind score in 4 hands | Keys to clear, with balls bought by score | Keys left, balls held, Meter fills |
| Boss blind | Twist on boards 3, 6, 9 and 10 | One rule change for that board |
| Jokers | Charms | All of the above |
| Money, shop | Coin, stall | Coin held, buys, rerolls |
| Starting decks | Classes | Signature peg hit, charges held, ability used |
| Tags | Favours | An NPC's optional ask on a board |

### Rulings

These close gaps the architecture review found. They are game rules, so they are the owner's to change, and each is a placeholder until the owner has played it.

| Gap | Ruling |
|---|---|
| A burst or a Bloom rings a Prong, Spring or Hook with no ball there. | The peg gives its score and its charge. Nothing splits, kicks or swings. |
| Fork has several balls falling when you press an ability. | The ability acts on the ball nearest the cursor. |
| Two of your own balls meet. | They pass through each other. |
| Several balls land in the catcher in one throw. | Only the first catch returns a ball. |
| A ball rattles on an Iron peg. | Iron rings at most 10 times a throw. |
| The Meter is part full when a board ends. | The points carry to the next board. |
| A ball is stuck on pegs that cannot clear. | It is lost 2 seconds after it stops moving. |
| Both duel players clear their Keys on the same round. | The higher board score wins. |
| All 5 charm slots are full, or the order is wrong. | The stall can sell a charm and move one to another slot. |

## 6. Classes

A class is one idea shown three ways. Its peg does the thing on its own, its ability lets you do the thing when you choose, and its trait bends a rule around it.

### Template

| Part | What it is |
|---|---|
| Signature peg | A peg type only that class owns. You start with 3 in your pool and the stall can forge more. Hitting one sets off its effect and loads 1 charge. |
| Ability | A button that spends 1 charge. You hold up to 3 and start each board with 1. Most are pressed while the ball is falling, so the fall is something you play and not something you watch. |
| Trait | One always-on attribute. |

The signature peg lives in your pool, so it is dealt, forged and keyed on by charms like any other type. Each class gets its own charms that pay on its peg, its charges or its ability.

The names in the tables below are plain labels for the mechanic. Proposed job names follow the five-class table.

### The five

| Working label | Plays as | Signature peg | Ability | Trait |
|---|---|---|---|---|
| Tilt | Precision | Spring: kicks the ball straight up. | Shove: knock the falling ball left or right. | The guide shows 2 bounces. |
| Blast | Burst | Fuse: bursts and rings every peg in reach. | Burst: the falling ball bursts where it is and keeps going. | A burst reaches further for each charge you still hold. |
| Fork | Volume | Prong: the ball that hits it splits in two. | Split: the falling ball splits in two. | All balls share one Mult, and each split adds +1 to it. |
| Tender | Investment | Seed: the 3 nearest plain pegs grow a level. A grown peg gives +10 Base per level, up to 3. | Bloom: every grown peg on the board rings now. | Grown pegs keep their levels for the rest of the run. |
| Sling | Momentum | Hook: the ball latches on, swings once around it and flies off, ringing every peg it passes. | Line: the falling ball latches to the nearest peg and swings. Press again to let go. | A peg rung in a swing gives double Base. |

### Proposed names (2026-12-10, awaiting the owner's OK)

| Working label | Job | Peg | Ability | Why the job fits |
|---|---|---|---|---|
| Tilt | Drummer | Drum | Beat | The ball bounces off the drumskin, the beat knocks it sideways, and keeping time reads the next bounces. |
| Blast | Fireworker | Squib | Burst | A firework bursts and lights everything near it, and more powder makes a bigger burst. |
| Fork | Woodcutter | Wedge | Split | A wedge splits a log into halves, then quarters. |
| Tender | Gardener | Seed | Bloom | A gardener grows the beds around a planting, and perennials come back every year. |
| Sling | Steeplejack | Hook | Swing | A steeplejack hooks a spire, swings round it and lets go. |

- Runners-up: Ostler (Shoe, Kick) for Tilt, Ratcatcher (Smoke, Flush) for Blast, Butcher (Cleaver, Chop) for Fork, Brewer (Malt, Pour) for Tender, Hoistman (Hook, Hitch) for Sling.
- Fireworker has no support in the lore. Picking it adds fireworks to Aurenthal. Ratcatcher has strong support, since the sewers are full of rats.
- Woodcutter assumes logs reach the city by guild caravan.
- Drum and Wedge sprites are not yet confirmed in the art packs.
- The working labels Blast and Fuse are also names in Gemellion, so they will not ship.

The owner approved these five on 2026-12-09 and named Sling and Tender the best of them. A sixth class waits until there is a board to try ideas on.

The owner turned down Juggler (catcher), Caller (calling feats), Mimic (repeats) and Burr (pegs stick to the ball), so those stay out.

In a duel each class also sends its own kind of attack. See section 8.

### Reserve

Class ideas held in reserve. Any of them can swap in.

| Label | Signature peg | Ability |
|---|---|---|
| Anvil | The ball turns heavy and breaks through pegs until the throw ends. | Slam: the ball drops straight down through every peg under it. |
| Loft | Lifts the ball to the top of the board, straight above the peg. | Updraft: the falling ball rises to the top for a second pass. |
| Frost | The ball stops on the peg and you aim again from there. | Freeze: the falling ball stops in the air and you aim again. |
| Arc | Lightning jumps to the nearest peg of the type the ball last hit. | Lightning runs through every peg of that type in reach of the last. |
| Brood | Releases a helper that follows the ball and rings a peg each time the ball does. Helpers stay for the run. | Whistle: every helper flies to the cursor and rings the pegs on its way. |
| Weaver | The ball strings a thread from this peg to the next one it hits, and the thread stays as a rail. | Cinch: every thread pulls tight and rings the pegs at both ends. |
| Doors | Linked pegs: a ball that goes in one comes out of another. | Leave a door where the ball is. It stays for the board. |
| Stamp | Copies the last forged peg the ball hit onto the nearest plain peg. | Stamp a copy of that peg onto the board where the ball is. |

## 7. Twists

Boards 3, 6, 9 and 10 carry a twist, one rule change for that board. Examples: "the catcher is half as wide", "Keys take 2 hits", "8 dealt pegs are covered in Stone". The solo run needs nothing more than this.

A twist is stat changes and an effect list. Its effects run last when a peg rings, after the peg's type, the class trait and the charms. The greybox has 4 twists. Inside a run, a duel can stand in for a twist board (section 8).

## 8. Duels

On 2026-12-09 the owner chose a duel in the style of the Puzzle Pirates sword fight. It is optional and sits on top of the core.

- Two boards side by side. Each player has their own pool, class, balls and Meter, and plays the core as normal. Players take turns throwing.
- A big throw sends an attack. A throw that fills the Meter twice or more sends one, and its size is the number of fills, up to 5.
- The attack hangs over the other board with its size and shape showing. It lands after that player's next throw.
- Your class decides what the attack is and what shape it takes. Size decides how much of it.
- You win by clearing your Keys first, or when the rival has no ball to throw. You lose the same two ways.

A class ability only ever helps the board it is used on, so nobody uses one on your board. What crosses over is the attack.

| Class | Attack | Shape | What it does on the other board |
|---|---|---|---|
| Tilt | Draft | From one side, for 1 throw per size | Pushes their ball sideways as it falls. |
| Blast | Crater | One circle, wider with size | Removes their pegs unscored. Keys stay. |
| Fork | Shrapnel | Covers 2 pegs per size in Stone, scattered | A covered peg gives nothing, and the Stone takes 2 hits to clear. |
| Tender | Bramble | One patch per size | Covers pegs. A covered peg gives nothing, and the Bramble spreads to a neighbour after each of their throws until they clear it. |
| Sling | Rope | One line between two pegs, longer with size | A ball that touches it loses its speed. It goes when either end peg is hit. |

### The rival

Against the game, the rival is the aim bot with a class, a preset pool and a skill setting. Against a person, both sides run the same rules. Inside a run, a duel can stand in for a twist board, and losing it ends the run.

### Turns and ties

Both sides get the same number of throws, and an attack is timed by the receiver's own throw count. If both players clear their Keys on the same round, the higher board score wins. That is a ruling (section 5) and a placeholder.

## 9. Favours

Each board carries one Favour, an NPC's ask and what they pay for it. It is optional. Examples: "Score 3,000 on this board", "Catch 3 balls", "Finish with 8 balls or more". This is where score targets and quests live. Chasing one costs throws, so it is a bet against your own balls.

A Favour is a condition over board stats and a reward. The game checks it at the end of each throw, after the finish check. The greybox has 8.

## 10. Stall and coin

After each board the game pays you coin and you visit a stall. Coin comes from three places:

- the pay after each board
- a Meter fill while you already hold 10 balls
- Brass pegs, +1 coin each

Build power shows up as income, since a strong build fills the Meter several times a throw and the surplus becomes coin. Coin is the budget for changes to the build, and it gives surplus score somewhere to go.

The stall draws its offers by seed. Coin buys:

- forges, which turn plain pegs in your pool into a type, including your class's signature peg
- charms, which are passive rules in 5 slots
- rerolls of the offers, at a reroll cost that traits, twists and charms can change

The stall can also sell a charm when all 5 slots are full, and move a charm to another slot, because charms apply left to right.

A charm is an effect list in a slot, with its own counter. Each class has its own charms that pay on its peg, its charges or its ability. The greybox has 12 charms, plus 3 per class.

Moving 3 pegs before a board, a redeal at 10 pegs and Temper tiers are cut from the core. They can return as charms, twists or stall services.

## 11. Greybox gates

The bots check these in greybox step F. Every number is a placeholder, and the owner sets them.

| Gate | Number | What it protects |
|---|---|---|
| Timeouts in random throws | 0 in 10,000, where a timeout is a throw that reaches the 30 s cap | Every throw ends through the stuck and lost rules before the 30 s cap. |
| Median throw length | 4 to 8 seconds | The pace of a run, which nobody has measured yet. |
| Greedy bot against random bot | Greedy scores at least 1.5x | Aim decides the score (pillar 1). |
| Greedy bot that buys nothing | Runs out of balls between boards 4 and 6 | A build that buys nothing falls behind the rising Meter cost, so the stall matters. |
| Greedy bot that buys at random | Finishes the run 40% to 60% of the time | The difficulty of the 10-board run. |
| Each peg type | Moves the greedy mean by 10% to 100% | Every peg type changes the score, and none takes over. |

Bot sims run at 6 processes or fewer. The greedy bot tries 32 aims with a few pixels of seeded jitter on the target point, so it has no more precision than a hand.

## 12. Kept and cut

### What this pass changed

| Was | Now | Why |
|---|---|---|
| Two board kinds, Favour and Match | One board rule: clear the Keys | One goal to learn. Favours, twists and duels sit on top of it. |
| HP for you and the rival, Guard pegs, key damage equal to Mult | Cut. A duel is a race on two boards, and you lose it the way you lose any board, by running out of balls. | HP was a second game with its own rules. An attack now hurts by choking your score, which is the resource the core already runs on. |
| A rival who acts on your board on a countdown, using a class kit | Attacks sent by big throws, in a shape set by the sender's class | A class kit helps whoever owns the board, so it could not be a threat. |
| A run-long Tally plus a board score | One Meter | One number converts score into balls. |
| No coin, rewards as picks, purse as a cap | Coin from surplus score and board pay, spent at the stall | The purse is a budget for changes. Surplus score needed somewhere to go. |
| Class power charged by Spark pegs the layout supplied | A signature peg in your own pool that loads an ability you press, plus one trait | The charge source is now part of the deck, so you can forge more of it and charms can pay on it. |
| Moving 3 pegs before a board, redeal at 10 pegs, Temper tiers | Cut from the core. They can return as charms, twists or stall services. | Not needed to make a throw interesting. |
| Bag of typed balls | Cut. Balls have no types. | The peg pool is the deck. |
| Tricks (one-use items) | Out of the first build, listed under Later in section 13. | The core needs no one-use items to make a throw interesting. |

### Earlier decisions that still hold

10 boards, 10 balls as the base, an in-world game of Aurenthal, brand new classes, rivals are other players, the peg pool is the deck, ball count driven by score.

### Answers this pass changed

This pass changes two of the owner's earlier answers, and both need the owner's check. HP in vs mode is gone, and a Favour is now an optional ask on a board where it used to be its own board.

## 13. Scope and build order

### Room to grow

Each row is content on an existing hook. Adding one is a JSON entry, a sprite from the packs with a line in `data/skin.json`, and sometimes one new verb.

| Surface | A new entry is | Greybox count |
|---|---|---|
| Peg types | One line of rules | 4 forged |
| Charms | A trigger, a condition, an effect | 12, plus 3 per class |
| Classes | A signature peg, an ability and a trait | 2 (Tilt and Blast) |
| Twists | One rule for one board | 4 |
| Attacks | A hazard and a shape per class | 2, in the duel spike |
| Rivals | A class, a preset pool and a skill setting | 1, in the duel spike |
| Favours | An ask and a reward | 8 |
| Layouts | One scene | 4 |
| Later | Tricks (one-use items), peg tiers, feat levels, a difficulty ladder, unlocks | 0 |

A duel runs two copies of the core and adds one rule, the attack. Nothing in the core changes for it.

### Build order

Each step starts on the owner's OK.

1. Write `designs/gutterfall_catalogue.md`: the full mechanic list. One table per group (run structure, scoring, build pieces, economy, risk and reward, boss and rival modifiers, classes, difficulty ladder, meta-progression, synergy patterns, peg-genre lessons). Columns: mechanic, source game, what it does with numbers, what it becomes on a peg board, verdict (core, greybox, later, cut). About 130 rows. Rows the research could not confirm are marked.
2. Write `designs/gutterfall.md`, this doc, in the shape of `designs/gemellion.md`.
3. Done 2026-12-10 for the name and the place, which the owner decided (section 1). The class names are proposed in section 6 and wait for the owner's OK.
4. Art sheets and a mock, from the packs in `F:\UnityNVME\Art`. The owner picks from PNG sheets, then approves a 640x360 mock of the board and the stall. See section 16.
5. Greybox step A, a physics-feel spike in a new `gutterfall/` folder (Godot 4.6.2, GDScript, 640x360 at integer scale, layout per root `README.md` "Adding a new game"): the ball sim, one board, mouse aim with a guide line to the first bounce, moving catcher, pegs that light and clear, skip-ahead, and bounce numbers that reload from `data/rules.json` on F5. It uses the approved pegs, chrome, backdrop and Kenney sounds from the start, and it has a sound board so the owner can pick each sound by ear. The owner plays it and judges the feel.
6. Greybox step B, the loop: plain and Key pegs, live Base x Mult, the Meter, 10 balls, finish on the last Key. A random-aim bot and a greedy-aim bot arrive here, because they measure whether aiming matters.
7. Greybox step C: the peg pool, the 4 forged types, 4 layouts, coin and the stall.
8. Greybox step D: charms and two classes with their signature pegs, charges and abilities.
9. Greybox step E: Favours, twists, and the 10-board solo run.
10. Greybox step F: the bots set the Meter costs and Key counts and check the gates.
11. Duel spike: two boards side by side against the aim bot, with the Tilt and Blast attacks. The owner plays it and judges whether attacks read and whether a duel belongs inside a run.

Opus and Sonnet agents write the game code from briefs. The orchestrator, the main Claude session, runs the agents and reviews the work. Design numbers and player text stay the owner's to approve.

The code layout, the rules engine and the tests are in `gutterfall/docs/architecture.md`.

## 14. Risks

### Feel, aim and classes

- Feel is the largest risk. A custom sim can feel stiff, so step A exists to find out before anything else is built.
- The second risk is that bounces after the first contact are chaotic enough that aim stops mattering. The greedy-against-random gate in step B measures this. If greedy is under 1.5x, the layouts and bounce numbers change before anything else is built.
- Ball motion in a 640x360 viewport may look steppy at 3x. The board may need to render at native resolution with pixel-art pegs.
- Run length is unmeasured. Step A times a throw.
- The sim cost in GDScript is an estimate (about 10 microseconds per ball-step). Step A shows steps per second on screen.
- Every class kit needs a play test, and every class number is a placeholder.
- Sling is the hardest ability to simulate. The ball has to circle a peg at a fixed distance, ring what it passes and leave with the right speed. It is not one of the greybox's first two classes, so it gets its own spike before it is built.
- Abilities pressed during the fall ask for timing, which some players will not want. A slow-fall setting can cover that.
- The bots need a simple rule for when to press an ability, or the gates will undersell the classes.

### Economy

- A ball count fed by score can spiral: a weak build earns fewer balls and gets weaker. That is the lose condition working, but if the bots show runs dying by board 2, each new board can deal a few balls as a floor.
- A strong build may sit at 10 balls and feel no pressure. Surplus turns to coin by design, and the Meter cost per board is the knob.

### Duel

- The five class attacks and their shapes are a proposal from planning. Draft and Rope may turn out to help the receiver now and then, and the duel spike will show it.
- A duel can run away. The player ahead sends more attacks, which chokes the other side's score further. If the spike shows that, the fix from other versus puzzle games is to let your own attack cancel one that is waiting to land on you.
- Two boards on a 640x360 screen leaves the rival's board small. It may need to show only pegs and hazards.

### Art and sound

- The survey's art picks are leads. The orchestrator checked the 10 picks from the free icon pack and two whole Raven sheets by eye. One pick was wrong: the "gold key" in the free icon pack is not a key, and looks like gold boots. Three were too alike: the grey orb, the pale crystal and the steel orb are all pale grey at 16 px. The leads table already has other picks for those.
- Nobody has heard the sound picks. They come from file names and sizes.
- Tilt is one of the first two classes and its peg is the largest art gap. If the Raven search finds no drum, the peg falls back to the horseshoe and the class to its runner-up, Ostler.
- About 73 outlined 14 px pegs on one screen may look busy. The mock in step 4 shows it.
- Licences. Kenney is CC0 and Pixeloid is OFL. Raven Megapack, the Captainskeleto portraits, the medieval backdrops, Winlu, alagard and the Echoes kit have no licence file on disk, so each needs a check against the owner's purchase before release. The Old Kingdom music forbids passing the tracks on as files, which matters if the repo is public. Knightwood's licence allows commercial use and forbids passing on the font file, the same limit. Gemellion is in the same position.

### Research and earlier answers

- Peg'Gul's public pages do not state its ball, purse or legendary peg rules. Score-driven balls come from the owner's description. Reading the purse as coin, and legendary pegs as a board's goal pegs, are guesses made in planning.
- The research could not read the Fandom wikis. Peggle's multiplier thresholds, Peglin's formula and most Luck be a Landlord numbers are unconfirmed and will be marked so in the catalogue.
- Cutting HP and making a Favour an optional ask both change answers the owner gave earlier.

## 15. Open questions

Each has a proposed pick, so none blocks this doc.

- Should duels go into the 10-board run once the spike works, or stay a separate mode? Pick: boards 6 and 10. A duel stands in for a twist board, and twists sit on boards 3, 6, 9 and 10.
- Which two classes should the greybox build first? Pick: Tilt and Blast, because both press during the fall and they play as opposites.
- Do the proposed class names stand? Pick: yes, with Fireworker or Ratcatcher for the burst class as the one call that needs the owner.
- Should "Forge" get a plainer word now that the tavern keeper sells pegs and no smith is involved? Pick: "Refit".
- Other term ideas from the naming pass, none adopted: "Race" for Duel (Gemellion uses "duel" for its whole game), "Spite" for Attack, "House rule" for Twist.

Settled 2026-12-09: Kenney CC0 packs may be downloaded into `F:\UnityNVME\Art` whenever one is needed, from Kenney only. Packs from other sources still need the owner's OK. Five packs were downloaded on 2026-12-10 and are listed in section 16.

## 16. Art direction

The owner asked that the build use the Kenney packs and the other packs in `F:\UnityNVME\Art`. Three survey agents read the library on 2026-12-09, and the orchestrator checked a sample of their picks by eye.

### Rules

1. Every sprite, icon, backdrop, portrait and sound is a crop or a copy from a pack, at its native size. Pack art is never scaled or recoloured.
2. Chrome is Kenney Fantasy UI Borders on flat fills: the plain rule `panel-border-015` for panels, buttons, slots and tooltips. Kenney's white line art is the one thing that takes a tint. Flat bars and lines in palette colours count as chrome.
3. One pixel scale: a 640x360 viewport. Raven art is 16 px. Backdrops are 320x180 shown at 2x, which matches Kenney's 2 px rules.
4. Each peg type has its own shape as well as its own colour.
5. Plain pegs are not blue and Key pegs are not orange. That pairing is another game's look.
6. The board is a flat dark panel with a plain rule, so pegs read against one colour. The backdrop shows in the margins.
7. A gap is closed in this order: a deeper search of the packs, a change of theme to something the packs have, another Kenney CC0 pack (permitted, Kenney only), and last a sprite drawn by code under the root `CLAUDE.md` rule.
8. Pack art goes in from greybox step A. No step ships placeholder shapes.

### What the packs give

In the Checked column, "by eye" means the orchestrator looked at the art, and "survey agent only" means only the agent that found it has looked.

| Need | Pack | Checked |
|---|---|---|
| Round pegs | Raven Free Fantasy Icons: 13 orbs at 14 px (6 swirled, 6 cut, 1 crystal). One family for Plain, Glass, Iron and Key. | By eye |
| Bell, Brass, Fuse, Seed, Hook | Raven 16 px sheets: bell on a ribbon, gold coin, bomb, sprouting seed, iron hook | Bell, coin and hook by eye |
| Ball | Raven Gems and Jewels: a 10 px marble in 11 colours | Survey agent only |
| Stone and cracked Stone | Raven Magic and Enchantment: a grey stone and the same stone split | Survey agent only |
| HUD marks | Raven: coin, key in 8 metals, star, lightning, padlock, coin bag, hammer, anvil, bucket, rope coil | By eye, except the star and lightning |
| 12 charms | Raven Accessories: one row of 12 pendants in one style | Survey agent only |
| All chrome | Kenney Fantasy UI Borders (CC0) | Survey agent only |
| All sound effects | Kenney interface, impact, RPG and jingle packs (CC0) | By file name only |
| Music | Old Kingdom: 30 loops. 8 picked, none of Gemellion's 3. | By title only |
| Backdrops | 2D Medieval Backgrounds: 4 for boards, 1 for the stall, 1 for the title. Layers tile, so parallax works. | Survey agent only |
| Portraits | Captainskeleto packs: 8 townspeople and 5 rivals, none of Gemellion's faces | Survey agent only |
| Fonts | Pixeloid Sans for text (OFL). Title is Knightwood or alagard, the owner's pick on the sheet. | Licences read |

Kenney packs downloaded on 2026-12-10, all CC0:

| Path | Holds |
|---|---|
| `F:\UnityNVME\Art\SFX\Kenney\kenney_sci-fi-sounds` | Explosions |
| `F:\UnityNVME\Art\SFX\Kenney\kenney_digital-audio` | Short rising tones for a spring |
| `F:\UnityNVME\Art\SFX\Kenney\kenney_casino-audio` | Dice throws and chips |
| `F:\UnityNVME\Art\Sprites\UI\kenney_1-bit-pack` | White 16 px icons that take a tint (`Tilesheet\monochrome-transparent_packed.png`, 49 columns by 22 rows) |
| `F:\UnityNVME\Art\Sprites\UI\kenney_input-prompts-pixel` | 16 px key, mouse and gamepad prompts (`Tiles\tile_NNNN.png`) |

### Gaps

| Gap | Suggested fix |
|---|---|
| Spring peg. No spring or coil in the sheets searched. | Search the two Raven packs the survey could not open: Icons Premium (8,256 icons) and RPG Icon Pack (5,616). The proposed name for this peg is now Drum, so the search is for a drum first. If the packs have none, the runner-up is a horseshoe, which they do have. |
| Prong peg. The packs have only an off-style trident. | The same search as for Spring. A wedge, an axe head or a crystal shard would also read as "splits". |
| Lit state. No pack draws a glowing peg. | Three treatments on the sheet for the owner's pick. Proposed: the hit peg swaps to an authored spent sprite (a dark empty disc from the same icon pack) with a Raven burst icon for a few frames. The others: a bright plain ring around the peg, or an engine tint, which bends rule 1. A fourth to try: a 1-Bit ring (column 39, row 13) tinted bright around the hit peg. It is Kenney white art, so the tint keeps rule 1. |
| Tender's 3 growth levels. No small, medium, large series exists. | An authored material series: Raven draws coins as copper, silver, gold, and a gem as ore, rough stone, cut gem. |
| Rope and spreading Bramble. Single icons only. | Rope: a flat 2 px line between the two pegs, with the Raven rope coil as its mark. Bramble: the vine icon over each peg it has taken. |
| Catcher and launcher. Nothing in the Raven style at 32 to 48 px. | Build both from Kenney plain rules on a flat fill, with the next ball sitting in the launcher. Winlu has a bucket and a cannon, but its shading is softer and may clash. Both go on the sheet. |
| Explosion sound | Closed. Lead `kenney_sci-fi-sounds\Audio\lowFrequency_explosion_000..001` and `explosionCrunch_000..004`, picked by file name. |
| Spring sound | Lead `kenney_digital-audio\Audio\phaserUp1..7` and `phaseJump1..5`, picked by file name. |
| Wind gust sound | Still open. No Kenney pack found has one. |
| Reroll dice | Sound `kenney_casino-audio\Audio\dice-throw-1..3`. Icon: the 1-Bit dice faces at columns 42 to 47 on rows 14 and 15, reported and not yet checked by eye. |
| Tongs | The same Raven search. |
| Multiplier mark | The 1-Bit multiply sign at column 38, row 20, reported and not yet checked. |
| City interiors. No street, market, tavern or guild hall backdrop. | Use the city gate, cottage and ruin exteriors. The tavern pack is isometric and cannot sit behind a front-on board. |
| Kenney Board Game Icons are smooth 64 px renders. | They do not sit beside 16 px pixel art. They are used at 64 px on the class pick and twist banner, or left out. |

### How the art gets in

This is build step 4.

1. Search the two unopened Raven packs for the gaps.
2. Build candidate sheets as PNG at 1x and 6x, each under 1900 px: 2 or 3 peg sets, lit treatments, growth series, catcher and launcher, backdrops, fonts and a HUD strip. The owner picks.
3. Build a 640x360 mock of the board screen and the stall from the owner's picks. The owner approves it.
4. `gutterfall/tools/art/import_art.py` crops the approved picks into `gutterfall/assets/` and writes `assets/SOURCES.md` with each output's source, crop and licence. `import_audio.py` does the same from `data/audio.json`. Both are written fresh, in the pattern of `gemellion/tools/art/import_art.py`.
5. Step A carries a sound board scene: one button per event, with its candidate files. The owner picks by ear, because every sound pick so far was made from a file name.

How the view finds art and sound, the sim sizes of peg and ball, the pitch rule for plain pegs and the starting UI palette are in `gutterfall/docs/architecture.md`, under "Where art and sound sit in the code".

### Leads from the survey

These are leads. The sheet in step 4 re-checks each one at 6x before anything is imported.

Raven paths are under `F:\UnityNVME\Art\Sprites\Raven Megapack\`. Tile n on a 16-column sheet is (n mod 16 x 16, n div 16 x 16, 16, 16).

| Key | Sheet |
|---|---|
| FI | `Icons\Free - Raven Fantasy Icons\Separated Files\16x16\fa{n}.png` (one icon per file) |
| TR | `Treasure, Currency, Gems and Loot\16x16.png` |
| GI | `General Itens and Tools\outline\16x16 outline.png` |
| GJ | `Gems and Jewels\With Outline\16x16.png` |
| AS | `Attributes, Skills, Spells and Scores\16x16.png` |
| AM | `Attributes, Menu and States\Outline\16x16.png` |
| FA | `Farming, Food and Beverages\Outline\16x16.png` |
| MG | `Magic and Enchantment Items\16x16.png` |
| SS | `Skills and Spells\icons16x16.png` |
| MM | `Map Markers\16x16\16x16 Map Markers.png` |
| AC | `Accessories\icons16x16.png` |
| GUI | `Menu, GUI, HUD and UI Kit - Starter Set\Content\Raven Fantasy GUI Starter Set.png` |

| Slot | Lead |
|---|---|
| Plain | FI fa2116, grey swirled orb |
| Glass | FI fa2131, blue cut orb. FI fa2115 is a pale crystal, too close to Plain. |
| Iron | FI fa2134, steel cut orb. It is pale too. Other leads: a black pearl (`Fishing and Sea\16x16.png` tile 63), an iron horseshoe (GI 147). |
| Brass | TR tile 2, gold coin |
| Key | FI fa2130, red cut orb. Other lead: TR tile 98, gold key. |
| Other orbs | FI fa2117 to fa2121 swirled (red, amber, blue, green, pink). FI fa2129, fa2132, fa2133 cut (orange, green, pink). |
| Bell, Fuse, Seed, Hook | GI 112, AS 290, FA 72, GI 128. AS 290 is the sprite Gemellion uses for its Fuse mark, so the burst peg needs a different sprite, and the art search is looking for one. |
| Spent peg | FI fa2135, dark disc. FI fa2136 is the same disc with a gem set in. |
| Ball | GJ column 5 in any colour row, pale is tile 165 |
| Stone, cracked | MG 27, MG 25 |
| Bramble, burst, wind, crater, rope coil | SS 394, SS 326, AM 51, MM 23, GI 130 |
| Growth series | TR 0, 1, 2 (copper, silver, gold coin) or GJ 64, 66, 74 (ore, rough, cut) |
| HUD | coin TR 2, key TR 98, star AM 203, lightning AM 31, padlock GI 105, coin bag TR 29, hammer GI 157, anvil GI 156. Ball pips: GUI (2,130,12,12) full, (66,130,12,12) empty. |
| Charms | AC tiles 320 to 331. The 3 charms per class take icons from other rows of the Accessories sheet (AC), such as the ring at tile 370 and the brooch at tile 164. These are not yet checked by eye. |
| Chrome | `Sprites\UI\kenney_fantasy-ui-borders\PNG\Default\Border\panel-border-015.png`, 9-slice margin 4. `Divider Fade\divider-fade-004.png` for rules. |
| Board backdrops | `Backgrounds\2D Medieval Backgrounds Pack\320x180\`: MBG1 (layers 1, 2, 3, 4, 7), MBG2 (all but 7, the gallows), MBG5, MBG10 (all but 6) |
| Stall, title | MBG12 (layers 1 to 7), MBG8. MBG8's skyline is Gemellion's MBG7 recoloured, so MBG3 or MBG11 can stand in. |
| Townspeople | `Sprites\Portraits\`: Old Villager, Women Peasant, Little Girl, Lumberjack, and from Ultimate Portrait Pack V1.0 the Seamstress, Women Baker, Monk, Young Peasant Boy. Frames are 64x64 from (0, 0). |
| Rivals | Merchant, Old Warrior Grey Beard, Women Black Hair (12 expressions each). The Blacksmith is dropped, because a smith in a lower-ward tavern reads as a figure from Ungilded's story. |
| Stall keeper | The Tavern Keeper from the Ultimate pack (6 expressions) |
| Tavern regulars | The Pirates pack: 25 different faces in a 5x5 sheet of 64 px frames |

Sound leads are under `F:\UnityNVME\Art\SFX\Kenney\`.

| Event | Lead |
|---|---|
| Plain peg | interface `pluck_001`, pitched up a scale |
| Bell, Glass, Iron | impact `impactBell_heavy_002..004`, `impactGlass_light_000..004`, `impactMetal_heavy_002..004` |
| Glass breaks, Stone | `impactGlass_medium_001..004`, `impactMining_000..004` |
| Brass, buy, sell | rpg `handleCoins`, `handleCoins2` |
| Key cleared | jingles `jingles_PIZZI00` |
| Wall, catch, lost | `impactWood_light_000..004`, `metalClick`, `impactSoft_heavy_000..004` |
| Launch, Shove | `drawKnife1..3` |
| Meter fills, ball gained | `maximize_001..009`, `confirmation_004` |
| Hook latch and swing | `metalLatch`, `creak1..3` |
| Refused, hover, press, back | `error_001..008`, `select_001..008`, `click_001`, `back_001` |
| Forge, reroll | `impactMetal_heavy_*` with `metalPot1..3`, `bookFlip3` |
| Big throw, win, lose | `jingles_HIT00`, `jingles_STEEL02`, `jingles_SAX04`. These three are guesses from file size. |
| Burst | `kenney_sci-fi-sounds\Audio\lowFrequency_explosion_000..001` and `explosionCrunch_000..004` |
| Music | `Music\Medieval Music Pack The Old Kingdom\Loops\ogg\`: boards 23, 25, 22 and 5, stall 8, title 11, duel 29, twist 26 |
