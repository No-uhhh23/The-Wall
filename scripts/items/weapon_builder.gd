class_name WeaponBuilder
extends RefCounted
## Builds a weapon model from its catalog entry. Every weapon has its own
## design: a method named after its id in scripts/items/weapons/ (blades.gd,
## hafted.gd, polearms.gd, casters.gd, ranged.gd, shields.gd), made with the
## tools in weapon_kit.gd. This file finds the design, keeps the shaped meshes,
## and dresses them for rarity and upgrades.
##
## Conventions every model follows:
##   - origin = where the main hand grips it
##   - melee: blade / head along +Y, cutting edge or striking face toward +X,
##     flats facing +-Z
##   - bows and crossbows: shoot along -Z, up is +Y
##   - shields: face out along -Z, the arm sits on +Z
##   - child "Tip" (Node3D) at the blade tip / head (trails and hit sweeps)
##   - child "Muzzle" (Node3D) on bows, crossbows, staves and wands where the
##     projectile starts; its -Z is the shot direction
##   - child "OffGrip" on two-handed weapons where the second hand goes
## Metadata on the root: item_id, weapon_type, length (m from grip to tip).
##
## Shaping a model in script takes 10-60 ms (more on a slow PC), so the finished meshes are baked
## into art/items/weapons/<id>.res (tests/weapons_bake.gd) and loaded from
## there. After editing a design, run the bake again; until then the editor
## notices the bake is older than the code and shapes that weapon live.

const DIR := "res://scripts/items/weapons/"
const BAKED := "res://art/items/weapons/"
const Baked := preload("res://scripts/items/weapons/baked_weapon.gd")
const FAMILY := {
	"dagger": "blades", "shortsword": "blades", "longsword": "blades", "saber": "blades", "rapier": "blades",
	"falchion": "blades", "greatsword": "blades", "greatblade": "blades",
	"axe": "hafted", "greataxe": "hafted", "hammer": "hafted", "maul": "hafted", "mace": "hafted",
	"spear": "polearms", "halberd": "polearms", "staff": "casters", "wand": "casters",
	"bow": "ranged", "crossbow": "ranged", "shield": "shields",
}
## A new weapon with no design of its own yet borrows this one.
const STAND_IN := {
	"dagger": "rondel_dagger", "shortsword": "wardens_shortsword", "longsword": "arming_sword", "saber": "cavalry_saber",
	"rapier": "duelists_rapier", "falchion": "butchers_falchion", "greatsword": "iron_greatsword", "greatblade": "glasswind_greatblade",
	"axe": "bearded_axe", "greataxe": "headsmans_greataxe", "hammer": "war_hammer", "maul": "iron_maul", "mace": "flanged_mace",
	"spear": "hunting_spear", "halberd": "wardens_halberd", "staff": "apprentice_staff", "wand": "birch_wand",
	"bow": "hunters_shortbow", "crossbow": "light_crossbow", "shield": "heater_shield",
}

static var _shapes: Dictionary = {}     # design id -> BakedWeapon
static var _mats: Dictionary = {}       # item id -> {material key: Material}
static var _source := ""
static var _scabbard_source := ""


## What the dressing works on: the keys in use and their shader parameters.
class Ctx:
	var bufs: Dictionary = {}
	var model: Dictionary
	var markers: Dictionary = {}
	var rune_spot: Dictionary = {}
	var mat_params: Dictionary = {}

	func k(key: String, fallback: String) -> String:
		return str(model.get(key, fallback))


static func build(item: Dictionary) -> Node3D:
	var root := Node3D.new()
	var id := str(item.get("id", "weapon"))
	root.name = id.replace("+", "_").to_pascal_case()
	var type: String = item.get("weapon_type", "longsword")
	var shaped := design(design_id(str(item.get("base_id", id)), type), type)
	var rarity := str(item.get("rarity", "common"))
	var mats := _materials(id, item, shaped, rarity)
	for key: String in shaped.meshes:
		var mi := MeshInstance3D.new()
		mi.name = "Part_" + key.replace(":", "_").replace("#", "_")
		mi.mesh = shaped.meshes[key]
		mi.material_override = mats[key]
		# Rivets, gems and threads are too small to see from across a field.
		if mi.mesh.get_aabb().get_longest_axis_size() < 0.14:
			mi.visibility_range_end = 22.0
		root.add_child(mi)
	for mname: String in shaped.marks:
		var n := Node3D.new()
		n.name = mname
		n.transform = shaped.marks[mname]
		root.add_child(n)
	if type == "bow":
		var string := BowString.new()
		string.name = "BowString"
		root.add_child(string)
	if rarity == "legendary":
		_add_aura(root, shaped.marks.get("Tip", Transform3D()), item)
	root.set_meta("item_id", item.get("id", ""))
	root.set_meta("weapon_type", type)
	root.set_meta("length", shaped.length)
	preload("res://scripts/ui/loading/load_pace.gd").mark("weapon model " + type)
	return root


## The design a weapon uses: its own, or its type's stand-in.
static func design_id(id: String, type: String) -> String:
	return id if has_design(id, type) else str(STAND_IN.get(type, "arming_sword"))


static func has_design(id: String, type: String) -> bool:
	# Asked of the baked model first: reading a whole family's modelling code
	# (thousands of lines) stopped the game the first time each kind was drawn.
	return ResourceLoader.exists(BAKED + id + ".res") or _smith(type).has_method(id)


static func _smith(type: String) -> RefCounted:
	return (load(DIR + str(FAMILY.get(type, "blades")) + ".gd") as GDScript).new()


## The meshes, markers and settings of one design (shared: don't change them).
static func design(id: String, type: String) -> Baked:
	if _shapes.has(id):
		return _shapes[id]
	var path := BAKED + id + ".res"
	var out: Baked = null
	if ResourceLoader.exists(path):
		out = load(path) as Baked
		if out and OS.has_feature("editor") and out.source != source_stamp():
			out = null
	if out == null:
		out = shape(id, type)
	_shapes[id] = out
	return out


## Shapes a design from its code.
static func shape(id: String, type: String) -> Baked:
	var kit := _smith(type)
	var out := Baked.new()
	out.length = float(kit.call(id))
	out.source = source_stamp()
	for key: String in kit.bufs:
		if not kit.bufs[key].is_empty():
			out.meshes[key] = kit.bufs[key].commit()
	out.marks = kit.marks
	out.rune_spot = kit.rune_spot
	out.params = kit.params
	out.grain = kit.grain
	return out


## An empty scabbard cut to a hip blade, in the weapon's own space.
static func scabbard(item: Dictionary) -> Node3D:
	var root := Node3D.new()
	var type := str(item.get("weapon_type", "longsword"))
	var shaped := scabbard_design(design_id(str(item.get("base_id", item.get("id", ""))), type), type)
	for key: String in shaped.meshes:
		var mi := MeshInstance3D.new()
		mi.mesh = shaped.meshes[key]
		mi.material_override = ItemMaterials.weapon_mat(key.get_slice("#", 0))
		root.add_child(mi)
	return root


static func scabbard_design(id: String, type: String) -> Baked:
	var key := id + "_scabbard"
	if _shapes.has(key):
		return _shapes[key]
	var path := BAKED + key + ".res"
	var out: Baked = null
	if ResourceLoader.exists(path):
		out = load(path) as Baked
		if out and OS.has_feature("editor") and out.source != scabbard_stamp():
			out = null
	if out == null:
		out = shape_scabbard(id, type)
	_shapes[key] = out
	return out


static func shape_scabbard(id: String, type: String) -> Baked:
	var kit: RefCounted = (load(DIR + "scabbards.gd") as GDScript).new()
	var blade := shape(id, type)
	var out := Baked.new()
	# The straps end at the belt, a hand's width in from where the blade hangs.
	out.length = float(kit.call("make", id, blade.meshes, blade.length, Equipment.hip_carry().affine_inverse() * Vector3(-0.16, 0.07, -0.01)))
	out.source = scabbard_stamp()
	for k: String in kit.bufs:
		if not kit.bufs[k].is_empty():
			out.meshes[k] = kit.bufs[k].commit()
	return out


static func scabbard_stamp() -> String:
	if _scabbard_source == "":
		_scabbard_source = (source_stamp() + FileAccess.get_file_as_string(DIR + "scabbards.gd").replace("\r", "")).md5_text()
	return _scabbard_source


## Changes whenever the modelling code does, whatever the line endings.
static func source_stamp() -> String:
	if _source == "":
		var all := FileAccess.get_file_as_string("res://scripts/items/item_meshes.gd")
		for f in ["weapon_kit", "blades", "hafted", "polearms", "casters", "ranged", "shields"]:
			all += FileAccess.get_file_as_string(DIR + f + ".gd")
		_source = all.replace("\r", "").md5_text()
	return _source


## One set of materials per item, shared by every copy of it in the world.
static func _materials(id: String, item: Dictionary, shaped: Baked, rarity: String) -> Dictionary:
	if _mats.has(id):
		return _mats[id]
	var ctx := Ctx.new()
	ctx.model = item.get("model", {})
	ctx.bufs = shaped.meshes
	ctx.rune_spot = shaped.rune_spot
	ctx.mat_params = shaped.params.duplicate(true)
	_dress_rarity(ctx, item, rarity)
	_dress_upgrade(ctx, item, rarity)
	var out := {}
	for key: String in shaped.meshes:
		var mat := ItemMaterials.weapon_mat(key.get_slice("#", 0), shaped.grain)
		if ctx.mat_params.has(key) and mat is ShaderMaterial:
			mat = mat.duplicate()
			var p: Dictionary = ctx.mat_params[key]
			for pk: String in p:
				(mat as ShaderMaterial).set_shader_parameter(pk, p[pk])
		out[key] = mat
	_mats[id] = out
	return out


# --- rarity dressing ---------------------------------------------------------------------

## The glow colour that suits an item: its gem, else its element, else relic.
static func accent_color(item: Dictionary) -> Color:
	var model: Dictionary = item.get("model", {})
	var key := str(model.get("gem", ""))
	if key == "":
		var metal := str(model.get("metal", ""))
		if metal.begins_with("gleam_"):
			key = metal.substr(6)
	if key == "":
		key = {"fire": "dragon", "shadow": "shadow", "magic": "relic", "frost": "frost"}.get(str(item.get("damage_type", "")), "")
	if key == "":
		key = str(item.get("class_affinity", ""))
	if key == "" and str(model.get("trim", model.get("guard", ""))) == "gold":
		key = "holy"
	return ItemMaterials.GLOWS.get(key, ItemMaterials.GLOWS["relic"])


## Rare: maker's runes etched dark into the steel. Epic: the runes hold a
## faint light. Legendary: bright breathing runes and a glint that runs up
## the blade (the aura is added after the meshes exist).
static func _dress_rarity(ctx: Ctx, item: Dictionary, rarity: String) -> void:
	if not rarity in ["rare", "epic", "legendary"] or ctx.rune_spot.is_empty():
		return
	var spot := ctx.rune_spot
	var key := str(spot.key)
	if not ctx.bufs.has(key):
		return
	var col := accent_color(item)
	var p := {
		"rune_enabled": true, "rune_color": col, "rune_u0": float(spot.u0), "rune_u1": float(spot.u1),
		"rune_wrap": bool(spot.get("wrap", false)), "rune_half_width": float(spot.get("half_w", 0.012)),
		"rune_cell": float(spot.get("cell", 0.03)), "rune_side": spot.get("side", Vector3.RIGHT),
		"rune_mirror": bool(spot.get("mirror", false)), "rune_seed": float(hash(str(item.get("base_id", item.get("id", "")))) % 97),
	}
	match rarity:
		"rare":
			p.merge({"rune_energy": 0.0, "rune_engrave": 0.55, "rune_pulse": 0.0}, true)
		"epic":
			p.merge({"rune_energy": 1.2, "rune_engrave": 0.6, "rune_pulse": 0.25}, true)
		"legendary":
			p.merge({"rune_energy": 3.2 if not p.rune_wrap else 1.8, "rune_engrave": 0.4, "rune_pulse": 0.5,
				"sweep_strength": 1.4, "sweep_color": col.lerp(Color.WHITE, 0.5),
				"sweep_u0": float(spot.u0), "sweep_u1": float(spot.u1)}, true)
	p.merge(ctx.mat_params.get(key, {}))
	ctx.mat_params[key] = p
	# Legendary blades also sweep the glint over the guard-side metal.
	if rarity == "legendary":
		var metal := ctx.k("metal", "")
		if metal != "" and metal != key and ctx.bufs.has(metal):
			ctx.mat_params[metal] = ctx.mat_params.get(metal, {}).merged({"sweep_strength": 1.2, "sweep_color": col.lerp(Color.WHITE, 0.5),
				"sweep_u0": -0.2, "sweep_u1": 1.6, "rim_color": col, "rim_strength": 0.8}, true)


## The sign of an upgraded weapon (+1..+5): plain weapons gain a band of smith's
## runes that grows up the blade, dark at first and faintly lit from +3; runed
## ones burn a little brighter each level. At +5 a slow glint runs along them.
## Shields and others without a rune band catch a tinted rim instead.
static func _dress_upgrade(ctx: Ctx, item: Dictionary, rarity: String) -> void:
	var level := int(item.get("upgrade", 0))
	if level <= 0:
		return
	var col := accent_color(item)
	var spot := ctx.rune_spot
	var key := str(spot.get("key", ""))
	if spot.is_empty() or not ctx.bufs.has(key):
		key = ctx.k("metal", "")
		if key != "" and ctx.bufs.has(key):
			var rim: Dictionary = ctx.mat_params.get(key, {})
			rim.merge({"rim_color": col, "rim_strength": 0.4 + 0.12 * level}, true)
			ctx.mat_params[key] = rim
		return
	if not ctx.mat_params.get(key, {}).has("rune_enabled"):
		_dress_rarity(ctx, item, "rare")
		var plain: Dictionary = ctx.mat_params[key]
		plain["rune_u1"] = lerpf(float(spot.u0), float(spot.u1), 0.3 + 0.14 * level)
		plain["rune_engrave"] = 0.35 + 0.05 * level
	var p: Dictionary = ctx.mat_params[key]
	if rarity in ["epic", "legendary"]:
		p["rune_energy"] = float(p.rune_energy) * (1.0 + 0.12 * level)
	elif level >= 3:
		p["rune_energy"] = 0.4 * (level - 2)
		p["rune_pulse"] = 0.15
	if level >= 5 and rarity != "legendary":
		p.merge({"sweep_strength": 0.8, "sweep_color": col.lerp(Color.WHITE, 0.5),
			"sweep_u0": float(spot.u0), "sweep_u1": float(spot.u1)}, true)


## Legendary weapons shed slow motes of their colour. (No light: a point
## light this close to the mesh blows pale metals out to white.)
static func _add_aura(root: Node3D, tip: Transform3D, item: Dictionary) -> void:
	var col := accent_color(item)
	var a := Vector3.ZERO
	var b := tip.origin
	if str(item.get("weapon_type", "")) == "shield":
		a = Vector3(0, 0, -0.08)
	# Motes rise from the business end: the outer two thirds.
	a = a.lerp(b, 0.35)
	var mid := (a + b) * 0.5
	var span := maxf((b - a).length(), 0.15)
	var aura := GPUParticles3D.new()
	aura.name = "LegendaryAura"
	aura.amount = 16
	aura.lifetime = 1.6
	aura.preprocess = 1.6
	aura.local_coords = false
	aura.position = mid
	aura.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized())) if (b - a).length() > 0.01 else Basis()
	aura.visibility_aabb = AABB(Vector3(-1, -1.5, -1), Vector3(2, 3, 2))
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(0.03, span * 0.45, 0.03)
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 180.0
	pm.initial_velocity_min = 0.02
	pm.initial_velocity_max = 0.08
	pm.gravity = Vector3(0, 0.12, 0)
	pm.damping_min = 0.5
	pm.damping_max = 1.0
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.0))
	curve.add_point(Vector2(0.25, 1.0))
	curve.add_point(Vector2(1.0, 0.0))
	var ct := CurveTexture.new()
	ct.curve = curve
	pm.scale_curve = ct
	pm.color = col.lerp(Color.WHITE, 0.25)
	aura.process_material = pm
	var quad := QuadMesh.new()
	quad.size = Vector2(0.014, 0.014)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _mote_texture()
	mat.disable_receive_shadows = true
	quad.material = mat
	aura.draw_pass_1 = quad
	root.add_child(aura)


static var _mote: Texture2D

static func _mote_texture() -> Texture2D:
	if _mote:
		return _mote
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.35, Color(1, 1, 1, 0.55))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 32
	t.height = 32
	_mote = t
	return t
