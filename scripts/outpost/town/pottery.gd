extends RefCounted
## Clay pots. No two are alike: a seed picks the potter's tradition, the shape,
## the hand that threw it, its bands of motifs, its glaze, and what the years did.
##
##   tm.pot("jar", at, seed, 1.0, {"moss": 0.5})     one pot, in a TownMesh's frame
##   Pottery.group(tm, at, out, rng, 4)              a huddle of them against a wall
##
## Options: size (metres high), broken 0..1, plant (an Herbs kind), lying (bool),
## lid (bool), moss 0..1, ware (a key of WARES), collide (bool).
## TownMesh.commit batches the pots by 16 m squares into "<name>Pots" meshes:
## full ones to NEAR metres, simple ones to FAR. Look: art/shaders/pottery.gdshader.
##
## To add a shape: a line in SHAPES. Points are [radius, height] from the foot
## up, as parts of the height; each height must be above the last.
## To add a motif: see tools/sculpt/pottery_motifs.py, then name it in MOTIFS.
## To add a tradition: a line in WARES.

const MOTIFS := ["plain", "wall", "shafts", "eyes", "waves", "leaves", "runes", "meander", "zigzag", "rosettes", "peaks", "crystals", "climbers", "scales", "cord", "flames"]

## p: points, h: [least, most] height in metres, handles
const SHAPES := {
	"amphora": {"p": [[0.09, 0.0], [0.11, 0.03], [0.15, 0.14], [0.27, 0.42], [0.29, 0.58], [0.21, 0.72], [0.10, 0.80], [0.095, 0.93], [0.135, 0.97], [0.13, 1.0]], "h": [0.7, 1.15], "handles": "neck"},
	"jar": {"p": [[0.20, 0.0], [0.22, 0.03], [0.33, 0.25], [0.39, 0.52], [0.36, 0.75], [0.25, 0.89], [0.24, 0.94], [0.28, 0.98], [0.27, 1.0]], "h": [0.5, 1.05], "handles": "lugs"},
	"pithos": {"p": [[0.17, 0.0], [0.20, 0.03], [0.31, 0.28], [0.36, 0.60], [0.33, 0.80], [0.25, 0.90], [0.25, 0.94], [0.30, 0.97], [0.29, 1.0]], "h": [1.05, 1.45], "handles": "four"},
	"bowl": {"p": [[0.30, 0.0], [0.28, 0.08], [0.34, 0.14], [0.62, 0.50], [0.80, 0.84], [0.86, 0.95], [0.85, 1.0]], "h": [0.16, 0.3], "handles": ""},
	"jug": {"p": [[0.18, 0.0], [0.20, 0.04], [0.31, 0.28], [0.32, 0.45], [0.21, 0.66], [0.15, 0.78], [0.17, 0.93], [0.21, 0.98], [0.20, 1.0]], "h": [0.32, 0.55], "handles": "one"},
	"urn": {"p": [[0.22, 0.0], [0.23, 0.04], [0.11, 0.12], [0.12, 0.17], [0.30, 0.36], [0.38, 0.60], [0.33, 0.78], [0.25, 0.86], [0.27, 0.93], [0.34, 0.98], [0.33, 1.0]], "h": [0.55, 0.95], "handles": "loops"},
	"planter": {"p": [[0.40, 0.0], [0.42, 0.05], [0.48, 0.30], [0.58, 0.70], [0.62, 0.84], [0.69, 0.88], [0.71, 0.96], [0.69, 1.0]], "h": [0.34, 0.52], "handles": ""},
	"trough": {"p": [[0.55, 0.0], [0.58, 0.07], [0.80, 0.40], [0.88, 0.75], [0.84, 0.86], [0.92, 0.94], [0.90, 1.0]], "h": [0.26, 0.40], "handles": ""},
	"bottle": {"p": [[0.15, 0.0], [0.17, 0.03], [0.27, 0.22], [0.27, 0.36], [0.16, 0.55], [0.065, 0.68], [0.06, 0.92], [0.10, 0.97], [0.095, 1.0]], "h": [0.34, 0.62], "handles": ""},
	"beehive": {"p": [[0.26, 0.0], [0.29, 0.04], [0.37, 0.20], [0.42, 0.45], [0.37, 0.70], [0.27, 0.84], [0.25, 0.90], [0.29, 0.96], [0.28, 1.0]], "h": [0.42, 0.8], "handles": "lugs"},
}

## clays, paints (the figure, then the filling), glazes, how often glazed,
## what they like to draw, how often carved instead of painted
const WARES := {
	"cliff": {"clay": ["#b98d62", "#c79d70", "#a97b54"], "paint": [["#2b2320", "#8c3b24"], ["#3a2a22", "#d9c39a"]], "glaze": ["#6d8f7a", "#a8763a"], "glazed": 0.35, "likes": ["climbers", "peaks", "waves", "eyes", "meander"], "carved": 0.2},
	"wall": {"clay": ["#7c766c", "#8a8176", "#6b675f"], "paint": [["#35332f", "#c9bfa6"], ["#d2c8ae", "#3c3a36"]], "glaze": ["#5b7f8a", "#4c5f78"], "glazed": 0.3, "likes": ["wall", "shafts", "runes", "cord", "scales"], "carved": 0.8},
	"ember": {"clay": ["#a4512f", "#b4603a", "#8f4128"], "paint": [["#ead9b4", "#2a1c18"], ["#2a1a16", "#e0b25c"]], "glaze": ["#8a2f1c", "#c27a22"], "glazed": 0.45, "likes": ["flames", "zigzag", "rosettes", "eyes", "meander"], "carved": 0.25},
	"deep": {"clay": ["#3d3a3b", "#4a4442", "#332f33"], "paint": [["#8fb0b4", "#c98f4a"], ["#b9a27a", "#6f9aa0"]], "glaze": ["#1f6f74", "#35517a"], "glazed": 0.5, "likes": ["eyes", "crystals", "runes", "shafts", "waves"], "carved": 0.55},
	"moon": {"clay": ["#cdbf9f", "#d8ccb0", "#bfae8c"], "paint": [["#2f4f86", "#7f9cc0"], ["#3c5b4a", "#b8863c"]], "glaze": ["#b9c8bd", "#7fa6ad"], "glazed": 0.6, "likes": ["leaves", "peaks", "rosettes", "waves", "scales"], "carved": 0.1},
}

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const CELL := 16.0
const NEAR := 24.0
const FAR := 85.0

var pots: Array = []       # [seed, kind, Transform3D, options]


func is_empty() -> bool:
	return pots.is_empty()


func add(kind: String, xf: Transform3D, seed_value: int, opts: Dictionary) -> void:
	pots.append([seed_value, kind, xf, opts])


## Everything a seed decides. The same seed and kind always give the same pot.
static func design(kind: String, seed_value: int, opts := {}) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash([seed_value, kind])
	var shape: Dictionary = SHAPES[kind]
	var wares := WARES.keys()
	var ware: Dictionary = WARES[opts.get("ware", wares[r.randi() % wares.size()])]
	var d := {"seed": r.randf(), "kind": kind}
	d.h = float(opts.get("size", r.randf_range(shape.h[0], shape.h[1])))
	# the same form from another hand: fuller, slimmer, its belly higher or lower
	var fat := r.randf_range(0.88, 1.14)
	var belly := r.randf_range(-0.05, 0.05)
	var pts := PackedVector2Array()
	for q: Array in shape.p:
		var y: float = q[1]
		pts.append(Vector2(float(q[0]) * fat * (1.0 + r.randfn(0.0, 0.025)) * d.h, (y + belly * sin(PI * y)) * d.h))
	d.p = pts
	d.handles = shape.handles if r.randf() < 0.85 else ""
	var clay := Color(ware.clay[r.randi() % ware.clay.size()])
	d.clay = clay.lightened(r.randf_range(0.0, 0.07)).darkened(r.randf_range(0.0, 0.10))
	var paint: Array = ware.paint[r.randi() % ware.paint.size()]
	d.paint = Color(paint[0])
	d.fill = Color(paint[1])
	d.glaze = Color(ware.glaze[r.randi() % ware.glaze.size()])
	d.glaze_y = -1.0
	if r.randf() < float(ware.glazed):
		d.glaze_y = r.randf_range(0.25, 0.72) * d.h     # glazed from here up; it ran down from there
	# bands: one wide one on the belly, narrow ones at the shoulder and foot
	var carved := r.randf() < float(ware.carved)
	var likes: Array = ware.likes
	var bands := []
	var small := ["cord", "zigzag", "meander", "scales", "waves", "runes"]
	var y0 := r.randf_range(0.34, 0.42)
	var y1 := y0 + r.randf_range(0.20, 0.30)
	var plainish := r.randf() < 0.12
	if not plainish:
		bands.append([y0, y1, likes[r.randi() % likes.size()], carved])
	if r.randf() < 0.75:
		var t := minf(y1 + r.randf_range(0.02, 0.05), 0.78)
		bands.append([t, t + r.randf_range(0.07, 0.11), small[r.randi() % small.size()], carved if r.randf() < 0.7 else not carved])
	if r.randf() < 0.55 and not plainish:
		var t := y0 - r.randf_range(0.03, 0.06)
		bands.push_front([t - r.randf_range(0.07, 0.12), t, small[r.randi() % small.size()], r.randf() < 0.5])
	d.bands = bands
	# the years: chips out of the rim, or the whole top gone
	var broken: float = opts.get("broken", 0.0)
	var brk := PackedFloat32Array()
	var chips := []
	for k in r.randi_range(0, 3):
		chips.append([r.randf() * TAU, r.randf_range(0.10, 0.30), r.randf_range(0.03, 0.10)])
	var a0 := r.randf() * TAU
	for k in 48:
		var a := TAU * k / 48.0
		var lim := 1.1
		for c in chips:
			var off := absf(angle_difference(a, c[0])) / float(c[1])
			if off < 1.0:
				lim = minf(lim, 1.0 - float(c[2]) * (1.0 - off * off))
		if broken > 0.0:
			var tooth := 0.5 * sin(a * 3.0 + a0 * 5.0) + 0.3 * sin(a * 7.0 + a0) + 0.35 * r.randf_range(-1, 1)
			lim = minf(lim, 1.0 - broken * (0.42 + 0.40 * cos(a - a0)) - 0.07 * tooth)
		brk.append(maxf(lim, 0.16) * d.h)
	d.brk = brk
	d.plant = opts.get("plant", "")
	d.lid = opts.get("lid", r.randf() < 0.3) and broken == 0.0 and d.plant == "" and kind in ["jar", "pithos", "beehive", "urn"]
	d.moss = opts.get("moss", 0.25)
	d.off = Vector2(r.randfn(0, 0.012), r.randfn(0, 0.012))    # thrown a little off centre
	d.ph = r.randf() * TAU
	return d


# ---------------------------------------------------------------- geometry

class Clay:
	## Vertex arrays shared by all pots of one batch.
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()       # angle 0..1, height in metres
	var uv2 := PackedVector2Array()      # strip of the motif sheet, + 32 if carved; place in the band 0..1
	var col := PackedColorArray()        # clay, alpha = how open to the sky
	var c0 := PackedFloat32Array()       # number, glaze line, repeats round the pot, moss
	var c1 := PackedByteArray()          # paint
	var c2 := PackedByteArray()          # glaze
	var c3 := PackedByteArray()          # second paint
	var idx := PackedInt32Array()
	var me := {}
	var xf := Transform3D.IDENTITY
	var repeats := 2.0

	func put(p: Vector3, nn: Vector3, t: Vector2, band: Vector2, light := 1.0) -> int:
		v.append(xf * p)
		n.append((xf.basis * nn).normalized())
		uv.append(t)
		uv2.append(band)
		col.append(Color(me.clay, light))
		c0.append_array([me.seed, me.glaze_y, repeats, me.moss])
		c1.append_array(me.paint8)
		c2.append_array(me.glaze8)
		c3.append_array(me.fill8)
		return v.size() - 1

	## Rows of `w` points each, stitched; `flip` turns the sheet over.
	func stitch(first: int, rows: int, w: int, flip := false) -> void:
		for j in rows - 1:
			for i in w - 1:
				var a := first + j * w + i
				idx.append_array([a, a + w, a + w + 1, a, a + w + 1, a + 1] if flip else [a, a + w + 1, a + w, a, a + 1, a + w + 1])

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_COLOR] = col
		arr[Mesh.ARRAY_CUSTOM0] = c0
		arr[Mesh.ARRAY_CUSTOM1] = c1
		arr[Mesh.ARRAY_CUSTOM2] = c2
		arr[Mesh.ARRAY_CUSTOM3] = c3
		arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
			| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
			| (Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT))
		am.surface_set_name(0, "pottery")
		am.surface_set_material(0, TownMats.get_mat("pottery"))
		return am


static func _bytes(c: Color) -> PackedByteArray:
	return PackedByteArray([c.r8, c.g8, c.b8, 255])


## Radius and its slope at height y, on a smooth curve through the points.
static func _at(p: PackedVector2Array, y: float) -> Vector2:
	var k := 0
	while k < p.size() - 2 and y > p[k + 1].y:
		k += 1
	var a := p[k]
	var b := p[k + 1]
	var h := maxf(b.y - a.y, 1e-5)
	var t := clampf((y - a.y) / h, 0.0, 1.0)
	var m0 := b.x - a.x if k == 0 else (b.x - p[k - 1].x) / maxf(b.y - p[k - 1].y, 1e-5) * h
	var m1 := b.x - a.x if k == p.size() - 2 else (p[k + 2].x - a.x) / maxf(p[k + 2].y - a.y, 1e-5) * h
	var t2 := t * t
	var t3 := t2 * t
	var r := (2 * t3 - 3 * t2 + 1) * a.x + (t3 - 2 * t2 + t) * m0 + (-2 * t3 + 3 * t2) * b.x + (t3 - t2) * m1
	var s := ((6 * t2 - 6 * t) * a.x + (3 * t2 - 4 * t + 1) * m0 + (-6 * t2 + 6 * t) * b.x + (3 * t2 - 2 * t) * m1) / h
	return Vector2(maxf(r, 0.004), s)


static func _turn(c: Clay, d: Dictionary, fine: bool) -> void:
	var sides := 26 if fine else 11
	var h: float = d.h
	var p: PackedVector2Array = d.p
	var wall := clampf(h * 0.035, 0.010, 0.030)
	var limit := PackedFloat32Array()
	var dirs := PackedVector3Array()
	var egg := PackedFloat32Array()
	for i in sides + 1:
		var a := TAU * float(i % sides) / sides
		dirs.append(Vector3(cos(a), 0, sin(a)))
		egg.append(1.0 + 0.012 * sin(a * 2.0 + float(d.ph)))
		limit.append(d.brk[int(roundf(float(i % sides) / sides * 48.0)) % 48])
	var shift := Vector3(d.off.x, 0, d.off.y)
	# strips from the foot to the rim: plain clay, and the bands between
	var strips := []
	var y := 0.0
	for b in d.bands:
		if b[0] * h > y + 0.004:
			strips.append([y, b[0] * h, 0, false])
		strips.append([maxf(b[0] * h, y), b[1] * h, MOTIFS.find(b[2]), b[3]])
		y = b[1] * h
	strips.append([y, h, 0, false])
	for s in strips:
		var y0: float = s[0]
		var tall: float = s[1] - y0
		var rows := (maxi(2, int(ceilf(tall / h * 22.0))) if fine else maxi(1, int(ceilf(tall / h * 8.0)))) + 1
		# motifs keep their proportions: a strip of the sheet is four times as long as high
		c.repeats = maxf(1.0, roundf(TAU * _at(p, y0 + tall * 0.5).x / maxf(tall * 4.0, 0.01)))
		var code := float(s[2]) + (32.0 if s[3] else 0.0)
		var first := c.v.size()
		for j in rows:
			var yj := y0 + tall * float(j) / (rows - 1)
			var qj := _at(p, yj)
			for i in sides + 1:
				var yy := minf(yj, limit[i])
				var q := qj if yy == yj else _at(p, yy)
				var dir := dirs[i]
				c.put(dir * q.x * egg[i] + shift * yy + Vector3(0, yy, 0), Vector3(dir.x, -q.y, dir.z), Vector2(float(i) / sides, yy),
					Vector2(code, clampf((yy - y0) / maxf(tall, 1e-4), 0.0, 1.0)), 0.55 + 0.45 * smoothstep(0.0, 0.16, yy / h))
		c.stitch(first, rows, sides + 1)
	c.repeats = 1.0
	# over the lip and down inside
	var soil := 0.80 * h if d.plant != "" else 0.0
	var bottom: float = soil if soil > 0.0 else (0.10 * h if _at(p, h).x > 0.2 * h or d.get("open", false) else 0.62 * h)
	var first := c.v.size()
	var steps := 5 if fine else 2
	for j in steps + 2:
		for i in sides + 1:
			var top := minf(h, limit[i])
			var yy := top if j < 2 else lerpf(top, minf(bottom, top), pow(float(j - 1) / steps, 1.8))      # close steps at the neck, or it cuts through
			var q := _at(p, yy)
			var dir := dirs[i]
			var out := Vector3(dir.x, -q.y, dir.z).normalized()
			var rr := maxf(q.x * egg[i] - (0.0 if j == 0 else wall), 0.003)
			c.put(dir * rr + shift * yy + Vector3(0, yy, 0), Vector3.UP + out * (0.5 if j == 0 else -0.4) if j < 2 else -out, Vector2(float(i) / sides, yy),
				Vector2(64 if j < 2 else 65, 0), 1.0 if j < 2 else lerpf(0.75, 0.22, float(j - 1) / steps))
	c.stitch(first, steps + 2, sides + 1)
	# the earth of a planted one, or the dark bottom
	var code2 := 66.0 if soil > 0.0 else 65.0
	var mid := c.put(shift * bottom + Vector3(0, bottom + (0.03 * h if soil > 0.0 else 0.0), 0), Vector3.UP, Vector2(0, bottom), Vector2(code2, 0), 0.9 if soil > 0.0 else 0.15)
	var edge := c.v.size()
	for i in sides + 1:
		var yy := minf(bottom, limit[i])
		c.put(dirs[i] * maxf(_at(p, yy).x - wall * 0.8, 0.003) + shift * yy + Vector3(0, yy, 0), Vector3.UP, Vector2(float(i) / sides, bottom), Vector2(code2, 0), 0.6 if soil > 0.0 else 0.15)
	for i in sides:
		c.idx.append_array([mid, edge + i, edge + i + 1])
	if d.lid:
		_lid(c, d, sides)
	_handles(c, d, fine)


static func _lid(c: Clay, d: Dictionary, sides: int) -> void:
	var h: float = d.h
	var r := _at(d.p, h).x
	var prof := [Vector2(r * 1.04, -0.006), Vector2(r * 1.07, 0.012), Vector2(r * 0.95, 0.03), Vector2(r * 0.55, 0.055), Vector2(r * 0.2, 0.066), Vector2(r * 0.13, 0.085), Vector2(r * 0.22, 0.108), Vector2(r * 0.15, 0.128), Vector2(0.001, 0.132)]
	var first := c.v.size()
	var k := clampf(h, 0.5, 1.2)
	for j in prof.size():
		var s: Vector2 = prof[mini(j + 1, prof.size() - 1)] - prof[maxi(j - 1, 0)]
		for i in sides + 1:
			var a := TAU * float(i) / sides
			c.put(Vector3(cos(a) * prof[j].x + d.off.x * h, h + prof[j].y * k, sin(a) * prof[j].x + d.off.y * h), Vector3(cos(a) * s.y, -s.x, sin(a) * s.y), Vector2(float(i) / sides, h), Vector2(0, 0))
	c.stitch(first, prof.size(), sides + 1)


## Rolled clay, pressed on with a thumb at both ends.
static func _handles(c: Clay, d: Dictionary, fine: bool) -> void:
	var h: float = d.h
	var list := []          # angle, from, to, how far out, thickness, sideways (a lug)
	match String(d.handles):
		"neck": list = [[0.0, 0.66, 0.90, 0.13, 0.020, false], [PI, 0.66, 0.90, 0.13, 0.020, false]]
		"loops": list = [[0.0, 0.60, 0.88, 0.12, 0.020, false], [PI, 0.60, 0.88, 0.12, 0.020, false]]
		"one": list = [[0.0, 0.36, 0.92, 0.17, 0.028, false]]
		"lugs": list = [[0.0, 0.70, 0.70, 0.09, 0.026, true], [PI, 0.70, 0.70, 0.09, 0.026, true]]
		"four": list = [[0.0, 0.76, 0.76, 0.06, 0.018, true], [PI * 0.5, 0.76, 0.76, 0.06, 0.018, true], [PI, 0.76, 0.76, 0.06, 0.018, true], [PI * 1.5, 0.76, 0.76, 0.06, 0.018, true]]
	var segs := 10 if fine else 4
	var sides := 7 if fine else 4
	for q in list:
		var a: float = q[0]
		if float(q[2]) * h > float(d.brk[int(a / TAU * 48.0) % 48]) - 0.01:
			continue           # it went with the rim
		var path := PackedVector3Array()
		for k in segs + 1:
			var t := float(k) / segs
			var bow := sin(PI * t)
			if q[5]:
				var aa := a + (t - 0.5) * 0.75
				var y := (float(q[1]) + bow * 0.045) * h
				path.append(Vector3(cos(aa), 0, sin(aa)) * (_at(d.p, y).x - 0.008 + bow * float(q[3]) * h) + Vector3(0, y, 0))
			else:
				var y := lerpf(q[1], q[2], t) * h + bow * 0.05 * h
				var rr := lerpf(_at(d.p, float(q[1]) * h).x, _at(d.p, float(q[2]) * h).x, t) - 0.008
				path.append(Vector3(cos(a), 0, sin(a)) * (rr + pow(bow, 0.75) * float(q[3]) * h) + Vector3(0, y, 0))
		var first := c.v.size()
		var side0 := Vector3.UP if q[5] else Vector3(-sin(a), 0, cos(a))
		for k in segs + 1:
			var dir := (path[mini(k + 1, segs)] - path[maxi(k - 1, 0)]).normalized()
			var s := (side0 - dir * side0.dot(dir)).normalized()
			var u := dir.cross(s)
			var th: float = float(q[4]) * h * (1.0 + 0.55 * pow(absf(float(k) / segs - 0.5) * 2.0, 4.0))
			for i in sides + 1:
				var b := TAU * float(i) / sides
				# a strap, broader than thick
				c.put(path[k] + (s * cos(b) * 1.35 + u * sin(b)) * th, s * cos(b) + u * sin(b) * 1.35, Vector2(float(i) / sides, path[k].y), Vector2(0, 0), 0.9)
		c.stitch(first, segs + 1, sides + 1, true)


## Curved pieces of the same pot on the ground round it.
static func _shards(c: Clay, d: Dictionary, r: RandomNumberGenerator, count: int) -> void:
	var h: float = d.h
	var keep := c.xf
	for k in count:
		var a0 := r.randf()
		var y0 := r.randf_range(0.35, 0.75) * h
		var wide := r.randf_range(0.25, 0.6)
		var tall := r.randf_range(0.10, 0.24) * h
		var rad := _at(d.p, y0).x
		var away := rad + r.randf_range(0.08, 0.55)
		var b := r.randf() * TAU
		# laid on its back: the outside of the curve faces up
		c.xf = keep * Transform3D(Basis(Vector3.UP, r.randf() * TAU) * Basis(Vector3.BACK, PI * 0.5 + r.randfn(0, 0.22)), Vector3(cos(b) * away, 0.02 + rad * (1.0 - cos(wide * 0.5)), sin(b) * away))
		var band: Array = d.bands[r.randi() % d.bands.size()] if d.bands.size() > 0 else [0.0, 1.0, "plain", false]
		c.repeats = maxf(1.0, roundf(TAU * rad / maxf((band[1] - band[0]) * h * 4.0, 0.01)))
		var code := float(MOTIFS.find(band[2])) + (32.0 if band[3] else 0.0)
		var cuts := PackedFloat32Array()
		for q in 20:
			cuts.append(1.0 - 0.45 * absf((q % 5) / 4.0 - 0.5) * absf((q / 5) / 3.0 - 0.5) * 4.0 * r.randf())      # corners gone
		for skin in 2:
			var first := c.v.size()
			for q in 20:
				var u := (q % 5) / 4.0 - 0.5
				var t := (q / 5) / 3.0 - 0.5
				var aa := u * wide * cuts[q]
				var rr := rad - skin * 0.014
				c.put(Vector3(cos(aa) * rr - rad, t * tall * cuts[q], sin(aa) * rr), Vector3(cos(aa), 0, sin(aa)) * (1.0 if skin == 0 else -1.0),
					Vector2(a0 + aa / TAU, y0 + t * tall), Vector2(code if skin == 0 else 64.0, clampf(t + 0.5, 0.0, 1.0)), 0.95)
			c.stitch(first, 4, 5, skin == 1)
	c.xf = keep
	c.repeats = 1.0


static func _model(c: Clay, e: Array, fine: bool) -> void:
	var opts: Dictionary = e[3]
	var d := design(e[1], e[0], opts)
	d.paint8 = _bytes(d.paint)
	d.glaze8 = _bytes(d.glaze)
	d.fill8 = _bytes(d.fill)
	d.open = float(opts.get("broken", 0.0)) > 0.0
	c.me = d
	c.xf = e[2]
	if opts.get("lying", false):
		var widest := 0.0
		for q: Vector2 in d.p:
			widest = maxf(widest, q.x)
		# rolled on its side, the foot a little higher than the mouth
		c.xf = c.xf * Transform3D(Basis(Vector3.BACK, PI * 0.5 + 0.10), Vector3(d.h * 0.45, widest * 0.93, 0)) * Transform3D(Basis(Vector3.UP, d.ph), Vector3.ZERO)
	_turn(c, d, fine)
	if fine and d.open:
		var r := RandomNumberGenerator.new()
		r.seed = e[0]
		c.xf = e[2]
		_shards(c, d, r, r.randi_range(3, 7))


## Makes the meshes: one near and one far per 16 m square.
func commit(parent: Node, node_name: String) -> void:
	for cell in cells():
		commit_cell(parent, node_name, cell)
	pots.clear()


## The same on a worker, a square at a time. TownMesh.commit_paced does it.
func flush(parent: Node, node_name: String) -> void:
	for cell: Array in cells():
		var shelf := Node3D.new()
		await Pace.on_worker(func() -> void: commit_cell(shelf, node_name, cell), "pots")
		if is_instance_valid(parent):
			for mi in shelf.get_children():
				shelf.remove_child(mi)
				parent.add_child(mi, true)
		shelf.free()
	pots.clear()


func cells() -> Array:
	var out := {}
	for e in pots:
		var o: Vector3 = (e[2] as Transform3D).origin
		var key := Vector2i(floori(o.x / CELL), floori(o.z / CELL))
		if not out.has(key):
			out[key] = []
		out[key].append(e)
	return out.values()


func commit_cell(parent: Node, node_name: String, list: Array) -> void:
	var mid := Vector3.ZERO
	for e in list:
		mid += (e[2] as Transform3D).origin / list.size()
	for fine: bool in [true, false]:
		var c := Clay.new()
		for e in list:
			_model(c, [e[0], e[1], Transform3D((e[2] as Transform3D).basis, (e[2] as Transform3D).origin - mid), e[3]], fine)
		var mi := MeshInstance3D.new()
		mi.name = "%sPots%s" % [node_name, "" if fine else "Far"]
		mi.mesh = c.mesh()
		mi.position = mid
		if fine:
			mi.visibility_range_end = NEAR
		else:
			mi.visibility_range_begin = NEAR
			mi.visibility_range_end = FAR
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi, true)


# ---------------------------------------------------------------- placing

## A huddle of `count` pots: a big one at the back, smaller ones in front, now
## and then one with a plant, one lying down, one in pieces.
## out: which way is away from the wall. old 0..1: how ruined and mossy.
static func group(tm: TownMesh, at: Vector3, out: Vector3, rng: RandomNumberGenerator, count: int, old := 0.3, height := Callable()) -> void:
	var along := Vector3(out.z, 0, -out.x)
	var spots: Array = []
	for k in count:
		var big := k == 0
		var kind: String = ["pithos", "amphora", "jar", "urn"][rng.randi() % 4] if big else ["jar", "bowl", "jug", "bottle", "beehive", "planter", "amphora", "urn"][rng.randi() % 8]
		var opts := {"moss": clampf(old + rng.randf_range(-0.15, 0.25), 0.0, 1.0)}
		if rng.randf() < old * 0.55:
			opts.broken = rng.randf_range(0.35, 0.95)
		elif not big and rng.randf() < old * 0.4 and kind in ["jar", "jug", "amphora", "beehive"]:
			opts.lying = true
		if kind == "planter" or (not opts.has("broken") and not opts.has("lying") and kind in ["bowl", "jar"] and rng.randf() < 0.3):
			opts.plant = ["flowers", "spikes", "pot", "bush"][rng.randi() % 4]
		var r := 0.42 if big else (0.45 if opts.has("lying") else 0.26)
		var p := at
		var free := big
		for t in 12:
			if free:
				break
			p = at + along * rng.randf_range(-0.5, 0.5) * (0.7 + count * 0.34) + out * rng.randf_range(0.0, 0.55)
			free = spots.all(func(q): return (q[0] as Vector3).distance_to(p) > r + float(q[1])) and _drop(p, height) < 0.3
		if not free:
			continue
		spots.append([p, r])
		if _drop(p, height) > 0.12:     # nothing lies about on a slope
			opts.erase("broken")
			opts.erase("lying")
		if height.is_valid():
			p.y = float(height.call(p.x, p.z)) - 0.01
		tm.pot(kind, p, rng.randi(), 1.0, opts, rng.randf() * TAU, Vector3(rng.randfn(0, 1.5), 0, rng.randfn(0, 1.5)))


## How much the land falls within reach of a pot's pieces.
static func _drop(p: Vector3, height: Callable) -> float:
	if not height.is_valid():
		return 0.0
	var lo := 1e9
	var hi := -1e9
	for k in 9:
		var h: float = height.call(p.x + (k % 3 - 1) * 0.7, p.z + (k / 3 - 1) * 0.7)
		lo = minf(lo, h)
		hi = maxf(hi, h)
	return hi - lo
