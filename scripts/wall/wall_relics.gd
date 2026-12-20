extends RefCounted
## Sculpting: shapes swept along curves with noise, so no two sides match
## (the broken rock of the climb, sculpted stone).
## No class_name on purpose: preload it.


## Collects swept shapes; commit() welds smooth normals.
class Bag:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var noise := FastNoiseLite.new()

	func _init(s: int) -> void:
		noise.seed = s
		noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		noise.frequency = 1.0
		noise.fractal_octaves = 2

	## Noise round a ring, without a seam.
	func ring(a: float, t: float, wide := 1.0, shift := 0.0) -> float:
		return noise.get_noise_3d(cos(a) * wide + shift, sin(a) * wide, t)

	## Sweeps a ring along `pts`. `form` (t, angle) -> Vector3(radius along the
	## side axis, radius along the up axis, shift along the curve); `paint`
	## (t, angle) -> Color.
	func sweep(pts: PackedVector3Array, sides: int, form: Callable, paint: Callable, side0 := Vector3.RIGHT) -> void:
		var n := pts.size()
		var first := v.size()
		var side := side0
		for i in n:
			var t := float(i) / (n - 1)
			var along := (pts[mini(i + 1, n - 1)] - pts[maxi(i - 1, 0)]).normalized()
			side = side - along * side.dot(along)
			if side.length() < 0.05:
				side = along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.FORWARD)
			side = side.normalized()
			var up := along.cross(side)
			for s in sides:
				var a := TAU * s / sides
				var f: Vector3 = form.call(t, a)
				v.append(pts[i] + side * cos(a) * f.x + up * sin(a) * f.y + along * f.z)
				c.append(paint.call(t, a))
		for i in n - 1:
			for s in sides:
				var a := first + i * sides + s
				var b := first + i * sides + (s + 1) % sides
				idx.append_array([a, a + sides, b, b, a + sides, b + sides])
		for e: int in [0, n - 1]:
			var mid := Vector3.ZERO
			for s in sides:
				mid += v[first + e * sides + s]
			var m := v.size()
			v.append(mid / sides)
			c.append((c[first + e * sides] as Color) * Color(0.6, 1, 1, 1))
			for s in sides:
				var a := first + e * sides + s
				var b := first + e * sides + (s + 1) % sides
				idx.append_array([m, a, b] if e == 0 else [m, b, a])

	## Simple limb: radii along the curve, lumpy by `rough`.
	func limb(pts: PackedVector3Array, radii: Array, sides := 7, rough := 0.18, accent := 0.0) -> void:
		var q := pts[0] * 3.1
		var form := func(t: float, a: float) -> Vector3:
			var k := t * (radii.size() - 1)
			var i := mini(int(k), radii.size() - 2)
			var r: float = lerpf(radii[i], radii[i + 1], smoothstep(0.0, 1.0, k - i))
			r *= 1.0 + ring(a, t * 5.0 + q.z, 0.8, q.x + q.y) * rough * 2.0
			return Vector3(r, r, 0.0)
		var paint := func(t: float, a: float) -> Color:
			return Color(clampf(0.8 + ring(a, t * 6.0 + q.z, 1.0, q.x) * 0.5, 0.0, 1.0), accent, 0.0)
		sweep(pts, sides, form, paint)

	## A lump: sphere pushed about by `form` (unit direction -> radius scale).
	func lump(at: Vector3, b: Basis, form: Callable, paint: Callable, sides := 14, rings := 10) -> void:
		var first := v.size()
		for r in rings + 1:
			var ph := PI * r / rings
			for s in sides:
				var a := TAU * s / sides
				var d := Vector3(sin(ph) * cos(a), cos(ph), sin(ph) * sin(a))
				v.append(at + b * (d * float(form.call(d))))
				c.append(paint.call(d))
		for r in rings:
			for s in sides:
				var a := first + r * sides + s
				var e := first + r * sides + (s + 1) % sides
				idx.append_array([a, a + sides, e, e, a + sides, e + sides])

	func arrays(two_sided := false) -> Array:
		var n := PackedVector3Array()
		n.resize(v.size())
		# what shares a place (poles of a lump) shares a normal
		var seen := {}
		var slot := PackedInt32Array()
		slot.resize(v.size())
		for i in v.size():
			var key := Vector3i((v[i] * 2000.0).round())
			if not seen.has(key):
				seen[key] = i
			slot[i] = seen[key]
		for i in range(0, idx.size(), 3):
			var a := v[idx[i]]
			var fn := (v[idx[i + 2]] - a).cross(v[idx[i + 1]] - a)
			for k in 3:
				n[slot[idx[i + k]]] += fn
		for i in v.size():
			n[i] = n[slot[i]].normalized() if slot[i] == i else n[slot[i]]
		if two_sided:
			var count := v.size()
			var tris := idx.size()
			v.append_array(v.duplicate())
			c.append_array(c.duplicate())
			for i in count:
				n.append(-n[i])
			for i in range(0, tris, 3):
				idx.append_array([idx[i] + count, idx[i + 2] + count, idx[i + 1] + count])
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_INDEX] = idx
		return arr

	func commit(lods := false, two_sided := false) -> ArrayMesh:
		if lods:
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays(two_sided))
			im.generate_lods(40.0, 0.0, [])
			return im.get_mesh()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays(two_sided))
		return m


static func curve(a: Vector3, b: Vector3, c: Vector3, steps: int) -> PackedVector3Array:
	return WallProps.bezier(a, b, c, steps)


static func shade(k: float) -> Color:
	k = clampf(k, 0.0, 1.0)
	return Color(k, k, k)
