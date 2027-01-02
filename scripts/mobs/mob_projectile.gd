class_name MobProjectile
extends Node3D
## A monster's thrown or spat projectile: fireballs, ice shards, web, bile,
## prism bolts, seed pods, quills, lava bombs. Flies straight with a little homing, hurts the
## first hostile it touches through the owner's deal_damage_to, and bursts
## on the ground. Quills go out in a fan with room to stand between them, drop as
## they fly and stay standing where they land; lava
## bombs go up in a high arc, with a mark on the ground where they will come
## down, and leave it burning.

var owner_mob: Mob
var velocity := Vector3.ZERO
var damage := 8.0
var info: Dictionary = {}
var kind := "fire"
var life := 4.0
var struck := {}                # shared by the missiles of one shot: whom it has hit already
const AGAIN := 0.35             # what a second missile of the same shot still does
var _target: Node3D
var _color := Color(1, 0.5, 0.2)
var _hit_radius := 0.6
var _mark: MeshInstance3D       # where a bomb will land
var _flown := 0.0

const BOMB_TIME := 1.35         # seconds in the air: time to walk out from under it
const BOMB_FALL := 15.0
const BOMB_WIDE := 2.4
const QUILL_FALL := 12.0


static func fire(parent: Node3D, mob: Mob, from: Vector3, at: Vector3, speed: float, dmg: float,
		hit_info: Dictionary, projectile_kind: String, color: Color) -> MobProjectile:
	var p := MobProjectile.new()
	p.owner_mob = mob
	p.damage = dmg
	p.info = hit_info
	p.kind = projectile_kind
	p._color = color
	p._target = mob.target
	parent.add_child(p)
	p.global_position = from
	var dir := (at - from).normalized()
	# Lob heavy things a little.
	if projectile_kind in ["seed", "bile"]:
		dir = (dir + Vector3(0, 0.18, 0)).normalized()
	p.velocity = dir * speed
	if projectile_kind == "bomb":
		p._lob(dir, at)
	elif projectile_kind == "quill":
		p.life = 3.0
		p._hit_radius = 0.3
		p.velocity.y += 0.5 * QUILL_FALL * from.distance_to(at) / speed      # so that it still comes in where it was aimed
	p._build()
	return p


## A high throw that comes down as far off as its target stands now, on the side
## it was thrown to. With no target it lands at `at`.
func _lob(dir: Vector3, at: Vector3) -> void:
	var far := Vector2(at.x - global_position.x, at.z - global_position.z).length()
	if _target and is_instance_valid(_target):
		far = Vector2(_target.global_position.x - global_position.x, _target.global_position.z - global_position.z).length()
	var land := global_position + Vector3(dir.x, 0.0, dir.z).normalized() * far
	land.y = owner_mob._ground_y(land)
	velocity = (land - global_position) / BOMB_TIME
	velocity.y += 0.5 * BOMB_FALL * BOMB_TIME
	_mark = SpellArt.floor_mark(get_parent_node_3d(), land, BOMB_WIDE, _color, 0.35, 1.0)


func _exit_tree() -> void:
	if _mark and is_instance_valid(_mark):
		_mark.queue_free()


func _build() -> void:
	match kind:
		"quill":
			var q := MeshInstance3D.new()
			q.mesh = _quill()
			q.material_override = ArtStyle.creature(Color.WHITE, {"use_vertex_color": true, "specular_strength": 0.5})
			q.name = "Quill"
			add_child(q)
			SpellArt.trail(self, Color(0.30, 0.27, 0.24), 0.7, 0.03)
			return
		"sliver":      # a splinter off Vael's own arms
			var s := MeshInstance3D.new()
			s.mesh = SpellArt.missile_mesh("shard")
			s.material_override = MobFx.moonshell()
			s.scale = Vector3(0.8, 0.8, 2.2)
			add_child(s)
			SpellArt.trail(self, Color(0.62, 0.76, 1.0), 2.0, 0.07)
			return
		"leaf":
			var leaf := MeshInstance3D.new()
			leaf.mesh = _leaf()
			leaf.rotation.z = randf() * TAU
			leaf.scale = Vector3.ONE * 1.9
			add_child(leaf)
			leaf.create_tween().set_loops().tween_property(leaf, "rotation:z", TAU, 0.35).as_relative()
			SpellArt.trail(self, Color(0.75, 0.30, 0.10), 3.2, 0.20)
			return
		"bomb":
			var rock := MeshInstance3D.new()
			rock.mesh = _clinker()
			rock.material_override = ArtStyle.creature(Color.WHITE, {"use_vertex_color": true, "emission_color": _color, "emission_energy": 0.25})
			add_child(rock)
			rock.create_tween().set_loops().tween_property(rock, "rotation", Vector3(TAU, TAU, 0.0), 0.8).from(Vector3.ZERO)
			SpellArt.puffs(self, global_position, SpellArt.FIRE, {"tint": _color, "amount": 14, "life": 0.6, "seconds": 3.0, "speed": 0.4, "size": 0.42, "ball": 0.16})
		"ice", "prism":
			var shard := SpellArt.missile("shard", _color)
			add_child(shard)
			SpellArt.trail(self, _color.lerp(Color.WHITE, 0.45), 1.5, 0.22)
			SpellArt.splash_trail(self, Color(1.0, 0.95, 0.7) if kind == "prism" else Color(0.9, 0.95, 1.0), 0.16)
		"web":
			_color = Color(0.85, 0.82, 0.9)
			for q: Array in [[1.0, 0.0], [0.7, 0.18]]:
				SpellArt.puffs(self, to_global(Vector3(0, 0, q[1])), SpellArt.WEB, {"amount": 1, "life": 6.0, "speed": 0.0, "size": q[0], "local": true})
			SpellArt.trail(self, Color(0.9, 0.9, 0.93), 1.2, 0.12)
		"seed":
			_hit_radius = 1.2
			var pod := SpellArt.missile("pod", _color)
			add_child(pod)
			pod.create_tween().set_loops().tween_property(pod, "rotation:z", TAU, 0.9).from(0.0)
			SpellArt.splash_trail(self, SkillFx.LIFE, 0.24)
		"bile":
			var o := {"tint": _color, "amount": 6, "life": 0.5, "seconds": 5.0, "speed": 0.35, "size": 0.4, "ball": 0.1, "damping": 0.0, "local": true}
			SpellArt.puffs(self, global_position, SpellArt.SLIME, o)
			SpellArt.puffs(self, global_position, SpellArt.SLIME, {"tint": _color, "amount": 12, "life": 0.55, "seconds": 5.0, "speed": 0.6, "size": 0.15, "gravity": Vector3(0, -6.0, 0), "ball": 0.12})
		_:
			SpellArt.bolt(self, _color, 0.24 if kind == "fire" else 0.13, 1.3 if kind == "fire" else 2.2)
	if kind in ["web", "seed"]:
		return
	var light := OmniLight3D.new()
	light.light_color = _color
	light.light_energy = 0.9
	light.omni_range = 4.0
	add_child(light)


func _physics_process(delta: float) -> void:
	life -= delta
	if life <= 0.0:
		_burst()
		return
	_flown += delta
	if _target and is_instance_valid(_target) and kind not in ["seed", "quill", "bomb"]:
		var want := (_target.global_position + Vector3(0, 1.0, 0) - global_position).normalized() * velocity.length()
		velocity = velocity.lerp(want, clampf(delta * 0.8, 0.0, 1.0))
	if kind in ["seed", "bile"]:
		velocity += Vector3(0, -6.0, 0) * delta
	elif kind == "quill":
		velocity.y -= QUILL_FALL * delta
	elif kind == "bomb":
		velocity.y -= BOMB_FALL * delta
		if _mark:
			(_mark.material_override as ShaderMaterial).set_shader_parameter("front", minf(_flown / BOMB_TIME, 1.0))
	var next := global_position + velocity * delta
	if velocity.length() > 0.1:
		look_at(global_position + velocity, Vector3.UP if absf(velocity.normalized().y) < 0.98 else Vector3.FORWARD)
	global_position = next
	# Hit a hostile?
	if owner_mob and is_instance_valid(owner_mob) and not (kind == "bomb" and velocity.y > -4.0):
		for t in owner_mob._hostiles():
			if not owner_mob._valid_target(t):
				continue
			var c: Vector3 = t.global_position + Vector3(0, 0.9, 0)
			if c.distance_to(global_position) < _hit_radius + 0.5:
				if kind not in ["seed", "bomb"]:  # these hurt through their burst instead
					var i := info.duplicate()
					i["knockback"] = velocity.normalized() * 3.0
					owner_mob.deal_damage_to(t, damage * (AGAIN if struck.has(t.get_instance_id()) else 1.0), i)
					struck[t.get_instance_id()] = true
				_burst()
				return
	# Hit the ground or a wall?
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position - velocity * delta, global_position)
	if owner_mob and is_instance_valid(owner_mob):
		q.exclude = [owner_mob.get_rid()]
	var hit := space.intersect_ray(q)
	if hit:
		global_position = hit.position
		if kind == "quill":
			_stick()
			return
		_burst()
	elif kind == "bomb" and _flown > BOMB_TIME and owner_mob and is_instance_valid(owner_mob) and global_position.y <= owner_mob._ground_y(global_position):
		_burst()


## A quill stays where it struck, shivering, and sinks away after a while.
func _stick() -> void:
	set_physics_process(false)
	for c in get_children():
		if c.name != &"Quill":
			c.queue_free()
	var q: Node3D = get_node("Quill")
	if absf(rotation.x) < 0.9:      # it came in low: the point digs in and the rest swings up
		rotation.x = -randf_range(0.75, 1.05)
	global_position += global_transform.basis.z * 0.42
	MobFx.chips(get_parent_node_3d(), global_position - global_transform.basis.z * 0.42, Color(0.20, 0.15, 0.11), 5, Vector3.UP, 2.2, 0.05)
	var tw := create_tween()
	for i in 5:
		tw.tween_property(q, "rotation:x", 0.16 / (i + 1.0) * (1.0 - 2.0 * (i % 2)), 0.04)
	tw.tween_property(q, "rotation:x", 0.0, 0.04)
	tw.tween_interval(7.0)
	tw.tween_property(self, "scale", Vector3.ONE * 0.02, 0.5)
	tw.tween_callback(queue_free)


## A spine as long as a leg: white root, black bands, a white point. Along -Z.
static var _shapes := {}

static func _quill() -> ArrayMesh:
	if not _shapes.has("quill"):
		var k := SpellArt.Clay.new()
		var rings := []
		for i in 14:      # a ring on both sides of every change of colour keeps the bands sharp
			var x := (floorf(i * 0.5) + (0.05 if i % 2 == 0 else 0.95)) / 7.0
			rings.append([Vector3(0, sin(x * PI) * 0.015, lerpf(0.62, -0.64, x)), maxf(0.044 * minf(minf(x * 6.0 + 0.3, 1.0), (1.0 - x) * 3.2), 0.001)])
		k.limb(rings, 7, func(t: float, _s: int) -> Color:
			return Color(0.05, 0.04, 0.04, 0.4) if int(roundf(t * 13.0)) / 2 % 2 == 1 else Color(0.95, 0.92, 0.86, 0.4))
		_shapes["quill"] = k.mesh()
	return _shapes["quill"]


## Half molten slag.
static func _clinker() -> ArrayMesh:
	if not _shapes.has("clinker"):
		var k := SpellArt.Clay.new()
		for i in 4:
			var o := Vector3(sin(i * 2.4), cos(i * 1.7), sin(i * 4.1)) * (0.0 if i == 0 else 0.09)
			var w := 0.17 if i == 0 else 0.10
			k.limb([[o + Vector3(0, 0, w * 1.1), 0.01], [o + Vector3(0, 0, w * 0.6), w * 0.8], [o, w], [o - Vector3(0, 0, w * 0.6), w * 0.75], [o - Vector3(0, 0, w * 1.1), 0.01]], 7,
				func(t: float, s: int) -> Color: return Color(1.0, 0.45, 0.10, 0.2) if (s * 3 + int(t * 9.0)) % 5 == 0 else Color(0.10, 0.075, 0.07, 0.1))
		_shapes["clinker"] = k.mesh()
	return _shapes["clinker"]


func _burst() -> void:
	var parent := get_parent_node_3d()
	if parent:
		match kind:
			"bile":
				SpellArt.puffs(parent, global_position, SpellArt.SLIME, {"tint": _color, "amount": 16, "life": 0.6, "speed": 4.0, "size": 0.2, "gravity": Vector3(0, -9.0, 0)})
			"web":
				SpellArt.puffs(parent, global_position, SpellArt.WEB, {"amount": 5, "life": 0.9, "speed": 1.2, "size": 0.7, "damping": 3.0})
			"ice", "prism":
				SpellArt.flash(parent, global_position, _color, 0.8)
				SpellArt.splash(parent, global_position, Color(0.9, 0.95, 1.0), 18, 0.5, 4.0)
			"quill":
				pass
			"bomb":
				SpellArt.flash(parent, global_position, _color, 1.4)
				SpellArt.splash(parent, global_position, _color, 26, 0.8, 5.5)
				MobFx.chips(parent, global_position + Vector3(0, 0.3, 0), Color(0.10, 0.08, 0.075), 10, Vector3.UP, 5.0, 0.12)
				SpellArt.ground(parent, global_position, BOMB_WIDE, _color, 3.4, 0.9)
				SpellArt.puffs(parent, global_position + Vector3(0, 0.2, 0), SpellArt.FIRE, {"tint": _color, "amount": 16, "life": 0.7, "seconds": 2.8, "speed": 0.7, "size": 0.5, "ball": 1.4})
			"seed":
				MobFx.dust(parent, global_position, Color(0.42, 0.34, 0.24), 2.0, 12)
				SpellArt.splash(parent, global_position, SkillFx.LIFE, 26, 0.9, 5.0)
			_:
				SpellArt.flash(parent, global_position, _color, 1.0)
				SpellArt.splash(parent, global_position, _color, 16, 0.5, 3.6)
		if kind == "bomb" and owner_mob and is_instance_valid(owner_mob):
			owner_mob.burn_ground(global_position, BOMB_WIDE, damage, info, struck)
		if kind == "seed" and owner_mob and is_instance_valid(owner_mob):
			MobFx.shockwave(parent, global_position, 3.5, _color)
			for t in owner_mob._hostiles():
				if owner_mob._valid_target(t) and t.global_position.distance_to(global_position) < 3.5 and not owner_mob._shielded(t, global_position + Vector3(0, 0.5, 0)):
					var i := info.duplicate()
					i["knockback"] = (t.global_position - global_position).normalized() * 6.0 + Vector3(0, 3, 0)
					owner_mob.deal_damage_to(t, damage * 0.6, i)
	queue_free()


## A leaf as long as an arm, its edge like a blade's, folded along the rib.
static var _leaf_mesh: ArrayMesh
static func _leaf() -> ArrayMesh:
	if _leaf_mesh:
		return _leaf_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := [0.0, 0.13, 0.19, 0.15, 0.17, 0.09, 0.0]
	for sd: float in [-1.0, 1.0]:
		for i in 6:
			var z0 := 0.42 - 0.14 * i
			var a := Vector3(0, 0.0, z0)
			var b := Vector3(0, 0.0, z0 - 0.14)
			var c := Vector3(sd * half[i], 0.05 * half[i] / 0.19, z0 + 0.03)
			var d := Vector3(sd * half[i + 1], 0.05 * half[i + 1] / 0.19, z0 - 0.11)
			for q: Vector3 in [a, c, b, b, c, d]:
				st.set_color(Color(0.50, 0.09, 0.02).lerp(Color(0.86, 0.42, 0.10), clampf(absf(q.x) * 5.0, 0.0, 1.0)))
				st.add_vertex(q)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.6
	st.set_material(m)
	_leaf_mesh = st.commit()
	return _leaf_mesh
