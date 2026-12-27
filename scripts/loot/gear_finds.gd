class_name GearFinds
extends RefCounted
## Weapons and armour on the creatures you kill beyond the Wall.
##
##   GearFinds.on_kill(mob, rng) -> item id or &""
##
## The first find comes once per hero, between kill FIRST_FROM and FIRST_BY: a
## weapon you fight with already, plainly better than any you own. Left lying, it
## comes again; taking it brings the card (Notices, FindCard). After it every
## kill has a small chance, and nobody goes NO_LUCK kills with nothing at all.
## Kept with the hero (PlayerData.gear_dry, first_find, first_card). Your kills and
## your companions' count, bosses don't: they bring their own (BossFight.bonus_loot).

const FIRST_FROM := 6
const FIRST_BY := 12
const FIRST_AT_MOST := 1.5         # times as strong as yours; the shops keep the best
const CHANCE := 0.015
const CHANCE_ELITE := 0.2
const NO_LUCK := 60
## How good, by the tier the creature's level gives: the share of finds from tier
## 1, 2, 3... Mostly the tier below: the top of each is for chests and bosses, and
## a level 40 fight must not pay in legendaries (tests/economy_test.gd). An elite
## has the better of two.
const TIERS := {1: [0.7, 0.3], 2: [0.5, 0.5], 3: [0.0, 0.9, 0.1], 4: [0.0, 0.7, 0.29, 0.01], 5: [0.0, 0.8, 0.19, 0.01]}
## What each class likes to hold, for the first find.
const HANDY := {
	"shadow": ["dagger", "saber", "rapier"],
	"life": ["spear", "mace"],
	"metal": ["longsword", "hammer", "mace"],
	"water": ["spear", "halberd", "rapier"],
	"dragon": ["axe", "greatsword", "maul"],
	"apothecary": ["dagger", "rapier", "axe"],
}


static var gift := false            # what on_kill gave last is the first find


static func on_kill(mob: Node, rng: RandomNumberGenerator) -> StringName:
	gift = false
	if bool(mob.get("is_boss")):
		return &""
	PlayerData.gear_dry += 1
	var tier := EconomyBalance.gear_tier_for_level(int(mob.get("level")))
	if not PlayerData.first_find and not _lies_there():
		# As likely at every kill from the first to the last of them.
		if PlayerData.gear_dry < FIRST_FROM or rng.randf() * (FIRST_BY + 1 - PlayerData.gear_dry) >= 1.0:
			return &""
		gift = true
		PlayerData.gear_dry = 0
		var id := first_find(tier, rng)
		return id if id != &"" else _any(tier, rng)
	var elite := str(mob.get("elite")) != ""
	var chance := CHANCE_ELITE if elite else CHANCE
	if PlayerData.gear_dry < NO_LUCK and rng.randf() >= chance:
		return &""
	PlayerData.gear_dry = 0
	var got := _any(tier, rng)
	if elite:
		var other := _any(tier, rng)
		return other if int(ItemCatalog.get_item(other).value) > int(ItemCatalog.get_item(got).value) else got
	return got


## It is yours now. Call it before it is in the pack: the card says what it does better than what you had.
static func taken(id: StringName) -> void:
	if PlayerData.first_find:
		return
	PlayerData.first_find = true
	PlayerData.first_card = {"id": id, "why": GearCompare.why(id)}


static func _lies_there() -> bool:
	for b in (Engine.get_main_loop() as SceneTree).get_nodes_in_group("loot_bags"):
		if b is LootBag and (b as LootBag).find != &"":
			return true
	return false


static func _any(tier: int, rng: RandomNumberGenerator) -> StringName:
	var shares: Array = TIERS[tier]
	var x := rng.randf()
	for i in shares.size():
		x -= float(shares[i])
		if x < 0.0:
			return StringName(ItemCatalog.random_drop(i + 1, "", rng))
	return StringName(ItemCatalog.random_drop(shares.size(), "", rng))


## A weapon of the kind you fight with, else a piece of armour; better than all
## you wear and carry. &"" when you own better than these creatures have.
static func first_find(tier: int, rng: RandomNumberGenerator) -> StringName:
	var me := String(PlayerChoice.class_id)
	var liked: Array[StringName] = []
	var weapons: Array[StringName] = []
	var armour: Array[StringName] = []
	for name in ItemCatalog.drops_of(maxi(tier, 2)):
		var it := ItemCatalog.get_item(name)
		if not it.class_affinity in ["", me]:
			continue
		if it.kind == "armor":
			armour.append(StringName(name))
		elif it.slot == "main_hand":
			(liked if it.weapon_type in HANDY.get(me, []) else weapons).append(StringName(name))
	# Weighing a weapon takes a while and this is the moment of a kill: the
	# first that will do, in any order, instead of all that would.
	for pool: Array[StringName] in [liked, weapons, armour]:
		while not pool.is_empty():
			var id: StringName = pool.pop_at(rng.randi_range(0, pool.size() - 1))
			if GearCompare.beats_worn(id) and GearCompare.beats_bag(id) \
					and (ItemCatalog.get_item(id).kind == "armor" or GearCompare.gain(id) <= FIRST_AT_MOST):
				return id
	return &""
