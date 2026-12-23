class_name MountRig
extends Node3D
## The body of a mount, built and animated in code (no imported models, like
## the characters and the monsters). The look's "model" is one sculpted skin made
## by tools/sculpt (kirin.py, beasts.py), on a skeleton whose bones follow
## pivots; mount_gait.gd walks it (feet stay where they are planted). Tack and
## wings are swept shapes (MountMesh.tube).
##
## Kinds: kirin, wolf, lizard, ram, griffin, drake, and ray, which has no legs
## and swims instead (mount_ray.gd). Kind "beast" is one of the hidden mounts:
## the monster you beat, with a saddle on (mount_beast.gd). MountCatalog's "look"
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
## Half the width of the hindquarters, metres before size, measured off the sculpts;
## a rider's clothes hang over them.
const RUMP := {"kirin": 0.27, "wolf": 0.27, "ram": 0.32, "griffin": 0.30, "drake": 0.34, "lizard": 0.56, "ray": 0.6}
var middle := 0.0                  # how far behind the saddle the trunk's middle is, metres
var saddle_point := Vector3.ZERO   # in rig space, before scale

var look: Dictionary
var kind := "kirin"
var P: Dictionary   # proportions, after overrides
var size := 1.0

const HOOVED := ["kirin", "ram"]

var _p := {}         # pivot name -> Node3D
var _gait: RefCounted       # sculpted animals only
var _skel: Skeleton3D
var _girth: Array = []
var _bones: Array = []      # the pivot each bone follows
var _hair_mat: ShaderMaterial
var _rest := {}      # pivot name -> Vector3 rest rotation
var _wings: Array = []       # MountWing, flyers only
var _ray: Node3D             # kind "ray": the whole body
var _beast: Node3D           # kind "beast": the same
var hooved := false
var _legs: Array = []   # [name prefix, side, front(bool), phase offset index]
var _phase := 0.0
var _t := 0.0
var _trot := 0.0      # between a walk and a gallop, sculpted animals only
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
## Something hidden is near (Mount.sense): the head comes round to it, ears up.
## `scent_yaw` is where it lies, from straight ahead, left positive.
var scent := false
var scent_yaw := 0.0
var _scent := 0.0
var _pat := 0.0          # seconds of being stroked still to go
var _pat_w := 0.0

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

## What the sculpt does not carry. Height, length, width... of the other animals
## come with their mesh (tools/sculpt/beasts.py fits them to the finished body).
const SCENT_TURN := 0.95    # how far round the head goes for something it smells

const PLANS := {
	"kirin": {"H": 1.43, "L": 1.5, "W": 0.262, "D": 0.32, "belly": 0.275},
	"griffin": {"wings": "feather", "span": 2.6},
	"drake": {"wings": "membrane", "span": 3.2},
}


func setup(p_look: Dictionary) -> void:
	look = p_look
	kind = look.get("kind", "kirin")
	P = (PLANS.get(kind, {}) as Dictionary).duplicate(true)
	for k in look.get("plan", {}):
		P[k] = look.plan[k]
	size = float(look.get("size", 1.0))
	_rng.seed = hash(String(look.get("id", kind)))
	if kind == "ray":
		_ray = preload("res://scripts/mounts/mount_ray.gd").new()
		add_child(_ray)
		_ray.setup()
		saddle_point = Vector3(0, _ray.HOVER + 0.44, 0)
		seat_y = (saddle_point.y + 0.06) * size
		half_size = Vector3(0.75, 0.68, 1.2) * size
		scale = Vector3.ONE * size
		return
	_make_materials()
	hooved = kind in HOOVED or look.get("hooved", false)
	if kind == "beast":
		_beast = preload("res://scripts/mounts/mount_beast.gd").new()
		add_child(_beast)
		_beast.setup(look, {"cloth": m_cloth, "leather": m_leather, "metal": m_metal, "trim": m_gold})
		saddle_point = Vector3(0, _beast.seat_at.y, 0)
		middle = _beast.position.z * size
		seat_y = saddle_point.y * size
		var trunk: Vector3 = _beast.rig.shape.body
		half_size = Vector3(trunk.x * 1.15, saddle_point.y * 0.5, trunk.z * 1.05) * size
		scale = Vector3.ONE * size
		return
	_build()
	MeshMerge.merge_children(self)   # tack and 185 feathers -> a few meshes per pivot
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


## A skin from tools/sculpt on a skeleton. Each bone simply follows a pivot.
func _build() -> void:
	var mesh: ArrayMesh = load(String(look.model))
	var shape: Dictionary = mesh.get_meta("shape")
	var painted: bool = shape.get("steed", false)      # tools/sculpt/steeds.py: coat, eyes and saddle are all in the mesh
	P.merge(shape.get("plan", {}), painted)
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
	if painted:
		_dress_steed(mi, mesh, shape)
		return
	var c: Dictionary = look.get("colors", {})
	var hide := ShaderMaterial.new()
	hide.shader = preload("res://art/shaders/hide.gdshader")
	for k: String in ["coat", "belly", "legs", "muzzle", "scales", "scale_edge", "hoof", "spots", "glow", "marking"]:
		if c.has(k):
			hide.set_shader_parameter(k, c[k])
	hide.set_shader_parameter("hoof_glow", 1.6 if look.get("glow_hooves", false) else 0.0)
	hide.set_shader_parameter("scale_amount", float(look.get("scaled", 1.0)))
	hide.set_shader_parameter("scale_size", float(look.get("scale_size", 0.046)))
	hide.set_shader_parameter("striped", 1.0 if look.get("striped", false) else 0.0)
	hide.set_shader_parameter("rim_strength", 0.45)
	hide.set_shader_parameter("specular_strength", float(look.get("sheen", 0.25)))
	hide.set_shader_parameter("specular_glossiness", 18.0)
	hide.next_pass = ArtStyle.outline(1.5)
	mi.set_surface_override_material(0, hide)
	for i in range(1, mesh.get_surface_count()):
		var hair := mesh.surface_get_name(i) == "hair"
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/mane.gdshader")
		var a: Color = c.get("mane" if hair else "horn", Color(0.3, 0.2, 0.12))
		m.set_shader_parameter("root_color", a)
		m.set_shader_parameter("tip_color", c.get("mane_tip" if hair else "horn_tip", a.lightened(0.3)))
		m.set_shader_parameter("sway", 0.016 if hair else 0.0)
		m.set_shader_parameter("glow", 1.3 if hair and look.get("glow_mane", false) else 0.0)
		m.set_shader_parameter("rim_strength", 0.4)
		if not hair:
			m.next_pass = ArtStyle.outline(0.7)
		mi.set_surface_override_material(i, m)
		if hair:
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
	_girth = mesh.get_meta("girth", [])
	_tack(body, P.L, P.W, P.D)
	if P.has("wings"):
		_build_wings(body, P.L, P.W, P.D)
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
	if shape.get("sprawl", false):
		_legs = [["fl", -1.0, true], ["fr", 1.0, true], ["hl", -1.0, false], ["hr", 1.0, false]]
	else:
		_gait = preload("res://scripts/mounts/mount_gait.gd").new()
		_gait.setup(_p, body)
	_follow_bones()


## A mount with its paint and its tack in the mesh only needs its two materials.
func _dress_steed(mi: MeshInstance3D, mesh: ArrayMesh, shape: Dictionary) -> void:
	for i in mesh.get_surface_count():
		var hair := mesh.surface_get_name(i) == "hair"
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/steed_hair.gdshader") if hair else MobBody.HIDE
		m.set_shader_parameter("base_color", MobBody.BRIGHT)
		m.set_shader_parameter("rim_strength", 0.3)
		m.set_shader_parameter("shadow_fill", 0.34)
		m.set_shader_parameter("specular_strength", 0.5)
		m.set_shader_parameter("paint_strength", 0.12)
		if hair:
			m.set_shader_parameter("rim_strength", 0.1)
			m.set_shader_parameter("glow", float(look.get("mane_glow", 0.0)))
			_hair_mat = m
		else:
			m.set_shader_parameter("fineness", 1.35)      # seen from the saddle, closer than any monster
			m.next_pass = ArtStyle.outline(1.2)
		mi.set_surface_override_material(i, m)
	saddle_point = Vector3(shape.seat[0], shape.seat[1], shape.seat[2])
	seat_y = saddle_point.y * size
	half_size = Vector3(P.W * 1.1, P.H * 0.5, P.L * 0.7) * size
	if shape.get("sprawl", false):
		_legs = [["fl", -1.0, true], ["fr", 1.0, true], ["hl", -1.0, false], ["hr", 1.0, false]]
	else:
		_gait = preload("res://scripts/mounts/mount_gait.gd").new()
		_gait.setup(_p, _p.body)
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


## Wings (MountWing): folded along the flanks on the ground, spread by `fly`.
func _build_wings(body: Node3D, L: float, W: float, D: float) -> void:
	var mats := {"bone": m_coat, "feather": m_feather, "covert": m_feather2, "membrane": m_membrane, "claw": m_horn}
	for s: float in [-1.0, 1.0]:
		var w := preload("res://scripts/mounts/mount_wing.gd").new()
		w.setup(_piv(body, "wing_r" if s > 0 else "wing_l", Vector3.ZERO), s, P.wings == "membrane", P.get("span", 2.6), L, W, D, mats,
			_coat_c("wing", _coat_c("coat", Color(0.5, 0.4, 0.3))), _coat_c("horn", Color(0.2, 0.17, 0.15)))
		_wings.append(w)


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
	# Girth: follows the belly's own outline (bake_mount.gd measures it).
	var gp := []
	var gr := []
	for q: Array in _girth:
		gp.append(Vector3(q[0], q[1], q[2]))
		gr.append(Vector2(0.01, 0.035))
	if gp.size() > 2:
		_mesh(body, MountMesh.tube(gp, gr, 6, [], Vector3.BACK, Callable(), 2), m_leather)


# ================================================================ animation

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_t += delta
	if _spawn < 1.0:
		_spawn = minf(_spawn + delta * 1.8, 1.0)
		var e := 1.0 + 2.70158 * pow(_spawn - 1.0, 3.0) + 1.70158 * pow(_spawn - 1.0, 2.0)
		scale = Vector3.ONE * size * maxf(e, 0.01)
	_scent = move_toward(_scent, float(scent), delta * 1.6)
	_pat = maxf(_pat - delta, 0.0)
	_pat_w = move_toward(_pat_w, float(_pat > 0.0), delta * 1.8)
	if _ray:
		_speed = lerpf(_speed, move_speed, 1.0 - exp(-4.0 * delta))
		_ray.swim(_speed, vert_speed if fly > 0.1 else 0.0, turn_rate, clampf(fly, 0.0, 1.0), delta)
		_phase = fmod(_phase + delta * _speed / 5.0, 1000.0)
		_pitch = _ray.rotation.x
		return
	if _beast:
		_drive_beast(delta)
		return
	_speed = lerpf(_speed, move_speed, 1.0 - exp(-8.0 * delta))
	var g_goal := clampf((_speed - walk_speed * 0.9) / maxf(gallop_speed - walk_speed, 0.5), 0.0, 1.0)
	_gallop = lerpf(_gallop, g_goal, 1.0 - exp(-4.0 * delta))
	var L: float = P.L
	_trot = smoothstep(2.5, 5.0, _speed) if _gait else 0.0
	# Longer strides as it speeds up, not legs that whirl.
	var stride := L * 1.25 * size * lerpf(lerpf(1.0, clampf(_speed * 0.25, 1.2, 2.1), _trot), 2.1 if _gait == null else clampf(_speed * 0.2, 2.4, 4.4), _gallop)
	_phase = fmod(_phase + delta * _speed / maxf(stride, 0.1), 1000.0)
	var moving := clampf(_speed / 1.0, 0.0, 1.0)
	var fw := clampf(fly, 0.0, 1.0)
	var ground := 1.0 - fw

	# Idle life.
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = _rng.randf_range(2.5, 6.0)
		_look_goal = _rng.randf_range(-0.6, 0.6) if _rng.randf() < 0.6 else 0.0
	var gaze := lerpf(_look_goal * (1.0 - moving), clampf(scent_yaw, -SCENT_TURN, SCENT_TURN) * lerpf(1.0, 0.55, _gallop), _scent)
	_look_yaw = lerpf(_look_yaw, gaze * (1.0 - _pat_w), 1.0 - exp(-(2.0 + 1.5 * _scent) * delta))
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
	var bow := smoothstep(0.0, 1.0, _pat_w)           # stroked: the head sinks and leans into the hand
	var lean := sin(_t * 2.6) * 0.05 * bow
	_pose("neck", Vector3(-rock * 1.4 + nod + fw * -0.2 - _gallop * 0.15 * moving - 0.34 * bow, _look_yaw * 0.6, lean))
	_pose("head", Vector3(-nod * 0.6 + breath * 0.02 + fw * 0.25 + 0.16 * bow, _look_yaw * 0.4, lean * 2.0))
	if _p.has("jaw"):
		_pose("jaw", Vector3(-0.05 - maxf(breath, 0.0) * 0.04, 0, 0))
	for s: String in ["l", "r"]:
		var e2 := "ear_" + s
		if _p.has(e2):
			var flick := sin(_ear * PI) * 0.5 * (1.0 if (s == "r") == (int(_t) % 2 == 0) else 0.0)
			_pose(e2, Vector3(-flick * (1.0 - _scent) - _gallop * 0.35 * moving * (1.0 - _scent) + 0.22 * _scent - 0.4 * bow, 0, 0))

	if _p.has("neck1"):
		_pose("neck1", Vector3(-rock * 0.5 + nod * 0.5, _look_yaw * 0.35, 0))

	# Legs.
	if _gait:
		_gait.animate(body, _phase, _trot, _gallop, kind in HOOVED, _speed, stride / size, airborne or fly > 0.35, delta)
	else:
		_sprawl()

	# Tail.
	var sway := sin(_t * 1.4) * 0.15 + sin(_swish * PI) * 0.6 * (1.0 if int(_t * 0.5) % 2 == 0 else -1.0)
	for i in 4:
		var k := "tail%d" % i
		if not _p.has(k):
			break
		var lag := sin(_t * 1.4 - i * 0.6) * 0.06 + sin(_phase * TAU - i * 0.8) * 0.06 * moving
		_pose(k, Vector3((_gallop * 0.35 * moving * (-1.6 if kind in ["kirin", "wolf"] else 0.25) + fw * 0.4) * (1.0 if i == 0 else 0.3), (sway * (1.0 if i == 0 else 0.5) + lag) * (1.0 - fw * 0.7), 0))

	# Wings: folded on the ground, beating in the air, gliding when fast.
	if not _wings.is_empty():
		var rising := clampf(vert_speed / 4.0, 0.0, 1.0)
		var glide_goal := clampf((_speed - 10.0) / 10.0, 0.0, 1.0) * clampf(1.0 - rising * 1.5, 0.0, 1.0)
		_glide = lerpf(_glide, glide_goal * fw, 1.0 - exp(-2.0 * delta))
		var beat_rate := lerpf(1.7, 2.6, rising)
		_flap += delta * beat_rate * TAU * (1.0 - _glide * 0.85)
		_flap_amp = lerpf(_flap_amp, fw * lerpf(1.0, 0.15, _glide), 1.0 - exp(-3.0 * delta))
		for w: RefCounted in _wings:
			w.pose(fw, sin(_flap), _flap_amp, _glide, breath)
	_finish(delta)


func _drive_beast(delta: float) -> void:
	var rig: MobRig = _beast.rig
	var poses: MobPoses = _beast.poses
	rig.move_speed = move_speed
	rig.turn_rate = turn_rate
	poses.fly = smoothstep(0.0, 1.0, clampf(fly, 0.0, 1.0))
	poses.rise = vert_speed if fly > 0.1 or airborne else 0.0
	poses.leap = airborne and fly < 0.1
	_beast.drive(delta)
	if _scent > 0.0 and poses.lie < 0.1 and fly < 0.5:      # over the pose it has just taken
		for part: Array in [["neck", 0.45], ["head", 0.4]]:
			(rig.pivots[part[0]] as Node3D).rotation.y += clampf(scent_yaw, -SCENT_TURN, SCENT_TURN) * float(part[1]) * smoothstep(0.0, 1.0, _scent)
	_speed = lerpf(_speed, move_speed, 1.0 - exp(-8.0 * delta))
	_gallop = rig.motion._gallop
	_trot = rig.motion._trot
	_phase = fmod(_phase + fposmod(rig.motion.beat - fposmod(_phase, 1.0), 1.0), 1000.0)
	_flap = poses._beat
	_flap_amp = poses._amp


## Where the saddle is now against where it is at rest: metres, and its tilt.
## Only a beast's back moves enough for its rider to notice.
func seat_now() -> Transform3D:
	return _beast.seat_now() if _beast else Transform3D(Basis(Vector3.RIGHT, _pitch))


## Somebody strokes its neck for a while.
func pat(seconds := 2.6) -> void:
	_pat = seconds
	_swish = 1.0


## Lying down (1) or on its feet (0). `at_once` skips the way there.
func lie(goal: float, at_once := false) -> void:
	if _beast:
		_beast.poses.lie_goal = goal
		if at_once:
			_beast.poses.lie = goal


func lying() -> float:
	return _beast.poses.lie if _beast else 0.0


## A lizard's walk: diagonal pairs swing forward and back from the shoulder,
## each foot lifting as it comes forward, while the spine bends along.
func _sprawl() -> void:
	var amp := clampf(_speed / 2.5, 0.0, 1.0) * lerpf(0.42, 0.62, _gallop)
	for leg: Array in _legs:
		var key: String = leg[0]
		var side: float = leg[1]
		var ph := (_phase + (0.0 if key in ["fl", "hr"] else 0.5)) * TAU
		var swing := sin(ph) * amp
		var lift := maxf(0.0, cos(ph)) * amp
		_pose(key + "0", Vector3(0, swing * side, side * lift * 0.55))
		_pose(key + "1", Vector3(swing * 0.35, 0, -side * lift * 0.35))
		_pose(key + "_foot", Vector3(-swing * 0.35 - lift * 0.8, 0, -side * lift * 0.2))


## Seconds-long detail: hair and bones.
func _finish(delta: float) -> void:
	_drift = _drift.lerp(Vector3(0, 0.02, 0.05 + minf(_speed * 0.011, 0.2)) * clampf(_speed, 0.0, 1.0), 1.0 - exp(-3.0 * delta))
	if _hair_mat:
		_hair_mat.set_shader_parameter("drift", _drift * (1.0 if kind == "kirin" else 0.3))   # fur is shorter than a mane
	_follow_bones()


## Who holds the reins (their look), or null. Only a ray's reins follow the hands.
func held_by(look: Node3D) -> void:
	if look:
		look.seat_width = minf(_beast.rump * size, 0.6) if _beast else float(RUMP.get(kind, 0.3)) * size
	if _ray:
		_ray.hands = [look.get_slot("hand_l"), look.get_slot("hand_r")] if look else []


func _pose(key: String, rot: Vector3) -> void:
	var n: Node3D = _p.get(key)
	if n:
		n.rotation = (_rest[key] as Vector3) + rot
