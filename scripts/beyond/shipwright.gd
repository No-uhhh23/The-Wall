extends RefCounted
## Clinker-built hulls for whatever stands on land beyond the Wall: the great
## hall's roof, tombs, little ships in a chapel, boats left on a dry shore.

## Where a hull's skin is: t from the stern (-1) to the bow (1), s from the gunwale (0) to the keel (1).
static func hull_at(t: float, s: float, side: float, long: float, wide: float, deep: float, sheer: float) -> Vector3:
	var a := absf(t)
	var full := pow(maxf(1.0 - pow(a, 2.5), 0.0), 0.72)
	var a2 := s * PI * 0.5
	return Vector3(side * wide * 0.5 * full * pow(maxf(cos(a2), 0.0), 0.72), sheer * a * a * a - (deep * (1.0 - 0.22 * a * a) + sheer * a * a * a * 0.55) * sin(a2), t * long * 0.5)


## A clinker-built hull, keel down, its gunwale at y 0 amidships, bow toward +z.
## beams: woods to pick each rib from, in place of one for all (then no two are quite as thick either)
## o: skin (outside), lining (inside), n (pieces along), strakes, ribs, beam (keel and gunwale), sheer
static func hull(m: TownMesh, rng: RandomNumberGenerator, at: Transform3D, long: float, wide: float, deep: float, o := {}) -> void:
	var skin: String = o.get("skin", "timber_old")
	var lining: String = o.get("lining", skin)
	var beam: String = o.get("beam", "timber")
	var n: int = o.get("n", 12)
	var strakes: int = o.get("strakes", 7)
	var sheer: float = o.get("sheer", wide * 0.16)
	var lap: float = o.get("lap", wide * 0.012)
	var thick: float = o.get("thick", wide * 0.02)
	var shift := rng.randf() * 40.0
	var torn: float = o.get("torn", -9.0)      # aft of here (-1..1) her planks are gone, torn off one longer than the next
	m.push(at)
	for side: float in [-1.0, 1.0]:
		var out := func(t: float, s: float) -> Vector3:
			var tt := clampf(t, -0.94, 0.94)
			var ss := clampf(s, 0.03, 0.94)
			var du := hull_at(tt + 0.02, ss, side, long, wide, deep, sheer) - hull_at(tt - 0.02, ss, side, long, wide, deep, sheer)
			var dv := hull_at(tt, ss + 0.03, side, long, wide, deep, sheer) - hull_at(tt, ss - 0.03, side, long, wide, deep, sheer)
			var q := du.cross(dv).normalized()
			return q if q.dot(Vector3(side, -0.35, 0)) > 0.0 else -q
		for k in strakes:
			var s0 := float(k) / strakes
			var s1 := float(k + 1) / strakes
			var hue := shift + k * 2.31 + (0.7 if side > 0.0 else 0.0)
			for i in n:
				var t0 := -1.0 + 2.0 * i / n
				var t1 := -1.0 + 2.0 * (i + 1) / n
				if torn > -1.0:
					var end := torn + 0.34 * absf(sin(k * 2.3 + side * 1.7 + shift)) - 0.10 * k / strakes
					if t1 <= end:
						continue
					t0 = maxf(t0, end)
				var p := [hull_at(t0, s0, side, long, wide, deep, sheer), hull_at(t1, s0, side, long, wide, deep, sheer), hull_at(t1, s1, side, long, wide, deep, sheer), hull_at(t0, s1, side, long, wide, deep, sheer)]
				var q := [out.call(t0, s0), out.call(t1, s0), out.call(t1, s1), out.call(t0, s1)]
				var uv := [Vector2(p[0].z + hue, hue * 0.3), Vector2(p[1].z + hue, hue * 0.3), Vector2(p[2].z + hue, hue * 0.3 + 0.27), Vector2(p[3].z + hue, hue * 0.3 + 0.27)]
				if skin != "":
					var b2: Vector3 = p[2] + q[2] * lap
					var b3: Vector3 = p[3] + q[3] * lap
					m.quad(p[0], p[1], b2, b3, skin, uv, q)
					var d := Vector3.DOWN
					m.quad(b3, b2, p[2], p[3], skin, [Vector2(p[3].z + hue, 0.02), Vector2(p[2].z + hue, 0.02), Vector2(p[2].z + hue, 0.05), Vector2(p[3].z + hue, 0.05)], [d, d, d, d])
				if lining != "":
					var r: Array = [0, 1, 2, 3].map(func(j: int) -> Vector3: return p[j] - q[j] * thick)
					m.quad(r[0], r[1], r[2], r[3], lining, uv, q.map(func(e: Vector3) -> Vector3: return -e))
		var rail := []
		for i in n + 1:
			rail.append(hull_at(-1.0 + 2.0 * i / n, 0.0, side, long, wide, deep, sheer))
		var g: float = o.get("rail", wide * 0.022)
		m.tube(rail, rail.map(func(_e: Vector3) -> float: return g), beam, 6)
		var ribs: int = o.get("ribs", 0)
		for i in ribs:
			var t := lerpf(-0.86, 0.86, float(i) / (ribs - 1))
			var bow := []
			for j in 6:
				bow.append(hull_at(t, j / 5.0, side, long, wide, deep, sheer) - (out.call(t, j / 5.0) as Vector3) * (thick + g * 0.7))
			var of: Array = o.get("beams", [])
			var fat_ := 1.0 if of.is_empty() else 0.88 + 0.26 * fposmod(sin(i * 12.9 + side * 4.1 + shift) * 43.7, 1.0)
			m.tube(bow, [g * 1.05, g * 1.2, g * 1.25, g * 1.3, g * 1.4, g * 1.5].map(func(e: float) -> float: return e * fat_), beam if of.is_empty() else String(of[posmod(hash(Vector2i(i, int(side))) + int(shift), of.size())]), 6)
	var keel := []
	var fat := []
	for j in 5:      # stem, keel and stern post in one sweep
		keel.append(hull_at(-1.0, j / 5.0, 1.0, long, wide, deep, sheer) + Vector3(0, 0, -wide * 0.01))
		fat.append(wide * 0.028)
	for i in range(1, n):
		keel.append(hull_at(-1.0 + 2.0 * i / n, 1.0, 1.0, long, wide, deep, sheer))
		fat.append(wide * 0.032)
	for j in 5:
		keel.append(hull_at(1.0, 1.0 - (j + 1) / 5.0, 1.0, long, wide, deep, sheer) + Vector3(0, 0, wide * 0.01))
		fat.append(wide * 0.028)
	m.tube(keel, fat, beam, 7)
	m.pop()
