@tool
extends RefCounted
## Five public rooms, each with a shell of its own and one thing to remember it
## by: the Relic Vault (a chained relic behind bars), the Chapel (coloured
## windows, a brass road in the aisle), the Loot Exchange (the great scales),
## the Warden Lodge (the map wall and who is out) and the Bathhouse (clear water
## over a mosaic, steam). TownBuilding puts the trade's furniture in; b is the
## TownBuilding, whose frame everything is in.

const J := preload("res://scripts/outpost/town/joinery.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const Stairs := preload("res://scripts/outpost/town/town_stairs.gd")

const TALL := 3.0           # a chapel window with its round head (the shaders' `tall`)
const STEAM := Vector2(2.4, 1.9)      # a card of steam (bath_steam.gdshader)


# ---------------------------------------------------------------- stonework

## A round arch of cut stones across x, from pier to pier. c: middle of the
## springing line; rise: how far the crown is above it.
static func _arch(tm: TownMesh, c: Vector3, half: float, rise: float, deep: float, thick: float, mat: String, stones: int) -> void:
	var r := J.dice(int(half * 100.0) + stones)
	for k in stones:
		var a0 := PI * k / stones
		var a1 := PI * (k + 1) / stones
		var p0 := Vector3(-cos(a0) * half, sin(a0) * rise, 0)
		var p1 := Vector3(-cos(a1) * half, sin(a1) * rise, 0)
		var along := p1 - p0
		var out := Vector3(-along.y, along.x, 0).normalized()
		var big := thick * (1.18 if k == stones / 2 else 1.0)
		tm.hewn(c + (p0 + p1) * 0.5 + out * thick * 0.5, Vector3(along.length() + thick * 0.16, big, deep + r.randf_range(-0.02, 0.02)), mat, Vector3(0, 0, rad_to_deg(atan2(along.y, along.x))), false)


## A shaft against a wall with a base and a capital. Foot at p.
static func _shaft(tm: TownMesh, p: Vector3, h: float, r: float, mat := "slab_stone") -> void:
	J.stamp(tm, "shaft/%.2f/%.2f/%s" % [h, r, mat], Transform3D(Basis(), p), 0, func(t: TownMesh) -> void:
		J.turned(t, Vector3.ZERO, [Vector2(0, 0), Vector2(r * 1.7, 0), Vector2(r * 1.72, 0.12), Vector2(r * 1.4, 0.17), Vector2(r * 1.5, 0.23), Vector2(r * 1.08, 0.3), Vector2(r * 1.02, h * 0.5), Vector2(r * 0.94, h - 0.46),
			Vector2(r * 1.15, h - 0.44), Vector2(r * 1.15, h - 0.4), Vector2(r * 0.97, h - 0.38), Vector2(r * 1.1, h - 0.24), Vector2(r * 1.6, h - 0.12), Vector2(r * 1.7, h - 0.1), Vector2(r * 1.7, h), Vector2(0, h)], 16, mat))


static func _solid(tm: TownMesh, c: Vector3, size: Vector3, mat: String) -> void:
	var s := BoxShape3D.new()
	s.size = size
	tm.add_shape(s, Transform3D(Basis(), c), mat)


# ---------------------------------------------------------------- the Relic Vault

static func vault(b, room: Rect2) -> void:
	var tm: TownMesh = b.tm
	var y: float = b.FLOOR_TOP
	var hw: float = b.hw - b.T
	var hd: float = b.hd - b.T
	var top: float = b.h1 + 0.02
	# a low stone vault: ribs from pier to pier, clear of the windows
	for z: float in [-hd + 0.3, 0.0, hd - 0.3]:
		for sx: float in [-1.0, 1.0]:
			for k in 4:
				tm.hewn(Vector3(sx * (hw - 0.22), y + 0.32 + k * 0.62, z), Vector3(0.5 if k else 0.64, 0.61, 0.56 if k else 0.68), "stone_dark", Vector3.ZERO, false)
			_solid(tm, Vector3(sx * (hw - 0.22), y + 1.3, z), Vector3(0.5, 2.6, 0.6), "stone_dark")
		_arch(tm, Vector3(0, y + 2.52, z), hw - 0.28, top - y - 2.52 - 0.4, 0.5, 0.36, "stone_dark", 15)
	tm.quad(Vector3(-hw, top - 0.03, -hd), Vector3(hw, top - 0.03, -hd), Vector3(hw, top - 0.03, hd), Vector3(-hw, top - 0.03, hd), "vault_stone", [], [Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN])
	# the back of the room is behind iron
	var gz := -1.32
	for k in 68:
		var x := -hw + 0.12 + k * (hw * 2.0 - 0.24) / 67.0
		if absf(x) < 0.8:
			continue
		tm.box(Vector3(x, y + 1.5, gz), Vector3(0.03, 3.0, 0.03), "iron", Vector3(0, 45, 0), false)
		tm.lathe(Vector3(x, y + 3.0, gz), [Vector2(0.02, 0), Vector2(0.036, 0.05), Vector2(0, 0.2)], 4, "iron")
	for h: float in [0.12, 1.12, 2.2, 2.86]:
		for sx: float in [-1.0, 1.0]:
			tm.box(Vector3(sx * (hw + 0.82) * 0.5, y + h, gz), Vector3(hw - 0.82, 0.055, 0.05), "iron", Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:      # the gate: two leaves, a bar and a lock across them
		tm.hewn(Vector3(sx * 0.9, y + 1.62, gz), Vector3(0.2, 3.24, 0.26), "stone_dark", Vector3.ZERO, false)
		for k in 5:
			tm.box(Vector3(sx * (0.1 + k * 0.155), y + 1.38, gz), Vector3(0.036, 2.62, 0.036), "iron", Vector3(0, 45, 0), false)
		for h: float in [0.12, 1.0, 1.75, 2.62]:
			tm.box(Vector3(sx * 0.41, y + h, gz), Vector3(0.78, 0.07, 0.05), "iron", Vector3.ZERO, false)
	tm.hewn(Vector3(0, y + 3.06, gz), Vector3(2.04, 0.34, 0.3), "stone_dark", Vector3.ZERO, false)
	J.beam(tm, Vector3(-0.98, y + 1.38, gz + 0.09), Vector3(0.98, y + 1.38, gz + 0.09), 0.12, 0.09, "wood_dark", 31)
	tm.lathe(Vector3(0, y + 1.08, gz + 0.1), [Vector2(0, 0), Vector2(0.11, 0.01), Vector2(0.13, 0.07), Vector2(0.13, 0.17), Vector2(0.1, 0.2), Vector2(0, 0.2)], 14, "brass")
	TownFurniture._hoop(tm, Vector3(0, y + 1.31, gz + 0.1), 0.085, 0.018, true)
	_solid(tm, Vector3(0, y + 1.6, gz), Vector3(hw * 2.0, 3.2, 0.12), "iron")
	# what it is all for: a shard taller than a man, held down by four chains
	var rp := Vector3(0, y, -hd + 1.62)
	for k in 3:
		tm.lathe(rp + Vector3(0, k * 0.17, 0), [Vector2(1.02 - k * 0.22, 0), Vector2(1.0 - k * 0.22, 0.17), Vector2(0, 0.17)], 8, "stone_dark", Vector3.ZERO, false, 1.0, PI / 8)
	var heart := rp + Vector3(0, 2.02, 0)
	tm.lathe(heart, [Vector2(0, -1.02), Vector2(0.3, -0.42), Vector2(0.4, 0.12), Vector2(0.27, 0.62), Vector2(0, 1.05)], 6, "gem_lit_violet", Vector3.ZERO, false, 1.0, 0.3)
	for h: float in [-0.36, 0.4]:
		var wide := 0.35 if h < 0.0 else 0.37
		tm.lathe(heart + Vector3(0, h, 0), [Vector2(wide, -0.05), Vector2(wide + 0.045, -0.04), Vector2(wide + 0.045, 0.04), Vector2(wide, 0.05)], 6, "iron", Vector3.ZERO, false, 1.0, 0.3)
	for sx: float in [-1.0, 1.0]:
		_chain(tm, heart + Vector3(sx * 0.4, 0.42, 0), Vector3(sx * (hw - 0.45), y + 3.5, -hd + 0.5), 0.55)
		_chain(tm, heart + Vector3(sx * 0.38, -0.36, 0.1), rp + Vector3(sx * 1.5, 0.05, 0.5), 0.12)
		tm.lathe(rp + Vector3(sx * 1.5, 0, 0.5), [Vector2(0.14, 0), Vector2(0.13, 0.05), Vector2(0.05, 0.08), Vector2(0, 0.08)], 10, "iron")
	for k in 8:      # wards let into the step round it
		var a := TAU * k / 8.0 + PI / 8
		tm.push_at(rp + Vector3(cos(a) * 0.68, 0.352, sin(a) * 0.68), -rad_to_deg(a))
		tm.box(Vector3.ZERO, Vector3(0.05, 0.012, 0.2), "relic", Vector3.ZERO, false)
		tm.pop()
	b.lights.append([heart + Vector3(0, 0.1, 0.9), Color(0.78, 0.72, 0.95), 1.5, 7.0])
	# lamps on the front piers for whoever keeps the book
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(sx * (hw - 0.62), y + 2.7, 0)
		tm.tube([at + Vector3(sx * 0.2, 0.1, 0), at + Vector3(0, 0.12, 0), at], [0.02, 0.018, 0.012], "iron", 6)
		TownFurniture.lantern(tm, at, "lantern", 0.9)
	b.lights.append([Vector3(room.get_center().x, y + 2.1, room.end.y - 1.7), Color(1.0, 0.64, 0.32), 1.9, 6.0])


## Big links, sagging between a and b.
static func _chain(tm: TownMesh, a: Vector3, b: Vector3, sag: float) -> void:
	var n := maxi(int(a.distance_to(b) / 0.13), 4)
	var last := a
	for k in range(1, n + 1):
		var t := float(k) / n
		var p := a.lerp(b, t) - Vector3(0, sag * 4.0 * t * (1.0 - t), 0)
		var dir := (p - last).normalized()
		var side := dir.cross(Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT).normalized()
		if k % 2:
			side = side.cross(dir)
		var c := (p + last) * 0.5
		var h := last.distance_to(p) * 0.62
		for s: float in [-1.0, 1.0]:
			tm.tube([c - dir * h, c - dir * h * 0.5 + side * s * 0.036, c + dir * h * 0.5 + side * s * 0.036, c + dir * h], [0.013, 0.013, 0.013, 0.013], "iron", 4)
		last = p


# ---------------------------------------------------------------- the Chapel

static func chapel(b, room: Rect2) -> void:
	var tm: TownMesh = b.tm
	var y: float = b.FLOOR_TOP
	var hw: float = b.hw - b.T
	var hd: float = b.hd - b.T
	var ap := Vector3(room.get_center().x, y, room.position.y + 1.0)
	# shafts between the windows, carrying the roof beams
	for sx: float in [-1.0, 1.0]:
		for z: float in [-hd + 0.2, -3.25, 0.0, 3.25, hd - 0.2]:
			_shaft(tm, Vector3(sx * (hw - 0.1), y, z), b.h1 - y - 0.25, 0.15)
			tm.hewn(Vector3(sx * (hw - 0.14), b.h1 - 0.12, z), Vector3(0.5, 0.25, 0.46), "slab_stone", Vector3.ZERO, false)
	# the aisle: pale slabs with a brass road let into them, home at the altar
	var z0 := ap.z + 1.12
	var z1 := hd - 0.5
	var n := roundi((z1 - z0) / 0.72)
	var step := (z1 - z0) / n
	var r := J.dice(77)
	for k in n:
		tm.box(Vector3(ap.x + r.randf_range(-0.012, 0.012), y + 0.006, z0 + (k + 0.5) * step), Vector3(1.24, 0.03, step - 0.018), "slab_stone", Vector3(0, r.randf_range(-0.5, 0.5), 0), false)
	var road := func(t: float) -> Vector3:
		return Vector3(ap.x + 0.3 * sin(t * 11.0) * (1.0 - t) + 0.08 * sin(t * 29.0) * (1.0 - t), y + 0.0235, lerpf(z1 - 0.1, z0 + 0.05, t))
	var up := [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]
	for k in 90:
		var a: Vector3 = road.call(k / 90.0)
		var c: Vector3 = road.call((k + 1) / 90.0)
		var s0 := Vector3(0.036, 0, 0)
		tm.quad(a - s0, a + s0, c + s0, c - s0, "brass", [], up)
	for k in 9:      # a star wherever somebody turned back for a friend
		var c: Vector3 = road.call((k + 0.5) / 9.0) + Vector3((0.3 if k % 2 else -0.3), 0.0005, 0)
		for q in 4:
			var a := TAU * q / 4.0
			var long := Vector3(cos(a), 0, sin(a)) * 0.085
			var wide := Vector3(-sin(a), 0, cos(a)) * 0.022
			tm.tri(c - wide, c + long, c + wide, "brass", [], [Vector3.UP, Vector3.UP, Vector3.UP])
	# a step under the altar
	for k in 5:
		tm.hewn(Vector3(ap.x - 1.52 + k * 0.76, y + 0.05, ap.z + 0.78), Vector3(0.75, 0.12, 0.42), "slab_stone", Vector3.ZERO, false)
	# the ring the light hangs in
	var c := ap + Vector3(0, 2.12, -0.42)
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		tm.hewn(c + Vector3(cos(a), sin(a), 0) * 0.74, Vector3(0.3, 0.2, 0.2), "slab_stone", Vector3(0, 0, rad_to_deg(a) + 90.0), false)
		if k % 2 == 0:
			var out := Vector3(cos(a), sin(a), 0)
			tm.tube([c + out * 0.84, c + out * 1.06], [0.022, 0.004], "brass", 6)
	for sx: float in [-1.0, 1.0]:
		tm.hewn(ap + Vector3(sx * 0.62, 1.32, -0.42), Vector3(0.24, 0.72, 0.26), "slab_stone", Vector3.ZERO, false)
	# the round window over it
	var rp := Vector3(ap.x, y + 4.28, -hd)
	var ring := 36
	for k in ring:
		var a0 := TAU * k / ring
		var a1 := TAU * (k + 1) / ring
		var q0 := Vector2(cos(a0), sin(a0)) * 1.2
		var q1 := Vector2(cos(a1), sin(a1)) * 1.2
		var o := rp + Vector3(0, 0, 0.03)
		tm.tri(o, o + Vector3(q0.x, q0.y, 0), o + Vector3(q1.x, q1.y, 0), "stained_glass", [Vector2(200, 0), q0 + Vector2(200, 0), q1 + Vector2(200, 0)], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
	for k in 18:
		var a := TAU * (k + 0.5) / 18.0
		tm.hewn(rp + Vector3(cos(a) * 1.29, sin(a) * 1.29, 0.06), Vector3(0.45, 0.2, 0.2), "slab_stone", Vector3(0, 0, rad_to_deg(a) + 90.0), false)
	# candles lit for the ones still out, tier over tier on both sides
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(ap.x + sx * (hw - 1.05), y, -hd + 0.75)
		for s in 3:
			var h := 0.62 + s * 0.24
			var z := at.z + 0.26 - s * 0.24
			J.plank(tm, Vector3(at.x, h, z), Vector3(1.05, 0.045, 0.2), "wood_dark", 50 + s + int(sx))
			for e: float in [-0.48, 0.48]:
				tm.tube([Vector3(at.x + e, y, z), Vector3(at.x + e, h, z)], [0.016, 0.016], "iron", 6)
			for k in 6:
				if r.randf() < 0.88:
					W.candle(tm, Vector3(at.x - 0.42 + k * 0.168 + r.randf_range(-0.02, 0.02), h + 0.022, z + r.randf_range(-0.03, 0.03)), r.randf_range(0.07, 0.24), false)
		b.lights.append([at + Vector3(-sx * 0.3, 1.5, 0.6), Color(1.0, 0.6, 0.27), 1.7, 6.0])
	# two wheels of candles over the pews
	for z: float in [-1.6, 2.6]:
		TownFurniture.candle_ring(tm, Vector3(ap.x, y + 3.3, z), 0.6)
		tm.tube([Vector3(ap.x, y + 3.85, z), Vector3(ap.x, b.h1 + 0.1, z)], [0.012, 0.012], "iron", 5)
		b.lights.append([Vector3(ap.x, y + 2.5, z), Color(1.0, 0.58, 0.25), 1.7, 5.5])
	for k in 3:      # and a stand by every other pew
		for sx: float in [-1.0, 1.0]:
			W.candle_stand(tm, Vector3(ap.x + sx * (hw - 0.42), y, -1.6 + k * 2.6), 1.15)


## One tall window from the inside, in the window's frame (+Z into the room).
static func chapel_window(b, ww: float, wh: float, n: int, floor_at: float) -> void:
	var tm: TownMesh = b.tm
	var half := ww * 0.5
	var spring := wh * 0.5
	var foot := -wh * 0.5
	var u0 := n * 10.0
	var out := [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK]
	tm.quad(Vector3(-half, foot, 0.02), Vector3(half, foot, 0.02), Vector3(half, spring, 0.02), Vector3(-half, spring, 0.02), "stained_glass", [Vector2(u0 - half, 0), Vector2(u0 + half, 0), Vector2(u0 + half, wh), Vector2(u0 - half, wh)], out)
	for k in 12:
		var a0 := PI * k / 12.0
		var a1 := PI * (k + 1) / 12.0
		var q0 := Vector2(cos(a0), sin(a0)) * half
		var q1 := Vector2(cos(a1), sin(a1)) * half
		tm.tri(Vector3(0, spring, 0.02), Vector3(q0.x, spring + q0.y, 0.02), Vector3(q1.x, spring + q1.y, 0.02), "stained_glass", [Vector2(u0, wh), Vector2(u0 + q0.x, wh + q0.y), Vector2(u0 + q1.x, wh + q1.y)], [Vector3.BACK, Vector3.BACK, Vector3.BACK])
	J.stamp(tm, "chapel_window/%.2f" % wh, Transform3D.IDENTITY, n, func(t: TownMesh) -> void:
		for sx: float in [-1.0, 1.0]:
			for k in 5:
				t.hewn(Vector3(sx * (half + 0.11), foot + (k + 0.5) * wh / 5.0, 0.05), Vector3(0.24 + 0.08 * (k % 2), wh / 5.0 - 0.01, 0.2), "slab_stone", Vector3.ZERO, false)
		for k in 9:
			var a := PI * (k + 0.5) / 9.0
			t.hewn(Vector3(cos(a) * (half + 0.12), spring + sin(a) * (half + 0.12), 0.05), Vector3((half + 0.2) * PI / 9.0, 0.26, 0.2), "slab_stone", Vector3(0, 0, rad_to_deg(a) + 90.0), false)
		t.hewn(Vector3(0, foot - 0.08, 0.12), Vector3(ww + 0.6, 0.16, 0.36), "slab_stone", Vector3.ZERO, false))
	if n % 2 == 0:
		W.candle(tm, Vector3(0.18, foot, 0.17), 0.16)
	# and what the sun makes of it on the floor
	if n < 8:
		var fy := floor_at + 0.012
		tm.quad(Vector3(-0.55, fy, 0.5), Vector3(0.4, fy, 0.5), Vector3(1.0, fy, 3.3), Vector3(0.05, fy, 3.3), "stained_light", [Vector2(u0 - half, 0), Vector2(u0 + half, 0), Vector2(u0 + half, TALL), Vector2(u0 - half, TALL)], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])


# ---------------------------------------------------------------- the Loot Exchange

static func exchange(b, room: Rect2) -> void:
	var tm: TownMesh = b.tm
	var y: float = b.FLOOR_TOP
	var hw: float = b.hw - b.T
	var hd: float = b.hd - b.T
	var r := J.dice(311)
	var beam_y: float = b.h1 - 1.0
	# four timber frames: posts, tie beams, knees
	for k in 4:
		var x: float = [-5.1, -1.7, 1.7, 5.1][k]
		J.beam(tm, Vector3(x, beam_y, -hd), Vector3(x, beam_y, hd), 0.24, 0.3, "wood_dark", 210 + k, {"arris": 0.03, "rough": 0.014})
		for sz: float in [-1.0, 1.0]:
			J.beam(tm, Vector3(x, y, sz * (hd - 0.13)), Vector3(x, beam_y, sz * (hd - 0.13)), 0.26, 0.24, "wood_dark", 220 + k * 2 + int(sz), {"arris": 0.03, "rough": 0.012})
			J.beam(tm, Vector3(x, beam_y - 1.1, sz * (hd - 0.2)), Vector3(x, beam_y - 0.1, sz * (hd - 1.2)), 0.16, 0.18, "wood_dark", 230 + k * 2 + int(sz), {"bow": Vector3(0, 0.1, sz * 0.1)})
	_great_scales(b, Vector3(0, beam_y, 0.35), r)
	# trophies on the tie beams, out over the counter
	for k in 4:
		var x: float = [-5.1, -1.7, 1.7, 5.1][k]
		var at := Vector3(x, beam_y - 0.02, 1.6)
		if k % 3 == 0:
			W.pelt(tm, Vector3(x, beam_y - 0.95, 2.9), 0, ["fur", "fur_dark"][k % 2], 1.7, r)
			tm.tube([Vector3(x, beam_y - 0.1, 2.9), Vector3(x, beam_y - 0.45, 2.92)], [0.01, 0.01], "rope", 5)
		_net(tm, at, 0.42 + 0.05 * (k % 2), r)
		tm.push_at(Vector3(x, beam_y - 0.24, -hd + 1.5), 0)
		tm.push(Transform3D(Basis.from_scale(Vector3.ONE * 2.3), Vector3.ZERO))
		if k % 2:
			W.antlers(tm, Vector3.ZERO, 0)
		else:
			W.skull(tm, Vector3(0, -0.08, 0.02), 0, 1.4)
		tm.pop()
		tm.pop()
	# pigeonholes along the back wall over the chests: what was bought today
	var cols := 13
	var cw := 0.86
	var x0 := -cols * cw * 0.5
	var fy := y + 0.98
	for k in 4:
		J.plank(tm, Vector3(0, fy + k * 0.4, -hd + 0.17), Vector3(cols * cw + 0.08, 0.035, 0.32), "wood", 240 + k)
	for k in cols + 1:
		J.plank(tm, Vector3(x0 + k * cw, fy + 0.6, -hd + 0.17), Vector3(0.035, 1.2, 0.32), "wood_dark", 250 + k)
	tm.box(Vector3(0, fy + 0.6, -hd + 0.03), Vector3(cols * cw, 1.2, 0.02), "wood_dark", Vector3.ZERO, false)
	for c in cols:
		for q in 3:
			_fill(tm, Vector3(x0 + (c + 0.5) * cw, fy + q * 0.4 + 0.018, -hd + 0.18), r)
	# today's prices, chalked on slate and hung over the counter
	for sx: float in [-1.0, 1.0]:
		_prices(tm, Vector3(sx * 3.4, y + 2.62, room.position.y + 2.05), int(sx) + 1, beam_y)
	# goods waiting to be weighed, down both ends
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(sx * (hw - 0.75), y, 0.4)
		TownFurniture.crate(tm, at, 0.9, 6 * sx)
		TownFurniture.crate(tm, at + Vector3(-sx * 0.05, 0.9, 0.05), 0.62, -14 * sx)
		TownFurniture.crate(tm, at + Vector3(0.05, 0, 1.05), 0.75, -8)
		TownFurniture.barrel(tm, at + Vector3(0, 0, -1.0))
		W.sack(tm, at + Vector3(-sx * 0.85, 0, 0.1), 40, "sackcloth", 1.15)
		W.sack(tm, at + Vector3(-sx * 0.7, 0, 0.75), 200, "sackcloth", 1.0)
		W.rough_ore(tm, at + Vector3(0, 0.75, 1.05), r, "gem_violet" if sx > 0 else "gem_blue")
	# the floor: a long rug to the counter, a rope to queue along, hauls set down on the way in
	TownFurniture.rug(tm, Vector3(0, y, -1.35), Vector2(6.2, 1.7), "rug_red")
	for sx: float in [-1.0, 1.0]:
		var posts := [Vector3(sx * 3.35, y, -1.9), Vector3(sx * 3.35, y, -0.75), Vector3(sx * 3.35, y, 0.4)]
		for p: Vector3 in posts:
			J.turned(tm, p, [Vector2(0, 0), Vector2(0.15, 0), Vector2(0.155, 0.04), Vector2(0.06, 0.08), Vector2(0.035, 0.14), Vector2(0.045, 0.5), Vector2(0.033, 0.86), Vector2(0.055, 0.9), Vector2(0.06, 0.95), Vector2(0.03, 0.99), Vector2(0, 1.0)], 12, "wood_dark")
		for k in 2:
			var line := []
			for q in 9:
				var t := q / 8.0
				line.append(posts[k].lerp(posts[k + 1], t) + Vector3(0, 0.88 - 0.9 * t * (1.0 - t), 0))
			tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.02), "rope", 6)
		_solid(tm, Vector3(sx * 3.35, y + 0.5, -0.75), Vector3(0.12, 1.0, 2.4), "wood")
		var at := Vector3(sx * 4.95, y, 0.2)
		J.plank(tm, at + Vector3(0, 0.05, 0), Vector3(1.7, 0.1, 1.25), "wood", 280 + int(sx))
		TownFurniture.crate(tm, at + Vector3(-0.38, 0.1, -0.12), 0.8, 8 * sx)
		TownFurniture.crate(tm, at + Vector3(0.45, 0.1, 0.12), 0.62, -11)
		if sx > 0.0:
			W.skull(tm, at + Vector3(-0.38, 0.92, -0.1), 160, 3.0)
			W.sack(tm, at + Vector3(0.45, 0.73, 0.1), 60, "sackcloth", 0.8)
		else:
			W.pelt_pile(tm, at + Vector3(-0.38, 0.92, -0.1), r, 5)
			W.strongbox(tm, at + Vector3(0.45, 0.74, 0.1), 14, 1.1)
		W.rope_coil(tm, at + Vector3(0.15, 0.1, 0.5), 0.16, 3)
	b.lights.append([Vector3(0, 2.6, 0.6), Color(1.0, 0.7, 0.4), 1.2, 6.5])


## A net of loot hanging from a beam: rope over sacks, hides and bones.
static func _net(tm: TownMesh, hook: Vector3, r: float, dice: RandomNumberGenerator) -> void:
	var c := hook - Vector3(0, 0.75 + r, 0)
	J.stamp(tm, "loot_net", Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3.ONE * r), c), 0, func(t: TownMesh) -> void:
		var at := func(a: float, h: float) -> Vector3:      # a pear: full below, drawn together above
			var w := sin(acos(clampf(h, -1.0, 1.0))) if h < 0.2 else lerpf(0.98, 0.05, smoothstep(0.2, 1.7, h))
			return Vector3(cos(a) * w, h * (0.9 if h < 0.0 else 1.0), sin(a) * w)
		for s: float in [-1.0, 1.0]:
			for k in 9:
				var pts := []
				for q in 12:
					var h := lerpf(-0.96, 1.7, q / 11.0)
					pts.append(at.call(TAU * k / 9.0 + s * q * 0.21, h) * 1.02)
				t.tube(pts, pts.map(func(_p: Vector3) -> float: return 0.02), "rope", 4)
		t.tube([Vector3(0, 1.65, 0), Vector3(0, 1.9, 0), Vector3(0, 2.85, 0)], [0.06, 0.035, 0.03], "rope", 6)
		for e: Array in [["sackcloth", Vector3(0.25, -0.35, 0.2), Vector3(0.62, 0.5, 0.6)], ["fur", Vector3(-0.35, -0.3, -0.1), Vector3(0.55, 0.52, 0.68)], ["fur_dark", Vector3(0.1, 0.2, -0.35), Vector3(0.6, 0.42, 0.5)], ["leather", Vector3(0.0, 0.42, 0.25), Vector3(0.5, 0.36, 0.45)]]:
			t.blob(e[1], e[2], e[0], 12, 7)
		for k in 4:
			var a := TAU * k / 4.0 + 0.5
			t.tube([Vector3(cos(a) * 0.3, 0.3, sin(a) * 0.3), Vector3(cos(a) * 0.62, 0.85, sin(a) * 0.62), Vector3(cos(a + 0.3) * 0.66, 1.25, sin(a + 0.3) * 0.66)], [0.075, 0.055, 0.01], "bone", 7))


## Whatever fits in a pigeonhole 0.82 x 0.36. p: the middle of its floor.
static func _fill(tm: TownMesh, p: Vector3, r: RandomNumberGenerator) -> void:
	match r.randi() % 9:
		0: W.book_stack(tm, p + Vector3(r.randf_range(-0.2, 0.2), 0, 0), r, 3)
		1:
			for k in 5:
				W.scroll(tm, p + Vector3(-0.2 + (k % 3) * 0.13, 0.04 + (k / 3) * 0.075, 0), 90, 0.27)
		2:
			for k in 3:
				W.jar(tm, p + Vector3(-0.25 + k * 0.25, 0, 0), ["clay", "glass_green", "stone_warm"][k], 0.75)
		3: W.skull(tm, p + Vector3(0.1, 0, 0), r.randf_range(-25, 25), 1.4)
		4: W.folded_cloth(tm, p, 0, r, 3)
		5: W.helmet(tm, p + Vector3(-0.12, 0, 0), r.randf_range(-20, 20), "iron")
		6:
			W.coin_pouch(tm, p + Vector3(-0.2, 0, 0))
			W.coin_pouch(tm, p + Vector3(0.05, 0, 0.02), "cloth_red")
			W.gems(tm, p + Vector3(0.28, 0, 0), r, 4)
		7:
			for k in 3:
				W.bottle(tm, p + Vector3(-0.2 + k * 0.16, 0, 0), ["glass_amber", "glass_dark", "glass_green"][k], 0.9)
		_: pass      # sold


## The hall's own scales, hung from the roof, with a haul in one pan and iron
## weights in the other. hook: where the beam it hangs from runs, over the middle.
static func _great_scales(b, hook: Vector3, r: RandomNumberGenerator) -> void:
	var tm: TownMesh = b.tm
	var y: float = b.FLOOR_TOP
	J.beam(tm, Vector3(-1.7, hook.y, hook.z), Vector3(1.7, hook.y, hook.z), 0.24, 0.28, "wood_dark", 260, {"arris": 0.03})
	var c := hook - Vector3(0, 0.95, 0)
	_chain(tm, hook - Vector3(0, 0.12, 0), c + Vector3(0, 0.3, 0), 0.0)
	var tilt := 0.07
	var pts := []
	var rad := []
	for k in 13:      # an iron beam, thick in the middle, its ends curled up
		var t := k / 6.0 - 1.0
		pts.append(c + Vector3(t * 1.72, t * tilt * 1.72 + 0.1 * pow(absf(t), 6.0), 0))
		rad.append(lerpf(0.065, 0.028, absf(t)))
	tm.tube(pts, rad, "iron", 10)
	tm.push_at(c, 0, Vector3(90, 0, 0))
	tm.lathe(Vector3(0, -0.07, 0), [Vector2(0, 0), Vector2(0.17, 0), Vector2(0.19, 0.03), Vector2(0.19, 0.11), Vector2(0.17, 0.14), Vector2(0, 0.14)], 20, "brass")
	tm.pop()
	tm.tube([c + Vector3(0, 0.1, 0.02), c + Vector3(0.02, 0.62, 0.02)], [0.02, 0.004], "brass", 6)      # the tongue
	TownFurniture._hoop(tm, c + Vector3(0, 0.22, 0), 0.1, 0.022, true)
	for sx: float in [-1.0, 1.0]:
		var top := c + Vector3(sx * 1.66, sx * tilt * 1.66 + 0.04, 0)
		var pan := Vector3(top.x, y + 0.62 + sx * 0.12, top.z)
		for k in 4:
			var a := TAU * k / 4.0 + PI / 4
			_chain(tm, top, pan + Vector3(cos(a) * 0.58, 0.13, sin(a) * 0.58), 0.0)
		tm.lathe(pan, [Vector2(0, -0.035), Vector2(0.3, -0.02), Vector2(0.54, 0.045), Vector2(0.65, 0.15), Vector2(0.63, 0.15), Vector2(0.52, 0.07), Vector2(0.3, 0.015), Vector2(0, 0)], 28, "brass")
		var s := CylinderShape3D.new()
		s.radius = 0.6
		s.height = 1.3
		tm.add_shape(s, Transform3D(Basis(), Vector3(top.x, y + 0.65, top.z)), "brass")
		if sx < 0.0:
			TownFurniture.chest(tm, pan + Vector3(-0.06, 0.03, -0.1), 24, true)
			W.coin_heap(tm, pan + Vector3(0.24, 0.05, 0.32), 0.2, r)
			W.sword(tm, pan + Vector3(-0.3, 0.12, 0.36), 0, Vector3(0, 0, -82), 0.8, "gold")
		else:
			for w: Array in [[-0.2, -0.14, 0.19], [0.22, -0.1, 0.16], [0.02, 0.25, 0.21], [-0.28, 0.22, 0.12]]:
				tm.lathe(pan + Vector3(w[0], 0.03, w[1]), [Vector2(0, 0), Vector2(w[2], 0), Vector2(w[2] * 1.04, 0.03), Vector2(w[2] * 0.9, w[2] * 1.5), Vector2(w[2] * 0.45, w[2] * 1.75), Vector2(w[2] * 0.24, w[2] * 1.85), Vector2(w[2] * 0.24, w[2] * 2.0), Vector2(w[2] * 0.4, w[2] * 2.1), Vector2(w[2] * 0.4, w[2] * 2.25), Vector2(0, w[2] * 2.3)], 16, "iron")


## A slate in one worn frame, chalked with what is wanted and what is paid:
## a drawing and strokes, for those who cannot read. p: its middle, facing +Z.
static func _prices(tm: TownMesh, p: Vector3, n: int, beam_y: float) -> void:
	for sx: float in [-0.7, 0.7]:
		tm.tube([p + Vector3(sx, 0.48, 0), p + Vector3(sx, beam_y - p.y, -0.02)], [0.012, 0.012], "rope", 5)
	J.plank(tm, p, Vector3(1.8, 1.02, 0.06), "wood_dark", 270 + n, {"arris": 0.02, "rough": 0.01})
	tm.box(p + Vector3(0, 0, 0.032), Vector3(1.6, 0.84, 0.01), "coal", Vector3.ZERO, false)
	var r := J.dice(40 + n)
	tm.push_at(p + Vector3(0, 0, 0.042))
	var chalk := func(pts: Array) -> void:
		for k in pts.size() - 1:
			var a := Vector3(pts[k].x, pts[k].y, 0)
			var c := Vector3(pts[k + 1].x, pts[k + 1].y, 0)
			var side := (c - a).normalized().cross(Vector3.BACK) * 0.0075
			tm.quad(a - side, a + side, c + side, c - side, "flour", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	for row in 4:
		var o := Vector2(-0.62, 0.3 - row * 0.2)
		var form := []
		match (row + n) % 5:
			0: form = [[Vector2(-0.05, 0.06), Vector2(0.05, 0.06), Vector2(0.03, -0.02), Vector2(0.0, -0.08), Vector2(-0.03, -0.02), Vector2(-0.05, 0.06)]]      # a fang
			1: form = [[Vector2(-0.07, 0.02), Vector2(-0.03, 0.06), Vector2(0.03, 0.06), Vector2(0.07, 0.02), Vector2(0, -0.07), Vector2(-0.07, 0.02), Vector2(0.07, 0.02)]]      # a gem
			2: form = [[Vector2(-0.09, 0.06), Vector2(-0.04, 0.035), Vector2(0.04, 0.035), Vector2(0.09, 0.06), Vector2(0.055, 0.0), Vector2(0.09, -0.065), Vector2(0.03, -0.04), Vector2(-0.03, -0.04), Vector2(-0.09, -0.065), Vector2(-0.055, 0.0), Vector2(-0.09, 0.06)]]      # a hide
			3: form = [[Vector2(-0.05, -0.06), Vector2(0.07, 0.07)], [Vector2(-0.065, -0.01), Vector2(0.0, -0.06)]]      # a blade
			4: form = [[Vector2(-0.06, 0.05), Vector2(-0.06, -0.01), Vector2(0, -0.08), Vector2(0.06, -0.01), Vector2(0.06, 0.05), Vector2(-0.06, 0.05)], [Vector2(0, 0.05), Vector2(0, -0.08)]]      # a shield
		for stroke: Array in form:
			chalk.call(stroke.map(func(q: Vector2) -> Vector2: return o + q))
		chalk.call([o + Vector2(0.17, 0.02), o + Vector2(0.27, 0.0), o + Vector2(0.24, 0.025)])
		var count := r.randi_range(3, 14)
		for k in count:      # fives, struck through
			var x := 0.36 + k * 0.045 + (k / 5) * 0.03
			if k % 5 == 4:
				chalk.call([o + Vector2(x - 0.2, -0.04), o + Vector2(x - 0.01, 0.05)])
			else:
				chalk.call([o + Vector2(x, -0.055 + r.randf_range(-0.01, 0.01)), o + Vector2(x + r.randf_range(-0.01, 0.01), 0.055)])
	tm.pop()


# ---------------------------------------------------------------- the Warden Lodge

static func warden(b, _room: Rect2) -> void:
	var tm: TownMesh = b.tm
	var y: float = b.FLOOR_TOP
	var hw: float = b.hw - b.T
	var hd: float = b.hd - b.T
	if b.flights.is_empty():
		_land_map(tm, Vector3(0, y + 2.1, -hd + 0.03))
		_north_map(tm, Vector3(0.1, y + 3.24, -hd + 0.05))
	else:      # on the boards under the stair, where it is tall enough
		var tall := Stairs.tall_end(b, 2.2)
		var s := 0.74
		var x := clampf(tall.y - 1.2 if b.flights[0].side < 0.0 else tall.x + 1.2, -hw + 1.2, hw - 1.2)
		x = clampf(x, b._stair_rect().x0 + 1.08, b._stair_rect().x1 - 1.08)
		tm.push(Transform3D(Basis.from_scale(Vector3(s, s, 1.0)), Vector3(x, y + 1.3, float(b._stair_rect().z1) + 0.03)))
		_land_map(tm, Vector3.ZERO)
		_north_map(tm, Vector3(0.1 * float(b.flights[0].side) * -1.0, 1.16, 0.02))
		tm.pop()
	_gate_board(b, Vector3(-hw + 0.03, y + 1.72, -0.18))
	# the wardens' cloaks, boots beneath, on a rail left of the door
	var at := Vector3(-2.55, y + 1.78, hd - 0.03)
	tm.tall.append(tm.xf * Vector3(-2.25, y + 1.9, hd))
	tm.push_at(at, 180)
	J.plank(tm, Vector3(0, 0, 0.02), Vector3(2.9, 0.16, 0.05), "wood_dark", 301, {"arris": 0.014})
	J.plank(tm, Vector3(0, 0.36, 0.14), Vector3(2.9, 0.04, 0.28), "wood", 302)
	for k in 5:
		W.cloak_on_peg(tm, Vector3(-1.12 + k * 0.56, -0.01, 0.03), 0, "cloth_green")
		if k != 2:
			W.boots(tm, Vector3(-1.12 + k * 0.56, -1.78, 0.26), 0)
	for k in 3:
		W.hat_on_peg(tm, Vector3(-0.9 + k * 0.8, 0.46, 0.14), 0, "leather")
	tm.pop()
	# spears and shields under the windows at the back
	for sx: float in [-1.0, 1.0]:
		if sx > 0.0 or not b.flights.is_empty():      # (upstairs there is a barrel of them)
			continue
		var c := Vector3(sx * 2.75, y, -hd + 0.2)
		for h: float in [0.42, 1.18]:
			J.plank(tm, c + Vector3(0, h, 0), Vector3(1.9, 0.09, 0.12), "wood_dark", 310 + int(h * 10.0))
		for e: float in [-0.92, 0.92]:
			J.beam(tm, c + Vector3(e, 0, 0), c + Vector3(e, 1.3, 0), 0.1, 0.1, "wood_dark", 312 + int(e * 2.0))
		for k in 7:
			var x := -0.75 + k * 0.25
			var foot := c + Vector3(x, 0.02, 0.3)
			var tip := c + Vector3(x + 0.03 * sin(k * 2.0), 2.1 + 0.12 * sin(k * 3.1), 0.02)
			tm.tube([foot, foot.lerp(tip, 0.5) + Vector3(0.006, 0, 0), tip], [0.017, 0.019, 0.015], "wood", 7)
			tm.push(W._along(tip, (tip - foot).normalized()))
			W._spearhead(tm, k % 3)
			tm.pop()
			tm.tube([foot.lerp(tip, 0.93), foot.lerp(tip, 0.985)], [0.024, 0.022], "leather_dark", 7)
		for k in 2:
			W.round_shield(tm, c + Vector3(-0.42 + k * 0.84, 0.42, 0.36), 0, ["boards_grey", "boards_blue"][k], 0.36, -12)


## The land beyond on a whole hide: eight countries, the Wall along its foot
## with sixteen gates, and red thread to wherever somebody has got to.
static func _land_map(tm: TownMesh, p: Vector3) -> void:
	tm.push_at(p)
	var w := 1.36
	var h := 0.86
	var out4 := [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK]
	var hide := func(u: float, v: float) -> Vector3:
		var q := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0)
		var rag := 1.0 + 0.018 * sin(q.x * 11.0 + q.y * 5.0) + 0.012 * sin(q.y * 17.0)
		var corner := maxf(absf(q.x) + absf(q.y) - 1.7, 0.0)
		return Vector3(q.x * w * rag, q.y * h * rag, 0.012 + corner * corner * 0.9)
	for i in 30:
		for k in 16:
			var c := [hide.call(i / 30.0, k / 16.0), hide.call((i + 1) / 30.0, k / 16.0), hide.call((i + 1) / 30.0, (k + 1) / 16.0), hide.call(i / 30.0, (k + 1) / 16.0)]
			tm.quad(c[0], c[1], c[2], c[3], "land_map", c.map(func(q: Vector3) -> Vector2: return Vector2(q.x, q.y)), out4)
	var pen := func(pts: Array, wide: float, mat: String, z: float) -> void:
		for k in pts.size() - 1:
			var a := Vector3(pts[k].x, pts[k].y, z)
			var c := Vector3(pts[k + 1].x, pts[k + 1].y, z)
			var side := (c - a).normalized().cross(Vector3.BACK) * wide
			tm.quad(a - side, a + side, c + side, c - side, mat, [], out4)
	var r := J.dice(812)
	for k in 26:      # hills, and trees between them
		var c := Vector2(r.randf_range(-1.15, 1.15), r.randf_range(-0.45, 0.68))
		if k % 3:
			pen.call([c + Vector2(-0.05, -0.025), c + Vector2(-0.005, 0.045), c + Vector2(0.05, -0.025)], 0.004, "ink", 0.02)
			pen.call([c + Vector2(-0.005, 0.045), c + Vector2(0.012, 0.0)], 0.0025, "ink", 0.02)
		else:
			pen.call([c + Vector2(0, -0.03), c + Vector2(0, 0.0), c + Vector2(-0.022, 0.0), c + Vector2(0, 0.05), c + Vector2(0.022, 0.0), c + Vector2(0, 0.0)], 0.003, "ink", 0.02)
	var river := []
	for k in 30:
		var q := k / 29.0
		river.append(Vector2(0.08 + 0.16 * sin(q * 8.0) + q * 0.2, 0.72 - q * 1.35))
	pen.call(river, 0.009, "book_blue", 0.0195)
	# the Wall, and the gates in it
	pen.call([Vector2(-1.25, -0.68), Vector2(1.25, -0.68)], 0.032, "coal", 0.018)
	for k in 16:
		var x := -1.17 + k * 0.156
		tm.box(Vector3(x, -0.68, 0.022), Vector3(0.026, 0.05, 0.006), "wax", Vector3.ZERO, false)
	# threads to the pins
	for e: Array in [[1, -0.95, -0.18], [4, -0.35, 0.5], [6, -0.12, -0.2], [9, 0.5, 0.42], [11, 0.36, -0.36], [14, 1.05, 0.3]]:
		var a := Vector3(-1.17 + e[0] * 0.156, -0.65, 0.03)
		var c := Vector3(e[1], e[2], 0.05)
		tm.tube([a, a.lerp(c, 0.5) + Vector3(0, -0.012, 0.004), c], [0.004, 0.004, 0.004], "feather_red", 4)
		tm.tube([c - Vector3(0, 0, 0.04), c], [0.003, 0.003], "brass", 4)
		tm.blob(c + Vector3(0, 0, 0.008), Vector3(0.015, 0.015, 0.015), "feather_red", 8, 5)
	pen.call([Vector2(1.12, 0.62), Vector2(1.12, 0.78)], 0.004, "ink", 0.021)
	pen.call([Vector2(1.04, 0.7), Vector2(1.2, 0.7)], 0.004, "ink", 0.021)
	# held to the wall by two hewn battens
	J.plank(tm, Vector3(0, h + 0.02, 0.03), Vector3(w * 2.0 + 0.2, 0.08, 0.05), "wood_dark", 320, {"arris": 0.014})
	J.plank(tm, Vector3(0, -h - 0.02, 0.03), Vector3(w * 2.0 + 0.2, 0.07, 0.05), "wood_dark", 321, {"arris": 0.014})
	tm.pop()


const STROKES := {"N": [[0, 0], [0, 2], [1, 0], [1, 2]], "O": [[0, 0], [0, 2], [1, 2], [1, 0], [0, 0]], "R": [[0, 0], [0, 2], [1, 2], [1, 1], [0, 1], [1, 0]], "T": [[0.5, 0], [0.5, 2], [0, 2], [1, 2]],
	"H": [[0, 0], [0, 2], [0, 1], [1, 1], [1, 2], [1, 0]], "U": [[0, 2], [0, 0], [1, 0], [1, 2]], "M": [[0, 0], [0, 2], [0.5, 1], [1, 2], [1, 0]], "A": [[0, 0], [0.5, 2], [1, 0], [0.75, 0.8], [0.25, 0.8]],
	"P": [[0, 0], [0, 2], [1, 2], [1, 1], [0, 1]], "E": [[1, 0], [0, 0], [0, 1], [0.8, 1], [0, 1], [0, 2], [1, 2]], "D": [[0, 0], [0, 2], [0.7, 2], [1, 1.4], [1, 0.6], [0.7, 0], [0, 0]]}


## A newer sheet over the big one: what has been seen of the north, which is a
## shore, a few hills, and then nothing.
static func _north_map(tm: TownMesh, p: Vector3) -> void:
	tm.push_at(p, 0, Vector3(0, 0, -1.6))
	var w := 0.82
	var h := 0.24
	var face := [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK]
	var at := func(u: float, v: float) -> Vector3:
		var q := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0)
		return Vector3(q.x * w * (1.0 + 0.008 * sin(q.y * 9.0)), q.y * h * (1.0 + 0.03 * sin(q.x * 13.0)), 0.012 + 0.05 * pow(maxf(absf(q.x) - 0.7, 0.0) * 3.3, 2.0) * maxf(-q.y, 0.0))
	for i in 20:
		for k in 5:
			tm.quad(at.call(i / 20.0, k / 5.0), at.call((i + 1) / 20.0, k / 5.0), at.call((i + 1) / 20.0, (k + 1) / 5.0), at.call(i / 20.0, (k + 1) / 5.0), "parchment", [], face)
	var pen := func(pts: Array, wide: float) -> void:
		for k in pts.size() - 1:
			var a := Vector3(pts[k].x, pts[k].y, 0.0155)
			var c := Vector3(pts[k + 1].x, pts[k + 1].y, 0.0155)
			var side := (c - a).normalized().cross(Vector3.BACK) * wide
			tm.quad(a - side, a + side, c + side, c - side, "ink", [], face)
	var shore := []
	for k in 26:
		var q := k / 25.0
		shore.append(Vector2(-0.7 + q * 1.05, -0.13 + 0.05 * sin(q * 9.0) + 0.02 * sin(q * 31.0)))
	pen.call(shore, 0.0045)
	for k in 6:      # the line goes on as guesses
		var q := 0.4 + k * 0.055
		pen.call([Vector2(q, -0.12 + 0.012 * k), Vector2(q + 0.026, -0.114 + 0.012 * k)], 0.003)
	for c: Vector2 in [Vector2(-0.58, 0.0), Vector2(-0.5, 0.02), Vector2(-0.37, -0.03), Vector2(-0.2, -0.04)]:
		pen.call([c + Vector2(-0.045, -0.02), c + Vector2(0, 0.045), c + Vector2(0.045, -0.02)], 0.004)
	var x := -0.52
	for line: Array in [["NORTH", -0.5, 0.115, 0.036], ["UNMAPPED", 0.02, 0.035, 0.03]]:
		x = line[1]
		for ch: String in line[0]:
			pen.call((STROKES[ch] as Array).map(func(q: Array) -> Vector2: return Vector2(x + q[0] * line[3], line[2] + q[1] * line[3])), 0.0038)
			x += line[3] * 1.75
	for sx: float in [-1.0, 1.0]:
		tm.blob(Vector3(sx * (w - 0.05), h - 0.04, 0.02), Vector3(0.014, 0.014, 0.012), "brass", 8, 5)
	tm.pop()


## Sixteen hooks, one for each gate. A key means nobody is out by that gate; where
## it is gone a name hangs in its place, and a candle burns below. c: its middle,
## on the left wall.
static func _gate_board(b, c: Vector3) -> void:
	var tm: TownMesh = b.tm
	tm.push_at(c, 90)
	J.plank(tm, Vector3(0, 0, 0.02), Vector3(2.3, 1.16, 0.05), "wood_dark", 4, {"arris": 0.02, "rough": 0.008})
	J.plank(tm, Vector3(0, -0.68, 0.11), Vector3(2.36, 0.05, 0.22), "wood", 5)
	var gone := [2, 5, 6, 11, 12, 15]
	for k in 16:
		var p := Vector3(-0.98 + (k % 8) * 0.28, 0.3 - (k / 8) * 0.52, 0.045)
		tm.tube([p, p + Vector3(0, 0.012, 0.055)], [0.008, 0.008], "iron", 5)
		for q in 1 + k % 4:      # the gate's mark over its hook, burnt in
			tm.box(p + Vector3((q - (k % 4) * 0.5) * 0.028, 0.085, 0.001), Vector3(0.009, 0.05, 0.003), "coal", Vector3(0, 0, (k * 37) % 50 - 25), false)
		tm.push_at(p + Vector3(0, -0.02, 0.045))
		if k in gone:
			tm.tube([Vector3(0, 0.03, 0), Vector3(0, -0.05, 0)], [0.004, 0.004], "rope", 4)
			J.plank(tm, Vector3(0, -0.14, 0), Vector3(0.2, 0.2, 0.014), "wood", 330 + k, {"arris": 0.006})
			for q in 3:
				tm.box(Vector3(-0.01 * (q % 2), -0.095 - q * 0.04, 0.009), Vector3(0.13 - 0.025 * q, 0.009, 0.002), "ink", Vector3(0, 0, 3 - q * 2), false)
		else:
			TownFurniture._hoop(tm, Vector3(0, -0.01, 0), 0.03, 0.007, true)
			tm.tube([Vector3(0, -0.04, 0), Vector3(0, -0.18, 0)], [0.007, 0.007], "brass", 6)
			for q in 2 + k % 2:
				tm.box(Vector3(0.018, -0.175 + q * 0.026, 0), Vector3(0.034, 0.011, 0.009), "brass", Vector3.ZERO, false)
		tm.pop()
	for k in gone.size():
		W.candle(tm, Vector3(-0.98 + k * 0.38, -0.655, 0.12), 0.07 + 0.035 * ((k * 5) % 4), k % 2 == 0)
	tm.pop()
	b.labels.append([c + Vector3(0.04, 0.84, 0), 90.0, "Who is out", true])
	b.lights.append([c + Vector3(0.7, -0.3, 0), Color(1.0, 0.6, 0.28), 0.8, 3.2])


# ---------------------------------------------------------------- the Bathhouse

static func bath(b, c: Vector3, pw: float, pd: float) -> void:
	var tm: TownMesh = b.tm
	var y: float = b.FLOOR_TOP
	var top: float = b.h1 - 0.3
	# columns on the corners of the basin, beams from one to the next
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_shaft(tm, c + Vector3(sx * (pw * 0.5 + 0.2), 0.58, sz * (pd * 0.5 + 0.2)), top - y - 0.58 - 0.28, 0.14)
		J.beam(tm, Vector3(c.x + sx * (pw * 0.5 + 0.2), top - 0.14, -b.hd + b.T), Vector3(c.x + sx * (pw * 0.5 + 0.2), top - 0.14, b.hd - b.T), 0.26, 0.28, "wood_dark", 340 + int(sx), {"arris": 0.03})
		J.beam(tm, Vector3(c.x - pw * 0.5, top - 0.14, c.z + sx * (pd * 0.5 + 0.2)), Vector3(c.x + pw * 0.5, top - 0.14, c.z + sx * (pd * 0.5 + 0.2)), 0.24, 0.24, "wood_dark", 344 + int(sx), {"arris": 0.03})
		TownFurniture.lantern(tm, Vector3(c.x + sx * (pw * 0.5 + 0.2), top - 0.3, c.z), "lantern", 1.0)
	# steam, thickest where the hot water comes in
	var r := J.dice(505)
	for k in 9:
		var p := c + Vector3(((k % 3) - 1.0) * pw * 0.3 + r.randf_range(-0.3, 0.3), 0.46, ((k / 3) - 1.0) * pd * 0.32 + r.randf_range(-0.2, 0.2))
		var q := [Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(0.5, 1), Vector2(-0.5, 1)]
		var v := q.map(func(e: Vector2) -> Vector3: return p + Vector3(e.x * STEAM.x, e.y * STEAM.y, 0))
		tm.quad(v[0], v[1], v[2], v[3], "bath_steam", q, [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
	b.lights.append([c + Vector3(0, 2.5, 0), Color(1.0, 0.72, 0.42), 1.1, 6.0])
