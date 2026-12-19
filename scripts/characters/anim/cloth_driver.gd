class_name ClothDriver
extends Node
## Makes clothes flow: coat tails, robes, skirts, hair and the class cloak.
##
## A cheap world-space spring per character stands in for cloth physics. The
## hem lags behind the body's motion (it trails when you run, swings past when
## you stop, lifts when you fall), leans with the global wind and ripples with
## speed. The shader (cloth_flow.gdshaderinc) bends each garment by that
## offset, weighted by how far down the garment a vertex hangs, and pushes the
## cloth out of capsules around the legs so knees and shins never poke through.
##
## Runs after PoseDriver (60) and Equipment (65), before PeopleSkeleton (70),
## so it reads the final leg pose of this frame.

const SPRING_W := 5.5          # natural frequency, rad/s
const SPRING_Z := 0.32         # damping ratio: a little overshoot
const LAG := 0.055             # hem offset (m) per m/s of body speed
const MAX_OFFSET := 0.7
const COLLIDE_RANGE := 30.0    # leg collision only near the camera

var look: CharacterLook
var _off := Vector3.ZERO
var _vel := Vector3.ZERO
var _prev_pos := Vector3.ZERO
var _body_vel := Vector3.ZERO
var _has_prev := false
var _gust := 0.0
var _acc_dt := 0.0


func _ready() -> void:
	process_priority = 68
	look = get_parent() as CharacterLook
	_gust = randf() * TAU


func _process(delta: float) -> void:
	if look == null or not look.is_visible_in_tree():
		return
	_acc_dt += delta
	if not look.anim_frame:
		return
	var dt := minf(_acc_dt, 0.1)
	_acc_dt = 0.0
	if dt <= 0.0:
		return

	# Body velocity from where the look actually is (covers mounts, knockback,
	# ragdoll slides and NPCs moved by tween alike).
	var pos := look.global_position
	if _has_prev:
		var v := (pos - _prev_pos) / dt
		if v.length() > 40.0:      # teleport: don't fling the cloak
			v = Vector3.ZERO
		_body_vel = _body_vel.lerp(v, clampf(dt * 12.0, 0.0, 1.0))
	_prev_pos = pos
	_has_prev = true

	var wind_dir := Vector3(1, 0, 0)
	var wind := 0.6
	var pm: Node = PlantMotion._me
	if pm and is_instance_valid(pm):
		wind = float(pm.wind)
		var a := float(pm.wind_angle)
		wind_dir = Vector3(cos(a), 0.0, sin(a))

	var target := -_body_vel * LAG
	target.y = clampf(-_body_vel.y * 0.04, 0.0, 0.3)
	if target.length() > MAX_OFFSET:
		target = target.normalized() * MAX_OFFSET

	# Semi-implicit spring, substepped so slow frames stay stable.
	var steps := int(ceil(dt / (1.0 / 60.0)))
	var h := dt / steps
	for i in steps:
		var acc := (target - _off) * SPRING_W * SPRING_W - _vel * 2.0 * SPRING_Z * SPRING_W
		_vel += acc * h
		_off += _vel * h
	if _off.length() > MAX_OFFSET:
		_off = _off.normalized() * MAX_OFFSET

	var speed := Vector2(_body_vel.x, _body_vel.z).length()
	var flutter := clampf(0.25 + speed * 0.12 + wind * 0.35 + _vel.length() * 0.3, 0.0, 1.6)
	_gust += dt * 0.37
	var swing := Vector4(_off.x, _off.y, _off.z, flutter)
	var wind_v := Vector4(wind_dir.x, _gust, wind_dir.z, wind)

	var collide := _near_camera()
	var legs: Array[Vector4] = []
	for b in ["thigh_l", "knee_l", "ankle_l", "thigh_r", "knee_r", "ankle_r"]:
		var n: Node3D = look._bones.get(b)
		if n and collide:
			var p := n.global_position
			legs.append(Vector4(p.x, p.y, p.z, 1.0))
		else:
			legs.append(Vector4.ZERO)

	for i in range(look._hanging.size() - 1, -1, -1):
		var g: GeometryInstance3D = look._hanging[i]
		if is_instance_valid(g):
			_apply(g, swing, wind_v, legs)
	if look._cloak and is_instance_valid(look._cloak):
		var sheet := look._cloak.get_node_or_null("Sheet") as GeometryInstance3D
		if sheet:
			_apply(sheet, swing, wind_v, legs)


func _apply(g: GeometryInstance3D, swing: Vector4, wind_v: Vector4, legs: Array[Vector4]) -> void:
	g.set_instance_shader_parameter("cloth_swing", swing)
	g.set_instance_shader_parameter("cloth_wind", wind_v)
	g.set_instance_shader_parameter("cloth_hip_l", legs[0])
	g.set_instance_shader_parameter("cloth_knee_l", legs[1])
	g.set_instance_shader_parameter("cloth_ankle_l", legs[2])
	g.set_instance_shader_parameter("cloth_hip_r", legs[3])
	g.set_instance_shader_parameter("cloth_knee_r", legs[4])
	g.set_instance_shader_parameter("cloth_ankle_r", legs[5])


func _near_camera() -> bool:
	var vp := look.get_viewport()
	var cam := vp.get_camera_3d() if vp else null
	if cam == null:
		return true
	return cam.global_position.distance_squared_to(look.global_position) < COLLIDE_RANGE * COLLIDE_RANGE
