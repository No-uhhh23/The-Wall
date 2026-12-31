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
	var ways := _stops(edges)
	var road: PackedVector2Array = ways[0]
	var side: PackedVector2Array = ways[1]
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
			var tries := (48 if d.has("sea") else 16) if d.get("shore", false) else 6
			for k in tries:
				var t := (k / 2) / (tries / 2.0 - 1.0)
				var off := lerpf(d.off[0], d.off[1], t) * (1.0 if k % 2 == 0 else -1.0)
				var q := road[i] + side[i] * off
				var score := near[i] - _unfit(gen, d, q, road, full, gates)
				if score > best_score:      # two trails may run side by side: never two wonders in one view
					for o: String in out:
						if (out[o].xz as Vector2).distance_squared_to(q) < 160.0 * 160.0:
							score -= CAP
				if score > best_score:
					best_score = score
					best = {"xz": q, "road": road[i], "gap": near[i]}
		if best.is_empty():
			continue
		var to: Vector2 = best.road - best.xz
		best["yaw"] = atan2(-to.x, -to.y)
		if d.get("shore", false):
			best["yaw"] = _to_water(gen, best.xz)
		out[d.id] = best
		full.append([best.xz, float(d.room)])
		_mark(road, near, best.xz)
	return out


## The small things (SmallCatalog), after the wonders: always to the stretch that is emptiest
## just then, the kind there are fewest of, until nowhere is far from something.
## Returns {"crows#0": {xz, yaw, road, gap}, ...}.
static func sprinkle(gen, edges: Array, seen: Array, taken: Array, gates: Array) -> Dictionary:
	var ways := _stops(edges)
	var road: PackedVector2Array = ways[0]
	var side: PackedVector2Array = ways[1]
	var near := PackedFloat32Array()
	near.resize(road.size())
	near.fill(CAP)
	for s: Vector2 in seen:
		_mark(road, near, s)
	var all := PackedVector2Array()      # every point, so that none of them ends up on a bend
	for e: Array in edges:
		all.append_array(PackedVector2Array(e))
	var tried := PackedByteArray()
	tried.resize(road.size())
	var out := {}
	var full := taken.duplicate()
	var placed := {}                     # kind -> [Vector2]
	while true:
		var worst := -1
		for i in road.size():
			if tried[i] == 0 and near[i] > SmallCatalog.APART and (worst < 0 or near[i] > near[worst]):
				worst = i
		if worst < 0:
			break
		tried[worst] = 1
		var kinds: Array = SmallCatalog.ALL.duplicate()
		var luck := {}
		for d: Dictionary in kinds:
			luck[d.script] = (placed.get(d.script, []) as Array).size() * 10 + absi(hash([d.script, worst])) % 10
		kinds.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return luck[a.script] < luck[b.script])
		for d: Dictionary in kinds:
			var others: Array = placed.get(d.script, [])
			if others.size() >= int(d.most) or others.any(func(o: Vector2) -> bool: return o.distance_to(road[worst]) < SmallCatalog.SAME):
				continue
			var best := INF
			var at := Vector2.ZERO
			for k in 8:
				var off := lerpf(d.off[0], d.off[1], (k / 2) / 3.0) * (1.0 if (k + worst) % 2 == 0 else -1.0)
				var q := road[worst] + side[worst] * off
				var bad := _unfit(gen, d, q, all, full, gates)
				if bad < best:
					best = bad
					at = q
			if best == INF:
				continue
			var to := road[worst] - at
			out["%s#%d" % [d.script, others.size()]] = {"xz": at, "road": road[worst], "gap": near[worst], "yaw": atan2(-to.x, -to.y)}
			placed[d.script] = others + [at]
			full.append([at, float(d.room)])
			_mark(road, near, road[worst])
			break
	return out


## Points along every trail, and which way is sideways there.
static func _stops(edges: Array) -> Array:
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
	return [road, side]


static func _mark(road: PackedVector2Array, near: PackedFloat32Array, s: Vector2) -> void:
	for i in road.size():
		var d := road[i].distance_to(s)
		if d < near[i]:
			near[i] = d


## The way the land falls into the nearest water, as a yaw (-Z points there).
static func _to_water(gen, q: Vector2) -> float:
	var deep := INF
	var way := 0.0
	for k in 24:
		var dir := Vector2.from_angle(k * TAU / 24.0)
		var sum := 0.0
		for r: float in [6.0, 10.0, 14.0]:
			sum += maxf(gen.height_at(q.x + dir.x * r, q.y + dir.y * r), -6.0)
		if sum < deep:
			deep = sum
			way = atan2(-dir.x, -dir.y)
	return way


## How badly a wonder fits here, in metres of emptiness it would give up. INF: not at all.
static func _unfit(gen, d: Dictionary, q: Vector2, road: PackedVector2Array, full: Array, gates: Array) -> float:
	var regions: Array = d.regions
	if not regions.is_empty() and not gen.biome_at(q.x, q.y) in regions:
		return INF
	if absf(q.x) > BeyondWorldGen.HALF - EDGE or q.y > BeyondWorldGen.HALF - 330.0:
		return INF
	if BeyondPlaces.WAVE.has_point(q):            # the Unfallen's own ground
		return INF
	var room: float = d.room
	for s: Vector2 in gates:
		if s.distance_to(q) < FROM_GATE + room:
			return INF
	for t: Array in full:
		if (t[0] as Vector2).distance_to(q) < float(t[1]) + room:
			return INF
	var h: float = gen.height_at(q.x, q.y)
	if d.get("shore", false):
		if h < 0.35 or h > 2.2:
			return INF
		var way := _to_water(gen, q)
		var dir := Vector2(-sin(way), -cos(way))
		var out := q + dir * 13.0
		var back := q - dir * 9.0
		if gen.height_at(out.x, out.y) > -0.5 or gen.height_at(back.x, back.y) > h + 4.0 or gen.height_at(back.x, back.y) < 0.3:
			return INF
		for a: float in [-0.12, 0.0, 0.12]:          # "sea": this many metres of open water in front
			for r in range(60, int(d.get("sea", 0)) + 1, 20):
				var o := q + dir.rotated(a) * r
				if gen.height_at(o.x, o.y) > -1.0:
					return INF
		return 0.0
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
