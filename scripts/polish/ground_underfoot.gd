extends RefCounted
## What a body stands on, by name: one of Foley.GROUND, or "water".
## Preload it: const Underfoot := preload("res://scripts/polish/ground_underfoot.gd")
##
## In this order: water (WaterWorld), a rug or path laid on the floor
## (Tag.patch()), the material its collision shape was built with (Tag.tag(), done by
## TownMesh, OutpostKit and their cousins), the painted ground of the town, the
## Wallwood and the land beyond, and last the name of what was hit.

const WaterWorld := preload("res://scripts/water/water_world.gd")
const ForestFloor := preload("res://scripts/outpost/wallwood/forest_floor.gd")
const BeyondTrails := preload("res://scripts/beyond/beyond_trails.gd")
const Tag := preload("res://scripts/polish/underfoot_tag.gd")
const META := Tag.META
const PATCHES := Tag.PATCHES

## Material key -> surface. The first entry whose word is in the key wins.
const WORDS := [
	["snow", "snow"], ["ice_block", "ice"], ["roof_ice", "ice"], ["g_ice", "ice"],
	["obsidian", "glass"], ["crystal", "glass"], ["prism", "glass"], ["glass", "glass"], ["relic", "glass"], ["gem_", "glass"],
	["sandstone", "rock"], ["sand", "sand"], ["ash", "ash"],
	["rug_", "carpet"], ["woven_", "carpet"], ["cloth_", "carpet"], ["sackcloth", "carpet"], ["fur", "carpet"], ["leather", "carpet"],
	["straw", "straw"], ["thatch", "straw"], ["wicker", "straw"], ["sod", "grass"], ["leaf", "leaves"], ["hedge", "leaves"], ["ivy", "leaves"],
	["mound_mire", "mud"], ["mound_", "grass"], ["cave_mire", "mud"], ["cave_moss", "grass"], ["earth", "dirt"], ["dirt", "dirt"], ["clay", "dirt"],
	["bone", "bone"],
	["iron", "metal"], ["steel", "metal"], ["bronze", "metal"], ["brass", "metal"], ["copper", "metal"],
	["floor_stone", "stone"], ["floor_black", "stone"], ["floor_frost", "stone"], ["floor_lilac", "stone"], ["g_floor", "stone"],
	["shingle_wood", "wood"], ["board", "wood"], ["timber", "wood"], ["wood", "wood"], ["floor", "wood"], ["log", "wood"],
	["bark", "wood"], ["root", "wood"], ["mushroom", "wood"], ["panel_", "wood"], ["trim_cream", "wood"],
	["cobble", "cobble"], ["rubble", "cobble"], ["shingle_", "cobble"], ["slate", "cobble"], ["boulder", "rock"],
	["cave_", "rock"], ["rock", "rock"], ["basalt", "rock"], ["lava", "rock"], ["ember", "rock"], ["g_rough", "rock"],
]
## Part of a node's path -> surface, for things built without a material key.
const PLACES := [
	["trunk", "wood"], ["door", "wood"], ["furniture", "wood"], ["bridge", "bridge"], ["pier", "bridge"], ["plank", "bridge"], ["boardwalk", "bridge"],
	["deck", "bridge"], ["porch", "wood"], ["stair", "wood"], ["floor", "wood"], ["wood/", "wood"], ["inn", "wood"],
	["cavern", "rock"], ["crag", "rock"], ["boulder", "rock"], ["tunnelrock", "rock"], ["thewall", "rock"], ["wall/", "rock"], ["solid", "rock"], ["ridge", "rock"],
]
## By BeyondWorldGen.Biome.
const BIOMES := ["grass", "leaves", "snow", "sand", "mud", "ash", "glass", "straw", "leaves", "glass", "grass", "sand"]
const TRAIL := 1.3          # metres from a trail's middle that are worn bare
const CLIFF := 0.74         # steeper than this the land is bare rock

static var _known := {}     # material key -> surface


static func of_material(key: String) -> String:
	if key.begins_with("="):      # said outright: "=bridge"
		return key.substr(1)
	if not _known.has(key):
		var s := "stone"
		for w: Array in WORDS:
			if key.contains(w[0]):
				s = w[1]
				break
		_known[key] = s
	return _known[key]


## patches: the ones near the body, or null to look through all of them.
static func surface(b: Node3D, patches: Variant = null) -> String:
	var at := b.global_position
	if water_over(at) > 0.03:
		return "water"
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.4, 0), at - Vector3(0, 0.8, 0))
	if b is CollisionObject3D:
		q.exclude = [(b as CollisionObject3D).get_rid()]
	var hit := b.get_world_3d().direct_space_state.intersect_ray(q)
	var p: Vector3 = hit.get("position", at)
	for n: Variant in (b.get_tree().get_nodes_in_group(PATCHES) if patches == null else patches):      # one may be gone since they were gathered
		if is_instance_valid(n) and n.is_inside_tree() and _lies_on(n, p):
			return String(n.get_meta(META))
	var scene := b.get_tree().current_scene
	var gen: Variant = scene.get("gen") if scene else null
	var land := gen as BeyondWorldGen if gen is BeyondWorldGen and not (gen as BeyondWorldGen).biome.is_empty() else null
	var body := hit.get("collider") as Node
	if body == null:
		# Planted rocks, logs and crystals have a body but no node.
		if hit.is_empty() or land == null:
			return "dirt"
		return "glass" if land.biome_at(at.x, at.z) == BeyondWorldGen.Biome.SHIMMER else "rock"
	if body is CollisionObject3D:
		var o := body as CollisionObject3D
		var cs := o.shape_owner_get_owner(o.shape_find_owner(hit.shape)) as Node
		if cs and cs.has_meta(META):
			return of_material(cs.get_meta(META))
	var path := String(body.get_path()).to_lower()
	if path.ends_with("/risebody") or path.ends_with("/terrainbody"):
		return _outpost_ground(body, p)
	if path.contains("/reach/solid"):      # the long ground on both sides of the town
		return "dirt" if ReachShape.off_road(p.x, p.z) < 2.2 else "grass"
	if path.contains("terrain") or path.ends_with("/ground"):
		return _land(land, p) if land else "grass"
	for w: Array in PLACES:
		if path.contains(w[0]):
			return w[1]
	return "stone"


## How deep the water is over a point (negative or -INF: dry).
static func water_over(at: Vector3) -> float:
	var level := Adventurer.water_level
	if is_instance_valid(WaterWorld.current):
		level = WaterWorld.current.level_at(at)
	return level - at.y


static func _lies_on(n: Node3D, p: Vector3) -> bool:
	var q := n.global_transform.affine_inverse() * p
	var half: Vector2 = n.get_meta(&"half")
	return absf(q.y) < 0.3 and absf(q.x) < half.x and absf(q.z) < half.y


static func _outpost_ground(body: Node, p: Vector3) -> String:
	if p.z < OutpostBuilder.FOREST_NEAR_Z:
		if ForestFloor.is_trail(p.x, p.z):
			return "dirt"
		return "grass" if p.z > -285.0 and Rise.heath(p.x, p.z) > 0.6 else "forest"
	var up := body
	while up and not up is TownBuilder:
		up = up.get_parent()
	var ground := (up as TownBuilder).ground if up else null
	return ground.surface_at(p.x, p.z) if ground else "grass"


static func _land(gen: BeyondWorldGen, p: Vector3) -> String:
	var b := gen.biome_at(p.x, p.z)
	var up := gen.normal_at(p.x, p.z).y
	var mire := b == BeyondWorldGen.Biome.MIREFEN
	if BeyondTrails.near_trail(p.x, p.z, TRAIL):
		return "mud" if mire else ("snow" if b == BeyondWorldGen.Biome.FROSTPEAKS else ("dirt" if b in [BeyondWorldGen.Biome.EVERFALL, BeyondWorldGen.Biome.NIGHTFOLD] else ("gravel" if b >= BeyondWorldGen.Biome.ASHEN else "dirt")))
	if up < CLIFF:
		return "rock"
	if gen.snow_at(p.x, p.z):
		return "snow"
	if p.y < BeyondWorldGen.SEA_LEVEL + 2.4:      # the shore, as terrain_pbr draws it
		return "mud" if mire else "sand"
	return BIOMES[clampi(b, 0, BIOMES.size() - 1)]
