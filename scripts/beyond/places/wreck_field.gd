extends BeyondPlace
## The Wreck Field: ships a very long way from the water, some of them older
## than others, all lying with their bows toward the same point. In the middle
## hangs a ship's bell. Ring it and the lamps light in the wrecks one after
## another, each ship answers, and last of all something answers from the sea.

const LAMP := Color(1.0, 0.66, 0.32)
const BELL := Vector3(7.0, 0.0, -4.0)
const ANSWER := 1.7             # seconds between one ship and the next

var _lamps: Array = []          # {at, light, glow}
var _bell: Node3D
var _swing := 0.0
var _ring := -1.0               # seconds since the bell was rung, -1 = quiet
var _lit := 0
var _burn := 0.0
var _creak := 5.0



## A ship: L long, B wide, D deep; `from`..`to` how much of its length is left
## (0 stern, 1 bow), `whole` how much planking. Frame: keel amidships, bow at -Z.
class Hull:
	var L := 28.0
	var B := 7.0
	var D := 4.6
	var from := 0.0
	var to := 1.0
	var whole := 0.7
	var planks := 11
	var decked := true

	func half(t: float) -> float:
		var bow := pow(clampf((1.0 - t) / 0.42, 0.0, 1.0), 0.62)
		var stern := lerpf(0.62, 1.0, smoothstep(0.0, 0.35, t))
		return B * 0.5 * bow * stern

	func rail(t: float) -> float:
		return D + D * 0.42 * pow(absf(t - 0.42) / 0.58, 2.0)

	func keel(t: float) -> float:
		return D * 0.55 * pow(clampf((t - 0.80) / 0.20, 0.0, 1.0), 2.4)

	## The skin: t along, s from the keel (0) to the rail (1), side -1 or 1.
	func at(t: float, s: float, side: float, inward := 0.0) -> Vector3:
		var a := s * PI * 0.5
		var b := half(t) * pow(sin(a), 0.72) * (1.0 - 0.10 * smoothstep(0.65, 1.0, s))
		var k := keel(t)
		var y := k + (rail(t) - k) * pow(s, 1.55)
		var rake := D * 0.7 * smoothstep(0.75, 1.0, t) * s
		return Vector3(side * maxf(b - inward, 0.02), y + inward * (1.0 - s) * 0.8, L * (0.5 - t) - rake)

	func out(t: float, s: float, side: float) -> Vector3:
		var dt := at(minf(t + 0.02, 1.0), s, side) - at(maxf(t - 0.02, 0.0), s, side)
		var ds := at(t, minf(s + 0.03, 1.0), side) - at(t, maxf(s - 0.03, 0.0), side)
		var n := dt.cross(ds).normalized()
		return n if n.x * side > 0.0 or absf(n.x) < 0.02 and n.y < 0.0 else -n


func build() -> void:
	wake = 170.0
	# The great ship, her back broken; you can walk between the halves and into both.
	var great := Hull.new()
	great.L = 40.0
	great.B = 10.0
	great.D = 6.4
	great.planks = 14
	great.from = 0.50
	great.whole = 0.80
	await _ship("GreatBow", great, _lie(Vector3(-9, -1.5, 19), 62.0, -9.0, -6.0), 1)
	var stern := Hull.new()
	stern.L = great.L
	stern.B = great.B
	stern.D = great.D
	stern.planks = 14
	stern.to = 0.45
	stern.whole = 0.74
	await _ship("GreatStern", stern, _lie(Vector3(-15, -1.9, 27), 47.0, 13.0, 5.0), 0)
	# One on her side.
	var side := Hull.new()
	side.L = 25.0
	side.B = 6.6
	side.whole = 0.66
	await _ship("OnHerSide", side, _lie(Vector3(-42, -0.7, -14), -72.0, 58.0, 2.0), 1)
	# One that went down by the stern; her bow stands out of the sand.
	var diver := Hull.new()
	diver.L = 30.0
	diver.B = 7.4
	diver.from = 0.42
	diver.whole = 0.72
	await _ship("BowUp", diver, _lie(Vector3(34, -2.6, 34), 38.0, -12.0, 41.0), 0)
	# And ones there is little left of.
	for r: Array in [[Vector3(38, -1.5, -20), 78.0, 6.0, 22.0], [Vector3(-32, -1.9, -50), -35.0, -9.0, 19.0], [Vector3(2, -2.0, 62), 10.0, 14.0, 24.0]]:
		var bones := Hull.new()
		bones.L = r[3]
		bones.B = float(r[3]) * 0.27
		bones.D = float(r[3]) * 0.17
		bones.whole = 0.13
		bones.decked = false
		await _ship("Ribs", bones, _lie(r[0], r[1], r[2], 1.5), 0)
	_boat(Vector3(17, 0.0, -33), 24.0)
	await breathe()
	_boat(Vector3(-13, 0.0, -31), -130.0)
	await breathe()
	await _litter()
	await breathe()
	await _tide()
	await breathe()
	put("Litter", 260.0)
	await breathe()
	_pools()
	await breathe()
	_bell_frame()
	await boulders([[24, -47, 1.1], [27, -44, 0.6], [-52, 22, 1.4], [-49, 25, 0.7], [55, 8, 1.2], [57, 12, 0.5], [-22, 57, 1.0]])
	for c: Array in [[Vector3(-14.5, 0, 14.5), 4, 0.6], [Vector3(-37, 0, -7.5), 3, 2.3], [Vector3(29, 0, 23), 3, -0.6]]:
		var at: Vector3 = c[0]
		at.y = g(at.x, at.z)
		chest(at, c[1], c[2])
	use_spot(BELL + Vector3(0, 1.4 + g(BELL.x, BELL.z), 0), 2.6, func() -> String:
		return "Ring the ship's bell" if _ring < 0.0 else "", _ring_bell)


## Where a hull lies: bow `yaw` round, rolled over, bow lifted by `pitch` degrees.
func _lie(at: Vector3, yaw: float, roll: float, pitch: float) -> Transform3D:
	at.y += g(at.x, at.z)
	return Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, deg_to_rad(pitch)) * Basis(Vector3.BACK, deg_to_rad(roll)), at)


func _ship(what: String, h: Hull, lie: Transform3D, masts: int) -> void:
	var n := FastNoiseLite.new()
	n.seed = rng.randi() % 9999
	n.frequency = 1.0
	tm.push(lie)
	var faces := PackedVector3Array()
	var steps := roundi(h.L * (h.to - h.from) / 0.95)
	for sd: float in [-1.0, 1.0]:
		for p in h.planks:
			await breathe()
			var s0 := float(p) / h.planks
			var s1 := float(p + 1) / h.planks + 0.022
			var i := 0
			while i < steps:
				var run := rng.randi_range(3, 7)          # one board
				var t_a := lerpf(h.from, h.to, float(i) / steps)
				var t_b := lerpf(h.from, h.to, float(mini(i + run, steps)) / steps)
				i += run
				var worn := n.get_noise_2d((t_a + t_b) * h.L * 0.11, s0 * 2.4 + sd * 5.0) * 0.75 + 0.5
				var edge := smoothstep(0.0, 0.10, minf(absf(t_a - h.from) if h.from > 0.0 else 1.0, absf(t_b - h.to) if h.to < 1.0 else 1.0))
				if worn > h.whole * lerpf(1.18, 0.86, s0) - (1.0 - edge) * 0.28:
					continue
				_board(h, sd, s0, s1, t_a + rng.randf_range(0.0, 0.007), t_b - rng.randf_range(0.0, 0.007), mini(run, 5), faces)
		await breathe()
	# The frames, and the keel and stem they stand on.
	var ribs := roundi(h.L * (h.to - h.from) / 1.25)
	for i in ribs + 1:
		var t := lerpf(h.from, h.to, float(i) / ribs)
		if t > 0.965 or t < 0.02:
			continue
		await breathe()
		for sd: float in [-1.0, 1.0]:
			var top := rng.randf_range(0.93, 1.05) if rng.randf() < 0.72 else rng.randf_range(0.45, 0.85)
			var pts: Array = []
			for k in 9:
				pts.append(h.at(t, top * k / 8.0, sd, 0.13))
			beam(pts, 0.20, 0.24, "wreck_rib", Vector3.FORWARD, 0.72)
			if h.whole < 0.3:
				for k in range(3, 8, 2):
					var c := CapsuleShape3D.new()
					c.radius = 0.16
					c.height = (pts[k] as Vector3).distance_to(pts[mini(k + 2, 8)]) + 0.3
					var dir := ((pts[mini(k + 1, 8)] as Vector3) - (pts[k - 1] as Vector3)).normalized()
					tm.add_shape(c, Transform3D(Basis(Quaternion(Vector3.UP, dir)), pts[k]), "wood")
	await breathe()
	var spine: Array = []
	for k in 17:
		var t := lerpf(h.from, h.to, k / 16.0)
		spine.append(h.at(t, 0.0, 1.0) * Vector3(0, 1, 1) + Vector3(0, -0.12, 0))
	beam(spine, 0.34, 0.46, "wreck_rib")
	if h.to >= 1.0:
		var stem: Array = []
		for k in 9:
			stem.append(h.at(1.0, k / 8.0 * 1.08, 1.0) * Vector3(0, 1, 1) + Vector3(0, 0, -0.10))
		beam(stem, 0.30, 0.42, "wreck_rib", Vector3.RIGHT, 0.8)
		if h.whole > 0.5:            # the bowsprit, snapped
			var tip: Vector3 = stem[8]
			beam([tip + Vector3(0, -0.5, 2.6), tip + Vector3(0, 0.3, -1.0), tip + Vector3(0.1, 1.2, -3.6)], 0.30, 0.30, "wreck_rib", Vector3.UP, 0.6)
	if h.from <= 0.0 and h.whole > 0.3:       # the flat stern
		for k in h.planks:
			if rng.randf() > 0.82:
				continue
			var s := (k + 0.5) / h.planks
			var a := h.at(0.0, s, -1.0)
			var b := h.at(0.0, s, 1.0)
			beam([a, (a + b) * 0.5, b], 0.09, (h.at(0.0, s + 0.5 / h.planks, 1.0).y - h.at(0.0, s - 0.5 / h.planks, 1.0).y) * 0.96, "wreck_wood")
	if h.decked:
		_deck(h, faces)
		await breathe()
	for m in masts:
		await breathe()
		_mast(h, 0.60 if h.from > 0.3 else 0.46)
	if not faces.is_empty():
		var hull_shape := ConcavePolygonShape3D.new()
		hull_shape.backface_collision = true
		hull_shape.set_faces(faces)
		tm.add_shape(hull_shape, Transform3D(), "wood")
	await breathe()
	if h.decked:
		_hang_lamp(lie, h)
	tm.pop()
	put(what)
	await breathe()


## One plank of the skin, with its thickness, lapping over the one below.
func _board(h: Hull, sd: float, s0: float, s1: float, t0: float, t1: float, cuts: int, faces: PackedVector3Array) -> void:
	const THICK := 0.075
	var rows: Array = []
	var gone0 := rng.randf_range(0.0, 0.02)
	var gone1 := rng.randf_range(0.0, 0.02)
	for k in cuts + 1:
		var f := float(k) / cuts
		var lo := lerpf(t0, t1, f) + (gone0 if k == 0 else 0.0)
		var hi := lerpf(t0, t1, f) - (gone1 if k == cuts else 0.0)
		var n := h.out((lo + hi) * 0.5, (s0 + s1) * 0.5, sd)
		var a := h.at(lo, s0, sd) + n * 0.055       # the foot stands proud of the plank below
		var b := h.at(hi, minf(s1, 1.0), sd)
		rows.append([a, b, a - n * THICK, b - n * THICK, n, lo * h.L])
	var v0 := s0 * 7.0
	for k in cuts:
		var p: Array = rows[k]
		var q: Array = rows[k + 1]
		var wide := (p[0] as Vector3).distance_to(p[1])
		var uv := [Vector2(p[5], v0), Vector2(p[5], v0 + wide), Vector2(q[5], v0 + wide), Vector2(q[5], v0)]
		tm.quad(p[0], p[1], q[1], q[0], "wreck_wood", uv, [p[4], p[4], q[4], q[4]])
		tm.quad(p[2], p[3], q[3], q[2], "wreck_wood", uv, [-p[4], -p[4], -q[4], -q[4]])
		var down: Vector3 = ((p[0] as Vector3) - (p[1] as Vector3)).normalized()
		tm.quad(p[0], q[0], q[2], p[2], "wreck_rib", [], [down, down, down, down])
		tm.quad(p[1], q[1], q[3], p[3], "wreck_rib", [], [-down, -down, -down, -down])
		for v: Vector3 in [p[0], p[1], q[1], p[0], q[1], q[0]]:
			faces.append(v)
	for e: Array in [[rows[0], 1.0], [rows[cuts], -1.0]]:
		var r: Array = e[0]
		var n := Vector3(0, 0, e[1])
		tm.quad(r[0], r[1], r[3], r[2], "wreck_rib", [], [n, n, n, n])


## Deck beams, and what boards are left on them.
func _deck(h: Hull, faces: PackedVector3Array) -> void:
	const S := 0.80
	var t := h.from + 0.03
	while t < minf(h.to, 0.90):
		var a := h.at(t, S, -1.0, 0.2)
		var b := h.at(t, S, 1.0, 0.2)
		if rng.randf() < 0.82:
			beam([a, (a + b) * 0.5 + Vector3(0, 0.12, 0), b], 0.18, 0.24, "wreck_rib")
		t += 1.7 / h.L
	var across := int(h.B / 0.34)
	for i in across:
		var x := (float(i) + 0.5) / across * 2.0 - 1.0
		if absf(x) < 0.17:
			continue                 # the hatchway, open from end to end
		var t0 := h.from + rng.randf_range(0.0, 0.05)
		while t0 < h.to - 0.1:
			var t1 := t0 + rng.randf_range(2.6, 5.5) / h.L
			if rng.randf() < h.whole * 0.78 and h.half(t1) > absf(x) * h.B * 0.5 + 0.25:
				var pts: Array = []
				for k in 3:
					var q := lerpf(t0, t1, k / 2.0)
					var y := h.at(q, S, 1.0).y + 0.17 + 0.12 * (1.0 - x * x)
					pts.append(Vector3(x * h.B * 0.5, y + rng.randf_range(-0.02, 0.02), h.at(q, S, 1.0).z))
				beam(pts, 0.30, 0.06, "wreck_wood")
				for e in 2:
					var p: Vector3 = pts[e]
					var q: Vector3 = pts[e + 1]
					var w := Vector3(0.17, 0, 0)
					for v: Vector3 in [p - w, p + w, q + w, p - w, q + w, q - w]:
						faces.append(v)
			t0 = t1 + 0.004


func _mast(h: Hull, t: float) -> void:
	var foot := Vector3(0, 0.2, h.L * (0.5 - t))
	var tall := h.L * 0.42
	var pts: Array = []
	var radii: Array = []
	for k in 8:
		var f := k / 7.0
		pts.append(foot + Vector3(sin(f * 2.2) * 0.12, tall * f, f * f * 0.5))
		radii.append(lerpf(0.34, 0.20, f))
	tm.tube(pts, radii, "wreck_rib", 11)
	var top: Vector3 = pts[7]
	for k in 7:                      # where it broke: a crown of splinters
		var a := TAU * k / 7.0 + rng.randf() * 0.4
		var o := Vector3(cos(a), 0, sin(a)) * 0.13
		beam([top + o - Vector3(0, 0.3, 0), top + o * 0.8 + Vector3(0, rng.randf_range(0.2, 1.0), 0)], 0.10, 0.07, "wreck_rib", Vector3.RIGHT, 0.2)
	var shape := CylinderShape3D.new()
	shape.radius = 0.32
	shape.height = tall
	tm.add_shape(shape, Transform3D(Basis(), foot + Vector3(0, tall * 0.5, 0)), "wood")
	# The yard, slipped to one side, and the rags of the sail on it.
	var y := foot + Vector3(0, tall * 0.80, 0.32)
	var half := h.B * 0.74
	var l := y + Vector3(-half, -half * 0.30, -0.10)
	var r := y + Vector3(half, half * 0.30, -0.10)
	tm.tube([l, l.lerp(y, 0.5) + Vector3(0, 0.05, 0), y, r.lerp(y, 0.5) + Vector3(0, -0.04, 0), r], [0.08, 0.13, 0.16, 0.13, 0.07], "wreck_rib", 9)
	_rags(l, r, tall * 0.50)
	for k in 5:                      # what is left of the shrouds
		var sd := -1.0 if k % 2 == 0 else 1.0
		var end := h.at(clampf(t + (k - 2) * 0.05, h.from, h.to), 1.0, sd)
		var a: Vector3 = pts[6]
		var sag := Vector3(0, -rng.randf_range(0.4, 1.1), 0)
		tm.tube([a, a.lerp(end, 0.35) + sag * 0.8, a.lerp(end, 0.7) + sag, end], [0.028, 0.028, 0.028, 0.028], "wreck_rope", 5)


## A torn sail: strips hanging from l..r, every one a different length.
func _rags(l: Vector3, r: Vector3, drop: float) -> void:
	var along := (r - l).normalized()
	var n := along.cross(Vector3.DOWN).normalized()
	var x := 0.03
	while x < 0.97:
		var w := rng.randf_range(0.05, 0.12)
		var long := drop * rng.randf_range(0.25, 1.0) * (0.6 + 0.4 * sin(x * PI))
		var last: Array = []
		if rng.randf() < 0.86:
			for k in 9:
				var f := k / 8.0
				var belly := n * (sin(f * PI * 0.9) * 0.55 + sin(f * 7.0 + x * 21.0) * 0.10)
				var slim := lerpf(1.0, 0.25, smoothstep(0.55, 1.0, f)) * (1.0 + 0.12 * sin(f * 17.0 + x * 40.0))
				var mid := l.lerp(r, x + w * 0.5) + Vector3(0, -f * long, 0) + belly
				var a := mid - along * w * 0.5 * l.distance_to(r) * slim
				var b := mid + along * w * 0.5 * l.distance_to(r) * slim
				if k > 0:
					var uv := [Vector2(x * 6.0, last[2]), Vector2((x + w) * 6.0, last[2]), Vector2((x + w) * 6.0, f * long), Vector2(x * 6.0, f * long)]
					tm.quad(last[0], last[1], b, a, "wreck_sail", uv, [n, n, n, n])
					tm.quad(last[0], last[1], b, a, "wreck_sail", uv, [-n, -n, -n, -n])
				last = [a, b, f * long]
		x += w * 0.98


## A ship's boat, keel up in the sand.
func _boat(at: Vector3, yaw: float) -> void:
	var h := Hull.new()
	h.L = 6.4
	h.B = 2.1
	h.D = 0.95
	h.planks = 6
	h.whole = 0.93
	h.decked = false
	at.y = g(at.x, at.z) + 0.85
	var faces := PackedVector3Array()
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, deg_to_rad(172.0)) * Basis(Vector3.RIGHT, 0.05), at))
	for sd: float in [-1.0, 1.0]:
		for p in h.planks:
			for k in 3:
				if rng.randf() < h.whole:
					_board(h, sd, float(p) / h.planks, float(p + 1) / h.planks + 0.03, k / 3.0, (k + 1) / 3.0 - 0.004, 4, faces)
	var spine: Array = []
	for k in 9:
		spine.append(h.at(k / 8.0, 0.0, 1.0) * Vector3(0, 1, 1))
	beam(spine, 0.11, 0.13, "wreck_rib")
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	tm.add_shape(shape, Transform3D(), "wood")
	tm.pop()


## Spars, boards, rope, casks and an anchor, in drifts beside the hulls.
func _litter() -> void:
	for spot: Array in [[Vector2(-20, 8), 7.0, 9], [Vector2(-36, -22), 6.0, 8], [Vector2(26, 26), 6.0, 7], [Vector2(8, 38), 8.0, 7], [Vector2(30, -13), 5.0, 6], [Vector2(-4, 6), 5.0, 4]]:
		for k in int(spot[2]):
			await breathe()
			var a := rng.randf() * TAU
			var r: float = sqrt(rng.randf()) * float(spot[1])
			var x: float = spot[0].x + cos(a) * r
			var z: float = spot[0].y + sin(a) * r
			var yaw := rng.randf() * PI
			var dir := Vector3(cos(yaw), 0, sin(yaw))
			var long := rng.randf_range(0.9, 3.4)
			var p0 := Vector3(x, 0, z) - dir * long * 0.5
			var p1 := Vector3(x, 0, z) + dir * long * 0.5
			p0.y = g(p0.x, p0.z) + rng.randf_range(-0.03, 0.05)
			p1.y = g(p1.x, p1.z) + rng.randf_range(0.02, 0.34)
			if rng.randf() < 0.3:
				beam([p0, p0.lerp(p1, 0.5), p1], 0.17, 0.17, "wreck_rib", Vector3.UP, 0.8)
			else:
				beam([p0, p0.lerp(p1, 0.5), p1], rng.randf_range(0.2, 0.32), 0.055, "wreck_wood", Vector3(rng.randf_range(-0.3, 0.3), 1, 0))
	_anchor(Vector3(-3.5, 0, -17), 35.0)
	for c: Array in [[-23.5, 13.0, 0.0], [-24.8, 11.8, 1.45], [25.0, 21.0, 1.5], [-33.0, -20.0, 1.4], [-12.5, 9.5, 0.08]]:
		_cask(Vector3(c[0], g(c[0], c[1]), c[1]), c[2])


## What the tide drew between the ships: wrack lines, ropes, and the bones of
## hulls that are nearly gone, so that one wreck leads to the next.
func _tide() -> void:
	var lines := [[Vector2(-9, 6), Vector2(-24, -4), Vector2(-40, -6)], [Vector2(-40, -24), Vector2(-33, -34), Vector2(-30, -44)], [Vector2(2, 14), Vector2(18, 20), Vector2(30, 26)], [Vector2(32, 22), Vector2(41, 4), Vector2(39, -12)], [Vector2(-20, -40), Vector2(2, -36), Vector2(26, -26)], [Vector2(0, 36), Vector2(6, 48), Vector2(1, 56)]]
	for l: Array in lines:
		var long: float = l[0].distance_to(l[1]) + l[1].distance_to(l[2])
		for i in int(long * 2.6):
			await breathe()
			var f := rng.randf()
			var p: Vector2 = l[0].lerp(l[1], f).lerp(l[1].lerp(l[2], f), f) + Vector2(rng.randfn(0.0, 0.7), rng.randfn(0.0, 0.7)) + Vector2(sin(f * 19.0), cos(f * 14.0)) * 1.1
			if rng.randf() < 0.80:
				_weed(p)
			elif rng.randf() < 0.5:
				tm.blob(Vector3(p.x, g(p.x, p.y) + 0.01, p.y), Vector3(0.09, 0.05, 0.12) * rng.randf_range(0.6, 1.6), "kelp", 7, 5)
		# half-sunk frames and boards on the way
		for i in 4:
			await breathe()
			var f := (i + rng.randf_range(0.2, 0.8)) / 4.0
			var p: Vector2 = l[0].lerp(l[1], f).lerp(l[1].lerp(l[2], f), f) + Vector2(rng.randf_range(-2.0, 2.0), rng.randf_range(-2.0, 2.0))
			var at := Vector3(p.x, g(p.x, p.y), p.y)
			var a := rng.randf() * TAU
			var d := Vector3(cos(a), 0, sin(a))
			if i % 2 == 0:
				for k in 3:
					var o := at + d.cross(Vector3.UP) * k * 1.15
					o.y = g(o.x, o.z)
					var tall := rng.randf_range(0.5, 1.5)
					beam([o - Vector3(0, 0.4, 0), o + d * 0.22 + Vector3(0, tall * 0.55, 0), o + d * 0.10 + Vector3(0, tall, 0)], 0.19, 0.22, "wreck_rib", d, 0.6)
			else:
				beam([at - d * 1.6 - Vector3(0, 0.25, 0), at + Vector3(0, 0.05, 0), at + d * 1.7 + Vector3(0, 0.34, 0)], rng.randf_range(0.25, 0.4), 0.07, "wreck_wood", Vector3(0.25, 1, 0))
	# The great ship's cable, run out to her anchor and never taken in; and a lost net-rope.
	for r: Array in [[Vector2(-3.9, -14.2), Vector2(-9.0, -5.0), Vector2(-3.0, 3.0), Vector2(-14.0, 9.0), Vector2(-10.5, 13.5)], [Vector2(31, -16), Vector2(24, -6), Vector2(31, 3), Vector2(24, 12), Vector2(28, 21)]]:
		var pts: Array = []
		var thick: Array = []
		for k in 61:
			var u := k / 60.0 * (r.size() - 1)
			var i := mini(int(u), r.size() - 2)
			var q: Vector2 = (r[i] as Vector2).cubic_interpolate(r[i + 1], r[maxi(i - 1, 0)], r[mini(i + 2, r.size() - 1)], u - i)
			pts.append(Vector3(q.x, g(q.x, q.y) + 0.035 + 0.05 * sin(k * 0.8), q.y))
			thick.append(0.065)
		tm.tube(pts, thick, "wreck_rope", 7)


## A thrown-down hank of kelp: a few long blades lying every way.
func _weed(at: Vector2) -> void:
	for k in rng.randi_range(2, 4):
		var a := rng.randf() * TAU
		var bend := rng.randf_range(-1.6, 1.6)
		var long := rng.randf_range(0.35, 1.1)
		var w := rng.randf_range(0.03, 0.07)
		var last: Array = []
		var q := at
		for j in 5:
			var f := j / 4.0
			var d := Vector2.from_angle(a + bend * f)
			var side := d.orthogonal() * w * sin((0.15 + f * 0.85) * PI * 0.95)
			var y := 0.03 + 0.05 * absf(sin(f * 5.0 + k)) + 0.015 * k
			var l := Vector3(q.x + side.x, g(q.x, q.y) + y, q.y + side.y)
			var r := Vector3(q.x - side.x, g(q.x, q.y) + y - 0.012, q.y - side.y)
			if j > 0:
				tm.quad(last[0], last[1], r, l, "kelp", [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
				tm.quad(last[1], last[0], l, r, "kelp", [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
			last = [l, r]
			q += d * long / 4.0


## Water the sea forgot, in the scour beside each hull and along the hollows.
func _pools() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in [[-1.0, 10.0, 5.5, 2.4, 0.7], [-27.0, 16.0, 4.0, 2.6, 0.2], [-33.0, -11.0, 6.0, 2.2, 1.2], [-20.0, -27.0, 4.4, 2.8, 0.4], [12.0, -14.0, 6.5, 3.0, 2.5], [28.0, 12.0, 5.0, 2.4, 1.1], [41.0, 24.0, 4.2, 2.8, 0.3], [14.0, 34.0, 6.0, 2.6, 2.8], [-8.0, 47.0, 4.5, 3.0, 1.9], [44.0, -8.0, 5.0, 2.2, 1.7], [-46.0, -34.0, 5.0, 2.6, 0.9], [15.0, 6.0, 2.6, 1.6, 0.5], [-8.0, -24.0, 2.4, 1.5, 2.0], [20.0, -28.0, 2.8, 1.4, 0.1]]:
		var mid := Vector3(p[0], 0, p[1])
		var low := INF
		for k in 12:
			low = minf(low, g(mid.x + cos(k * 0.52) * 1.2, mid.z + sin(k * 0.52) * 1.2))
		var seed_ := rng.randf() * 9.0
		const N := 40
		var rings := [[0.0, 1.0], [0.72, 1.0], [0.90, 0.75], [1.0, 0.0]]
		var at := func(j: int, i: int) -> Vector3:
			var a := TAU * i / N
			var r: float = rings[j][0] * (1.0 + 0.20 * sin(a * 2.0 + seed_) + 0.13 * sin(a * 3.0 - seed_ * 2.0) + 0.06 * sin(a * 7.0 + seed_))
			var o := Vector2(cos(a) * float(p[2]), sin(a) * float(p[3])).rotated(p[4]) * r
			var x := mid.x + o.x
			var z := mid.z + o.y
			return Vector3(x, g(x, z) + 0.035, z)
		for j in 3:
			for i in N:
				for c: Array in [[j, i], [j + 1, i], [j + 1, (i + 1) % N], [j, i], [j + 1, (i + 1) % N], [j, (i + 1) % N]]:
					st.set_color(Color(1, 1, 1, rings[c[0]][1]))
					st.set_normal(Vector3.UP)
					st.add_vertex(at.call(c[0], c[1]))
	st.index()
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.10, 0.13, 0.15, 0.90)
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.04
	m.metallic = 0.75
	m.metallic_specular = 0.9
	var mi := MeshInstance3D.new()
	mi.name = "Pools"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 320.0
	add_child(mi)


func _cask(at: Vector3, tip: float) -> void:
	tm.push(Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, tip), at + Vector3(0, 0.30 if tip > 1.0 else -0.12, 0)))
	tm.lathe(Vector3.ZERO, [Vector2(0.0, 0.04), Vector2(0.29, 0.04), Vector2(0.30, 0.0), Vector2(0.36, 0.25), Vector2(0.385, 0.5), Vector2(0.36, 0.75), Vector2(0.30, 1.0), Vector2(0.27, 1.0), Vector2(0.27, 0.95), Vector2(0.0, 0.95)], 16, "wreck_wood", Vector3.ZERO, true)
	for y: float in [0.12, 0.33, 0.67, 0.88]:
		var r := lerpf(0.312, 0.392, sin(y * PI))
		tm.lathe(Vector3(0, y, 0), [Vector2(r, -0.03), Vector2(r + 0.012, -0.025), Vector2(r + 0.012, 0.025), Vector2(r, 0.03)], 16, "wreck_iron")
	tm.pop()


func _anchor(at: Vector3, yaw: float) -> void:
	at.y = g(at.x, at.z)
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.BACK, 0.42) * Basis(Vector3.RIGHT, 0.16), at + Vector3(0, -0.35, 0)))
	beam([Vector3(0, 0.1, 0), Vector3(0, 1.8, 0), Vector3(0, 3.5, 0)], 0.24, 0.20, "wreck_iron", Vector3.RIGHT, 0.75)
	var arm: Array = []
	for k in 11:
		var a := lerpf(-1.22, 1.22, k / 10.0)
		arm.append(Vector3(sin(a) * 1.5, 1.55 - cos(a) * 1.5, 0))
	beam(arm, 0.18, 0.24, "wreck_iron", Vector3.BACK)
	for sd: float in [-1.0, 1.0]:           # the flukes
		var tip := Vector3(sd * 1.42, 1.08, 0)
		var a := tip + Vector3(sd * 0.10, 0.42, 0)
		var foot := tip + Vector3(-sd * 0.05, -0.34, 0)
		var ridge := tip + Vector3(-sd * 0.20, 0.02, 0)
		for z: float in [-1.0, 1.0]:          # a palm, thick down its middle
			var ear := tip + Vector3(-sd * 0.09, 0.06, z * 0.33)
			var lap := tip + Vector3(-sd * 0.05, -0.20, z * 0.25)
			for f: Array in [[ridge, ear, a], [ridge, lap, ear], [ridge, foot, lap]]:
				var n := Vector3(-sd, 0.1, z * 0.45).normalized()
				tm.tri(f[0], f[1], f[2], "wreck_iron", [], [n, n, n])
			for f: Array in [[tip, ear, a], [tip, lap, ear], [tip, foot, lap]]:
				var n := Vector3(sd, -0.1, z * 0.25).normalized()
				tm.tri(f[0], f[1], f[2], "wreck_iron", [], [n, n, n])
	beam([Vector3(0, 3.15, -1.35), Vector3(0, 3.2, 0), Vector3(0, 3.15, 1.35)], 0.26, 0.28, "wreck_rib")
	var hoop: Array = []
	var thick: Array = []
	for k in 13:
		var a := TAU * k / 12.0
		hoop.append(Vector3(sin(a) * 0.32, 3.78 - cos(a) * 0.32, 0))
		thick.append(0.05)
	tm.tube(hoop, thick, "wreck_iron", 7)
	var s := BoxShape3D.new()
	s.size = Vector3(0.6, 3.6, 0.5)
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, 1.8, 0)), "stone")
	tm.pop()


## Two ship's knees and a crossbeam with a bell under it.
func _bell_frame() -> void:
	var y := g(BELL.x, BELL.z)
	tm.push(Transform3D(Basis(Vector3.UP, 0.5), BELL + Vector3(0, y, 0)))
	for sd: float in [-1.0, 1.0]:
		beam([Vector3(sd * 1.5, -0.6, 0.05), Vector3(sd * 1.34, 1.1, 0), Vector3(sd * 1.42, 2.5, 0), Vector3(sd * 1.30, 3.3, 0)], 0.27, 0.30, "wreck_rib", Vector3.BACK, 0.85)
		beam([Vector3(sd * 1.36, 1.9, 0), Vector3(sd * 1.0, 2.55, 0), Vector3(sd * 0.55, 2.92, 0)], 0.15, 0.17, "wreck_rib", Vector3.BACK)
		var s := CylinderShape3D.new()
		s.radius = 0.2
		s.height = 3.4
		tm.add_shape(s, Transform3D(Basis(), Vector3(sd * 1.4, 1.5, 0)), "wood")
	beam([Vector3(-2.0, 2.98, 0), Vector3(0, 3.10, 0), Vector3(1.9, 3.02, 0)], 0.28, 0.30, "wreck_rib")
	for x: float in [-1.36, 1.36]:       # lashings
		for k in 4:
			var ring: Array = []
			var thick: Array = []
			for q in 9:
				var a := TAU * q / 8.0
				ring.append(Vector3(x + (k - 1.5) * 0.065, 3.04 + cos(a) * 0.22, sin(a) * 0.21))
				thick.append(0.032)
			tm.tube(ring, thick, "wreck_rope", 5)
	tm.pop()
	put("BellFrame", 300.0)
	_bell = Node3D.new()
	add_child(_bell)
	_bell.position = BELL + Vector3(0, y + 2.92, 0)
	_bell.rotation.y = 0.5
	tm.tube([Vector3(0, 0.05, 0), Vector3(0, -0.25, 0)], [0.05, 0.05], "wreck_iron", 7)
	tm.lathe(Vector3(0, -1.22, 0), [Vector2(0.50, 0.03), Vector2(0.56, 0.0), Vector2(0.575, 0.03), Vector2(0.50, 0.15), Vector2(0.435, 0.32), Vector2(0.39, 0.55), Vector2(0.355, 0.78), Vector2(0.27, 0.92), Vector2(0.12, 0.99), Vector2(0.0, 1.0)], 26, "wreck_bronze")
	tm.lathe(Vector3(0, -1.22, 0), [Vector2(0.50, 0.03), Vector2(0.44, 0.16), Vector2(0.37, 0.34), Vector2(0.33, 0.6), Vector2(0.28, 0.8), Vector2(0.0, 0.88)], 20, "wreck_iron")
	for q: Array in [[0.17, 0.492], [0.74, 0.368]]:
		tm.lathe(Vector3(0, -1.22 + q[0], 0), [Vector2(q[1], -0.02), Vector2(q[1] + 0.022, 0.0), Vector2(q[1], 0.02)], 26, "wreck_bronze")
	tm.tube([Vector3(0, -0.4, 0), Vector3(0.02, -1.24, 0.01), Vector3(0.05, -1.75, 0.03)], [0.02, 0.022, 0.03], "wreck_rope", 6)
	put("Bell", 200.0, _bell)


## A lamp on a hook inside the hull, dark until the bell is rung (or night comes).
func _hang_lamp(lie: Transform3D, h: Hull) -> void:
	var t := lerpf(h.from, h.to, 0.45)
	var at: Vector3 = lie * (h.at(t, 0.97, -1.0 if lie.basis.x.y < 0.0 else 1.0, 0.45))
	var lantern := TownMesh.new()
	lantern.push(Transform3D(Basis(), at))
	lantern.tube([Vector3(0, 0.62, 0), Vector3(0, 0.24, 0)], [0.012, 0.012], "wreck_iron", 5)
	lantern.lathe(Vector3.ZERO, [Vector2(0.0, 0.26), Vector2(0.05, 0.25), Vector2(0.15, 0.17), Vector2(0.155, 0.15)], 8, "wreck_iron")
	lantern.lathe(Vector3.ZERO, [Vector2(0.155, -0.20), Vector2(0.15, -0.17), Vector2(0.0, -0.17)], 8, "wreck_iron")
	for k in 4:
		var a := TAU * k / 4.0 + 0.4
		var o := Vector3(cos(a) * 0.135, 0, sin(a) * 0.135)
		lantern.tube([o + Vector3(0, -0.18, 0), o * 1.05, o + Vector3(0, 0.16, 0)], [0.012, 0.012, 0.012], "wreck_iron", 4)
	lantern.pop()
	BeyondMats.commit(lantern, self, "Lamp")
	var fire := TownMesh.new()
	fire.flame(at + Vector3(0, -0.15, 0), 0.13, 0.26)
	var glow := BeyondMats.commit(fire, self, "LampFire", false)
	var l := lamp(at, LAMP, 0.0, 13.0)
	glow.visible = false
	_lamps.append({"at": at, "light": l, "glow": glow, "on": 0.0})


func _ring_bell() -> void:
	_ring = 0.0
	_lit = 0
	_burn = 1.0
	_swing = 1.0
	hear("ship_bell", _bell.position, 0.0, 1.0, 260.0)


func tick(delta: float, d: float) -> void:
	if _swing > 0.001:
		_bell.rotation.x = sin(Time.get_ticks_msec() * 0.0046) * 0.34 * _swing
		_swing = maxf(0.0, _swing - delta * 0.16)
	if _ring >= 0.0:
		_ring += delta
		if _lit < _lamps.size() and _ring > 2.4 + _lit * ANSWER:
			hear("ship_bell", _lamps[_lit].at, -5.0, [0.74, 0.66, 0.88, 0.79][_lit % 4], 260.0)
			_lit += 1
		if _lit == _lamps.size() and _ring > 5.0 + _lamps.size() * ANSWER:
			_lit += 1
			hear("sea_answer", Vector3(0, 6, 120), 2.0, 1.0, 500.0)
			shake(0.25, 90.0)
		if _ring > 11.0 + _lamps.size() * ANSWER:
			_ring = -1.0
			keepsake(&"place_bell_tongue")
	else:
		_burn = maxf(0.0, _burn - delta * 0.012)     # the lamps last about a minute and a half
	var dark := night()
	for i in _lamps.size():
		var it: Dictionary = _lamps[i]
		var want := 1.0 if (_burn > 0.0 and (i < _lit or _ring < 0.0)) or dark > 0.6 else 0.0
		it.on = move_toward(it.on, want, delta * 0.8)
		var l: OmniLight3D = it.light
		l.visible = it.on > 0.01
		(it.glow as Node3D).visible = it.on > 0.05
		l.light_energy = 2.4 * float(it.on) * (0.9 + 0.1 * sin(Time.get_ticks_msec() * 0.011 + i * 2.0))
	_creak -= delta
	if _creak < 0.0 and d < 90.0:
		_creak = rng.randf_range(7.0, 17.0)
		hear("hull_creak", _lamps[rng.randi() % _lamps.size()].at, -7.0, rng.randf_range(0.8, 1.15), 70.0)

