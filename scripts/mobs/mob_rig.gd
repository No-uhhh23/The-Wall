class_name MobRig
extends Node3D
## Builds a monster's body from its catalog entry and animates it in code.
##
## No imported models or skeletons: every body is primitive shapes hung on
## pivots (like CharacterLook), posed each frame from a rest pose. Six body
## plans: quadruped, biped, blob, flyer, serpent, arachnid. MobCatalog's
## "shape" and "features" vary each plan into a different creature.
##
## Animation layers, all procedural, following art/STYLE_GUIDE.md:
##  - locomotion: soft. Idle breathing and looking around, gait cycles timed
##    from real ground speed so feet do not skate much.
##  - actions: sharp. An attack is windup (eyes flare, the tell), a
##    near-instant strike, a held pose, then an eased recovery.
##  - hit: a flinch plus a warm rim flash.
##  - death: MobDeath picks one of several deaths for the body plan (bosses get
##    a long death of their own) and layers it on top; the rig emits
##    death_beat when the body hits the ground so Mob can raise dust and the
##    monster's death effect (embers, shards, frost, spirit, spores...).
##
## The rig is scaled by the mob's size; all numbers below are at size 1.
## The mob faces -Z.

## Moments in a death: "impact" (a knee or the body hits the ground),
## "land" (the final impact: the death effect goes off), "roar" (a boss's
## last roar), "release" (a boss's soul leaves). strength ~1, bosses 3.
signal death_beat(kind: StringName, strength: float)

## Moments worth hearing. "footfall" (a foot lands: big monsters, or a running
## beast), "wing" (a down-stroke), "swing" (a limb at its fastest), "jaw_close"
## (the end of a bite), "ground_hit" (a slam lands). Strength 0..1.
signal sound_beat(kind: StringName, strength: float)

## Called by Mob each frame.
var _owed := 0.0               # time not yet animated, see _pace
var _turn := randi() % 4       # so far-off bodies take turns
var move_speed := 0.0          # horizontal m/s
var turn_rate := 0.0           # rad/s, for a little lean
var move_dir := Vector3.FORWARD   # which way it is going, in its own space
var size := 1.0

var def: Dictionary
var plan := "quadruped"
var shape: Dictionary
var features: Array = []

# Pivots by name, and their rest pose (position, rotation).
var pivots := {}
var _rest := {}
var _legs: Array = []        # quadruped/biped/arachnid leg keys
var _tail: Array = []        # tail chain keys
var _segments: Array = []    # serpent back chain keys
var _front: Array = []       # serpent front chain keys
var _seg_legs: Array = []    # serpent "legs" (centipedes): [key, index, side]

# Materials (per mob, so flashes do not leak to others).
var mat_skin: ShaderMaterial
var mat_belly: ShaderMaterial
var mat_detail: ShaderMaterial
var mat_eye: ShaderMaterial
var mat_glow: ShaderMaterial
var mat_dark: ShaderMaterial
var _flash_mats: Array = []
var _eye_energy := 2.5

## A body with shapes and moves of its own (mimic_body.gd): build(rig), pose(delta).
var guest: RefCounted
## The sculpted skin, when this monster has one (null: a body of parts).
var sculpt: MobBody
var motion: MobMotion
var blown := Vector3.ZERO      # the way the wind blows round it (world); zero: the way it was sculpted
var _from := {}              # the pose an action started from, blended out
var _carry := 0.0
var _beaten := 0             # which of an attack's sound moments have passed
var mouth: Marker3D            # where projectiles and breath come from
var _breath: CPUParticles3D

# Time keeping.
var _t := 0.0
var _phase := 0.0
var _gait := 0.0               # smoothed 0..~1.5

# Action state.
var action: StringName = &""
var _act_t := 0.0
var _act_len := Vector4.ZERO   # windup, strike, hold, recover
var wind := 0.0                # 0..1 building up during windup
var strike := 0.0              # 0..1 after the strike, held, eased back
var act_phase := -1            # 0 windup, 1 strike, 2 hold, 3 recover
var act_pt := 0.0              # 0..1 within act_phase

var veil := 0.0
## 1: a bird that has sat down, wings shut (MobRim lets it down and up).
## Head down to the grass or the water, and crouched at a fire: goals and where it is.
var graze_goal := 0.0
var ease_goal := 0.0
var graze := 0.0
var ease := 0.0
var perched := 0.0                 # 0 folded .. 1 open (MobMotion)
var flinch := 0.0
## Where the last blows pushed the whole body: a damped spring (metres).
var _shove := Vector3.ZERO
var _shove_v := Vector3.ZERO
var _flash := 0.0
var dead := false
var _death_t := 0.0
## Lays the dead body on the slope (GroundRest, made by Mob).
var rest: GroundRest
var _sink := 0.0
var _spawn := 1.0
var _rng := RandomNumberGenerator.new()

# Death state (see MobDeath).
var death_style: StringName = &""
var limp: MobLimp              # its limbs, hanging
var death_fx: StringName = &"dust"
var fall_side := 1.0           # +1 topples to its left, -1 to its right
var _beats: Array = []         # [time, kind, strength], fired in order
var _land_t := 0.8             # when the final impact happens
var halo: MobHalo              # light round what it carries, or null
var afloat := 0.0              # 0..1: on its back in the water (otters)
var _landed_at := -1.0         # flyers: when they actually hit the ground
var _vanish := 0.0             # 0..1, shatter deaths: body gone in shards
var _death_rng := RandomNumberGenerator.new()

static var _mesh_cache := {}


func setup(mob_def: Dictionary) -> void:
	def = mob_def
	plan = def.get("plan", "quadruped")
	shape = def.get("shape", {})
	features = def.get("features", [])
	size = def.get("size", 1.0)
	_rng.seed = hash(String(def.get("id", "mob")))
	_make_materials()
	if guest == null and def.has("own_body"):
		guest = load(String(def.own_body)).new()
	if guest:
		guest.build(self)
		motion = MobMotion.new(self)
		scale = Vector3.ONE * size
		return
	if MobBody.build(self):
		motion = MobMotion.new(self)
		scale = Vector3.ONE * size
		return
	match plan:
		"quadruped": _build_quadruped()
		"biped": _build_biped()
		"blob": _build_blob()
		"flyer": _build_flyer()
		"serpent": _build_serpent()
		"arachnid": _build_arachnid()
	if mouth == null:
		mouth = Marker3D.new()
		pivots.get("body", self).add_child(mouth)
	motion = MobMotion.new(self)
	scale = Vector3.ONE * size


## Plays a timed action pose (an attack, "alert", ...). `info` is the attack
## from the catalog: a bear's "swipe" and a wolf's "bite" share an anim, and
## this tells them apart.
func play(anim: StringName, windup: float, strike_t: float, hold: float, recover: float, info: Dictionary = {}) -> void:
	_blend_from()
	action = anim
	_act_t = 0.0
	_act_len = Vector4(maxf(windup, 0.01), maxf(strike_t, 0.01), hold, maxf(recover, 0.01))
	_beaten = 0
	motion.start(info)


## A charge knows how long its way is only when it sets off: the head comes down as it arrives.
func strike_takes(seconds: float) -> void:
	_act_len.y = maxf(seconds, 0.01)


## A new action takes over from whatever pose the body is in, not from rest.
func _blend_from() -> void:
	_from.clear()
	for k: String in pivots:
		var p: Node3D = pivots[k]
		_from[k] = p.transform
	_carry = 1.0


func _blend(delta: float) -> void:
	if _carry <= 0.0:
		return
	_carry = maxf(_carry - delta / 0.16, 0.0)
	var k := _carry * _carry * (3.0 - 2.0 * _carry)
	for key: String in _from:
		if key != "orbit" and key != "orbit2":
			var p: Node3D = pivots[key]
			p.transform = p.transform.interpolate_with(_from[key], k)


## The moments of an attack that can be heard (see sound_beat).
func _beat_attack() -> void:
	if action == &"" or action == &"alert" or dead:
		return
	var w := _act_len.x
	var s := _act_len.y
	var hard := clampf(0.35 + 0.2 * size, 0.0, 1.0)
	if _beaten == 0 and _act_t >= w + s * 0.35:
		_beaten = 1
		if action in [&"swipe", &"tail", &"pinch", &"sting", &"gore", &"smash"]:
			sound_beat.emit(&"swing", hard)
	if _beaten == 1 and _act_t >= w + s:
		_beaten = 2
		if action in [&"bite", &"strike", &"pounce"]:
			sound_beat.emit(&"jaw_close", hard)
		elif action in [&"smash", &"slam"] or motion.variant in ["stomp", "pounce"]:
			sound_beat.emit(&"ground_hit", hard)


func stop_action() -> void:
	if action != &"" and act_phase != 3:
		_blend_from()
	action = &""
	wind = 0.0
	strike = 0.0
	act_phase = -1
	set_breath(false)


## The body rocks away from a blow. `push` is the world direction it was
## pushed in; `strength` 0..1. Big bodies rock less.
func shove(push: Vector3, strength: float) -> void:
	var l := global_basis.inverse() * push
	l.y = 0.0
	if l.length_squared() < 0.0001 or dead:
		return
	_shove_v += l.normalized() * (1.6 + 4.4 * clampf(strength, 0.0, 1.0)) / maxf(float(def.get("size", 1.0)), 0.8)


func _rock(delta: float) -> void:
	if _shove == Vector3.ZERO and _shove_v == Vector3.ZERO:
		return
	var left := minf(delta, 0.1)
	while left > 0.0:   # small steps: the spring is stiff
		var dt := minf(left, 0.016)
		_shove_v += (-_shove * 190.0 - _shove_v * 12.0) * dt
		_shove = (_shove + _shove_v * dt).limit_length(0.45)
		left -= dt
	if dead or (_shove.length_squared() < 0.00002 and _shove_v.length_squared() < 0.002):
		_shove = Vector3.ZERO
		_shove_v = Vector3.ZERO
	position.x = _shove.x * 0.6
	position.z = _shove.z * 0.6
	# Lean the way it was pushed: the feet stay, the top goes.
	rotation = Vector3(_shove.z * 1.1, 0.0, -_shove.x * 1.1)


func hit(strength: float) -> void:
	flinch = clampf(maxf(flinch, 0.35 + strength), 0.0, 1.0)
	_flash = 1.0


## Starts a death. style: one of MobDeath.STYLES[plan] or "" to pick one.
## side: +1/-1 which way to fall (away from the killer), 0 = random.
## heavy: a big killing blow (prefers violent deaths). from_front: killer
## stands in front.
func die(style: StringName = &"", side := 0.0, heavy := false, from_front := true) -> void:
	dead = true
	_death_t = 0.0
	stop_action()
	_death_rng.randomize()
	fall_side = side if side != 0.0 else (1.0 if _death_rng.randf() < 0.5 else -1.0)
	death_style = style if style != &"" else MobDeath.pick(self, heavy, from_front)
	death_fx = StringName(def.get("death_fx", MobDeath.default_fx(def)))
	_beats = MobDeath.beats(self)
	limp = MobLimp.new(self) if guest == null and plan in ["quadruped", "biped", "arachnid", "serpent"] else null
	_land_t = 0.8
	for b: Array in _beats:
		if b[1] == &"land":
			_land_t = b[0]
	_landed_at = -1.0
	_vanish = 0.0
	for m: ShaderMaterial in _flash_mats:
		if not m.has_meta("base"):
			m.set_meta("base", m.get_shader_parameter("base_color"))


## Flyers: Mob calls this when a falling corpse reaches the ground.
func landed() -> void:
	if dead and _landed_at < 0.0:
		_landed_at = _death_t
		death_beat.emit(&"land", 3.0 if def.get("boss", false) else 1.0)


## 0..1: how far a dying body has come down (it takes the slope's tilt with that).
func lying_down() -> float:
	if plan == "flyer":
		return 0.0 if _landed_at < 0.0 else smoothstep(0.0, 0.3, _death_t - _landed_at)
	return smoothstep(_land_t - 0.45, _land_t + 0.1, _death_t)


## Where its joints are, in the Mob's own level space.
func spots() -> PackedVector3Array:
	var out := PackedVector3Array()
	var inv := global_transform.affine_inverse()
	for k in pivots:
		var n := pivots[k] as Node3D
		if n and n.is_inside_tree():
			out.append(inv * n.global_position * scale.x)
	return out


## True once a shattering corpse has burst (Mob can free it early).
func is_gone() -> bool:
	return _vanish >= 1.0


## 0 = standing, 1 = gone into the ground.
func set_sink(t: float) -> void:
	_sink = t


func spawn_in() -> void:
	_spawn = 0.0


## Collision capsule (radius, height) in metres at this mob's size, and
## whether its origin is at its centre (flyers) or its feet.
func collision_size() -> Vector2:
	var r := 0.5
	var h := 1.0
	match plan:
		"quadruped":
			var b: Vector3 = shape.get("body", Vector3(0.4, 0.4, 0.7))
			var ll: float = shape.get("leg_len", 0.4)
			r = maxf(b.x, b.z * 0.55)
			h = ll + b.y * 1.8
		"biped":
			var t: Vector3 = shape.get("torso", Vector3(0.4, 0.4, 0.3))
			var ll: float = shape.get("leg_len", 0.6)
			r = t.x * 0.95
			h = ll + t.y * 2.2 + float(shape.get("head", 0.2)) * 1.2
		"blob":
			r = float(shape.get("radius", 0.5)) * 0.95
			h = r * 2.0
		"flyer":
			var b: Vector3 = shape.get("body", Vector3(0.2, 0.2, 0.4))
			r = maxf(b.x, b.z) * 1.1
			h = r * 2.0
		"serpent":
			r = float(shape.get("radius", 0.2)) * 2.4
			h = r * 2.6
		"arachnid":
			var hh: float = shape.get("hip_h", 0.5)
			r = float(shape.get("femur", 0.5)) * 1.3
			h = hh + float(shape.get("thorax", 0.3)) * 1.2
	return Vector2(r, maxf(h, r * 2.0)) * size


# --- Per-frame -----------------------------------------------------------

func _process(delta: float) -> void:
	# Far off, a body moves every second or fourth frame: nobody can tell, and
	# the legs are the dear part.
	_owed += delta
	if not dead and _spawn >= 1.0 and (Engine.get_process_frames() + _turn) % _pace() != 0:
		return
	delta = _owed
	_owed = 0.0
	if not dead:
		_t += delta                # corpses stop breathing and looking about
	var g_target := clampf(move_speed / maxf(def.get("walk", 2.0) * 2.0, 0.5), 0.0, 1.6)
	_gait = lerpf(_gait, g_target, clampf(delta * 6.0, 0.0, 1.0))
	_advance_action(delta)
	flinch = move_toward(flinch, 0.0, delta * 3.0)
	graze = move_toward(graze, graze_goal if not dead else 0.0, delta * (0.7 if graze_goal > graze else 1.8))
	ease = move_toward(ease, ease_goal if not dead else 0.0, delta * (0.9 if ease_goal > ease else 3.0))
	_rock(delta)
	if _flash > 0.0:
		_flash = move_toward(_flash, 0.0, delta * 4.0)
		_apply_flash()
	_apply_eyes()
	if dead:
		_death_t += delta
		while not _beats.is_empty() and _death_t >= float(_beats[0][0]):
			var b: Array = _beats.pop_front()
			death_beat.emit(b[1], b[2])
		MobDeath.tint(self)
	if _spawn < 1.0:
		_spawn = minf(_spawn + delta * 1.6, 1.0)
	var s := size * _ease_out_back(_spawn) * (1.0 - _sink * 0.3) * (1.0 - _vanish)
	scale = Vector3.ONE * maxf(s, 0.001)
	position.y = -_sink * collision_size().y * 0.9
	if rest and rest.body.is_inside_tree():
		position.y += rest.local_lift()
		basis = rest.local_tilt() * Basis.from_scale(scale)

	if dead and limp:
		limp.reset()
	match plan if guest == null else "":
		"": guest.pose(delta)
		"quadruped":
			motion.quadruped(delta)
			if afloat > 0.0:
				motion.float_on_back()
		"biped": motion.biped(delta)
		"blob": _anim_blob(delta)
		"flyer": _anim_flyer(delta)
		"serpent": _anim_serpent(delta)
		"arachnid": motion.arachnid(delta)
	_blend(delta)
	_beat_attack()
	if dead and guest == null:
		MobDeath.pose(self, delta)
	if sculpt:
		sculpt.follow()


func _pace() -> int:
	var cam := get_viewport().get_camera_3d() if is_inside_tree() else null
	if cam == null:
		return 1
	var d := cam.global_position.distance_to(global_position) / maxf(size, 1.0)
	if sculpt and d > 6.0 and not sculpt.in_view():
		# Behind you and up to nothing: its skin is hardly moved then either (MobBody.follow).
		# In a fight its blows still have to sound in time.
		return 12 if action == &"" and d > 20.0 else 4
	if d < 55.0:
		return 1 if d < 28.0 else 2
	return 4 if d < 95.0 else (6 if d < 160.0 else 8)      # a wolf out there is a dozen pixels tall


func _advance_action(delta: float) -> void:
	if action == &"":
		wind = move_toward(wind, 0.0, delta * 4.0)
		strike = move_toward(strike, 0.0, delta * 4.0)
		act_phase = -1
		return
	_act_t += delta
	var w := _act_len.x
	var s := _act_len.y
	var h := _act_len.z
	var r := _act_len.w
	var t := _act_t
	if t < w:
		act_phase = 0
		act_pt = t / w
		wind = act_pt * act_pt                      # QUAD in: slow then fast
		strike = 0.0
	elif t < w + s:
		act_phase = 1
		act_pt = (t - w) / s
		strike = 1.0 - pow(2.0, -10.0 * act_pt)     # EXPO out: snap
		wind = 1.0 - strike
	elif t < w + s + h:
		act_phase = 2
		act_pt = (t - w - s) / maxf(h, 0.001)
		strike = 1.0                                # the held pose
		wind = 0.0
	elif t < w + s + h + r:
		act_phase = 3
		act_pt = (t - w - s - h) / r
		strike = 1.0 - (0.5 - 0.5 * cos(PI * act_pt)) # SINE in-out back
		wind = 0.0
	else:
		stop_action()


func _death() -> float:
	return _ease_out(clampf(_death_t / 0.9, 0.0, 1.0)) if dead else 0.0


## Advances the walk cycle by distance travelled.
func _step_phase(delta: float, stride: float, idle_rate: float = 0.0) -> void:
	_phase += delta * (TAU * move_speed / maxf(stride * size, 0.05) + idle_rate)


func _is(anim: String) -> bool:
	return action == StringName(anim)


# --- Materials -------------------------------------------------------------

func _make_materials() -> void:
	var c: Dictionary = def.get("colors", {})
	var skin: Color = c.get("skin", Color(0.5, 0.45, 0.4))
	var belly: Color = c.get("belly", skin.lightened(0.2))
	var detail: Color = c.get("detail", skin.darkened(0.3))
	var eye: Color = c.get("eye", Color(1, 0.7, 0.3))
	var glow: Color = c.get("glow", eye)
	var boss: bool = def.get("boss", false)
	var ow := 2.2 if boss else 1.6
	mat_skin = ArtStyle.creature(skin, {"paint_strength": 0.22, "paint_scale": 1.4, "rim_strength": 0.35})
	mat_skin.next_pass = ArtStyle.outline(ow)
	mat_belly = ArtStyle.creature(belly, {"paint_strength": 0.15, "rim_strength": 0.3})
	mat_belly.next_pass = ArtStyle.outline(ow)
	mat_detail = ArtStyle.creature(detail, {"specular_strength": 0.35, "specular_glossiness": 32.0, "rim_strength": 0.4})
	mat_detail.next_pass = ArtStyle.outline(ow)
	mat_dark = ArtStyle.creature(Color(0.16, 0.10, 0.12), {"rim_strength": 0.0})
	_eye_energy = 3.0 if boss else 2.4
	mat_eye = ArtStyle.glow(eye, _eye_energy)
	mat_glow = ArtStyle.glow(glow, 2.2)
	_flash_mats = [mat_skin, mat_belly, mat_detail]
	for m in _flash_mats:
		m.set_meta("rim", m.get_shader_parameter("rim_strength"))


func _apply_flash() -> void:
	var f := _flash * _flash
	for m: ShaderMaterial in _flash_mats:
		var base: float = m.get_meta("rim", 0.3)
		m.set_shader_parameter("rim_strength", base + f * 2.6)
		m.set_shader_parameter("rim_width", 0.18 + f * 0.5)
		m.set_shader_parameter("rim_sun_bias", 0.8 * (1.0 - f))
		m.set_shader_parameter("rim_color", Color(1.0, 0.95, 0.82).lerp(Color(1.0, 0.82, 0.55), f))


## The tell: eyes flare while an attack winds up.
func _apply_eyes() -> void:
	var e := _eye_energy * (1.0 + wind * 2.5)
	if dead:
		var roar := MobDeath.roar_amount(self)
		e = _eye_energy * (1.0 + roar * 3.0) * clampf(1.0 - (_death_t - _land_t * 0.8) / 0.7, 0.0, 1.0)
	mat_eye.set_shader_parameter("emission_energy", e)


func crystal_mat(color: Color) -> ShaderMaterial:
	return ArtStyle.creature(color.darkened(0.15), {"emission_color": color, "emission_energy": 0.9,
		"specular_strength": 1.2, "specular_glossiness": 90.0, "rim_color": color, "rim_strength": 0.9,
		"rim_sun_bias": 0.2})


# --- Building helpers ------------------------------------------------------

func _piv(parent: Node3D, key: String, pos: Vector3, rot := Vector3.ZERO) -> Node3D:
	var p := Node3D.new()
	p.name = key
	p.position = pos
	p.rotation = rot
	parent.add_child(p)
	pivots[key] = p
	_rest[key] = [pos, rot]
	return p


## Sets a pivot to rest + offsets.
func _pose(key: String, rot := Vector3.ZERO, pos := Vector3.ZERO) -> void:
	var p: Node3D = pivots.get(key)
	if p == null:
		return
	var r: Array = _rest[key]
	p.position = r[0] + pos
	p.rotation = r[1] + rot


## Adds to a pivot's pose this frame (after the plan has set it).
func _nudge(key: String, rot := Vector3.ZERO, pos := Vector3.ZERO) -> void:
	var p: Node3D = pivots.get(key)
	if p == null:
		return
	p.rotation += rot
	p.position += pos


func _p(key: String) -> Node3D:
	return pivots.get(key)


static func _cached(key: String, make: Callable) -> Mesh:
	if not _mesh_cache.has(key):
		_mesh_cache[key] = make.call()
	return _mesh_cache[key]


static func sphere_mesh() -> Mesh:
	return _cached("sphere", func() -> Mesh:
		var m := SphereMesh.new()
		m.radius = 1.0
		m.height = 2.0
		m.radial_segments = 20
		m.rings = 10
		return m)


static func crystal_mesh() -> Mesh:
	return _cached("crystal", func() -> Mesh:
		var m := SphereMesh.new()
		m.radius = 1.0
		m.height = 2.0
		m.radial_segments = 5
		m.rings = 2
		return m)


static func cone_mesh() -> Mesh:
	return _cached("cone", func() -> Mesh:
		var m := CylinderMesh.new()
		m.top_radius = 0.0
		m.bottom_radius = 1.0
		m.height = 1.0
		m.radial_segments = 10
		m.rings = 1
		return m)


static func capsule_mesh(r: float, h: float) -> Mesh:
	var key := "cap_%.3f_%.3f" % [r, h]
	return _cached(key, func() -> Mesh:
		var m := CapsuleMesh.new()
		m.radius = r
		m.height = maxf(h, r * 2.0)
		m.radial_segments = 12
		m.rings = 4
		return m)


static func box_mesh() -> Mesh:
	return _cached("box", func() -> Mesh:
		var m := BoxMesh.new()
		m.size = Vector3.ONE
		return m)


## Flat ellipse in the XZ plane, UV.y = 1 at the rim (cloth trim lands there).
static func disc_mesh(rx: float, rz: float, offset: Vector3, segments := 18) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in segments:
		var a0 := TAU * float(i) / segments
		var a1 := TAU * float(i + 1) / segments
		var p0 := offset + Vector3(cos(a0) * rx, 0, sin(a0) * rz)
		var p1 := offset + Vector3(cos(a1) * rx, 0, sin(a1) * rz)
		for v in [[offset, Vector2(0.5, 0.0)], [p1, Vector2(float(i + 1) / segments, 1.0)], [p0, Vector2(float(i) / segments, 1.0)]]:
			st.set_normal(Vector3.UP)
			st.set_uv(v[1])
			st.add_vertex(v[0])
	return st.commit()


## Triangle fan from `origin` through `points` (a wing membrane). UV.y = 1 on the outer edge.
static func fan_mesh(origin: Vector3, points: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var u0 := float(i) / (points.size() - 1)
		var u1 := float(i + 1) / (points.size() - 1)
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0.5, 0.0))
		st.add_vertex(origin)
		st.set_uv(Vector2(u0, 1.0))
		st.add_vertex(a)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(b)
	st.generate_normals()
	return st.commit()


func _add(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, scl := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = scl
	parent.add_child(mi)
	return mi


func _ell(parent: Node3D, mat: Material, pos: Vector3, radii: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	return _add(parent, sphere_mesh(), mat, pos, radii, rot)


## A capsule from a to b (local to parent).
func _seg(parent: Node3D, a: Vector3, b: Vector3, r: float, mat: Material) -> MeshInstance3D:
	var d := b - a
	var mi := MeshInstance3D.new()
	mi.mesh = capsule_mesh(r, d.length() + r * 2.0)
	mi.material_override = mat
	var basis := Basis.IDENTITY
	if d.length() > 0.0001:
		basis = Basis(Quaternion(Vector3.UP, d.normalized()))
	mi.transform = Transform3D(basis, (a + b) * 0.5)
	parent.add_child(mi)
	return mi


## A cone with its base at `at`, pointing along `dir`.
func _cone(parent: Node3D, at: Vector3, dir: Vector3, r: float, length: float, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = cone_mesh()
	mi.material_override = mat
	var basis := Basis(Quaternion(Vector3.UP, dir.normalized()))
	mi.transform = Transform3D(basis.scaled_local(Vector3(r, length, r)), at + dir.normalized() * length * 0.5)
	parent.add_child(mi)
	return mi


## Scatters things on the upper part of an ellipsoid surface, pointing outward.
func _scatter(parent: Node3D, center: Vector3, radii: Vector3, count: int, make: Callable, min_y := -0.1) -> void:
	var placed := 0
	var guard := 0
	while placed < count and guard < count * 20:
		guard += 1
		var n := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1))
		if n.length() < 0.2 or n.length() > 1.0:
			continue
		n = n.normalized()
		if n.y < min_y:
			continue
		var p := center + n * radii
		var normal := (n / radii).normalized()
		make.call(parent, p, normal)
		placed += 1


func _eyes(parent: Node3D, at: Vector3, spread: float, r: float) -> void:
	for side in [-1.0, 1.0]:
		_ell(parent, mat_eye, at + Vector3(side * spread, 0, 0), Vector3.ONE * r)


func _mouth_at(parent: Node3D, pos: Vector3) -> void:
	mouth = Marker3D.new()
	mouth.name = "Mouth"
	mouth.position = pos
	parent.add_child(mouth)


## Fire breath particles at the mouth (only built for mobs with a breath attack).
func _maybe_breath() -> void:
	var has := false
	for a in def.get("attacks", []):
		if a.get("kind", "") == "breath":
			has = true
	if not has or mouth == null:
		return
	_breath = CPUParticles3D.new()
	_breath.name = "Breath"
	_breath.emitting = false
	_breath.amount = 64
	_breath.lifetime = 0.9
	_breath.lifetime_randomness = 0.15
	_breath.direction = Vector3(0, 0, -1)
	_breath.flatness = 0.93      # a fan over the ground, not a cone into the sky
	_breath.scale_amount_curve = SpellArt._curve([Vector2(0, 0.24), Vector2(0.4, 0.8), Vector2(1, 1.25)])
	_breath.mesh = SpellArt._quad()
	# Fire, or whatever colors.breath is: frost, spores, sand.
	_breath.material_override = SpellArt.breath_mat(def.colors.get("breath", Color.WHITE), not def.colors.has("breath"))
	_breath.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_breath.local_coords = false
	_breath.top_level = true     # the jaw throws its head about: set_breath() aims
	mouth.add_child(_breath)


## `far` metres over the ground and `arc` degrees wide, the same as it burns (Mob._cone_damage).
## The land climbs `rise` metres over that way.
func set_breath(on: bool, far := 12.0, arc := 28.0, rise := 0.0) -> void:
	if _breath == null:
		return
	if not on:
		_breath.emitting = false
		return
	# Out of the mouth and down in a curve to the ground, along it, and up a little at the end:
	# whoever it hurts stands in it, however high the head is, and whatever way the jaw points.
	var high := maxf(mouth.global_position.y - global_position.y - 0.3, 0.0)
	var down := _breath.lifetime * 0.62      # seconds until it is there
	_breath.gravity = Vector3(0, 2.0 * high / (down * down), 0)
	var fwd := -global_basis.z
	fwd.y = 0.0
	var way := fwd.normalized() * far + Vector3(0, rise - 2.0 * high / down * _breath.lifetime, 0)
	_breath.global_transform = Transform3D(Basis.looking_at(way), mouth.global_position)
	var up := (Vector3.UP * far - fwd.normalized() * rise).normalized()
	(_breath.material_override as ShaderMaterial).set_shader_parameter("ground", Vector4(up.x, up.y, up.z, up.dot(global_position)))
	var speed := way.length() / _breath.lifetime
	_breath.initial_velocity_min = speed * 0.86
	_breath.initial_velocity_max = speed
	_breath.spread = arc * 0.5
	_breath.scale_amount_min = far * 0.09
	_breath.scale_amount_max = far * 0.17
	_breath.emitting = true


# --- Features shared by several plans --------------------------------------

func _add_spines(parent: Node3D, from: Vector3, to: Vector3, count: int, height: float, mat: Material) -> void:
	for i in count:
		var t := float(i) / maxf(count - 1, 1)
		var p := from.lerp(to, t)
		var h := height * (1.0 - absf(t - 0.4) * 0.9)
		_cone(parent, p, Vector3(0, 1, 0.45), h * 0.28, h, mat)


func _add_horns_straight(parent: Node3D, at: Vector3, spread: float, length: float, mat: Material) -> void:
	for side in [-1.0, 1.0]:
		var base := at + Vector3(side * spread, 0, 0)
		_cone(parent, base, Vector3(side * 0.35, 0.8, 0.55), length * 0.18, length, mat)


func _add_horns_curl(parent: Node3D, at: Vector3, spread: float, r: float, mat: Material) -> void:
	for side in [-1.0, 1.0]:
		var c := at + Vector3(side * spread, 0, r * 0.2)
		var prev := c + Vector3(0, r, 0)
		var steps := 9
		for i in range(1, steps + 1):
			var th := 1.75 * PI * float(i) / steps
			var rr := r * (1.0 - th / TAU * 0.55)
			var p := c + Vector3(side * th * r * 0.22, rr * cos(th), rr * sin(th))
			var thick := r * 0.42 * (1.0 - float(i) / steps * 0.7)
			_seg(parent, prev, p, thick, mat)
			prev = p


func _add_antlers(parent: Node3D, at: Vector3, spread: float, length: float, mat: Material) -> void:
	for side in [-1.0, 1.0]:
		var base := at + Vector3(side * spread, 0, 0)
		var tip := base + Vector3(side * length * 0.55, length * 0.85, length * 0.15)
		_seg(parent, base, tip, length * 0.07, mat)
		for k in 3:
			var t := 0.35 + k * 0.22
			var p := base.lerp(tip, t)
			var q := p + Vector3(side * length * 0.18, length * (0.3 - k * 0.05), -length * (0.18 - k * 0.12))
			_seg(parent, p, q, length * 0.045, mat)
			_ell(parent, mat_glow, q, Vector3.ONE * length * 0.035)


func _add_flowers(parent: Node3D, center: Vector3, radii: Vector3, count: int) -> void:
	var petal := ArtStyle.creature(def.colors.get("detail", Color(0.9, 0.6, 0.7)), {"rim_strength": 0.5, "translucency": 0.6})
	var middle := ArtStyle.creature(Color(0.95, 0.82, 0.4), {})
	_scatter(parent, center, radii, count, func(par: Node3D, p: Vector3, n: Vector3) -> void:
		var f := Node3D.new()
		par.add_child(f)
		f.transform = Transform3D(Basis(Quaternion(Vector3.UP, n)), p)
		for k in 5:
			var a := TAU * k / 5.0
			_ell(f, petal, Vector3(cos(a), 0.02, sin(a)) * 0.06, Vector3(0.05, 0.015, 0.035), Vector3(0, -a, 0))
		_ell(f, middle, Vector3(0, 0.025, 0), Vector3.ONE * 0.03), 0.3)


func _add_seams(parent: Node3D, center: Vector3, radii: Vector3, count: int) -> void:
	_scatter(parent, center, radii, count, func(par: Node3D, p: Vector3, n: Vector3) -> void:
		var b := Basis(Quaternion(Vector3.UP, n)).rotated(n, _rng.randf() * PI)
		var mi := _add(par, sphere_mesh(), mat_glow, p - n * 0.01, Vector3(0.018, 0.012, _rng.randf_range(0.08, 0.16)))
		mi.basis = b * Basis.from_scale(mi.scale), -0.6)


func _add_rocks(parent: Node3D, center: Vector3, radii: Vector3, count: int) -> void:
	_scatter(parent, center, radii, count, func(par: Node3D, p: Vector3, n: Vector3) -> void:
		var s := _rng.randf_range(0.1, 0.2)
		var mi := _add(par, box_mesh(), mat_detail, p, Vector3(s, s * 0.7, s * 1.1))
		mi.rotation = Vector3(_rng.randf() * PI, _rng.randf() * PI, _rng.randf() * PI), 0.0)


func _add_moss(parent: Node3D, center: Vector3, radii: Vector3, count: int) -> void:
	_scatter(parent, center, radii, count, func(par: Node3D, p: Vector3, n: Vector3) -> void:
		var mi := _ell(par, mat_belly, p, Vector3(0.14, 0.04, 0.12))
		mi.basis = Basis(Quaternion(Vector3.UP, n)) * Basis.from_scale(mi.scale), 0.35)


func _add_crystals(parent: Node3D, center: Vector3, radii: Vector3, count: int, length: float) -> void:
	var cm := crystal_mat(def.colors.get("detail", Color(0.7, 0.6, 1.0)))
	_scatter(parent, center, radii, count, func(par: Node3D, p: Vector3, n: Vector3) -> void:
		var l := length * _rng.randf_range(0.6, 1.3)
		var dir := (n + Vector3(_rng.randf_range(-0.3, 0.3), 0.3, _rng.randf_range(-0.3, 0.3))).normalized()
		var mi := _add(par, crystal_mesh(), cm, p + dir * l * 0.4)
		mi.basis = Basis(Quaternion(Vector3.UP, dir)) * Basis.from_scale(Vector3(l * 0.22, l * 0.6, l * 0.22)), 0.2)


## Plate armour: breastplate, pauldrons, helm with a visor slit, greaves.
## Colour from colors.metal (default dark iron).
func _add_armor(torso: Node3D, head: Node3D, T: Vector3, hr: float, al: float, ar: float, ll: float, lr: float) -> void:
	var metal: Color = def.colors.get("metal", Color(0.38, 0.38, 0.42))
	var m := ArtStyle.creature(metal, {"specular_strength": 0.9, "specular_glossiness": 48.0, "rim_strength": 0.55, "reflectivity": 0.25})
	m.next_pass = ArtStyle.outline(2.2 if def.get("boss", false) else 1.6)
	_flash_mats.append(m)
	m.set_meta("rim", 0.55)
	_ell(torso, m, Vector3(0, T.y * 1.0, -T.z * 0.25), T * Vector3(1.08, 0.95, 0.85))
	_ell(torso, m, Vector3(0, T.y * 0.35, -T.z * 0.1), T * Vector3(0.95, 0.35, 0.9))
	for k in 3:
		_add(torso, box_mesh(), mat_dark, Vector3(0, T.y * (0.75 + k * 0.22), -T.z * 1.08), Vector3(T.x * 1.3, 0.012, 0.02))
	for sk in ["l", "r"]:
		var sgn := 1.0 if sk == "r" else -1.0
		var sh: Node3D = pivots["arm_" + sk]
		_ell(sh, m, Vector3(sgn * ar * 0.3, ar * 0.5, 0), Vector3(ar * 2.3, ar * 1.3, ar * 2.1), Vector3(0, 0, sgn * -0.35))
		_ell(sh, m, Vector3(sgn * ar * 0.3, ar * 0.1, 0), Vector3(ar * 2.0, ar * 0.9, ar * 1.9), Vector3(0, 0, sgn * -0.25))
		_seg(pivots["elbow_" + sk], Vector3(0, -al * 0.1, 0), Vector3(0, -al * 0.42, 0), ar * 1.2, m)
		_seg(pivots["knee_" + sk], Vector3(0, -ll * 0.08, -lr * 0.2), Vector3(0, -ll * 0.4, -lr * 0.2), lr * 1.2, m)
	# Helm.
	_ell(head, m, Vector3(0, hr * 0.6, -hr * 0.15), Vector3(hr * 1.12, hr * 1.05, hr * 1.12))
	_add(head, box_mesh(), mat_dark, Vector3(0, hr * 0.62, -hr * 1.24), Vector3(hr * 1.2, hr * 0.13, hr * 0.1))
	_cone(head, Vector3(0, hr * 1.55, -hr * 0.1), Vector3(0, 1, 0.25), hr * 0.18, hr * 0.7, m)


## A long blade held forward and down in the hand.
func _add_blade(hand: Node3D, fist: float, length: float) -> void:
	var metal: Color = def.colors.get("blade", Color(0.72, 0.74, 0.8))
	var m := ArtStyle.creature(metal, {"specular_strength": 1.2, "specular_glossiness": 80.0, "rim_strength": 0.6, "reflectivity": 0.4})
	m.next_pass = ArtStyle.outline(1.6)
	var dir := Vector3(0, -0.35, -1).normalized()
	var base := dir * fist * 0.6
	var b := Basis(Quaternion(Vector3.UP, dir))
	var blade := _add(hand, box_mesh(), m, base + dir * length * 0.5, Vector3.ONE)
	blade.transform = Transform3D(b.scaled_local(Vector3(fist * 0.55, length, fist * 0.12)), base + dir * length * 0.5)
	_cone(hand, base + dir * length, dir, fist * 0.28, fist * 1.2, m)
	var guard := _add(hand, box_mesh(), mat_detail, base, Vector3.ONE)
	guard.transform = Transform3D(b.scaled_local(Vector3(fist * 2.2, fist * 0.25, fist * 0.35)), base)
	if def.colors.has("glow"):
		var edge := _add(hand, box_mesh(), mat_glow, base + dir * length * 0.5, Vector3.ONE)
		edge.transform = Transform3D(b.scaled_local(Vector3(fist * 0.12, length * 0.92, fist * 0.14)), base + dir * length * 0.5)


## A great forge hammer: long haft, a heavy head with glowing cracks.
func _add_hammer(hand: Node3D, fist: float, length: float) -> void:
	var metal: Color = def.colors.get("metal", Color(0.28, 0.26, 0.26))
	var m := ArtStyle.creature(metal, {"specular_strength": 0.9, "specular_glossiness": 50.0, "rim_strength": 0.5})
	m.next_pass = ArtStyle.outline(2.0)
	var dir := Vector3(0, -0.35, -1).normalized()
	_seg(hand, -dir * fist * 0.8, dir * length, fist * 0.22, mat_detail)
	var b := Basis(Quaternion(Vector3.UP, dir))
	var head := _add(hand, box_mesh(), m, dir * length, Vector3.ONE)
	head.transform = Transform3D(b.scaled_local(Vector3(fist * 2.6, fist * 1.7, fist * 1.7)), dir * length)
	var band := _add(hand, box_mesh(), mat_glow, dir * length, Vector3.ONE)
	band.transform = Transform3D(b.scaled_local(Vector3(fist * 2.7, fist * 0.3, fist * 1.75)), dir * length)


func _add_crown(head: Node3D, at: Vector3, r: float) -> void:
	var gold := ArtStyle.creature(Color(0.85, 0.66, 0.3), {"specular_strength": 1.0, "specular_glossiness": 64.0, "rim_strength": 0.6})
	gold.next_pass = ArtStyle.outline(1.6)
	_ell(head, gold, at, Vector3(r, r * 0.18, r))
	for k in 7:
		var a := TAU * k / 7.0
		_cone(head, at + Vector3(cos(a) * r * 0.92, r * 0.1, sin(a) * r * 0.92), Vector3(cos(a) * 0.2, 1, sin(a) * 0.2), r * 0.16, r * (0.55 if k % 2 == 0 else 0.35), gold)
	_ell(head, mat_glow, at + Vector3(0, r * 0.22, -r * 0.95), Vector3.ONE * r * 0.14)


## A broad mushroom cap with pale spots (and the gills under it).
func _add_cap(head: Node3D, hr: float) -> void:
	var cap := ArtStyle.creature(def.colors.get("detail", Color(0.7, 0.3, 0.25)), {"rim_strength": 0.4, "paint_strength": 0.2})
	cap.next_pass = ArtStyle.outline(1.6)
	_flash_mats.append(cap)
	cap.set_meta("rim", 0.4)
	_ell(head, cap, Vector3(0, hr * 1.35, -hr * 0.1), Vector3(hr * 2.4, hr * 0.9, hr * 2.4))
	_ell(head, mat_belly, Vector3(0, hr * 1.0, -hr * 0.1), Vector3(hr * 2.2, hr * 0.25, hr * 2.2))
	var spot := ArtStyle.creature(Color(0.95, 0.9, 0.8), {})
	_scatter(head, Vector3(0, hr * 1.35, -hr * 0.1), Vector3(hr * 2.4, hr * 0.9, hr * 2.4), 9, func(par: Node3D, p: Vector3, n: Vector3) -> void:
		var mi := _ell(par, spot, p, Vector3(hr * 0.3, hr * 0.08, hr * 0.3))
		mi.basis = Basis(Quaternion(Vector3.UP, n)) * Basis.from_scale(mi.scale), 0.25)


## A cloth cape from the shoulders.
func _add_cape(torso: Node3D, T: Vector3) -> void:
	var c: Color = def.colors.get("cape", Color(0.45, 0.1, 0.12))
	var cloth := ArtStyle.creature_cloth(c, Color(0.85, 0.66, 0.3), {"flutter_strength": 0.08})
	var pts := []
	for k in 7:
		var t := float(k) / 6.0
		var x := lerpf(-T.x * 1.3, T.x * 1.3, t)
		pts.append(Vector3(x, -T.y * 0.6 - sin(t * PI) * T.y * 0.25, T.z * 0.9 + sin(t * PI) * T.z * 0.3))
	var mi := MeshInstance3D.new()
	mi.mesh = fan_mesh(Vector3.ZERO, pts)
	mi.material_override = cloth
	mi.position = Vector3(0, T.y * 1.75, T.z * 0.3)
	mi.scale = Vector3(1, 1.8, 1)
	torso.add_child(mi)


# --- Quadruped -------------------------------------------------------------

func _build_quadruped() -> void:
	var B: Vector3 = shape.get("body", Vector3(0.4, 0.4, 0.7))
	var ll: float = shape.get("leg_len", 0.4)
	var lr: float = shape.get("leg_r", 0.08)
	var neck: float = shape.get("neck", 0.2)
	var H: Vector3 = shape.get("head", Vector3(0.2, 0.2, 0.28))
	var snout: float = shape.get("snout", 0.2)
	var tail_len: float = shape.get("tail", 0.4)
	var wool := "wool" in features
	var limb_mat := mat_belly if wool else mat_skin
	var body_y := ll + B.y * 0.6

	var root := _piv(self, "root", Vector3.ZERO)
	var body := _piv(root, "body", Vector3(0, body_y, 0))
	_ell(body, mat_skin, Vector3(0, 0, 0.05), B)
	_ell(body, mat_skin, Vector3(0, B.y * 0.12, -B.z * 0.42), B * Vector3(1.08, 1.02, 0.6))
	_ell(body, mat_belly, Vector3(0, -B.y * 0.32, -B.z * 0.05), B * Vector3(0.82, 0.62, 0.86))
	if wool:
		for i in 9:
			var a := TAU * i / 9.0
			_ell(body, mat_skin, Vector3(cos(a) * B.x * 0.7, B.y * (0.25 + 0.3 * sin(a * 2.0)), sin(a) * B.z * 0.75), B * 0.48)
		_ell(body, mat_skin, Vector3(0, B.y * 0.45, 0), B * Vector3(0.8, 0.6, 0.85))

	# Neck and head.
	var neck_p := _piv(body, "neck", Vector3(0, B.y * 0.35, -B.z * 0.82), Vector3(0, 0, 0))
	var neck_end := Vector3(0, neck * 0.55, -neck * 0.85)
	_seg(neck_p, Vector3.ZERO, neck_end, H.x * 0.85, limb_mat if not wool else mat_skin)
	var head := _piv(neck_p, "head", neck_end)
	_ell(head, limb_mat, Vector3(0, 0, 0), H)
	_ell(head, limb_mat, Vector3(0, -H.y * 0.2, -H.z * 0.75 - snout * 0.45), Vector3(H.x * 0.62, H.y * 0.55, snout * 0.75 + 0.02))
	var jaw := _piv(head, "jaw", Vector3(0, -H.y * 0.5, -H.z * 0.35))
	_ell(jaw, limb_mat, Vector3(0, 0, -(H.z * 0.4 + snout * 0.45)), Vector3(H.x * 0.5, H.y * 0.2, H.z * 0.4 + snout * 0.45))
	_ell(head, mat_dark, Vector3(0, -H.y * 0.42, -H.z * 0.7 - snout * 0.3), Vector3(H.x * 0.45, H.y * 0.12, snout * 0.6 + 0.02))
	_eyes(head, Vector3(0, H.y * 0.3, -H.z * 0.62), H.x * 0.58, H.x * 0.16)
	_mouth_at(head, Vector3(0, -H.y * 0.3, -H.z - snout))
	if shape.get("ears", false):
		for side in [-1.0, 1.0]:
			_cone(head, Vector3(side * H.x * 0.55, H.y * 0.65, H.z * 0.15), Vector3(side * 0.25, 1, 0.2), H.x * 0.28, H.y * 0.9, mat_skin)
	if "tusks" in features:
		for side in [-1.0, 1.0]:
			_cone(jaw, Vector3(side * H.x * 0.4, H.y * 0.1, -(H.z * 0.4 + snout * 0.8)), Vector3(side * 0.4, 1.0, -0.35), 0.035, 0.22, mat_detail)
	if "horns_curl" in features:
		_add_horns_curl(head, Vector3(0, H.y * 0.75, -H.z * 0.05), H.x * 0.75, 0.2, mat_detail)
	if "horns_straight" in features:
		_add_horns_straight(head, Vector3(0, H.y * 0.6, H.z * 0.3), H.x * 0.55, H.y * 2.0, mat_detail)
	if "mane" in features:
		_ell(neck_p, mat_skin, neck_end * 0.4 + Vector3(0, H.y * 0.35, 0), Vector3(H.x * 1.25, H.y * 1.2, neck * 0.7 + 0.1))
		_add_spines(neck_p, Vector3(0, H.y * 0.9, 0.0), neck_end + Vector3(0, H.y * 0.8, 0), 4, 0.18, mat_detail)
	if "spines" in features:
		var spine_mat: Material = mat_skin
		if def.colors.has("accent"):
			spine_mat = ArtStyle.creature(def.colors.accent, {"rim_strength": 0.4})
			(spine_mat as ShaderMaterial).next_pass = ArtStyle.outline(1.6)
		elif "seams" in features:
			spine_mat = mat_detail
		_add_spines(body, Vector3(0, B.y * 0.95, -B.z * 0.55), Vector3(0, B.y * 0.75, B.z * 0.75), 6, B.y * 0.7, spine_mat)
	if "seams" in features:
		_add_seams(body, Vector3(0, 0, 0.05), B * 0.98, 10)
	if "crystals" in features and not "shell" in features:
		_add_crystals(body, Vector3(0, B.y * 0.3, 0.05), B * Vector3(0.9, 0.95, 0.95), 10, B.y * 1.3)
	if "antlers" in features:
		_add_antlers(head, Vector3(0, H.y * 0.8, H.z * 0.1), H.x * 0.5, H.y * 3.4, mat_detail)
	if "crown" in features:
		_add_crown(head, Vector3(0, H.y * 0.95, 0), H.x * 0.8)

	if "shell" in features:
		_add_shell(body, B)

	# Legs: front left/right, back left/right. Trot pairs FL+BR, FR+BL.
	var hip_h := body_y - B.y * 0.35
	var up_len := hip_h * 0.52
	var lo_len := hip_h * 0.48 - lr * 0.5
	var spots := [
		[Vector3(-B.x * 0.62, -B.y * 0.35, -B.z * 0.55), 0.0, true],
		[Vector3(B.x * 0.62, -B.y * 0.35, -B.z * 0.55), PI, true],
		[Vector3(-B.x * 0.62, -B.y * 0.35, B.z * 0.55), PI, false],
		[Vector3(B.x * 0.62, -B.y * 0.35, B.z * 0.55), 0.0, false],
	]
	for i in spots.size():
		var spot: Array = spots[i]
		var k := "leg%d" % i
		var hip := _piv(body, k + "_u", spot[0])
		var thick := lr * (1.55 if not spot[2] else 1.3)
		_ell(hip, limb_mat, Vector3(0, -up_len * 0.2, 0), Vector3(thick * 1.3, up_len * 0.55, thick * 1.5))
		_seg(hip, Vector3.ZERO, Vector3(0, -up_len, 0), thick, limb_mat)
		var knee := _piv(hip, k + "_l", Vector3(0, -up_len, 0))
		_seg(knee, Vector3.ZERO, Vector3(0, -lo_len, 0), lr, limb_mat)
		_ell(knee, mat_detail, Vector3(0, -lo_len - lr * 0.1, -lr * 0.35), Vector3(lr * 1.25, lr * 0.75, lr * 1.6))
		_legs.append([k, spot[1], spot[2]])

	# Tail.
	if tail_len > 0.0:
		var n := 4 if tail_len > 0.8 else 3
		var seg_len := tail_len / n
		var parent: Node3D = body
		var at := Vector3(0, B.y * 0.25, B.z * 0.92)
		var r0 := B.x * (0.45 if tail_len > 0.8 else 0.18)
		for i in n:
			var key := "tail%d" % i
			var droop := 0.45 if tail_len < 0.8 else 0.1
			var piv := _piv(parent, key, at, Vector3(droop if i == 0 else 0.08, 0, 0))
			var r := r0 * (1.0 - float(i) / n * 0.7)
			_seg(piv, Vector3.ZERO, Vector3(0, 0, seg_len), r, mat_skin)
			if "spines" in features and tail_len > 0.8:
				_cone(piv, Vector3(0, r * 0.8, seg_len * 0.5), Vector3(0, 1, 0.5), r * 0.4, r * 1.6, mat_detail)
			_tail.append(key)
			parent = piv
			at = Vector3(0, 0, seg_len)
		if tail_len > 0.8:
			_cone(parent, Vector3(0, 0, seg_len), Vector3(0, 0, 1), r0 * 0.5, seg_len * 0.6, mat_detail)

	if "wings" in features:
		_build_drake_wings(body, B)
	_maybe_breath()


## A tortoise's domed shell: plates, a rim, moss or crystals on top.
func _add_shell(body: Node3D, B: Vector3) -> void:
	var shell_c: Color = def.colors.get("shell", def.colors.get("detail", Color(0.4, 0.34, 0.24)))
	var sm := ArtStyle.creature(shell_c, {"paint_strength": 0.25, "rim_strength": 0.35, "specular_strength": 0.3})
	sm.next_pass = ArtStyle.outline(2.0 if def.get("boss", false) else 1.6)
	var plate := ArtStyle.creature(shell_c.lightened(0.18), {"paint_strength": 0.2, "rim_strength": 0.3})
	plate.next_pass = ArtStyle.outline(1.4)
	var R := B * Vector3(1.22, 1.15, 1.12)
	_ell(body, sm, Vector3(0, B.y * 0.45, 0.05), R)
	_ell(body, mat_detail, Vector3(0, B.y * 0.1, 0.05), Vector3(R.x * 1.03, B.y * 0.18, R.z * 1.03))
	for k in 7:
		var a := TAU * k / 7.0
		var at := Vector3(cos(a) * R.x * 0.55, B.y * 0.45 + R.y * 0.72, sin(a) * R.z * 0.55 + 0.05)
		var mi := _ell(body, plate, at, Vector3(R.x * 0.26, R.y * 0.12, R.z * 0.24))
		mi.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
	_ell(body, plate, Vector3(0, B.y * 0.45 + R.y * 0.98, 0.05), Vector3(R.x * 0.3, R.y * 0.1, R.z * 0.28))
	var top := Vector3(0, B.y * 0.45 + R.y * 0.55, 0.05)
	if "crystals" in features:
		_add_crystals(body, top, R * Vector3(0.75, 0.5, 0.75), 9, B.y * 1.6)
	if "moss" in features:
		_add_moss(body, top, R * Vector3(0.85, 0.55, 0.85), 9)
	if "flowers" in features:
		_add_flowers(body, top, R * Vector3(0.85, 0.55, 0.85), 7)


func _build_drake_wings(body: Node3D, B: Vector3) -> void:
	var span := B.z * 2.4
	var mem := ArtStyle.creature_cloth(def.colors.get("detail", Color(0.25, 0.2, 0.18)).lerp(def.colors.skin, 0.5),
		def.colors.get("glow", PALETTE_EMBER()), {"flutter_strength": 0.1, "darkest": 0.3, "shadow_fill": 0.9,
		"translucency": 1.4, "translucency_color": Color(1.0, 0.55, 0.32)})   # skin the sun shines through
	for side in [-1.0, 1.0]:
		var key := "wing_%s" % ("r" if side > 0 else "l")
		var w := _piv(body, key, Vector3(side * B.x * 0.65, B.y * 0.75, -B.z * 0.3), Vector3(0.15, 0, side * 0.5))
		var elbow := Vector3(side * span * 0.5, 0.05, -span * 0.08)
		_seg(w, Vector3.ZERO, elbow, B.x * 0.12, mat_skin)
		var tip := _piv(w, key + "_tip", elbow, Vector3(0, side * 0.2, -side * 0.25))
		var fingers := []
		for k in 3:
			var a := -0.25 + k * 0.55
			var f := Vector3(side * span * 0.55 * cos(a * 0.6), -0.05 - k * 0.05, span * 0.5 * sin(a) + span * 0.1)
			_seg(tip, Vector3.ZERO, f, B.x * 0.06, mat_skin)
			_cone(tip, f, f.normalized(), B.x * 0.05, B.x * 0.3, mat_detail)
			fingers.append(f)
		# Outer membrane between the fingers, inner membrane from the body to the elbow.
		var outer := [fingers[0], fingers[1], fingers[2], Vector3(side * -span * 0.15, -0.05, span * 0.45)]
		var mo := MeshInstance3D.new()
		mo.mesh = fan_mesh(Vector3.ZERO, outer)
		mo.material_override = mem
		tip.add_child(mo)
		var inner := [elbow, elbow + Vector3(0, -0.05, span * 0.4), Vector3(0, -0.05, span * 0.55), Vector3(0, -0.02, B.z * 0.4)]
		var mi := MeshInstance3D.new()
		mi.mesh = fan_mesh(Vector3.ZERO, inner)
		mi.material_override = mem
		w.add_child(mi)


static func PALETTE_EMBER() -> Color:
	return Color(1.0, 0.55, 0.2)


# --- Biped -----------------------------------------------------------------

func _build_biped() -> void:
	var T: Vector3 = shape.get("torso", Vector3(0.4, 0.4, 0.3))
	var ll: float = shape.get("leg_len", 0.6)
	var lr: float = shape.get("leg_r", 0.12)
	var al: float = shape.get("arm_len", 0.8)
	var ar: float = shape.get("arm_r", 0.1)
	var fist: float = shape.get("fist", 0.14)
	var hr: float = shape.get("head", 0.2)
	var hunch: float = shape.get("hunch", 0.15)
	var rocky: bool = shape.get("rocky", false)

	var root := _piv(self, "root", Vector3.ZERO)
	var hips := _piv(root, "hips", Vector3(0, ll + lr, 0))
	_ell(hips, mat_belly if not rocky else mat_skin, Vector3.ZERO, Vector3(T.x * 0.8, T.y * 0.42, T.z * 0.8))
	var torso := _piv(hips, "torso", Vector3(0, T.y * 0.15, 0), Vector3(-hunch, 0, 0))
	_ell(torso, mat_skin, Vector3(0, T.y * 0.9, 0), T)
	_ell(torso, mat_skin, Vector3(0, T.y * 1.35, -T.z * 0.05), T * Vector3(1.15, 0.72, 0.95))
	_ell(torso, mat_belly, Vector3(0, T.y * 0.85, -T.z * 0.35), T * Vector3(0.75, 0.75, 0.7))
	var head := _piv(torso, "head", Vector3(0, T.y * 1.8, -T.z * 0.35))
	_ell(head, mat_skin, Vector3(0, hr * 0.55, -hr * 0.2), Vector3(hr, hr * 0.95, hr))
	_ell(head, mat_belly, Vector3(0, hr * 0.35, -hr * 0.75), Vector3(hr * 0.7, hr * 0.55, hr * 0.45))
	var jaw := _piv(head, "jaw", Vector3(0, hr * 0.15, -hr * 0.3))
	_ell(jaw, mat_belly, Vector3(0, 0, -hr * 0.55), Vector3(hr * 0.6, hr * 0.25, hr * 0.5))
	_ell(head, mat_dark, Vector3(0, hr * 0.12, -hr * 0.95), Vector3(hr * 0.42, hr * 0.12, hr * 0.12))
	_eyes(head, Vector3(0, hr * 0.62, -hr * 0.98), hr * 0.38, hr * 0.15)
	_mouth_at(head, Vector3(0, hr * 0.3, -hr * 1.2))

	for side in [-1.0, 1.0]:
		var sk := "r" if side > 0 else "l"
		var sh := _piv(torso, "arm_" + sk, Vector3(side * T.x * 1.08, T.y * 1.55, 0), Vector3(0.05, 0, side * 0.18))
		_ell(sh, mat_skin, Vector3(0, -ar * 0.2, 0), Vector3.ONE * ar * 1.75)
		_seg(sh, Vector3.ZERO, Vector3(0, -al * 0.5, 0), ar * 1.15, mat_skin)
		var el := _piv(sh, "elbow_" + sk, Vector3(0, -al * 0.5, 0), Vector3(0.3, 0, 0))
		_seg(el, Vector3.ZERO, Vector3(0, -al * 0.5, 0), ar, mat_skin)
		var hand := _piv(el, "hand_" + sk, Vector3(0, -al * 0.5 - fist * 0.6, 0))
		_ell(hand, mat_detail if (rocky or "roots" in features) else mat_belly, Vector3.ZERO, Vector3(fist, fist * 1.05, fist * 1.1))
		if "claws_hand" in features:
			for k in 3:
				_cone(hand, Vector3((k - 1) * fist * 0.45, -fist * 0.6, -fist * 0.5), Vector3(0, -0.6, -1), fist * 0.12, fist * 0.9, mat_detail)
		if "roots" in features:
			for k in 3:
				var a := TAU * k / 3.0
				_seg(hand, Vector3(cos(a) * fist * 0.6, -fist * 0.5, sin(a) * fist * 0.6), Vector3(cos(a) * fist * 1.0, -fist * 1.6, sin(a) * fist * 0.9), fist * 0.12, mat_detail)
		var thigh := _piv(hips, "thigh_" + sk, Vector3(side * T.x * 0.55, 0, 0))
		_seg(thigh, Vector3.ZERO, Vector3(0, -ll * 0.5, 0), lr * 1.2, mat_skin)
		var knee := _piv(thigh, "knee_" + sk, Vector3(0, -ll * 0.5, 0))
		_seg(knee, Vector3.ZERO, Vector3(0, -ll * 0.5, 0), lr, mat_skin)
		_ell(knee, mat_detail if not rocky else mat_skin, Vector3(0, -ll * 0.5 - lr * 0.3, -lr * 0.6), Vector3(lr * 1.25, lr * 0.7, lr * 2.0))
		if "roots" in features:
			for k in 2:
				_seg(knee, Vector3((k - 0.5) * lr, -ll * 0.45, lr * 0.5), Vector3((k - 0.5) * lr * 3.0, -ll * 0.5 - lr * 0.6, lr * 2.5), lr * 0.25, mat_detail)
		_legs.append(sk)

	if "armor" in features:
		_add_armor(torso, head, T, hr, al, ar, ll, lr)
	if "blade" in features:
		_add_blade(pivots["hand_r"], fist, al * 1.15)
	if "hammer" in features:
		_add_hammer(pivots["hand_r"], fist, al * 1.3)
	if "crown" in features:
		_add_crown(head, Vector3(0, hr * 1.25, -hr * 0.2), hr * 0.85)
	if "cap" in features:
		_add_cap(head, hr)
	if "crystals" in features:
		_add_crystals(torso, Vector3(0, T.y * 1.45, T.z * 0.25), T * Vector3(1.1, 0.7, 0.9), 9, T.y * 1.2)
		for sk in ["l", "r"]:
			_add_crystals(pivots["arm_" + sk], Vector3.ZERO, Vector3.ONE * ar * 1.6, 3, T.y * 0.6)
	if "cape" in features:
		_add_cape(torso, T)
	if "fur" in features:
		_ell(torso, mat_skin, Vector3(0, T.y * 1.65, T.z * 0.2), T * Vector3(1.3, 0.55, 0.9))
		for side in [-1.0, 1.0]:
			_ell(pivots["arm_" + ("r" if side > 0 else "l")], mat_skin, Vector3(0, -al * 0.05, 0), Vector3.ONE * ar * 2.3)
	if "horns_straight" in features:
		_add_horns_straight(head, Vector3(0, hr * 0.95, -hr * 0.1), hr * 0.6, hr * 1.4, mat_detail)
	if "horns_small" in features:
		_add_horns_straight(head, Vector3(0, hr * 0.9, -hr * 0.2), hr * 0.55, hr * 0.8, mat_detail)
		for side in [-1.0, 1.0]:
			_cone(head, Vector3(side * hr * 0.9, hr * 0.6, -hr * 0.1), Vector3(side, 0.4, 0.3), hr * 0.18, hr * 0.7, mat_skin)
	if "antlers" in features:
		_add_antlers(head, Vector3(0, hr * 1.2, 0), hr * 0.6, hr * 4.5, mat_detail)
	if "seams" in features:
		_add_seams(torso, Vector3(0, T.y * 0.95, 0), T * 1.02, 12)
		for sk in ["l", "r"]:
			_add_seams(pivots["arm_" + sk], Vector3(0, -al * 0.25, 0), Vector3(ar * 1.15, al * 0.25, ar * 1.15), 3)
	if "rocks" in features:
		_add_rocks(torso, Vector3(0, T.y * 1.4, 0), T * Vector3(1.1, 0.75, 1.0), 9)
		for sk in ["l", "r"]:
			_add_rocks(pivots["arm_" + sk], Vector3.ZERO, Vector3.ONE * ar * 1.7, 3)
	if "moss" in features:
		_add_moss(torso, Vector3(0, T.y * 1.4, 0), T * Vector3(1.15, 0.75, 1.0), 10)
		_add_moss(head, Vector3(0, hr * 0.55, -hr * 0.2), Vector3.ONE * hr, 3)
	if "runes" in features:
		for k in 3:
			_add(torso, box_mesh(), mat_glow, Vector3((k - 1) * T.x * 0.35, T.y * (1.05 + (k % 2) * 0.2), -T.z * 0.98), Vector3(0.07, 0.16, 0.02), Vector3(0, 0, (k - 1) * 0.3))
	if "flowers" in features:
		_add_flowers(torso, Vector3(0, T.y * 1.4, 0), T * Vector3(1.15, 0.75, 1.0), 8)
	if "tail" in features:
		var parent: Node3D = hips
		var at := Vector3(0, 0, T.z * 0.7)
		for i in 4:
			var key := "tail%d" % i
			var piv := _piv(parent, key, at, Vector3(0.5 if i == 0 else -0.25, 0, 0))
			_seg(piv, Vector3.ZERO, Vector3(0, 0, ll * 0.35), lr * 0.35, mat_skin)
			_tail.append(key)
			parent = piv
			at = Vector3(0, 0, ll * 0.35)
		_cone(parent, Vector3(0, 0, ll * 0.35), Vector3(0, 0, 1), lr * 0.6, lr * 1.6, mat_glow if "seams" in features else mat_detail)


# --- Blob ------------------------------------------------------------------

func _build_blob() -> void:
	var R: float = shape.get("radius", 0.5)
	var root := _piv(self, "root", Vector3.ZERO)
	var body := _piv(root, "body", Vector3(0, R * 0.9, 0))
	_ell(body, mat_skin, Vector3.ZERO, Vector3(R, R * 0.9, R))
	_ell(body, mat_belly, Vector3(0, -R * 0.3, -R * 0.12), Vector3(R * 0.9, R * 0.6, R * 0.88))
	var face := _piv(body, "face", Vector3(0, R * 0.1, -R * 0.82))
	_eyes(face, Vector3(0, R * 0.22, -R * 0.02), R * 0.32, R * 0.14)
	var m := _piv(face, "mouth", Vector3(0, -R * 0.2, 0))
	_ell(m, mat_dark, Vector3.ZERO, Vector3(R * 0.3, R * 0.07, R * 0.12))
	_mouth_at(face, Vector3(0, -R * 0.2, -R * 0.2))
	if "flowers" in features:
		_add_flowers(body, Vector3.ZERO, Vector3(R, R * 0.9, R), 7)
	if "sprout" in features:
		var stem := _piv(body, "sprout", Vector3(0, R * 0.85, 0))
		_seg(stem, Vector3.ZERO, Vector3(0, R * 0.45, 0), R * 0.04, mat_belly)
		for side in [-1.0, 1.0]:
			_ell(stem, mat_belly, Vector3(side * R * 0.18, R * 0.45, 0), Vector3(R * 0.2, R * 0.04, R * 0.1), Vector3(0, 0, side * 0.4))
	if "eyes_many" in features:
		_scatter(body, Vector3.ZERO, Vector3(R, R * 0.9, R), 5, func(par: Node3D, p: Vector3, n: Vector3) -> void:
			if n.z > 0.3:
				return
			_ell(par, mat_eye, p, Vector3.ONE * R * 0.07), 0.2)
	if "bubbles" in features:
		var bm := ArtStyle.creature(def.colors.get("belly", Color(0.5, 0.55, 0.3)).lightened(0.15), {"specular_strength": 1.0, "specular_glossiness": 80.0, "rim_strength": 0.6})
		_scatter(body, Vector3.ZERO, Vector3(R, R * 0.9, R), 8, func(par: Node3D, p: Vector3, _n: Vector3) -> void:
			_ell(par, bm, p, Vector3.ONE * R * _rng.randf_range(0.06, 0.14)), 0.0)
	if "reeds" in features:
		_scatter(body, Vector3.ZERO, Vector3(R, R * 0.9, R), 7, func(par: Node3D, p: Vector3, n: Vector3) -> void:
			_seg(par, p, p + (n + Vector3(0, 1.5, 0)).normalized() * R * _rng.randf_range(0.5, 0.9), R * 0.02, mat_detail), 0.5)


func _anim_blob(delta: float) -> void:
	var R: float = shape.get("radius", 0.5)
	_phase += delta * (2.0 + 3.0 * clampf(_gait, 0.0, 1.5))
	var g := clampf(_gait * 1.5, 0.0, 1.0)
	var hop := absf(sin(_phase))
	var squash := pow(1.0 - hop, 4.0) * g
	var breath := sin(_t * 2.3) * 0.04
	var y := hop * R * 0.45 * g
	var sy := 1.0 - squash * 0.25 + breath + hop * 0.08 * g
	var sxz := 1.0 + squash * 0.18 - breath * 0.5
	var rot := Vector3(-0.15 * g, sin(_t * 0.5) * 0.2 * (1.0 - g), sin(_t * 1.3) * 0.05)
	var mouth_open := 0.0
	var z := 0.0

	if _is("slam"):
		if act_phase == 0:
			rot.x += 0.16 * wind
			z = 0.10 * R * wind
		match act_phase:
			0:
				sy *= 1.0 - 0.35 * wind
				sxz *= 1.0 + 0.22 * wind
			1, 2:
				var arc := sin(clampf((_act_t - _act_len.x) / (_act_len.y + _act_len.z * 0.4), 0.0, 1.0) * PI)
				y += arc * R * 1.1
				sy *= 1.0 + 0.3 * arc - (0.4 if act_phase == 2 and act_pt > 0.4 else 0.0)
				sxz *= 1.0 - 0.15 * arc + (0.35 if act_phase == 2 and act_pt > 0.4 else 0.0)
				z = -0.2 * R
			3:
				sy *= 1.0 - 0.2 * strike
				sxz *= 1.0 + 0.15 * strike
		mouth_open = wind
	elif _is("spit"):
		sy *= 1.0 + 0.15 * wind
		sxz *= 1.0 + 0.12 * wind
		rot.x += 0.25 * wind - 0.35 * strike
		mouth_open = maxf(wind, strike)
	elif _is("alert"):
		sy *= 1.0 + 0.2 * maxf(wind, strike)
		mouth_open = strike
	sy *= 1.0 - flinch * 0.25
	sxz *= 1.0 + flinch * 0.15
	_pose("body", rot, Vector3(0, y - (1.0 - sy) * R * 0.9, z))
	var b: Node3D = pivots["body"]
	b.scale = Vector3(sxz, sy, sxz)
	var m: Node3D = pivots["mouth"]
	m.scale = Vector3(1.0 + mouth_open * 0.2, 1.0 + mouth_open * 3.5, 1.0)
	if pivots.has("sprout"):
		_pose("sprout", Vector3(sin(_t * 2.0) * 0.15 + (1.0 - sy) * 0.6, 0, cos(_t * 1.7) * 0.15))


# --- Flyer -----------------------------------------------------------------

func _build_flyer() -> void:
	var B: Vector3 = shape.get("body", Vector3(0.2, 0.2, 0.4))
	var span: float = shape.get("span", 1.0)
	var style: String = shape.get("style", "bird")
	var root := _piv(self, "root", Vector3.ZERO)
	var body := _piv(root, "body", Vector3.ZERO)
	match style:
		"orb":
			var core := ArtStyle.glow(def.colors.get("belly", Color(0.6, 0.85, 1.0)), 2.6)
			_ell(body, core, Vector3.ZERO, Vector3.ONE * B.x * 0.75)
			var shell := ArtStyle.creature(def.colors.skin, {"rim_strength": 1.0, "rim_sun_bias": 0.2, "specular_strength": 1.0,
				"specular_glossiness": 80.0, "rim_color": def.colors.get("detail", Color.WHITE)})
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				var mi := _add(body, crystal_mesh(), shell, Vector3(cos(a), 0.0, sin(a)) * B.x * 0.55, Vector3(B.x * 0.35, B.x * 0.95, B.x * 0.35))
				mi.rotation = Vector3(sin(a) * 0.5, 0, -cos(a) * 0.5)
			_eyes(body, Vector3(0, B.x * 0.1, -B.x * 0.78), B.x * 0.22, B.x * 0.1)
			_mouth_at(body, Vector3(0, 0, -B.x))
			var orbit := _piv(body, "orbit", Vector3.ZERO)
			var cm := crystal_mat(def.colors.get("detail", Color(0.55, 0.9, 1.0)))
			for k in 6:
				var a := TAU * k / 6.0
				var mi := _add(orbit, crystal_mesh(), cm, Vector3(cos(a), (k % 2) * 0.3 - 0.15, sin(a)) * span, Vector3(0.06, 0.22, 0.06))
				mi.rotation = Vector3(0.3, a, 0.4)
			var orbit2 := _piv(body, "orbit2", Vector3.ZERO, Vector3(0.9, 0, 0.4))
			for k in 4:
				var a := TAU * k / 4.0
				_add(orbit2, crystal_mesh(), cm, Vector3(cos(a), 0, sin(a)) * span * 0.7, Vector3(0.04, 0.14, 0.04))
			return
		"bat":
			# Furry body, big ears, leathery wings on finger bones.
			_ell(body, mat_skin, Vector3.ZERO, B)
			_ell(body, mat_belly, Vector3(0, -B.y * 0.3, -B.z * 0.15), B * Vector3(0.8, 0.65, 0.75))
			var head := _piv(body, "head", Vector3(0, B.y * 0.25, -B.z * 0.95))
			var hr := B.x * 0.8
			_ell(head, mat_skin, Vector3.ZERO, Vector3(hr, hr * 0.9, hr))
			_ell(head, mat_belly, Vector3(0, -hr * 0.25, -hr * 0.75), Vector3(hr * 0.5, hr * 0.4, hr * 0.4))
			for side in [-1.0, 1.0]:
				_cone(head, Vector3(side * hr * 0.55, hr * 0.6, 0), Vector3(side * 0.45, 1, 0.15), hr * 0.38, hr * 1.5, mat_skin)
				_cone(head, Vector3(side * hr * 0.25, -hr * 0.45, -hr * 0.85), Vector3(0, -1, -0.2), hr * 0.07, hr * 0.35, ArtStyle.creature(Color(0.92, 0.9, 0.82)))
			_eyes(head, Vector3(0, hr * 0.2, -hr * 0.85), hr * 0.55, hr * 0.2)
			_mouth_at(head, Vector3(0, -hr * 0.3, -hr * 1.1))
			var mem := ArtStyle.creature_cloth(def.colors.get("detail", def.colors.skin.darkened(0.3)), def.colors.get("eye", Color(1, 0.5, 0.4)),
				{"translucency": 0.8, "rim_strength": 0.6, "flutter_strength": 0.05})
			for side in [-1.0, 1.0]:
				var sk := "r" if side > 0 else "l"
				var w := _piv(body, "wing_" + sk, Vector3(side * B.x * 0.7, B.y * 0.3, -B.z * 0.25))
				var elbow := Vector3(side * span * 0.45, 0.02, -B.z * 0.3)
				_seg(w, Vector3.ZERO, elbow, B.x * 0.1, mat_skin)
				var mi := MeshInstance3D.new()
				mi.mesh = fan_mesh(Vector3.ZERO, [elbow, Vector3(side * span * 0.32, 0, span * 0.32), Vector3(side * span * 0.05, 0, span * 0.3)])
				mi.material_override = mem
				w.add_child(mi)
				var tip := _piv(w, "wing_" + sk + "_tip", elbow)
				var fingers := [Vector3(side * span * 0.55, 0.04, span * 0.02), Vector3(side * span * 0.55, 0, span * 0.3), Vector3(side * span * 0.2, 0, span * 0.42)]
				for f: Vector3 in fingers:
					_seg(tip, Vector3.ZERO, f, B.x * 0.06, mat_skin)
				var mt := MeshInstance3D.new()
				mt.mesh = fan_mesh(Vector3.ZERO, [fingers[0], fingers[1], fingers[2], Vector3(-side * span * 0.13, 0, span * 0.33)])
				mt.material_override = mem
				tip.add_child(mt)
				_cone(tip, Vector3.ZERO, Vector3(0, 0.6, -1), B.x * 0.07, B.x * 0.4, mat_detail)
		"moth":
			_ell(body, mat_skin, Vector3(0, 0, 0.05), B)
			_ell(body, mat_belly, Vector3(0, -B.y * 0.1, B.z * 0.8), B * Vector3(0.85, 0.8, 1.0))
			var head := _piv(body, "head", Vector3(0, B.y * 0.1, -B.z * 0.95))
			_ell(head, mat_skin, Vector3.ZERO, Vector3.ONE * B.x * 0.8)
			_eyes(head, Vector3(0, B.x * 0.15, -B.x * 0.45), B.x * 0.45, B.x * 0.3)
			_mouth_at(head, Vector3(0, 0, -B.x))
			if "antennae" in features:
				for side in [-1.0, 1.0]:
					var tip := Vector3(side * B.x * 1.6, B.x * 2.4, -B.x * 1.6)
					_seg(head, Vector3(side * B.x * 0.3, B.x * 0.5, -B.x * 0.3), tip, 0.012, mat_detail)
					_ell(head, mat_eye, tip, Vector3.ONE * 0.04)
			var wing_mat := ArtStyle.creature_cloth(def.colors.get("detail", Color(0.7, 0.85, 1.0)), def.colors.get("eye", Color(0.6, 0.9, 1.0)),
				{"translucency": 1.0, "rim_strength": 0.8, "flutter_strength": 0.0})
			for side in [-1.0, 1.0]:
				var sk := "r" if side > 0 else "l"
				var w := _piv(body, "wing_" + sk, Vector3(side * B.x * 0.6, B.y * 0.4, -B.z * 0.2))
				var wm := MeshInstance3D.new()
				wm.mesh = disc_mesh(span * 0.5, span * 0.42, Vector3(side * span * 0.5, 0, -span * 0.1))
				wm.material_override = wing_mat
				w.add_child(wm)
				var tip := _piv(w, "wing_" + sk + "_tip", Vector3(side * B.x * 0.2, -0.02, B.z * 0.4))
				var wm2 := MeshInstance3D.new()
				wm2.mesh = disc_mesh(span * 0.36, span * 0.3, Vector3(side * span * 0.32, 0, span * 0.25))
				wm2.material_override = wing_mat
				tip.add_child(wm2)
				_ell(w, mat_glow if def.colors.has("glow") else mat_eye, Vector3(side * span * 0.55, 0.01, -span * 0.12), Vector3(span * 0.08, 0.01, span * 0.08))
		_:
			# Bird.
			_ell(body, mat_skin, Vector3.ZERO, B)
			_ell(body, mat_belly, Vector3(0, -B.y * 0.35, -B.z * 0.2), B * Vector3(0.8, 0.6, 0.75))
			var neck := _piv(body, "neck", Vector3(0, B.y * 0.35, -B.z * 0.8))
			if "ruff" in features:
				_ell(neck, mat_skin, Vector3(0, 0, 0.05), Vector3(B.x * 0.85, B.y * 0.7, B.x * 0.7))
				_ell(neck, mat_skin, Vector3(0, -0.02, 0.08), Vector3(B.x * 1.0, B.y * 0.5, B.x * 0.8))
			_seg(neck, Vector3.ZERO, Vector3(0, B.y * 0.4, -B.z * 0.4), B.x * 0.25, mat_belly)
			var head := _piv(neck, "head", Vector3(0, B.y * 0.45, -B.z * 0.45))
			_ell(head, mat_belly, Vector3.ZERO, Vector3(B.x * 0.45, B.x * 0.45, B.x * 0.55))
			_cone(head, Vector3(0, -B.x * 0.05, -B.x * 0.4), Vector3(0, -0.35, -1), B.x * 0.18, B.x * 0.6, mat_detail)
			_eyes(head, Vector3(0, B.x * 0.15, -B.x * 0.3), B.x * 0.32, B.x * 0.08)
			_mouth_at(head, Vector3(0, -B.x * 0.1, -B.x * 0.9))
			# Tail fan.
			var tail := _piv(body, "tail0", Vector3(0, 0, B.z * 0.85))
			_tail.append("tail0")
			_ell(tail, mat_skin, Vector3(0, 0, B.z * 0.4), Vector3(B.x * 1.1, B.y * 0.12, B.z * 0.55))
			# Talons tucked under.
			for side in [-1.0, 1.0]:
				var leg := _piv(body, "talon_" + ("r" if side > 0 else "l"), Vector3(side * B.x * 0.4, -B.y * 0.7, B.z * 0.1), Vector3(-0.9, 0, 0))
				_seg(leg, Vector3.ZERO, Vector3(0, -B.y * 0.7, 0), B.x * 0.09, mat_detail)
				for k in 3:
					_cone(leg, Vector3(0, -B.y * 0.7, 0), Vector3((k - 1) * 0.5, -0.4, -1), B.x * 0.05, B.x * 0.35, mat_detail)
			var feather := ArtStyle.creature_cloth(def.colors.skin, def.colors.skin.darkened(0.35), {"flutter_strength": 0.15})
			for side in [-1.0, 1.0]:
				var sk := "r" if side > 0 else "l"
				var w := _piv(body, "wing_" + sk, Vector3(side * B.x * 0.8, B.y * 0.35, -B.z * 0.2))
				var mi := MeshInstance3D.new()
				mi.mesh = disc_mesh(span * 0.27, B.z * 0.62, Vector3(side * span * 0.25, 0, B.z * 0.2))
				mi.material_override = feather
				w.add_child(mi)
				_seg(w, Vector3.ZERO, Vector3(side * span * 0.5, 0, -B.z * 0.2), B.x * 0.11, mat_skin)
				var tip := _piv(w, "wing_" + sk + "_tip", Vector3(side * span * 0.48, 0, -B.z * 0.15))
				var mo := MeshInstance3D.new()
				mo.mesh = disc_mesh(span * 0.3, B.z * 0.5, Vector3(side * span * 0.24, 0.01, B.z * 0.32))
				mo.material_override = feather
				tip.add_child(mo)
				for k in 4:
					var a := float(k) / 3.0
					_cone(tip, Vector3(side * span * (0.42 - a * 0.2), 0.0, B.z * (0.2 + a * 0.35)), Vector3(side * 0.7, 0, 1), B.x * 0.05, B.z * 0.6, mat_skin)


func _anim_flyer(delta: float) -> void:
	var style: String = shape.get("style", "bird")
	var d := _death()
	var g := clampf(_gait, 0.0, 1.3)
	var moth := style == "moth"
	var bat := style == "bat"
	var r := motion.ready()
	var b := motion.blow()
	var rate := 15.0 if moth else (11.0 if bat else 6.0 + 1.5 * g)
	rate /= maxf(sqrt(size), 0.8) if not moth else 1.0
	# A bird at speed beats a few times, then holds its wings out and glides.
	var glide := 0.0
	if style == "bird" and action == &"":
		glide = smoothstep(0.35, 0.8, sin(_t * 0.9 + float(get_instance_id() % 7))) * smoothstep(0.3, 0.8, g)
	var before := sin(_phase)
	_phase += delta * rate * (1.0 + 0.5 * r * float(act_phase == 0))
	# Down hard, up easy.
	var flap := sin(_phase + 0.35 * sin(_phase))
	var rise := cos(_phase)
	if before > 0.0 and sin(_phase) <= 0.0 and not moth and not dead and style != "orb" and glide < 0.5:
		sound_beat.emit(&"wing", clampf(0.2 + 0.25 * size, 0.0, 1.0))
	var amp := (0.62 if moth else (0.85 if bat else 0.62)) * (1.0 - d) * (1.0 - glide)
	var body_rot := Vector3(-0.15 * g, 0, -clampf(turn_rate * 0.14, -0.6, 0.6))
	var body_pos := Vector3(0, -flap * (0.03 if moth else 0.07) * (1.0 - glide), 0)
	var neck := Vector3(0.14 * g, motion._glance(_t * 0.6) * 0.4 * (1.0 - g), 0)
	var head := Vector3(0.05 * flap, 0, 0)
	var fold := 0.0
	var reach := 0.0          # talons out
	var jaw := 0.0
	var open := 0.0           # wings thrown wide

	if _is("dive"):
		# Checks in the air with wings high, folds and drops on it, then the
		# feet swing out in front and the wings brake.
		var late := motion.blow(_act_len.y * 0.45)
		body_rot.x += 0.50 * r - 0.75 * b * (1.0 - late) + 0.45 * late * b
		body_pos += Vector3(0, 0.18 * r, 0.12 * r)
		fold = b * (1.0 - late * 0.85)
		open = r * float(act_phase == 0) + late * b * 0.9
		reach = 0.35 * r + late * b
		amp *= 1.0 - 0.75 * maxf(b, 0.4 * r)
		neck.x += -0.35 * r + 0.55 * b * (1.0 - late) - 0.25 * late
		jaw = 0.5 * maxf(r * 0.6, b)
	elif _is("spit"):
		body_rot.x += 0.42 * r - 0.35 * b
		body_pos.z += 0.14 * r - 0.24 * b
		head.x += 0.25 * r - 0.30 * motion.blow(0.03)
		jaw = b
		open = 0.5 * r
	elif _is("slam"):
		body_pos.y += 0.38 * r - 0.42 * b
		body_rot.x += 0.35 * r - 0.25 * b
		open = r * 0.9
		amp *= 1.0 + 0.5 * b
	elif _is("alert"):
		amp *= 1.25
		open = 0.6 * r
		body_rot.x += 0.4 * maxf(r, b)
		jaw = b
	var upright := 0.0
	if perched > 0.0 and not dead:
		amp *= 1.0 - perched
		fold = maxf(fold, 0.98 * perched)
		body_rot = body_rot.lerp(Vector3(0.30, 0, 0), perched)
		body_pos = body_pos.lerp(Vector3(0, 0.012 * sin(_t * 1.6), 0), perched)
		neck = neck.lerp(Vector3(-0.12, motion._glance(_t * 0.8) * 0.8, 0), perched)
		reach = maxf(reach, 0.62 * perched)
		upright = float(shape.get("upright", 0.0)) * perched      # owls sit tall, over their feet
		body_rot.x += 0.60 * upright
		neck.x -= 0.72 * upright
		body_pos.y += 0.10 * upright
	body_rot.x += flinch * 0.5
	body_rot.z += flinch * 0.35 * fall_side
	body_pos += Vector3(0, -flinch * 0.12, flinch * 0.2)
	# Death: the flapping stops (amp above); MobDeath tumbles the body.
	_pose("root")
	_pose("body", body_rot, body_pos)
	_pose("jaw", Vector3(-jaw * 0.7, 0, 0))

	if style == "orb":
		_anim_orb(delta, d, r, b)
		return
	var lift := maxf(rise, 0.0)      # on the way up the hand folds in
	for sk: String in ["l", "r"]:
		var sgn := 1.0 if sk == "r" else -1.0
		var a := flap * amp + 0.10 + 0.12 * glide + 0.70 * open - fold * 0.15
		var pitch := (0.22 * rise * amp if not moth else 0.0) - 0.15 * open - 0.10 * perched - 0.42 * upright
		# folding sweeps a wing back along the body, never forward past the head
		_pose("wing_" + sk, Vector3(pitch, sgn * (fold * -0.72 - 0.12 * open), sgn * a))
		var hand := sin(_phase - (0.6 if moth else 0.95)) * amp * 0.75
		if moth:
			_pose("wing_" + sk + "_tip", Vector3(0, -sgn * 0.1 * open, sgn * (hand * 0.35)))
		else:
			_pose("wing_" + sk + "_tip", Vector3(0, sgn * (fold * -0.90 - 0.18 * perched - 0.35 * lift * amp), sgn * (hand - 0.45 * lift * amp - fold * 0.25 + 0.1 * glide)))
	_pose("neck", neck)
	_pose("head", head)
	_pose("tail0", Vector3(sin(_phase * 0.5) * 0.06 - 0.3 * fold + 0.45 * reach, clampf(turn_rate * 0.15, -0.4, 0.4), 0))
	for sk in ["l", "r"]:
		_pose("talon_" + sk, Vector3(-0.95 * (1.0 - reach) + 0.75 * reach - 1.45 * upright, 0, 0))
		_pose("hind_" + sk, Vector3(-0.35 * g - 0.3 * fold + sin(_t * 1.7) * 0.06, 0, 0))


## A wisp: shards drawn in tight for the wind-up, flung out by the blow.
func _anim_orb(delta: float, d: float, r: float, b: float) -> void:
	var o: Node3D = pivots["orbit"]
	var o2: Node3D = pivots["orbit2"]
	var spin := 0.9 + r * 9.0 + 3.0 * b
	o.rotation.y += delta * spin * (1.0 - d)
	o2.rotation.y -= delta * spin * 1.3 * (1.0 - d)
	var burst := 0.95 if _is("slam") else 0.35
	var spread := 1.0 - r * 0.48 + b * burst + flinch * 0.35 + sin(_t * 1.7) * 0.04
	o.scale = Vector3.ONE * maxf(spread * (1.0 - d * 0.7), 0.05)
	o2.scale = Vector3.ONE * maxf((1.0 - r * 0.6 + b * burst * 0.7) * (1.0 - d * 0.7), 0.05)
	var body: Node3D = pivots["body"]
	body.position.y += sin(_t * 2.0) * 0.1
	body.rotation.y += motion._glance(_t * 0.5) * 0.25 * (1.0 - _gait)
	for i in 3:
		_pose("tail%d" % i, Vector3(-0.30 * _gait * 0.6 + sin(_t * 1.9 - i * 0.9) * 0.10 + 0.2 * r, sin(_t * 1.2 - i) * 0.08, sin(_t * 1.5 - i * 0.8) * 0.08))
	var throwing := _is("spit")
	for sk in ["l", "r"]:
		var sgn := 1.0 if sk == "r" else -1.0
		var lead := 1.0 if sk == "r" or not throwing else 0.35
		_pose("claw_" + sk, Vector3((1.5 * r + 1.1 * b) * lead + sin(_t * 1.6 + sgn) * 0.08, 0, sgn * (0.55 * r + 0.25 * b) * lead))
		_pose("pincer_" + sk, Vector3((0.9 * r - 0.3 * b) * lead + sin(_t * 1.6 + sgn - 0.7) * 0.10, 0, 0))


# --- Serpent ---------------------------------------------------------------

func _build_serpent() -> void:
	var n: int = shape.get("segments", 10)
	var r: float = shape.get("radius", 0.2)
	var sp: float = shape.get("spacing", 0.4)
	var root := _piv(self, "root", Vector3.ZERO)
	var mid := _piv(root, "mid", Vector3(0, r, 0))
	_ell(mid, mat_skin, Vector3.ZERO, Vector3(r, r * 0.9, sp * 0.75))
	_ell(mid, mat_belly, Vector3(0, -r * 0.3, 0), Vector3(r * 0.85, r * 0.6, sp * 0.7))
	# Front: neck segments, then the head.
	var parent: Node3D = mid
	for i in 3:
		var key := "f%d" % i
		var p := _piv(parent, key, Vector3(0, 0, -sp))
		var rr := r * (1.0 - i * 0.06)
		_ell(p, mat_skin, Vector3.ZERO, Vector3(rr, rr * 0.9, sp * 0.75))
		_ell(p, mat_belly, Vector3(0, -rr * 0.3, 0), Vector3(rr * 0.85, rr * 0.6, sp * 0.7))
		_cone(p, Vector3(0, rr * 0.75, 0), Vector3(0, 1, 0.4), rr * 0.18, rr * 0.5, mat_detail)
		_front.append(key)
		if "legs" in features and i > 0:
			_add_seg_legs(p, key, rr, -i)
		parent = p
	var head := _piv(parent, "head", Vector3(0, 0, -sp * 0.8))
	_ell(head, mat_skin, Vector3(0, 0, -r * 0.5), Vector3(r * 1.25, r * 0.8, r * 1.6))
	var jaw := _piv(head, "jaw", Vector3(0, -r * 0.35, 0))
	_ell(jaw, mat_belly, Vector3(0, 0, -r * 0.8), Vector3(r * 0.95, r * 0.3, r * 1.3))
	_eyes(head, Vector3(0, r * 0.4, -r * 1.0), r * 0.75, r * 0.2)
	_cone(jaw, Vector3(-r * 0.4, r * 0.15, -r * 1.7), Vector3(0, 1, 0), r * 0.08, r * 0.45, ArtStyle.creature(Color(0.9, 0.88, 0.8)))
	_cone(jaw, Vector3(r * 0.4, r * 0.15, -r * 1.7), Vector3(0, 1, 0), r * 0.08, r * 0.45, ArtStyle.creature(Color(0.9, 0.88, 0.8)))
	_mouth_at(head, Vector3(0, -r * 0.2, -r * 2.0))
	if "frill" in features:
		var frill := ArtStyle.creature_cloth(def.colors.get("detail", Color(0.6, 0.3, 0.3)), def.colors.get("eye", Color(1, 0.8, 0.3)), {"flutter_strength": 0.05})
		for side in [-1.0, 1.0]:
			var f := _piv(head, "frill_" + ("r" if side > 0 else "l"), Vector3(side * r * 0.9, r * 0.2, r * 0.3), Vector3(0, 0, side * 0.3))
			var pts := []
			for k in 6:
				var a := -1.2 + k * 0.48
				pts.append(Vector3(side * r * 2.2 * cos(a * 0.8), r * 2.0 * sin(a), r * 0.6))
			var mi := MeshInstance3D.new()
			mi.mesh = fan_mesh(Vector3.ZERO, pts)
			mi.material_override = frill
			f.add_child(mi)
	if "legs" in features:
		_add_seg_legs(mid, "mid", r, 0)
	if "mandibles" in features:
		for side in [-1.0, 1.0]:
			_cone(head, Vector3(side * r * 0.6, -r * 0.2, -r * 1.5), Vector3(-side * 0.5, 0, -1), r * 0.16, r * 1.1, mat_detail)
	if "plates" in features:
		_ell(mid, mat_detail, Vector3(0, r * 0.45, 0), Vector3(r * 1.1, r * 0.5, sp * 0.6))
	# Back: the tail.
	parent = mid
	var nb := n - 4
	for i in nb:
		var key := "b%d" % i
		var p := _piv(parent, key, Vector3(0, 0, sp))
		var rr := r * (1.0 - float(i + 1) / (nb + 1) * 0.85)
		_ell(p, mat_skin, Vector3.ZERO, Vector3(rr, rr * 0.9, sp * 0.75))
		_ell(p, mat_belly, Vector3(0, -rr * 0.3, 0), Vector3(rr * 0.85, rr * 0.6, sp * 0.7))
		if i % 2 == 0:
			_cone(p, Vector3(0, rr * 0.75, 0), Vector3(0, 1, 0.4), rr * 0.18, rr * 0.5, mat_detail)
		_segments.append(key)
		if "legs" in features and i < nb - 1:
			_add_seg_legs(p, key, maxf(rr, r * 0.55), i + 1)
		parent = p
	_cone(parent, Vector3(0, 0, sp * 0.4), Vector3(0, 0, 1), r * 0.12, sp * 0.8, mat_skin)


## Centipede legs on one serpent segment: a jointed pair, gaits ripple
## down the body.
func _add_seg_legs(seg: Node3D, key: String, rr: float, index: int) -> void:
	for side in [-1.0, 1.0]:
		var k := "%s_leg%s" % [key, "r" if side > 0 else "l"]
		var hip := _piv(seg, k, Vector3(side * rr * 0.75, -rr * 0.25, 0))
		var knee_at := Vector3(side * rr * 1.5, rr * 0.15, 0)
		_seg(hip, Vector3.ZERO, knee_at, rr * 0.13, mat_detail)
		_seg(hip, knee_at, Vector3(side * rr * 2.0, -rr * 0.75, 0), rr * 0.1, mat_detail)
		_cone(hip, Vector3(side * rr * 2.0, -rr * 0.75, 0), Vector3(side * 0.2, -1, 0), rr * 0.08, rr * 0.3, mat_detail)
		_seg_legs.append([k, index, side])
		if "plates" in features and side > 0:
			_ell(seg, mat_detail, Vector3(0, rr * 0.5, 0), Vector3(rr * 1.05, rr * 0.45, rr * 1.0))


func _anim_serpent(delta: float) -> void:
	var sp: float = shape.get("spacing", 0.4)
	var n: int = shape.get("segments", 10)
	_step_phase(delta, sp * n * 0.6, 1.2)
	var g := clampf(_gait, 0.0, 1.3)
	var d := _death()
	var rear := lerpf(1.0, 0.35, clampf(g, 0.0, 1.0)) * (1.0 - d)
	var sway := sin(_t * 0.9) * 0.25 * (1.0 - g)
	var lunge_back := 0.0
	var jaw := 0.05
	var frill := 0.2

	rear += 0.35 * float(shape.get("tall", 0.0)) * (1.0 - d)
	var f_rot := [Vector3(-0.55 * rear, sway, 0), Vector3(-0.3 * rear, sway * 0.5, 0), Vector3(0.1 * rear, -sway, 0)]
	var head_rot := Vector3(0.75 * rear, -sway * 0.5, 0)
	if _is("strike"):
		# Draws its neck back into an S, still and tight; then the bends shoot
		# straight one after another and the jaws close at full stretch.
		var r := motion.ready()
		var b0 := motion.blow()
		var b1 := motion.blow(0.015)
		var b2 := motion.blow(0.03)
		var side := 1.0 if motion.left_turn else -1.0
		f_rot[0] += Vector3(-0.62 * r + 0.62 * b0, side * (0.55 * r - 0.10 * b0), 0)
		f_rot[1] += Vector3(-0.50 * r + 0.50 * b1, side * (-1.05 * r + 0.15 * b1), 0)
		f_rot[2] += Vector3(0.85 * r - 0.35 * b2, side * (0.70 * r - 0.05 * b2), 0)
		head_rot += Vector3(0.10 * r - 0.55 * b2, side * -0.22 * r, 0)
		jaw += 1.05 * smoothstep(0.5, 1.0, motion.ready(0.05)) * (1.0 - smoothstep(0.6, 1.0, b2)) + 0.75 * float(act_phase == 1) + 0.12 * b2
		frill = 0.2 + r * 0.9 + b0 * 0.5
		lunge_back = 0.32 * r - 0.28 * b0
		# a cobra strikes from where it stands: chest high, never along the ground
		var tall: float = shape.get("tall", 0.0)
		f_rot[0].x -= 0.30 * tall * b0
		f_rot[2].x -= 0.40 * tall * b2
		head_rot.x += 0.35 * tall * b2
	elif _is("spit"):
		# Rises as high as it can, hood wide open, and throws its head right back
		# with the jaws gaping at the sky; swings it down and sprays, sweeping
		# from side to side, without ever leaving its place.
		var r := motion.ready()
		var b := motion.blow(0.02)
		var sweep := sin(_act_t * 13.0) * 0.30 * b * float(act_phase >= 1)
		f_rot[0] += Vector3(-0.42 * r + 0.02 * b, 0, 0)
		f_rot[1] += Vector3(-0.42 * r + 0.20 * b, sweep * 0.4, 0)
		f_rot[2] += Vector3(-0.55 * r + 0.28 * b, sweep * 0.5, 0)
		head_rot += Vector3(-0.95 * r + 0.05 * b, sweep, 0)
		jaw += 0.95 * smoothstep(0.3, 0.9, r) + 0.75 * b * float(act_phase < 3)
		frill = 0.2 + 1.25 * maxf(r, b)
		lunge_back = 0.16 * r - 0.06 * b
	elif _is("alert"):
		var a := maxf(wind, strike)
		f_rot[0].x -= 0.35 * a
		jaw += 0.6 * strike
		frill = 1.0 * a + 0.2
	f_rot[0].x += flinch * 0.3
	head_rot.x += flinch * 0.3

	var wave: float = shape.get("wave", 1.0)
	_pose("root", Vector3.ZERO, Vector3(0, 0, lunge_back))
	_pose("mid", Vector3(0, sin(_phase) * 0.25 * (0.4 + g) * wave, 0))
	for i in _front.size():
		# Written as "minus is up"; a pivot that points along -Z lifts with plus.
		var fr: Vector3 = f_rot[i]
		_pose(_front[i], Vector3(-fr.x, fr.y, fr.z) + Vector3(0, sin(_phase + (i + 1) * 0.7) * 0.18 * g * wave, 0))
	# Centipede legs: a wave of steps running back along the body.
	var step := _t * 3.0 + _phase * 3.5
	for L: Array in _seg_legs:
		var ph := step - float(L[1]) * 0.9 + (PI if L[2] > 0 else 0.0)
		var lift := maxf(0.0, sin(ph)) * 0.35 * (0.25 + g)
		_pose(L[0], Vector3(0, cos(ph) * 0.45 * (0.25 + g) * float(L[2]), float(L[2]) * lift * (1.0 - d)))
	_pose("head", Vector3(-head_rot.x, head_rot.y, head_rot.z))
	_pose("jaw", Vector3(-jaw, 0, 0))
	for sk in ["l", "r"]:
		var sgn := 1.0 if sk == "r" else -1.0
		_pose("frill_" + sk, Vector3(0, -sgn * (frill - 0.2) * 0.8, 0))
		if "hood1_l" in pivots:      # half shut while nothing is the matter, wide when it means you
			var shut := clampf(0.62 - 0.70 * frill, 0.0, 0.62) + 0.5 * d
			for i in 3:
				_pose("hood%d_%s" % [i, sk], Vector3(0, 0, -sgn * (shut + 0.03 * sin(_t * 1.7 - i))))
	for i in _segments.size():
		var amp := 0.32 * (0.35 + g) * (1.0 - d * 0.6) * wave
		_pose(_segments[i], Vector3(0, sin(_phase - (i + 1) * 0.75) * amp, 0))


# --- Arachnid --------------------------------------------------------------

func _build_arachnid() -> void:
	var P: int = shape.get("pairs", 4)
	var th: float = shape.get("thorax", 0.3)
	var A: Vector3 = shape.get("abdomen", Vector3(0.4, 0.35, 0.5))
	var hh: float = shape.get("hip_h", 0.5)
	var lr: float = shape.get("leg_r", 0.05)
	var F: float = shape.get("femur", 0.5)
	var flat: bool = shape.get("flat", false)
	var root := _piv(self, "root", Vector3.ZERO)
	var body := _piv(root, "body", Vector3(0, hh, 0))
	_ell(body, mat_skin, Vector3.ZERO, Vector3(th, th * 0.65, th * 1.1))
	var head := _piv(body, "head", Vector3(0, th * 0.05, -th * 1.05))
	_ell(head, mat_skin, Vector3.ZERO, Vector3(th * 0.62, th * 0.5, th * 0.5))
	_eyes(head, Vector3(0, th * 0.22, -th * 0.38), th * 0.22, th * 0.11)
	if "eyes_many" in features:
		for k in 4:
			var x := (float(k) - 1.5) * th * 0.16
			_ell(head, mat_eye, Vector3(x, th * 0.38, -th * 0.25), Vector3.ONE * th * 0.06)
	for side in [-1.0, 1.0]:
		var fang := _piv(head, "fang_" + ("r" if side > 0 else "l"), Vector3(side * th * 0.18, -th * 0.2, -th * 0.35))
		_cone(fang, Vector3.ZERO, Vector3(0, -1, -0.3), th * 0.07, th * 0.4, mat_detail)
	_mouth_at(head, Vector3(0, -th * 0.15, -th * 0.6))

	var abd := _piv(body, "abdomen", Vector3(0, th * 0.15, th * 0.95), Vector3(0.0 if flat else -0.25, 0, 0))
	if flat:
		for k in 4:
			var t := float(k) / 3.0
			_ell(abd, mat_skin, Vector3(0, 0, A.z * (0.3 + t * 1.2)), Vector3(A.x * (1.0 - t * 0.35), A.y, A.z * 0.42))
	else:
		_ell(abd, mat_skin, Vector3(0, A.y * 0.3, A.z * 0.9), A)
	if "markings" in features:
		var mk := ArtStyle.creature(def.colors.belly, {"emission_color": def.colors.eye, "emission_energy": 0.5, "rim_strength": 0.3})
		_ell(abd, mk, Vector3(0, A.y * 1.12, A.z * 0.85), Vector3(A.x * 0.35, A.y * 0.18, A.z * 0.55))
		_ell(abd, mk, Vector3(0, A.y * 0.95, A.z * 1.4), Vector3(A.x * 0.22, A.y * 0.14, A.z * 0.2))
	if "crystals" in features:
		_add_crystals(abd, Vector3(0, A.y * 0.3, A.z * 0.9), A, 6, A.y * 1.6)
		_add_crystals(body, Vector3.ZERO, Vector3(th, th * 0.65, th * 1.1), 3, th * 1.2)

	var fem_lift := 0.8
	var knee_bend := -2.0
	var Tl := (hh + F * sin(fem_lift)) / sin(-(fem_lift + knee_bend))
	for i in P:
		var t := float(i) / maxf(P - 1, 1)
		var z := lerpf(-th * 0.7, th * 0.75, t)
		var fan := lerpf(0.85, -0.85, t)
		for side in [-1.0, 1.0]:
			var key := "leg%d%s" % [i, "r" if side > 0 else "l"]
			var yaw := fan if side > 0 else PI - fan
			var hip := _piv(body, key + "_h", Vector3(side * th * 0.7, 0, z), Vector3(0, yaw, fem_lift))
			_seg(hip, Vector3.ZERO, Vector3(F, 0, 0), lr * 1.3, mat_skin)
			var knee := _piv(hip, key + "_k", Vector3(F, 0, 0), Vector3(0, 0, knee_bend))
			_ell(knee, mat_detail, Vector3.ZERO, Vector3.ONE * lr * 1.6)
			_seg(knee, Vector3.ZERO, Vector3(Tl, 0, 0), lr, mat_skin)
			_cone(knee, Vector3(Tl, 0, 0), Vector3(1, 0, 0), lr * 0.9, lr * 3.0, mat_detail)
			var parity := (i + (0 if side > 0 else 1)) % 2
			_legs.append([key, PI * parity, side, t])

	if "claws" in features:
		for side in [-1.0, 1.0]:
			var sk := "r" if side > 0 else "l"
			var arm := _piv(body, "claw_" + sk, Vector3(side * th * 0.55, 0, -th * 0.95), Vector3(0.1, side * -0.45, 0))
			var reach := F * 0.9
			_seg(arm, Vector3.ZERO, Vector3(0, 0, -reach), lr * 1.6, mat_skin)
			var pin := _piv(arm, "pincer_" + sk, Vector3(0, 0, -reach), Vector3(0, side * 0.6, 0))
			_ell(pin, mat_skin, Vector3(0, 0, -th * 0.4), Vector3(th * 0.32, th * 0.22, th * 0.45))
			_cone(pin, Vector3(side * th * 0.1, 0, -th * 0.75), Vector3(0, 0, -1), th * 0.12, th * 0.5, mat_detail)
			var finger := _piv(pin, "finger_" + sk, Vector3(-side * th * 0.15, 0, -th * 0.65))
			_cone(finger, Vector3.ZERO, Vector3(0, 0, -1), th * 0.1, th * 0.55, mat_detail)
	if "stinger" in features:
		var parent: Node3D = abd
		var at := Vector3(0, A.y * 0.2, A.z * 1.85)
		var seg := A.z * 0.42
		for i in 5:
			var key := "tail%d" % i
			var piv := _piv(parent, key, at, Vector3(-0.55, 0, 0))
			var r := A.x * (0.38 - i * 0.05)
			_ell(piv, mat_skin, Vector3(0, 0, seg * 0.5), Vector3(r, r * 0.85, seg * 0.62))
			_tail.append(key)
			parent = piv
			at = Vector3(0, 0, seg)
		_ell(parent, mat_detail, Vector3(0, 0, seg * 1.15), Vector3(A.x * 0.22, A.x * 0.2, seg * 0.4))
		_cone(parent, Vector3(0, -A.x * 0.05, seg * 1.45), Vector3(0, -0.8, 0.6), A.x * 0.08, seg * 0.6, mat_eye)


# --- Easing ----------------------------------------------------------------

static func _ease_out(t: float) -> float:
	return 1.0 - (1.0 - t) * (1.0 - t)


static func _ease_out_back(t: float) -> float:
	var c1 := 1.70158
	var c3 := c1 + 1.0
	return 1.0 + c3 * pow(t - 1.0, 3.0) + c1 * pow(t - 1.0, 2.0)
