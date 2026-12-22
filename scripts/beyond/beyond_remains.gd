extends RefCounted
## The carcasses beside the trails beyond the Wall: nine creatures sculpted bone
## by bone in tools/sculpt/remains.py, each lying in a land it could have lived
## in and weathered by it. BeyondTrailProps places them. One mesh, one material.

const DIR := "res://models/remains/%s.res"
const SHADER := preload("res://art/shaders/remains.gdshader")
const B := BeyondWorldGen.Biome
## Who dies where; the first one of a region is met first.
const LIVED := {
	B.VALE: ["elk", "hound", "ox"], B.DEEPWOOD: ["bear", "elk", "hound"],
	B.FROSTPEAKS: ["mammoth", "hound", "elk"], B.BADLANDS: ["serpent", "ox", "drake"],
	B.MIREFEN: ["tortoise", "serpent", "bear"], B.ASHEN: ["drake", "ox", "hound"],
	B.SHIMMER: ["mantis", "elk", "tortoise"], B.HIGHLANDS: ["ox", "drake", "mammoth"],
	B.EVERFALL: ["elk", "bear", "hound"], B.SALTMIRROR: ["ox", "serpent", "mammoth"],
	B.NIGHTFOLD: ["mantis", "hound", "tortoise"], B.SHORE: ["serpent", "tortoise", "drake"],
}
## Half the room each body takes across the trail's side, and along it.
const ROOM := {
	"elk": Vector2(1.6, 2.1), "bear": Vector2(1.8, 2.1), "mammoth": Vector2(1.3, 3.1), "serpent": Vector2(1.0, 3.6), "tortoise": Vector2(1.9, 2.4),
	"drake": Vector2(2.4, 2.5), "mantis": Vector2(1.5, 2.0), "ox": Vector2(1.7, 2.4), "hound": Vector2(1.1, 1.2),
}
## How deep the ground has taken the ones that would otherwise seem to be still kneeling.
const SUNK := {"mammoth": 0.34, "elk": 0.07}
const LOOK := {
	B.VALE: {"growth_amount": 0.36, "growth": Color(0.15, 0.17, 0.065)},
	B.DEEPWOOD: {"growth_amount": 0.58, "growth": Color(0.115, 0.15, 0.055), "dry": Color(0.538, 0.493, 0.358)},
	B.FROSTPEAKS: {"growth_amount": 0.0, "cover_amount": 0.62, "cover": Color(0.80, 0.85, 0.92), "dry": Color(0.64, 0.595, 0.499), "hide": Color(0.377, 0.254, 0.16), "fur": 1.0, "soil": Color(0.42, 0.44, 0.48)},
	B.BADLANDS: {"growth_amount": 0.0, "cover_amount": 0.42, "cover": Color(0.62, 0.40, 0.22), "dry": Color(0.794, 0.691, 0.525), "stain": Color(0.38, 0.22, 0.12), "soil": Color(0.48, 0.29, 0.15), "hide": Color(0.406, 0.268, 0.167), "fur": 0.0},
	B.MIREFEN: {"growth_amount": 0.60, "growth": Color(0.16, 0.19, 0.045), "dry": Color(0.538, 0.474, 0.32), "stain": Color(0.17, 0.125, 0.07), "soil": Color(0.055, 0.05, 0.03)},
	B.ASHEN: {"growth_amount": 0.0, "cover_amount": 0.36, "cover": Color(0.21, 0.20, 0.20), "char_amount": 0.62, "dry": Color(0.589, 0.531, 0.448), "stain": Color(0.16, 0.11, 0.08), "soil": Color(0.06, 0.055, 0.055), "hide": Color(0.246, 0.123, 0.0798), "fur": 0.0},
	B.SHIMMER: {"growth_amount": 0.20, "growth": Color(0.20, 0.30, 0.30), "dry": Color(0.64, 0.589, 0.576), "shell": Color(0.072, 0.136, 0.136), "shell_glint": Color(0.285, 0.435, 0.39), "glass": Color(0.62, 0.48, 0.86), "glass_glow": 0.55},
	B.HIGHLANDS: {"growth_amount": 0.36, "growth": Color(0.24, 0.25, 0.11), "dry": Color(0.627, 0.57, 0.454), "hide": Color(0.275, 0.181, 0.116), "fur": 0.7},
	B.EVERFALL: {"growth_amount": 0.42, "growth": Color(0.30, 0.13, 0.04), "dry": Color(0.60, 0.52, 0.38), "soil": Color(0.20, 0.11, 0.05)},
	B.SALTMIRROR: {"growth_amount": 0.0, "cover_amount": 0.55, "cover": Color(0.82, 0.78, 0.77), "dry": Color(0.74, 0.70, 0.66), "stain": Color(0.46, 0.38, 0.36), "soil": Color(0.60, 0.56, 0.54), "fur": 0.0},
	B.NIGHTFOLD: {"growth_amount": 0.5, "growth": Color(0.05, 0.12, 0.17), "dry": Color(0.42, 0.45, 0.52), "soil": Color(0.03, 0.035, 0.06), "glass": Color(0.30, 0.45, 0.90), "glass_glow": 0.5},
	B.SHORE: {"growth_amount": 0.35, "growth": Color(0.09, 0.12, 0.07), "cover_amount": 0.25, "cover": Color(0.16, 0.16, 0.18), "dry": Color(0.62, 0.61, 0.57), "soil": Color(0.10, 0.10, 0.12)},
}
static var _mats := {}
static var _kept := {}   # who -> mesh, so walking back to one never reads the disk


static func material(biome: int) -> ShaderMaterial:
	if not _mats.has(biome):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		for k: String in LOOK[biome]:
			m.set_shader_parameter(k, LOOK[biome][k])
		_mats[biome] = m
	return _mats[biome]


## Starts reading the meshes off the disk in the background.
static func fetch() -> void:
	for k: String in ROOM:
		if not _kept.has(k):
			ResourceLoader.load_threaded_request(DIR % k)


static func _mesh(who: String) -> ArrayMesh:
	if not _kept.has(who):
		_kept[who] = ResourceLoader.load_threaded_get(DIR % who) if ResourceLoader.load_threaded_get_status(DIR % who) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE else load(DIR % who)
	return _kept[who]


## Lays `who` down at root's origin. ground.call(x, z) is the height there, in root's space.
static func lay(root: Node3D, who: String, biome: int, ground: Callable, seen_to: float, size := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = who.capitalize()
	mi.mesh = _mesh(who)
	mi.material_override = material(biome)
	mi.visibility_range_end = seen_to
	var fit := _fit(ROOM[who] * size, ground)
	var sunk: float = SUNK.get(who, 0.0) * size
	mi.position.y = fit[0] - sunk
	mi.scale = Vector3.ONE * size
	mi.set_instance_shader_parameter("lean", Vector2(fit[1], fit[2]))
	mi.set_instance_shader_parameter("bow", Vector3(fit[3], fit[4], fit[5]) * size)
	mi.extra_cull_margin = 1.5
	root.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "Solid"
	for s: Array in mi.mesh.get_meta("solid", []):
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(s[1][0], s[1][1], s[1][2]) * 2.0 * size
		cs.shape = box
		cs.position = Vector3(s[0][0], s[0][1], -s[0][2]) * size
		cs.position.y += ground.call(cs.position.x, cs.position.z) - sunk
		cs.rotation_degrees.y = -s[2]
		body.add_child(cs)
	root.add_child(body)
	return mi


## The giants half sunk in the Sunscar sand, for BeyondScatter to strew about.
static func giants(biome: int) -> Array:
	if not _mats.has("giant"):
		var m: ShaderMaterial = material(biome).duplicate()
		m.set_shader_parameter("size", 10.0)
		_mats["giant"] = m
	var out := []
	for k in ["giant_spine", "giant_skull"]:
		var mesh: ArrayMesh = load(DIR % k)
		mesh.surface_set_material(0, _mats["giant"])
		out.append(mesh)
	return out


## How far the ground strays from the smooth surface a body can bend to, at worst.
static func roughness(room: Vector2, ground: Callable) -> float:
	var f := _fit(room, ground)
	var worst := 0.0
	for j in 5:
		for i in 5:
			var x := (i - 2) * 0.5 * room.x
			var z := (j - 2) * 0.5 * room.y
			var y: float = f[0] + f[1] * x + f[2] * z + f[3] * x * x + f[4] * x * z + f[5] * z * z
			worst = maxf(worst, absf(float(ground.call(x, z)) - y))
	return worst


## The smooth surface nearest the ground under the body: height, two slopes, three bends.
static func _fit(room: Vector2, ground: Callable) -> Array:
	var h := []
	for j in 3:
		for i in 3:
			h.append(float(ground.call((i - 1) * room.x, (j - 1) * room.y)))
	var ax: float = (h[2] + h[5] + h[8] - h[0] - h[3] - h[6]) / 6.0
	var az: float = (h[6] + h[7] + h[8] - h[0] - h[1] - h[2]) / 6.0
	var bx: float = (h[0] + h[2] + h[3] + h[5] + h[6] + h[8]) / 6.0 - (h[1] + h[4] + h[7]) / 3.0
	var bz: float = (h[0] + h[1] + h[2] + h[6] + h[7] + h[8]) / 6.0 - (h[3] + h[4] + h[5]) / 3.0
	var mean := 0.0
	for v: float in h:
		mean += v / 9.0
	var xz: float = (h[0] + h[8] - h[2] - h[6]) / 4.0
	return [mean - (bx + bz) * 2.0 / 3.0, ax / room.x, az / room.y, bx / (room.x * room.x), xz / (room.x * room.y), bz / (room.y * room.y)]
