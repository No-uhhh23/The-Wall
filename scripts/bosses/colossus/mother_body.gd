extends Node3D
## The Leafmother's body: seat, a trunk with two arms (one skeleton), head with a mask in two halves, eyes, crown,
## hands with bones in every finger, root ribs over the hollow in her breast and the heart in it. It only moves: who
## she fights and when is mother_mob.gd's; the place (leafmother.gd) owns it, asleep, awake or felled.
##
## Everything is a goal and a spring: aim("lean", 0.5, 4.0) bends her over with 4 rad/s of eagerness. hand(i) the same for
## where a palm is, how it is turned and how far its fingers are shut. Own space: metres, forward -Z, 0 = her right (+X).

const Bones := preload("res://scripts/bosses/colossus/mother_bones.gd")
const PlantMesh := preload("res://scripts/plants/plant_mesh.gd")
const PARTS := "res://models/bosses/mother_%s.res"
const NAMES := ["seat", "trunk", "ribs", "skull", "face_l", "face_r", "hand", "heart"]
const S: float = Bones.S
const LIFT := 0.6
const HEAD_AT := Vector3(0, 27.4 - LIFT, -2.2)       # middle of the head at rest
const PALM_BACK := 3.02                              # from the middle of the palm to the wrist
const HOLLOW := Vector3(0, 2.02, -0.12)              # units
const HINGE := Vector3(0.30, 2.02, -0.07)
const HEART := 1.55                                 # half as tall again as the sculpt's two metres
const EYE := Vector3(0.262, 0.118, -0.490)           # head units
const REST := [Vector3(2.0, 2.25, -13.3), Vector3(-2.0, 2.25, -13.3)]

var head := Node3D.new()             # the crown's boughs and leaves hang on this too
var skull := Node3D.new()
var heart := Node3D.new()
var hands: Array[Node3D] = []
var glow: OmniLight3D
var inner: OmniLight3D
var leaves: Array[MultiMeshInstance3D] = []
var look_at_point := Vector3.INF     # world: what her eyes follow
var still := false                   # nothing to do: she costs nothing

var _root := Node3D.new()
var _bones := Skeleton3D.new()
var _palms: Array[Skeleton3D] = []
var _mask: Array[Node3D] = []
var _ribs: Array[Node3D] = []
var _eyes: Array[ShaderMaterial] = []
var _mats := {}
var _cord: ShaderMaterial
var _cord_node: MeshInstance3D
var _v := {}                         # name -> [value, speed, goal, eagerness]
var _h := [{}, {}]
var _t := 0.0
var _flinch := 0.0
var _leaf_count := 0
var _throat: MeshInstance3D
var _strands: MeshInstance3D
var _flat_hand := [0.0, 0.0]         # 1: the fingers lie pressed to the ground


static func meshes() -> Dictionary:
	var out := {}
	for n: String in NAMES:
		out[n] = load(PARTS % n)
	return out


func _init() -> void:
	name = "Mother"
	for k: String in ["lean", "twist", "roll", "nod", "turn", "tilt", "eyes", "mask", "ribs", "sap", "breath", "spill", "dead", "rise"]:
		_v[k] = [0.0, 0.0, 0.0, 3.0]
	for i in 2:
		_h[i] = {"p": REST[i], "v": Vector3.ZERO, "to": REST[i], "w": 3.0, "q": palm_up(i), "qto": palm_up(i), "curl": 0.16, "curl_to": 0.16}


## Takes a few milliseconds a step; `breathe` is awaited between them.
func build(parts: Dictionary, breathe: Callable) -> void:
	add_child(_root)
	_root.position.y = LIFT
	var bark := _stuff(Color(1.15, 1.08, 1.02), 0.0, 0.62, 9.0, 4.2)
	_mesh(_root, parts.seat, bark, Transform3D(Basis.from_scale(Vector3.ONE * S)))
	await breathe.call()
	_bones.name = "Bones"
	_root.add_child(_bones)
	_bones.scale = Vector3.ONE * S
	_skin(_bones, parts.trunk, _stuff(Color(1.35, 1.24, 1.14), 0.0, 0.34, 9.0, 3.4), Bones.TRUNK)
	await breathe.call()
	_root.add_child(head)
	head.add_child(skull)
	skull.scale = Vector3.ONE * Bones.HEAD
	var hair := _stuff(Color(1.35, 1.2, 1.08), 0.0, 0.25, 0.0, 2.4)
	_mesh(skull, parts.skull, hair)
	var face := _stuff(Color(1.85, 1.62, 1.38), 0.45, 0.16, 0.0, 2.0)
	_mats["face"] = face
	face.set_shader_parameter("rim_bark", 1.0)
	var front := Node3D.new()                     # larger than the skull it sat in: it must be read from the ground
	skull.add_child(front)
	front.scale = Vector3(1.32, 1.32, 1.18)
	front.position = Vector3(0, -0.05, 0.06)
	for sd: float in [1.0, -1.0]:                 # her right half (+x) was baked as face_l: the sculpt's +x
		var piv := Node3D.new()
		piv.position = Vector3(sd * 0.52, 0.1, -0.28)
		front.add_child(piv)
		_mesh(piv, parts["face_l" if sd > 0.0 else "face_r"], face, Transform3D(Basis(), -piv.position))
		_mask.append(piv)
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/mother_eye.gdshader")
		m.set_shader_parameter("side", sd)
		var ball := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radial_segments = 40
		sphere.rings = 24
		sphere.radius = 0.185
		sphere.height = 0.37
		ball.mesh = sphere
		ball.material_override = m
		ball.position = Vector3(sd * EYE.x, EYE.y, EYE.z) - piv.position
		piv.add_child(ball)
		var dark := MeshInstance3D.new()                # behind it, so that no sky shows round the ball
		var pit := SphereMesh.new()
		pit.radial_segments = 20
		pit.rings = 10
		dark.mesh = pit
		var soot := StandardMaterial3D.new()
		soot.albedo_color = Color(0.03, 0.018, 0.012)
		soot.roughness = 1.0
		dark.material_override = soot
		dark.scale = Vector3(0.52, 0.40, 0.16)
		dark.position = ball.position + Vector3(sd * 0.02, 0.0, 0.07)
		piv.add_child(dark)
		_eyes.append(m)
	inner = OmniLight3D.new()                           # what burns behind the mask
	inner.light_color = Color(1.0, 0.42, 0.12)
	_maw()
	inner.omni_range = 11.0
	inner.position = Vector3(0, 0.1, -0.55)
	inner.visible = false
	skull.add_child(inner)
	await breathe.call()
	var rib := _stuff(Color(0.80, 0.72, 0.66), 0.25, 0.1, 0.0, 1.5)
	for sd: float in [1.0, -1.0]:
		var piv := Node3D.new()
		_root.add_child(piv)
		_mesh(piv, parts.ribs, rib, Transform3D(Basis.from_scale(Vector3(sd, 1, 1) * S), -Vector3(sd * HINGE.x, HINGE.y, HINGE.z) * S))
		_ribs.append(piv)
	var seed_ := _stuff(Color(1.0, 0.86, 0.72), 0.72, 0.0, 0.0, 1.1)
	seed_.set_shader_parameter("from", Vector3.ZERO)
	_mats["heart"] = seed_
	_root.add_child(heart)
	_mesh(heart, parts.heart, seed_, Transform3D(Basis.from_scale(Vector3.ONE * HEART)))
	glow = OmniLight3D.new()
	glow.light_color = Color(1.0, 0.55, 0.20)
	glow.omni_range = 15.0
	glow.light_energy = 0.0
	glow.visible = false
	heart.add_child(glow)
	_build_cord()
	await breathe.call()
	var skin_ := _stuff(Color(1.35, 1.24, 1.14), 0.0, 0.30, 0.0, 3.0)
	for i in 2:
		var h := Node3D.new()
		_root.add_child(h)
		hands.append(h)
		var sk := Skeleton3D.new()
		h.add_child(sk)
		sk.scale = Vector3(-1.0 if i == 0 else 1.0, 1, 1) * Bones.HAND      # the sculpt is a left hand
		_skin(sk, parts.hand, skin_, Bones.hand_joints())
		_palms.append(sk)
	_pose(0.0)


## What is behind the mask: a dark throat with the heat far down in it, splinters along the torn edge, strings of sap.
func _maw() -> void:
	_throat = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radial_segments = 32
	ball.rings = 20
	_throat.mesh = ball
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/mother_throat.gdshader")
	_throat.material_override = m
	_throat.scale = Vector3(0.90, 1.30, 0.62)
	_throat.position = Vector3(0, 0.05, -0.36)
	skull.add_child(_throat)
	var d := RandomNumberGenerator.new()
	d.seed = 12
	var wood := _stuff(Color(1.0, 0.9, 0.8), 0.7, 0.0, 0.0, 1.4)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var st := limbs()
		var n := 0
		for k in 17:      # torn wood along the crooked line, longer and shorter
			var y := 0.74 - k * 0.097
			var z := -0.90 + 0.34 * y * y
			var root := Vector3(sd * 0.05, y, z + 0.06)
			var long := d.randf_range(0.10, 0.34)
			var tip := root + Vector3(-sd * long, d.randf_range(-0.12, 0.10), d.randf_range(0.02, 0.16))
			var thick := d.randf_range(0.022, 0.050)
			n = limb(st, n, [root + Vector3(sd * 0.10, 0, 0), root, root.lerp(tip, 0.55) + Vector3(0, d.randf_range(-0.03, 0.03), 0.02), tip] as Array[Vector3], [thick * 0.8, thick, thick * 0.6, 0.002] as Array[float], Bones.HEAD, k, 5)
		_mesh(_mask[i], st.commit(), wood, Transform3D(Basis(), -_mask[i].position))
	var web := limbs()
	var w := 0
	for k in 5:
		var y: float = [0.50, 0.36, 0.02, -0.34, -0.48][k]
		var fall := d.randf_range(-0.30, 0.30)
		var sag := d.randf_range(0.10, 0.42)
		var pts: Array[Vector3] = []
		var radii: Array[float] = []
		for j in 9:
			var t := j / 8.0
			pts.append(Vector3(lerpf(-0.52, 0.52, t), y + d.randf_range(-0.02, 0.02) - sag * sin(t * PI) + fall * (t - 0.5), -0.78 - 0.16 * sin(t * PI)))
			radii.append(0.005 + 0.024 * pow(absf(t - 0.5) * 2.0, 3.0))
		w = limb(web, w, pts, radii, Bones.HEAD, k, 5)
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color(0.45, 0.16, 0.03)
	amber.roughness = 0.2
	amber.emission_enabled = true
	amber.emission = Color(1.0, 0.36, 0.06)
	amber.emission_energy_multiplier = 0.7
	_strands = _mesh(skull, web.commit(), amber)


## The leaves of her crown: `field` is [[Transform3D in the head's space, Color], ...].
func crown(field: Array) -> void:
	field.shuffle()
	var near: ArrayMesh = PlantMesh.lod("crown", 0, 0, true).duplicate()
	for i in near.get_surface_count():
		var m := near.surface_get_material(i).duplicate() as ShaderMaterial
		m.set_shader_parameter("lod_range", Vector2(0.0, PlantMesh.LODS.y))
		near.surface_set_material(i, m)
	for mesh: Mesh in [near, PlantMesh.whole("crown", true)]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = mesh
		mm.instance_count = field.size()
		for i in field.size():
			mm.set_instance_transform(i, field[i][0])
			mm.set_instance_color(i, field[i][1] if mesh == near else PlantMesh.whole_color(field[i][1], 0))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = PlantMesh.LODS.y + 40.0 if mesh == near else 1400.0
		head.add_child(mi)
		leaves.append(mi)
	_leaf_count = field.size()


## How much of her crown is left, 0 to 1.
func foliage(share: float) -> void:
	for l in leaves:
		l.multimesh.visible_instance_count = int(round(_leaf_count * clampf(share, 0.0, 1.0)))


# ------------------------------------------------------------------ what moves her

func aim(what: String, to: float, eager := 3.0) -> void:
	_v[what][2] = to
	_v[what][3] = eager
	still = false


func now(what: String) -> float:
	return _v[what][0]


func hand(i: int, to: Vector3, turn: Basis, curl: float, eager := 4.0) -> void:
	var h: Dictionary = _h[i]
	h.to = to
	h.qto = turn.get_rotation_quaternion()
	h.curl_to = curl
	h.w = eager
	still = false


func rest_hands(eager := 2.0) -> void:
	for i in 2:
		hand(i, REST[i], Basis(palm_up(i)), 0.16, eager)


## Her hands as they lie: palms up, side by side, a little turned in.
static func palm_up(i: int) -> Quaternion:
	var sd := 1.0 if i == 0 else -1.0
	return (Basis(Vector3.UP, sd * 0.10) * Basis(Vector3.BACK, sd * 0.20) * Basis(Vector3.RIGHT, 0.10)).get_rotation_quaternion()


## A hand whose palm faces `palm` and whose fingers point along `way`.
static func held(palm: Vector3, way: Vector3) -> Basis:
	var y := palm.normalized()
	var z := -(way - y * way.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


func flinch(power: float) -> void:
	_flinch = minf(1.0, _flinch + power)
	still = false


func jump_to_goals() -> void:
	for k: String in _v:
		_v[k][0] = _v[k][2]
		_v[k][1] = 0.0
	for h: Dictionary in _h:
		h.p = h.to
		h.v = Vector3.ZERO
		h.q = h.qto
		h.curl = h.curl_to
	_pose(0.0)


func tick(delta: float) -> void:
	_t += delta
	var n := maxi(1, ceili(delta / 0.017))
	var d := minf(delta, 0.2) / n
	for q in n:
		for k: String in _v:
			var s: Array = _v[k]
			var w: float = s[3]
			s[1] += ((s[2] - s[0]) * w * w - 2.0 * w * s[1]) * d
			s[0] += s[1] * d
		for h: Dictionary in _h:
			var w: float = h.w
			h.v += ((h.to - h.p) * w * w - 2.0 * w * h.v) * d
			h.p += h.v * d
			var f := 1.0 - exp(-w * 1.1 * d)
			h.q = (h.q as Quaternion).slerp(h.qto, f)
			h.curl = lerpf(h.curl, h.curl_to, f)
	_flinch = move_toward(_flinch, 0.0, delta * 2.2)
	_pose(delta)


func palm(i: int) -> Vector3:           # world
	return hands[i].global_position


func fingers(i: int) -> Vector3:        # world: where the middle fingers start to bend
	return hands[i].global_transform * Vector3(0, 0, -2.6)


func elbow(i: int) -> Vector3:
	return _bones.global_transform * _bones.get_bone_global_pose(5 + i * 2).origin


func shoulder(i: int) -> Vector3:
	return _bones.global_transform * _bones.get_bone_global_pose(4 + i * 2).origin


func eyes_at() -> Vector3:
	return skull.global_transform * Vector3(0, 0.1, -0.75)


func hollow() -> Vector3:
	return _bones.global_transform * (_bones.get_bone_global_pose(2) * (HOLLOW - _bone(2)))


# ------------------------------------------------------------------ the pose

static func _bone(i: int) -> Vector3:
	return Bones.TRUNK[i][2]


func _pose(_delta: float) -> void:
	var breath := sin(_t * 0.62) * 0.5 + 0.5
	var lean: float = _v.lean[0] + breath * 0.012 + _flinch * 0.05 * sin(_t * 31.0)
	var twist: float = _v.twist[0]
	var roll: float = _v.roll[0]
	# Her crown is heavy: the head comes after the breast, and goes on when the breast has stopped.
	var late := clampf(_v.lean[1] * 0.13, -0.28, 0.34)
	var late_side := clampf(_v.roll[1] * 0.16 + _v.twist[1] * 0.07, -0.3, 0.3)
	# hip, belly and breast share the bend; the twist sits above the hip
	_turn(0, Basis(Vector3.RIGHT, -lean * 0.34))
	_turn(1, Basis(Vector3.UP, twist * 0.45) * Basis(Vector3.BACK, roll * 0.5) * Basis(Vector3.RIGHT, -lean * 0.36))
	_turn(2, Basis(Vector3.UP, twist * 0.55) * Basis(Vector3.BACK, roll * 0.5) * Basis(Vector3.RIGHT, -lean * 0.30 - breath * 0.018))
	_bones.set_bone_pose_position(0, _bone(0) + Vector3(0, _v.rise[0] / S, 0))
	# The neck holds her face up as she bends, up to a point.
	var up := clampf(lean * 0.62, -0.2, 0.75)
	_turn(3, Basis(Vector3.UP, _v.turn[0] * 0.4) * Basis(Vector3.RIGHT, up * 0.5 + _v.nod[0] * 0.4))
	var neck := _bones.get_bone_global_pose(3)
	var from := HEAD_AT / S - _bone(3)
	head.transform = Transform3D((neck.basis * Basis(Vector3.UP, _v.turn[0] * 0.6) * Basis(Vector3.BACK, _v.tilt[0] - late_side) * Basis(Vector3.RIGHT, late - 0.30 + up * 0.5 + _v.nod[0] * 0.6 + breath * 0.012)).orthonormalized(), (neck * from) * S)
	# The mask parts along its crooked line and swings out on the temples.
	var mask: float = _v.mask[0]
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		_mask[i].basis = Basis(Vector3.UP, -sd * mask * 0.95) * Basis(Vector3.BACK, -sd * mask * 0.10)
		_eyes[i].set_shader_parameter("open", clampf(_v.eyes[0], 0.0, 1.0))
		_eyes[i].set_shader_parameter("glow", clampf(_v.eyes[0], 0.0, 1.0) * (1.0 + 0.7 * _v.sap[0]) * (1.0 - _v.dead[0]))
		var g := Vector3(0, 0, -1)
		if look_at_point.is_finite() and is_inside_tree():
			g = (_mask[i].global_transform.affine_inverse() * look_at_point - Vector3(sd * EYE.x, EYE.y, EYE.z) + _mask[i].position).normalized()
			g = Vector3(clampf(g.x, -0.42, 0.42), clampf(g.y, -0.42, 0.25), -1.0).normalized()
		_eyes[i].set_shader_parameter("gaze", g)
	inner.light_energy = clampf(mask, 0.0, 1.4) * 2.2 * (1.0 - _v.dead[0])
	inner.visible = inner.light_energy > 0.05
	_throat.visible = mask > 0.03
	_strands.visible = mask > 0.03 and mask < 1.25
	(_throat.material_override as ShaderMaterial).set_shader_parameter("heat", clampf(mask, 0.0, 1.3) * (0.85 + 0.15 * sin(_t * 5.0)) * (1.0 - _v.dead[0]))
	# Ribs and heart ride on the breast.
	var breast := _bones.get_bone_global_pose(2)
	var open: float = _v.ribs[0]
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var at := Vector3(sd * HINGE.x, HINGE.y, HINGE.z) - _bone(2)
		_ribs[i].transform = Transform3D((breast.basis * Basis(Vector3.UP, -sd * (open * 1.95 - breath * 0.02))).orthonormalized(), (breast * at) * S)
	var seat := (breast * (HOLLOW + Vector3(0, 0.02, 0.05) - _bone(2))) * S
	var spill: float = clampf(_v.spill[0], 0.0, 1.2)
	var beat := pow(maxf(sin(_t * 2.1), 0.0), 6.0) + 0.6 * pow(maxf(sin(_t * 2.1 - 0.75), 0.0), 8.0)
	var down := _spill_at - Vector3(0, LIFT, 0)
	var k := clampf(spill, 0.0, 1.0)
	var at := seat.lerp(down, k) + Vector3(0, 3.0 * k * (1.0 - k), 0)
	heart.transform = Transform3D(breast.basis.orthonormalized().slerp(Basis(Vector3.RIGHT, -1.1), k).scaled(Vector3.ONE * (1.0 + 0.55 * k + (0.035 + 0.06 * k) * beat)), at)
	var lit: float = clampf(_v.sap[0] * 0.55 + open * 0.5 + k * 0.4, 0.0, 1.0) * (1.0 - _v.dead[0])
	_mats.heart.set_shader_parameter("ember", lit * (0.75 + 0.25 * beat))
	glow.visible = lit > 0.05
	glow.light_energy = lit * (3.2 + 1.2 * beat)
	_cord_node.visible = k > 0.02
	if _cord_node.visible:
		var mid := (seat + at) * 0.5
		_cord.set_shader_parameter("a", seat)
		_cord.set_shader_parameter("aside", breast.basis.orthonormalized().x)
		_cord.set_shader_parameter("b", at + Vector3(0, 0.35, 0.8))
		_cord.set_shader_parameter("m", mid + Vector3(0, -2.5 * k, 0))
		_cord.set_shader_parameter("sap", lit)
	for m: ShaderMaterial in _mats.all:
		m.set_shader_parameter("hurt", _flinch)
		m.set_shader_parameter("dead", _v.dead[0])
	for m: ShaderMaterial in _mats.flow:
		m.set_shader_parameter("sap", clampf(_v.sap[0], 0.0, 1.0))
	for i in 2:
		_arm(i)


var _spill_at := Vector3(0, 1.4, -16.0)      # where her heart comes to lie (own space)


func spill_to(at: Vector3) -> void:
	_spill_at = at


func _turn(i: int, b: Basis) -> void:
	_bones.set_bone_pose_rotation(i, b.get_rotation_quaternion())


## Two bones to a wrist: elbows out and back. Out of reach, the hand stops where the arm ends.
func _arm(i: int) -> void:
	var h: Dictionary = _h[i]
	var sd := 1.0 if i == 0 else -1.0
	var turn := Basis(h.q as Quaternion)
	var a := 4 + i * 2
	var breast := _bones.get_bone_global_pose(2)
	var sh := breast * (_bone(a) - _bone(2))
	var l1 := (_bone(a + 1) - _bone(a)).length()
	var w0 := Vector3(sd * Bones.WRIST.x, Bones.WRIST.y, Bones.WRIST.z)
	var l2 := (w0 - _bone(a + 1)).length()
	var palm_: Vector3 = h.p
	var wrist := (palm_ - Vector3(0, LIFT, 0) + turn.z * PALM_BACK) / S
	var to := wrist - sh
	var d := to.length()
	var far := clampf(d, absf(l1 - l2) * 1.02, (l1 + l2) * 0.995)
	if absf(d - far) > 0.0001:
		wrist = sh + to / d * far
		to = wrist - sh
		d = far
	var dir := to / d
	var pole := (breast.basis * Vector3(sd * 1.0, -0.15, 0.55)).normalized()
	pole = pole.lerp(breast.basis * Vector3(sd, -0.8, 0.0), smoothstep(-0.2, 0.7, to.y))      # a raised arm has its elbow out and under it
	var limp := smoothstep(1.35, 1.95, _v.lean[0])      # fallen: no strength in them, the elbows lie out to the side
	pole = pole.lerp(Vector3(sd, -0.35, 0.1), limp)
	pole = (pole - dir * pole.dot(dir)).normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var el := sh + dir * x + pole * sqrt(maxf(l1 * l1 - x * x, 0.0))
	var b1 := _way(el - sh, pole) * _way(_bone(a + 1) - _bone(a), _bend(a, w0, sd)).inverse()
	var b2 := _way(wrist - el, pole) * _way(w0 - _bone(a + 1), _bend(a, w0, sd)).inverse()
	_bones.set_bone_pose_rotation(a, (breast.basis.orthonormalized().inverse() * b1).get_rotation_quaternion())
	_bones.set_bone_pose_rotation(a + 1, (b1.inverse() * b2).get_rotation_quaternion())
	hands[i].transform = Transform3D(turn, wrist * S - turn.z * PALM_BACK)
	_flat_hand[i] = smoothstep(1.9, 1.1, palm_.y) * smoothstep(0.1, 0.0, h.curl)
	# Fingers: shut from the knuckles on; a wave runs through them so that no two move as one.
	var curl: float = h.curl
	var sk := _palms[i]
	for f in 4:
		var c: float = curl * [0.80, 1.12, 1.30, 1.05][f] + [-0.05, 0.05, 0.16, 0.10][f] * (1.0 - smoothstep(0.0, 0.05, _flat_hand[i])) + 0.03 * sin(_t * 0.9 + f * 1.3)
		for j in 3:
			sk.set_bone_pose_rotation(1 + f * 3 + j, Quaternion(Vector3.RIGHT, c * [0.95, 1.25, 0.95][j]))
	sk.set_bone_pose_rotation(13, Quaternion(Vector3(0.2, 0.9, -0.4).normalized(), -curl * 0.6))
	sk.set_bone_pose_rotation(14, Quaternion(Vector3(0.2, 0.9, -0.4).normalized(), -curl * 0.7))


## Which way the elbow points at rest.
static func _bend(a: int, w0: Vector3, _sd: float) -> Vector3:
	var sh := _bone(a)
	var d := (w0 - sh).normalized()
	var e := _bone(a + 1) - sh
	return (e - d * e.dot(d)).normalized()


static func _way(along: Vector3, side: Vector3) -> Basis:
	var y := along.normalized()
	var x := (side - y * side.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


# ------------------------------------------------------------------ what she is made of

func _stuff(tint: Color, bare: float, moss: float, low: float, tile: float) -> ShaderMaterial:
	var m := _bark(tint, bare, moss, low, tile)
	if not _mats.has("all"):
		_mats["all"] = []
		_mats["flow"] = []
	_mats.all.append(m)
	if bare < 0.7:
		_mats.flow.append(m)
	return m


static func _bark(tint: Color, bare: float, moss: float, low: float, tile: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/mother_bark.gdshader")
	m.set_shader_parameter("paint", preload("res://art/textures/nature/nature_albedo_height.webp"))
	m.set_shader_parameter("relief", preload("res://art/textures/nature/nature_normal_rough.webp"))
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("bare", bare)
	m.set_shader_parameter("moss", moss)
	m.set_shader_parameter("low", low)
	m.set_shader_parameter("tile", tile)
	return m


## A root that comes up out of the ground, one unit tall, bent over at the top like a claw (MobFx.spikes, "bough").
static var _boughs := {}
static var _bough_mat: ShaderMaterial

static func bough_bark() -> ShaderMaterial:
	if _bough_mat == null:
		_bough_mat = _bark(Color(1.3, 1.15, 1.0), 0.0, 0.0, 0.0, 1.6)
	return _bough_mat


static func bough(which: int) -> ArrayMesh:
	if _boughs.has(which):
		return _boughs[which]
	var st := limbs()
	var n := 0
	for arm in 3:      # one thick one and two that leave it low down
		var turn := arm * 2.3 + which * 1.1
		var side := Vector3(cos(turn), 0, sin(turn))
		var pts: Array[Vector3] = []
		var radii: Array[float] = []
		for j in 13:
			var t := j / 12.0
			var bend := side * (0.34 * t * t if arm == 0 else 0.12 + 0.42 * t * (1.0 - 0.3 * t))
			pts.append(bend + Vector3(sin(t * 7.0 + which) * 0.035, t * (1.0 if arm == 0 else 0.62) - 0.06, cos(t * 6.0 + arm) * 0.035))
			radii.append((0.17 if arm == 0 else 0.085) * pow(1.0 - t, 0.75) + 0.004)
		n = limb(st, n, pts, radii, 2.4, which)
	_boughs[which] = st.commit()
	return _boughs[which]


## A broken slab of ground, about two units across and half a unit thick (MobFx.heave).
static func slab(which: int) -> ArrayMesh:
	if _boughs.has("slab%d" % which):
		return _boughs["slab%d" % which]
	var st := limbs()
	var d := RandomNumberGenerator.new()
	d.seed = 40 + which
	var top: Array[Vector3] = []
	var low: Array[Vector3] = []
	for k in 9:
		var a := TAU * k / 9.0 + d.randf_range(-0.2, 0.2)
		var r := d.randf_range(0.62, 1.05)
		top.append(Vector3(cos(a) * r, d.randf_range(0.10, 0.24), sin(a) * r * 0.75))
		low.append(Vector3(cos(a) * r * 0.55, d.randf_range(-0.75, -0.35), sin(a) * r * 0.42))
	var tris: Array = []
	for k in 9:
		var q := (k + 1) % 9
		tris.append_array([[Vector3(0, 0.26, 0), top[k], top[q]], [top[k], low[k], top[q]], [top[q], low[k], low[q]]])
	for t: Array in tris:
		var n: Vector3 = (t[1] - t[0]).cross(t[2] - t[0]).normalized()
		if n.dot(t[0] + t[1] + t[2] + Vector3(0, 0.3, 0)) < 0.0:
			n = -n
			t = [t[0], t[2], t[1]]
		for v: Vector3 in [t[0], t[2], t[1]]:      # (clockwise is the front here)
			st.set_normal(n)
			st.set_tangent(Plane(Bones.lie_of(n), 1.0))
			st.set_color(Color(0.55 if v.y < 0.0 else 0.8, 0, 0))
			st.set_custom(0, Color(v.x * 2.0 + which, v.y * 2.0, v.z * 2.0))
			st.set_custom(1, Color(n.x, n.y, n.z))
			st.add_vertex(v)
	_boughs["slab%d" % which] = st.commit()
	return _boughs["slab%d" % which]


static func limbs() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	st.set_custom_format(1, SurfaceTool.CUSTOM_RGB_FLOAT)
	return st


## One knotted limb of wood in her own bark; `n` is how many corners `st` holds, and the new count comes back.
static func limb(st: SurfaceTool, n: int, pts: Array[Vector3], radii: Array[float], scale_ := 1.0, seed_ := 0.0, round_ := 10) -> int:
	var first := n
	var side := Vector3.RIGHT
	for j in pts.size():
		var t := j / float(pts.size() - 1)
		var way := (pts[mini(j + 1, pts.size() - 1)] - pts[maxi(j - 1, 0)]).normalized()
		side = (side - way * side.dot(way)).normalized()
		var over := side.cross(way)
		for k in round_ + 1:
			var a := TAU * k / round_
			var lump := 1.0 + 0.22 * sin(a * 3.0 + t * 8.0 + seed_) + 0.10 * sin(a * 7.0 - t * 5.0)
			var d := side * cos(a) + over * sin(a)
			var v := pts[j] + d * radii[j] * lump
			st.set_normal(d)
			st.set_tangent(Plane(Bones.lie_of(d), 1.0))
			st.set_color(Color(clampf(lump * 0.75, 0.0, 1.0), 0, 0))
			st.set_custom(0, Color(v.x * scale_, v.y * scale_, v.z * scale_))
			st.set_custom(1, Color(d.x, d.y, d.z))
			st.add_vertex(v)
			n += 1
	for j in pts.size() - 1:
		for k in round_:
			var i := first + j * (round_ + 1) + k
			for q: int in [i, i + 1, i + round_ + 1, i + 1, i + round_ + 2, i + round_ + 1]:
				st.add_index(q)
	return n


## The bare boughs of her crown, in the head's space (metres).
func antlers(mesh: Mesh) -> void:
	_mesh(head, mesh, _stuff(Color(1.30, 1.16, 1.04), 0.0, 0.22, 0.0, 2.4))


func _mesh(to: Node3D, mesh: Mesh, mat: Material, at := Transform3D()) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = at
	mi.visibility_range_end = 1400.0
	to.add_child(mi)
	return mi


func _skin(sk: Skeleton3D, mesh: Mesh, mat: Material, joints: Array) -> void:
	var skin := Skin.new()
	for i in joints.size():
		sk.add_bone(joints[i][0])
		var p: int = joints[i][1]
		if p >= 0:
			sk.set_bone_parent(i, p)
		var at: Vector3 = joints[i][2] - (joints[p][2] if p >= 0 else Vector3.ZERO)
		sk.set_bone_rest(i, Transform3D(Basis(), at))
		sk.set_bone_pose_position(i, at)
		skin.add_bind(i, Transform3D(Basis(), -(joints[i][2] as Vector3)))
	var mi := _mesh(sk, mesh, mat)
	mi.skin = skin
	mi.skeleton = NodePath("..")
	mi.custom_aabb = mesh.get_aabb().grow(mesh.get_aabb().size.length() * 0.6)


func _build_cord() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in 6:      # one thick root and five that tore with it: COLOR says which
		for j in 41:
			for k in 15:
				st.set_color(Color(s / 6.0, 0, 0))
				st.set_uv(Vector2(k / 14.0, j / 40.0))
				st.add_vertex(Vector3(cos(TAU * k / 14.0), j / 40.0, sin(TAU * k / 14.0)))
	for j in 246:
		if j % 41 == 40:
			continue
		for k in 14:
			var i := j * 15 + k
			for q: int in [i, i + 15, i + 1, i + 1, i + 15, i + 16]:
				st.add_index(q)
	_cord = ShaderMaterial.new()
	_cord.shader = preload("res://art/shaders/mother_cord.gdshader")
	_cord_node = _mesh(_root, st.commit(), _cord)
	_cord_node.custom_aabb = AABB(Vector3(-25, -2, -25), Vector3(50, 30, 50))
