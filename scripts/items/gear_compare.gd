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
	var family := _family(it)
	var best := -1.0
	for i in PlayerData.weapon_sets.size():
		var held := PlayerData.hands_of(i)
		for hand in held:
			var other := StringName(str(held[hand]))
			if _family(PlayerData.item(other)) == family:
				best = maxf(best, _power(other))
	if best >= 0.0:
		return _power(id) > best * MARGIN
	if PlayerData.equipment.has(slot):
		return false             # another way of fighting, not a better one
	var main := StringName(str(PlayerData.equipment.get("main_hand", "")))
	return slot == "main_hand" or main == &"" or not PlayerData.item(main).get("two_handed", false)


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
