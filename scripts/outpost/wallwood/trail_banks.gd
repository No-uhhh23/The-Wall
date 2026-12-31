class_name TrailBanks
extends RefCounted
## A trail that feet have worn down into the hill: turf lips on both sides of it, uneven, broken here and there.
## The trail itself stays on the hill (Rise.north); lay() measures the lips, over() says how high they are, and
## build() puts them there, in the forest floor's own paint and solid.

const STEP := 0.5
const REACH := 4.8

static var _rect := Rect2i()
static var _h := PackedFloat32Array()


static func lay(trails: Array) -> void:
	var paths: Array = []
	var box := Rect2()
	for t: Dictionary in trails:
		for path: PackedVector2Array in [t["main"]] + (t["forks"] as Array):
			paths.append(path)
			for p in path:
				box = Rect2(p, Vector2.ZERO) if box.size == Vector2.ZERO and paths.size() == 1 and p == path[0] else box.expand(p)
	box = box.grow(REACH + 1.0)
	_rect = Rect2i(Vector2i((box.position / STEP).floor()), Vector2i((box.size / STEP).ceil()))
	var near := PackedFloat32Array()
	near.resize(_rect.size.x * _rect.size.y)
	near.fill(99.0)
	var r := int(REACH / STEP) + 1
	for path: PackedVector2Array in paths:
		for p in path:
			var c := Vector2i((p / STEP).round()) - _rect.position
			for j in range(maxi(0, c.y - r), mini(_rect.size.y, c.y + r + 1)):
				for i in range(maxi(0, c.x - r), mini(_rect.size.x, c.x + r + 1)):
					var d := (Vector2(i + _rect.position.x, j + _rect.position.y) * STEP).distance_to(p)
					var k := j * _rect.size.x + i
					if d < near[k]:
						near[k] = d
	var lumps := FastNoiseLite.new()
	lumps.seed = 77
	lumps.frequency = 0.16
	for k in near.size():
		var p := Vector2(k % _rect.size.x + _rect.position.x, k / _rect.size.x + _rect.position.y) * STEP
		var n := lumps.get_noise_2dv(p)
		var d := near[k] + lumps.get_noise_2dv(p * 3.0 + Vector2(90, 0)) * 0.5
		var lip := smoothstep(0.95, 2.2, d) * (1.0 - smoothstep(2.4, REACH - 0.3, d))
		var ends := smoothstep(-202.0, -210.0, p.y) * smoothstep(-272.0, -262.0, p.y)
		near[k] = maxf(0.0, lip * ends * clampf(0.52 + 0.8 * n, 0.08, 1.05))
	_h = near


static func over(x: float, z: float) -> float:
	var u := x / STEP - _rect.position.x
	var v := z / STEP - _rect.position.y
	if u < 0.0 or v < 0.0 or u >= _rect.size.x - 1 or v >= _rect.size.y - 1:
		return 0.0
	var k := int(v) * _rect.size.x + int(u)
	u -= floorf(u)
	v -= floorf(v)
	return lerpf(lerpf(_h[k], _h[k + 1], u), lerpf(_h[k + _rect.size.x], _h[k + _rect.size.x + 1], u), v)


static func build(parent: Node3D, paint: Material) -> void:
	var w := _rect.size.x
	var slot := {}
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var ids := PackedInt32Array()
	for j in _rect.size.y - 1:
		for i in w - 1:
			var k := j * w + i
			if maxf(maxf(_h[k], _h[k + 1]), maxf(_h[k + w], _h[k + w + 1])) < 0.03:
				continue
			var q := PackedInt32Array()
			for c: int in [k, k + 1, k + w, k + w + 1]:
				if not slot.has(c):
					slot[c] = vs.size()
					var x := (c % w + _rect.position.x) * STEP
					var z := (c / w + _rect.position.y) * STEP
					var fall := Rise.slope(x, z) + Vector2(over(x + 0.4, z) - over(x - 0.4, z), over(x, z + 0.4) - over(x, z - 0.4)) / 0.8
					vs.append(Vector3(x, Rise.north(x, z) + _h[c] - 0.02, z))      # (its hem lies under the turf)
					ns.append(Vector3(-fall.x, 1.0, -fall.y).normalized())
				q.append(slot[c])
			ids.append_array(PackedInt32Array([q[0], q[1], q[2], q[1], q[3], q[2]]))
	if ids.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_INDEX] = ids
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "TrailBanks"
	mi.mesh = m
	mi.material_override = paint
	mi.visibility_range_end = 160.0
	parent.add_child(mi)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = m.create_trimesh_shape()
	body.add_child(cs)
	mi.add_child(body)
