extends Node
## Wind, gusts, plants that give way to people, and trees that shudder when
## struck. One node under the tree root feeds the shader globals that
## art/shaders/include/plant_motion.gdshaderinc reads (project.godot,
## [shader_globals]); everything that moves does so on the graphics card.
##
##   const PlantMotion := preload("res://scripts/plants/plant_motion.gd")
##   PlantMotion.ensure(node)                       # start it (PlantField does)
##   PlantMotion.swing(body, forward, reach, heavy) # a weapon swept through here
##   PlantMotion.impact(pos, dir, power)            # an arrow, a spell, a shoulder
##
## Main thread only.

const PUSHERS := 6
const HITS := 4
const PUSH_RANGE := 45.0         # people farther than this from the camera don't bend plants
const BUMP_SPEED := 6.5          # m/s: faster than this and a trunk feels you
const SPRING_HZ := 1.5
const SPRING_DAMP := 0.13        # 1 = no overshoot
const VAR_NAMES := ["plant_viewer", "plant_wind", "plant_push0", "plant_push1", "plant_push2",
	"plant_push3", "plant_push4", "plant_push5", "plant_hit0", "plant_hit1", "plant_hit2",
	"plant_hit3", "plant_bend_a", "plant_bend_b"]

const PlantWake := preload("res://scripts/plants/plant_wake.gd")

static var _me: Node = null
static var _globals_ready := false
## Every live PlantField (they add and remove themselves).
static var fields: Array = []

## Wind strength: 1 is a fresh breeze. Set it from weather or region code.
var wind := 1.0
var wind_angle := 0.32           # radians from +X
var _time := 0.0
var _movers: Array[Node3D] = []
var _rescan := 0.0
var _bump_wait := 0.0
var _push: Array[Vector4] = []
var _hit_tree := PackedVector2Array()    # trunk x, z
var _hit_vel := PackedVector2Array()
var _hit_off := PackedVector2Array()
var _hit_shake := PackedFloat32Array()
var _hit_names: Array[StringName] = []
var _push_names: Array[StringName] = []
var _spring_awake := false
var _bumped := {}                # mover id -> trunk last bumped
var _wake := PlantWake.new()     # soft plants spring back behind people
var _leaves: Array[GPUParticles3D] = []
var _next_leaves := 0


## Declares the globals when project.godot does not (an editor that was open
## while they were added may save the file without them).
static func ensure_globals() -> void:
	if _globals_ready:
		return
	_globals_ready = true
	for n: String in VAR_NAMES:
		if not ProjectSettings.has_setting("shader_globals/" + n):
			RenderingServer.global_shader_parameter_add(n, RenderingServer.GLOBAL_VAR_TYPE_VEC4, Vector4(1, 0.3, 1, 0) if n == "plant_wind" else Vector4.ZERO)


static func ensure(from: Node) -> Node:
	ensure_globals()
	if Engine.is_editor_hint() or not from.is_inside_tree():
		return null
	if not is_instance_valid(_me):
		_me = new()
		_me.name = "PlantMotion"
		from.get_tree().root.add_child.call_deferred(_me)
	return _me


## A melee swing: plants a hit on every trunk inside the arc.
static func swing(body: Node3D, forward: Vector3, reach: float, heavy: bool) -> void:
	if not is_instance_valid(_me) or not _me.is_inside_tree():
		return
	var at := body.global_position
	var f := Vector3(forward.x, 0, forward.z).normalized()
	for field in fields:
		for t: Dictionary in field.trunks_near(at, reach + 0.3):
			var to: Vector3 = t.pos - at
			to.y = 0.0
			if to.length() > 0.9 and f.dot(to.normalized()) < 0.35:
				continue
			_me._strike(field, t, f, 1.5 if heavy else 1.0, true)


## Something struck the world at `pos`: shakes the nearest tree, if any.
static func impact(pos: Vector3, dir: Vector3, power: float = 0.6) -> void:
	if not is_instance_valid(_me) or not _me.is_inside_tree():
		return
	for field in fields:
		var near: Array = field.trunks_near(pos, 0.35)
		if not near.is_empty():
			_me._strike(field, near[0], Vector3(dir.x, 0, dir.z).normalized(), power, false)
			return


func _ready() -> void:
	process_priority = 90       # after the camera has moved
	_hit_tree.resize(HITS)
	_hit_vel.resize(HITS)
	_hit_off.resize(HITS)
	_hit_shake.resize(HITS)
	for i in HITS:
		_hit_names.append(StringName("plant_hit%d" % i))
	for i in PUSHERS:
		_push.append(Vector4.ZERO)
		_push_names.append(StringName("plant_push%d" % i))


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"plant_viewer", Vector4.ZERO)


func _process(delta: float) -> void:
	_time = fmod(_time + delta, 3600.0)
	RenderingServer.global_shader_parameter_set(&"plant_wind", Vector4(cos(wind_angle), sin(wind_angle), wind, _time))
	var cam := get_viewport().get_camera_3d()
	if cam == null or fields.is_empty():
		RenderingServer.global_shader_parameter_set(&"plant_viewer", Vector4.ZERO)
		return
	var eye := cam.global_position
	RenderingServer.global_shader_parameter_set(&"plant_viewer", Vector4(eye.x, eye.y, eye.z, 1.0))
	for f in fields:
		f.follow(eye)
	_rescan -= delta
	if _rescan <= 0.0:
		_rescan = 0.6
		_find_movers(eye)
	_bump_wait -= delta
	var bump := _bump_wait <= 0.0
	if bump:
		_bump_wait = 0.1
	for i in PUSHERS:
		var v := Vector4.ZERO
		if i < _movers.size() and is_instance_valid(_movers[i]) and _movers[i].is_inside_tree():
			var m := _movers[i]
			var p := m.global_position
			v = Vector4(p.x, p.y, p.z, float(m.get_meta(&"plant_radius", 1.0)))
			if bump and m is CharacterBody3D:
				_check_bump(m as CharacterBody3D, p)
		if v != _push[i]:
			_push[i] = v
			RenderingServer.global_shader_parameter_set(_push_names[i], v)
	_wake.step(_movers, _time)
	if _spring_awake:
		_step_springs(delta)


## The six people, mounts or monsters nearest the camera (a couple of times a second).
func _find_movers(eye: Vector3) -> void:
	var near := []
	for n in get_tree().get_nodes_in_group(&"damageable"):
		if n is CharacterBody3D and (n as Node3D).is_visible_in_tree():
			var d := (n as Node3D).global_position.distance_squared_to(eye)
			if d < PUSH_RANGE * PUSH_RANGE:
				near.append([d, n])
	for n in get_tree().get_nodes_in_group(&"unseen_feet"):     # and for whoever cannot be seen (procession.gd)
		if (n as Node3D).is_visible_in_tree():
			var d := (n as Node3D).global_position.distance_squared_to(eye)
			if d < PUSH_RANGE * PUSH_RANGE:
				near.append([d, n])
	near.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	_movers.clear()
	for k in mini(PUSHERS, near.size()):
		var who: Node3D = near[k][1]
		var r := 0.95
		for c in who.get_children():
			if c is CollisionShape3D and (c as CollisionShape3D).shape is CapsuleShape3D:
				r = 0.55 + ((c as CollisionShape3D).shape as CapsuleShape3D).radius
				break
		# A rider's horse is wider than the rider.
		if &"walk_speed" in who and float(who.walk_speed) > 7.0:
			r = maxf(r, 1.6)
		who.set_meta(&"plant_radius", clampf(r, 0.8, 3.0))
		_movers.append(who)
	if _bumped.size() > 24:
		_bumped.clear()


func _check_bump(m: CharacterBody3D, p: Vector3) -> void:
	var id := m.get_instance_id()
	# Riding into a trunk stops you dead, so judge by the speed a moment ago.
	var speed := Vector2(m.velocity.x, m.velocity.z).length()
	var was: float = m.get_meta(&"plant_speed", 0.0)
	m.set_meta(&"plant_speed", speed)
	if maxf(speed, was) < BUMP_SPEED:
		return
	for f in fields:
		var near: Array = f.trunks_near(p, 0.75)
		if near.is_empty():
			continue
		var t: Dictionary = near[0]
		if _bumped.get(id) == t.ref:
			return
		_bumped[id] = t.ref
		var dir: Vector3 = t.pos - p
		_strike(f, t, Vector3(dir.x, 0, dir.z).normalized(), clampf(maxf(speed, was) / 12.0, 0.5, 1.3), false)
		return
	_bumped.erase(id)


func _strike(field: Node, t: Dictionary, dir: Vector3, power: float, weapon: bool) -> void:
	var p: Vector3 = t.pos
	var size: float = t.size
	if weapon and field.chop(t, dir, power):
		shed(p + Vector3(0, t.crown, 0), t.crown * 0.5, t.color, 1.0)
		return
	var at := Vector2(p.x, p.z)
	var slot := -1
	var quiet := INF
	for i in HITS:
		if _hit_tree[i].distance_squared_to(at) < 0.01:
			slot = i
			break
		var e := _hit_shake[i] + _hit_off[i].length() * 4.0 + _hit_vel[i].length()
		if e < quiet:
			quiet = e
			slot = i
	if _hit_tree[slot].distance_squared_to(at) >= 0.01:
		_hit_tree[slot] = at
		_hit_off[slot] = Vector2.ZERO
		_hit_vel[slot] = Vector2.ZERO
		_hit_shake[slot] = 0.0
	# Big trees barely lean, small ones whip.
	var give := power / clampf(size * size, 0.5, 3.0)
	_hit_vel[slot] = (_hit_vel[slot] + Vector2(dir.x, dir.z) * 0.95 * give).limit_length(1.6)
	_hit_shake[slot] = minf(_hit_shake[slot] + 0.8 * power, 1.5)
	_spring_awake = true
	if t.leafy:
		shed(p + Vector3(0, t.crown, 0), t.crown * 0.35, t.color, clampf(power * 0.6, 0.25, 1.0))


func _step_springs(delta: float) -> void:
	var w := TAU * SPRING_HZ
	var left := minf(delta, 0.1)
	while left > 0.0:
		var dt := minf(left, 1.0 / 90.0)
		left -= dt
		for i in HITS:
			_hit_vel[i] += (-_hit_off[i] * w * w - _hit_vel[i] * 2.0 * SPRING_DAMP * w) * dt
			_hit_off[i] += _hit_vel[i] * dt
	var awake := false
	for i in HITS:
		_hit_shake[i] *= exp(-1.9 * minf(delta, 0.1))
		var on := _hit_shake[i] > 0.01 or _hit_off[i].length() > 0.0005 or _hit_vel[i].length() > 0.004
		awake = awake or on
		RenderingServer.global_shader_parameter_set(_hit_names[i],
				Vector4(_hit_tree[i].x, _hit_tree[i].y, _hit_shake[i], 1.0) if on else Vector4.ZERO)
	RenderingServer.global_shader_parameter_set(&"plant_bend_a", Vector4(_hit_off[0].x, _hit_off[0].y, _hit_off[1].x, _hit_off[1].y))
	RenderingServer.global_shader_parameter_set(&"plant_bend_b", Vector4(_hit_off[2].x, _hit_off[2].y, _hit_off[3].x, _hit_off[3].y))
	_spring_awake = awake


## How far the struck tree at (x, z) leans right now (tests).
func lean_of(x: float, z: float) -> float:
	for i in HITS:
		if _hit_tree[i].distance_to(Vector2(x, z)) < 0.1:
			return _hit_off[i].length()
	return 0.0


## A handful of leaves knocked loose, drifting down.
func shed(at: Vector3, radius: float, color: Color, amount: float) -> void:
	if _leaves.is_empty():
		for i in 3:
			_leaves.append(_leaf_burst())
	var p := _leaves[_next_leaves]
	_next_leaves = (_next_leaves + 1) % _leaves.size()
	p.global_position = at
	p.amount_ratio = amount
	var pm := p.process_material as ParticleProcessMaterial
	pm.emission_sphere_radius = maxf(radius, 0.4)
	pm.color = color
	p.restart()


func _leaf_burst() -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 36
	p.lifetime = 4.5
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.75
	p.randomness = 0.5
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_aabb = AABB(Vector3(-8, -16, -8), Vector3(16, 22, 16))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.direction = Vector3(0.4, -0.2, 0.1)
	pm.spread = 120.0
	pm.initial_velocity_min = 0.3
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0.25, -1.7, 0.1)
	pm.damping_min = 0.4
	pm.damping_max = 0.9
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.particle_flag_rotate_y = true
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 1.2
	pm.turbulence_noise_scale = 3.0
	pm.turbulence_influence_min = 0.05
	pm.turbulence_influence_max = 0.16
	pm.scale_min = 0.6
	pm.scale_max = 1.3
	pm.hue_variation_min = -0.04
	pm.hue_variation_max = 0.04
	p.process_material = pm
	# A folded, leaf-shaped quad: two triangles a side, no texture needed.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for v in [Vector3(0, -0.09, 0), Vector3(0.045, 0, 0.02), Vector3(0, 0.09, 0), Vector3(0, -0.09, 0), Vector3(0, 0.09, 0), Vector3(-0.045, 0, 0.02)]:
		st.set_normal(Vector3(0, 0.4, 0.9))
		st.add_vertex(v)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	mat.backlight_enabled = true
	mat.backlight = Color(0.25, 0.28, 0.15)
	var mesh := st.commit()
	mesh.surface_set_material(0, mat)
	p.draw_pass_1 = mesh
	add_child(p)
	return p
