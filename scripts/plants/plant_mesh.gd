extends RefCounted
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## Grows the trees: a real trunk and branches, leaves on cards at the twigs.
## Every species has three versions of the same tree (near, middle, far) that
## PlantField swaps by distance. Vertex layout: see plant_card_body.gdshaderinc.
##
##   PlantMesh.lod("oak", variant, 0..2, toon) -> ArrayMesh   (cached)

const PlantMotion := preload("res://scripts/plants/plant_motion.gd")
const VARIANTS := 2
## Near mesh up to x metres, middle mesh up to y, far mesh after that.
const LODS := Vector2(38.0, 130.0)
const BARK := 14     # the card layer that means bark in a mesh from whole()
const MID_LAYER := {0: 3, 1: 3, 6: 3, 7: 7, 8: 8}

enum { SPRIG, ROUND, SPRUCE, CLUMP, CONIFER, FERN, SHRUB, BLOSSOM, TWIGS, MOSS, PINE }

## h: height, r: trunk radius, from: where branches start (0..1 of h), n: main
## branches, len: branch length / h, rise: how steeply they climb, card: leaf
## card size, layer: leaf texture, flex: how much the whole tree leans.
const SPECIES := {
	"oak": {"roots": "oak", "h": 7.5, "r": 0.42, "from": 0.34, "n": 8, "len": 0.5, "rise": 0.55, "subs": 4, "card": 1.5, "layer": SPRIG, "flex": 0.035, "bark": "oak"},
	"elm": {"roots": "elm", "h": 10.5, "r": 0.38, "from": 0.35, "n": 10, "len": 0.28, "rise": 1.1, "subs": 3, "card": 1.45, "layer": ROUND, "flex": 0.04, "bark": "oak"},
	"spreading": {"roots": "spreading", "h": 6.0, "r": 0.5, "from": 0.38, "n": 8, "len": 0.72, "rise": 0.28, "subs": 4, "card": 1.5, "layer": SPRIG, "flex": 0.025, "bark": "oak"},
	"aspen": {"roots": "aspen", "h": 10.0, "r": 0.2, "from": 0.4, "n": 12, "len": 0.19, "rise": 0.8, "subs": 2, "card": 1.15, "layer": ROUND, "flex": 0.07, "bark": "birch"},
	"poplar": {"roots": "poplar", "h": 11.0, "r": 0.28, "from": 0.16, "n": 16, "len": 0.17, "rise": 2.6, "subs": 2, "card": 1.2, "layer": ROUND, "flex": 0.06, "bark": "oak"},
	"blossom": {"roots": "blossom", "h": 5.6, "r": 0.28, "from": 0.34, "n": 8, "len": 0.5, "rise": 0.5, "subs": 4, "card": 1.2, "layer": BLOSSOM, "accent": 5, "flex": 0.045, "bark": "oak"},
	"dead": {"roots": "dead", "h": 7.0, "r": 0.36, "from": 0.35, "n": 6, "len": 0.36, "rise": 0.5, "subs": 2, "card": 1.5, "layer": TWIGS, "flex": 0.015, "bark": "dead"},
	"mossy": {"roots": "mossy", "h": 7.5, "r": 0.4, "from": 0.35, "n": 8, "len": 0.42, "rise": 0.3, "subs": 2, "card": 1.4, "layer": TWIGS, "moss": true, "flex": 0.02, "bark": "mossy"},
	"spruce": {"roots": "spruce", "h": 11.0, "r": 0.3, "conifer": true, "whorls": 15, "reach": 2.7, "low": 0.14, "droop": 0.35, "layer": SPRUCE, "flex": 0.04, "bark": "pine"},
	"fir": {"roots": "fir", "h": 13.0, "r": 0.3, "conifer": true, "whorls": 18, "reach": 2.1, "low": 0.1, "droop": 0.1, "layer": SPRUCE, "flex": 0.045, "bark": "pine"},
	"pine": {"roots": "pine", "h": 11.5, "r": 0.36, "conifer": true, "whorls": 9, "reach": 2.9, "low": 0.42, "droop": -0.25, "layer": PINE, "flex": 0.035, "bark": "pine"},
	"shrub": {"low_plant": true, "cards": 13, "card": 1.25, "layer": SHRUB, "flex": 0.1},
	"flower_shrub": {"low_plant": true, "cards": 13, "card": 1.2, "layer": BLOSSOM, "accent": 1, "flex": 0.1},
	"heather": {"low_plant": true, "cards": 13, "card": 1.2, "layer": BLOSSOM, "accent": 7, "flex": 0.1},
	# only the leaves: hung on the branches of hand-built trees (the heart tree)
	"crown": {"h": 2.4, "r": 0.1, "crown": true, "cards": 70, "card": 1.35, "layer": SPRIG, "flex": 0.02},
	# the Heart Tree's own, which shine a little: green-gold leaves, and rose blossom
	"heart_leaf": {"h": 2.4, "r": 0.1, "crown": true, "cards": 64, "card": 1.3, "layer": SPRIG, "flex": 0.012, "shine": 0.5},
	"heart_bloom": {"h": 2.4, "r": 0.1, "crown": true, "cards": 64, "card": 1.3, "layer": BLOSSOM, "accent": 5, "flex": 0.012, "shine": 0.75},
	"fern": {"low_plant": true, "cards": 9, "card": 1.15, "layer": FERN, "lie": 0.75, "flex": 0.12},
}

## How each kind holds on to the ground (_foot), lengths in trunk radii.
## n: main roots, flare: how far the ridges stand out of the trunk, up: how high
## they climb it, sharp: 1 = soft swells, 6 = thin fins, reach: how far a root
## runs, thick: its radius, wander: how much it winds, fork: chance to split.
## They lie in the earth (Noah: "make sure they are lower into the ground"): only their backs show.
const ROOTS := {
	"oak": {"n": 6, "flare": 1.25, "up": 4.2, "sharp": 2.2, "reach": 7.0, "thick": 0.46, "wander": 0.35, "fork": 0.8},
	"spreading": {"n": 7, "flare": 1.5, "up": 3.4, "sharp": 2.0, "reach": 8.0, "thick": 0.44, "wander": 0.55, "fork": 0.9},
	"elm": {"n": 5, "flare": 1.7, "up": 7.0, "sharp": 5.0, "reach": 5.0, "thick": 0.36, "wander": 0.2, "fork": 0.5},
	"poplar": {"n": 4, "flare": 1.1, "up": 5.5, "sharp": 4.0, "reach": 5.0, "thick": 0.36, "wander": 0.25, "fork": 0.4},
	"aspen": {"n": 5, "flare": 0.75, "up": 2.6, "sharp": 2.0, "reach": 9.0, "thick": 0.34, "wander": 0.5, "fork": 0.6},
	"blossom": {"n": 6, "flare": 1.1, "up": 3.2, "sharp": 1.8, "reach": 8.0, "thick": 0.46, "wander": 0.95, "fork": 0.7},
	"dead": {"n": 6, "flare": 1.0, "up": 3.0, "sharp": 3.0, "reach": 7.5, "thick": 0.36, "wander": 0.8, "fork": 0.7},
	"mossy": {"n": 7, "flare": 1.0, "up": 3.4, "sharp": 2.4, "reach": 6.5, "thick": 0.4, "wander": 0.45, "fork": 0.5},
	"spruce": {"n": 8, "flare": 0.65, "up": 1.9, "sharp": 2.6, "reach": 10.0, "thick": 0.32, "wander": 0.4, "fork": 0.75},
	"fir": {"n": 7, "flare": 0.7, "up": 2.2, "sharp": 2.6, "reach": 8.0, "thick": 0.34, "wander": 0.3, "fork": 0.6},
	"pine": {"n": 6, "flare": 0.85, "up": 2.2, "sharp": 2.2, "reach": 9.5, "thick": 0.38, "wander": 0.65, "fork": 0.8},
}

static var _meshes := {}
static var _mats := {}
static var _ahead: Array = []     # still to be modelled by prepare()
static var _busy := false
static var _cards: Texture2DArray


class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()
	var c0 := PackedByteArray()
	var idx := PackedInt32Array()

	func vert(p: Vector3, nrm: Vector3, t: Vector2, phase: float, sway: float, flutter: float, ao: float, layer: int, accent: int, c: Color) -> void:
		v.append(p)
		n.append(nrm)
		uv.append(t)
		uv2.append(Vector2(phase, sway))
		col.append(c)
		c0.append(clampi(int(flutter * 255.0), 0, 255))
		c0.append(clampi(int(ao * 255.0), 0, 255))
		c0.append(clampi(int(round(layer / 16.0 * 255.0)), 0, 255))
		c0.append(clampi(int(round(accent / 8.0 * 255.0)), 0, 255))

	## Takes another one in, with `a` as the alpha of its colours and all of it on card layer `layer` (-1 = as it is).
	func take(o: Buf, a: float, layer: int) -> void:
		var base := v.size()
		v.append_array(o.v)
		n.append_array(o.n)
		uv.append_array(o.uv)
		uv2.append_array(o.uv2)
		for c in o.col:
			col.append(Color(c, a))
		var at := c0.size()
		c0.append_array(o.c0)
		if layer >= 0:
			for i in o.v.size():
				c0[at + i * 4 + 2] = int(round(layer / 16.0 * 255.0))
		for i in o.idx:
			idx.append(base + i)

	func add_to(m: ArrayMesh, mat: Material) -> void:
		if v.is_empty():
			return
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		a[Mesh.ARRAY_COLOR] = col
		a[Mesh.ARRAY_CUSTOM0] = c0
		a[Mesh.ARRAY_INDEX] = idx
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA8_UNORM << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		m.surface_set_material(m.get_surface_count() - 1, mat)


static func is_low(species: String) -> bool:
	return SPECIES[species].get("low_plant", false)


## Middle of the crown over the foot, for leaves shaken loose.
static func crown_height(species: String) -> float:
	return 0.6 if is_low(species) else float(SPECIES[species].h) * 0.68


static func lod(species: String, variant: int, level: int, toon: bool) -> ArrayMesh:
	var key := "%s/%d/%d/%s" % [species, variant, level, toon]
	if not _meshes.has(key):
		_meshes[key] = _dress(_shaped(species, variant, level), species, level, toon)
	return _meshes[key]


## The triangles alone: safe on any thread.
static func _shaped(species: String, variant: int, level: int) -> Array:
	var sp: Dictionary = SPECIES[species]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(species) + variant * 7919
	var bark := Buf.new()
	var leaf := Buf.new()
	if sp.get("low_plant", false):
		_low_plant(leaf, sp, rng, level)
	elif sp.get("crown", false):
		_crown(leaf, sp, rng, level)
	elif sp.get("conifer", false):
		_conifer(bark, leaf, sp, rng, level)
	else:
		_broadleaf(bark, leaf, sp, rng, level)
	return [bark, leaf]


static func _dress(bufs: Array, species: String, level: int, toon: bool) -> ArrayMesh:
	var m := ArrayMesh.new()
	(bufs[0] as Buf).add_to(m, bark_mat(str(SPECIES[species].get("bark", "oak")), float(SPECIES[species].flex), level, toon))
	(bufs[1] as Buf).add_to(m, leaf_mat(species, level, toon))
	return m


## The far version of both shapes of a kind, trunk and leaves in one surface, so that a cell of
## far trees is one draw and not four. A tree picks its shape by its colour's alpha (whole_color).
static func whole(species: String, toon: bool) -> ArrayMesh:
	var key := "%s/whole/%s" % [species, toon]
	if not _meshes.has(key):
		_meshes[key] = _dress_whole(_shaped_whole(species), species, toon)
	return _meshes[key]


## whole(), shaped on a worker the first time (an oak held a frame for 30 ms). Await it, then ask whole().
static func whole_ready(species: String, toon: bool) -> void:
	var key := "%s/whole/%s" % [species, toon]
	if _meshes.has(key):
		return
	var got := []
	await PaceJobs.on_worker(func() -> void: got.append(_shaped_whole(species)), "plants: far shape")
	if not _meshes.has(key) and not got.is_empty():
		_meshes[key] = _dress_whole(got[0], species, toon)


static func _shaped_whole(species: String) -> Buf:
	var all := Buf.new()
	for variant in VARIANTS:
		var bufs := _shaped(species, variant, 2)
		for i in 2:
			all.take(bufs[i], 1.0 if variant == 0 else 0.5, BARK if i == 0 else -1)
	return all


static func _dress_whole(all: Buf, species: String, toon: bool) -> ArrayMesh:
	var m := ArrayMesh.new()
	all.add_to(m, whole_mat(species, toon))
	return m


static func whole_color(leaf: Color, variant: int) -> Color:
	return Color(leaf, 1.0 if variant == 0 else 0.5)


## Models what will be wanted near you before you are there, one after the other on a worker:
## on the spot a kind cost 7 to 12 ms as it came near. Nobody has to wait for it.
static func prepare(kinds: Array, toon: bool) -> void:      # [[species, variant], ...]
	for k: Array in kinds:
		for level in 2:
			var job := [k[0], k[1], level, toon]
			if not _ahead.has(job):
				_ahead.append(job)
	if _busy:
		return
	_busy = true
	var tree := Engine.get_main_loop() as SceneTree
	while not _ahead.is_empty():
		var j: Array = _ahead.pop_front()
		var key := "%s/%d/%d/%s" % j
		if _meshes.has(key):
			continue
		var got := []
		var id := PaceJobs.add_task(func() -> void: got.append(_shaped(j[0], j[1], j[2])), false, "plants: near shape")
		while not PaceJobs.task_done(id):
			await tree.process_frame
		PaceJobs.task_wait(id)
		if not _meshes.has(key):
			_meshes[key] = _dress(got[0], j[0], j[2], j[3])
		await tree.process_frame
	_busy = false


# ---------------------------------------------------------------- shapes

static func _broadleaf(bark: Buf, leaf: Buf, sp: Dictionary, rng: RandomNumberGenerator, level: int) -> void:
	var h: float = sp.h * rng.randf_range(0.9, 1.12)
	var lean := Vector3(rng.randf_range(-0.09, 0.09), 0, rng.randf_range(-0.09, 0.09)) * h
	var trunk := PackedVector3Array()
	var radii := PackedFloat32Array()
	var wob := rng.randf() * TAU
	for i in 7:
		var t := i / 6.0
		trunk.append(Vector3(0, -0.3 + (h * 0.86 + 0.3) * t, 0) + lean * t * t + Vector3(sin(t * 5.0 + wob), 0, cos(t * 4.1 + wob)) * 0.025 * h * t)
		radii.append(sp.r * (1.5 if i == 0 else 1.0) * lerpf(1.0, 0.22, t))
	_tube(bark, trunk, radii, [13, 7, 4][level], 0.0, 0.0, 0.0, 1 if level < 2 else 2, false)
	for k in 5:
		rng.randf()      # (keeps every tree the shape it had)
	_foot(bark, trunk, radii, sp, hash(sp.h) + int(wob * 1000.0), level)
	var centre := Vector3(0, h * (0.5 + float(sp.from) * 0.5), 0) + lean * 0.6
	var bare: bool = sp.layer == TWIGS
	var n: int = sp.n
	for b in n + 1:
		# the last one is the leader, carrying the trunk on upwards
		var f := float(b) / n
		var t := lerpf(sp.from / 0.86, 0.97, f)
		var a := b * 2.4 + rng.randf_range(-0.35, 0.35)
		var out := Vector3(cos(a), 0, sin(a))
		var start := _along(trunk, t)
		var reach: float = h * sp.len * lerpf(1.0, 0.55, f * f) * rng.randf_range(0.82, 1.15)
		var dir: Vector3 = (out + Vector3.UP * (sp.rise + f * 0.9)).normalized()
		if b == n:
			dir = (Vector3.UP + out * 0.25).normalized()
			reach = h * 0.22
		var tip: Vector3 = start + dir * reach
		var mid := start.lerp(tip, 0.5) + Vector3(0, reach * 0.1, 0) + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * reach * (0.16 if bare else 0.08)
		var phase := rng.randf()
		var pts := PackedVector3Array([start, start.lerp(mid, 0.6), mid, mid.lerp(tip, 0.55) + Vector3(0, reach * 0.03, 0), tip])
		# no limb is straight: it bows one way and then the other
		var bow := Vector3(-out.z, 0, out.x) * reach * 0.05 * sin(phase * TAU)
		pts[1] += bow
		pts[3] -= bow * 1.3
		var r0: float = maxf(sp.r * lerpf(0.5, 0.22, f), 0.05)
		if level == 0 and b < n:
			_limb(bark, trunk, radii, pts, r0, phase)
		elif level == 0 or (level == 1 and (b % 2 == 0 or bare)) or (level == 2 and bare and b % 2 == 0):
			_tube(bark, pts, PackedFloat32Array([r0, r0 * 0.72, r0 * 0.52, r0 * 0.34, r0 * 0.12]), [6, 4, 3][level], phase, 0.0, 0.6, 1 if level == 0 else 2)
		var seeds: int = sp.subs + 2
		for s in seeds:
			var u := lerpf(0.34, 1.0, float(s) / (seeds - 1))
			var at := _along(pts, u)
			var side := out.rotated(Vector3.UP, (1.0 if s % 2 else -1.0) * rng.randf_range(0.5, 1.1))
			var twig_dir: Vector3 = (dir * 0.55 + side * 0.7 + Vector3(0, rng.randf_range(-0.05, 0.45), 0)).normalized()
			var twig: float = reach * rng.randf_range(0.2, 0.34) * (0.5 if s == seeds - 1 else 1.0)
			var end: Vector3 = at + twig_dir * twig
			var sway := 0.35 + 0.5 * u
			if level == 0:
				# it leaves along the limb first, so it slides out of the bark at a slant
				var root := at - (at - _along(pts, u - 0.1)).normalized() * minf(r0 * 1.1, twig * 0.3)
				_tube(bark, PackedVector3Array([root, at.lerp(end, 0.5) + Vector3(0, twig * 0.08, 0), end]), PackedFloat32Array([r0 * 0.34, r0 * 0.2, 0.012]), 4, phase, sway * 0.6, sway, 1)
			var card: float = sp.card * rng.randf_range(0.85, 1.2)
			var seed_a := rng.randf() * TAU
			if bare:
				if level < 2 or s == seeds - 1:
					_card(leaf, end - twig_dir * 0.1, twig_dir, card * 1.1, card * 1.1, seed_a, centre, phase, sway, 0.0, sp, level, TWIGS)
				if sp.get("moss", false) and (level == 0 or s % 2 == 0):
					_hang(leaf, at.lerp(end, 0.6), card * rng.randf_range(0.7, 1.4), seed_a, phase, sway)
				continue
			match level:
				0:
					for k in 4:
						var dk: Vector3 = (twig_dir + Vector3(cos(seed_a + k * 1.9), 0.25, sin(seed_a + k * 1.9)) * 0.85).normalized()
						_card(leaf, at.lerp(end, 0.35 + 0.2 * k), dk, card, card, seed_a + k * 1.3, centre, phase, sway, 1.0, sp, level, sp.layer)
				1:
					_card(leaf, end - twig_dir * card * 0.75, twig_dir, card * 1.75, card * 1.75, seed_a, centre, phase, sway, 0.0, sp, level, MID_LAYER[sp.layer])
				2:
					if s % 2 == 1:
						_card(leaf, at - twig_dir * card * 1.0, twig_dir, card * 2.7, card * 2.6, seed_a, centre, phase, sway * 0.5, 0.0, sp, level, MID_LAYER[sp.layer])


static func _conifer(bark: Buf, leaf: Buf, sp: Dictionary, rng: RandomNumberGenerator, level: int) -> void:
	var h: float = sp.h * rng.randf_range(0.88, 1.15)
	var lean := Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.03, 0.03)) * h
	var trunk := PackedVector3Array([Vector3(0, -0.3, 0), Vector3(0, 0.6, 0), lean * 0.2 + Vector3(0, h * 0.45, 0), lean * 0.6 + Vector3(0, h * 0.75, 0), lean + Vector3(0, h * 0.97, 0)])
	_tube(bark, trunk, PackedFloat32Array([sp.r * 1.5, sp.r, sp.r * 0.66, sp.r * 0.36, 0.03]), [11, 6, 4][level], 0.0, 0.0, 0.0, 1, false)
	_foot(bark, trunk, PackedFloat32Array([sp.r * 1.5, sp.r, sp.r * 0.66, sp.r * 0.36, 0.03]), sp, hash(sp.h) + int(h * 1000.0), level)
	var centre := Vector3(0, h * 0.45, 0)
	var whorls: int = sp.whorls
	if level == 2:
		# Far: the outline from three sides, plus a few drooping skirts seen from above.
		for k in 3:
			var a := PI * k / 3.0 + rng.randf() * 0.3
			var w := Vector3(cos(a), 0, sin(a)) * float(sp.reach) * 1.1
			var y0: float = h * float(sp.low) - 0.5
			_quad(leaf, Vector3(0, y0, 0) - w, Vector3(0, y0, 0) + w, Vector3(0, h * 1.03, 0) + lean - w, Vector3(0, h * 1.03, 0) + lean + w, centre, 0.0, 0.12, 0.0, 0, CONIFER, 0.9)
		# Boughs that stand out of the outline, so it is a tree and not a paper cut-out on a stick.
		for k in 9:
			var f := (k / 3) * 0.27 + 0.02
			var a := TAU * k / 3.0 + (k / 3) * 1.05 + rng.randf_range(-0.3, 0.3)
			var out := Vector3(cos(a), 0, sin(a))
			var r: float = float(sp.reach) * lerpf(1.25, 0.5, f / 0.6) * rng.randf_range(0.85, 1.15)
			var at := Vector3(0, h * lerpf(float(sp.low), 0.95, f) + 0.35 * r, 0) + lean * f
			_card(leaf, at, (out + Vector3.DOWN * 0.42).normalized(), r, r * 1.5, rng.randf_range(-0.3, 0.3), centre, 0.0, 0.12, 0.0, sp, level, SPRUCE, true)
		return
	var step := 1
	if level == 1:
		# The middle distance keeps every whorl, and the outline the far shape has: with every
		# other whorl alone a spruce 40 to 130 m off was a bare pole with a few shelves on it.
		for k in 2:
			var a := PI * k / 2.0 + rng.randf() * 0.3
			var w := Vector3(cos(a), 0, sin(a)) * float(sp.reach) * 0.92
			var y0: float = h * float(sp.low) - 0.3
			_quad(leaf, Vector3(0, y0, 0) - w, Vector3(0, y0, 0) + w, Vector3(0, h * 1.0, 0) + lean - w, Vector3(0, h * 1.0, 0) + lean + w, centre, 0.0, 0.12, 0.0, 0, CONIFER, 0.9)
	for i in range(0, whorls, step):
		var f := float(i) / (whorls - 1)
		var y := h * lerpf(sp.low, 0.95, pow(f, 0.9))
		var reach: float = sp.reach * lerpf(1.0, 0.16, pow(f, 0.85 if sp.layer != PINE else 1.6)) * rng.randf_range(0.85, 1.12)
		var arms := (7 if f < 0.6 else 5) if level == 0 else 5
		var phase := rng.randf()
		for k in arms:
			var a := TAU * k / arms + i * 1.1 + rng.randf_range(-0.2, 0.2)
			var out := Vector3(cos(a), 0, sin(a))
			var dir := (out + Vector3.DOWN * (float(sp.droop) - f * 0.55 + rng.randf_range(-0.08, 0.08))).normalized()
			var r := reach * rng.randf_range(0.85, 1.12)
			# boughs leave the trunk where they like, never in rings; a few were lost to snow and wind
			var gap := h * (0.95 - float(sp.low)) / whorls * step
			var up := y + gap * rng.randf_range(-0.55, 0.55) * (1.0 - f)
			var base := Vector3(0, up, 0) + lean * f + out * 0.05
			if f < 0.7 and rng.randf() < 0.07:
				r *= 0.5
			var wide := r * (0.95 if level == 0 else 1.25)
			var roll := rng.randf_range(-0.35, 0.35)
			_card(leaf, base, dir, r * 1.12, wide, roll, centre, phase + k * 0.13, 0.55, 0.35, sp, level, sp.layer, true)
			if level == 0 and r > 0.8:
				# a smaller frond hanging under it gives the bough some body
				_card(leaf, base + dir * r * 0.2 + Vector3(0, -0.12, 0), (dir + Vector3(0, -0.3, 0)).normalized(), r * 0.8, wide * 0.7, roll + 0.9, centre, phase + k * 0.13, 0.55, 0.35, sp, level, sp.layer, true)
	if level == 0:
		# dead snags under the green
		for k in 6:
			var a := k * 2.4 + rng.randf()
			var out := Vector3(cos(a), rng.randf_range(-0.35, 0.05), sin(a))
			var foot := Vector3(0, h * float(sp.low) * rng.randf_range(0.45, 1.0), 0)
			var long := rng.randf_range(0.35, 1.0)
			_tube(bark, PackedVector3Array([foot, foot + out * long * 0.6, foot + out * long + Vector3(0, -0.12, 0)]), PackedFloat32Array([0.05, 0.03, 0.008]), 4, 0.0, 0.0, 0.0, 1, false)
	_card(leaf, Vector3(0, h * 0.9, 0) + lean, Vector3.UP, h * 0.12, h * 0.08, 0.0, centre, 0.3, 0.3, 0.2, sp, level, sp.layer)
	_card(leaf, Vector3(0, h * 0.9, 0) + lean, Vector3.UP, h * 0.12, h * 0.08, PI * 0.5, centre, 0.3, 0.3, 0.2, sp, level, sp.layer)


## The foot of a tree: the trunk swells into ridges, and every ridge runs on as
## a root that winds over the ground, splits and dives under. One skin from
## trunk to root, so nothing looks stuck on.
static func _foot(bark: Buf, trunk: PackedVector3Array, radii: PackedFloat32Array, sp: Dictionary, seed_value: int, level: int) -> void:
	if level == 2 or not ROOTS.has(sp.get("roots", "")):
		return
	var st: Dictionary = ROOTS[sp.roots]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var r: float = sp.r
	var n: int = int(st.n) + rng.randi_range(-1, 1)
	var up: float = r * float(st.up) * rng.randf_range(0.85, 1.2)
	var ways := PackedFloat32Array()     # where each root points
	var size := PackedFloat32Array()     # how strong it is
	var turn := rng.randf() * TAU
	for k in n:
		ways.append(turn + TAU * (k + rng.randf_range(-0.3, 0.3)) / n)
		size.append(rng.randf_range(0.6, 1.25))
	var rung := func(y: float) -> float:        # how many points up the trunk height y is
		var i := 0
		while i < trunk.size() - 2 and y > trunk[i + 1].y:
			i += 1
		return i + clampf((y - trunk[i].y) / (trunk[i + 1].y - trunk[i].y), 0.0, 1.0)
	var foot := func(y: float) -> Vector3:      # the trunk's middle at height y
		return _along(trunk, float(rung.call(y)) / (trunk.size() - 1))
	var girth := func(y: float) -> float:       # the trunk's own radius there
		var f: float = rung.call(y)
		var i := mini(int(f), radii.size() - 2)
		return lerpf(radii[i], radii[i + 1], f - i)
	# --- the swollen foot
	var sides: int = 22 if level == 0 else 11
	var rings: int = 9 if level == 0 else 4
	var first := bark.v.size()
	var around := maxf(1.0, roundf(radii[0] * TAU / 1.3))
	var skin := func(a: float, y: float) -> float:      # how far out the swollen foot stands
		var f := clampf((y + 0.3) / (up + 0.3), 0.0, 1.0)
		var ridge := 0.0
		for k in n:
			var near := maxf(cos(a - ways[k] - f * 0.25 * float(st.wander)), 0.0)
			ridge = maxf(ridge, pow(near, float(st.sharp) * 4.0) * size[k])
		var out: float = float(girth.call(y)) * lerpf(1.05, 0.985, f) + r * float(st.flare) * ridge * pow(1.0 - f, 2.2)
		return out * (1.0 + 0.05 * sin(a * 3.0 + y * 4.0 / maxf(r, 0.1) * 0.3 + turn) * (1.0 - f))
	for q in rings + 1:
		var f := pow(float(q) / rings, 1.5)            # closer rings near the ground
		var y := lerpf(-0.3, up, f)
		var c: Vector3 = foot.call(y)
		var swell := pow(1.0 - f, 2.2)
		for s in sides + 1:
			var a := TAU * (s % sides) / sides
			var ridge := 0.0
			for k in n:
				var near := maxf(cos(a - ways[k] - f * 0.25 * float(st.wander)), 0.0)
				ridge = maxf(ridge, pow(near, float(st.sharp) * 4.0) * size[k])
			var out: float = float(girth.call(y)) * lerpf(1.05, 0.985, f) + r * float(st.flare) * ridge * swell
			out *= 1.0 + 0.05 * sin(a * 3.0 + y * 4.0 / maxf(r, 0.1) * 0.3 + turn) * (1.0 - f)
			var d := Vector3(cos(a), 0, sin(a))
			bark.vert(c + d * out, d, Vector2(-around * s / sides, y + 0.3), 0.0, 0.0, 0.0, lerpf(0.5 + 0.5 * minf(ridge * 1.6, 1.0), 1.0, f), 0, 0, Color.WHITE)
	var w := sides + 1
	# normals from the shape itself: the valleys between the ridges must shade
	for q in rings + 1:
		for s in sides:
			var i := first + q * w + s
			var e := bark.v[first + q * w + (s + 1) % sides] - bark.v[first + q * w + posmod(s - 1, sides)]
			var u := bark.v[first + mini(q + 1, rings) * w + s] - bark.v[first + maxi(q - 1, 0) * w + s]
			var nrm := u.cross(e).normalized()
			if nrm.dot(Vector3(cos(TAU * s / sides), 0, sin(TAU * s / sides))) < 0.0:
				nrm = -nrm
			bark.n[i] = nrm
			if s == 0:
				bark.n[i + sides] = nrm
	for q in rings:
		for s in sides:
			var i := first + q * w + s
			bark.idx.append_array(PackedInt32Array([i, i + 1, i + w, i + 1, i + w + 1, i + w]))
	# --- the roots
	for k in n:
		var thick: float = r * float(st.thick) * sqrt(size[k])
		var reach: float = r * float(st.reach) * size[k] * rng.randf_range(0.75, 1.2)
		var way := ways[k]
		var bend := rng.randf_range(-1.0, 1.0) * float(st.wander)
		var wave := rng.randf() * TAU
		var steps := 13 if level == 0 else 5
		var pts := PackedVector3Array()
		var rad := PackedFloat32Array()
		var at: Vector3 = foot.call(0.1)
		var high := up * rng.randf_range(0.3, 0.55)        # how far up the trunk it begins
		var before := r * 0.42
		for q in steps + 1:
			var f := pow(float(q) / steps, 1.45)           # closer together where it bends over
			var go := way + bend * f * 1.4 + sin(f * 7.0 + wave) * 0.55 * float(st.wander) * smoothstep(0.1, 0.5, f)
			var far := lerpf(r * 0.42, reach, f)
			at += Vector3(cos(go), 0, sin(go)) * (far - (before if q > 0 else 0.0))
			before = far
			var body := lerpf(0.4, 1.45, smoothstep(0.0, 0.10, f)) * (1.0 - 0.9 * pow(f, 0.62))
			var fat := maxf(thick * body * 1.25 * (1.0 + 0.14 * sin(f * 19.0 + wave)) * (1.0 - smoothstep(0.75, 1.0, f)), 0.01)
			# Down off the trunk, then a back lying in the earth: measured in the
			# root's own thickness, so no stretch of it ever shows its underside.
			var y := high * exp(-f * 15.0) + fat * (-0.35 - 0.5 * f + 0.2 * sin(f * 10.0 + wave) * smoothstep(0.1, 0.4, f)) - 0.3 * pow(f, 6.0)
			pts.append(Vector3(at.x, y, at.z))
			rad.append(fat)
		var root := bark.v.size()
		_tube(bark, pts, rad, 8 if level == 0 else 4, 0.0, 0.0, 0.0, 1)
		if level == 0:
			_melt(bark, root, 9, pts, rad, way, foot, skin, around, r)
		if level == 0 and rng.randf() < float(st.fork):
			var q0 := rng.randi_range(5, 7)
			var from := pts[q0]
			# It leaves along the root it grew from, then curls away and sinks,
			# thinning to nothing: no elbow, no cut end.
			var go := atan2(pts[q0 + 1].z - from.z, pts[q0 + 1].x - from.x)
			var curl := rng.randf_range(0.8, 1.15) * (1.0 if rng.randf() < 0.5 else -1.0)
			var ln := reach * rng.randf_range(0.35, 0.55)
			var twist := rng.randf() * TAU
			var fork := PackedVector3Array([from])
			var fork_r := PackedFloat32Array([rad[q0] * 0.8])
			var p := from
			for q in range(1, 9):
				var u := q / 8.0
				var way_now := go + curl * smoothstep(0.0, 0.55, u) + sin(u * 5.0 + twist) * 0.25 * u
				p += Vector3(cos(way_now), 0, sin(way_now)) * ln / 8.0
				var fr := maxf(rad[q0] * 0.8 * pow(1.0 - u, 0.8), 0.008)
				var lie := fr * (-0.3 - 0.5 * u) - 0.12 * pow(u, 5.0)
				fork.append(Vector3(p.x, lerpf(from.y, lie, smoothstep(0.0, 0.45, u)), p.z))
				fork_r.append(fr)
			_tube(bark, fork, fork_r, 7, 0.0, 0.0, 0.0, 1)


static func _crown(leaf: Buf, sp: Dictionary, rng: RandomNumberGenerator, level: int) -> void:
	var n: int = [sp.cards, 22, 9][level]
	var size: float = sp.card * [1.0, 1.7, 2.5][level]
	for k in n:
		var y := 1.0 - 2.0 * (k + 0.5) / n
		var a := k * 2.39996
		var r := sqrt(1.0 - y * y)
		var d := Vector3(cos(a) * r, y * 0.75, sin(a) * r)
		var at := d * rng.randf_range(0.9, 2.1)
		_card(leaf, at - d * size * 0.4, (d + Vector3(0, 0.3, 0)).normalized(), size, size, rng.randf() * TAU, Vector3(0, -0.6, 0), rng.randf(), 0.5, 1.0 if level == 0 else 0.0, sp, level, sp.layer if level == 0 else int(MID_LAYER[sp.layer]))


static func _low_plant(leaf: Buf, sp: Dictionary, rng: RandomNumberGenerator, level: int) -> void:
	var n: int = [sp.cards, int(sp.cards) / 2, 4][level]
	var grow: float = [1.0, 1.3, 1.5][level]
	var lie: float = sp.get("lie", 0.45)
	for k in n:
		var a := k * 2.4 + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var dir := (Vector3.UP * (1.0 - lie * rng.randf_range(0.5, 1.25)) + out * lie).normalized()
		var size: float = sp.card * grow * rng.randf_range(0.75, 1.1)
		var base := out * (0.05 if sp.layer == FERN else rng.randf_range(0.0, 0.4)) + Vector3(0, -0.06, 0)
		_card(leaf, base, dir, size, size * (0.5 if sp.layer == FERN else 0.9), rng.randf_range(-0.5, 0.5), Vector3(0, -0.2, 0), rng.randf(), 0.5, 0.6 if level == 0 else 0.0, sp, level, sp.layer, sp.layer == FERN)


# ---------------------------------------------------------------- pieces

## Lets the first rings of a root rise out of the swollen foot instead of poking through it: they
## start flush with its skin, and share its shading and its bark (see _join) until they stand clear.
static func _melt(b: Buf, first: int, w: int, pts: PackedVector3Array, rad: PackedFloat32Array, way: float, foot: Callable, skin: Callable, around: float, r: float) -> void:
	for q in pts.size():
		var mid: Vector3 = foot.call(pts[q].y)
		var clear := Vector2(pts[q].x - mid.x, pts[q].z - mid.z).length() - float(skin.call(way, pts[q].y))
		var free := smoothstep(-rad[q], rad[q], clear)      # 0 = still in the foot, 1 = out of it
		var own := smoothstep(-rad[q], rad[q] * 2.0, clear)
		for s in w:
			var i := first + q * w + s
			var p := b.v[i]
			var c: Vector3 = foot.call(p.y)
			var o := Vector3(p.x - c.x, 0, p.z - c.z)
			var a := way + wrapf(atan2(o.z, o.x) - way, -PI, PI)
			var edge: float = skin.call(a, p.y)
			var over := o.length() - edge
			if over > 0.0:
				over *= lerpf(0.12, 1.0, free)
				b.v[i] = c + o.normalized() * (edge + over)
			var hold := (1.0 - smoothstep(0.0, r * 0.4, over)) * (1.0 - own)
			if hold <= 0.0:
				_join(b, i, Vector2(-around * a / TAU, p.y + 0.3), 0.0)
				continue
			# the way the foot's skin faces here
			var d := Vector3(cos(a), 0, sin(a))
			var side := (float(skin.call(a + 0.12, p.y)) - float(skin.call(a - 0.12, p.y))) / (0.24 * maxf(edge, 0.01))
			var rise := (float(skin.call(a, p.y + 0.06)) - float(skin.call(a, p.y - 0.06))) / 0.12
			var face := (d - Vector3(-d.z, 0, d.x) * side - Vector3.UP * rise).normalized()
			b.n[i] = b.n[i].lerp(face, hold).normalized()
			_join(b, i, Vector2(-around * a / TAU, p.y + 0.3), hold)
		if own >= 1.0:
			return


## Vertex i wears the bark of what it grows from, by `hold` (plant_bark_body.gdshaderinc). `uv` takes the
## place of the sway, so only for bark that holds still.
static func _join(b: Buf, i: int, uv: Vector2, hold: float) -> void:
	b.uv2[i] = uv
	b.c0[i * 4 + 3] = clampi(int(hold * 255.0), 1, 255)


## A main branch, near shape. It starts on the trunk's own skin as a wide collar, facing as the trunk
## does and wearing its bark, and bends out of it into the limb: nothing is stuck through anything.
static func _limb(b: Buf, trunk: PackedVector3Array, radii: PackedFloat32Array, pts: PackedVector3Array, r0: float, phase: float) -> void:
	var sides := 8 if r0 > 0.15 else 6      # thin ones need fewer
	const BENDS := [0.0, 0.3, 0.62, 1.0]
	const TAPER := [1.0, 0.74, 0.52, 0.34, 0.1]
	var low := trunk[0].y
	var tall := trunk[-1].y - low
	var around_trunk := maxf(1.0, roundf(radii[0] * TAU / 1.3))
	var axis := func(y: float) -> Vector4:      # the trunk's middle at that height, and its radius
		var f := clampf((y - low) / tall, 0.0, 1.0) * (trunk.size() - 1)
		var i := mini(int(f), trunk.size() - 2)
		var c := trunk[i].lerp(trunk[i + 1], f - i)
		return Vector4(c.x, y, c.z, lerpf(radii[i], radii[i + 1], f - i) * 0.985)
	var on := func(p: Vector3) -> Vector3:      # the trunk's skin beside p
		var c: Vector4 = axis.call(p.y)
		var o := Vector2(p.x - c.x, p.z - c.z).normalized() * c.w
		return Vector3(c.x + o.x, p.y, c.z + o.y)
	var climb := PackedFloat32Array([0.0])      # metres of bark up the trunk, as _tube counts them
	for i in range(1, trunk.size()):
		climb.append(climb[-1] + trunk[i].distance_to(trunk[i - 1]))
	var at := func(p: float) -> Vector3:        # the limb's middle, a smooth line through pts
		var i := clampi(int(p), 0, 3)
		var before := pts[i - 1] if i > 0 else pts[0] * 2.0 - pts[1]
		var after := pts[i + 2] if i < 3 else pts[4] * 2.0 - pts[3]
		return pts[i].cubic_interpolate(pts[i + 1], before, after, p - i)
	# --- where the limb is clear of the trunk
	var here: Vector4 = axis.call(pts[0].y)
	r0 = minf(r0, here.w * 0.78)
	var dir := (pts[1] - pts[0]).normalized()
	var flat := maxf(Vector2(dir.x, dir.z).length(), 0.3)
	var clear := (here.w + r0 * (dir.y + 0.7)) / flat
	var long := 0.0
	for i in 4:
		long += pts[i].distance_to(pts[i + 1])
	clear = minf(clear, long * 0.42)
	var from := 0.0
	while from < 2.0 and pts[0].distance_to(at.call(from)) < clear:
		from += 0.04
	var mid: Vector3 = at.call(from)
	dir = ((at.call(from + 0.05) as Vector3) - (at.call(from - 0.05) as Vector3)).normalized()
	var ref := dir.cross(dir.cross(Vector3.UP)).normalized()      # straight down, where the bark's seam hides
	if ref.y > 0.0:
		ref = -ref
	var over := dir.cross(ref)
	var girth := r0 * lerpf(TAPER[int(from)], TAPER[int(from) + 1], from - int(from))
	var around := maxf(1.0, roundf(r0 * TAU / 1.3))
	var first := b.v.size()
	var w := sides + 1
	# --- the collar: from the trunk's skin, along it, round the bend and out along the limb
	var foot := PackedVector3Array()
	var bend := PackedVector3Array()
	var ends := PackedVector3Array()
	var heart := Vector3.ZERO
	for s in sides:
		var d := ref * cos(TAU * s / sides) + over * sin(TAU * s / sides)
		var e := mid + d * girth
		# back along the limb to where it meets the trunk, taken as a round post of the girth it has there
		var far := 0.0
		var run_flat := Vector2(dir.x, dir.z)
		for k in 3:
			var c: Vector4 = axis.call(e.y - dir.y * far)
			var o := Vector2(e.x - c.x, e.z - c.z)
			var half := o.dot(run_flat)
			var rest := half * half - run_flat.length_squared() * (o.length_squared() - c.w * c.w)
			far = clampf((half - sqrt(maxf(rest, 0.0))) / maxf(run_flat.length_squared(), 0.01), 0.0, clear * 1.7)
		ends.append(e)
		bend.append(on.call(e - dir * far))
		heart += bend[s] / sides
	for s in sides:
		var off := bend[s] - heart
		var wide := off.normalized() * (girth * (0.55 if off.y > 0.0 else 0.75))      # a deeper swelling below, as real limbs have
		foot.append(on.call(bend[s] + wide))
	var way := atan2(heart.z - here.z, heart.x - here.x)
	for q in BENDS.size():
		var u: float = BENDS[q]
		for s in w:
			var m := s % sides
			var p := foot[m] * (1.0 - u) * (1.0 - u) + bend[m] * 2.0 * u * (1.0 - u) + ends[m] * u * u
			var c: Vector4 = axis.call(p.y)
			b.vert(p, Vector3(p.x - c.x, 0, p.z - c.z).normalized(), Vector2(around * s / sides, -(1.0 - u) * clear), 0.0, 0.0, 0.0, 1.0, 0, 0, Color.WHITE)
			var i := first + q * w + s
			var f := clampf((p.y - low) / tall, 0.0, 1.0) * (trunk.size() - 1)
			var j := mini(int(f), trunk.size() - 2)
			var a := way + wrapf(atan2(p.z - c.z, p.x - c.x) - way, -PI, PI)
			_join(b, i, Vector2(-around_trunk * a / TAU, lerpf(climb[j], climb[j + 1], f - j)), 1.0 - smoothstep(0.0, 1.0, u))
	# --- the limb itself
	var ring := BENDS.size()
	var run := 0.0
	var last := mid
	for k in range(1, 5):
		var p := lerpf(from, 4.0, k / 4.0)
		var c: Vector3 = at.call(p)
		var t := ((at.call(minf(p + 0.05, 4.0)) as Vector3) - (at.call(p - 0.05) as Vector3)).normalized()
		ref = (ref - t * ref.dot(t)).normalized()
		var up := t.cross(ref)
		var i := mini(int(p), 3)
		var fat: float = r0 * lerpf(TAPER[i], TAPER[i + 1], p - i) * (1.0 + 0.07 * sin(k * 2.3 + phase * 40.0))
		run += c.distance_to(last) * clampf(around * 1.3 / (TAU * maxf(fat, 0.01)), 1.0, 4.0)
		last = c
		for s in w:
			var d := ref * cos(TAU * s / sides) + up * sin(TAU * s / sides)
			b.vert(c + d * fat, d, Vector2(around * s / sides, run), phase, 0.15 * p, 0.0, 1.0, 0, 0, Color.WHITE)
		ring += 1
	for q in ring - 1:
		for s in sides:
			var i := first + q * w + s
			b.idx.append_array(PackedInt32Array([i, i + w, i + 1, i + 1, i + w, i + w + 1]))
	# round the bend, the shape says which way it faces; the first ring faces as the trunk does
	for q in range(1, BENDS.size()):
		for s in w:
			var i := first + q * w
			var across := b.v[i + (s + 1) % sides] - b.v[i + posmod(s - 1, sides)]
			var along := b.v[i + w + s] - b.v[i - w + s]
			b.n[i + s] = across.cross(along).normalized()

static func _along(pts: PackedVector3Array, t: float) -> Vector3:
	var f := clampf(t, 0.0, 1.0) * (pts.size() - 1)
	var i := mini(int(f), pts.size() - 2)
	return pts[i].lerp(pts[i + 1], f - i)


## A leaf card growing from `base` along `dir`. `flat`: lies like a bough
## (face up) instead of turning any which way.
static func _card(b: Buf, base: Vector3, dir: Vector3, length: float, width: float, roll: float, centre: Vector3, phase: float, sway: float, flutter: float, sp: Dictionary, level: int, layer: int, flat := false) -> void:
	var side := dir.cross(Vector3.UP)
	side = side.normalized() if side.length() > 0.05 else Vector3.RIGHT
	side = side.rotated(dir, roll if flat else roll * 2.0)
	var w := side * width * 0.5
	var end := base + dir * length
	if flat and level == 0:
		# two pieces, so boughs arch and hang at the tip
		var m := base + dir * length * 0.55 + Vector3(0, length * 0.05, 0)
		end += Vector3(0, -length * 0.1, 0)
		_quad(b, base - w, base + w, m - w, m + w, centre, phase, sway, flutter, int(sp.get("accent", 0)), layer, 1.0, 1.0, 0.45)
		_quad(b, m - w, m + w, end - w, end + w, centre, phase, sway, flutter, int(sp.get("accent", 0)), layer, 1.0, 0.45, 0.0)
		return
	_quad(b, base - w, base + w, end - w, end + w, centre, phase, sway, flutter, int(sp.get("accent", 0)), layer)


static func _hang(b: Buf, at: Vector3, length: float, a: float, phase: float, sway: float) -> void:
	# Two cards crossed at right angles (and narrower), so a strand of moss
	# has body from every side instead of reading as a flat cut-out. Normals
	# lean up and out from a point below, so strands catch the sky light.
	var down := Vector3(0, -length, 0)
	for k in 2:
		var ang := a + k * PI * 0.5
		var w := Vector3(cos(ang), 0, sin(ang)) * length * 0.24
		_quad(b, at - w + down, at + w + down, at - w, at + w, at + Vector3(0, -length * 1.6, 0), phase, sway, 0.8, 0, MOSS, 1.0, 1.0, 0.0, Color(0.86, 0.94, 0.66))


## a, b = the stem end (v0), c, d = the tip (v1). Normals fan out from the crown's middle.
static func _quad(buf: Buf, a: Vector3, b: Vector3, c: Vector3, d: Vector3, centre: Vector3, phase: float, sway: float, flutter: float, accent: int, layer: int, ao := 1.0, v0 := 1.0, v1 := 0.0, tint := Color.WHITE) -> void:
	var i := buf.v.size()
	var k := 0
	for p: Vector3 in [a, b, c, d]:
		var o := p - centre
		var nrm := (o.normalized() + Vector3(0, 0.35, 0)).normalized()
		var far := clampf(Vector2(o.x, o.z).length() * 0.3 + maxf(o.y, 0.0) * 0.16, 0.0, 1.0)
		var tip := k >= 2
		buf.vert(p, nrm, Vector2(float(k % 2), v1 if tip else v0), fposmod(phase, 1.0), sway * (1.0 if tip else 0.6), flutter if tip else flutter * 0.2, ao * lerpf(0.5, 1.0, far), layer, accent, tint)
		k += 1
	buf.idx.append_array(PackedInt32Array([i, i + 2, i + 1, i + 1, i + 2, i + 3]))


## Bark tube along pts. skip 2 = every other ring (middle and far). fit: the
## bark keeps its proportions as the limb thins (trunks don't, so that the
## swollen foot, which has its own skin, lines up with them).
static func _tube(b: Buf, pts: PackedVector3Array, radii: PackedFloat32Array, sides: int, phase: float, sway0: float, sway1: float, skip: int, fit := true) -> void:
	var rows := []
	for i in range(0, pts.size(), skip):
		rows.append(i)
	if rows[-1] != pts.size() - 1:
		rows.append(pts.size() - 1)
	var first := b.v.size()
	var around := maxf(1.0, roundf(radii[0] * TAU / 1.3))
	var along := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		var thin := clampf(around * 1.3 / (TAU * maxf((radii[i] + radii[i - 1]) * 0.5, 0.01)), 1.0, 4.0) if fit else 1.0
		along.append(along[-1] + pts[i].distance_to(pts[i - 1]) * thin)
	var ref := Vector3.RIGHT
	for q in rows.size():
		var i: int = rows[q]
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		ref = (ref - t * ref.dot(t))
		ref = ref.normalized() if ref.length() > 0.01 else t.cross(Vector3.FORWARD).normalized()
		var up := t.cross(ref)
		var f := float(i) / (pts.size() - 1)
		for s in sides + 1:
			var a := TAU * s / sides
			var d := ref * cos(a) + up * sin(a)
			b.vert(pts[i] + d * radii[i], d, Vector2(around * s / sides, along[i]), phase, lerpf(sway0, sway1, f), 0.0, 1.0, 0, 0, Color.WHITE)
	var w := sides + 1
	for q in rows.size() - 1:
		for s in sides:
			var i := first + q * w + s
			b.idx.append_array(PackedInt32Array([i, i + w, i + 1, i + 1, i + w, i + w + 1]))


# ---------------------------------------------------------------- ground cover

## Grass, flowers, ferns: small things drawn by somebody else's MultiMesh (no
## LOD of their own). They sway and get pushed aside like everything else.
static func ground_mat() -> ShaderMaterial:
	if not _mats.has("ground"):
		PlantMotion.ensure_globals()
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/plant_card.gdshader")
		m.set_shader_parameter("cards", cards_texture())
		m.set_shader_parameter("lod_range", Vector2(0.0, 100000.0))
		m.set_shader_parameter("flex", 0.16)
		m.set_shader_parameter("flex_height", 0.5)
		m.set_shader_parameter("push_ground", 1.0)
		_mats["ground"] = m
	return _mats["ground"]


static func ground_fern() -> ArrayMesh:
	var b := Buf.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	_low_plant(b, SPECIES.fern, rng, 0)
	var m := ArrayMesh.new()
	b.add_to(m, ground_mat())
	return m


## Plain coloured geometry (blades, petals) turned into the card vertex layout.
## With `petals`, what has full alpha takes its colour from the MultiMesh's custom data.
static func ground_from(mesh: ArrayMesh, colors_are_srgb: bool, petals := false) -> ArrayMesh:
	var a := mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var b := Buf.new()
	var top := maxf(mesh.get_aabb().end.y, 0.05)
	for i in v.size():
		var f := clampf(v[i].y / top, 0.0, 1.0)
		var out := (n[i] + Vector3(v[i].x, 0.0, v[i].z) * 0.6).normalized()
		b.vert(v[i], out, Vector2.ZERO, 0.0, f * 0.5, f * 0.6, lerpf(0.55, 1.0, f), 15, int(petals and c[i].a > 0.5), c[i].srgb_to_linear() if colors_are_srgb else c[i])
	if a[Mesh.ARRAY_INDEX]:      # corners shared (the herbs' are): the triangles are in here, not in the order of the corners
		b.idx.append_array(a[Mesh.ARRAY_INDEX])
	else:
		b.idx.append_array(range(v.size()))
	var m := ArrayMesh.new()
	b.add_to(m, ground_mat())
	return m


# ---------------------------------------------------------------- materials

static func cards_texture() -> Texture2DArray:
	if _cards == null:
		var res := load("res://art/textures/plants/plant_cards.res")
		_cards = Texture2DArray.new()
		_cards.create_from_images(res.images)
	return _cards


static func _lod_params(m: ShaderMaterial, level: int, low: bool) -> void:
	var near := LODS.x * (0.8 if low else 1.0)
	var mid := LODS.y * (0.6 if low else 1.0)
	m.set_shader_parameter("lod_range", [Vector2(0, near), Vector2(near, mid), Vector2(mid, 100000.0)][level])
	m.set_shader_parameter("motion_level", level)


static func leaf_mat(species: String, level: int, toon: bool) -> ShaderMaterial:
	var key := "leaf/%s/%d/%s" % [species, level, toon]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/plant_card%s.gdshader" % ("_toon" if toon else ""))
		_leaf_params(m, species, level)
		_mats[key] = m
	return _mats[key]


static func _leaf_params(m: ShaderMaterial, species: String, level: int) -> void:
	var sp: Dictionary = SPECIES[species]
	m.set_shader_parameter("cards", cards_texture())
	_lod_params(m, level, is_low(species))
	m.set_shader_parameter("flex", sp.flex)
	m.set_shader_parameter("flex_height", 0.6 if is_low(species) else 6.0)
	m.set_shader_parameter("push_ground", 1.0 if is_low(species) else 0.0)
	m.set_shader_parameter("alpha_cut", [0.4, 0.36, 0.3][level])
	if sp.has("shine"):
		m.set_shader_parameter("emission_energy", float(sp.shine))
		m.set_shader_parameter("emission_color", Color(1.0, 0.75, 0.55))
	if is_low(species):
		m.set_shader_parameter("shrink", Vector2(330.0, 400.0))


static func whole_mat(species: String, toon: bool) -> ShaderMaterial:
	var key := "whole/%s/%s" % [species, toon]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/plant_whole%s.gdshader" % ("_toon" if toon else ""))
		_bark_params(m, str(SPECIES[species].get("bark", "oak")))
		_leaf_params(m, species, 2)
		_mats[key] = m
	return _mats[key]


static func bark_mat(kind: String, flex: float, level: int, toon: bool) -> ShaderMaterial:
	var key := "bark/%s/%s/%d/%s" % [kind, flex, level, toon]
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/plant_bark%s.gdshader" % ("_toon" if toon else ""))
		m.set_shader_parameter("normal_rough", load("res://art/textures/nature/nature_normal_rough.webp"))
		_bark_params(m, kind)
		_lod_params(m, level, false)
		m.set_shader_parameter("flex", flex)
		_mats[key] = m
	return _mats[key]


static func _bark_params(m: ShaderMaterial, kind: String) -> void:
	m.set_shader_parameter("albedo_height", load("res://art/textures/nature/nature_albedo_height.webp"))
	m.set_shader_parameter("layer", 1 if kind == "pine" else 0)
	m.set_shader_parameter("tile", 1.4 if kind == "pine" else 1.8)
	match kind:
		"birch":
			m.set_shader_parameter("birch", 1.0)
			m.set_shader_parameter("moss", 0.15)
		"mossy":      # its own brown bark under real moss, whatever colour its strands have
			m.set_shader_parameter("bark_grey", 0.35)
			m.set_shader_parameter("moss", 0.85)
			m.set_shader_parameter("moss_color", Color(0.32, 0.36, 0.17))
		"dead":
			m.set_shader_parameter("tint_from_instance", true)
			m.set_shader_parameter("moss", 0.2)
