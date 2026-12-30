class_name Stash
extends RefCounted
## Safe storage in the outpost: items and gold that never leave town.
## Whatever you carry beyond the Wall can be lost when you die (the loot
## rule); what sits in storage cannot.
##
## These stores share this code:
##   STASH  your rented space at the Stash House (StorehouseLease: weekly
##          rent, size by tier, sealed while the rent is unpaid),
##          SaveGame.extra["stash"] = {"items": [{id, count}], "gold": int}
##   HOME   the trunk in the hall of your manor (Homestead), SaveGame.extra["home_store"], same shape.
##          Without a manor it only gives back what an old plot held.
##   "manor/<slot>/<n>"   a chest bought for a room of the manor (Homestead.has_chest).
##   LILY   the chest at the foot of Lily's bed (Apothecary only,
##          scripts/housing/lily/lily_life.gd), SaveGame.extra["lily_chest"].
##   WAKE   the chest in your house in Candlewake, beyond the Wall (a reward,
##          scripts/quests/towns/), SaveGame.extra["wake_chest"].
##
##     Stash.deposit(bag_index, count, where)    # "" or a reason
##     Stash.withdraw(stash_index, count, where)
##     Stash.deposit_gold(n, where) / Stash.withdraw_gold(n, where)
##     Stash.deposit_all_loot(where)             # every "loot"/"map"/"relic" item
##     Stash.move_all(STASH, HOME)               # the keeper's cart
## `where` defaults to STASH everywhere.

const STASH := "stash"
const HOME := "home"
const LILY := "lily"
const LILY_ROOM := 30        # stacks her own chest holds
const WAKE := "wake"
const WAKE_ROOM := 40
## The most any store can hold (a strongroom holds 70).
const CAPACITY := 100
const LOOT_KINDS := ["loot", "map", "relic"]


static func items(where := STASH) -> Array:
	return _data(where).items


static func gold(where := STASH) -> int:
	return int(_data(where).gold)


static func used(where := STASH) -> int:
	return items(where).size()


## Stacks this store may hold now (rent tier or what you have built).
static func capacity(where := STASH) -> int:
	if where == HOME:
		return Homestead.capacity()
	if where.begins_with("manor/"):
		return Homestead.CHEST if Homestead.has_chest(where) else 0
	if where == LILY:
		return LILY_ROOM
	if where == WAKE:
		return WAKE_ROOM
	return StorehouseLease.capacity()


## "" if you may use the store now, else why not.
static func access_error(where := STASH) -> String:
	if where == HOME:
		return "" if Homestead.owns() or used(HOME) > 0 or gold(HOME) > 0 else "You have no manor to keep things in yet."
	if where.begins_with("manor/"):
		return "" if Homestead.has_chest(where) else "There is no chest here."
	if where == LILY or where == WAKE:
		return ""
	if not StorehouseLease.has_lease():
		return "You don't rent any space at the Stash House."
	if StorehouseLease.is_sealed():
		return "Your space is sealed until the rent is paid."
	return ""


static func deposit(bag_index: int, count := 1, where := STASH) -> String:
	var err := access_error(where)
	if err != "":
		return err
	if bag_index < 0 or bag_index >= PlayerData.bag.size():
		return "Nothing there."
	var e: Dictionary = PlayerData.bag[bag_index]
	var id: StringName = e.id
	var n := mini(count, int(e.count))
	if PlayerData.is_favorite(id):
		return PlayerData.favorite_error(id)
	if not _can_take(id, where):
		return "No room: %d of %d spaces used." % [used(where), capacity(where)]
	if not _stacks(id):
		n = mini(n, capacity(where) - used(where))
	e.count -= n
	if e.count <= 0:
		PlayerData.bag.remove_at(bag_index)
	_add(id, n, where)
	_changed()
	return ""


static func withdraw(stash_index: int, count := 1, where := STASH) -> String:
	var err := access_error(where)
	if err != "":
		return err
	var list := items(where)
	if stash_index < 0 or stash_index >= list.size():
		return "Nothing there."
	var e: Dictionary = list[stash_index]
	var id: StringName = StringName(e.id)
	var n := mini(count, int(e.count))
	var stacks := _stacks(id)
	if not stacks and PlayerData.bag.size() + n > PlayerData.bag_capacity:
		n = PlayerData.bag_capacity - PlayerData.bag.size()
	if n <= 0 or (stacks and PlayerData.count_of(id) == 0 and PlayerData.bag.size() >= PlayerData.bag_capacity):
		return "Your pack is full."
	e.count -= n
	if e.count <= 0:
		list.remove_at(stash_index)
	PlayerData.add_item(id, n)
	_changed()
	return ""


static func deposit_gold(amount: int, where := STASH) -> String:
	var err := access_error(where)
	if err != "":
		return err
	amount = mini(amount, PlayerData.gold)
	if amount <= 0:
		return "You have no gold to store."
	PlayerData.spend_gold(amount)
	_data(where).gold = gold(where) + amount
	_changed()
	return ""


static func withdraw_gold(amount: int, where := STASH) -> String:
	var err := access_error(where)
	if err != "":
		return err
	amount = mini(amount, gold(where))
	if amount <= 0:
		return "There is no gold stored here."
	_data(where).gold = gold(where) - amount
	PlayerData.add_gold(amount, false)   # counted when it was earned
	_changed()
	return ""


## Stores every loot/map/relic item in the bag. Returns how many items moved.
static func deposit_all_loot(where := STASH) -> int:
	if access_error(where) != "":
		return 0
	var moved := 0
	for i in range(PlayerData.bag.size() - 1, -1, -1):
		var e: Dictionary = PlayerData.bag[i]
		if not PlayerData.item(e.id).kind in LOOT_KINDS:
			continue
		var n := int(e.count)
		if deposit(i, n, where) == "":
			moved += n
	return moved


## Stores one pile of the bag (ItemPiles) as far as there is room; favourites and
## story things stay. Returns how many items moved.
static func deposit_pile(pile: String, where := STASH) -> int:
	if access_error(where) != "":
		return 0
	var moved := 0
	for i in range(PlayerData.bag.size() - 1, -1, -1):
		var e: Dictionary = PlayerData.bag[i]
		var it := PlayerData.item(e.id)
		if it.kind == "quest" or ItemPiles.of(it) != pile:
			continue
		var n := int(e.count)
		if deposit(i, n, where) == "":
			moved += n
	return moved


## Takes one pile out of the store, as far as the pack has room.
static func withdraw_pile(pile: String, where := STASH) -> int:
	if access_error(where) != "":
		return 0
	var moved := 0
	for i in range(items(where).size() - 1, -1, -1):
		var e: Dictionary = items(where)[i]
		if ItemPiles.of(PlayerData.item(StringName(e.id))) != pile:
			continue
		var n := int(e.count)
		if withdraw(i, n, where) == "":
			moved += n
	return moved


## Moves everything that fits (and all the gold) from one store to another,
## without going through the pack. Returns how many items moved.
static func move_all(from: String, to: String) -> int:
	if access_error(from) != "" or access_error(to) != "":
		return 0
	var moved := 0
	var list := items(from)
	for i in range(list.size() - 1, -1, -1):
		var e: Dictionary = list[i]
		var id := StringName(e.id)
		if not _can_take(id, to):
			continue
		var n := int(e.count)
		_add(id, n, to)
		list.remove_at(i)
		moved += n
	var g := gold(from)
	if g > 0:
		_data(from).gold = 0
		_data(to).gold = gold(to) + g
	_changed()
	return moved


## What the bag is worth if you die beyond the Wall (items + gold).
static func at_risk_value() -> int:
	var v := PlayerData.gold
	for e in PlayerData.bag:
		var it := PlayerData.item(e.id)
		if it.kind != "ammo":      # arrows stay on you
			v += int(it.get("value", 0)) * int(e.count)
	return v


## Relics kept in a store (for the display shelves at home).
static func relics(where := STASH) -> Array:
	var out := []
	for e in items(where):
		var it := PlayerData.item(StringName(e.id))
		if it.get("kind", "") == "relic":
			out.append(it)
	return out


## Puts an item in the trunk at home whether or not there is room (a room was refitted).
static func put_away(id: StringName) -> void:
	_add(id, 1, HOME)
	_changed()


static func _stacks(id: StringName) -> bool:
	return PlayerData.item(id).kind in PlayerData.STACKING


static func _can_take(id: StringName, where := STASH) -> bool:
	if _stacks(id):
		for e in items(where):
			if StringName(e.id) == id:
				return true
	return used(where) < capacity(where)


static func _add(id: StringName, n: int, where := STASH) -> void:
	var list := items(where)
	if _stacks(id):
		for e in list:
			if StringName(e.id) == id:
				e.count += n
				return
		list.append({"id": String(id), "count": n})
	else:
		for i in n:
			list.append({"id": String(id), "count": 1})


static func _data(where := STASH) -> Dictionary:
	var key: String = {HOME: "home_store", LILY: "lily_chest", WAKE: "wake_chest"}.get(where, where if where.begins_with("manor/") else "stash")
	if not SaveGame.extra.has(key) or not SaveGame.extra[key] is Dictionary:
		SaveGame.extra[key] = {"items": [], "gold": 0}
	var d: Dictionary = SaveGame.extra[key]
	if not d.has("items"):
		d["items"] = []
	if not d.has("gold"):
		d["gold"] = 0
	return d


static func _changed() -> void:
	PlayerData.notifier.changed.emit("items")
	PlayerData.notifier.changed.emit("gold")
