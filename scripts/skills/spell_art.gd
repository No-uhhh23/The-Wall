class_name SpellArt
extends RefCounted
## What magic is made of. Each school has its own stuff (SpellArt.school finds
## it from the colour), drawn by the fx_*.gdshader family:
##   puffs   particles: flames, drops, leaves, rags of shadow, sparks, motes
##   ground  a ring running out over the ground, and what it leaves inside
##   ribbon  a stroke from one point to another
##   skin    magic that clings to a body; ghost = the shape a body leaves behind
##   wave, thorn, splinter   sculpted once, then shared
## The middle of an effect stays clear: nothing here may hide who you fight.
## Look at them all: tests/fx_strips.gd.

enum { FIRE, WATER, LIFE, VOID, METAL, LIGHT, BLOOD, FLASH, SLIME, WEB, BILLOW }

const PUFF := preload("res://art/shaders/fx_puff.gdshader")
const GROUND := preload("res://art/shaders/fx_ground.gdshader")
const RIBBON := preload("res://art/shaders/fx_ribbon.gdshader")
const SKIN := preload("res://art/shaders/fx_skin.gdshader")
const WAVE := preload("res://art/shaders/fx_wave.gdshader")
const SPIKE := preload("res://art/shaders/fx_spike.gdshader")
const GUST := preload("res://art/shaders/fx_gust.gdshader")
const GUST_LANE := preload("res://art/shaders/fx_gust_lane.gdshader")
const WALL := preload("res://art/shaders/fx_wall.gdshader")
const SIGIL := preload("res://art/shaders/fx_sigil.gdshader")
const MAX_GHOSTS := 3
const MAX_LAMPS := 4

static var _mats := {}
static var _meshes := {}


static func school(c: Color) -> int:
	if c.s < 0.22:
		return METAL
	if c.h < 0.085 or c.h > 0.86:
		return FIRE
	if c.h < 0.19:
		return LIGHT
	if c.h < 0.45:
		return LIFE
	return WATER if c.h < 0.63 else VOID


static func _mat(shader: Shader, params: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	for k: String in params:
		m.set_shader_parameter(k, params[k])
	return m


static func _puff_mat(kind: int, stretch: float, tint: Color) -> ShaderMaterial:
	var key := "%d %.1f %s" % [kind, stretch, tint.to_html(false) if kind in [LIGHT, FLASH, SLIME, BILLOW] else ""]
	if not _mats.has(key):
		_mats[key] = _mat(PUFF, {"kind": kind, "stretch": stretch, "tint": tint})
	return _mats[key]


## A creature's breath: you stand in it, so it keeps clear of the eye, and it runs along the ground.
## One for each creature, since each stands on its own ground (MobRig.set_breath).
static func breath_mat(tint: Color, fire: bool) -> ShaderMaterial:
	return _mat(PUFF, {"kind": FIRE if fire else BILLOW, "tint": tint, "clear": Vector2(2.0, 6.5), "lift": 0.5 if fire else 0.36})


static func _quad() -> Mesh:
	if not _meshes.has("quad"):
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		_meshes["quad"] = q
	return _meshes["quad"]


static func _add(parent: Node3D, mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = at
	return mi


static func _curve(points: Array) -> Curve:
	var c := Curve.new()
	c.max_value = 4.0
	for p: Vector2 in points:
		c.add_point(p)
	return c


## Particles of one kind. o: amount, life, speed (m/s) or slow..speed, spread
## (degrees), dir, gravity, size (metres), box / ball (where they start), grow
## (sizes along their life), burst (0 = a steady stream, 1 = all at once),
## stretch, tint, seconds (keeps coming this long), damping.
static func puffs(parent: Node3D, at: Vector3, kind: int, o := {}) -> CPUParticles3D:
	if parent == null or not parent.is_inside_tree():
		return null
	var p := CPUParticles3D.new()
	var life: float = o.get("life", 0.7)
	var seconds: float = o.get("seconds", 0.0)
	p.local_coords = o.get("local", false)      # rides along with its parent
	p.one_shot = seconds <= 0.0
	p.explosiveness = o.get("burst", 0.9 if seconds <= 0.0 else 0.0)
	p.amount = maxi(int(o.get("amount", 20)), 1)
	p.lifetime = life
	p.lifetime_randomness = 0.35
	p.mesh = _quad()
	var stretch: float = o.get("stretch", 0.0)
	p.material_override = _puff_mat(kind, stretch, o.get("tint", Color.WHITE))
	p.particle_flag_align_y = stretch > 0.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.direction = o.get("dir", Vector3.UP)
	p.spread = o.get("spread", 180.0)
	var speed: float = o.get("speed", 3.0)
	p.initial_velocity_min = o.get("slow", speed * 0.45)
	p.initial_velocity_max = speed
	p.gravity = o.get("gravity", Vector3.ZERO)
	p.damping_min = o.get("damping", 1.0) * 0.6
	p.damping_max = o.get("damping", 1.0) * 1.4
	var size: float = o.get("size", 0.3)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.35
	p.scale_amount_curve = _curve(o.get("grow", [Vector2(0, 0.6), Vector2(0.3, 1.0), Vector2(1, 0.7)]))
	if o.has("box"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = o.box
	elif o.has("ball"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = o.ball
	p.emitting = false      # not before it is in its place, or the first ones start at the origin
	parent.add_child(p)
	p.global_position = at
	p.emitting = true
	if seconds > 0.0:
		SkillFx._stop_after(p, seconds)
	SkillFx._free_after(p, seconds + life + 0.3)
	return p


## The stuff of a school thrown out from a point.
static func splash(parent: Node3D, at: Vector3, col: Color, amount: int, life: float, speed: float,
		spread := 180.0, dir := Vector3.UP, gravity := Vector3.INF, box := Vector3.ZERO, size := 1.0) -> CPUParticles3D:
	var k := school(col)
	var o := {"amount": amount, "life": life, "speed": speed, "spread": spread, "dir": dir, "tint": col}
	match k:
		FIRE:
			o.merge({"size": 0.55, "gravity": Vector3(0, 2.6, 0), "damping": 4.0, "grow": [Vector2(0, 0.35), Vector2(0.35, 1.0), Vector2(1, 1.3)]})
			o.amount = maxi(amount * 2 / 3, 4)
			puffs(parent, at, LIGHT, {"amount": maxi(amount / 3, 3), "life": life * 1.5, "speed": speed * 1.3, "spread": spread, "dir": dir, "size": 0.07,
				"gravity": Vector3(0, 0.8, 0), "tint": Color(1.0, 0.5, 0.12), "box": box if box != Vector3.ZERO else Vector3.ONE * 0.1})
		WATER:
			o.merge({"size": 0.13, "gravity": Vector3(0, -9.0, 0), "stretch": 1.7, "damping": 0.6})
			o.speed = speed * 1.25
		LIFE:
			o.merge({"size": 0.21, "gravity": Vector3(0, -0.9, 0), "damping": 2.6})
			o.life = life * 1.5
		VOID:
			o.merge({"size": 0.85, "gravity": Vector3(0, 0.7, 0), "damping": 4.5, "grow": [Vector2(0, 0.5), Vector2(0.4, 1.0), Vector2(1, 0.5)]})
			o.amount = maxi(amount * 2 / 3, 4)
		METAL:
			o.merge({"size": 0.075, "gravity": Vector3(0, -5.0, 0), "stretch": 5.0, "damping": 1.5})
			o.speed = speed * 1.5
		_:
			o.merge({"size": 0.13, "gravity": Vector3(0, 0.6, 0), "damping": 2.5})
	o.size = float(o.size) * size
	if gravity != Vector3.INF:
		o.gravity = gravity
	if box != Vector3.ZERO:
		o["box"] = box
	return puffs(parent, at, k, o)


## A star of light that is gone before you have looked at it.
static func flash(parent: Node3D, at: Vector3, col: Color, size: float, lamp := true) -> void:
	puffs(parent, at, FLASH, {"amount": 1, "life": 0.22, "speed": 0.0, "size": size, "tint": col, "grow": [Vector2(0, 0.7), Vector2(0.2, 1.0), Vector2(1, 0.5)]})
	if lamp:
		cast_light(parent, at, col, size)


## The light a cast throws on the ground and the enemy: strong at night, hardly
## there by day. Only a few at once.
static func cast_light(parent: Node3D, at: Vector3, col: Color, size: float, seconds := 0.6) -> void:
	if parent.get_tree().get_node_count_in_group("spell_lamps") >= MAX_LAMPS:
		return
	var l := OmniLight3D.new()
	l.light_color = Color(0.55, 0.3, 1.0) if school(col) == VOID else col      # shadow itself gives no light: its torn edges do
	l.light_energy = 1.2 + 4.0 * WorldTime.night_amount()
	l.omni_range = 4.0 + size * 2.5
	l.omni_attenuation = 1.4
	l.shadow_enabled = false
	parent.add_child(l)
	l.add_to_group("spell_lamps")
	l.global_position = at + Vector3(0, 0.6, 0)
	var tw := l.create_tween()
	tw.tween_interval(seconds * 0.3)
	tw.tween_property(l, "light_energy", 0.0, seconds * 0.7).set_ease(Tween.EASE_IN)
	tw.tween_callback(l.queue_free)


# --- On the ground --------------------------------------------------------------------

## A disc that lies on the land, whatever its slope.
static func _disc(near: Node3D, center: Vector3, radius: float) -> ArrayMesh:
	const N := 24
	const RINGS := [0.0, 0.35, 0.7, 1.0]
	var space := near.get_world_3d().direct_space_state
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for r: float in RINGS:
		for i in N:
			var d := Vector2.from_angle(TAU * i / N) * r
			var p := Vector3(d.x * radius, 0.0, d.y * radius)
			if r > 0.0 and i % 2 == 0 and space:
				var q := PhysicsRayQueryParameters3D.create(center + p + Vector3(0, 1.6, 0), center + p - Vector3(0, 2.6, 0), 1)
				var hit := space.intersect_ray(q)
				if not hit.is_empty() and not hit.collider is CharacterBody3D:
					p.y = (hit.position as Vector3).y - center.y
			v.append(p + Vector3(0, 0.07, 0))
			uv.append(d)
		if r > 0.0:
			var at := v.size() - N
			for i in range(1, N, 2):
				v[at + i].y = (v[at + i - 1].y + v[at + (i + 1) % N].y) * 0.5
	for k in RINGS.size() - 1:
		for i in N:
			var j := (i + 1) % N
			idx.append_array([k * N + i, (k + 1) * N + i, (k + 1) * N + j, k * N + i, (k + 1) * N + j, k * N + j])
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


## What a school leaves lying on the ground. Stays until its owner frees it;
## `front` (0 to 1) is how far out it has come.
static func floor_mark(parent: Node3D, center: Vector3, radius: float, col: Color, stay := 0.6, ring := 1.0, front := 0.0) -> MeshInstance3D:
	if parent == null or not parent.is_inside_tree():
		return null
	var mat := _mat(GROUND, {"kind": school(col), "tint": col, "size": radius, "front": front, "fade": 1.0, "stay": stay, "ring_on": ring})
	mat.render_priority = -1
	var mi := _add(parent, _disc(parent, center, radius), mat, center)
	mi.sorting_offset = -4.0
	return mi


## The way a gust will run over the land from `center - dir * long / 2`: see fx_gust_lane.gdshader.
static func lane(parent: Node3D, center: Vector3, dir: Vector3, half: float, long: float, col: Color) -> MeshInstance3D:
	const STEPS := 10
	var space := parent.get_world_3d().direct_space_state
	var side := dir.cross(Vector3.UP)
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for i in STEPS + 1:
		for j in 3:
			var s := long * i / STEPS
			var p := dir * (s - long * 0.5) + side * half * (j - 1)
			var q := PhysicsRayQueryParameters3D.create(center + p + Vector3(0, 1.8, 0), center + p - Vector3(0, 3.0, 0), 1)
			var hit := space.intersect_ray(q)
			if not hit.is_empty() and not hit.collider is CharacterBody3D:
				p.y = (hit.position as Vector3).y - center.y
			v.append(p + Vector3(0, 0.08, 0))
			uv.append(Vector2(j - 1, s))
	for i in STEPS:
		for j in 2:
			var a := i * 3 + j
			idx.append_array([a, a + 3, a + 1, a + 1, a + 3, a + 4])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mat := _mat(GUST_LANE, {"tint": col, "long_": long, "half_": half, "near": 0.0, "fade": 0.0, "run": 0.0})
	mat.render_priority = -1
	var mi := _add(parent, m, mat, center)
	mi.sorting_offset = -4.0
	return mi


## A low ring of the school's stuff, radius 1 and height 1: its owner scales it.
static func wall(parent: Node3D, center: Vector3, col: Color) -> MeshInstance3D:
	if not _meshes.has("wall"):
		const N := 64
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in N + 1:
			var a := TAU * i / N
			for j in 2:
				st.set_uv(Vector2(float(i) / N, j))
				st.add_vertex(Vector3(cos(a), j, sin(a)) * Vector3(1.0 - 0.03 * j, 1.0, 1.0 - 0.03 * j))
		for i in N:
			for x: int in [0, 2, 1, 1, 2, 3]:
				st.add_index(i * 2 + x)
		_meshes["wall"] = st.commit()
	return _add(parent, _meshes["wall"], _mat(WALL, {"kind": school(col), "tint": col, "power": 1.0}), center)


## Gives a steady emitter (an aura) the look of a school. size in metres.
static func dress(p: CPUParticles3D, col: Color, size: float) -> void:
	var k := school(col)
	p.mesh = _quad()
	p.material_override = _puff_mat(k if k != METAL else LIGHT, 0.0, col)
	p.scale_amount_min = size * 0.6
	p.scale_amount_max = size * 1.3


## A ring runs out to `radius`; what it leaves stays `seconds`.
static func ground(near: Node3D, center: Vector3, radius: float, col: Color, seconds := 0.55, stay := 0.6, ring := 1.0) -> MeshInstance3D:
	var mi := floor_mark(SkillFx._parent(near), center, radius, col, stay, ring)
	if mi == null:
		return null
	var mat: ShaderMaterial = mi.material_override
	var tw := mi.create_tween()
	tw.tween_method(func(k: float) -> void: mat.set_shader_parameter("front", k), 0.12, 1.0, 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(k: float) -> void: mat.set_shader_parameter("ring_on", k), ring, 0.0, 0.3).set_delay(0.22)
	if seconds > 0.6:
		tw.tween_interval(seconds - 0.6)
	tw.tween_method(func(k: float) -> void: mat.set_shader_parameter("fade", k), 1.0, 0.0, clampf(seconds * 0.6, 0.3, 0.7))
	tw.tween_callback(mi.queue_free)
	return mi


# --- Strokes ---------------------------------------------------------------------------

## Models every shape beforehand, one each frame, so that the first cast of a
## spell doesn't stop the picture, and lets the graphics card see every shader
## once on a speck beside `near`. Called on arrival, behind the loading screen.
static func warm(near: Node3D) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var jobs: Array[Callable] = [ribbon_mesh, blade, wave_mesh, gust_mesh, gust_ring_mesh, missile_mesh.bind("shard"), missile_mesh.bind("pod"), LootBag._shared]
	for c: Color in preload("res://scripts/combat/impact.gd").COLORS.values():      # what flies off stone, wood and bone
		jobs.append(MobFx.splinter_mat.bind(c))
	for i in 3:
		jobs.append_array([thorn.bind(i), splinter.bind(i), rock_fang.bind(i)])
	if SkillRuntime.has(&"life_worldbloom"):
		for level in 3:
			jobs.append(preload("res://scripts/plants/plant_mesh.gd").lod.bind("oak", 1, level, false))
	for job in jobs:
		await tree.process_frame
		job.call()
	var specks := []
	for shader: Shader in [PUFF, GROUND, RIBBON, SKIN, WAVE, GUST, GUST_LANE, SPIKE, WALL, SIGIL, LootBag.BEAM_SHADER, LootBag.SPARK_SHADER]:
		await tree.process_frame
		if not is_instance_valid(near) or not near.is_inside_tree():
			break
		var mi := _add(near, _quad(), _mat(shader, {}), near.global_position)
		mi.scale = Vector3.ONE * 0.001
		specks.append(mi)
	await tree.process_frame
	for mi in specks:
		if is_instance_valid(mi):
			mi.queue_free()


static func ribbon_mesh() -> void:
	if not _meshes.has("strip"):
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		q.subdivide_depth = 12
		_meshes["strip"] = q


static func ribbon(near: Node, a: Vector3, b: Vector3, col: Color, width: float, life: float) -> MeshInstance3D:
	var parent := SkillFx._parent(near)
	if parent == null or a.distance_to(b) < 0.05:
		return null
	ribbon_mesh()
	var d := b - a
	var k := school(col)
	var wide: float = width * {WATER: 2.6, VOID: 3.2, METAL: 1.8}.get(k, 1.6)
	var mat := _mat(RIBBON, {"kind": k, "tint": col, "span": d.length(), "wide": wide, "head": 0.0, "tail": 0.0})
	var mi := _add(parent, _meshes["strip"], mat, (a + b) * 0.5)
	var up := d.normalized()
	var side := up.cross(Vector3.UP if absf(up.y) < 0.95 else Vector3.RIGHT).normalized()
	mi.global_basis = Basis(side, d, side.cross(up))
	mi.custom_aabb = AABB(Vector3(-2, -0.6, -2), Vector3(4, 1.2, 4))
	var tw := mi.create_tween()
	tw.tween_method(func(x: float) -> void: mat.set_shader_parameter("head", x), 0.0, 1.0, minf(life * 0.3, 0.12))
	tw.tween_method(func(x: float) -> void: mat.set_shader_parameter("tail", x), 0.0, 1.1, life).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)
	return mi


## What flies behind something that moves along its own -Z.
static func trail(on: Node3D, col: Color, length: float, width: float) -> MeshInstance3D:
	var k := school(col)
	ribbon_mesh()
	var mat := _mat(RIBBON, {"kind": k, "tint": col, "span": length, "wide": width, "head": 1.0, "tail": -0.1, "thin": 1.0})
	var mi := _add(on, _meshes["strip"], mat, on.global_position)
	mi.transform = Transform3D(Basis(Vector3.RIGHT, Vector3(0, 0, -length), Vector3.UP), Vector3(0, 0, length * 0.5))
	mi.custom_aabb = AABB(Vector3(-1, -0.6, -1), Vector3(2, 1.2, 2))
	return mi


## A flying spell: a knot of the school's stuff with a tail, shedding more of it.
static func bolt(on: Node3D, col: Color, size: float, tail: float) -> void:
	var k := school(col)
	trail(on, col, tail, size * 2.2)
	puffs(on, on.global_position, k if k != METAL else LIGHT, {"amount": 5, "life": 0.4, "seconds": 5.0, "speed": 0.05, "size": size * (4.0 if k == VOID else 2.6), "tint": col, "damping": 0.0, "local": true,
		"grow": [Vector2(0, 0.7), Vector2(0.5, 1.0), Vector2(1, 0.7)]})
	puffs(on, on.global_position, FLASH, {"amount": 1, "life": 20.0, "speed": 0.0, "size": size * 3.0, "tint": col, "local": true})
	splash_trail(on, col, size)


static func splash_trail(on: Node3D, col: Color, size: float) -> void:
	var k := school(col)
	puffs(on, on.global_position, k, {"amount": 14, "life": 0.5, "seconds": 5.0, "speed": 0.7, "size": size * {WATER: 0.55, METAL: 0.3, LIGHT: 0.6, LIFE: 0.8, VOID: 2.2}.get(k, 1.6), "tint": col,
		"stretch": 1.5 if k == WATER else (4.0 if k == METAL else 0.0), "gravity": Vector3(0, -3.0 if k == WATER else 0.4, 0), "ball": size * 0.5})


# --- On bodies -------------------------------------------------------------------------

static func _surfaces(body: Node3D) -> Array:
	var out := []
	for n in body.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.is_visible_in_tree() and mi.mesh != null and mi.skin != null and mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			out.append(mi)
	return out


## Magic over the body's own skin and clothes for a while.
static func skin(body: Node3D, col: Color, seconds: float, cover := 0.0) -> void:
	var list := _surfaces(body)
	if list.is_empty():
		return
	var mat := _mat(SKIN, {"kind": school(col), "tint": col, "cover": cover, "power": 0.0})
	for mi: MeshInstance3D in list:
		mi.material_overlay = mat
	var tw := body.create_tween()
	tw.tween_method(func(k: float) -> void: mat.set_shader_parameter("power", k), 0.0, 1.0, 0.18)
	tw.tween_interval(maxf(seconds - 0.6, 0.05))
	tw.tween_method(func(k: float) -> void: mat.set_shader_parameter("power", k), 1.0, 0.0, 0.42)
	tw.tween_callback(func() -> void:
		for mi in list:
			if is_instance_valid(mi) and (mi as MeshInstance3D).material_overlay == mat:
				(mi as MeshInstance3D).material_overlay = null)


## The shape a body leaves behind: its own meshes, held in the pose of this moment.
static func ghost(body: Node3D, col: Color, seconds := 0.5) -> void:
	var parent := SkillFx._parent(body)
	if parent == null or body.get_tree().get_node_count_in_group("spell_ghosts") >= MAX_GHOSTS:
		return
	var root := Node3D.new()
	root.name = "Ghost"
	parent.add_child(root)
	root.add_to_group("spell_ghosts")
	var mat := _mat(SKIN, {"kind": school(col), "tint": col, "cover": 1.0, "power": 0.9, "grow": 0.0})
	var held := {}
	for mi: MeshInstance3D in _surfaces(body):
		var sk := mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if sk == null:
			continue
		if not held.has(sk):
			var g := Skeleton3D.new()
			for i in sk.get_bone_count():
				g.add_bone(sk.get_bone_name(i))
				var pose := sk.get_bone_global_pose(i)
				g.set_bone_pose_position(i, pose.origin)
				g.set_bone_pose_rotation(i, pose.basis.get_rotation_quaternion())
				g.set_bone_pose_scale(i, pose.basis.get_scale())
			root.add_child(g)
			g.global_transform = sk.global_transform
			held[sk] = g
		var c := MeshInstance3D.new()
		c.mesh = mi.mesh
		c.skin = mi.skin
		c.material_override = mat
		c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(held[sk] as Skeleton3D).add_child(c)
		c.skeleton = NodePath("..")
	var tw := root.create_tween()
	tw.tween_method(func(k: float) -> void: mat.set_shader_parameter("power", k), 0.9, 0.0, seconds)
	tw.parallel().tween_method(func(k: float) -> void: mat.set_shader_parameter("grow", k), 0.0, 0.07, seconds)
	tw.tween_callback(root.queue_free)


# --- Sculpted --------------------------------------------------------------------------

class Clay:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()

	## A tapering limb along `pts` ([position, radius] each).
	func limb(pts: Array, sides: int, paint: Callable, facets := false) -> void:
		var start := v.size()
		var up := Vector3(0.31, 0.2, 0.93)
		for i in pts.size():
			var a: Vector3 = pts[maxi(i - 1, 0)][0]
			var b: Vector3 = pts[mini(i + 1, pts.size() - 1)][0]
			var t := (b - a).normalized()
			var x := t.cross(up).normalized()
			var y := x.cross(t)
			for s in sides + 1:
				var ang := TAU * (s % sides) / sides
				var d := x * cos(ang) + y * sin(ang)
				var k := 1.0 + (0.22 * sin(ang * 3.0 + i * 1.3) if not facets else 0.35 * float((s % sides) % 2))
				v.append(pts[i][0] + d * float(pts[i][1]) * k)
				n.append(d)
				uv.append(Vector2(float(s) / sides, float(i) / (pts.size() - 1)))
				c.append(paint.call(float(i) / (pts.size() - 1), s))
		for i in pts.size() - 1:
			for s in sides:
				var q := start + i * (sides + 1) + s
				idx.append_array([q, q + 1, q + sides + 1, q + 1, q + sides + 2, q + sides + 1])

	func mesh() -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


## A bramble root, 1 m high, that curls out of the ground (three of them).
static func thorn(i: int) -> ArrayMesh:
	var key := "thorn%d" % (i % 3)
	if not _meshes.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 41 + i % 3
		var k := Clay.new()
		for b in 2 + i % 2:
			var a := rng.randf() * TAU
			var out := Vector3(cos(a), 0, sin(a))
			var tall := (1.0 if b == 0 else rng.randf_range(0.45, 0.75))
			var lean := rng.randf_range(0.25, 0.5)
			var pts := []
			for s in 9:
				var t := s / 8.0
				var curl := pow(t, 2.2) * 2.3
				pts.append([out * (0.05 + lean * sin(curl) * 0.75 * tall) + Vector3(0, -0.35 + (tall + 0.35) * (t * 1.05 - 0.16 * pow(t, 4.0) * lean * 2.0), 0) + out.cross(Vector3.UP) * sin(t * 5.0 + b) * 0.05,
					lerpf(0.085, 0.006, pow(t, 0.85)) * (1.0 if b == 0 else 0.7)])
			k.limb(pts, 6, func(t: float, s: int) -> Color:
				var c := Color(0.20, 0.13, 0.07).lerp(Color(0.24, 0.30, 0.09), t)
				return Color(c.r, c.g, c.b, 0.65 * smoothstep(0.72, 1.0, t)))
			for q in 7:       # thorns up its back
				var j := 2 + q * 5 / 6
				var p: Vector3 = (pts[j][0] as Vector3).lerp(pts[mini(j + 1, 8)][0], rng.randf())
				var d := Vector3(rng.randf_range(-1, 1), 0.7, rng.randf_range(-1, 1)).normalized()
				var l := rng.randf_range(0.07, 0.13)
				k.limb([[p, 0.022], [p + d * l * 0.5, 0.012], [p + d * l + Vector3(0, 0.02, 0), 0.001]], 4,
					func(t: float, _s: int) -> Color: return Color(0.42, 0.33, 0.18, 0.5 * t))
		_meshes[key] = k.mesh()
	return _meshes[key]


## A cluster of splinters of hard shadow, 1 m high.
static func splinter(i: int) -> ArrayMesh:
	var key := "splinter%d" % (i % 3)
	if not _meshes.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 77 + i % 3
		var k := Clay.new()
		for b in 4:
			var a := rng.randf() * TAU
			var out := Vector3(cos(a), 0, sin(a)) * (0.0 if b == 0 else 1.0)
			var tall := 1.0 if b == 0 else rng.randf_range(0.35, 0.7)
			var tip := out * rng.randf_range(0.18, 0.4) * tall + Vector3(rng.randf_range(-0.1, 0.1), tall, rng.randf_range(-0.1, 0.1))
			var foot := out * 0.06 + Vector3(0, -0.3, 0)
			var r := 0.085 if b == 0 else 0.06
			k.limb([[foot, r], [foot.lerp(tip, 0.35), r * 1.15], [foot.lerp(tip, 0.7), r * 0.6], [tip, 0.001]], 6,
				func(t: float, s: int) -> Color:
					return Color(0.055, 0.035, 0.085, 0.15 + 0.85 * t * t * (0.55 if s % 2 else 1.0)), true)
		_meshes[key] = k.mesh()
	return _meshes[key]


static func spike_mat(col: Color) -> ShaderMaterial:
	var k := school(col)
	var key := "spike%d" % k
	if not _mats.has(key):
		_mats[key] = _mat(SPIKE, {"glow": Color(0.45, 0.95, 0.2) if k == LIFE else Color(0.5, 0.16, 1.0), "energy": 0.45 if k == LIFE else 0.55, "edge": 0.0 if k == LIFE else 0.45})
	return _mats[key]


## A blade of steel, 1 m, point along -Z: a bright ridge between two dark edges, broken off behind.
static func blade() -> ArrayMesh:
	if not _meshes.has("blade"):
		const STEPS := [[-0.62, 0.0, 0.0], [-0.44, 0.062, 0.014], [0.30, 0.078, 0.018], [0.36, 0.045, 0.012]]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in STEPS.size() - 1:
			var ring := []
			for s: Array in [STEPS[i], STEPS[i + 1]]:
				ring.append([Vector3(s[1], 0, s[0]), Vector3(0.01, s[2], s[0]), Vector3(-s[1], 0, s[0]), Vector3(-0.01, -s[2], s[0])])
			for k in 4:
				var a: Vector3 = ring[0][k]
				var b: Vector3 = ring[0][(k + 1) % 4]
				var c: Vector3 = ring[1][k]
				var d: Vector3 = ring[1][(k + 1) % 4]
				for v: Vector3 in [a, b, c, b, d, c]:
					st.set_smooth_group(-1)
					st.set_color(Color(0.80, 0.86, 0.95, 0.75) if absf(v.x) < 0.011 else Color(0.16, 0.18, 0.23, 0.0))
					st.set_uv(Vector2(v.x * 2.0, v.z))
					st.add_vertex(v)
		st.generate_normals()
		_meshes["blade"] = st.commit()
	return _meshes["blade"]


## A fang of broken rock, 1 m high, with the slabs that broke off beside it.
static func rock_fang(i: int) -> ArrayMesh:
	var key := "fang%d" % (i % 3)
	if not _meshes.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = 131 + i % 3
		var k := Clay.new()
		for b in 4:
			var a := b * 2.1 + rng.randf()
			var out := Vector3(cos(a), 0, sin(a)) * (0.0 if b == 0 else 1.0)
			var tall := 1.0 if b == 0 else rng.randf_range(0.25, 0.55)
			var r := 0.2 if b == 0 else 0.13
			var top := out * (0.2 + 0.22 * tall) + Vector3(rng.randf_range(-0.16, 0.16), tall, rng.randf_range(-0.16, 0.16))
			var foot := out * 0.16 + Vector3(0, -0.3, 0)
			var side := Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
			k.limb([[foot, r], [foot.lerp(top, 0.4) + side, r * 0.9], [foot.lerp(top, 0.72) - side, r * 0.6], [foot.lerp(top, 0.93), r * 0.26], [top, 0.012]], 5,
				func(t: float, s: int) -> Color:
					var v := 0.75 + 0.35 * fmod(s * 0.37 + b * 0.21, 1.0)
					return Color(0.36 * v, 0.32 * v, 0.28 * v, 0.0).lerp(Color(0.24, 0.18, 0.12, 0.0), 1.0 - smoothstep(0.2, 0.5, t)), true)
		_meshes[key] = k.mesh()
	return _meshes[key]


## What monsters throw that has a body: a shard of ice or crystal (point first
## along -Z), a thorny pod.
static func missile(kind: String, col: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = missile_mesh(kind)
	mi.material_override = _mat(SPIKE, {"glow": col, "energy": 0.7, "edge": 0.8})
	return mi


static func missile_mesh(kind: String) -> ArrayMesh:
	if not _meshes.has(kind):
		var k := Clay.new()
		if kind == "pod":
			k.limb([[Vector3(0, 0, 0.62), 0.02], [Vector3(0.03, 0.02, 0.45), 0.05], [Vector3(0, 0, 0.32), 0.16], [Vector3(0, 0, 0.12), 0.3], [Vector3(0, 0, -0.1), 0.34], [Vector3(0, 0, -0.3), 0.22], [Vector3(0, 0, -0.46), 0.03]], 12,
				func(t: float, s: int) -> Color: return Color(0.30, 0.34, 0.12, 0.9) if s % 4 == 0 and t > 0.3 else Color(0.27, 0.19, 0.09, 0.0))
			for i in 16:
				var a := i * 2.4
				var z := 0.28 - i * 0.04
				var d := Vector3(cos(a), sin(a), 0)
				k.limb([[d * 0.26 + Vector3(0, 0, z), 0.03], [d * 0.48 + Vector3(0, 0, z + 0.08), 0.001]], 4, func(t: float, _s: int) -> Color: return Color(0.5, 0.42, 0.24, 0.3 * t))
		else:
			for b in 4:
				var off := Vector3(cos(b * 2.1), sin(b * 2.1), 0) * (0.0 if b == 0 else 0.07)
				var l := 0.62 if b == 0 else 0.34 - b * 0.03
				k.limb([[off * 1.6 + Vector3(0, 0, l * 0.7), 0.012], [off + Vector3(0, 0, l * 0.25), 0.085 if b == 0 else 0.05], [off * 0.8 + Vector3(0, 0, -l * 0.3), 0.06 if b == 0 else 0.035], [off * 0.3 + Vector3(0, 0, -l), 0.001]], 6,
					func(t: float, s: int) -> Color: return Color(0.62, 0.80, 0.90, 0.25 + 0.5 * t * float(s % 2)), true)
		_meshes[kind] = k.mesh()
	return _meshes[kind]


static func blade_mat() -> ShaderMaterial:
	if not _mats.has("blade"):
		_mats["blade"] = _mat(SPIKE, {"glow": Color(0.75, 0.88, 1.0), "energy": 1.1, "edge": 0.25})
	return _mats["blade"]


## A long breath of air that lifts and rolls over in front, 1 m wide and 1 m high, along -Z.
static func gust_mesh() -> ArrayMesh:
	if not _meshes.has("gust"):
		var profile := Curve3D.new()
		var points := [Vector2(-2.4, 0.05), Vector2(-1.3, 0.22), Vector2(-0.5, 0.62), Vector2(0.15, 0.95), Vector2(0.62, 0.86), Vector2(0.74, 0.56), Vector2(0.50, 0.36), Vector2(0.26, 0.46)]
		for i in points.size():
			var from: Vector2 = points[maxi(i - 1, 0)]
			var to: Vector2 = points[mini(i + 1, points.size() - 1)]
			var bend := (to - from) * 0.17
			profile.add_point(Vector3(points[i].x, points[i].y, 0), Vector3(-bend.x, -bend.y, 0), Vector3(bend.x, bend.y, 0))
		const ACROSS := 24
		const ALONG := 30
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in ACROSS + 1:
			var u := float(i) / ACROSS
			var tall := pow(sin(PI * clampf(u, 0.001, 0.999)), 0.7) * (1.0 + 0.10 * sin(u * 11.0))
			var lag := pow(absf(u - 0.5) * 2.0, 2.0) * 1.1 + 0.08 * sin(u * 9.0)
			for j in ALONG + 1:
				var p := profile.sample_baked(profile.get_baked_length() * j / ALONG, true)
				st.set_uv(Vector2(u, float(j) / ALONG))
				st.set_color(Color(sin(PI * u), 0, 0))
				st.add_vertex(Vector3(u - 0.5, p.y * tall, -(p.x * (0.5 + 0.5 * tall) - lag)))
		for i in ACROSS:
			for j in ALONG:
				var q := i * (ALONG + 1) + j
				for x: int in [q, q + 1, q + ALONG + 1, q + 1, q + ALONG + 2, q + ALONG + 1]:
					st.add_index(x)
		_meshes["gust"] = st.commit()
	return _meshes["gust"]


## The same breath of air running outward all round: 1 m in radius and 1 m high.
static func gust_ring(parent: Node3D, at: Vector3) -> MeshInstance3D:
	return _add(parent, gust_ring_mesh(), _mat(GUST, {"fade": 1.0, "seed": randf() * 40.0}), at)


static func gust_ring_mesh() -> ArrayMesh:
	if not _meshes.has("gust_ring"):
		var profile := Curve2D.new()
		for p: Vector2 in [Vector2(-2.4, 0.05), Vector2(-1.3, 0.22), Vector2(-0.5, 0.62), Vector2(0.15, 0.95), Vector2(0.62, 0.86), Vector2(0.74, 0.56), Vector2(0.50, 0.36)]:
			profile.add_point(p, Vector2(-0.18, 0.0), Vector2(0.18, 0.0))
		const AROUND := 96
		const ALONG := 16
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in AROUND + 1:
			var a := TAU * i / AROUND
			var tall := 0.82 + 0.13 * sin(a * 5.0) + 0.09 * sin(a * 11.0 + 1.0)
			for j in ALONG + 1:
				var p := profile.sample_baked(profile.get_baked_length() * j / ALONG)
				var r := 1.0 + (p.x - 0.5) * 0.13 + 0.012 * sin(a * 7.0)
				st.set_uv(Vector2(pingpong(i * 8.0 / AROUND, 1.0), float(j) / ALONG))      # there and back: no seam
				st.set_color(Color.WHITE)
				st.add_vertex(Vector3(cos(a) * r, p.y * tall, sin(a) * r))
		for i in AROUND:
			for j in ALONG:
				var q := i * (ALONG + 1) + j
				for x: int in [q, q + 1, q + ALONG + 1, q + 1, q + ALONG + 2, q + ALONG + 1]:
					st.add_index(x)
		_meshes["gust_ring"] = st.commit()
	return _meshes["gust_ring"]


## Moving air, `wide` metres across and `tall` high, that its owner carries along its own -Z.
static func gust(parent: Node3D, at: Vector3, dir: Vector3, wide: float, tall: float) -> MeshInstance3D:
	var mi := _add(parent, gust_mesh(), _mat(GUST, {"fade": 1.0, "seed": randf() * 40.0}), at)
	mi.global_basis = Basis.looking_at(dir) * Basis.from_scale(Vector3(wide, tall, wide * 0.85))
	return mi


## A curling wave, 1 m wide and 1 m high, that rolls along -Z.
static func wave_mesh() -> ArrayMesh:
	if not _meshes.has("wave"):
		const PROFILE := [Vector2(-1.7, 0.0), Vector2(-1.15, 0.14), Vector2(-0.65, 0.42), Vector2(-0.32, 0.72), Vector2(0.0, 0.93),
			Vector2(0.32, 1.0), Vector2(0.6, 0.93), Vector2(0.76, 0.76), Vector2(0.74, 0.58), Vector2(0.62, 0.48)]
		const ACROSS := 36
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in ACROSS + 1:
			var u := float(i) / ACROSS
			var tall := pow(sin(PI * clampf(u, 0.001, 0.999)), 0.55) * (1.0 + 0.05 * sin(u * 23.0) + 0.03 * sin(u * 51.0 + 1.0))
			var lag := pow(absf(u - 0.5) * 2.0, 2.0) * 0.9 + 0.05 * sin(u * 17.0)
			for j in PROFILE.size():
				var p: Vector2 = PROFILE[j]
				st.set_uv(Vector2(u, float(j) / (PROFILE.size() - 1)))
				st.set_color(Color(sin(PI * u), 0, 0))
				st.add_vertex(Vector3(u - 0.5, p.y * tall, -(p.x * (0.5 + 0.5 * tall) - lag)))
		var m := PROFILE.size()
		for i in ACROSS:
			for j in m - 1:
				var q := i * m + j
				for x: int in [q, q + 1, q + m, q + 1, q + m + 1, q + m]:
					st.add_index(x)
		st.generate_normals()
		_meshes["wave"] = st.commit()
	return _meshes["wave"]
