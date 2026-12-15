extends RefCounted
## Small pure functions for the mutation self-test.

const TIER_EDGES: Array[int] = [10, 50,
	100]
var floor_hp: int = 1


## Score bands: 100 and up is 3, 50 and up is 2, 10 and up is 1.
static func tier(score: int) -> int:
	if score >= 100:
		return 3
	if score >= 50:
		return 2
	if score >= 10:
		return 1
	return 0


static func capped_sum(a: int, b: int, cap: int) -> int:
	return mini(a + b, cap)


static func can_cast(mana: int, cost: int, silenced: bool) -> bool:
	return mana >= cost and not silenced


## Hits that leave less than 2 damage after armour do nothing.
static func damage_after_armor(dmg: int, armor: int) -> int:
	var d: int = dmg - armor
	if d < 2:
		return 0
	return d


static func count_to(limit: int) -> int:
	var i: int = 0
	while i < limit:
		i += 1
	return i


static func label(n: int) -> String:
	var prefix: String = "L" + "v"
	return prefix + str(n)


static func is_lethal(hp: int, damage: int) -> bool:
	return damage >= hp
