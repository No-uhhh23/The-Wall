extends Node3D
## Boulders, rock shelves and shingle where the new lakes meet the land.
##
## The shoreline is read off the 8 m heights. BeyondRim.rocky_at says how rocky a
## stretch is (the banks are cut by the same measure): there bedrock steps down into
## the water in jointed courses, with blocks fallen off it; the rest is a beach
## with a stone here and there. Everything is in MultiMeshes by blocks; what a
## person could run into is solid. Deterministic, worked out on a worker.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const STEP := BeyondRim.SPACING
const BLOCK := 320.0              # metres of a block of solid shapes
const SHELVES := 4
const BOULDERS := 5               # three split, two worn
const COBBLES := 3
enum { SHELF, BOULDER, COBBLE, CRAG, STONE, BLOCKS }      # a crag is a shelf several times the size, dark, snow on its tops; blocks lie along the brink of the world
const RANGE := {CRAG: 2600.0, SHELF: 1500.0, BOULDER: 600.0, COBBLE: 75.0, STONE: 230.0, BLOCKS: 2000.0}
const SIDE := {CRAG: 640.0, SHELF: 320.0, BOULDER: 240.0, STONE: 120.0, COBBLE: 64.0, BLOCKS: 512.0}   # metres of a block of each: all in it are drawn as finely as the nearest
const SOLID_FROM := 0.75          # boulders of this radius and more stop you

var land: BeyondRimLand
var gen: BeyondWorldGen
var rim: BeyondRim
var counts := {}                  # what stands here, for tests

var _bodies: Array[RID] = []
var _shapes: Array[Shape3D] = []


func setup(on: BeyondRimLand) -> void:
	land = on
	gen = on.gen
	rim = on.rim
	var made := {}
	await Pace.on_worker(func() -> void:
		made.meshes = _meshes()
		made.plan = _plan(), "rim: shores")
	if not is_inside_tree():
		return
	var rock := _material("boulder")
	var small := _material("pebble")
	var crag := _material("boulder")
	crag.set_shader_parameter("lift", 0.5)
	crag.set_shader_parameter("cap_amount", 0.85)
	crag.set_shader_parameter("rock_tile", 7.0)
	await _make_solid(made.plan.solid, made.meshes)
	for key: Array in made.plan.items:
		if not is_inside_tree():
			return
		var list: Array = made.plan.items[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = made.meshes[key[0]][key[1]]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
			mm.set_instance_color(i, Color.WHITE)
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "Shore_%d_%d_%d_%d" % [key[0], key[1], key[2].x, key[2].y]
		mmi.multimesh = mm
		mmi.material_override = small if key[0] == COBBLE else crag if key[0] == CRAG else rock
		mmi.visibility_range_end = RANGE[key[0]] + SIDE[key[0]] * 0.71
		if key[0] in [COBBLE, STONE]:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		counts[key[0]] = counts.get(key[0], 0) + list.size()
		await Pace.rest("rim: shore stones")


func _exit_tree() -> void:
	for b in _bodies:
		PhysicsServer3D.free_rid(b)
	_bodies.clear()


## The rock of the land beyond, reading the regions round the squares, wet at the waterline.
func _material(kind: String) -> ShaderMaterial:
	var m: ShaderMaterial = BeyondRocks.material(kind).duplicate()
	for k: String in ["biome_a", "biome_b", "biome_c", "world_min", "world_size"]:
		m.set_shader_parameter(k, land.material.get_shader_parameter(k))
	m.set_shader_parameter("has_biome_map", true)
	m.set_shader_parameter("waterline", 1.0)
	m.set_shader_parameter("bury_height", 0.0)
	m.set_shader_parameter("ground_match", 0.0)
	m.set_shader_parameter("instance_tint", 0.0)
	m.set_shader_parameter("one_rock", true)      # a shelf and the blocks that fell off it are the same stone
	m.set_shader_parameter("cap_amount", 0.3)
	if kind == "pebble":
		m.set_shader_parameter("damp_height", 0.01)
		m.set_shader_parameter("lift", 1.25)
	return m


# --- Where ---------------------------------------------------------------------

## {items: {[kind, variant, block]: [transforms]}, solid: {block: [[kind, variant, transform]]}}
func _plan() -> Dictionary:
	var items := {}
	var solid := {}
	var rng := RandomNumberGenerator.new()
	var yards: Array[Vector3] = []             # the hand-made places out here: nothing big lies on their floors
	for k: StringName in BeyondPlaces.PLACES:
		var q: Vector2 = BeyondPlaces.PLACES[k].xz
		if not BeyondWorldGen.inside(q.x, q.y):
			yards.append(Vector3(q.x, q.y, float(BeyondPlaces.PLACES[k].radius) * 0.75))
	var put := func(kind: int, v: int, xf: Transform3D, hard: bool) -> void:
		var at := Vector2(xf.origin.x, xf.origin.z)
		if kind != COBBLE and kind != STONE:
			for y in yards:
				if at.distance_squared_to(Vector2(y.x, y.y)) < y.z * y.z:
					return
		(items.get_or_add([kind, v, Vector2i((at / float(SIDE[kind])).floor())], []) as Array).append(xf)
		if hard:
			(solid.get_or_add(Vector2i((at / BLOCK).floor()), []) as Array).append([kind, v, xf])
	var h := rim.heights
	var w := rim.width
	for zi in range(1, rim.rows - 2):
		for xi in range(1, w - 2):
			var i := zi * w + xi
			var a := h[i]
			if a < -14.0 or a > 14.0:
				continue
			# The shore runs through this cell if its corners are not all wet or all dry.
			var wet := int(a < 0.0) + int(h[i + 1] < 0.0) + int(h[i + w] < 0.0) + int(h[i + w + 1] < 0.0)
			if wet == 0 or wet == 4:
				continue
			var mid := rim.origin + (Vector2(xi, zi) + Vector2(0.5, 0.5)) * STEP
			if BeyondWorldGen.inside(mid.x, mid.y) or rim.inside_by(mid.x, mid.y) < 30.0 or mid.y > BeyondWorldGen.HALF - 60.0 or _by_a_fall(mid) or mid.distance_to(BeyondPlaces.PLACES[&"halfwater"].xz) < 26.0:
				continue
			rng.seed = hash(Vector2i(xi, zi)) + BeyondWorldGen.SEED
			var up := Vector2(h[i + 1] + h[i + w + 1] - a - h[i + w], h[i + w] + h[i + w + 1] - a - h[i + 1]) / (2.0 * STEP)
			if up.length() < 0.004:
				continue
			var at := mid - up / up.length_squared() * clampf((a + h[i + 1] + h[i + w] + h[i + w + 1]) * 0.25, -STEP * up.length(), STEP * up.length())
			_dress(rng, at, up.normalized(), put)
	_white_isles(rng, put)
	_brink(rng, put)
	return {"items": items, "solid": solid}


## Along the brink the cliff breaks up: blocks as large as a hut stand loose or have tipped over, in heaps with gaps between.
func _brink(rng: RandomNumberGenerator, put: Callable) -> void:
	for zi in range(2, rim.rows - 2, 2):
		for xi in range(2, rim.width - 2, 2):
			var at := rim.origin + Vector2(xi, zi) * STEP
			var in_by := rim.inside_by(at.x, at.y)
			if in_by < 5.0 or in_by > 34.0 or BeyondWorldGen.inside(at.x, at.y) or at.y > BeyondWorldGen.HALF - 60.0 or _by_a_fall(at):
				continue
			if at.distance_to(Vector2(4418, -1376)) < 130.0 or gen._n_detail.get_noise_2d(at.x * 0.6 + 90.0, at.y * 0.6) < 0.02:
				continue
			rng.seed = hash(Vector2i(xi, zi)) + 77
			for k in rng.randi_range(1, 3):
				var o := at + Vector2(rng.randf_range(-9, 9), rng.randf_range(-9, 9))
				var y := gen.height_at(o.x, o.y)
				if y < 3.0 or rim.inside_by(o.x, o.y) < 4.0 or gen.normal_at(o.x, o.y).y < 0.72:
					continue
				var s := lerpf(1.3, 6.5, pow(rng.randf(), 2.2))
				var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randfn(0.0, 0.35)) * Basis.from_scale(Vector3(1.0, rng.randf_range(0.8, 1.5), 1.0) * s)
				put.call(BLOCKS, rng.randi() % 3, Transform3D(b, Vector3(o.x, y - s * rng.randf_range(0.15, 0.4), o.y)), true)


## Moon Lake's islands and points lie white: dark rock breaks through them in lines that all run
## one way, at the edges most, with its own rubble below.
func _white_isles(rng: RandomNumberGenerator, put: Callable) -> void:
	rng.seed = BeyondWorldGen.SEED + 4711
	var x := 2060.0
	while x < 4300.0:
		var z := -3900.0
		while z < -2350.0:
			var o := Vector2(x + rng.randf() * 22.0, z + rng.randf() * 22.0)
			var roll := rng.randf()
			z += 22.0
			if gen.biome_at(o.x, o.y) != BeyondWorldGen.Biome.SALTMIRROR or BeyondWorldGen.inside(o.x, o.y) or not gen.on_land(o.x, o.y, 40.0):
				continue
			var y := gen.height_at(o.x, o.y)
			if y < 1.0 or y > 60.0:
				continue
			var nrm := gen.normal_at(o.x, o.y)
			# Ribs: long narrow bands across the land, broken along their length.
			var rib := 1.0 - smoothstep(0.03, 0.17, absf(gen._n_detail.get_noise_2d(o.x * 0.30 + o.y * 0.12, o.y * 0.10 - 520.0)))
			if roll > (0.20 + 0.75 * rib) * smoothstep(0.995, 0.955, nrm.y):
				continue
			var down := Vector2(nrm.x, nrm.z).normalized()
			var s := lerpf(1.3, 3.6, pow(rng.randf(), 1.5)) * (0.7 + 0.4 * rib)
			var b := Basis(Vector3.UP, atan2(down.x, down.y) + rng.randfn(0.0, 0.35)) * Basis(Vector3.BACK, rng.randfn(0.0, 0.08)) \
					* Basis.from_scale(Vector3(s * rng.randf_range(0.9, 1.5), s * rng.randf_range(0.8, 1.5), s))
			var back := o - down * s * 2.2 * smoothstep(0.98, 0.85, nrm.y)      # its face stands in the slope, not before it
			put.call(CRAG, rng.randi() % SHELVES, Transform3D(b, Vector3(back.x, y - s * rng.randf_range(0.25, 0.95), back.y)), true)
			for k in rng.randi_range(2, 7):
				_boulder(rng, o + down * s * rng.randf_range(2.5, 8.0) + Vector2(rng.randfn(), rng.randfn()) * s * 1.6, exp(rng.randfn(-0.1, 0.5)), 1.0, put, 60.0)
		x += 22.0


func _by_a_fall(p: Vector2) -> bool:
	for f in rim.lips.size() / 4:
		if p.distance_to(Vector2(rim.lips[f * 4], rim.lips[f * 4 + 1])) < 170.0:
			return true
	return false


## Eight metres of shore at `at`; `inland` points up the bank.
func _dress(rng: RandomNumberGenerator, at: Vector2, inland: Vector2, put: Callable) -> void:
	var rocky := BeyondRim.rocky_at(gen, at.x, at.y)
	# Stones come in families: a stretch full of them, then almost none.
	var family := smoothstep(-0.05, 0.30, gen._n_detail.get_noise_2d(at.x * 0.8 - 400.0, at.y * 0.8 + 90.0) + rocky * 0.22 - 0.06)
	var along := Vector2(-inland.y, inland.x)
	# Bedrock shows in broken lengths with open shore between them, big here and hardly there above the pebbles.
	var bare := smoothstep(0.02, 0.24, gen._n_detail.get_noise_2d(at.x * 1.5 + 2100.0, at.y * 1.5 - 300.0))
	if rng.randf() < rocky * bare * 0.8:
		var back := gen.height_at(at.x + inland.x * 7.0, at.y + inland.y * 7.0)
		if back > 0.7:
			var s := lerpf(0.5, 1.9, pow(rng.randf(), 1.4))
			var tall := clampf(back / 2.6, 0.45, 1.8) * rng.randf_range(0.7, 1.15) * lerpf(0.75, 1.05, s / 1.75)
			var turn := atan2(-inland.x, -inland.y) + rng.randfn(0.0, 0.42)      # its +Z looks out over the water
			var o := at + inland * rng.randf_range(-1.5, 3.5) * maxf(s, 0.7) + along * rng.randf_range(-2.0, 2.0)
			var b := Basis(Vector3.UP, turn) * Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05)) * Basis.from_scale(Vector3(s * rng.randf_range(0.9, 1.3), tall, s))
			put.call(SHELF, rng.randi() % SHELVES, Transform3D(b, Vector3(o.x, rng.randf_range(-0.55, 0.1), o.y)), true)
	# One big one draws smaller ones round it.
	if rng.randf() < 0.12 + 0.75 * family * (0.35 + 0.65 * rocky):
		var o := at + inland * rng.randfn(-0.5, 3.2) + along * rng.randf_range(-4.0, 4.0)
		var s := clampf(exp(rng.randfn(-0.15, 0.5)), 0.35, 2.5) * (0.7 + 0.5 * rocky)
		_boulder(rng, o, s, rocky, put)
		for k in rng.randi_range(1, 2 + int(5.0 * family)):
			_boulder(rng, o + Vector2.from_angle(rng.randf() * TAU) * s * rng.randf_range(0.9, 3.4), s * rng.randf_range(0.14, 0.5), rocky, put)
	# A heap: blocks that came down together, the big ones below, some lying on the others.
	if rng.randf() < 0.05 + 0.10 * rocky:
		var o := at + inland * rng.randf_range(-1.0, 5.0)
		var ground := gen.height_at(o.x, o.y)
		for k in rng.randi_range(6, 13):
			var s := lerpf(1.5, 0.3, sqrt(rng.randf())) * (0.7 + 0.5 * rocky)
			var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 3.2) * (1.0 if k < 7 else 0.45)
			if k < 7:
				_boulder(rng, o + off, s, 1.0, put)
			elif ground > -1.0:
				var b := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5))) * Basis.from_scale(Vector3.ONE * s * 0.7)
				var y := gen.height_at(o.x + off.x, o.y + off.y)
				put.call(BOULDER, rng.randi() % 3, Transform3D(b, Vector3(o.x + off.x, y + 0.55, o.y + off.y)), false)
	# Up the bank: a stone or a small group in the grass, half sunk.
	if rng.randf() < 0.17 + 0.20 * family:
		var o := at + inland * lerpf(7.0, 46.0, pow(rng.randf(), 1.4)) + along * rng.randf_range(-6.0, 6.0)
		var y := gen.height_at(o.x, o.y)
		if y > 0.5 and y < 16.0 and gen.on_land(o.x, o.y, 12.0) and not BeyondWorldGen.inside(o.x, o.y):
			var s := clampf(exp(rng.randfn(0.2, 0.6)), 0.35, 3.4)
			for k in rng.randi_range(1, 5):
				var p := o + Vector2.from_angle(rng.randf() * TAU) * (s * rng.randf_range(0.9, 2.6) if k > 0 else 0.0)
				_boulder(rng, p, s * (1.0 if k == 0 else rng.randf_range(0.18, 0.55)), 0.6, put, 17.0)
	# Out in the water, now and then, the last teeth of a reef.
	if rng.randf() < 0.045 * rocky:
		var o := at - inland * rng.randf_range(9.0, 34.0)
		for k in rng.randi_range(2, 5):
			var p := o + Vector2(rng.randfn(0.0, 4.0), rng.randfn(0.0, 4.0))
			var deep := -gen.height_at(p.x, p.y)
			if deep > 0.4 and deep < 6.0:
				var s := deep * rng.randf_range(0.7, 0.95) + rng.randf_range(0.1, 0.9)
				var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * s)
				put.call(BOULDER, rng.randi() % 3, Transform3D(b, Vector3(p.x, -deep + s * 0.25, p.y)), s > SOLID_FROM)
	for k in rng.randi_range(1, 2 + int(2.0 * maxf(family, rocky))):
		var o := at + inland * rng.randf_range(-3.0, 4.5) + along * rng.randf_range(-4.5, 4.5)
		var y := gen.height_at(o.x, o.y)
		if y < 2.4:
			var nrm := gen.normal_at(o.x, o.y)
			var b := Basis(Quaternion(Vector3.UP, nrm)) * Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.7, 1.35))
			put.call(COBBLE, rng.randi() % COBBLES, Transform3D(b, Vector3(o.x, y, o.y)), false)


func _boulder(rng: RandomNumberGenerator, o: Vector2, s: float, rocky: float, put: Callable, highest := 7.0) -> void:
	var y := gen.height_at(o.x, o.y)
	if y > highest or y < -3.5:
		return
	var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randfn(0.0, 0.22)) * Basis.from_scale(Vector3.ONE * s)
	var v := rng.randi() % 3 if rng.randf() < 0.25 + 0.6 * rocky else 3 + rng.randi() % 2
	put.call(BOULDER if s > 0.7 else STONE, v, Transform3D(b, Vector3(o.x, y - s * rng.randf_range(0.0, 0.25), o.y)), s > SOLID_FROM)


# --- What ----------------------------------------------------------------------

func _meshes() -> Dictionary:
	var out := {CRAG: [], STONE: [], SHELF: [], BOULDER: [], COBBLE: []}
	for k in SHELVES:
		out[SHELF].append(_shelf(k + 40, 3).commit(null, true))
	out[CRAG] = out[SHELF]
	out[BLOCKS] = out[BOULDER]
	var rng := RandomNumberGenerator.new()
	for k in BOULDERS:
		out[BOULDER].append(BeyondRocks.boulder(k + 210, BeyondRocks.Cut.SPLIT if k < 3 else BeyondRocks.Cut.WORN, null))
		var m := BeyondRocks.Shell.new()      # the same kind of stone with a quarter of the triangles, for the small ones
		rng.seed = k + 330
		BeyondRocks._stone(m, rng, 2, BeyondRocks.Cut.SPLIT if k < 3 else BeyondRocks.Cut.WORN, Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)))
		out[STONE].append(m.commit(null, true))
	for k in COBBLES:
		out[COBBLE].append(_cobbles(k + 70))
	return out


## Bedrock stepping down into the water, about 9 m long, 6 m deep and 3 m high: courses of
## jointed blocks that all dip the same way, each set back from the one below. +Z is the water.
static func _shelf(seed_value: int, detail: int) -> BeyondRocks.Shell:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := BeyondRocks.Shell.new()
	var dip := Basis(Vector3.RIGHT, rng.randf_range(-0.10, 0.12)) * Basis(Vector3.BACK, rng.randf_range(-0.13, 0.13))
	var joint := rng.randf_range(-0.35, 0.35)       # the cracks run across at one slant
	for course in 3:
		var x := -4.6 + rng.randf_range(0.0, 1.2) + course * rng.randf_range(0.2, 0.7)
		var end := 4.6 - rng.randf_range(0.0, 1.2) - course * rng.randf_range(0.2, 0.7)
		var top := 0.45 + course * 0.85
		while x < end:
			var wide := rng.randf_range(0.9, 3.6)
			var mid := Vector3(x + wide * 0.5, top - 0.75 + rng.randf_range(-0.22, 0.2), 2.0 - course * 1.7 + rng.randf_range(-0.5, 0.6))
			if rng.randf() > 0.18:       # one is missing here and there
				_block(m, rng, detail if course == 0 else mini(detail, 2), Transform3D(dip, dip * mid), Vector3(wide * 0.56, rng.randf_range(0.75, 0.95), rng.randf_range(1.4, 2.1)), joint)
			x += wide
	return m


## One block of a course: six joints, nearly square to each other, with worn edges and a chipped corner or two.
static func _block(m: BeyondRocks.Shell, rng: RandomNumberGenerator, detail: int, xf: Transform3D, half: Vector3, joint: float) -> void:
	var sphere := BeyondRocks._sphere(detail)
	var planes: Array[Vector4] = []
	var lean := func(n: Vector3, d: float, off: float) -> void:
		n = (n + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * off).normalized()
		planes.append(Vector4(n.x, n.y, n.z, d))
	lean.call(Vector3(1, 0, joint), half.x, 0.13)
	lean.call(Vector3(-1, 0, -joint), half.x, 0.13)
	lean.call(Vector3(0, 0.12, 1), half.z, 0.16)
	lean.call(Vector3(0, 0, -1), half.z, 0.05)
	lean.call(Vector3.UP, half.y, 0.08)
	lean.call(Vector3.DOWN, half.y, 0.03)
	for k in rng.randi_range(1, 3):
		var c := Vector3([-1.0, 1.0][rng.randi() % 2], rng.randf_range(0.2, 1.0), rng.randf_range(0.3, 1.0))
		var reach := (c.normalized() * half).length()
		lean.call(c, reach * rng.randf_range(0.95, 1.2), 0.15)
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 0.55
	var pts := PackedVector3Array()
	var deep := PackedFloat32Array()
	for d: Vector3 in sphere[0]:
		var dir := (d * half).normalized()      # more points where the block is long
		var sum := 0.0
		for p in planes:
			var c := (dir.x * p.x + dir.y * p.y + dir.z * p.z) / p.w
			if c > 0.0:
				sum += pow(c, 60.0)
		var at := dir * pow(sum, -1.0 / 60.0)
		# Thin beds in the stone: grooves that run level round the block.
		var bed := absf(fposmod(at.y * 2.3 + noise.get_noise_3dv(at) * 0.8, 1.0) - 0.5) * 2.0
		var groove := smoothstep(0.75, 1.0, bed) * smoothstep(0.75, 0.3, absf(dir.y))
		var bump := noise.get_noise_3dv(at * 1.3) + 0.4 * noise.get_noise_3dv(at * 4.0)
		at *= 1.0 + bump * 0.05
		at.x *= 1.0 - groove * 0.045
		at.z *= 1.0 - groove * 0.06
		pts.append(xf * at)
		deep.append(clampf(maxf(groove * 0.7, -bump * 0.8) + smoothstep(-0.2, -0.9, dir.y) * 0.5, 0.0, 1.0))
	m.add(pts, sphere[1], deep, rng.randf(), false)


## A patch of cobbles about 4 m across, thick in the middle.
static func _cobbles(seed_value: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := BeyondRocks.Shell.new()
	for k in 22:
		var s := clampf(exp(rng.randfn(-2.35, 0.5)), 0.04, 0.34)
		var at := Vector2.from_angle(rng.randf() * TAU) * absf(rng.randfn(0.0, 1.15))
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3(1.0, rng.randf_range(0.55, 0.8), 1.0) * s)
		BeyondRocks._stone(m, rng, 1, BeyondRocks.Cut.WORN if rng.randf() < 0.7 else BeyondRocks.Cut.SLAB, Transform3D(b, Vector3(at.x, s * 0.22, at.y)))
	return m.commit(null, true)


## Shelves as they are drawn (coarser), boulders as their hull.
func _make_solid(solid: Dictionary, meshes: Dictionary) -> void:
	var of := {}
	await Pace.on_worker(func() -> void:
		for k in SHELVES:
			var shell := _shelf(k + 40, 1)
			var faces := PackedVector3Array()
			for i in shell.indices:
				faces.append(shell.verts[i])
			var c := ConcavePolygonShape3D.new()
			c.set_faces(faces)
			of[[SHELF, k]] = c
			of[[CRAG, k]] = c
		for k in BOULDERS:
			var pts: PackedVector3Array = (meshes[BOULDER][k] as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
			var some := PackedVector3Array()
			for i in range(0, pts.size(), 9):
				some.append(pts[i])
			var c := ConvexPolygonShape3D.new()
			c.points = some
			of[[BOULDER, k]] = c
			of[[BLOCKS, k]] = c, "rim: shore shapes")
	if not is_inside_tree():
		return
	for s: Shape3D in of.values():
		_shapes.append(s)
	for block: Vector2i in solid:
		var body := PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
		_bodies.append(body)
		for it: Array in solid[block]:
			PhysicsServer3D.body_add_shape(body, (of[[it[0], it[1]]] as Shape3D).get_rid(), it[2])
		PhysicsServer3D.body_set_space(body, get_world_3d().space)
		await Pace.rest("rim: shore solid")
		if not is_inside_tree():
			return
