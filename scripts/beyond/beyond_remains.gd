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
}
## Half the room each body takes across the trail's side, and along it.
const ROOM := {
	"elk": Vector2(1.6, 2.1), "bear": Vector2(1.8, 2.1), "mammoth": Vector2(1.3, 3.1), "serpent": Vector2(1.0, 3.6), "tortoise": Vector2(1.9, 2.4),
	"drake": Vector2(2.4, 2.5), "mantis": Vector2(1.5, 2.0), "ox": Vector2(1.7, 2.4), "hound": Vector2(1.1, 1.2),
}
const LOOK := {
	B.VALE: {"growth_amount": 0.36, "growth": Color(0.15, 0.17, 0.065)},
	B.DEEPWOOD: {"growth_amount": 0.58, "growth": Color(0.115, 0.15, 0.055), "dry": Color(0.42, 0.385, 0.28)},
	B.FROSTPEAKS: {"growth_amount": 0.0, "cover_amount": 0.62, "cover": Color(0.80, 0.85, 0.92), "dry": Color(0.50, 0.465, 0.39), "hide": Color(0.26, 0.175, 0.11), "fur": 1.0, "soil": Color(0.42, 0.44, 0.48)},
	B.BADLANDS: {"growth_amount": 0.0, "cover_amount": 0.42, "cover": Color(0.62, 0.40, 0.22), "dry": Color(0.62, 0.54, 0.41), "stain": Color(0.38, 0.22, 0.12), "soil": Color(0.48, 0.29, 0.15), "hide": Color(0.28, 0.185, 0.115), "fur": 0.0},
	B.MIREFEN: {"growth_amount": 0.60, "growth": Color(0.16, 0.19, 0.045), "dry": Color(0.42, 0.37, 0.25), "stain": Color(0.17, 0.125, 0.07), "soil": Color(0.055, 0.05, 0.03)},
	B.ASHEN: {"growth_amount": 0.0, "cover_amount": 0.36, "cover": Color(0.21, 0.20, 0.20), "char_amount": 0.62, "dry": Color(0.46, 0.415, 0.35), "stain": Color(0.16, 0.11, 0.08), "soil": Color(0.06, 0.055, 0.055), "hide": Color(0.17, 0.085, 0.055), "fur": 0.0},
	B.SHIMMER: {"growth_amount": 0.20, "growth": Color(0.20, 0.30, 0.30), "dry": Color(0.50, 0.46, 0.45), "shell": Color(0.045, 0.085, 0.085), "shell_glint": Color(0.19, 0.29, 0.26), "glass": Color(0.62, 0.48, 0.86), "glass_glow": 0.55},
	B.HIGHLANDS: {"growth_amount": 0.36, "growth": Color(0.24, 0.25, 0.11), "dry": Color(0.49, 0.445, 0.355), "hide": Color(0.19, 0.125, 0.08), "fur": 0.7},
}
static var _mats := {}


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
		ResourceLoader.load_threaded_request(DIR % k)


## Lays `who` down at root's origin. ground.call(x, z) is the height there, in root's space.
static func lay(root: Node3D, who: String, biome: int, ground: Callable, seen_to: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = who.capitalize()
	mi.mesh = load(DIR % who)
	mi.material_override = material(biome)
	mi.visibility_range_end = seen_to
	var fit := _fit(ROOM[who], ground)
	mi.position.y = fit[0]
	mi.set_instance_shader_parameter("lean", Vector2(fit[1], fit[2]))
	mi.set_instance_shader_parameter("bow", Vector3(fit[3], fit[4], fit[5]))
	mi.extra_cull_margin = 1.5
	root.add_child(mi)
	var body := StaticBody3D.new()
	body.name = "Solid"
	for s: Array in mi.mesh.get_meta("solid", []):
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(s[1][0], s[1][1], s[1][2]) * 2.0
		cs.shape = box
		cs.position = Vector3(s[0][0], s[0][1], -s[0][2])
		cs.position.y += ground.call(cs.position.x, cs.position.z)
		cs.rotation_degrees.y = -s[2]
		body.add_child(cs)
	root.add_child(body)
	return mi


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
