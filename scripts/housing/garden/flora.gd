extends Node3D
## Lily's flowers: what stands where, drawn cheaply. Plants of one kind in one
## square of the garden share a MultiMesh; near you every petal is there, across
## the bed a lighter body, beyond that a plain one (tools/garden/flora.py).
##
##   var f := Flora.new(); parent.add_child(f)
##   var where := f.add("poppy", Transform3D(...), tint)     # [square, number]
##   await f.commit()
##   f.resize(where, 0.0)                                    # picked

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Book := preload("res://scripts/housing/garden/flora_book.gd")
const PlantWake := preload("res://scripts/plants/plant_wake.gd")
const SHADER := preload("res://art/shaders/flora.gdshader")
const SQUARE := 5.6
const NEAR := 5.8               # metres from a square's middle: every petal
const MID := 17.0               # the lighter body
const FAR := 85.0
const SHADE := 20.0             # their shadow is only seen from close by, and only the taller ones throw one
const SHADE_TALL := 0.5
## How tall each kind is (it bends over when pushed as high up as that), and its colours.
const KINDS := {
	"lavender": [0.55, ["9c80e0", "8a6fd6", "b19be8"]], "sage": [0.50, ["7d68d8", "9a7be0", "6a62cf"]], "rosebell": [1.05, ["e57fae", "f0b3c4", "f5dcd2", "c98ad8"]],
	"sunpetal": [0.62, ["ffc433", "ffb02a", "ffd666"]], "moonbell": [0.80, ["fbf8ee", "fff6f0", "fbeee6"]], "violet": [0.18, ["7547cc", "8d63dd", "5d3bb8"]],
	"poppy": [0.62, ["f0461f", "f86a35", "e83324"]], "flax": [0.45, ["7299f7", "8db0fb", "5f86ee"]], "delphinium": [1.20, ["4a5cea", "6f7df2", "8f7be8", "a8c0fa"]],
	"rose": [0.70, ["f79dab", "fbc2c4", "ef7391", "fde6dc"]], "hydrangea": [0.60, ["8fa4f2", "b49cee", "e6a8d6", "a9c8f8"]], "allium": [0.90, ["a868d8", "c18ae6", "8f58cc"]],
	"fern": [0.45, ["ffffff"]], "thyme": [0.09, ["dc96d2", "c9a0e8", "f0c0dc"]], "hosta": [0.40, ["d3c2f0"]], "ramble": [0.0, ["fbdcd0", "f9c2c4", "fff0e4"]],
	"wisteria": [0.0, ["a886f0", "b89cf4", "9474e6"]]}

static var _mats := {}

var _list := {}                 # square -> [[Transform3D, Color], ...]
var _meshes := {}               # square -> MultiMeshes of its three grades
var _rest := {}                 # where -> its own Transform3D
var _last := {}                 # square -> its farthest grade's node
var _also := {}                 # where -> [[MultiMesh, number in it, Transform3D], ...]: the bed seen from afar, the shadows
var beds: Array[Rect2] = []     # (home space, x z): see _from_afar
var count := 0
var tops: Array[Vector3] = []    # of flowers a butterfly would sit on
var _soft := {}                 # half metres of ground -> [height, colour, foot] of the tallest plant there


static func material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		var tall: float = KINDS[kind][0]
		m.set_shader_parameter("supple", 1.7 / maxf(tall, 0.12))
		m.set_shader_parameter("hang", 1.0 if tall == 0.0 else 0.0)
		PlantWake.join(m)
		_mats[kind] = m
	return _mats[kind]


## 0 by day .. 1 at night: the moonbells keep a little light in them.
static func set_night(n: float) -> void:
	for kind: String in _mats:
		_mats[kind].set_shader_parameter("dusk", smoothstep(0.3, 1.0, n))
		_mats[kind].set_shader_parameter("night", smoothstep(0.3, 1.0, n) * (6.0 if kind == "moonbell" else 0.8))


## One of the kind's own colours, never twice quite the same.
static func tint(kind: String, which: int, rng: RandomNumberGenerator) -> Color:
	var of: Array = KINDS[kind][1]
	var c := Color(of[which % of.size()])
	return Color.from_hsv(fposmod(c.h + rng.randf_range(-0.014, 0.014), 1.0), clampf(c.s * rng.randf_range(0.88, 1.10), 0.0, 1.0), clampf(c.v * rng.randf_range(0.92, 1.05), 0.0, 1.0))


func add(kind: String, xf: Transform3D, colour: Color) -> Array:
	var key := "%s %d %d" % [kind, floori(xf.origin.x / SQUARE), floori(xf.origin.z / SQUARE)]
	if not _list.has(key):
		_list[key] = []
	colour.a = fposmod(xf.origin.x * 7.13 + xf.origin.z * 3.71, 1.0)
	_list[key].append([xf, colour])
	count += 1
	var tall: float = KINDS[kind][0]
	if tall > 0.0:
		var c := Vector2i(floori(xf.origin.x * 2.0), floori(xf.origin.z * 2.0))
		if not _soft.has(c) or float(_soft[c][0]) < tall:
			_soft[c] = [tall, Color(colour, 1.0), xf.origin]
	if tall > 0.4 and kind != "fern" and count % 3 == 0:
		tops.append(xf.origin + xf.basis.y * tall * 0.97)
	return [key, _list[key].size() - 1]


func commit() -> void:
	var n := 0
	for key: String in _list:
		_square(key, _list[key])
		n += 1
		if n % 6 == 0:
			await Pace.rest("garden: flowers")
	if not beds.is_empty():
		_from_afar()
	_shadows()
	_list.clear()


func _square(key: String, plants: Array) -> void:
	var kind := key.get_slice(" ", 0)
	var book: Book = load("res://models/garden/flora/%s.res" % kind)
	var body := absi(hash(key)) % Book.VARIANTS
	# all three grades and the shadow stand round the square's middle, so they change over together
	var box := AABB((plants[0][0] as Transform3D).origin, Vector3.ZERO)
	for p: Array in plants:
		box = box.expand((p[0] as Transform3D).origin)
	box = box.grow(0.8)
	var mid := box.get_center()
	var grades: Array[MultiMesh] = []
	for g in Book.GRADES:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true          # the Compatibility renderer draws them black without
		mm.mesh = book.body(body, g)
		mm.instance_count = plants.size()
		for i in plants.size():
			var xf: Transform3D = plants[i][0]
			mm.set_instance_transform(i, Transform3D(xf.basis, xf.origin - mid))
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, plants[i][1])
		grades.append(mm)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		mi.custom_aabb = AABB(box.position - mid, box.size)
		mi.material_override = material(kind)
		mi.visibility_range_begin = [0.0, NEAR, MID][g]
		mi.visibility_range_end = [NEAR, MID, FAR][g]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		if g == Book.GRADES - 1:
			_last[key] = mi
	_meshes[key] = [grades, mid]


## Seen from outside the garden every kind is drawn in one go per bed, not once per
## square. A bed's piece hides its squares while it shows (visibility_parent).
## beds: rectangles (home space, x z); a square belongs to the first it lies in, or the last.
func _from_afar() -> void:
	var of := {}                        # "kind bed" -> [square, ...]
	for key: String in _list:
		var mid: Vector3 = _meshes[key][1]
		var b := beds.size() - 1
		for i in beds.size():
			if beds[i].has_point(Vector2(mid.x, mid.z)):
				b = i
				break
		var k := "%s %d" % [key.get_slice(" ", 0), b]
		if not of.has(k):
			of[k] = []
		of[k].append(key)
	for k: String in of:
		if of[k].size() < 2:
			continue
		var kind := k.get_slice(" ", 0)
		var all: Array = []              # [[square, number, Transform3D, Color], ...]
		for key: String in of[k]:
			for i in _list[key].size():
				all.append([key, i, _list[key][i][0], _list[key][i][1]])
		var bed: Rect2 = beds[int(k.get_slice(" ", 1))]
		var mid := Vector3(bed.get_center().x, (all[0][2] as Transform3D).origin.y, bed.get_center().y)
		var wide := 0.0                  # so that none of them is near enough to be drawn better
		for e: Array in all:
			wide = maxf(wide, Vector2(e[2].origin.x - mid.x, e[2].origin.z - mid.z).length())
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = _spread((load("res://models/garden/flora/%s.res" % kind) as Book).body(0, Book.GRADES - 1), all, mid)
		mi.position = mid
		mi.custom_aabb = AABB(Vector3(-bed.size.x * 0.5, -2.0, -bed.size.y * 0.5), Vector3(bed.size.x, 5.0, bed.size.y))
		mi.material_override = material(kind)
		mi.visibility_range_begin = wide + MID
		mi.visibility_range_end = FAR
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		for key: String in of[k]:
			var one: MultiMeshInstance3D = _last[key]
			one.visibility_range_end = 0.0
			one.visibility_parent = one.get_path_to(mi)


## One MultiMesh of plants [[square, number, Transform3D, Color], ...] round `mid`, which resize() then finds too.
func _spread(mesh: Mesh, plants: Array, mid: Vector3) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = plants.size()
	for i in plants.size():
		var e: Array = plants[i]
		var xf := Transform3D((e[2] as Transform3D).basis, (e[2] as Transform3D).origin - mid)
		mm.set_instance_transform(i, xf)
		mm.set_instance_color(i, Color.WHITE)
		mm.set_instance_custom_data(i, e[3])
		var also: Array = _also.get_or_add([e[0], e[1]], [])
		also.append([mm, i, xf])
	return mm


## The shadows of the taller kinds, in bigger squares: drawn once more for every
## part of the sun's shadow map, so there should be few of them.
func _shadows() -> void:
	var big := {}                       # "kind x z" -> [[square, number, Transform3D, Color], ...]
	for key: String in _list:
		var kind := key.get_slice(" ", 0)
		if float(KINDS[kind][0]) < SHADE_TALL:
			continue
		for i in _list[key].size():
			var xf: Transform3D = _list[key][i][0]
			var sq := "%s %d %d" % [kind, floori(xf.origin.x / (SQUARE * 2.0)), floori(xf.origin.z / (SQUARE * 2.0))]
			if not big.has(sq):
				big[sq] = []
			big[sq].append([key, i, xf, _list[key][i][1]])
	for sq: String in big:
		var kind := sq.get_slice(" ", 0)
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = _spread((load("res://models/garden/flora/%s.res" % kind) as Book).body(0, 2), big[sq], Vector3.ZERO)
		mi.material_override = material(kind)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		mi.visibility_range_end = SHADE
		add_child(mi)


## What stands within a step of a spot (home space): [height, colour, foot], or [].
func soft_at(p: Vector3) -> Array:
	var best: Array = []
	for d: Vector2 in [Vector2.ZERO, Vector2(0.3, 0), Vector2(-0.3, 0), Vector2(0, 0.3), Vector2(0, -0.3)]:
		var e: Array = _soft.get(Vector2i(floori((p.x + d.x) * 2.0), floori((p.z + d.y) * 2.0)), [])
		if not e.is_empty() and (best.is_empty() or float(e[0]) > float(best[0])) and Vector2(e[2].x - p.x, e[2].z - p.z).length() < 0.62:
			best = e
	return best


## Grows a plant to `size` of itself (0 = picked).
func resize(where: Array, size: float) -> void:
	var grades: Array = _meshes[where[0]][0]
	if not _rest.has(where):
		_rest[where] = grades[0].get_instance_transform(where[1])
	var xf: Transform3D = _rest[where]
	for mm: MultiMesh in grades:
		mm.set_instance_transform(where[1], Transform3D(xf.basis.scaled(Vector3.ONE * maxf(size, 0.001)), xf.origin))
	for e: Array in _also.get(where, []):
		(e[0] as MultiMesh).set_instance_transform(e[1], Transform3D((e[2] as Transform3D).basis.scaled(Vector3.ONE * maxf(size, 0.001)), (e[2] as Transform3D).origin))


# ------------------------------------------------------------------ planting

## Room each kind needs round it (metres).
const ROOM := {"lavender": 0.40, "sage": 0.42, "rosebell": 0.40, "sunpetal": 0.38, "moonbell": 0.36, "violet": 0.25, "poppy": 0.36, "flax": 0.30,
	"delphinium": 0.44, "rose": 0.62, "hydrangea": 0.80, "allium": 0.40, "fern": 0.55, "thyme": 0.36, "hosta": 0.50}


## Fills a plot the way a gardener does: in drifts that run into each other, low
## in front and tall behind, with here and there a guest from next door.
##   box: the plot (x, z). at(x, z) -> Vector3 on the ground, or null where nothing may stand.
##   depth(x, z) -> 0 at the front edge .. 1 at the back.
##   layers: [[depth it starts at, [kinds]], ...]
##   placed(kind, where, position): told of every plant.
func plant(box: Rect2, layers: Array, at: Callable, depth: Callable, rng: RandomNumberGenerator, placed := Callable()) -> void:
	const DRIFT := 1.55
	# the middles of the drifts, each with its kind and colour
	var hearts := {}
	var nx := int(ceil(box.size.x / DRIFT))
	var nz := int(ceil(box.size.y / DRIFT))
	for iz in nz:
		for ix in nx:
			var p := box.position + Vector2(ix + rng.randf_range(0.1, 0.9), iz + rng.randf_range(0.1, 0.9)) * DRIFT
			var d: float = depth.call(p.x, p.y)
			var kinds: Array = layers[0][1]
			for l: Array in layers:
				if d + rng.randf_range(-0.05, 0.05) >= float(l[0]):
					kinds = l[1]
			var kind: String = kinds[rng.randi() % kinds.size()]
			for k in 6:                    # not what already grows beside it
				var twin := false
				for near: Vector2i in [Vector2i(ix - 1, iz), Vector2i(ix, iz - 1), Vector2i(ix - 1, iz - 1), Vector2i(ix + 1, iz - 1)]:
					twin = twin or (hearts.has(near) and hearts[near][1] == kind)
				if not twin:
					break
				kind = kinds[rng.randi() % kinds.size()]
			hearts[Vector2i(ix, iz)] = [p, kind, rng.randi() % 4]
	_taken = {}                           # coarse grid of what stands already
	var tries := int(box.get_area() * 34.0)
	for n in tries:
		var x := rng.randf_range(box.position.x, box.end.x)
		var z := rng.randf_range(box.position.y, box.end.y)
		var here := Vector2(x, z)
		var c := Vector2i(((here - box.position) / DRIFT).floor())
		var best := 1.0e9
		var second := 1.0e9
		var heart: Array = []
		var next: Array = []
		for iz in range(c.y - 1, c.y + 2):
			for ix in range(c.x - 1, c.x + 2):
				var h: Array = hearts.get(Vector2i(ix, iz), [])
				if h.is_empty():
					continue
				var far := here.distance_to(h[0]) + 0.22 * sin(x * 5.0 + h[2]) * sin(z * 4.3 + h[2])
				if far < best:
					second = best
					next = heart
					best = far
					heart = h
				elif far < second:
					second = far
					next = h
		if heart.is_empty():
			continue
		if not next.is_empty() and rng.randf() < 0.10:
			heart = next
		var kind: String = heart[1]
		var room: float = ROOM[kind]
		if not _free(here, room):
			continue
		var spot: Variant = at.call(x, z)
		if spot == null:
			continue
		var s := rng.randf_range(0.82, 1.18)
		var lean := Basis(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.07))
		var b := lean * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.90, 1.12), s))
		var where := add(kind, Transform3D(b, spot), tint(kind, heart[2] if rng.randf() < 0.8 else rng.randi() % 4, rng))
		_take(here, room)
		if placed.is_valid():
			placed.call(kind, where, spot)


## Low things in the bare earth that plant() left: call it right after.
func fill(box: Rect2, kinds: Array, at: Callable, rng: RandomNumberGenerator, placed := Callable()) -> void:
	var patches := FastNoiseLite.new()
	patches.seed = 17
	patches.frequency = 0.35
	for n in int(box.get_area() * 26.0):
		var here := Vector2(rng.randf_range(box.position.x, box.end.x), rng.randf_range(box.position.y, box.end.y))
		if not _free(here, 0.27):
			continue
		var spot: Variant = at.call(here.x, here.y)
		if spot == null:
			continue
		var kind: String = kinds[clampi(int((patches.get_noise_2dv(here) * 1.4 + 0.5) * kinds.size()), 0, kinds.size() - 1)]
		var s := rng.randf_range(0.70, 1.05)
		var where := add(kind, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), spot), tint(kind, int(here.x + here.y), rng))
		_take(here, 0.27)
		if placed.is_valid():
			placed.call(kind, where, spot)


var _taken := {}


func _take(p: Vector2, room: float) -> void:
	var g := Vector2i((p / 0.8).floor())
	if not _taken.has(g):
		_taken[g] = []
	_taken[g].append([p, room])


func _free(p: Vector2, room: float) -> bool:
	var g := Vector2i((p / 0.8).floor())
	for iz in range(g.y - 1, g.y + 2):
		for ix in range(g.x - 1, g.x + 2):
			for o: Array in _taken.get(Vector2i(ix, iz), []):
				if p.distance_to(o[0]) < (room + float(o[1])) * 0.5:
					return false
	return true
