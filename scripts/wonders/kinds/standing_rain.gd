extends Wonder
## The Standing Rain: a shower that stopped halfway down. Every drop hangs where
## it was. They part round you and chime. In the middle somebody has left a cup
## out to catch it. Take the cup, and it all remembers that it was falling.

const RADIUS := 15.0
const HIGH := 13.0
const COUNT := 8500

var _mat: ShaderMaterial
var _fall := -1.0
var _cup: Node3D
var _taken := false
var _ting := 0.0
var _was := Vector3.ZERO


func build() -> void:
	_mat = look("rain", "wonder_rain")
	_mat.set_shader_parameter("ground", global_position.y)
	_mat.set_shader_parameter("high", HIGH)
	var bead := SphereMesh.new()
	bead.radius = 0.5
	bead.height = 1.0
	bead.radial_segments = 8
	bead.rings = 5
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = bead
	mm.instance_count = COUNT
	for i in COUNT:
		var a := rng.randf() * TAU
		var r := RADIUS * sqrt(rng.randf()) * (1.0 + 0.10 * sin(a * 3.0))
		var x := cos(a) * r
		var z := sin(a) * r
		var y := g(x, z) + 0.15 + pow(rng.randf(), 1.25) * HIGH
		var s := rng.randf_range(0.6, 1.25)
		mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(0.030, rng.randf_range(0.045, 0.125), 0.030) * s), Vector3(x, y, z)))
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), y - g(x, z), 0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-20, -4, -20), Vector3(40, 24, 40))
	mi.visibility_range_end = 230.0
	add_child(mi)
	await breathe()
	# Where the first of it landed: little crowns of water, standing.
	for i in 90:
		var a := rng.randf() * TAU
		var r := RADIUS * sqrt(rng.randf()) * 0.95
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = g(p.x, p.z) + 0.02
		var s := rng.randf_range(0.7, 1.5)
		tm.lathe(p, [Vector2(0, 0.004), Vector2(0.03, 0.006), Vector2(0.042, 0.030) * s, Vector2(0.056, 0.058) * s, Vector2(0.048, 0.030) * s, Vector2(0.055, 0.002), Vector2(0.10, 0.0)], 9, "glass_clear")
		for k in 5:
			var b := TAU * k / 5.0 + a
			tm.blob(p + Vector3(cos(b) * 0.058, 0.066 + 0.02 * rng.randf(), sin(b) * 0.058) * s, Vector3(0.008, 0.012, 0.008), "glass_clear", 6, 4)
	commit("Crowns", null, 45.0, false).material_override = look("rain_crown", "wonder_rain_crown")
	await breathe()
	boulders([[0.0, 0.0, 0.62], [1.3, 0.7, 0.35], [-9.4, 4.0, 0.9], [8.2, -6.6, 0.7]])
	_cup = Node3D.new()
	add_child(_cup)
	var top := g(0, 0) + 0.42
	_cup.position = Vector3(0, top, 0)
	var pewter := look("pewter", "wonder_ware", {"base": Color(0.42, 0.40, 0.37), "deep": Color(0.10, 0.09, 0.08), "high": Color(0.74, 0.71, 0.64), "grain": Vector3.ONE * 40.0, "grain_amount": 0.35, "gloss": 0.62, "metal": 0.2})
	sculpt("goblet", pewter, Transform3D(Basis.from_scale(Vector3.ONE * 1.35), Vector3.ZERO), _cup, 60.0)
	use_spot(Vector3(0, top + 0.1, 0), 2.4, func() -> String: return "Take the cup" if not _taken else "", _take)
	chest(Vector3(-9.0, g(-9.0, 5.6), 5.6), 2, 2.4)


func _take() -> void:
	_taken = true
	_cup.visible = false
	_fall = 0.0
	sound("rain_falls", Vector3(0, 2, 0), 2.0, 1.0, 90.0)


func tick(delta: float, d: float) -> void:
	var p := player.global_position
	_mat.set_shader_parameter("you", p)
	_mat.set_shader_parameter("shine", 0.10 + 0.25 * night())
	if _fall >= 0.0:
		var before := _fall
		_fall += delta
		if before < 4.2 and _fall >= 4.2 and not keepsake(&"wonder_drop"):
			say("The ground is dry.", 4.0)
	# Down in a second and a half; much later, one at a time, back up.
	var down := 0.0
	if _fall >= 0.0:
		down = smoothstep(0.0, 1.5, _fall) if _fall < 14.0 else 1.0 - smoothstep(14.0, 40.0, _fall)
		if _fall > 40.0:
			_fall = -1.0
	_mat.set_shader_parameter("down", down)
	_ting -= delta
	if d < RADIUS and down < 0.1 and _ting < 0.0 and p.distance_to(_was) > 0.35:
		_ting = rng.randf_range(0.10, 0.34)
		_was = p
		sound("rain_ting", to_local(p) + Vector3(rng.randf_range(-1, 1), rng.randf_range(0.4, 1.9), rng.randf_range(-1, 1)), rng.randf_range(-16.0, -8.0), rng.randf_range(0.7, 1.6), 24.0)


func rest() -> void:
	_fall = -1.0
	_taken = false
	_cup.visible = true
	_mat.set_shader_parameter("down", 0.0)
