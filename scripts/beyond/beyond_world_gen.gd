class_name BeyondWorldGen
extends RefCounted
## Builds the height, colour and biome data for the land beyond the wall.
##
## The land is a square grid of SIZE x SIZE height samples, SPACING metres
## apart, centred on the origin (about 4 km across). North is -Z. The back of
## the Wall runs along the south edge (+Z); the other three edges are a ring
## of impassable mountains.
##
## Biomes come from two smooth noise fields, "temperature" and "moisture".
## Every sample blends the heights and colours of the nearby biomes, so
## borders are gradual. Long cliff bands, ridged mountain ranges and terraced
## mesas give the rock faces.
##
## Everything is deterministic from SEED: change SEED for a new world.
## Bump VERSION whenever the formulas change so stale caches are ignored.

const VERSION := 12
const SEED := 20261216
const SIZE := 1025                       # samples per side (2^n + 1 for Jolt)
const SPACING := 4.0                     # metres between samples
const HALF := (SIZE - 1) * SPACING * 0.5 # 2048 m from centre to edge
const SEA_LEVEL := 0.0
const WALL_HEIGHT := 760.0

## Ways through the high ground, worked out once by tools/bake_beyond_passes.py
## and cut into the finished heights by _carve_passes(). [[x, z, height], ...]
const PASSES := "res://scripts/beyond/beyond_passes.json"
const PASS_BED := 6.0                    # half width of the level floor (m)
const PASS_REACH := 64.0                 # how far the banks can spread (m)
## The ground a way-back gate stands on is made level, in the gate's own frame
## (BeyondArch: x across, z out of the mouth): under the crag, the tunnel and
## the whole paved court, a little under its stones.
const GATE_PAD := Rect2(-18.0, -26.0, 36.0, 41.0)
const GATE_SINK := 0.2
const GATE_BACK := 7.0                   # the gate stands this far behind its spawn

## Every castle (beyond_castles.gd) has a hill shaped for it: a level top under
## the whole curtain wall, sides that fall away like a crag, and a road from the
## gate (local -Z) that eases down to the land. name -> [centre xz, height, yaw].
## Chosen by hand: the broadest, highest ground of each region near its hint.
const CASTLES := {
	"Ruins of Caer Vel": [Vector2(-1520, 820), 47.0, -1.86],
	"Hollowmere Keep": [Vector2(-1096, -860), 37.0, -1.94],
	"Duskhold": [Vector2(492, 536), 74.0, -2.41],
	"Thornwatch": [Vector2(816, 1292), 28.0, 2.22],
	"Frostfang Citadel": [Vector2(-1064, -156), 139.0, -0.43],
	"Sunscar Bastion": [Vector2(464, -416), 32.0, -1.22],
}
## The three towns (scripts/beyond/towns/, docs/BEYOND_TOWNS.md): name ->
## [centre xz, height, yaw], local -Z is the way in. Candlewake is the early one,
## the other two stand in the new land north of the mountains (docs/BIGGER_BEYOND.md).
const TOWNS := {
	"Candlewake": [Vector2(270, 410), 23.0, 0.85],
	"Stillreed": [Vector2(760, -2620), 3.6, PI],
	"Nevertide": [Vector2(1480, -4400), 31.0, 2.4],
}
const CASTLE_PAD := Rect2(-34.0, -40.0, 68.0, 74.0)   # grown by CASTLE_ROUND, round at the corners
const CASTLE_ROUND := 24.0
const CASTLE_SINK := 0.3                 # the ground lies this far under the paving
const CASTLE_ROAD := 150.0               # how far out the road is graded (m)

enum Biome { VALE, DEEPWOOD, FROSTPEAKS, BADLANDS, MIREFEN, ASHEN, SHIMMER, HIGHLANDS }

const BIOME_NAMES := [
	"The Verdant Vale", "The Deepwood", "The Frostpeaks", "The Sunscar Badlands",
	"The Mirefen", "The Ashen Reach", "The Shimmerglass Wilds", "The Stonehorn Highlands",
]
## Where each biome sits in (temperature, moisture) space, both -1..1.
const BIOME_CENTERS := [
	Vector2(0.05, 0.05), Vector2(-0.05, 0.7), Vector2(-0.85, 0.0), Vector2(0.8, -0.65),
	Vector2(0.5, 0.75), Vector2(0.85, 0.2), Vector2(-0.4, -0.85), Vector2(-0.5, 0.45),
]
const GROUND_COLORS := [
	Color(0.45, 0.62, 0.27), Color(0.20, 0.38, 0.18), Color(0.55, 0.60, 0.60), Color(0.82, 0.54, 0.30),
	Color(0.30, 0.36, 0.20), Color(0.21, 0.19, 0.19), Color(0.50, 0.57, 0.60), Color(0.50, 0.56, 0.37),
]
const ROCK_COLORS := [
	Color(0.53, 0.50, 0.45), Color(0.34, 0.35, 0.31), Color(0.44, 0.47, 0.53), Color(0.72, 0.38, 0.22),
	Color(0.30, 0.30, 0.24), Color(0.13, 0.11, 0.11), Color(0.50, 0.48, 0.62), Color(0.50, 0.47, 0.43),
]
const SNOW := Color(0.93, 0.95, 1.0)
const SAND := Color(0.76, 0.70, 0.52)

var heights := PackedFloat32Array()
var ground := PackedByteArray()   # RGB per sample
var rock := PackedByteArray()     # RGB per sample
var biome := PackedByteArray()    # dominant Biome per sample
## Where each BeyondTravel spawn stands and which way it faces: key -> [Vector3, yaw].
## Settled before the ground there is levelled, so ask here, not find_flat().
var arrivals := {}

var _n_temp: FastNoiseLite
var _n_moist: FastNoiseLite
var _n_base: FastNoiseLite
var _n_ridge: FastNoiseLite
var _n_mask: FastNoiseLite
var _n_detail: FastNoiseLite
var _n_cliff: FastNoiseLite
var _n_mesa: FastNoiseLite
var _n_canyon: FastNoiseLite
var _n_warp: FastNoiseLite    # bends ranges and rivers so nothing runs ruler-straight
var _n_hills: FastNoiseLite   # rolling hills on the lowland biomes
var _n_river: FastNoiseLite   # zero-crossings are river channels
var _n_gentle: FastNoiseLite  # where the long escarpments ease into slopes
var _rows: Array = []
var _rows_lock := Mutex.new()   # rows are filled from many worker threads at once


func _init() -> void:
	_n_temp = _noise(1, 1.0 / 1500.0, 3)
	_n_temp.domain_warp_enabled = true
	_n_temp.domain_warp_amplitude = 260.0
	_n_temp.domain_warp_frequency = 1.0 / 500.0
	_n_moist = _noise(2, 1.0 / 1300.0, 3)
	_n_moist.domain_warp_enabled = true
	_n_moist.domain_warp_amplitude = 260.0
	_n_moist.domain_warp_frequency = 1.0 / 500.0
	_n_base = _noise(3, 1.0 / 420.0, 5)
	# Four octaves: a fifth one put 40 m spikes on every ridge, finer than the
	# 4 m height grid can draw cleanly (jagged "sawtooth" peaks).
	_n_ridge = _noise(4, 1.0 / 650.0, 4)
	_n_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_n_mask = _noise(5, 1.0 / 900.0, 2)
	_n_detail = _noise(6, 1.0 / 45.0, 3)
	_n_cliff = _noise(7, 1.0 / 750.0, 3)
	_n_mesa = _noise(8, 1.0 / 260.0, 2)
	_n_canyon = _noise(9, 1.0 / 520.0, 2)
	_n_warp = _noise(10, 1.0 / 700.0, 2)
	_n_hills = _noise(11, 1.0 / 170.0, 3)
	_n_river = _noise(12, 1.0 / 1100.0, 2)
	_n_gentle = _noise(13, 1.0 / 300.0, 2)


func _noise(offset: int, freq: float, octaves: int) -> FastNoiseLite:
	var n := FastNoiseLite.new()
	n.seed = SEED + offset * 101
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	return n


# --- Building -----------------------------------------------------------

## Fills the arrays, using every CPU core. Call from a thread or accept a
## short stall (about a second or two on a desktop).
## `passes` false leaves out the carved ways through (only for baking them).
func generate(passes := true) -> void:
	_rows.resize(SIZE)
	var task := WorkerThreadPool.add_group_task(_generate_row, SIZE, -1, true, "beyond terrain")
	WorkerThreadPool.wait_for_group_task_completion(task)
	heights.resize(SIZE * SIZE)
	ground.resize(SIZE * SIZE * 3)
	rock.resize(SIZE * SIZE * 3)
	biome.resize(SIZE * SIZE)
	for zi in SIZE:
		var row: Array = _rows[zi]
		var h: PackedFloat32Array = row[0]
		var g: PackedByteArray = row[1]
		var r: PackedByteArray = row[2]
		var b: PackedByteArray = row[3]
		for xi in SIZE:
			var i := zi * SIZE + xi
			heights[i] = h[xi]
			biome[i] = b[xi]
			for c in 3:
				ground[i * 3 + c] = g[xi * 3 + c]
				rock[i * 3 + c] = r[xi * 3 + c]
	_rows.clear()
	_soften_terraces()
	# Two relax passes take the 4 m "sawtooth" off ridges and cliff lips.
	_relax()
	_relax()
	for c: String in CASTLES:
		_raise_castle_hill(CASTLES[c][0], CASTLES[c][1], CASTLES[c][2])
	if passes:
		_carve_passes()
		for c: String in CASTLES:   # no way through may nibble at a castle's own ground
			_raise_castle_hill(CASTLES[c][0], CASTLES[c][1], CASTLES[c][2], true)
	_find_arrivals()
	if passes:
		for s: StringName in arrivals:
			_level_gate(arrivals[s][0], arrivals[s][1])


func _find_arrivals() -> void:
	arrivals = {}
	for s: StringName in BeyondTravel.SPAWNS:
		var xz := find_flat(BeyondTravel.SPAWNS[s].xz, 120.0, 2.0)
		var pos := Vector3(xz.x, height_at(xz.x, xz.y), xz.y)
		# Facing roughly the heart of the land, turned to suit the ground.
		arrivals[s] = [pos, BeyondArch.best_yaw(self, pos, atan2(xz.x, xz.y))]


## Levels the ground for the gate behind the spawn at `pos`, with banks that
## steepen until they meet the land around.
func _level_gate(pos: Vector3, yaw: float) -> void:
	var out := Basis(Vector3.UP, yaw)
	var gate := pos + out.z * GATE_BACK
	var y := pos.y - GATE_SINK
	const REACH := 72
	var cx := roundi((gate.x + HALF) / SPACING)
	var cz := roundi((gate.z + HALF) / SPACING)
	var n := int(REACH / SPACING)
	for zi in range(maxi(cz - n, 0), mini(cz + n, SIZE - 1) + 1):
		for xi in range(maxi(cx - n, 0), mini(cx + n, SIZE - 1) + 1):
			var w := Vector3(xi * SPACING - HALF - gate.x, 0, zi * SPACING - HALF - gate.z)
			var p := Vector2(-w.dot(out.x), -w.dot(out.z))   # the gate looks back at the spawn
			var off := (p - p.clamp(GATE_PAD.position, GATE_PAD.end)).length()
			# One cell more: the ground between samples has to be level too.
			var d := maxf(off - SPACING, 0.0)
			var bank := 0.35 * d + 0.03 * d * d
			var i := zi * SIZE + xi
			heights[i] = clampf(heights[i], y - bank, y + bank)


## The hill a castle stands on (see CASTLES). only_top: just the level top
## and the slope that leads onto it.
func _raise_castle_hill(centre: Vector2, height: float, yaw: float, only_top := false) -> void:
	var basis := Basis(Vector3.UP, yaw)
	var y := height - CASTLE_SINK
	var gate_z := CASTLE_PAD.position.y - CASTLE_ROUND
	# The road: along the middle line, never steeper than it can be walked.
	var road := PackedFloat32Array()
	for k in int(CASTLE_ROAD / SPACING) + 2:
		var w := basis * Vector3(0, 0, gate_z - k * SPACING)
		road.append(clampf(height_at(centre.x + w.x, centre.y + w.z), y - 0.25 * k * SPACING, y + 0.2 * k * SPACING))
	for pass_ in 3:
		for k in range(1, road.size() - 1):
			road[k] = (road[k - 1] + road[k] * 2.0 + road[k + 1]) * 0.25
	var src := heights.duplicate()
	var n := int((130.0 if only_top else 210.0) / SPACING)
	var cx := roundi((centre.x + HALF) / SPACING)
	var cz := roundi((centre.y + HALF) / SPACING)
	for zi in range(maxi(cz - n, 0), mini(cz + n, SIZE - 1) + 1):
		for xi in range(maxi(cx - n, 0), mini(cx + n, SIZE - 1) + 1):
			var w := Vector3(xi * SPACING - HALF - centre.x, 0, zi * SPACING - HALF - centre.y)
			var p := Vector2(w.dot(basis.x), w.dot(basis.z))
			var d := maxf((p - p.clamp(CASTLE_PAD.position, CASTLE_PAD.end)).length() - CASTLE_ROUND - SPACING, 0.0)
			var i := zi * SIZE + xi
			if only_top:
				# and a slope up to it where a way was cut along its foot
				heights[i] = y if d <= 0.0 else maxf(src[i], y - 0.72 * d)
				continue
			# Ribs and gullies down the sides, so it reads as rock, not a mound.
			var rough := 1.0 + 0.45 * _n_detail.get_noise_2d(w.x * 1.3 + centre.x, w.z * 1.3)
			var bank := (0.72 * d + 0.006 * d * d) * rough
			var h := clampf(src[i], y - bank, y + bank)
			var out := gate_z - p.y      # metres down the road
			if out > -8.0 and out < CASTLE_ROAD:
				var k := clampf(out / SPACING, 0.0, road.size() - 1.001)
				var level := lerpf(road[int(k)], road[int(k) + 1], k - int(k))
				var side := maxf(absf(p.x) - 6.0 - SPACING, 0.0)
				var edge := 0.5 * side + 0.02 * side * side + maxf(out - CASTLE_ROAD + 30.0, 0.0) * 0.6
				h = clampf(h, level - edge, level + edge)
			heights[i] = h


## Cuts the baked passes into the land, so that no valley, plateau or arrival
## point is walled in: a level floor along each line, with banks that steepen
## until they meet the ground as it was.
func _carve_passes() -> void:
	var lines = JSON.parse_string(FileAccess.get_file_as_string(PASSES))
	if not lines is Array:
		push_error("Beyond: no passes in %s, some valleys have no way out" % PASSES)
		return
	# Points bucketed by the rows they touch, so rows can run in parallel.
	var reach := int(PASS_REACH / SPACING)
	var near: Array[PackedVector3Array] = []
	near.resize(SIZE)
	for line: Array in lines:
		for p: Array in line:
			var v := Vector3(p[0], p[2], p[1])
			var row := roundi((v.z + HALF) / SPACING)
			for zi in range(maxi(row - reach, 0), mini(row + reach, SIZE - 1) + 1):
				near[zi].append(v)
	var src := heights
	_rows.resize(SIZE)
	var task := WorkerThreadPool.add_group_task(_carve_row.bind(src, near), SIZE, -1, true, "beyond passes")
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out := PackedFloat32Array()
	for zi in SIZE:
		out.append_array(_rows[zi])
	_rows.clear()
	heights = out


func _carve_row(zi: int, src: PackedFloat32Array, near: Array[PackedVector3Array]) -> void:
	var row := src.slice(zi * SIZE, (zi + 1) * SIZE)
	var pts := near[zi]
	if not pts.is_empty():
		var z := zi * SPACING - HALF
		var closest := PackedFloat32Array()
		var sum := PackedFloat32Array()
		var level := PackedFloat32Array()
		closest.resize(SIZE)
		sum.resize(SIZE)
		level.resize(SIZE)
		closest.fill(INF)
		for p in pts:
			var dz2 := (p.z - z) * (p.z - z)
			var half := sqrt(maxf(PASS_REACH * PASS_REACH - dz2, 0.0))
			var x0 := maxi(ceili((p.x - half + HALF) / SPACING), 0)
			var x1 := mini(floori((p.x + half + HALF) / SPACING), SIZE - 1)
			for xi in range(x0, x1 + 1):
				var dx := xi * SPACING - HALF - p.x
				var d2 := dx * dx + dz2
				closest[xi] = minf(closest[xi], d2)
				# Height of the floor here: the nearest points count most.
				var w := 1.0 / ((d2 + 9.0) * (d2 + 9.0))
				sum[xi] += w
				level[xi] += w * p.y
		for xi in SIZE:
			if closest[xi] == INF:
				continue
			var d := maxf(sqrt(closest[xi]) - PASS_BED, 0.0)
			var bank := 0.55 * d + 0.03 * d * d
			var floor_h := level[xi] / sum[xi]
			row[xi] = clampf(row[xi], floor_h - bank, floor_h + bank)
	_rows_lock.lock()
	_rows[zi] = row
	_rows_lock.unlock()


## One gentle 3x3 blur over the terraced regions (badlands, highlands). Their
## risers cross the 4 m grid at every angle; unblurred, the triangulation
## turns each riser into a row of teeth.
func _soften_terraces() -> void:
	var src := heights.duplicate()
	for zi in range(1, SIZE - 1):
		for xi in range(1, SIZE - 1):
			var i := zi * SIZE + xi
			var b := biome[i]
			if b != Biome.BADLANDS and b != Biome.HIGHLANDS:
				continue
			var acc := src[i] * 4.0
			acc += (src[i - 1] + src[i + 1] + src[i - SIZE] + src[i + SIZE]) * 2.0
			acc += src[i - SIZE - 1] + src[i - SIZE + 1] + src[i + SIZE - 1] + src[i + SIZE + 1]
			heights[i] = acc / 16.0


## Selective smoothing: a sample that sticks out from its eight neighbours
## (a spike, a crease, a one-cell step) is pulled toward their average, while
## broad slopes and flat ground are left alone. Rows run in parallel.
func _relax() -> void:
	var src := heights
	_rows.resize(SIZE)
	var task := WorkerThreadPool.add_group_task(_relax_row.bind(src), SIZE, -1, true, "beyond relax")
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out := PackedFloat32Array()
	out.resize(SIZE * SIZE)
	for zi in SIZE:
		var row: PackedFloat32Array = _rows[zi]
		for xi in SIZE:
			out[zi * SIZE + xi] = row[xi]
	_rows.clear()
	heights = out


func _relax_row(zi: int, src: PackedFloat32Array) -> void:
	var row := PackedFloat32Array()
	row.resize(SIZE)
	var o := zi * SIZE
	for xi in SIZE:
		row[xi] = src[o + xi]
	if zi > 0 and zi < SIZE - 1:
		for xi in range(1, SIZE - 1):
			var i := o + xi
			var avg := (src[i - 1] + src[i + 1] + src[i - SIZE] + src[i + SIZE]) * 0.17 \
				+ (src[i - SIZE - 1] + src[i - SIZE + 1] + src[i + SIZE - 1] + src[i + SIZE + 1]) * 0.08
			var d := src[i] - avg
			var k := clampf((absf(d) - 0.6) / 5.0, 0.0, 0.55)
			row[xi] = src[i] - d * k
	_rows_lock.lock()
	_rows[zi] = row
	_rows_lock.unlock()


func _generate_row(zi: int) -> void:
	var h := PackedFloat32Array()
	var g := PackedByteArray()
	var r := PackedByteArray()
	var b := PackedByteArray()
	h.resize(SIZE)
	g.resize(SIZE * 3)
	r.resize(SIZE * 3)
	b.resize(SIZE)
	var z := zi * SPACING - HALF
	for xi in SIZE:
		var x := xi * SPACING - HALF
		var s := sample(x, z)
		h[xi] = s[0]
		b[xi] = s[1]
		var gc: Color = s[2]
		var rc: Color = s[3]
		g[xi * 3] = gc.r8; g[xi * 3 + 1] = gc.g8; g[xi * 3 + 2] = gc.b8
		r[xi * 3] = rc.r8; r[xi * 3 + 1] = rc.g8; r[xi * 3 + 2] = rc.b8
	_rows_lock.lock()
	_rows[zi] = [h, g, r, b]
	_rows_lock.unlock()


## Returns the climate (temperature, moisture), both roughly -1..1.
## Temperature also rises from west to east so every biome appears.
func climate(x: float, z: float) -> Vector2:
	var t := _n_temp.get_noise_2d(x, z) * 1.5 + x / HALF * 0.55
	var m := _n_moist.get_noise_2d(x, z) * 1.5 - z / HALF * 0.25
	return Vector2(clampf(t, -1.2, 1.2), clampf(m, -1.2, 1.2))


## [height, dominant biome, ground colour, rock colour] at a world position.
func sample(x: float, z: float) -> Array:
	var cl := climate(x, z)
	var weights := PackedFloat32Array()
	weights.resize(8)
	var total := 0.0
	var best := 0
	for i in 8:
		var d2 := cl.distance_squared_to(BIOME_CENTERS[i])
		var w := exp(-d2 / 0.085)
		weights[i] = w
		total += w
		if w > weights[best]:
			best = i
	if total < 1e-6:
		weights[best] = 1.0
		total = 1.0

	# Domain warp: ranges, valleys and rivers bend and meander.
	var wx := x + _n_warp.get_noise_2d(x, z) * 160.0
	var wz := z + _n_warp.get_noise_2d(x + 5200.0, z - 3100.0) * 160.0
	var base := _n_base.get_noise_2d(wx, wz) * 1.4
	var ridge := clampf((_n_ridge.get_noise_2d(wx, wz) + 1.0) * 0.5, 0.0, 1.0)
	var mask := clampf(_n_mask.get_noise_2d(wx, wz) * 1.6 + 0.5, 0.0, 1.0)
	var detail := _n_detail.get_noise_2d(x, z)
	var hills := _n_hills.get_noise_2d(wx, wz)

	var h := 0.0
	var gc := Color(0, 0, 0)
	var rc := Color(0, 0, 0)
	for i in 8:
		var w := weights[i] / total
		if w < 0.01:
			continue
		h += w * _biome_height(i, x, z, base, ridge, mask, detail, hills)
		gc += GROUND_COLORS[i] * w
		rc += ROCK_COLORS[i] * w

	# Long escarpments that cut across every biome except the marsh. Every few
	# hundred metres one eases into a slope you can walk up.
	var ease_out := smoothstep(-0.05, 0.25, _n_gentle.get_noise_2d(x, z))
	var cliff := smoothstep(0.17 - 0.05 * ease_out, 0.215 + 0.11 * ease_out, _n_cliff.get_noise_2d(x, z))
	h += cliff * 38.0 * (1.0 - weights[Biome.MIREFEN] / total)

	# Mountain ring on the west, north and east edges.
	var e := minf(minf(x + HALF, HALF - x), z + HALF)
	var ring := 1.0 - clampf(e / 320.0, 0.0, 1.0)

	# Rivers: winding channels through the lowlands, cut below sea level so
	# the lake water fills them, inside a wider, gentle valley. On higher
	# ground they fade into dry gullies (their sources).
	var rv := absf(_n_river.get_noise_2d(wx * 0.9 + 400.0, wz))
	var low := smoothstep(42.0, 16.0, h) * (1.0 - ring) * smoothstep(260.0, 420.0, HALF - z)
	low *= 1.0 - weights[Biome.FROSTPEAKS] / total * 0.7
	var valley := smoothstep(0.085, 0.022, rv) * low
	var channel := smoothstep(0.03, 0.013, rv) * low
	h = lerpf(h, minf(h, h * 0.35 + 1.5), valley)
	h = lerpf(h, -2.4 + detail * 0.4, channel)
	h += ring * ring * (380.0 + 240.0 * ridge)

	# The back of the Wall: a sheer face along the south edge.
	var to_wall := HALF - z
	var wall := smoothstep(70.0, 10.0, to_wall)
	h = lerpf(h, WALL_HEIGHT + detail * 25.0, wall)

	# Snow on high ground; lower in the cold north-west.
	var snowline := 210.0 + cl.x * 90.0
	var snow := smoothstep(snowline - 25.0, snowline + 25.0, h)
	snow = maxf(snow, weights[Biome.FROSTPEAKS] / total * smoothstep(25.0, 70.0, h))
	gc = gc.lerp(SNOW, snow)
	rc = rc.lerp(SNOW, snow * 0.35)
	# Sandy shores.
	var shore := smoothstep(3.0, 0.5, h) * (1.0 - snow)
	gc = gc.lerp(SAND, shore * 0.6)
	return [h, best, gc, rc]


func _biome_height(i: int, x: float, z: float, base: float, ridge: float, mask: float, detail: float, hills: float) -> float:
	match i:
		Biome.VALE:
			return 7.0 + base * 15.0 + hills * 7.0 + detail * 1.2
		Biome.DEEPWOOD:
			return 12.0 + base * 28.0 + hills * 9.0 + detail * 2.5
		Biome.FROSTPEAKS:
			return 45.0 + base * 35.0 + pow(ridge, 2.2) * 380.0 * (0.45 + 0.55 * mask) + detail * 3.0
		Biome.BADLANDS:
			# Flat-topped mesas with rounded rims and wide, sloping risers: a
			# riser narrower than a few grid cells turns into a row of teeth.
			var mesa := 22.0 + base * 34.0 + _n_mesa.get_noise_2d(x, z) * 52.0
			var hb := _terrace(mesa, 16.0, 0.62)
			# Canyons: flat floors and steep but continuous walls.
			var c := absf(_n_canyon.get_noise_2d(x, z))
			hb -= smoothstep(0.1, 0.035, c) * 44.0
			return hb + detail * 1.2
		Biome.MIREFEN:
			return -2.5 + base * 5.0 + detail * 1.2
		Biome.ASHEN:
			return 14.0 + base * 18.0 + pow(ridge, 3.0) * 240.0 * (0.4 + 0.6 * mask) + absf(detail) * 7.0
		Biome.SHIMMER:
			return 14.0 + base * 22.0 + hills * 8.0 + detail * 1.5
		Biome.HIGHLANDS:
			return _terrace(48.0 + base * 55.0 + ridge * 80.0 * mask, 22.0, 0.45) + detail * 2.0
	return 0.0


## Flat steps with sloping risers: `steep` is the fraction of each step that
## rises. The riser is an S-curve, so rims and feet are rounded, not creased.
static func _terrace(h: float, step: float, steep: float) -> float:
	var lo := floorf(h / step) * step
	var f := (h - lo) / step
	var t := clampf((f - (1.0 - steep)) / steep, 0.0, 1.0)
	t = t * t * t * (t * (t * 6.0 - 15.0) + 10.0)  # smootherstep
	return lo + t * step


# --- Queries ------------------------------------------------------------

## Terrain height at a world position (bilinear).
func height_at(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / SPACING, 0.0, SIZE - 1.001)
	var fz := clampf((z + HALF) / SPACING, 0.0, SIZE - 1.001)
	var xi := int(fx)
	var zi := int(fz)
	var tx := fx - xi
	var tz := fz - zi
	var i := zi * SIZE + xi
	var a := lerpf(heights[i], heights[i + 1], tx)
	var b := lerpf(heights[i + SIZE], heights[i + SIZE + 1], tx)
	return lerpf(a, b, tz)


func biome_at(x: float, z: float) -> int:
	var xi := clampi(roundi((x + HALF) / SPACING), 0, SIZE - 1)
	var zi := clampi(roundi((z + HALF) / SPACING), 0, SIZE - 1)
	return biome[zi * SIZE + xi]


## Whether the ground lies white here (the snow line, Frostpeaks).
func snow_at(x: float, z: float) -> bool:
	var i := (clampi(roundi((z + HALF) / SPACING), 0, SIZE - 1) * SIZE + clampi(roundi((x + HALF) / SPACING), 0, SIZE - 1)) * 3
	return i + 2 < ground.size() and mini(ground[i], mini(ground[i + 1], ground[i + 2])) > 196


## Surface normal at a world position.
func normal_at(x: float, z: float) -> Vector3:
	var hl := height_at(x - SPACING, z)
	var hr := height_at(x + SPACING, z)
	var hd := height_at(x, z - SPACING)
	var hu := height_at(x, z + SPACING)
	return Vector3(hl - hr, 2.0 * SPACING, hd - hu).normalized()


# --- Cache --------------------------------------------------------------

static func cache_path() -> String:
	return "user://beyond_cache_v%d_%d_%s.bin" % [VERSION, SEED, passes_key()]


## Changes whenever the passes are baked again, so nothing kept from the land
## as it was before gets used.
static func passes_key() -> String:
	return FileAccess.get_md5(PASSES).left(8)


func save_cache() -> void:
	var f := FileAccess.open_compressed(cache_path(), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	f.store_var(heights)
	f.store_var(ground)
	f.store_var(rock)
	f.store_var(biome)
	f.store_var(arrivals)


func load_cache() -> bool:
	if not FileAccess.file_exists(cache_path()):
		return false
	var f := FileAccess.open_compressed(cache_path(), FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return false
	heights = f.get_var()
	ground = f.get_var()
	rock = f.get_var()
	biome = f.get_var()
	arrivals = f.get_var()
	return heights.size() == SIZE * SIZE and biome.size() == SIZE * SIZE and arrivals.size() == BeyondTravel.SPAWNS.size()


## Loads from cache or generates (and caches). Returns true if generated.
func load_or_generate() -> bool:
	if load_cache():
		return false
	generate()
	save_cache()
	return true


## Nearest reasonably flat, dry spot to `xz` within `radius` metres.
func find_flat(xz: Vector2, radius: float = 120.0, min_height: float = 2.0) -> Vector2:
	var best := xz
	var best_score := -INF
	var steps := int(radius / 8.0)
	for dx in range(-steps, steps + 1):
		for dz in range(-steps, steps + 1):
			var q := xz + Vector2(dx, dz) * 8.0
			var h := height_at(q.x, q.y)
			if h < min_height:
				continue
			var score := 0.0
			for a in 8:
				var o := Vector2.from_angle(a * TAU / 8.0) * 10.0
				score -= absf(height_at(q.x + o.x, q.y + o.y) - h)
				# Penalise any steep patch close by (cliff edges, ridges).
				score -= maxf(0.0, 0.92 - normal_at(q.x + o.x * 0.5, q.y + o.y * 0.5).y) * 40.0
			score -= q.distance_to(xz) * 0.02
			if score > best_score:
				best_score = score
				best = q
	return best
