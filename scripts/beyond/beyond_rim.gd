class_name BeyondRim
extends RefCounted
## The land round the two squares of BeyondWorldGen: lakes, capes and the rim.
##
## The whole world stands on the tip of one huge mountain (Noah, Dec 23): a rough
## circle that ends in cliffs, with cloud below. Its shape is drawn by
## tools/rim/bake_rim.py and kept in beyond_rim.bin, 16 m a sample; here it gets
## its fine relief. BeyondWorldGen blends it into its own edges and hands over
## whatever lies outside them, so gen.height_at() and biome_at() work everywhere.
## BeyondRimLand draws it. The file says how big its window is: a later, bigger
## world only needs another bake.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const FILE := "res://scripts/beyond/beyond_rim.bin"
const WORN := "res://scripts/beyond/beyond_rim_worn.bin"   # tools/rim/wear.py
const SPACING := 8.0                 # metres between the samples of `heights`
const CLOUDS := -330.0               # where the cloud below the rim lies
const DEEPEST := -470.0
const BANKS := true                 # gullies and slumps in the lakes' banks (_banks): on with the next bake
const DUNES := true

var origin := Vector2.ZERO           # north-west corner of the window
var size := Vector2i.ZERO            # samples of 16 m
var step := 16.0
var width := 0                       # samples of `heights`, west to east
var rows := 0
var heights := PackedFloat32Array()  # 8 m grid over the whole window
var lips := PackedFloat32Array()     # rivers over the rim: x, z, direction x, z

var height_map: ImageTexture          # `heights` for shaders (grass, minimap); made by BeyondRimLand

var worn := PackedByteArray()         # what water took from the mountains or left of them, 8 m grid (i16, 1/40 m)
var _low := PackedByteArray()        # 16 m height (u16), rim distance (u16), share (u8), biome (u8)
var _n := 0
var _fine := PackedFloat32Array()    # the shape every 4 m, only while the world is made
var _share := PackedFloat32Array()   # how much of it counts inside the squares, every 4 m there
var _fine_w := 0
var _lock := Mutex.new()


func _init() -> void:
	var f := FileAccess.open(FILE, FileAccess.READ)
	if f == null:
		push_error("Beyond: %s is missing, the world has no rim" % FILE)
		return
	origin = Vector2(f.get_32() - 0x100000000 * 1.0, f.get_32() - 0x100000000 * 1.0)   # both are negative
	size = Vector2i(f.get_32(), f.get_32())
	step = f.get_32()
	var raw := f.get_32()
	for i in f.get_32() * 4:
		lips.append(f.get_float())
	_low = f.get_buffer(f.get_length() - f.get_position()).decompress(raw, FileAccess.COMPRESSION_DEFLATE)
	_n = size.x * size.y
	width = int(size.x * step / SPACING) + 1
	rows = int(size.y * step / SPACING) + 1
	var w := FileAccess.open(WORN, FileAccess.READ)
	if w != null:
		worn = w.get_buffer(w.get_length()).decompress(width * rows * 2, FileAccess.COMPRESSION_DEFLATE)


func rect() -> Rect2:
	return Rect2(origin, Vector2(size) * step)


## Metres inside the rim: 0 at the edge of the cliffs, less than that beyond it.
func inside_by(x: float, z: float) -> float:
	var fx := clampf((x - origin.x - 6.0) / step, 0.0, size.x - 1.001)
	var fz := clampf((z - origin.y - 6.0) / step, 0.0, size.y - 1.001)
	var i := int(fz) * size.x + int(fx)
	var o := _n * 2
	var a := lerpf(_low.decode_u16(o + i * 2), _low.decode_u16(o + i * 2 + 2), fx - int(fx))
	var b := lerpf(_low.decode_u16(o + (i + size.x) * 2), _low.decode_u16(o + (i + size.x) * 2 + 2), fx - int(fx))
	return (lerpf(a, b, fz - int(fz)) - 32768.0) * 0.25


func biome_at(x: float, z: float) -> int:
	var xi := clampi(int((x - origin.x) / step), 0, size.x - 1)
	var zi := clampi(int((z - origin.y) / step), 0, size.y - 1)
	return _low[_n * 5 + zi * size.x + xi]


func biomes() -> PackedByteArray:
	return _low.slice(_n * 5)


## Bilinear, like BeyondWorldGen.height_at.
func height_at(x: float, z: float) -> float:
	var fx := clampf((x - origin.x) / SPACING, 0.0, width - 1.001)
	var fz := clampf((z - origin.y) / SPACING, 0.0, rows - 1.001)
	var i := int(fz) * width + int(fx)
	var tx := fx - int(fx)
	return lerpf(lerpf(heights[i], heights[i + 1], tx), lerpf(heights[i + width], heights[i + width + 1], tx), fz - int(fz))


## Lands round the squares with names of their own: [name, middle, reach]. For the
## zone name on the screen and the map.
const LANDS := [
	["The Pale Reach", Vector2(-3250, -330), 1050.0], ["Hushback Cape", Vector2(-3300, -2250), 1000.0],
	["The Black Headlands", Vector2(-2900, -4080), 850.0], ["The Red Dunes", Vector2(2900, -4450), 950.0],
	["The East Cape", Vector2(3300, -2280), 1000.0], ["The Cinder Horn", Vector2(3250, 320), 1000.0],
]
const LAKES := [
	["Wreckers' Lake", Vector2(0, -6250)], ["Hushed Lake", Vector2(-3350, -3250)], ["Pale Lake", Vector2(-3000, -1480)],
	["Lake Shimmer", Vector2(-3050, 560)], ["Moon Lake", Vector2(3000, -3000)], ["Lake of Reeds", Vector2(2900, -1330)],
]


## The name of the land there, or "" inside the squares and where none has one.
static func land_name(x: float, z: float) -> String:
	if BeyondWorldGen.inside(x, z):
		return ""
	var name := ""
	var best := 1.0
	for l: Array in LANDS:
		var d := Vector2(x, z).distance_to(l[1]) / float(l[2])
		if d < best:
			best = d
			name = l[0]
	return name


# --- Making it ---------------------------------------------------------------

## Enlarges the drawn shape to 4 m, on curves (native code). Before any shape_at().
func unfold() -> void:
	_fine_w = size.x * 4
	_fine = _enlarged(0, Rect2i(Vector2i.ZERO, size), 1.0 / 24.0, -1500.0)
	_share = _enlarged(4, Rect2i(Vector2i.ZERO, size), 1.0 / 255.0, 0.0)


func fold() -> void:
	_fine = PackedFloat32Array()
	_share = PackedFloat32Array()


func _enlarged(plane: int, part: Rect2i, times: float, plus: float) -> PackedFloat32Array:
	var data := PackedFloat32Array()
	data.resize(_n)
	for i in _n:
		data[i] = (_low.decode_u16(i * 2) if plane == 0 else _low[_n * plane + i]) * times + plus
	var img := Image.create_from_data(size.x, size.y, false, Image.FORMAT_RF, data.to_byte_array())
	img.resize(size.x * 4, size.y * 4, Image.INTERPOLATE_CUBIC)
	return img.get_data().to_float32_array()


func _index(x: float, z: float) -> int:
	return clampi(roundi((z - origin.y) * 0.25), 0, size.y * 4 - 1) * _fine_w + clampi(roundi((x - origin.x) * 0.25), 0, _fine_w - 1)


## How far this shape counts at a spot in the squares (0..1), on their own 4 m grid.
## 0 once the shape is folded away: then sample() tells of the squares' own ground only.
func share_at(x: float, z: float) -> float:
	if _share.is_empty():
		return 0.0
	var s := _share[_index(x, z)]
	return 1.0 if s > 0.995 else maxf(s, 0.0)


## Ridges, gullies and peaks: how much higher or lower running water left the mountains there.
func worn_at(x: float, z: float) -> float:
	if worn.is_empty():
		return 0.0
	var fx := clampf((x - origin.x) / SPACING, 0.0, width - 1.001)
	var fz := clampf((z - origin.y) / SPACING, 0.0, rows - 1.001)
	var i := (int(fz) * width + int(fx)) * 2
	var tx := fx - int(fx)
	var a := lerpf(worn.decode_s16(i), worn.decode_s16(i + 2), tx)
	i += width * 2
	return lerpf(a, lerpf(worn.decode_s16(i), worn.decode_s16(i + 2), tx), fz - int(fz)) / 40.0


## The drawn shape with its fine relief, on the 4 m grid.
func shape_at(gen: BeyondWorldGen, x: float, z: float) -> float:
	return _drawn_at(gen, x, z) + worn_at(x, z)


func _drawn_at(gen: BeyondWorldGen, x: float, z: float) -> float:
	var h := _fine[_index(x, z)]
	if h < -9.0 and h > -30.0:
		return h                      # deep in a lake
	if BANKS and absf(h) < 14.0:      # the drawn shore wanders: small bays and points, however steep the bank
		var sway := 30.0 * (1.0 - smoothstep(5.0, 14.0, absf(h)))
		h = _fine[_index(x + gen._n_detail.get_noise_2d(x * 0.6 + 1900.0, z * 0.6) * sway, z + gen._n_detail.get_noise_2d(x * 0.6, z * 0.6 - 1700.0) * sway)]
	h = _shored(gen, x, z, h)
	if BANKS:
		h = _banks(gen, x, z, h)
	var d := gen._n_detail.get_noise_2d(x, z)
	var up := absf(h)
	h += d * (1.1 + 5.5 * smoothstep(30.0, 190.0, up)) * smoothstep(0.0, 6.0, up)
	if up > 40.0:     # ribs down the high faces
		h += (0.32 - absf(gen._n_hills.get_noise_2d(x * 1.7, z * 1.7 - 500.0)) * 1.3) * 22.0 * smoothstep(40.0, 150.0, up)
	if DUNES and x > 1700.0 and z < -3500.0:
		h = _dunes(gen, x, z, h)
	var past := -inside_by(x, z)
	if past > 6.0:       # the cliffs under the rim stand in ledges, beds of rock of uneven height
		var bed := (h + d * 30.0) / 46.0
		var broken := 0.5 + 0.5 * gen._n_hills.get_noise_2d(x * 2.3 + 900.0, z * 2.3)
		h += (floorf(bed) + smoothstep(0.35, 0.95, bed - floorf(bed)) - bed) * 46.0 * smoothstep(6.0, 50.0, past) * (0.45 + 0.5 * broken)
	return h


## The Red Dunes: long waves of sand, a slow rise on the side the wind comes from, a sharp crest, a
## steep fall behind it. They run into each other, sink and rise again; the old hills only show through.
static func _dunes(gen: BeyondWorldGen, x: float, z: float, h: float) -> float:
	var here := smoothstep(1080.0, 820.0, Vector2(x - 2850.0, z + 4480.0).length()) * smoothstep(2.0, 9.0, h)
	if here <= 0.0:
		return h
	var bend := gen._n_hills.get_noise_2d(x * 0.30 + 300.0, z * 0.30)
	var u := (x * 0.80 + z * 0.60) / 150.0 + bend * 1.6 + 0.07 * gen._n_hills.get_noise_2d(x * 2.0, z * 2.0 + 700.0)
	var t := u - floorf(u)
	var wave := pow(t / 0.76, 1.35) if t < 0.76 else 1.0 - smoothstep(0.0, 1.0, (t - 0.76) / 0.24 * 0.92 + 0.08 * (t - 0.76) / 0.24)
	var tall := 8.0 + 22.0 * smoothstep(-0.4, 0.4, gen._n_hills.get_noise_2d(x * 0.6 - 900.0, z * 0.6 + 200.0))
	return lerpf(h, 5.0 + (h - 5.0) * 0.22 + wave * tall, here)


## The slope above the shore: little gullies that run together, and slumps with a low broken
## edge, instead of one smooth ramp. Fades out by 20 m above the water.
static func _banks(gen: BeyondWorldGen, x: float, z: float, h: float) -> float:
	var here := smoothstep(0.8, 3.0, h) * (1.0 - smoothstep(12.0, 20.0, h))
	if here <= 0.0:
		return h
	var gully := 1.0 - smoothstep(0.0, 0.16, absf(gen._n_detail.get_noise_2d(x * 0.55 - 800.0, z * 0.55 + 350.0)))
	var slump := h / 3.4 + gen._n_detail.get_noise_2d(x * 0.7 + 90.0, z * 0.7) * 1.1
	var edge := (smoothstep(0.55, 0.95, slump - floorf(slump)) - (slump - floorf(slump))) * 2.2
	h += (edge * smoothstep(-0.1, 0.25, gen._n_detail.get_noise_2d(x * 0.2, z * 0.2 - 640.0)) - gully * minf(2.4, h * 0.4)) * here
	return h


## How rocky the lakes' shore is there: 0 = a low beach, 1 = broken rock (RimShores
## sets its stones by the same measure).
static func rocky_at(gen: BeyondWorldGen, x: float, z: float) -> float:
	return smoothstep(-0.16, 0.20, gen._n_detail.get_noise_2d(x * 0.14 + 1300.0, z * 0.14))


## The last metres above and below the water: small coves and points along the
## drawn shore, and where it is rocky a bank that breaks off instead of a ramp.
## Land may be eaten into; deeper water keeps at least half its depth, so rivers stay open.
static func _shored(gen: BeyondWorldGen, x: float, z: float, h: float) -> float:
	var near := 1.0 - smoothstep(4.0, 9.0, absf(h))
	if near <= 0.0:
		return h
	var rocky := rocky_at(gen, x, z)
	var add := gen._n_detail.get_noise_2d(x * 0.9 + 700.0, z * 0.9) * ((4.2 if BANKS else 1.8) + 3.0 * rocky) * near
	h += minf(add, maxf(-h * 0.5, 0.4)) if h < 0.0 else add
	return h + rocky * near * (2.6 * smoothstep(0.0, 0.35, h) - 1.5 * smoothstep(0.0, -0.4, h))


## [ground colour, rock colour] there.
static func colours(b: int, h: float, wobble: float) -> Array:
	var snow := smoothstep(215.0, 262.0, h + wobble * 12.0)
	if b == BeyondWorldGen.Biome.ASHEN:
		snow = 0.0
	elif b == BeyondWorldGen.Biome.FROSTPEAKS:
		snow = maxf(snow, smoothstep(1.5, 7.0, h + wobble * 3.0))
	var gc := (BeyondWorldGen.GROUND_COLORS[b] as Color).lerp(BeyondWorldGen.SNOW, snow)
	var rc := (BeyondWorldGen.ROCK_COLORS[b] as Color).lerp(BeyondWorldGen.SNOW, snow * 0.35)
	if b != BeyondWorldGen.Biome.SHORE:
		gc = gc.lerp(BeyondWorldGen.SAND, smoothstep(3.0, 0.5, h) * (1.0 - snow) * 0.6)
	return [gc, rc]


## Fills `heights` once the squares are finished: their own ground inside them
## and along their edges, so both meet to the millimetre.
func build(gen: BeyondWorldGen, passes := true) -> void:
	heights = _by_rows(_shape_row.bind(gen), PackedFloat32Array())
	heights = _by_rows(_join_row.bind(gen), heights)
	for k in 3:
		heights = _by_rows(_round_row, heights)
	if passes:
		heights = BeyondWorldGen.carved(heights, width, rows, origin, SPACING)
	for c: String in BeyondWorldGen.CASTLES:      # those that stand out here
		var e: Array = BeyondWorldGen.CASTLES[c]
		if BeyondWorldGen.inside(e[0].x, e[0].y):
			continue
		for only_top: bool in [false, true]:
			var was := heights
			heights = gen.hill(was, width, rows, origin, SPACING, e[0], e[1], e[2], only_top, height_at)
			for i in was.size():      # the cliffs under it stay as they are
				if heights[i] != was[i] and inside_by(origin.x + (i % width) * SPACING, origin.y + (i / width) * SPACING) < 14.0:
					heights[i] = was[i]
	heights = _by_rows(_join_row.bind(gen), heights)


func _by_rows(job: Callable, src: PackedFloat32Array) -> PackedFloat32Array:
	var made: Array = []
	made.resize(rows)
	var run := func(zi: int) -> void:
		var row: PackedFloat32Array = job.call(zi, src)
		_lock.lock()
		made[zi] = row
		_lock.unlock()
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(Pace.primed(run, rows, "beyond rim " + job.get_method()), rows, Pace.crew(), true, "beyond rim"))
	var out := PackedFloat32Array()
	for r: PackedFloat32Array in made:
		out.append_array(r)
	return out


func _shape_row(zi: int, _src: PackedFloat32Array, gen: BeyondWorldGen) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(width)
	var z := origin.y + zi * SPACING
	var own := z >= -BeyondWorldGen.NORTH and z <= BeyondWorldGen.HALF
	for xi in width:
		var x := origin.x + xi * SPACING
		if not own or absf(x) > BeyondWorldGen.HALF:
			out[xi] = maxf(gen.against_wall(shape_at(gen, x, z), x, z), DEEPEST)
	return out


## Green hills are round out here as well: see BeyondWorldGen._round_row().
func _round_row(zi: int, src: PackedFloat32Array) -> PackedFloat32Array:
	var o := zi * width
	var out := src.slice(o, o + width)
	if zi == 0 or zi == rows - 1:
		return out
	var z := origin.y + zi * SPACING
	var own := z >= -BeyondWorldGen.NORTH and z <= BeyondWorldGen.HALF
	for xi in range(1, width - 1):
		var x := origin.x + xi * SPACING
		if own and absf(x) <= BeyondWorldGen.HALF:
			continue
		var i := o + xi
		var h := src[i]
		if h <= DEEPEST:
			continue
		var l := src[i - 1]
		var r := src[i + 1]
		var u := src[i - width]
		var d := src[i + width]
		var pull := (l + r + u + d - 4.0 * h) * 0.125 \
			+ (src[i - width - 1] + src[i - width + 1] + src[i + width - 1] + src[i + width + 1] - 4.0 * h) * 0.0625
		var steep := ((r - l) * (r - l) + (d - u) * (d - u)) / 256.0      # squared
		if steep >= 2.25 or absf(pull) < 0.05:
			continue
		var b := biome_at(x, z)
		if b == BeyondWorldGen.Biome.FROSTPEAKS or b == BeyondWorldGen.Biome.BADLANDS or b == BeyondWorldGen.Biome.ASHEN \
				or inside_by(x, z) < 30.0:      # the brink stays sharp
			continue
		out[xi] = h + pull * smoothstep(0.0, 0.3, absf(pull)) * smoothstep(2.25, 1.0, steep)
	return out


func _join_row(zi: int, src: PackedFloat32Array, gen: BeyondWorldGen) -> PackedFloat32Array:
	var out := src.slice(zi * width, (zi + 1) * width)
	var z := origin.y + zi * SPACING
	if z >= -BeyondWorldGen.NORTH and z <= BeyondWorldGen.HALF:
		var from := int((-BeyondWorldGen.HALF - origin.x) / SPACING)
		var at := BeyondWorldGen.index_at(-BeyondWorldGen.HALF, z)
		for k in (BeyondWorldGen.SIZE - 1) / 2 + 1:
			out[from + k] = gen.heights[at + k * 2]
	return out
