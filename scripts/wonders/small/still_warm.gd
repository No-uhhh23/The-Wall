extends SmallWonder
## Still Warm: a fire going nicely, the kettle just off the boil, two cups. Nobody. One of
## the cups is for you.

const NOTES := ["It is hot, and sweet, and made the way you like it.", "Two sugars. You never told anyone that.", "It tastes of home. You had forgotten that it tasted of anything.", "The other cup is half empty now. It was full."]
var _flames: Array = []
var _light: OmniLight3D
var _drunk := false
var _puffs: Array = []
var _steam: MultiMesh
var _mat: ShaderMaterial
var _crackle := 0.0


func build() -> void:
	var y := g(0, 0)
	bare(Vector3.ZERO, 5.0, 4.6, Color(0.115, 0.078, 0.052).lerp(earth().darkened(0.6), 0.15))
	var ring: Array = []
	for i in 8:
		var a := TAU * i / 8.0 + rng.randf_range(-0.15, 0.15)
		ring.append([cos(a) * 0.50, sin(a) * 0.50, rng.randf_range(0.12, 0.17)])
	await boulders(ring)
	await breathe()
	for i in 6:
		var a := TAU * i / 6.0 + 0.2
		tm.tube([Vector3(cos(a) * 0.40, y + 0.03, sin(a) * 0.40), Vector3(cos(a) * 0.17, y + 0.12, sin(a) * 0.17), Vector3(-cos(a) * 0.05, y + 0.22, -sin(a) * 0.05)], [0.045, 0.042, 0.022], "log", 8)
	commit("Wood", null, 90.0).material_override = look("camp_wood", "wonder_ware", {"base": Color(0.115, 0.085, 0.065), "deep": Color(0.022, 0.018, 0.017), "high": Color(0.27, 0.215, 0.165), "spot": Color(0.055, 0.05, 0.048), "spots": 0.6, "grain": Vector3.ONE * 13.0, "grain_amount": 0.8, "gloss": 0.14, "baked": 0.0})
	var top := Vector3(0, y + 1.32, 0)                      # three poles, a chain, the kettle
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		tm.tube([on(cos(a) * 0.78, sin(a) * 0.78, -0.08), top.lerp(on(cos(a) * 0.78, sin(a) * 0.78), 0.45) + Vector3(0.015 * i, 0, -0.02), top + Vector3(-cos(a) * 0.11, 0.16, -sin(a) * 0.11)], [0.026, 0.024, 0.017], "log", 9)
	for k in 3:
		tm.tube([top + Vector3(0.036, -0.02 + 0.026 * k, 0.03), top + Vector3(-0.04, 0.0 + 0.026 * k, 0.02), top + Vector3(0, 0.0 + 0.026 * k, -0.045), top + Vector3(0.036, -0.02 + 0.026 * k, 0.03)], [0.009, 0.009, 0.009, 0.009], "log", 6)
	await breathe()
	var log_at := on(-1.35, 0.35, 0.15)
	sculpt("seat_log", ware("bark", BARK.merged({"grain": Vector3(15.0, 15.0, 2.0)}, true)), Transform3D(Basis(Vector3.UP, -0.32), on(-1.35, 0.35, -0.02)), null, 200.0)
	commit("Poles", null, 140.0).material_override = ware("poles", POLE)
	tm.tube([top, Vector3(0.0, y + 0.80, 0)], [0.006, 0.006], "log", 5)
	commit("Chain", null, 60.0, false).material_override = ware("iron_plain", IRON.merged({"baked": 0.0}, true))
	await breathe()
	sculpt("kettle", ware("iron", IRON), Transform3D(Basis(Vector3.UP, 2.4), Vector3(0, y + 0.50, 0)), null, 110.0)
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.034, 0.0), Vector2(0.040, 0.012), Vector2(0.044, 0.05), Vector2(0.046, 0.082), Vector2(0.041, 0.084), Vector2(0.038, 0.07), Vector2(0.0, 0.066)], 18, "cloth_cream")
	var cup := commit("Cup", null, 45.0)
	cup.material_override = look("small_cup", "wonder_ware", {"base": Color(0.34, 0.27, 0.20), "deep": Color(0.09, 0.055, 0.035), "high": Color(0.55, 0.47, 0.36), "spot": Color(0.18, 0.22, 0.22), "spots": 0.7, "grain": Vector3.ONE * 30.0, "grain_amount": 0.4, "gloss": 0.5, "baked": 0.0})
	var mine_at := on(-0.98, -0.30, 0.0)
	cup.position = mine_at
	var other := cup.duplicate()
	other.position = log_at + Vector3(-0.06, 0.165, 0.20)
	add_child(other)
	if turn_of % 2 == 0:
		sculpt("bedroll", look("pack_wool", "wonder_ware", {"base": Color(0.30, 0.085, 0.060), "deep": Color(0.085, 0.025, 0.020), "high": Color(0.43, 0.19, 0.14), "spot": Color(0.24, 0.10, 0.075), "spots": 0.4, "grain": Vector3(20, 90, 90), "grain_amount": 0.4, "gloss": 0.06}), Transform3D(Basis(Vector3.UP, 0.9), on(1.45, 0.9, -0.49)), null, 90.0)
	await breathe()
	var steps := PackedVector3Array()                       # somebody got up from the log, and went that way, and
	for i in 15:
		steps.append(Vector3(-1.75 - 0.10 * i - 0.6 * sin(i * 0.25), 0, 0.9 + 0.62 * i))
	boots_walk(steps)
	for i in 5:
		var a := TAU * i / 5.0
		_flames.append(_candle_flame(self, Vector3(cos(a) * 0.10, y + 0.07, sin(a) * 0.10) if i else Vector3(0, y + 0.10, 0), 4.0))
	_light = lamp(Vector3(0, y + 0.6, 0), Color(1.0, 0.56, 0.24), 1.6, 8.0)
	_mat = look("tea_steam", "wonder_puff", {"tint": Vector3(1.0, 0.98, 0.95)})
	_steam = MultiMesh.new()
	_steam.transform_format = MultiMesh.TRANSFORM_3D
	_steam.use_custom_data = true
	_steam.mesh = QuadMesh.new()
	_steam.instance_count = 9
	for i in 9:
		_puffs.append(i / 9.0)
		_steam.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 1.0, 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _steam
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-3, y - 1, -3), Vector3(6, 6, 6))
	mi.visibility_range_end = 60.0
	add_child(mi)
	use_spot(mine_at + Vector3(0, 0.2, 0), 1.6, func() -> String: return "Drink the tea" if not _drunk else "", func() -> void:
		_drunk = true
		sound("tea", mine_at, -4.0, 1.0, 20.0)
		var h := Combat.health_of(player)
		if h:
			h.heal(30.0)
		say(mine(NOTES), 5.0))
	find(mine(["strongbox", "bottles", "bedroll", "book"]), on(-1.95, 0.05) if turn_of % 4 == 0 else on(1.0, 1.5), 1.2)


func tick(delta: float, d: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	_light.light_energy = 1.5 + 0.3 * sin(t * 11.0) + 0.2 * sin(t * 17.3)
	for i in _flames.size():
		(_flames[i] as Node3D).scale = Vector3(1.0 + 0.1 * sin(t * 9.0 + i), 0.85 + 0.35 * sin(t * 7.0 + i * 2.1) * sin(t * 4.1 + i), 1.0) * (5.0 if i == 0 else 3.6)
	_mat.set_shader_parameter("day", 1.0 - night())
	var from := Vector3(0, g(0, 0) + 0.72, 0) + Vector3(-0.14, 0, 0.16)
	for i in _puffs.size():
		_puffs[i] = fposmod(_puffs[i] + delta * 0.22, 1.0)
		var u: float = _puffs[i]
		_steam.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf((0.10 + 0.5 * u) * smoothstep(0.0, 0.15, u) * smoothstep(1.0, 0.5, u), 0.001)), from + Vector3(0.25 * u * u + 0.03 * sin(u * 9.0 + i), u * 1.3, 0.1 * u)))
	_crackle -= delta
	if _crackle < 0.0 and d < 26.0:
		_crackle = rng.randf_range(2.2, 3.4)
		sound("fire_low", on(0, 0, 0.3), -8.0, rng.randf_range(0.9, 1.1), 26.0)


func rest() -> void:
	_drunk = false
