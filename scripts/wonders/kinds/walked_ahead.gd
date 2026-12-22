extends Wonder
## The One Who Walked Ahead: bare footprints in the snow that appear just in
## front of you, one after another, at your own pace. Stop, and they stop. They
## lead to somebody's pack, half buried. Then you see that they go on: round
## behind you, and up close.

const STRIDE := 0.78

var _snow: ShaderMaterial
var _ahead: Array[MultiMesh] = []      # left feet, right feet
var _behind: Array[MultiMesh] = []
var _path := PackedVector3Array()
var _shown := 0.0
var _target := 0
var _round := -1.0
var _dug := false


func build() -> void:
	_snow = look("print", "wonder_ware", {"base": Color(0.72, 0.77, 0.84), "deep": Color(0.30, 0.40, 0.56), "high": Color(0.86, 0.89, 0.93), "spot": Color(0.64, 0.71, 0.80), "spots": 0.5, "grain": Vector3.ONE * 26.0, "grain_amount": 0.18, "gloss": 0.22})
	# From the trail to here, wandering a little.
	var from := Vector3(0, 0, -34.0)
	if spot_info.has("road"):
		var r: Vector2 = spot_info.road
		from = to_local(Vector3(r.x, 0, r.y))
	from.y = 0.0
	var flat := from.normalized()
	from -= flat * 3.0
	var side := flat.cross(Vector3.UP)
	var to := flat * 2.1
	var n := int(from.distance_to(to) / STRIDE * 1.12)
	for i in n:
		var t := float(i) / maxi(n - 1, 1)
		_path.append(from.lerp(to, t) + side * sin(t * 9.0) * 3.0 * sin(t * PI))
	_ahead = _feet(_path.size())
	_walk(_ahead, _path)
	_behind = _feet(22)
	_show(_ahead, 0)
	_show(_behind, 0)
	await breathe()
	# The pack: a mound the wind made, straps and a bedroll showing.
	var y := g(0, 0)
	tm.blob(Vector3(0, y - 0.12, 0.1), Vector3(1.15, 0.42, 0.95), "snow", 26, 14)
	tm.blob(Vector3(0.75, y - 0.12, 0.45), Vector3(0.8, 0.28, 0.6), "snow", 22, 10)
	tm.blob(Vector3(-0.7, y - 0.14, 0.35), Vector3(0.7, 0.26, 0.7), "snow", 22, 10)
	commit("Drift", null, 160.0).material_override = look("drift", "wonder_ware", {"base": Color(0.74, 0.79, 0.86), "deep": Color(0.42, 0.51, 0.65), "high": Color(0.86, 0.89, 0.93), "spot": Color(0.68, 0.74, 0.82), "spots": 0.4, "grain": Vector3.ONE * 9.0, "grain_amount": 0.15, "gloss": 0.2, "baked": 0.0})
	var lie := Transform3D(Basis.from_euler(Vector3(-0.42, 0.25, 0.16)), Vector3(-0.05, y + 0.06, -0.30))
	sculpt("pack", look("pack_canvas", "wonder_ware", {"base": Color(0.27, 0.215, 0.135), "deep": Color(0.075, 0.055, 0.035), "high": Color(0.46, 0.39, 0.27), "spot": Color(0.19, 0.17, 0.115), "spots": 0.5, "grain": Vector3.ONE * 70.0, "grain_amount": 0.35, "gloss": 0.12}), lie, null, 130.0)
	sculpt("bedroll", look("pack_wool", "wonder_ware", {"base": Color(0.30, 0.085, 0.060), "deep": Color(0.085, 0.025, 0.020), "high": Color(0.43, 0.19, 0.14), "spot": Color(0.24, 0.10, 0.075), "spots": 0.4, "grain": Vector3(20, 90, 90), "grain_amount": 0.4, "gloss": 0.06}), lie, null, 130.0)
	var hide := look("boots_a", "wonder_ware", {"base": Color(0.17, 0.105, 0.062), "deep": Color(0.045, 0.030, 0.020), "high": Color(0.36, 0.27, 0.18), "spot": Color(0.17, 0.155, 0.10), "spots": 0.6, "grain": Vector3.ONE * 55.0, "grain_amount": 0.45, "gloss": 0.30})
	for s: float in [-1.0, 1.0]:                       # and the boots, set side by side
		sculpt("boot_tall", hide, Transform3D(Basis(Vector3.UP, 0.35) * Basis.from_scale(Vector3(s, 1, 1)), Vector3(1.0 + s * 0.13, g(1.0, -0.75) - 0.03, -0.75 + s * 0.04)), null, 60.0)
	use_spot(Vector3(0, y + 0.4, -0.3), 2.3, func() -> String: return "Look in the pack" if not _dug else "", _dig)
	await breathe()
	boulders([[-3.2, 2.2, 0.9], [2.9, 3.4, 1.2], [4.2, 2.3, 0.5]])
	chest(Vector3(2.0, g(2.0, 5.2), 5.2), 3, 3.0)


func _feet(steps: int) -> Array[MultiMesh]:
	var both: Array[MultiMesh] = []
	for foot in 2:
		var at: Array = []
		at.resize((steps + 1 - foot) / 2)
		at.fill(Transform3D())
		both.append(many(mirrored("print") if foot == 0 else load(DIR % "print"), _snow, at, 0.0))
		var mi := get_child(get_child_count() - 1) as MultiMeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-70, -20, -70), Vector3(140, 40, 140))
	return both


func _walk(feet: Array[MultiMesh], path: PackedVector3Array) -> void:
	for i in path.size():
		feet[i % 2].set_instance_transform(i / 2, _print(path[i], path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)], i))


func _show(feet: Array[MultiMesh], steps: int) -> void:
	feet[0].visible_instance_count = (steps + 1) / 2
	feet[1].visible_instance_count = steps / 2


func _print(p: Vector3, way: Vector3, i: int) -> Transform3D:
	way.y = 0.0
	way = way.normalized()
	var s := 1.0 if i % 2 else -1.0
	var at := p + way.cross(Vector3.UP) * s * 0.11
	at.y = g(at.x, at.z) + 0.022
	var up := Vector3(g(at.x - 0.2, at.z) - g(at.x + 0.2, at.z), 0.4, g(at.x, at.z - 0.2) - g(at.x, at.z + 0.2)).normalized()
	var x := way.cross(up).normalized()
	return Transform3D(Basis(x, up, x.cross(up)), at)


func _dig() -> void:
	_dug = true
	if not keepsake(&"wonder_mitten"):
		say("Only snow, packed hard, in the shape of what was here.", 5.0)
	_round = -1.6


func tick(delta: float, _d: float) -> void:
	var p := you()
	if _path.size() > 3:
		# They keep seven steps in front of whoever follows, never more.
		var best := 1e9
		var here := 0
		for i in _path.size():
			var d := Vector2(p.x - _path[i].x, p.z - _path[i].z).length()
			if d < best:
				best = d
				here = i
		if best < 9.0:
			_target = maxi(_target, mini(here + 7, _path.size()))
		if _shown < _target:
			var was := int(_shown)
			_shown = minf(_shown + delta * 2.4, _target)
			if int(_shown) > was:
				_show(_ahead, int(_shown))
				var at := _path[clampi(int(_shown) - 1, 0, _path.size() - 1)]
				sound("snow_step", Vector3(at.x, g(at.x, at.z), at.z), -8.0, rng.randf_range(0.9, 1.1), 26.0)
	if _round > -5.0 and _dug:
		var was := _round
		_round += delta * 3.2
		if was < 0.0 and _round >= 0.0:                 # once round, to just behind you
			var c := camera()
			var back := Vector3(0, 0, -1)
			if c:
				var b := global_basis.inverse() * c.global_basis.z
				back = Vector3(b.x, 0, b.z).normalized()
			var start := Vector3(1.0, 0, -0.9)
			var end := p + back * 0.95
			var pts := PackedVector3Array()
			var mid := (start + end) * 0.5 + back.cross(Vector3.UP) * 3.2
			for i in 22:
				var t := i / 21.0
				pts.append(start.lerp(mid, t).lerp(mid.lerp(end, t), t))
			_walk(_behind, pts)
			set_meta("round", pts)
		if _round >= 0.0 and int(_round) != int(was) and int(_round) <= 22:
			_show(_behind, int(_round))
			var pts: PackedVector3Array = get_meta("round")
			var at := pts[clampi(int(_round) - 1, 0, 21)]
			sound("snow_step", Vector3(at.x, g(at.x, at.z), at.z), -6.0, rng.randf_range(0.9, 1.1), 26.0)
			if int(_round) == 22:
				sound("near_breath", Vector3(at.x, g(at.x, at.z) + 1.6, at.z), -5.0, 1.0, 14.0)


## The wind has covered them by the time you come again.
func rest() -> void:
	_shown = 0.0
	_target = 0
	_round = -9.0
	_dug = false
	_show(_ahead, 0)
	_show(_behind, 0)
