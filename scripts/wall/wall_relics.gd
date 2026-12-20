extends RefCounted
## Sculpted things for the Wall: thorns, bent iron, splintered bone, the rock
## they break out of, bodies, skulls, rags, planks. Every mesh is grown from
## curves with noise, so no two sides match. Materials: wall_prop.gdshader
## (TheWall keeps one set per Wall and feeds them its haze).
## No class_name on purpose: preload it.

const SH := preload("res://scenes/wall/materials/wall_prop.gdshader")

## key -> [base, deep, accent, grain, relief, gloss, flutter]
const LOOKS := {
	"thorn": [Color(0.25, 0.22, 0.225), Color(0.10, 0.09, 0.105), Color(0.47, 0.41, 0.34), Vector3(3.0, 0.5, 3.0), 1.2, 0.15, 0.0],
	"rust": [Color(0.27, 0.155, 0.11), Color(0.10, 0.075, 0.075), Color(0.46, 0.235, 0.12), Vector3(2.6, 1.5, 2.6), 1.3, 0.25, 0.0],
	"iron": [Color(0.17, 0.155, 0.16), Color(0.07, 0.06, 0.065), Color(0.35, 0.19, 0.12), Vector3(5.0, 3.0, 5.0), 1.0, 0.35, 0.0],
	"bone": [Color(0.44, 0.39, 0.31), Color(0.15, 0.115, 0.095), Color(0.56, 0.5, 0.4), Vector3(3.5, 0.9, 3.5), 1.0, 0.1, 0.0],
	"wood": [Color(0.23, 0.18, 0.135), Color(0.085, 0.07, 0.06), Color(0.35, 0.3, 0.245), Vector3(7.0, 0.8, 7.0), 1.3, 0.05, 0.0],
	"flesh": [Color(0.185, 0.125, 0.115), Color(0.075, 0.05, 0.055), Color(0.33, 0.24, 0.19), Vector3(3.0, 2.0, 3.0), 1.0, 0.25, 0.0],
	"rope": [Color(0.3, 0.245, 0.17), Color(0.12, 0.095, 0.07), Color(0.4, 0.34, 0.24), Vector3(16.0, 16.0, 16.0), 1.0, 0.0, 0.0],
	"rag": [Color(0.24, 0.205, 0.175), Color(0.1, 0.08, 0.075), Color(0.34, 0.29, 0.24), Vector3(9.0, 1.2, 9.0), 0.8, 0.0, 0.5],
	"rag_red": [Color(0.31, 0.085, 0.075), Color(0.12, 0.045, 0.045), Color(0.4, 0.17, 0.13), Vector3(9.0, 1.2, 9.0), 0.8, 0.0, 0.6],
}


static func materials() -> Dictionary:
	var out := {}
	for key: String in LOOKS:
		var d: Array = LOOKS[key]
		var m := ShaderMaterial.new()
		m.shader = SH
		for i in 7:
			m.set_shader_parameter(["base", "deep", "accent", "grain", "relief", "gloss", "flutter"][i], d[i])
		out[key] = m
	return out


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


## ---- what grows out of the rock: 1 long up +Y, root at the origin ----

## A thorn of the Wall itself: ridged like horn, swollen at the root, curling.
static func thorn(s: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var bag := Bag.new(s)
	var bend := Vector3(r.randf_range(0.10, 0.26), 0, r.randf_range(-0.06, 0.06))
	var ridges := r.randi_range(3, 5)
	var tw := r.randf_range(-3.0, 3.0)
	var pts := curve(Vector3(0, -0.14, 0), Vector3(-bend.x * 0.5, 0.5, 0), Vector3(bend.x, 1.0, bend.z), 22)
	var form := func(t: float, a: float) -> Vector3:
		var k := (0.028 + 0.062 * pow(1.0 - t, 2.2)) * pow(1.0 - t * 0.985, 0.55)
		var ridge := pow(absf(sin(a * ridges * 0.5 + t * tw)), 0.7)
		var bands := absf(sin(t * 31.0 + bag.ring(a, t * 2.0) * 2.0)) * 0.07 * (1.0 - t)
		k *= 0.78 + 0.30 * ridge + bands + bag.ring(a, t * 4.0) * 0.28
		return Vector3(k, k * 0.86, 0.0)
	var paint := func(t: float, a: float) -> Color:
		var ridge := pow(absf(sin(a * ridges * 0.5 + t * tw)), 0.7)
		return Color(0.25 + 0.75 * ridge, smoothstep(0.45, 1.0, t) * 0.8 + smoothstep(0.85, 1.0, ridge) * 0.2, 0.0)
	bag.sweep(pts, 14, form, paint)
	# a lesser one beside it, sometimes
	if r.randf() < 0.7:
		var a2 := r.randf() * TAU
		var d := Vector3(cos(a2), 0, sin(a2))
		var ln := r.randf_range(0.22, 0.48)
		bag.limb(curve(d * 0.05 + Vector3(0, -0.1, 0), d * 0.10 + Vector3(0, ln * 0.6, 0), d * r.randf_range(0.12, 0.28) + Vector3(0, ln, 0), 8), [0.05, 0.032, 0.02, 0.004], 8, 0.25, 0.2)
	return bag.commit(true)


## Wrought iron driven in by hand long ago: a twisted bar, hammered to a blade,
## bent by whatever climbed over it, eaten by rust.
static func iron_spike(s: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var bag := Bag.new(s)
	var kink := r.randf_range(0.35, 0.65)
	var off := Vector3(r.randf_range(0.05, 0.16), 0, r.randf_range(-0.07, 0.07))
	var pts := PackedVector3Array()
	for i in 25:
		var t := i / 24.0
		var past := maxf(t - kink, 0.0)
		pts.append(Vector3(0, t * 1.14 - 0.14 - past * past * 0.2, 0) + off * past * 2.2 + Vector3(sin(t * 7.0), 0, cos(t * 5.0)) * 0.006)
	var tw := r.randf_range(2.0, 7.0)
	var form := func(t: float, a: float) -> Vector3:
		var q := a + t * tw * (1.0 - smoothstep(0.62, 0.78, t))
		var sq := 1.0 / pow(pow(absf(cos(q)), 5.0) + pow(absf(sin(q)), 5.0), 0.2)      # a square bar
		var blade := smoothstep(0.70, 0.84, t)
		var eaten := bag.ring(a, t * 11.0, 1.4)
		var k := lerpf(0.040, 0.030, t) * sq * (1.0 + eaten * 0.32)
		var leaf := sin(clampf((t - 0.70) / 0.30, 0.0, 1.0) * PI * 0.92 + 0.22)
		return Vector3(lerpf(k, 0.066 * leaf * (1.0 + eaten * 0.3) + 0.001, blade), lerpf(k, 0.020 * leaf + 0.001, blade), 0.0)
	var paint := func(t: float, a: float) -> Color:
		var eaten := bag.ring(a, t * 11.0, 1.4)
		return Color(clampf(0.75 + eaten * 0.8, 0.0, 1.0), clampf(eaten * 1.2 + 0.15, 0.0, 1.0), 0.0)
	bag.sweep(pts, 16, form, paint)
	# a collar hammered on, and a barb or two
	var ct := r.randf_range(0.12, 0.3)
	var ring := PackedVector3Array()
	for i in 13:
		var a := TAU * i / 12.0
		ring.append(Vector3(cos(a) * 0.052, ct + sin(a * 2.0) * 0.006, sin(a) * 0.052))
	bag.limb(ring, [0.016, 0.02, 0.015, 0.019, 0.016], 6, 0.3, 0.3)
	for k in r.randi_range(0, 2):
		var ba := r.randf() * TAU
		var d := Vector3(cos(ba), 0, sin(ba))
		var root := pts[int(r.randf_range(0.4, 0.66) * 24)]
		bag.limb(curve(root, root + d * 0.08 + Vector3(0, 0.02, 0), root + d * 0.15 + Vector3(0, -0.07, 0), 6), [0.02, 0.014, 0.002], 6, 0.25, 0.3)
	return bag.commit(true)


## A long bone snapped off: knuckled root, the shaft split into splinters.
static func splintered_bone(s: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var bag := Bag.new(s)
	var side := r.randf_range(0.06, 0.18)
	var pts := curve(Vector3(0, -0.12, 0), Vector3(-side, 0.4, 0.02), Vector3(side * 0.6, 0.78, 0), 18)
	var ph := r.randf() * TAU
	var form := func(t: float, a: float) -> Vector3:
		var k := 0.046 + 0.024 * pow(1.0 - t, 3.0) + 0.012 * smoothstep(0.6, 1.0, t)
		k *= 1.0 + bag.ring(a, t * 3.0) * 0.22 - 0.2 * pow(maxf(cos(a - ph - t), 0.0), 6.0)
		var open := smoothstep(0.72, 1.0, t)
		var jag := (0.5 + 0.5 * sin(a * 2.0 + ph)) * 0.13 + absf(sin(a * 4.5 + ph * 2.0)) * 0.07
		return Vector3(k * (1.0 - open * 0.35), k * (1.0 - open * 0.35), open * jag)
	var paint := func(t: float, a: float) -> Color:
		return Color(clampf(0.95 - 0.6 * pow(maxf(cos(a - ph - t), 0.0), 6.0) - 0.25 * smoothstep(0.8, 1.0, t), 0.0, 1.0), smoothstep(0.5, 0.9, t) * 0.5, 0.0)
	bag.sweep(pts, 16, form, paint)
	for k in 3:
		var a := ph + k * 2.1
		var d := Vector3(cos(a), 0, sin(a))
		var p := pts[14] + d * 0.034
		bag.limb(curve(p, p + d * 0.012 + Vector3(0, 0.14, 0), p + d * 0.05 + Vector3(0, r.randf_range(0.2, 0.32), 0), 6), [0.02, 0.014, 0.001], 5, 0.2, 0.5)
	return bag.commit(true)


## The rock a spike broke out of: a burst collar of leaning slabs, radius about 1,
## up +Y. Vertex colour is a plain shade (it wears wall_rock.gdshader).
static func rock_burst(s: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var bag := Bag.new(s)
	var swell := func(d: Vector3) -> float:
		return 1.0 + bag.noise.get_noise_3dv(d * 1.6) * 0.6
	var swell_paint := func(d: Vector3) -> Color:
		return shade(0.7 + 0.3 * d.y)
	bag.lump(Vector3(0, -0.25, 0), Basis.from_scale(Vector3(0.8, 0.5, 0.8)), swell, swell_paint, 14, 8)
	var n := r.randi_range(6, 9)
	for k in n:
		var a := TAU * (k + r.randf_range(-0.3, 0.3)) / n
		var d := Vector3(cos(a), 0, sin(a))
		var ln := r.randf_range(0.35, 0.85)
		var wide := r.randf_range(0.16, 0.34)
		var ph := r.randf() * TAU
		var form := func(t: float, b: float) -> Vector3:
			var cut := 1.0 - 0.22 * absf(sin(b * 1.5 + ph)) + bag.ring(b, t * 2.0, 1.0, k * 5.0) * 0.5
			return Vector3(wide * 0.5, wide, 0.0) * cut * (1.0 - 0.75 * t * t) + Vector3(0, 0, sin(b + ph) * 0.12 * t)
		var paint := func(t: float, _b: float) -> Color:
			return shade(0.5 + 0.5 * t)
		bag.sweep(curve(d * 0.75 + Vector3(0, -0.4, 0), d * 0.62 + Vector3(0, ln * 0.4, 0), d * r.randf_range(0.36, 0.7) + Vector3(0, ln, 0), 6), 7, form, paint, d)
	return bag.commit(true)


## A rock fang from `root` to `tip` (the shaft mouths), in metres.
static func fang(bag: Bag, root: Vector3, tip: Vector3, radius: float, s: float) -> void:
	var mid := root.lerp(tip, 0.5) + Vector3(sin(s * 3.0) * radius * 0.5, 0, 0.8)
	var form := func(t: float, a: float) -> Vector3:
		var k := radius * pow(1.0 - t * 0.97, 0.85)
		k *= 0.72 + 0.34 * absf(sin(a * 2.5 + s + t * 1.5)) + bag.ring(a, t * 4.0, 1.0, s) * 0.5
		return Vector3(k, k * 0.8, 0.0)
	var paint := func(t: float, a: float) -> Color:
		return shade(0.55 + 0.45 * absf(sin(a * 2.5 + s + t * 1.5)))
	bag.sweep(curve(root, mid, tip, 12), 11, form, paint)


## A great rib along `pts`, root radius `r`, half as thick at the tip.
static func rib(bag: Bag, pts: PackedVector3Array, r: float, s: float) -> void:
	var form := func(t: float, a: float) -> Vector3:
		var w := lerpf(r, r * 0.45, t) * (1.0 + bag.ring(a, t * 5.0, 1.0, s) * 0.45)
		return Vector3(w * 0.75, w * 1.25, 0.0)
	var paint := func(t: float, a: float) -> Color:
		return shade(0.85 + bag.ring(a, t * 9.0, 2.0, s) * 0.5)
	bag.sweep(pts, 10, form, paint)


## ---- the dead ----

static func _skull_into(bag: Bag, at: Vector3, b: Basis) -> void:
	# faces +Z, about 1 tall
	var nose := Vector3(0, -0.28, 0.96).normalized()
	var mouth := Vector3(0, -0.68, 0.74).normalized()
	var form := func(d: Vector3) -> float:
		var k := 0.5
		k *= 1.0 + 0.16 * maxf(-d.z, 0.0) + 0.06 * maxf(d.y, 0.0)                              # the long back of the head
		k *= 1.0 - 0.22 * (1.0 - smoothstep(-0.8, -0.1, d.y)) * (1.0 - smoothstep(-0.6, 0.2, d.z))   # tucked in under it
		k *= 1.0 - 0.14 * smoothstep(0.5, 0.95, absf(d.x))
		for sx: float in [-1.0, 1.0]:
			k -= 0.15 * (1.0 - smoothstep(0.14, 0.36, d.distance_to(Vector3(sx * 0.38, 0.02, 0.92).normalized())))
			k += 0.035 * (1.0 - smoothstep(0.1, 0.3, d.distance_to(Vector3(sx * 0.40, 0.36, 0.84).normalized())))
			k += 0.05 * (1.0 - smoothstep(0.1, 0.3, d.distance_to(Vector3(sx * 0.72, -0.28, 0.62).normalized())))
		k -= 0.10 * (1.0 - smoothstep(0.06, 0.2, d.distance_to(nose)))
		k += 0.08 * (1.0 - smoothstep(0.2, 0.45, d.distance_to(mouth)))
		return k
	var paint := func(d: Vector3) -> Color:
		var open := 1.0
		for sx: float in [-1.0, 1.0]:
			open -= 1.0 - smoothstep(0.16, 0.34, d.distance_to(Vector3(sx * 0.38, 0.02, 0.92).normalized()))
		open -= 1.0 - smoothstep(0.08, 0.18, d.distance_to(nose))
		return Color(clampf(open, 0.0, 1.0), maxf(d.y, 0.0) * 0.4, 0.0)
	bag.lump(at, b, form, paint, 22, 16)
	var jaw := PackedVector3Array()
	for i in 9:
		var a := PI * i / 8.0
		jaw.append(at + b * Vector3(cos(a) * 0.30, -0.62 + 0.28 * pow(absf(cos(a)), 3.0), sin(a) * 0.42 - 0.04))
	var s := b.get_scale().x
	bag.limb(jaw, [0.05 * s, 0.07 * s, 0.085 * s, 0.07 * s, 0.05 * s], 6, 0.1, 0.1)


static func skull() -> ArrayMesh:
	var bag := Bag.new(3)
	_skull_into(bag, Vector3.ZERO, Basis.IDENTITY)
	return bag.commit()


## A long bone with its two knuckled ends, into the bag.
static func bone_into(bag: Bag, a: Vector3, b: Vector3, r: float) -> void:
	var mid := a.lerp(b, 0.5) + Vector3(0.02, 0.03, 0.0) * a.distance_to(b)
	bag.limb(curve(a, mid, b, 8), [r * 0.7, r * 1.7, r, r * 0.85, r, r * 1.6, r * 0.7], 7, 0.15, 0.1)


## A prisoner's skeleton slumped in a cage; reach = an arm through the bars.
static func skeleton(reach: bool) -> ArrayMesh:
	var bag := Bag.new(17 if reach else 18)
	var column := func(t: float, a: float) -> Vector3:
		var joint := absf(sin(t * 12.0 * PI))
		var k := 0.035 + (0.018 + (0.03 if a > PI else 0.0)) * joint
		return Vector3(k, k, 0.0)
	var column_paint := func(t: float, _a: float) -> Color:
		return Color(0.35 + 0.65 * absf(sin(t * 12.0 * PI)), 0.1, 0.0)
	bag.sweep(curve(Vector3(0, 0.12, 0), Vector3(-0.05, 0.55, -0.17), Vector3(0.1, 0.97, -0.03), 24), 7, column, column_paint)
	for k in 9:
		var y := 0.48 + k * 0.05
		var wide := 0.2 * sin(PI * (0.35 + 0.5 * (1.0 - k / 9.0)))
		for sd: float in [-1.0, 1.0]:
			if k == 3 and sd > 0.0:
				continue
			var o := Vector3(0.05 * (y - 0.3), y, -0.1)
			bag.limb(curve(o, o + Vector3(sd * wide * 1.9, -0.02, 0.02), o + Vector3(sd * 0.04, -0.12, 0.25), 8), [0.016, 0.014, 0.017, 0.01], 5, 0.1, 0.15)
	var hip := func(d: Vector3) -> float:
		return 0.12 * (1.0 - 0.45 * absf(d.z)) * (0.75 + 0.4 * absf(d.y))
	var hip_paint := func(d: Vector3) -> Color:
		return Color(0.6 + 0.4 * absf(d.y), 0.1, 0.0)
	for sd: float in [-1.0, 1.0]:
		bag.lump(Vector3(sd * 0.09, 0.14, 0.0), Basis(Vector3.FORWARD, sd * 0.5), hip, hip_paint, 10, 7)
		bone_into(bag, Vector3(sd * 0.12, 0.12, 0.02), Vector3(sd * 0.24, 0.46, 0.42), 0.032)
		bone_into(bag, Vector3(sd * 0.24, 0.46, 0.42), Vector3(sd * 0.18, 0.04, 0.62), 0.026)
		bone_into(bag, Vector3(sd * 0.18, 0.04, 0.6), Vector3(sd * 0.22, 0.03, 0.78), 0.02)
		bone_into(bag, Vector3(0.08, 0.9, -0.08), Vector3(sd * 0.2 + 0.03, 0.9, -0.02), 0.014)
	if reach:
		bone_into(bag, Vector3(0.23, 0.88, -0.02), Vector3(0.66, 0.72, 0.2), 0.024)
		bone_into(bag, Vector3(0.66, 0.72, 0.2), Vector3(1.2, 0.56, 0.35), 0.019)
		for f in 4:
			bag.limb(curve(Vector3(1.2, 0.56, 0.35), Vector3(1.31, 0.57, 0.33 + f * 0.025), Vector3(1.36, 0.47, 0.31 + f * 0.035), 5), [0.011, 0.009, 0.005], 5, 0.1)
	else:
		bone_into(bag, Vector3(0.23, 0.88, -0.02), Vector3(0.28, 0.5, 0.15), 0.024)
		bone_into(bag, Vector3(0.28, 0.5, 0.15), Vector3(0.12, 0.3, 0.4), 0.019)
	bone_into(bag, Vector3(-0.17, 0.88, -0.02), Vector3(-0.3, 0.5, 0.05), 0.024)
	bone_into(bag, Vector3(-0.3, 0.5, 0.05), Vector3(-0.35, 0.12, 0.17), 0.019)
	_skull_into(bag, Vector3(0.13, 1.1, 0.09), Basis.from_euler(Vector3(0.6, 0.15, 0.2)) * Basis.from_scale(Vector3.ONE * 0.27))
	return bag.commit(true)


## Something dried out over a spike: arched over it, ribs through the hide,
## limbs and head hanging. About 3 across, hung at the origin.
static func carcass(s: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var bag := Bag.new(s)
	var lean := r.randf_range(-0.2, 0.2)
	var hide := func(t: float, a: float) -> Vector3:
		var k := 0.22 + 0.16 * exp(-pow((t - 0.16) / 0.10, 2.0)) + 0.26 * exp(-pow((t - 0.70) / 0.17, 2.0))
		k = k * smoothstep(-0.05, 0.1, t) * (1.0 - smoothstep(0.9, 1.04, t)) + 0.10
		var ribs := smoothstep(0.5, 0.6, t) * (1.0 - smoothstep(0.82, 0.9, t))
		k *= 1.0 + ribs * 0.11 * sin(t * 88.0) * (0.4 + absf(cos(a))) + bag.ring(a, t * 4.0) * 0.3
		var keel := 1.0 + 0.22 * pow(maxf(sin(a), 0.0), 8.0)        # the backbone under the hide
		return Vector3(k * 1.1, k * 0.85 * keel, 0.0)
	var hide_paint := func(t: float, a: float) -> Color:
		var ribs := smoothstep(0.5, 0.6, t) * (1.0 - smoothstep(0.82, 0.9, t))
		return Color(clampf(0.75 + ribs * 0.3 * sin(t * 88.0) + bag.ring(a, t * 4.0) * 0.6, 0.0, 1.0), ribs * 0.5 * maxf(sin(t * 88.0), 0.0), 0.0)
	bag.sweep(curve(Vector3(-0.95, -0.95, lean), Vector3(0.0, 1.25, 0.1), Vector3(0.95, -0.75, -lean), 40), 16, hide, hide_paint, Vector3.BACK)
	bag.limb(curve(Vector3(0.95, -0.7, -lean), Vector3(1.2, -1.15, -lean * 1.5), Vector3(0.98, -1.6, 0.1), 12), [0.17, 0.13, 0.12, 0.23, 0.21, 0.13, 0.05], 10, 0.16, 0.1)
	for sd: float in [-1.0, 1.0]:
		if r.randf() < 0.8:   # horns
			bag.limb(curve(Vector3(1.04, -1.15, -lean * 1.3 + sd * 0.12), Vector3(1.4, -1.1, sd * 0.4), Vector3(1.45, -1.5, sd * 0.45), 7), [0.05, 0.035, 0.004], 6, 0.2, 0.7)
		for e: Array in [[Vector3(0.75, -0.35, sd * 0.28), 1.0], [Vector3(-0.8, -0.6, sd * 0.25), 1.15]]:
			if r.randf() < 0.12:
				continue
			var a: Vector3 = e[0]
			var ln: float = float(e[1]) * r.randf_range(0.8, 1.15)
			var knee := a + Vector3(r.randf_range(-0.2, 0.2), -0.62 * ln, sd * r.randf_range(0.05, 0.3))
			var foot := knee + Vector3(r.randf_range(-0.25, 0.25), -0.75 * ln, r.randf_range(-0.2, 0.25))
			bag.limb(curve(a, a.lerp(knee, 0.5) + Vector3(0, 0, sd * 0.06), knee, 8), [0.17, 0.15, 0.085, 0.095], 8, 0.22)
			bag.limb(curve(knee, knee.lerp(foot, 0.5), foot, 8), [0.1, 0.06, 0.05, 0.075], 7, 0.22, 0.1)
			for f in 3:
				bag.limb(curve(foot, foot + Vector3((f - 1) * 0.06, -0.1, 0.06), foot + Vector3((f - 1) * 0.09, -0.24, 0.03), 4), [0.035, 0.025, 0.003], 5, 0.1, 0.5)
	return bag.commit(true)


## One joint of a great spine: a waisted body, a swept spine out of its back
## (+Z) and two stubs at the sides. Radius about 1, the column runs along +Y.
static func vertebra(s: int) -> ArrayMesh:
	var bag := Bag.new(s)
	var body := func(d: Vector3) -> float:
		var level := minf(1.0, 0.78 / maxf(absf(d.y), 0.001))
		return level * (0.86 + 0.26 * smoothstep(0.2, 0.75, absf(d.y)) + bag.noise.get_noise_3dv(d * 2.2) * 0.22)
	var body_paint := func(d: Vector3) -> Color:
		return shade(0.5 + 0.5 * smoothstep(0.0, 0.6, absf(d.y)) + bag.noise.get_noise_3dv(d * 4.0) * 0.4)
	bag.lump(Vector3.ZERO, Basis.IDENTITY, body, body_paint, 20, 14)
	var paint := func(t: float, a: float) -> Color:
		return shade(0.75 + 0.25 * t + bag.ring(a, t * 5.0) * 0.4)
	var fin := func(t: float, a: float) -> Vector3:
		return Vector3(0.26, 0.6, 0.0) * (1.0 - 0.9 * pow(t, 1.4)) * (1.0 + bag.ring(a, t * 4.0) * 0.35)
	bag.sweep(curve(Vector3(0, 0, 0.5), Vector3(0, 0.1, 1.7), Vector3(0, 1.15, 2.7), 14), 10, fin, paint)
	for sd: float in [-1.0, 1.0]:
		var stub := func(t: float, a: float) -> Vector3:
			return Vector3(0.24, 0.36, 0.0) * (1.0 - 0.5 * t + 0.25 * smoothstep(0.7, 0.95, t)) * (1.0 + bag.ring(a, t * 4.0, 1.0, sd * 3.0) * 0.35)
		bag.sweep(curve(Vector3(sd * 0.6, 0, 0.3), Vector3(sd * 1.3, 0.1, 0.5), Vector3(sd * 1.75, -0.2, 0.35), 9), 9, stub, paint)
	return bag.commit(true)


## ---- cloth, wood, rope ----

## Hanging cloth, size 1 x 1 downward from the origin, torn into strips.
static func rag(s: int) -> ArrayMesh:
	var r := RandomNumberGenerator.new()
	r.seed = s
	var bag := Bag.new(s)
	var x := -0.5
	while x < 0.45:
		var w := r.randf_range(0.12, 0.3)
		var ln := r.randf_range(0.45, 1.0)
		var first := bag.v.size()
		var z := r.randf_range(-0.03, 0.03)
		for i in 10:
			var t := i / 9.0
			var fray := smoothstep(0.35, 1.0, t)
			var l := x - 0.02 + fray * w * (0.28 + 0.2 * bag.noise.get_noise_2d(x * 9.0, t * 6.0))
			var q := x + w + 0.02 - fray * w * (0.30 + 0.25 * bag.noise.get_noise_2d(x * 9.0 + 40.0, t * 6.0))
			var drift := bag.noise.get_noise_2d(x * 3.0, t * 1.5) * 0.12 * t
			for k in 3:
				var fold := sin(k * 1.6 + t * 3.0 + x * 12.0) * 0.045
				bag.v.append(Vector3(lerpf(l, q, k / 2.0) + drift, -t * ln, z * (1.0 - t) + fold))
				bag.c.append(Color(0.55 + 0.45 * (k % 2) - 0.15 * fray, fray * 0.3, t * t))
		for i in 9:
			for k in 2:
				var a := first + i * 3 + k
				bag.idx.append_array([a, a + 1, a + 3, a + 1, a + 4, a + 3])
		x += w * 0.85
	return bag.commit(false, true)


## A split plank along +Z from the origin, `ln` metres, its far end splintered.
static func plank(ln: float, w: float, h: float, s: int) -> ArrayMesh:
	var bag := Bag.new(s)
	var form := func(t: float, a: float) -> Vector3:
		var sq := 1.0 / pow(pow(absf(cos(a)), 6.0) + pow(absf(sin(a)), 6.0), 1.0 / 6.0)
		var k := sq * (1.0 + bag.ring(a, t * 3.0, 1.6) * 0.25)
		return Vector3(w * 0.5 * k, h * 0.5 * k, smoothstep(0.85, 1.0, t) * absf(sin(cos(a) * 9.0 + s)) * 0.35)
	var paint := func(t: float, a: float) -> Color:
		return Color(clampf(0.8 + bag.ring(a, t * 2.0, 3.0) * 0.6, 0.0, 1.0), smoothstep(0.8, 1.0, t) * 0.5, 0.0)
	bag.sweep(curve(Vector3.ZERO, Vector3(0.02, -0.03, ln * 0.5), Vector3(0, -0.08, ln), 12), 12, form, paint)
	return bag.commit()


## A rough-hewn beam between two points, checked and worn.
static func beam(a: Vector3, b: Vector3, r0: float, r1: float, s: int) -> ArrayMesh:
	var bag := Bag.new(s)
	var form := func(t: float, q: float) -> Vector3:
		var sq := 1.0 / pow(pow(absf(cos(q)), 4.0) + pow(absf(sin(q)), 4.0), 0.25)
		var k := lerpf(r0, r1, t) * sq * (1.0 + bag.ring(q, t * 5.0, 1.5) * 0.35)
		k *= 1.0 - 0.22 * pow(maxf(cos(q * 2.0 + s + t), 0.0), 14.0)
		return Vector3(k, k, smoothstep(0.92, 1.0, t) * sin(q * 3.0) * r1 * 0.6)
	var paint := func(t: float, q: float) -> Color:
		return Color(1.0 - 0.8 * pow(maxf(cos(q * 2.0 + s + t), 0.0), 14.0), smoothstep(0.85, 1.0, t) * 0.6, 0.0)
	bag.sweep(curve(a, a.lerp(b, 0.5) + Vector3(0.1, r0 * 0.5, 0), b, 16), 12, form, paint)
	return bag.commit()


## A dropped coil of rope.
static func coil() -> ArrayMesh:
	var bag := Bag.new(9)
	var pts := PackedVector3Array()
	for i in 90:
		var t := i / 89.0
		var a := t * TAU * 4.6
		var rr := 0.42 - 0.05 * sin(a * 0.37) - 0.06 * t
		pts.append(Vector3(cos(a) * rr, 0.06 + t * 0.2 + 0.02 * sin(a * 2.3), sin(a) * rr * 0.9) + Vector3(0.5, -0.2, 0.4) * smoothstep(0.93, 1.0, t))
	bag.limb(pts, [0.04, 0.045, 0.04, 0.03], 6, 0.12)
	return bag.commit()


## A sagging climber's pack with two straps.
static func pack() -> ArrayMesh:
	var bag := Bag.new(11)
	var form := func(d: Vector3) -> float:
		var k := (1.0 - 0.25 * maxf(d.y, 0.0) + 0.2 * smoothstep(0.0, 0.6, -d.y)) * (1.0 + bag.noise.get_noise_3dv(d * 1.8) * 0.35)
		return k - 0.12 * (1.0 - smoothstep(0.04, 0.14, absf(absf(d.x) - 0.4)))
	var paint := func(d: Vector3) -> Color:
		return Color(clampf(0.75 + bag.noise.get_noise_3dv(d * 3.0) * 0.6, 0.0, 1.0), maxf(d.y, 0.0) * 0.3, 0.0)
	bag.lump(Vector3(0, 0.18, 0), Basis.from_scale(Vector3(0.36, 0.24, 0.28)), form, paint, 20, 12)
	for sx: float in [-0.14, 0.14]:
		bag.limb(curve(Vector3(sx, 0.05, 0.3), Vector3(sx, 0.62, 0.02), Vector3(sx, 0.05, -0.3), 10), [0.02, 0.024, 0.02], 6, 0.15)
	return bag.commit()
