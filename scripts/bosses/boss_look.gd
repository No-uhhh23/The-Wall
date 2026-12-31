extends Node3D
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## What a boss looks like and how the body shows its fight. Hung under the
## MobRig of every "boss": true monster by MobDetail.dress.
##
## MobRig still owns the skeleton (pivots), the gaits and the attack poses;
## this swaps its plain shapes for a body built by BossLookForge from a recipe
## in boss_look_lords.gd / boss_look_beasts.gd, and adds what MobRig does not
## have: hanging chains and cloth that lag behind, orbiting pieces, limbs that
## unfold, armour that breaks off at phase 2 and 3, cores that heat up, a
## sleeping pose with an entrance. The boss bar (BossFight) writes the names.
##
## Boss fight API (BossFight finds this node under the rig): set_phase(1..3),
## telegraph(kind, seconds), enrage(on). Until set_phase is called once the
## look follows the boss's health by itself (phase 2 at 66%, 3 at 33%).

const Forge := preload("res://scripts/bosses/boss_look_forge.gd")
const Lords := preload("res://scripts/bosses/boss_look_lords.gd")
const Beasts := preload("res://scripts/bosses/boss_look_beasts.gd")
const SHADER_MATTER := preload("res://art/shaders/boss_matter.gdshader")
const SHADER_CORE := preload("res://art/shaders/boss_core.gdshader")

const MESHES_PER_FRAME := 5
const FINE_RANGE := 45.0
const MOTION_RANGE := 90.0
const HEAT := [0.35, 0.35, 0.8, 1.35]
const AUTO_PHASE := [0.0, 0.66, 0.33]

## Tests and galleries: build at once instead of on a worker.
static var build_now := false
## id -> {"meshes": {key: ArrayMesh}, "pivots": Array, "tris": int}
static var _cache := {}

var rig: MobRig
var mob: Node3D
var id := ""
var phase := 1
var ready_built := false
var triangles := 0
var nodes := 0

var _task := -1
var _forge: RefCounted
var _keys: Array = []
var _mats := {}
var _heat_mats: Array = []
var _cloth_mat: ShaderMaterial
var _groups := {"-2": [], "-3": [], "+2": [], "+3": []}
var _piv := {}                  # own pivots: key -> Node3D
var _swing: Array = []          # {n, rest, last, v: Vector2, a: Vector2, len, stiff}
var _orbit: Array = []          # {n, axis, speed, bob, y}
var _limbs: Array = []          # {n, rest, open, phase, t}
var _debris: Array = []         # {n, v, w, t, y}
var _appear: Array = []         # {n, t}
var _light: OmniLight3D

var _driven := false
var _heat := 0.35
var _flare := 0.0
var _raging := false
var _tele := &""
var _tele_t := 0.0
var _tele_len := 0.0
var _sleep := 1.0
var _awake := false
var _awake_t := 0.0
var _tick := 0.0
var _far := false
var _t := 0.0


static func dress(r: MobRig) -> Node3D:
	var l = load("res://scripts/bosses/boss_look.gd").new()
	l.name = "BossLook"
	l.rig = r
	l.id = String(r.def.get("id", ""))
	r.add_child(l)
	l._start()
	return l


static func has_recipe(boss: String) -> bool:
	return Lords.RECIPES.has(boss) or Beasts.RECIPES.has(boss)


static func forge(boss: String, shape: Dictionary) -> RefCounted:
	var f = Forge.new()
	f.rng.seed = hash(boss)
	if Lords.RECIPES.has(boss):
		Lords.build(boss, f, shape)
	else:
		Beasts.build(boss, f, shape)
	return f


# --- Building ----------------------------------------------------------------

func _start() -> void:
	if not has_recipe(id):
		ready_built = true
		return
	_make_materials()
	if _cache.has(id):
		_assemble_begin()
		if build_now:
			finish_now()
		return
	_forge = Forge.new()
	_forge.rng.seed = hash(id)
	if build_now:
		_run_recipe(_forge, id, rig.shape)
		finish_now()
	else:
		# The worker only touches the forge object, never nodes or shared data.
		_task = PaceJobs.add_task(_run_recipe.bind(_forge, id, rig.shape.duplicate(true)), false, "Boss body")


static func _run_recipe(f: RefCounted, boss: String, shape: Dictionary) -> void:
	if Lords.RECIPES.has(boss):
		Lords.build(boss, f, shape)
	else:
		Beasts.build(boss, f, shape)


func _join_task() -> void:
	if _task >= 0:
		PaceJobs.task_wait(_task)
		_task = -1


func _exit_tree() -> void:
	_join_task()
	for d: Dictionary in _debris:
		if is_instance_valid(d.n):
			d.n.queue_free()
	_debris.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_join_task()


## Finishes the whole body right now (tests, gallery).
func finish_now() -> void:
	_join_task()
	while not ready_built:
		_build_step(1000)


func _build_step(budget: int) -> void:
	if not _cache.has(id):
		_cache[id] = {"meshes": {}, "pivots": _forge.pivots, "tris": _forge.tris(), "todo": _forge.bufs.keys()}
	var c: Dictionary = _cache[id]
	# Upload meshes a few per frame. Two looks of the same boss may share this.
	while budget > 0 and not (c.todo as Array).is_empty() and _forge != null:
		var k: String = (c.todo as Array).pop_back()
		var b = _forge.bufs[k]
		budget -= 1
		if b.i.is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.v
		arr[Mesh.ARRAY_NORMAL] = b.n
		arr[Mesh.ARRAY_COLOR] = b.c
		arr[Mesh.ARRAY_TEX_UV] = b.uv
		arr[Mesh.ARRAY_INDEX] = b.i
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		c.meshes[k] = m
	if (c.todo as Array).is_empty():
		_forge = null
		_assemble_begin()


func _assemble_begin() -> void:
	if not (_cache[id].todo as Array).is_empty():
		# Another look of this boss is still uploading; build our own copy.
		_forge = Forge.new()
		_forge.rng.seed = hash(id)
		_run_recipe(_forge, id, rig.shape)
		_cache.erase(id)
		return
	_assemble()


## Hangs the finished meshes on the rig's pivots and drops its plain shapes.
func _assemble() -> void:
	var c: Dictionary = _cache[id]
	for mi in rig.find_children("*", "MeshInstance3D", true, false):
		if rig.sculpt and rig.sculpt.is_ancestor_of(mi):
			continue          # the flesh is sculpted; the recipe only dresses it
		mi.queue_free()
		mi.visible = false
	for p: Array in c.pivots:
		var n := Node3D.new()
		n.name = p[0]
		n.position = p[2]
		n.rotation = p[3]
		var parent := _node(p[1])
		parent.add_child(n)
		_piv[p[0]] = n
		var d: Dictionary = p[5]
		match p[4]:
			"swing":
				_swing.append({"n": n, "rest": n.basis, "last": Vector3.INF, "a": Vector2.ZERO, "v": Vector2.ZERO,
					"stiff": float(d.get("stiff", 30.0)), "damp": float(d.get("damp", 3.0)), "gain": float(d.get("gain", 0.05))})
			"orbit":
				_orbit.append({"n": n, "axis": d.get("axis", Vector3.UP), "speed": float(d.get("speed", 0.4)),
					"bob": float(d.get("bob", 0.0)), "y": n.position.y, "ph": _orbit.size() * 1.7})
			"limb":
				_limbs.append({"n": n, "rest": p[3], "open": d.get("open", p[3]), "phase": int(d.get("phase", 3)), "t": 0.0,
					"wave": float(d.get("wave", 0.06)), "ph": _limbs.size() * 1.3, "tele": d.get("tele", Vector3.ZERO),
					"grow": bool(d.get("grow", false))})
	for k: String in c.meshes:
		var part := k.split("|")
		var mi := MeshInstance3D.new()
		mi.mesh = c.meshes[k]
		mi.material_override = _mats[part[1]]
		var layer := part[2]
		if layer == "~":
			mi.visibility_range_end = FINE_RANGE
			mi.visibility_range_end_margin = 4.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		elif part[1] in ["glow", "eye"]:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_node(part[0]).add_child(mi)
		if _groups.has(layer):
			_groups[layer].append(mi)
			if layer.begins_with("+"):
				mi.visible = false
	for L: Dictionary in _limbs:
		if L.grow:
			L.n.visible = false
	nodes = c.meshes.size() + (c.pivots as Array).size()
	triangles = c.tris
	_light = OmniLight3D.new()
	_light.light_color = _col("glow", Color(1, 0.8, 0.5))
	_light.omni_range = 4.5 * rig.size
	_light.light_energy = 0.2
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 45.0
	_light.distance_fade_length = 20.0
	_light.position = Vector3(0, 0.3, -0.5)
	_node({"biped": "torso", "quadruped": "body", "serpent": "mid"}.get(rig.plan, "body")).add_child(_light)
	ready_built = true
	var want := phase
	phase = 1
	for p in range(2, want + 1):
		_change_to(p, false)
	phase = want


func _node(key: String) -> Node3D:
	if _piv.has(key):
		return _piv[key]
	return rig.pivots.get(key, rig)


func pivot_node(key: String) -> Node3D:
	return _node(key)


func _col(key: String, fallback: Color) -> Color:
	var c: Dictionary = rig.def.get("colors", {})
	return c.get(key, c.get("eye", fallback))


func _matter(opts: Dictionary, outline := 2.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER_MATTER
	m.set_shader_parameter("base_color", Color.WHITE)
	m.set_shader_parameter("crack_color", _col("glow", Color(1, 0.6, 0.3)))
	m.set_shader_parameter("rim_strength", 0.35)
	for k in opts:
		m.set_shader_parameter(k, opts[k])
	if outline > 0.0:
		m.next_pass = ArtStyle.outline(outline)
	m.set_meta("rim", m.get_shader_parameter("rim_strength"))
	rig._flash_mats.append(m)
	_heat_mats.append(m)
	return m


func _make_materials() -> void:
	var glow := _col("glow", Color(1, 0.6, 0.3))
	# MobRig's own materials stay for its eye tell; ours replace the rest.
	if rig.sculpt:
		_heat_mats.append_array(rig._flash_mats)      # its cracks heat up with the rest
	else:
		rig._flash_mats.clear()
	_mats.body = _matter({"paint_strength": 0.24, "paint_scale": 7.0})
	_mats.metal = _matter({"paint_strength": 0.16, "paint_scale": 11.0, "wear": 0.6, "matter": 1, "specular_strength": 0.65,
		"rim_strength": 0.35, "crack_scale": 8.0})
	_mats.crystal = _matter({"paint_strength": 0.1, "matter": 2, "specular_strength": 1.3, "rim_strength": 0.45,
		"rim_sun_bias": 0.4, "rim_color": glow.lightened(0.6), "emission_color": glow, "emission_energy": 0.035,
		"translucency": 0.45, "translucency_color": glow.lightened(0.4), "crack_scale": 3.5}, 1.4)
	var core := ShaderMaterial.new()
	core.shader = SHADER_CORE
	core.set_shader_parameter("core_color", glow)
	core.set_shader_parameter("flare_color", glow.lightened(0.65))
	_mats.glow = core
	_heat_mats.append(core)
	_mats.eye = rig.mat_eye
	_cloth_mat = ArtStyle.cloth(Color.WHITE, Color.WHITE, {"trim_width": 0.0, "use_vertex_color": true,
		"inner_color": Color(0.75, 0.7, 0.75), "flutter": 0.035, "flutter_frequency": 7.0, "translucency": 0.05, "darkest": 0.08})
	_mats.cloth = _cloth_mat
	# Wing skin: seen from below against the sky most of the time, so the light
	# has to come through it.
	_mats.web = ArtStyle.creature_cloth(Color.WHITE, Color.WHITE, {"trim_width": 0.0, "use_vertex_color": true, "inner_color": Color(0.95, 0.9, 0.9),
		"flutter": 0.012, "flutter_frequency": 5.0, "darkest": 0.09, "shadow_fill": 0.35, "translucency": 0.8, "translucency_color": Color(1.0, 0.42, 0.16), "paint_strength": 0.2, "paint_scale": 5.0})
	_set_heat(0.35, 0.0)


func _set_heat(h: float, f: float) -> void:
	for m: ShaderMaterial in _heat_mats:
		m.set_shader_parameter("heat", h)
		m.set_shader_parameter("flare", f)


# --- The boss fight API --------------------------------------------------------

func set_phase(n: int) -> void:
	_driven = true
	_go_phase(clampi(n, 1, 3))


func _go_phase(n: int) -> void:
	if n == phase:
		return
	if n < phase:
		_reset_body()
	var from := phase
	phase = n
	if not ready_built:
		return
	for p in range(from + 1, n + 1):
		_change_to(p, true)
	if is_inside_tree() and mob:
		_burst()


func telegraph(kind: StringName, seconds: float) -> void:
	_tele = kind
	_tele_t = 0.0
	_tele_len = maxf(seconds, 0.05)
	var col := _col("glow", Color(1, 0.8, 0.5)).lightened(0.35)
	if kind in [&"grab", &"unblockable", &"perilous"]:
		col = Color(1.0, 0.16, 0.14)
	for m: ShaderMaterial in _heat_mats:
		m.set_shader_parameter("flare_color", col)


func enrage(on: bool) -> void:
	_raging = on


## Phase change: "-n" pieces break off, "+n" pieces push out, limbs unfold.
func _change_to(p: int, show: bool) -> void:
	for mi: MeshInstance3D in _groups["-%d" % p]:
		if show and mi.is_inside_tree() and not _far:
			_throw(mi)
		mi.visible = false
	for mi: MeshInstance3D in _groups["+%d" % p]:
		mi.visible = true
		if show:
			mi.scale = Vector3.ONE * 0.02
			_appear.append({"n": mi, "t": 0.0})
	for L: Dictionary in _limbs:
		if L.phase == p:
			L.n.visible = true
			if not show:
				L.t = 1.0


## The fight was lost or reset: the boss is whole again.
func _reset_body() -> void:
	for p in ["-2", "-3"]:
		for mi: MeshInstance3D in _groups[p]:
			mi.visible = true
	for p in ["+2", "+3"]:
		for mi: MeshInstance3D in _groups[p]:
			mi.visible = false
			mi.scale = Vector3.ONE
	_appear.clear()
	for L: Dictionary in _limbs:
		L.t = 0.0
		if L.grow:
			L.n.visible = false
	phase = 1


func _throw(mi: MeshInstance3D) -> void:
	if _debris.size() >= 14:
		return
	var world := mob.get_parent() as Node3D if mob else null
	if world == null:
		return
	var d := MeshInstance3D.new()
	d.mesh = mi.mesh
	d.material_override = mi.material_override
	world.add_child(d)
	d.global_transform = mi.global_transform
	var centre := mi.global_transform * mi.mesh.get_aabb().get_center()
	var out := centre - mob.global_position
	out.y = 0.0
	out = out.normalized() if out.length() > 0.1 else Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
	_debris.append({"n": d, "v": out * randf_range(4.0, 8.0) + Vector3(0, randf_range(4.0, 7.5), 0),
		"w": Vector3(randf_range(-3, 3), randf_range(-2, 2), randf_range(-3, 3)), "t": 0.0,
		"c": mi.mesh.get_aabb().get_center(), "y": mob.global_position.y + 0.25})


func _burst() -> void:
	var world := mob.get_parent() as Node3D
	if world == null or _far:
		return
	var glow := _col("glow", Color(1, 0.8, 0.5))
	var r := rig.collision_size().x
	MobFx.shockwave(world, mob.global_position, r * 3.5 + 3.0, glow)
	MobFx.dust(world, mob.global_position + Vector3(0, 0.2, 0), Color(0.6, 0.55, 0.5).lerp(glow, 0.2), r * 2.0, 26)
	if rig.action == &"":
		rig.play(&"alert", 0.35, 0.08, 1.0, 0.4)


# --- Every frame ----------------------------------------------------------------

func _process(delta: float) -> void:
	if not ready_built:
		if _task >= 0:
			if not PaceJobs.task_done(_task):
				return
			_join_task()
		_build_step(MESHES_PER_FRAME)
		return
	_t += delta
	_tick -= delta
	if _tick <= 0.0:
		_tick = 0.25
		_slow_tick()
	if not _debris.is_empty():
		_move_debris(delta)
	if _far:
		return
	_animate(delta)


## Four times a second: distance, health phases, waking up, dying.
func _slow_tick() -> void:
	if mob == null:
		mob = rig.get_parent() as Node3D
		if mob:
			mob.set_meta("boss_look", self)
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	_far = cam != null and cam.global_position.distance_to(rig.global_position) > MOTION_RANGE
	if mob == null or not ("health" in mob):
		_sleep = 0.0
		_awake = true
		return
	if rig.dead:
		return
	var f: float = mob.health / maxf(mob.max_health, 1.0)
	if not _driven:
		var want := 3 if f < AUTO_PHASE[2] else (2 if f < AUTO_PHASE[1] else 1)
		if want != phase and (want > phase or f > 0.99):
			_go_phase(want)
	elif f > 0.999 and phase > 1 and not _fighting():
		_go_phase(1)
	if not _awake and _fighting():
		_awake = true
		_awake_t = 0.0
		if _player_near(60.0):
			entrance()
	elif _awake and not _fighting() and f > 0.99:
		_awake_t += 0.25
		if _awake_t > 12.0:
			_awake = false      # nobody came back: it settles down again


func _fighting() -> bool:
	return mob.state in [Mob.State.ALERT, Mob.State.CHASE, Mob.State.ATTACK, Mob.State.STAGGER]


func _player_near(r: float) -> bool:
	if not is_inside_tree() or mob == null:
		return false
	for p in get_tree().get_nodes_in_group("players"):
		if p is Node3D and (p as Node3D).global_position.distance_to(mob.global_position) < r:
			return true
	return false


## Shakes the dust off as it rises.
func entrance() -> void:
	if not _far:
		MobFx.dust(mob.get_parent() as Node3D, mob.global_position + Vector3(0, 0.2, 0), Color(0.62, 0.57, 0.5), rig.collision_size().x * 1.8, 22)


func _animate(delta: float) -> void:
	var dead := rig.dead
	# Heat and the tell. Catalog attacks glow from the rig's own windup, so the
	# tell works even when nobody calls telegraph().
	var tele := 0.0
	if _tele != &"":
		_tele_t += delta
		tele = clampf(_tele_t / _tele_len, 0.0, 1.0)
		if _tele_t > _tele_len + 0.12:
			_tele = &""
	var want_heat: float = HEAT[phase] + (0.5 if _raging else 0.0)
	if dead:
		var roar := MobDeath.roar_amount(rig)
		want_heat = lerpf(2.4 + roar, 0.0, clampf((rig._death_t - rig._land_t) / 1.6, 0.0, 1.0))
	want_heat *= 1.0 - 0.75 * _sleep
	var want_flare := maxf(rig.wind * 0.8, tele * tele) if not dead else 0.0
	var h := lerpf(_heat, want_heat, clampf(delta * 3.0, 0.0, 1.0))
	var fl := move_toward(_flare, want_flare, delta * 5.0)
	if absf(h - _heat) > 0.004 or absf(fl - _flare) > 0.004:
		_heat = h
		_flare = fl
		_set_heat(h, fl)
		_light.light_energy = 0.08 + h * 0.22 + fl * 0.8
	# Asleep until a fight starts.
	_sleep = move_toward(_sleep, 0.0 if (_awake or dead) else 1.0, delta * (0.9 if _awake else 0.5))
	if not dead:
		if _sleep > 0.001:
			_pose_sleep(_sleep * _sleep * (3.0 - 2.0 * _sleep))
		if tele > 0.0:
			_pose_tell(tele * tele * (3.0 - 2.0 * tele))
	# Loose pieces.
	for O: Dictionary in _orbit:
		(O.n as Node3D).rotate_object_local(O.axis, O.speed * delta * (1.0 + _heat * 0.8 + _flare * 2.0) * (0.0 if dead else 1.0))
		if O.bob > 0.0:
			O.n.position.y = O.y + sin(_t * 1.3 + O.ph) * O.bob
	for L: Dictionary in _limbs:
		var open: bool = phase >= L.phase
		L.t = move_toward(L.t, 1.0 if open else 0.0, delta * 0.9)
		var k: float = MobRig._ease_out_back(L.t) if open else L.t
		var r: Vector3 = (L.rest as Vector3).lerp(L.open, k)
		r += Vector3(sin(_t * 1.1 + L.ph), 0.0, cos(_t * 0.8 + L.ph)) * L.wave * (0.3 + k)
		r += (L.tele as Vector3) * maxf(_flare, rig.strike * -0.6) * k
		L.n.rotation = r
		if L.grow:
			L.n.scale = Vector3.ONE * maxf(L.t, 0.02)
	for i in range(_appear.size() - 1, -1, -1):
		var A: Dictionary = _appear[i]
		A.t = minf(A.t + delta * 1.4, 1.0)
		(A.n as Node3D).scale = Vector3.ONE * maxf(MobRig._ease_out_back(A.t), 0.02)
		if A.t >= 1.0:
			_appear.remove_at(i)
	_animate_swing(minf(delta, 0.05))


## Chains, banners and lanterns: a damped pendulum pushed by how its hook moves.
func _animate_swing(delta: float) -> void:
	if delta <= 0.0:
		return
	var inv := rig.global_basis.inverse()
	for S: Dictionary in _swing:
		var n: Node3D = S.n
		var at: Vector3 = n.global_position
		if (S.last as Vector3).is_finite():
			var v: Vector3 = inv * ((at - S.last) / delta)
			if v.length() < 60.0:
				var a: Vector2 = S.a
				var push: Vector2 = Vector2(v.z, -v.x) * S.gain * S.stiff + Vector2(sin(_t * 1.7 + at.x), cos(_t * 1.3 + at.z)) * 0.5
				S.v += (push - a * S.stiff - S.v * S.damp) * delta
				a += S.v * delta
				S.a = a.limit_length(1.1)
				n.basis = Basis.from_euler(Vector3(S.a.x, 0, S.a.y)) * (S.rest as Basis)
		S.last = at


func _pose_sleep(s: float) -> void:
	match rig.plan:
		"biped":
			var ll: float = rig.shape.get("leg_len", 0.6)
			rig._nudge("hips", Vector3.ZERO, Vector3(0, -0.36 * ll * s, 0))
			rig._nudge("torso", Vector3(-0.28 * s, 0, 0))
			rig._nudge("head", Vector3(-0.5 * s, 0, 0))
			for sk in ["l", "r"]:
				rig._nudge("thigh_" + sk, Vector3(1.05 * s, 0, 0))
				rig._nudge("knee_" + sk, Vector3(-1.75 * s, 0, 0))
				rig._nudge("arm_" + sk, Vector3(0.35 * s, 0, 0))
		"quadruped":
			var ll: float = rig.shape.get("leg_len", 0.4)
			rig._nudge("body", Vector3.ZERO, Vector3(0, -0.55 * ll * s, 0))
			rig._nudge("neck", Vector3(-0.5 * s, 0.25 * s, 0))
			rig._nudge("head", Vector3(0.2 * s, 0.2 * s, 0))
			for k in 4:
				var front := 1.0 if k < 2 else -1.0
				rig._nudge("leg%d_u" % k, Vector3(0.95 * s * front, 0, 0))
				rig._nudge("leg%d_l" % k, Vector3(-1.8 * s * front, 0, 0))
		"serpent":
			rig._nudge("f0", Vector3(-0.5 * s, 0.3 * s, 0))
			rig._nudge("f1", Vector3(-0.28 * s, 0.3 * s, 0))
			rig._nudge("head", Vector3(0.62 * s, 0.2 * s, 0))
		"blob":
			var b: Node3D = rig.pivots.get("body")
			if b:
				b.scale *= Vector3(1.0 + 0.08 * s, 1.0 - 0.2 * s, 1.0 + 0.08 * s)
				b.position.y -= 0.14 * s * float(rig.shape.get("radius", 0.8))


## Extra body language for attacks the fight code announces itself. Only used
## while no catalog animation is playing.
func _pose_tell(k: float) -> void:
	if rig.action != &"":
		return
	var two := rig.plan == "biped"
	match _tele:
		&"slam", &"leap", &"line":
			if two:
				for sk in ["l", "r"]:
					rig._nudge("arm_" + sk, Vector3(2.7 * k, 0, 0))
					rig._nudge("elbow_" + sk, Vector3(0.7 * k, 0, 0))
				rig._nudge("torso", Vector3(0.3 * k, 0, 0))
			else:
				rig._nudge("neck", Vector3(0.6 * k, 0, 0))
				rig._nudge("body", Vector3(0.22 * k, 0, 0))
				rig._nudge("f0", Vector3(0.5 * k, 0, 0))
		&"sweep":
			if two:
				rig._nudge("torso", Vector3(0, -0.85 * k, 0))
				rig._nudge("arm_r", Vector3(1.0 * k, 0, 1.2 * k))
			else:
				rig._nudge("body", Vector3(0, 0.55 * k, 0))
				rig._nudge("neck", Vector3(0, 0.6 * k, 0))
		&"thrust", &"grab":
			if two:
				rig._nudge("torso", Vector3(0.15 * k, -0.5 * k, 0))
				rig._nudge("arm_r", Vector3(-0.7 * k, 0, 0.3 * k))
				rig._nudge("elbow_r", Vector3(1.6 * k, 0, 0))
				rig._nudge("arm_l", Vector3(1.3 * k, 0, -0.3 * k))
			else:
				rig._nudge("neck", Vector3(-0.3 * k, 0, 0))
				rig._nudge("body", Vector3(0, 0, 0), Vector3(0, -0.05 * k, 0.15 * k))
		&"breath", &"summon", &"blink", &"burrow":
			if two:
				for sk in ["l", "r"]:
					rig._nudge("arm_" + sk, Vector3(0.4 * k, 0, (0.9 if sk == "r" else -0.9) * k))
				rig._nudge("torso", Vector3(0.35 * k, 0, 0))
			rig._nudge("head", Vector3(0.45 * k, 0, 0))
			rig._nudge("jaw", Vector3(-0.5 * k, 0, 0))
		&"throw":
			if two:
				rig._nudge("torso", Vector3(0.2 * k, -0.5 * k, 0))
				rig._nudge("arm_r", Vector3(2.6 * k, 0, 0.3 * k))
				rig._nudge("elbow_r", Vector3(1.3 * k, 0, 0))


func _move_debris(delta: float) -> void:
	for i in range(_debris.size() - 1, -1, -1):
		var d: Dictionary = _debris[i]
		var n: Node3D = d.n
		if not is_instance_valid(n):
			_debris.remove_at(i)
			continue
		d.t += delta
		var c := n.global_transform * (d.c as Vector3)
		d.v.y -= 20.0 * delta
		var nc: Vector3 = c + d.v * delta
		if nc.y < d.y:
			nc.y = d.y
			d.v = Vector3(d.v.x * 0.4, -d.v.y * 0.25, d.v.z * 0.4)
			d.w *= 0.35
		var w: Vector3 = d.w * delta
		n.global_basis = (Basis.from_euler(w) * n.global_basis)
		if d.t > 4.0:
			n.scale *= maxf(1.0 - delta * 2.5, 0.0)
		n.global_position += nc - n.global_transform * (d.c as Vector3)
		if d.t > 5.5:
			n.queue_free()
			_debris.remove_at(i)
