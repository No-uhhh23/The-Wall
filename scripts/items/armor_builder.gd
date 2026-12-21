class_name ArmorBuilder
extends RefCounted
## Puts armour on a CharacterLook. Every piece is a finished mesh per body,
## cut and sewn by tools/sculpt/armory.py (the designs) and tailor.py (the kit):
##   res://models/people/<set>_<slot>_<male|female>.res
## One mesh, one material, one draw per piece. It bends with the body's
## skeleton; helms sit on the head pivot.
##
## build(item, look) returns the nodes it added. Free them to take the piece
## off. Every node carries meta "armor_slot".
##
## To add a set: write it in armory.py, run
## `bash tools/sculpt/bake_people.sh <set>`, and list it in
## ItemCatalog.ARMOR_SETS under the same id.

## Head pieces that leave the hair showing.
const OPEN_HEADS := ["thornbark", "argent_bastion"]

## The women's base model has a larger head than the sculpt the helms were cut for.
const WOMENS_HELMS := 1.3


static func build(item: Dictionary, look: CharacterLook) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var slot := str(item.get("slot", ""))
	if look == null or look.get_slot("spine") == null:
		return out
	if look.has_node("VrmBody") and look.get_node("VrmBody").own:
		return out   # a ready-made model (Lily) always wears her own outfit
	var path := mesh_path(str(item.get("set", "")), slot, look.sex)
	if not ResourceLoader.exists(path):
		push_warning("No armour mesh: " + path)
		return out
	var node := look.slot_holder(slot)
	node.name = "Armor_" + slot
	if slot == "head" and look.sex == "female" and look.has_node("VrmBody"):
		node.scale = Vector3.ONE * WOMENS_HELMS
	node.set_meta("armor_slot", slot)
	node.set_meta("item_id", item.get("id", ""))
	var mi := look.wear(load(path), node)
	mi.name = "Plates"
	mi.material_override = CharacterMaterials.finery()
	if slot in ["chest", "head"]:
		look.add_hanging(mi)
	out.append(node)
	return out


static func mesh_path(set_id: String, slot: String, sex: String) -> String:
	return CharacterLook.PEOPLE + "%s_%s_%s.res" % [set_id, slot, sex]


static func keeps_hair(item: Dictionary) -> bool:
	return str(item.get("set", "")) in OPEN_HEADS
