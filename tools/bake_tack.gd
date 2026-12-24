extends SceneTree
## Saddles for the hidden mounts, cut to fit: the cloth, saddle, flaps and girth
## are laid on the animal's own back, measured off its sculpted skin
## (models/mobs/<id>.res), so nothing floats and nothing sinks in. A saddle is
## made for a person, so it keeps its size however big the animal is.
## Run again after re-sculpting one of them (tools/sculpt/beasts_mount.py):
##     godot --headless --path . --script res://tools/bake_tack.gd [-- ids]
## Writes models/mounts/tack_<id>.res: surfaces cloth, trim, leather, metal in the
## rig's own units; meta "seat" = the middle of the saddle's top, "rump" = half
## the width behind it.

## Where the saddle sits (rig z), the size it is ridden at (MountCatalog), and how
## far the coat stands off the skin there (metres).
const FIT := {
	"aldervane": {"z": -0.55, "size": 2.3, "long": 0.86, "lift": 0.055},
	"azkar": {"z": -0.38, "size": 1.65, "long": 0.86, "lift": 0.03, "rope": 0.12, "rope_color": [0.20, 0.12, 0.08]},
	"hoarking": {"z": -0.02, "size": 1.45, "lift": 0.022},
	"umbrel": {"z": -0.08, "size": 1.7, "rope_color": [0.30, 0.28, 0.42]},
	"griffin": {"z": -0.30, "size": 1.55, "long": 0.86, "lift": 0.012},
	"drake": {"z": -0.36, "size": 1.6, "long": 0.86, "lift": 0.012},
}
const ANG := 72              # samples around the body
const HALF := 0.42           # metres of back measured before and behind the saddle's middle
const ROWS := 29

var tris: Array = []
var cy := 0.0
var s := 1.0
var z0 := 0.0
var coat := 0.0
var rad: Array = []          # [row][angle] -> how far out the skin is


func _initialize() -> void:
	var ids := OS.get_cmdline_user_args()
	for id: String in FIT:
		if ids.is_empty() or id in ids:
			_make(id)
	quit()


func _make(id: String) -> void:
	var f: Dictionary = FIT[id]
	s = f.size
	z0 = f.z
	coat = f.get("lift", 0.0)
	var mesh: ArrayMesh = load("res://models/mobs/%s.res" % id)
	_measure(mesh)
	var long: float = f.get("long", 1.0)
	var out := ArrayMesh.new()
	# A cloth with a deep pointed skirt.
	var cloth := func(u: float) -> float: return 0.50 + 0.16 * pow(1.0 - absf(u), 0.8)
	_grid(out, "cloth", 24, 40, 0.37 * long, cloth, func(u: float, v: float) -> float:
		return 0.016 * minf(1.0, 14.0 * minf(1.0 - absf(u), 1.0 - absf(v))) + 0.004)
	# Its hem.
	var hem: Array = []
	for k in 97:
		var t := 4.0 * k / 96.0
		var u := 0.0
		var v := 0.0
		if t < 1.0:
			u = -1.0 + 2.0 * t; v = 1.0
		elif t < 2.0:
			u = 1.0; v = 1.0 - 2.0 * (t - 1.0)
		elif t < 3.0:
			u = 1.0 - 2.0 * (t - 2.0); v = -1.0
		else:
			u = -1.0; v = -1.0 + 2.0 * (t - 3.0)
		hem.append(_at(u * 0.97 * 0.37 * long, v * 0.97 * float(cloth.call(u)), 0.018))
	_tube(out, "trim", [hem], 0.0085)
	# The saddle: a low pommel, a dip for the rider, a cantle behind, and flaps.
	var flap := func(u: float) -> float: return 0.17 + 0.27 * exp(-pow((u + 0.22) / 0.42, 4.0))
	var body := func(u: float, v: float) -> float:
		var across := v * float(flap.call(u))          # metres out from the spine
		var pad := 0.045 + 0.075 * smoothstep(-0.45, -0.92, u) + 0.105 * smoothstep(0.35, 0.95, u)
		var top := pad * exp(-pow(across / 0.17, 4.0))
		var edge := minf(1.0, 9.0 * minf(1.0 - absf(u), 1.0 - absf(v)))
		return 0.018 + (0.012 + top) * sqrt(maxf(edge, 0.0))
	_grid(out, "leather", 30, 44, 0.285 * long, flap, body)
	# Straps down to the stirrups, and the girth right round.
	var seat := _at(0.02, 0.0, 0.018 + 0.012 + 0.045)
	var legs := _legs(seat)
	var straps: Array = []
	for side: float in [-1.0, 1.0]:
		var line: Array = []
		for k in 11:
			line.append(_at(-0.06, side * lerpf(0.14, float(legs[2]) - 0.16, k / 10.0), 0.040))
		var foot: Vector3 = seat + (legs[1] as Vector3 + Vector3(0, 0.085, 0)) / s      # the iron hangs round the foot
		line.append(Vector3(foot.x * side, foot.y, foot.z))
		straps.append(line)
	var ring: Array = []
	for k in ANG + 1:
		ring.append(_around(-0.07, TAU * k / ANG, 0.012))
	_band(out, "leather", ring, 0.032)
	for line: Array in straps:
		_band(out, "leather", line, 0.016)
	var irons: Array = []
	var tips: Array = []
	for line: Array in straps:
		var end: Vector3 = line[-1]
		var iron: Array = []
		for k in 25:
			var a := TAU * k / 24.0
			var w := Vector3(0.0, cos(a) * 0.085 - 0.085, sin(a) * 0.07) / s
			w.y = maxf(w.y, -0.150 / s)
			iron.append(end + w)
		irons.append(iron)
	# A small grip of horn on the pommel.
	var grip := _at(-0.235 * long, 0.0, 0.12)
	tips.append([grip, grip + Vector3(0, 0.05, -0.012) / s, grip + Vector3(0, 0.085, -0.045) / s])
	_tube(out, "metal", irons, 0.0085)
	_tube(out, "trim", tips, 0.016)
	var wide := 0.0
	for a in ANG:
		wide = maxf(wide, float(rad[ROWS - 4][a]) * absf(sin(TAU * a / ANG)))
	out = _join(out)
	out.set_meta("seat", seat)
	out.set_meta("rump", wide)
	out.set_meta("legs", [legs[0], legs[1]])
	out.set_meta("reins", _neck_rope(mesh, f))
	var path := "res://models/mounts/tack_%s.res" % id
	ResourceSaver.save(out, path, ResourceSaver.FLAG_COMPRESS)
	print("%s  seat %.2f m up, %.2f m wide, %d surfaces" % [id, seat.y * s, wide * 2.0 * s, out.get_surface_count()])


## How a rider's right leg lies over this back: where knee and ankle are, in metres
## from the seat, and how far down the skin the foot is. Broad backs spread the
## knees, narrow ones let them hang (CharacterLook.astride).
func _legs(seat: Vector3) -> Array:
	var hip := Vector3(0.084, 0.01, 0.0)
	var knee := Vector3.ZERO
	var across := 0.10
	while across < 0.9:
		knee = (_at(-0.20, across, 0.085) - seat) * s
		if knee.distance_to(hip) >= 0.445:
			break
		across += 0.01
	knee = hip + (knee - hip).normalized() * 0.445
	var ankle := Vector3.ZERO
	while across < 1.6:
		ankle = (_at(-0.06, across, 0.075) - seat) * s
		if ankle.distance_to(knee) >= 0.43:
			break
		across += 0.01
	ankle.x = maxf(ankle.x, knee.x - 0.03)          # a shin hangs, it does not curl in under the belly
	ankle = knee + (ankle - knee).normalized() * 0.43
	return [knee, ankle, across]


## None of them has ever worn a bit. A braided rope lies round the neck instead,
## and its two ends come up to the rider's hands (scripts/mounts/mount_reins.gd):
## from the throat round one side, measured on the skin.
func _neck_rope(mesh: ArrayMesh, f: Dictionary) -> Dictionary:
	var at := {}
	var names: Array = []
	for e: Array in mesh.get_meta("pivots"):
		names.append(e[0])
		at[e[0]] = Vector3(e[2][0], e[2][1], e[2][2])
	if names[0] == "root" and not mesh.get_meta("shape").get("root_bone", false):
		names.remove_at(0)
	var from: Vector3 = at.neck
	var to: Vector3 = at.head
	var axis := (to - from).normalized()
	var here := from.lerp(to, float(f.get("rope", 0.35)))
	var up := (Vector3.UP - axis * axis.y).normalized()
	var on := []
	for i in mesh.get_surface_count():
		if mesh.surface_get_name(i) != "hide":
			continue
		var arr := mesh.surface_get_arrays(i)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var b: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := b.size() / v.size()
		for k in v.size():
			if absf((v[k] - here).dot(axis)) > 0.05:
				continue
			for j in per:
				if w[k * per + j] > 0.3 and String(names[b[k * per + j]]).begins_with("neck"):
					on.append(v[k] - here)
					break
	var pts := []
	for a: float in [PI, PI * 0.72, PI * 0.45, PI * 0.24]:
		var d := Vector3(sin(a), 0, 0) + up * cos(a)
		var far := 0.0
		for p: Vector3 in on:
			var q := p - axis * p.dot(axis)
			if q.length() > 0.001 and q.normalized().dot(d) > 0.95:
				far = maxf(far, q.length())
		var p := here + d * (far + (0.014 + float(f.get("lift", 0.0))) / s)
		pts.append(["neck", p.x, p.y, p.z])
	var end := _at(-0.20, 0.09, 0.09)
	return {"pts": pts, "end": [absf(end.x), end.y, end.z], "color": f.get("rope_color", [0.42, 0.33, 0.20]), "width": 0.013, "thick": 0.012}


# --- the animal's back ------------------------------------------------------------

func _measure(mesh: ArrayMesh) -> void:
	var names: Array = []
	for e: Array in mesh.get_meta("pivots"):
		if e[0] != "root":
			names.append(e[0])
		if e[0] == "body":
			cy = e[2][1]
	var trunk := names.find("body")
	var neck := names.find("neck")
	tris = []
	var reach := HALF / s + 0.05
	for i in mesh.get_surface_count():
		if mesh.surface_get_name(i) != "hide":
			continue
		var arr := mesh.surface_get_arrays(i)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var b: PackedInt32Array = arr[Mesh.ARRAY_BONES]
		var w: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
		var per := b.size() / v.size()
		for k in range(0, idx.size(), 3):
			var p := v[idx[k]]
			if absf(p.z - z0) > reach + 0.05:
				continue
			var own := 0.0
			for j in per:
				if b[idx[k] * per + j] in [trunk, neck]:
					own += w[idx[k] * per + j]
			if own > 0.6:
				tris.append([p, v[idx[k + 1]], v[idx[k + 2]]])
	rad = []
	for r in ROWS:
		var row: Array = []
		var from := Vector3(0, cy, z0 + lerpf(-HALF, HALF, r / (ROWS - 1.0)) / s)
		var near := tris.filter(func(t: Array) -> bool:
			return minf(t[0].z, minf(t[1].z, t[2].z)) <= from.z and maxf(t[0].z, maxf(t[1].z, t[2].z)) >= from.z)
		for a in ANG:
			var dir := Vector3(sin(TAU * a / ANG), cos(TAU * a / ANG), 0)
			var far := -1.0
			for t: Array in near:
				var hit: Variant = Geometry3D.ray_intersects_triangle(from, dir, t[0], t[1], t[2])
				if hit != null:
					far = maxf(far, from.distance_to(hit))
			row.append(far)
		for turn in 2:                       # where a leg joins there is no skin of the trunk
			for a in ANG:
				if row[a] < 0.0:
					var l := 1
					while row[posmod(a - l, ANG)] < 0.0 and l < ANG:
						l += 1
					var m := 1
					while row[(a + m) % ANG] < 0.0 and m < ANG:
						m += 1
					row[a] = lerpf(row[posmod(a - l, ANG)], row[(a + m) % ANG], float(l) / (l + m))
		rad.append(row)
	for pass_i in 3:                         # the middle of its neighbours, then smooth
		var next: Array = []
		for r in ROWS:
			var row: Array = []
			for a in ANG:
				var n: Array = []
				for dr in [-1, 0, 1]:
					for da in [-1, 0, 1]:
						n.append(rad[clampi(r + dr, 0, ROWS - 1)][posmod(a + da, ANG)])
				n.sort()
				row.append((n[3] + n[4] + n[5] + n[6]) / 4.0)
			next.append(row)
		rad = next


## The skin at `m` metres behind the saddle's middle, at angle `a` from the spine,
## `lift` metres off it.
func _around(m: float, a: float, lift: float) -> Vector3:
	var fr := clampf((m / HALF * 0.5 + 0.5) * (ROWS - 1), 0.0, ROWS - 1.001)
	var fa := fposmod(a / TAU, 1.0) * ANG
	var r := int(fr)
	var i := int(fa) % ANG
	var j := (i + 1) % ANG
	var d := lerpf(lerpf(rad[r][i], rad[r][j], fa - floorf(fa)), lerpf(rad[r + 1][i], rad[r + 1][j], fa - floorf(fa)), fr - r)
	d += (lift + coat * maxf(cos(a * 0.5), 0.0)) / s
	return Vector3(sin(a) * d, cy + cos(a) * d, z0 + m / s)


## The same, `across` metres along the skin from the spine.
func _at(m: float, across: float, lift: float) -> Vector3:
	var gone := 0.0
	var a := 0.0
	var step := 0.02 * signf(across)
	var last := _around(m, 0.0, 0.0)
	while gone < absf(across) and absf(a) < PI:
		a += step
		var p := _around(m, a, 0.0)
		var d := p.distance_to(last) * s
		if gone + d >= absf(across):
			a -= step * (1.0 - (absf(across) - gone) / maxf(d, 0.0001))
			break
		gone += d
		last = p
	return _around(m, a, lift)


# --- meshes --------------------------------------------------------------------------

## A sheet over the back: u along it (half length `long` metres), v across it.
func _grid(out: ArrayMesh, what: String, nu: int, nv: int, long: float, wide: Callable, thick: Callable) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in nu + 1:
		for j in nv + 1:
			var u := sin((2.0 * i / nu - 1.0) * PI * 0.5)     # closer rows at the edges
			var v := sin((2.0 * j / nv - 1.0) * PI * 0.5)
			var r := 1.0 - 0.10 * pow(absf(v), 8.0)             # rounded corners
			st.set_uv(Vector2(u, v))
			st.set_color(Color.WHITE)
			st.add_vertex(_at(u * r * long, v * float(wide.call(u)), float(thick.call(u, v))))
	for i in nu:
		for j in nv:
			var a := i * (nv + 1) + j
			for k: int in [a, a + 1, a + nv + 1, a + 1, a + nv + 2, a + nv + 1]:
				st.add_index(k)
	st.generate_normals()
	st.commit(out)
	out.surface_set_name(out.get_surface_count() - 1, what)


func _tube(out: ArrayMesh, what: String, lines: Array, r: float) -> void:
	for l: Array in lines:
		var rr: Array = []
		for p in l:
			rr.append(Vector2.ONE * r / s)
		_take(out, what, MountMesh.tube(l, rr, 7, [], Vector3.UP, Callable(), 1))


func _band(out: ArrayMesh, what: String, line: Array, half: float) -> void:
	var rr: Array = []
	for p in line:
		rr.append(Vector2(half, 0.007) / s)
	var up: Vector3 = (line[0] as Vector3) - Vector3(0, cy, (line[0] as Vector3).z)
	_take(out, what, MountMesh.tube(line, rr, 8, [], up, Callable(), 1))


func _take(out: ArrayMesh, what: String, m: ArrayMesh) -> void:
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(0))
	out.surface_set_name(out.get_surface_count() - 1, what)


## One surface for each material.
func _join(m: ArrayMesh) -> ArrayMesh:
	var by := {}
	for i in m.get_surface_count():
		var n := m.surface_get_name(i)
		if not by.has(n):
			by[n] = SurfaceTool.new()
			by[n].begin(Mesh.PRIMITIVE_TRIANGLES)
		(by[n] as SurfaceTool).append_from(m, i, Transform3D())
	var out := ArrayMesh.new()
	for n: String in by:
		(by[n] as SurfaceTool).commit(out)
		out.surface_set_name(out.get_surface_count() - 1, n)
	return out
