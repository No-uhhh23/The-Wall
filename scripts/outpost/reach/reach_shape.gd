@tool
class_name ReachShape
extends RefCounted
## The outpost past the town, on both sides, out to where the mountain ends (Noah, Dec 30: "the outpost should
## reach the full stretch of the wall in both directions until it reaches the edge of the mountain").
##
## The world stands on the round tip of one mountain and the Wall runs straight across it, so what is left on
## this side is a crescent: 340 m deep at the town, narrower and narrower, until the brink meets the Wall at
## TIP metres to either side (where the world map has the rim). West (x < 0) lie the graveyards, east the Moorings.
##
## Everything here is plain arithmetic on (x, z): the ground's grid, meshes and cliff are baked from it by
## tools/reach/bake_reach.gd into scripts/outpost/reach/land/. AFTER ANY CHANGE HERE RUN THAT TOOL AGAIN.

const FROM := 272.0        ## where the town's own ground ends (TownGround)
const TIP := 2230.0        ## where the brink meets the Wall
const TO := 2240.0         ## the ground ends here, under the Wall's corner
const WALL_Z := -300.0
const BACK := -304.0       ## the ground runs this far under the Wall's foot
const BRINK := 40.0        ## the brink at the town
const FRONT := 72.0        ## nothing of the land lies further out than this
const PIECE := 123.0       ## the land is drawn in PIECES of this length a side
const PIECES := 16
const HILLS_WEST := 15.0      ## how high the long hills stand on each side. Bake that side again after a change
const HILLS_EAST := 15.0
const TOWN_PIECES := 5      ## of the cliff under the town, between the two sides

static var _n: FastNoiseLite
static var _m: FastNoiseLite


static func _noise() -> void:
	if _n:
		return
	var m := FastNoiseLite.new()
	m.seed = 41
	m.frequency = 1.0 / 46.0
	m.fractal_octaves = 3
	var n := FastNoiseLite.new()
	n.seed = 17
	n.frequency = 1.0 / 210.0
	n.fractal_octaves = 3
	_m = m
	_n = n


## How far along the crescent (0 at the town, 1 at the tip).
static func along(x: float) -> float:
	return clampf((absf(x) - FROM) / (TIP - FROM), 0.0, 1.2)


## z of the brink at x: the mountain's round, with headlands and bites.
static func edge(x: float) -> float:
	_noise()
	var u := along(x)
	var z := BRINK - (BRINK - WALL_Z) * pow(u, 1.9)
	var rough := smoothstep(0.0, 0.05, u) * smoothstep(1.02, 0.86, u)
	z += (_n.get_noise_1d(x * 1.1 + 300.0) * 52.0 + _m.get_noise_1d(x * 1.3) * 9.0) * rough
	# the last strip under the Wall has crumbled: bites and noses as deep as there is land left (nothing stands out there)
	var last := smoothstep(TIP - 66.0, TIP - 40.0, absf(x))
	if last > 0.0:
		z += (_m.get_noise_1d(x * 4.6 + 60.0) * 0.75 + _m.get_noise_1d(x * 13.0) * 0.25) * clampf((z - WALL_Z) * 0.62, 0.0, 9.0) * last
	return maxf(z, WALL_Z - 3.0)


## The brow: past the brink the turf rolls over instead of stopping. How wide it rolls changes from place to place.
static func brow(x: float) -> float:
	_noise()
	return clampf(1.0 + _m.get_noise_1d(x * 2.3 - 500.0) * 0.9, 0.55, 1.6)


## How far the brow has dropped, `out` metres past the brink. (and the other way round: brow_out)
static func brow_drop(x: float, out: float) -> float:
	return 0.5 * pow(maxf(out, 0.0) / brow(x), 2.0)


static func brow_out(x: float, down: float) -> float:
	var o := sqrt(2.0 * minf(down, 2.0)) + 1.2 * (1.0 - exp(-maxf(down - 2.0, 0.0) / 2.4))
	return o * lerpf(brow(x), 1.0, smoothstep(2.0, 12.0, down))


## z of the middle of the Long Walk, the road that runs the whole length of it.
static func road(x: float) -> float:
	_noise()
	var u := along(x)
	var a := absf(x)
	var z := lerpf(edge(x), WALL_Z, lerpf(0.36, 0.5, u))
	z += (_n.get_noise_1d(x * 1.6 + 900.0) * 46.0 + _m.get_noise_1d(x * 0.5 + 77.0) * 10.0) * (1.0 - u * u)
	z = minf(z, edge(x) - minf(18.0, (edge(x) - WALL_Z) * 0.4))
	return lerpf(26.0, z, smoothstep(262.0, 470.0, a))      # it carries on from the Cliff Walk


## The wood path that carries on from the ring road and runs into the Long Walk.
const FORK_END := 610.0
static func wood_path(x: float) -> float:
	_noise()
	var t := smoothstep(300.0, FORK_END, absf(x))
	return lerpf(-190.0 + _m.get_noise_1d(x * 0.7 + 400.0) * 9.0 * smoothstep(272.0, 330.0, absf(x)), road(x), t * t)


## Places made by hand ask for level ground: [x, z, radius of the level part, how softly it runs out]. Filled from ReachPlaces.
static func pads() -> Array:
	return ReachPlaces.pads()


static func land(x: float, z: float) -> float:
	_noise()
	var a := absf(x)
	var h := (_n.get_noise_2d(x, z) * 0.5 + 0.5) * 7.5 + (_m.get_noise_2d(x, z) * 0.5 + 0.5) * 1.7
	# long hills with hollows between them: what stands behind the next one is not seen before its crest
	var swell := _n.get_noise_2d(x * 1.9 + 500.0, z * 2.3 - 800.0)
	h += (HILLS_WEST if x < 0.0 else HILLS_EAST) * smoothstep(-0.22, 0.34, swell) * smoothstep(10.0, 95.0, edge(x) - z) * smoothstep(WALL_Z + 4.0, WALL_Z + 46.0, z)
	h *= smoothstep(FROM, FROM + 90.0, a)
	# the brink: turf runs over it, a little lower than the land behind
	var in_by := edge(x) - z
	h *= smoothstep(-2.0, 34.0, in_by) * 0.92 + 0.08
	# (the swells against the Wall come from the town's side; farther out these hills take over)
	return Rise.over(h, z) + Rise.swell(x, z) * (1.0 - smoothstep(330.0, 460.0, a))


static func _pad(p: Array) -> float:
	return land(p[0], p[1]) + (float(p[4]) if p.size() > 4 else 0.0)


## The ground at (x, z), without the seam to the town (the tool lays that in).
static func height(x: float, z: float) -> float:
	var h := land(x, z)
	for r: Array in [[road(x), 2.3, 6.5], [wood_path(x), 1.3, 4.5] if absf(x) < FORK_END else [1e9, 0.0, 1.0]]:
		var off := absf(z - float(r[0]))
		if off < float(r[2]) + float(r[1]):
			# across the road the ground is level, along it it goes with the land
			h = lerpf(h, (land(x, r[0]) + land(x - 7.0, r[0]) + land(x + 7.0, r[0])) / 3.0, 1.0 - smoothstep(r[1], float(r[1]) + float(r[2]), off))
	for p: Array in pads():
		if absf(x - p[0]) > 60.0:
			continue
		var d := Vector2(x - p[0], z - p[1]).length()
		var out: float = p[2] + p[3]
		if d < out:
			h = lerpf(h, _pad(p), 1.0 - smoothstep(p[2], out, d))
	for n: String in ["rows_a", "rows_b"]:      # the graves lie on four steps round their yew, a kerb along each (West.TERRACES)
		var c := ReachPlaces.at(n)
		if absf(x - c.x) < 48.0:
			var d := Vector2(x, z).distance_to(c)
			for q: float in TERRACES:
				h += 0.55 * (1.0 - smoothstep(q - 0.6, q + 1.0, d))
	for k in 5 if x < -1100.0 and x > -1430.0 else 0:      # the barrows have slid, and fallen in where somebody dug
		var c := ReachPlaces.at("barrow_%d" % k)
		if absf(x - c.x) > 24.0:
			continue
		var door := 1.0 if float(ReachPlaces.SPOTS["barrow_%d" % k][1]) < 0.0 else -1.0
		for q: Array in [[0.5, 6.5, 3.8, 2.3], [2.2, 9.5, 4.6, 2.6], [3.5, 5.0, 3.2, 1.5], [4.6, 11.5, 5.2, -1.3], [5.5, 8.5, 3.6, 2.0], [0.1 - k * 0.7, 10.0, 5.5, 3.2], [-0.45 - k * 0.7, 5.5, 3.4, 1.6], [2.95 - k * 0.7, 10.0, 5.5, 3.0]]:
			var a: float = float(q[0]) + k * 0.7
			if absf(angle_difference(a, PI * 0.5 * door)) < 0.95:
				continue
			h -= float(q[3]) * (1.0 - smoothstep(0.0, q[2], Vector2(x, z).distance_to(c + Vector2.from_angle(a) * float(q[1]))))
	var wet := ReachPlaces.pool()      # the willows' pool lies in a bowl of its own
	if absf(x - wet.x) < 7.0:
		h -= 1.15 * (1.0 - smoothstep(3.4, 6.4, Vector2(x, z).distance_to(wet)))
	return h


const TERRACES := [8.6, 15.4, 22.2, 29.0]


## Is there ground here, `margin` metres from the brink?
static func on_land(x: float, z: float, margin := 0.0) -> bool:
	return absf(x) >= FROM and absf(x) < TIP and z > WALL_Z and z < edge(x) - margin


## Metres to the middle of the nearest path.
static func off_road(x: float, z: float) -> float:
	var d := absf(z - road(x))
	if absf(x) < FORK_END:
		d = minf(d, absf(z - wood_path(x)))
	return d


# ---------------------------------------------------------------- what the tool baked

const LAND := "res://scripts/outpost/reach/land/"
const STEP := 2.0                              ## metres between two samples of the ground
const NX := 985                                ## FROM .. TO
const NZ := 189                                ## BACK .. FRONT
static var _grid: Array = [null, null]         ## west, east: PackedFloat32Array, a row along x (outward) for every z


static func grid(east: bool) -> PackedFloat32Array:
	var k := int(east)
	if _grid[k] == null:
		var bytes: PackedByteArray = load(LAND + ("east" if east else "west") + "_land.res").get_meta("heights") as PackedByteArray
		var g := PackedFloat32Array()
		g.resize(NX * NZ)
		for i in NX * NZ:
			g[i] = bytes.decode_u16(i * 2) * 0.001 - 8.0
		_grid[k] = g
	return _grid[k]


## The ground as it lies there, read from the baked grid (0 in the town and past the end).
static func ground(x: float, z: float) -> float:
	var g := grid(x > 0.0)
	var fx := clampf((absf(x) - FROM) / STEP, 0.0, NX - 1.001)
	var fz := clampf((z - BACK) / STEP, 0.0, NZ - 1.001)
	var i := int(fx)
	var k := int(fz) * NX + i
	return lerpf(lerpf(g[k], g[k + 1], fx - i), lerpf(g[k + NX], g[k + NX + 1], fx - i), fz - int(fz))


static func covers(x: float) -> bool:
	return absf(x) >= FROM


## z of the brink's rock past the tip too: there it runs along under the Wall's own corner.
static func rim(x: float) -> float:
	var past := maxf(absf(x) - TIP - 6.0, 0.0)
	return edge(x) + 2.0 - past * past / 90.0
