class_name MountRig
extends Node3D
## The body of a mount, built and animated in code (no imported models, like
## the characters and the monsters), but out of smooth swept shapes
## (MountMesh.tube) with painted coats, so each animal reads as one body.
##
## A look with a "model" (the kirin) wears a sculpted skin instead: one mesh
## with real joints made by tools/sculpt, on a skeleton that follows the same
## pivots, walked by mount_gait.gd (feet stay where they are planted).
##
## Kinds: kirin, wolf, lizard, ram, griffin, drake. MountCatalog's "look"
## picks the kind and overrides its proportions, colours, coat pattern and
## features (armour, glowing mane, wings...).
##
## Faces -Z; the origin is on the ground under the saddle. Mount sets
## move_speed / turn_rate / vert_speed / fly / climb each frame and reads
## seat_y (top of the saddle) and half_size (for its collision box).
##
## Gaits: a four-beat walk blends into a gallop (hind legs then front) by
## speed; flyers tuck their legs and beat their wings, gliding when fast and
## sinking; idle animals breathe, look about, flick ears and swish tails.

## Set by Mount each frame.
var move_speed := 0.0
var turn_rate := 0.0
var vert_speed := 0.0
var fly := 0.0          # 0 on the ground .. 1 flying (blended by Mount)
var airborne := false
var walk_speed := 7.0   # the rider's walk / gallop speeds, to pick the gait
var gallop_speed := 14.0

## Read by Mount.
var seat_y := 1.3
var half_size := Vector3(0.4, 0.8, 1.0)
var saddle_point := Vector3.ZERO   # in rig space, before scale

var look: Dictionary
var kind := "kirin"
var P: Dictionary   # proportions, after overrides
var size := 1.0

var _p := {}         # pivot name -> Node3D
var _gait: RefCounted       # sculpted animals only
var _skel: Skeleton3D
var _bones: Array = []      # the pivot each bone follows
var _hair_mat: ShaderMaterial
var _rest := {}      # pivot name -> Vector3 rest rotation
var _legs: Array = []   # [name prefix, side, front(bool), phase offset index]
var _phase := 0.0
var _t := 0.0
var _gallop := 0.0
var _speed := 0.0
var _flap := 0.0
var _flap_amp := 0.0
var _glide := 0.0
var _bank := 0.0
var _drift := Vector3.ZERO
var _pitch := 0.0
var _look_yaw := 0.0
var _look_goal := 0.0
var _look_t := 2.0
var _ear_t := 1.5
var _ear := 0.0
var _swish_t := 3.0
var _swish := 0.0
var _rng := RandomNumberGenerator.new()
var _spawn := 1.0

# Materials
var m_coat: ShaderMaterial
var m_dark: ShaderMaterial
var m_hoof: ShaderMaterial
var m_hair: ShaderMaterial
var m_eye: ShaderMaterial
var m_horn: ShaderMaterial
var m_glow: ShaderMaterial
var m_metal: ShaderMaterial
var m_gold: ShaderMaterial
var m_leather: ShaderMaterial
var m_cloth: ShaderMaterial
var m_feather: ShaderMaterial
var m_feather2: ShaderMaterial
var m_membrane: ShaderMaterial

## Body plans. Lengths in metres at size 1. Angles in radians.
## H: height of the back at the withers. L: body length. W/D: half width and
## half depth of the barrel. neck [length, rise angle, base rx, base ry, top r].
## head [length, droop angle, skull rx, skull ry, muzzle rx, muzzle ry].
## front/hind: [[abs angle per segment], [fraction per segment], [radius per joint]].
const PLANS := {
	"kirin": {"H": 1.43, "L": 1.5, "W": 0.262, "D": 0.32, "belly": 0.275, "feet": "hoof"},
	"horse": {"H": 1.5, "L": 1.5, "W": 0.33, "D": 0.36, "waist": 1.0,
		"neck": [0.82, 0.95, 0.17, 0.27, 0.13], "head": [0.6, 0.95, 0.1, 0.13, 0.08, 0.1],
		"front": [[-0.18, 0.0, 0.0], [0.40, 0.33, 0.27], [0.11, 0.075, 0.048, 0.05]],
		"hind": [[0.42, -0.5, 0.0], [0.38, 0.36, 0.26], [0.15, 0.09, 0.05, 0.05]],
		"tail": "hair", "tail_len": 0.95, "feet": "hoof", "ears": [0.14, 0.04], "mane": true},
	"wolf": {"H": 1.35, "L": 1.45, "W": 0.3, "D": 0.34, "waist": 0.72,
		"neck": [0.5, 0.55, 0.19, 0.24, 0.15], "head": [0.55, 0.12, 0.14, 0.13, 0.065, 0.07],
		"front": [[-0.12, 0.05, 0.35], [0.42, 0.38, 0.2], [0.1, 0.07, 0.05, 0.06]],
		"hind": [[0.55, -0.65, 0.3], [0.38, 0.38, 0.24], [0.14, 0.08, 0.05, 0.06]],
		"tail": "bushy", "tail_len": 0.9, "feet": "paw", "ears": [0.16, 0.07], "mane": false, "ruff": true},
	"lizard": {"H": 0.95, "L": 1.9, "W": 0.42, "D": 0.27, "waist": 0.95,
		"neck": [0.45, 0.25, 0.2, 0.17, 0.14], "head": [0.55, 0.1, 0.17, 0.1, 0.1, 0.06],
		"front": [[0.0, 0.0, 0.2], [0.42, 0.45, 0.13], [0.09, 0.07, 0.05, 0.05]],
		"hind": [[0.0, 0.0, 0.2], [0.45, 0.45, 0.1], [0.11, 0.08, 0.05, 0.05]],
		"sprawl": 1.05, "tail": "long", "tail_len": 2.0, "feet": "claw", "ears": [], "mane": false},
	"ram": {"H": 1.32, "L": 1.25, "W": 0.36, "D": 0.38, "waist": 1.0,
		"neck": [0.42, 0.65, 0.2, 0.24, 0.15], "head": [0.42, 0.85, 0.12, 0.13, 0.075, 0.08],
		"front": [[-0.1, 0.0, 0.0], [0.42, 0.33, 0.25], [0.1, 0.065, 0.045, 0.05]],
		"hind": [[0.38, -0.45, 0.0], [0.4, 0.35, 0.25], [0.13, 0.08, 0.045, 0.05]],
		"tail": "short", "tail_len": 0.2, "feet": "hoof", "ears": [0.12, 0.05], "mane": false},
	"griffin": {"H": 1.55, "L": 1.6, "W": 0.36, "D": 0.38, "waist": 0.8,
		"neck": [0.6, 0.9, 0.2, 0.25, 0.15], "head": [0.5, 0.15, 0.15, 0.16, 0.07, 0.07],
		"front": [[-0.15, 0.05, 0.15], [0.42, 0.36, 0.22], [0.12, 0.08, 0.05, 0.05]],
		"hind": [[0.5, -0.6, 0.25], [0.38, 0.38, 0.24], [0.16, 0.09, 0.055, 0.06]],
		"tail": "tuft", "tail_len": 1.2, "feet": "paw", "front_feet": "talon", "ears": [0.12, 0.05], "mane": false,
		"wings": "feather", "span": 2.6},
	"drake": {"H": 1.6, "L": 2.1, "W": 0.42, "D": 0.4, "waist": 0.85,
		"neck": [1.1, 0.7, 0.2, 0.24, 0.13], "head": [0.7, 0.25, 0.17, 0.13, 0.1, 0.07],
		"front": [[-0.05, 0.1, 0.3], [0.42, 0.38, 0.2], [0.13, 0.09, 0.06, 0.06]],
		"hind": [[0.5, -0.55, 0.25], [0.38, 0.38, 0.24], [0.18, 0.1, 0.06, 0.07]],
		"tail": "long", "tail_len": 2.6, "feet": "claw", "ears": [], "mane": false,
		"wings": "membrane", "span": 3.2, "spines": true, "horns": "swept"},
}


func setup(p_look: Dictionary) -> void:
	look = p_look
	kind = look.get("kind", "kirin")
	P = (PLANS.get(kind, PLANS.kirin) as Dictionary).duplicate(true)
	for k in look.get("plan", {}):
		P[k] = look.plan[k]
	size = float(look.get("size", 1.0))
	_rng.seed = hash(String(look.get("id", kind)))
	_make_materials()
	if look.has("model"):
		_build_sculpted()
	else:
		_build()
		MeshMerge.merge_children(self)   # 185 feathers -> a few meshes per pivot
	scale = Vector3.ONE * size


## Pops the animal into view (a whistle).
func spawn_in() -> void:
	_spawn = 0.0


# ================================================================ materials

func _toon(c: Color, opts := {}, outline := 1.5) -> ShaderMaterial:
	var m := ArtStyle.toon(c, opts)
	if outline > 0.0:
		m.next_pass = ArtStyle.outline(outline)
	return m


func _make_materials() -> void:
	var c: Dictionary = look.get("colors", {})
	m_coat = _toon(Color.WHITE, {"use_vertex_color": true, "paint_strength": 0.2, "paint_scale": 1.6,
		"rim_strength": 0.45, "specular_strength": float(look.get("sheen", 0.25)), "specular_glossiness": 18.0})
	m_dark = _toon(Color(0.06, 0.05, 0.05), {"rim_strength": 0.1, "specular_strength": 0.6, "specular_glossiness": 64.0}, 0.0)
	m_hoof = _toon(c.get("hoof", Color(0.18, 0.15, 0.13)), {"specular_strength": 0.4, "specular_glossiness": 40.0})
	m_hair = _toon(c.get("mane", Color(0.12, 0.09, 0.07)), {"paint_strength": 0.3, "paint_scale": 4.0, "rim_strength": 0.5,
		"specular_strength": 0.35, "specular_glossiness": 30.0}, 1.2)
	if look.get("glow_mane", false):
		var g: Color = c.get("glow", Color(0.5, 0.8, 1.0))
		m_hair = ArtStyle.glow(g, 3.2)
	m_eye = _toon(c.get("eye", Color(0.05, 0.035, 0.03)), {"specular_strength": 1.0, "specular_glossiness": 96.0, "rim_strength": 0.0}, 0.0)
	if c.has("eye_glow"):
		m_eye = ArtStyle.glow(c.eye_glow, 3.0)
	m_horn = _toon(Color.WHITE, {"use_vertex_color": true, "specular_strength": 0.45, "specular_glossiness": 36.0})
	m_glow = ArtStyle.glow(c.get("glow", Color(1.0, 0.6, 0.25)), 2.6)
	m_metal = _toon(c.get("metal", Color(0.66, 0.68, 0.72)), {"specular_strength": 0.9, "specular_glossiness": 70.0, "rim_strength": 0.5})
	m_gold = _toon(Color(0.86, 0.66, 0.28), {"specular_strength": 0.9, "specular_glossiness": 60.0}, 1.2)
	m_leather = _toon(c.get("saddle", Color(0.36, 0.21, 0.12)), {"specular_strength": 0.3, "specular_glossiness": 24.0, "rim_strength": 0.3}, 1.3)
	m_cloth = _toon(c.get("cloth", Color(0.5, 0.15, 0.12)), {"paint_strength": 0.25, "rim_strength": 0.25}, 1.3)
	var fa: Color = c.get("feather", c.get("coat", Color(0.5, 0.4, 0.3)))
	var fb: Color = c.get("feather_tip", fa.darkened(0.35))
	m_feather = ArtStyle.cloth(fa, fb, {"trim_width": 0.22, "paint_strength": 0.15})
	m_feather.set_shader_parameter("use_vertex_color", true)
	m_feather2 = ArtStyle.cloth(fa.lightened(0.15), fa, {"trim_width": 0.12, "paint_strength": 0.15})
	m_feather2.set_shader_parameter("use_vertex_color", true)
	var mem: Color = c.get("membrane", Color(0.45, 0.18, 0.12))
	m_membrane = ArtStyle.cloth(mem, c.get("glow", mem.lightened(0.3)), {"trim_width": 0.05, "paint_strength": 0.2})


## The coat: base along the body, lighter belly, and a pattern.
func _paint() -> Callable:
	var c: Dictionary = look.get("colors", {})
	var coat: Color = c.get("coat", Color(0.5, 0.35, 0.22))
	var belly: Color = c.get("belly", coat.lightened(0.2))
	var pat: String = look.get("pattern", "plain")
	var pat_c: Color = c.get("pattern", coat.darkened(0.3))
	var seed_v := _rng.randi() % 97
	return func(pos: Vector3, along: float, around: float, base: Color) -> Color:
		var col := base
		var down := clampf((-sin(around) - 0.15) / 0.6, 0.0, 1.0)
		col = col.lerp(belly, down * 0.85)
		match pat:
			"dapple":
				var n := MountMesh.noise3(pos, 9.0, seed_v)
				if n > 0.62 and down < 0.6:
					col = col.lerp(pat_c, 0.55)
			"spots":
				var n2 := MountMesh.noise3(pos, 6.0, seed_v)
				if n2 > 0.66:
					col = col.lerp(pat_c, 0.8)
			"stripes":
				var s := sin(pos.z * 13.0 + MountMesh.noise3(pos, 3.0, seed_v) * 4.0)
				if s > 0.55 and down < 0.7:
					col = col.lerp(pat_c, 0.75)
			"scales":
				var n3 := MountMesh.noise3(pos, 22.0, seed_v)
				col = col.darkened(0.18 * n3)
				if down < 0.3:
					col = col.lerp(pat_c, 0.35 * clampf(sin(around) * 1.4, 0.0, 1.0))
			"saddleback":
				if sin(around) > 0.45:
					col = col.lerp(pat_c, 0.7)
		return col


func _coat_c(key: String, fallback: Color) -> Color:
	return look.get("colors", {}).get(key, fallback)


# ================================================================ building

func _piv(parent: Node3D, key: String, pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.name = key
	n.position = pos
	n.rotation = rot
	parent.add_child(n)
	_p[key] = n
	_rest[key] = rot
	return n


func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos := Vector3.ZERO, rot := Vector3.ZERO, scl := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


## Points a mesh made along +Y (along_y) or +Z from `pos` toward `dir`.
func _aim(mi: MeshInstance3D, pos: Vector3, dir: Vector3, along_y: bool) -> void:
	var up := Vector3.UP if absf(dir.normalized().dot(Vector3.UP)) < 0.95 else Vector3.BACK
	var b := Basis.looking_at(dir, up)
	if along_y:
		b = b * Basis(Vector3.RIGHT, -PI * 0.5)
	else:
		b = b * Basis(Vector3.UP, PI)
	mi.transform = Transform3D(b, pos)


func _ball(parent: Node3D, mat: Material, pos: Vector3, r: Vector3) -> MeshInstance3D:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 14
	sm.rings = 8
	return _mesh(parent, sm, mat, pos, Vector3.ZERO, r)


func _build() -> void:
	var H: float = P.H
	var L: float = P.L
	var W: float = P.W
	var D: float = P.D
	var yc := H - D            # barrel centre line
	var coat := _coat_c("coat", Color(0.5, 0.35, 0.22))
	var paint := _paint()

	var root := _piv(self, "root", Vector3.ZERO)
	var body := _piv(root, "body", Vector3(0, yc, 0))
	saddle_point = Vector3(0, yc + D * 0.98, -L * 0.06)

	# Barrel: rump to chest.
	var waist: float = P.get("waist", 1.0)
	var bp := [Vector3(0, 0.08 * D, 0.64 * L), Vector3(0, 0.08 * D, 0.44 * L), Vector3(0, (1.0 - waist) * D * 0.6, 0.14 * L),
		Vector3(0, -0.06 * D, -0.16 * L), Vector3(0, 0.04 * D, -0.44 * L), Vector3(0, -0.12 * D, -0.62 * L)]
	var br := [Vector2(0.55 * W, 0.65 * D), Vector2(0.97 * W, 0.95 * D), Vector2(0.98 * W * waist, 0.92 * D * waist),
		Vector2(1.0 * W, 1.05 * D), Vector2(0.9 * W, 1.0 * D), Vector2(0.55 * W, 0.72 * D)]
	var bc := [coat, coat, coat, coat, coat, coat]
	_mesh(body, MountMesh.tube(bp, br, 22, bc, Vector3.UP, paint, 5), m_coat)
	if kind == "ram":
		_wool(body, W, D, L)

	_build_neck_head(body, yc, H, L, W, D, coat, paint)
	_build_legs(body, yc, L, W, D, coat, paint)
	_build_tail(body, L, D, coat, paint)
	if P.has("wings"):
		_build_wings(body, L, W, D)
	if P.get("spines", false):
		_spines(body, L, D)
	if look.get("armor", false):
		_barding(body, L, W, D)
	_tack(body, L, W, D)

	var saddle_top := saddle_point.y + 0.1
	seat_y = saddle_top * size
	half_size = Vector3(W * 1.1, (yc + D) * 0.5, L * 0.7) * size


## A skin from tools/sculpt on a skeleton. Each bone simply follows a pivot.
func _build_sculpted() -> void:
	var mesh: ArrayMesh = load(String(look.model))
	var shape: Dictionary = mesh.get_meta("shape")
	var root := _piv(self, "root", Vector3.ZERO)
	var at := {"": Vector3.ZERO}
	_skel = Skeleton3D.new()
	root.add_child(_skel)
	var skin := Skin.new()
	for e: Array in mesh.get_meta("pivots"):
		var key: String = e[0]
		var p := Vector3(e[2][0], e[2][1], e[2][2])
		at[key] = p
		_bones.append(_piv(_p[e[1]] if e[1] != "" else root, key, p - at[e[1]]))
		_skel.add_bone(key)
		skin.add_bind(_bones.size() - 1, Transform3D(Basis(), -p))
	var mi := MeshInstance3D.new()
	mi.name = "Skin"
	mi.mesh = mesh
	mi.skin = skin
	_skel.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.custom_aabb = mesh.get_aabb().grow(0.6)
	var c: Dictionary = look.get("colors", {})
	var hide := ShaderMaterial.new()
	hide.shader = preload("res://art/shaders/hide.gdshader")
	for k: String in ["coat", "belly", "legs", "muzzle", "scales", "scale_edge", "hoof", "spots", "glow"]:
		if c.has(k):
			hide.set_shader_parameter(k, c[k])
	hide.set_shader_parameter("hoof_glow", 1.6 if look.get("glow_hooves", false) else 0.0)
	hide.set_shader_parameter("scale_amount", float(look.get("scaled", 1.0)))
	hide.set_shader_parameter("rim_strength", 0.45)
	hide.set_shader_parameter("specular_strength", float(look.get("sheen", 0.25)))
	hide.set_shader_parameter("specular_glossiness", 18.0)
	hide.next_pass = ArtStyle.outline(1.5)
	mi.set_surface_override_material(0, hide)
	for i in [1, 2]:
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/mane.gdshader")
		var a: Color = c.get("mane" if i == 1 else "horn", Color(0.3, 0.2, 0.12))
		m.set_shader_parameter("root_color", a)
		m.set_shader_parameter("tip_color", c.get("mane_tip" if i == 1 else "horn_tip", a.lightened(0.3)))
		m.set_shader_parameter("sway", 0.016 if i == 1 else 0.0)
		m.set_shader_parameter("glow", 1.3 if i == 1 and look.get("glow_mane", false) else 0.0)
		m.set_shader_parameter("rim_strength", 0.4)
		if i == 2:
			m.next_pass = ArtStyle.outline(0.7)
		mi.set_surface_override_material(i, m)
		if i == 1:
			_hair_mat = m
	for e: Array in shape.eyes:
		for s: float in [-1.0, 1.0]:
			var q := Vector3(e[0] * s, e[1], e[2]) - (at.head as Vector3)
			_ball(_p.head, m_eye, q, Vector3.ONE * float(e[3]))
			var out := Vector3(shape.eye_out[0] * s, shape.eye_out[1], shape.eye_out[2]).normalized()
			if not c.has("eye_glow"):
				_ball(_p.head, m_dark, q + out * float(e[3]) * 0.55, Vector3.ONE * float(e[3]) * 0.62)
			var glint := _ball(_p.head, ArtStyle.glow(Color(1, 1, 1), 1.5), q + (out + Vector3(0, 0.45, -0.15)).normalized() * float(e[3]) * 0.98, Vector3.ONE * float(e[3]) * 0.2)
			glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var body: Node3D = _p.body
	saddle_point = Vector3(0, P.H, float(shape.saddle_z))
	_tack(body, P.L, P.W, P.D)
	# A halter: noseband and browband that fit the head.
	var fwd := Vector3(shape.hdir[0], shape.hdir[1], shape.hdir[2])
	var up := Vector3.RIGHT.cross(fwd).normalized()
	for band: String in ["noseband", "browband"]:
		var b: Array = shape[band]
		var mid := Vector3(b[0][0], b[0][1], b[0][2]) - (at.head as Vector3)
		var ring := []
		var rr := []
		for k in 13:
			var a := TAU * k / 12.0
			ring.append(mid + Vector3(cos(a) * float(b[1]), 0, 0) + up * sin(a) * float(b[2]))
			rr.append(Vector2(0.006, 0.014))
		_mesh(_p.head, MountMesh.tube(ring, rr, 6, [], fwd, Callable(), 2, false), m_leather)
	if look.get("armor", false):
		_war_plate(body, fwd, up, shape, at.head)
	seat_y = (saddle_point.y + 0.1) * size
	half_size = Vector3(P.W * 1.1, P.H * 0.5, P.L * 0.7) * size
	_gait = preload("res://scripts/mounts/mount_gait.gd").new()
	_gait.setup(_p, body)
	_follow_bones()


## War-plate for a sculpted animal: a chest plate in three lames with a boss,
## and a face plate down the nose.
func _war_plate(body: Node3D, fwd: Vector3, up: Vector3, shape: Dictionary, head_at: Vector3) -> void:
	for row in 3:
		var pts := []
		var rad := []
		var grow := 1.0 - row * 0.07
		for k in 9:
			var a := lerpf(-1.5, 1.5, float(k) / 8.0)
			pts.append(Vector3(sin(a) * 0.288 * grow, 0.17 - row * 0.105 - cos(a) * 0.10, -0.34 - cos(a) * (0.335 - row * 0.015)))
			rad.append(Vector2(0.012, 0.066))
		_mesh(body, MountMesh.tube(pts, rad, 8, [], Vector3.UP, Callable(), 3), m_metal)
	_ball(body, m_gold, Vector3(0, -0.04, -0.675), Vector3(0.05, 0.05, 0.025))
	var a0 := Vector3(shape.browband[0][0], shape.browband[0][1], shape.browband[0][2]) - head_at
	_mesh(_p.head, MountMesh.tube([a0 + up * 0.062 + fwd * 0.03, a0 + up * 0.066 + fwd * 0.12, a0 + up * 0.048 + fwd * 0.25, a0 + up * 0.028 + fwd * 0.38],
		[Vector2(0.034, 0.02), Vector2(0.046, 0.024), Vector2(0.036, 0.02), Vector2(0.018, 0.014)], 12, [], up, Callable(), 3), m_metal)
	_ball(_p.head, m_gold, a0 + up * 0.092 + fwd * 0.11, Vector3(0.018, 0.014, 0.018))


func _follow_bones() -> void:
	var inv: Transform3D = (_p.root as Node3D).global_transform.affine_inverse()
	for i in _bones.size():
		_skel.set_bone_pose(i, inv * (_bones[i] as Node3D).global_transform)


func _build_neck_head(body: Node3D, yc: float, H: float, L: float, W: float, D: float, coat: Color, paint: Callable) -> void:
	var nk: Array = P.neck
	var hd: Array = P.head
	var NL: float = nk[0]
	var NA: float = nk[1]
	var base := Vector3(0, D * 0.4, -L * 0.5)
	var dir := Vector3(0, sin(NA), -cos(NA))
	var neck := _piv(body, "neck", base)
	var bend := Vector3(0, 0.0, -0.08 * NL)   # a gentle arch
	var np := [-dir * NL * 0.25, dir * NL * 0.3 + Vector3(0, 0.05 * NL, 0) + bend, dir * NL * 0.75 + bend * 0.5, dir * NL * 1.02]
	var nr := [Vector2(nk[2] * 1.15, nk[3] * 1.15), Vector2(nk[2], nk[3]), Vector2(lerpf(nk[2], nk[4], 0.6), lerpf(nk[3], nk[4] * 1.2, 0.6)), Vector2(nk[4], nk[4] * 1.15)]
	_mesh(neck, MountMesh.tube(np, nr, 18, [coat, coat, coat, coat], Vector3.UP, paint, 4), m_coat)
	if P.get("mane", false):
		_mane(neck, dir, NL, nk)
	if P.get("ruff", false):
		_ruff(neck, dir, NL, nk)
	if kind == "griffin":
		_feather_collar(neck, dir, NL, nk)

	var head := _piv(neck, "head", dir * NL)
	var HL: float = hd[0]
	var HA: float = hd[1]
	var hdir := Vector3(0, -sin(HA), -cos(HA))
	var up := Vector3(0, cos(HA), -sin(HA))   # the top of the skull
	var face := _coat_c("face", coat)
	var muzzle_c := _coat_c("muzzle", face.darkened(0.15))
	var hp := [hdir * -0.05 + up * 0.02, hdir * HL * 0.22 + up * 0.01, hdir * HL * 0.55 - up * 0.02, hdir * HL * 0.85 - up * 0.03, hdir * HL]
	var hr := [Vector2(hd[2] * 0.8, hd[3] * 0.75), Vector2(hd[2], hd[3]), Vector2(lerpf(hd[2], hd[4], 0.5), lerpf(hd[3], hd[5], 0.4)),
		Vector2(hd[4], hd[5]), Vector2(hd[4] * 0.8, hd[5] * 0.75)]
	if kind in ["lizard", "drake"]:
		hr[3] = Vector2(hd[4] * 1.1, hd[5])
	_mesh(head, MountMesh.tube(hp, hr, 18, [face, face, face, muzzle_c, muzzle_c], up, paint, 4), m_coat)
	# Jaw for the long-snouted (wolf, lizard, drake): a lower tube under the snout.
	if kind in ["wolf", "lizard", "drake"]:
		var jaw := _piv(head, "jaw", hdir * HL * 0.2 - up * hd[3] * 0.45)
		_mesh(jaw, MountMesh.tube([Vector3.ZERO, hdir * HL * 0.45 - up * 0.01, hdir * HL * 0.76], [Vector2(hd[2] * 0.7, hd[3] * 0.35),
			Vector2(hd[4] * 0.9, hd[5] * 0.4), Vector2(hd[4] * 0.6, hd[5] * 0.3)], 12, [muzzle_c, muzzle_c, muzzle_c], up, Callable(), 3), m_coat)
		_mesh(jaw, MountMesh.tube([hdir * HL * 0.1, hdir * HL * 0.7], [Vector2(hd[4] * 0.75, 0.012), Vector2(hd[4] * 0.55, 0.01)], 8, [], up, Callable(), 1), m_dark)
	# Eyes, with a white glint.
	for s: float in [-1.0, 1.0]:
		var at: Vector3 = hdir * HL * 0.24 + up * hd[3] * 0.38 + Vector3(s * hd[2] * 0.86, 0, 0)
		_ball(head, m_eye, at, Vector3(0.028, 0.03, 0.032) * (1.25 if kind in ["griffin", "lizard", "drake"] else 1.0))
		var glint := _ball(head, ArtStyle.glow(Color(1, 1, 1), 1.5), at + Vector3(s * 0.022, 0.012, -0.012), Vector3.ONE * 0.007)
		glint.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# Nostrils.
		if kind in ["horse", "ram", "wolf"]:
			_ball(head, m_dark, hdir * HL * 0.97 + up * hd[5] * 0.15 + Vector3(s * hd[4] * 0.5, 0, 0), Vector3(0.018, 0.026, 0.02))
	# Ears.
	var ears: Array = P.get("ears", [])
	if not ears.is_empty():
		for s: float in [-1.0, 1.0]:
			var ear := _piv(head, "ear_%s" % ("r" if s > 0 else "l"), up * hd[3] * 0.8 + hdir * 0.02 + Vector3(s * hd[2] * 0.55, 0, 0),
				Vector3(-0.25, 0, s * -0.3))
			_mesh(ear, MountMesh.tube([Vector3.ZERO, Vector3(0, ears[0] * 0.5, -0.01), Vector3(0, ears[0], 0.01)],
				[Vector2(ears[1], ears[1] * 0.6), Vector2(ears[1] * 0.85, ears[1] * 0.5), Vector2(0.008, 0.006)], 10,
				[face, face, face.darkened(0.3)], Vector3.BACK, Callable(), 3), m_coat)
	match kind:
		"horse":
			# Forelock falling between the ears.
			if P.get("mane", false):
				for i in 3:
					var a: Vector3 = up * hd[3] * 0.9 + Vector3((i - 1) * 0.025, 0, 0)
					_mesh(head, MountMesh.tube([a, a + up * 0.04 + hdir * 0.04, a + hdir * 0.16 - up * 0.02, a + hdir * 0.22 - up * 0.07],
						[Vector2(0.03, 0.01), Vector2(0.028, 0.01), Vector2(0.02, 0.008), Vector2(0.004, 0.004)], 6, [], Vector3.UP, Callable(), 3), m_hair)
			if look.get("horn", false):   # a unicorn's spiral horn
				var hm := MountMesh.horn(0.45, 0.04, Vector3(0, 0, -0.12), [_coat_c("horn", Color(0.95, 0.85, 0.55)), Color(1, 1, 0.9)])
				_mesh(head, hm, m_horn, up * hd[3] * 0.95 + hdir * 0.08, Vector3(-0.5 - HA * 0.6, 0, 0))
		"ram":
			for s: float in [-1.0, 1.0]:
				var sp := MountMesh.spiral(1.15, 0.13, 0.05, 0.065, s, [_coat_c("horn", Color(0.72, 0.62, 0.46)), _coat_c("horn", Color(0.72, 0.62, 0.46)).darkened(0.35)])
				_mesh(head, sp, m_horn, up * hd[3] * 0.65 + hdir * 0.02 + Vector3(s * hd[2] * 0.75, 0, 0), Vector3(0.2, 0, 0))
			# Beard.
			_mesh(head, MountMesh.tube([hdir * HL * 0.8 - up * hd[5] * 0.6, hdir * HL * 0.78 - up * 0.16, hdir * HL * 0.74 - up * 0.26],
				[Vector2(0.035, 0.025), Vector2(0.03, 0.02), Vector2(0.004, 0.004)], 8, [], Vector3.BACK, Callable(), 3), m_hair)
		"griffin":
			# Hooked beak and a crest of feathers.
			var beak_c := _coat_c("beak", Color(0.95, 0.72, 0.22))
			_mesh(head, MountMesh.tube([hdir * HL * 0.55 + up * 0.03, hdir * HL * 0.85 + up * 0.04, hdir * HL * 1.05 - up * 0.02, hdir * HL * 1.08 - up * 0.1],
				[Vector2(hd[4] * 1.2, hd[5] * 1.2), Vector2(hd[4] * 0.9, hd[5] * 0.9), Vector2(hd[4] * 0.45, hd[5] * 0.5), Vector2(0.006, 0.006)], 12,
				[beak_c, beak_c, beak_c.darkened(0.2), beak_c.darkened(0.5)], up, Callable(), 4), m_horn)
			for i in 7:
				var f := MountMesh.feather(0.26 - i * 0.012, 0.07, 0.35)
				_mesh(head, f, m_feather2, up * hd[3] * 0.7 - hdir * 0.02 * i + Vector3((i - 3) * 0.03, 0, 0), Vector3(0.55 + absf(i - 3) * 0.08, (i - 3) * 0.12, 0))
		"drake", "lizard":
			if P.get("horns", "") == "swept" or kind == "drake":
				var hc := _coat_c("horn", Color(0.22, 0.18, 0.16))
				for s: float in [-1.0, 1.0]:
					var hm2 := MountMesh.horn(0.55, 0.05, Vector3(s * 0.08, -0.12, 0.22), [hc, hc.lightened(0.35)])
					_mesh(head, hm2, m_horn, up * hd[3] * 0.6 + Vector3(s * hd[2] * 0.6, 0, 0) - hdir * 0.02, Vector3(-1.25, 0, s * -0.35))
					var hm3 := MountMesh.horn(0.22, 0.03, Vector3(s * 0.05, 0, 0.06), [hc, hc.lightened(0.3)])
					_mesh(head, hm3, m_horn, Vector3(s * hd[2] * 0.9, -hd[3] * 0.2, 0) + hdir * 0.1, Vector3(-1.4, 0, s * -0.9))
			else:
				# Lizard: a frill of small spikes behind the head.
				for i in 7:
					var a2 := -0.9 + i * 0.3
					var at2 := Vector3(sin(a2) * hd[2] * 1.05, cos(a2) * hd[3] * 0.8, 0.02)
					_mesh(head, MountMesh.horn(0.12, 0.022, Vector3(0, 0, 0.04), [_coat_c("frill", Color(0.85, 0.4, 0.2)), Color(1, 0.8, 0.4)]),
						m_horn, at2, Vector3(-1.2, 0, -a2 * 0.9))


func _mane(neck: Node3D, dir: Vector3, NL: float, nk: Array) -> void:
	var up := (Vector3.UP - dir * Vector3.UP.dot(dir)).normalized()
	var n := 16
	for i in n:
		var t := lerpf(0.02, 1.0, float(i) / (n - 1))
		var ry := lerpf(nk[3], nk[4] * 1.15, t)
		var b := dir * NL * t + up * ry * 0.92
		var side := 1.0 if i % 3 != 0 else 0.6
		var drop := lerpf(0.36, 0.22, t) * (0.85 + _rng.randf() * 0.3)
		var pts := [b - up * 0.02, b + up * 0.05 + Vector3(side * 0.03, 0, 0), b + Vector3(side * 0.12, -drop * 0.35, 0.02), b + Vector3(side * 0.16, -drop, 0.05)]
		var w := 0.045 + _rng.randf() * 0.015
		_mesh(neck, MountMesh.tube(pts, [Vector2(w, 0.014), Vector2(w, 0.016), Vector2(w * 0.8, 0.012), Vector2(0.004, 0.003)],
			6, [], Vector3(1, 0, 0), Callable(), 3), m_hair)


func _ruff(neck: Node3D, dir: Vector3, NL: float, nk: Array) -> void:
	var fur := _coat_c("belly", Color(0.8, 0.78, 0.74))
	var fm := _toon(fur, {"paint_strength": 0.3, "paint_scale": 5.0})
	for i in 14:
		var a := TAU * i / 14.0
		var at := dir * NL * 0.1 + Vector3(cos(a) * nk[2] * 1.05, sin(a) * nk[3] * 1.05, 0)
		var m := MountMesh.horn(0.2, 0.06, Vector3(0, 0, 0.0), [fur, fur.lightened(0.1)])
		_aim(_mesh(neck, m, fm), at, Vector3(cos(a) * 0.4, sin(a) * 0.4, 0.6), true)


func _feather_collar(neck: Node3D, dir: Vector3, NL: float, nk: Array) -> void:
	for row in 4:
		var t := 0.15 + row * 0.22
		for i in 10:
			var a := -PI * 0.15 + TAU * i / 10.0
			var r := lerpf(nk[2], nk[4], t)
			var at := dir * NL * t + Vector3(cos(a) * r * 1.02, sin(a) * r * 1.02, 0)
			var f := MountMesh.feather(0.2, 0.09, -0.2, 0.8)
			_aim(_mesh(neck, f, m_feather2), at, -dir + Vector3(cos(a), sin(a), 0) * 0.35, false)


func _wool(body: Node3D, W: float, D: float, L: float) -> void:
	var wool := _coat_c("coat", Color(0.8, 0.76, 0.66))
	var wm := _toon(wool, {"paint_strength": 0.35, "paint_scale": 6.0, "rim_strength": 0.5})
	for i in 26:
		var a := _rng.randf_range(-0.5, PI + 0.5)
		var z := _rng.randf_range(-0.5, 0.55) * L
		var at := Vector3(cos(a) * W * 0.85, sin(a) * D * 0.82 + 0.03, z)
		_ball(body, wm, at, Vector3(0.17, 0.13, 0.19) * _rng.randf_range(0.8, 1.2))


func _build_legs(body: Node3D, yc: float, L: float, W: float, D: float, coat: Color, paint: Callable) -> void:
	var sprawl: float = P.get("sprawl", 0.0)
	# [key, side, front, attach]
	var spots := [
		["fl", -1.0, true, Vector3(-W * 0.62, -D * 0.25, -L * 0.42)],
		["fr", 1.0, true, Vector3(W * 0.62, -D * 0.25, -L * 0.42)],
		["hl", -1.0, false, Vector3(-W * 0.6, -D * 0.1, L * 0.42)],
		["hr", 1.0, false, Vector3(W * 0.6, -D * 0.1, L * 0.42)],
	]
	var lower_c := _coat_c("legs", coat)
	for sp: Array in spots:
		var front: bool = sp[2]
		var spec: Array = P.front if front else P.hind
		var ang: Array = spec[0]
		var frac: Array = spec[1]
		var rad: Array = spec[2]
		var key: String = sp[0]
		var side: float = sp[1]
		var attach: Vector3 = sp[3]
		var hgt := yc + attach.y
		var reach := 0.0
		for i in ang.size():
			reach += float(frac[i]) * cos(float(ang[i]))
		if sprawl > 0.0:
			# Upper segment points out sideways, the rest hang down.
			reach = float(frac[1]) * cos(float(ang[1])) + float(frac[2]) * cos(float(ang[2]))
		var unit := hgt / maxf(reach, 0.01)
		var parent: Node3D = body
		var prev_abs := 0.0
		var at := attach
		for i in ang.size():
			var a: float = ang[i]
			var rel := a - prev_abs
			var rot := Vector3(rel, 0, 0)
			if sprawl > 0.0 and i == 0:
				rot = Vector3(0, 0, side * (PI * 0.5 - 0.15))
			elif sprawl > 0.0 and i == 1:
				rot = Vector3(a, 0, -side * (PI * 0.5 - 0.15))
			var piv := _piv(parent, "%s%d" % [key, i], at, rot)
			var seg_len: float = float(frac[i]) * unit
			if sprawl > 0.0 and i == 0:
				seg_len = W * 0.9
			var r0: float = rad[i]
			var r1: float = rad[i + 1]
			var cols := [coat, coat.lerp(lower_c, 0.5), lower_c]
			if look.get("pattern", "") == "socks" and i == ang.size() - 1:
				cols = [lower_c, Color(0.92, 0.9, 0.86), Color(0.95, 0.93, 0.9)]
			var feet: String = P.get("front_feet", P.feet) if front else P.feet
			if feet == "talon" and i >= 1:
				var sc := _coat_c("beak", Color(0.95, 0.72, 0.22))
				cols = [sc, sc, sc.darkened(0.15)]
			var pts := [Vector3(0, r0 * 0.4, 0), Vector3(0, -seg_len * 0.5, 0), Vector3(0, -seg_len, 0)]
			if i == 0:
				# Upper legs are muscled: wider and blended up into the body.
				pts = [Vector3(0, r0 * 1.2, 0), Vector3(0, -seg_len * 0.35, -r0 * 0.15 * (1.0 if front else -1.0)), Vector3(0, -seg_len, 0)]
				_mesh(piv, MountMesh.tube(pts, [Vector2(r0 * 1.25, r0 * 1.5), Vector2(r0 * 1.05, r0 * 1.2), Vector2(r1, r1)], 14, cols, Vector3.BACK, paint, 3), m_coat)
			else:
				_mesh(piv, MountMesh.tube(pts, [Vector2(r0, r0 * 1.1), Vector2(lerpf(r0, r1, 0.6), lerpf(r0, r1, 0.6) * 1.1), Vector2(r1, r1 * 1.05)], 12, cols, Vector3.BACK, Callable(), 3), m_coat)
			parent = piv
			at = Vector3(0, -seg_len, 0)
			prev_abs = a
		# Foot, kept level with the ground.
		var foot := _piv(parent, key + "_foot", at, Vector3(-prev_abs, 0, 0))
		var feet2: String = P.get("front_feet", P.feet) if front else P.feet
		var fr: float = rad[rad.size() - 1]
		match feet2:
			"hoof":
				_mesh(foot, MountMesh.tube([Vector3(0, 0.0, 0), Vector3(0, -0.06, -0.01), Vector3(0, -0.1, -0.015)],
					[Vector2(fr * 1.05, fr * 1.1), Vector2(fr * 1.2, fr * 1.3), Vector2(fr * 1.3, fr * 1.45)], 12, [], Vector3.BACK, Callable(), 2), m_hoof)
				if look.get("feathering", false):
					var hair := _toon(_coat_c("feathering", Color(0.92, 0.9, 0.86)), {"paint_strength": 0.3, "paint_scale": 6.0})
					for k in 7:
						var a3 := TAU * k / 7.0
						_mesh(foot, MountMesh.tube([Vector3(cos(a3) * fr, 0.12, sin(a3) * fr), Vector3(cos(a3) * fr * 1.6, -0.02, sin(a3) * fr * 1.6 + 0.02)],
							[Vector2(0.03, 0.012), Vector2(0.005, 0.004)], 6, [], Vector3.UP, Callable(), 1), hair)
				if look.get("glow_hooves", false):
					_mesh(foot, MountMesh.tube([Vector3(0, -0.07, 0), Vector3(0, -0.1, -0.012)], [Vector2(fr * 1.4, fr * 1.55), Vector2(fr * 1.45, fr * 1.6)], 12, [], Vector3.BACK, Callable(), 1), m_hair)
			"paw":
				_ball(foot, m_coat, Vector3(0, -0.03, -0.03), Vector3(fr * 1.4, fr * 0.9, fr * 1.8))
				for k in 4:
					_ball(foot, m_hoof, Vector3((k - 1.5) * fr * 0.55, -0.04, -fr * 1.9), Vector3(0.012, 0.012, 0.03))
			"claw", "talon":
				var cc := _coat_c("claw", Color(0.12, 0.1, 0.09))
				var toe_c := _coat_c("beak", Color(0.95, 0.72, 0.22)) if feet2 == "talon" else _coat_c("legs", coat)
				for k in 4:
					var a4 := -0.6 + k * 0.4 if k < 3 else PI
					var tl := fr * (3.2 if k < 3 else 2.0)
					var d := Vector3(sin(a4), 0, -cos(a4))
					_mesh(foot, MountMesh.tube([Vector3(0, -0.02, 0), d * tl * 0.6 + Vector3(0, -0.04, 0), d * tl + Vector3(0, -0.05, 0)],
						[Vector2(fr * 0.5, fr * 0.45), Vector2(fr * 0.38, fr * 0.35), Vector2(fr * 0.3, fr * 0.28)], 8, [toe_c, toe_c, toe_c], Vector3.UP, Callable(), 2), m_coat)
					var cm := MountMesh.horn(fr * 1.2, fr * 0.28, Vector3(0, -fr * 0.6, 0), [cc, cc.lightened(0.2)])
					_aim(_mesh(foot, cm, m_horn), d * tl + Vector3(0, -0.05, 0), d + Vector3(0, -0.1, 0), true)
		_legs.append([key, sp[1], front])


func _build_tail(body: Node3D, L: float, D: float, coat: Color, paint: Callable) -> void:
	var tl: float = P.tail_len
	var kind_t: String = P.tail
	var base := Vector3(0, D * 0.45, L * 0.62)
	var n := 4 if kind_t in ["long", "tuft", "bushy"] else 2
	var seg := tl / n
	var parent: Node3D = body
	var at := base
	var droop := {"hair": 0.55, "bushy": 0.65, "long": 0.15, "tuft": 0.5, "short": 0.3}.get(kind_t, 0.4) as float
	var r0: float = {"hair": 0.07, "bushy": 0.09, "long": 0.17, "tuft": 0.05, "short": 0.06}.get(kind_t, 0.06)
	if kind == "drake":
		r0 = 0.2
	for i in n:
		var piv := _piv(parent, "tail%d" % i, at, Vector3(-droop if i == 0 else -0.08, 0, 0))
		var t0 := float(i) / n
		var t1 := float(i + 1) / n
		match kind_t:
			"long", "tuft":
				var ra := r0 * (1.0 - t0 * 0.85)
				var rb := r0 * (1.0 - t1 * 0.85)
				_mesh(piv, MountMesh.tube([Vector3(0, 0, -0.03), Vector3(0, 0, seg * 0.5), Vector3(0, 0, seg + 0.02)],
					[Vector2(ra, ra * 0.85), Vector2(lerpf(ra, rb, 0.5), lerpf(ra, rb, 0.5) * 0.85), Vector2(rb, rb * 0.85)], 12,
					[coat, coat, coat], Vector3.UP, paint, 2), m_coat)
				if P.get("spines", false):
					_mesh(piv, MountMesh.horn(0.18 * (1.0 - t0 * 0.7), 0.04 * (1.0 - t0 * 0.6), Vector3(0, 0, 0.08), [_coat_c("horn", coat.darkened(0.4)), coat.lightened(0.1)]),
						m_horn, Vector3(0, ra * 0.8, seg * 0.5), Vector3(-0.5, 0, 0))
			"bushy":
				var rb2 := r0 * (1.0 + sin(PI * (t0 + t1) * 0.5) * 1.2)
				var tip := _coat_c("tail_tip", coat.lightened(0.25)) if i == n - 1 else coat
				_mesh(piv, MountMesh.tube([Vector3(0, 0, -0.05), Vector3(0, 0, seg * 0.5), Vector3(0, 0, seg + 0.05)],
					[Vector2(rb2 * 0.8, rb2 * 0.8), Vector2(rb2, rb2), Vector2(rb2 * (0.3 if i == n - 1 else 0.85), rb2 * (0.3 if i == n - 1 else 0.85))],
					12, [coat, coat.lerp(tip, 0.5), tip], Vector3.UP, Callable(), 2), m_coat)
			"hair", "short":
				_mesh(piv, MountMesh.tube([Vector3(0, 0, -0.04), Vector3(0, 0, seg * 0.6)], [Vector2(r0, r0), Vector2(r0 * 0.8, r0 * 0.8)], 10, [coat, coat], Vector3.UP, Callable(), 1), m_coat)
		parent = piv
		at = Vector3(0, 0, seg * (0.6 if kind_t in ["hair", "short"] else 1.0))
	if kind_t == "hair":
		# A fall of hair from the dock.
		for k in 11:
			var spread := Vector3(_rng.randf_range(-0.07, 0.07), 0, _rng.randf_range(-0.02, 0.06))
			var ln := tl * _rng.randf_range(0.75, 1.0)
			var pts := [Vector3(0, 0, -0.02), Vector3(0, -0.02, 0.12) + spread * 0.5, Vector3(0, -ln * 0.5, 0.18) + spread, Vector3(0, -ln, 0.12) + spread * 1.4]
			_mesh(parent, MountMesh.tube(pts, [Vector2(0.03, 0.02), Vector2(0.035, 0.022), Vector2(0.03, 0.018), Vector2(0.005, 0.004)],
				6, [], Vector3.BACK, Callable(), 3), m_hair)
	elif kind_t == "tuft":
		for k in 7:
			var d := Vector3(_rng.randf_range(-0.06, 0.06), _rng.randf_range(-0.06, 0.06), 0)
			_mesh(parent, MountMesh.tube([Vector3(0, 0, -0.02), Vector3(0, 0, 0.12) + d, Vector3(0, -0.03, 0.26) + d * 1.6],
				[Vector2(0.03, 0.03), Vector2(0.035, 0.03), Vector2(0.005, 0.005)], 6, [], Vector3.UP, Callable(), 2), m_hair)


## Wings: three bones (arm, forearm, hand) on each side, with feathers or a
## membrane. Folded along the flanks on the ground; Mount spreads them.
func _build_wings(body: Node3D, L: float, W: float, D: float) -> void:
	var span: float = P.get("span", 2.6)
	var a := span * 0.3
	var b := span * 0.33
	var c := span * 0.37
	var bone_c := _coat_c("wing", _coat_c("coat", Color(0.5, 0.4, 0.3)))
	for s: float in [-1.0, 1.0]:
		var sk := "r" if s > 0 else "l"
		var sh := _piv(body, "wing_%s" % sk, Vector3(s * W * 0.7, D * 0.8, -L * 0.28))
		_mesh(sh, MountMesh.tube([Vector3.ZERO, Vector3(s * a * 0.5, 0.02, 0), Vector3(s * a, 0, 0)],
			[Vector2(0.08, 0.07), Vector2(0.07, 0.06), Vector2(0.05, 0.045)], 10, [bone_c, bone_c, bone_c], Vector3.UP, Callable(), 2), m_coat)
		var fa := _piv(sh, "wing_%s_fore" % sk, Vector3(s * a, 0, 0))
		_mesh(fa, MountMesh.tube([Vector3.ZERO, Vector3(s * b, 0, 0)], [Vector2(0.05, 0.045), Vector2(0.035, 0.03)], 10, [bone_c, bone_c], Vector3.UP, Callable(), 1), m_coat)
		var hand := _piv(fa, "wing_%s_hand" % sk, Vector3(s * b, 0, 0))
		_mesh(hand, MountMesh.tube([Vector3.ZERO, Vector3(s * c * 0.5, 0, 0)], [Vector2(0.035, 0.03), Vector2(0.02, 0.02)], 8, [bone_c, bone_c], Vector3.UP, Callable(), 1), m_coat)
		if P.wings == "feather":
			# Primaries fanning from the hand, secondaries along the forearm,
			# coverts over the arm.
			for k in 9:
				var t := float(k) / 8.0
				var fl := lerpf(c * 0.95, c * 0.7, t) + 0.15
				var f := MountMesh.feather(fl, 0.17, 0.06, 0.5)
				var mi := _mesh(hand, f, m_feather, Vector3(s * c * 0.5 * (1.0 - t * 0.85), 0.0, 0.0))
				mi.rotation = Vector3(0, s * lerpf(1.35, 0.25, t), 0)
			for k in 8:
				var t2 := float(k) / 7.0
				var f2 := MountMesh.feather(b * 0.75 + 0.1, 0.17, 0.04, 0.6)
				var mi2 := _mesh(fa, f2, m_feather, Vector3(s * b * (1.0 - t2), -0.01, 0.0))
				mi2.rotation = Vector3(0, s * 0.12, 0)
			for k in 7:
				var t3 := float(k) / 6.0
				var f3 := MountMesh.feather(a * 0.75, 0.15, 0.04, 0.7)
				var mi3 := _mesh(sh, f3, m_feather2, Vector3(s * a * (1.0 - t3 * 0.9), 0.02, 0.0))
				mi3.rotation = Vector3(0, s * 0.05, 0)
			for k in 7:
				var t4 := float(k) / 6.0
				var f4 := MountMesh.feather(b * 0.4, 0.13, 0.03, 0.8)
				var mi4 := _mesh(fa, f4, m_feather2, Vector3(s * b * (1.0 - t4), 0.02, 0.0))
				mi4.rotation = Vector3(0, s * 0.1, 0)
		else:
			# Bat wing: three long fingers and a membrane between them.
			var tips := []
			for k in 3:
				var ang := s * lerpf(0.25, 1.15, float(k) / 2.0)
				var dirv := Vector3(s * cos(ang * s), 0, sin(absf(ang)))
				var flen := c * lerpf(1.0, 0.75, float(k) / 2.0)
				var tip := dirv.normalized() * flen
				tips.append(tip)
				_mesh(hand, MountMesh.tube([Vector3.ZERO, tip * 0.5, tip], [Vector2(0.03, 0.025), Vector2(0.022, 0.018), Vector2(0.008, 0.008)], 8,
					[bone_c, bone_c, bone_c], Vector3.UP, Callable(), 2), m_coat)
				_mesh(hand, MountMesh.horn(0.08, 0.015, Vector3.ZERO, [_coat_c("horn", Color(0.2, 0.17, 0.15)), Color(0.4, 0.35, 0.3)]),
					m_horn, tip, Vector3(0, 0, -s * PI * 0.5))
			var rim := [Vector3(s * c * 0.1, 0, 0)] + tips + [Vector3(-s * b * 0.6, 0, b * 0.55)]
			_mesh(hand, MountMesh.membrane(Vector3.ZERO, rim, 0.05), m_membrane)
			_mesh(sh, MountMesh.membrane(Vector3(0, 0, 0), [Vector3(s * a, 0, 0), Vector3(s * (a + b * 0.5), -0.02, b * 0.5), Vector3(s * a * 0.4, -0.04, L * 0.5), Vector3(0, -0.03, L * 0.45)], 0.04), m_membrane)


func _spines(body: Node3D, L: float, D: float) -> void:
	var c := _coat_c("horn", Color(0.25, 0.2, 0.17))
	for i in 8:
		var t := float(i) / 7.0
		var z := lerpf(-0.45, 0.6, t) * L
		var h := lerpf(0.16, 0.22, sin(t * PI))
		_mesh(body, MountMesh.horn(h, 0.045, Vector3(0, 0, 0.07), [c, c.lightened(0.35)]), m_horn, Vector3(0, D * 0.97, z), Vector3(-0.35, 0, 0))


## Plate armour for a warhorse: face plate, neck lames and a chest plate.
func _barding(body: Node3D, L: float, W: float, D: float) -> void:
	var neck: Node3D = _p.get("neck")
	var head: Node3D = _p.get("head")
	var hd: Array = P.head
	var nk: Array = P.neck
	var HA: float = hd[1]
	var hdir := Vector3(0, -sin(HA), -cos(HA))
	var up := Vector3(0, cos(HA), -sin(HA))
	if head:
		_mesh(head, MountMesh.tube([up * hd[3] * 0.35 + hdir * 0.02, up * hd[3] * 0.2 + hdir * hd[0] * 0.5, up * hd[5] * 0.25 + hdir * hd[0] * 0.85],
			[Vector2(hd[2] * 1.05, hd[3] * 0.75), Vector2(lerpf(hd[2], hd[4], 0.5) * 1.1, hd[3] * 0.6), Vector2(hd[4] * 1.1, hd[5] * 0.6)], 14, [], up, Callable(), 3), m_metal)
		_ball(head, m_gold, up * hd[3] * 0.9 + hdir * 0.12, Vector3(0.035, 0.035, 0.035))
	if neck:
		var NA: float = nk[1]
		var dir := Vector3(0, sin(NA), -cos(NA))
		var nup := (Vector3.UP - dir * Vector3.UP.dot(dir)).normalized()
		for i in 5:
			var t := 0.1 + i * 0.18
			var r := lerpf(nk[3], nk[4], t)
			_mesh(neck, MountMesh.tube([dir * (t - 0.07) * nk[0] + nup * r * 0.3, dir * (t + 0.09) * nk[0] + nup * r * 0.3],
				[Vector2(lerpf(nk[2], nk[4], t) * 1.12, r * 0.95), Vector2(lerpf(nk[2], nk[4], t + 0.1) * 1.1, r * 0.9)], 14, [], nup, Callable(), 1), m_metal)
	# Peytral: a curved plate round the chest.
	var pts := []
	var rad := []
	for k in 7:
		var a := lerpf(-1.25, 1.25, float(k) / 6.0)
		pts.append(Vector3(sin(a) * W * 1.08, -D * 0.05, -L * 0.48 - cos(a) * W * 0.55))
		rad.append(Vector2(0.03, D * 0.55))
	_mesh(body, MountMesh.tube(pts, rad, 10, [], Vector3.UP, Callable(), 3), m_metal)
	_ball(body, m_gold, Vector3(0, -D * 0.05, -L * 0.48 - W * 0.6), Vector3(0.06, 0.06, 0.03))


## Saddle, saddle cloth, girth, stirrups and a bridle.
func _tack(body: Node3D, L: float, W: float, D: float) -> void:
	var sp := saddle_point
	var y := sp.y - float(P.H - P.D)   # body-local
	var z := sp.z
	# Saddle cloth hanging over the flanks.
	var cloth_pts := []
	var cloth_r := []
	for k in 9:
		var a := lerpf(-1.35, 1.35, float(k) / 8.0)
		cloth_pts.append(Vector3(sin(a) * W * 1.05, y - 0.02 + (cos(a) - 1.0) * D * 0.95, z))
		cloth_r.append(Vector2(0.012, L * 0.2))
	_mesh(body, MountMesh.tube(cloth_pts, cloth_r, 8, [], Vector3.BACK, Callable(), 3), m_cloth)
	# Seat with pommel and cantle.
	var seat := [Vector3(0, y + 0.1, z + L * 0.16), Vector3(0, y + 0.04, z + L * 0.08), Vector3(0, y + 0.03, z - L * 0.04), Vector3(0, y + 0.1, z - L * 0.13)]
	_mesh(body, MountMesh.tube(seat, [Vector2(W * 0.5, 0.05), Vector2(W * 0.62, 0.05), Vector2(W * 0.55, 0.045), Vector2(W * 0.3, 0.045)], 14, [], Vector3.UP, Callable(), 3), m_leather)
	for s: float in [-1.0, 1.0]:
		# Flaps, girth and stirrups.
		_mesh(body, MountMesh.tube([Vector3(s * W * 0.55, y + 0.02, z), Vector3(s * W * 1.0, y - D * 0.45, z - 0.01)],
			[Vector2(0.012, L * 0.1), Vector2(0.012, L * 0.08)], 6, [], Vector3.BACK, Callable(), 1), m_leather)
		var drop := D * 1.25
		_mesh(body, MountMesh.tube([Vector3(s * W * 1.03, y - D * 0.3, z), Vector3(s * (W * 1.05 + 0.03), y - drop, z)], [Vector2(0.008, 0.02), Vector2(0.008, 0.02)], 6, [], Vector3.BACK, Callable(), 1), m_leather)
		_mesh(body, MountMesh.tube([Vector3(s * (W * 1.05 + 0.03), y - drop - 0.03, z - 0.06), Vector3(s * (W * 1.05 + 0.03), y - drop - 0.05, z), Vector3(s * (W * 1.05 + 0.03), y - drop - 0.03, z + 0.06)],
			[Vector2(0.012, 0.012), Vector2(0.012, 0.012), Vector2(0.012, 0.012)], 6, [], Vector3.UP, Callable(), 2), m_metal)
	# Girth under the belly.
	var gp := []
	for k in 7:
		var a2 := lerpf(0.6, PI - 0.6, float(k) / 6.0)
		gp.append(Vector3(cos(a2) * W * 1.02, -sin(a2) * float(P.get("belly", D)) * 1.04 - 0.02, z + L * 0.08))
	_mesh(body, MountMesh.tube(gp, [Vector2(0.01, 0.035), Vector2(0.01, 0.035), Vector2(0.01, 0.035), Vector2(0.01, 0.035), Vector2(0.01, 0.035), Vector2(0.01, 0.035), Vector2(0.01, 0.035)], 6, [], Vector3.BACK, Callable(), 2), m_leather)
	# Bridle: noseband and browband.
	var head: Node3D = _p.get("head")
	if head and kind in ["horse", "ram", "griffin"]:
		var hd: Array = P.head
		var HA: float = hd[1]
		var hdir := Vector3(0, -sin(HA), -cos(HA))
		var up := Vector3(0, cos(HA), -sin(HA))
		for band in [[0.72, hd[4], hd[5]], [0.15, hd[2], hd[3]]]:
			var t: float = band[0]
			var ring := []
			var rr := []
			for k in 9:
				var a3 := TAU * k / 8.0
				ring.append(hdir * hd[0] * t + Vector3(cos(a3) * float(band[1]) * 1.06, 0, 0) + up * sin(a3) * float(band[2]) * 1.06)
				rr.append(Vector2(0.01, 0.018))
			_mesh(head, MountMesh.tube(ring, rr, 6, [], hdir, Callable(), 2, false), m_leather)


# ================================================================ animation

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	if _spawn < 1.0:
		_spawn = minf(_spawn + delta * 1.8, 1.0)
		var e := 1.0 + 2.70158 * pow(_spawn - 1.0, 3.0) + 1.70158 * pow(_spawn - 1.0, 2.0)
		scale = Vector3.ONE * size * maxf(e, 0.01)
	_speed = lerpf(_speed, move_speed, 1.0 - exp(-8.0 * delta))
	var g_goal := clampf((_speed - walk_speed * 0.9) / maxf(gallop_speed - walk_speed, 0.5), 0.0, 1.0)
	_gallop = lerpf(_gallop, g_goal, 1.0 - exp(-4.0 * delta))
	var L: float = P.L
	var stride := L * 1.25 * size * lerpf(1.0, 2.1 if _gait == null else clampf(_speed * 0.2, 2.4, 4.4), _gallop)
	_phase = fmod(_phase + delta * _speed / maxf(stride, 0.1), 1000.0)
	var moving := clampf(_speed / 1.0, 0.0, 1.0)
	var fw := clampf(fly, 0.0, 1.0)
	var ground := 1.0 - fw

	# Idle life.
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = _rng.randf_range(2.5, 6.0)
		_look_goal = _rng.randf_range(-0.6, 0.6) if _rng.randf() < 0.6 else 0.0
	_look_yaw = lerpf(_look_yaw, _look_goal * (1.0 - moving), 1.0 - exp(-2.0 * delta))
	_ear_t -= delta
	if _ear_t <= 0.0:
		_ear_t = _rng.randf_range(1.0, 4.0)
		_ear = 1.0
	_ear = move_toward(_ear, 0.0, delta * 4.0)
	_swish_t -= delta
	if _swish_t <= 0.0:
		_swish_t = _rng.randf_range(2.0, 6.0)
		_swish = 1.0
	_swish = move_toward(_swish, 0.0, delta * 1.2)
	var breath := sin(_t * 1.7)

	# Body: walk sway, gallop rock, flight pitch and bank.
	var rock := sin(_phase * TAU) * 0.07 * _gallop * moving * ground
	var bob := absf(sin(_phase * TAU * (1.0 if _gallop > 0.5 else 2.0))) * lerpf(0.02, 0.07, _gallop) * moving * ground
	var pitch_goal := clampf(vert_speed * 0.05, -0.45, 0.4) * fw
	_pitch = lerpf(_pitch, pitch_goal, 1.0 - exp(-3.0 * delta))
	_bank = lerpf(_bank, clampf(-turn_rate * (0.06 + 0.12 * fw), -0.45, 0.45), 1.0 - exp(-4.0 * delta))
	_pose("root", Vector3(_pitch, 0, _bank))
	var body: Node3D = _p.body
	body.position.y = float(P.H - P.D) + bob - 0.03 * _gallop * moving + fw * 0.0
	body.rotation = Vector3(rock, 0, sin(_phase * TAU) * 0.025 * (1.0 - _gallop) * moving)
	body.scale = Vector3(1.0 + breath * 0.008, 1.0 + breath * 0.012, 1.0)

	# Neck and head: counter the rock, nod in the walk, look about at rest.
	var nod := sin(_phase * TAU * 2.0) * 0.06 * (1.0 - _gallop) * moving + sin(_phase * TAU) * 0.12 * _gallop * moving
	_pose("neck", Vector3(-rock * 1.4 + nod + fw * -0.2 - _gallop * 0.15 * moving, _look_yaw * 0.6, 0))
	_pose("head", Vector3(-nod * 0.6 + breath * 0.02 + fw * 0.25, _look_yaw * 0.4, 0))
	if _p.has("jaw"):
		_pose("jaw", Vector3(-0.05 - maxf(breath, 0.0) * 0.04, 0, 0))
	for s: String in ["l", "r"]:
		var e2 := "ear_" + s
		if _p.has(e2):
			var flick := sin(_ear * PI) * 0.5 * (1.0 if (s == "r") == (int(_t) % 2 == 0) else 0.0)
			_pose(e2, Vector3(-flick - _gallop * 0.35 * moving, 0, 0))

	if _p.has("neck1"):
		_pose("neck1", Vector3(-rock * 0.5 + nod * 0.5, _look_yaw * 0.35, 0))

	# Legs.
	if _gait:
		_gait.animate(body, _phase, _gallop, _speed, stride / size, airborne, delta)
	var walk_off := {"fl": 0.0, "fr": 0.5, "hl": 0.75, "hr": 0.25}
	var gal_off := {"fl": 0.62, "fr": 0.72, "hl": 0.0, "hr": 0.1}
	var amp := clampf(_speed / 2.5, 0.0, 1.0) * lerpf(0.42, 0.8, _gallop)
	var sprawl: float = P.get("sprawl", 0.0)
	for leg: Array in _legs:
		var key: String = leg[0]
		var side: float = leg[1]
		var front: bool = leg[2]
		var off := lerpf(float(walk_off[key]), float(gal_off[key]), _gallop)
		var ph := (_phase + off) * TAU
		var swing := sin(ph) * amp
		var lift := maxf(0.0, cos(ph)) * amp * 1.6
		if sprawl > 0.0:
			var base0: Vector3 = _rest[key + "0"]
			_p[key + "0"].rotation = Vector3(0, swing * side * 1.2, base0.z - side * lift * 0.5)
			_pose(key + "1", Vector3(lift * 0.3, 0, 0))
			_pose(key + "2", Vector3(-lift * 0.6, 0, 0))
			continue
		var tuck := fw
		if front:
			_pose(key + "0", Vector3(swing * ground + tuck * 0.9, 0, 0))
			_pose(key + "1", Vector3(lift * 0.2 * ground - tuck * 0.4, 0, 0))
			_pose(key + "2", Vector3(-lift * ground - tuck * 1.9, 0, 0))
			_pose(key + "_foot", Vector3(-lift * 0.5 * ground - tuck * 0.6, 0, 0))
		else:
			_pose(key + "0", Vector3(swing * ground - tuck * 0.7, 0, 0))
			_pose(key + "1", Vector3(lift * 0.6 * ground + tuck * 0.7, 0, 0))
			_pose(key + "2", Vector3(-lift * 0.9 * ground - tuck * 0.9, 0, 0))
			_pose(key + "_foot", Vector3(-lift * 0.3 * ground + tuck * 0.5, 0, 0))

	# Tail.
	var sway := sin(_t * 1.4) * 0.15 + sin(_swish * PI) * 0.6 * (1.0 if int(_t * 0.5) % 2 == 0 else -1.0)
	for i in 4:
		var k := "tail%d" % i
		if not _p.has(k):
			break
		var lag := sin(_t * 1.4 - i * 0.6) * 0.06 + sin(_phase * TAU - i * 0.8) * 0.06 * moving
		_pose(k, Vector3((_gallop * 0.35 * moving * (1.0 if _gait == null else -1.6) + fw * 0.4) * (1.0 if i == 0 else 0.3), (sway * (1.0 if i == 0 else 0.5) + lag) * (1.0 - fw * 0.7), 0))

	# Wings: folded on the ground, beating in the air, gliding when fast.
	if _p.has("wing_r"):
		var rising := clampf(vert_speed / 4.0, 0.0, 1.0)
		var glide_goal := clampf((_speed - 10.0) / 10.0, 0.0, 1.0) * clampf(1.0 - rising * 1.5, 0.0, 1.0)
		_glide = lerpf(_glide, glide_goal * fw, 1.0 - exp(-2.0 * delta))
		var beat_rate := lerpf(1.7, 2.6, rising)
		_flap += delta * beat_rate * TAU * (1.0 - _glide * 0.85)
		_flap_amp = lerpf(_flap_amp, fw * lerpf(1.0, 0.15, _glide), 1.0 - exp(-3.0 * delta))
		var beat := sin(_flap)
		for s: float in [-1.0, 1.0]:
			var sk := "r" if s > 0 else "l"
			# Folded: arm back along the flank, forearm forward, hand back.
			var fold := Vector3(0.25, -s * 1.25, s * 0.35)
			var fold_f := Vector3(0, s * 2.7, 0)
			var fold_h := Vector3(0, -s * 2.55, 0)
			var open_ := Vector3(0, -s * 0.12, s * (beat * 0.75 * _flap_amp + 0.12))
			var open_f := Vector3(0, s * 0.18 * (1.0 - _glide), s * -beat * 0.25 * _flap_amp)
			var open_h := Vector3(0, -s * 0.12, s * -maxf(beat, 0.0) * 0.35 * _flap_amp)
			var rest_flutter := Vector3(0, 0, s * sin(_t * 2.0) * 0.02)
			_p["wing_%s" % sk].rotation = fold.lerp(open_, fw) + rest_flutter * ground
			_p["wing_%s_fore" % sk].rotation = fold_f.lerp(open_f, fw)
			_p["wing_%s_hand" % sk].rotation = fold_h.lerp(open_h, fw)
	if _gait:
		_finish(delta)


## Seconds-long detail that only a sculpted animal has: hair and bones.
func _finish(delta: float) -> void:
	_drift = _drift.lerp(Vector3(0, 0.02, 0.05 + minf(_speed * 0.011, 0.2)) * clampf(_speed, 0.0, 1.0), 1.0 - exp(-3.0 * delta))
	_hair_mat.set_shader_parameter("drift", _drift)
	_follow_bones()


func _pose(key: String, rot: Vector3) -> void:
	var n: Node3D = _p.get(key)
	if n:
		n.rotation = (_rest[key] as Vector3) + rot
