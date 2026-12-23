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
const OPEN_HEADS := ["thornbark", "argent_bastion", "wakeglass", "sunforged", "tidescale",
	"who_mordecai", "who_juno", "who_vesper", "who_marta"]
## Wide hats: the hair hangs out under the brim, which sits this far up the skull.
const HATS := {"hushweave": 0.74, "reefbound": 0.72, "who_jory": 0.635, "who_edda": 0.635, "who_little_hob": 0.71}
## Open hoods: some hair shows under the front edge.
const HOODS := ["traveler", "outrider", "stormcrag", "wyrmscale",
	"who_ottoline", "who_anwen", "who_brigid"]
## Head pieces that hide the face (masks, visors, veils, beaks). Noah: people in
## town don't wear these unless the story needs it (Wardrobe leaves them off).
const FACE_COVERING := ["bogiron", "crowfoot", "gravewatch", "hollow_choir", "listener", "pilgrim",
	"tollkeeper", "voidweave", "wallwarden"]

## The helms were cut for the sculpted heads (CharacterLook.SCULPT_HEAD). helm_fit
## stretches them round the skull of the model that wears them (VrmBody.head_box;
## hair is put away, VrmBody.hatted), with this much room to spare.
const HELM_ROOM := {"male": Vector3(1.302, 1.063, 1.08), "female": Vector3(1.10, 1.12, 1.06)}
## A woman's eyes sit lower in her skull than the sculpted head's, so what covers
## a face comes down with them (metres).
const MASK_DROP := {"male": 0.0, "female": 0.030}


static func helm_fit(look: CharacterLook) -> Transform3D:
	var skull: AABB = look.get_node("VrmBody").head_box
	if skull.size.y < 0.05:
		return Transform3D.IDENTITY
	var cut := CharacterLook.SCULPT_HEAD
	var grow: Vector3 = skull.size / cut.size * (HELM_ROOM[look.sex] as Vector3)
	var mid := skull.get_center() * Vector3(-1, 1, -1)   # the model looks along +Z, helms along -Z
	return Transform3D(Basis.from_scale(grow), mid - cut.get_center() * grow)


## Sets what is worn on the head on this person's skull.
static func fit_head(node: Node3D, look: CharacterLook, set_id: String) -> void:
	node.transform = helm_fit(look)
	if set_id in FACE_COVERING:
		node.position.y -= float(MASK_DROP[look.sex])
	if set_id in HOODS:
		look.get_node("VrmBody").hairline(node)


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
		fit_head(node, look, str(item.get("set", "")))
	node.set_meta("armor_slot", slot)
	node.set_meta("item_id", item.get("id", ""))
	var mi := look.wear(load(path), node)
	mi.name = "Plates"
	if slot == "hands":
		look._armor_gloves = mi.mesh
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
