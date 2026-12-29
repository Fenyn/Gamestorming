"""The plan of all Freeplay rooms: who used each, what stands there and why, what a hero says about it, and what can be found.

A find is (id, name, kind, ways, sound). Kind "search" needs no roll once it is seen. Kind "use" offers its ways, each (skill, verb).
Kind "gather" is a stash item for the homestead, and only a trip from there shows it.
The words of a look can have a second line, which a hero says on such a trip instead.
rooms_md.py writes design/room_life/ROOMS.md from this, and dress.py takes the words of the finds from it."""

ROOMS = {}


def room(key, story, props, look, finds):
    ROOMS[key] = {"story": story, "props": props, "look": look, "finds": finds}


def search(key, name, sound="pickup"): return key, name, "search", [], sound
def gather(key, name, material, sound="pickup"): return key, name, "gather", material, sound
def use(key, name, *ways, sound="chest"): return key, name, "use", list(ways), sound


# Sewer

room("cistern", "Two keepers held the water at one level for the district above, and left in the middle of a shift when nobody came to relieve them.",
     [("sluice wheel and gate", "the keepers raised and lowered the water with it"), ("gauge post", "they read the level off it, and their tally is scratched on it"),
      ("bed, stool, crate and toolbox", "one of the two always slept here"), ("crates and barrels on the landing", "their stores came down by the east door"),
      ("grating with a strongbox behind it", "the wages, locked behind the same gear as the gate"), ("moss and tide marks", "the water has stood higher")],
     ("Water gauge", "Half full, and nobody has read this gauge in years."),
     [use("wheel", "Sluice wheel", ("Athletics", "Turn the wheel"), ("Crafting", "Free the gears"), sound="sluice"), search("bedding", "Keepers' bed"), search("hole", "Rat hole")])
room("dump", "Rakers sorted the city's rubbish here for anything they could sell, until the heaps grew faster than they could sort.",
     [("barrow and shovel", "the last load was never tipped"), ("sieve and sorted baskets", "metal, bone and rag each had a basket"), ("rag heap", "rags sold by weight"),
      ("rat hole and nest", "rats moved in when the rakers left")],
     ("Sorted baskets", "Metal, bone, rags. Someone sorted all this by hand."),
     [search("rags", "Rag heap"), use("box", "Raker's box", ("Thievery", "Pick the lock"), ("Athletics", "Break the lid"), sound="strongbox"), search("nest", "Rat nest")])
room("junction", "Four drains meet here, and the rakers met here too, to share out what each had found.",
     [("tally on the wall", "each raker's share, week by week"), ("rakes and a bucket", "left where the next crew would pick them up"), ("grease and tide marks", "all four drains flood when it rains"),
      ("rags caught at the bridges", "the current drops them where it slows")],
     ("Tally on the wall", "Four names and four shares. The last week has three."),
     [search("bricks", "Loose bricks"), use("box", "Rakers' box", ("Thievery", "Pick the lock"), ("Crafting", "Lift the hinges"), sound="strongbox")])
room("smugglers_den", "Smugglers stored untaxed wine here and ran an hour ago, when the watch found the north door.",
     [("table with a game on it", "the watch came during the game"), ("wine casks and crates", "stock they could not carry"), ("beds along the wall", "six people slept here"), ("ledger", "who owed what")],
     ("Unfinished game", "They left in the middle of a game. Red was winning."),
     [use("strongbox", "Strongbox", ("Thievery", "Pick the lock"), ("Athletics", "Force the lid"), sound="strongbox"), search("bricks", "Loose bricks"), use("ledger", "Ledger", ("Society", "Read the names"), ("Deception", "Break the code"), sound="page")])
room("long_drain", "One drain man kept this stretch clear and limed it every week.",
     [("lime tub and white patches", "lime keeps the smell and the sickness down"), ("shovel and stop boards", "he dammed one side to clean the other"), ("rags on the bridge posts", "nobody has cleared them since")],
     ("Lime tub", "Fresh lime. Someone still works here."),
     [search("tools", "Tool box"), use("boards", "Stop boards", ("Athletics", "Pull them up"), ("Crafting", "Draw the pegs"), sound="gate_open")])
room("spillway", "The overflow of the upper city drops here, and an inspector used to measure it after every storm.",
     [("depth post", "the inspector's measure"), ("silt bar and branches", "the fall drops whatever it carried"), ("stuck hatch", "the inspector's own way in")],
     ("Depth post", "The top mark is over my head."),
     [use("hatch", "Stuck hatch", ("Athletics", "Pull it open"), ("Thievery", "Work the catch"), sound="hatch"), search("silt", "Silt bar")])
room("filter_beds", "The water ran through four beds of gravel to clean it, and three have dried out since the crew was sent away.",
     [("sieve and scoops", "the crew washed the gravel by hand"), ("silt heaps", "what they took out of the beds"), ("tool rack", "every tool is back on its peg")],
     ("Tool rack", "Every tool is back on its peg. They thought they'd return."),
     [search("sieve", "Sieve"), use("pipe", "Blocked pipe", ("Crafting", "Take off the elbow"), ("Athletics", "Pull it loose"), sound="lever")])

# Cave

room("webbed_cavern", "Spiders followed the bats in, and a peddler followed the wrong passage.",
     [("web across the west side", "the spiders hunt where the draught brings moths"), ("wrapped bundles", "the larder"), ("the peddler's pack", "still tied to its owner's bundle")],
     ("Wrapped bundle", "There's a boot in there."),
     [use("pack", "Webbed pack", ("Thievery", "Cut it free"), ("Survival", "Peel the web back"), sound="rustle"), search("bones", "Small bones"), search("ledge", "Crack in the rock"), gather("hardwood", "Oak trunk", "hardwood"), gather("rare", "Rare herbs", "rare_herbs")])
room("cliff_hall", "Climbers camped under the ledges for a week while they looked for a way up, and one of them stayed.",
     [("camp with a dead fire", "they had time to wait"), ("rope from the high ledge", "the way they went up"), ("grave of stones", "the one who fell"), ("bat dung and bones", "bats use the high ledges, and something uses the bats")],
     ("Grave of stones", "They carried every one of these stones over here."),
     [search("pack", "Climber's pack"), use("ledge", "High ledge", ("Athletics", "Climb up"), ("Acrobatics", "Jump across"), sound="pickup"), search("crack", "Crack in the rock"), gather("hardwood", "Oak trunk", "hardwood"), gather("rare", "Rare herbs", "rare_herbs")])
room("flooded_grotto", "Hermits came to this water for its quiet, and set one candle on the bank for each year they stayed.",
     [("rows of candle stubs on the bank", "one for each year"), ("stone seat, blanket and bowl on the island", "where the hermits sat"), ("offerings by the pool", "people from outside asked the hermits for prayers"), ("glowing mushrooms", "the damp suits them"), ("dripping stone and crystal", "it was here before the hermits")],
     ("Candle stubs", "Thirty-one candles, one for each year. They stopped here."),
     [search("offerings", "Offerings"), use("jar", "Sealed jar", ("Thievery", "Lift the seal"), ("Religion", "Say the hermits' prayer"), sound="chest"), search("crack", "Behind the crystals"), gather("rare", "Rare herbs", "rare_herbs")])
room("dig_site", "A scholar paid a crew to dig up an old road, and the money ran out before the road did.",
     [("trenches marked with cord", "the scholar's grid"), ("spoil heaps and barrow", "where the crew tipped the earth"), ("sorting table with finds", "the scholar cleaned and drew each piece"), ("planks over the trench", "the crew crossed here without treading on the paving"), ("old paving in the trench", "what they were looking for")],
     ("Old paving", "Cart ruts. This was a road once."),
     [search("sieve", "Sieve"), use("crate", "Scholar's crate", ("Crafting", "Draw the nails"), ("Athletics", "Break it open"), sound="chest"), use("stone", "Carved stone", ("Society", "Read the carving"), ("Occultism", "Study the marks"), sound="page"), gather("rare", "Rare herbs", "rare_herbs")])
room("mine", "The silver ran out in the lower gallery and the miners walked off without their last pay.",
     [("rails and cart", "the last cart is half full"), ("props and fallen beams", "nobody mends props in a dead mine"), ("coal bin and lamps", "the crew room"), ("pay box", "the owner left it empty, or nearly")],
     ("Mine cart", "Rock, all of it. The silver was gone long before the miners were.", "Rock, all of it. The iron is still in the walls."),
     [use("paybox", "Pay box", ("Thievery", "Pick the lock"), ("Athletics", "Break the lid"), sound="strongbox"), search("cart", "Mine cart"), use("vein", "Bright vein", ("Crafting", "Cut it out"), ("Athletics", "Swing a pick"), sound="mallet"), gather("ore", "Iron ore", "iron"), gather("ore_2", "Iron ore", "iron")])
room("cave_mouth", "Shepherds shelter here from storms and always leave dry wood for the next one.",
     [("fire ring and stacked wood", "the shepherds' rule"), ("bed of leaves", "the driest spot"), ("sheep bones", "one winter was hard"), ("grass and leaves blown in", "the mouth faces the wind")],
     ("Dry wood", "Shepherds left this for whoever came next."),
     [search("bed", "Bed of leaves"), search("cairn", "Pile of stones")])
room("rope_bridge", "Traders hung this bridge over the chasm and took a toll on the west side.",
     [("toll table and stool", "the toll keeper's post"), ("coil of rope and spare planks", "the bridge needs mending every spring"), ("mended posts", "each new rope sits over an older one")],
     ("Bridge rope", "Three ropes, each older than the last. Only the top one holds."),
     [use("toll", "Toll box", ("Thievery", "Pick the lock"), ("Athletics", "Break the lid"), sound="strongbox"), search("rope", "Coil of rope"), gather("rare", "Rare herbs", "rare_herbs")])
room("squeeze", "Travellers have dropped their packs to fit through this gap for so long that thieves began to wait on the other side.",
     [("dropped packs and a boot", "too wide to take through"), ("scratched rock", "buckles wear the stone"), ("bones near the wide end", "where the thieves waited")],
     ("Worn rock", "Worn smooth at hip height. A lot of people came this way."),
     [search("pack", "Dropped pack"), use("gap", "Bag in the gap", ("Acrobatics", "Reach in"), ("Thievery", "Hook it out"), sound="rustle"), gather("rare", "Rare herbs", "rare_herbs")])

# Crypt

room("burial_hall", "One family buried its dead here for nine generations, and last winter one of them broke out.",
     [("burst coffin, lid and drag marks", "it went out by the south door"), ("the family's stone and offering table", "the living still bring candles"), ("coffins in pairs", "husbands and wives lie together"),
      ("urn shelves", "servants of the house"), ("cracked column with a prop under it", "someone tried to save the roof"), ("wall niche", "the founder's gifts, hidden from the heirs")],
     ("Coffin lid", "These scratches are on the inside."),
     [search("niche", "Niche behind the slab", "chest"), use("coffin", "Sealed coffin", ("Religion", "Give the blessing first"), ("Athletics", "Shift the lid"), sound="mallet"), search("urns", "Broken urns"), gather("grave_moss", "Grave moss", "grave_moss"), gather("pale_mushroom", "Pale mushrooms", "pale_mushroom")])
room("catacombs", "Monks stacked the poor here by street and by year, and marked each stack so that kin could find it.",
     [("bone shelves with marks", "a street and a year on each"), ("ladder and lamp", "the monk who kept order"), ("candles before one shelf", "somebody still visits")],
     ("Marked shelf", "A street and a year. So their families could find them."),
     [search("shelf", "Bone shelf"), use("case", "Monk's case", ("Thievery", "Pick the lock"), ("Religion", "Name the saint on it"), sound="chest"), search("bricks", "Loose bricks"), gather("grave_moss", "Grave moss", "grave_moss"), gather("pale_mushroom", "Pale mushrooms", "pale_mushroom")])
room("crypt_stair", "Mourners came down these stairs with the dead and stopped at the turn to pay the porter.",
     [("statues at the turn", "they face whoever comes down"), ("porter's bench and bier", "the coffin rested here"), ("wreaths and candle stubs", "left by people who went no further")],
     ("Statue", "The hands are worn smooth. People held them on the way down."),
     [search("wreaths", "Old wreaths"), search("bench", "Porter's bench")])
room("sealed_tomb", "The mourners sealed one lord in with four stone guards and all the food he asked for.",
     [("great coffin on its step", "the lord"), ("four statues", "guards who need no pay"), ("jars and plates of dust", "the food")],
     ("Plates", "A whole feast, gone to dust."),
     [use("coffin", "Great coffin", ("Athletics", "Shift the lid"), ("Crafting", "Find the balance"), sound="mallet"), search("jars", "Food jars"), use("statue", "Loose statue hand", ("Thievery", "Turn the hand"), ("Occultism", "Read the gesture"), sound="lever"), search("slab", "Loose slab"), gather("grave_moss", "Grave moss", "grave_moss"), gather("pale_mushroom", "Pale mushrooms", "pale_mushroom")])
room("ossuary", "When the crypt was full the monks boiled the old bones and built with them.",
     [("bone mounds and shelves", "sorted by kind"), ("copper and scoop", "the monks' work"), ("one skull with a name on it", "the monk who began it")],
     ("Named skull", "They wrote his name on it. The others don't have one."),
     [search("mound", "Bone mound"), use("chest", "Monks' chest", ("Thievery", "Pick the lock"), ("Religion", "Open it with the prayer"), sound="chest"), gather("grave_moss", "Grave moss", "grave_moss"), gather("pale_mushroom", "Pale mushrooms", "pale_mushroom")])
room("flooded_crypt", "The river rose under the crypt and the coffins floated from their places.",
     [("coffins at odd angles", "where the water set them down"), ("tide marks and moss", "it has been higher"), ("wreath on the water", "someone came after the flood")],
     ("Tide mark", "The water stood up to here. Everything floated."),
     [use("coffin", "Wedged coffin", ("Athletics", "Lift it free"), ("Crafting", "Prise the lid"), sound="mallet"), search("silt", "Silt"), gather("grave_moss", "Grave moss", "grave_moss"), gather("pale_mushroom", "Pale mushrooms", "pale_mushroom")])
room("mourners_chapel", "Families sat here through the night before a burial, each in its own pew.",
     [("pews with names cut in them", "one for each family"), ("altar with candle stubs", "the night was long"), ("one pew out of its row", "someone left in a hurry")],
     ("Front pew", "Every pew has a family's name cut in it. This one is blank."),
     [search("pew", "Under the pew"), use("box", "Offering box", ("Thievery", "Pick the lock"), ("Religion", "Say the mourners' prayer"), sound="strongbox"), gather("grave_moss", "Grave moss", "grave_moss"), gather("pale_mushroom", "Pale mushrooms", "pale_mushroom")])
room("bone_cellar", "The monks broke up old coffins here, racked the bones and threw the boards in the pit.",
     [("racks of bones", "sorted, until the racks were full"), ("pit of boards and bones", "what was left over"), ("empty coffins by the door", "the next ones to break up"), ("barrow", "it brought the coffins down")],
     ("Bone rack", "Arms on this shelf, legs on that one. Then they ran out of shelves."),
     [search("boards", "Broken coffin"), use("box", "Monks' toolbox", ("Crafting", "Draw the nails"), ("Athletics", "Break the lid"), sound="chest"), gather("grave_moss", "Grave moss", "grave_moss"), gather("pale_mushroom", "Pale mushrooms", "pale_mushroom")])
room("grave_store", "The gravedigger built coffins here and kept the tools dry.",
     [("shave horse and boards", "each lid was made to measure"), ("coffin with a body in it", "the last burial never happened"), ("spades and barrow", "for the digging"), ("chest", "the gravedigger's pay")],
     ("Coffin", "There's someone in this one. They never got as far as the grave."),
     [search("tools", "Tool shelf"), search("barrel", "Nail barrel")])
room("urn_niche", "One branch of the family hid its ashes from the rest, behind a wall that sounds hollow.",
     [("urns on two shelves", "one household"), ("casket on the floor", "the first of them, who paid for the room"), ("candles burnt to stubs", "someone still knew the way last winter")],
     ("Shelf of urns", "The same name on every urn. They didn't want the others to find them."),
     [search("urns", "Sealed urn"), search("casket", "Family casket", "chest")])

# Tomb

room("pyramid_gate", "Grave robbers camped at the gate for a month and paid people in the village not to see them.",
     [("ropes, baskets and a lamp", "the robbers' gear"), ("sand dug from the doorway", "it took them the month"), ("seated kings", "their eyes were gems until the robbers came")],
     ("Seated king", "Someone took the eyes."),
     [search("basket", "Robbers' basket"), use("jar", "Buried jar", ("Athletics", "Dig it out"), ("Survival", "Loosen the sand"), sound="rustle")])
room("throne_hall", "The dead king still holds court, and those who swept his floor lie under it.",
     [("throne and guards", "the court"), ("basins", "guests washed before they spoke"), ("gifts in rows", "each from a town that feared him"), ("brooms by the wall", "the sweepers' last work")],
     ("Row of gifts", "Every town sent something. The cheap ones are at the back."),
     [use("chest", "Tribute chest", ("Thievery", "Pick the lock"), ("Society", "Break the town's seal"), sound="chest"), search("basin", "Basin"), search("gifts", "Smallest gift")])
room("dead_end", "The builders made this false tomb to stop robbers, and it stopped three of them.",
     [("gilt coffin", "plaster under the gold paint"), ("robbers' bones and tools", "the door shut behind them"), ("scratched wall", "they tried to dig")],
     ("Gilt coffin", "Paint on plaster. This whole tomb is a lie."),
     [search("bones", "Robber's bag"), use("coffin", "Gilt coffin", ("Crafting", "Cut the plaster"), ("Athletics", "Break it"), sound="mallet"), use("guard", "Lion statue", ("Thievery", "Find the catch"), ("Occultism", "Read the plinth"), sound="lever"), search("jars", "Gilt jars")])
room("embalming_hall", "Priests washed, dried and wrapped the dead here, eleven at a time in a plague year.",
     [("tables", "one body to each"), ("jars", "each organ had its own"), ("rolls of cloth", "a body takes as much as a sail"), ("salt heaps and basins", "to dry and to wash")],
     ("Embalming table", "The drain in the middle is for what you think it's for."),
     [search("cloth", "Rolls of cloth"), use("jar", "Sealed jar", ("Medicine", "Open it with care"), ("Religion", "Say the rite"), sound="chest")])
room("collapsed_gallery", "The roof came down while painters were at work, and only half of them got out.",
     [("scaffold and paint pots", "the last wall is half done"), ("rubble and broken columns", "the fall"), ("a line of small stones", "names of those under it")],
     ("Half a painting", "The king has no face. They never got that far."),
     [search("pots", "Paint pots"), use("rubble", "Buried chest", ("Athletics", "Lift the stones"), ("Crafting", "Prop it and pull"), sound="chest")])
room("processional_crossing", "Every year the living carried the king's image through here, and they set down whatever they could not carry further.",
     [("litter by the wall", "the image rode on it"), ("dropped flowers and bowls", "offerings on the way"), ("obelisk", "the halfway mark")],
     ("Litter", "Eight people carried this. The handles are worn down."),
     [search("bowls", "Offering bowls"), use("litter", "King's litter", ("Thievery", "Open the seat"), ("Performance", "Bow the way they did"), sound="chest")])

# Desert

room("oasis", "Caravans share this water by an old rule: nobody fights within sight of it.",
     [("water jars and a bucket", "travellers fill up here"), ("camp ring under the palms", "used by a new caravan each week"), ("carved stone with the rule", "in three languages")],
     ("Carved stone", "No blood by the water. It says it three times."),
     [search("palms", "Under the palms"), use("jar", "Buried jar", ("Survival", "Follow the damp"), ("Athletics", "Dig it out"), sound="rustle")])
room("canyon_pass", "Bandits rolled rocks on a caravan here and took everything but the cart.",
     [("wrecked cart and spilled goods", "the caravan"), ("rocks on the road", "they came from the ledge above"), ("graves by the wall", "the next caravan dug them")],
     ("Broken cart", "No arrows. The rocks did all of it."),
     [search("cart", "Under the cart"), use("ledge", "Bandits' ledge", ("Athletics", "Climb up"), ("Acrobatics", "Jump for it"), sound="pickup")])
room("caravan_stop", "Traders stop here on the way to the coast, and today they left in a hurry.",
     [("stalls and jars", "the market"), ("well", "the reason for the stop"), ("tea still on a table", "they left today"), ("cart half loaded", "whoever owned it is late")],
     ("Tea glasses", "Still warm. They can't be far."),
     [search("hay", "Hay cart"), use("till", "Trader's box", ("Thievery", "Pick the lock"), ("Deception", "Try the usual hiding place"), sound="strongbox")])

room("root_hollow", "The roots of the great trees come through the roof here, and the damp feeds everything that glows.",
     [("roots down the walls", "the wood is right overhead"), ("glowing mushrooms", "they feed on the roots")],
     ("Roots", "We're right under the old trees."),
     [search("roots", "Between the roots"), search("shrooms", "Glowing mushrooms")])

# Forest

room("pond_clearing", "A fisher from the village comes here for eels and mends traps on the bank.",
     [("short stage with a bucket", "the fisher stands here to lift the traps"), ("eel traps drying", "one is always being mended"), ("log seat and cold fire", "eels cook quickly"), ("lilies, reeds and iris", "still water")],
     ("Eel trap", "Still wet. The fisher was here this morning."),
     [search("log", "Hollow log"), use("trap", "Sunken trap", ("Athletics", "Haul it in"), ("Survival", "Hook the line"), sound="step_water"), search("bucket", "Fisher's bucket"), gather("herbs", "Bankside herbs", "herbs"), gather("ironwork", "Broken axle", "ironwork"), gather("resin", "Bleeding stump", "resin"), gather("rare", "Rare herbs", "rare_herbs")])
room("hollow_grove", "Something large slept under the great trees, and charcoal burners left when they found the bed.",
     [("nest of branches", "far too big for a bear"), ("burners' shelter and cold heap", "they left the last load"), ("scratched trunks", "at twice a person's height")],
     ("Scratched trunk", "I can't reach the lowest one."),
     [search("shelter", "Burners' shelter"), use("hollow", "Hollow trunk", ("Nature", "Check for wasps"), ("Athletics", "Reach right in"), sound="rustle"), gather("hardwood", "Oak bough", "hardwood"), gather("resin", "Bleeding stump", "resin"), gather("rare", "Rare herbs", "rare_herbs")])
room("ruined_shrine", "Villagers prayed here until the roof fell, and one of them still sweeps the steps.",
     [("altar with fresh flowers", "someone still comes"), ("broom", "the steps are clean"), ("fallen columns and ivy", "the roof fell a hundred years ago")],
     ("Fresh flowers", "Picked today. Somebody still prays here."),
     [search("ivy", "Behind the ivy"), use("altar", "Altar step", ("Religion", "Kneel and look"), ("Crafting", "Lift the stone"), sound="chest"), gather("resin", "Bleeding stump", "resin"), gather("rare", "Rare herbs", "rare_herbs")])
room("beast_den", "A beast brings its kills down here to eat, and some of them carried purses.",
     [("den and bed", "where it sleeps"), ("bones and torn cloth", "its kills"), ("drag marks", "from the wood to the den")],
     ("Torn cloak", "Good cloth. This one didn't come here on foot."),
     [search("cloak", "Chewed pack"), use("bed", "Beast's bed", ("Stealth", "Reach in without a sound"), ("Survival", "Rake it out"), sound="rustle"), search("bones", "Bone heap")])
room("sunken_lane", "Carts wore this lane down between its banks until one broke an axle and closed it.",
     [("broken cart", "it was cheaper to leave it"), ("ruts", "two hundred years of carts"), ("roots in the bank", "the lane cut them bare"), ("wayside shrine", "for a safe road")],
     ("Ruts", "Knee deep. Carts have used this lane for longer than there's been a map of it."),
     [search("shrine", "Wayside shrine"), use("cart", "Cart box", ("Thievery", "Pick the lock"), ("Athletics", "Break the lid"), sound="strongbox"), gather("resin", "Bleeding stump", "resin"), gather("rare", "Rare herbs", "rare_herbs")])
room("woodcutters_yard", "The woodcutters stopped work at noon and hid the axes, because something was in the trees.",
     [("stumps, logs and racks", "their trade"), ("dinner on a log", "left at noon"), ("no axes", "hidden, so that nobody could use them")],
     ("Dinner", "Bread, cheese, two bites gone. They got up and ran."),
     [search("logs", "Log stack"), use("chest", "Tool chest", ("Thievery", "Pick the lock"), ("Crafting", "Lift the hinges"), sound="chest"), gather("herbs", "Nettles", "herbs"), gather("ironwork", "Iron rods", "ironwork"), gather("resin", "Bleeding stump", "resin"), gather("rare", "Rare herbs", "rare_herbs")])
room("old_graveyard", "The village that buried its dead here is gone, but one grave is new.",
     [("headstones in rows", "the village"), ("new grave with a spade", "someone was here this week"), ("mausoleum", "the one rich family"), ("fallen wall", "nobody has mended it")],
     ("New grave", "The village is gone. So who dug this?"),
     [use("grave", "Turned earth", ("Religion", "Ask leave first"), ("Athletics", "Dig"), sound="mallet"), search("wall", "Fallen wall"), search("flowers", "Dead flowers"), gather("resin", "Bleeding stump", "resin"), gather("rare", "Rare herbs", "rare_herbs")])

room("forest_path", "The path the fallen trunk closed. Nobody had walked it for years.",
     [("ruts gone soft", "carts used it once"), ("cairn with a mark", "a sign for the way home"), ("roots over the path", "the trees took it back")],
     ("Waymark", "An arrow, and it points back the way we came."),
     [search("log", "Rotten log"), search("cairn", "Under the waymark")])
room("windfall", "One storm brought down the biggest oak in the wood, and nothing has grown in its place yet.",
     [("fallen oak", "wider than a cart"), ("torn roots", "they brought the earth up with them"), ("broken boughs", "they fell with the trunk")],
     ("Fallen oak", "It took its own roots with it."),
     [search("roots", "Under the roots"), search("bough", "Broken bough"), gather("hardwood", "Oak bough", "hardwood"), gather("resin", "Bleeding stump", "resin"), gather("rare", "Rare herbs", "rare_herbs")])
room("hidden_glade", "A spring rises here behind the thickets, with mushrooms all the way round it.",
     [("spring", "it never froze"), ("ring of mushrooms", "older than the path"), ("flat stone", "someone used to sit here")],
     ("Ring of mushrooms", "A full ring. Don't step inside."),
     [search("ring", "Mushroom ring"), search("stone", "Under the flat stone")])
room("cave_steps", "The wood ends at a rock face, and something has worn a way down under it.",
     [("clawed trunk", "a beast marks its door"), ("drag marks", "it takes its kills below"), ("bones", "it doesn't always wait")],
     ("Claw marks", "Fresh sap in them. It came through today."),
     [search("bones", "Bone heap"), search("rocks", "Loose rocks"), gather("resin", "Bleeding trunk", "resin"), gather("rare", "Rare herbs", "rare_herbs")])

# Snow

room("frozen_lake", "Fishers cut holes in the ice each winter, and one hut never came back off it.",
     [("two fishing holes with stools and a bucket", "the fishers sat here"), ("sled with a catch", "too heavy for one person"), ("cracks in the ice", "where the hut went in"), ("roof edge in the ice", "the hut")],
     ("Roof in the ice", "That's a roof down there."),
     [search("sled", "Sled"), use("line", "Frozen line", ("Athletics", "Haul it up"), ("Survival", "Chip it free"), sound="step_water"), search("bucket", "Fishing bucket")])
room("snowfield", "A mail rider lost the road in a storm and marked the way back with everything in the bags.",
     [("line of dropped bags and staves", "the rider's trail"), ("snowed-over cairn", "the road, two paces to the left")],
     ("Marker staff", "The road's right there. Two more steps and they'd have been safe."),
     [search("bag", "Mail bag"), use("drift", "Drifted cairn", ("Athletics", "Dig it out"), ("Survival", "Find the hollow side"), sound="rustle")])
room("mountain_pass", "The pass has a stone hut for travellers, and this winter the snow took its roof.",
     [("walls of the hut", "the shelter"), ("sled and woodpile", "someone waited here"), ("rope along the ledge", "to hold in a wind")],
     ("Woodpile", "Half of it's burned. They waited a long time."),
     [search("wood", "Loaded sled"), use("box", "Shelter box", ("Crafting", "Thaw the lock"), ("Athletics", "Break the ice off"), sound="chest")])
room("snowbound_camp", "A trade party waited out the snow here and ate the horses first.",
     [("wagons in a ring", "a wall against the wind"), ("harness with no horses", "they ate them"), ("crates burned for heat", "the goods went next")],
     ("Empty harness", "Harness for six. I don't see any horses."),
     [search("wagon", "Under the wagon"), use("chest", "Trader's chest", ("Thievery", "Pick the lock"), ("Athletics", "Break the lid"), sound="strongbox")])
room("frozen_river", "The bridge keeper salts the planks each morning and keeps a pole for anyone who falls in.",
     [("salt barrel and broom", "the keeper's work"), ("long pole on hooks", "to reach the open water"), ("holes in the ice", "where people did fall")],
     ("Long pole", "To pull people out. The end's been gripped a lot."),
     [search("barrel", "Salt barrel"), use("ice", "Bag in the ice", ("Athletics", "Break it out"), ("Survival", "Chip it free"), sound="mallet")])

# Swamp

room("causeway", "Soldiers built this road through the marsh in one summer, and the marsh has taken a yard of it every year since.",
     [("knight statue", "the officer who built it"), ("mile stone and broken kerbs", "army work"), ("planks over the gaps", "locals mend what they need"), ("sunk cart wheel", "it left the road in the dark")],
     ("Stone knight", "He built the road. The marsh is taking it back."),
     [search("wheel", "Sunk cart"), use("base", "Statue base", ("Society", "Read the plate"), ("Crafting", "Lift the plate"), sound="chest"), search("rushes", "Bent rushes")])
room("sunken_ruin", "A river temple sank a little each year, and the priests raised the floor until they ran out of stone.",
     [("three floors, one on another", "the priests' work"), ("statues in water", "the first floor"), ("frogs' eggs and lilies", "the marsh's work")],
     ("Three floors", "They built the floor up three times. It kept sinking."),
     [search("wall", "Wall stub"), use("font", "Sunken font", ("Religion", "Know where to feel"), ("Athletics", "Tip it"), sound="step_water")])
room("stilt_house", "A potion maker lives above the water so that the neighbours cannot visit by surprise.",
     [("cauldron and herbs", "the trade"), ("jars on the rail", "each with a label"), ("bell on a cord", "it rings when someone steps on the planks")],
     ("Bell on a cord", "It rings when you step on the planks. She knows we're here."),
     [use("jars", "Labelled jars", ("Medicine", "Pick the useful one"), ("Nature", "Smell them"), sound="pickup"), search("herbs", "Drying herbs"), search("crate", "Under the crate")])
room("reed_maze", "Reed cutters keep the paths open in a pattern that only they know, and tie knots to mark it.",
     [("cut bundles in stooks", "the crop, drying"), ("knotted reeds at the forks", "their signs"), ("cutter's shelter", "bough and reed, big enough for one"), ("duck decoys at the pool", "supper")],
     ("Knotted reeds", "One knot goes left and two go right. I think."),
     [search("shelter", "Cutter's shelter"), use("knots", "Knotted path", ("Survival", "Follow the knots"), ("Nature", "Watch the birds"), sound="rustle"), search("stook", "Reed bundles")])
room("drowned_grove", "The grove stood on dry land until beavers dammed the stream.",
     [("dead trees in water", "drowned at the root"), ("dam", "still kept in repair"), ("fence posts that lead into the water", "this was a field")],
     ("Fence posts", "The fence goes straight into the water. This was someone's field."),
     [search("dam", "Beaver dam"), use("post", "Leaning post", ("Athletics", "Pull it up"), ("Crafting", "Dig round it"), sound="mallet")])
room("mud_island", "People leave gifts here for what lives in the mud, and it leaves the bones.",
     [("skull poles", "a warning, or a thank-you"), ("gifts at the edge", "nobody goes further"), ("bones in the mud", "some did")],
     ("Gifts", "Bread, beads, a doll. They're feeding it."),
     [search("gifts", "Muddy gifts"), use("mud", "Something in the mud", ("Athletics", "Pull it out"), ("Survival", "Probe with a pole"), sound="rustle"), search("bones", "Bones"), search("log", "Hollow log")])


# Farm. The finds of kind "gather" only show on a trip from the homestead.

room("farmyard", "The family loaded the cart, took the horse and never came back for the rest.",
     [("barn with one whole wall", "three winters without a roof"), ("loaded cart with no horse", "they left with the horse alone"), ("well under a rotten cover", "still sweet"), ("field gone to turnips and weeds", "it seeds itself")],
     ("Well", "The cover's gone, but the water smells clean."),
     [search("hay", "Hay in the corner"), search("cart", "Loaded cart"), gather("seeds", "Wild turnips", "turnip_seed"), gather("herbs", "Nettles", "herbs")])
room("barn_interior", "Whoever kept this barn swept it before leaving. Something has nested in the stalls since.",
     [("hay in the loft", "the last cutting"), ("four stalls", "two cows, a horse and a calf"), ("plough and harness", "too heavy to carry off")],
     ("Stall", "Four stalls, and a small one for a calf."),
     [search("heap", "Hay heap"), search("sacks", "Sacks in the loft"), gather("ironwork", "Old horseshoes", "ironwork")])
room("mill_stream", "The mill ground for three farms. The wheel broke in a flood and nobody was left to mend it.",
     [("wheel with two paddles gone", "the flood"), ("millstones by the door", "taken out to be dressed"), ("sacks at the wall", "never collected")],
     ("Mill wheel", "Two paddles gone, and the rest would still turn."),
     [search("trap", "Eel trap"), search("stones", "Millstones"), gather("herbs", "Streamside herbs", "herbs"), gather("grain", "Seed basket", "carrot_seed"), gather("ironwork", "Iron rods", "ironwork")])
room("old_orchard", "The trees still fruit each year, and boars and birds are the only ones who pick it.",
     [("trees in rows", "planted by hand"), ("ladder and baskets", "left in the middle of a harvest"), ("fallen trunk", "last winter's storm"), ("shelter against the far wall", "a picker slept here")],
     ("Picking ladder", "They stopped halfway up the tree."),
     [search("shelter", "Picker's shelter"), search("basket", "Apple baskets"), gather("herbs", "Orchard herbs", "herbs"), gather("seeds", "Seed basket", "potato_seed"), gather("ironwork", "Old plough", "ironwork")])
room("root_cellar", "The farm kept its winter food here. Roots have come through the wall, and so has something else.",
     [("shelves of jars", "three years of preserves"), ("sacks and a lantern", "somebody sorted potatoes here last week"), ("boarded gap behind the roots", "older than the farm")],
     ("Shelves", "Plums, beans, more plums. Someone labelled every jar."),
     [search("jars", "Jars at the back"), search("sacks", "Potato sacks"), search("tunnel", "Boarded wall", sound="mallet"), gather("herbs", "Dried herbs", "herbs"), gather("seeds", "Seed potatoes", "potato_seed"), gather("ironwork", "Old plough", "ironwork")])
room("farm_lane", "The lane runs past every farm. Carts wore it down, and then the carts stopped.",
     [("field walls with gaps", "sheep push through where stones fell"), ("gate off its post", "somebody lifted it away"), ("logs by the lane", "cut for a winter nobody stayed for")],
     ("Gate", "Somebody lifted this off its hinges and carried it here."),
     [search("wall", "Gap in the wall"), search("logs", "Log pile")])
room("pigsty", "Two sows and their litters lived here. The pigs got out by themselves and still come back for the mud.",
     [("two walled pens", "one for each sow"), ("trough and barrels", "fed twice a day"), ("fresh mud", "something still sleeps in it")],
     ("Trough", "Dry for years. The mud round it is fresh."),
     [search("straw", "Wet straw"), search("barrel", "Swill barrel"), gather("herbs", "Nettles", "herbs"), gather("seeds", "Wild turnips", "turnip_seed"), gather("ironwork", "Old horseshoes", "ironwork")])
room("hay_meadow", "They cut the hay, stacked it and left before it was carted home.",
     [("five haystacks", "one good summer"), ("handcart and rakes", "left where the work stopped"), ("long grass between", "never cut again")],
     ("Haystack", "Dry inside. Someone has slept in it."),
     [search("cart", "Handcart"), search("stack", "Loose hay"), gather("herbs", "Meadow herbs", "herbs"), gather("seeds", "Seed basket", "carrot_seed"), gather("ironwork", "Broken axle", "ironwork")])
room("byre", "Eight cows wintered here. The farm sold them one at a time, until there were none.",
     [("stalls on both sides", "a cow to each"), ("hay in the middle", "carried in from the meadow"), ("harness on the wall", "nobody wanted to buy it")],
     ("Stall", "Eight stalls, and a name cut in each post."),
     [search("hay", "Hay pile"), search("crate", "Milking crate"), gather("herbs", "Dried herbs", "herbs"), gather("seeds", "Seed potatoes", "potato_seed"), gather("ironwork", "Iron rods", "ironwork")])
room("walled_garden", "The farmer's wife grew herbs here behind a hedge, where the goats could not get in.",
     [("apple tree in the middle", "older than the house"), ("low walls round the beds", "they kept the soil in"), ("bench in the sun", "for one person")],
     ("Apple tree", "Nobody planted this in a row. It was here first."),
     [search("bed", "Herb bed"), search("bench", "Under the bench")])
