extends SceneTree
## Cloth on tables: no board may come up through it. Builds every market stall (as the town does, and
## with other seeds) and the rooms' table runners, and measures the gap between wood and cloth.
## Run: godot --headless --path . --script res://tests/stall_cloth_test.gd   (about 20 s)

const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const CELL := 0.02
const SWAY := 0.027       # how far market_cloth.gdshader moves a free edge (flutter * 1.5)
const LEAST := 0.004      # metres of air between the wood and the cloth over it


func _initialize() -> void:
	await process_frame
	var bad := 0
	for st: Array in TownBuilder.STALLS:
		var kind: String = st[0]
		if not TownWares.COUNTER_CLOTHS.has(kind):
			continue
		var least := INF
		var cells := 0
		for turn in 4:
			var rng := RandomNumberGenerator.new()
			rng.seed = hash(kind) + turn
			var tm := TownMesh.new()
			TownProps.stall(tm, Vector3.ZERO, 0.0, kind, rng, TownMesh.new())
			var over := TownMesh.new()        # the cloth by itself, without the goods
			var w: float = TownProps.MarketStall.PLANS[kind].w
			var c: Array = TownWares.COUNTER_CLOTHS[kind]
			TownProps.MarketStall.runner(over, w * 0.5 * float(c[2]), c[0], c[1], w * 0.5 * float(c[3]), w)
			_blow(over)
			for front: bool in [false, true]:
				# the top seen from above, the hanging end seen from the street
				var box := AABB(Vector3(-3, 0.7, 1.40), Vector3(6, 0.36, 0.2)) if front else AABB(Vector3(-3, 1.0, 0.45), Vector3(6, 0.12, 0.98))
				var wood := _heights(tm, ["boards", "boards_grey", "timber", "iron"], box, front, true)
				var cloth := _heights(over, ["canvas"], box, front, false)
				for at: Vector2i in cloth:
					if wood.has(at):
						cells += 1
						least = minf(least, float(cloth[at]) - float(wood[at]))
		var ok := cells > 1000 and least >= LEAST
		bad += int(not ok)
		print("%s %-8s least gap %5.1f mm over %d places" % ["ok  " if ok else "FAIL", kind, least * 1000.0, cells])
	for size: Vector2 in [Vector2(1.8, 0.9), Vector2(2.4, 1.0), Vector2(1.4, 0.8)]:
		for style in 3:
			var tm := TownMesh.new()
			TownFurniture._draw_table(tm, size, style)
			var over := TownMesh.new()
			TownFurniture.Pieces.runner(over, size.x * 0.5, 0.8, 0.34, "cloth_red", 1)
			_blow(over)
			var box := AABB(Vector3(-3, 0.75, -1), Vector3(6, 0.1, 2))
			var wood := _heights(tm, tm._surfaces.keys(), box, false, true)
			var cloth := _heights(over, ["canvas"], box, false, false)
			var least := INF
			for at: Vector2i in cloth:
				if wood.has(at):
					least = minf(least, float(cloth[at]) - float(wood[at]))
			var ok := least > 0.0008 and least < 1.0
			bad += int(not ok)
			print("%s table %s/%d least gap %.1f mm" % ["ok  " if ok else "FAIL", size, style, least * 1000.0])
	print("STALL CLOTH %s" % ("ok" if bad == 0 else "%d FAILED" % bad))
	quit(int(bad > 0))


## Moves the cloth as far toward the wood as the wind in its shader can.
func _blow(tm: TownMesh) -> void:
	var srf: Dictionary = tm._surfaces.canvas
	for i in srf.v.size():
		var n: Vector3 = srf.n[i]
		if n.y < 0.0 or (n.y < 0.3 and n.z < 0.0):
			n = -n
		assert(srf.uv[i].y >= 512.0)      # marked as laid on a table
		var loose := pow(1.0 - (srf.c[i] as Color).a, 2.0) * (1.0 - smoothstep(0.05, 0.2, absf(n.y)))
		srf.v[i] -= n * SWAY * loose


## The highest (or lowest) point of the triangles inside box over each cell of the ground,
## or, with front, the one furthest out (z) in each cell of the wall.
func _heights(tm: TownMesh, mats: Array, box: AABB, front: bool, highest: bool) -> Dictionary:
	var got := {}
	for mat: String in mats:
		if not tm._surfaces.has(mat):
			continue
		var v: PackedVector3Array = tm._surfaces[mat].v
		for i in range(0, v.size(), 3):
			var tri := [v[i], v[i + 1], v[i + 2]]
			var lo := v[i].min(v[i + 1]).min(v[i + 2])
			var hi := v[i].max(v[i + 1]).max(v[i + 2])
			if hi.x < box.position.x or lo.x > box.end.x or hi.y < box.position.y or lo.y > box.end.y or hi.z < box.position.z or lo.z > box.end.z:
				continue
			var p := tri.map(func(q: Vector3) -> Vector3: return Vector3(q.x, q.y, q.z) if front else Vector3(q.x, q.z, q.y))
			var a: Vector3 = p[0]
			var e1: Vector3 = p[1] - a
			var e2: Vector3 = p[2] - a
			var det := e1.x * e2.y - e1.y * e2.x
			if absf(det) < 1e-10:
				continue
			for cx in range(ceili(lo.x / CELL), floori(hi.x / CELL) + 1):
				for cy in range(ceili((lo.y if front else lo.z) / CELL), floori((hi.y if front else hi.z) / CELL) + 1):
					var d := Vector2(cx * CELL - a.x, cy * CELL - a.y)
					var s := (d.x * e2.y - d.y * e2.x) / det
					var t := (e1.x * d.y - e1.y * d.x) / det
					if s < 0.0 or t < 0.0 or s + t > 1.0:
						continue
					var h := a.z + s * e1.z + t * e2.z
					var at := Vector3(cx * CELL, cy * CELL, h) if front else Vector3(cx * CELL, h, cy * CELL)
					if not box.has_point(at):
						continue
					var c := Vector2i(cx, cy)
					if not got.has(c) or (h > got[c]) == highest:
						got[c] = h
	return got
