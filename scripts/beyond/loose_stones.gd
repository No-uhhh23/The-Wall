extends RefCounted
## Stones laid one by one in the land beyond: paving that follows the ground, dry
## walls, heaps of rubble, cairns. The shapes are the town's (stones.gd), the look
## is art/shaders/drystone.gdshader, drawn as MultiMeshes by squares so that a
## thousand stones cost a handful of draws. Points are in the frame of the node
## they are put in. Fill it on a worker if you like, commit() on the main thread.

const Stones := preload("res://scripts/outpost/town/stones.gd")
const CELL := 34.0
const NEAR := 52.0      # rounded shapes out to here, then plain ones

var rng := RandomNumberGenerator.new()
var ground: Callable                     # (x, z) -> height in this frame
var shapes: Array[Array] = []            # [size, transform]: what one bumps into

var _cells := {}
var _mat: ShaderMaterial


func _init(seed_value: int, height: Callable, tint := {}) -> void:
	rng.seed = seed_value
	ground = height
	_mat = TownMats.get_mat("drystone").duplicate()
	for k: String in tint:
		_mat.set_shader_parameter(k, tint[k])


## One stone. at: its middle; moss 0..1; deep 0..1, how dark its joints are.
func put(kind: String, at: Vector3, size: Vector3, turn: Basis, moss := 0.4, deep := 0.4, pale := 0.0) -> void:
	var b := turn
	var face := rng.randi() % 4         # the same shape shows another face
	if face:
		b = b * Basis([Vector3.RIGHT, Vector3.UP, Vector3.BACK][face - 1], PI)
	b = b * Basis.from_scale(size / (Stones.KINDS[kind][0] as Vector3))
	var key := Vector2i(floori(at.x / CELL), floori(at.z / CELL))
	if not _cells.has(key):
		_cells[key] = {}
	if not _cells[key].has(kind):
		_cells[key][kind] = []
	_cells[key][kind].append([Transform3D(b, at), Color(rng.randf(), clampf(moss, 0.0, 1.0), deep, pale)])


static func turned(x: float, y: float, z: float) -> Basis:
	return Basis.from_euler(Vector3(x, y, z) * (PI / 180.0))


## Lying on the ground at (x, z), long side along yaw (radians).
func lie(x: float, z: float, yaw: float, reach := 0.7) -> Basis:
	var n := Vector3(float(ground.call(x - reach, z)) - float(ground.call(x + reach, z)), reach * 2.0, float(ground.call(x, z - reach)) - float(ground.call(x, z + reach))).normalized()
	var f := Vector3(sin(yaw), 0, cos(yaw))
	var r := f.cross(n).normalized()
	return Basis(-r, n, (-r).cross(n)).orthonormalized()


## Old paving along `line` (Vector2s about a metre apart), sunk into the grass.
## wide(t) metres across; gone(t) 0..1 how many are missing. floor_y(k, y) may lift it.
func pave(line: Array, wide: Callable, gone: Callable, stone := 1.15, floor_y := Callable()) -> void:
	var n := line.size()
	for k in range(1, n - 1):
		var t := float(k) / (n - 1)
		var d: Vector2 = ((line[k + 1] as Vector2) - line[k - 1]).normalized()
		var side := Vector2(-d.y, d.x)
		var long := (line[k + 1] as Vector2).distance_to(line[k - 1]) * 0.5
		var w: float = wide.call(t)
		var yaw := atan2(d.x, d.y)
		var x := -w * 0.5 + rng.randf_range(-0.3, 0.2)
		while x < w * 0.5 - 0.15:
			var sw := stone * rng.randf_range(0.62, 1.35)
			var mid := x + sw * 0.5
			x += sw
			var edge := smoothstep(w * 0.5 - 1.0, w * 0.5 + 0.3, absf(mid))
			if rng.randf() < maxf(float(gone.call(t)), edge * 0.45):
				if rng.randf() < 0.5:      # what is left of one: a couple of shards
					for i in 2:
						_flag(line[k] + side * (mid + rng.randf_range(-0.3, 0.3)) + d * rng.randf_range(-0.3, 0.3), rng.randf_range(0.28, 0.5), rng.randf_range(0.25, 0.4), rng.randf() * TAU, 0.0, k, floor_y)
				continue
			var at: Vector2 = line[k] + side * mid + d * rng.randf_range(-0.10, 0.10)
			var sl := long * rng.randf_range(0.93, 1.10)
			if rng.randf() < 0.10:      # cracked through, one half sunk deeper
				_flag(at - d * sl * 0.25, sw * 0.95, sl * 0.50, yaw + rng.randf_range(-0.12, 0.12), -0.02, k, floor_y)
				_flag(at + d * sl * 0.27, sw * 0.93, sl * 0.44, yaw + rng.randf_range(-0.12, 0.12), -0.05, k, floor_y)
			else:
				_flag(at, sw * 0.97, sl * 0.98, yaw + rng.randf_range(-0.09, 0.09), rng.randf_range(-0.035, 0.015), k, floor_y)


func _flag(at: Vector2, w: float, l: float, yaw: float, up: float, k: int, floor_y: Callable) -> void:
	var y: float = ground.call(at.x, at.y)
	if floor_y.is_valid():
		y = floor_y.call(k, y)
	var b := lie(at.x, at.y, yaw) * turned(rng.randfn(0, 1.6), 0, rng.randfn(0, 1.6))
	put("flat", Vector3(at.x, y - 0.07 + up, at.y), Vector3(w * 1.17, 0.32, l * 1.22), b, 0.42 + rng.randf_range(-0.15, 0.2), 0.7)


## A dry wall along `line` (Vector2s, any spacing): two leaning faces with broken
## joints over a dark heart, copes on edge. tall(s) metres high at s metres along.
func wall(line: Array, tall: Callable, heart: TownMesh, heart_mat: String, big := 0.62, thick := 0.62) -> void:
	var run := [0.0]
	for k in range(1, line.size()):
		run.append(float(run[-1]) + (line[k] as Vector2).distance_to(line[k - 1]))
	var total: float = run[-1]
	var spot := func(s: float) -> Array:
		s = clampf(s, 0.0, total)
		var k := 0
		while k < run.size() - 2 and s > float(run[k + 1]):
			k += 1
		var d: Vector2 = ((line[k + 1] as Vector2) - line[k]).normalized()
		return [(line[k] as Vector2).lerp(line[k + 1], (s - float(run[k])) / maxf(float(run[k + 1]) - float(run[k]), 0.001)), d]
	var course := 0
	var y := -0.15
	while y < 3.4:
		var ch := big * 0.52 * rng.randf_range(0.92, 1.1) * (1.0 - 0.05 * mini(course, 5))
		var any := false
		for face: float in [-1.0, 1.0]:
			var s := -rng.randf_range(0.0, big * 0.5)
			while s < total:
				var l := big * (rng.randf_range(0.7, 1.45) if rng.randf() < 0.75 else rng.randf_range(0.4, 0.6))
				var ms := s + l * 0.5
				s += l
				var top: float = tall.call(ms)
				if y + ch * 0.55 > top:
					continue
				any = true
				var here: Array = spot.call(ms)
				var d: Vector2 = here[1]
				var out := Vector2(-d.y, d.x) * face
				var at: Vector2 = (here[0] as Vector2) + out * (thick * 0.5 - y * 0.06 - 0.08 + rng.randf_range(-0.05, 0.05))
				var loose := 1.0 + 2.5 * smoothstep(0.35, 0.0, top - y - ch)
				var h := ch * rng.randf_range(1.02, 1.22)
				var slope := atan2(float(ground.call(here[0].x + d.x, here[0].y + d.y)) - float(ground.call(here[0].x - d.x, here[0].y - d.y)), 2.0)
				put("field" if h > 0.2 or rng.randf() < 0.5 else "flat", Vector3(at.x, float(ground.call(at.x, at.y)) + y + ch * 0.5, at.y), Vector3(l * 1.08, h, thick * 0.75),
					Basis(Vector3.UP, -atan2(d.y, d.x)) * turned(rng.randfn(0, 3) * loose, rng.randfn(0, 4) * loose, rad_to_deg(slope) + rng.randfn(0, 2.4) * loose), 0.46 - y * 0.12 + rng.randf_range(-0.15, 0.15), clampf(0.95 - y * 0.35, 0.3, 1.0))
		if not any:
			break
		y += ch * 0.96
		course += 1
	var s := 0.05
	while s < total:
		var w := rng.randf_range(0.20, 0.36)
		var top: float = tall.call(s)
		if top > 0.75 and rng.randf() > 0.08:
			var here: Array = spot.call(s)
			var d: Vector2 = here[1]
			var at: Vector2 = here[0]
			var h := rng.randf_range(0.36, 0.56)
			put("cope", Vector3(at.x, float(ground.call(at.x, at.y)) + top + h * 0.24, at.y), Vector3(w * 1.15, h, thick * rng.randf_range(0.9, 1.15)),
				Basis(Vector3.UP, -atan2(d.y, d.x)) * turned(rng.randfn(0, 5), rng.randfn(0, 6), -14.0 + rng.randfn(0, 7)), 0.34 + rng.randf_range(-0.2, 0.25), 0.15)
		s += w
	# the heart, so that no light comes through a joint
	s = 0.0
	while s < total - 0.2:
		var e := minf(s + 1.2, total)
		var top := minf(tall.call(s), tall.call(e))
		var a: Array = spot.call((s + e) * 0.5)
		var d: Vector2 = a[1]
		var g: float = minf(ground.call(spot.call(s)[0].x, spot.call(s)[0].y), ground.call(spot.call(e)[0].x, spot.call(e)[0].y))
		if top > 0.35:
			var yaw := -rad_to_deg(atan2(d.y, d.x))
			heart.box(Vector3(a[0].x, g + top * 0.5 - 0.35, a[0].y), Vector3(e - s + 0.03, top + 0.3, thick * 0.42), heart_mat, Vector3(0, yaw, 0), false)
			if top > 0.7:
				shapes.append([Vector3(e - s, top + 0.6, thick * 1.1), Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), Vector3(a[0].x, g + top * 0.5, a[0].y))])
		s = e


## What has come down: `n` pieces round `at`, the big ones near the middle and all
## of them well into the ground. big: metres.
func heap(at: Vector2, r: float, n: int, big: float, small := 0.25, moss := 0.45, squash := 1.0, lean := 0.0) -> void:
	for k in n:
		var far := sqrt(rng.randf()) if k > n / 5 else rng.randf() * 0.45
		var a := rng.randf() * TAU
		var q := at + Vector2(cos(a), sin(a) * squash).rotated(lean) * r * far
		var s := lerpf(big, small, clampf(far * 0.75 + rng.randf() * 0.4, 0.0, 1.0)) * rng.randf_range(0.8, 1.2)
		var size := Vector3(s, s * rng.randf_range(0.5, 0.78), s * rng.randf_range(0.6, 0.95))
		var y: float = ground.call(q.x, q.y)
		var up := (1.0 - far) * big * 0.30 * smoothstep(3.0, 12.0, n)      # they lie on each other in the middle
		put("field" if rng.randf() < 0.75 else "round", Vector3(q.x, y + size.y * rng.randf_range(-0.05, 0.22) + up, q.y), size,
			turned(rng.randfn(0, 16), rng.randf() * 360.0, rng.randfn(0, 16)), moss + rng.randf_range(-0.2, 0.2), 0.75)
		if s > 0.95:
			shapes.append([size * 0.8, Transform3D(Basis(), Vector3(q.x, y + size.y * 0.1 + up, q.y))])


## A heap of flat stones somebody balanced.
func cairn(at: Vector3, tall: float, wide := 0.9) -> void:
	for k in 7:
		var a := TAU * k / 7.0 + rng.randf_range(-0.2, 0.2)
		put("field", at + Vector3(cos(a) * wide * 0.46, 0.10, sin(a) * wide * 0.46), Vector3(0.52, 0.36, 0.44) * wide, turned(rng.randfn(0, 6), 90.0 - rad_to_deg(a), rng.randfn(0, 6)), 0.6, 0.8)
	var y := 0.24 * wide
	var w := wide
	while y < tall - 0.2:
		var h := rng.randf_range(0.13, 0.24)
		put("flat" if h < 0.19 else "round", at + Vector3(rng.randf_range(-0.05, 0.05), y + h * 0.5, rng.randf_range(-0.05, 0.05)), Vector3(w, h * 1.15, w * rng.randf_range(0.75, 0.95)), turned(rng.randfn(0, 3), rng.randf() * 360.0, rng.randfn(0, 3)), 0.4, 0.7)
		y += h * 0.9
		w = maxf(w * rng.randf_range(0.80, 0.92), 0.18)
	put("cope", at + Vector3(0, y + 0.12, 0), Vector3(0.16, 0.34, 0.18), turned(rng.randfn(0, 5), rng.randf() * 360.0, rng.randfn(0, 5)), 0.15, 0.1)
	shapes.append([Vector3(wide, tall, wide) * 0.8, Transform3D(Basis(), at + Vector3(0, tall * 0.4, 0))])


func commit(root: Node3D, see_to := 380.0, solid := true) -> void:
	for key: Vector2i in _cells:
		var all: Array = []
		var mid := Vector3.ZERO
		var count := 0
		for kind: String in _cells[key]:
			for e: Array in _cells[key][kind]:
				mid += (e[0] as Transform3D).origin
				count += 1
		mid /= count
		for kind: String in _cells[key]:
			var list: Array = _cells[key][kind]
			_draw(root, list, Stones.mesh(kind, (key.x + key.y) & 3, 1), mid, 0.0, NEAR)
			var fit := Basis.from_scale((Stones.KINDS[kind][0] as Vector3) / (Stones.KINDS["field"][0] as Vector3))
			for e: Array in list:
				all.append([Transform3D((e[0] as Transform3D).basis * fit, (e[0] as Transform3D).origin), e[1]])
		_draw(root, all, Stones.mesh("field", 0, 2), mid, NEAR, see_to)
	if solid and not shapes.is_empty():
		var body := StaticBody3D.new()
		body.name = "StoneShapes"
		body.set_meta("surface", "stone")
		for q: Array in shapes:
			var cs := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size = q[0]
			cs.shape = b
			cs.transform = q[1]
			body.add_child(cs)
		root.add_child(body)


func _draw(root: Node3D, list: Array, mesh: Mesh, mid: Vector3, from: float, to: float) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		var x: Transform3D = list[i][0]
		x.origin -= mid
		mm.set_instance_transform(i, x)
		mm.set_instance_custom_data(i, list[i][1])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.position = mid
	mi.material_override = _mat
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	if from > 0.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
