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
## Head pieces that hide the face (masks, visors, veils, beaks). Noah: people in
## town don't wear these unless the story needs it (Wardrobe leaves them off).
const FACE_COVERING := ["bogiron", "crowfoot", "gravewatch", "hollow_choir", "listener", "pilgrim",
	"tollkeeper", "voidweave", "wallwarden"]

## The helms were cut for the sculpted heads (models/people/head_*.res); this fits
## them round the base models' skulls (measured; hair is put away, VrmBody.hatted).
const HELM_FIT := {
	"male": Transform3D(Basis(Vector3(1.18, 0, 0), Vector3(0, 1.02, 0), Vector3(0, 0, 1.1)), Vector3(0, 0, 0.004)),
	"female": Transform3D(Basis(Vector3(1.4, 0, 0), Vector3(0, 1.3, 0), Vector3(0, 0, 1.52)), Vector3(0, 0.004, 0.007)),
}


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
	if slot == "head" and look.has_node("VrmBody"):
		node.transform = HELM_FIT[look.sex]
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


static func covers_face(item_id: String) -> bool:
	return item_id.ends_with("_head") and item_id.trim_suffix("_head") in FACE_COVERING


static func keeps_hair(item: Dictionary) -> bool:
	return str(item.get("set", "")) in OPEN_HEADS
