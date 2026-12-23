extends RefCounted
## A low drystone garden wall with a wicket gate, every stone laid by itself:
## two faces with broken joints and a row of copes on edge, following the
## ground. Same stones and shader as the old wall on the cliff (cliff_wall.gd).
## run() as often as needed, then commit().

const Stones := preload("res://scripts/outpost/town/stones.gd")
const HIGH := 0.72           # to the foot of the copes
const NEAR := 24.0           # [near, mid, far] drawn out to here
const MID := 60.0
const FAR := 260.0
const SHAPES := {"field": 4, "flat": 3, "cope": 3, "round": 3}

var rng := RandomNumberGenerator.new()
var ground: Callable         # (x, z) -> height, in the parent's space
var _list := {}              # kind -> [[Transform3D, Color], ...]
var _line := PackedVector2Array()       # the stretch being laid, and how far along it each point is
var _far := PackedFloat32Array()


func _init(p_ground: Callable) -> void:
	ground = p_ground
	rng.seed = 2207


## A straight stretch from a to b (x, z).
func run(tm: TownMesh, a: Vector2, b: Vector2) -> void:
	run_along(tm, PackedVector2Array([a, b]))


## A stretch along a line of points (x, z), close enough together that it reads as a curve.
func run_along(tm: TownMesh, line: PackedVector2Array) -> void:
	_line = line
	_far = PackedFloat32Array([0.0])
	for i in line.size() - 1:
		_far.append(_far[i] + line[i].distance_to(line[i + 1]))
	var a := line[0]
	var long := _far[-1]
	for face: float in [-1.0, 1.0]:
		var y := -0.07
		var course := 0
		while y < HIGH:
			var ch := 0.23 - course * 0.02 + rng.randf_range(-0.015, 0.02)
			var x := -0.15 * (course % 2)
			while x < long - 0.06:
				var l := rng.randf_range(0.28, 0.56) if rng.randf() < 0.75 else rng.randf_range(0.17, 0.28)
				var mx := clampf(x + l * 0.5, 0.16, long - 0.16)
				x += l
				if y + ch * 0.6 > HIGH + sin(mx * 0.8 + a.x) * 0.05 or (course > 1 and rng.randf() < 0.02):
					continue
				_stone("field" if rng.randf() < 0.65 else "flat", mx, y + ch * 0.5, face * (0.185 - y * 0.06) + rng.randf_range(-0.025, 0.025),
					Vector3(l * 1.07, ch * rng.randf_range(1.02, 1.2), rng.randf_range(0.26, 0.34)),
					Vector3(rng.randfn(0, 2.5), rng.randfn(0, 3.5), rng.randfn(0, 2.4)), 0.42 - y * 0.25 + rng.randf_range(-0.14, 0.14), clampf(0.9 - y * 0.7, 0.2, 1.0))
			y += ch * 0.95
			course += 1
	var x := 0.06
	while x < long - 0.06:
		var w := rng.randf_range(0.13, 0.23)
		if rng.randf() > 0.03:
			var h := rng.randf_range(0.2, 0.3)
			_stone("cope", x + w * 0.5, HIGH + h * 0.3, rng.randf_range(-0.02, 0.02), Vector3(w * 1.12, h, rng.randf_range(0.36, 0.46)),
				Vector3(rng.randfn(0, 4.0), rng.randfn(0, 5.0), -12.0 + rng.randfn(0, 6.0)), 0.34 + rng.randf_range(-0.2, 0.25), 0.1)
		x += w
	# what you bump into: a box every couple of metres, down the slope and round the bends
	for k in line.size() - 1:
		var part := line[k].distance_to(line[k + 1])
		var n := maxi(1, int(ceil(part / 2.0)))
		for i in n:
			var m := line[k].lerp(line[k + 1], (i + 0.5) / n)
			var s := BoxShape3D.new()
			s.size = Vector3(part / n + 0.05, 1.3, 0.5)
			tm.add_shape(s, Transform3D(_turn(line[k + 1] - line[k]), Vector3(m.x, float(ground.call(m.x, m.y)) + 0.3, m.y)))


static func _turn(dir: Vector2) -> Basis:
	return Basis(Vector3.UP, atan2(-dir.y, dir.x))      # +X along the wall


## The spot `along` metres down the line, and which way the wall runs there.
func _spot(along: float) -> Array:
	var i := clampi(_far.bsearch(along) - 1, 0, _line.size() - 2)
	var dir := (_line[i + 1] - _line[i]).normalized()
	return [_line[i] + dir * (along - _far[i]), dir]


## Two stone posts and a plank wicket standing open into the garden.
## mid (x, z): middle of the opening in a stretch along X; inwards is -Z.
func gate(tm: TownMesh, mid: Vector2, half: float) -> void:
	for sx: float in [-1.0, 1.0]:
		var at := Vector3(mid.x + sx * (half + 0.2), 0, mid.y)
		at.y = float(ground.call(at.x, at.z))
		tm.box(at + Vector3(0, 0.5, 0), Vector3(0.37, 1.25, 0.39), Stones.cut_key("stone_big"), Vector3.ZERO, false)   # no daylight in the joints
		var y := -0.12
		while y < 1.12:
			var h := rng.randf_range(0.2, 0.28)
			Stones.block(tm, at + Vector3(rng.randf_range(-0.012, 0.012), y + h * 0.5, rng.randf_range(-0.012, 0.012)),
				Vector3(rng.randf_range(0.42, 0.47), h * 1.1, rng.randf_range(0.44, 0.5)), Stones.cut_key("stone_big"), Vector3(0, rng.randfn(0, 3.0), rng.randfn(0, 0.8)))
			y += h
		Stones.block(tm, at + Vector3(0, y + 0.06, 0), Vector3(0.58, 0.13, 0.6), Stones.cut_key("stone_big"), Vector3(0, rng.randfn(0, 3.0), 1.0))
		var s := BoxShape3D.new()
		s.size = Vector3(0.46, 1.5, 0.48)
		tm.add_shape(s, Transform3D(Basis(), at + Vector3(0, 0.6, 0)))
	var hinge := Vector3(mid.x - half + 0.04, 0, mid.y - 0.1)
	hinge.y = float(ground.call(hinge.x, hinge.z)) + 0.1
	var wide := half * 2.0 - 0.12
	tm.push_at(hinge, 78.0)                                   # its own space: +X out from the hinge
	for k in 6:
		var w := wide / 6.0
		var top := 0.86 + 0.12 * sin((k + 0.5) / 6.0 * PI) + rng.randf_range(-0.015, 0.015)
		tm.box(Vector3((k + 0.5) * w, top * 0.5, 0), Vector3(w - 0.018, top, 0.028), "wood", Vector3(0, 0, rng.randfn(0, 0.5)), false)
	for y: float in [0.2, 0.68]:
		tm.box(Vector3(wide * 0.5, y, 0.032), Vector3(wide, 0.085, 0.032), "wood_dark", Vector3.ZERO, false)
		tm.box(Vector3(0.14, y, 0.055), Vector3(0.36, 0.035, 0.012), "iron", Vector3.ZERO, false)
	tm.box(Vector3(wide * 0.5, 0.44, 0.032), Vector3(wide * 1.04, 0.075, 0.028), "wood_dark", Vector3(0, 0, rad_to_deg(atan2(0.46, wide))), false)
	tm.pop()


func _stone(kind: String, along: float, y: float, side: float, size: Vector3, rot_deg: Vector3, moss: float, deep: float) -> void:
	var spot := _spot(along)
	var p: Vector2 = spot[0]
	var turn := _turn(spot[1])
	var at := Vector3(p.x, float(ground.call(p.x, p.y)) + y, p.y) + turn.z * side
	var b := turn * Basis.from_euler(rot_deg * (PI / 180.0))
	var face := rng.randi() % 4          # the same shape shows another face
	if face:
		b = b * Basis([Vector3.RIGHT, Vector3.UP, Vector3.BACK][face - 1], PI)
	b = b * Basis.from_scale(size / (Stones.KINDS[kind][0] as Vector3))
	if not _list.has(kind):
		_list[kind] = []
	_list[kind].append([Transform3D(b, at), Color(rng.randf(), clampf(moss, 0.0, 1.0), deep, 0.0)])


## parts: rectangles (x, z) the stones are sorted into, each drawn on its own from its
## own middle; what lies in none of them goes to the last. `near`: every stone's true shape
## out to here from a part's middle.
func commit(parent: Node3D, parts: Array[Rect2], near := NEAR) -> void:
	var root := Node3D.new()
	root.name = "GardenWall"
	parent.add_child(root)
	for p in parts.size():
		var here := {}
		for kind: String in _list:
			here[kind] = []
		for kind: String in _list:
			for e: Array in _list[kind]:
				var o := (e[0] as Transform3D).origin
				var home := parts.size() - 1
				for q in parts.size():
					if parts[q].has_point(Vector2(o.x, o.z)):
						home = q
						break
				if home == p:
					here[kind].append(e)
		var box := AABB()
		for kind: String in here:
			for e: Array in here[kind]:
				var o := (e[0] as Transform3D).origin
				box = box.expand(o) if box != AABB() else AABB(o, Vector3.ONE * 0.01)
		_part(root, here, box.get_center(), near)


func _part(root: Node3D, stones: Dictionary, mid: Vector3, near: float) -> void:
	var all := []
	for kind: String in stones:
		var list: Array = stones[kind]
		var n: int = SHAPES[kind]
		for i in n:
			var part := []
			for k in range(i, list.size(), n):
				part.append(list[k])
			_draw(root, part, Stones.mesh(kind, i, 0), mid, 0.0, near)
		_draw(root, list, Stones.mesh(kind, 0, 1), mid, near, MID)
		var fit := Basis.from_scale((Stones.KINDS[kind][0] as Vector3) / (Stones.KINDS["field"][0] as Vector3))
		for e: Array in list:
			all.append([Transform3D((e[0] as Transform3D).basis * fit, (e[0] as Transform3D).origin), e[1]])
	_draw(root, all, Stones.mesh("field", 0, 2), mid, MID, FAR)


func _draw(root: Node3D, list: Array, mesh: Mesh, mid: Vector3, from: float, to: float) -> void:
	if list.is_empty():
		return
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
	mi.material_override = TownMats.get_mat("drystone")
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	if from > 0.0:      # (its soil and the near stones cast it up close)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)


## A loose stone lying on the ground (path stones, pebbles), drawn with the wall's.
## kind: "flat" or "round"; size in metres; moss 0..1.
func lay(kind: String, at: Vector3, size: Vector3, yaw: float, moss := 0.0, tilt := Vector3.ZERO) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis.from_euler(tilt) * Basis.from_scale(size / (Stones.KINDS[kind][0] as Vector3))
	if not _list.has(kind):
		_list[kind] = []
	_list[kind].append([Transform3D(b, at), Color(rng.randf(), clampf(moss, 0.0, 1.0), 0.0, 0.0)])
