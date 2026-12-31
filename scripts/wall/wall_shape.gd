class_name WallShape
extends RefCounted
## The shape of the Wall's face as a function: offset(x, y) says how far the
## rock stands out from the base plane at that point. Everything that sits on
## the face (birds, falling rock) asks this class where the
## surface is, so props and mesh always agree.
##
## Local frame (TheWall node space): x runs along the Wall, y is up, the face
## looks toward +Z, and z = 0 is the face at ground level. The face leans out
## (toward +Z) as it rises, so the upper Wall hangs over whoever stands below.
## Pure maths, no nodes: safe to use from a worker thread.

var height := 1150.0         ## Mean height of the crest above the plateau.
var overhang := 135.0        ## How far the crest leans out over the forest.
var half_extent := 1250.0    ## The face mesh runs from -half_extent to +half_extent.
var flat_half := 330.0       ## Beyond this the face bends away into the distance.
var corner := 1500.0         ## How gently it bends there (the outpost's own turns the mountain's corner: 90).
## Only the columns from build_from to build_to are built here (NAN: all). The outpost's Wall builds its middle
## when the game loads; its two long wings are baked (tools/wall/bake_wings.gd).
var build_from := NAN
var build_to := NAN
var fine_half := NAN         ## Columns stand near_step apart as far as this, then further (NAN: flat_half).
var near_step := 2.6          ## Column spacing (m) across the flat part of the face.
var base_depth := 25.0       ## How far below local y = 0 the face reaches.
var shaft_xs := PackedFloat32Array()
var shaft_width := 8.0
var shaft_height := 12.0
## The great fissure (WallCavern): a crack open from the ground to fissure_top,
## fissure_hw0 half wide at the foot, narrowing upward. NAN = none.
var fissure_x := NAN
var fissure_hw0 := 11.0
var fissure_top := 95.0
var seed := 7
## The side toward the land beyond (TheWall.attach_back) is seen from a
## kilometre or more off: there the rock breaks into great crags of every width,
## each a buttress with its own broken head and gullies between them, instead of
## the fluting that suits the view from its foot.
var crags := false
var _crags: Array = []        # [x, half width, top, tilt, how far it stands out]

## Claw gouges: { o: Vector2 (top end), dir: Vector2 (down the gouge), perp,
## length, n, spacing, width, depth, bend }
var gouges: Array = []

var _n_cols := FastNoiseLite.new()
var _n_detail := FastNoiseLite.new()
var _n_crack := FastNoiseLite.new()
var _n_strata := FastNoiseLite.new()
var _n_warp := FastNoiseLite.new()
var _n_color := FastNoiseLite.new()
var _n_big := FastNoiseLite.new()
var _n_crest := FastNoiseLite.new()

const BASALT := Color(0.29, 0.27, 0.29)
const BASALT_COLD := Color(0.23, 0.24, 0.31)
const WET := Color(0.17, 0.16, 0.19)
const FRESH := Color(0.55, 0.49, 0.43)   # rock freshly torn open by claws
const LICHEN := Color(0.34, 0.37, 0.27)
const ASH := Color(0.52, 0.52, 0.57)


func _init(p_seed: int = 7) -> void:
	seed = p_seed
	_setup_noise(_n_cols, 1.0 / 95.0, 3, seed)
	_setup_noise(_n_detail, 1.0 / 22.0, 3, seed + 1)
	_setup_noise(_n_crack, 1.0 / 75.0, 2, seed + 2)
	_setup_noise(_n_strata, 1.0 / 140.0, 2, seed + 3)
	_setup_noise(_n_warp, 1.0 / 260.0, 2, seed + 4)
	_setup_noise(_n_color, 1.0 / 30.0, 3, seed + 5)
	_setup_noise(_n_big, 1.0 / 420.0, 2, seed + 6)
	_setup_noise(_n_crest, 1.0 / 160.0, 3, seed + 7)


func _setup_noise(n: FastNoiseLite, freq: float, octaves: int, s: int) -> void:
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.frequency = freq
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = octaves
	n.seed = s


## Call after setting shaft_xs and the sizes. Places gouges.
func plan() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 3
	gouges.clear()
	if crags:
		_plan_crags(rng)
	# Four sets of claw marks, each from something huge that came down the
	# face. One ends just above a shaft mouth.
	var mouth_x: float = shaft_xs[7] if shaft_xs.size() > 7 else 0.0
	_add_gouge(Vector2(mouth_x - 38.0, 300.0), deg_to_rad(-9.0), 255.0, 4, 11.0, 3.6, 7.5, rng)
	_add_gouge(Vector2(-215.0, 640.0), deg_to_rad(16.0), 330.0, 4, 15.0, 5.0, 10.0, rng)
	_add_gouge(Vector2(185.0, 520.0), deg_to_rad(-21.0), 290.0, 3, 14.0, 4.6, 9.0, rng)
	_add_gouge(Vector2(-470.0, 760.0), deg_to_rad(6.0), 380.0, 4, 17.0, 5.5, 11.0, rng)
	_add_gouge(Vector2(430.0, 420.0), deg_to_rad(-12.0), 210.0, 4, 12.0, 4.0, 8.0, rng)


func _add_gouge(top: Vector2, angle: float, length: float, n: int, spacing: float, width: float, depth: float, rng: RandomNumberGenerator) -> void:
	var dir := Vector2(sin(angle), -cos(angle))
	gouges.append({
		"o": top, "dir": dir, "perp": Vector2(-dir.y, dir.x), "length": length, "n": n,
		"spacing": spacing, "width": width, "depth": depth,
		"bend": rng.randf_range(-0.0006, 0.0006),
		"min": Vector2(minf(top.x, top.x + dir.x * length) - spacing * n - width, top.y - length - 5.0),
		"max": Vector2(maxf(top.x, top.x + dir.x * length) + spacing * n + width, top.y + 5.0),
	})


# ---------------------------------------------------------------- the surface

func _plan_crags(rng: RandomNumberGenerator) -> void:
	_crags.clear()
	var x := -half_extent - 200.0
	while x < half_extent + 200.0:
		# mostly broad shoulders, now and then a tower or a whole massif
		var w := rng.randf_range(70.0, 150.0)
		var up := rng.randf_range(-190.0, 60.0)
		var roll := rng.randf()
		if roll < 0.28:
			w = rng.randf_range(190.0, 330.0)
			up = rng.randf_range(40.0, 250.0)
		elif roll < 0.5:
			w = rng.randf_range(38.0, 66.0)
			up = rng.randf_range(-260.0, 130.0)
		x += w * 0.72
		up -= _worn(x)
		_crags.append([x, w, height + up, rng.randf_range(-0.5, 0.5), rng.randf_range(20.0, 95.0)])
		x += w * 0.72


## Over its last half mile the far side breaks down, tower by tower, into the haze: cut off at full height its
## end stood in the sky as a straight edge.
func _worn(x: float) -> float:
	return (height - 330.0) * smoothstep(half_extent - 900.0, half_extent - 60.0, absf(x))


## Which crag owns (x, y): [how far its rock stands out, height of its head].
## The heads are blunt and broken off aslant, the gullies between them deep.
func _crag(x: float, y: float) -> Vector2:
	var wx := x + _n_warp.get_noise_2d(x * 0.8, y * 0.9) * 60.0 + _n_detail.get_noise_2d(x * 0.35, y * 0.3) * 16.0
	var out := 0.0
	var top := height - 330.0 + _n_crest.get_noise_1d(x * 0.6) * 90.0 - _worn(x) * 0.85
	for c: Array in _crags:
		var u: float = (wx - float(c[0])) / float(c[1])
		if absf(u) > 1.25:
			continue
		# shoulders: two or three big steps down from the head to the flank
		var a := absf(u + _n_cols.get_noise_2d(wx * 0.9, float(c[2])) * 0.35)
		var step := 1.0 - 0.13 * smoothstep(0.30, 0.38, a) - 0.22 * smoothstep(0.62, 0.72, a) - 0.65 * smoothstep(0.92, 1.2, a)
		var h: float = height - 380.0 + (float(c[2]) - height + 380.0) * step + float(c[3]) * float(c[1]) * u
		top = maxf(top, h)
		# lower down a crag is wider than its head
		var spread := lerpf(1.22, 0.92, smoothstep(120.0, height, y))
		var body := 1.0 - smoothstep(0.55, spread, absf(u))
		out = maxf(out, float(c[4]) * body + 26.0 * body)
	return Vector2(out, top)


## Height of the crest at x (ragged, with taller spires).
func crest(x: float) -> float:
	if crags:
		var bite := _n_detail.get_noise_1d(x * 0.8 + 700.0)
		return _crag(x, height).y + _n_cols.get_noise_1d(x * 1.1 + 90.0) * 42.0 + signf(bite) * sqrt(absf(bite)) * 9.0
	var n := _n_crest.get_noise_1d(x)
	var r := 1.0 - absf(_n_crest.get_noise_1d(x * 2.7 + 500.0))
	return height + n * 160.0 + r * r * r * 220.0


## How far the base plane has turned away from the viewer at x (the Wall
## curves back on both sides so it never seems to end).
func bend(x: float) -> float:
	var e := maxf(absf(x) - flat_half, 0.0)
	return -e * e / (420.0 if crags else corner)      # beyond it ends with the mountain, at the rim


## How far the face leans out at height y.
func lean(x: float, y: float) -> float:
	var t := clampf((y - 110.0) / (height - 110.0), 0.0, 1.3)
	var prow := 1.0 + _n_big.get_noise_1d(x) * 0.55
	return overhang * pow(t, 1.6) * prow


## Centre x of the fissure at height y (it wanders a little as it climbs).
func fissure_centre(y: float) -> float:
	return fissure_x + sin(y * 0.045) * 3.2 + sin(y * 0.13 + 1.7) * 1.1


## Half width of the fissure at height y (0 above its top).
func fissure_half(y: float) -> float:
	if is_nan(fissure_x) or y >= fissure_top:
		return 0.0
	var t := clampf(y / fissure_top, 0.0, 1.0)
	return fissure_hw0 * pow(1.0 - t, 0.75) * (1.0 + 0.12 * sin(y * 0.31))


## True where the face is cut away: shaft mouths and the fissure.
func is_open(x: float, y: float, hw: float) -> bool:
	if y < shaft_height and _in_mouth(x, hw):
		return true
	return absf(x - fissure_centre(y)) < fissure_half(y) - 0.4 if not is_nan(fissure_x) else false


## 1 inside and right around a shaft mouth, 0 away from it.
func mouth_mask(x: float, y: float) -> float:
	if not is_nan(fissure_x) and y < fissure_top + 10.0:
		var fd := absf(x - fissure_centre(y)) - fissure_half(y)
		var fm := 1.0 - smoothstep(1.0, 7.0, fd)
		if fm > 0.0:
			return fm
	if y > shaft_height + 12.0:
		return 0.0
	var best := 1e9
	for sx: float in shaft_xs:
		best = minf(best, absf(x - sx))
	var dx := best - shaft_width * 0.5
	var dy := y - shaft_height
	return 1.0 - smoothstep(1.5, 9.0, maxf(dx, dy))


## Returns Vector3(offset, crack 0..1, gouge 0..1).
func sample(x: float, y: float) -> Vector3:
	if crags:
		return _sample_crags(x, y)
	var relief := lerpf(1.4, 36.0, smoothstep(16.0, 280.0, y))
	var wx := x + _n_warp.get_noise_2d(x * 0.5, y * 0.25) * 45.0
	var col := 1.0 - absf(_n_cols.get_noise_2d(wx, y * 0.07))
	col *= col
	var det := _n_detail.get_noise_2d(x, y * 0.55)
	var d := relief * (col * 0.95 + det * 0.32)
	# Deep vertical cracks.
	var cr := absf(_n_crack.get_noise_2d(wx * 1.2, y * 0.045))
	var crack := 1.0 - smoothstep(0.0, 0.075, cr)
	d -= crack * relief * 1.15
	# Strata: overhanging ledges every ~40 m, unevenly spaced (the noise also
	# runs up the face, gently enough that ledges never fold over each other).
	var sy := y + _n_strata.get_noise_2d(x, y * 0.6) * 26.0
	# The beds dip and rise along the Wall, and every ledge comes and goes: whole
	# unbroken ones crossing the upright columns made a grid of boxes.
	sy += _n_strata.get_noise_1d(x * 0.31 + 4000.0) * 75.0
	var bed := floorf(sy / 41.0)
	var f := sy / 41.0 - bed
	var keep := smoothstep(-0.02, 0.38, _n_strata.get_noise_2d(x * 1.35 + bed * 311.0, bed * 97.0))
	# A ledge's top slopes back over two rows of the mesh (_rows): any steeper
	# and a dipping bed showed as a flight of saw teeth from the town.
	var back := clampf(2.2 * _row_step(y) / 41.0, 0.06, 0.45)
	var ledge := smoothstep(minf(0.78 - 0.3 * keep, 0.75 - back), 1.0 - back, f) * (1.0 - smoothstep(1.0 - back, 1.0, f)) * relief * 0.75 * keep
	# Where the Wall turns away its flutes stand edge-on against the sky, and
	# showed as a comb of spikes: there it breaks into great shoulders instead.
	var turn := smoothstep(flat_half - 90.0, flat_half + 160.0, absf(x))
	d = lerpf(d + ledge, d * 0.35 + ledge * 0.5 + (0.5 + _n_big.get_noise_2d(x * 1.6, y * 2.6)) * relief * 2.4, turn)
	# Claw gouges, and the split that runs up from the fissure into the storm.
	var g := gouge(x, y)
	var split := rift(x, y)
	d -= maxf(g, split)
	crack = maxf(crack, clampf(split / 5.0, 0.0, 1.0))
	if split > g:
		g = 0.0
	# Near the ground: shallow and never behind the base plane (the tunnel
	# blocks sit right behind it), flat around the shaft frames.
	var low := smoothstep(22.0, 60.0, y)
	d = lerpf(clampf(d, 0.35, 3.2), d, low)
	d = lerpf(d, 0.25, mouth_mask(x, y))
	return Vector3(d, crack, clampf(g / 6.0, 0.0, 1.0))


## The far side: big forms first (crags, benches where the rock broke back,
## slabs lying at a slant), then blocks, then roughness.
func _sample_crags(x: float, y: float) -> Vector3:
	var up := smoothstep(30.0, 240.0, y)
	var d := _crag(x, y).x * up
	var wx := x + _n_warp.get_noise_2d(x * 0.7, y * 0.7) * 70.0
	# benches: every one climbs, dips and dies out along the Wall
	for b: Array in [[0.23, 34.0], [0.47, 46.0], [0.72, 52.0]]:
		var level: float = height * float(b[0]) + _n_big.get_noise_2d(wx * 1.6, float(b[0]) * 9000.0) * 210.0
		var there := smoothstep(-0.12, 0.25, _n_strata.get_noise_2d(wx * 0.55, float(b[0]) * 5000.0))
		d -= smoothstep(level - 9.0, level + 26.0, y) * float(b[1]) * there * up
	# pillars and chimneys: rock splits downward, each split wandering and ending
	var slant := wx + y * 0.16
	var pillar := _n_cols.get_noise_2d(slant * 0.75, y * 0.13)
	d += pillar * 34.0 * lerpf(0.06, 1.0, up)
	var cr := absf(_n_crack.get_noise_2d(wx * 0.85 - y * 0.1, y * 0.11))
	var there := smoothstep(-0.15, 0.25, _n_strata.get_noise_2d(x * 0.7, y * 0.6))
	var crack := (1.0 - smoothstep(0.0, 0.13, cr)) * there
	d -= crack * 17.0 * up
	# where slabs have come away: shallow steps with sharp edges
	var b0 := _n_detail.get_noise_2d(wx * 0.30 + y * 0.05, y * 0.13) * 4.0
	d += (floorf(b0) + smoothstep(0.35, 1.0, b0 - floorf(b0))) * 4.0 * lerpf(0.12, 1.0, up)
	d += _n_detail.get_noise_2d(x * 0.9, y * 0.55) * lerpf(1.2, 4.0, up)
	var low := smoothstep(22.0, 60.0, y)
	d = lerpf(clampf(d, 0.35, 3.2), maxf(d, 0.35), low)
	return Vector3(d, crack, 0.0)


## Depth in metres of the jagged split over the fissure: from the top of the great maw (tools/wall/maw.py) up into
## the clouds, thinner as it climbs, with two side cracks that die out.
func rift(x: float, y: float) -> float:
	if is_nan(fissure_x) or crags or y < 70.0 or y > 860.0 or absf(x - fissure_x) > 170.0:
		return 0.0
	x -= fissure_x
	var deep := _split(x - _jag(y), lerpf(15.0, 2.6, pow(smoothstep(60.0, 800.0, y), 0.55)) * (1.0 - smoothstep(760.0, 860.0, y)) * (0.8 + 0.45 * absf(fposmod(y / 23.0, 2.0) - 1.0)), 24.0)
	for b: Array in [[262.0, 120.0, 0.62], [415.0, 150.0, -0.5]]:      # [where it leaves, how high it climbs, which way]
		var up: float = (y - float(b[0])) / float(b[1])
		if up > 0.0 and up < 1.0:
			deep = maxf(deep, _split(x - _jag(float(b[0])) - (y - float(b[0])) * float(b[2]) - 5.0 * absf(fposmod(y / 14.0, 2.0) - 1.0), 4.6 * (1.0 - up), 13.0))
	return deep


static func _split(off: float, half: float, deep: float) -> float:
	return deep * minf(half / 5.0, 1.0) * pow(1.0 - minf(absf(off) / half, 1.0), 0.75) if half > 0.05 else 0.0


## Where that split runs: straight stretches with hard corners, as rock breaks.
static func _jag(y: float) -> float:
	const AT := [[70, -2], [150, -3], [188, 9], [214, 3], [262, 14], [300, -4], [322, 1], [378, -17], [415, -6], [470, -21], [505, -9], [580, -26], [622, -12], [700, -24], [860, -10]]
	for k in range(1, AT.size()):
		if y <= AT[k][0]:
			return lerpf(AT[k - 1][1], AT[k][1], (y - AT[k - 1][0]) / float(AT[k][0] - AT[k - 1][0]))
	return -10.0


## Depth in metres of the deepest claw groove at (x, y).
func gouge(x: float, y: float) -> float:
	var best := 0.0
	var p := Vector2(x, y)
	for gd in gouges:
		var mn: Vector2 = gd.min
		var mx: Vector2 = gd.max
		if x < mn.x or x > mx.x or y < mn.y or y > mx.y:
			continue
		var rel: Vector2 = p - (gd.o as Vector2)
		var along: float = rel.dot(gd.dir)
		var length: float = gd.length
		if along < 0.0 or along > length:
			continue
		var perp: float = rel.dot(gd.perp) - along * along * float(gd.bend)
		var n: int = gd.n
		var t_along := along / length
		# Claws bite in hard at the top, drag out thinner at the bottom.
		var taper := pow(sin(PI * clampf(t_along * 0.92 + 0.04, 0.0, 1.0)), 0.6) * lerpf(1.0, 0.55, t_along)
		for k in n:
			var c: float = (k - (n - 1) * 0.5) * float(gd.spacing) * lerpf(1.0, 0.8, t_along)
			var w: float = float(gd.width) * taper
			if w <= 0.01:
				continue
			var t := absf(perp - c) / w
			if t < 1.0:
				best = maxf(best, float(gd.depth) * (1.0 - t * t) * taper)
	return best


func point(x: float, y: float) -> Vector3:
	return Vector3(x, y, bend(x) + lean(x, y) + sample(x, y).x)


func normal(x: float, y: float) -> Vector3:
	var e := 1.5
	var dx := point(x + e, y) - point(x - e, y)
	var dy := point(x, y + e) - point(x, y - e)
	return dx.cross(dy).normalized()


## Vertex colour at (x, y) given sample() output.
func color(x: float, y: float, s: Vector3) -> Color:
	var c := BASALT.lerp(BASALT_COLD, smoothstep(80.0, 650.0, y))
	if crags:      # great beds of darker and rustier rock, dipping along the Wall; pale only where it is fresh or snowed on
		var bed := _n_strata.get_noise_2d(x * 0.3 + 900.0, y * 1.5 + x * 0.22)
		c = c.lerp(Color(0.36, 0.29, 0.26), smoothstep(0.02, 0.4, bed) * 0.7).lerp(WET, smoothstep(0.05, 0.4, -bed) * 0.6)
		c = c * (1.0 + _n_color.get_noise_2d(x * 0.9, y * 0.8) * 0.3)
		# the gullies between the crags see little sky: this is what tells the big forms apart in shade
		var proud := _crag(x, y).x / 105.0
		var pillar := _n_cols.get_noise_2d((x + _n_warp.get_noise_2d(x * 0.7, y * 0.7) * 70.0 + y * 0.16) * 0.75, y * 0.13)
		c = c * lerpf(1.0, lerpf(0.34, 1.3, smoothstep(0.0, 1.0, proud)) * clampf(1.0 + pillar * 1.1, 0.5, 1.4), smoothstep(30.0, 240.0, y))
		c = c.lerp(WET * 0.7, s.y * 0.8)
		return c.lerp(LICHEN, smoothstep(0.1, 0.4, _n_color.get_noise_2d(x * 0.8 + 900.0, y * 0.8)) * (1.0 - smoothstep(60.0, 260.0, y)) * 0.6)
	var v := _n_color.get_noise_2d(x * 2.0, y * 0.6)
	c = c * (1.0 + v * 0.18)
	# Long wet streaks running down.
	var streak := _n_color.get_noise_2d(x * 7.0 + 300.0, y * 0.05)
	c = c.lerp(WET, smoothstep(0.15, 0.45, streak) * 0.75)
	# Cracks are dark.
	c = c.lerp(WET * 0.8, s.y * 0.8)
	# Pale ash and frost toward the crest.
	var ash := _n_color.get_noise_2d(x * 0.5 + 77.0, y * 0.3)
	c = c.lerp(ASH, smoothstep(650.0, 1050.0, y + ash * 160.0) * 0.6)
	# Fresh pale rock inside the claw gouges: these are recent.
	c = c.lerp(FRESH, smoothstep(0.05, 0.6, s.z) * 0.85)
	return c


# ---------------------------------------------------------------- mesh

## Builds the face as mesh arrays. Returns
## { upper: Array of mesh arrays, lower: Array of mesh arrays, strips: Array of [x centre, PackedVector3Array faces] }
## `lower` is the bottom band (casts shadows on the forest); `upper` is the
## rest (no cast shadows, or the town would sit in darkness all day).
## How far the plain face stands back at (x, y), 0..1 of SUNK metres: there carved rock (scripts/wall/foot, made
## by tools/wall/carve_foot.py) is what one sees. Not round the great eye, and not where the great fissure closes.
const SUNK := 50.0
var carved := false
var eye_at := Vector2(0, -999)

func sunk(x: float, y: float) -> float:
	if y < 92.0 or y > 740.0 or absf(x) > flat_half:
		return 0.0
	var wave := _n_strata.get_noise_2d(x * 0.8, y * 0.4 + 700.0)
	var k := smoothstep(92.0, 122.0, y) * (1.0 - smoothstep(560.0, 700.0, y + wave * 70.0)) * (1.0 - smoothstep(flat_half - 130.0, flat_half - 40.0, absf(x) + wave * 40.0))
	k *= smoothstep(105.0, 150.0, Vector2(x, y).distance_to(eye_at) + wave * 30.0)
	if fissure_hw0 > 0.0:
		k *= smoothstep(12.0, 40.0, Vector2(x - fissure_centre(fissure_top), y - fissure_top).length())
	return k


func build_arrays(shadow_split_y: float = 130.0, collide_top: float = 90.0) -> Dictionary:
	var xs := _columns()
	var ys := _rows()
	var nx := xs.size()
	var ny := ys.size()
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var crest_y := PackedFloat32Array()
	crest_y.resize(nx)
	for i in nx:
		crest_y[i] = crest(xs[i])
	verts.resize(nx * ny)
	cols.resize(nx * ny)
	var real_y := PackedFloat32Array()
	real_y.resize(nx * ny)
	for j in ny:
		var yv: float = ys[j]
		for i in nx:
			var x: float = xs[i]
			var y := yv
			if yv > 200.0:
				y = 200.0 + (yv - 200.0) * (crest_y[i] - 200.0) / (height - 200.0)
			var s := sample(x, y)
			var k := j * nx + i
			verts[k] = Vector3(x, y, bend(x) + lean(x, y) + s.x)
			cols[k] = color(x, y, s)
			real_y[k] = y
	_snap_fissure(verts, xs, ys, nx, ny)
	# Crest: pull the top row back and down a little so it reads as a lip.
	var norms := PackedVector3Array()
	norms.resize(nx * ny)
	for j in ny:
		for i in nx:
			var a := verts[j * nx + maxi(i - 1, 0)]
			var b := verts[j * nx + mini(i + 1, nx - 1)]
			var c := verts[maxi(j - 1, 0) * nx + i]
			var d := verts[mini(j + 1, ny - 1) * nx + i]
			norms[j * nx + i] = (b - a).cross(d - c).normalized()
	if carved:
		for k in nx * ny:
			verts[k].z -= sunk(verts[k].x, verts[k].y) * SUNK
	var split_row := 0
	while split_row < ny - 1 and ys[split_row] < shadow_split_y:
		split_row += 1
	# In pieces side by side, so only those in view are drawn: the back of the
	# Wall is nine kilometres wide and most of it is behind you.
	var lower := []
	var upper := []
	for i0 in range(0, nx - 1, PIECE):
		var i1 := mini(i0 + PIECE, nx - 1)
		lower.append(_grid_part(verts, norms, cols, xs, ys, nx, 0, split_row, i0, i1))
		upper.append(_grid_part(verts, norms, cols, xs, ys, nx, split_row, ny - 1, i0, i1))
	var strips := _collision_strips(verts, xs, ys, nx, split_row, collide_top)
	return {"upper": upper, "lower": lower, "strips": strips}


## Collision faces of the lower band, cut into vertical strips about
## COLLISION_STRIP m wide: [[x centre, faces], ...]. One concave shape of the
## whole face took Jolt over a second to build on the main thread (a visible
## freeze); strips are small enough to add one per frame near the player.
const COLLISION_STRIP := 24.0
const PIECE := 64          # columns

func _collision_strips(verts: PackedVector3Array, xs: PackedFloat32Array, ys: PackedFloat32Array,
		nx: int, j_end: int, collide_top: float) -> Array:
	var out: Array = []
	if collide_top <= 0.0:
		return out
	var hw := shaft_width * 0.5
	var faces := PackedVector3Array()
	var x_start := xs[0]
	for i in nx - 1:
		var xmid := (xs[i] + xs[i + 1]) * 0.5
		if absf(xmid) >= flat_half + 60.0:
			continue
		if not faces.is_empty() and xs[i] - x_start >= COLLISION_STRIP:
			out.append([(x_start + xs[i]) * 0.5, faces])
			faces = PackedVector3Array()
		if faces.is_empty():
			x_start = xs[i]
		for j in j_end:
			if ys[j] >= collide_top:
				break
			var ymid := (ys[j] + ys[j + 1]) * 0.5
			var a := j * nx + i
			var b := a + 1
			var c := a + nx
			var d := c + 1
			var mouth := ymid < shaft_height and _in_mouth(xmid, hw)
			if not mouth and not _tri_open(verts[a], verts[c], verts[b]):
				faces.append_array([verts[a], verts[c], verts[b]])
			if not mouth and not _tri_open(verts[b], verts[c], verts[d]):
				faces.append_array([verts[b], verts[c], verts[d]])
	if not faces.is_empty():
		out.append([(x_start + xs[nx - 1]) * 0.5, faces])
	return out


func _grid_part(verts: PackedVector3Array, norms: PackedVector3Array, cols: PackedColorArray,
		xs: PackedFloat32Array, ys: PackedFloat32Array, nx: int, j0: int, j1: int, i0: int, i1: int) -> Array:
	var pv := PackedVector3Array()
	var pn := PackedVector3Array()
	var pc := PackedColorArray()
	var puv := PackedVector2Array()
	var w := i1 - i0 + 1
	var count := (j1 - j0 + 1) * w
	pv.resize(count)
	pn.resize(count)
	pc.resize(count)
	puv.resize(count)
	for j in range(j0, j1 + 1):
		for i in range(i0, i1 + 1):
			var k := j * nx + i
			var o := (j - j0) * w + i - i0
			pv[o] = verts[k]
			pn[o] = norms[k]
			# how open it lies, for the outpost side's rock: behind its neighbours is shade, before them a worn edge
			var c := cols[k]
			var l := clampi(i - 2, 0, nx - 1)
			var r := clampi(i + 2, 0, nx - 1)
			c.a = clampf(0.63 + (verts[k].z - (verts[j * nx + l].z + verts[j * nx + r].z) * 0.5) * 0.05, 0.25, 0.95)
			if carved and not is_nan(fissure_x) and ys[j] < 128.0 and absf(xs[i] - fissure_x) < 44.0:      # at the back of the great maw: as black as that
				c = Color(c.r * 0.14, c.g * 0.14, c.b * 0.14, c.a)
			pc[o] = c
			puv[o] = Vector2(xs[i], ys[j])
	var idx := PackedInt32Array()
	var hw := shaft_width * 0.5
	for j in range(j0, j1):
		var ymid := (ys[j] + ys[j + 1]) * 0.5
		for i in range(i0, i1):
			var xmid := (xs[i] + xs[i + 1]) * 0.5
			if ymid < shaft_height and _in_mouth(xmid, hw):
				continue   # leave the shaft mouths open
			var a := (j - j0) * w + i - i0
			var b := a + 1
			var c := a + w
			var d := c + 1
			# The fissure is cut per triangle along vertices snapped to its edge
			# (_snap_fissure), so its outline follows the crack, not the grid.
			if not _tri_open(pv[a], pv[c], pv[b]):
				idx.append_array([a, c, b])
			if not _tri_open(pv[b], pv[c], pv[d]):
				idx.append_array([b, c, d])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = pv
	arr[Mesh.ARRAY_NORMAL] = pn
	arr[Mesh.ARRAY_COLOR] = pc
	arr[Mesh.ARRAY_TEX_UV] = puv
	arr[Mesh.ARRAY_INDEX] = idx
	return arr


## Half width of the hole cut in the face at height y (the cave's rock comes
## round the edge and covers it, see tools/cave/field.py lip()).
func _cut_half(y: float) -> float:
	return fissure_half(y) + 0.1


## Moves the face vertex nearest each edge of the fissure onto that edge, row
## by row, so the hole's outline runs along the crack instead of in grid steps.
func _snap_fissure(verts: PackedVector3Array, xs: PackedFloat32Array, ys: PackedFloat32Array, nx: int, ny: int) -> void:
	if is_nan(fissure_x):
		return
	for j in ny:
		var y := ys[j]
		if y >= fissure_top:
			continue
		var h := _cut_half(y)
		if h <= 0.3:
			continue
		var c := fissure_centre(y)
		var il := _nearest_col(xs, c - h)
		var ir := _nearest_col(xs, c + h)
		if ir - il < 2:
			continue
		verts[j * nx + il].x = c - h
		verts[j * nx + ir].x = c + h


func _nearest_col(xs: PackedFloat32Array, x: float) -> int:
	var i := xs.bsearch(x)
	if i > 0 and (i >= xs.size() or absf(xs[i - 1] - x) < absf(xs[i] - x)):
		i -= 1
	return i


## True when the whole triangle lies inside the fissure's hole.
func _tri_open(a: Vector3, b: Vector3, c: Vector3) -> bool:
	if is_nan(fissure_x):
		return false
	for p: Vector3 in [a, b, c]:
		if p.y > fissure_top:
			return false
		if absf(p.x - fissure_centre(p.y)) > _cut_half(p.y) + 0.02:
			return false
	return true


func _in_mouth(x: float, hw: float) -> bool:
	for sx: float in shaft_xs:
		if absf(x - sx) < hw:
			return true
	return false


## Column x positions: dense in front of the plateau, sparse far out, with
## exact columns on every shaft edge so the mouths cut cleanly.
func _columns() -> PackedFloat32Array:
	var raw: Array[float] = []
	var x := -half_extent if is_nan(build_from) else build_from
	var end := half_extent if is_nan(build_to) else build_to
	var fine := flat_half if is_nan(fine_half) else fine_half
	while x < end:
		raw.append(x)
		var step := lerpf(near_step, 26.0 if crags else (14.0 if is_nan(fine_half) else 9.0), smoothstep(fine, fine + 450.0, absf(x)))
		x += step
	if raw.size() > 1 and end - raw[raw.size() - 1] < 1.0:
		raw.pop_back()      # (the last column is exactly the end: the next part begins on it)
	raw.append(end)
	var hw := shaft_width * 0.5
	for sx: float in shaft_xs:
		raw.append(sx - hw)
		raw.append(sx + hw)
		raw.append(sx)
	raw.sort()
	var out := PackedFloat32Array()
	for v in raw:
		if out.size() > 0 and v - out[out.size() - 1] < 0.9:
			# keep the forced shaft edge, drop the generic one
			if _is_forced(v, hw):
				out[out.size() - 1] = v
			continue
		out.append(v)
	return out


func _is_forced(v: float, hw: float) -> bool:
	for sx: float in shaft_xs:
		if is_equal_approx(v, sx - hw) or is_equal_approx(v, sx + hw) or is_equal_approx(v, sx):
			return true
	return false


static func _row_step(y: float) -> float:
	return lerpf(2.0, 13.0, smoothstep(40.0, 700.0, y))


## Row heights: fine near the ground, coarse high up. One row exactly on the
## top of the shaft mouths.
func _rows() -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var y := -base_depth
	while y < height:
		out.append(y)
		if y < shaft_height and y + 2.0 > shaft_height:
			out.append(shaft_height)
			y = shaft_height
		y += _row_step(y)
	out.append(height)
	return out
