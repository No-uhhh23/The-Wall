class_name WonderPlaces
extends RefCounted
## Finds where the wonders go: the longest stretches of trail where nothing
## happens. Every wonder takes the emptiest spot beside a trail in a region it
## suits, then counts as something itself, so the next one goes elsewhere.
## Pure data work (safe on a worker), the same answer for the same world.

const STEP := 14.0            # metres between the trail points that are looked at
const FROM_GATE := 105.0
const EDGE := 230.0
const CAP := 420.0            # farther from everything than this counts no more


## seen: [Vector2] what a traveller already comes across. taken: [[Vector2, radius]]
## ground that is spoken for. Returns {id: {xz, yaw, road, gap}}.
static func choose(gen, edges: Array, seen: Array, taken: Array, gates: Array) -> Dictionary:
	var road := PackedVector2Array()
	var side := PackedVector2Array()
	for e: Array in edges:
		var since := STEP
		for i in range(1, e.size()):
			var a: Vector2 = e[i - 1]
			var b: Vector2 = e[i]
			since += a.distance_to(b)
			if since >= STEP and a != b:
				since = 0.0
				road.append(b)
				side.append((b - a).normalized().orthogonal())
	var near := PackedFloat32Array()     # trail point -> metres to the nearest thing seen
	near.resize(road.size())
	near.fill(CAP)
	for s: Vector2 in seen:
		_mark(road, near, s)
	var out := {}
	var full := taken.duplicate()
	for d: Dictionary in WonderCatalog.ALL:
		if d.get("roam", false):
			continue
		var order := range(road.size())
		order.sort_custom(func(a: int, b: int) -> bool: return near[a] > near[b])
		var best := {}
		var best_score := -INF
		for i: int in order:
			if near[i] - 0.0 <= best_score:      # nothing further down can win
				break
			for k in 6:
				var t := (k / 2) / 2.0
				var off := lerpf(d.off[0], d.off[1], t) * (1.0 if k % 2 == 0 else -1.0)
				var q := road[i] + side[i] * off
				var score := near[i] - _unfit(gen, d, q, road, full, gates)
				if score > best_score:
					best_score = score
					best = {"xz": q, "road": road[i], "gap": near[i]}
		if best.is_empty():
			continue
		var to: Vector2 = best.road - best.xz
		best["yaw"] = atan2(-to.x, -to.y)
		out[d.id] = best
		full.append([best.xz, float(d.room)])
		_mark(road, near, best.xz)
	return out


static func _mark(road: PackedVector2Array, near: PackedFloat32Array, s: Vector2) -> void:
	for i in road.size():
		var d := road[i].distance_to(s)
		if d < near[i]:
			near[i] = d


## How badly a wonder fits here, in metres of emptiness it would give up. INF: not at all.
static func _unfit(gen, d: Dictionary, q: Vector2, road: PackedVector2Array, full: Array, gates: Array) -> float:
	var regions: Array = d.regions
	if not regions.is_empty() and not gen.biome_at(q.x, q.y) in regions:
		return INF
	if absf(q.x) > BeyondWorldGen.HALF - EDGE or q.y > BeyondWorldGen.HALF - 330.0:
		return INF
	var room: float = d.room
	for s: Vector2 in gates:
		if s.distance_to(q) < FROM_GATE + room:
			return INF
	for t: Array in full:
		if (t[0] as Vector2).distance_to(q) < float(t[1]) + room:
			return INF
	var h: float = gen.height_at(q.x, q.y)
	if h < 1.6 and not d.get("wet", false):
		return INF
	var lo := h
	var hi := h
	for ring: float in [0.5, 1.0]:
		for k in 8:
			var o := q + Vector2.from_angle(k * TAU / 8.0) * room * ring
			var y: float = gen.height_at(o.x, o.y)
			lo = minf(lo, y)
			hi = maxf(hi, y)
	if hi - lo > float(d.rough) or (lo < 0.8 and not d.get("wet", false)):
		return INF
	for r in road:                       # never on a trail, this one or another
		if absf(r.x - q.x) < room + 5.0 and absf(r.y - q.y) < room + 5.0 and r.distance_to(q) < room * 0.8 + 5.0:
			return INF
	return (hi - lo) * 14.0
