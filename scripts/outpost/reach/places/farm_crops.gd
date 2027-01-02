extends RefCounted
## What the east side of the outpost grows, between the old ships and the wind. Nobody has eaten any of it elsewhere:
##   liftgourd  seamed bladders full of light air; they would be gone by noon if each were not pegged down by a rope
##   sailleaf   one leaf as tall as a man on a mast and a yard, sheeted home like a sail (masts: FarmThings.masts)
##   pennon     a stout reed that flies one flag over the other, like a signal hoist; the flags are what is eaten, steamed
##   keelroot   a ribbed root that breaks the soil like a small upturned boat, its ribs for leaves
## FarmCrops.meshes("pennon") -> [[near, far], ...], a few plants of each kind, for FarmThings.plant().
## Foot at the origin, +Y up, the row runs along Z. Vertex layout: art/shaders/farm_crops.gdshader.

const Herbs := preload("res://scripts/plants/herbs.gd")
const FarVersions := preload("res://scripts/essentials/far_versions.gd")
const SHADER := preload("res://art/shaders/farm_crops.gdshader")
const VARIANTS := {"liftgourd": 4, "sailleaf": 7, "pennon": 3, "keelroot": 4,
	"gourd": 4, "cutleaf": 4, "sheaf": 3, "keel": 4, "butt_reed": 3, "butt_hole": 3, "butt_peg": 3, "wild_tuft": 2, "shingle": 2, "wisp": 3, "clod": 3}      # picked: a gourd on its rope's end, a leaf to hang by its head, a bound sheaf, a root without its leaves
const DYES := {      ## the instance's own colour, from .. to
	"liftgourd": [Color(0.80, 0.93, 0.86), Color(0.90, 0.60, 0.66)], "sailleaf": [Color(0.62, 0.80, 0.66), Color(0.86, 0.62, 0.50)],
	"pennon": [Color(0.63, 0.66, 0.77), Color(0.93, 0.56, 0.53)], "keelroot": [Color(0.80, 0.74, 0.70), Color(0.74, 0.78, 0.74)],
	"wild_tuft": [Color.WHITE, Color.WHITE], "shingle": [Color(0.66, 0.66, 0.67), Color(0.90, 0.84, 0.76)], "clod": [Color(0.78, 0.76, 0.74), Color(1.0, 0.94, 0.86)], "wisp": [Color(0.72, 0.62, 0.60), Color(1.0, 0.94, 0.82)]}
const LOOK := {
	"liftgourd": {"mottle": 0.26, "veins": 0.55, "translucency": 0.7, "translucency_color": Color(0.86, 0.90, 0.66), "supple": 0.25},
	"sailleaf": {"mottle": 0.35, "veins": 0.8, "translucency": 1.5, "translucency_color": Color(0.86, 0.96, 0.48), "supple": 0.12},
	"pennon": {"mottle": 0.34, "translucency": 0.22, "translucency_color": Color(0.95, 0.66, 0.60), "supple": 2.2, "sheer": 1.0},
	"keelroot": {"mottle": 0.6, "rough": 1.0, "veins": 0.8, "translucency": 0.35, "supple": 0.8}, "wild_tuft": {"mottle": 0.25, "translucency": 0.8, "translucency_color": Color(0.85, 0.90, 0.45), "supple": 1.2},
	"shingle": {"mottle": 0.7, "supple": 0.0}, "wisp": {"mottle": 0.4, "supple": 0.0}, "clod": {"mottle": 0.9, "rough": 0.35, "supple": 0.0}}

const FROM := {"butt_reed": "pennon", "butt_hole": "keelroot", "butt_peg": "liftgourd", "gourd": "liftgourd", "cutleaf": "sailleaf", "sheaf": "pennon", "keel": "keelroot"}

## What is left standing when a crop is cut: variants of a handful of butts, in its own colours.
static func stubs(kind: String) -> Array:
	return meshes({"pennon": "butt_reed", "keelroot": "butt_hole", "liftgourd": "butt_peg", "sailleaf": "butt_peg"}[kind])


static var _made := {}
static var _mats := {}


static func dyes(kind: String) -> Array:
	return DYES[FROM.get(kind, kind)]


static func material(kind: String) -> ShaderMaterial:
	kind = FROM.get(kind, kind)
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		for k: String in LOOK[kind]:
			m.set_shader_parameter(k, LOOK[kind][k])
		for e: Array in [["shadow_tint", Color(0.62, 0.58, 0.48)], ["shadow_fill", 0.78 if kind == "pennon" else 0.42], ["rim_strength", 0.0 if kind == "pennon" else 0.10], ["band_softness", 0.5 if kind == "pennon" else 0.25], ["cast_shadow_softness", 0.5 if kind == "pennon" else 0.3]]:      # out in the open (Reach.in_open)
			m.set_shader_parameter(e[0], e[1])
		preload("res://scripts/plants/plant_wake.gd").join(m)
		_mats[kind] = m
	return _mats[kind]


## Slow the first time (a tenth of a second): call it on a worker, the next call is free.
static func meshes(kind: String) -> Array:
	if not _made.has(kind):
		var out: Array = []
		for v: int in VARIANTS[kind]:
			var pair: Array = []
			for far: bool in [false, true]:
				var g := Crop.new()
				g.rng.seed = hash("%s %d" % [kind, v])
				g.far = far
				g.call(kind, v)
				pair.append(g.finish_crop())
			out.append(pair)
		_made[kind] = out
	return _made[kind]


class Crop extends "res://scripts/plants/herbs.gd".Grower:
	var far := false
	var uv2 := PackedVector2Array()
	var swing := 0.0          ## UV2.x of what is drawn next, or a func(p) in `swing_by`
	var swing_by := Callable()

	func finish_crop() -> ArrayMesh:
		while uv2.size() < v.size():
			uv2.append(Vector2.ZERO)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		a[Mesh.ARRAY_COLOR] = c
		a[Mesh.ARRAY_TEX_UV] = uv
		a[Mesh.ARRAY_TEX_UV2] = uv2
		var m := ArrayMesh.new()
		FarVersions.add_surface(m, a, not far, 0.3)
		return m

	func put(p: Vector3, nrm: Vector3, col: Color, along: float, loose: float, stream := 0.0) -> void:
		_settle()
		v.append(p)
		n.append(nrm)
		c.append(col)
		uv.append(Vector2(along, loose))
		uv2.append(Vector2(swing_by.call(p) if swing_by.is_valid() else swing, stream))

	## What the inherited leaf() and stem() have drawn since gets its swing too.
	func _settle() -> void:
		while uv2.size() < v.size():
			uv2.append(Vector2(swing_by.call(v[uv2.size()]) if swing_by.is_valid() else swing, 0.0))

	static func shade(col: Color, k: float) -> Color:
		return Color(col.r * k, col.g * k, col.b * k, col.a)

	## Any smooth skin: at.call(u, v) -> Vector3, tone.call(u, v) -> Color. Normals from the shape itself, `out` tells which side.
	func skin(nu: int, nv: int, at: Callable, tone: Callable, loose := 0.0, heart_ := Vector3.INF) -> void:
		var pts := []
		var cols := []
		for j in nv + 1:
			var row := PackedVector3Array()
			var tint := PackedColorArray()
			for i in nu + 1:
				row.append(at.call(float(i) / nu, float(j) / nv))
				tint.append(tone.call(float(i) / nu, float(j) / nv))
			pts.append(row)
			cols.append(tint)
		var nrm := []
		for j in nv + 1:
			var row := PackedVector3Array()
			for i in nu + 1:
				var q := 0.25
				var du: Vector3 = at.call((i + q) / nu, float(j) / nv) - at.call((i - q) / nu, float(j) / nv)
				var dv: Vector3 = at.call(float(i) / nu, minf((j + q) / nv, 1.0)) - at.call(float(i) / nu, maxf((j - q) / nv, 0.0))
				var face := du.cross(dv)
				var p: Vector3 = pts[j][i]
				var out := (p - heart_) if heart_ != Vector3.INF else Vector3.UP
				if face.length() < 1e-9:
					face = out
				row.append(face.normalized() * (1.0 if face.dot(out) >= 0.0 else -1.0))
			nrm.append(row)
		for j in nv:
			for i in nu:
				for e: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
					put(pts[e[1]][e[0]], nrm[e[1]][e[0]], cols[e[1]][e[0]], float(e[0]) / nu, loose * float(e[1]) / nv)

	## A rope or a thick stem, round.
	func cord(pts: Array, r0: float, r1: float, col: Color, sides := 5, lay := 0.0, quick := 1.0, foot := Color(0, 0, 0, -1), until := 5.0) -> void:      # foot: another colour where it starts
		var rings := []
		var long := 0.0
		for k in pts.size():
			var d: Vector3 = ((pts[mini(k + 1, pts.size() - 1)] as Vector3) - (pts[maxi(k - 1, 0)] as Vector3)).normalized()
			var x := d.cross(Vector3(0.31, 0.2, 0.93)).normalized()
			var y := d.cross(x)
			if k > 0:
				long += (pts[k] as Vector3).distance_to(pts[k - 1])
			var ring := []
			for i in sides:
				var a := TAU * i / sides + long * lay
				var o := x * cos(a) + y * sin(a)
				ring.append([(pts[k] as Vector3) + o * lerpf(r0, r1, pow(float(k) / (pts.size() - 1), quick)) * (1.0 + (0.22 if lay > 0.0 and i % 2 else 0.0)), o])
			rings.append(ring)
		for k in pts.size() - 1:
			var own := col if foot.a < 0.0 else foot.lerp(col, smoothstep(until * 0.2, until, float(k)))
			for i in sides:
				var i2 := (i + 1) % sides
				var dark := shade(own, 0.78 if lay > 0.0 and i % 2 else 1.0)
				for e: Array in [rings[k][i], rings[k + 1][i], rings[k + 1][i2], rings[k][i], rings[k + 1][i2], rings[k][i2]]:
					put(e[0], e[1], shade(dark, 0.84 + 0.24 * (e[1] as Vector3).y) if lay == 0.0 and not far else dark, 0.0, 0.0)

	# ------------------------------------------------------------ liftgourd

	## A peg, the crown of leaves it grows from, and one to three gourds straining at their ropes.
	func liftgourd(kind: int) -> void:
		heart = Vector3(0, 0.05, 0)
		for k in (7 if far else 17):      # the leaves at its foot: broad, lobed by hand of the wind, lying low
			var a := k * 2.4 + rng.randf() * 0.5
			var s := rng.randf_range(0.28, 0.58)
			if far:
				leaf(Vector3(cos(a), 0.02, sin(a)) * (0.07 if k < 9 else rng.randf_range(0.25, 0.62)), _out(a, rng.randf_range(0.25, 0.9)), Vector3.UP, s, s * 0.78, _green(0.15).lerp(Color(0.36, 0.38, 0.26, 0.0), 0.4), 0.32, 0.4)
			else:
				_pad(Vector3(cos(a), 0.0, sin(a)) * (0.10 if k < 9 else rng.randf_range(0.28, 0.62)), a + rng.randfn(0, 0.5), s * 0.62)
		if kind == 3:      # one that is not ripe yet: still on the ground, a light side and a heavy one
			_gourd(Vector3(0.16, 0.16, 0.12), 0.21, 0.15, 0.0, Basis(Vector3(0.6, 0, 0.8), 1.25))
			_gourd(Vector3(-0.20, 0.10, -0.10), 0.14, 0.4, 0.0, Basis(Vector3(-0.8, 0, 0.6), 1.45))
			return
		var n_up: int = [1, 2, 3][kind]
		for g in n_up:
			var a := rng.randf() * TAU
			var high: float = [rng.randf_range(1.75, 2.1), rng.randf_range(1.35, 2.3), rng.randf_range(1.1, 2.1)][kind]
			var big: float = [rng.randf_range(0.40, 0.46), rng.randf_range(0.27, 0.35), rng.randf_range(0.19, 0.27)][kind] * (1.0 - 0.15 * g)
			var out := Vector3(cos(a + g * 2.1), 0, sin(a + g * 2.1))
			var peg := out * rng.randf_range(0.10, 0.2)
			var top := peg * 1.6 + out * 0.12 * g + Vector3(0, high, 0)
			swing_by = func(p: Vector3) -> float: return 0.34 * smoothstep(0.1, high + 0.4, p.y) * (0.8 + 0.2 * g)
			# the peg and its rope, drawn bar-tight
			swing_by = Callable()
			swing = 0.0
			cord([peg + Vector3(0, -0.2, 0) - out * 0.03, peg + Vector3(0, 0.17, 0) + out * 0.03], 0.027, 0.021, Color(0.33, 0.27, 0.20, 0.0), 5 if not far else 3)
			swing_by = func(p: Vector3) -> float: return 0.34 * smoothstep(0.1, high + 0.4, p.y)
			var neck := top - Vector3(0, big * 1.32, 0)
			var line := []
			for q in 7:
				line.append((peg + Vector3(0, 0.12, 0)).lerp(neck, q / 6.0))
			cord(line, 0.0125, 0.0125, Color(0.64, 0.55, 0.40, 0.0), 4 if not far else 3, 0.0 if far else 30.0)
			if not far:      # two turns round the peg and the tail of the knot
				for q in 3:
					cord(range(7).map(func(i: int) -> Vector3: return peg + Vector3(cos(TAU * i / 6.0) * 0.033, 0.105 + 0.018 * q, sin(TAU * i / 6.0) * 0.033)), 0.009, 0.009, Color(0.56, 0.47, 0.33, 0.0), 4)
				cord([peg + Vector3(0.03, 0.12, 0), peg + Vector3(0.09, 0.07, 0.03), peg + Vector3(0.14, 0.0, 0.02)], 0.009, 0.007, Color(0.56, 0.47, 0.33, 0.0), 4)
				# its stem winds up the rope, with small leaves
				var vine := []
				var climbed := rng.randf_range(0.22, 0.42)
				for q in 19:
					var t := climbed * q / 18.0
					var b := t * high * 7.0
					vine.append((peg + Vector3(0, 0.03, 0)).lerp(neck, t) + Vector3(cos(b), 0, sin(b)) * 0.026 * (1.0 - 0.3 * t))
				cord(vine, 0.013, 0.008, Color(0.34, 0.40, 0.20, 0.0), 4)
				for q in range(2, 18, 2):
					var s := rng.randf_range(0.07, 0.14) * (1.15 - q / 30.0)
					leaf(vine[q], _out(q * 2.4, rng.randf_range(-0.1, 0.5)), Vector3.UP, s, s * 0.8, _green(0.2), 0.4, 0.9)
			_gourd(top, big, rng.randf_range(0.0, 0.14), 1.0, Basis(Vector3(cos(a * 3.0), 0, sin(a * 3.0)), rng.randf_range(0.85, 1.45)))
		swing_by = Callable()
		swing = 0.0

	## One of its leaves: a long trough that parts into two flukes, its veins sunk and its rim eaten and gone brown.
	func _pad(at: Vector3, yaw: float, size: float) -> void:
		var out := Vector3(cos(yaw), 0, sin(yaw))
		var side := Vector3(-out.z, 0, out.x)
		var ph := rng.randf() * TAU
		var tip := rng.randf_range(0.10, 0.55)
		var high := rng.randf_range(0.05, 0.16)
		var bitten := rng.randf() * TAU
		var green := _green(0.10).lerp(Color(0.25, 0.37, 0.33, 0.0), 0.62)
		var at_ := func(u: float, w: float) -> Vector3:
			var a := u * TAU
			var lobe := 0.94 + 0.05 * sin(a * 9.0 + ph) * smoothstep(0.3, 1.2, absf(angle_difference(a, 0.0))) + 0.34 * exp(-pow((absf(angle_difference(a, 0.0)) - 0.52) / 0.34, 2.0))
			lobe *= 1.0 - 0.52 * exp(-pow(angle_difference(a, 0.0) / 0.20, 2.0))      # it ends in two flukes, like the tail of a fish
			lobe *= 1.0 - 0.38 * exp(-pow(angle_difference(a, PI) / 0.24, 2.0))      # the notch where its stalk comes in
			lobe *= 1.0 - 0.24 * exp(-pow(angle_difference(a, bitten) / 0.20, 2.0))
			var r := size * w * lobe
			var x := cos(a) * r + size * 0.55
			return at + out * x * 1.18 + side * sin(a) * r * 0.70 + Vector3(0, high + 0.22 * size * w * w * absf(sin(a)) - 0.022 * size * cos(a * 8.0) * w - tip * x * 0.35 + 0.05 * size * sin(a * 3.0 + ph) * w * w, 0)
		var tone := func(u: float, w: float) -> Color:
			var vein := maxf(pow(absf(cos(u * TAU * 4.0)), 18.0) * 0.6, pow(maxf(cos(u * TAU * 1.0 - PI), 0.0), 60.0))
			var col := shade(green, 0.72 + 0.34 * w).lerp(Color(0.56, 0.56, 0.36, 0.0), 0.55 * vein * (1.0 - 0.5 * w))
			return col.lerp(Color(0.42, 0.30, 0.17, 0.0), 0.75 * smoothstep(0.86, 1.0, w + 0.10 * sin(u * 23.0 + ph)))
		skin(24, 3, at_, tone, 0.5, at - Vector3(0, 3.0, 0))
		stem([at * 0.3, at + out * size * 0.15 + Vector3(0, high * 0.7, 0), at + out * size * 0.55 + Vector3(0, high, 0)], 0.009, Color(0.40, 0.42, 0.24, 0.0), 0.3)

	## The gourd: six panels of thin skin round its air, sewn together by dark seams that wind about it, blown full at the
	## crown and drawn in long below.
	var netted := false      ## picked and roped: the best of them, round and whole
	func _gourd(at: Vector3, r: float, lean: float, afloat: float, tip := Basis()) -> void:
		var lobes := 6
		var ph := rng.randf() * TAU
		var tall := rng.randf_range(0.98, 1.50)
		var heavy := rng.randf_range(0.10, 0.26)      # one cheek has filled more than the other
		var waist := rng.randf_range(-0.16, 0.24) * smoothstep(0.2, 0.3, r)
		var uneven := rng.randf_range(0.5, 0.95)
		var warts := []
		for k in rng.randi_range(5, 11):
			warts.append(Vector4(rng.randf(), rng.randf_range(0.10, 0.62), rng.randf_range(0.035, 0.085), rng.randf_range(0.05, 0.13)))
		var scar := Vector2(rng.randf(), rng.randf_range(0.25, 0.5))
		if netted:
			heavy *= 0.35
			waist = minf(waist, 0.0)
			warts = warts.map(func(q: Vector4) -> Vector4: return Vector4(q.x, q.y, q.z * 0.7, q.w * 0.30))
		var puff := PackedFloat32Array()
		for k in lobes:
			puff.append(rng.randf_range(0.0, 0.11))
		var wind := rng.randf_range(0.7, 1.25) * (1.0 if rng.randf() < 0.5 else -1.0)
		var way := Vector3(cos(ph), 0, sin(ph))
		var warp := func(u: float) -> float: return u * lobes + uneven * sin(u * TAU + ph) + 0.35 * uneven * sin(u * TAU * 2.0 + ph * 2.0)      # no two panels are as wide
		var at_ := func(u: float, w: float) -> Vector3:
			var a := u * TAU + wind * w
			var y := cos(w * PI)
			var ring := pow(maxf(sin(w * PI), 0.0), 0.72) * (1.0 - 0.58 * smoothstep(0.40, 1.0, w))
			var lobe := fposmod(warp.call(u), float(lobes))
			var f := lobe - floorf(lobe)
			var seam := exp(-pow(minf(f, 1.0 - f) / 0.10, 2.0))
			ring *= 1.0 + heavy * cos(a - ph * 1.7) * sin(w * PI) - waist * exp(-pow((w - 0.44) / 0.13, 2.0))
			for q: Vector4 in warts:
				var du := absf(fposmod(u - q.x + 0.5, 1.0) - 0.5) * 2.4
				ring += q.w * exp(-(du * du + (w - q.y) * (w - q.y)) / (q.z * q.z))
			ring *= 0.97 + puff[int(lobe) % lobes] * sin(f * PI) + 0.075 * seam * smoothstep(0.0, 0.25, w)
			var p := Vector3(cos(a) * ring, y * tall + 0.05 * seam * smoothstep(0.3, 0.0, w), sin(a) * ring) * r
			p += way * (p.y * lean + r * 0.05 * sin(p.y * 2.8 / r + ph))
			return at + tip * p
		var tone := func(u: float, w: float) -> Color:
			var f := fposmod(warp.call(u), 1.0)
			var seam := exp(-pow(minf(f, 1.0 - f) / 0.09, 2.0))
			var col := Color(0.80, 0.81, 0.66, 1.0).lerp(Color(0.52, 0.39, 0.45, 0.8), smoothstep(0.42, 0.04, w + 0.07 * sin(u * 31.0 + ph)))      # a dusky crown
			col = col.lerp(Color(0.36, 0.42, 0.25, 0.3), smoothstep(0.66, 1.0, w))
			for q: Vector4 in warts:
				var du := absf(fposmod(u - q.x + 0.5, 1.0) - 0.5) * 2.4
				col = col.lerp(Color(0.60, 0.47, 0.30, 0.35), 0.75 * exp(-(du * du + (w - q.y) * (w - q.y)) / (q.z * q.z * 0.8)))
			col = col.lerp(Color(0.30, 0.22, 0.16, 0.15), 0.8 * exp(-pow(angle_difference((u - scar.x) * TAU, 0.0) / 0.5, 2.0) - pow((w - scar.y - 0.05 * sin(u * 40.0)) / 0.018, 2.0)))      # where a rope once sawed it
			return col.lerp(Color(0.38, 0.29, 0.24, 0.35), seam * 0.50)
		skin(lobes * (2 if far else 6), 7 if far else 18, at_, tone, 0.0, at)
		# the collar it hangs from, tendrils, and the star on its crown
		if far:
			return
		if netted or not tip.is_equal_approx(Basis()) and afloat > 0.0:      # it rides on its side in a sling of old net rope
			var knot := at - Vector3(0, r * 1.32, 0)
			for s: Array in [[0.30, 0.0], [0.52, 0.5]]:
				var loop := []
				for q in 24:
					var p: Vector3 = at_.call(q / 24.0, float(s[0]) + 0.012 * sin(q * 0.8))
					loop.append(at + (p - at) * 1.035)
				for pass_ in 2:      # drawn tight it runs from swelling to swelling, never into the seams
					loop = range(24).map(func(q: int) -> Vector3: return (loop[q] as Vector3) * 0.4 + ((loop[(q + 1) % 24] as Vector3) + (loop[(q + 23) % 24] as Vector3)) * 0.3)
				loop = loop.map(func(p: Vector3) -> Vector3: return at + (p - at) * 1.02)
				loop.append(loop[0])
				cord(loop, 0.0115, 0.0115, Color(0.68, 0.59, 0.43, 0.0), 4)
				var low := [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]
				low.sort_custom(func(x: int, y: int) -> bool: return (loop[x] as Vector3).y < (loop[y] as Vector3).y)
				for q: int in [low[2], low[3]]:
					cord([loop[q], (loop[q] as Vector3).lerp(knot, 0.5), knot], 0.0075, 0.0075, Color(0.56, 0.47, 0.33, 0.0), 4)
			cord([knot + Vector3(0, 0.03, 0), knot - Vector3(0, 0.04, 0)], 0.020, 0.016, Color(0.50, 0.41, 0.29, 0.0), 5)
		var foot := at + tip * (-Vector3(0, r * tall, 0) - way * r * tall * lean)
		cord([foot + tip * Vector3(0, r * 0.10, 0), foot + tip * Vector3(0, -r * 0.14, 0), foot + tip * Vector3(0, -r * 0.30, 0) - Vector3(0, r * 0.22, 0) * (1.0 if afloat > 0.0 else 0.0)], r * 0.13, 0.016, Color(0.38, 0.40, 0.22, 0.0), 6)
		for k in 6:
			var a := ph + k * 1.05
			leaf(foot + Vector3(0, r * 0.02, 0), _out(a, 0.5), Vector3.UP, r * rng.randf_range(0.5, 0.75), r * 0.24, _green(0.2), 0.1, 0.5)
		for k in 7 if afloat > 0.0 else 0:      # the roots it put down into the air
			var a := ph + k * 0.9 + 0.5
			var d := Vector3(cos(a), 0, sin(a))
			var pts := []
			for q in 7:
				var t := q / 6.0
				pts.append(foot + d * (0.03 + 0.10 * t + 0.03 * sin(t * 15.0)) - Vector3(0, t * r * rng.randf_range(0.9, 1.15) * (0.6 + 0.24 * (k % 4)), 0))
			stem(pts, 0.005, Color(0.44, 0.46, 0.24, 0.0), 1.0)
		for k in 5:
			var a := ph + TAU * k / 5.0
			leaf(at + tip * (Vector3(0, r * (tall - 0.16), 0) + way * r * tall * lean), tip * _out(a, 0.35), tip * Vector3.UP, r * 0.24, r * 0.09, Color(0.36, 0.27, 0.16, 0.0), 0.1, 0.2)

	# ------------------------------------------------------------ sailleaf

	const YARD := [0.34, 2.72]      ## how far up the mast the leaf's foot and its head are

	## Mast and yard are real poles (FarmThings.masts); here is the plant that climbs them: a stem wound round the mast and one
	## great leaf bent to the yard, its foot sheeted down, its belly full of wind. The leaf looks along +X.
	func sailleaf(kind: int) -> void:
		heart = Vector3(0, 0.05, 0)
		for k in (4 if far else 8):
			var a := k * 2.4 + rng.randf() * 0.5
			var s := rng.randf_range(0.28, 0.46)
			leaf(Vector3(cos(a), 0.02, sin(a)) * 0.08, _out(a, rng.randf_range(0.4, 1.3)), Vector3.UP, s, s * 0.42, _green(0.05), 0.3, 0.4)
		var at_ := _great_leaf(Vector3(0.05, YARD[1] - 0.06, 0), [0.98, 0.80, 1.10, 0.42, 0.50, 0.92, 1.22][kind], [2.25, 1.75, 2.05, 2.3, 1.15, 2.0, 2.3][kind], [0.34, 0.26, 0.44, 0.10, 0.16, 0.22, 0.52][kind], [1.0, 1.4, 0.8, 0.5, 0.4, 4.2, 1.0][kind], 0.55 if kind == 4 else 0.0)      # one still furled, one this year's, one the wind has torn
		var foot: Vector3 = at_.call(0.5, 1.0)
		cord([Vector3(0.14, -0.05, 0.02), Vector3(0.15, 0.2, 0.05), foot + Vector3(0, 0.05, 0)], 0.030, 0.018, Color(0.42, 0.30, 0.20, 0.0), 5)      # its stalk
		if far:
			return
		for k in 7:      # lacing along the yard
			var p: Vector3 = at_.call((k + 0.5) / 7.0, 0.0)
			var hub := Vector3(0.040, (p.y - 0.045 + YARD[1] + 0.045) * 0.5, p.z)      # round the yard and through the leaf
			var reach := Vector2(0.050, (YARD[1] + 0.045 - p.y + 0.045) * 0.5)
			for turn in 2:
				cord(range(11).map(func(i: int) -> Vector3: return hub + Vector3(cos(TAU * i / 10.0) * reach.x, sin(TAU * i / 10.0) * reach.y, 0.022 * turn + 0.022 * i / 10.0)), 0.0068, 0.0068, Color(0.56, 0.47, 0.33, 0.0), 4)
		for s: float in [-1.0, 1.0]:      # and its two sheets, to a peg on either side
			var clew: Vector3 = at_.call(0.5 + s * 0.46, 0.62)
			cord([clew, clew.lerp(Vector3(0.20, 0.05, s * 0.72), 0.5) - Vector3(0, 0.02, 0), Vector3(0.20, 0.05, s * 0.72)], 0.008, 0.008, Color(0.56, 0.47, 0.33, 0.0), 4)
			cord([Vector3(0.16, -0.18, s * 0.68), Vector3(0.22, 0.13, s * 0.75)], 0.022, 0.017, Color(0.33, 0.27, 0.20, 0.0), 5)
		for k in 7:
			var t := 0.1 + k * 0.12
			leaf(Vector3(0.045 * cos(k * 2.4), t * 2.3, 0.045 * sin(k * 2.4)), _out(k * 2.4, 0.3), Vector3.UP, 0.15, 0.085, _green(0.15), 0.4, 0.8)

	func _great_leaf(top: Vector3, wide: float, tall: float, belly: float, torn := 1.0, young := 0.0) -> Callable:
		var ph := rng.randf() * TAU
		var bite := PackedFloat32Array()
		for k in 24:
			bite.append(minf(rng.randf() * torn, 3.4) if rng.randf() < 0.24 + 0.08 * torn else 0.0)
		# head along the yard (z -1..1), narrowing to the sheet at its foot; ribs run from head to foot like a fan
		var at_ := func(u: float, w: float) -> Vector3:
			var s := u * 2.0 - 1.0
			var half := wide * (pow(1.0 - w, 0.62) * 0.94 + 0.07) * (1.0 + 0.06 * sin(w * 9.0 + ph))
			var notch := 0.0
			var sound := 0.86 if torn < 2.0 else 0.50
			if absf(s) > sound:
				var on := w * 10.0
				var side := 12 if s > 0.0 else 0
				notch = lerpf(bite[int(on) + side], bite[mini(int(on) + 1, 11) + side], smoothstep(0.0, 1.0, on - floorf(on))) * 0.17 * (absf(s) - sound) / (1.0 - sound)
			var rib := absf(sin(u * 9.0 * PI))
			var full := (1.0 - s * s) * sin(minf(w * 1.15 + 0.10, 1.0) * PI)
			return top + Vector3(0.05 + belly * full + 0.030 * rib * (1.0 - w * 0.6), -w * tall - 0.10 * s * s * (1.0 - w) + 0.03 * sin(s * 11.0 + ph) * w, s * half * (1.0 - notch))
		var tone := func(u: float, w: float) -> Color:
			var s := absf(u * 2.0 - 1.0)
			var rib := pow(absf(sin(u * 9.0 * PI)), 0.5)
			var col := Color(0.40, 0.52, 0.34, 1.0).lerp(Color(0.60, 0.61, 0.35, 1.0), 0.5 + 0.5 * sin(w * 3.0 + u * 4.0 + ph))
			col = col.lerp(Color(0.52, 0.24, 0.17, 0.5), smoothstep(0.62, 1.0, s) * 0.75 + 0.35 * smoothstep(0.8, 1.0, w))      # the rims have gone the colour of old sails
			col = col.lerp(Color(0.47, 0.66, 0.34, 1.0), young)
			return shade(col, lerpf(0.66, 1.05, rib))
		swing_by = func(p: Vector3) -> float: return 0.10 * smoothstep(0.02, 0.30, p.x) * smoothstep(0.3, 1.4, p.y - top.y + YARD[1]) if top.y > 0.5 else 0.05 * smoothstep(0.1, 1.2, -p.y)
		skin(18 if not far else 9, 20 if not far else 5, at_, tone, 0.0, top + Vector3(-3.0, -tall * 0.5, 0))
		swing_by = Callable()
		return at_

	## Cut and hung up by its head to cure: the origin is where it hangs.
	func cutleaf(kind: int) -> void:
		heart = Vector3(-3, -1, 0)
		_great_leaf(Vector3(0, -0.06, 0), [0.62, 0.50, 0.70, 0.30][kind], [1.55, 1.25, 1.75, 1.45][kind], [0.10, 0.16, 0.13, 0.06][kind], [0.7, 1.0, 1.9, 0.6][kind])
		if not far:
			for s: float in [-1.0, 0.0, 1.0]:
				cord([Vector3(-0.015, 0.03, s * 0.34), Vector3(0.03, -0.09, s * 0.33)], 0.012, 0.010, Color(0.56, 0.44, 0.28, 0.0), 4)

	## One picked gourd, its neck at the origin and a turn of rope on it.
	func gourd(kind: int) -> void:
		var r: float = [0.34, 0.27, 0.22, 0.30][kind]
		swing = 0.03
		netted = true
		_gourd(Vector3(0, r * 1.35, 0), r, rng.randf_range(0.0, 0.1), 0.0)
		netted = false
		for q in 3 if not far else 0:
			cord(range(7).map(func(i: int) -> Vector3: return Vector3(cos(TAU * i / 6.0) * 0.045, 0.02 + 0.018 * q, sin(TAU * i / 6.0) * 0.045)), 0.010, 0.010, Color(0.56, 0.47, 0.33, 0.0), 4)

	# ------------------------------------------------------------ pennon

	const HEM := Color(0.72, 0.58, 0.34, 0.25)
	const FLAG := Color(0.435, 0.43, 0.475, 0.95)
	const REED := Color(0.36, 0.25, 0.27, 0.0)

	## Two to four reeds, man-high, knotted like cane; from every knot of the upper half flies a flag, the widest in the middle.
	func pennon(kind: int) -> void:
		heart = Vector3(0, 0.1, 0)
		var reeds: int = 2 if far else [3, 2, 4][kind]
		for k in (0 if far else 7):      # strap leaves at the foot
			var a := k * 2.4 + rng.randf() * 0.5
			var s := rng.randf_range(0.24, 0.42)
			leaf(Vector3(cos(a), 0.02, sin(a)) * 0.06, _out(a, rng.randf_range(0.5, 1.4)), Vector3.UP, s, s * 0.22, _green(0.05).lerp(Color(0.30, 0.34, 0.30, 0.0), 0.5), 0.3, 0.4)
		for k in reeds:
			var a := k * 2.4 + rng.randf()
			var d := Vector3(cos(a), 0, sin(a))
			var o := d * 0.085 * sqrt(float(k) + 0.3) * (1.3 if far else 1.0)
			var h := rng.randf_range(0.95, 1.75) * (1.0 - 0.10 * k)
			var bow := rng.randf_range(0.08, 0.34)
			var at_ := func(t: float) -> Vector3: return o + d * bow * t * t + Vector3(0, h * t - 0.03, 0)
			swing_by = func(p: Vector3) -> float: return 0.10 * p.y * p.y
			if far:
				for side: Vector3 in [Vector3(-d.z, 0, d.x) * 0.026, d * 0.026]:      # crossed, so that one of them always shows
					for e: Array in [[(at_.call(0.0) as Vector3) - side, shade(REED, 0.7)], [(at_.call(0.0) as Vector3) + side, shade(REED, 0.7)], [at_.call(1.06), REED]]:
						put(e[0], (d * 0.5 + Vector3.UP * 0.7).normalized(), e[1], 0.0, 0.0)
				# what hangs limp about it, and the shade between: without it the flags hung in the air like thrown paper
				for side: Vector3 in [Vector3(-d.z, 0, d.x), d]:
					var at0: Vector3 = at_.call(0.30)
					var at1: Vector3 = at_.call(0.62)
					var at2: Vector3 = at_.call(0.96)
					var tone := shade(FLAG.lerp(REED, 0.35), rng.randf_range(0.66, 0.80))
					var w_ := rng.randf_range(0.055, 0.085)
					for e: Array in [[at0, 0.6], [at1 - side * w_, 0.85], [at1 + side * w_, 0.85], [at1 + side * w_, 0.85], [at1 - side * w_, 0.85], [at2, 1.1]]:
						put(e[0], (d * 0.4 + Vector3.UP * 0.8).normalized(), shade(tone, e[1]), 0.0, 0.0)
			else:
				cord(range(9).map(func(q: int) -> Vector3: return at_.call(1.06 * q / 8.0)), 0.0155, 0.0055, REED, 6)      # (close enough to at_ that its flags hang on it)
			for b in (0 if far else 5):      # below the flags it still wears the sheaths it grew out of, drying
				var t := 0.10 + 0.085 * b + rng.randfn(0, 0.012)
				var p: Vector3 = at_.call(t)
				var a2 := a + b * 2.6
				var out := Vector3(cos(a2), 0, sin(a2))
				_sliver(p, (Vector3.UP * 1.0 + out * rng.randf_range(0.25, 0.75)).normalized(), out, rng.randf_range(0.13, 0.25), Color(0.47, 0.36, 0.25, 0.1).lerp(Color(0.33, 0.35, 0.24, 0.1), rng.randf()), 0.5)
				cord([p - Vector3(0, 0.03, 0), p + Vector3(0, 0.012, 0)], 0.0185, 0.0165, shade(REED, 0.80), 6)
			var flags: int = 4 if far else clampi(roundi(h * 4.0), 4, 6)
			for b in flags:
				var t := lerpf(0.42, 1.0, (b + 0.5) / flags)
				var p: Vector3 = at_.call(t)
				if not far and rng.randf() < 0.22:      # torn off
					continue
				var big := sin(PI * lerpf(0.30, 0.94, (b + 0.5) / flags)) * rng.randf_range(0.42, 1.34)
				if not far:      # its knot
					var r0 := lerpf(0.0155, 0.0055, t / 1.06)
					var up: Vector3 = ((at_.call(t + 0.01) as Vector3) - p).normalized()
					cord([p - up * 0.010, p - up * 0.003], r0 * 1.02, r0 * 1.34, shade(REED, 0.74), 6)
					cord([p - up * 0.003, p + up * 0.007], r0 * 1.34, r0 * 1.0, shade(REED, 0.92), 6)
				_flag(p, 0.33 * big * (0.95 if far else 1.0), 0.082 * big * (1.45 if far else 1.0), 0.10 * p.y * p.y)
			# at its head a seed-house like the truck of a mast, caged in dry ribs, and out of it one long thin streamer
			var head: Vector3 = at_.call(1.06)
			var up_: Vector3 = (head - (at_.call(0.98) as Vector3)).normalized()
			var fat := rng.randf_range(0.8, 1.35)
			var husk := Color(0.66, 0.48, 0.27, 0.1).lerp(Color(0.44, 0.30, 0.24, 0.1), rng.randf())
			if far:
				var wide_ := Vector3(-d.z, 0, d.x) * 0.030 * fat
				for e: Array in [[head - wide_, husk], [head + wide_, husk], [head + up_ * 0.10 * fat, shade(husk, 1.2)]]:
					put(e[0], (d * 0.5 + Vector3.UP * 0.7).normalized(), e[1], 0.0, 0.0)
			else:
				head -= up_ * 0.006
				var swell := func(t: float) -> float: return 0.0055 + 0.0165 * fat * pow(sin(PI * pow(t, 0.62)), 1.15) * (1.0 - 0.45 * t)
				for q in 9:      # round, ribbed a little, drawn out to a beak
					var t0 := q / 9.0
					var t1 := (q + 1) / 9.0
					cord([head + up_ * 0.120 * fat * t0, head + up_ * 0.120 * fat * t1], float(swell.call(t0)) if q > 0 else 0.0055, float(swell.call(t1)) if q < 8 else 0.0015, shade(husk, lerpf(0.66, 1.12, t0)), 12)
				for q in 5:
					var g := TAU * q / 5.0 + a
					var o2 := Vector3(cos(g), 0, sin(g))
					cord(range(8).map(func(i: int) -> Vector3: return head + up_ * (0.008 + 0.100 * i / 7.0) * fat + o2 * (0.006 + 0.021 * pow(sin(PI * pow(i / 7.0, 0.75)), 0.8)) * fat), 0.0030, 0.0016, shade(REED, 0.80), 4)
			_flag(head + up_ * 0.05 * fat, rng.randf_range(0.30, 0.55), 0.020 * (1.6 if far else 1.0), 0.10 * head.y * head.y)
		swing_by = Callable()

	## The butts of cut reeds, a torn flag or two trodden in beside them.
	## Turf gone wild at the edge of bare earth: a handful of blades, some of them dry.
	func wild_tuft(kind: int) -> void:
		for k: int in ([13, 9, 17, 7][kind] if not far else 5):
			var a := k * 2.4 + rng.randf()
			var out := Vector3(cos(a), 0, sin(a))
			var foot := out * rng.randf_range(0.0, 0.10)
			var tall := rng.randf_range(0.10, 0.30)
			var fall := rng.randf_range(0.25, 0.95)
			var side := Vector3(-out.z, 0, out.x) * rng.randf_range(0.005, 0.009) * (2.2 if far else 1.0)
			var col := Color(0.36, 0.43, 0.19, 1.0).lerp(Color(0.62, 0.53, 0.30, 1.0), 1.0 if rng.randf() < 0.22 else rng.randf() * 0.35)
			var was := foot - Vector3(0, 0.02, 0)
			var parts := 1 if far else 3
			for q in parts:
				var w0 := float(q) / parts
				var w1 := (q + 1.0) / parts
				var next := foot + Vector3(0, tall * (w1 - 0.42 * fall * w1 * w1), 0) + out * tall * fall * w1 * w1
				var s0 := side * (1.0 - 0.75 * w0)
				var s1 := side * (1.0 - 0.75 * w1) if q < parts - 1 else Vector3.ZERO
				var up := (Vector3.UP + out * 0.35).normalized()
				var lo := shade(col, 0.55 + 0.5 * w0)
				var hi := shade(col, 0.55 + 0.5 * w1)
				for e: Array in [[was - s0, lo, w0], [was + s0, lo, w0], [next + s1, hi, w1]] + ([[was - s0, lo, w0], [next + s1, hi, w1], [next - s1, hi, w1]] if q < parts - 1 else []):
					put(e[0], up, e[1], 0.0, e[2])
				was = next

	## Small stones that rain has washed together and feet have trodden in.
	func shingle(kind: int) -> void:
		for k: int in ([11, 7, 15, 4][kind] if not far else 4):
			var a := k * 2.4 + rng.randf()
			var p := Vector3(cos(a), 0, sin(a)) * (0.07 * sqrt(float(k)) + rng.randf() * 0.10)
			var s := rng.randf_range(0.016, 0.040) * (1.5 if k == 0 else 1.0)
			var turn := Basis.from_euler(Vector3(rng.randfn(0, 0.2), rng.randf() * TAU, rng.randfn(0, 0.2)))
			var long := rng.randf_range(1.0, 1.7)
			var flat := rng.randf_range(0.45, 0.75)
			var ph := rng.randf() * TAU
			var tone := Color(0.46, 0.41, 0.34, 1.0).lerp([Color(0.34, 0.33, 0.33, 1.0), Color(0.55, 0.48, 0.38, 1.0), Color(0.42, 0.33, 0.26, 1.0)][rng.randi() % 3], rng.randf())
			skin(6 if not far else 4, 3 if not far else 2, func(u: float, w: float) -> Vector3:
				var b := u * TAU
				var h := w * PI * 0.5
				var lump := 1.0 + 0.16 * sin(b * 2.0 + ph) + 0.10 * sin(b * 3.0 + ph * 2.0)
				return p + turn * (Vector3(cos(b) * cos(h) * long * lump, (sin(h) - 0.15) * flat, sin(b) * cos(h) * lump) * s),
				func(_u: float, w: float) -> Color: return shade(tone, 1.0 + 0.45 * w), 0.0, p - Vector3(0, s, 0))

	## Earth the share has thrown out at the end of a furrow, baked hard: one great lump, smaller ones broken off it.
	func clod(kind: int) -> void:
		for k: int in ([17, 13, 21][kind] if not far else 4):
			var a := k * 2.4 + rng.randf()
			var p := Vector3(cos(a), 0, sin(a)) * (0.085 * sqrt(float(k)) + rng.randf() * 0.07)
			var s := (0.074 if k == 0 else 0.050 if k < 4 else rng.randf_range(0.011, 0.030)) * rng.randf_range(0.8, 1.2)
			var turn := Basis.from_euler(Vector3(rng.randfn(0, 0.3), rng.randf() * TAU, rng.randfn(0, 0.3)))
			var ph := rng.randf() * TAU
			var tone := Color(0.415, 0.335, 0.250, 1.0).lerp(Color(0.50, 0.405, 0.305, 1.0), rng.randf())
			# broken, not rolled: every face flat, no two alike, half of it still in the ground
			var round_ := 7 if k < 4 and not far else 5
			var rings := [[1.18, -0.30], [1.0, 0.16], [0.56, 0.52]] if k < 4 else [[1.1, -0.2], [0.72, 0.42]]
			var pts := []
			for e: Array in rings:
				var row := []
				for i in round_:
					var b := TAU * i / round_ + ph + rng.randfn(0, 0.16)
					row.append(p + turn * (Vector3(cos(b) * 1.2, 0, sin(b)) * float(e[0]) * rng.randf_range(0.76, 1.20) + Vector3(0, float(e[1]) + rng.randfn(0, 0.07), 0)) * s)
				pts.append(row)
			var tip := p + turn * Vector3(rng.randfn(0, 0.15), 0.62, rng.randfn(0, 0.15)) * s
			var faces := []
			for j in pts.size() - 1:
				for i in round_:
					var i2 := (i + 1) % round_
					faces.append([pts[j][i], pts[j][i2], pts[j + 1][i2]])
					faces.append([pts[j][i], pts[j + 1][i2], pts[j + 1][i]])
			for i in round_:
				faces.append([pts[-1][i], pts[-1][(i + 1) % round_], tip])
			for f: Array in faces:
				var n_: Vector3 = ((f[1] as Vector3) - f[0]).cross((f[2] as Vector3) - f[0]).normalized()
				if n_.dot((f[0] as Vector3) - p + Vector3(0, s * 0.3, 0)) < 0.0:
					n_ = -n_
				n_ = n_.lerp(((f[0] as Vector3) + f[1] + f[2] - p * 3.0).normalized() + Vector3(0, 0.5, 0), 0.55).normalized()
				var col := shade(tone, rng.randf_range(0.84, 1.06))
				for e: Vector3 in f:
					put(e, n_, shade(col, 0.70 if e.y < p.y else 1.0), 0.0, 0.0)

	## What the wind leaves in a yard: broken straw, a twig or two, lying where it fell.
	func wisp(kind: int) -> void:
		var drawn := rng.randf() * TAU
		for k: int in ([16, 9, 12][kind] if not far else 6):
			var a := drawn + rng.randfn(0, 0.7)
			var way := Vector3(cos(a), 0, sin(a))
			var mid := Vector3(rng.randfn(0, 0.13), rng.randf_range(0.005, 0.022), rng.randfn(0, 0.13))
			var long := rng.randf_range(0.05, 0.16) * (1.5 if k == 0 else 1.0)
			var side := way.cross(Vector3.UP)
			var col := Color(0.58, 0.48, 0.29, 1.0).lerp([Color(0.45, 0.33, 0.24, 1.0), Color(0.48, 0.38, 0.37, 1.0), Color(0.68, 0.60, 0.42, 1.0)][rng.randi() % 3], rng.randf())
			cord([mid - way * long, mid + side * rng.randfn(0, 0.02) + Vector3(0, 0.006, 0), mid + way * long + Vector3(0, rng.randf_range(0.0, 0.03), 0)], 0.0036 * (2.0 if far else 1.0), 0.0022 * (2.0 if far else 1.0), col, 3)

	func butt_reed(_kind: int) -> void:
		for k in (3 if far else 5):
			var a := k * 2.4 + rng.randf()
			var d := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.02, 0.09)
			var tall := rng.randf_range(0.10, 0.24)
			cord([d - Vector3(0, 0.03, 0), d * 1.2 + Vector3(0, tall, 0)], 0.013, 0.011, REED, 3 if far else 5)
		if not far and rng.randf() < 0.7:
			_flag(Vector3(rng.randf_range(0.1, 0.3), 0.045, rng.randf_range(-0.2, 0.2)), 0.26, 0.05, 0.0)

	## Where a root was levered out: thrown earth and its withered top.
	func butt_hole(_kind: int) -> void:
		heart = Vector3(0, -0.6, 0)
		for k in (3 if far else 6):
			var a := rng.randf() * TAU
			var s := rng.randf_range(0.10, 0.20)
			leaf(Vector3(cos(a), 0.0, sin(a)) * rng.randf_range(0.05, 0.3) + Vector3(0, 0.03, 0), _out(a + rng.randfn(0, 0.8), 0.15), Vector3.UP, s, s * 0.34, Color(0.60, 0.46, 0.29, 0.0).lerp(Color(0.50, 0.47, 0.30, 0.0), rng.randf()), 0.15, 0.2)

	## The stump of a vine, its leaves dying back.
	func butt_peg(_kind: int) -> void:
		cord([Vector3(0, -0.03, 0), Vector3(0.01, 0.10, 0), Vector3(0.05, rng.randf_range(0.16, 0.30), 0.02)], 0.022, 0.014, Color(0.40, 0.36, 0.22, 0.0), 4 if far else 6)
		for k in (2 if far else 5):
			var a := k * 2.4 + rng.randf()
			var s := rng.randf_range(0.16, 0.30)
			leaf(Vector3(cos(a), 0.02, sin(a)) * 0.05, _out(a, 0.2), Vector3.UP, s, s * 0.5, _green(0.1).lerp(Color(0.46, 0.34, 0.18, 0.0), rng.randf_range(0.4, 0.95)), 0.3, 0.3)

	## Cut and furled: the reeds bound in three places, their flags hanging limp round them like colours on a still day.
	func sheaf(_kind: int) -> void:
		heart = Vector3(0, 0.3, 0)
		var many := 5 if far else 13
		for k in many:
			var a := k * 2.4 + rng.randf() * 0.4
			var q := sqrt((k + 0.5) / many)
			var d := Vector3(cos(a), 0, sin(a))
			var h := rng.randf_range(1.15, 1.48)
			swing = 0.0
			cord([d * 0.13 * q, d * 0.055 * q + Vector3(0, 0.40, 0), d * 0.060 * q + Vector3(0, 0.95, 0), d * (0.03 + 0.15 * q) + Vector3(0, h, 0)], 0.0125 if not far else 0.02, 0.005, REED.lerp(HEM, rng.randf() * 0.35), 4 if not far else 3)
			for b in (1 if far else 3):
				var y := h - 0.05 - 0.17 * b
				_limp(d * (0.03 + 0.14 * q) * smoothstep(0.85, 1.3, y) + d * 0.075 + Vector3(0, y, 0), a + rng.randfn(0, 0.3), rng.randf_range(0.26, 0.44), rng.randf_range(0.045, 0.07) * (1.7 if far else 1.0))
		for y: float in [0.38, 0.92]:
			for q in 3 if not far else 1:
				cord(range(11).map(func(i: int) -> Vector3: return Vector3(cos(TAU * i / 10.0) * 0.078, y + 0.021 * q + 0.008 * sin(i * 1.3), sin(TAU * i / 10.0) * 0.078)), 0.012, 0.012, Color(0.56, 0.47, 0.33, 0.0), 4)

	## Laid downwind by the shader: wide where it is tied, drawn in, and forked at the fly.
	func _flag(at: Vector3, long: float, wide: float, sway: float) -> void:
		var parts := 2 if far else 7
		var k0 := rng.randf_range(0.80, 1.12) * (0.88 if far else 1.0)      # (from afar its own shade would swallow the colour)
		var half := func(t: float) -> float: return wide * (1.16 - 0.44 * t + 0.10 * sin(t * 5.0))
		var torn := rng.randf_range(0.20, 0.46)      # how deep it forks; one half is often shorter
		var torn2 := rng.randf_range(0.1, 1.2)
		var droop := rng.randf_range(-0.20, 0.06) * (0.0 if far else 1.0)
		var burnt := rng.randf_range(0.15, 0.9)      # the wind has dried its tips
		var nick := []      # the wind has been at its hems: here a bite, there hardly anything
		for j in parts + 1:
			nick.append([1.0 - 0.34 * pow(rng.randf(), 3.0), 1.0 - 0.34 * pow(rng.randf(), 3.0)])
		var hem := func(t: float) -> Color:      # one colour where two pieces meet, or the flag comes out in strips
			return shade(FLAG.lerp(Color(0.34, 0.27, 0.33, 0.9), 0.16 + 0.34 * t).lerp(Color(0.44, 0.31, 0.20, 0.5), burnt * smoothstep(0.55, 1.0, t)), k0)
		for j in parts:
			var t0 := float(j) / parts
			var t1 := (j + 1.0) / parts
			for s: float in [-1.0, 1.0]:      # two halves along a pale rib, so that it can fork
				var w0: float = half.call(t0) * s * (1.0 if far else nick[j][0 if s < 0.0 else 1])
				var w1: float = half.call(t1) * s * (1.0 if far else nick[j + 1][0 if s < 0.0 else 1])
				var in1 := (0.55 * w1) if j == parts - 1 else 0.0
				var fly := torn * long * (1.0 if s > 0.0 else torn2) if j == parts - 1 else 0.0
				var fork := minf(fly * 0.6, long * 0.7 / parts)      # never back past where its last piece begins, or the tip comes off
				var rib0 := shade(FLAG.lerp(HEM, 0.22), k0 * (0.78 + 0.12 * t0))
				var rib1 := shade(FLAG.lerp(HEM, 0.22), k0 * (0.78 + 0.12 * t1))
				var hem0: Color = hem.call(t0) as Color
				var hem1: Color = hem.call(t1) as Color
				var a := [droop * t0 * t0, maxf(t0 * long, 0.012), rib0]
				w0 += droop * t0 * t0
				var b := [w0, maxf(t0 * long, 0.012), hem0]
				w1 += droop * t1 * t1
				in1 += droop * t1 * t1
				var c_ := [w1, t1 * long + fly, hem1]
				var e_ := [in1, t1 * long - fork, rib1]
				var over := [1.0, 1.0 + s, 1.0 + s, 1.0, 1.0 + s, 1.0 if j < parts - 1 else 1.0 + 0.5 * s]      # how far across, for its veins
				for e: Array in [a, b, c_, a, c_, e_]:
					_settle()
					v.append(at + Vector3(0, e[0], 0))
					n.append(Vector3.UP)
					c.append(e[2])
					uv.append(Vector2(over.pop_front(), 0.0))
					uv2.append(Vector2(sway, e[1]))

	## The same with no wind in it: down the sheaf, folded a little along its rib.
	func _limp(at: Vector3, a: float, long: float, wide: float) -> void:
		var k0 := rng.randf_range(0.66, 0.96)
		var cut := [rng.randf_range(-0.10, 0.30), rng.randf_range(-0.10, 0.30), rng.randf_range(-0.25, 0.15)]      # no two torn alike
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-out.z, 0, out.x)
		skin(2, 2 if far else 4, func(u: float, w: float) -> Vector3:
			var s := u * 2.0 - 1.0
			return at + side * s * wide * (0.35 + 0.8 * sin(PI * (0.12 + 0.72 * w))) * lerpf(0.05, 1.0, minf(w * 2.2, 1.0)) * (1.0 - 0.3 * w) + out * (0.035 * (1.0 - absf(s)) + 0.03 * sin(w * 5.0 + a)) - Vector3(0, w * long * (1.0 + w * w * float(cut[clampi(roundi(s) + 1, 0, 2)])), 0),
			func(u: float, w: float) -> Color: return shade(FLAG.lerp(HEM, 0.5 * (1.0 - absf(u * 2.0 - 1.0)) * (1.0 - w) + 0.28 * smoothstep(0.85, 1.0, w)), k0),
			0.5, at - out * 0.4 - Vector3(0, long * 0.5, 0))

	# ------------------------------------------------------------ keelroot

	## The root lies along the row, keel up, half out of the soil; its leaves are a ship's ribs, standing open to the sky.
	func keelroot(kind: int, bare := false) -> void:
		var long: float = [0.40, 0.33, 0.47, 0.27][kind]
		var high: float = [0.25, 0.21, 0.31, 0.17][kind]
		var beam := long * 0.52
		var ph := rng.randf() * TAU
		heart = Vector3(0, -0.15, 0)
		var skin_noise := FastNoiseLite.new()
		skin_noise.seed = rng.randi()
		skin_noise.frequency = 1.0
		var bent := rng.randf_range(0.10, 0.34) * (1.0 if rng.randf() < 0.5 else -1.0)      # round whatever stone it met
		var heavy := rng.randf_range(-0.30, 0.30)      # broader toward one end
		var nicks := []      # where a hoe or something with teeth has been at it
		for k in 4:
			nicks.append(Vector3(rng.randf_range(0.15, 0.85), rng.randf_range(0.15, 0.85), rng.randf_range(0.05, 0.10)))
		var at_ := func(u: float, w: float) -> Vector3:      # u from side to side over the keel, w from stern to stem
			var s := u * 2.0 - 1.0
			var t := w * 2.0 - 1.0
			var full := pow(maxf(1.0 - pow(absf(t), 1.9), 0.0), 0.85) * (1.0 + heavy * t)
			var strake := 0.045 * absf(sin(s * PI * 2.5)) * full
			var keel := 0.24 * exp(-pow(s / 0.125, 2.0)) * (0.35 + 0.65 * full)
			var x := signf(s) * pow(absf(s), 0.8) * beam * full * (1.0 + strake)
			var y := high * ((1.0 - pow(absf(s), 2.1)) * full * 1.05 + keel + 0.42 * smoothstep(0.66, 1.0, absf(t)) * (1.0 - absf(s)))
			if not far:
				var rough := skin_noise.get_noise_3d(s * 5.0, t * 9.0, ph) * 0.030 + skin_noise.get_noise_3d(s * 3.0, t * 26.0, ph) * 0.016 - 0.010 * pow(absf(sin(t * 15.0 + 2.5 * s * s + ph)), 9.0)      # growth rings
				for q: Vector3 in nicks:
					rough -= 0.030 * exp(-(pow(u - q.x, 2.0) * 0.5 + pow(w - q.y, 2.0)) / (q.z * q.z * 0.35))
				x += signf(s) * rough * full * absf(s)
				y += rough * full * (1.0 - absf(s) * 0.6)
			return Vector3(x + 0.02 * sin(t * 4.0 + ph) + bent * long * t * t, y - 0.085 + 0.10 * high * t * bent * 4.0, t * long * (1.0 + 0.10 * (1.0 - absf(s))))
		var tone := func(u: float, w: float) -> Color:
			var s := absf(u * 2.0 - 1.0)
			var col := Color(0.44, 0.39, 0.39, 1.0).lerp(Color(0.74, 0.66, 0.54, 1.0) if bare or far else Color(0.56, 0.48, 0.42, 1.0), smoothstep(0.34, 0.0, s))
			col = col.lerp(Color(0.25, 0.18, 0.13, 0.0), smoothstep(0.66, 0.96, s + 0.12 * sin(w * 31.0 + ph)))      # earth still on it
			if not far:
				var grit := skin_noise.get_noise_3d(u * 9.0, w * 14.0, 7.0)
				col = col.lerp(Color(0.33, 0.24, 0.17, 0.0), 0.85 * smoothstep(0.02, 0.30, grit + 0.35 * s - 0.15))      # soil baked on
				col = col.lerp(Color(0.60, 0.50, 0.42, 0.5), 0.5 * smoothstep(0.1, 0.4, skin_noise.get_noise_3d(u * 16.0, w * 5.0, 31.0)))
				for q: Vector3 in nicks:
					col = col.lerp(Color(0.80, 0.69, 0.49, 0.0), 0.85 * smoothstep(0.55, 0.9, exp(-(pow(u - q.x, 2.0) * 0.5 + pow(w - q.y, 2.0)) / (q.z * q.z * 0.35))))      # pale flesh
				return shade(col, 0.80 + 0.22 * absf(sin((u * 2.0 - 1.0) * PI * 2.5 + 0.6 * sin(w * 9.0 + ph))) + 0.25 * grit)
			return shade(col, 0.72 + 0.36 * absf(sin((u * 2.0 - 1.0) * PI * 2.5)))
		skin(20 if not far else 6, 20 if not far else 5, at_, tone, 0.0, Vector3(0, -0.3, 0))
		for s: float in ([-1.0, 1.0] if bare and not far else []):      # a tail at either end, as a beet has, snapped off somewhere
			var p: Vector3 = at_.call(0.5, 0.5 + 0.47 * s)
			var l := rng.randf_range(0.06, 0.20)
			cord([p - Vector3(0, 0.01, s * 0.03), p + Vector3(bent * 0.08, 0.02, s * l * 0.5), p + Vector3(bent * 0.25, -0.02 + rng.randfn(0, 0.03), s * l)], 0.026, 0.005, Color(0.52, 0.43, 0.35, 0.2), 6)
		if bare:
			for k in 5:
				for s: float in [-1.0, 1.0]:
					if rng.randf() < 0.25:
						continue
					var p: Vector3 = at_.call(0.5 + s * 0.11, 0.2 + k * 0.15 + rng.randfn(0, 0.02))
					cord([p - Vector3(0, 0.02, 0), p + Vector3(s * 0.03, 0.02, 0), p + Vector3(s * 0.05 + rng.randfn(0, 0.02), 0.03 + pow(rng.randf(), 2.0) * 0.13, rng.randfn(0, 0.03))], 0.022, 0.010, Color(0.52, 0.45, 0.30, 0.3), 4)
			return
		# its prow: every root sends one pale scroll up out of its stem, as tall as its ribs and taller, and never leaves on it
		for s: float in ([1.0] if kind != 2 else [1.0, -1.0]):
			var p: Vector3 = at_.call(0.5, 0.5 + 0.42 * s)
			var z := (high / 0.26) * rng.randf_range(0.92, 1.18) * (0.72 if s < 0.0 else 1.0)
			var line := [p - Vector3(0, 0.06, 0.03 * s), p + Vector3(0.0, 0.16, 0.05 * s) * z, p + Vector3(0.01, 0.56, 0.15 * s) * z]
			var turns := 1.45 if not far else 1.0
			var many := 32 if not far else 6
			for q in many + 1:
				var f := float(q) / many
				var a := f * turns * TAU
				var rad := 0.135 * pow(1.0 - 0.80 * f, 1.15)
				line.append(p + Vector3(0.01 + 0.05 * f * (1.0 if kind % 2 else -1.0), 0.86 + sin(a) * rad, (0.035 + cos(a) * rad) * s) * z)
			if not far:      # no corners where it grows fast
				var round_ := []
				for q in line.size() - 1:
					var p0: Vector3 = line[maxi(q - 1, 0)]
					var p3: Vector3 = line[mini(q + 2, line.size() - 1)]
					for w: float in ([0.0, 0.25, 0.5, 0.75] if q < 3 else [0.0]):
						round_.append((line[q] as Vector3).cubic_interpolate(line[q + 1], p0, p3, w))
				round_.append(line[-1])
				line = round_
			var pale := Color(0.80, 0.70, 0.55, 0.20).lerp(Color(0.74, 0.52, 0.45, 0.3), rng.randf() * 0.6)
			cord(line, 0.046 * z, 0.013 * z, pale, 12 if not far else 4, 0.0, 0.75, Color(0.43, 0.34, 0.28, 0.4), 5.0 if far else 17.0)
			if not far:
				for q in 7:      # seed cases along the outside of its bow, like rivets
					var f := 0.06 + q * 0.055
					var a := f * turns * TAU
					var rad := 0.135 * pow(1.0 - 0.80 * f, 1.15) + 0.030
					var on := p + Vector3(0.01 + 0.05 * f * (1.0 if kind % 2 else -1.0), 0.86 + sin(a) * rad, (0.035 + cos(a) * rad) * s) * z
					var out := Vector3(0, sin(a), cos(a) * s)
					var tip := (out + Vector3(rng.randfn(0, 0.25), 0.2, 0)).normalized()      # a case like a fat drop on a short neck, ribbed, its lip open when it has let go of its seed
					var red := Color(0.47, 0.23, 0.19, 0.2).lerp(Color(0.60, 0.40, 0.24, 0.2), rng.randf())
					var big := z * rng.randf_range(0.75, 1.25)
					cord([on - out * 0.004, on + out * 0.0035, on + out * 0.0045], 0.021 * z, 0.0135 * z, Color(0.52, 0.38, 0.30, 0.25), 8, 0.0, 2.0)      # out of a swollen socket
					on -= out * 0.004
					cord([on, on + tip * 0.010 * big, on + tip * 0.016 * big], 0.0055 * big, 0.0125 * big, shade(red, 0.70), 7)
					cord([on + tip * 0.016 * big, on + tip * 0.026 * big, on + tip * 0.033 * big], 0.0125 * big, 0.0135 * big, red, 7)
					cord([on + tip * 0.033 * big, on + tip * 0.043 * big, on + tip * 0.050 * big], 0.0135 * big, 0.0035 * big, shade(red, 1.15), 7, 0.0, 1.6)
		var pairs: int = ([5, 4, 6, 3][kind]) if not far else 3
		for k in pairs:
			var t := lerpf(-0.66, 0.66, (k + 0.5) / pairs)
			var size := (0.46 + 0.16 * sin((t * 0.5 + 0.5) * PI)) * (high / 0.26) * rng.randf_range(0.85, 1.12)
			for s: float in [-1.0, 1.0]:
				if rng.randf() < 0.20:
					if not far:      # one that the wind has taken: its stump
						var p: Vector3 = at_.call(0.5 + s * 0.11, clampf(t * 0.5 + 0.5 + rng.randfn(0, 0.05), 0.08, 0.92))
						cord([p - Vector3(s * 0.03, 0.05, 0), p + Vector3(s * 0.03, 0.02, 0), p + Vector3(s * 0.09, 0.05 + rng.randf() * 0.05, rng.randfn(0, 0.02))], 0.052, 0.021, Color(0.50, 0.41, 0.34, 0.4), 7)
					continue
				_rib(at_.call(0.5 + s * 0.11, clampf(t * 0.5 + 0.5 + rng.randfn(0, 0.055), 0.08, 0.92)), s, size * rng.randf_range(0.62, 1.22), t)

	## Pulled and washed, its ribs cut short.
	func keel(kind: int) -> void:
		keelroot(kind, true)

	## One of them: out from the keel, up, and in again at the tip, a row of small leaves along its back.
	func _rib(at: Vector3, s: float, size: float, t: float) -> void:
		var lean := Vector3(0, 0, t * 0.35 + rng.randfn(0, 0.20))
		var pts := []
		var parts := 4 if far else 10
		var own := rng.randf() * TAU
		var kink := 0.0 if far else rng.randf_range(0.02, 0.055)
		for q in parts + 1:
			var w := float(q) / parts
			pts.append(at + Vector3(s * size * (0.70 * sin(w * 2.5) + kink * sin(w * 7.0 + own)), size * (1.14 * pow(w, 1.35) + 0.5 * kink * sin(w * 9.0 + own * 2.0)), size * kink * 1.4 * sin(w * 5.5 + own)) + lean * w * size)
		var skin_ := Color(0.50, 0.40, 0.40, 0.7)
		if not far:      # out of the flesh of the root, thick where it leaves it
			var deep := Vector3(at.x * 0.2, at.y * 0.25, at.z)
			pts[0] = at + Vector3(s * 0.004, 0.006, 0)
			pts.push_front(at.lerp(deep, 0.35))
			pts.push_front(deep)
			cord(pts, rng.randf_range(0.050, 0.076), 0.005, skin_, 8, 0.0, 0.42, Color(0.50, 0.41, 0.34, 0.25))
			var root_ := Color(0.46, 0.38, 0.33, 0.5)      # the flesh of the root climbs a little way up it, in folds
			var run := ((pts[3] as Vector3) - (pts[2] as Vector3))
			var foot_: Vector3 = pts[2]
			var fat := rng.randf_range(0.056, 0.072)
			cord([deep.lerp(foot_, 0.45), foot_ + run * 0.02, foot_ + run * 0.20], fat * 1.35, fat * 0.80, root_, 9, 0.0, 0.8)
			cord([foot_ + run * 0.16, foot_ + run * 0.34, foot_ + run * 0.44], fat * 0.90, fat * 0.54, shade(root_, 0.86), 9, 0.0, 0.9)
			pts.pop_front()
			pts.pop_front()
		else:
			cord(pts, 0.02, 0.005, skin_, 3)
		for q in range(1 if not far else 2, parts + 1):
			var p: Vector3 = pts[q]
			if not far and rng.randf() < 0.10:
				continue      # eaten
			var run: Vector3 = (p - (pts[q - 1] as Vector3)).normalized()
			var w := float(q) / parts
			for side: float in [-1.0, 1.0]:
				var col := Color(0.34, 0.40, 0.27, 0.0).lerp(Color(0.58, 0.40, 0.27, 0.25), w * w * (0.40 if far else 0.95)) * rng.randf_range(0.86, 1.12) * (1.16 if far else 1.0)      # (from afar its green has to hold against the soil)
				col.a = 0.2
				var l := (0.19 if not far else 0.26) * size / 0.5 * (1.2 - 0.6 * w)
				if far:
					leaf(p, run * 0.7 + Vector3(s * 0.25, 0.1, side), Vector3(s, 0.8, 0), l * 1.1, l * 0.52, col, 0.15, 0.3 + 0.6 * w)
				else:
					_sliver(p, (run * rng.randf_range(0.45, 1.0) + Vector3(s * 0.25, rng.randf_range(-0.15, 0.3), side)).normalized(), Vector3(s, 0.8, 0), l * rng.randf_range(0.75, 1.35), col, 0.3 + 0.6 * w)

	## A narrow pointed leaf, hollow along its rib and curled at the tip, brown where the wind has burnt it.
	func _sliver(p: Vector3, dir: Vector3, up: Vector3, long: float, col: Color, loose: float) -> void:
		var side := dir.cross(up).normalized()
		var top := side.cross(dir).normalized()
		var curl := rng.randf_range(0.10, 0.75)
		var bend := rng.randf_range(-0.22, 0.22)
		var wide := long * rng.randf_range(0.13, 0.20)
		var burnt := Color(0.40, 0.27, 0.17, col.a)
		var burn := rng.randf_range(0.2, 1.0)
		skin(2, 4, func(u: float, w: float) -> Vector3:
			var x := (u * 2.0 - 1.0) * wide * pow(maxf(sin(PI * pow(lerpf(0.06, 1.0, w), 0.72)), 0.0), 0.8)
			return p + dir * long * (w - 0.25 * curl * w * w) + side * (x + bend * long * w * w) + top * (absf(x) * 0.6 - curl * long * 0.55 * w * w),
			func(u: float, w: float) -> Color: return shade(col, 0.64 + 0.48 * absf(u * 2.0 - 1.0)).lerp(burnt, burn * smoothstep(0.5, 1.0, w)), loose, p - top * 3.0)
