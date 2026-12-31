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

## Crowns and diadems, on the wearer's own hair: the lower edge of the band in front, as a share of the
## skull's height. The hair lies close under the band and falls free below it (VrmBody.hatted).
const CROWNS := {"thornbark": 0.72, "argent_bastion": 0.60, "wakeglass": 0.60, "tidescale": 0.60, "sunforged": 0.60}
## Wide hats: the hair hangs out under the brim, which sits this far up the skull.
const HATS := {"hushweave": 0.74, "reefbound": 0.72}
## Helms and hoods that leave some of the face or the temples open: the wearer's own hair is drawn in to the skull and shows at the opening.
const OPEN_FACED := ["traveler", "outrider", "wyrmscale", "stormcrag", "voidweave", "listener", "tollkeeper",
	"gravewatch", "crowfoot", "wallwarden", "hollow_choir"]
## Head pieces that hide the face (masks, visors, veils, beaks). Noah: people in
## town don't wear these unless the story needs it (Wardrobe leaves them off).
const FACE_COVERING := ["bogiron", "crowfoot", "gravewatch", "hollow_choir", "listener", "pilgrim",
	"tollkeeper", "voidweave", "wallwarden"]

## The helms are cut round the VRoid skulls, brow and eyes where those have them (tools/sculpt/tailor.py,
## Cut.worn and _round_skull), in the box CharacterLook.SCULPT_HEAD. helm_fit stretches that box over the
## skull of the model that wears them (VrmBody.head_box), with this much room to spare.
const HELM_ROOM := Vector3.ONE * 1.02
## Wide hats (HATS) are still cut for the sculpted heads and sit over the hair.
const HAT_ROOM := {"male": Vector3(1.302, 1.063, 1.08), "female": Vector3(1.10, 1.12, 1.06)}


static func helm_fit(look: CharacterLook, set_id := "") -> Transform3D:
	var skull: AABB = look.get_node("VrmBody").head_box
	if skull.size.y < 0.05:
		return Transform3D.IDENTITY
	var cut := CharacterLook.SCULPT_HEAD
	var grow: Vector3 = skull.size / cut.size * (HAT_ROOM[look.sex] as Vector3 if HATS.has(set_id) else HELM_ROOM)
	var mid := skull.get_center() * Vector3(-1, 1, -1)   # the model looks along +Z, helms along -Z
	return Transform3D(Basis.from_scale(grow), mid - cut.get_center() * grow)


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
		node.transform = helm_fit(look, str(item.get("set", "")))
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
	return CROWNS.has(str(item.get("set", "")))
