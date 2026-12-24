extends BeyondPlace
## Halfwater: a fishing village on piles in Lake Shimmer. The fire burns, seven bowls stand on the
## table and nobody is home. Ring the bell at the end of the walk and look down: the other half of the
## village lies under this one, upside down, and there they are, all of them, and they look up.

const Build := preload("res://scripts/beyond/places/halfwater_build.gd")
const Structures := preload("res://scripts/beyond/beyond_structures.gd")
const LONG := 26.0                       # so many seconds they stay

var _plan: RefCounted
var _bell := Node3D.new()
var _water := 0.0
var _below: Array = []                   # {node, light, at}: the lamps down there
var _folk: Array[Node3D] = []
var _rung := -1.0
var _swing := 0.0
var _answered := false
var _lap := 3.0


func build() -> void:
	wake = 140.0
	_water = -global_position.y
	var kit := Build.new()
	kit.gen = gen
	kit.at = global_transform
	kit.biome = biome
	kit.look = Structures.LOOK[biome]
	kit.rng.seed = hash(key)
	_plan = kit
	await Pace.on_worker(func() -> void: kit.village(), "halfwater: carpentry", true)
	if not is_inside_tree():
		return
	await kit.finish(self)
	if not is_inside_tree():
		return
	_hang_bell()
	await breathe()
	await _other_half()
	_plan = null
	var c := Vector3(-5.4, kit.deck + 0.5, 19.4)
	chest(c + Vector3(2.6, 0, 2.0), 3, PI)
	use_spot(Vector3(6.6, kit.deck + 1.0, 21.0), 2.4, func() -> String: return "Ring the bell" if _rung < 0.0 else "", _ring)
	use_spot(Vector3(0.4, kit.deck + 0.9, 0.4), 1.7, func() -> String: return "Look at the table", func() -> void:
		say("Seven bowls. The stew is hot. In every spoon there is a face, and none of them is yours." if memory().get("kept", false) else "Seven bowls. The stew is hot, and the bread is still soft. Nobody is home."))


func _hang_bell() -> void:
	add_child(_bell)
	_bell.position = Vector3(6.6, _plan.deck + 2.78, 22.3)
	tm.tube([Vector3(0, 0.08, 0), Vector3(0, -0.22, 0)], [0.025, 0.025], "iron", 6)
	tm.lathe(Vector3(0, -0.92, 0), [Vector2(0.43, 0.0), Vector2(0.41, 0.06), Vector2(0.32, 0.20), Vector2(0.26, 0.42), Vector2(0.22, 0.60), Vector2(0.12, 0.70), Vector2(0.0, 0.72)], 22, "verdigris")
	tm.lathe(Vector3(0, -0.92, 0), [Vector2(0.0, 0.60), Vector2(0.17, 0.56), Vector2(0.23, 0.38), Vector2(0.29, 0.18), Vector2(0.38, 0.04), Vector2(0.43, 0.0)], 22, "coal")
	tm.tube([Vector3(0, -0.30, 0), Vector3(0, -0.95, 0)], [0.018, 0.018], "iron", 6)
	tm.blob(Vector3(0, -0.98, 0), Vector3(0.075, 0.09, 0.075), "iron", 10, 6)
	tm.tube([Vector3(0, -1.0, 0), Vector3(0.03, -1.35, -0.05), Vector3(0, -1.7, -0.02)], [0.014, 0.014, 0.018], "rope", 6)
	put("Bell", 260.0, _bell)


## What the lake holds: a lamp under every lamp, and those who lit them.
func _other_half() -> void:
	var lantern := TownMesh.new()
	TownFurniture.lantern(lantern, Vector3.ZERO, "lantern", 1.3)
	var hung := BeyondMats.commit(lantern, self, "LowerLamp", false)
	var mesh := hung.mesh
	hung.free()
	for i in _plan.lamps.size():
		var p: Vector3 = _plan.lamps[i]
		if g(p.x, p.z) > _water - 1.6:
			continue
		var n := MeshInstance3D.new()
		n.mesh = mesh
		n.position = Vector3(p.x, maxf(_water - (p.y - _water) * 0.4, g(p.x, p.z) + 0.6), p.z)
		n.basis = Basis(Vector3.RIGHT, PI)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end = 220.0
		n.visible = false
		add_child(n)
		var l: OmniLight3D = lamp(n.position + Vector3(0, 0.3, 0), Color(0.55, 0.95, 0.80), 0.0, 8.0) if _below.size() % 3 == 0 else null
		_below.append({"node": n, "light": l, "on": 0.0, "at": Vector2(p.x - 6.6, p.z - 21.4).length()})
		await breathe()
	var skin := look("halfwater_folk", "wonder_ware", {"base": Color(0.30, 0.42, 0.40), "deep": Color(0.05, 0.10, 0.10), "high": Color(0.62, 0.80, 0.74), "grain": Vector3(20, 4, 20), "grain_amount": 0.4, "gloss": 0.35})
	for s: Array in [[4.0, 17.0, 0], [8.9, 17.6, 1], [2.6, 21.6, 2], [10.4, 21.0, 3], [9.4, 25.4, 0], [4.6, 25.8, 2], [6.6, 26.6, 1]]:
		await breathe()
		var n := sculpt("onlooker%d" % s[2], skin, Transform3D(), null, 90.0)
		n.position = Vector3(s[0], _water - 0.12, s[1])
		# Feet against ours: head down, facing whoever rings.
		n.basis = Basis(Vector3.UP, atan2(float(s[0]) - 6.6, float(s[1]) - 21.4)) * Basis(Vector3.BACK, PI)
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visible = false
		_folk.append(n)


func _ring() -> void:
	_rung = 0.0
	_swing = 1.0
	_answered = false
	hear("ship_bell", _bell.position, 3.0, 0.92, 220.0)


func tick(delta: float, d: float) -> void:
	_lap -= delta
	if _lap < 0.0 and d < 50.0:
		_lap = rng.randf_range(6.0, 13.0)
		hear("hull_creak", Vector3(rng.randf_range(-10, 10), _water + 0.5, rng.randf_range(-8, 20)), -11.0, rng.randf_range(0.9, 1.25), 45.0)
	if _swing > 0.001:
		_swing *= exp(-delta * 0.35)
		_bell.rotation.x = sin(Time.get_ticks_msec() * 0.0042) * 0.42 * _swing
	var glow := smoothstep(0.35, 0.9, night()) * 0.5      # by night they are lit without being asked
	if _rung >= 0.0:
		_rung += delta
	for b: Dictionary in _below:
		var want := glow
		if _rung >= 0.0 and _rung < LONG and _rung > 1.6 + float(b.at) * 0.16:      # one after another, from the bell outward
			want = 1.0
		b.on = move_toward(float(b.on), want, delta * 0.8)
		(b.node as Node3D).visible = float(b.on) > 0.25
		if b.light:
			(b.light as OmniLight3D).light_energy = 2.4 * float(b.on)
			(b.light as OmniLight3D).visible = float(b.on) > 0.01
	if _rung < 0.0:
		return
	if _rung > 3.4 and not _answered:                     # from down there, a little late
		_answered = true
		hear("ship_bell", Vector3(6.6, _water - 4.0, 22.0), -3.0, 0.6, 160.0)
		hear("sea_answer", Vector3(6.6, _water - 6.0, 22.0), 0.0, 0.9, 160.0)
	for i in _folk.size():
		var n := _folk[i]
		n.visible = _rung > 5.0 + i * 0.7 and _rung < LONG - i * 0.5
		n.position.y = _water - 0.12 - 0.05 * (1.0 + sin(_rung * 0.8 + i * 1.7))
	if _rung > 12.0 and d < 60.0 and not memory().get("kept", false):
		keepsake(&"place_lower_lamp")
	if _rung > LONG + 2.0:
		_rung = -1.0


func rest() -> void:
	_rung = -1.0
	for n in _folk:
		n.visible = false
