extends "res://scripts/beyond/places/stead.gd"
## The Landing Nobody Mentions: from the water, a few big rocks on a shore. From behind, the
## rocks are painted cloth on poles, and the shore is a warehouse. One of them wears a face
## chalked by somebody who had to sit there too long.

var _fake: Node3D
var _push := -1.0
const FAKE := Vector2(6.5, 5.5)


func tint() -> Dictionary:
	return {"stone_a": Color(0.36, 0.38, 0.43), "stone_b": Color(0.25, 0.27, 0.32), "stone_c": Color(0.46, 0.46, 0.48), "moss_color": Color(0.16, 0.26, 0.22)}


func draw() -> void:
	# the scenery, in a bow toward the water (-X): five flats, overlapping, with ways between them
	for q: Array in [[Vector2(-12.5, -11.0), 242.0, 8.5, 5.6, 1], [Vector2(-15.0, -2.5), 266.0, 10.5, 7.4, 2], [Vector2(-13.2, 7.5), 292.0, 9.0, 5.0, 3], [Vector2(-6.0, 14.5), 330.0, 8.0, 6.3, 4], [Vector2(-8.6, 2.4), 258.0, 5.0, 3.4, 5]]:
		_flat(k._at(q[0].x, q[0].y), q[1], q[2], q[3], q[4])
	# real rocks among them, so that nobody wonders
	for q: Array in [[-17.5, -7.8, 2.6], [-17.0, 4.0, 2.2], [-10.8, 13.8, 2.4], [-14.0, -16.5, 3.0], [2.0, 18.0, 2.2], [-0.5, 17.0, 1.5]]:
		var s: float = q[2]
		k.stones.put("round", k._at(q[0], q[1], s * 0.22), Vector3(s * 1.3, s, s * 1.15), Kit.Loose.turned(rng.randfn(0, 10), rng.randf() * 360.0, rng.randfn(0, 10)), 0.35, 0.6)
		k._box_shape(k._at(q[0], q[1], s * 0.25), Vector3(s, s * 0.8, s), "stone")
	_crane()
	_goods()
	# the black boat on its slip, sail furled, name painted out
	var b := k._at(-4.2, 6.6, 0.25)
	k.boat(b, 100.0, 9.0, 2.6, 1.35, Vector3(0, 0, 7), {"skin": "paint_black", "n": 12, "strakes": 7})
	k.pole(b + Vector3(0.2, 1.0, 0), b + Vector3(1.0, 8.6, -0.3), 0.13, 0.08, "timber_old", null, 8)
	k.pole(b + Vector3(-2.6, 5.4, 0.7), b + Vector3(4.0, 7.2, -1.3), 0.08, 0.05, "timber_old", null, 7)
	for i in 15:
		var t := i / 14.0
		var p := (b + Vector3(-2.4, 5.35, 0.7)).lerp(b + Vector3(3.8, 7.05, -1.3), t)
		k.tm.blob(p + Vector3(0, -0.16, 0), Vector3(0.50, 0.24 + 0.03 * (i % 2), 0.24), "cloth_slate", 9, 5)
		k.lashing(p, Vector3(0.95, 0.26, -0.29).normalized(), 0.12)
	for i in 7:
		k.pole(k._at(-9.0 + i * 1.5, 5.2, 0.05), k._at(-9.0 + i * 1.5, 8.2, 0.05), 0.11, 0.11, "log", null, 8, 0.01)
	# somebody lives here in turns: a hammock, a lamp with a shutter, cards left mid-game
	k.into(k._at(4.2, -6.5), 15.0)
	for x: float in [-1.7, 1.7]:
		k.pole(Vector3(x, -0.6, 0), Vector3(x * 1.12, 2.3, 0), 0.10, 0.08, "timber_old", null, 8)
	for i in 10:
		for j in 4:
			var f := func(u: float, v: float) -> Vector3: return Vector3(lerpf(-1.75, 1.75, u), 1.75 - 1.0 * sin(PI * u) * (0.75 + 0.25 * sin(PI * v)), (v - 0.5) * 1.1 * sin(PI * clampf(u, 0.04, 0.96)))
			var p := [f.call(i / 10.0, j / 4.0), f.call((i + 1) / 10.0, j / 4.0), f.call((i + 1) / 10.0, (j + 1) / 4.0), f.call(i / 10.0, (j + 1) / 4.0)]
			for n: Vector3 in [Vector3.UP, Vector3.DOWN]:
				k.tm.quad(p[0], p[1], p[2], p[3], "cloth_stripe", [Vector2(i, j) * 0.4, Vector2(i + 1, j) * 0.4, Vector2(i + 1, j + 1) * 0.4, Vector2(i, j + 1) * 0.4], [n, n, n, n])
	Kit.TownWares.bottle(k.fine, Vector3(0.4, 0.02, 0.8))
	Kit.TownWares.bottle(k.fine, Vector3(0.65, 0.02, 0.95), "glass_dark")
	k.out()
	TownFurniture.barrel(k.fine, k._at(1.2, 0.2))
	Kit.TownWares.dice_game(k.fine, k._at(1.2, 0.2, 1.02), rng)
	TownFurniture.crate(k.fine, k._at(2.3, 0.5), 0.55, 20.0)
	TownFurniture.crate(k.fine, k._at(0.4, 1.2), 0.55, 50.0)
	k.lantern_on(k._at(2.6, -1.4), Vector3(-0.5, 0, 0.1), 2.4)
	k.lantern_on(k._at(-3.6, -5.2), Vector3(0.4, 0, 0.3), 2.2)
	k.stones.pave(range(14).map(func(i: int) -> Vector2: return Vector2(15.0 - i * 1.15, 0.8 * sin(i * 0.5) - 2.0)), func(_t: float) -> float: return 1.5, func(t: float) -> float: return 0.55 - 0.3 * t)


## A stage rock: a skin of painted cloth with a rough crest in front, frame and props behind.
func _flat(p: Vector3, yaw: float, wide: float, high: float, seed_: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_ * 7
	noise.frequency = 0.22
	noise.fractal_octaves = 3
	k.into(p, yaw)
	const N := 26
	const M := 14
	var f := func(i: int, j: int) -> Vector3:
		var u := i / float(N) * 2.0 - 1.0
		var v := j / float(M)
		var x := u * wide * 0.5
		var crest := high * (1.0 - pow(absf(u), 2.6)) * (0.80 + 0.42 * noise.get_noise_1d(x * 2.3 + seed_ * 9.0)) + 0.25
		var y := crest * v - 0.35 * (1.0 - v)
		var facet := (1.0 - absf(noise.get_noise_2d(x * 1.1 + 40.0, y * 0.8)) * 3.4) * 0.55 + noise.get_noise_2d(x * 4.0, y * 6.0) * 0.35      # ribs and hollows, as the real ones have
		return Vector3(x + 0.25 * noise.get_noise_2d(y * 3.0, x), y, 1.9 * (1.0 - u * u) * (1.0 - 0.62 * v * v) - 0.9 + facet * (0.5 + 0.5 * sin(PI * v)))
	var turn := func(i: int, j: int) -> Vector3:
		var m: Vector3 = (f.call(mini(i + 1, N), j) - f.call(maxi(i - 1, 0), j)).cross(f.call(i, mini(j + 1, M)) - f.call(i, maxi(j - 1, 0))).normalized()
		return m if m.z > 0.0 else -m
	var solid := PackedVector3Array()
	for i in N:
		for j in M:
			var a: Vector3 = f.call(i, j)
			var b: Vector3 = f.call(i + 1, j)
			var c: Vector3 = f.call(i + 1, j + 1)
			var d: Vector3 = f.call(i, j + 1)
			var n: Vector3 = (b - a).cross(d - a).normalized()
			if n.z < 0.0:
				n = -n
			k.tm.quad(a, b, c, d, "painted_rock", [Vector2(a.x, a.y), Vector2(b.x, b.y), Vector2(c.x, c.y), Vector2(d.x, d.y)], [turn.call(i, j), turn.call(i + 1, j), turn.call(i + 1, j + 1), turn.call(i, j + 1)])
			var back := -n * 0.05
			k.tm.quad(a + back, b + back, c + back, d + back, "cloth_oat", [Vector2(a.x, a.y), Vector2(b.x, b.y), Vector2(c.x, c.y), Vector2(d.x, d.y)], [-n, -n, -n, -n])
			solid.append_array([a, b, c, a, c, d])
	for i in range(0, N, 1):      # the hem rolled over a cord
		k.tm.tube([f.call(i, M), f.call(i + 1, M)], [0.05, 0.05], "rope", 5)
	for i: int in [3, 6, 10, 13]:      # studs, rails and a prop with a stone on its foot
		var top: Vector3 = f.call(i, M - 1)
		var foot: Vector3 = f.call(i, 1)
		k.pole(foot + Vector3(0, -0.6, -0.45), top + Vector3(0, 0, -0.22), 0.07, 0.06, "timber_old", null, 7, 0.01)
		k.pole(top * Vector3(1, 0.75, 1) + Vector3(0, 0, -0.2), Vector3(foot.x, 0.0, -2.6), 0.06, 0.05, "timber_old", null, 7, 0.01)
		var w := k.here(Vector3(foot.x, 0.12, -2.65))
		k.stones.put("round", k._at(w.x, w.z, 0.14), Vector3(0.6, 0.4, 0.5), Kit.Loose.turned(0, i * 50, 0), 0.2, 0.5)
	for j: int in [3, 6]:
		var line := []
		for i in range(1, N):
			line.append((f.call(i, j) as Vector3) + Vector3(0, 0, -0.18))
		k.tm.tube(line, k._same(line.size(), 0.045), "timber_old", 6)
	if seed_ == 2:      # the face, in chalk, on the back
		var at0: Vector3 = f.call(8, 4)
		k.into(at0 + Vector3(0, 0, -0.42), 180.0)
		for e: float in [-0.35, 0.35]:
			k.fine.tube([Vector3(e - 0.10, 0.30, 0), Vector3(e, 0.38, 0), Vector3(e + 0.10, 0.30, 0)], [0.018, 0.018, 0.018], "candle", 4)
		k.fine.tube([Vector3(-0.42, -0.1, 0), Vector3(-0.2, -0.28, 0), Vector3(0.1, -0.30, 0), Vector3(0.45, -0.02, 0)], [0.018, 0.02, 0.02, 0.018], "candle", 4)
		k.out()
	var sh := ConcavePolygonShape3D.new()
	sh.backface_collision = true
	sh.set_faces(solid)
	k.tm.add_shape(sh, Transform3D.IDENTITY, "wood")
	k.out()


## A gallows of ships' timbers on a turntable, with a skiff hanging in its slings.
func _crane() -> void:
	var c := k._at(-7.5, -7.0, 0.0)
	k.tm.lathe(c, [Vector2(1.7, -0.6), Vector2(1.7, 0.25), Vector2(1.6, 0.34), Vector2(0, 0.34)], 18, "timber_old")
	k.pole(c + Vector3(0, 0.2, 0), c + Vector3(0, 7.2, 0), 0.30, 0.24, "timber_old", null, 10, 0.005)
	k.pole(c + Vector3(0.9, 0.4, 0.9), c + Vector3(0, 4.0, 0), 0.14, 0.12, "timber_old", null, 8)
	k.pole(c + Vector3(-0.2, 7.0, -0.1), c + Vector3(-6.4, 8.6, -2.6), 0.20, 0.13, "timber_old", null, 9, 0.01)
	k.pole(c + Vector3(-0.1, 4.4, 0), c + Vector3(-3.6, 7.7, -1.45), 0.15, 0.13, "timber_old", null, 8, 0.01)
	k.lashing(c + Vector3(0, 6.9, 0), Vector3.UP, 0.27)
	k.rope(c + Vector3(-6.2, 8.5, -2.5), c + Vector3(1.6, 1.0, 0.7), 0.15, 0.035, "rope", false)
	k._box_shape(c, Vector3(2.4, 1.0, 2.4), "wood")
	k.pole_shape(c, c + Vector3(0, 5, 0), 0.35)
	var hook := c + Vector3(-6.2, 6.9, -2.5)
	k.rope(c + Vector3(-6.2, 8.5, -2.5), hook, 0.0, 0.035, "rope", false)
	k.tm.lathe(hook - Vector3(0, 0.15, 0), [Vector2(0.10, 0), Vector2(0.20, 0.12), Vector2(0.20, 0.28), Vector2(0.10, 0.4)], 9, "timber_old")
	var keel := hook - Vector3(0, 3.1, 0)
	k.boat(keel, 24.0, 5.2, 1.7, 0.8, Vector3(4, 0, -9), {"skin": "boards_grey"})
	var b := Basis(Vector3.UP, deg_to_rad(24.0))
	for z: float in [-1.7, 1.7]:
		for x: float in [-0.72, 0.72]:
			k.rope(hook, keel + b * Vector3(x, 0.9 - 0.06 * z, z), 0.0, 0.025, "rope", false)


func _goods() -> void:
	# stacks under tarred cloth, corners showing what is in them
	for q: Array in [[Vector2(-2.5, -10.0), 20.0, 3.4, 2.2, 1.9], [Vector2(8.0, -1.0), 74.0, 3.0, 2.4, 2.2], [Vector2(5.0, 11.0), -30.0, 2.6, 2.0, 1.5]]:
		k.into(k._at(q[0].x, q[0].y), q[1])
		var w: float = q[2]
		var d: float = q[3]
		var h: float = maxf(q[4], w * 0.74)
		for i in 3:
			for j in 2:
				TownFurniture.crate(k.tm, Vector3((i - 1) * w / 3.0, 0, (j - 0.5) * d * 0.52), w / 3.0 * 0.96, rng.randfn(0, 4))
		TownFurniture.crate(k.tm, Vector3(w * 0.16, w / 3.0 * 0.98, 0), w / 3.0, 12.0)
		var f := func(u: float, v: float) -> Vector3:
			var x := u * (w * 0.5 + 0.55)
			var z := v * (d * 0.5 + 0.55)
			var top := h * 0.98 * (1.0 - smoothstep(0.55, 1.0, absf(u))) * (1.0 - smoothstep(0.5, 1.0, absf(v)))
			var fold := 0.10 * sin(u * 9.0 + v * 4.0) * smoothstep(0.5, 1.0, maxf(absf(u), absf(v)))
			return Vector3(x * lerpf(0.82, 1.0, 1.0 - top / h), top + 0.10 + fold + 0.42 * smoothstep(0.7, 1.0, u) * smoothstep(0.4, 1.0, v), z * lerpf(0.86, 1.0, 1.0 - top / h))
		for i in 12:
			for j in 10:
				if i == 11 and j == 9:
					continue
				var p := [f.call(i / 6.0 - 1.0, j / 5.0 - 1.0), f.call((i + 1) / 6.0 - 1.0, j / 5.0 - 1.0), f.call((i + 1) / 6.0 - 1.0, (j + 1) / 5.0 - 1.0), f.call(i / 6.0 - 1.0, (j + 1) / 5.0 - 1.0)]
				var n: Vector3 = ((p[3] as Vector3) - (p[0] as Vector3)).cross((p[1] as Vector3) - (p[0] as Vector3)).normalized()
				var uv := p.map(func(e: Vector3) -> Vector2: return Vector2(e.x, e.z + e.y))
				k.tm.quad(p[0], p[1], p[2], p[3], "cloth_slate", uv, [n, n, n, n])
				k.tm.quad(p[0], p[1], p[2], p[3], "cloth_slate", uv, [-n, -n, -n, -n])
		for z: float in [-0.35, 0.35]:
			k.rope(Vector3(-w * 0.5 - 0.7, 0.05, z * d), Vector3(w * 0.5 + 0.7, 0.05, z * d), -h * 1.03, 0.03)
		k._box_shape(Vector3(0, h * 0.5, 0), Vector3(w + 0.3, h, d + 0.3), "wood")
		k.out()
	for i in 6:
		TownFurniture.barrel(k.fine, k._at(10.2 - (i % 3) * 0.95, 4.0 - (i / 3) * 0.95), i != 4)
	Kit.TownWares.cloth_roll(k.fine, k._at(6.0, 1.8, 0.1), 30.0, "cloth_wine", 1.1)
	Kit.TownWares.strongbox(k.fine, k._at(-0.4, -7.4), 40.0)
	Kit.TownWares.rope_coil(k.fine, k._at(-5.4, -4.2, 0.0), 0.3, 6)


func dress() -> void:
	_fake = piece("Fake", k._at(FAKE.x, FAKE.y, 0.0), func() -> void:
		var noise := FastNoiseLite.new()
		noise.seed = 41
		noise.frequency = 0.5
		var f := func(i: int, j: int) -> Vector3:
			var a := TAU * (i % 14) / 14.0
			var v := j / 6.0
			var r := 1.15 * sqrt(maxf(1.0 - pow(v, 2.2), 0.0)) * (1.0 + 0.45 * noise.get_noise_2d(cos(a) * 2.0 + v * 2.0, sin(a) * 2.0))
			return Vector3(cos(a) * r * 1.25, v * 1.65 + 0.02, sin(a) * r)
		for i in 14:
			for j in 6:
				var a: Vector3 = f.call(i, j)
				var b: Vector3 = f.call(i + 1, j)
				var c: Vector3 = f.call(i + 1, j + 1)
				var d: Vector3 = f.call(i, j + 1)
				var n := (c - a).cross(d - b).normalized()
				if n.dot((a + c) * 0.5 - Vector3(0, 0.5, 0)) < 0.0:
					n = -n
				k.tm.quad(a, b, c, d, "painted_rock", [], [n, n, n, n])
				k.tm.quad(a - n * 0.04, b - n * 0.04, c - n * 0.04, d - n * 0.04, "cloth_oat", [], [-n, -n, -n, -n])
		for i in 7:
			k.tm.tube([f.call(i * 2, 0), f.call(i * 2, 2) * 0.96, f.call(i * 2, 4) * 0.96, Vector3(0, 1.58, 0)], [0.03, 0.03, 0.03, 0.03], "timber_old", 5), 300.0)
	chest(k._at(FAKE.x, FAKE.y, 0.02), 3, 200.0)
	use_spot(k._at(FAKE.x, FAKE.y, 0.9) + Vector3(-1.0, 0, 0.8), 2.0, func() -> String: return "" if _push >= 0.0 else "Push the boulder", func() -> void:
		_push = 0.0
		sound("stones_down", _fake.position, -14.0, 1.8, 20.0))


func tick(delta: float, _d: float) -> void:
	if _fake == null or _push < 0.0 or _push > 2.5:
		return
	var was := _push
	_push += delta
	var t := smoothstep(0.0, 1.1, _push)
	_fake.rotation.z = -1.75 * t + 0.10 * sin(_push * 9.0) * exp(-_push * 2.0)
	_fake.position = k._at(FAKE.x, FAKE.y) + Vector3(2.0 * t, 0.95 * sin(PI * 0.5 * t), 0)
	if was < 1.3 and _push >= 1.3:
		say("You put your shoulder to it and nearly fall over. It is cloth and laths, and weighs about as much as a chair.", 5.0)
