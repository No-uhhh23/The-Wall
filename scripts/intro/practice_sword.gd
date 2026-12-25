extends "res://scripts/items/weapons/weapon_kit.gd"
## The two ash swords that live under a bench at the Duel Ring: a plank with its edges taken off, a peg for a guard,
## cord round the grip. Lent, never owned (Equipment.lend), so not in the item catalogue.

const ItemKit := preload("res://scripts/items/item_materials.gd")
static var _shape: Dictionary = {}


## An item for Equipment.lend.
static func item() -> Dictionary:
	var w := WeaponData.make("sword", {"id": &"practice_sword", "display_name": "Wooden sword", "damage": 4.0, "damage_type": "blunt",
		"generic": false, "crit_chance": 0.0, "block_reduction": 0.7, "weight": 1.3, "stamina_cost": 9.0})
	return {"id": "practice_sword", "name": "Wooden sword", "kind": "weapon", "slot": "main_hand", "weapon_type": "shortsword",
		"two_handed": false, "weight": 1.3, "stats": {}, "made": model, "data": w}


static func model() -> Node3D:
	if _shape.is_empty():
		var kit: RefCounted = (load("res://scripts/intro/practice_sword.gd") as GDScript).new()
		kit.carve()
		for key: String in kit.bufs:
			if not kit.bufs[key].is_empty():
				_shape[key] = kit.bufs[key].commit()
	var root := Node3D.new()
	for key: String in _shape:
		var mi := MeshInstance3D.new()
		mi.name = "Part_" + key
		mi.mesh = _shape[key]
		mi.material_override = ItemKit.weapon_mat(key)
		root.add_child(mi)
	var tip := Node3D.new()
	tip.name = "Tip"
	tip.position.y = 0.72
	root.add_child(tip)
	root.set_meta("weapon_type", "shortsword")
	root.set_meta("length", 0.72)
	return root


func carve() -> void:
	loft("ash", [[0.05, 0, 0, 0.024, 0.0125], [0.075, 0, 0, 0.0245, 0.0125], [0.3, 0.0008, 0, 0.0235, 0.0115], [0.55, -0.0008, 0, 0.022, 0.0105],
		[0.66, 0, 0, 0.0205, 0.010], [0.70, 0, 0, 0.0155, 0.009], [0.72, 0, 0, 0.006, 0.005]], 14, 3.0)
	loft("ash", [[-0.085, 0, 0, 0.012, 0.011], [-0.078, 0, 0, 0.019, 0.016], [-0.062, 0, 0, 0.018, 0.015], [-0.055, 0, 0, 0.0135, 0.0125]], 12, 2.4)
	# the peg through it, not quite straight, and the cord that has held it there for years
	tb("oak", [Vector3(-0.088, 0.053, 0.001), Vector3(0, 0.056, 0), Vector3(0.085, 0.060, -0.001)], [[0, 0.0105], [0.1, 0.0125], [0.9, 0.0125], [1, 0.0095]], {"sides": 9})
	for s: float in [-1.0, 1.0]:
		tb("string", [Vector3(-0.026 * s, 0.040, 0.012), Vector3(0, 0.057, 0.0165), Vector3(0.026 * s, 0.074, 0.012)], 0.0032, {"sides": 5})
		tb("string", [Vector3(-0.026 * s, 0.040, -0.012), Vector3(0, 0.057, -0.0165), Vector3(0.026 * s, 0.074, -0.012)], 0.0032, {"sides": 5})
	grip("cord", -0.056, 0.045, 0.0145, "string", "string", Vector2(1.0, 0.86))
