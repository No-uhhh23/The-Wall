extends SmallWonder
## Crows, standing in a ring about something, not eating it. They all look at you at once.
## Then they all go.

const MANY := 17
const SIZE := 1.45
var _birds: Array = []               # {at, yaw, up, side, hop}
var _sit: MultiMesh
var _fly: MultiMesh
var _gone := -1.0
var _caw := 2.0


func build() -> void:
	var black := ware("crow", {"base": Color(0.020, 0.021, 0.027), "deep": Color(0.004, 0.004, 0.006), "high": Color(0.085, 0.092, 0.125), "grain": Vector3.ONE * 40.0, "grain_amount": 0.4, "gloss": 0.45})
	await boulders([[1.9, 1.5, 0.55], [-2.5, 0.7, 0.42]])
	for i in MANY:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / MANY
		var r := rng.randf_range(1.3, 2.9)
		_birds.append({"at": on(cos(a) * r, sin(a) * r), "yaw": atan2(cos(a), sin(a)) , "home": atan2(cos(a), sin(a)), "a": a, "late": rng.randf() * 0.5, "quick": rng.randf_range(0.8, 1.3), "hop": rng.randf() * 9.0})
	_sit = _flock("crow_sit", black)
	_fly = _flock("crow_fly", look("crow_wings", "wonder_wings"))
	_put()
	bare(Vector3.ZERO, 2.6, 2.2, Color(0.16, 0.105, 0.065))        # they have been digging
	find(mine(["boots", "sack", "skull", "purse"]), on(0.1, 0.0, -0.07 if turn_of % 4 == 1 else 0.0), rng.randf() * TAU)


func _flock(what: String, mat: Material) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load(DIR % what)
	mm.instance_count = MANY
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-40, -8, -40), Vector3(80, 50, 80))
	mi.visibility_range_end = 170.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mm


func _put() -> void:
	for i in MANY:
		var b: Dictionary = _birds[i]
		var t := _gone - float(b.late)
		var none := Transform3D(Basis.from_scale(Vector3.ONE * 0.001), b.at)
		if t <= 0.0:
			_sit.set_instance_transform(i, Transform3D(Basis(Vector3.UP, b.yaw).scaled(Vector3.ONE * SIZE), b.at))
			_fly.set_instance_transform(i, none)
			continue
		_sit.set_instance_transform(i, none)
		var u: float = t * float(b.quick)
		var turn: float = float(b.a) + 0.16 * u
		var r := 2.2 + u * 5.2
		var p := Vector3(cos(turn) * r, float(b.at.y) + 1.9 * u + 0.4 * sin(u * 2.0 + i), sin(turn) * r)
		var way := Vector3(cos(turn) * 5.2 - sin(turn) * r * 0.16, 1.7, sin(turn) * 5.2 + cos(turn) * r * 0.16)
		_fly.set_instance_transform(i, none if t > 11.0 else Transform3D(Basis.looking_at(way, Vector3.UP).scaled(Vector3.ONE * SIZE), p))


func tick(delta: float, d: float) -> void:
	var p := you()
	if _gone < 0.0:
		_caw -= delta
		if _caw < 0.0 and d > 16.0:
			_caw = rng.randf_range(3.0, 8.0)
			sound("crow_caw", on(0, 0, 0.4), -6.0, rng.randf_range(0.88, 1.1), 75.0)
		for b: Dictionary in _birds:                        # not one of them makes a sound once you are near
			var want: float = atan2(-(p.x - b.at.x), -(p.z - b.at.z)) if d < 17.0 else float(b.home) + 0.5 * sin(Time.get_ticks_msec() * 0.0006 + float(b.hop))
			b.yaw = lerp_angle(b.yaw, want, clampf(delta * (7.0 if d < 17.0 else 1.5), 0.0, 1.0))
		if d < 5.6:
			_gone = 0.0
			sound("crows_up", on(0, 0, 1.0), 2.0, 1.0, 90.0)
	elif _gone < 14.0:
		_gone += delta
	if _gone < 14.0:
		_put()


func rest() -> void:
	_gone = -1.0
	_put()
