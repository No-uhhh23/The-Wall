extends BeyondPlace
## The Black Orchard: old trees in straight rows, black, without a leaf, and on
## each a few pale apples that shine. Somebody still picks them. You may take
## one. You may take two.

const ROW := 7.6
const APPLE := Color(0.80, 0.92, 1.0)
const HANG := 20.0                     # side of a square of apples drawn together

var _fruit: Array[Transform3D] = []    # every apple, hung in squares: 2,400 of them cost a few draws, not 2,400
var _hung: Array = []                  # [MultiMesh, index] of each apple in _fruit
var _gone: Array[int] = []             # picked this visit
var _picker: Node3D
var _picked := 0
var _t := 0.0
var _dark: ColorRect
var _taken := -1.0
var _away := 0.0
var _lights: Array[OmniLight3D] = []
var _trees: Array[Vector3] = []


func build() -> void:
	wake = 130.0
	# Four trees grown by hand, set out in rows, each turned and sized its own way.
	var bough: Array = []
	var tips: Array = []
	for k in 4:
		var tree := TownMesh.new()
		tips.append(await _grow(tree))
		await breathe()
		var am := ArrayMesh.new()
		BeyondMats._fill(tree, am, {})
		bough.append(am)
		await breathe()
	var where: Array = [[], [], [], []]
	for i in range(-4, 5):
		for j in range(-4, 5):
			var p := Vector3(i * ROW + rng.randf_range(-0.5, 0.5), 0, j * ROW + rng.randf_range(-0.5, 0.5))
			if Vector2(p.x, p.z).length() > 38.0 or i == 0 or rng.randf() < 0.07:
				continue                              # the middle row is the way in
			p.y = g(p.x, p.z) - 0.1
			var size := rng.randf_range(0.82, 1.18)
			(where[rng.randi() % 4] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, size * rng.randf_range(0.9, 1.1), size)), p))
			_trees.append(p)
	for k in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bough[k]
		mm.instance_count = where[k].size()
		for i in where[k].size():
			var xf: Transform3D = where[k][i]
			mm.set_instance_transform(i, xf)
			var s := CylinderShape3D.new()
			s.radius = 0.36
			s.height = 3.0
			body_of(s, Transform3D(Basis(), xf.origin + Vector3(0, 1.4, 0)))
			for t: Vector3 in tips[k]:
				if rng.randf() < 0.32:
					_apple(xf * t)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.visibility_range_end = 500.0
		mi.name = "Trees%d" % k
		add_child(mi)
		await breathe()
	_hang()
	await breathe()
	await _things()
	put("Things", 220.0)
	await breathe()
	var black := stone("picker", Color(0.05, 0.05, 0.065), Color(0.035, 0.035, 0.05), Color(0.09, 0.10, 0.13), 0.1, 0.2)
	_picker = Node3D.new()
	add_child(_picker)
	sculpt("onlooker3", black, Transform3D(Basis.from_scale(Vector3(1.15, 1.62, 1.2)), Vector3.ZERO), _picker)
	_put(_trees[_trees.size() - 1] + Vector3(1.4, 0, 0.8))
	for a: Array in [[-ROW, -ROW * 2.0], [ROW, 0.0], [-ROW * 1.5, ROW * 1.5], [ROW * 2.0, ROW * 2.4], [ROW * 1.8, -ROW * 2.2], [0.0, ROW * 3.4]]:
		_lights.append(lamp(Vector3(a[0], g(a[0], a[1]) + 2.8, a[1]), APPLE, 1.5, 11.0))
	var c := Vector3(0, 0, 34.0)
	c.y = g(c.x, c.z)
	chest(c, 4, PI)
	use_spot(Vector3(-2.2, 1.6 + g(-2.2, 0), 0.0), 3.4, func() -> String:
		if _taken >= 0.0 or _away > 0.0:
			return ""
		return ["Pick an apple", "Pick another", "Pick one more"][_picked], _pick)


## An apple tree nobody has pruned: short trunk, elbows, a tangle of twigs.
## Returns where apples can hang.
func _grow(tree: TownMesh) -> Array:
	var ends: Array = []
	var trunk: Array = []
	var girth: Array = []
	var p := Vector3(0, -0.4, 0)
	for k in 7:
		trunk.append(p)
		girth.append(lerpf(0.46, 0.27, k / 6.0) * (1.35 if k == 0 else 1.0))
		p += Vector3(rng.randf_range(-0.14, 0.14), 0.42, rng.randf_range(-0.14, 0.14))
	tree.tube(trunk, girth, "black_bark", 10)
	for k in 5:                                      # roots
		var a := TAU * k / 5.0 + rng.randf() * 0.6
		var d := Vector3(cos(a), 0, sin(a))
		tree.tube([Vector3(0, 0.45, 0) + d * 0.18, d * 0.62 + Vector3(0, 0.12, 0), d * 1.35 + Vector3(0, -0.12, 0)], [0.20, 0.14, 0.05], "black_bark", 7)
	var limb := func(from: Vector3, way: Vector3, long: float, thick: float, depth: int, again: Callable) -> void:
		var pts: Array = [from]
		var radii: Array = [thick]
		var q := from
		var steps := 5 if depth < 2 else 3
		for k in steps:
			way = (way + Vector3(rng.randf_range(-0.55, 0.55), rng.randf_range(-0.38, 0.42), rng.randf_range(-0.55, 0.55))).normalized()
			q += way * long / steps
			pts.append(q)
			radii.append(lerpf(thick, thick * 0.30, (k + 1.0) / steps))
			if depth < 3 and k > 0:
				var side := (way.cross(Vector3.UP).normalized() * (1.0 if (k + depth) % 2 else -1.0) + way * 0.5 + Vector3(0, rng.randf_range(-0.1, 0.5), 0)).normalized()
				again.call(q, side, long * rng.randf_range(0.42, 0.62), radii[k + 1] * 0.72, depth + 1, again)
		tree.tube(pts, radii, "black_bark", 7 if depth == 0 else (5 if depth == 1 else 4))
		if depth == 2:
			ends.append(q)
	var top: Vector3 = trunk[6]
	for k in 4:
		var a := TAU * k / 4.0 + rng.randf_range(-0.4, 0.4)
		limb.call(top, Vector3(cos(a), 0.55, sin(a)).normalized(), rng.randf_range(2.6, 3.5), 0.21, 0, limb)
		await breathe()
	return ends


func _apple(at: Vector3) -> void:
	if at.y - g(at.x, at.z) < 1.3:
		return
	var turn := 0.0
	var size := 1.0
	if not _fruit.is_empty():
		turn = rng.randf() * TAU
		size = rng.randf_range(0.85, 1.25)
	_fruit.append(Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at - Vector3(0, 0.12, 0)))


func _hang() -> void:
	tm.tube([Vector3(0, 0.16, 0), Vector3(0.01, 0.06, 0)], [0.008, 0.010], "black_bark", 4)
	tm.lathe(Vector3(0, -0.12, 0), [Vector2(0.0, 0.015), Vector2(0.045, 0.0), Vector2(0.09, 0.03), Vector2(0.122, 0.09), Vector2(0.125, 0.14), Vector2(0.095, 0.19), Vector2(0.04, 0.195), Vector2(0.0, 0.175)], 14, "pale_apple")
	var one := BeyondMats.commit(tm, self, "Apple0")
	tm = TownMesh.new()
	var squares: Dictionary = {}
	for i in _fruit.size():
		var key := Vector2i(floori(_fruit[i].origin.x / HANG), floori(_fruit[i].origin.z / HANG))
		if not squares.has(key):
			squares[key] = []
		(squares[key] as Array).append(i)
	_hung.resize(_fruit.size())
	for key: Vector2i in squares:
		var mid := Vector3((key.x + 0.5) * HANG, 0, (key.y + 0.5) * HANG)
		mid.y = g(mid.x, mid.z)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = one.mesh
		mm.instance_count = (squares[key] as Array).size()
		for n in mm.instance_count:
			var i: int = squares[key][n]
			_fruit[i].origin -= mid
			mm.set_instance_transform(n, _fruit[i])
			_fruit[i].origin += mid
			_hung[i] = [mm, n, mid]
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		mi.visibility_range_end = 200.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = "Apples_%d_%d" % [key.x, key.y]
		add_child(mi)
	one.queue_free()


func _show_apple(i: int, on: bool) -> void:
	var xf := Transform3D(_fruit[i].basis if on else Basis.from_scale(Vector3.ONE * 0.0001), _fruit[i].origin - (_hung[i][2] as Vector3))
	(_hung[i][0] as MultiMesh).set_instance_transform(_hung[i][1], xf)


## The picker's ladder against the tree by the path, and the baskets, all full.
func _things() -> void:
	var y := g(-3.2, 0)
	tm.push(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 0.24), Vector3(-4.9, y - 0.1, -1.6)))
	for sd: float in [-0.30, 0.30]:
		beam([Vector3(sd * 1.25, 0, 0), Vector3(sd, 2.0, 0.02), Vector3(sd * 0.75, 4.1, 0)], 0.09, 0.07, "wreck_rib", Vector3.RIGHT)
	for k in 9:
		var h := 0.4 + k * 0.42
		var w := lerpf(0.36, 0.24, k / 8.0)
		if k != 5:
			beam([Vector3(-w, h, 0), Vector3(w, h + rng.randf_range(-0.03, 0.03), 0)], 0.055, 0.055, "wreck_wood")
	tm.pop()
	await breathe()
	for q: Array in [[-2.3, 0.4, 1.0], [-1.5, 1.5, 0.8], [2.6, 10.5, 1.0], [-2.9, -14.0, 0.9]]:
		var at := Vector3(q[0], g(q[0], q[1]), q[1])
		var s: float = q[2]
		tm.lathe(at, [Vector2(0.0, 0.02), Vector2(0.24 * s, 0.0), Vector2(0.30 * s, 0.12 * s), Vector2(0.37 * s, 0.34 * s), Vector2(0.40 * s, 0.38 * s), Vector2(0.37 * s, 0.40 * s), Vector2(0.33 * s, 0.34 * s), Vector2(0.0, 0.30 * s)], 16, "wreck_rope")
		for k in 13:
			var a := k * 2.39996
			var r := sqrt(k / 13.0) * 0.27 * s
			tm.blob(at + Vector3(cos(a) * r, 0.36 * s + 0.05 * (1.0 - r / 0.3), sin(a) * r), Vector3(0.088, 0.080, 0.088) * s, "pale_apple", 9, 6)
		await breathe()


func _put(at: Vector3) -> void:
	at.y = g(at.x, at.z)
	_picker.position = at
	var to := (you() - at) * Vector3(1, 0, 1)
	if to.length() > 0.5:
		_picker.rotation.y = atan2(-to.x, -to.z)


func _pick() -> void:
	_picked += 1
	sound("chain_knock", you() + Vector3(0, 2, 0), -10.0, 1.6, 30.0)
	var near := -1
	for i in _fruit.size():                             # one goes from the nearest tree
		if not _gone.has(i) and (near < 0 or _fruit[i].origin.distance_to(you()) < _fruit[near].origin.distance_to(you())):
			near = i
	if near >= 0:
		_gone.append(near)
		_show_apple(near, false)
	var h := Combat.health_of(player) if is_instance_valid(player) else null
	match _picked:
		1:
			if h:
				h.heal(99999.0)
			say("Cold, and very sweet. You feel well. A branch moves, two rows over.")
		2:
			if h:
				h.heal(99999.0)
			say("Sweeter. Somebody has stopped picking, to listen.")
		_:
			_taken = 0.0
			_picked = 0


func tick(delta: float, d: float) -> void:
	_t += delta
	_away = maxf(0.0, _away - delta)
	for i in _lights.size():
		_lights[i].light_energy = 1.4 + 0.25 * sin(_t * 0.8 + i * 1.9)
	var p := you()
	# The picker: nearer with every apple, never seen to move.
	if _taken < 0.0 and d < 60.0 and not in_view(_picker.global_position + Vector3(0, 1.5, 0), 2.2):
		var want: float = [27.0, 15.0, 7.5][_picked]
		if absf(_picker.position.distance_to(p) - want) > want * 0.35:
			var best := Vector3.INF
			for q: Vector3 in _trees:
				var at := q + (p - q).cross(Vector3.UP).normalized() * 0.9           # beside a trunk, never in one
				if absf(at.distance_to(p) - want) < absf(best.distance_to(p) - want) and not in_view(to_global(at) + Vector3(0, 1.5, 0), 2.2):
					best = at
			if best != Vector3.INF:
				_put(best)
				if _picked > 0:
					sound("walker_stop", best, -12.0, 1.5, 40.0)
	if _taken >= 0.0:
		_take(delta, p)


## Three was one too many. It takes the apple back out of your hand.
func _take(delta: float, p: Vector3) -> void:
	if _dark == null:
		var layer := CanvasLayer.new()
		layer.layer = 90
		_dark = ColorRect.new()
		_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
		_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_dark)
		Blackout.watch(_dark)
		add_child(layer)
	var was := _taken
	_taken += delta
	_dark.color = Color(0.0, 0.0, 0.01, clampf(_taken / 0.25, 0.0, 1.0) * clampf((3.0 - _taken) / 0.7, 0.0, 1.0))
	if was < 0.3 and _taken >= 0.3:
		for l in _lights:
			l.visible = false
		sound("breath_in", p + Vector3(0, 2, 0), 4.0, 1.1, 30.0)
		var c := camera()
		var ahead := -(global_transform.basis.inverse() * c.global_transform.basis.z) if c else Vector3(0, 0, -1)
		ahead = (ahead * Vector3(1, 0, 1)).normalized()
		_put(p + ahead * 2.3)                                    # when the light comes back
	if was < 5.2 and _taken >= 5.2:
		_dark.color.a = 1.0
	if _taken > 5.2:
		_dark.color.a = clampf((6.4 - _taken) / 0.9, 0.0, 1.0)
		if was < 5.2:
			for l in _lights:
				l.visible = true
			_put(_trees[0])
	if _taken > 6.5:
		_taken = -1.0
		_away = 90.0
		_dark.color.a = 0.0
		if not keepsake(&"place_black_apple"):
			say("Your hands are empty. They smell of apples.")


func rest() -> void:
	_picked = 0
	_taken = -1.0
	if _dark:
		_dark.color.a = 0.0
	for i in _gone:
		_show_apple(i, true)
	_gone.clear()
	for l in _lights:
		l.visible = true
