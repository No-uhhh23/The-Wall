extends RefCounted
## What the western farms grow, and nobody grows anywhere else:
##   wickgourd  hunched poles hung with papery lanterns; a wick in each smoulders from dusk, for the graves
##   earleaf    beds of soft leaves shaped like ears, every one of them turned to the Wall
##   bonegrain  ivory stalks jointed like a spine, the heads curled over, rows of kernels like teeth
## Each comes in a few growths and three fineness steps, drawn once on a worker and set out with MultiMesh, a square of
## the field at a time. Looks: art/shaders/west_crops.gdshader. `bed` draws the tilled ground, `plant` sets the crop.

const Wake := preload("res://scripts/plants/plant_wake.gd")
const SHADER := preload("res://art/shaders/west_crops.gdshader")
const KINDS := ["wickgourd", "earleaf", "bonegrain"]
const GROWTHS := 5
const REACHES := {"wickgourd": [16.0, 52.0, 230.0], "earleaf": [7.0, 26.0, 130.0], "bonegrain": [4.5, 20.0, 170.0]}
const SQUARE := {"wickgourd": 7.0, "earleaf": 4.0, "bonegrain": 4.0}
const PLOTS := {      # how each is set out
	"wickgourd": {"crop": "wickgourd", "row": 2.2, "step": 1.45, "skip": 0.05, "ridge": 0.10},
	"earleaf": {"crop": "earleaf", "row": 0.95, "step": 0.66, "skip": 0.05, "ridge": 0.15},
	"bonegrain": {"crop": "bonegrain", "row": 0.62, "step": 0.40, "skip": 0.06, "ridge": 0.08}}
const LEAF := 0
const PAPER := 1
const STEM := 2
const BONE := 3
const WICK := 4
const EAR := 5

static var _meshes := {}      # kind -> [growth][fineness] -> ArrayMesh
static var _lock := Mutex.new()


## ---- a plant's skin, a patch at a time ----
class Sheaf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var idx := PackedInt32Array()

	## A patch of nu by nv, u along and v across it; `round_`: its two long sides are one. cols[j * ...] may be a Color or a Callable(u, v).
	func patch(pts: PackedVector3Array, nu: int, nv: int, round_: bool, color: Variant, kind: int, loose: float, turn := false, on := Rect2(0, 0, 1, 1), own := PackedVector2Array()) -> void:
		var at := v.size()
		for i in nu + 1:
			for j in nv + 1:
				var a := pts[mini(i + 1, nu) * (nv + 1) + j] - pts[maxi(i - 1, 0) * (nv + 1) + j]
				var jl := j - 1 if j > 0 else (nv - 1 if round_ else 0)
				var jr := j + 1 if j < nv else (1 if round_ else nv)
				var b := pts[i * (nv + 1) + jr] - pts[i * (nv + 1) + jl]
				var m := b.cross(a)
				if m.length_squared() < 1e-14:      # a pole of the skin: it looks where the piece runs
					m = (pts[i * (nv + 1) + j] - pts[(nu / 2) * (nv + 1) + j])
				m = m.normalized()
				var p := pts[i * (nv + 1) + j]
				v.push_back(p)
				n.push_back(-m if turn else m)
				var u := float(i) / nu
				var w := float(j) / nv
				c.push_back((color as Callable).call(u, w) if color is Callable else color)
				uv.push_back(own[i * (nv + 1) + j] if own.size() else on.position + on.size * Vector2(u, w))
				uv2.push_back(Vector2(kind, loose))
		for i in nu:
			for j in nv:
				var k := at + i * (nv + 1) + j
				var l := k + nv + 1
				if turn:
					idx.append_array([k, k + 1, l, k + 1, l + 1, l])
				else:
					idx.append_array([k, l, k + 1, k + 1, l, l + 1])

	## A stem through `path`, as thick as radii say.
	func stem(path: PackedVector3Array, radii: PackedFloat32Array, sides: int, color: Variant, kind := STEM, loose := 1.0) -> void:
		var pts := PackedVector3Array()
		var side := Vector3.ZERO
		for i in path.size():
			var t := (path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]).normalized()
			if side == Vector3.ZERO:
				side = t.cross(Vector3.RIGHT if absf(t.x) < 0.8 else Vector3.BACK).normalized()
			side = (side - t * side.dot(t)).normalized()
			var up := t.cross(side)
			for j in sides + 1:
				var a := TAU * (j % sides) / sides
				pts.push_back(path[i] + (side * cos(a) + up * sin(a)) * radii[i])
		patch(pts, path.size() - 1, sides, true, color, kind, loose)

	func mesh(mat: Material) -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_TEX_UV2] = uv2
		arr[Mesh.ARRAY_INDEX] = idx
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		am.surface_set_material(0, mat)
		return am


static func _curve(points: Array, steps: int) -> PackedVector3Array:
	var cv := Curve3D.new()
	for i in points.size():
		var h: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]) / 6.0
		cv.add_point(points[i], -h, h)
	var out := PackedVector3Array()
	for i in steps + 1:
		out.push_back(cv.samplef(float(i) / steps * (points.size() - 1)))
	return out


static func _taper(a: float, b: float, n: int, pw := 1.0) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n:
		out.push_back(lerpf(a, b, pow(float(i) / (n - 1), pw)))
	return out


static func material(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("supple", {"wickgourd": 0.25, "earleaf": 2.2, "bonegrain": 0.9}[kind])
	m.set_shader_parameter("under", {"wickgourd": Color(0.40, 0.42, 0.36), "earleaf": Color(0.49, 0.42, 0.40), "bonegrain": Color(0.55, 0.50, 0.36)}[kind])
	Wake.join(m)
	return m


## The growths of a crop: [growth][fineness]. Safe from a worker.
static func growths(kind: String) -> Array:
	_lock.lock()
	if not _meshes.has(kind):
		var mat := material(kind)
		var all := []
		for g in GROWTHS:
			var steps := []
			for d in 3:
				var s := Sheaf.new()
				var rng := RandomNumberGenerator.new()
				rng.seed = hash(kind) + g * 7919
				match kind:
					"wickgourd": _wickgourd(s, rng, d)
					"earleaf": _earleaf(s, rng, d)
					"bonegrain": _bonegrain(s, rng, d)
				steps.append(s.mesh(mat))
			all.append(steps)
		_meshes[kind] = all
	_lock.unlock()
	return _meshes[kind]


## ---- wickgourd ----

## One paper lantern hanging from `top`. size = its half width.
static func pod(s: Sheaf, rng: RandomNumberGenerator, top: Vector3, size: float, d: int, ripe: float, loose := 1.0, spent := 0.0) -> void:
	var ribs := 5 + rng.randi() % 2
	var tall := size * rng.randf_range(2.7, 3.9)
	var twist := rng.randf_range(0.8, 1.9) * (1.0 if rng.randf() < 0.7 else -1.0)
	var lean := Vector3(rng.randf_range(-0.16, 0.16), 0, rng.randf_range(-0.16, 0.16))
	var dent := rng.randf() * TAU
	var fat := rng.randf_range(0.34, 0.5)      # where it is widest
	var nu: int = [13, 7, 4][d]
	var per: int = [6, 2, 1][d]
	var nv := ribs * per
	var spun := rng.randf() * TAU
	var mouth := 0.80
	var at := func(u: float, a: float) -> Vector3:
		var q := pow(u * mouth / 1.0, log(0.5) / log(fat))
		var r := size * (0.10 + 0.90 * pow(sin(PI * clampf(q * 0.93 + 0.02, 0.0, 1.0)), 0.72))
		var w := absf(sin((a - twist * u) * ribs * 0.5))      # 0 on a rib
		r *= 1.0 - 0.19 * pow(w, 0.75) * (0.35 + 0.65 * sin(PI * minf(u * 1.05, 1.0)))
		r *= 1.0 + (0.07 + 0.30 * spent) * sin(a * 2.0 + dent + u * 3.0) + (0.045 + 0.07 * spent) * sin(a * 5.0 - dent + u * 9.0)
		return top + Vector3(cos(a + spun) * r, -0.03 - u * tall * mouth, sin(a + spun) * r) + lean * u * u * tall
	var pts := PackedVector3Array()
	for i in nu + 1:
		for j in nv + 1:
			pts.push_back(at.call(float(i) / nu, TAU * (j % nv) / nv))
	var young := Color(0.52, 0.55, 0.40)
	var old: Color = [Color(0.70, 0.53, 0.40), Color(0.62, 0.45, 0.41), Color(0.74, 0.62, 0.46)][rng.randi() % 3]
	var tone := young.lerp(old, ripe)
	tone = tone.lerp(Color(0.40, 0.31, 0.22), spent * 0.8)
	var dark := tone * Color(0.66, 0.56, 0.52)
	var lit := clampf(ripe * 1.4 - 0.25, 0.0, 1.0) * (1.0 - spent) * rng.randf_range(0.55, 1.0)
	s.patch(pts, nu, nv, true, func(u: float, v: float) -> Color:
		var w := absf(sin((TAU * v - twist * u) * ribs * 0.5))
		var k := dark.lerp(tone, smoothstep(0.0, 0.35, w)).lerp(young, (1.0 - smoothstep(0.0, 0.35, u)) * 0.5)
		k.a = lit
		return k, PAPER, loose, false, Rect2(0, 0, 0.84, 1))
	# the mouth: a flap between each two ribs, curled back
	var fn: int = [7, 2, 1][d]
	var fw: int = [4, 1, 1][d]
	for f in ribs:
		var open := rng.randf_range(0.7, 1.9) * (0.4 + 0.6 * ripe)
		var long := size * rng.randf_range(0.35, 1.05)
		var a0 := twist + TAU * f / ribs
		var fp := PackedVector3Array()
		for i in fn + 1:
			var u := float(i) / fn
			for j in fw + 1:
				var k := float(j) / fw
				var wide := (k - 0.5) * (1.0 - pow(u, 2.2) * 0.97) * (1.0 - 0.30 * absf(sin(u * 5.0 + f * 2.1 + k * 3.0)) * u)
				var a := a0 + (0.5 + wide) * TAU / ribs
				var foot: Vector3 = at.call(1.0, a)
				var out := Vector3(cos(a0 + PI / ribs + spun), 0, sin(a0 + PI / ribs + spun))
				var bend := open * u
				fp.push_back(foot + long * (1.0 - 0.25 * absf(sin(k * 7.0 + f * 1.7)) * u) * (Vector3.DOWN * sin(minf(bend, 2.6) + 0.5) * 0.62 * u + out * (1.0 - cos(bend)) * 0.75 * u) + out * 0.02 * size * sin(u * 9.0 + f))
		s.patch(fp, fn, fw, false, func(u: float, v: float) -> Color:
			var k := dark.lerp(tone, smoothstep(0.0, 0.35, sin(PI * v))).lerp(Color(0.33, 0.25, 0.18), 0.65 * smoothstep(0.35, 1.0, u))
			k.a = lit
			return k, PAPER, loose, true, Rect2(0.84, a0 / TAU, 0.16, 1.0 / ribs))
	if d == 2:
		return
	# its cap of dry sepals and the stalk it hangs by
	s.stem(PackedVector3Array([top + Vector3(0, 0.05, 0), top, top + Vector3(0, -0.035, 0), top + Vector3(0, -0.05, 0)]), PackedFloat32Array([0.006, 0.009, 0.10 * size + 0.016, 0.006]), [6, 4][d], Color(0.33, 0.30, 0.20), STEM, loose)
	for f in ([6, 4][d] as int):
		var a: float = TAU * f / [6, 4][d] + rng.randf() * 0.5
		var out := Vector3(cos(a), 0, sin(a))
		var wide := out.cross(Vector3.UP) * size * 0.17
		var long := size * rng.randf_range(0.5, 0.95)
		var sp := PackedVector3Array()
		var sn: int = [3, 1][d]
		for i in sn + 1:
			var u := float(i) / sn
			for j in 3:
				sp.push_back(top + Vector3(0, -0.028, 0) + out * (0.02 + long * sin(u * 1.25) * 0.8) + Vector3.DOWN * long * (1.0 - cos(u * 1.5)) * 0.45 + wide * (j - 1) * (1.0 - u) * 1.3 + Vector3(0, -0.012 * absf(j - 1), 0))
		s.patch(sp, sn, 2, false, Color(0.40, 0.36, 0.23, 0.3), LEAF, loose)
	# the wick: it hangs out of the mouth with a drop of tallow-seed on its end
	if ripe > 0.35:
		var y := tall * rng.randf_range(0.98, 1.16)
		var e := top + lean * tall + Vector3(0, -y, 0)
		s.stem(_curve([top + Vector3(0, -tall * 0.35, 0) + lean * tall * 0.2, e + Vector3(0.012, tall * 0.25, 0), e], 4), _taper(0.006, 0.004, 5), 4, Color(0.17, 0.13, 0.09), STEM, loose)
		var b := 0.020 + size * 0.05
		s.stem(PackedVector3Array([e + Vector3(0, b * 1.3, 0), e + Vector3(0, b * 0.8, 0), e + Vector3(0, b * 0.2, 0), e - Vector3(0, b * 0.45, 0), e - Vector3(0, b * 0.95, 0), e - Vector3(0, b * 1.25, 0), e - Vector3(0, b * 1.45, 0)]), PackedFloat32Array([0.003, b * 0.30, b * 0.68, b * 0.84, b * 0.66, b * 0.34, 0.001]), [10, 5][d], Color(0.23, 0.165, 0.125, lit), WICK, loose)


## A swallow-tailed leaf: it grows along `way`, hangs over by `droop`.
static func _leaf(s: Sheaf, rng: RandomNumberGenerator, at: Vector3, way: Vector3, size: float, droop: float, d: int, color: Color, loose: float) -> void:
	var nu: int = [12, 4, 2][d]
	var nv: int = [8, 2, 2][d]
	var side := way.cross(Vector3.UP).normalized()
	var wave := rng.randf() * TAU
	var bite := Vector2(rng.randf_range(0.3, 0.9), 1.0 if rng.randf() < 0.5 else -1.0)      # something has been at it
	var gone := rng.randf_range(0.0, 0.55)
	var roll := rng.randf_range(0.2, 1.1)
	var pts := PackedVector3Array()
	for i in nu + 1:
		for j in nv + 1:
			var u := float(i) / nu
			var k := (float(j) / nv - 0.5) * 2.0
			var run := u * size * (0.60 + 0.40 * pow(absf(k), 1.3))
			var wide := size * 0.34 * pow(sin(PI * (0.06 + 0.80 * u)), 0.8) * (1.0 + 0.35 * u)
			if d == 0:
				wide *= 1.0 - 0.10 * absf(sin(u * 16.0 + wave + signf(k))) - gone * exp(-pow((u - bite.x) / 0.10, 2.0)) * (1.0 if k * bite.y > 0.0 else 0.0)
			var a := droop * u * u
			var p := at + way * run * cos(a * 0.8) + Vector3.DOWN * run * sin(a) * 0.9
			p += side * k * wide + Vector3.UP * (absf(k) * wide * 0.34 * (1.0 - roll * 2.2 * u * k * k) + sin(k * 4.0 + u * 8.0 + wave) * size * 0.034)
			pts.push_back(p)
	s.patch(pts, nu, nv, false, color, LEAF, loose)


static func _wickgourd(s: Sheaf, rng: RandomNumberGenerator, d: int) -> void:
	# the pole: cut green and pushed in, bowed over by what hangs on it. It bends toward the Wall (-z), like someone going home late
	var high := rng.randf_range(1.75, 2.15)
	var far := rng.randf_range(0.95, 1.35)
	var sag := rng.randf_range(0.25, 0.5)
	var off := rng.randf_range(-0.25, 0.25)
	var path := _curve([Vector3(0, -0.15, 0), Vector3(off * 0.4, high * 0.45, 0.10), Vector3(off * 0.7, high * 0.86, -0.06), Vector3(off, high, -far * 0.42), Vector3(off * 1.1, high - sag * 0.35, -far * 0.8), Vector3(off * 1.3, high - sag, -far)], [22, 10, 5][d])
	var radii := _taper(0.036, 0.013, path.size(), 0.8)
	for i in range(2, radii.size() - 1):
		radii[i] *= 1.0 + 0.35 * maxf(0.0, sin(i * 2.4 + off * 9.0) - 0.72) / 0.28
	s.stem(path, radii, [8, 5, 3][d], Color(0.44, 0.375, 0.285), STEM, 0.25)
	if d == 0:      # where its twigs were cut off
		for i in 4:
			var k := 4 + i * 3
			var out := Vector3(rng.randf_range(-1, 1), 0.6, rng.randf_range(-1, 1)).normalized()
			s.stem(PackedVector3Array([path[k], path[k] + out * 0.055, path[k] + out * 0.075]), PackedFloat32Array([0.015, 0.012, 0.0105]), 5, Color(0.47, 0.41, 0.32), STEM, 0.25)
	# a prop, a crutch under its elbow
	if rng.randf() < 0.6:
		var k := int(path.size() * 0.60)
		var up := path[k] + Vector3(0, -radii[k], 0)
		s.stem(_curve([Vector3(up.x + 0.14, -0.1, up.z - 0.18), Vector3(up.x + 0.05, up.y * 0.5, up.z - 0.03), up], [6, 3, 1][d]), _taper(0.022, 0.015, ([10, 5, 2][d])), [6, 4, 3][d], Color(0.42, 0.36, 0.28), STEM, 0.2)
	# the corm it all comes out of, half in the ground, and its vine climbing the pole
	var corm := 0.085 + rng.randf() * 0.03
	var cp := PackedVector3Array()
	var cr := PackedFloat32Array()
	for i in 9:
		var a := PI * (0.18 + 0.80 * i / 8.0)
		cp.push_back(Vector3(0.10 + 0.01 * sin(i * 1.3), corm * (0.35 - 0.95 * cos(a)), 0.05))
		cr.push_back(corm * 1.12 * sin(a) * (1.0 + 0.05 * (i % 2)))
	s.stem(cp, cr, [12, 7, 4][d], func(u: float, v: float) -> Color: return Color(0.50, 0.43, 0.36).lerp(Color(0.36, 0.28, 0.25), absf(sin(v * TAU * 3.0 + u * 2.0))), STEM, 0.0)
	var turns := rng.randf_range(4.0, 6.0)
	var vp := PackedVector3Array([Vector3(0.10, 0.11, 0.05)])
	var steps: int = [44, 18, 0][d]
	for i in steps:
		var u := lerpf(0.13, 1.0, float(i + 1) / steps)
		var fi := u * (path.size() - 1.001)
		var p := path[int(fi)].lerp(path[int(fi) + 1], fposmod(fi, 1.0))
		var t := (path[int(fi) + 1] - path[int(fi)]).normalized()
		var a := u * turns * TAU
		var side := t.cross(Vector3.RIGHT).normalized()
		vp.push_back(p + (side * cos(a) + t.cross(side) * sin(a)) * (lerpf(0.036, 0.013, u) + 0.011) * (1.0 + 0.8 * maxf(0.0, sin(u * 21.0))))
	if steps:
		s.stem(vp, _taper(0.013, 0.005, vp.size()), [5, 3, 3][d], Color(0.40, 0.37, 0.24), STEM, 0.25)
		for i in ([15, 9][d] as int):
			var k := 6 + int(pow(rng.randf(), 0.8) * (steps - 8))
			if d == 1:
				k = 3 + i * (steps - 5) / 9
			var a := rng.randf() * TAU
			var way := Vector3(cos(a), rng.randf_range(-0.1, 0.5), sin(a)).normalized()
			var tone := Color(0.47, 0.51, 0.40, 0.8).lerp(Color(0.62, 0.52, 0.34, 0.8), pow(rng.randf(), 2.0))
			s.stem(PackedVector3Array([vp[k], vp[k] + way * 0.05, vp[k] + way * 0.10 + Vector3(0, 0.01, 0)]), PackedFloat32Array([0.005, 0.004, 0.003]), 3, tone, STEM, 0.5)
			_leaf(s, rng, vp[k] + way * 0.095 + Vector3(0, 0.01, 0), way, rng.randf_range(0.15, 0.27), rng.randf_range(0.5, 1.5), d, tone, 0.6)
	# the lanterns, fattest in the middle of the bough
	var n := rng.randi_range(4, 6)
	for i in n:
		var u := lerpf(0.50, 1.0, (i + rng.randf_range(-0.2, 0.2) + 0.25) / (n - 0.6))
		u = minf(u, 1.0)
		var fi := u * (path.size() - 1.001)
		var p := path[int(fi)].lerp(path[int(fi) + 1], fposmod(fi, 1.0))
		var size := rng.randf_range(0.075, 0.135) * (1.0 - 0.25 * absf(u - 0.75) * 4.0 * 0.5)
		var drop := rng.randf_range(0.06, 0.34)
		var sway := Vector3(rng.randf_range(-0.09, 0.09), 0, rng.randf_range(-0.05, 0.05))
		var top := p + Vector3(0, -drop, 0) + sway
		if d < 2:
			s.stem(_curve([p, p + Vector3(0, -drop * 0.3, 0) + sway * 0.9, top + Vector3(0, 0.03, 0)], [5, 2][d]), _taper(0.0065, 0.005, ([6, 3][d])), [4, 3][d], Color(0.40, 0.36, 0.23), STEM, 0.4)
		pod(s, rng, top, size, d, clampf(rng.randf_range(0.25, 1.25), 0.0, 1.0), 0.45, rng.randf_range(0.5, 1.0) if rng.randf() < 0.2 else 0.0)
	if d == 2:
		return
	for i in maxi(0, rng.randi_range(-1, 2)):      # what fell and was left lying
		var was := s.v.size()
		pod(s, rng, Vector3.ZERO, rng.randf_range(0.07, 0.11), d, 1.0, 0.0, rng.randf_range(0.93, 1.0))
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(1.35, 1.7)) * Basis.from_scale(Vector3(1.0, 0.8, 0.62))
		var at := Vector3(rng.randfn(0.0, 0.22), 0.05, -far * rng.randf_range(0.55, 1.0))
		for k in range(was, s.v.size()):
			s.v[k] = b * s.v[k] + at
			s.n[k] = (b.inverse().transposed() * s.n[k]).normalized()


## ---- earleaf ----

## An ear on a short stalk, its hollow toward -z before `turn`. tall = metres.
static func _ear(s: Sheaf, rng: RandomNumberGenerator, foot: Vector3, basis: Basis, tall: float, d: int, left: bool, curl: float, dry := 0.0) -> void:
	var na: int = [58, 26, 12][d]
	var nr: int = [14, 7, 3][d]
	var wide := rng.randf_range(0.66, 0.84)
	var deep := rng.randf_range(0.20, 0.30)
	var tip := maxf(0.0, rng.randf_range(-0.12, 0.10))      # some are a little pointed
	var wob := rng.randf() * TAU
	var mid := 0.56
	var nibble := [rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU]
	var eaten := [rng.randf_range(0.0, 0.16), rng.randf_range(0.0, 0.08), rng.randf_range(0.0, 0.05)]
	var fold_at := func(a: float, f: float) -> float:      # the second fold, inside the rim: it forks at the top
		var ca := cos(a)
		var mask := smoothstep(-0.62, 0.05, cos(a - 0.9))
		var one := exp(-pow((f - 0.60 + 0.10 * ca) / 0.095, 2.0))
		var two := exp(-pow((f - 0.42) / 0.07, 2.0)) * smoothstep(0.35, 0.95, cos(a + 0.35))
		return mask * maxf(one, two * 0.8)
	var flap_at := func(a: float, f: float) -> float:      # and the little flap over the way in
		return exp(-pow((f - 0.60) / 0.17, 2.0)) * exp(-pow(wrapf(a - PI * 1.45, -PI, PI) / 0.52, 2.0))
	var pts := PackedVector3Array()
	var flats := PackedVector2Array()
	# (u from the hollow out to the rim, v round it)
	for i in nr + 1:
		var q := float(i) / nr
		for j in na + 1:
			var a := TAU * (j % na) / na      # 0 = the top, turning to the back edge of the ear
			var ca := cos(a)
			var sa := sin(a)
			# the outline: broad above, drawn in to a lobe below, its front edge flatter than its back
			var up := 0.42 + tip * pow(maxf(ca, 0.0), 8.0) if ca > 0.0 else 0.50
			var half := wide * (0.5 if sa > 0.0 else 0.38)
			var squeeze := (1.0 + 0.16 * sin(PI * clampf(ca * 1.2, 0.0, 1.0))) * (1.0 - 0.50 * smoothstep(0.0, 0.62, -ca) + 0.14 * smoothstep(0.62, 0.9, -ca)) * (1.0 - (0.17 if sa > 0.0 else 0.24) * exp(-pow((ca + 0.52) / 0.17, 2.0)))
			var rim := Vector2(sa * half * squeeze, ca * up)
			rim *= 1.0 + 0.03 * sin(a * 3.0 + wob) + 0.018 * sin(a * 7.0 - wob)
			for m in 3:
				rim *= 1.0 - eaten[m] * (1.0 if d == 0 else 0.35) * exp(-pow(wrapf(a - nibble[m], -PI, PI) / (0.20 + 0.05 * m), 2.0))
			var flat_ := minf(q / 0.84, 1.0)
			var p := Vector3(rim.x * flat_ * 0.93, rim.y * flat_ * 0.95, 0.0)
			# the hollow sinks away from the Wall, deepest low down by the front edge
			p.z = deep * 0.62 * (1.0 - pow(flat_, 2.2)) + 0.13 * exp(-pow(flat_ / 0.15, 2.0))
			p += Vector3(-0.13, -0.20, 0.0) * (1.0 - flat_)
			p.z -= 0.06 * exp(-pow((flat_ - 0.72) / 0.18, 2.0)) * smoothstep(0.72, 0.97, -ca)      # the lobe below is thick
			p.z -= 0.17 * float(fold_at.call(a, flat_)) + 0.17 * float(flap_at.call(a, flat_))
			p.z += 0.07 * smoothstep(-0.5, 0.2, cos(a - 0.9)) * exp(-pow((flat_ - 0.87) / 0.08, 2.0))
			p.x += 0.07 * float(flap_at.call(a, flat_))
			if q > 0.84:      # the rim rolls forward and in
				var t := (q - 0.84) / 0.16 * lerpf(1.2, 3.7, smoothstep(-0.85, 0.2, ca)) * curl
				var rr := 0.044 * (0.55 + 0.45 * smoothstep(-0.9, 0.3, ca)) * (1.0 + 0.25 * sin(a * 2.0 + wob))
				var out := Vector3(rim.x / maxf(half, 0.01), rim.y / 0.5, 0.0).normalized()
				p += out * rr * sin(t) + Vector3(0, 0, -rr * (1.0 - cos(t)))
			# it stands a little slack
			p.y += mid + 0.10
			p.z += (0.16 + 0.9 * dry) * p.y * p.y + 0.02 * sin(p.y * 7.0 + wob) + (0.012 + 0.05 * dry) * sin(a * 9.0 + wob) * q * q
			p.y -= 0.45 * dry * p.y * p.y
			if left:
				p.x = -p.x
			flats.push_back(Vector2(0.5 + p.x / wide * (-1.0 if left else 1.0), p.y))
			pts.push_back(foot + basis * (p * tall))
	var flush := Color(0.63, 0.575, 0.42).lerp(Color(0.56, 0.475, 0.43), rng.randf())
	var heart := Color(0.25, 0.20, 0.15)
	var out_ := Color(0.58, 0.51, 0.53)
	s.patch(pts, nr, na, true, func(u: float, v: float) -> Color:
		var f := minf(u / 0.84, 1.0)
		var a := v * TAU
		var rise := maxf(fold_at.call(a, f), flap_at.call(a, f))
		var k := heart.lerp(flush, smoothstep(0.03, 0.17, u))
		k = k.lerp(flush * 0.62, 0.8 * exp(-pow((f - 0.83) / 0.09, 2.0)) * smoothstep(-0.6, 0.1, cos(a - 0.9)))      # the gutter under the rim
		k = k.lerp(Color(0.80, 0.745, 0.57), rise * 0.62)
		k = k.lerp(out_, smoothstep(0.84, 0.97, u) * 0.8).lerp(Color(0.40, 0.29, 0.18), dry * 0.75)
		k.a = u      # (how far out: its picture lies flat on it)
		return k, EAR, 0.7, not left, Rect2(0, 0, 1, 1), flats)


static func _earleaf(s: Sheaf, rng: RandomNumberGenerator, d: int) -> void:
	# bare necks out of one root, each holding one ear up to the Wall: the tall ones behind, so that none stands in another's way
	var n := rng.randi_range(4, 6)
	for i in n:
		var u := float(i) / (n - 1)
		var side := (i % 2) * 2.0 - 1.0
		var high := lerpf(rng.randf_range(0.62, 0.88), rng.randf_range(0.10, 0.20), u)
		var foot := Vector3(side * 0.03 * u, 0.0, 0.03 - 0.05 * u)
		var head := Vector3(side * (0.03 + 0.25 * sin(u * 2.4)) + rng.randfn(0, 0.03), high, 0.10 - 0.24 * u + rng.randfn(0, 0.02))
		var dry := rng.randf_range(0.35, 1.0) if rng.randf() < 0.06 else 0.0
		high -= 0.12 * dry
		var tall := rng.randf_range(0.30, 0.46) * (1.0 - 0.22 * u) * (1.0 - 0.25 * dry)
		# it goes out, then up, and hands the ear over from behind like a hand on a shoulder
		var yaw := -head.x * 1.3 + rng.randf_range(-0.22, 0.22)
		var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, rng.randf_range(-0.02, 0.24)) * Basis(Vector3.BACK, -head.x * 1.1 + rng.randf_range(-0.12, 0.12))
		var path := _curve([foot, foot + Vector3(side * 0.05 + head.x * 0.5, high * 0.35, head.z * 0.9), head + b * (Vector3(0, 0.02, 0.13) * tall) + Vector3(0, -0.03, 0), head + b * (Vector3(0, 0.20, 0.075) * tall), head + b * (Vector3(0.03 * side, 0.30, 0.150) * tall), head + b * (Vector3(0.07 * side, 0.40, 0.255) * tall)], [22, 10, 5][d] as int)
		var radii := PackedFloat32Array()
		for k in path.size():
			var t := float(k) / (path.size() - 1)
			radii.push_back(lerpf(0.017, 0.0095, t) * (1.0 - 0.86 * smoothstep(0.58, 1.0, t)) * (1.0 + 0.9 * exp(-pow(t / 0.10, 2.0)) + 0.5 * exp(-pow((t - 0.62) / 0.09, 2.0)) + (0.07 * sin(k * 1.9) if d == 0 else 0.0)))
		s.stem(path, radii, [9, 5, 3][d], Color(0.50, 0.30, 0.29).lerp(Color(0.42, 0.36, 0.26), rng.randf() * 0.7), EAR, 0.6)
		_ear(s, rng, head, b, tall, d, side < 0.0, rng.randf_range(0.8, 1.1), dry)
	# the plain leaves it all sits in, flat on the ground
	for i in ([6, 4, 3][d] as int):
		var a := i * 2.399 + rng.randf() * 0.6
		var way := Vector3(cos(a), 0.30, sin(a)).normalized()
		_leaf(s, rng, Vector3(cos(a) * 0.05, 0.02, sin(a) * 0.05), way, rng.randf_range(0.24, 0.40), rng.randf_range(0.5, 0.9), d, Color(0.45, 0.48, 0.34, 0.6).lerp(Color(0.56, 0.47, 0.30, 0.6), pow(rng.randf(), 2.0)), 0.3)
	if d == 0:      # two that have not opened yet, rolled up
		for i in 2:
			var a := rng.randf() * TAU
			var p := Vector3(cos(a) * 0.05, 0, sin(a) * 0.05)
			var e := p * 2.0 + Vector3(0, rng.randf_range(0.14, 0.24), 0)
			s.stem(_curve([p, p.lerp(e, 0.5) + Vector3(0.01, 0, 0), e, e + Vector3(0, 0.02, -0.03)], 9), PackedFloat32Array([0.008, 0.013, 0.019, 0.023, 0.024, 0.021, 0.016, 0.011, 0.006, 0.001]), 7, Color(0.62, 0.52, 0.46), EAR, 0.6)


## ---- bonegrain ----

static func _stalk(s: Sheaf, rng: RandomNumberGenerator, foot: Vector3, out: Vector3, high: float, d: int) -> void:
	var joints := rng.randi_range(11, 14)
	var side := Vector3.UP.cross(out).normalized()
	var bow := rng.randf_range(0.10, 0.26)
	var head := rng.randf_range(0.085, 0.125)      # how wide the head curls
	var turn := rng.randf_range(4.3, 5.6)
	var sway := rng.randf_range(-0.05, 0.05)
	var body := func(u: float) -> Vector3:      # u 0..1 the stalk, 1..2 the curl
		var w := minf(u, 1.0)
		var p := foot + Vector3(0, w * high, 0) + out * (bow * w * w + 0.02 * sin(w * 7.0 + sway * 60.0)) + side * sway * sin(w * 4.0)
		if u > 1.0:
			var k := u - 1.0
			var a := k * turn
			var r := head * (1.0 - 0.60 * k)
			var start := out * (bow * 2.0 / high) * 0.0 + Vector3.UP
			p += out * (head - r * cos(a)) + start * (r * sin(a)) + side * k * 0.05 * signf(sway + 0.001)
		return p
	var per: int = [4, 2, 1][d]
	var nb: int = joints * per if d < 2 else 5
	var nh: int = [18, 7, 4][d]
	var path := PackedVector3Array()
	var radii := PackedFloat32Array()
	var thick := rng.randf_range(0.0115, 0.0145)
	for i in nb + nh + 1:
		var u := float(i) / nb if i <= nb else 1.0 + float(i - nb) / nh
		path.push_back(body.call(u))
		var r := thick * (1.0 - 0.42 * minf(u, 1.0))
		if d == 2:
			r *= 1.25
		elif i <= nb:
			r *= 0.70 + 0.85 * pow(absf(cos(PI * float(i) / per)), 4.0)
		else:
			r = thick * 0.66 * (1.0 - 0.75 * (u - 1.0)) * (1.0 + 0.25 * (i % 2))
		radii.push_back(r)
	var pale := Color(0.80, 0.755, 0.64).lerp(Color(0.72, 0.66, 0.53), rng.randf())
	var low := Color(0.50, 0.44, 0.31)
	var part := float(nb) / (nb + nh)
	s.stem(path, radii, [6, 3, 3][d], func(u: float, _v: float) -> Color:
		var w := u / part
		var k := low.lerp(pale, smoothstep(0.05, 0.55, w))
		var at_joint := absf(cos(PI * w * joints)) if w < 1.0 else 0.0
		k = k.lerp(Color(0.46, 0.30, 0.20), 0.55 * pow(at_joint, 10.0))
		k.a = 0.15
		return k, BONE, 1.0)
	# the two spurs on every joint, like the wings of a backbone
	if d < 2:
		for j in range(1, joints):
			var u := float(j) / joints
			var p: Vector3 = body.call(u)
			var twist := j * 0.16 + sway * 30.0
			var wing := side.rotated(Vector3.UP, twist)
			for k: float in [-1.0, 1.0]:
				var long := thick * lerpf(3.6, 2.2, u) * rng.randf_range(0.75, 1.2)
				var w := wing * k
				if d == 0:
					s.stem(PackedVector3Array([p + w * thick * 0.4, p + w * long * 0.6 + Vector3(0, long * 0.16, 0), p + w * long + Vector3(0, long * 0.62, 0)]), PackedFloat32Array([thick * 0.62, thick * 0.36, 0.0006]), 3, pale.lerp(low, 0.35 * (1.0 - u)), BONE, 1.0)
				elif j % 3 == 0:
					s.stem(PackedVector3Array([p + w * thick * 0.4, p + w * long * 1.1 + Vector3(0, long * 0.4, 0)]), PackedFloat32Array([thick * 0.6, 0.001]), 3, pale.lerp(low, 0.35), BONE, 1.0)
	# the head: kernels in two rows along the outer edge, biggest in the middle, a hair on each
	var kn: int = [15, 7, 0][d]
	for j in kn:
		var k := (j + 0.5) / kn
		var u := 1.0 + k * 0.97
		var p: Vector3 = body.call(u)
		var t := ((body.call(u + 0.02) as Vector3) - p).normalized()
		var away := t.cross(side).normalized()
		if away.dot(p - (foot + Vector3(0, high, 0) + out * (bow + head))) < 0.0:
			away = -away
		var big := 0.030 * sin(PI * (0.20 + 0.70 * k)) * rng.randf_range(0.85, 1.12)
		for r: float in ([-1.0, 1.0] if d == 0 else [0.0]):
			var way := (away + side * r * 0.62 - t * 0.35).normalized()
			if rng.randf() < 0.06:
				continue      # one that fell out
			var tone := Color(0.86, 0.80, 0.66).lerp(Color(0.70, 0.52, 0.36), pow(rng.randf(), 2.0) * 0.8)
			if d == 0:
				s.stem(PackedVector3Array([p + way * 0.003, p + way * big * 0.35, p + way * big * 0.8, p + way * big * 1.15 + t * big * 0.10, p + way * big * 1.32 + t * big * 0.16]), PackedFloat32Array([big * 0.16, big * 0.34, big * 0.40, big * 0.23, 0.0006]), 4, tone, BONE, 1.0)
				var tip := p + way * big * 1.3 + t * big * 0.16
				var hair := rng.randf_range(0.05, 0.11)
				s.stem(PackedVector3Array([tip, tip + way * hair * 0.45 + Vector3(0, -hair * 0.10, 0), tip + way * hair * 0.78 + Vector3(0, -hair * 0.30, 0)]), PackedFloat32Array([0.0013, 0.0009, 0.0004]), 3, Color(0.52, 0.34, 0.22), STEM, 1.0)
			else:
				s.stem(PackedVector3Array([p, p + way * big * 0.7, p + way * big * 1.5]), PackedFloat32Array([big * 0.3, big * 0.5, 0.001]), 3, tone, BONE, 1.0)
	if d == 2:      # from far off the head is one pale curl
		var hp := PackedVector3Array()
		for i in 5:
			hp.push_back(body.call(1.0 + i * 0.22))
		s.stem(hp, PackedFloat32Array([0.006, 0.024, 0.028, 0.022, 0.006]), 4, Color(0.80, 0.73, 0.58), BONE, 1.0)


static func _bonegrain(s: Sheaf, rng: RandomNumberGenerator, d: int) -> void:
	var n := rng.randi_range(4, 6)
	for i in n:
		var a := i * 2.399 + rng.randf() * 0.8
		var out := Vector3(cos(a), 0, sin(a))
		_stalk(s, rng, out * rng.randf_range(0.03, 0.09) + Vector3(0, -0.04, 0), (out + Vector3(0.5, 0, -0.5)).normalized(), rng.randf_range(0.85, 1.30), d)
	# a few dry straps at the foot
	for i in ([8, 4, 2][d] as int):
		var a := rng.randf() * TAU
		var way := Vector3(cos(a), 0, sin(a))
		var long := rng.randf_range(0.28, 0.55)
		var side := way.cross(Vector3.UP)
		var nu: int = [8, 4, 2][d]
		var spin := rng.randf_range(-1.6, 1.6)
		var pts := PackedVector3Array()
		for k in nu + 1:
			var u := float(k) / nu
			var w := 0.011 * sin(PI * (0.14 + 0.84 * u))
			var p := way * (0.02 + long * 0.62 * pow(u, 1.25)) + Vector3.UP * long * (sin(u * 2.45) * 0.80)
			var sd := side.rotated(way, spin * u)
			for j in 3:
				pts.push_back(p + sd * w * (j - 1) * 2.0 + Vector3(0, 0.005 * absf(j - 1), 0))
		s.patch(pts, nu, 2, false, Color(0.56, 0.49, 0.31, 0.6).lerp(Color(0.44, 0.42, 0.28, 0.6), rng.randf()), LEAF, 0.9)


## ---- a field ----
## plot: {crop, at: Vector2, yaw: degrees, half: Vector2, row: between rows, step: along a row, seed, skip: share of bare places}

static func _spots(plot: Dictionary, ground: Callable) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = plot.seed
	var out := []
	var half: Vector2 = plot.half
	var turn := deg_to_rad(plot.yaw)
	var rows := int(half.y * 2.0 / plot.row)
	for r in rows:
		var v: float = (r + 0.5) * plot.row - rows * plot.row * 0.5
		var u: float = -half.x + plot.step * 0.5
		while u < half.x - plot.step * 0.4:
			var p := Vector2(u + rng.randf_range(-0.22, 0.22) * plot.step, v + row_bend(plot, u) + rng.randf_range(-0.10, 0.10) * plot.row).rotated(-turn) + (plot.at as Vector2)
			var bare: bool = rng.randf() < plot.skip or sin(u * 0.9 + plot.seed) * sin(v * 1.1 + plot.seed * 0.7) > 0.93
			var size := rng.randf_range(0.66, 1.18) if plot.crop == "earleaf" else rng.randf_range(0.80, 1.14)
			var spin := rng.randf()
			var which := rng.randi() % GROWTHS
			if not bare:
				out.append([Vector3(p.x, ground.call(p.x, p.y), p.y), size, spin, which, rng.randf(), rng.randf(), rng.randf()])
			u += plot.step
	return out


## The rows were not laid with a string.
static func row_bend(plot: Dictionary, u: float) -> float:
	return 0.16 * sin(u * 0.45 + plot.seed) + 0.07 * sin(u * 1.1 + plot.seed * 2.0)


## Tilled ground: ridges with the crop on them, worn down and ragged at the ends. Drawn into tm, on a worker.
static func bed(tm: TownMesh, ground: Callable, plot: Dictionary) -> void:
	var half: Vector2 = plot.half + Vector2(0.55, 0.45)
	var turn := deg_to_rad(plot.yaw)
	var nx := int(half.x * 2.0 / 0.22)
	var nz := int(half.y * 2.0 / 0.13)
	var rows := int(plot.half.y * 2.0 / plot.row)
	var tall: float = plot.get("ridge", 0.13)
	var noise := FastNoiseLite.new()
	noise.seed = plot.seed
	noise.frequency = 1.0
	var was: int = tm._surf("tilled").v.size()
	var rim := func(u: float, v: float) -> float:      # metres in from where it ends, and that wanders
		return minf(half.x - absf(u), half.y - absf(v)) + noise.get_noise_2d(u * 0.55, v * 0.55) * 0.35
	var pts := []
	var uvs := []
	for i in nx + 1:
		for j in nz + 1:
			var u := lerpf(-half.x, half.x, float(i) / nx)
			var v := lerpf(-half.y, half.y, float(j) / nz)
			var edge: float = rim.call(u, v)
			var k: float = (v - row_bend(plot, u)) / plot.row + rows * 0.5
			var inside := smoothstep(0.05, 0.95, edge)
			var h := tall * pow(0.5 - 0.5 * cos(TAU * k), 0.8) * (0.8 + 0.4 * noise.get_noise_2d(u * 0.8, k * 5.0))
			h += 0.055 * noise.get_noise_2d(u * 3.0, v * 3.0) + 0.045 * absf(noise.get_noise_2d(u * 7.0, v * 7.0))
			var p := Vector2(u, v).rotated(-turn) + (plot.at as Vector2)
			pts.append(Vector3(p.x, ground.call(p.x, p.y) + lerpf(-0.075, 0.03 + h, inside) + 0.05 * absf(noise.get_noise_2d(u * 5.0, v * 5.0)) * (1.0 - inside), p.y))
			uvs.append(Vector2(u + 40.0, v + 40.0))
	for i in nx:
		for j in nz:
			var a := i * (nz + 1) + j
			var b := a + nz + 1
			var q := [a, b, b + 1, a + 1]
			var nn := []
			for m: int in q:
				var ii := m / (nz + 1)
				var jj := m % (nz + 1)
				var dx: Vector3 = pts[mini(ii + 1, nx) * (nz + 1) + jj] - pts[maxi(ii - 1, 0) * (nz + 1) + jj]
				var dz: Vector3 = pts[ii * (nz + 1) + mini(jj + 1, nz)] - pts[ii * (nz + 1) + maxi(jj - 1, 0)]
				nn.append(dz.cross(dx).normalized())
			tm.tri(pts[a], pts[b], pts[b + 1], "tilled", [uvs[a], uvs[b], uvs[b + 1]], [nn[0], nn[1], nn[2]])
			tm.tri(pts[a], pts[b + 1], pts[a + 1], "tilled", [uvs[a], uvs[b + 1], uvs[a + 1]], [nn[0], nn[2], nn[3]])
	# clods the harrow threw out, and the grass that is already coming back in
	var rng := RandomNumberGenerator.new()
	rng.seed = plot.seed * 31
	for k in int((half.x + half.y) * 11.0):
		var long := rng.randf() < half.x / (half.x + half.y)
		var s := 1.0 if rng.randf() < 0.5 else -1.0
		var on := Vector2(rng.randf_range(-half.x, half.x), s * (half.y - 0.4)) if long else Vector2(s * (half.x - 0.4), rng.randf_range(-half.y, half.y))
		on += Vector2(rng.randfn(0, 0.30), rng.randfn(0, 0.30))
		var p := on.rotated(-turn) + (plot.at as Vector2)
		if rng.randf() < 0.20:
			tm.herb(["tussock", "meadow", "tussock", "daisy"][rng.randi() % 4], Vector3(p.x, ground.call(p.x, p.y) - 0.04, p.y), rng.randf_range(0.3, 0.75), rng.randf() * TAU, load("res://scripts/outpost/reach/places/steading.gd").OAT)
			continue
		var big := rng.randf_range(0.05, 0.13) * (1.5 if rng.randf() < 0.12 else 1.0)
		load("res://scripts/outpost/reach/places/steading.gd")._stone(tm, Vector3(p.x, ground.call(p.x, p.y) + big * 0.12, p.y), Vector3(big * 1.3, big * 0.8, big), Vector3(rng.randf() * 40.0, rng.randf() * 360.0, rng.randf() * 40.0), 2, "tilled")
	# out here it is the same trodden earth as round it (the shader goes by the red)
	var sf: Dictionary = tm._surf("tilled")
	var tint: PackedColorArray = sf.get("c", PackedColorArray())
	tint.resize(was)
	var all: PackedVector3Array = sf.v
	for i in range(was, all.size()):
		var w: Vector3 = tm.xf.affine_inverse() * all[i]
		var q := (Vector2(w.x, w.z) - (plot.at as Vector2)).rotated(turn)
		tint.append(Color(smoothstep(0.25, 1.15, float(rim.call(q.x, q.y)) + 0.25 * noise.get_noise_2d(q.x * 3.0, q.y * 3.0)), 1, 1))
	sf["c"] = tint


## Sets the crop out. The growths should be drawn already (growths(kind), on a worker).
static func plant(root: Node3D, ground: Callable, plot: Dictionary) -> void:
	var kind: String = plot.crop
	var made := growths(kind)
	var cells := {}
	var side: float = SQUARE[kind]
	for s: Array in _spots(plot, ground):
		var key := Vector2i(floori(s[0].x / side), floori(s[0].z / side))
		cells.get_or_add(key, []).append(s)
	var see: Array = REACHES[kind]
	for key: Vector2i in cells:
		var mid := Vector3.ZERO
		for s: Array in cells[key]:
			mid += s[0]
		mid /= cells[key].size()
		var use := [absi(hash(key)) % GROWTHS, absi(hash(key) / 7) % GROWTHS, absi(hash(key) / 49) % GROWTHS]
		var by := {}
		for s: Array in cells[key]:
			by.get_or_add(use[s[3] % 3], []).append(s)
		for g: int in by:
			for d in 3:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.use_colors = true
				mm.use_custom_data = true
				mm.mesh = made[g][d]
				mm.instance_count = by[g].size()
				for i in by[g].size():
					var s: Array = by[g][i]
					# bonegrain stands as it likes; gourds bow and ears listen to the Wall
					var yaw: float = s[2] * TAU if kind == "bonegrain" else (s[2] - 0.5) * (0.7 if kind == "wickgourd" else 0.5)
					var lean := Basis(Vector3(s[4] - 0.5, 0, s[5] - 0.5).normalized(), 0.06 * s[6])
					mm.set_instance_transform(i, Transform3D(lean * Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * s[1]), s[0] - mid + Vector3(0, plot.get("ridge", 0.13) * 0.72, 0)))
					mm.set_instance_color(i, Color.WHITE)
					mm.set_instance_custom_data(i, Color(s[4], s[5], s[6], 0.45 + 0.75 * s[2]))
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.position = mid
				mmi.visibility_range_begin = 0.0 if d == 0 else see[d - 1]
				mmi.visibility_range_end = see[d]
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				root.add_child(mmi)
				if d == (1 if kind == "wickgourd" else 2):      # a plainer plant throws the shade for all three
					var shade := mmi.duplicate() as MultiMeshInstance3D
					shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
					shade.visibility_range_begin = 0.0
					shade.visibility_range_end = see[1]
					root.add_child(shade)


## ---- cut and brought in ----

static var _dry := {}

static func _dried(key: String, draw: Callable) -> ArrayMesh:
	if not _dry.has(key):
		var mat := material("bonegrain" if key.begins_with("sheaf") else "wickgourd")
		mat.set_shader_parameter("hung", 1.0)
		mat.set_shader_parameter("supple", 0.0)
		var s := Sheaf.new()
		draw.call(s)
		for i in s.uv2.size():      # no wind in here
			s.uv2[i].y = 0.0
		_dry[key] = s.mesh(mat)
	return _dry[key]


## Everything that hangs to dry, drawn ahead. Safe from a worker.
static func warm() -> void:
	_lock.lock()
	for g in 3:
		_dried("sheaf%d" % g, _sheaf.bind(g))
		_dried("string%d" % g, _string.bind(g))
	_lock.unlock()


static func _sheaf(s: Sheaf, g: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 400 + g
	for i in 19:
		var a := i * 2.399
		var out := Vector3(cos(a), 0, sin(a))
		var was := s.v.size()
		_stalk(s, rng, out * 0.014 * sqrt(i), out, rng.randf_range(0.74, 1.02), 1)
		for k in range(was, s.v.size()):      # drawn in where the band is
			var y := s.v[k].y
			var q := lerpf(1.0, 0.55, exp(-pow((y - 0.30) / 0.16, 2.0))) * lerpf(1.0, 0.56, smoothstep(0.3, 1.0, y))
			s.v[k] *= Vector3(q, 1, q)
	for t in 3:      # straw, twisted round it
		var ring := PackedVector3Array()
		for k in 13:
			var a := TAU * k / 12.0
			ring.push_back(Vector3(cos(a) * 0.050, 0.285 + t * 0.016 + 0.006 * sin(a * 2.0 + t), sin(a) * 0.050))
		s.stem(ring, _taper(0.008, 0.008, 13), 5, Color(0.62, 0.52, 0.33), STEM, 0.0)


static func _string(s: Sheaf, g: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + g
	var x := -1.15
	while x < 1.15:
		var drop := rng.randf_range(0.10, 0.42)
		var top := Vector3(x + rng.randfn(0, 0.02), -drop, rng.randfn(0, 0.03))
		s.stem(PackedVector3Array([Vector3(x, 0.03, 0), Vector3(x, -0.03, 0.012), top + Vector3(0, 0.03, 0)]), PackedFloat32Array([0.005, 0.005, 0.005]), 4, Color(0.50, 0.42, 0.28), STEM, 0.0)
		pod(s, rng, top, rng.randf_range(0.075, 0.125), 0, rng.randf_range(0.7, 1.0), 0.0, 0.0)
		if rng.randf() < 0.5:
			_leaf(s, rng, top + Vector3(0, 0.05, 0), Vector3(rng.randf_range(-1, 1), 0.1, rng.randf_range(-1, 1)).normalized(), 0.17, 1.4, 1, Color(0.56, 0.47, 0.31, 0.6), 0.0)
		x += rng.randf_range(0.21, 0.34)


## Sheaves of bonegrain, one for each place: +Y from the cut ends to the heads.
static func sheaves(root: Node3D, at: Array, seed_value: int) -> void:
	for g in 3:
		var mesh := _dried("sheaf%d" % g, _sheaf.bind(g))
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		mm.mesh = mesh
		var mine := range(g, at.size(), 3)
		mm.instance_count = mine.size()
		for i in mine.size():
			mm.set_instance_transform(i, at[mine[i]])
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(fposmod(i * 0.37 + g * 0.2 + seed_value * 0.1, 1.0), fposmod(i * 0.61, 1.0), 0.8, 0.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.visibility_range_end = 70.0
		root.add_child(mmi)


## Ripe wickgourds on a cord along a pole, and a few leaves that came with them.
static func garland(root: Node3D, a: Vector3, b: Vector3, seed_value: int) -> void:
	var mesh := _dried("string%d" % (seed_value % 3), _string.bind(seed_value % 3))
	var mm := MultiMesh.new()      # (for its light: INSTANCE_CUSTOM)
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, Transform3D(Basis(Vector3.UP, -atan2(b.z - a.z, b.x - a.x)), (a + b) * 0.5))
	mm.set_instance_color(0, Color.WHITE)
	mm.set_instance_custom_data(0, Color(fposmod(seed_value * 0.37, 1.0), 0.6, 0.5, 0.8))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = 90.0
	root.add_child(mmi)
