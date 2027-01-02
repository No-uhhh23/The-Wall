class_name BeyondWorldGen
extends RefCounted
## Builds the height, colour and biome data for the land beyond the wall.
##
## The heart of it is a grid of SIZE x ROWS height samples, SPACING metres apart:
## about 4 km from west to east and 8 km from south to north. North is -Z. The back
## of the Wall runs along the south edge (+Z = HALF). On every other side the grid
## passes into BeyondRim (`rim`): lakes, capes and the round rim of the mountain
## the world stands on. height_at() and biome_at() answer for both.
##
## It comes in two halves (docs/BIGGER_BEYOND.md). South of -HALF lies the old
## land, unchanged since the game's first version. North of it, past the
## Hushback Mountains and their three passes, lies the land added in Dec 2026:
## its regions are laid out by hand (NORTH_SITES), not by climate.
##
## Biomes come from two smooth noise fields, "temperature" and "moisture".
## Every sample blends the heights and colours of the nearby biomes, so
## borders are gradual. Long cliff bands, ridged mountain ranges and terraced
## mesas give the rock faces.
##
## Everything is deterministic from SEED: change SEED for a new world.
## Bump VERSION whenever the formulas change so stale caches are ignored.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const VERSION := 31
const SEED := 20261216
const SIZE := 1025                       # samples per side (2^n + 1 for Jolt)
const SPACING := 4.0                     # metres between samples
const HALF := (SIZE - 1) * SPACING * 0.5 # 2048 m from the origin to the west, east and south edges
const ROWS := 2049                       # samples from north to south
const NORTH := (ROWS - 1) * SPACING - HALF # 6144 m from the origin to the north edge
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
	"Windhallow": [Vector2(4418, -1376), 74.0, 1.571],          # on the brink of the world, beside an eastern fall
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

enum Biome { VALE, DEEPWOOD, FROSTPEAKS, BADLANDS, MIREFEN, ASHEN, SHIMMER, HIGHLANDS,
	EVERFALL, SALTMIRROR, NIGHTFOLD, SHORE }
const BIOMES := 12

const BIOME_NAMES := [
	"The Verdant Vale", "The Deepwood", "The Frostpeaks", "The Sunscar Badlands",
	"The Mirefen", "The Ashen Reach", "The Shimmerglass Wilds", "The Stonehorn Highlands",
	"The Everfall", "The Saltmirror", "The Nightfold", "The Wreckers' Shore",
]
## For whatever the new regions have none of their own of (loot tables): the old one they are nearest to.
const KIN := [0, 1, 2, 3, 4, 5, 6, 7, Biome.DEEPWOOD, Biome.SHIMMER, Biome.MIREFEN, Biome.FROSTPEAKS]
## Where the first eight sit in (temperature, moisture) space, both -1..1.
const BIOME_CENTERS := [
	Vector2(0.05, 0.05), Vector2(-0.05, 0.7), Vector2(-0.85, 0.0), Vector2(0.8, -0.65),
	Vector2(0.5, 0.75), Vector2(0.85, 0.2), Vector2(-0.4, -0.85), Vector2(-0.5, 0.45),
]
const GROUND_COLORS := [
	Color(0.43, 0.54, 0.28), Color(0.22, 0.35, 0.18), Color(0.55, 0.60, 0.60), Color(0.74, 0.57, 0.41),
	Color(0.30, 0.36, 0.20), Color(0.21, 0.20, 0.19), Color(0.50, 0.57, 0.55), Color(0.50, 0.56, 0.37),
	Color(0.50, 0.41, 0.24), Color(0.64, 0.61, 0.58), Color(0.13, 0.15, 0.24), Color(0.36, 0.40, 0.33),
]
const ROCK_COLORS := [
	Color(0.53, 0.50, 0.45), Color(0.34, 0.35, 0.31), Color(0.44, 0.47, 0.53), Color(0.65, 0.43, 0.31),
	Color(0.30, 0.30, 0.24), Color(0.13, 0.11, 0.11), Color(0.50, 0.51, 0.55), Color(0.50, 0.47, 0.43),
	Color(0.47, 0.40, 0.34), Color(0.74, 0.70, 0.68), Color(0.17, 0.18, 0.27), Color(0.19, 0.19, 0.21),
]
const SNOW := Color(0.93, 0.95, 1.0)
const SAND := Color(0.76, 0.70, 0.52)

# --- The new land in the north ------------------------------------------------

## The passes through the Hushback Mountains: where each crosses z = -HALF, and
## the half width of its floor (m). The walls climb over the next PASS_WALL m.
const PASSES_NORTH := [[-1560.0, 30.0], [-180.0, 24.0], [760.0, 44.0]]
const PASS_WALL := 130.0
## Region cores: [biome, centre, radius]. The nearest core (measured from its
## rim, along bent lines) wins; borders blend over NORTH_BLEND metres.
const NORTH_SITES := [
	[Biome.EVERFALL, Vector2(-1350, -2700), 480.0], [Biome.EVERFALL, Vector2(-700, -2900), 520.0],
	[Biome.EVERFALL, Vector2(-50, -2900), 480.0], [Biome.EVERFALL, Vector2(430, -3000), 330.0],
	[Biome.MIREFEN, Vector2(780, -2560), 300.0],
	[Biome.SALTMIRROR, Vector2(1480, -2800), 330.0], [Biome.SALTMIRROR, Vector2(1150, -3500), 620.0],
	[Biome.SALTMIRROR, Vector2(760, -4150), 420.0],
	[Biome.BADLANDS, Vector2(1530, -4420), 360.0],
	[Biome.NIGHTFOLD, Vector2(-1400, -3850), 480.0], [Biome.NIGHTFOLD, Vector2(-850, -4250), 540.0],
	[Biome.NIGHTFOLD, Vector2(-150, -4150), 420.0],
]
const NORTH_BLEND := 42.0
const SHORE_LINE := -4860.0              # the Wreckers' Shore begins about here
const COAST := -5450.0                   # and the sea here
## Islands off the coast: [centre, radius at the waterline, height].
const ISLES := [
	[Vector2(820, -5800), 95.0, 14.0], [Vector2(-300, -5900), 58.0, 21.0], [Vector2(-1020, -5800), 74.0, 11.0],
	[Vector2(1560, -5890), 82.0, 27.0], [Vector2(240, -5830), 40.0, 9.0], [Vector2(-1640, -5830), 60.0, 32.0],
]
## The sandbar out to Widow's Light: wading depth, from the beach to the island.
const SANDBAR_X := 820.0

var heights := PackedFloat32Array()
var ground := PackedByteArray()   # RGB per sample
var rock := PackedByteArray()     # RGB per sample
var biome := PackedByteArray()    # dominant Biome per sample
## Where each BeyondTravel spawn stands and which way it faces: key -> [Vector3, yaw].
## Settled before the ground there is levelled, so ask here, not find_flat().
var arrivals := {}

var rim := BeyondRim.new()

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
	rim.unfold()
	_rows.resize(ROWS)
	var task := WorkerThreadPool.add_group_task(Pace.primed(_generate_row, ROWS, "beyond terrain"), ROWS, Pace.crew(), true, "beyond terrain")
	WorkerThreadPool.wait_for_group_task_completion(task)
	heights = PackedFloat32Array()
	ground = PackedByteArray()
	rock = PackedByteArray()
	biome = PackedByteArray()
	for row: Array in _rows:
		heights.append_array(row[0])
		ground.append_array(row[1])
		rock.append_array(row[2])
		biome.append_array(row[3])
	_rows.clear()
	_soften_terraces()
	# Two relax passes take the 4 m "sawtooth" off ridges and cliff lips.
	_relax()
	_relax()
	for c: String in CASTLES:
		_raise_castle_hill(CASTLES[c][0], CASTLES[c][1], CASTLES[c][2])
	_shape_places()
	_summer_under_the_wave()
	_by_rows(_break_row, "beyond cliffs")
	for k in 4:
		_by_rows(_round_row, "beyond hills")
	if passes:
		_cut_ways()
	_find_arrivals()
	if passes:
		for s: StringName in arrivals:
			_level_gate(arrivals[s][0], arrivals[s][1])
			_open_view(s, arrivals[s][0], arrivals[s][1])
		_lions_seat()
	_own_ground(&"verdant_gate", Biome.VALE, 78.0)
	_even_seams()
	rim.build(self, passes)
	rim.fold()


## The mountain stood halfway through the lion of the mesa (gate_sights.gd): cut back, so that it sits free against the sky.
func _lions_seat() -> void:
	var gate: Vector3 = arrivals[&"sunscar_mesa"][0]
	var at := gate + Basis(Vector3.UP, arrivals[&"sunscar_mesa"][1]) * Vector3(17.0, 0, -134.0)
	const REACH := 130.0
	for zi in range(maxi(int((at.z + NORTH - REACH) / SPACING), 0), mini(int((at.z + NORTH + REACH) / SPACING) + 1, ROWS - 1)):
		for xi in range(maxi(int((at.x + HALF - REACH) / SPACING), 0), mini(int((at.x + HALF + REACH) / SPACING) + 1, SIZE - 1)):
			var x := xi * SPACING - HALF
			var z := zi * SPACING - NORTH
			var off := Vector2(x - at.x, z - at.z).length() + 9.0 * _n_detail.get_noise_2d(x * 1.3, z * 1.3)
			if off < REACH:
				var i := zi * SIZE + xi
				heights[i] = minf(heights[i], lerpf(gate.y + 1.0 + 0.012 * pow(maxf(off - 38.0, 0.0), 2.0), heights[i], smoothstep(95.0, REACH, off)))


## The neighbour's ground reached over this gate: one stepped out of the green vale onto silver sage. The hills stay as they are.
func _own_ground(spawn: StringName, own: int, reach: float) -> void:
	if not arrivals.has(spawn):
		return
	var at: Vector3 = arrivals[spawn][0]
	var paint := ground.duplicate()
	var out := Basis(Vector3.UP, arrivals[spawn][1]) * Vector3(0, 0, -120.0)      # its own colours lie ahead
	for zi in range(maxi(int((at.z + NORTH - reach * 1.4) / SPACING), 0), mini(int((at.z + NORTH + reach * 1.4) / SPACING) + 1, ROWS - 1)):
		for xi in range(maxi(int((at.x + HALF - reach * 1.4) / SPACING), 0), mini(int((at.x + HALF + reach * 1.4) / SPACING) + 1, SIZE - 1)):
			var x := xi * SPACING - HALF
			var z := zi * SPACING - NORTH
			var i := zi * SIZE + xi
			if biome[i] == own or Vector2(x - at.x, z - at.z).length() > reach * (1.0 + 0.35 * _n_detail.get_noise_2d(x, z)):
				continue
			var from := index_at(x + out.x, z + out.z)
			for step in 5:
				if biome[from] == own:
					break
				from = index_at(x + out.x * (1.0 + 0.2 * step), z + out.z * (1.0 + 0.2 * step))
			biome[i] = own
			for k in 3:
				ground[i * 3 + k] = paint[from * 3 + k]


## The ways through, and the ground made level for what stands on it.
func _cut_ways() -> void:
	_carve_passes()
	_level_places()
	_level_pad(BeyondPlaces.WAVE_DOOR, BeyondPlaces.WAVE_DOOR_HEIGHT, 50.0, 60.0, 0.3)   # leaves room for its roads
	_wave_road(13.0, 0.0)
	_level_pad(BeyondPlaces.WAVE_HALL, BeyondPlaces.WAVE_HALL_HEIGHT, 50.0, 40.0, 0.6)
	for c: String in CASTLES:   # no way through may nibble at a castle's own ground
		_raise_castle_hill(CASTLES[c][0], CASTLES[c][1], CASTLES[c][2], true)


## The ground outside has a height every 8 m: along its seam ours runs straight between those.
func _even_seams() -> void:
	for zi in range(1, ROWS - 1, 2):
		for xi: int in [0, SIZE - 1]:
			var i := zi * SIZE + xi
			heights[i] = (heights[i - SIZE] + heights[i + SIZE]) * 0.5
	for xi in range(1, SIZE - 1, 2):
		heights[xi] = (heights[xi - 1] + heights[xi + 1]) * 0.5


## Where one comes out of each gate and which way one looks, as once found by _find_arrivals(). Kept, so that a
## small change of the hills moves no gate. (Take a line out to have its spot looked for again.)
const ARRIVE := {
	&"amber_meadow": [Vector2(953.000, -457.000), 0.4471],
	&"ashen_verge": [Vector2(1397.000, 503.000), 3.5814],
	&"cinder_hollow": [Vector2(464.000, -871.000), 5.2701],
	&"deepwood_hollow": [Vector2(-568.000, -1160.000), -2.9481],
	&"frostpeak_ledge": [Vector2(-1030.000, -431.000), 0.9127],
	&"glasswind_steppe": [Vector2(-345.000, -158.000), 0.8795],
	&"highcrag_pass": [Vector2(-393.000, -1686.000), -3.9598],
	&"mirefen_shallows": [Vector2(1192.000, -1478.000), 2.4629],
	&"old_root_grove": [Vector2(24.000, -1718.000), 2.0804],
	&"redrock_canyon": [Vector2(455.000, 1566.000), -1.2880],
	&"shimmer_glade": [Vector2(-1215.000, 1564.000), -3.0167],
	&"southmarch_fields": [Vector2(1591.000, 1680.000), 3.6380],
	&"stonehorn_rise": [Vector2(-442.000, 439.000), -0.2652],
	&"sunken_fen": [Vector2(1512.000, 1073.000), 0.6918],
	&"sunscar_mesa": [Vector2(1316.000, 81.000), 1.5093],
	&"verdant_gate": [Vector2(-1099.000, 420.000), -2.7766],
	# In the north each looks across a trail that was there before it (BeyondTrails.gather_places leaves them out).
	&"everfall": [Vector2(-1237.381, -2641.438), 2.2267],
	&"saltmirror": [Vector2(971.579, -4310.719), -2.3473],
	&"nightfold": [Vector2(-877.345, -4641.272), -1.4569],
	&"wreckers_shore": [Vector2(-1482.288, -5017.881), 0.5533],
}


func _find_arrivals() -> void:
	arrivals = {}
	for s: StringName in BeyondTravel.SPAWNS:
		if ARRIVE.has(s):
			var at: Vector2 = ARRIVE[s][0]
			arrivals[s] = [Vector3(at.x, height_at(at.x, at.y), at.y), ARRIVE[s][1]]
			continue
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
	var cz := roundi((gate.z + NORTH) / SPACING)
	var n := int(REACH / SPACING)
	for zi in range(maxi(cz - n, 0), mini(cz + n, ROWS - 1) + 1):
		for xi in range(maxi(cx - n, 0), mini(cx + n, SIZE - 1) + 1):
			var w := Vector3(xi * SPACING - HALF - gate.x, 0, zi * SPACING - NORTH - gate.z)
			var p := Vector2(-w.dot(out.x), -w.dot(out.z))   # the gate looks back at the spawn
			var off := (p - p.clamp(GATE_PAD.position, GATE_PAD.end)).length()
			# One cell more: the ground between samples has to be level too.
			var d := maxf(off - SPACING, 0.0)
			var bank := 0.35 * d + 0.03 * d * d
			var i := zi * SIZE + xi
			heights[i] = clampf(heights[i], y - bank, y + bank)


## The court lies on a lip and the land falls away before it, so that the first look out goes far:
## a shallow vale, 70 m of it, opening like a fan. Only ever takes ground away.
func _open_view(spawn: StringName, pos: Vector3, yaw: float) -> void:
	if spawn == &"glasswind_steppe":
		_open_vale(pos, yaw)
		return
	var out := Basis(Vector3.UP, yaw)
	const REACH := 130
	var cx := roundi((pos.x + HALF) / SPACING)
	var cz := roundi((pos.z + NORTH) / SPACING)
	var n := int(REACH / SPACING)
	# In the fen by the lake it sinks right into the water: hummocks, black channels, and the trails on dry banks.
	var fen := pos.y < 8.0 and spawn == &"mirefen_shallows"
	var ways := _ways_near(Vector2(pos.x, pos.z), REACH + 20.0) if fen else []
	for zi in range(maxi(cz - n, 0), mini(cz + n, ROWS - 1) + 1):
		for xi in range(maxi(cx - n, 0), mini(cx + n, SIZE - 1) + 1):
			var w := Vector3(xi * SPACING - HALF - pos.x, 0, zi * SPACING - NORTH - pos.z)
			var ahead := -w.dot(out.z)
			if ahead < 12.0:
				continue
			if fen:
				var here := Vector2(w.x + pos.x, w.z + pos.z)
				var way := INF
				for e: Array in ways:
					way = minf(way, Geometry2D.get_closest_point_to_segment(here, e[0], e[1]).distance_to(here))
				var bed := -0.6 + 1.7 * _n_detail.get_noise_2d(w.x * 2.6, w.z * 2.6)
				bed = lerpf(maxf(bed, 0.8), bed, smoothstep(4.0, 9.0, way))
				var by := maxf(absf(w.dot(out.x)) - 26.0 - minf(ahead * 0.5, 22.0), 0.0)
				bed = lerpf(pos.y, bed, smoothstep(13.0, 25.0, ahead)) + 0.3 * by + 0.03 * by * by + 0.16 * maxf(ahead - 96.0, 0.0)
				heights[zi * SIZE + xi] = minf(heights[zi * SIZE + xi], bed)
				continue
			var side := maxf(absf(w.dot(out.x) + 5.0 * sin(ahead * 0.045)) - 9.0 - ahead * 0.32, 0.0)
			var floor_ := pos.y - 3.4 * smoothstep(12.0, 38.0, ahead) - 0.035 * maxf(ahead - 38.0, 0.0)
			floor_ += 0.30 * maxf(ahead - 78.0, 0.0) + 0.22 * side + 0.012 * side * side
			floor_ += _n_detail.get_noise_2d(w.x * 1.7, w.z * 1.7) * 0.9 * smoothstep(16.0, 34.0, ahead)
			var i := zi * SIZE + xi
			heights[i] = minf(heights[i], maxf(floor_, minf(pos.y - 0.5, 4.8)))


## Before the first gate one enters: a ledge, a deep vale below it with a river of light, and a gap in the
## mountains behind, so that the Weeper (gate_sights.gd) stands against the sky. River: metres ahead of the gate and
## to its right, and half the water's width; the first two lie about her feet.
const LIGHT_RIVER: Array[Vector3] = [Vector3(108, 51, 25), Vector3(92, 44, 25), Vector3(75, 28, 9), Vector3(66, 11, 4.5), Vector3(63, -5, 3.6), Vector3(56, -15, 3.4), Vector3(48, -12, 3.6),
	Vector3(43, -1, 4.0), Vector3(43, 12, 4.4), Vector3(47, 24, 5.0), Vector3(48, 38, 7.0), Vector3(47, 47, 9.0)]
const LIGHT_LEVEL := 4.55
## The vale, and the opening through the ridge to the lake and the mountains behind it: ahead, right, half its width.
const VALE: Array[Vector3] = [Vector3(30, 6, 22), Vector3(62, 16, 32), Vector3(98, 34, 44), Vector3(150, 40, 34), Vector3(215, 50, 27), Vector3(300, 70, 32), Vector3(400, 94, 44), Vector3(490, 118, 66)]
## The stair down from the ledge: 30 steps, 9 m down over 18 m (models/beyond/wonder_broken_stair).
const STAIR_TOP := Vector2(15.5, 2.0)      # (ahead, right)
const STAIR_TURN := 0.30                    # to the right of straight ahead

## How far (x, z) is from the river's edge, below 0 in the water.
func river_edge(x: float, z: float) -> float:
	var at: Vector3 = arrivals[&"glasswind_steppe"][0]
	var l := Basis(Vector3.UP, float(arrivals[&"glasswind_steppe"][1])).inverse() * Vector3(x - at.x, 0, z - at.z)
	return _off_river(Vector2(-l.z, l.x))


static func _off_river(p: Vector2) -> float:
	return _off_line(p, LIGHT_RIVER).x


## How far a point (ahead, right) is from the edge of a course, below 0 inside it, and how far along it (in its own points).
static func _off_line(p: Vector2, line: Array[Vector3]) -> Vector2:
	var least := Vector2(INF, 0)
	for i in line.size() - 1:
		var a := Vector2(line[i].x, line[i].y)
		var ab := Vector2(line[i + 1].x, line[i + 1].y) - a
		var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
		var d := p.distance_to(a + ab * t) - lerpf(line[i].z, line[i + 1].z, t)
		if d < least.x:
			least = Vector2(d, i + t)
	return least


func _open_vale(pos: Vector3, yaw: float) -> void:
	var out := Basis(Vector3.UP, yaw)
	const REACH := 620.0
	var n := int(REACH / SPACING)
	var cx := roundi((pos.x + HALF) / SPACING)
	var cz := roundi((pos.z + NORTH) / SPACING)
	for zi in range(maxi(cz - n, 0), mini(cz + n, ROWS - 1) + 1):
		for xi in range(maxi(cx - n, 0), mini(cx + n, SIZE - 1) + 1):
			var w := Vector3(xi * SPACING - HALF - pos.x, 0, zi * SPACING - NORTH - pos.z)
			var ahead := -w.dot(out.z)
			if ahead < 13.0:
				continue
			var right := w.dot(out.x)
			var p := Vector2(ahead, right)
			var off := _off_line(p, VALE)
			var side := maxf(off.x + 6.0 * sin(ahead * 0.05 + right * 0.03), 0.0)
			if side > 150.0:
				continue
			var gap := smoothstep(2.6, 4.0, off.y)      # past the vale the walls stand steeper, and the floor sinks to the lake
			var rough := _n_detail.get_noise_2d(w.x * 1.7, w.z * 1.7)
			var bed := pos.y - 9.0 * smoothstep(14.0, 24.0, ahead + rough * 2.0) + rough * 0.8 * smoothstep(16.0, 34.0, ahead)
			var steps := (p - STAIR_TOP).rotated(-STAIR_TURN)
			bed = lerpf(minf(pos.y - 0.45 * smoothstep(-0.5, 4.5, steps.x) - 0.5 * clampf(steps.x, 0.0, 18.0), bed + 3.0), bed, smoothstep(3.2, 7.0, absf(steps.y)) if steps.x < 21.0 else 1.0)
			bed += -3.4 * smoothstep(4.0, 7.0, off.y) + rough * 2.0 * gap
			bed += lerpf(0.30 * side + 0.014 * side * side, 0.55 * side + 0.030 * side * side, gap)
			bed = maxf(bed, lerpf(LIGHT_LEVEL + 0.45, 1.6, smoothstep(4.0, 7.0, off.y)))
			bed = lerpf(LIGHT_LEVEL - 0.75, bed, smoothstep(-2.5, 5.0, _off_river(Vector2(ahead, right))))
			var i := zi * SIZE + xi
			heights[i] = minf(heights[i], bed)


## The stretches of trail within `reach` of a place, as [from, to].
static func _ways_near(p: Vector2, reach: float) -> Array:
	var out := []
	var stored = JSON.parse_string(FileAccess.get_file_as_string("res://scripts/beyond/beyond_trails_baked.json"))
	for e: Dictionary in (stored.edges if stored is Dictionary else []):
		var raw: Array = e.p
		for i in range(2, raw.size() - 1, 2):      # (tenths of a metre: x, z, x, z ...)
			var to := Vector2(raw[i], raw[i + 1]) * 0.1
			if to.distance_to(p) < reach:
				out.append([Vector2(raw[i - 2], raw[i - 1]) * 0.1, to])
	return out


## The hill a castle stands on (see CASTLES). only_top: just the level top
## and the slope that leads onto it.
func _raise_castle_hill(centre: Vector2, height: float, yaw: float, only_top := false) -> void:
	heights = hill(heights, SIZE, ROWS, Vector2(-HALF, -NORTH), SPACING, centre, height, yaw, only_top, height_at)


## The same on any grid of heights (the squares, and BeyondRim's): `wide` x `deep` samples, `sp` metres apart, from the corner `at`; ground(x, z): how high it is there now.
func hill(src: PackedFloat32Array, wide: int, deep: int, at: Vector2, sp: float, centre: Vector2, height: float, yaw: float, only_top: bool, ground: Callable) -> PackedFloat32Array:
	var basis := Basis(Vector3.UP, yaw)
	var y := height - CASTLE_SINK
	var gate_z := CASTLE_PAD.position.y - CASTLE_ROUND
	# The road: along the middle line, never steeper than it can be walked.
	var road := PackedFloat32Array()
	for k in int(CASTLE_ROAD / SPACING) + 2:
		var w := basis * Vector3(0, 0, gate_z - k * SPACING)
		road.append(clampf(ground.call(centre.x + w.x, centre.y + w.z), y - 0.25 * k * SPACING, y + 0.2 * k * SPACING))
	for pass_ in 3:
		for k in range(1, road.size() - 1):
			road[k] = (road[k - 1] + road[k] * 2.0 + road[k + 1]) * 0.25
	var out_ := src.duplicate()
	var n := int((130.0 if only_top else 210.0) / sp)
	var cx := roundi((centre.x - at.x) / sp)
	var cz := roundi((centre.y - at.y) / sp)
	for zi in range(maxi(cz - n, 0), mini(cz + n, deep - 1) + 1):
		for xi in range(maxi(cx - n, 0), mini(cx + n, wide - 1) + 1):
			var w := Vector3(at.x + xi * sp - centre.x, 0, at.y + zi * sp - centre.y)
			var p := Vector2(w.dot(basis.x), w.dot(basis.z))
			var d := maxf((p - p.clamp(CASTLE_PAD.position, CASTLE_PAD.end)).length() - CASTLE_ROUND - sp, 0.0)
			var i := zi * wide + xi
			if only_top:
				# and a slope up to it where a way was cut along its foot
				out_[i] = y if d <= 0.0 else maxf(src[i], y - 0.72 * d)
				continue
			# Ribs and gullies down the sides, so it reads as rock, not a mound.
			var rough := 1.0 + 0.45 * _n_detail.get_noise_2d(w.x * 1.3 + centre.x, w.z * 1.3)
			var bank := (0.72 * d + 0.006 * d * d) * rough
			var h := clampf(src[i], y - bank, y + bank)
			var out := gate_z - p.y      # metres down the road
			if out > -8.0 and out < CASTLE_ROAD:
				var k := clampf(out / SPACING, 0.0, road.size() - 1.001)
				var level := lerpf(road[int(k)], road[int(k) + 1], k - int(k))
				var side := maxf(absf(p.x) - 6.0 - sp, 0.0)
				var edge := 0.5 * side + 0.02 * side * side + maxf(out - CASTLE_ROAD + 30.0, 0.0) * 0.6
				h = clampf(h, level - edge, level + edge)
			out_[i] = h
	return out_


## Cuts the baked passes into the land, so that no valley, plateau or arrival
## point is walled in: a level floor along each line, with banks that steepen
## until they meet the ground as it was.
func _carve_passes() -> void:
	heights = carved(heights, SIZE, ROWS, Vector2(-HALF, -NORTH), SPACING)


## The same for any grid of heights (the squares, and BeyondRim's): `w` x `n`
## samples, `sp` metres apart, from the corner `at`.
static func carved(src: PackedFloat32Array, w: int, n: int, at: Vector2, sp: float) -> PackedFloat32Array:
	var lines = JSON.parse_string(FileAccess.get_file_as_string(PASSES))
	if not lines is Array:
		push_error("Beyond: no passes in %s, some valleys have no way out" % PASSES)
		return src
	# Points bucketed by the rows they touch, so rows can run in parallel.
	var reach := int(PASS_REACH / sp)
	var near: Array[PackedVector3Array] = []
	near.resize(n)
	for line: Array in lines:
		for p: Array in line:
			var v := Vector3(p[0], p[2], p[1])
			var row := roundi((v.z - at.y) / sp)
			for zi in range(maxi(row - reach, 0), mini(row + reach, n - 1) + 1):
				near[zi].append(v)
	var made: Array = []
	made.resize(n)
	var lock := Mutex.new()
	var job := func(zi: int) -> void:
		var row := _carve_row(src.slice(zi * w, (zi + 1) * w), at.x, at.y + zi * sp, sp, near[zi])
		lock.lock()
		made[zi] = row
		lock.unlock()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(Pace.primed(job, n, "beyond passes"), n, Pace.crew(), true, "beyond passes"))
	var out := PackedFloat32Array()
	for row: PackedFloat32Array in made:
		out.append_array(row)
	return out


static func _carve_row(row: PackedFloat32Array, x0: float, z: float, sp: float, pts: PackedVector3Array) -> PackedFloat32Array:
	if pts.is_empty():
		return row
	var closest := PackedFloat32Array()
	var sum := PackedFloat32Array()
	var level := PackedFloat32Array()
	closest.resize(row.size())
	sum.resize(row.size())
	level.resize(row.size())
	closest.fill(INF)
	for p in pts:
		var dz2 := (p.z - z) * (p.z - z)
		var half := sqrt(maxf(PASS_REACH * PASS_REACH - dz2, 0.0))
		for xi in range(maxi(ceili((p.x - half - x0) / sp), 0), mini(floori((p.x + half - x0) / sp), row.size() - 1) + 1):
			var dx := xi * sp + x0 - p.x
			var d2 := dx * dx + dz2
			closest[xi] = minf(closest[xi], d2)
			# Height of the floor here: the nearest points count most.
			var w := 1.0 / ((d2 + 9.0) * (d2 + 9.0))
			sum[xi] += w
			level[xi] += w * p.y
	for xi in row.size():
		if closest[xi] == INF:
			continue
		var d := maxf(sqrt(closest[xi]) - PASS_BED, 0.0)
		var bank := 0.55 * d + 0.03 * d * d
		var floor_h := level[xi] / sum[xi]
		var was := row[xi]
		row[xi] = clampf(was, floor_h - bank, floor_h + bank)
		if sp > SPACING and was < -1.5 and floor_h < 3.0 and row[xi] > was:
			row[xi] = lerpf(row[xi], was, smoothstep(-1.5, -5.0, was))      # you swim the round lakes: no causeway through them
	return row


## One gentle 3x3 blur over the terraced regions (badlands, highlands). Their
## risers cross the 4 m grid at every angle; unblurred, the triangulation
## turns each riser into a row of teeth.
func _soften_terraces() -> void:
	_by_rows(_soften_row, "beyond terraces")


func _soften_row(zi: int, src: PackedFloat32Array) -> void:
	var row := src.slice(zi * SIZE, (zi + 1) * SIZE)
	if zi > 0 and zi < ROWS - 1:
		for xi in range(1, SIZE - 1):
			var i := zi * SIZE + xi
			var b := biome[i]
			if b != Biome.BADLANDS and b != Biome.HIGHLANDS and b != Biome.NIGHTFOLD:
				continue
			var acc := src[i] * 4.0
			acc += (src[i - 1] + src[i + 1] + src[i - SIZE] + src[i + SIZE]) * 2.0
			acc += src[i - SIZE - 1] + src[i - SIZE + 1] + src[i + SIZE - 1] + src[i + SIZE + 1]
			row[xi] = acc / 16.0
	_rows_lock.lock()
	_rows[zi] = row
	_rows_lock.unlock()


## The high, steep faces nobody walks: broken into uneven ledges, with sharp
## ribs running down them, so a mountain is not one smooth dome. Ground gentle
## enough to walk, and the ways through, stay as they are.
func _break_row(zi: int, src: PackedFloat32Array) -> void:
	var row := src.slice(zi * SIZE, (zi + 1) * SIZE)
	if zi > 1 and zi < ROWS - 2:
		var z := zi * SPACING - NORTH
		for xi in range(2, SIZE - 2):
			var i := zi * SIZE + xi
			var h := src[i]
			if h < 34.0:
				continue
			# The gentlest of the slopes round here decides, so the change dies out before a road.
			var steep := INF
			for o: int in [0, -2, 2, -2 * SIZE, 2 * SIZE]:
				var dx := src[i + o + 1] - src[i + o - 1]
				var dz := src[mini(i + o + SIZE, src.size() - 1)] - src[maxi(i + o - SIZE, 0)]
				steep = minf(steep, dx * dx + dz * dz)
			steep = sqrt(steep) / (2.0 * SPACING)
			if steep < 0.75:
				continue
			var x := xi * SPACING - HALF
			if BeyondPlaces.WAVE.has_point(Vector2(x, z)):
				continue
			var w := smoothstep(0.75, 1.25, steep) * smoothstep(34.0, 80.0, h)
			var sway := _n_hills.get_noise_2d(x * 0.8 + 900.0, z * 0.8)
			var tall := 17.0 + 9.0 * _n_gentle.get_noise_2d(x, z + 700.0)
			var ledge := _terrace(h + sway * 16.0, tall, 0.5) - sway * 16.0 - h
			var rib := 0.42 - absf(_n_hills.get_noise_2d(x * 1.7, z * 1.7 - 500.0)) * 1.5
			# On near-walls a ledge would be narrower than the 4 m grid can draw.
			row[xi] = h + w * (ledge * 0.8 * smoothstep(2.3, 1.5, steep) + rib * 15.0)
	_rows_lock.lock()
	_rows[zi] = row
	_rows_lock.unlock()


## Green hills are round: where the ground bends sharply from one 4 m sample to
## the next (a flat-cut top, a straight edge against the sky) it is spread over
## the samples round it. Rock, snow and ash keep their edges, and so do faces too steep to walk.
func _round_row(zi: int, src: PackedFloat32Array) -> void:
	var o := zi * SIZE
	var row := src.slice(o, o + SIZE)
	if zi > 0 and zi < ROWS - 1:
		for xi in range(1, SIZE - 1):
			var i := o + xi
			var b := biome[i]
			if b == Biome.FROSTPEAKS or b == Biome.BADLANDS or b == Biome.ASHEN:
				continue
			var l := src[i - 1]
			var r := src[i + 1]
			var u := src[i - SIZE]
			var d := src[i + SIZE]
			var pull := (l + r + u + d - 4.0 * src[i]) * 0.125 \
				+ (src[i - SIZE - 1] + src[i - SIZE + 1] + src[i + SIZE - 1] + src[i + SIZE + 1] - 4.0 * src[i]) * 0.0625
			var steep := ((r - l) * (r - l) + (d - u) * (d - u)) / 64.0      # squared
			if steep < 2.25:
				row[xi] = src[i] + pull * smoothstep(0.0, 0.15, absf(pull)) * smoothstep(2.25, 1.0, steep)
	_rows_lock.lock()
	_rows[zi] = row
	_rows_lock.unlock()


## Runs `job`(row number, heights as they are) for every row on the worker
## threads and puts the new rows together again.
func _by_rows(job: Callable, what: String) -> void:
	var src := heights
	_rows.resize(ROWS)
	var task := WorkerThreadPool.add_group_task(Pace.primed(job.bind(src), ROWS, what), ROWS, Pace.crew(), true, what)
	WorkerThreadPool.wait_for_group_task_completion(task)
	var out := PackedFloat32Array()
	for row: PackedFloat32Array in _rows:
		out.append_array(row)
	_rows.clear()
	heights = out


## Selective smoothing: a sample that sticks out from its eight neighbours
## (a spike, a crease, a one-cell step) is pulled toward their average, while
## broad slopes and flat ground are left alone. Rows run in parallel.
func _relax() -> void:
	_by_rows(_relax_row, "beyond relax")


func _relax_row(zi: int, src: PackedFloat32Array) -> void:
	var o := zi * SIZE
	var row := src.slice(o, o + SIZE)
	if zi > 0 and zi < ROWS - 1:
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
	var z := zi * SPACING - NORTH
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
	var s := _sample_land(x, z)
	var share := rim.share_at(x, z)
	if share > 0.0:      # towards the edges the lakes and capes of the rim take over
		var h := lerpf(s[0], rim.shape_at(self, x, z), share)
		var b: int = rim.biome_at(x, z) if share > 0.5 else s[1]
		var c := BeyondRim.colours(rim.biome_at(x, z), h, _n_detail.get_noise_2d(x, z))
		s = [h, b, (s[2] as Color).lerp(c[0], share), (s[3] as Color).lerp(c[1], share)]
	s[0] = against_wall(s[0], x, z)
	return s


## The back of the Wall: a sheer face along the south edge.
func against_wall(h: float, x: float, z: float) -> float:
	if z < HALF - 70.0:
		return h
	var there := smoothstep(HALF - 70.0, HALF - 10.0, z) * smoothstep(0.0, 60.0, rim.inside_by(x, z))
	return lerpf(h, WALL_HEIGHT + _n_detail.get_noise_2d(x, z) * 25.0, there)


func _sample_land(x: float, z: float) -> Array:
	if z >= -HALF:
		return _sample_south(x, z)
	var t := smoothstep(-HALF - 20.0, -HALF - 330.0, z)
	if t >= 1.0:
		return _sample_north(x, z)
	# Across the mountains the old land's formulas fade into the new ones.
	var a := _sample_south(x, z)
	var b := _sample_north(x, z)
	return [lerpf(a[0], b[0], t), b[1] if t > 0.5 else a[1], (a[2] as Color).lerp(b[2], t), (a[3] as Color).lerp(b[3], t)]


func _sample_south(x: float, z: float) -> Array:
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

	# Mountains along the north edge.
	# The northern crest wanders and dips, so it never reads as a wall.
	var crest := smoothstep(-1850.0, -1990.0, z)
	var bend := 0.0
	if crest > 0.0:
		bend = _n_cliff.get_noise_2d(x * 1.6 + 1400.0, z * 0.5) * crest
	var e := absf(z + HALF + bend * 130.0)
	var ring := (1.0 - clampf(e / 320.0, 0.0, 1.0)) * (1.0 - _pass_gap(x, z))
	ring *= 1.0 - 0.3 * crest * clampf(_n_mask.get_noise_2d(x * 2.2, z) * 1.6 + 0.4, 0.0, 1.0)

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


## 1 on the floor of a pass through the Hushback Mountains, 0 outside its walls.
func _pass_gap(x: float, z: float) -> float:
	var d := z + HALF
	if d > 330.0 or d < -640.0:
		return 0.0
	var gap := 0.0
	for p: Array in PASSES_NORTH:
		# They wind, so nobody sees right through.
		var mid: float = p[0] + sin(d / 74.0) * 34.0 + _n_detail.get_noise_2d(d, p[0]) * 9.0
		var side := absf(x - mid) - float(p[1]) - _n_detail.get_noise_2d(x * 1.5, z * 1.5) * 10.0
		gap = maxf(gap, 1.0 - smoothstep(0.0, PASS_WALL, side))
	return gap


## [height, dominant biome, ground colour, rock colour] in the new land.
func _sample_north(x: float, z: float) -> Array:
	# Region weights: nearest core along bent lines, so no border is a circle.
	var bx := x + _n_warp.get_noise_2d(x * 1.7, z * 1.7) * 210.0
	var bz := z + _n_warp.get_noise_2d(x * 1.7 - 2900.0, z * 1.7 + 700.0) * 210.0
	var near := PackedFloat32Array()
	near.resize(BIOMES)
	near.fill(INF)
	for c: Array in NORTH_SITES:
		var k: int = c[0]
		near[k] = minf(near[k], Vector2(bx, bz).distance_to(c[1]) - float(c[2]))
	near[Biome.SHORE] = bz - SHORE_LINE
	var first := INF
	var best := 0
	for i in BIOMES:
		if near[i] < first:
			first = near[i]
			best = i
	var weights := PackedFloat32Array()
	weights.resize(BIOMES)
	var total := 0.0
	for i in BIOMES:
		var w := exp((first - near[i]) / NORTH_BLEND) if near[i] < INF else 0.0
		weights[i] = w if w > 0.02 else 0.0
		total += weights[i]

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
	for i in BIOMES:
		if weights[i] == 0.0:
			continue
		weights[i] /= total
		h += weights[i] * _biome_height(i, x, z, base, ridge, mask, detail, hills)
		gc += GROUND_COLORS[i] * weights[i]
		rc += ROCK_COLORS[i] * weights[i]

	if weights[Biome.MIREFEN] > 0.0:      # shallower than the old fen: more bank than water
		h += 2.4 * weights[Biome.MIREFEN]
	if weights[Biome.BADLANDS] > 0.0:     # and these canyons are dry
		h = lerpf(h, maxf(h, 15.0 + detail * 2.5), weights[Biome.BADLANDS])
	# Escarpments, as in the old land; none on the salt or in the marsh.
	var ease_out := smoothstep(-0.05, 0.25, _n_gentle.get_noise_2d(x, z))
	var scarp := smoothstep(0.12 - 0.05 * ease_out, 0.165 + 0.11 * ease_out, _n_cliff.get_noise_2d(x * 1.3, z * 1.3))
	h += scarp * (24.0 * weights[Biome.EVERFALL] + 34.0 * weights[Biome.NIGHTFOLD] + 16.0 * weights[Biome.SHORE])

	# The mountains: the far side of the Hushback range, whose crest wanders
	# north of the old land's edge.
	var bend := _n_cliff.get_noise_2d(x * 1.9 + 3000.0, z * 1.9)
	var back := -HALF - z
	var crest := 120.0 + 260.0 * bend
	var range_h := 0.0
	if back < 620.0:
		var spine := 1.0 + 0.34 * smoothstep(0.0, 1.0, back / maxf(crest, 30.0)) * ridge
		range_h = spine if back < crest else spine * (1.0 - clampf((back - maxf(crest, 0.0)) / (300.0 + 120.0 * ridge), 0.0, 1.0))
		range_h *= 1.0 - _pass_gap(x, z)
	var ring := range_h
	# Streams wind through the Everfall down to its lakes.
	var rv := absf(_n_river.get_noise_2d(wx * 0.9 + 400.0, wz))
	var low := smoothstep(48.0, 18.0, h) * (1.0 - minf(ring, 1.0)) * weights[Biome.EVERFALL]
	h = lerpf(h, minf(h, h * 0.35 + 1.5), smoothstep(0.085, 0.022, rv) * low)
	h = lerpf(h, -2.4 + detail * 0.4, smoothstep(0.03, 0.013, rv) * low)

	# The coast: beaches between dark headlands, then the sea bed.
	var inland := z - COAST - _n_cliff.get_noise_2d(x * 0.9 + 1500.0, z * 0.9) * 560.0 - hills * 46.0 - detail * 7.0
	if inland < 420.0:
		var head := smoothstep(0.02, 0.24, _n_cliff.get_noise_2d(x * 1.8, z * 1.8 + 4000.0))
		var beach := lerpf(minf(h, 0.4 + inland * 0.032), h, smoothstep(90.0, 400.0, inland))
		var cliff := lerpf(-1.0, h + 24.0 * smoothstep(420.0, 60.0, inland), smoothstep(-6.0, 34.0, inland + ridge * 26.0))
		h = lerpf(beach, cliff, head)
		if inland < 0.0:
			h = minf(h, lerpf(0.4, -1.0, head)) if inland > -6.0 else maxf(-26.0, -0.4 + inland * 0.075) + detail * 0.8
		for isle: Array in ISLES:
			var d := Vector2(x, z).distance_to(isle[0]) + detail * 12.0 + hills * 34.0
			var r: float = isle[1]
			if d < r + 60.0:
				var top := float(isle[2]) * (0.8 + 0.4 * smoothstep(-0.6, 0.6, hills))
				h = maxf(h, lerpf(-26.0, 0.0, smoothstep(r + 60.0, r, d)) + (top * smoothstep(r, r * 0.55, d)))
		if inland < 20.0 and z > ISLES[0][0].y:
			var bar := absf(x - SANDBAR_X - sin(z / 46.0) * 14.0)
			h = maxf(h, -0.35 + detail * 0.25 - maxf(bar - 5.0, 0.0) * 0.12)
	h += ring * ring * (380.0 + 240.0 * ridge) * smoothstep(-330.0, 40.0, inland)

	var snow := smoothstep(200.0, 250.0, h + detail * 12.0)
	gc = gc.lerp(SNOW, snow)
	rc = rc.lerp(SNOW, snow * 0.35)
	var shore := smoothstep(3.0, 0.5, h) * (1.0 - snow) * (1.0 - weights[Biome.SHORE])
	gc = gc.lerp(SAND, shore * 0.6)
	return [h, best, gc, rc]


# --- Ground shaped for places ----------------------------------------------------

## The land's own set pieces in the north, and the ground under the towns and
## the hand-made places (TOWNS, BeyondPlaces.PLACES).
func _shape_places() -> void:
	# The mountains under the Unfallen keep their heads down.
	var wave := BeyondPlaces.WAVE
	_reshape(wave.get_center(), wave.size.length() * 0.5, func(p: Vector2, h: float) -> float:
		var out := minf(wave.size.x * 0.5 - absf(p.x), wave.size.y * 0.5 - absf(p.y))
		# Not cut off level: crests and saddles of their own, only lower.
		var crag := clampf((_n_ridge.get_noise_2d(p.x * 1.6 + 900.0, p.y * 1.6) + 1.0) * 0.5, 0.0, 1.0)
		var low := minf(h, 170.0) + smoothstep(150.0, 260.0, h) * (20.0 + 125.0 * crag * crag + _n_cliff.get_noise_2d(p.x * 2.0, p.y * 2.0) * 22.0 + _n_detail.get_noise_2d(p.x, p.y) * 5.0)
		# Along its north foot only hills: a peak standing in the face was cut off by it, and stuck out like a thumb.
		var x := p.x + wave.get_center().x
		var foot := 62.0 + 0.55 * (p.y + wave.get_center().y + 2440.0) + 40.0 * _n_hills.get_noise_2d(p.x, p.y)
		foot -= 95.0 * smoothstep(-60.0, 110.0, x) * smoothstep(430.0, 210.0, x)      # low where the wave's end comes down on it
		foot = lerpf(maxf(foot, 34.0 + 26.0 * _n_hills.get_noise_2d(p.x * 1.4 + 300.0, p.y * 1.4)), foot + 340.0, clampf((x - 215.0 + 60.0 * _n_hills.get_noise_2d(p.x * 0.9, p.y * 0.9 + 500.0)) / 330.0, 0.0, 1.0))      # the ridge beside it climbs from there, in no hurry
		low = minf(low, foot + maxf(low - foot, 0.0) * 0.16)
		return lerpf(h, low, smoothstep(-90.0, 30.0, out)))
	# So do those under its long shoulder in the west: a white peak stood before its back there, seen from the red woods, and another looked over its crest.
	_reshape(Vector2(-1290.0, -2220.0), 620.0, func(p: Vector2, h: float) -> float:
		var hills := 40.0 * _n_hills.get_noise_2d(p.x, p.y) + 14.0 * _n_ridge.get_noise_2d(p.x * 2.0 + 300.0, p.y * 2.0) + 4.0 * _n_detail.get_noise_2d(p.x, p.y)
		var low := lerpf(74.0, 165.0, smoothstep(-60.0, 130.0, p.y)) + hills      # in the open before its back, higher behind it
		low = minf(h, low + maxf(h - low, 0.0) * 0.10)
		var bent := p.x + 1.4 * hills
		return lerpf(h, low, smoothstep(-440.0, -190.0, bent) * smoothstep(470.0, 380.0, p.x) * smoothstep(390.0, 300.0, absf(p.y))))
	var at: Dictionary = BeyondPlaces.PLACES
	# Listening Bowl: a hollow with broad stone-step sides, open to the south.
	_reshape(at[&"listening_bowl"].xz, 230.0, func(p: Vector2, h: float) -> float:
		var d := p.length()
		var bowl := 16.0 + _terrace(maxf(d - 48.0, 0.0) * 0.2, 4.0, 0.45)
		var side := absf(p.x) - 24.0 - maxf(p.y, 0.0) * 0.12
		if p.y > 0.0:      # the way in
			bowl = lerpf(16.0 + p.y * 0.02, bowl, smoothstep(0.0, 46.0, side))
		return lerpf(bowl, h, smoothstep(165.0, 230.0, d)))
	# Leafmother: a lone round hill.
	_reshape(at[&"leafmother"].xz, 260.0, func(p: Vector2, h: float) -> float:
		var d := p.length() + _n_detail.get_noise_2d(p.x, p.y) * 10.0
		return maxf(h, lerpf(h, 52.0, smoothstep(255.0, 46.0, d))))
	# Moonfall: a crater with a raised rim, its floor far below the pan.
	_reshape(at[&"moonfall"].xz, 430.0, func(p: Vector2, h: float) -> float:
		var d := p.length() + _n_detail.get_noise_2d(p.x, p.y) * 16.0
		var rim := 22.0 * exp(-pow((d - 268.0) / (30.0 if d < 268.0 else 62.0), 2.0))
		var inside := 6.0 + 28.0 * pow(clampf((d - 70.0) / 185.0, 0.0, 1.0), 2.2)
		return (inside if d < 255.0 else h) + rim)
	# The Throat: a sinkhole with one ledge winding down its wall.
	_reshape(at[&"the_throat"].xz, 330.0, func(p: Vector2, h: float) -> float:
		var d := p.length() + _n_detail.get_noise_2d(p.x * 0.7, p.y * 0.7) * 9.0
		var down := fposmod(atan2(p.x, p.y), TAU) / TAU          # starts and ends due south
		var lip := lerpf(66.0, h, smoothstep(215.0, 330.0, d))
		if d > 212.0:
			return lip
		var ledge := lerpf(66.0, 6.0, clampf(down * 1.06 - 0.03, 0.0, 1.0))
		if d > 196.0:
			return lerpf(ledge, lip, smoothstep(196.0, 212.0, d))
		if d > 160.0:
			return ledge
		return lerpf(6.0, ledge, smoothstep(118.0, 160.0, d)))
	_level_pad(BeyondPlaces.WAVE_DOOR, BeyondPlaces.WAVE_DOOR_HEIGHT, 90.0, 200.0)
	_wave_road(15.0, 170.0)
	_level_pad(BeyondPlaces.WAVE_HALL, BeyondPlaces.WAVE_HALL_HEIGHT, 52.0, 200.0)
	_level_places()


## Inside the Unfallen the snow never came: green along its road and its hall.
func _summer_under_the_wave() -> void:
	var c := GROUND_COLORS[Biome.VALE] as Color
	for zi in range(int((-2600.0 + NORTH) / SPACING), int((-2010.0 + NORTH) / SPACING) + 1):
		var z := zi * SPACING - NORTH
		var wide := 34.0 + 50.0 * smoothstep(66.0, 40.0, absf(z - BeyondPlaces.WAVE_HALL.y)) + _n_detail.get_noise_2d(z, 40.0) * 8.0
		for xi in range(int((BeyondPlaces.WAVE_HALL.x - wide + HALF) / SPACING), int((BeyondPlaces.WAVE_HALL.x + wide + HALF) / SPACING) + 1):
			var i := zi * SIZE + xi
			biome[i] = Biome.VALE
			ground[i * 3] = c.r8
			ground[i * 3 + 1] = c.g8
			ground[i * 3 + 2] = c.b8


## The straight road through the Unfallen, from its door past its hall and down
## to the far side: level across for `half` metres each way.
func _wave_road(half: float, banks: float) -> void:
	var from := BeyondPlaces.WAVE_DOOR
	var ends := BeyondPlaces.WAVE_ROAD_END
	var middle := Vector2(from.x, (from.y + ends.y) * 0.5)
	_reshape(middle, absf(ends.y - from.y) * 0.5 + 60.0, func(p: Vector2, h: float) -> float:
		var z := p.y + middle.y
		if z < ends.y - 40.0:
			return h
		var y := lerpf(BeyondPlaces.WAVE_DOOR_HEIGHT, BeyondPlaces.WAVE_HALL_HEIGHT, smoothstep(-2040.0, -2200.0, z))
		y = lerpf(y, BeyondPlaces.WAVE_ROAD_END_HEIGHT, clampf((-2316.0 - z) / (-2316.0 - ends.y), 0.0, 1.0))
		var d := maxf(absf(p.x) - half, 0.0)
		if d > banks:
			return h
		var bank := 0.45 * d + 0.012 * d * d
		return lerpf(h, clampf(h, y - bank, y + bank), smoothstep(ends.y - 40.0, ends.y, z)))


## Levels the ground a town or a hand-made place stands on.
func _level_places() -> void:
	for t: String in TOWNS:
		BeyondTownGround.shape(self, t.to_lower(), TOWNS[t][0], TOWNS[t][1], TOWNS[t][2])
	for k: StringName in BeyondPlaces.PLACES:
		var p: Dictionary = BeyondPlaces.PLACES[k]
		if p.pad > 0.0:
			_level_pad(p.xz, p.height, p.pad)


## `banks`: how far out its banks may run (enough to reach the land around).
func _level_pad(centre: Vector2, y: float, radius: float, banks := 90.0, slope := 0.22) -> void:
	_reshape(centre, radius + banks, func(p: Vector2, h: float) -> float:
		var d := maxf(p.length() - radius - SPACING, 0.0)
		if banks > 90.0:      # high banks: gullied, not a bowl
			d *= 1.0 + 0.5 * _n_cliff.get_noise_2d(p.x * 1.2, p.y * 1.2 + centre.y)
		var bank := slope * d + 0.008 * d * d
		return clampf(h, y - bank, y + bank))


## Every sample within `reach` of `centre` becomes shape(offset, height).
func _reshape(centre: Vector2, reach: float, shape: Callable) -> void:
	var n := int(reach / SPACING)
	var cx := roundi((centre.x + HALF) / SPACING)
	var cz := roundi((centre.y + NORTH) / SPACING)
	for zi in range(maxi(cz - n, 0), mini(cz + n, ROWS - 1) + 1):
		for xi in range(maxi(cx - n, 0), mini(cx + n, SIZE - 1) + 1):
			var p := Vector2(xi * SPACING - HALF, zi * SPACING - NORTH) - centre
			if p.length_squared() < reach * reach:
				heights[zi * SIZE + xi] = shape.call(p, heights[zi * SIZE + xi])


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
		Biome.EVERFALL:
			return 20.0 + base * 30.0 + hills * 13.0 + detail * 1.8
		Biome.SALTMIRROR:
			# Dead flat, with a few white buttes standing on it: walls eaten into bays
			# and buttresses, a ledge half way up, and a top that is not level.
			var butte := _n_mesa.get_noise_2d(x * 0.8, z * 0.8)
			if butte < 0.36:
				return 34.0 + base * 1.2
			butte += absf(_n_hills.get_noise_2d(x * 2.6 + 700.0, z * 2.6)) * 0.13 - 0.045 + detail * 0.018
			var tall := 26.0 + hills * 8.0
			var up := 0.10 * smoothstep(0.41, 0.445, butte) + 0.42 * smoothstep(0.445, 0.475, butte) + 0.48 * smoothstep(0.50, 0.53, butte)
			return 34.0 + base * 1.2 + up * tall + smoothstep(0.53, 0.62, butte) * (ridge * 9.0 + detail * 3.0)
		Biome.NIGHTFOLD:
			# Broad steps between knotted ridges.
			return _terrace(46.0 + base * 38.0 + hills * 6.0, 15.0, 0.5) + pow(ridge, 4.0) * 70.0 * mask + detail * 1.8
		Biome.SHORE:
			return 12.0 + base * 16.0 + hills * 8.0 + detail * 1.4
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
	if (absf(x) > HALF or z < -NORTH or z > HALF) and not rim.heights.is_empty():
		return rim.height_at(x, z)
	var fx := clampf((x + HALF) / SPACING, 0.0, SIZE - 1.001)
	var fz := clampf((z + NORTH) / SPACING, 0.0, ROWS - 1.001)
	var xi := int(fx)
	var zi := int(fz)
	var tx := fx - xi
	var tz := fz - zi
	var i := zi * SIZE + xi
	var a := lerpf(heights[i], heights[i + 1], tx)
	var b := lerpf(heights[i + SIZE], heights[i + SIZE + 1], tx)
	return lerpf(a, b, tz)


## The height of the two triangles drawn for that square close by (beyond_terrain.gd), inside the two squares.
func drawn_height_at(x: float, z: float) -> float:
	if not inside(x, z, SPACING):
		return height_at(x, z)
	var fx := (x + HALF) / SPACING
	var fz := (z + NORTH) / SPACING
	var i := int(fz) * SIZE + int(fx)
	var tx := fx - int(fx)
	var tz := fz - int(fz)
	if tx + tz < 1.0:
		return heights[i] + tx * (heights[i + 1] - heights[i]) + tz * (heights[i + SIZE] - heights[i])
	var d := heights[i + SIZE + 1]
	return d + (1.0 - tx) * (heights[i + SIZE] - d) + (1.0 - tz) * (heights[i + 1] - d)


## Index of the sample nearest to a world position (heights, biome; x 3 for ground, rock).
static func index_at(x: float, z: float) -> int:
	return clampi(roundi((z + NORTH) / SPACING), 0, ROWS - 1) * SIZE + clampi(roundi((x + HALF) / SPACING), 0, SIZE - 1)


## Whether a spot lies `margin` metres or more inside the edges of the land.
static func inside(x: float, z: float, margin := 0.0) -> bool:
	return absf(x) < HALF - margin and z < HALF - margin and z > -NORTH + margin


## Whether somebody could stand `margin` metres or more from the rim of the world,
## in the squares or outside them (their south edge is the Wall).
func on_land(x: float, z: float, margin := 0.0) -> bool:
	return z < HALF - margin and rim.inside_by(x, z) > margin


func biome_at(x: float, z: float) -> int:
	if absf(x) > HALF or z < -NORTH or z > HALF:
		return rim.biome_at(x, z)
	var xi := clampi(roundi((x + HALF) / SPACING), 0, SIZE - 1)
	var zi := clampi(roundi((z + NORTH) / SPACING), 0, ROWS - 1)
	return biome[zi * SIZE + xi]


## Whether the ground lies white here (the snow line, Frostpeaks).
func snow_at(x: float, z: float) -> bool:
	if absf(x) > HALF or z < -NORTH:
		return (BeyondRim.colours(rim.biome_at(x, z), rim.height_at(x, z), 0.0)[0] as Color).g > 0.77
	var i := (clampi(roundi((z + NORTH) / SPACING), 0, ROWS - 1) * SIZE + clampi(roundi((x + HALF) / SPACING), 0, SIZE - 1)) * 3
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
	return (FileAccess.get_md5(PASSES) + FileAccess.get_md5(BeyondRim.FILE)).md5_text().left(8)


func save_cache() -> void:
	var f := FileAccess.open_compressed(cache_path(), FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if f == null:
		return
	f.store_var(heights)
	f.store_var(ground)
	f.store_var(rock)
	f.store_var(biome)
	f.store_var(arrivals)
	f.store_var(rim.heights)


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
	rim.heights = f.get_var()
	return rim.heights.size() == rim.width * rim.rows and heights.size() == SIZE * ROWS and biome.size() == SIZE * ROWS and arrivals.size() == BeyondTravel.SPAWNS.size()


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
