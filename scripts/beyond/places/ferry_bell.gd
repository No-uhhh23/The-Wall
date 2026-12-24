extends "res://scripts/beyond/places/stead.gd"
## Ring for the Ferry: a jetty on crooked piles, a raft on a rope that runs out into the
## water, and a bell. Ring it and a light out there starts toward you, and stops.

const OUT := 26.0        # how far the jetty goes
const DECK := 1.35

var _raft: Node3D
var _bell: Node3D
var _far: Node3D
var _lamp: OmniLight3D
var _rung := -1.0
var _times := 0
var _clapper := Vector3.ZERO


func tint() -> Dictionary:
	return {"stone_a": Color(0.45, 0.46, 0.46), "stone_b": Color(0.33, 0.35, 0.37), "stone_c": Color(0.54, 0.52, 0.48)}


func _deck_y() -> float:
	return -global_position.y + DECK


func _line(t: float) -> Vector3:      # the jetty wanders: whoever built it followed the firm ground
	return Vector3(1.6 * sin(t * 2.6) - 0.6 * t, 0, 3.0 + OUT * t)


func draw() -> void:
	var top: float = DECK - k.at.origin.y
	var n := 13
	var solid := PackedVector3Array()
	for i in n:
		var t := i / float(n - 1)
		var c := _line(t)
		var side := (_line(minf(t + 0.05, 1.0)) - _line(maxf(t - 0.05, 0.0))).normalized().cross(Vector3.UP)
		for s: float in [-1.0, 1.0]:      # piles, some long enough to tie to
			var p := c + side * s * 1.25
			var up := 1.35 if (i + int(s)) % 4 == 0 or i == n - 1 else 0.12
			var foot := Vector3(p.x + s * side.x * 0.25 + rng.randfn(0, 0.10), k._g(p.x, p.z) - 0.9, p.z + s * side.z * 0.25)
			k.pole(foot, Vector3(p.x, top + up, p.z), 0.17, 0.14, "timber_old", null, 9, 0.02)
			if up > 1.0:
				k.lashing(Vector3(p.x, top + 0.75, p.z), Vector3.UP, 0.15)
				k.pole_shape(Vector3(p.x, top, p.z), Vector3(p.x, top + up, p.z), 0.16)
		k.board(c - side * 1.5 + Vector3(0, top - 0.17, 0), c + side * 1.5 + Vector3(0, top - 0.16, 0), 0.2, 0.18, Vector3(0, 0, 1), "timber_old")
		if i % 2 == 0 and i < n - 1:      # braces
			k.pole(Vector3(c.x, 0, c.z) - side * 1.3 + Vector3(0, top - 1.6, 0), c + side * 1.2 + Vector3(0, top - 0.3, 0), 0.07, 0.06, "timber_old", null, 7)
	var planks := 98
	for i in planks:
		var t := i / float(planks)
		var c := _line(t)
		var d := (_line(minf(t + 0.03, 1.0)) - _line(maxf(t - 0.03, 0.0))).normalized()
		var side := d.cross(Vector3.UP)
		if i in [37, 38, 61]:
			continue      # gone; one can step over
		var w := 1.25 + rng.randf_range(-0.12, 0.16)
		var tilt := rng.randfn(0, 0.012) + (0.10 if i == 60 else 0.0)
		k.board(c - side * w + Vector3(0, top - tilt, 0), c + side * (w + rng.randf_range(-0.1, 0.12)) + Vector3(0, top + tilt, 0), OUT / planks * 0.93, 0.07, Vector3.UP, "boards_grey" if i % 9 else "boards_barn")
	for i in 16:
		var q := []
		for e: Vector2 in [Vector2(i, -1), Vector2(i + 1, -1), Vector2(i + 1, 1), Vector2(i, 1)]:
			var c := _line(e.x / 16.0)
			q.append(c + Vector3(e.y * 1.3, top + 0.04, 0))
		solid.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	# the shore end: a ramp of stones up to the deck
	var s0 := _line(0.0)
	var q := [s0 + Vector3(-1.4, top + 0.04, 0), s0 + Vector3(1.4, top + 0.04, 0), Vector3(s0.x + 1.4, k._g(s0.x, s0.z - 5.0) - 0.05, s0.z - 5.0), Vector3(s0.x - 1.4, k._g(s0.x, s0.z - 5.0) - 0.05, s0.z - 5.0)]
	solid.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	for i in 9:
		var t := i / 8.0
		k.stones.put("flat", Vector3(s0.x + rng.randfn(0, 0.12), lerpf(top - 0.02, k._g(s0.x, s0.z - 5.0) + 0.02, t), s0.z - 0.3 - 4.6 * t), Vector3(2.6, 0.30, 0.85), Kit.Loose.turned(6, rng.randfn(0, 4), 0), 0.4, 0.4)
		for sx: float in [-1.0, 1.0]:
			k.stones.put("round", Vector3(s0.x + sx * 1.6, lerpf(top - 0.35, k._g(s0.x, s0.z - 5.0) - 0.1, t), s0.z - 0.3 - 4.6 * t), Vector3(1.0, 0.7, 0.9), Kit.Loose.turned(0, i * 47, 0), 0.6, 0.4)
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(solid)
	k.tm.add_shape(sh, Transform3D.IDENTITY, "wood")
	# the bell: the first thing one sees from the hills. Two whitewashed masts over the head of the jetty, a crooked
	# beam with a little roof of its own, and under it a bell somebody took off a ship ten times the raft's size
	var e := _line(0.0) + Vector3(0, top, 1.1)
	for sx: float in [-1.0, 1.0]:
		var foot := Vector3(e.x + sx * 2.35, k._g(e.x + sx * 2.35, e.z) - 1.0, e.z)
		var head := e + Vector3(sx * 1.95, 5.5, 0)
		k.pole(foot, head, 0.27, 0.20, "timber_old", null, 11, 0.012)
		k.pole_shape(foot, head, 0.26)
		for band: Array in [[0.30, 0.44, "limewash"], [0.44, 0.52, "cloth_rust"], [0.52, 0.66, "limewash"]]:      # painted, so that a boat finds it
			var u: Vector3 = foot.lerp(head, band[0])
			var v: Vector3 = foot.lerp(head, band[1])
			k.pole(u, v, lerpf(0.27, 0.20, band[0]) + 0.012, lerpf(0.27, 0.20, band[1]) + 0.012, band[2], null, 11, 0.0)
		for sz: float in [-1.0, 1.0]:      # shores against the wind
			k.pole(Vector3(e.x + sx * 2.7, k._g(e.x + sx * 2.7, e.z + sz * 2.3) - 0.6, e.z + sz * 2.3), foot.lerp(head, 0.68), 0.12, 0.09, "timber_old", null, 8, 0.02)
		k.pole(head + Vector3(-sx * 1.3, -0.15, 0), head + Vector3(-sx * 0.05, -1.35, 0), 0.09, 0.09, "timber_old", null, 7)
		k.lashing(head + Vector3(0, -0.28, 0), Vector3.UP, 0.25)
		k.lantern_on(e + Vector3(sx * 2.05, 0.2, -0.05), Vector3(sx * 0.55, 0, -0.35), 3.0)
	k.pole(e + Vector3(-2.75, 5.38, 0), e + Vector3(2.8, 5.55, 0), 0.21, 0.18, "timber_old", null, 10, 0.02)
	k.into(e + Vector3(0, 5.72, 0))
	k.roof(5.2, 1.5, 0.0, 0.85, 0.30, "shingle_red", Callable(), 0.06)
	k.out()
	k.pole(e + Vector3(1.95, 5.4, 0), e + Vector3(2.0, 9.0, 0), 0.10, 0.05, "timber_old", null, 8, 0.01)
	k.rag(e + Vector3(2.0, 8.85, 0.05), e + Vector3(4.7, 8.45, 0.5), 0.85, "cloth_rust", 0.4)
	_clapper = e + Vector3(0, 5.22, 0)
	# a roof for those who wait, a bench worn in two places, what they left behind
	var w := Vector3(5.2, 0, -1.5)
	k.into(Vector3(w.x, k._span(w, 4.6, 3.2, -20.0).y, w.z), -20.0)
	for x: float in [-2.0, 2.0]:
		k.pole(Vector3(x, -1.4, 1.2), Vector3(x, 2.3, 1.2), 0.12, 0.10, "timber_old", null, 8)
		k.pole(Vector3(x, -1.4, -1.2), Vector3(x, 2.3, -1.2), 0.12, 0.10, "timber_old", null, 8)
	k._decking(-2.2, 2.2, 0.12, -1.4, 1.5, "boards_grey", 0.08)
	k.boarding(-2.0, 2.0, 0.1, 2.3, -1.25, "boards_blue", [], 0.06)
	k.roof(4.2, 2.6, 2.3, 1.15, 0.45, "shingle_red", Callable(), 0.12)
	TownFurniture.bench(k.fine, Vector3(0, 0.16, -0.8), 0.0, 3.2)
	Kit.TownWares.backpack(k.fine, Vector3(1.35, 0.16, 0.2), 30.0, rng)
	Kit.TownWares.boots(k.fine, Vector3(-1.2, 0.16, -0.2), 5.0)
	for i in 23:      # days, scratched on the back boards, in fives
		var g := i / 5
		var x := -1.5 + g * 0.42 + (i % 5) * 0.065
		k.fine.box(Vector3(x if i % 5 < 4 else x - 0.13, 1.45, -1.20), Vector3(0.012, 0.17, 0.008), "candle", Vector3(0, 0, 0 if i % 5 < 4 else 62), false)
	k._box_shape(Vector3(0, 1.1, -1.25), Vector3(4.0, 2.2, 0.15), "wood")
	k.out()
	# the rope the raft goes on: a post as thick as a mast, and out it runs
	var post := _line(1.0) + Vector3(2.3, 0, 0.5)
	k.pole(Vector3(post.x, k._g(post.x, post.z) - 1.2, post.z), Vector3(post.x + 0.12, top + 2.1, post.z), 0.30, 0.24, "timber_old", null, 11, 0.01)
	for j in 5:
		k.lashing(Vector3(post.x + 0.1, top + 1.2 + j * 0.11, post.z), Vector3.UP, 0.27)
	k.rope(Vector3(post.x, top + 1.5, post.z), Vector3(post.x + 3.0, -k.at.origin.y - 0.5, post.z + 46.0), 1.2, 0.05, "rope", false)
	for i in 3:
		var j := _line(0.35 + 0.2 * i)
		k.lantern_on(Vector3(j.x + 1.45, top - 0.2, j.z), Vector3(-0.5, 0, 0), 2.5)
	k.rope(_line(0.0) + Vector3(-1.3, top + 0.9, 0), _line(0.0) + Vector3(-1.3, top + 0.1, 0), 0.0, 0.01)
	# nets, floats, a dinghy pulled up and turned over, crates that were never fetched
	k.boat(k._at(-6.5, 3.5, 0.55), 70.0, 4.2, 1.5, 0.75, Vector3(0, 0, 158), {"skin": "boards_green"})
	for i in 5:
		TownFurniture.crate(k.fine, k._at(-4.4 - (i % 3) * 0.95, -2.8 - (i / 3) * 0.9, 0.0), 0.8, i * 13.0)
	TownFurniture.barrel(k.fine, k._at(-3.2, -3.6))
	Kit.TownWares.rope_coil(k.fine, _line(0.72) + Vector3(0.8, top + 0.05, 0), 0.3, 6)
	k.stones.heap(Vector2(4.5, 6.5), 2.2, 15, 0.9, 0.3, 0.5)
	k.stones.heap(Vector2(-5.0, 9.0), 2.6, 15, 1.0, 0.3, 0.5)
	k.weeds(Vector3(3, 0, 3), 5.0, 12, ["spikes"])


func dress() -> void:
	var top := _deck_y()
	const BIG := 1.85
	_bell = piece("Bell", _clapper, func() -> void:
		var cut := func(q: Array) -> Array: return q.map(func(v: Vector2) -> Vector2: return v * BIG)
		k.tm.lathe(Vector3(0, -0.95 * BIG, 0), cut.call([Vector2(0.44, 0.0), Vector2(0.46, 0.05), Vector2(0.38, 0.16), Vector2(0.30, 0.38), Vector2(0.26, 0.58), Vector2(0.20, 0.72), Vector2(0.08, 0.80), Vector2(0, 0.81)]), 28, "bronze")
		k.tm.lathe(Vector3(0, -0.95 * BIG, 0), cut.call([Vector2(0.43, 0.01), Vector2(0.34, 0.16), Vector2(0.27, 0.38), Vector2(0.22, 0.60), Vector2(0, 0.70)]), 24, "ancient_dark")
		for y: float in [0.13, 0.19, 0.50]:      # raised bands
			var r := 0.40 if y < 0.15 else 0.375 if y < 0.3 else 0.285
			k.tm.lathe(Vector3(0, (-0.95 + y) * BIG, 0), cut.call([Vector2(r - 0.01, 0), Vector2(r + 0.018, 0.015), Vector2(r - 0.02, 0.035)]), 28, "copper_old")
		for i in 6:      # the loops it hangs by
			var a := TAU * i / 6.0
			k.tm.tube([Vector3(cos(a) * 0.05, -0.17, sin(a) * 0.05) * BIG, Vector3(cos(a) * 0.12, -0.08, sin(a) * 0.12) * BIG, Vector3(cos(a) * 0.03, 0.01, sin(a) * 0.03) * BIG], [0.05, 0.05, 0.05], "bronze", 6)
		k.tm.tube([Vector3(0, -0.4, 0) * BIG, Vector3(0, -0.98, 0) * BIG], [0.04, 0.05], "iron_rust", 6)
		k.tm.blob(Vector3(0, -1.0, 0) * BIG, Vector3(0.16, 0.16, 0.16), "iron_rust", 10, 7)
		k.tm.tube([Vector3(0, -1.05 * BIG, 0), Vector3(0.03, -2.9, 0), Vector3(0, -3.7, 0)], [0.022, 0.022, 0.05], "rope", 6)
		k.tm.tube([Vector3(0, -3.62, 0), Vector3(0, -3.98, 0)], [0.065, 0.05], "cloth_rust", 7), 420.0)
	_raft = piece("Raft", _line(1.0) + Vector3(0.6, top - 1.05, 3.2), func() -> void:
		for i in 9:
			k.trunk(Vector3(-1.75 + i * 0.44, 0.0, -2.5 + 0.12 * sin(i * 2.0)), Vector3(-1.75 + i * 0.44, 0.0, 2.5 + 0.15 * sin(i * 3.0)), 0.21, 0.95)
		for z: float in [-1.8, 0.0, 1.8]:
			k.board(Vector3(-1.95, 0.24, z), Vector3(1.95, 0.24, z), 0.22, 0.10, Vector3.UP, "timber_old")
			for i in 9:
				k.lashing(Vector3(-1.75 + i * 0.44, 0.10, z + 0.2), Vector3.BACK, 0.215)
		k.pole(Vector3(1.75, 0.1, -1.2), Vector3(1.75, 1.7, -1.2), 0.09, 0.07, "timber_old", null, 8)
		k.pole(Vector3(1.75, 0.1, 1.2), Vector3(1.75, 1.7, 1.2), 0.09, 0.07, "timber_old", null, 8)
		TownFurniture.stool(k.tm, Vector3(-0.8, 0.28, 0.9))
		TownFurniture.lantern(k.tm, Vector3(1.6, 1.6, -1.2), "glass_dark", 1.3), 300.0)
	var sh := BoxShape3D.new()
	sh.size = Vector3(4.0, 0.5, 5.2)
	body_of(sh, Transform3D(Basis(), Vector3(0, 0.03, 0)), _raft)
	_far = Node3D.new()
	add_child(_far)
	var ball := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = 0.32
	m.height = 0.7
	m.radial_segments = 10
	m.rings = 6
	ball.mesh = m
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.76, 0.42) * 1.2
	ball.material_override = glow
	_far.add_child(ball)
	_lamp = lamp(Vector3.ZERO, Color(1.0, 0.72, 0.4), 0.0, 14.0, _far)
	_far.visible = false
	use_spot(_clapper + Vector3(0.0, -3.8, 0), 2.4, func() -> String: return "" if _rung >= 0.0 and _rung < 26.0 else "Ring for the ferry", _ring)
	chest(Vector3(-5.6, k._g(-5.6, 6.3) + 0.05, 6.3), 2, 30.0)


func _ring() -> void:
	_rung = 0.0
	_times += 1
	hear("ship_bell", _clapper, 3.0, 0.8, 200.0)


func tick(delta: float, _d: float) -> void:
	if _bell == null or _far == null:
		return
	var t := Time.get_ticks_msec() * 0.001
	_raft.position.y = _deck_y() - 1.05 + 0.05 * sin(t * 0.9)
	_raft.rotation = Vector3(0.012 * sin(t * 0.8), 0, 0.016 * sin(t * 1.1 + 1.0))
	var swing := 0.03 * sin(t * 1.3)
	if _rung >= 0.0:
		var was := _rung
		_rung += delta
		swing += 0.55 * exp(-_rung * 0.5) * cos(_rung * 5.0)
		if was < 1.4 and _rung >= 1.4:
			hear("ship_bell", _clapper, -2.0, 0.8, 160.0)
		if was < 6.0 and _rung >= 6.0:
			hear("ship_bell", Vector3(12, 0, 150), -4.0, 0.66, 400.0)
		var on := smoothstep(6.0, 9.0, _rung) * (1.0 - smoothstep(24.0, 26.0, _rung))
		_far.visible = on > 0.0
		_far.position = Vector3(12.0, _deck_y() + 0.9 + 0.1 * sin(t * 1.4), lerpf(170.0, 62.0, smoothstep(7.0, 19.0, _rung)))
		_far.scale = Vector3.ONE * maxf(on, 0.01) * 2.2
		_lamp.light_energy = on * 2.0
		if was < 20.0 and _rung >= 20.0:
			if _times == 1:
				say("The light comes on across the water, unhurried, and stops just too far off to see who holds it. They seem to be counting. Then it goes out. One is not enough, perhaps, or one too many.", 9.0)
				keepsake(&"place_ferry_token")
			else:
				say("It comes a little less far this time.", 4.0)
	_bell.rotation.z = swing
