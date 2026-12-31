@tool
class_name TownGround
extends RefCounted
## The outpost ground: a rolling height field instead of a flat box.
##
## Two 1 m grids cover the plateau town (x -272..272, z -200..40):
##  - flat: 0..1, how strongly the ground is pressed to the street level
##    (roads, buildings, plazas). That level comes from town_levels.gd: long
##    ramps up onto the old city's terraces, 0 everywhere else.
##  - paint: RGBA mask for the ground shader (R dirt, G cobbles, B flagstones,
##    A wet banks), saved as a texture.
## finish() then bakes hgt: street level where flat, stepped terraces plus
## hills elsewhere, minus the stream carve. height(x, z) reads that grid, so
## mesh, collision and everything placed agree. Hills fade to 0 at
## the cliff lip and north of z = -186, so the forest, shaft trails and the
## vista's cliff keep meeting the ground at y = 0.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const X0 := -272.0
const Z0 := -200.0
const SX := 545     # cells along x (1 m)
const SZ := 241     # cells along z (1 m)
const STREAM_DEPTH := 1.4
const Levels := preload("res://scripts/outpost/town/town_levels.gd")
const CHUNK := 32   # metres per piece of ground, each with its own fineness
const JOINED := 3   # so many of them each way are drawn as one mesh (all the ground is only 200,000 triangles)
const WATER_Y := -0.45      # the stream's level south of the plaza; above that see water_y()

var flat := PackedFloat32Array()
var paint := PackedByteArray()      # RGBA8
var carve := PackedFloat32Array()   # 0..1 stream carve
var lvl := PackedFloat32Array()     # street level per cell (ramps and building pads)
var hgt := PackedFloat32Array()     # final height per cell, filled by finish()
var before: Array = []              # [flat, hgt] as they were without the manors' plots (level_plots)
var unclimbed := PackedFloat32Array() # hgt as it was before the land climbed to the Wall: what grows where was diced on it (no_climb)
var climbs := true
var stream := PackedVector2Array()  # its middle, from the spring down (set before finish())
var _pads: Array = []               # [center, half, yaw, level, feather, yields, round]
var _noise := FastNoiseLite.new()
var _fine_chunks := {}              # chunk start -> does it use the 1 m grid?


func _init(seed_value: int = 7) -> void:
	flat.resize(SX * SZ)
	carve.resize(SX * SZ)
	paint.resize(SX * SZ * 4)
	_noise.seed = seed_value
	_noise.frequency = 0.012
	_noise.fractal_octaves = 3


# ---------------------------------------------------------------- stamping

## Disc stamp: full strength inside r_full, fading out to r_full + feather.
func stamp_flat(x: float, z: float, r_full: float, feather: float) -> void:
	var r := r_full + feather
	var i0 := maxi(0, int(floor(x - r - X0)))
	var i1 := mini(SX - 1, int(ceil(x + r - X0)))
	var j0 := maxi(0, int(floor(z - r - Z0)))
	var j1 := mini(SZ - 1, int(ceil(z + r - Z0)))
	for j in range(j0, j1 + 1):
		var dz := Z0 + j - z
		for i in range(i0, i1 + 1):
			var dx := X0 + i - x
			var d := sqrt(dx * dx + dz * dz)
			if d >= r:
				continue
			var v := 1.0 if d <= r_full else 1.0 - smoothstep(r_full, r, d)
			var k := j * SX + i
			if v > flat[k]:
				flat[k] = v


## Rotated rectangle stamp (building footprints).
func stamp_flat_rect(center: Vector2, half: Vector2, yaw: float, feather: float) -> void:
	var r := half.length() + feather
	var c := cos(yaw)
	var s := sin(yaw)
	var i0 := maxi(0, int(floor(center.x - r - X0)))
	var i1 := mini(SX - 1, int(ceil(center.x + r - X0)))
	var j0 := maxi(0, int(floor(center.y - r - Z0)))
	var j1 := mini(SZ - 1, int(ceil(center.y + r - Z0)))
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var dx := X0 + i - center.x
			var dz := Z0 + j - center.y
			# into the rect's frame (yaw about Y: local x = c*dx - s*dz ...)
			var lx := absf(c * dx - s * dz) - half.x
			var lz := absf(s * dx + c * dz) - half.y
			var d := Vector2(maxf(lx, 0.0), maxf(lz, 0.0)).length()
			if d >= feather:
				continue
			var v := 1.0 - smoothstep(0.0, feather, d)
			var k := j * SX + i
			if v > flat[k]:
				flat[k] = v


## A level pad (building footprint, ring, camp): pressed flat at one height.
## Pads are applied together by finish(): every pad's core stays perfectly
## level, and only the ground between pads blends. A pad that yields leaves the
## cores stamped before it alone (a stall beside a house).
func stamp_pad(center: Vector2, half: Vector2, yaw: float, level: float, feather: float = 9.0, yields: bool = false, round_place: bool = false) -> void:
	stamp_flat_rect(center, half, yaw, feather)
	_pads.append([center, half, yaw, level, feather, yields, round_place])


func _apply_pads() -> void:
	var core := PackedByteArray()
	core.resize(SX * SZ)
	for pass_no in 2:
		for pd in _pads:
			var center: Vector2 = pd[0]
			var half: Vector2 = pd[1]
			var feather: float = pd[4]
			var r := half.length() + feather
			var c := cos(pd[2])
			var s := sin(pd[2])
			for j in range(maxi(0, int(center.y - r - Z0)), mini(SZ - 1, int(center.y + r - Z0) + 1) + 1):
				for i in range(maxi(0, int(center.x - r - X0)), mini(SX - 1, int(center.x + r - X0) + 1) + 1):
					var k := j * SX + i
					if pass_no == 1 and core[k] == 1:
						continue
					var dx := X0 + i - center.x
					var dz := Z0 + j - center.y
					var lx := maxf(absf(c * dx - s * dz) - half.x, 0.0)
					var lz := maxf(absf(s * dx + c * dz) - half.y, 0.0)
					if pass_no == 0:
						if lx <= 0.0 and lz <= 0.0 and not (pd[5] and core[k] == 1):
							lvl[k] = pd[3]
							core[k] = 1
					else:
						var d := sqrt(lx * lx + lz * lz)
						if d < feather:
							lvl[k] = lerpf(lvl[k], pd[3], 1.0 - smoothstep(0.0, feather, d))


## Coming down off the climb the brook takes one height from bank to bank, so
## the water never leans sideways over the hillside.
func _level_stream() -> void:
	const REACH := 7.0
	for q in stream.size():
		var p := stream[q]
		if p.y > Rise.Z_START + REACH:
			break
		for j in range(maxi(0, int(p.y - 1.0 - Z0)), mini(SZ - 1, int(p.y + 2.0 - Z0)) + 1):
			for i in range(maxi(0, int(p.x - REACH - 2.0 - X0)), mini(SX - 1, int(p.x + REACH + 2.0 - X0)) + 1):
				_stream_cells[j * SX + i] = true
	for k: int in _stream_cells:
		var x := X0 + k % SX
		var z := Z0 + k / SX
		var near := _on_stream(x, z)
		var f := 1.0 - smoothstep(3.6, REACH, near.x)
		if f > 0.0 and flat[k] > 0.0:
			lvl[k] = lerpf(lvl[k], near.y, f)
	_stream_cells.clear()


var _stream_cells := {}


## [how far the middle of the stream is, the lie of the land where it is nearest]
func _on_stream(x: float, z: float) -> Vector2:
	var at := Vector2(x, z)
	var best := INF
	var where := at
	for i in stream.size() - 1:
		if absf(stream[i].y - z) > 12.0:
			continue
		var c := Geometry2D.get_closest_point_to_segment(at, stream[i], stream[i + 1])
		var d := c.distance_squared_to(at)
		if d < best:
			best = d
			where = c
	return Vector2(sqrt(best), Rise.brook(where.y))


## How high the stream stands at a spot on or beside it.
func water_y(x: float, z: float) -> float:
	if z > Rise.Z_START + 12.0 or stream.is_empty():
		return WATER_Y
	return WATER_Y + _on_stream(x, z).y


## Bakes the height grid once every road, pad and stream cell is stamped.
func finish() -> void:
	lvl.resize(SX * SZ)
	hgt.resize(SX * SZ)
	for j in SZ:
		for i in SX:
			if flat[j * SX + i] > 0.0:
				lvl[j * SX + i] = Levels.smooth(X0 + i, Z0 + j, climbs)
	if climbs:
		_level_stream()
	_apply_pads()
	for j in SZ:
		var z := Z0 + j
		for i in SX:
			var x := X0 + i
			var k := j * SX + i
			var f := flat[k]
			var h := lvl[k] * f
			if f < 1.0:
				h += (Levels.sharp(x, z, climbs) + hills(x, z)) * (1.0 - f)
			if climbs and absf(x) > 240.0:      # it carries on into the land beyond the town without a step
				h = lerpf(h, ReachShape.height(signf(x) * ReachShape.FROM, z), smoothstep(240.0, 270.5, absf(x)))
			hgt[k] = h - Levels.pit(x, z) - carve[k] * STREAM_DEPTH


## Levels a plot for every manor (Homestead.PLOTS) after finish(): between the mean height of the land
## there and that of the street side, so the way in is never a climb.
func level_plots() -> void:
	_keep_unclimbed()
	before = [flat.duplicate(), hgt.duplicate()]
	for i in Homestead.PLOTS.size():
		var at: Vector2 = Homestead.PLOTS[i].at
		var gate := Homestead.frame(i) * Vector3(0, 0, Homestead.HALF + 2.0)
		var sum := 0.0
		for k in 121:
			sum += height(at.x + (k % 11 - 5) * 2.4, at.y + (k / 11 - 5) * 2.4)
		stamp_pad(at, Vector2.ONE * (Homestead.HALF - 0.5), 0.0, lerpf(sum / 121.0, height(gate.x, gate.z), 0.6), 7.0, true)
	finish()


## The last thing done to the grid: nothing but stone may stand steeper than BANK. `held` are the spots
## [middle, radius] that a wall holds up (Terraces.holding); houses, yards, stalls and the stream's banks stay as they
## are too. Everything else that is steeper leans back to a bank, half dug off above and half filled in below, and is
## then rounded, so that no fold shows. The streets and paths are laid level first (_level_ways). (before and unclimbed keep the steps: walls and dice go by them.)
const BANK := 0.42

func soften(held: Array, ways: Array) -> void:
	var n := SX * SZ
	var pin := PackedByteArray()
	pin.resize(n)
	for pd: Array in _pads:
		var half: Vector2 = pd[1]
		var r := half.length()
		for j in range(maxi(0, int(pd[0].y - r - Z0)), mini(SZ - 1, int(pd[0].y + r - Z0) + 1) + 1):
			for i in range(maxi(0, int(pd[0].x - r - X0)), mini(SX - 1, int(pd[0].x + r - X0) + 1) + 1):
				var q := (Vector2(X0 + i, Z0 + j) - (pd[0] as Vector2)).rotated(pd[2])
				if pd[6] and q.length() > half.x - 0.5:
					continue
				if absf(q.x) <= half.x - 0.4 and absf(q.y) <= half.y - 0.4 and absf(hgt[j * SX + i] - float(pd[3])) < 0.05:
					pin[j * SX + i] = 1
	for k in SX * 6:      # the forest's floor begins here (z -196) and meets this ground as it was
		pin[k] = 1
	var level := _reach(hgt, pin)      # how high and how low a street may run beside the houses and yards
	for h: Array in held:
		_pin_disc(pin, h[0], h[1])
	for k in n:
		var i := k % SX
		if carve[k] > 0.3 or i < 2 or i > SX - 3 or k < SX * 2 or k >= n - SX * 2:
			pin[k] = 1
	_level_ways(ways.filter(func(w: Array) -> bool: return w[1] > 1.35), pin, level[1], level[0])
	_level_ways(ways.filter(func(w: Array) -> bool: return w[1] <= 1.35), pin, level[1], level[0])      # doorsteps to the street as it lies now
	# what is steeper than BANK, and a few steps round it, settles between what stays, like a sheet laid over it
	var reach := _reach(hgt)
	var low := reach[0] as PackedFloat32Array
	var high := reach[1] as PackedFloat32Array
	var share := PackedFloat32Array()
	share.resize(n)
	for k in n:
		if pin[k] == 0:
			share[k] = smoothstep(0.02, 0.25, high[k] - low[k])
			hgt[k] = lerpf(hgt[k], (low[k] + high[k]) * 0.5, share[k])
	for turn in 7:
		var was := share.duplicate()
		for k in range(SX + 1, n - SX - 1):
			if pin[k] == 0:
				share[k] = maxf(was[k], maxf(maxf(was[k - 1], was[k + 1]), maxf(was[k - SX], was[k + SX])) - 0.12)
	for turn in 80:
		if turn == 50:      # a crease that is left (where two banks meet) is worn round as well
			for k in range(SX + 1, n - SX - 1):
				if pin[k] == 0:
					var h := hgt[k] * 2.0
					share[k] = maxf(share[k], smoothstep(0.08, 0.25, maxf(absf(hgt[k - 1] + hgt[k + 1] - h), absf(hgt[k - SX] + hgt[k + SX] - h))))
		var was := hgt.duplicate()
		for k in range(SX + 1, n - SX - 1):
			var sh := share[k]
			if sh > 0.01 and pin[k] == 0:
				hgt[k] = lerpf(was[k], (was[k - 1] + was[k + 1] + was[k - SX] + was[k + SX]) * 0.25, 0.85 * sh)


## Every street and path lies level from side to side and climbs gently along its length, whatever the hill beside it
## does. ways: [points a metre apart, half its width]. Marks them in `pin`, so the banks grow from their edges.
func _level_ways(ways: Array, pin: PackedByteArray, least: PackedFloat32Array, most: PackedFloat32Array) -> void:
	var sum := {}
	for w: Array in ways:
		var pts: PackedVector2Array = w[0]
		var half: float = w[1]
		if pts.size() < 2:
			continue
		var run := PackedFloat32Array()
		var kept := PackedByteArray()
		var low := PackedFloat32Array()
		var high := PackedFloat32Array()
		for p in pts:
			# no bank between its edge and a house's or a manor's ground steeper than need be
			var a := _cell(least, p.x, p.y) + BANK * (half + 0.3)
			var b := _cell(most, p.x, p.y) - BANK * (half + 0.3)
			low.append(a if a <= b else (a + b) * 0.5)
			high.append(b if a <= b else (a + b) * 0.5)
			run.append(_cell(hgt, p.x, p.y) + _cell(carve, p.x, p.y) * STREAM_DEPTH)
			kept.append(pin[(roundi(p.y) - int(Z0)) * SX + roundi(p.x) - int(X0)] if _inside(p) else 1)
		for turn in 70:
			var was := run.duplicate()
			for i in range(1, run.size() - 1):
				if kept[i] == 0:
					var v := (was[i - 1] + was[i] * 2.0 + was[i + 1]) * 0.25
					run[i] = lerpf(v, clampf(v, low[i], high[i]), 0.5)
		var r := ceili(half + 1.5)
		for q in pts.size():
			var p := pts[q]
			for j in range(maxi(1, roundi(p.y - Z0) - r), mini(SZ - 2, roundi(p.y - Z0) + r) + 1):
				for i in range(maxi(1, roundi(p.x - X0) - r), mini(SX - 2, roundi(p.x - X0) + r) + 1):
					var k := j * SX + i
					var d := Vector2(X0 + i, Z0 + j).distance_to(p)
					if d > half + 0.3 or pin[k] == 1 or carve[k] > 0.05:
						continue
					# as high as the nearest bits of it are (and where two meet, between them)
					var v := pow(1.0 / (0.4 + d), 4.0)
					var had: Vector2 = sum.get(k, Vector2.ZERO)
					sum[k] = had + Vector2(run[q] * v, v)
	for k: int in sum:
		hgt[k] = sum[k].x / sum[k].y
		pin[k] = 1


func _inside(p: Vector2) -> bool:
	return p.x > X0 + 1.0 and p.x < X0 + SX - 2.0 and p.y > Z0 + 1.0 and p.y < Z0 + SZ - 2.0


## The lowest [0] and the highest [1] ground that slopes no more than BANK away from every cell of `h` (or only from
## those marked in `from`).
static func _reach(h: PackedFloat32Array, from := PackedByteArray()) -> Array:
	var n := h.size()
	var lo := h.duplicate()
	var hi := h.duplicate()
	if not from.is_empty():
		for k in n:
			if from[k] == 0:
				lo[k] = 1000.0
				hi[k] = -1000.0
	var a := BANK
	var b := BANK * sqrt(2.0)
	for turn in 2:
		var ks := range(SX + 1, n - SX - 1) if turn == 0 else range(n - SX - 2, SX, -1)
		var s := -1 if turn == 0 else 1
		for k: int in ks:
			lo[k] = minf(minf(lo[k], lo[k + s] + a), minf(minf(lo[k + s * SX] + a, lo[k + s * (SX + 1)] + b), lo[k + s * (SX - 1)] + b))
			hi[k] = maxf(maxf(hi[k], hi[k + s] - a), maxf(maxf(hi[k + s * SX] - a, hi[k + s * (SX + 1)] - b), hi[k + s * (SX - 1)] - b))
	return [lo, hi]


func _pin_disc(pin: PackedByteArray, c: Vector2, r: float) -> void:
	for j in range(maxi(0, int(c.y - r - Z0)), mini(SZ - 1, int(c.y + r - Z0) + 1) + 1):
		for i in range(maxi(0, int(c.x - r - X0)), mini(SX - 1, int(c.x + r - X0) + 1) + 1):
			if Vector2(X0 + i, Z0 + j).distance_to(c) <= r:
				pin[j * SX + i] = 1


## relief() and the flat mask at a point, as they were without the manors.
func before_plots(x: float, z: float) -> Vector2:
	return Vector2(_cell(before[0], x, z), old_relief(x, z))


## The land once more without the climb, so that asking it leaves every tree south of it where it always stood.
func _keep_unclimbed() -> void:
	var now := hgt.duplicate()
	var pads := _pads
	climbs = false
	_pads = pads.map(func(p: Array) -> Array:
		var q := p.duplicate()
		if p[0].y < Rise.Z_START and p[3] > 0.0:      # the pad's own height before: what the climb added is taken off
			q[3] = _under_climb(p[3], p[0], p[1], p[2])
		return q)
	finish()
	unclimbed = hgt
	climbs = true
	_pads = pads
	hgt = now


## A pad's level is the street's before its door, or the land's at its middle.
func _under_climb(level: float, c: Vector2, half: Vector2, yaw: float) -> float:
	var best := INF
	var out := level
	for k in 9:
		var p := c + Vector2(0, k * 1.5 + (half.y if k else 0.0)).rotated(-yaw)
		var off := absf(Levels.smooth(p.x, p.y) - level)
		if off < best:
			best = off
			out = Levels.smooth(p.x, p.y, false)
	return out


## relief() before there were manors, and before the land climbed.
func old_relief(x: float, z: float) -> float:
	var now := hgt
	hgt = unclimbed
	var r := relief(x, z)
	hgt = now
	return r


var _laid := PackedFloat32Array()


## Puts back the land as it was before level_plots(), until with_plots(what this returns).
func without_plots() -> Array:
	var now := [flat, hgt]
	_laid = hgt
	flat = before[0]
	hgt = before[1]
	return now


## The height people will see, also between without_plots() and with_plots(): for what lies loose on the ground.
func laid(x: float, z: float) -> float:
	if _laid.is_empty():
		return height(x, z)
	var was := hgt
	hgt = _laid
	var y := height(x, z)
	hgt = was
	return y


func with_plots(now: Array) -> void:
	_laid = PackedFloat32Array()
	flat = now[0]
	hgt = now[1]


## The baked grids, kept in user://cache so a normal start skips the stamping.
func save_grids(path: String) -> void:
	var f := FileAccess.open_compressed(path + ".part", FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f:
		f.store_var([flat, carve, paint, hgt, before, unclimbed])
		f.close()
		DirAccess.rename_absolute(path + ".part", path)      # whole, or not there


func load_grids(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	var v = f.get_var()
	if not (v is Array) or v.size() != 6 or not (v[3] is PackedFloat32Array) or v[3].size() != SX * SZ:
		return false
	flat = v[0]
	carve = v[1]
	paint = v[2]
	hgt = v[3]
	before = v[4]
	unclimbed = v[5]
	return true


## Paint channel (0 R, 1 G, 2 B, 3 A) with a soft disc.
func stamp_paint(x: float, z: float, r: float, channel: int, strength: float = 1.0) -> void:
	var rr := r + 1.5
	var i0 := maxi(0, int(floor(x - rr - X0)))
	var i1 := mini(SX - 1, int(ceil(x + rr - X0)))
	var j0 := maxi(0, int(floor(z - rr - Z0)))
	var j1 := mini(SZ - 1, int(ceil(z + rr - Z0)))
	for j in range(j0, j1 + 1):
		var dz := Z0 + j - z
		for i in range(i0, i1 + 1):
			var dx := X0 + i - x
			var d := sqrt(dx * dx + dz * dz)
			if d >= rr:
				continue
			var v := int(255.0 * strength * (1.0 - smoothstep(r - 1.0, rr, d)))
			var k := (j * SX + i) * 4 + channel
			if v > paint[k]:
				paint[k] = v


## What the paint at a spot sounds like to walk on (ground_underfoot.gd).
func surface_at(x: float, z: float) -> String:
	var i := roundi(x - X0)
	var j := roundi(z - Z0)
	if i < 0 or j < 0 or i >= SX or j >= SZ:
		return "grass"
	var k := (j * SX + i) * 4
	for c: Array in [[2, "stone"], [1, "cobble"], [3, "mud"], [0, "dirt"]]:
		if paint[k + int(c[0])] > 127:
			return c[1]
	return "grass"


func stamp_carve(x: float, z: float, r: float) -> void:
	var rr := r + 2.5
	var i0 := maxi(0, int(floor(x - rr - X0)))
	var i1 := mini(SX - 1, int(ceil(x + rr - X0)))
	var j0 := maxi(0, int(floor(z - rr - Z0)))
	var j1 := mini(SZ - 1, int(ceil(z + rr - Z0)))
	for j in range(j0, j1 + 1):
		var dz := Z0 + j - z
		for i in range(i0, i1 + 1):
			var dx := X0 + i - x
			var d := sqrt(dx * dx + dz * dz)
			if d >= rr:
				continue
			var v := 1.0 - smoothstep(r * 0.4, rr, d)
			var k := j * SX + i
			if v > carve[k]:
				carve[k] = v


## Firm, dry ground under both ends of a bridge from a to b, however slantwise
## the stream runs under it. Call once the stream is carved: between its arch and
## its ends the bank is filled in again, and slopes to the water on either side.
func stamp_abutments(a: Vector2, b: Vector2, half: float) -> void:
	var mid := (a + b) / 2.0
	var along := (b - a).normalized()
	var reach := a.distance_to(b) / 2.0
	var r := reach + 4.0
	for j in range(maxi(0, int(mid.y - r - Z0)), mini(SZ - 1, int(mid.y + r - Z0) + 1) + 1):
		for i in range(maxi(0, int(mid.x - r - X0)), mini(SX - 1, int(mid.x + r - X0) + 1) + 1):
			var d := Vector2(X0 + i, Z0 + j) - mid
			var m := absf(d.dot(along))
			var side := absf(d.cross(along))
			var fill := smoothstep(reach * 0.66, reach - 0.9, m) * (1.0 - smoothstep(reach + 1.0, r, m)) * (1.0 - smoothstep(half + 1.0, half + 3.6, side))
			if fill <= 0.0:
				continue
			var k := j * SX + i
			carve[k] *= 1.0 - fill
			paint[k * 4 + 3] = int(paint[k * 4 + 3] * (1.0 - fill))


# ---------------------------------------------------------------- queries

func _cell(grid: PackedFloat32Array, x: float, z: float) -> float:
	var fx := clampf(x - X0, 0.0, SX - 1.001)
	var fz := clampf(z - Z0, 0.0, SZ - 1.001)
	var i := int(fx)
	var j := int(fz)
	var tx := fx - i
	var tz := fz - j
	var a := grid[j * SX + i]
	var b := grid[j * SX + i + 1]
	var c := grid[(j + 1) * SX + i]
	var d := grid[(j + 1) * SX + i + 1]
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), tz)


## Natural lie of the land before roads and buildings press it flat.
func hills(x: float, z: float) -> float:
	var h := (_noise.get_noise_2d(x, z) * 0.5 + 0.5) * 2.2
	h += maxf(_noise.get_noise_2d(x * 2.3 + 100.0, z * 2.3) , 0.0) * 0.8
	# rising a little on both sides, toward the open land
	h += smoothstep(205.0, 268.0, absf(x)) * 9.0 * (1.0 if not climbs else 0.35)      # (the full height: what the trees were diced on)
	# an old grassy knoll in the east
	h += 4.0 * exp(-((x - 200.0) * (x - 200.0) + (z + 120.0) * (z + 120.0)) / 700.0)
	# fade to 0 at the cliff lip and north of the ring road
	h *= smoothstep(38.0, 24.0, z) * smoothstep(-188.0, -170.0, z)
	return h


func height(x: float, z: float) -> float:
	return _cell(hgt, x, z)


## Biggest height difference within r of a point: > ~0.8 means a wall or bank.
func relief(x: float, z: float, r: float = 1.5) -> float:
	var lo := INF
	var hi := -INF
	for k in 9:
		var h := height(x + (k % 3 - 1) * r, z + (k / 3 - 1) * r)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo


func is_flat(x: float, z: float) -> bool:
	return _cell(flat, x, z) > 0.98 and _cell(carve, x, z) < 0.02


# ---------------------------------------------------------------- output

func paint_texture() -> ImageTexture:
	var img := Image.create_from_data(SX, SZ, false, Image.FORMAT_RGBA8, paint)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## Ground meshes: one for JOINED x JOINED chunks of CHUNK metres. Chunks with a terrace edge or a stretch
## of the stream use the full 1 m grid, the rest 2 m; where a fine chunk meets a coarse one its odd
## border vertices sit on the coarse line, so they meet without cracks. Outer
## edges get a skirt.
func build_meshes(mat: Material, parent: Node3D) -> void:
	var wide := CHUNK * JOINED
	for z0 in range(0, SZ - 1, wide):
		for x0 in range(0, SX - 1, wide):
			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var idx := PackedInt32Array()
			for j0 in range(z0, mini(z0 + wide, SZ - 1), CHUNK):
				for i0 in range(x0, mini(x0 + wide, SX - 1), CHUNK):
					var part := _chunk(i0, j0, mini(i0 + CHUNK, SX - 1), mini(j0 + CHUNK, SZ - 1))
					var base := verts.size()
					verts.append_array(part[0])
					norms.append_array(part[1])
					for q: int in part[2]:
						idx.append(base + q)
					await Pace.rest("town: ground chunk")
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = verts
			arr[Mesh.ARRAY_NORMAL] = norms
			arr[Mesh.ARRAY_INDEX] = idx
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
			am.surface_set_material(0, mat)
			var mi := MeshInstance3D.new()
			mi.name = "Terrain_%d_%d" % [x0 / wide, z0 / wide]
			mi.mesh = am
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # gentle slopes: nothing of theirs shows
			parent.add_child(mi)


## Does the chunk that starts here need the 1 m grid?
func _fine(i0: int, j0: int) -> bool:
	var key := Vector2i(i0, j0)
	if not _fine_chunks.has(key):
		var i1 := mini(i0 + CHUNK, SX - 1)
		var j1 := mini(j0 + CHUNK, SZ - 1)
		_fine_chunks[key] = _steep(i0, j0, i1, j1) or _buries_paving(i0, j0, i1, j1)
	return _fine_chunks[key]


func _steep(i0: int, j0: int, i1: int, j1: int) -> bool:
	for j in range(j0, j1):
		for i in range(i0, i1):
			var k := j * SX + i
			if carve[k] > 0.3:      # the waterline is drawn by the bank: no long straight cuts
				return true
			if absf(hgt[k] - hgt[k + 1]) > 0.7 or absf(hgt[k] - hgt[k + SX]) > 0.7:
				return true
	return false


## The cobbles follow every metre of the ground. Would the 2 m grid skip a dip
## in a street and so lie over its stones?
func _buries_paving(i0: int, j0: int, i1: int, j1: int) -> bool:
	for j in range(j0 + 1, j1):
		for i in range(i0 + 1, i1):
			var k := j * SX + i
			var step := i % 2 + (j % 2) * SX
			if step > 0 and paint[k * 4 + 1] > 127 and (hgt[k - step] + hgt[k + step]) * 0.5 - hgt[k] > 0.07:
				return true
	return false


## [corners, normals, triangles]
func _chunk(i0: int, j0: int, i1: int, j1: int) -> Array:
	var step := 1 if _fine(i0, j0) else 2
	# which neighbours are coarse: north, south, west, east
	var coarse: Array[bool] = [
		j0 > 0 and not _fine(i0, j0 - CHUNK), j1 < SZ - 1 and not _fine(i0, j1),
		i0 > 0 and not _fine(i0 - CHUNK, j0), i1 < SX - 1 and not _fine(i1, j0)]
	var nx := (i1 - i0) / step + 1
	var nz := (j1 - j0) / step + 1
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	for jj in nz:
		for ii in nx:
			var i := i0 + ii * step
			var j := j0 + jj * step
			var k := j * SX + i
			var h := hgt[k]
			if step == 1:
				if ((jj == 0 and coarse[0]) or (jj == nz - 1 and coarse[1])) and ii % 2 == 1:
					h = (hgt[k - 1] + hgt[k + 1]) * 0.5
				elif ((ii == 0 and coarse[2]) or (ii == nx - 1 and coarse[3])) and jj % 2 == 1:
					h = (hgt[k - SX] + hgt[k + SX]) * 0.5
			verts.append(Vector3(X0 + i, h, Z0 + j))
			# normals from the same 2 m neighbourhood everywhere, so chunk seams do not show
			var hl := hgt[j * SX + maxi(i - 2, 0)]
			var hr := hgt[j * SX + mini(i + 2, SX - 1)]
			var hd := hgt[maxi(j - 2, 0) * SX + i]
			var hu := hgt[mini(j + 2, SZ - 1) * SX + i]
			norms.append(Vector3(hl - hr, 4.0, hd - hu).normalized())
	for jj in nz - 1:
		for ii in nx - 1:
			var a := jj * nx + ii
			# clockwise seen from above
			idx.append_array([a, a + 1, a + nx + 1, a, a + nx + 1, a + nx])
	# skirt along the outer edge of the plateau
	var edges: Array = []
	if i0 == 0:
		edges.append(range(0, nz).map(func(q): return q * nx))
	if i1 == SX - 1:
		edges.append(range(0, nz).map(func(q): return q * nx + nx - 1))
	if j0 == 0:
		edges.append(range(0, nx))
	if j1 == SZ - 1:
		edges.append(range(0, nx).map(func(q): return (nz - 1) * nx + q))
	for e in edges:
		var base := verts.size()
		for q in e:
			var v := verts[q]
			verts.append(Vector3(v.x, -4.0, v.z))
			norms.append(Vector3(0, 0, 1))
		for q in e.size() - 1:
			idx.append_array([e[q], base + q, base + q + 1, e[q], base + q + 1, e[q + 1]])
			idx.append_array([e[q], base + q + 1, base + q, e[q], e[q + 1], base + q + 1])
	return [verts, norms, idx]


## Collision at 1 m.
## The ground's collision as square tiles, each (2^n + 1) samples a side.
## Jolt keeps only such heightmaps as real height fields; any other size is
## turned into a triangle mesh, which took ~170 ms to add to the world.
func build_shapes() -> Array[CollisionShape3D]:
	var out: Array[CollisionShape3D] = []
	var oz := 0
	var cz := SZ - 1   # cells left along z
	while cz > 0:
		var band := 1 << (31 - _clz(cz))   # largest power of two that fits
		band = mini(band, 512)
		var ox := 0
		var cx := SX - 1
		while cx > 0:
			var n := mini(band, 1 << (31 - _clz(cx)))
			# a band-high strip is filled with squares of n: stack them
			for sz in range(0, band, n):
				out.append(_tile(ox, oz + sz, n))
			ox += n
			cx -= n
		oz += band
		cz -= band
	return out


static func _clz(v: int) -> int:
	var n := 0
	var bit := 1 << 31
	while bit > 0 and (v & bit) == 0:
		n += 1
		bit >>= 1
	return n


func _tile(ox: int, oz: int, cells: int) -> CollisionShape3D:
	var n := cells + 1
	var data := PackedFloat32Array()
	data.resize(n * n)
	for z in n:
		var row := (oz + z) * SX + ox
		for x in n:
			data[z * n + x] = hgt[row + x]
	var hm := HeightMapShape3D.new()
	hm.map_width = n
	hm.map_depth = n
	hm.map_data = data
	var cs := CollisionShape3D.new()
	cs.name = "Tile_%d_%d" % [ox, oz]
	cs.shape = hm
	cs.position = Vector3(X0 + ox + cells / 2.0, 0, Z0 + oz + cells / 2.0)
	return cs


func build_shape() -> CollisionShape3D:
	var hm := HeightMapShape3D.new()
	hm.map_width = SX
	hm.map_depth = SZ
	hm.map_data = hgt
	var cs := CollisionShape3D.new()
	cs.shape = hm
	cs.position = Vector3(X0 + (SX - 1) / 2.0, 0, Z0 + (SZ - 1) / 2.0)
	return cs
