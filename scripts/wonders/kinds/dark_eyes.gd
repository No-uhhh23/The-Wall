extends Wonder
## The Fire Somebody Left: a cold camp in the dark. Sit by it a while and you see
## that the dark has eyes. They come nearer whenever you are not looking. They
## do not like fire. Fires burn down.

const EYES := 44
const BURNS := 48.0

var _at: Array = []                 # {a, r, home, y, size}
var _mm: MultiMesh
var _mat: ShaderMaterial
var _fire := -1.0
var _light: OmniLight3D
var _flames: Array = []
var _fled := 0.0
var _click := 3.0
var _embers: ShaderMaterial


func build() -> void:
	var y := g(0, 0)
	var stones: Array = []
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf_range(-0.12, 0.12)
		stones.append([cos(a) * 0.62, sin(a) * 0.62, rng.randf_range(0.15, 0.22)])
	await boulders(stones + [[-4.6, 3.4, 0.9], [5.2, 2.2, 0.6]])
	await breathe()
	for i in 7:
		var a := TAU * i / 7.0 + 0.3
		tm.tube([Vector3(cos(a) * 0.48, y + 0.04, sin(a) * 0.48), Vector3(cos(a) * 0.2, y + 0.14, sin(a) * 0.2), Vector3(-cos(a) * 0.06, y + 0.30, -sin(a) * 0.06)], [0.055, 0.050, 0.030], "log", 8)
	for s: Array in [[-1.9, -0.3, 0.2], [0.5, 2.0, 1.5]]:         # what they sat on
		var o := Vector3(s[0], g(s[0], s[1]) + 0.17, s[1])
		var way := Vector3(sin(s[2]), 0, cos(s[2]))
		tm.tube([o - way * 0.852, o - way * 0.85, o - way * 0.83, o - way * 0.2 + Vector3(0, 0.02, 0), o + way * 0.5, o + way * 0.88, o + way * 0.90, o + way * 0.902], [0.01, 0.17, 0.195, 0.215, 0.205, 0.185, 0.16, 0.01], "log", 14)
	await breathe()
	commit("Camp", null, 120.0).material_override = look("camp_wood", "wonder_ware", {"base": Color(0.115, 0.085, 0.065), "deep": Color(0.022, 0.018, 0.017), "high": Color(0.27, 0.215, 0.165), "spot": Color(0.055, 0.05, 0.048), "spots": 0.6, "grain": Vector3.ONE * 13.0, "grain_amount": 0.8, "gloss": 0.14, "baked": 0.0})
	await breathe()
	sculpt("pack", look("pack_canvas", "wonder_ware", {"base": Color(0.27, 0.215, 0.135), "deep": Color(0.075, 0.055, 0.035), "high": Color(0.46, 0.39, 0.27), "spot": Color(0.19, 0.17, 0.115), "spots": 0.5, "grain": Vector3.ONE * 70.0, "grain_amount": 0.35, "gloss": 0.12}), Transform3D(Basis(Vector3.UP, 2.2) * Basis(Vector3.RIGHT, -0.22), Vector3(-1.6, g(-1.6, 1.2), 1.2)), null, 90.0)
	sculpt("bedroll", look("pack_wool", "wonder_ware", {"base": Color(0.30, 0.085, 0.060), "deep": Color(0.085, 0.025, 0.020), "high": Color(0.43, 0.19, 0.14), "spot": Color(0.24, 0.10, 0.075), "spots": 0.4, "grain": Vector3(20, 90, 90), "grain_amount": 0.4, "gloss": 0.06}), Transform3D(Basis(Vector3.UP, 0.5), Vector3(1.7, g(1.7, -0.6) - 0.49, -0.6)), null, 90.0)
	await breathe()
	for i in 5:
		var a := TAU * i / 5.0
		_flames.append(_candle_flame(self, Vector3(cos(a) * 0.13, y + 0.10, sin(a) * 0.13) if i > 0 else Vector3(0, y + 0.14, 0), 6.5 if i > 0 else 9.0))
	_light = lamp(Vector3(0, y + 0.9, 0), Color(1.0, 0.56, 0.24), 0.0, 13.0)
	_mat = look("dark_eyes", "wonder_eyes")
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = q
	_mm.instance_count = EYES
	for i in EYES:
		var home := rng.randf_range(11.0, 21.0)
		_at.append({"a": TAU * (i + rng.randf()) / EYES, "r": home, "home": home, "y": rng.randf_range(0.7, 2.4) if i % 9 else rng.randf_range(3.2, 5.0), "size": rng.randf_range(0.52, 0.95) * (1.0 if i % 9 else 1.8)})
		_mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _mm
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-30, -10, -30), Vector3(60, 24, 60))
	add_child(mi)
	await breathe()
	_put()
	use_spot(Vector3(0, y + 0.3, 0), 2.3, func() -> String: return "Light the fire" if _fire < 0.0 else "", _strike)
	chest(Vector3(-5.6, g(-5.6, 4.4), 4.4), 3, 2.2)


func _put() -> void:
	for i in EYES:
		var e: Dictionary = _at[i]
		var x := cos(e.a) * float(e.r)
		var z := sin(e.a) * float(e.r)
		_mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * float(e.size)), Vector3(x, g(x, z) + float(e.y), z)))


func _strike() -> void:
	_fire = 0.0
	sound("fire_lit", Vector3(0, 0.3, 0), -2.0, 1.0, 40.0)
	keepsake(&"wonder_tinder")


func tick(delta: float, d: float) -> void:
	var lit := 0.0
	if _fire >= 0.0:
		_fire += delta
		lit = smoothstep(0.0, 2.0, _fire) * (1.0 - smoothstep(BURNS * 0.6, BURNS, _fire))
		if _fire > BURNS:
			_fire = -1.0
	var t := Time.get_ticks_msec() * 0.001
	_light.light_energy = lit * (3.0 + 0.5 * sin(t * 11.0) + 0.3 * sin(t * 17.3))
	for i in _flames.size():
		var f: Node3D = _flames[i]
		f.visible = lit > 0.04
		f.scale = Vector3(1.0 + 0.1 * sin(t * 9.0 + i), 0.8 + 0.35 * sin(t * 7.0 + i * 2.1) * sin(t * 4.1 + i), 1.0) * (9.0 if i == 0 else 6.5) * maxf(lit, 0.05)
	# In the light they keep back. In the dark they come, but never while watched.
	var p := you()
	var closest := 99.0
	for i in EYES:
		var e: Dictionary = _at[i]
		var at := Vector3(cos(e.a) * float(e.r), g(0, 0) + float(e.y), sin(e.a) * float(e.r))
		var far := Vector2(at.x - p.x, at.z - p.z).length()
		closest = minf(closest, far)
		if lit > 0.15:
			e.r = move_toward(e.r, float(e.home) + 5.0, delta * 9.0)
		elif d < 12.0 and _fled <= 0.0:
			if far > 2.6 and not in_view(to_global(at), 0.6):
				e.r = move_toward(e.r, 3.4 + float(e.home) * 0.10, delta * 1.1)
		else:
			e.r = move_toward(e.r, e.home, delta * 2.5)
	_put()
	_fled -= delta
	if closest < 3.3 and _fled <= 0.0 and lit < 0.15:
		_fled = 11.0                               # one breath, and every eye is shut
		sound("near_breath", p + Vector3(0, 1.6, 0.8), -2.0, 0.7, 14.0)
	_mat.set_shader_parameter("shut", 1.0 if _fled > 7.0 else 0.0)
	_mat.set_shader_parameter("glow", (1.0 - 0.4 * lit) * (1.0 if biome == BeyondWorldGen.Biome.NIGHTFOLD else night()))
	_click -= delta
	if _click < 0.0 and d < 30.0 and lit < 0.3:
		_click = rng.randf_range(2.5, 7.0)
		var e: Dictionary = _at[rng.randi() % EYES]
		sound("eyes_click", Vector3(cos(e.a) * float(e.r), 1.0, sin(e.a) * float(e.r)), -10.0, rng.randf_range(0.7, 1.3), 35.0)


func rest() -> void:
	_fire = -1.0
	_fled = 0.0
	for e: Dictionary in _at:
		e.r = e.home
