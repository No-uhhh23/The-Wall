class_name MountRig
extends Node3D
## The body of a mount, built and animated in code (no imported models, like
## the characters and the monsters). The look's "model" is one sculpted skin made
## by tools/sculpt/steeds.py, coat, eyes, saddle and all, on a skeleton whose
## bones follow pivots; mount_gait.gd walks it (feet stay where they are planted),
## mount_sprawl.gd if its legs stick out sideways.
##
## Kinds: kirin, wolf, lizard, ram, and ray, which has no legs and swims instead
## (mount_ray.gd). Kind "beast" is a monster's own body with a saddle on
## (mount_beast.gd): griffin, drake and the hidden mounts. MountCatalog's "look"
## picks the kind.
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
var middle := 0.0                  # how far behind the saddle the trunk's middle is, metres
var saddle_point := Vector3.ZERO   # in rig space, before scale

var look: Dictionary
var kind := "kirin"
var P: Dictionary   # proportions, after overrides
var size := 1.0

const HOOVED := ["kirin", "ram"]

var _p := {}         # pivot name -> Node3D
var _gait: RefCounted       # sculpted animals only
var _sprawl: RefCounted     # the same for legs that stick out sideways
var _skel: Skeleton3D
var _bones: Array = []      # the pivot each bone follows
var _hair_mat: ShaderMaterial
var _rest := {}      # pivot name -> Vector3 rest rotation
var _ray: Node3D             # kind "ray": the whole body
var _reins: MeshInstance3D   # MountReins
var _beast: Node3D           # kind "beast": the same
var hooved := false
var pace := 0.0          # strides a second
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

## How far round the head goes for something it smells.
const SCENT_TURN := 0.95


func setup(p_look: Dictionary) -> void:
	_lighten.call_deferred()
	look = p_look
	kind = look.get("kind", "kirin")
	P = {}
	for k in look.get("plan", {}):
		P[k] = look.plan[k]
	size = float(look.get("size", 1.0))
	_rng.seed = hash(String(look.get("id", kind)))
	if kind == "ray":
		_ray = preload("res://scripts/mounts/mount_ray.gd").new()
		add_child(_ray)
		_ray.setup()
		saddle_point = Vector3(0, _ray.HOVER + 0.44, 0)
		_add_reins(_ray.REINS, _ray.holds(), func(k: String) -> Vector3: return _ray.rest[k], size)
		seat_y = (saddle_point.y + 0.06) * size
		half_size = Vector3(0.75, 0.68, 1.2) * size
		scale = Vector3.ONE * size
		return
	hooved = kind in HOOVED or look.get("hooved", false)
	if kind == "beast":
		_beast = preload("res://scripts/mounts/mount_beast.gd").new()
		add_child(_beast)
		_beast.setup(look, _saddlery())
		if _beast.reins:
			var rest: Dictionary = _beast.rig.sculpt.rest
			_add_reins(_beast.reins, _beast.rig.pivots, func(k: String) -> Vector3: return rest[k], size)
		saddle_point = Vector3(0, _beast.seat_at.y, 0)
		middle = _beast.position.z * size
		for k: String in ["tail0", "tail1", "tail2"]:
			if _beast.rig.pivots.has(k):
				_tail.append(_beast.rig.pivots[k])
		seat_y = saddle_point.y * size
		var trunk: Vector3 = _beast.rig.shape.body
		half_size = Vector3(trunk.x * 1.15, saddle_point.y * 0.5, trunk.z * 1.05) * size
		scale = Vector3.ONE * size
		return
	_build()
	MeshMerge.merge_children(self)
	scale = Vector3.ONE * size


## What the saddle of a beaten beast is made of.
func _saddlery() -> Dictionary:
	var c: Dictionary = look.get("colors", {})
	var saddle: Color = c.get("saddle", Color(0.36, 0.21, 0.12))
	return {
		"cloth": _stuff(c.get("cloth", Color(0.5, 0.15, 0.12))), "leather": _stuff(saddle), "edge": _stuff(saddle),
		"metal": _stuff(c.get("metal", Color(0.66, 0.68, 0.72))), "trim": _stuff(Color(0.62, 0.46, 0.20)),
		"thread": _stuff(Color(0.74, 0.64, 0.46))}


## The mesh says what each part is made of (tools/bake_tack.gd); this gives it its colour.
func _stuff(c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = MobBody.HIDE
	m.set_shader_parameter("base_color", c)
	m.set_shader_parameter("sheen", Color(0, 0, 0, 1.1))      # dyed deep: without it every dark colour comes up grey
	m.set_shader_parameter("rim_strength", 0.25)
	m.set_shader_parameter("shadow_fill", 0.34)
	m.set_shader_parameter("specular_strength", 0.5)
	m.set_shader_parameter("fineness", 1.2 * size)
	return m


## In the middle of a run from this moment on, not starting one.
func at_speed(speed: float) -> void:
	move_speed = speed
	_speed = speed
	_gallop = clampf((speed - walk_speed * 0.9) / maxf(gallop_speed - walk_speed, 0.5), 0.0, 1.0)


## Pops the animal into view (a whistle).
func spawn_in() -> void:
	_spawn = 0.0


# ================================================================ materials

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


## A skin from tools/sculpt on a skeleton. Each bone simply follows a pivot.
func _build() -> void:
	var mesh: ArrayMesh = load(String(look.model))
	var shape: Dictionary = mesh.get_meta("shape")
	P.merge(shape.get("plan", {}), true)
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
	_dress_steed(mi, mesh, shape)


## A mount with its paint and its tack in the mesh only needs its two materials.
func _dress_steed(mi: MeshInstance3D, mesh: ArrayMesh, shape: Dictionary) -> void:
	for i in mesh.get_surface_count():
		var hair := mesh.surface_get_name(i) == "hair"
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/steed_hair.gdshader") if hair else MobBody.HIDE
		m.set_shader_parameter("base_color", MobBody.BRIGHT * (Color.WHITE if hair else look.get("tint", Color.WHITE) as Color))
		m.set_shader_parameter("rim_strength", 0.3)
		m.set_shader_parameter("shadow_fill", 0.34)
		m.set_shader_parameter("specular_strength", 0.5)
		m.set_shader_parameter("paint_strength", 0.12)
		if hair:
			m.set_shader_parameter("rim_strength", 0.1)
			m.set_shader_parameter("glow", float(look.get("mane_glow", 0.0)))
			_hair_mat = m
		else:
			if look.has("sheen"):      # a black coat stays black
				m.set_shader_parameter("sheen", look.sheen)
			m.set_shader_parameter("sleek", float(look.get("sleek", 0.0)))
			m.set_shader_parameter("fineness", 1.35)      # seen from the saddle, closer than any monster
			m.next_pass = ArtStyle.outline(1.2)
		mi.set_surface_override_material(i, m)
	saddle_point = Vector3(shape.seat[0], shape.seat[1], shape.seat[2])
	seat_y = saddle_point.y * size
	half_size = Vector3(P.W * 1.1, P.H * 0.5, P.L * 0.7) * size
	if shape.has("reins"):
		var home := {}
		for e: Array in mesh.get_meta("pivots"):
			home[e[0]] = Vector3(e[2][0], e[2][1], e[2][2])
		_add_reins(shape.reins, _p, func(k: String) -> Vector3: return home[k], size)
	if shape.get("sprawl", false):
		_sprawl = preload("res://scripts/mounts/mount_sprawl.gd").new()
		_sprawl.setup(_p, _p.body)
	else:
		_gait = preload("res://scripts/mounts/mount_gait.gd").new()
		_gait.setup(_p, _p.body)
	for k: String in ["tail0", "tail1", "tail2"]:
		if _p.has(k):
			_tail.append(_p[k])
	_home = (_p.body as Node3D).position
	_follow_bones()


func _follow_bones() -> void:
	var inv: Transform3D = (_p.root as Node3D).global_transform.affine_inverse()
	for i in _bones.size():
		_skel.set_bone_pose(i, inv * (_bones[i] as Node3D).global_transform)


# ================================================================ animation

## An animal nobody rides, out of the picture or far off, moves in fewer steps.
var _saved := 0.0
var _skip := 0


func _far_off() -> bool:
	if move_speed > 0.05 or fly > 0.0 or airborne or _pat > 0.0 or _spawn < 1.0:
		return false
	var cam := get_viewport().get_camera_3d()
	return cam != null and (cam.global_position.distance_squared_to(global_position) > 1600.0
			or not cam.is_position_in_frustum(global_position + Vector3.UP) and cam.global_position.distance_squared_to(global_position) > 64.0)


## Somebody's weight comes on it or leaves it: metres a second down (-), and radians a second over to its left (+).
var _home := Vector3.ZERO         # the trunk's pivot at rest, in the rig
var _feet: Array[Vector3] = []
var _tail: Array = []             # the pivots at its root
var _dip := Vector2.ZERO
var _dip_v := Vector2.ZERO


func give(down: float, over: float) -> void:
	_dip_v += Vector2(down, over)


## It gives under them and stands up straight again.
func _settle(delta: float) -> void:
	if _dip == Vector2.ZERO and _dip_v == Vector2.ZERO:
		return
	_dip_v += (-_dip * 130.0 - _dip_v * 15.0) * delta
	_dip += _dip_v * delta
	if _dip.length() < 0.0003 and _dip_v.length() < 0.003:
		_dip = Vector2.ZERO
		_dip_v = Vector2.ZERO


func _process(delta: float) -> void:
	_saved += delta
	_skip -= 1
	if _skip > 0 and _far_off():
		return
	_skip = 3
	delta = _saved
	_saved = 0.0
	delta = minf(delta, 0.05)
	_t += delta
	_settle(delta)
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
		_ray.rotation.z += _dip.y
		_reins.follow(delta)
		return
	if _beast:
		_drive_beast(delta)
		if _reins:
			_reins.follow(delta)
		return
	_speed = lerpf(_speed, move_speed, 1.0 - exp(-8.0 * delta))
	var g_goal := clampf((_speed - walk_speed * 0.9) / maxf(gallop_speed - walk_speed, 0.5), 0.0, 1.0)
	_gallop = lerpf(_gallop, g_goal, 1.0 - exp(-4.0 * delta))
	var L: float = P.L
	_trot = smoothstep(2.5, 5.0, _speed) if _gait else 0.0
	# Longer strides as it speeds up, not legs that whirl.
	var stride := L * 1.25 * size * lerpf(lerpf(1.0, clampf(_speed * 0.31, 1.2, 2.3), _trot), 2.1 if _gait == null else clampf(_speed * 0.25, 2.4, 5.0), _gallop)
	if _sprawl:
		stride = _sprawl.stride(_speed, _gallop) * size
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
	# The back is lowest while legs carry it and highest between two landings: twice a stride at a
	# trot, once at a gallop, when the forehand rises over the hind legs and falls onto the fore legs.
	pace = lerpf(pace, _speed / maxf(stride, 0.1), 1.0 - exp(-6.0 * delta))
	var quiet := clampf(2.7 / maxf(pace, 0.1), 0.45, 1.0)      # the faster the legs, the flatter it goes
	var rock := sin(_phase * TAU) * 0.085 * _gallop * moving * ground * quiet
	var trots := _trot * (1.0 - _gallop)
	var bob := ((0.5 - 0.5 * cos((_phase - 0.45) * TAU * 2.0)) * lerpf(0.018, 0.045, trots) * (1.0 - _gallop) \
			+ (0.5 + 0.5 * cos((_phase - 0.98) * TAU)) * 0.095 * _gallop) * moving * ground * quiet
	var pitch_goal := clampf(vert_speed * 0.05, -0.45, 0.4) * fw
	_pitch = lerpf(_pitch, pitch_goal, 1.0 - exp(-3.0 * delta))
	_bank = lerpf(_bank, clampf(-turn_rate * (0.06 + 0.12 * fw), -0.45, 0.45), 1.0 - exp(-4.0 * delta))
	_pose("root", Vector3(_pitch, 0, _bank))
	var body: Node3D = _p.body
	body.position.y = float(P.H - P.D) + bob - 0.03 * _gallop * moving + fw * 0.0
	body.rotation = Vector3(rock, 0, sin(_phase * TAU) * 0.025 * (1.0 - _gallop) * moving)
	if _sprawl:      # low and swinging at a walk; at a run the whole back arches and stretches
		body.position.y += (0.09 * sin(_phase * TAU - 1.9) - 0.02) * _gallop * moving - bob * (1.0 - _gallop)
		body.rotation = Vector3(sin(_phase * TAU + 0.5) * 0.15 * _gallop, sin(_phase * TAU + 0.8) * 0.13 * (1.0 - _gallop), sin(_phase * TAU) * 0.03 * (1.0 - _gallop)) * moving
	body.position.y += _dip.x
	body.rotation.z += _dip.y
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

	if _sprawl:
		var swing := sin(_phase * TAU + 0.8) * (1.0 - _gallop) * moving
		_pose("neck", Vector3(-body.rotation.x * 0.8 + 0.05, -swing * 0.12 + _look_yaw * 0.6, 0))
		_pose("head", Vector3(-body.rotation.x * 0.3 + breath * 0.02, -swing * 0.08 + _look_yaw * 0.4, 0))

	# Legs.
	if _gait:
		_gait.animate(body, _phase, _trot, _gallop, kind in HOOVED, _speed, stride / size, airborne or fly > 0.35, delta)
	else:
		_sprawl.animate(body, _phase, _gallop, _speed, airborne or fly > 0.35, delta)

	# Tail.
	var sway := sin(_t * 1.4) * 0.15 + sin(_swish * PI) * 0.6 * (1.0 if int(_t * 0.5) % 2 == 0 else -1.0)
	for i in 4:
		var k := "tail%d" % i
		if not _p.has(k):
			break
		var lag := sin(_t * 1.4 - i * 0.6) * 0.06 + sin(_phase * TAU - i * 0.8) * 0.06 * moving
		_pose(k, Vector3((_gallop * 0.35 * moving * (-1.6 if kind in ["kirin", "wolf"] else 0.25) + fw * 0.4) * (1.0 if i == 0 else 0.3), (sway * (1.0 if i == 0 else 0.5) + lag) * (1.0 - fw * 0.7), 0))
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
	var on := fposmod(rig.motion.beat - fposmod(_phase, 1.0), 1.0)
	pace = lerpf(pace, on / maxf(delta, 0.001) if on < 0.5 else 0.0, 1.0 - exp(-6.0 * delta))
	_phase = fmod(_phase + on, 1000.0)
	_flap = poses._beat
	_flap_amp = poses._amp


## Where the saddle is now against where it is at rest: metres, and its tilt.
func seat_now() -> Transform3D:
	if _beast:
		return _beast.seat_now()
	var inv := global_transform.affine_inverse()
	if _ray:
		var t := inv * _ray.global_transform
		return Transform3D(t.basis.orthonormalized(), (t * (saddle_point - Vector3(0, _ray.HOVER, 0)) - saddle_point) * size)
	var body: Node3D = _p.body
	var t := inv * body.global_transform
	return Transform3D(t.basis.orthonormalized(), (t * (saddle_point - _home) - saddle_point) * size)


## The trunk in the world, metres: what RideCloth's measured backs are fixed to.
func trunk() -> Transform3D:
	var body: Node3D = _beast.rig.pivots["body"] if _beast else (_ray if _ray else _p.body)
	return body.global_transform.orthonormalized()


## The first two joints of the tail as bars in the world: [from, to, radius, radius].
func tail_bars() -> Array:
	var out := []
	if _tail.is_empty():
		return out
	for i in _tail.size() - 1:
		out.append([(_tail[i] as Node3D).global_position, (_tail[i + 1] as Node3D).global_position, 0.055 * size, 0.05 * size])
	return out


## Where its feet stand at rest: fore left and right, hind left and right, in metres from its middle.
func feet_at() -> Array[Vector3]:
	if _feet.is_empty():
		if _gait or _sprawl:
			for key: String in ["fl", "fr", "hl", "hr"]:
				var j: Vector3 = _gait.legs[key].j[4] if _gait else _sprawl.legs[key][1][2]
				_feet.append(Vector3(j.x + _home.x, 0.0, j.z + _home.z) * size)
		elif _beast and _beast.rig.motion.legs.size() == 4:
			for l: Dictionary in _beast.rig.motion.legs:
				_feet.append((Vector3(l.foot.x, 0.0, l.foot.z) + Vector3(0, 0, _beast.position.z)) * size)
		else:
			for v: Vector2 in [Vector2(-0.45, -0.9), Vector2(0.45, -0.9), Vector2(-0.45, 0.9), Vector2(0.45, 0.9)]:
				_feet.append(Vector3(v.x, 0.0, v.y) * size)
	return _feet


## The ground (MountGround) each leg asks how high its own spot is, and how steep it is.
## Uphill the legs hang more to the tail, downhill to the head: they carry the weight straight down.
func stand_on(ground: RefCounted, slope: float) -> void:
	var hang := clampf(tan(slope) * 0.45, -0.32, 0.32)
	if _gait:
		_gait.stand(ground, hang, size)
	elif _sprawl:
		_sprawl.stand(ground, size)
	elif _beast:
		_beast.rig.motion.stand(ground, hang, size)


## Where the soles are now, in the world.
func soles() -> Array[Vector3]:
	var out: Array[Vector3] = []
	if _gait or _sprawl:
		for key: String in ["fl", "fr", "hl", "hr"]:
			var n: Node3D = _gait.legs[key].p[4] if _gait else _sprawl.legs[key][0][2]
			var j: Vector3 = _gait.legs[key].j[4] if _gait else _sprawl.legs[key][1][2]
			out.append(n.global_transform * Vector3(0, -(j.y + _home.y), 0))
	elif _beast:
		for l: Dictionary in _beast.rig.motion.legs:
			if l.f != "":
				out.append((_beast.rig.pivots[l.f] as Node3D).global_transform * -(l.ankle as Vector3))
	return out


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


## Seconds-long detail: hair and bones.
func _finish(delta: float) -> void:
	_drift = _drift.lerp(Vector3(0, 0.02, 0.05 + minf(_speed * 0.011, 0.2)) * clampf(_speed, 0.0, 1.0), 1.0 - exp(-3.0 * delta))
	if _hair_mat:
		_hair_mat.set_shader_parameter("drift", _drift * (1.0 if kind == "kirin" else 0.3))   # fur is shorter than a mane
	_follow_bones()
	if _reins:
		_reins.follow(delta)


## The reins, if the sculpt says where they run (mesh meta "reins").
func _add_reins(way: Dictionary, pivots: Dictionary, rest_of: Callable, scl: float) -> void:
	_reins = preload("res://scripts/mounts/mount_reins.gd").new()
	add_child(_reins)
	_reins.setup(way, pivots, rest_of, scl)


## Who holds the reins (their look), or null.
func held_by(look: Node3D) -> void:
	if look:
		look.steed = self
	if _reins:
		_reins.held_by(look)


func _pose(key: String, rot: Vector3) -> void:
	var n: Node3D = _p.get(key)
	if n:
		n.rotation = (_rest[key] as Vector3) + rot


## Fur, mane and tack step down to their plainer shapes sooner than the engine would: at fifteen metres nobody
## counts the hairs, and a steed is one of the heaviest things on screen.
func _lighten() -> void:
	for g: GeometryInstance3D in find_children("*", "GeometryInstance3D", true, false):
		g.lod_bias = minf(g.lod_bias, 0.5)
