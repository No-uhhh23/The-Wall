extends SceneTree
## Grows the men's hairstyles and beards out of lens-shaped locks and saves them
## as models/people/hair_men_<name>.res and beard_<name>.res (surface UVs fit the
## VRoid hair texture: across the lock, root to tip down it). VrmBody wears them
## on the head pivot, dyed like any other hair. No bones, no springs: one mesh,
## one draw.
##
## Space: the base_male.vrm model's own (metres, +Z out of the face), minus the head bone.
## Run: godot --headless --path . --script res://tools/sculpt/men_hair.gd [-- name,name]

const OUT := "res://models/people/"
const HEAD := Vector3(0, 1.682, 0.001)
## The skull under the hair, measured off the base model.
const C := Vector3(0, 0.082, -0.036)
const R := Vector3(0.088, 0.108, 0.101)
const BROW := 0.107   # the forehead's own depth, in place of R.z

var rng := RandomNumberGenerator.new()
var st: SurfaceTool
var tris := 0
var flat_v := Vector2(0.04, 0.92)   # where on the texture a lock starts, and how much of it it spans


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var only: PackedStringArray = args[0].split(",") if args.size() > 0 else PackedStringArray()
	var styles := {"hair_men_swept": swept, "hair_men_undercut": undercut, "hair_men_topknot": topknot,
		"hair_men_mane": mane, "hair_men_crest": crest, "hair_men_tail": tail, "hair_men_spikes": spikes,
		"hair_hooded": hooded,
		"beard_short": beard.bind("short"), "beard_full": beard.bind("full"), "beard_long": beard.bind("long"),
		"beard_goatee": beard.bind("goatee")}
	if only.is_empty() or "beard_shade" in only:
		beard_shade()
	for key: String in styles:
		if not only.is_empty() and not key in only:
			continue
		rng.seed = key.hash()
		tris = 0
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		(styles[key] as Callable).call()
		st.index()
		var mesh := st.commit()
		ResourceSaver.save(mesh, OUT + key + ".res", ResourceSaver.FLAG_COMPRESS)
		print(key, " ", tris, " triangles")
	OS.kill(OS.get_process_id())   # a plain quit() can hang for minutes in the cloud


# --- the skull --------------------------------------------------------------

## A direction from the skull's middle. az: 0 face, 90 its left ear, 180 back. el: 90 crown.
func way(az: float, el: float) -> Vector3:
	var a := deg_to_rad(az)
	var e := deg_to_rad(el)
	return Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e))


func on_skull(d: Vector3, off := 0.0) -> Vector3:
	var r := _r(d.z)
	return C + d * r + (d / r).normalized() * off


func _r(z: float) -> Vector3:
	return Vector3(R.x, R.y, BROW if z > 0.0 else R.z)


func normal_at(p: Vector3) -> Vector3:
	var r := _r(p.z - C.z)
	return ((p - C) / (r * r)).normalized()


# --- locks --------------------------------------------------------------------

## One combed lock: it walks over the skull from `from` (a way()) toward `go`, bent
## toward `then` as it goes, riding above the skin. o: len, w (half width), thick,
## off (height at the root), vol (extra height in the middle: volume), flick (extra at
## the tip), wave (metres of sway), tip (0 blunt .. 1 needle), taper (1 a blade .. 3 a leaf), seg.
## Below the ears it hangs straight, standing further off to clear neck and collar.
func lock(from: Vector3, go: Vector3, o: Dictionary, then := Vector3.INF) -> void:
	var seg: int = o.get("seg", 8)
	var step: float = float(o.get("len", 0.12)) * rng.randf_range(0.9, 1.12) / seg
	var off: float = o.get("off", 0.004)
	var vol: float = float(o.get("vol", 0.0)) * rng.randf_range(0.8, 1.15)
	var flick: float = float(o.get("flick", 0.0)) * rng.randf_range(0.4, 1.4)
	var wave: float = o.get("wave", 0.0)
	var ph := rng.randf() * TAU
	if then == Vector3.INF:
		then = go
	var s := on_skull(from)
	var n := normal_at(s)
	var pts := PackedVector3Array()
	var hang := 0.0
	for i in seg + 1:
		var t := float(i) / seg
		var h := off * smoothstep(-0.25, 0.15, t) + vol * sin(PI * pow(clampf(t * 0.86 + 0.08, 0.0, 1.0), 0.8)) + flick * t * t * t + hang * 0.42
		var d := go.lerp(then, t)
		d = (d - n * d.dot(n)).normalized()
		pts.append(s + n * h + d.cross(n) * sin(ph + t * 8.0) * wave * t)
		s += d * step
		if s.y < C.y - 0.045 and n.y < 0.05:   # off the skull: hang
			hang += step
			n = Vector3(n.x, 0.0, n.z).normalized()
		else:
			var q := (s - C) / _r(s.z - C.z)
			s = C + q.normalized() * _r(s.z - C.z)
			n = normal_at(s)
	path_lock(pts, o)


## A spike: leaves the head along its own direction and bends toward `to`.
func spike(from: Vector3, dir: Vector3, to: Vector3, o: Dictionary) -> void:
	var seg: int = o.get("seg", 6)
	var step: float = float(o.get("len", 0.08)) * rng.randf_range(0.88, 1.14) / seg
	var p := on_skull(from, -0.002)
	var d := dir.normalized()
	var pts := PackedVector3Array()
	for i in seg + 1:
		pts.append(p)
		p += d * step
		d = d.lerp(to.normalized(), 0.6 / seg).normalized()
	path_lock(pts, o)


## A lens-section lock along a path; its flat side faces away from the skull.
func path_lock(pts: PackedVector3Array, o: Dictionary) -> void:
	var w0: float = float(o.get("w", 0.014)) * rng.randf_range(0.85, 1.15)
	var th0: float = o.get("thick", 0.3)
	var tip: float = o.get("tip", 1.0)
	var root_w: float = o.get("root", 0.6)
	var u0 := rng.randf()
	var n := pts.size() - 1
	var rows := []
	var last_out := Vector3.ZERO
	var rim := [[-1.0, 0.0], [-0.42, 1.0], [0.42, 1.0], [1.0, 0.0], [0.0, -0.6]]
	if o.get("sides", 5) == 3:   # a beard's hair: a ridge is enough
		rim = [[-1.0, 0.0], [0.0, 1.0], [1.0, 0.0]]
	for i in n + 1:
		var t := float(i) / n
		var d := (pts[mini(i + 1, n)] - pts[maxi(i - 1, 0)]).normalized()
		var out: Vector3 = o.get("out", Vector3.ZERO)
		if o.has("mid"):
			out = (pts[i] - (o.mid as Vector3)).normalized()
		elif out == Vector3.ZERO:
			out = normal_at(pts[i])
		out = (out - d * out.dot(d))
		out = out.normalized() if out.length() > 0.2 else last_out
		if last_out != Vector3.ZERO:
			out = (last_out.lerp(out, 0.55)).normalized()
		out = (out - d * out.dot(d)).normalized()
		last_out = out
		var side := d.cross(out).normalized()
		var w := w0 * lerpf(root_w, 1.0, smoothstep(0.0, 0.3, t)) * (1.0 - tip * pow(t, float(o.get("taper", 2.6))))
		w = maxf(w, 0.0004)
		var h := w * th0
		var row := []
		# five points round: two edges, two on the outer hump, one inside
		for e in rim:
			var at: Vector3 = pts[i] + side * w * float(e[0]) + out * h * float(e[1])
			var nm := (side * float(e[0]) * 0.75 + out * float(e[1]) + out * (0.25 if float(e[1]) >= 0.0 else 0.0)).normalized()
			row.append([at, nm, Vector2(u0 + float(e[0]) * w * 9.0, flat_v.x + t * flat_v.y)])
		rows.append(row)
	for i in n:
		for k in rim.size():
			var k2 := (k + 1) % rim.size()
			_quad(rows[i][k], rows[i][k2], rows[i + 1][k2], rows[i + 1][k])


func _quad(a: Array, b: Array, c: Array, d: Array) -> void:
	for v: Array in [a, c, b, a, d, c]:   # Godot: clockwise is the front
		st.set_normal(v[1])
		st.set_uv(v[2])
		st.add_vertex(v[0])
	tris += 2


func jit(a: float) -> float:
	return rng.randf_range(-a, a)


## A skin of flat locks so no scalp shows between the big ones.
func under(az0: float, az1: float, el0: float, el1: float, go: Callable, o: Dictionary) -> void:
	var el := el0
	while el <= el1:
		var step := 14.0 / maxf(cos(deg_to_rad(el)), 0.25)
		var az := az0
		while az <= az1:
			var d := way(az + jit(4), el + jit(3))
			lock(d, go.call(d), o)
			az += step
		el += 17.0


## Where hair starts over the middle of the brow. Was 18: every combed-back style had a tall, bare forehead (Noah, Dec 30).
const FRONT := 8.0


## How low the hair starts, by angle round the head (degrees up from the equator).
func hairline(az: float) -> float:
	var a := absf(az)
	if a < 44.0:
		return FRONT + sin(deg_to_rad(a * 4.0)) * 3.0   # a slight peak in the middle
	return lerpf(FRONT, -8.0, smoothstep(44.0, 86.0, a))


func d_x(az: float) -> float:
	return sin(deg_to_rad(az))


# --- styles ---------------------------------------------------------------------

const BACK := Vector3(0, 0.1, -1.0)
const DOWN := Vector3(0, -1.0, -0.12)


func _nape(d: Vector3) -> Vector3:
	return Vector3(-d.x * 0.25, -1.0, -0.1)


## Swept back off the brow in thick, wind-blown locks that kick up at the ends.
func swept() -> void:
	under(-52, 52, FRONT + 5.0, FRONT + 24.0, func(_d: Vector3) -> Vector3: return Vector3(0, 1.0, -0.4), {"len": 0.07, "w": 0.021, "off": 0.005})      # no skin between the locks over the brow
	under(-70, 70, 40, 80, func(_d: Vector3) -> Vector3: return BACK, {"len": 0.12, "w": 0.021, "off": 0.006})
	under(82, 278, -30, 62, _nape, {"len": 0.07, "w": 0.02, "off": 0.005})
	for k in 13:
		var a := lerpf(-80.0, 80.0, k / 12.0)
		lock(way(a + jit(2), hairline(a)), Vector3(d_x(a) * 0.5 + 0.15, 0.4, -1.0),
			{"len": 0.18, "w": 0.0165, "off": 0.007, "vol": 0.026 * (1.0 - absf(a) / 130.0), "flick": 0.018, "seg": 10, "thick": 0.42}, Vector3(0.1, -0.35, -1.0))
	for k in 9:
		var a := lerpf(-100.0, 100.0, k / 8.0)
		lock(way(a + jit(4), 60), Vector3(d_x(a) * 0.3, 0.1, -1.0),
			{"len": 0.16, "w": 0.0185, "off": 0.012, "vol": 0.016, "flick": 0.026, "seg": 9, "thick": 0.42}, Vector3(0.1, -0.6, -1.0))
	for k in 10:
		var a := lerpf(98.0, 262.0, k / 9.0)
		for el: float in [56.0, 26.0, 0.0]:
			lock(way(a + jit(5), el + jit(4)), Vector3(d_x(a) * 0.15, -1.0, -0.3),
				{"len": 0.09, "w": 0.0175, "off": 0.009, "vol": 0.008, "flick": 0.028, "thick": 0.42})
	for s: float in [-1.0, 1.0]:   # over the ears
		for k in 4:
			lock(way(s * (72 + k * 10), 22 - k * 5), Vector3(0, -0.25, -1.0),
				{"len": 0.11, "w": 0.0135, "off": 0.008, "vol": 0.004, "flick": 0.014})


## Shaved sides, a heavy top rolled up off the brow and over to one side.
func undercut() -> void:
	var over := Vector3(-0.75, 0.25, -0.75)
	under(-60, 60, 42, 80, func(_d: Vector3) -> Vector3: return over, {"len": 0.09, "w": 0.021, "off": 0.007})
	under(115, 245, 46, 80, _nape, {"len": 0.06, "w": 0.02, "off": 0.006})
	for k in 13:
		var a := lerpf(-46.0, 50.0, k / 12.0)
		var full := 1.0 - absf(a - 22.0) / 95.0
		lock(way(a + jit(2), hairline(a) + 1.0), Vector3(-0.35, 0.9, -0.5),
			{"len": 0.155, "w": 0.0175, "off": 0.007, "vol": 0.036 * full, "flick": 0.006, "seg": 10, "thick": 0.45}, Vector3(-1.0, -0.4, -0.8))
	for k in 9:
		var a := lerpf(-70.0, 95.0, k / 8.0)
		lock(way(a + jit(3), 58), Vector3(-0.5, 0.2, -1.0),
			{"len": 0.14, "w": 0.0185, "off": 0.012, "vol": 0.02, "flick": 0.008, "seg": 9, "thick": 0.42}, Vector3(-0.7, -0.6, -1.0))
	for k in 12:   # ends over the crown
		var a := lerpf(108.0, 252.0, k / 11.0)
		lock(way(a + jit(4), 60 + jit(4)), Vector3(d_x(a) * 0.2, -1.0, -0.2),
			{"len": 0.07, "w": 0.0165, "off": 0.009, "vol": 0.008, "flick": 0.012, "thick": 0.4})


## What shows of long hair in the opening of a hood (Vesper): parted a little left of the middle, drawn
## aside over the brow in full locks that fall past the temples to the jaw. Nothing further back.
func hooded() -> void:
	const PART := 9.0
	for k in 3:              # along the parting itself
		var way_back := PackedVector3Array()
		for i in 7:
			way_back.append(on_skull(way(PART + (k - 1) * 5.0, 20.0 + i * 11.0), 0.012))
		path_lock(_bend(way_back, 10), {"w": 0.009, "thick": 0.2, "taper": 6.0})
	for s: float in [-1.0, 1.0]:
		for layer in 2:      # flat ones underneath, so no scalp shows, then the full ones
			for k in 8:      # from the parting, the lowest nearest the brow
				var t := k / 7.0
				var off := (0.013 if layer == 0 else 0.019 + 0.003 * t)      # Vesper's brow is rounder than the skull above
				var fall := rng.randf_range(-0.012, 0.012) - 0.018 * absf(sin(k * 2.3))
				var pts := PackedVector3Array([
					on_skull(way(PART - s * 3.0, lerpf(20.0, 84.0, t)), off * 0.8),
					on_skull(way(PART * 0.5 + s * 16.0, lerpf(15.0, 56.0, t) + jit(3)), off + 0.004 + (jit(0.002) if layer else 0.0)),
					on_skull(way(s * (36.0 + 12.0 * t), lerpf(3.0, 17.0, t) + jit(2)), off + 0.003),
					Vector3(s * lerpf(0.063, 0.080, t), 0.052 + 0.012 * t, lerpf(0.072, 0.034, t)),
					Vector3(s * lerpf(0.062, 0.077, t), 0.002, lerpf(0.074, 0.040, t)),
					Vector3(s * lerpf(0.052, 0.068, t), -0.050 + fall, lerpf(0.080, 0.054, t))])
				path_lock(_bend(pts, 18), {"w": (0.017 if layer == 0 else lerpf(0.0095, 0.0155, t)), "thick": 0.25 if layer == 0 else 0.5, "taper": 3.4, "root": 0.55})
		for k in 4:          # shorter ones that fall over the brow and turn aside
			var t := k / 3.0
			var x := s * lerpf(0.016, 0.052, t) + 0.006
			path_lock(_bend(PackedVector3Array([
				on_skull(way(PART - s * 2.0 + s * lerpf(0.0, 12.0, t), lerpf(66.0, 46.0, t)), 0.021),
				on_skull(way(PART * 0.8 + s * lerpf(4.0, 28.0, t), lerpf(30.0, 21.0, t)), 0.027),
				Vector3(x, 0.092 - 0.004 * k, lerpf(0.094, 0.080, t)),
				Vector3(x + s * 0.007, 0.066 - 0.007 * k + jit(0.004), lerpf(0.098, 0.086, t)),
				Vector3(x + s * 0.017, 0.048 - 0.014 * k + jit(0.004), lerpf(0.096, 0.086, t))]), 14),
				{"w": lerpf(0.0095, 0.0075, t), "thick": 0.5, "taper": 2.6, "root": 0.75})
		for k in 2:          # thin loose ones over the cheek
			path_lock(_bend(PackedVector3Array([
				on_skull(way(PART + s * (6.0 + k * 8.0), 21.0 + k * 5.0), 0.022),
				on_skull(way(s * (30.0 + k * 5.0), 8.0 - k * 2.0), 0.024),
				Vector3(s * (0.054 + 0.004 * k), 0.040, 0.088 - 0.006 * k),
				Vector3(s * (0.051 + 0.006 * k), -0.008, 0.088 - 0.006 * k),
				Vector3(s * (0.040 + 0.010 * k), -0.040 - 0.022 * k, 0.092 - 0.006 * k)]), 16), {"w": 0.0045, "thick": 0.5, "taper": 2.4})


## A smooth way through a few points.
func _bend(through: PackedVector3Array, seg: int) -> PackedVector3Array:
	var curve := Curve3D.new()
	var n := through.size()
	for i in n:
		var along := (through[mini(i + 1, n - 1)] - through[maxi(i - 1, 0)]) / 6.0
		curve.add_point(through[i], -along, along)
	var pts := PackedVector3Array()
	for i in seg + 1:
		pts.append(curve.sample_baked(curve.get_baked_length() * i / seg, true))
	return pts


## Runs a lock over the skull from a root to a point where hair is tied.
func tied(from_d: Vector3, to: Vector3, off: float, puff: float, o: Dictionary) -> void:
	var pts := PackedVector3Array()
	var from := on_skull(from_d)
	for i in 11:
		var t := i / 10.0
		var q := (from.lerp(to, t) - C) + Vector3.UP * (float(o.get("over", 0.0)) * sin(t * PI))
		var on := C + (q / _r(q.z)).normalized() * _r(q.z)
		var p := on + normal_at(on) * (off * smoothstep(-0.2, 0.2, t) + puff * sin(t * PI))
		pts.append(p.lerp(to, smoothstep(0.75, 1.0, t)))
	path_lock(pts, o)


## Pulled back into a knot at the crown over shaved sides; a warrior's topknot.
func topknot() -> void:
	var knot_d := way(180, 52)
	var knot := on_skull(knot_d, 0.016)
	for ring: Array in [[0.0, 30], [20.0, 20]]:
		for k in int(ring[1]):
			var a := wrapf(360.0 * k / float(ring[1]) + jit(2), -180, 180)
			var base := maxf(hairline(a), 5.0)
			tied(way(a, minf(base + float(ring[0]), 80.0)), knot, 0.006, 0.006, {"w": 0.0125, "tip": 0.5, "root": 0.75, "thick": 0.36})
	var up := (normal_at(knot) + Vector3.UP * 0.35).normalized()
	var sx := Vector3.RIGHT
	var sy := up.cross(sx).normalized()
	for ring: Array in [[0.0, 10], [0.5, 8]]:
		for k in int(ring[1]):   # the knot: locks wound round
			var pts := PackedVector3Array()
			var a0 := TAU * k / float(ring[1])
			for i in 9:
				var t := i / 8.0
				var a := a0 + t * 2.6
				var r := (0.032 - float(ring[0]) * 0.012) * sin(PI * (0.14 + t * 0.76))
				pts.append(knot + (sx * cos(a) + sy * sin(a)) * r + up * (0.002 + t * 0.042 + float(ring[0]) * 0.008))
			path_lock(pts, {"w": 0.0125, "tip": 0.35, "thick": 0.55, "root": 0.8, "mid": knot + up * 0.02})
	for k in 6:   # ends that got out of it
		var a := TAU * k / 6.0 + jit(0.3)
		var d := ((sx * cos(a) + sy * sin(a)) * 0.8 + up * 0.6).normalized()
		var pts := PackedVector3Array()
		var p := knot + up * 0.03
		for i in 6:
			pts.append(p)
			p += d * 0.0095
			d = (d + Vector3(0, -0.3, -0.12)).normalized()
		path_lock(pts, {"w": 0.0065, "thick": 0.5})


## A lion's mane: thick waves thrown back from the brow and down to the shoulders.
func mane() -> void:
	under(-52, 52, FRONT + 5.0, FRONT + 24.0, func(_d: Vector3) -> Vector3: return Vector3(0, 1.0, -0.4), {"len": 0.07, "w": 0.021, "off": 0.005})      # no skin between the locks over the brow
	under(-70, 70, 40, 80, func(_d: Vector3) -> Vector3: return BACK, {"len": 0.12, "w": 0.022, "off": 0.007})
	under(82, 278, -28, 62, _nape, {"len": 0.12, "w": 0.022, "off": 0.007})
	for k in 15:
		var a := lerpf(-84.0, 84.0, k / 14.0)
		var side := signf(a + 0.01)
		lock(way(a + jit(2), hairline(a)), Vector3(side * 0.35 + d_x(a) * 0.4, 0.5, -1.0),
			{"len": 0.3, "w": 0.0175, "off": 0.009, "vol": 0.026 * (1.0 - absf(a) / 170.0), "flick": 0.02, "seg": 14, "thick": 0.45, "wave": 0.009}, Vector3(0, -1.3, -0.4))
	for k in 11:
		var a := lerpf(-105.0, 105.0, k / 10.0)
		lock(way(a + jit(4), 60), Vector3(d_x(a) * 0.8, 0.1, -1.0),
			{"len": 0.28, "w": 0.019, "off": 0.015, "vol": 0.02, "flick": 0.02, "seg": 13, "thick": 0.45, "wave": 0.009}, Vector3(d_x(a) * 0.2, -1.4, -0.3))
	for k in 13:
		var a := lerpf(94.0, 266.0, k / 12.0)
		for el: float in [34.0, 4.0]:
			lock(way(a + jit(4), el), Vector3(0, -1.0, -0.1),
				{"len": 0.15 + el * 0.0013, "w": 0.0195, "off": 0.012, "vol": 0.01, "flick": 0.026, "seg": 10, "thick": 0.42, "wave": 0.008})


## A crest of blades from brow to nape between shaved sides.
func crest() -> void:
	for row: Array in [[-1.0, 0.7], [1.0, 0.7], [-0.45, 0.9], [0.45, 0.9], [0.0, 1.0]]:
		var n := 15
		for k in n:
			var t := (k + (0.5 if absf(row[0]) == 0.45 else 0.0)) / n
			var ang := deg_to_rad(lerpf(16.0, 196.0, t))
			var d := Vector3(float(row[0]) * 0.27, sin(ang), cos(ang)).normalized()
			var n0 := normal_at(on_skull(d))
			var tall := (0.066 + 0.018 * sin(t * PI)) * float(row[1]) * lerpf(1.0, 0.75, smoothstep(0.6, 1.0, t))
			var lean := Vector3(-float(row[0]) * 0.25 + jit(0.06), 0.1, -0.75) if t < 0.62 else Vector3(-float(row[0]) * 0.2, -0.55, -0.45)
			spike(d, n0 + lean * 0.45, n0 * 0.55 + lean, {"len": tall * 1.4, "w": 0.016, "thick": 0.55, "root": 1.0, "taper": 1.35, "out": Vector3(signf(row[0] + 0.001) * 0.9, 0.35, 0.3)})


## Swept from a side part into a low tie at the nape, two forelocks loose.
func tail() -> void:
	var tie := C + Vector3(0, -0.062, -0.106)
	for ring: Array in [[0.0, 30], [19.0, 20], [38.0, 10]]:
		for k in int(ring[1]):
			var a := wrapf(360.0 * k / float(ring[1]) + jit(2), -180, 180)
			var base := hairline(a) if absf(a) < 86.0 else lerpf(-6.0, -34.0, smoothstep(86.0, 170.0, absf(a)))
			tied(way(a, minf(base + float(ring[0]), 82.0)), tie, 0.007 + float(ring[0]) * 0.0001, 0.009 + float(ring[0]) * 0.00012,
				{"w": 0.0155, "tip": 0.6, "root": 0.8, "thick": 0.36,
				"over": 0.13 * maxf(cos(deg_to_rad(a)), 0.0)})   # the front goes over the crown, not down the face
	for k in 14:   # the tail, over the collar and down the back
		var a := TAU * k / 14.0
		var pts := PackedVector3Array()
		var reach := rng.randf_range(0.8, 1.1)
		for i in 12:
			var t := i / 11.0
			var fat := 0.011 + 0.017 * sin(t * PI) * (1.0 - t * 0.4)
			var c := tie + Vector3(sin(t * 5.0) * 0.006, -t * 0.2 * reach + 0.012 * sin(t * PI), -0.066 * sin(minf(t * 1.9, 1.0) * PI * 0.5))
			pts.append(c + Vector3(cos(a), 0, sin(a) * 0.8) * fat)
		path_lock(pts, {"w": 0.011, "thick": 0.5, "root": 0.8, "out": Vector3(cos(a), 0, sin(a))})
	for s: float in [-1.0, 1.0]:   # forelocks framing the face
		for k in 3:
			lock(way(s * (10 + k * 9), 37 + k * 2), Vector3(s * 1.0, 0.25, 0.2),
				{"len": 0.15 - k * 0.016, "w": 0.0105, "off": 0.013, "vol": 0.02 - k * 0.003, "flick": 0.004, "seg": 11, "thick": 0.45}, Vector3(s * 0.25, -1.5, 0.05))


## Bold spikes thrown back, with a jagged fringe.
func spikes() -> void:
	under(-75, 75, 42, 80, func(_d: Vector3) -> Vector3: return BACK, {"len": 0.08, "w": 0.022, "off": 0.007})
	under(78, 282, -26, 62, _nape, {"len": 0.06, "w": 0.021, "off": 0.006})
	for k in 9:   # fringe, falling over the brow
		var a := lerpf(-60.0, 60.0, k / 8.0)
		lock(way(a + jit(3), 54), Vector3(d_x(a) * 0.7 + 0.25, -0.6, 1.0),
			{"len": 0.094 + jit(0.01), "w": 0.0155, "off": 0.013, "vol": 0.012, "flick": 0.006, "thick": 0.42}, Vector3(d_x(a) * 0.5 + 0.35, -1.0, 0.3))
	for s: float in [-1.0, 1.0]:   # and before the ears
		for k in 2:
			lock(way(s * (70 + k * 11), 24), Vector3(s * 0.1, -1.0, 0.15 - k * 0.3), {"len": 0.08, "w": 0.012, "off": 0.009, "vol": 0.005, "flick": 0.008})
	for row: Array in [[72.0, 7, 0.1], [50.0, 13, 0.115], [26.0, 11, 0.105], [2.0, 10, 0.085], [-22.0, 8, 0.06]]:
		var el: float = row[0]
		for k in int(row[1]):
			var a := (360.0 * k / float(row[1])) if el > 60.0 else lerpf(72.0, 288.0, k / float(int(row[1]) - 1))
			var d := way(a + jit(6), el + jit(4))
			var n := normal_at(on_skull(d))
			var to := Vector3(d.x * 0.35, 0.45 if el > 40.0 else -0.35, -1.0)
			spike(d, n * 0.55 + to * 0.75, to, {"len": float(row[2]) * rng.randf_range(0.8, 1.15), "w": 0.0215, "thick": 0.5, "root": 1.0, "taper": 1.25, "out": n + Vector3(0, 0.3, 0)})


# --- beards ---------------------------------------------------------------------

## The face skin's arrays on the base model.
func _face_surfaces() -> Array:
	var got: Array = load("res://scripts/characters/vrm_body.gd")._load("res://models/people/base_male.vrm")
	var out := []
	for mi: MeshInstance3D in (got[0] as Node3D).find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var m := mi.get_active_material(i)
			if m and m.resource_name.contains("Face_00_SKIN"):
				out.append(mi.mesh.surface_get_arrays(i))
	return out


## Beards grow off the face itself: roots are picked on the model's skin, and
## every strand is combed over it. A strand left to hang straight sinks into the
## jaw where it curves away, and only the painted shade would show.
func beard(kind: String) -> void:
	flat_v = Vector2(0.62, 0.3)   # the plain part of the texture: no shine band across the chin
	var pts := PackedVector3Array()
	var nms := PackedVector3Array()
	var faces := PackedVector3Array()
	for arr: Array in _face_surfaces():
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			for k in 3:
				faces.append(v[ix[t + k]] - HEAD)
			var area := (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]]).length() * 0.5
			for k in maxi(1, int(area * 500000.0)):
				var a := rng.randf()
				var b := rng.randf()
				if a + b > 1.0:
					a = 1.0 - a
					b = 1.0 - b
				var p := v[ix[t]] * (1.0 - a - b) + v[ix[t + 1]] * a + v[ix[t + 2]] * b - HEAD
				if _bearded(p, kind):
					pts.append(p)
					nms.append((n[ix[t]] * (1.0 - a - b) + n[ix[t + 1]] * a + n[ix[t + 2]] * b).normalized())
	var skin := TriangleMesh.new()
	skin.create_from_faces(faces)
	# thin to an even spread
	var order := range(pts.size())
	for i in range(order.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var h: int = order[i]
		order[i] = order[k]
		order[k] = h
	var kept: Array[int] = []
	var gap: float = {"short": 0.0035, "full": 0.0040, "long": 0.0043, "goatee": 0.0027}[kind]
	for i: int in order:
		var near := gap * lerpf(0.8, 1.0, _depth(pts[i], kind))
		if kept.all(func(k: int) -> bool: return pts[k].distance_squared_to(pts[i]) > near * near):
			kept.append(i)
	var loft: float = {"short": 0.0022, "full": 0.0062, "long": 0.0085, "goatee": 0.0036}[kind]
	for i in kept:
		var p := pts[i]
		var n := nms[i]
		var lip := _moustache(p)
		var low := smoothstep(-0.01, -0.055, p.y)
		var front := smoothstep(-0.01, 0.045, p.z)
		var length := 0.013
		var go := Vector3(p.x * 4.0, -1.0, 0.1)
		if kind == "full":
			length = lerpf(0.017, 0.040, low * front)
			go = Vector3(-p.x * 3.0, -1.0, 0.15)
		elif kind == "long":
			length = lerpf(0.018, 0.095, low * front)
			go = Vector3(-p.x * 9.0, -1.0, 0.1)
		elif kind == "goatee":
			length = lerpf(0.010, 0.030, low)
			go = Vector3(-p.x * 14.0, -1.0, 0.15)
		if lip:   # combed away from the middle, over the lip and past its corners
			length = {"short": 0.010, "full": 0.017, "long": 0.022, "goatee": 0.012}[kind]
			go = Vector3(signf(p.x + jit(0.0015)) * 1.6, -0.55, 0.0)
		var deep := 1.0 if lip else _depth(p, kind)
		length *= lerpf(0.5, 1.0, deep) * rng.randf_range(0.75, 1.2)
		go += Vector3(jit(0.16), 0, jit(0.16))      # strays
		var d := (go - n * go.dot(n)).normalized()
		var seg := 3 if length < 0.026 else (4 if length < 0.05 else 7)
		var high := loft * lerpf(0.35, 1.0, deep) * rng.randf_range(0.6, 1.25)
		if lip:
			high = minf(high, 0.005)
		var path := PackedVector3Array([p - n * 0.0008])
		var q := p
		for k in seg:
			var t := float(k + 1) / seg
			var was := q.x
			q += d * length / seg
			if not lip and signf(q.x) != signf(was):   # the two halves meet, they don't cross
				q.x = was * 0.15
			if lip:   # the mouth stays clear; past its corners the ends droop
				q.y = maxf(q.y, lerpf(-0.0158, -0.05, smoothstep(0.0215, 0.027, absf(q.x))))
			var hit := skin.intersect_ray(q + n * 0.04, -n)
			var over := high * sin(PI * minf(t * 0.75, 0.62))
			if not hit.is_empty() and absf((q - (hit.position as Vector3)).dot(n)) < 0.012 and q.y > -0.056:
				q = (hit.position as Vector3) + n * over
			else:   # past the chin it hangs, drawn together to a point
				d = d.lerp(Vector3(-q.x * 9.0, -1.0, 0.16 if kind == "long" else 0.0), 0.75).normalized()
			path.append(q)
		var wide: float = {"short": 0.0021, "full": 0.0027, "long": 0.0032, "goatee": 0.0019}[kind]
		# hairs from under the chin lie flat side forward like the rest
		var face := n.lerp(Vector3(p.x * 14.0, 0.0, 1.0).normalized(), 0.8 * low * front).normalized()
		if length > 0.022:
			wide *= 1.0 + 0.6 * low
		path_lock(path, {"w": lerpf(0.0008, wide, deep), "thick": lerpf(0.3, 0.55, deep), "root": lerpf(0.2, 0.7, deep), "out": face, "tip": 1.0, "sides": 3})


## How far inside the beard a point is: 0 at its edge on the cheek and the
## sideburn, 1 on jaw and chin.
func _depth(p: Vector3, kind: String) -> float:
	if kind == "goatee":
		return 1.0
	var ax := absf(p.x)
	return smoothstep(-0.001, 0.02, _cheek_line(ax) - p.y) * smoothstep(-0.034, -0.02, p.z)


## The top of a beard: from the corner of the mouth up to the ear.
func _cheek_line(ax: float) -> float:
	return lerpf(lerpf(-0.012, 0.024, clampf((ax - 0.028) / 0.040, 0.0, 1.0)), 0.055, smoothstep(0.056, 0.071, ax))


## The mouth is a line 19.5 mm under the head bone, 22 mm to either side.
func _moustache(p: Vector3) -> bool:
	var ax := absf(p.x)
	return ax > 0.0012 and ax < 0.0245 and p.y < -0.0058 and p.y > -0.0128 and p.z > 0.04


## Where hair grows on the face for each kind (model space less the head bone).
func _bearded(p: Vector3, kind: String) -> bool:
	var ax := absf(p.x)
	if _moustache(p):
		return true
	var chin := 0.0285 + 0.002 * smoothstep(0.004, 0.016, ax) - 0.004 * smoothstep(0.004, 0.0, ax)   # a tuft under the lip
	if kind == "goatee":
		return p.z > 0.02 and ((ax < 0.021 and p.y < -chin) or (ax > 0.0235 and ax < 0.0285 and p.y < -0.010 and p.y > -0.043))
	if ax < 0.0255 and p.y > -chin and p.z > 0.03:
		return false
	if p.y > -0.03 and p.z < -0.004:
		return false      # that is the ear
	return p.y < _cheek_line(ax) and p.z > -0.03 and ax < 0.082


## models/people/beard_shade.res: where a beard darkens the skin, in the face
## texture's own space, soft at the edge. The strands stand on it, so the cheek
## shows no bare skin between them (vrm_toon.gdshaderinc, "beard_shade").
func beard_shade() -> void:
	const N := 256
	var img := Image.create(N, N, false, Image.FORMAT_L8)
	for arr: Array in _face_surfaces():
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var uv: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			var a := uv[ix[t]] * N
			var b := uv[ix[t + 1]] * N
			var c := uv[ix[t + 2]] * N
			var area := (b - a).cross(c - a)
			if absf(area) < 1e-6:
				continue
			var lo := a.min(b).min(c).floor()
			var hi := a.max(b).max(c).ceil()
			for y in range(maxi(int(lo.y), 0), mini(int(hi.y), N - 1) + 1):
				for x in range(maxi(int(lo.x), 0), mini(int(hi.x), N - 1) + 1):
					var q := Vector2(x + 0.5, y + 0.5)
					var wb := (q - a).cross(c - a) / area
					var wc := (b - a).cross(q - a) / area
					if minf(minf(wb, wc), 1.0 - wb - wc) < -0.35:
						continue      # a little over the edge, so no seam stays bare
					var p := v[ix[t]] * (1.0 - wb - wc) + v[ix[t + 1]] * wb + v[ix[t + 2]] * wc - HEAD
					img.set_pixel(x, y, Color(maxf(_shade(p), img.get_pixel(x, y).r), 0, 0))
	img.generate_mipmaps()
	ResourceSaver.save(ImageTexture.create_from_image(img), OUT + "beard_shade.res", ResourceSaver.FLAG_COMPRESS)
	print("beard_shade")


func _shade(p: Vector3) -> float:
	var ax := absf(p.x)
	var k := smoothstep(-0.003, 0.012, _cheek_line(ax) - p.y) * smoothstep(-0.034, -0.022, p.z)
	if p.y > -0.03:
		k *= smoothstep(-0.02, -0.007, p.z)
	return k * (1.0 - smoothstep(0.036, 0.026, ax) * smoothstep(-0.034, -0.026, p.y))
