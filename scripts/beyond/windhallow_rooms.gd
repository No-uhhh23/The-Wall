extends "res://scripts/beyond/windhallow.gd"
## Windhallow within its walls: the lower court with the capstans that keep the
## giants' chains taut, the captain's hall under a ship's hull, the chapel hung
## with little ships, the crypt where captains lie in boats, the storm bell on
## the lookout. (What it looks like from outside: windhallow.gd.)

const BELL_SOUND := "res://audio/wonders/ship_bell.ogg"
const OLD_WOOD := "timber_old"
const NEAR := 60.0      # how far off the figures indoors are still drawn



# --- Ships ---------------------------------------------------------------------------------------------

## Where a hull's skin is: t from the stern (-1) to the bow (1), s from the gunwale (0) to the keel (1).
static func _hull_at(t: float, s: float, side: float, long: float, wide: float, deep: float, sheer: float) -> Vector3:
	var a := absf(t)
	var full := pow(maxf(1.0 - pow(a, 2.5), 0.0), 0.72)
	var a2 := s * PI * 0.5
	return Vector3(side * wide * 0.5 * full * pow(maxf(cos(a2), 0.0), 0.72), sheer * a * a * a - (deep * (1.0 - 0.22 * a * a) + sheer * a * a * a * 0.55) * sin(a2), t * long * 0.5)


## A clinker-built hull, keel down, its gunwale at y 0 amidships, bow toward +z.
## o: skin (outside), lining (inside), n (pieces along), strakes, ribs, beam (keel and gunwale), sheer
func _hull(m: TownMesh, at: Transform3D, long: float, wide: float, deep: float, o := {}) -> void:
	var skin: String = o.get("skin", OLD_WOOD)
	var lining: String = o.get("lining", skin)
	var beam: String = o.get("beam", "timber")
	var n: int = o.get("n", 12)
	var strakes: int = o.get("strakes", 7)
	var sheer: float = o.get("sheer", wide * 0.16)
	var lap: float = o.get("lap", wide * 0.012)
	var thick: float = o.get("thick", wide * 0.02)
	var shift := rng.randf() * 40.0
	m.push(at)
	for side: float in [-1.0, 1.0]:
		var out := func(t: float, s: float) -> Vector3:
			var tt := clampf(t, -0.94, 0.94)
			var ss := clampf(s, 0.03, 0.94)
			var du := _hull_at(tt + 0.02, ss, side, long, wide, deep, sheer) - _hull_at(tt - 0.02, ss, side, long, wide, deep, sheer)
			var dv := _hull_at(tt, ss + 0.03, side, long, wide, deep, sheer) - _hull_at(tt, ss - 0.03, side, long, wide, deep, sheer)
			var q := du.cross(dv).normalized()
			return q if q.dot(Vector3(side, -0.35, 0)) > 0.0 else -q
		for k in strakes:
			var s0 := float(k) / strakes
			var s1 := float(k + 1) / strakes
			var hue := shift + k * 2.31 + (0.7 if side > 0.0 else 0.0)
			for i in n:
				var t0 := -1.0 + 2.0 * i / n
				var t1 := -1.0 + 2.0 * (i + 1) / n
				var p := [_hull_at(t0, s0, side, long, wide, deep, sheer), _hull_at(t1, s0, side, long, wide, deep, sheer), _hull_at(t1, s1, side, long, wide, deep, sheer), _hull_at(t0, s1, side, long, wide, deep, sheer)]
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
			rail.append(_hull_at(-1.0 + 2.0 * i / n, 0.0, side, long, wide, deep, sheer))
		var g: float = o.get("rail", wide * 0.022)
		m.tube(rail, rail.map(func(_e: Vector3) -> float: return g), beam, 6)
		var ribs: int = o.get("ribs", 0)
		for i in ribs:
			var t := lerpf(-0.86, 0.86, float(i) / (ribs - 1))
			var bow := []
			for j in 6:
				bow.append(_hull_at(t, j / 5.0, side, long, wide, deep, sheer) - (out.call(t, j / 5.0) as Vector3) * (thick + g * 0.7))
			m.tube(bow, [g * 1.05, g * 1.2, g * 1.25, g * 1.3, g * 1.4, g * 1.5], beam, 6)
	var keel := []
	var fat := []
	for j in 5:      # stem, keel and stern post in one sweep
		keel.append(_hull_at(-1.0, j / 5.0, 1.0, long, wide, deep, sheer) + Vector3(0, 0, -wide * 0.01))
		fat.append(wide * 0.028)
	for i in range(1, n):
		keel.append(_hull_at(-1.0 + 2.0 * i / n, 1.0, 1.0, long, wide, deep, sheer))
		fat.append(wide * 0.032)
	for j in 5:
		keel.append(_hull_at(1.0, 1.0 - (j + 1) / 5.0, 1.0, long, wide, deep, sheer) + Vector3(0, 0, wide * 0.01))
		fat.append(wide * 0.028)
	m.tube(keel, fat, beam, 7)
	m.pop()


## A ship to hang in a chapel, as sailors give them who came home: hull, masts, sails set.
func _little_ship(m: TownMesh, at: Transform3D, long: float, dye: String) -> void:
	m.push(at)
	var w := long * 0.27
	_hull(m, Transform3D.IDENTITY, long, w, long * 0.15, {"skin": "wood_dark", "lining": "wood", "n": 10, "strakes": 5, "sheer": long * 0.07, "beam": "timber"})
	var deck := []
	for i in 9:
		var t := -0.88 + 1.76 * i / 8.0
		deck.append(_hull_at(t, 0.2, 1.0, long, w, long * 0.15, long * 0.07))
	for i in 8:
		var a: Vector3 = deck[i]
		var b: Vector3 = deck[i + 1]
		m.quad(Vector3(-a.x, a.y, a.z), a, b, Vector3(-b.x, b.y, b.z), "wood", [Vector2(a.z, -a.x), Vector2(a.z, a.x), Vector2(b.z, b.x), Vector2(b.z, -b.x)], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	m.box(Vector3(0, long * 0.045, -long * 0.38), Vector3(w * 0.55, long * 0.10, long * 0.15), "wood", Vector3(-4, 0, 0), false)      # the stern castle, a lit window in it
	m.box(Vector3(0, long * 0.05, -long * 0.457), Vector3(w * 0.30, long * 0.04, long * 0.004), "lamp_" + theme, Vector3(-4, 0, 0), false)
	var tips := []
	for mast: Array in [[0.24, 0.62], [-0.03, 0.78], [-0.27, 0.54]]:
		var z: float = long * float(mast[0])
		var h: float = long * float(mast[1])
		m.tube([Vector3(0, -long * 0.05, z), Vector3(0, h * 0.5, z), Vector3(0, h, z - long * 0.012)], [long * 0.012, long * 0.010, long * 0.004], "timber", 6)
		tips.append(Vector3(0, h, z - long * 0.012))
		for s: Array in [[0.10, 0.50, 1.0], [0.55, 0.88, 0.7]]:
			var y0: float = h * float(s[0])
			var y1: float = h * float(s[1])
			var hw: float = w * 0.62 * float(s[2])
			m.tube([Vector3(-hw * 0.95, y1, z + long * 0.012), Vector3(hw * 0.95, y1, z + long * 0.012)], [long * 0.006, long * 0.006], "timber", 5)
			J.cloth(m, 6, 4, dye, 1, Vector2(hw * 2.0, y1 - y0), func(u: float, v: float) -> Vector3:
				return Vector3((u - 0.5) * 2.0 * hw * (0.84 + 0.16 * v), lerpf(y1, y0, v), z + long * 0.02 + long * 0.085 * float(s[2]) * sin(PI * minf(v * 0.85 + 0.1, 1.0)) * (0.35 + 0.65 * sin(PI * u))))
		for sx: float in [-1.0, 1.0]:
			m.tube([Vector3(sx * w * 0.46, long * 0.0, z - long * 0.03), Vector3(0, h * 0.86, z)], [long * 0.0022, long * 0.0022], "rope", 3)
	var prow := Vector3(0, long * 0.16, long * 0.66)
	m.tube([Vector3(0, long * 0.04, long * 0.42), prow], [long * 0.009, long * 0.004], "timber", 5)
	for line: Array in [[prow, tips[0]], [tips[0], tips[1]], [tips[1], tips[2]], [tips[2], Vector3(0, long * 0.08, -long * 0.48)]]:
		m.tube([line[0], line[1]], [long * 0.0022, long * 0.0022], "rope", 3)
	J.cloth(m, 7, 1, "cloth_rust", 0, Vector2(long * 0.3, long * 0.03), func(u: float, v: float) -> Vector3:
		return tips[1] + Vector3(sin(u * 7.0) * long * 0.02, long * 0.0 - (v * 0.03 + 0.05 * u * u) * long, long * 0.32 * u))
	m.pop()


# --- Windows -------------------------------------------------------------------------------------------

## Every window of the house has its picture: a ship, a gull, a star, an anchor or the towers.
func _pane(m: TownMesh, l: Array, c: Vector3, w: float, h: float, mat: String) -> void:
	var hw := w * 0.5
	var pic := posmod(int(floorf(absf(c.x) * 0.7 + c.y * 1.3 + absf(m.xf.origin.x) * 0.31 + absf(m.xf.origin.z) * 0.17)) + (1 if c.x > 0.0 else 0), 5)
	var key := "story" + mat if not mat.begins_with("glass_") else "story_" + mat.trim_prefix("glass_")
	var uv := func(p: Vector2) -> Vector2: return Vector2(pic * 4.0 + 2.0 + p.x / hw, (p.y - c.y) / hw)
	var mid := Vector2(0, c.y + h * 0.4)
	for i in l.size():
		var a: Vector2 = l[i]
		var b: Vector2 = l[(i + 1) % l.size()]
		m.tri(Vector3(c.x, mid.y, c.z - 0.04), Vector3(c.x + a.x, a.y, c.z - 0.04), Vector3(c.x + b.x, b.y, c.z - 0.04), key, [uv.call(mid), uv.call(a), uv.call(b)], [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD])


# --- The lower court -----------------------------------------------------------------------------------

## The arena is a compass, sixteen points of two stones each, laid true. North is marked with a sail.
func _arena(c: Vector3) -> void:
	_disc(tm, c, 13.0, "trim_gale", 48)
	_disc(tm, c + Vector3(0, 0.012, 0), 12.2, "floor_slate", 48)
	tm.lathe(c + Vector3(0, 0.022, 0), [Vector2(11.7, 0), Vector2(10.8, 0.004)], 48, "frieze_" + theme)
	for rim: Array in [[10.72, 0.16], [6.9, 0.10], [3.0, 0.14]]:
		tm.lathe(c + Vector3(0, 0.05, 0), [Vector2(rim[0], 0), Vector2(rim[0] - rim[1], 0.004)], 48, "metal_gale")
	for k in 32:      # the small divisions, let into the ring
		if k % 2 == 1:
			var a := TAU * k / 32.0
			fd.box(c + Vector3(sin(a), 0, cos(a)) * 10.2 + Vector3(0, 0.03, 0), Vector3(0.13, 0.03, 0.8), "metal_gale", Vector3(0, rad_to_deg(a), 0), false)
	for ring: Array in [[8, 0.5, 6.6, 0.95, 0.026], [4, 0.5, 8.4, 1.35, 0.034], [4, 0.0, 10.5, 1.75, 0.044]]:
		var many: int = ring[0]
		for k in many:
			var turn: float = TAU * (k + float(ring[1])) / many
			_point(c + Vector3(0, ring[4], 0), turn, ring[2], ring[3])
	_disc(tm, c + Vector3(0, 0.054, 0), 1.0, "metal_gale", 24)
	_disc(tm, c + Vector3(0, 0.060, 0), 0.72, "stone_storm", 24)
	for k in 3:       # the sail at the north point, three blades of it
		var foot := c + Vector3(-0.7 + k * 0.5, 0.056, -11.2)
		var up := [Vector3.UP, Vector3.UP, Vector3.UP]
		tm.tri(foot, foot + Vector3(0.62, 0, 0.05), foot + Vector3(0.75 - k * 0.12, 0, -1.25 + k * 0.28), "metal_gale", [], up)


## One point of the compass: half pale, half dark, so it stands up out of the floor.
func _point(c: Vector3, turn: float, long: float, wide: float) -> void:
	var d := Vector3(sin(turn), 0, cos(turn))
	var s := Vector3(d.z, 0, -d.x)
	var up := [Vector3.UP, Vector3.UP, Vector3.UP]
	var waist := c + d * wide * 1.15
	tm.tri(c, waist + s * wide * 0.62, c + d * long, "stone_gale", [], up)
	tm.tri(c, waist - s * wide * 0.62, c + d * long, "stone_storm", [], up)


## A boat turned over on props is all the roof they need down here; one tent beside it.
func _camp(way: float, deep: float) -> void:
	var fire := Vector3(-30 * way, 0, -22 + deep)
	TownProps.campfire(tm, fire)
	_lights.append([fire + Vector3(0, 1.6, 0), Color(1.0, 0.6, 0.3), 13.0])
	await Pace.rest("castle: ward piece")
	var at := Transform3D(Basis(Vector3.UP, deg_to_rad(14.0 * way)) * Basis(Vector3.BACK, deg_to_rad(-150.0 * way)), Vector3(-35.6 * way, 1.0, -21.0 + deep))
	_hull(tm, at, 8.4, 3.3, 1.5, {"ribs": 7, "lining": OLD_WOOD, "n": 12})
	tm.add_shape(_box_shape(Vector3(2.6, 0.7, 7.0)), at * Transform3D(Basis(), Vector3(0, -0.85, 0)), "wood")
	for z: float in [-2.6, 0.2, 2.7]:
		var top := at * _hull_at(z / 4.2, 0.0, 1.0, 8.4, 3.3, 1.5, 0.53)
		var low := at * _hull_at(z / 4.2, 0.0, -1.0, 8.4, 3.3, 1.5, 0.53)
		var high := top if top.y > low.y else low
		tm.tube([Vector3(high.x, 0, high.z), high + Vector3(0, 0.1, 0)], [0.09, 0.07], "timber", 6)
	for k in 3:      # beds of sailcloth under it
		J.cushion(tm, Vector3(-35.8 * way, 0.14, -23.2 + deep + k * 2.1), Vector3(0.9, 0.26, 1.9), "sackcloth", 40 + k)
	await Pace.rest("castle: ward piece")
	TownProps.tent(tm, Vector3(-34.0 * way, 0, -11.5 + deep), 40.0 * way, String(th.banner), rng)
	await Pace.rest("castle: ward piece")


## Two capstans take up the giants' chains; the sweeps still stand in them, one pushed out and dropped.
func _region() -> void:
	for sx: float in [-1.0, 1.0]:
		_capstan(Vector3(sx * 21.0, 0, -33.0), sx)
		await Pace.rest("windhallow: capstan")
	for k in 9:
		var p := Vector3((1 if k % 2 == 0 else -1) * rng.randf_range(25.5, 31), 0, rng.randf_range(-42, -36))
		_broken(p + Vector3(0, 0.2, 0), Vector3(rng.randf_range(0.5, 1.0), 0.5, 0.6), "stone_storm", Vector3(rng.randf_range(-9, 9), rng.randf() * 180.0, 0))


func _capstan(p: Vector3, sx: float) -> void:
	tm.lathe(p, [Vector2(4.6, 0.0), Vector2(4.6, 0.14), Vector2(4.45, 0.2), Vector2(2.0, 0.22), Vector2(0, 0.22)], 28, "floor_gale")
	tm.lathe(p, [Vector2(1.7, 0.2), Vector2(1.7, 0.5), Vector2(1.55, 0.6), Vector2(0, 0.6)], 20, dark)
	tm.lathe(p, [Vector2(1.3, 0.6), Vector2(1.25, 0.75), Vector2(0.92, 1.1), Vector2(0.85, 1.7), Vector2(1.0, 2.0), Vector2(1.0, 2.05), Vector2(1.35, 2.12), Vector2(1.38, 2.62), Vector2(1.25, 2.72), Vector2(0.4, 2.86), Vector2(0, 2.88)], 18, "timber")
	for y: float in [0.68, 2.16, 2.56]:
		var r := 1.34 if y < 1.0 else 1.42
		tm.lathe(p, [Vector2(r - 0.05, y - 0.06), Vector2(r, y - 0.05), Vector2(r, y + 0.05), Vector2(r - 0.05, y + 0.06)], 20, "metal_gale")
	for k in 8:      # whelps
		var a := TAU * k / 8.0
		tm.box(p + Vector3(cos(a) * 1.0, 1.35, sin(a) * 1.0), Vector3(0.24, 1.35, 0.2), OLD_WOOD, Vector3(0, -rad_to_deg(a), 0), false)
	for k in 8:
		if k in ([2, 5] if sx > 0.0 else [6]):
			continue
		var a := TAU * (k + 0.5) / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		tm.tube([p + d * 0.7 + Vector3(0, 2.36, 0), p + d * 2.6 + Vector3(0, 2.33, 0), p + d * 4.3 + Vector3(0, 2.28, 0)], [0.13, 0.12, 0.09], OLD_WOOD, 8)
	tm.tube([p + Vector3(sx * 3.2, 0.32, 3.4), p + Vector3(sx * 6.4, 0.12, 1.5)], [0.12, 0.09], OLD_WOOD, 8)
	_solid_round(p, 1.35, 0.0, 2.8)
	_solid_round(p, 4.5, -0.3, 0.2)
	# three turns round the barrel, then away to the wall the giant stands behind
	var line := []
	for k in 40:
		var a := k * TAU / 13.0
		line.append(p + Vector3(cos(a) * sx * 1.22, 0.92 + k * 0.021, -sin(a) * 1.22))
	var end := Vector3(sx * 24.5, 5.2, -47.6)
	var from: Vector3 = line[-1]
	for k in range(1, 9):
		var t := k / 8.0
		line.append(from.lerp(end, t) + Vector3(0, -sin(PI * t) * 0.5, 0))
	_links(line, 0.92, 0.56, 0.095)
	_push(end + Vector3(0, 0, -0.1), 180.0)
	_ring(fd, Vector3(0, 0, -0.22), 0.85, 0.26, "metal_gale", 18)
	_disc_up(Vector3(0, 0, -0.12), 0.75)
	_pop()


## The dark of a hole in a wall, facing -z.
func _disc_up(c: Vector3, r: float) -> void:
	var f := [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD]
	for k in 16:
		var a := TAU * k / 16.0
		var b := TAU * (k + 1) / 16.0
		fd.tri(c, c + Vector3(cos(a), sin(a), 0) * r, c + Vector3(cos(b), sin(b), 0) * r, "ancient_dark", [], f)


## Carved under the arcade, in the order one meets them: how the castle was caught and held.
func _panel(m: TownMesh, at: Vector3, _kind := 0) -> void:
	if m == tm:      # (fine work, only drawn near)
		m = fd
	m.push_at(at)
	var f := [Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD]
	m.quad(Vector3(-1.35, 0.15, 0), Vector3(1.35, 0.15, 0), Vector3(1.35, 3.6, 0), Vector3(-1.35, 3.6, 0), dark, [], f)
	_arch_trim(m, 0.98, 1.95, 1.2, 0.5, 0.18, 0.0, 0.2, trim, 5)
	m.box(Vector3(0, 0.36, -0.2), Vector3(2.7, 0.26, 0.5), trim, Vector3.ZERO, false)
	var s := "ancient_statue"
	match posmod(int(floorf(at.x / 4.2)), 5):
		0:      # the wind itself, blowing
			m.blob(Vector3(0.34, 2.05, 0.02), Vector3(0.46, 0.52, 0.20), s, 14, 9)
			m.blob(Vector3(0.10, 1.90, -0.12), Vector3(0.20, 0.19, 0.14), s, 9, 6)                                 # cheek
			m.tube([Vector3(0.22, 2.22, -0.17), Vector3(0.10, 2.10, -0.25), Vector3(0.12, 2.02, -0.20)], [0.05, 0.07, 0.05], s, 6)
			m.tube([Vector3(-0.06, 1.86, -0.16), Vector3(-0.12, 1.80, -0.17), Vector3(-0.06, 1.74, -0.15)], [0.035, 0.05, 0.035], s, 6)
			m.tube([Vector3(0.36, 2.28, -0.19), Vector3(0.24, 2.34, -0.21), Vector3(0.08, 2.28, -0.16)], [0.03, 0.045, 0.02], s, 5)
			for k in 7:      # hair
				var y := 2.46 - k * 0.14
				m.tube([Vector3(0.36 + 0.05 * (k % 2), y, -0.08), Vector3(0.62, y + 0.12, -0.12), Vector3(0.84, y + 0.02, -0.09), Vector3(0.92, y + 0.14, -0.03)], [0.09, 0.08, 0.05, 0.012], s, 6)
			for k in 5:      # and what it blows
				var y := 1.80 - k * 0.27
				m.tube([Vector3(-0.14, 1.79 - k * 0.03, -0.08), Vector3(-0.45, y + 0.08, -0.11), Vector3(-0.40 + k * 0.26, y - 0.18, -0.10), Vector3(-0.72 + k * 0.30, y - 0.26, -0.09), Vector3(-0.80 + k * 0.30, y - 0.10, -0.08), Vector3(-0.66 + k * 0.30, y - 0.08, -0.05)], [0.03, 0.05, 0.05, 0.045, 0.035, 0.012], s, 5)
		1:      # the castle adrift on its cloud
			for k in 3:
				var x := -0.42 + k * 0.42
				var h: float = [0.62, 1.0, 0.5][k]
				m.lathe(Vector3(x, 1.42, 0.0), [Vector2(0.15, 0), Vector2(0.13, h * 0.8), Vector2(0.18, h * 0.86), Vector2(0.18, h)], 10, s)
				m.tube([Vector3(x, 1.42 + h, 0), Vector3(x + 0.03, 1.62 + h, 0), Vector3(x + 0.16, 1.80 + h, 0)], [0.17, 0.10, 0.012], s, 8)
			m.box(Vector3(0, 1.58, -0.02), Vector3(0.95, 0.34, 0.2), s, Vector3.ZERO, false)
			for k in 8:
				m.blob(Vector3(-0.70 + k * 0.20, 1.30 + 0.07 * sin(k * 2.2), -0.02), Vector3(0.19, 0.15, 0.12), s, 9, 6)
			for sx: float in [-1.0, 1.0]:
				_links_in(m, [Vector3(sx * 0.42, 1.24, -0.06), Vector3(sx * 0.52, 0.95, -0.09), Vector3(sx * 0.74, 0.62, -0.06)], s)
		2:      # a hand that will not let go
			m.tube([Vector3(-0.80, 0.70, 0.0), Vector3(-0.45, 1.05, -0.05), Vector3(-0.18, 1.42, -0.08)], [0.24, 0.20, 0.15], s, 9)
			m.tube([Vector3(-0.40, 1.02, -0.05), Vector3(-0.30, 1.16, -0.07)], [0.27, 0.25], trim, 9)
			m.blob(Vector3(-0.02, 1.66, -0.06), Vector3(0.25, 0.30, 0.15), s, 12, 8)
			for k in 4:
				var y := 1.88 - k * 0.135
				m.tube([Vector3(-0.10 + k * 0.03, y + 0.02, -0.16), Vector3(0.14 + k * 0.02, y + 0.03, -0.27), Vector3(0.28, y - 0.03, -0.20), Vector3(0.24, y - 0.05, -0.08)], [0.066, 0.070, 0.062, 0.05], s, 7)
			m.tube([Vector3(-0.16, 1.62, -0.16), Vector3(-0.02, 1.92, -0.24), Vector3(0.12, 2.05, -0.22)], [0.08, 0.075, 0.05], s, 7)
			_links_in(m, [Vector3(0.30, 0.56, -0.08), Vector3(0.12, 1.2, -0.13), Vector3(0.10, 2.0, -0.12), Vector3(0.24, 2.85, -0.06)], s, 1.5)
		3:      # birds, all leaning one way
			for k in 6:
				var c := Vector3(-0.50 + (k % 3) * 0.48 + (k / 3) * 0.18, 0.98 + (k / 3) * 0.72 + (k % 3) * 0.26, -0.07)
				var g := 1.0 + 0.25 * (k % 2)
				m.tube([c + Vector3(-0.17, -0.05, 0) * g, c, c + Vector3(0.15, 0.06, 0) * g, c + Vector3(0.22, 0.08, 0) * g], [0.012, 0.055 * g, 0.04 * g, 0.006], s, 6)
				m.tube([c + Vector3(0.02, 0.02, 0), c + Vector3(-0.05, 0.20, -0.05) * g, c + Vector3(-0.28, 0.33, -0.02) * g], [0.045, 0.05, 0.008], s, 5)
				m.tube([c + Vector3(0.02, 0.0, -0.02), c + Vector3(0.02, -0.14, -0.08) * g, c + Vector3(-0.20, -0.26, -0.03) * g], [0.045, 0.045, 0.008], s, 5)
			for k in 3:
				m.tube([Vector3(-0.78, 0.66 + k * 0.13, -0.03), Vector3(-0.2, 0.74 + k * 0.12, -0.07), Vector3(0.35, 0.62 + k * 0.14, -0.06), Vector3(0.80, 0.76 + k * 0.13, -0.02)], [0.015, 0.04, 0.04, 0.012], s, 5)
		4:      # the captain at the rope
			m.lathe(Vector3(0.12, 0.52, 0.0), [Vector2(0.34, 0), Vector2(0.27, 0.35), Vector2(0.17, 0.78), Vector2(0.23, 1.12), Vector2(0.19, 1.28), Vector2(0.07, 1.36)], 12, s, Vector3(0.22, 0, 0))
			m.blob(Vector3(0.40, 2.02, -0.04), Vector3(0.13, 0.17, 0.14), s, 10, 7)
			for k in 6:
				m.tube([Vector3(0.44, 2.14 - k * 0.05, -0.04), Vector3(0.62, 2.18 - k * 0.07, -0.09), Vector3(0.88, 2.24 - k * 0.12, -0.03)], [0.07, 0.05, 0.010], s, 5)
				m.tube([Vector3(0.22 + 0.02 * k, 1.42 - k * 0.12, -0.10), Vector3(0.52, 1.20 - k * 0.12, -0.13), Vector3(0.90, 1.18 - k * 0.11, -0.03)], [0.05, 0.055, 0.010], s, 5)
			for q: float in [0.0, 0.16]:
				m.tube([Vector3(0.22, 1.70 - q * 0.6, -0.14), Vector3(-0.08, 1.56 - q, -0.22), Vector3(-0.40 + q, 1.62 - q, -0.18)], [0.085, 0.07, 0.055], s, 7)
			m.tube([Vector3(-0.90, 2.0, -0.05), Vector3(-0.42, 1.62, -0.18), Vector3(-0.05, 1.28, -0.17), Vector3(0.10, 0.62, -0.16)], [0.045, 0.045, 0.045, 0.045], trim, 6)
	m.pop()


## A small chain in stone along a line.
func _links_in(m: TownMesh, line: Array, mat: String, big := 1.0) -> void:
	for k in line.size() - 1:
		var a: Vector3 = line[k]
		var b: Vector3 = line[k + 1]
		var n := maxi(1, roundi(a.distance_to(b) / (0.21 * big)))
		for i in n:
			var c := a.lerp(b, (i + 0.5) / n)
			var d := (b - a).normalized()
			var side := d.cross(Vector3.BACK).normalized() * (0.07 if i % 2 == 0 else 0.03) * big
			var ring := []
			for j in 9:
				var t := TAU * j / 8.0
				ring.append(c + d * cos(t) * 0.14 * big + side * sin(t))
			m.tube(ring, [0.03, 0.03, 0.03, 0.03, 0.03, 0.03, 0.03, 0.03, 0.03].map(func(r: float) -> float: return r * big), mat, 5, true)


## Hounds lying into the wind, on either side of the stair.
func _beast(p: Vector3, sx: float) -> void:
	_later.append(_stand.bind("far_hound0" if sx > 0.0 else "far_hound1", tm.xf * Transform3D(Basis(Vector3.UP, deg_to_rad(sx * 6.0)).scaled(Vector3.ONE * 1.12), p + Vector3(0, 0.05, 0))))


## Fire that has to live out here has a bronze shell round its back.
func _brazier(p: Vector3, m: TownMesh = null) -> void:
	super._brazier(p, m)
	if m != null:
		return
	var w := (tm.xf.basis.inverse() * WIND).normalized()
	var a0 := atan2(-w.z, -w.x)
	var last := []
	for k in 10:
		var a := a0 + lerpf(-1.45, 1.45, k / 9.0)
		var d := Vector3(cos(a), 0, sin(a))
		var high := 2.45 - 0.55 * pow(absf(k - 4.5) / 4.5, 2.0)
		var row := [p + d * 0.86 + Vector3(0, 1.15, 0), p + d * 1.02 + Vector3(0, 1.8, 0), p + d * 0.92 + Vector3(0, high, 0)]
		if k > 0:
			for j in 2:
				var d0: Vector3 = last[3]
				tm.quad(last[j], row[j], row[j + 1], last[j + 1], "metal_gale", [], [d0, d, d, d0])
				tm.quad(last[j] - d0 * 0.03, row[j] - d * 0.03, row[j + 1] - d * 0.03, last[j + 1] - d0 * 0.03, "metal_gale", [], [-d0, -d, -d, -d0])
		row.append(d)
		last = row
	for k: float in [-0.9, 0.0, 0.9]:
		var d := Vector3(cos(a0 + k), 0, sin(a0 + k))
		tm.tube([p + d * 0.5 + Vector3(0, 0.05, 0), p + d * 1.0 + Vector3(0, 0.75, 0), p + d * 0.99 + Vector3(0, 1.95, 0)], [0.045, 0.04, 0.03], "iron", 5)


# --- The captain's hall --------------------------------------------------------------------------------

func _great_hall() -> void:
	_waymarks = true          # no robed wardens along these walls
	await super._great_hall()
	_waymarks = false
	var y := U
	var zc := KEEP.get_center().y
	for l: Array in _lights:      # storm light on the chest, not magic
		if (l[0] as Vector3).distance_to(_chest_spot) < 3.0:
			l[1] = Color(0.66, 0.84, 1.0)
	# a ship's deck underfoot
	for k in 3:
		ins.box(Vector3(-12.0 + k * 12.0, y + 0.085, zc), Vector3(11.98, 0.03, KEEP.size.y - 4.0), "boards", Vector3.ZERO, false)
	# her first ship, keel up, is the roof over the nave
	_hull(ins, Transform3D(Basis(Vector3.BACK, PI), Vector3(0, y + 6.95, zc)), 25.2, 16.9, 4.25, {"skin": "wood_dark", "lining": "boards", "beam": "timber", "n": 16, "strakes": 9, "ribs": 13, "sheer": -1.1, "rail": 0.26, "thick": 0.12, "lap": 0.05})
	await Pace.rest("windhallow: the hull")
	for sx: float in [-1.0, 1.0]:
		for k in 4:      # knees, grown to shape, from the columns up to her rail
			var z := KEEP.position.y + 5.2 + k * 6.4
			var t := (z - zc) / 12.6
			var rail := _hull_at(t, 0.22, sx, 25.2, 16.9, 4.25, -1.1)
			ins.tube([Vector3(sx * 8.62, y + 4.7, z), Vector3(sx * 8.35, y + 6.0, z), Vector3(rail.x, y + 6.95 - rail.y, z)], [0.16, 0.24, 0.17], "timber", 7)
			ins.box(Vector3(sx * 8.7, y + 4.9, z), Vector3(0.5, 0.35, 0.6), "metal_gale", Vector3.ZERO, false)
		for k in 3:      # off the bows of ships she took or lost
			var at := Transform3D(Basis(Vector3.UP, sx * PI * 0.5).scaled(Vector3.ONE * 1.9), Vector3(sx * 16.75, y + 0.05, zc - 6.4 + k * 6.4))
			_later.append(_stand.bind("far_figurehead", at, false, NEAR, true))
	await Pace.rest("windhallow: the hull")
	for k in 3:      # the watch sleeps where a ship's watch sleeps
		var z := zc - 6.4 + k * 6.4
		if k == 1:
			continue
		_hammock(Vector3(9.4, y + 2.0, z - 2.7), Vector3(9.4, y + 2.0, z + 2.7), k)
	for sx: float in [-1.0, 1.0]:      # coils, chests and a cask at the foot of the columns
		var p := Vector3(sx * 10.6, y + 0.09, zc - 3.2)
		_coil(p, 0.55)
		TownFurniture.chest(ins, p + Vector3(0, 0, 6.6), -90.0 * sx)
	_sound_at("res://audio/wonders/ship_creak.ogg", Vector3(0, y + 8.0, zc), -9.0, 0.8, 26.0)


func _hall_arches(p: Vector3, h: float) -> void:
	for sx: float in [-1.0, 1.0]:
		_push(p + Vector3(sx * 13.5, 0, 0))
		_arch_wall(ins, 3.9, 6.6, 4.5, h, -0.35, 0.35, trim, "", 6)
		_pop()


func _hammock(a: Vector3, b: Vector3, k: int) -> void:
	J.cloth(ins, 10, 4, "cloth_oat" if k == 0 else "cloth_slate", 1, Vector2(4.2, 1.3), func(u: float, v: float) -> Vector3:
		var c := a.lerp(b, 0.12 + 0.76 * u)
		var w := sin(PI * clampf(u * 0.94 + 0.03, 0.0, 1.0))
		return c + Vector3((v - 0.5) * 0.95 * pow(w, 0.6), -0.95 * w - 0.34 * w * (1.0 - pow(absf(v - 0.5) * 2.0, 2.0)), 0))
	for e: Array in [[a, 0.12], [b, 0.88]]:
		for v in 5:
			var knot: Vector3 = e[0]
			var c := a.lerp(b, float(e[1]))
			ins.tube([knot, c + Vector3((v / 4.0 - 0.5) * 0.35, -0.1, 0)], [0.014, 0.012], "rope", 4)


func _coil(p: Vector3, r: float, m: TownMesh = null) -> void:
	var g := ins if m == null else m
	var line := []
	for k in 56:
		var a := k * TAU / 14.0
		line.append(p + Vector3(cos(a) * r * (1.0 - 0.04 * (k / 14)), 0.05 + k * 0.0068, sin(a) * r * (1.0 - 0.04 * (k / 14))))
	line.append(p + Vector3(r * 1.6, 0.05, r * 0.6))
	g.tube(line, line.map(func(_e: Vector3) -> float: return 0.05), "rope", 6)


## A ship's wheel, hung by its rim and never quite level; storm lanterns on every other spoke.
func _chandelier(p: Vector3, chain: float) -> void:
	var tilt := Basis(Vector3(1, 0, 0.4).normalized(), deg_to_rad(9.0 if int(p.z) % 2 == 0 else -7.0)) * Basis(Vector3.UP, p.z)
	var hub := p + Vector3(0, 0.1, 0)
	for ring: Array in [[1.55, 0.10, "timber"], [1.62, 0.045, "metal_gale"], [0.42, 0.09, "timber"]]:
		var round_ := []
		for k in 25:
			var a := TAU * k / 24.0
			round_.append(hub + tilt * Vector3(cos(a) * float(ring[0]), 0, sin(a) * float(ring[0])))
		ins.tube(round_, round_.map(func(_e: Vector3) -> float: return ring[1]), ring[2], 7, true)
	for k in 8:
		var a := TAU * k / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		ins.tube([hub + tilt * d * 0.2, hub + tilt * d * 0.9, hub + tilt * d * 1.55, hub + tilt * d * 1.72, hub + tilt * d * 1.95, hub + tilt * d * 2.12], [0.055, 0.075, 0.05, 0.04, 0.065, 0.03], "timber", 6)
		if k % 2 == 0:
			var hook := hub + tilt * d * 1.4
			ins.tube([hook, hook + Vector3(0, -0.34, 0)], [0.012, 0.012], "iron", 4)
			_storm_lamp(hook + Vector3(0, -0.34, 0))
			ins.tube([hub + tilt * d * 1.55, hub + Vector3(0, 1.9, 0)], [0.022, 0.022], "rope", 4)
	ins.lathe(hub + Vector3(0, -0.12, 0), [Vector2(0, 0), Vector2(0.2, 0.02), Vector2(0.24, 0.1), Vector2(0.2, 0.22), Vector2(0, 0.26)], 12, "metal_gale")
	_links([hub + Vector3(0, chain - 0.4, 0), hub + Vector3(0, 1.8, 0)], 0.34, 0.2, 0.035, ins)


## A ship's lantern hanging from p.
func _storm_lamp(p: Vector3) -> void:
	ins.lathe(p + Vector3(0, -0.2, 0), [Vector2(0.17, 0), Vector2(0.15, 0.04), Vector2(0.06, 0.13), Vector2(0.05, 0.19), Vector2(0, 0.2)], 8, "metal_gale")
	ins.lathe(p + Vector3(0, -0.56, 0), [Vector2(0.10, 0), Vector2(0.135, 0.1), Vector2(0.135, 0.24), Vector2(0.10, 0.36)], 8, "lantern")
	ins.lathe(p + Vector3(0, -0.63, 0), [Vector2(0, 0), Vector2(0.14, 0.01), Vector2(0.15, 0.07), Vector2(0, 0.08)], 8, "metal_gale")
	for k in 4:
		var d := Vector3(cos(k * PI * 0.5), 0, sin(k * PI * 0.5)) * 0.15
		ins.tube([p + d + Vector3(0, -0.57, 0), p + d + Vector3(0, -0.18, 0)], [0.012, 0.012], "iron", 4)


## An anchor out of the biggest ship there was: its arms are the arms of the chair.
func _throne(at: Vector3) -> void:
	var b := at + Vector3(0, 0, 0.25)
	var iron := "iron_rust"
	ins.push(Transform3D(Basis(Vector3.RIGHT, deg_to_rad(7.0)), b + Vector3(0, 0.45, 0.55)))
	ins.tube([Vector3(0, -0.1, 0), Vector3(0, 1.5, 0), Vector3(0, 3.6, 0), Vector3(0, 5.2, 0)], [0.34, 0.27, 0.21, 0.19], iron, 8)
	for sx: float in [-1.0, 1.0]:
		var arm := []
		var fat := []
		for k in 8:
			var a := lerpf(0.0, 1.25, k / 7.0)
			arm.append(Vector3(sx * sin(a) * 2.0, 2.05 - cos(a) * 2.05, -0.45 * pow(k / 7.0, 1.4)))
			fat.append(lerpf(0.36, 0.17, k / 7.0))
		ins.tube(arm, fat, iron, 8)
		var tip: Vector3 = arm[-1]
		var d := (tip - (arm[-2] as Vector3)).normalized()
		var in_ := Vector3(-sx * d.y, sx * d.x, 0) * Vector3(1, 1, 1)
		if in_.x * sx > 0.0:
			in_ = -in_
		# the fluke, a broad leaf of iron with its point up
		var base := tip - d * 0.75 + in_ * 0.10
		var mid := base + d * 0.55
		var peak := base + d * 1.55 + in_ * 0.05
		for face: float in [-1.0, 1.0]:
			var nn := in_ * face
			var o := in_ * (0.07 * face)
			ins.tri(base + o, mid + Vector3(0, 0, 0.62) + o * 0.4, peak, iron, [], [nn, nn, nn])
			ins.tri(base + o, mid - Vector3(0, 0, 0.62) + o * 0.4, peak, iron, [], [nn, nn, nn])
	# the stock, oak bound with bronze; the ring through the head, and what it hung from
	ins.tube([Vector3(-2.7, 4.25, 0), Vector3(-1.2, 4.32, 0), Vector3(0, 4.35, 0), Vector3(1.2, 4.32, 0), Vector3(2.7, 4.25, 0)], [0.17, 0.28, 0.33, 0.28, 0.17], "timber", 8)
	for x: float in [-1.9, -0.8, 0.8, 1.9]:
		var r := lerpf(0.33, 0.20, absf(x) / 2.7) + 0.035
		ins.tube([Vector3(x - 0.09, 4.31, 0), Vector3(x + 0.09, 4.31, 0)], [r, r], "metal_gale", 10)
	var ring := []
	for k in 17:
		var a := TAU * k / 16.0
		ring.append(Vector3(cos(a) * 0.72, 5.75 + sin(a) * 0.72, 0.0))
	ins.tube(ring, ring.map(func(_e: Vector3) -> float: return 0.10), iron, 7, true)
	ins.pop()
	var hang := []
	for k in 12:
		var t := k / 11.0
		hang.append(b + Vector3(0.62 + 2.6 * t, 6.0 - 5.75 * pow(t, 0.55) - 0.0, -0.1 - 0.9 * t * t))
	hang.append_array([b + Vector3(3.5, 0.12, -1.4), b + Vector3(2.7, 0.12, -1.75), b + Vector3(2.2, 0.12, -1.3)])
	_links(hang, 0.62, 0.38, 0.07, ins)
	# the seat: three oak planks on a sawn-off bitt, a sea cloak thrown over
	ins.lathe(at + Vector3(0, 0, -0.05), [Vector2(0.62, 0), Vector2(0.62, 0.1), Vector2(0.45, 0.22), Vector2(0.45, 0.62)], 10, "timber")
	for k in 3:
		ins.box(at + Vector3(0, 0.70, -0.55 + k * 0.42), Vector3(2.1 - 0.12 * k, 0.15, 0.40), "timber", Vector3(0, 0.8 * (k - 1), 0), false)
	J.cloth(ins, 6, 9, String(th.banner), 5, Vector2(1.25, 3.0), func(u: float, v: float) -> Vector3:
		var fold := sin(u * 11.0 + v * 2.0) * 0.035
		if v < 0.42:
			return at + Vector3((u - 0.5) * 1.25, 2.6 - 4.2 * v + fold, 0.42 - 0.12 * sin(v / 0.42 * PI) + fold)
		if v < 0.72:
			return at + Vector3((u - 0.5) * 1.3, 0.83 + fold * 0.4, 0.36 - (v - 0.42) / 0.30 * 1.15)
		return at + Vector3((u - 0.5) * (1.3 + 0.3 * (v - 0.72)), 0.82 - (v - 0.72) / 0.28 * 0.72, -0.80 - 0.06 * sin(u * 9.0) - 0.10 * (v - 0.72)))
	tm.add_shape(_box_shape(Vector3(2.2, 1.0, 1.4)), Transform3D(Basis(), at + Vector3(0, 0.4, 0)), "wood")
	tm.add_shape(_box_shape(Vector3(1.0, 6.0, 0.7)), Transform3D(Basis(), at + Vector3(0, 3.0, 0.8)), "metal")


## Left: the crew's tables. Right: where the course was set.
func _tables(sx: float, y: float, z0: float) -> void:
	if sx < 0.0:
		super._tables(sx, y, z0)
		return
	TownFurniture.map_table(ins, Vector3(5.6, y + 0.08, z0 + 6.0), 90.0, 1.35)
	var p := Vector3(5.6, y + 0.08, z0 + 13.0)
	TownFurniture.table(ins, p, 90.0, Vector2(4.6, 1.3))
	for s2: float in [-1.0, 1.0]:
		TownFurniture.bench(ins, p + Vector3(s2 * 1.15, 0, 0), 90.0, 4.0)
	_little_ship(ins, Transform3D(Basis(Vector3.UP, 0.35), p + Vector3(0, 1.17, 0.4)), 1.7, "cloth_oat")      # half finished: she carved it herself
	TownFurniture.candle_ring(ins, p + Vector3(0.1, 0.87, -1.5), 0.24)


# --- The chapel ----------------------------------------------------------------------------------------

func _chapel() -> void:
	_waymarks = true
	await super._chapel()
	_waymarks = false
	var x := -33.5
	var y := U
	var z0 := 17.0
	var z1 := 40.0
	# she who stands in the wind, over the altar
	_later.append(_stand.bind("far_figurehead", Transform3D(Basis().scaled(Vector3.ONE * 2.15), Vector3(x, y + 0.4, z1 - 1.55)), true, NEAR, true))
	# a ship for every crew that came home, all under way toward the altar
	var fleet := [[0.3, 12.2, 4.5, 4.6, "cloth_oat", 38.0], [-2.7, 7.6, 4.9, 2.6, "cloth_slate", 152.0], [2.9, 9.2, 5.3, 2.9, "cloth_rust", 14.0], [-2.6, 16.6, 5.0, 2.7, "cloth_oat", 62.0], [2.6, 17.4, 4.3, 2.1, "cloth_brown", -40.0]]
	_floor_over(Rect2(x - 4.6, z0 + 0.9, 9.2, z1 - z0 - 6.2), y + 0.088, "floor_gale")
	for e: Array in fleet:
		var at := Vector3(x + float(e[0]), y + float(e[2]), z0 + float(e[1]))
		var long: float = e[3]
		_little_ship(ins, Transform3D(Basis(Vector3.UP, deg_to_rad(e[5])) * Basis(Vector3.RIGHT, deg_to_rad(-4.0)), at), long, e[4])
		for s: float in [-0.36, 0.36]:
			var a := at + Vector3(sin(deg_to_rad(e[5])) * s * long, long * 0.04, cos(deg_to_rad(e[5])) * s * long)
			ins.tube([a, Vector3(at.x, y + 9.2 + maxf(0.0, 8.0 - absf(at.x - x) * 1.6) * 0.25, a.z)], [0.012, 0.012], "rope", 4)
		await Pace.rest("windhallow: little ships")
	_coil(Vector3(x - 3.4, y + 0.42, z1 - 3.4), 0.5)


func _floor_over(r: Rect2, y: float, mat: String) -> void:
	ins.box(Vector3(r.get_center().x, y, r.get_center().y), Vector3(r.size.x, 0.01, r.size.y), mat, Vector3.ZERO, false)


# --- The crypt -----------------------------------------------------------------------------------------

func _crypt() -> void:
	await super._crypt()
	ins.box(Vector3(CRYPT.get_center().x, 0.065, CRYPT.get_center().y), Vector3(CRYPT.size.x, 0.02, CRYPT.size.y), "floor_slate", Vector3.ZERO, false)
	# there is no wind down here, and still every ribbon points at the blade
	var goal := Vector3(CRYPT.get_center().x, 1.9, CRYPT.end.y - 2.6)
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			var post := Vector3(CRYPT.get_center().x + sx * 3.0, 2.5, CRYPT.position.y + 2.4 + k * 3.8)
			for j in 2:
				var a := post + Vector3(-sx * 0.42, -0.55 * j, 0.12 * j)
				var d := (goal - a).normalized()
				var long := minf(1.5 + 0.35 * j, a.distance_to(goal) - 1.0)
				J.cloth(ins, 8, 1, ["cloth_oat", "cloth_rust"][(j + k) % 2], 0, Vector2(long, 0.09), func(u: float, v: float) -> Vector3:
					var w := 0.045 * (1.0 - 0.6 * u)
					var roll := u * 5.0 + j + k * 1.3
					return a + d * long * u + Vector3(-sx * sin(roll) * w * (v * 2.0 - 1.0), -cos(roll) * w * (v * 2.0 - 1.0) + 0.06 * sin(u * 8.0 + j * 2.0 + k), 0.05 * sin(u * 6.0 + k)), "")
	_sound_at("res://audio/wonders/breath_out.ogg", goal, -16.0, 0.6, 12.0)


## A captain lies in his own boat, carved whole, moored to the floor.
func _tomb(q: Vector3) -> void:
	_hull(ins, Transform3D(Basis(), q + Vector3(0, 0.98, 0)), 3.7, 1.55, 0.86, {"skin": trim, "lining": dark, "beam": trim, "n": 12, "strakes": 5, "sheer": 0.42, "ribs": 0, "rail": 0.055, "thick": 0.05, "lap": 0.03})
	for i in 10:      # the bed he lies on
		var a := _hull_at(-0.92 + 1.84 * i / 10.0, 0.12, 1.0, 3.7, 1.55, 0.86, 0.42)
		var b := _hull_at(-0.92 + 1.84 * (i + 1) / 10.0, 0.12, 1.0, 3.7, 1.55, 0.86, 0.42)
		var o := q + Vector3(0, 0.86, 0)
		ins.quad(o + Vector3(-a.x, 0, a.z), o + Vector3(a.x, 0, a.z), o + Vector3(b.x, 0, b.z), o + Vector3(-b.x, 0, b.z), dark, [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	for z: float in [-0.95, 0.95]:      # chocks
		ins.box(q + Vector3(0, 0.16, z), Vector3(1.25, 0.34, 0.3), dark, Vector3.ZERO, false)
	_later.append(_stand.bind("far_lord", Transform3D(Basis(), q + Vector3(0, 0.86, 0.08)), false, NEAR))
	_links([q + Vector3(0, 0.75, -1.85), q + Vector3(0.12, 0.10, -2.15), q + Vector3(0.55, 0.06, -2.2)], 0.24, 0.15, 0.028, ins)
	tm.add_shape(_box_shape(Vector3(1.45, 1.1, 3.4)), Transform3D(Basis(), q + Vector3(0, 0.55, 0)), stone)


# --- The lookout ---------------------------------------------------------------------------------------

## The storm bell: rung when something came up out of the cloud. Ring it, and wait.
func _belvedere() -> void:
	super._belvedere()
	var c := BELVEDERE + Vector3(0, U + ROOF, 0)
	var top := c + Vector3(0, 5.6, 0)
	_disc(tm, c + Vector3(0, 0.035, 0), 6.6, "floor_gale", 24)
	tm.box(top + Vector3(0, -0.1, 0), Vector3(3.4, 0.34, 0.4), "timber", Vector3.ZERO, false)
	tm.lathe(c + Vector3(0, 3.35, 0), [Vector2(0.98, 0), Vector2(1.02, 0.06), Vector2(0.92, 0.2), Vector2(0.72, 0.55), Vector2(0.60, 1.05), Vector2(0.54, 1.4), Vector2(0.38, 1.62), Vector2(0.14, 1.7), Vector2(0, 1.7)], 22, "metal_gale")
	tm.lathe(c + Vector3(0, 3.36, 0), [Vector2(0, 1.5), Vector2(0.42, 1.35), Vector2(0.58, 0.6), Vector2(0.84, 0.12), Vector2(0.97, 0.0)], 18, "metal_gale")
	for y: float in [3.62, 4.55]:
		var r := 0.90 if y < 4.0 else 0.62
		tm.lathe(c + Vector3(0, y, 0), [Vector2(r - 0.03, -0.05), Vector2(r + 0.02, -0.03), Vector2(r + 0.02, 0.03), Vector2(r - 0.03, 0.05)], 22, "metal_gale")
	tm.tube([c + Vector3(0, 5.0, 0), c + Vector3(0, 5.45, 0)], [0.10, 0.10], "iron", 6)
	tm.tube([c + Vector3(0, 4.7, 0), c + Vector3(0.05, 3.5, 0), c + Vector3(0.06, 3.22, 0)], [0.05, 0.06, 0.15], "iron", 8)
	var rope := [c + Vector3(0.06, 3.1, 0), c + Vector3(0.08, 2.2, 0.03), c + Vector3(0.16, 1.45, 0.08), c + Vector3(0.10, 1.05, 0.04)]
	tm.tube(rope, [0.022, 0.022, 0.03, 0.055], "rope", 6)
	# the table of winds: a bronze plate on a stone foot, a vane over it that still turns true
	var t := c + Vector3(-2.7, 0, 2.2)
	tm.lathe(t, [Vector2(0.5, 0), Vector2(0.5, 0.15), Vector2(0.28, 0.3), Vector2(0.24, 0.8), Vector2(0.75, 0.98), Vector2(0.78, 1.06), Vector2(0, 1.07)], 16, trim)
	tm.lathe(t, [Vector2(0.70, 1.075), Vector2(0, 1.085)], 24, "metal_gale")
	_solid_round(t, 0.6, 0.0, 1.05)
	for k in 8:
		var a := TAU * k / 8.0
		var d := Vector3(sin(a), 0, cos(a))
		var s := Vector3(d.z, 0, -d.x)
		var long := 0.6 if k % 2 == 0 else 0.4
		fd.tri(t + Vector3(0, 1.10, 0) + s * 0.07, t + Vector3(0, 1.10, 0) - s * 0.07, t + Vector3(0, 1.10, 0) + d * long, "ancient_dark", [], [Vector3.UP, Vector3.UP, Vector3.UP])
	fd.tube([t + Vector3(0, 1.08, 0), t + Vector3(0, 1.5, 0)], [0.02, 0.015], "metal_gale", 6)
	fd.tube([t + Vector3(0, 1.48, 0) - WIND * 0.3, t + Vector3(0, 1.48, 0) + WIND * 0.42], [0.012, 0.012], "metal_gale", 5)
	_feather(fd, t + Vector3(0, 1.48, 0) + WIND * 0.05, WIND, Vector3.UP, 0.5, 0.2, 0.0, "metal_gale")
	tm.lathe(c, [Vector2(0, 6.02), Vector2(5.55, 5.12)], 20, "boards")      # a deck overhead, on ribs
	for k in 8:
		var d := Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0))
		tm.tube([c + d * 5.5 + Vector3(0, 5.06, 0), c + d * 2.6 + Vector3(0, 5.48, 0), c + Vector3(0, 5.92, 0)], [0.13, 0.12, 0.10], "timber", 6)
	_later.append(_hang_bell.bind(c))


func _hang_bell(c: Vector3) -> void:
	var s := SecretSpot.new()
	s.name = "StormBell"
	s.radius = 2.0
	s.position = c + Vector3(0, 1.2, 0)
	var rung := [0.0]
	var near := _player_of(BELL_SOUND, c + Vector3(0, 3.6, 0), 4.0, 0.72, 260.0)
	var far := _player_of(BELL_SOUND, c + Vector3(-30, -40, 420), 6.0, 0.42, 900.0)
	s.text = func() -> String: return "Ring the storm bell" if Time.get_ticks_msec() * 0.001 > rung[0] else ""
	s.action = func() -> void:
		rung[0] = Time.get_ticks_msec() * 0.001 + 9.0
		near.play()
		# from below the cloud, something with a deeper voice always answers
		s.get_tree().create_timer(4.2, false).timeout.connect(func() -> void:
			if is_instance_valid(far):
				far.play())
	root.add_child(s)


func _player_of(path: String, p: Vector3, db: float, pitch: float, reach: float) -> AudioStreamPlayer3D:
	var a := AudioStreamPlayer3D.new()
	a.stream = load(path)
	a.position = p
	a.volume_db = db
	a.pitch_scale = pitch
	a.unit_size = reach * 0.12
	a.max_distance = reach
	a.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	root.add_child(a)
	return a


## A sound that comes and goes by itself, for whoever stands near.
func _sound_at(path: String, p: Vector3, db: float, pitch: float, reach: float) -> void:
	_later.append(func() -> void:
		var a := _player_of(path, p, db, pitch, reach)
		var t := Timer.new()
		t.wait_time = 11.0
		t.autostart = true
		t.timeout.connect(func() -> void:
			t.wait_time = randf_range(9.0, 19.0)
			a.pitch_scale = pitch * randf_range(0.9, 1.1)
			var eye := a.get_viewport().get_camera_3d()
			if eye and eye.global_position.distance_to(a.global_position) < reach:
				a.play())
		a.add_child(t))
