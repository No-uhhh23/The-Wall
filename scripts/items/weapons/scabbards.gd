extends "res://scripts/items/weapons/weapon_kit.gd"
## A scabbard for any blade that hangs at the hip, cut to that blade: it
## measures the finished weapon and wraps leather around what lies past the
## guard. Same space as the weapon, so both hang by one transform.
## WeaponBuilder.scabbard() builds it; tests/weapons_bake.gd saves it.

const STEP := 0.02
## The blade's metal decides the fittings, its grip or ribbon the leather.
const FITTINGS := ["gold", "bronze", "brass", "silver", "wallsteel", "obsidian", "wyrmbone", "steel", "iron"]


## Shapes the scabbard and returns its length. `meshes` is the weapon design's.
## `belt` is where the straps end, in weapon space.
func make(id: String, meshes: Dictionary, length: float, belt: Vector3) -> float:
	var prof := _profile(meshes, length)
	var y0: float = prof.start
	var rows: Array = prof.rows
	if rows.size() < 4:
		return 0.0
	var pick := absi(id.hash())
	var skin: String = ["leather", "leather_dark", "leather_red", "leather_dark"][pick % 4]
	var metal := "steel"
	for m: String in FITTINGS:
		if meshes.keys().any(func(k: String) -> bool: return k.get_slice("#", 0) == m) and ItemMaterials.METALS.has(m):
			metal = m
			break
	var end: float = rows[-1][0]
	loft(skin, rows, 14, 1.7)
	# Welt down both edges, where the two halves are sewn together.
	for side: float in [-1.0, 1.0]:
		var line := []
		for r: Array in rows:
			line.append(Vector3(r[1] + side * (r[3] + 0.0005), r[0], 0))
		tb(skin + "#welt", line, 0.0028, {"sides": 5})
	# Mouth, two hanging bands and the chape.
	_band(metal, rows, y0 - 0.002, y0 + 0.032, 0.0032)
	_band(metal, rows, y0 + 0.012, y0 + 0.018, 0.0052)
	var hang := [lerpf(y0, end, 0.13), lerpf(y0, end, 0.42)]
	for y: float in hang:
		_band(metal, rows, y - 0.008, y + 0.008, 0.0034)
		var r := _row_at(rows, y)
		var out := belt - Vector3(r[1], y, 0)
		out.y = 0.0
		out = out.normalized()
		var at_ring := Vector3(r[1] + out.x * (r[3] + 0.006), y, out.z * (r[4] + 0.008))
		ring(metal, at_ring, Y, 0.009, 0.0022, 6, 12)
		var to := belt + Vector3(0, (y - y0) * 0.25, 0)
		tb(skin + "#strap", [at_ring, at_ring.lerp(to, 0.5) + Y * 0.02, to], 0.0055, {"sides": 6})
	_band(metal, rows, lerpf(y0, end, 0.86), end, 0.003)
	_band(metal, rows, lerpf(y0, end, 0.86), lerpf(y0, end, 0.86) + 0.008, 0.005)
	ball(metal, Vector3(rows[-1][1], end + 0.004, 0), 0.0075, 10)
	return end


## A sleeve that follows the scabbard from y0 to y1, `grow` proud of it.
func _band(key: String, rows: Array, y0: float, y1: float, grow: float) -> void:
	var out := []
	var n := maxi(1, ceili((y1 - y0) / STEP))
	for i in n + 1:
		var r := _row_at(rows, lerpf(y0, y1, float(i) / n))
		r[0] = lerpf(y0, y1, float(i) / n)
		r[3] += grow
		r[4] += grow
		out.append(r)
	loft(key, out, 14, 1.7)


static func _row_at(rows: Array, y: float) -> Array:
	for i in rows.size() - 1:
		if y <= float(rows[i + 1][0]):
			var t := clampf((y - float(rows[i][0])) / maxf(0.0001, float(rows[i + 1][0]) - float(rows[i][0])), 0.0, 1.0)
			var r := []
			for k in 5:
				r.append(lerpf(rows[i][k], rows[i + 1][k], t))
			return r
	return (rows[-1] as Array).duplicate()


## Measures the blade every STEP along its length: loft rows past the guard.
static func _profile(meshes: Dictionary, length: float) -> Dictionary:
	var n := ceili(length / STEP) + 1
	var lo := PackedFloat32Array()
	var hi := PackedFloat32Array()
	var th := PackedFloat32Array()
	lo.resize(n)
	hi.resize(n)
	th.resize(n)
	lo.fill(INF)
	hi.fill(-INF)
	for key: String in meshes:
		var arr: Array = (meshes[key] as ArrayMesh).surface_get_arrays(0)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for t in range(0, idx.size() - 2, 3):
			for e in 3:
				var a := v[idx[t + e]]
				var c := v[idx[t + (e + 1) % 3]]
				if a.y > c.y:
					var s := a
					a = c
					c = s
				for i in range(maxi(0, ceili(a.y / STEP)), mini(n - 1, floori(c.y / STEP)) + 1):
					var p := a.lerp(c, clampf((i * STEP - a.y) / maxf(0.00001, c.y - a.y), 0.0, 1.0))
					lo[i] = minf(lo[i], p.x)
					hi[i] = maxf(hi[i], p.x)
					th[i] = maxf(th[i], absf(p.z))
	# The plain blade is what the middle of it looks like; the guard is the last
	# thing before it that is much wider or thicker.
	var ws := []
	var ts := []
	for i in range(int(n * 0.4), int(n * 0.75)):
		if hi[i] > lo[i]:
			ws.append(hi[i] - lo[i])
			ts.append(th[i])
	ws.sort()
	ts.sort()
	if ws.is_empty():
		return {"start": 0.0, "rows": []}
	var w_mid: float = ws[ws.size() / 2]
	var t_mid: float = ts[ts.size() / 2]
	var g := 2
	for i in range(1, int(n * 0.38)):
		if hi[i] - lo[i] > w_mid * 1.6 or th[i] > maxf(t_mid * 2.0, 0.011):
			g = i
	var rows := []
	for i in range(g + 1, n):
		var a := INF
		var c := -INF
		var t := 0.0
		for k in range(maxi(g + 1, i - 2), mini(n - 1, i + 2) + 1):   # widest nearby, so no barb pokes out
			if hi[k] > lo[k]:
				a = minf(a, lo[k])
				c = maxf(c, hi[k])
				t = maxf(t, th[k])
		if c > a:
			rows.append([i * STEP, (a + c) * 0.5, 0.0, (c - a) * 0.5 / 0.93 + 0.004, maxf(t + 0.0045, 0.0095)])
	if rows.size() > 2:
		var r: Array = (rows[-1] as Array).duplicate()
		r[0] += 0.016
		r[3] *= 0.45
		r[4] *= 0.7
		rows.append(r)
	return {"start": (g + 1) * STEP, "rows": rows}
