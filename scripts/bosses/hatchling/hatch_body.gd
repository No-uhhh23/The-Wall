extends Node3D
## The body of what hangs in Moonfall (sculpts: tools/sculpt/hatch.py). It hangs by a cord from the crown of the shell,
## breast down, and goes about on its hands; once the cord is torn it crawls. This only moves it: who it fights and when is
## hatch_mob.gd's. Everything is a goal and a spring, like the Leafmother's: chest() is where its breast is and how it lies,
## hand(i) the same for a palm and how far its fingers are shut, aim(name) the rest. Own space: metres, forward -Z.

const Bones := preload("res://scripts/bosses/hatchling/hatch_bones.gd")
const PARTS := "res://models/bosses/hatch_%s.res"
const S: float = Bones.S
const PALM_BACK := 1.02                       # units of a hand: from the middle of the palm to the wrist
const HEART := Vector3(0, 1.22, -0.10)        # units
const JAW := Vector3(0, -0.12, 0.0)           # units of the head

var skull := Node3D.new()
var heart := Node3D.new()
var hands: Array[Node3D] = []
var glow: OmniLight3D
var anchor := Vector3(0, 37.0, 0)             # where the cord is tied
var torn := false                             # the cord: it trails behind now
var look_at_point := Vector3.INF              # world
var beat := 0.0                               # 0..1, its heart

var _root := Node3D.new()
var _bones := Skeleton3D.new()
var _palms: Array[Skeleton3D] = []
var _jaw := Node3D.new()
var _mats: Array[ShaderMaterial] = []
var _heart_mat: ShaderMaterial
var _cord: ShaderMaterial
var _stub: ShaderMaterial
var _stub_node: MeshInstance3D
var _v := {}                                  # name -> [value, speed, goal, eagerness]
var _c := {"p": Vector3(0, 15, 0), "v": Vector3.ZERO, "to": Vector3(0, 15, 0), "w": 2.0, "q": Quaternion.IDENTITY, "qto": Quaternion.IDENTITY}
var _h := [{}, {}]
var _head_q := Quaternion.IDENTITY
var _trail := Vector3.ZERO                    # the loose end of the torn cord
var _t := 0.0
var _beat_t := 0.0
var _flinch := 0.0


func _init() -> void:
	name = "Hatchling"
	for k: String in ["jaw", "glow", "dead", "pace", "nod", "shake"]:
		_v[k] = [0.0, 0.0, 0.0, 3.0]
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var q := held(Vector3.DOWN, Vector3(0, 0, -1)).get_rotation_quaternion()
		_h[i] = {"p": Vector3(sd * 4, 6, -4), "v": Vector3.ZERO, "to": Vector3(sd * 4, 6, -4), "w": 3.0, "q": q, "qto": q, "curl": 0.3, "curl_to": 0.3}


## `breathe` is awaited between the pieces.
func build(breathe: Callable) -> void:
	add_child(_root)
	_bones.name = "Bones"
	_root.add_child(_bones)
	var hide_ := _hide(1.0, Vector3(0, 1, 0), 1.2, -4.6)
	_skin(_bones, _part("trunk"), hide_, Bones.TRUNK)
	await breathe.call()
	_root.add_child(skull)
	var bone := _hide(1.0, Vector3(0, -1, 0), 99.0, 100.0)
	bone.set_shader_parameter("from", Vector3(0, -0.6, 0.5))
	bone.set_shader_parameter("reach", 1.6)
	bone.set_shader_parameter("eye", Vector3(0.46, 0.62, -1.34))
	_mesh(skull, _part("skull"), bone, Transform3D(Basis.from_scale(Vector3.ONE * Bones.HEAD)))
	skull.add_child(_jaw)
	_jaw.position = JAW * Bones.HEAD
	_mesh(_jaw, _part("jaw"), bone, Transform3D(Basis.from_scale(Vector3.ONE * Bones.HEAD), -JAW * Bones.HEAD))
	await breathe.call()
	_heart_mat = ShaderMaterial.new()
	_heart_mat.shader = preload("res://art/shaders/hatch_heart.gdshader")
	_root.add_child(heart)
	_mesh(heart, _part("heart"), _heart_mat, Transform3D(Basis.from_scale(Vector3.ONE * 1.12)))
	glow = OmniLight3D.new()
	glow.light_color = Color(0.62, 0.78, 1.0)
	glow.omni_range = 24.0
	glow.position = Vector3(0, 0, -0.9)
	heart.add_child(glow)
	await breathe.call()
	var palm_ := _hide(1.0, Vector3(0, 0, 1), 2.3, 0.0)
	palm_.set_shader_parameter("from", Vector3(0, 0, 9))
	for i in 2:
		var h := Node3D.new()
		_root.add_child(h)
		hands.append(h)
		var sk := Skeleton3D.new()
		h.add_child(sk)
		sk.scale = Vector3(-1.0 if i == 0 else 1.0, 1, 1) * Bones.HAND
		_skin(sk, _part("hand"), palm_, Bones.hand_joints())
		_palms.append(sk)
	_cord = _rope()
	_stub = _rope()
	_stub_node = _root.get_child(-1)
	_stub_node.visible = false
	_pose()


# ------------------------------------------------------------------ what moves it

func aim(what: String, to: float, eager := 3.0) -> void:
	_v[what][2] = to
	_v[what][3] = eager


func now(what: String) -> float:
	return _v[what][0]


## Where its breast is and how it lies: `up` from the breast to the neck, `front` the way the open cage looks.
func chest(to: Vector3, up: Vector3, front: Vector3, eager := 2.5) -> void:
	_c.to = to
	_c.qto = lying(up, front)
	_c.w = eager


static func lying(up: Vector3, front: Vector3) -> Quaternion:
	var y := up.normalized()
	var z := -(front - y * front.dot(y)).normalized()
	return Basis(y.cross(z), y, z).get_rotation_quaternion()


func chest_at() -> Vector3:      # own space
	return _c.p


func hand(i: int, to: Vector3, turn: Basis, curl: float, eager := 4.0) -> void:
	var h: Dictionary = _h[i]
	h.to = to
	h.qto = turn.get_rotation_quaternion()
	h.curl_to = curl
	h.w = eager


## A hand whose palm faces `palm` and whose fingers point along `way`.
static func held(palm: Vector3, way: Vector3) -> Basis:
	var y := palm.normalized()
	var z := -(way - y * way.dot(y)).normalized()
	return Basis(y.cross(z), y, z)


func flinch(power: float) -> void:
	_flinch = minf(1.0, _flinch + power)


func tear(at: Vector3) -> void:
	torn = true
	_trail = at
	_stub_node.visible = true


func mend() -> void:
	torn = false
	_stub_node.visible = false


func jump_to_goals() -> void:
	for k: String in _v:
		_v[k][0] = _v[k][2]
		_v[k][1] = 0.0
	_c.p = _c.to
	_c.v = Vector3.ZERO
	_c.q = _c.qto
	for h: Dictionary in _h:
		h.p = h.to
		h.v = Vector3.ZERO
		h.q = h.qto
		h.curl = h.curl_to
	_pose()


func tick(delta: float) -> void:
	_t += delta
	var n := maxi(1, ceili(delta / 0.017))
	var d := minf(delta, 0.2) / n
	for q in n:
		for k: String in _v:
			var s: Array = _v[k]
			s[1] += ((s[2] - s[0]) * s[3] * s[3] - 2.0 * s[3] * s[1]) * d
			s[0] += s[1] * d
		for h: Dictionary in [_c, _h[0], _h[1]]:
			var w: float = h.w
			h.v += ((h.to - h.p) * w * w - 2.0 * w * h.v) * d
			h.p += h.v * d
			var f := 1.0 - exp(-w * 1.1 * d)
			h.q = (h.q as Quaternion).slerp(h.qto, f)
			if h.has("curl"):
				h.curl = lerpf(h.curl, h.curl_to, f)
	# A heart that beats twice and waits; `pace` shortens the wait.
	_beat_t += delta * (1.0 + 1.1 * now("pace")) * (1.0 - now("dead"))
	var b := fposmod(_beat_t, 1.9)
	beat = exp(-pow((b - 0.18) * 6.5, 2.0)) + 0.65 * exp(-pow((b - 0.54) * 6.5, 2.0))
	_flinch = move_toward(_flinch, 0.0, delta * 2.2)
	_pose(delta)


func elbow(i: int) -> Vector3:
	return _bones.global_transform * _bones.get_bone_global_pose(Bones.ARM_0 + 1 + i * 2).origin


func shoulder(i: int) -> Vector3:
	return _bones.global_transform * _bones.get_bone_global_pose(Bones.ARM_0 + i * 2).origin


func mouth() -> Vector3:
	return skull.global_transform * (Vector3(0, -0.2, -0.95) * Bones.HEAD)


func hips() -> Vector3:
	return _bones.global_transform * _bones.get_bone_global_pose(0).origin


# ------------------------------------------------------------------ the pose

static func _bone(i: int) -> Vector3:
	return Bones.TRUNK[i][2]


func _pose(delta := 0.0) -> void:
	var breath := sin(_t * 0.9) * 0.5 + 0.5
	var lie := Basis(_c.q as Quaternion)
	var at: Vector3 = _c.p + Vector3(0, 0.18 * sin(_t * 0.9), 0) + lie.x * 0.5 * now("shake") * sin(_t * 23.0)
	# The spine hangs after the breast: what is under the ribs points to where the cord pulls.
	var pull := (anchor if not torn else _trail) - at
	if torn:
		pull = (pull.normalized() * 1.0 + Vector3(0, -0.15, 0)).normalized() * pull.length()
	var q := Quaternion(Vector3.DOWN, (lie.inverse() * pull).normalized()) if pull.length() > 0.1 else Quaternion.IDENTITY
	var ang := q.get_angle()
	if ang > 2.0:
		q = Quaternion(q.get_axis(), 2.0)
	var sway := Quaternion(Vector3.BACK, 0.05 * sin(_t * 0.7)) * Quaternion(Vector3.RIGHT, 0.05 * breath)
	q = sway * q
	_bones.set_bone_pose_rotation(0, Quaternion.IDENTITY)
	_bones.set_bone_pose_rotation(1, Quaternion.IDENTITY.slerp(q, 0.32).inverse())
	_bones.set_bone_pose_rotation(2, Quaternion.IDENTITY.slerp(q, 0.42).inverse())
	_bones.set_bone_pose_rotation(9, Quaternion.IDENTITY.slerp(q, 0.34))
	# The neck bends until the face is upright and looks at you.
	var chest_b := lie.orthonormalized()
	var gaze := -chest_b.z + chest_b.y
	if look_at_point.is_finite() and is_inside_tree():
		gaze = to_local(look_at_point) - skull.position
	gaze = gaze.normalized()
	gaze.y = maxf(gaze.y, -0.50)               # it looks down its face at you, never with its crown
	gaze = gaze.normalized().rotated(Vector3.UP, 0.05 * sin(_t * 0.53)) + Vector3(0, now("nod"), 0)
	var want := Basis.looking_at(gaze, (Vector3.UP + chest_b.y * 0.15).normalized()) if absf(gaze.normalized().y) < 0.98 else chest_b
	var local := (chest_b.inverse() * want).get_rotation_quaternion()
	if local.get_angle() > 2.1 and local.get_angle() < TAU - 2.1:
		local = Quaternion(local.get_axis(), 2.1 * signf(PI - local.get_angle()))
	_head_q = _head_q.slerp(local, 1.0 if delta == 0.0 else 1.0 - exp(-4.5 * delta)).normalized()
	_bones.set_bone_pose_rotation(3, Quaternion.IDENTITY.slerp(_head_q, 0.34))
	_bones.set_bone_pose_rotation(4, Quaternion.IDENTITY.slerp(_head_q, 0.36))
	var g := _bones.get_bone_global_pose(2)
	var breast := Transform3D(chest_b.scaled(Vector3.ONE * S), at)
	_bones.transform = breast * Transform3D(g.basis.orthonormalized(), g.origin).affine_inverse()
	var nape := _bones.transform * (_bones.get_bone_global_pose(4) * (Bones.NAPE - _bone(4)))
	skull.transform = Transform3D((chest_b * Basis(_head_q)).orthonormalized(), nape + chest_b * Basis(_head_q) * Vector3(0, 0.15, 0.55))
	_jaw.basis = Basis(Vector3.RIGHT, -now("jaw"))
	var lit := clampf(now("glow"), 0.0, 1.6) * (1.0 - now("dead"))
	heart.transform = Transform3D(chest_b * Basis(Vector3.UP, 0.1 * sin(_t * 0.4)).scaled(Vector3.ONE * (1.0 + 0.07 * beat)), breast * (HEART - _bone(2)))
	_heart_mat.set_shader_parameter("beat", beat)
	_heart_mat.set_shader_parameter("lit", lit)
	_heart_mat.set_shader_parameter("dead", now("dead"))
	glow.light_energy = lit * (6.5 + 2.5 * beat)
	glow.visible = lit > 0.03
	for m in _mats:
		m.set_shader_parameter("glow", lit * (0.55 + 0.45 * beat))
		m.set_shader_parameter("hurt", _flinch)
		m.set_shader_parameter("dead", now("dead"))
	for i in 2:
		_arm(i, breast, chest_b)
	_tie(delta)


func _tie(delta: float) -> void:
	var tip := _bones.transform * (_bones.get_bone_global_pose(9) * (Bones.TIP - _bone(9)))
	var out := (_bones.transform.basis * (_bones.get_bone_global_pose(9).basis * Vector3.DOWN)).normalized()
	var end := anchor
	if torn:
		var far := tip + out * 7.0
		far.y = maxf(far.y - 2.0, 0.4)
		_trail = _trail.lerp(far, 1.0 if delta == 0.0 else 1.0 - exp(-1.6 * delta))
		end = _trail
		_stub.set_shader_parameter("a", anchor)
		_stub.set_shader_parameter("m", anchor + Vector3(0.4 * sin(_t * 0.8), -3.2, 0.3 * cos(_t * 0.6)))
		_stub.set_shader_parameter("b", anchor + Vector3(1.0 * sin(_t * 0.8 - 0.6), -6.8, 0.9 * cos(_t * 0.6 - 0.6)))
	var long := (end - tip).length()
	_cord.set_shader_parameter("a", end)
	_cord.set_shader_parameter("b", tip - out * 0.35)
	_cord.set_shader_parameter("m", tip + out * long * 0.45)
	var lit := (0.35 + 0.65 * beat) * clampf(now("glow"), 0.0, 1.0) * (1.0 - now("dead"))
	_cord.set_shader_parameter("sap", lit)
	_stub.set_shader_parameter("sap", 0.0)


## Two bones to a wrist, the elbow high like a spider's knee.
func _arm(i: int, breast: Transform3D, chest_b: Basis) -> void:
	var h: Dictionary = _h[i]
	var sd := 1.0 if i == 0 else -1.0
	var turn := Basis(h.q as Quaternion)
	var a := Bones.ARM_0 + i * 2
	var sh := breast * (_bone(a) - _bone(2))
	var w0 := Vector3(sd * Bones.WRIST.x, Bones.WRIST.y, Bones.WRIST.z)
	var l1 := (_bone(a + 1) - _bone(a)).length() * S
	var l2 := (w0 - _bone(a + 1)).length() * S
	var back := PALM_BACK * Bones.HAND
	var wrist: Vector3 = (h.p as Vector3) + turn.z * back
	var to := wrist - sh
	var d := to.length()
	var far := clampf(d, absf(l1 - l2) * 1.05, (l1 + l2) * 0.995)
	if absf(d - far) > 0.0001:
		wrist = sh + to / maxf(d, 0.001) * far
		to = wrist - sh
		d = far
	var dir := to / d
	var pole := (Vector3(0, 0.75, 0) + chest_b.x * sd * 0.85 - chest_b.y * 0.35).normalized()
	pole = (pole - dir * pole.dot(dir)).normalized()
	var x := (l1 * l1 - l2 * l2 + d * d) / (2.0 * d)
	var el := sh + dir * x + pole * sqrt(maxf(l1 * l1 - x * x, 0.0))
	var bend := _bend(a, w0)
	var b1 := _way(el - sh, pole) * _way(_bone(a + 1) - _bone(a), bend).inverse()
	var b2 := _way(wrist - el, pole) * _way(w0 - _bone(a + 1), bend).inverse()
	_bones.set_bone_pose_rotation(a, (chest_b.inverse() * b1).get_rotation_quaternion())
	_bones.set_bone_pose_rotation(a + 1, (b1.inverse() * b2).get_rotation_quaternion())
	hands[i].transform = Transform3D(turn, wrist - turn.z * back)
	var curl: float = h.curl
	var sk := _palms[i]
	for f in 4:
		var c: float = curl * [0.85, 1.05, 1.18, 1.0][f] + 0.05 * sin(_t * 1.1 + f * 1.3 + i)
		for j in 3:
			sk.set_bone_pose_rotation(1 + f * 3 + j, Quaternion(Vector3.RIGHT, c * [0.55, 1.15, 0.95][j] - (0.22 * (1.0 - smoothstep(0.0, 0.8, curl)) if j == 0 else 0.0)))
	sk.set_bone_pose_rotation(13, Quaternion(Vector3(0.2, 0.9, -0.4).normalized(), -curl * 0.5))
	sk.set_bone_pose_rotation(14, Quaternion(Vector3(0.2, 0.9, -0.4).normalized(), -curl * 0.6))


static func _bend(a: int, w0: Vector3) -> Vector3:      # which way the elbow points at rest
	var sh := _bone(a)
	var d := (w0 - sh).normalized()
	var e := _bone(a + 1) - sh
	return (e - d * e.dot(d)).normalized()


static func _way(along: Vector3, side: Vector3) -> Basis:
	var y := along.normalized()
	var x := (side - y * side.dot(y)).normalized()
	return Basis(x, y, x.cross(y))


# ------------------------------------------------------------------ what it is made of

static func _part(n: String) -> Mesh:
	return load(PARTS % n)


func _hide(size: float, way: Vector3, from_: float, to: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/hatch_skin.gdshader")
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("dark_way", way)
	m.set_shader_parameter("dark_from", from_ if from_ < to else from_)
	m.set_shader_parameter("dark_to", to)
	_mats.append(m)
	return m


func _mesh(to: Node3D, mesh: Mesh, mat: Material, at := Transform3D()) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = at
	mi.visibility_range_end = 220.0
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
	mi.custom_aabb = mesh.get_aabb().grow(mesh.get_aabb().size.length() * 0.7)


## A cord drawn along a curve through three points (art/shaders/mother_cord.gdshader).
func _rope() -> ShaderMaterial:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in 6:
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
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/mother_cord.gdshader")
	m.set_shader_parameter("wood", Color(0.46, 0.40, 0.47))
	m.set_shader_parameter("sap_color", Color(0.50, 0.68, 1.0))
	m.set_shader_parameter("thick", 0.34)
	var node := _mesh(_root, st.commit(), m)
	node.custom_aabb = AABB(Vector3(-26, -2, -26), Vector3(52, 42, 52))
	return m
