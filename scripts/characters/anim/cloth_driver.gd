extends Node
## Makes clothes flow: coat tails, robes, skirts, hair and the class cloak.
##
## Two springs per character stand in for cloth physics. The first leans the
## cloth against the body's motion (it trails when you run, swings past when you
## stop, lifts when you fall) and with the wind; the second, the hem, lags the
## first. Both are turned into a lean away from the garment's own "down", so
## cloth hangs to the ground however the body is tipped. The shader
## (cloth_flow.gdshaderinc) bends each garment with them, lays it over the legs
## and keeps it out of the body, the ground and weapons on the back.
##
## Runs after PoseDriver (60) and Equipment (65), before PeopleSkeleton (70),
## so it reads this frame's final pose, and only on frames the body is posed
## (CharacterLook.anim_frame). Far people only swing; farther ones hang still.

const PlantMotion := preload("res://scripts/plants/plant_motion.gd")

const LEAN_W := 7.0            # springs: natural frequency, rad/s
const LEAN_Z := 0.34           # damping ratio: a little overshoot
const HEM_W := 9.0
const HEM_Z := 0.30
const DRAG := 0.072            # sideways pull per m/s, in units of the cloth's weight
const WIND := 0.15             # the same, for a fresh breeze
const BREEZE := 3.0            # metres a second, a fresh breeze (riders' nets)
const MOST := 1.1              # lean never beyond about 48 degrees
const AFLOAT := 2.6            # the same for somebody lying in the water
const COLLIDE2 := 22.0 * 22.0  # legs, ground and weapons: nearer than this
const SWING2 := 45.0 * 45.0    # swinging: nearer than this

const SWAY := &"cloth_sway"
const HEM := &"cloth_hem"
const BODY := &"cloth_body"
const HIP_L := &"cloth_hip_l"
const KNEE_L := &"cloth_knee_l"
const ANKLE_L := &"cloth_ankle_l"
const HIP_R := &"cloth_hip_r"
const KNEE_R := &"cloth_knee_r"
const ANKLE_R := &"cloth_ankle_r"
const STRAP_A := &"cloth_strap_a"
const STRAP_B := &"cloth_strap_b"

var look: CharacterLook
var lying := 0.0               # somebody on the ground: how far clothes have settled over the body (PoseDriver)
var ground := Plane(Vector3.UP, 0.0)      # the ground they lie on (world)
var seat_y := 0.0              # on a bench: the height of its seat (world), so coat tails and cloaks lie on it
var seat_back := 0.0           # and how far behind the hips its back is; 0 = not on one
var lean := Vector3.ZERO       # the springs, world space: cloth hangs along DOWN + lean
var hem := Vector3.ZERO
var _lean_v := Vector3.ZERO
var _hem_v := Vector3.ZERO
var _prev := Vector3.ZERO
var _vel := Vector3.ZERO
var _prev_fwd := Vector3.FORWARD
var _spin := 0.0
var _fresh := true
var _t := 0.0
var _acc := 0.0
var ride: RideCloth            # in the saddle: skirt and cape as nets that lie on the mount
var _far := false             # more than 8 m from the camera
var _state := -1               # 0 still, 1 swinging, 2 swinging and kept clear
var _strap_for := 0            # the weapon _strap_* were measured from
var _strap_a := Vector3.ZERO   # chest space
var _strap_b := Vector3.ZERO
var _strap_w := 0.0
var _strap_on := false
var _strap_hip := false        # the weapon hangs at the hip (a sword over a long coat)


func _ready() -> void:
	process_priority = 68
	look = get_parent() as CharacterLook
	_t = randf() * 60.0
	look.rebuilt.connect(func() -> void: _state = -1)


func _process(delta: float) -> void:
	_acc += delta
	if look == null or not look.anim_frame or look._offscreen:
		return
	# Sixty times a second will do, except for legs striding right in front of you.
	if _acc < 0.0155 and look._is_local != 1 and (look._speed < 0.5 or _far):
		return
	var dt := minf(_acc, 0.15)
	_acc = 0.0
	if dt <= 0.0 or not look._built or not look.is_visible_in_tree():
		return
	var near := _nearness()
	if near == 0:
		if _state != 0:
			_rest()
		return
	step(dt)
	_ride(dt)
	apply(2 if ride else near)


## Forget the motion so far (the springs settle at once).
func settle() -> void:
	lean = Vector3.ZERO
	hem = Vector3.ZERO
	_lean_v = Vector3.ZERO
	_hem_v = Vector3.ZERO
	_vel = Vector3.ZERO
	_spin = 0.0
	_fresh = true
	if ride:
		ride._at = Vector3.INF


## Riders' clothes lie on the mount (RideCloth), from the moment they sit until they are well out of the saddle.
func _ride(dt: float) -> void:
	var rig: MountRig = look.steed if is_instance_valid(look.steed) else null
	var on := rig != null and look.astride()
	if ride and (rig == null or not ride.fits(rig) or (not on and ride.weight <= 0.0)):
		ride.leave()
		ride = null
	if ride == null and on:
		ride = RideCloth.new(look, rig)
		if ride.slot < 0:              # more riders than there are blocks: theirs only swing
			ride = null
	if ride:
		var pm := PlantMotion._me
		var blow := 0.5
		var angle := 0.32
		if pm and is_instance_valid(pm):
			blow = pm.wind
			angle = pm.wind_angle
		angle += 0.35 * sin(_t * 0.47)
		var gust := 0.7 + 0.35 * sin(_t * 0.83) + 0.25 * sin(_t * 2.1 + 1.0)
		ride.frame(dt, on, Vector3(cos(angle), 0.06, sin(angle)) * BREEZE * blow * gust)


## Moves the springs on by dt seconds.
func step(dt: float) -> void:
	_t += dt
	var hips: Node3D = look._bones["hips"]
	var rig := hips.get_parent() as Node3D
	var world := look.global_transform * rig.transform * hips.transform
	var at := world.origin
	var fwd := world.basis.z
	if _fresh:
		_fresh = false
		_prev = at
		_prev_fwd = fwd
	# From where the hips really are: mounts, knockback, lunges and people
	# moved by code all count.
	var v := (at - _prev) / dt
	var turn := _prev_fwd.cross(fwd).dot(world.basis.y) / dt
	_prev = at
	_prev_fwd = fwd
	if v.length_squared() > 1600.0:      # a teleport doesn't fling the cloak
		v = Vector3.ZERO
		_vel = v
	var f := 1.0 - exp(-14.0 * dt)
	_vel = _vel.lerp(v, f)
	_spin = lerpf(_spin, clampf(turn, -14.0, 14.0), f)

	var blow := 0.5
	var angle := 0.32
	var pm := PlantMotion._me
	if pm and is_instance_valid(pm):
		blow = pm.wind
		angle = pm.wind_angle
	var gust := 0.7 + 0.35 * sin(_t * 0.83) + 0.25 * sin(_t * 2.1 + 1.0)
	angle += 0.35 * sin(_t * 0.47)
	var w := WIND * blow * gust
	var goal := Vector3(-_vel.x * DRAG + cos(angle) * w, clampf(-_vel.y * 0.07, -0.1, 0.75), -_vel.z * DRAG + sin(angle) * w)
	# Lying in the water, cloth is carried by it: it trails along the body and only sags a little.
	var most := MOST
	var who := look.get_parent()
	if who is Adventurer and who.swimming:
		var feet := -world.basis.y.normalized()
		feet.y = 0.0
		var flat := feet.length()
		most = lerpf(MOST, AFLOAT, flat)
		goal = goal * (1.0 - 0.6 * flat) + feet * AFLOAT * flat
	elif lying > 0.0:          # on the ground it lies along the body
		var feet := -world.basis.y.normalized()
		most = lerpf(MOST, AFLOAT, lying)
		goal = goal * (1.0 - lying) + feet * AFLOAT * lying
	if goal.length_squared() > most * most:
		goal = goal.normalized() * most

	var n := ceili(dt * 60.0)
	var h := dt / n
	for i in n:
		_lean_v += ((goal - lean) * LEAN_W - _lean_v * 2.0 * LEAN_Z) * LEAN_W * h
		lean += _lean_v * h
		_hem_v += ((lean * 1.12 - hem) * HEM_W - _hem_v * 2.0 * HEM_Z) * HEM_W * h
		hem += _hem_v * h
	lean = lean.limit_length(most * 1.2)
	hem = hem.limit_length(most * 1.35)


## Gives every hanging garment its numbers for this frame.
func apply(near: int) -> void:
	var bones := look._bones
	var hips: Node3D = bones["hips"]
	var rig := (hips.get_parent() as Node3D).transform
	var frame := look.global_transform.basis.orthonormalized() * rig.basis      # skeleton to world
	var T := hips.transform
	var floor_y := look.global_position.y
	var blow := 0.5
	if PlantMotion._me and is_instance_valid(PlantMotion._me):
		blow = PlantMotion._me.wind
	var ripple := clampf(0.22 + _vel.length() * 0.07 + blow * 0.22 + _hem_v.length() * 0.10, 0.0, 1.5)
	var opened := clampf(absf(_spin) * 0.045, 0.0, 0.5) + clampf(-_vel.y * 0.035, 0.0, 0.3)
	var up := T.basis.y
	if lying > 0.0:
		ripple *= 1.0 - lying
		opened *= 1.0 - lying

	var clear := near == 2
	var hl := Vector3.ZERO
	var kl := hl
	var al := hl
	var hr := hl
	var kr := hl
	var ar := hl
	if clear:
		var A: Transform3D = T * (bones["thigh_l"] as Node3D).transform
		var B: Transform3D = A * (bones["knee_l"] as Node3D).transform
		hl = A.origin
		kl = B.origin
		al = B * (bones["ankle_l"] as Node3D).position
		A = T * (bones["thigh_r"] as Node3D).transform
		B = A * (bones["knee_r"] as Node3D).transform
		hr = A.origin
		kr = B.origin
		ar = B * (bones["ankle_r"] as Node3D).position
		_find_strap()
	var astride := ride.number() if ride else 0.0
	var on := 1.0 if clear else 0.0
	var C := T * (bones["spine"] as Node3D).transform * (bones["chest"] as Node3D).transform
	var S := T if _strap_hip else C   # the strap's bone, in skeleton space

	# Clothes on the skeleton; hair and hoods on the head.
	var s := _hang(frame, lean, up)
	var e := _hang(frame, hem, up)
	var head_s := Vector3.ZERO
	var head_e := Vector3.ZERO
	var headed := false
	for i in range(look._hanging.size() - 1, -1, -1):
		var g := look._hanging[i]
		if not is_instance_valid(g):
			look._hanging.remove_at(i)
			continue
		if not g.is_visible_in_tree():
			continue
		if (g as MeshInstance3D).skeleton.is_empty():
			if not headed:
				headed = true
				var H := C * (bones["neck"] as Node3D).transform * (bones["head"] as Node3D).transform
				head_s = _hang(frame * H.basis, lean, Vector3.UP) * 0.8
				head_e = _hang(frame * H.basis, hem, Vector3.UP) * 0.8
				head_s.z = maxf(head_s.z, -0.12)      # not through the face and neck
				head_e.z = maxf(head_e.z, -0.12)
			g.set_instance_shader_parameter(SWAY, Vector4(head_s.x, head_s.y, head_s.z, ripple))
			g.set_instance_shader_parameter(HEM, Vector4(head_e.x, head_e.y, head_e.z, 0.0))
			continue
		g.set_instance_shader_parameter(SWAY, Vector4(s.x, s.y, s.z, ripple))
		g.set_instance_shader_parameter(HEM, Vector4(e.x, e.y, e.z, opened))
		if clear:
			_keep_clear(g, up, floor_y, hl, kl, al, hr, kr, ar, astride)
			if _strap_w > 0.0:
				_under_strap(g, S * _strap_a, S * _strap_b)
			elif _strap_on:
				g.set_instance_shader_parameter(STRAP_A, Vector4.ZERO)
		elif _state != near:
			g.set_instance_shader_parameter(HIP_L, Vector4.ZERO)

	# The class cloak, on the chest.
	var cloak := look._cloak
	if cloak and is_instance_valid(cloak) and cloak.visible:
		var g := cloak.get_child(0) as GeometryInstance3D
		s = _hang(frame * C.basis, lean, Vector3.UP)
		e = _hang(frame * C.basis, hem, Vector3.UP)
		if look.vault and ride == null:      # bent far over the animal: it lies on the back, not through it
			s.z = maxf(s.z, 0.04)
			e.z = maxf(e.z, 0.06)
		g.set_instance_shader_parameter(SWAY, Vector4(s.x, s.y, s.z, ripple))
		g.set_instance_shader_parameter(HEM, Vector4(e.x, e.y, e.z, opened * 0.6))
		if clear:
			var I := C.affine_inverse()
			var ckl := I * kl
			var ckr := I * kr
			if look.vault:      # a knee drawn up in front would drag the cloak through the chest (cloth_flow's "tuck")
				ckl.y = minf(ckl.y, (I * hl).y - 0.08)
				ckr.y = minf(ckr.y, (I * hr).y - 0.08)
			_keep_clear(g, Vector3.UP, floor_y, I * hl, ckl, I * al, I * hr, ckr, I * ar, astride)
			if _strap_w > 0.0:
				_under_strap(g, I * S * _strap_a, I * S * _strap_b)
			elif _strap_on:
				g.set_instance_shader_parameter(STRAP_A, Vector4.ZERO)
		elif _state != near:
			g.set_instance_shader_parameter(HIP_L, Vector4.ZERO)
	_strap_on = clear and _strap_w > 0.0
	_state = near


func _keep_clear(g: GeometryInstance3D, up: Vector3, floor_y: float, hl: Vector3, kl: Vector3, al: Vector3,
		hr: Vector3, kr: Vector3, ar: Vector3, astride: float) -> void:
	g.set_instance_shader_parameter(BODY, Vector4(up.x, up.y, up.z, floor_y if astride <= 0.0 else -1000.0))
	g.set_instance_shader_parameter(HIP_L, Vector4(hl.x, hl.y, hl.z, 1.0))
	g.set_instance_shader_parameter(KNEE_L, Vector4(kl.x, kl.y, kl.z, seat_back))
	g.set_instance_shader_parameter(ANKLE_L, Vector4(al.x, al.y, al.z, 0.0))
	g.set_instance_shader_parameter(HIP_R, Vector4(hr.x, hr.y, hr.z, astride))
	g.set_instance_shader_parameter(KNEE_R, Vector4(kr.x, kr.y, kr.z, seat_y))
	g.set_instance_shader_parameter(ANKLE_R, Vector4(ar.x, ar.y, ar.z, 0.0))
	if lying > 0.0:
		g.set_instance_shader_parameter(BODY, Vector4(up.x, up.y, up.z, ground.d))
		g.set_instance_shader_parameter(KNEE_L, Vector4(kl.x, kl.y, kl.z, -lying))
		g.set_instance_shader_parameter(ANKLE_L, Vector4(al.x, al.y, al.z, ground.normal.x))
		g.set_instance_shader_parameter(ANKLE_R, Vector4(ar.x, ar.y, ar.z, ground.normal.z))


func _under_strap(g: GeometryInstance3D, a: Vector3, b: Vector3) -> void:
	g.set_instance_shader_parameter(STRAP_A, Vector4(a.x, a.y, a.z, _strap_w))
	# A negative gap tells the shader the weapon is at the hip: the cloth
	# goes in toward the body under it, not toward the back.
	g.set_instance_shader_parameter(STRAP_B, Vector4(b.x, b.y, b.z, -0.03 if _strap_hip else 0.035))


## A world-space lean as an offset per metre of cloth, in a garment's space
## (`frame` takes that space to the world), away from hanging along -up.
## Tipped far over (a roll, a fall), the cloth wraps instead of turning inside out.
static func _hang(frame: Basis, q: Vector3, up: Vector3) -> Vector3:
	var down := frame.transposed() * Vector3(q.x, q.y - 1.0, q.z)
	var along := -down.dot(up)
	if along < 0.45:
		down += -up * (0.45 - along)
	return down.normalized() + up


## The weapon across the back, if any, as a line in chest space; else a
## sheathed weapon at the hip, as a line in hip space.
func _find_strap() -> void:
	var eq := look.get_parent().get_node_or_null("Equipment")
	var found: Node3D = null
	var at_hip := false
	if eq and eq.has_method("get_weapon_node"):
		var chest: Node3D = look._bones["chest"]
		var hips: Node3D = look._bones["hips"]
		for bone: Node3D in [chest, hips]:
			for slot in ["main_hand", "off_hand"]:
				var m: Node3D = eq.get_weapon_node(slot)
				if found == null and m and m.get_parent() == bone:
					found = m
					at_hip = bone == hips
	if at_hip and look.full_skirt():
		found = null       # it lies on top: nothing to press in
	var id := found.get_instance_id() if found else 0
	if id == _strap_for:
		return
	_strap_for = id
	_strap_w = 0.0
	_strap_hip = at_hip
	if found == null:
		return
	var box := AABB()
	var any := false
	for mi: MeshInstance3D in found.find_children("*", "MeshInstance3D", true, false):
		var X := mi.transform
		var p := mi.get_parent() as Node3D
		while p != found and p != null:
			X = p.transform * X
			p = p.get_parent() as Node3D
		var b := X * mi.get_aabb()
		box = box.merge(b) if any else b
		any = true
	if not any:
		return
	# Along the longest side, as wide as the side that lies flat on the back.
	var B := found.transform.basis
	var axis := box.size.max_axis_index()
	var half := Vector3.ZERO
	half[axis] = box.size[axis] * 0.5
	var mid := found.transform * box.get_center()
	_strap_a = mid - B * half
	_strap_b = mid + B * half
	var wide := 0.0
	var deep := 0.0
	for i in 3:
		if i != axis:
			wide += absf((B * Vector3(float(i == 0), float(i == 1), float(i == 2))).x) * box.size[i] * 0.5
			deep += absf(B[i].z) * box.size[i] * 0.5
	_strap_w = clampf(wide * 0.6, 0.03, 0.3)
	if _strap_hip:
		# Hilt, guard and scabbard: about a hand wide, lying against the thigh.
		_strap_w = 0.05
		return
	# The line the cloth must stay under is the side toward the body.
	_strap_a.z -= minf(deep, 0.05)
	_strap_b.z -= minf(deep, 0.05)


## A worker may still be at the cloth when its wearer goes.
func _exit_tree() -> void:
	if ride:
		ride.settle()


func _rest() -> void:
	if ride:
		ride.leave()
		ride = null
	settle()
	for g in look._hanging:
		if is_instance_valid(g):
			g.set_instance_shader_parameter(SWAY, Vector4.ZERO)
			g.set_instance_shader_parameter(HEM, Vector4.ZERO)
			g.set_instance_shader_parameter(HIP_L, Vector4.ZERO)
	if look._cloak and is_instance_valid(look._cloak):
		var g := look._cloak.get_child(0) as GeometryInstance3D
		g.set_instance_shader_parameter(SWAY, Vector4.ZERO)
		g.set_instance_shader_parameter(HEM, Vector4.ZERO)
		g.set_instance_shader_parameter(HIP_L, Vector4.ZERO)
	_state = 0


func _nearness() -> int:
	var cam := look.get_viewport().get_camera_3d()
	if cam == null:
		return 2
	var d2 := cam.global_position.distance_squared_to(look.global_position)
	_far = d2 > 64.0
	return 2 if d2 < COLLIDE2 else (1 if d2 < SWING2 else 0)
