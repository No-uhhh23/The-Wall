extends Node3D
## The Duel Ring itself (Noah, Jan 2: "gotta make the dueling ring look insanely cool"): a sunken floor with a seal of two
## dragons, one pale, one dark, each coiled round the floor of its own fighter; the band of words both swear; steps; and
## eight dragons, each out of one trunk, with fire in their jaws. Everything is sculpted by tools/duel (README there).
## When a duel begins (Combat.events), fire runs from under the two fighters to the vow stone, through both dragons,
## round the words, up the steps, and every post breathes it out over the ring. It lies down again when somebody has won.
## Stands in the ring's own frame: origin in the middle of the floor, x and z as the world's.

const AT := Vector2(-58.0, -112.0)
const DEEP := 0.6              # below the land round it
const LIP := 0.03
const POSTS := 12.72           # from the middle; eight, at 22.5 degrees and every 45 on
const FOOT := 1.62             # where a trunk begins above the floor: its stone stands on the second step
const JAWS := Vector3(0.74, 2.96, 0.0)      # in the post's own frame, which looks along x
const KERBS := [1, 2, 3, 5, 6, 7]      # a stone serpent between each two dragons, but for the ways in
const RUN := 1.9               # seconds from the word to the last dragon

static var _here: WeakRef

var _seal: ShaderMaterial
var _ring: ShaderMaterial
var _stand: ShaderMaterial
var _posts: Array[MeshInstance3D] = []
var _fires: Array[MeshInstance3D] = []
var _breaths: Array[MeshInstance3D] = []
var _lights: Array[OmniLight3D] = []
var _heart: OmniLight3D        # over the pale dragon's half
var _frost: OmniLight3D        # over the black one's
var _sparks: GPUParticles3D
var _duel := {}
var _t := -1.0                 # since the word was given; below 0: quiet
var _over := -1.0              # since it ended
var _blow := 0.0               # a good blow,
var _flare := 0.0              # and the fires swell after it, slowly: nothing here may flash, however fast the blows come
var _lit := 0


## The height of the land round it (the floor lies DEEP below).
static func rim(h: Callable) -> float:
	return h.call(AT.x, AT.y + 14.4)


## Is this duel fought here? Then the ring is its own line and needs no stakes.
static func holds(at: Vector3) -> bool:
	var a: Node3D = _here.get_ref() if _here else null
	return a != null and a.is_inside_tree() and Vector2(at.x - a.global_position.x, at.z - a.global_position.z).length() < 2.5


## Where banner k's pole stands, over the land: two at each way in.
static func banner(k: int) -> Vector3:
	var a := (1.0 if k < 2 else -1.0) * deg_to_rad(23.5) + (PI if k % 2 else 0.0)
	return Vector3(cos(a), 0, sin(a)) * 15.9


static func raise(town: Node3D, h: Callable) -> void:
	var a: Node3D = (load("res://scripts/outpost/town/duel_arena.gd") as GDScript).new()
	a.name = "DuelArena"
	a.position = Vector3(AT.x, rim(h) - DEEP + LIP, AT.y)
	town.add_child(a)


func _ready() -> void:
	_here = weakref(self)
	_seal = _stone("seal", false)
	_ring = _stone("ring", true)
	_ring.set_shader_parameter("size", Vector2(17.3, 5.81))
	_put(load("res://models/duel/seal.res"), _seal, Transform3D(), 170.0).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_put(load("res://models/duel/ring.res"), _ring, Transform3D(), 210.0)
	_stand = _stone("stand", true)
	_stand.set_shader_parameter("size", Vector2(18.7, 9.6))
	for k in 2:
		_put(load("res://models/duel/stand.res"), _stand, Transform3D(Basis(Vector3.UP, PI * (k + 0.5)), Vector3(0, DEEP - LIP, 0)), 260.0)
	for k: int in KERBS:
		_put(load("res://models/duel/kerb.res"), _stand, Transform3D(Basis(Vector3.UP, -PI * 0.25 * k), Vector3(0, DEEP - LIP, 0)), 200.0)
	var woods: Array[ShaderMaterial] = []
	for n: String in ["post", "post2", "post3"]:
		var wood := ShaderMaterial.new()
		wood.shader = load("res://art/shaders/duel_post.gdshader")
		wood.set_shader_parameter("look", load("res://art/textures/duel/%s_look.webp" % n))
		wood.set_shader_parameter("turn", load("res://art/textures/duel/%s_turn.webp" % n))
		woods.append(wood)
	var gas := ShaderMaterial.new()
	gas.shader = load("res://art/shaders/duel_fire.gdshader")
	gas.set_shader_parameter("energy", 1.35)
	var billows := [_billows(13), _billows(64)]
	for k in 8:
		var a := deg_to_rad(22.5 + 45.0 * k)
		var b := Basis(Vector3.UP, PI - a + 0.10 * sin(k * 2.4))      # looking in over the ring, no two quite alike
		var hurt: int = [0, 1, 0, 0, 1, 2, 1, 0][k]      # 1: a horn gone, the neck split, the head aside; 2: the head lies beside it
		if k in [2, 3, 6, 7]:
			b = b * Basis.from_scale(Vector3(1, 1, -1))      # wound the other way round its trunk
		var at := Transform3D(b.scaled(Vector3.ONE * (1.22 + 0.03 * sin(k * 1.9))), Vector3(cos(a) * POSTS, FOOT, sin(a) * POSTS))
		var p := _put(load("res://models/duel/%s.res" % ["post", "post2", "post3"][hurt]), woods[hurt], at, 230.0)
		p.name = "Dragon%d" % k
		p.set_instance_shader_parameter("dye", Vector3(0.36, 0.50, 0.62) if sin(a) < 0.0 else Vector3(1.0, 0.95, 0.88))      # the dark one's side, the pale one's side
		_posts.append(p)
		for kind in 2:
			var f := MeshInstance3D.new()
			f.mesh = billows[kind]
			f.material_override = gas
			f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			f.visibility_range_end = 150.0
			f.custom_aabb = AABB(Vector3(-1, -1.5, -1.5), Vector3(7, 4, 3))
			var aside := Basis(Vector3.UP, -0.30 if hurt == 1 else 0.0)
			var mouth := at * (aside * (JAWS - Vector3(0.5, 0, 0)) + Vector3(0.5, 0, 0))
			f.transform = Transform3D(b * aside * Basis(Vector3.BACK, -0.26 if kind else 0.0), mouth + b.x * (0.12 if kind else 0.04))
			if hurt == 2:      # out of the open neck, straight up
				f.transform = Transform3D(b * Basis(Vector3.BACK, 1.35 if kind else 0.9), at * Vector3(-0.36, 2.80, 0.0))
			f.set_instance_shader_parameter("cold", 1.0 if sin(a) < 0.0 else 0.0)
			add_child(f)
			if kind == 1:
				f.visible = false
				_breaths.append(f)
			else:
				_fires.append(f)
		var l := OmniLight3D.new()
		l.light_color = Color(0.36, 0.62, 1.0) if sin(a) < 0.0 else Color(1.0, 0.55, 0.24)      # the black dragon's fire is cold
		l.light_energy = 1.7
		l.omni_range = 10.5
		l.shadow_enabled = false
		l.distance_fade_enabled = true
		l.distance_fade_begin = 48.0
		l.distance_fade_length = 18.0
		l.position = at * (JAWS + Vector3(0.85, 0.0, 0.0))
		add_child(l)
		_lights.append(l)
	for side in 2:
		var l := OmniLight3D.new()
		l.light_color = Color(0.25, 0.52, 1.0) if side else Color(1.0, 0.45, 0.16)
		l.omni_range = 8.5
		l.light_energy = 0.0
		l.visible = false
		l.position = Vector3(0, 1.1, -3.6 if side else 3.6)
		add_child(l)
		if side:
			_frost = l
		else:
			_heart = l
	_hang_banners()
	_make_sparks()
	set_process(false)
	Combat.events.duel_started.connect(_on_started)
	Combat.events.duel_ended.connect(_on_ended)
	Combat.events.hit_landed.connect(_on_hit)


func _exit_tree() -> void:
	for c: Array in [[Combat.events.duel_started, _on_started], [Combat.events.duel_ended, _on_ended], [Combat.events.hit_landed, _on_hit]]:
		if (c[0] as Signal).is_connected(c[1]):
			(c[0] as Signal).disconnect(c[1])


func _stone(what: String, steps: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/duel_stone.gdshader")
	m.set_shader_parameter("look", load("res://art/textures/duel/%s_look.webp" % what))
	m.set_shader_parameter("lean", load("res://art/textures/duel/%s_lean.webp" % what))
	m.set_shader_parameter("flow", load("res://art/textures/duel/seal_flow.png"))
	m.set_shader_parameter("grain", load("res://art/textures/stone/face_relief.png"))
	m.set_shader_parameter("steps", steps)
	return m


func _put(mesh: Mesh, mat: Material, at: Transform3D, see: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = at
	mi.visibility_range_end = see
	add_child(mi)
	return mi


## Cards for so many billows of fire (duel_fire.gdshader puts them where they belong).
static func _billows(many: int) -> ArrayMesh:
	var v := PackedVector3Array()
	var corner := PackedVector2Array()
	var own := PackedVector2Array()
	var turns := PackedInt32Array()
	for i in many:
		for q: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1)]:
			v.append(Vector3.ZERO)
			corner.append(q)
			own.append(Vector2(float(i) / many, fposmod(i * 0.618, 1.0)))
		for k: int in [0, 1, 2, 0, 2, 3]:
			turns.append(i * 4 + k)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = corner
	a[Mesh.ARRAY_TEX_UV2] = own
	a[Mesh.ARRAY_INDEX] = turns
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _hang_banners() -> void:
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/duel_banner.gdshader")
	m.set_shader_parameter("woven", load("res://art/textures/duel/banner.webp"))
	var q := QuadMesh.new()
	q.size = Vector2(1.7, 5.1)
	q.subdivide_width = 12
	q.subdivide_depth = 20
	q.center_offset = Vector3(0, -2.55, 0)
	for k in 4:
		var p := banner(k)
		var in_ := -p.normalized()
		var b := _put(q, m, Transform3D(Basis(Vector3.UP.cross(in_), Vector3.UP, in_), p + in_ * 0.17 + Vector3(0, 7.0 + DEEP - LIP, 0)), 200.0)
		b.custom_aabb = AABB(Vector3(-1.2, -5.4, -0.6), Vector3(2.4, 5.6, 1.4))
		b.set_instance_shader_parameter("own", float(k))
		if p.z < 0.0:
			b.set_instance_shader_parameter("dye", Color(0.055, 0.06, 0.085))
			b.set_instance_shader_parameter("thread", Color(0.72, 0.66, 0.55))


func _make_sparks() -> void:
	_sparks = GPUParticles3D.new()
	_sparks.name = "Sparks"
	_sparks.amount = 140
	_sparks.lifetime = 3.2
	_sparks.emitting = false
	_sparks.visible = false
	_sparks.visibility_aabb = AABB(Vector3(-14, -1, -14), Vector3(28, 10, 28))
	var p := ParticleProcessMaterial.new()
	p.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_height = 0.5
	p.emission_ring_radius = 12.0
	p.emission_ring_inner_radius = 6.0
	p.direction = Vector3.UP
	p.spread = 25.0
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.0
	p.gravity = Vector3(0.25, 0.5, 0.1)
	p.turbulence_enabled = true
	p.turbulence_noise_strength = 1.2
	p.turbulence_noise_scale = 2.5
	p.scale_min = 0.4
	p.scale_max = 1.0
	var g := Gradient.new()
	g.set_color(0, Color(1.0, 0.75, 0.35, 0.0))
	g.add_point(0.1, Color(1.0, 0.72, 0.3, 1.0))
	g.add_point(0.6, Color(1.0, 0.32, 0.08, 0.9))
	g.set_color(g.get_point_count() - 1, Color(0.5, 0.06, 0.02, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	p.color_ramp = gt
	_sparks.process_material = p
	var q := QuadMesh.new()
	q.size = Vector2(0.045, 0.045)
	var m := ShaderMaterial.new()
	m.shader = load("res://scenes/outpost/materials/town_soft_particle.gdshader")
	m.set_shader_parameter("tint", Color(1, 1, 1, 1))
	m.set_shader_parameter("softness", 0.5)
	m.set_shader_parameter("glow", 3.0)
	q.material = m
	_sparks.draw_pass_1 = q
	_sparks.position.y = 0.4
	add_child(_sparks)


# ------------------------------------------------------------------ a duel

func _on_started(d: Dictionary) -> void:
	if d.get("practice", false) or not holds(d.center):
		return
	_duel = d
	_t = 0.0
	_over = -1.0
	_lit = 0
	_heart.visible = true
	_frost.visible = true
	_sparks.visible = true
	set_process(true)
	_sound("res://audio/wonders/drum_rumble.ogg", Vector3(0, 0.5, 0), -5.0, 0.85)


func _on_ended(winner: Node, _loser: Node, d: Dictionary) -> void:
	if _duel.is_empty() or not is_same(d, _duel):
		return
	_duel = {}
	_over = 0.0
	if winner:
		_blow = 1.0


func _on_hit(a: Node, b: Node, _amount: float, info: Dictionary) -> void:
	if not _duel.is_empty() and (info.get("heavy", false) or info.get("crit", false)) and (a == _duel.a or a == _duel.b or b == _duel.a or b == _duel.b):
		_blow = maxf(_blow, 0.6)


func _process(delta: float) -> void:
	if _duel.is_empty() and _over < 0.0:
		_over = 0.0
	_t += delta
	_blow = maxf(_blow - delta * 0.7, 0.0)
	_flare = move_toward(_flare, _blow, delta * 0.8)
	var left := 1.0
	if _over >= 0.0:
		_over += delta
		left = 1.0 - smoothstep(1.6, 6.5, _over)
		if left <= 0.0:
			_quiet()
			return
	set_state(_t, left)


## How it all looks `t` seconds after the word, `left` of it still burning.
func set_state(t: float, left := 1.0) -> void:
	var wave := 2.05 * pow(clampf(t / RUN, 0.0, 1.0), 0.85)
	var power := (1.0 + 0.35 * _flare) * left
	for m: ShaderMaterial in [_seal, _ring, _stand]:
		m.set_shader_parameter("wave", wave)
		m.set_shader_parameter("power", power)
	_heart.visible = true
	_frost.visible = true
	_heart.light_energy = 0.8 * smoothstep(0.2, 0.9, wave) * power
	_frost.light_energy = _heart.light_energy
	_sparks.visible = true
	_sparks.emitting = wave > 1.9 and left > 0.7
	for k in 8:
		# the fire comes up the steps to those beside the two first
		var since := t - RUN * (0.80 + 0.20 * absf(cos(deg_to_rad(22.5 + 45.0 * k))))
		var on := smoothstep(0.0, 0.6, since) * left
		if since > 0.0 and k >= 0 and not _lit & (1 << k):
			_lit |= 1 << k
			if k % 2 == 0:
				_sound("res://audio/wonders/fire_lit.ogg", _fires[k].position, -4.0, 0.72 + 0.05 * k)
		var breath := smoothstep(0.0, 0.5, since) * (1.0 - smoothstep(1.0, 1.9, since))
		_posts[k].set_instance_shader_parameter("fire", on * (1.0 + 0.5 * _flare))
		_fires[k].set_instance_shader_parameter("grow", 1.0 + on * (0.32 + 0.45 * _flare) + 0.15 * breath)
		_breaths[k].visible = breath > 0.01
		_breaths[k].set_instance_shader_parameter("breath", 0.3 + 0.7 * breath)
		_breaths[k].set_instance_shader_parameter("thick", smoothstep(0.0, 0.5, breath))
		_breaths[k].set_instance_shader_parameter("reach", 5.2)
		_lights[k].light_energy = 1.7 + on * (0.7 + 0.35 * _flare + 0.10 * sin(t * 5.0 + k * 2.1)) + 0.7 * breath
		_lights[k].omni_range = 10.5 + 2.0 * on


func _quiet() -> void:
	set_state(0.0, 0.0)
	_t = -1.0
	_over = -1.0
	_heart.visible = false
	_frost.visible = false
	_sparks.visible = false
	set_process(false)


func _sound(path: String, at: Vector3, db: float, pitch: float) -> void:
	var s := AudioStreamPlayer3D.new()
	s.stream = load(path)
	s.bus = &"SFX"
	s.volume_db = db
	s.pitch_scale = pitch
	s.unit_size = 12.0
	s.position = at
	add_child(s)
	s.play()
	s.finished.connect(s.queue_free)
