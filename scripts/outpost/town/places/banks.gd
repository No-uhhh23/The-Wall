extends RefCounted
## The banks of the stream: shingle where a bend has thrown it up, reeds and flags in the slack water, turf that
## hangs over where the current has eaten under it, lilies where it hardly moves, a tree that came down one
## winter and stayed. Everything follows the waterline, so it fits whatever way the stream is drawn.
## No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const Verges := preload("res://scripts/outpost/town/places/verges.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")


## Where the water ends on side s of stream point i: [the spot, the way out from the water].
static func _edge(town: Node3D, pts: PackedVector2Array, i: int, s: float) -> Array:
	var way := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
	var out := Vector2(-way.y, way.x) * s
	for k in 40:
		var p := pts[i] + out * (1.0 + k * 0.12)
		if town._gy(p.x, p.y) > town.ground.water_y(p.x, p.y) + 0.02:
			return [p, out]
	return []


static func _free(town: Node3D, p: Vector2) -> bool:
	for b: Dictionary in town.bridges:
		if Geometry2D.get_closest_point_to_segment(p, b.a, b.b).distance_to(p) < b.width * 0.5 + 0.9:
			return false
	for name: String in town.roads:
		for q: Vector2 in town.roads[name].pts:
			if q.distance_squared_to(p) < pow(town.roads[name].w * 0.5 + 0.5, 2.0):
				return false
	return p.y < 36.5 and p.distance_to(Vector2(68, -178)) > 6.5


static func lay(root: Node3D, town: Node3D) -> void:
	var r := J.dice(8800)
	var pts: PackedVector2Array = town.stream_pts
	var slack := FastNoiseLite.new()
	slack.seed = 88
	slack.frequency = 0.085
	var chunks := {}
	var tm := TownMesh.new()
	for i in range(2, pts.size() - 1):
		if i % 12 == 0:
			await Pace.rest("banks")
		for s: float in [-1.0, 1.0]:
			var e := _edge(town, pts, i, s)
			if e.is_empty():
				continue
			var at: Vector2 = e[0]
			var out: Vector2 = e[1]
			var side := Vector2(-out.y, out.x)
			var n := slack.get_noise_2d(at.x + s * 50.0, at.y) * 1.6
			if not _free(town, at):
				continue
			if n > 0.12:      # shingle: hundreds of stones, sorted by size, the big ones furthest up
				for k in int(26.0 * smoothstep(0.1, 0.5, n)) + 4:
					var d := r.randfn(0.1, 0.42)
					var p := at + out * d + side * r.randf_range(-0.6, 0.6)
					var size := clampf(0.06 + 0.10 * maxf(d + 0.3, 0.0) + 0.24 * pow(r.randf(), 6.0), 0.05, 0.42)
					_stone(chunks, town, r, p, size)
				if r.randf() < 0.3:
					var p := at + out * r.randf_range(0.7, 1.1)
					tm.herb(["iris", "meadow", "bells"][r.randi() % 3], Vector3(p.x, town._gy(p.x, p.y), p.y), r.randf_range(0.8, 1.05), r.randf() * TAU, Color(0.62, 0.55, 0.86))
			elif n < -0.18:      # slack water: reeds standing in it, flags behind them, lilies in front
				for k in r.randi_range(2, 4):
					var p := at + out * r.randf_range(-0.55, 0.12) + side * r.randf_range(-0.55, 0.55)
					tm.herb("reeds", Vector3(p.x, maxf(town._gy(p.x, p.y), town.ground.water_y(p.x, p.y) - 0.4), p.y), r.randf_range(0.85, 1.3), r.randf() * TAU)
				if r.randf() < 0.55:
					var p := at + out * r.randf_range(0.15, 0.6) + side * r.randf_range(-0.4, 0.4)
					tm.herb("iris", Vector3(p.x, town._gy(p.x, p.y) - 0.02, p.y), r.randf_range(0.85, 1.15), r.randf() * TAU, [Color(0.95, 0.80, 0.25), Color(0.55, 0.45, 0.85)][int(s > 0.0)])
				if n < -0.34 and r.randf() < 0.5:
					var p := at - out * r.randf_range(0.9, 1.5)
					tm.herb("lily", Vector3(p.x, town.ground.water_y(p.x, p.y) + 0.012, p.y), r.randf_range(0.85, 1.25), r.randf() * TAU, Color(0.96, 0.88, 0.90))
			else:      # an eaten bank: sods hang over the edge, roots under them, a stone that has slid
				if r.randf() < 0.5:
					var p := at + out * r.randf_range(0.2, 0.5)
					tm.herb(["meadow", "daisy", "iris", "spikes", "umbel", "tussock", "globe"][r.randi() % 7], Vector3(p.x, town._gy(p.x, p.y), p.y), r.randf_range(0.8, 1.1), r.randf() * TAU, TownMesh.Herbs.petal(r))
				if r.randf() < 0.45:
					var p := at + out * r.randf_range(-0.15, 0.25)
					var size := r.randf_range(0.35, 0.85)
					Stones.block(tm, Vector3(p.x, town._gy(p.x, p.y) + size * 0.12, p.y), Vector3(size * 1.25, size * 0.7, size), "ancient_cut", Vector3(r.randfn(0, 10), r.randf() * 360.0, r.randfn(0, 10)), 4, 0.16)
				if r.randf() < 0.3:
					var p := Vector3(at.x, town._gy(at.x + out.x * 0.5, at.y + out.y * 0.5) - 0.05, at.y) + Vector3(out.x, 0, out.y) * 0.45
					for q in 3:
						var to := p - Vector3(out.x, 0, out.y) * r.randf_range(0.6, 1.0) + Vector3(side.x, 0, side.y) * r.randf_range(-0.5, 0.5)
						to.y = town.ground.water_y(p.x, p.z) - 0.12
						Kit.limb(tm, [p, p.lerp(to, 0.5) + Vector3(0, 0.12, 0), to], 0.035, 0.012, "bark", 8810 + i * 3 + q, 5, 0.12, 0.6)
	_tree(tm, town, r)
	for key: String in chunks:
		Verges._draw(root, chunks[key])
	tm.commit_in_squares(root, "Banks", 48.0, 150.0)


static func _stone(chunks: Dictionary, town: Node3D, r: RandomNumberGenerator, p: Vector2, size: float) -> void:
	var kind := "round" if r.randf() < 0.7 else "flat"
	var sz := Vector3(size, size * r.randf_range(0.45, 0.7), size * r.randf_range(0.7, 1.0))
	var b := Basis.from_euler(Vector3(r.randfn(0, 0.14), r.randf() * TAU, r.randfn(0, 0.14))) * Basis.from_scale(sz / (Stones.KINDS[kind][0] as Vector3))
	var key := "%s %d %d" % [kind, floori(p.x / 20.0), floori(p.y / 20.0)]
	if not chunks.has(key):
		chunks[key] = []
	chunks[key].append([Transform3D(b, Vector3(p.x, town._gy(p.x, p.y) + sz.y * 0.16, p.y)), Color(r.randf(), 0.12 if r.randf() < 0.8 else 0.6, 0.35, 0.0), kind])


## The tree that came down across the narrows and has flowered from its side ever since.
static func _tree(tm: TownMesh, town: Node3D, r: RandomNumberGenerator) -> void:
	var pts: PackedVector2Array = town.stream_pts
	var best := -1
	for i in range(8, pts.size() - 30):
		if pts[i].y > -122.0 and pts[i].y < -100.0 and _free(town, pts[i]):
			best = i
			break
	if best < 0:
		return
	var a := _edge(town, pts, best, 1.0)
	var b := _edge(town, pts, best + 1, -1.0)
	if a.is_empty() or b.is_empty():
		return
	var p0: Vector2 = a[0] + a[1] * 1.7
	var p1: Vector2 = b[0] + b[1] * 0.9
	var from := Vector3(p0.x, town._gy(p0.x, p0.y) + 0.35, p0.y)
	var to := Vector3(p1.x, town._gy(p1.x, p1.y) + 0.3, p1.y)
	var mid := from.lerp(to, 0.5) + Vector3(0, 0.12, 0)
	var on := (to - from).normalized()
	var across := on.cross(Vector3.UP)
	Kit.limb(tm, [from, from.lerp(mid, 0.5) + across * 0.12, mid, to.lerp(mid, 0.4) - across * 0.1, to, to + on * 1.6 + Vector3(0, 0.25, 0)], 0.36, 0.17, "bark", 8890, 14, 0.13, 0.7, 0.5)
	for k in 9:      # the root plate, torn out of the bank
		var ang := TAU * k / 9.0 + r.randf() * 0.4
		var d := across * cos(ang) + Vector3.UP * sin(ang)
		var tip := from - on * r.randf_range(0.3, 0.7) + d * r.randf_range(0.7, 1.25)
		Kit.limb(tm, [from + on * 0.1, from - on * 0.2 + d * 0.4, tip], 0.12, 0.02, "bark", 8900 + k, 6, 0.16, 0.8)
	for k in 5:
		var t: float = [0.24, 0.31, 0.52, 0.6, 0.9][k]
		var root := from.lerp(to, t) + Vector3(0, 0.2, 0)
		var tip := root + across * r.randf_range(-0.6, 0.6) + on * 0.4 + Vector3(0, [1.9, 0.9, 1.3, 2.3, 0.8][k], 0)
		Kit.limb(tm, [root, root.lerp(tip, 0.5) + across * 0.1, tip], 0.06, 0.015, "bark", 8920 + k, 6, 0.12, 0.6)
		for q in 3 + k % 3:
			var sprig := root.lerp(tip, 0.45 + 0.17 * q) + across * r.randf_range(-0.3, 0.3) + on * r.randf_range(-0.3, 0.3)
			tm.herb("bush", sprig - Vector3(0, 0.18, 0), r.randf_range(0.5, 1.15), r.randf() * TAU, Color(0.95, 0.78, 0.82))
