class_name GearCompare
extends RefCounted
## Is this better than what you wear? The green arrow on bag slots, shop rows and
## picked-up loot. Only says yes when it is plain:
##   weapons   against the best you carry ready of the same family (blades and blunt,
##             bows and crossbows, staves and wands, shields), on WeaponBalance's scale;
##   armour    more armour than the piece in that place;
##   anything  against an empty place.

const MARGIN := 1.05       # a hair better is not worth an arrow


static func beats_worn(id: StringName) -> bool:
	if id == &"":
		return false
	var it := PlayerData.item(id)
	var slot: String = it.get("slot", "")
	if slot == "" or not slot in PlayerData.SLOTS or it.kind == "outfit":
		return false
	if slot in PlayerData.HANDS:
		return _beats_weapon(id, it, slot)
	if not PlayerData.equipment.has(slot):
		return true
	var mine := PlayerData.item(PlayerData.equipment[slot])
	return float(it.stats.get("armor", 0)) > float(mine.stats.get("armor", 0))


static func _beats_weapon(id: StringName, it: Dictionary, slot: String) -> bool:
	var best := _best_ready(_family(it))
	if best >= 0.0:
		return _power(id) > best * MARGIN
	if PlayerData.equipment.has(slot):
		return false             # another way of fighting, not a better one
	var main := StringName(str(PlayerData.equipment.get("main_hand", "")))
	return slot == "main_hand" or main == &"" or not PlayerData.item(main).get("two_handed", false)


## In a few words, what it does better than yours: "Damage 21, yours 14".
static func why(id: StringName) -> String:
	var it := PlayerData.item(id)
	var mine := {}
	if it.slot in PlayerData.HANDS:
		var best := _best_ready(_family(it))
		mine = PlayerData.item(_best_id) if best >= 0.0 else {}
	elif PlayerData.equipment.has(it.slot):
		mine = PlayerData.item(PlayerData.equipment[it.slot])
	if not mine.is_empty():
		for k: String in ["damage", "magic", "armor", "block", "speed", "crit", "range"]:
			var now := float(it.stats.get(k, 0.0))
			var was := float(mine.stats.get(k, 0.0))
			if now > was and was > 0.0:
				return "%s %s, yours %s" % [PlayerData.STAT_NAMES[k], _number(now), _number(was)]
	return "Better than yours" if not mine.is_empty() else ""


static func _number(v: float) -> String:
	return str(roundi(v)) if absf(v - roundf(v)) < 0.01 else "%.2f" % v if v < 1.0 else "%.1f" % v


static var _best_id := &""      # whose strength _best_ready gave last


## The strongest of a family in your weapon slots, -1 without one.
static func _best_ready(family: String) -> float:
	var best := -1.0
	for i in PlayerData.weapon_sets.size():
		var held := PlayerData.hands_of(i)
		for hand in held:
			var other := StringName(str(held[hand]))
			if _family(PlayerData.item(other)) == family and _power(other) > best:
				best = _power(other)
				_best_id = other
	return best


## Better than everything of its place in the bag, too.
static func beats_bag(id: StringName) -> bool:
	var it := PlayerData.item(id)
	for e: Dictionary in PlayerData.bag:
		var other := PlayerData.item(StringName(str(e.id)))
		if other.get("slot", "") != it.slot:
			continue
		if it.slot in PlayerData.HANDS:
			if _family(other) == _family(it) and _power(id) <= _power(StringName(str(e.id))) * MARGIN:
				return false
		elif float(it.stats.get("armor", 0)) <= float(other.stats.get("armor", 0)):
			return false
	return true


## How many times as strong as the best of its family you carry ready (1 = none to compare).
static func gain(id: StringName) -> float:
	var best := _best_ready(_family(PlayerData.item(id)))
	return _power(id) / best if best > 0.0 else 1.0


static func _family(it: Dictionary) -> String:
	var type: String = it.get("weapon_type", "")
	if type in WeaponData.RANGED_KINDS:
		return "ranged"
	if type in WeaponData.MAGIC_KINDS:
		return "magic"
	return "shield" if type == "shield" else "melee"


static var _powers := {}     # the catalogue never changes while the game runs


static func _power(id: StringName) -> float:
	if not _powers.has(id):
		_powers[id] = float(WeaponBalance.rating(id).get("power", 0.0))
	return _powers[id]
