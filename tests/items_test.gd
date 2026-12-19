extends SceneTree
## Headless check of the item catalog, every model builder and Equipment.
##   godot --headless --path . --script res://tests/items_test.gd

const KINDS := ["weapon", "armor"]
const SLOTS := ["main_hand", "off_hand", "head", "chest", "hands", "legs", "feet"]
const MOVESETS := ["sword", "dagger", "greatsword", "axe", "hammer", "mace", "spear", "crossbow", "staff", "wand", "shield", "bow"]
const DAMAGE := ["slash", "blunt", "pierce", "magic", "fire", "frost", "shadow"]

var _fails := 0


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails += 1
		printerr("FAIL: ", msg)


func _initialize() -> void:
	var ids := ItemCatalog.all_ids()
	_check(ids.size() >= 100, "expected 100+ items, got %d" % ids.size())
	var seen := {}
	var counts := {}
	for id in ids:
		var it := ItemCatalog.get_item(id)
		_check(not seen.has(id), "duplicate " + id)
		seen[id] = true
		for k in ["id", "name", "kind", "slot", "rarity", "weapon_type", "stats", "value", "weight", "description", "icon"]:
			_check(it.has(k), "%s missing %s" % [id, k])
		_check(it.kind in KINDS, id + " kind")
		_check(it.slot in SLOTS, id + " slot " + str(it.slot))
		_check(it.rarity in ItemCatalog.RARITIES, id + " rarity")
		_check(int(it.value) > 0, id + " value")
		for sk in it.stats:
			_check(typeof(it.stats[sk]) in [TYPE_INT, TYPE_FLOAT], "%s stat %s not numeric" % [id, sk])
		if it.kind == "weapon":
			_check(it.moveset in MOVESETS, id + " moveset " + str(it.moveset))
			_check(it.damage_type in DAMAGE, id + " damage_type")
			_check(float(it.stats.damage) > 0.0, id + " damage")
			counts[it.weapon_type] = counts.get(it.weapon_type, 0) + 1
			var model := WeaponBuilder.build(it)
			_check(model.get_node_or_null("Tip") != null, id + " has no Tip")
			if it.weapon_type in ["staff", "wand", "bow", "crossbow"]:
				_check(model.get_node_or_null("Muzzle") != null, id + " has no Muzzle")
			var b := ItemVisuals.bounds(model)
			_check(b.size.length() > 0.1 and b.size.length() < 3.5, "%s odd size %s" % [id, b.size])
			model.free()
		else:
			_check(it.has("set"), id + " set")
			var disp := ItemVisuals.build(id)
			_check(disp != null and disp.get_child_count() > 0, id + " builds no armour")
			if disp:
				disp.free()
	# Lots of blades and hammers, plus staves, wands and crossbows.
	var blades := 0
	for t in ["dagger", "shortsword", "longsword", "saber", "rapier", "falchion", "greatsword", "greatblade"]:
		blades += counts.get(t, 0)
	var hammers: int = counts.get("hammer", 0) + counts.get("maul", 0) + counts.get("mace", 0)
	_check(blades >= 20, "only %d blades" % blades)
	_check(hammers >= 12, "only %d hammers/maces" % hammers)
	_check(counts.get("staff", 0) >= 5 and counts.get("wand", 0) >= 5 and counts.get("crossbow", 0) >= 2, "casters/crossbows")
	print("items: %d (blades %d, hammers+maces %d) types %s" % [ids.size(), blades, hammers, counts])

	# Equipment on a real body.
	var body := CharacterBody3D.new()
	root.add_child(body)
	var look := CharacterLook.new()
	look.name = "Look"
	look.class_id = "metal"
	look.sex = "female"
	body.add_child(look)
	await process_frame
	var eq := Equipment.of(body)
	_check(Equipment.of(body) == eq, "Equipment.of creates twice")
	await process_frame
	_check(eq.equip("wallwarden_chest"), "equip chest")
	_check(not look.show_cloak, "chest armour should hide the cloak")
	eq.equip("wallwarden_head")
	eq.equip("arming_sword")
	eq.equip("heater_shield")
	_check(eq.get_item_id("off_hand") == "heater_shield", "shield in off hand")
	eq.equip("iron_greatsword")
	_check(eq.get_item_id("off_hand") == "", "two-hander should clear the off hand")
	_check(eq.total_armor() > 0.0 and eq.armor_reduction() > 0.0 and eq.armor_reduction() <= 0.8, "armour maths")
	_check(eq.get_tip() != null, "tip marker reachable")
	eq.set_drawn(true)
	_check(eq.get_weapon_node().get_parent() == look.get_slot("hand_r"), "drawn weapon in right hand")
	eq.set_drawn(false)
	_check(eq.get_weapon_node().get_parent() == look.get_slot("back"), "greatsword sheathed on back")
	# Body rebuilds keep the gear on.
	look.rebuild()
	await process_frame
	_check(eq.get_weapon_node() != null and is_instance_valid(eq.get_weapon_node()), "gear survives a body rebuild")
	eq.unequip("chest")
	_check(look.show_cloak, "cloak back after taking off the chest")
	var lo := Equipment.random_loadout(3)
	_check(lo.size() >= 1, "random loadout")

	if _fails == 0:
		print("items_test: PASS")
	else:
		printerr("items_test: %d failure(s)" % _fails)
	quit(1 if _fails > 0 else 0)
