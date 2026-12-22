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
		for e in [[-1.0, 0.0], [-0.42, 1.0], [0.42, 1.0], [1.0, 0.0], [0.0, -0.6]]:
			var at: Vector3 = pts[i] + side * w * float(e[0]) + out * h * float(e[1])
			var nm := (side * float(e[0]) * 0.75 + out * float(e[1]) + out * (0.25 if float(e[1]) >= 0.0 else 0.0)).normalized()
			row.append([at, nm, Vector2(u0 + float(e[0]) * w * 9.0, flat_v.x + t * flat_v.y)])
		rows.append(row)
	for i in n:
		for k in 5:
			var k2 := (k + 1) % 5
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


## How low the hair starts, by angle round the head (degrees up from the equator).
func hairline(az: float) -> float:
	var a := absf(az)
	if a < 44.0:
		return 24.0 + sin(deg_to_rad(a * 4.0)) * 4.0   # a slight peak in the middle
	return lerpf(24.0, -8.0, smoothstep(44.0, 86.0, a))


func d_x(az: float) -> float:
	return sin(deg_to_rad(az))


# --- styles ---------------------------------------------------------------------

const BACK := Vector3(0, 0.1, -1.0)
const DOWN := Vector3(0, -1.0, -0.12)


func _nape(d: Vector3) -> Vector3:
	return Vector3(-d.x * 0.25, -1.0, -0.1)


## Swept back off the brow in thick, wind-blown locks that kick up at the ends.
func swept() -> void:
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
			var base := maxf(hairline(a), 14.0)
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
			var ang := deg_to_rad(lerpf(27.0, 196.0, t))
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
			{"len": 0.082 + jit(0.01), "w": 0.0155, "off": 0.013, "vol": 0.012, "flick": 0.006, "thick": 0.42}, Vector3(d_x(a) * 0.5 + 0.35, -1.0, 0.3))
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


## Beards grow off the face itself: roots are picked on the model's skin.
func beard(kind: String) -> void:
	flat_v = Vector2(0.62, 0.3)   # the plain part of the texture: no shine band across the chin
	var pts := PackedVector3Array()
	var nms := PackedVector3Array()
	for arr: Array in _face_surfaces():
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for t in range(0, ix.size(), 3):
			var c := (v[ix[t]] + v[ix[t + 1]] + v[ix[t + 2]]) / 3.0 - HEAD
			var area := (v[ix[t + 1]] - v[ix[t]]).cross(v[ix[t + 2]] - v[ix[t]]).length() * 0.5
			if _bearded(c, kind):
				for k in maxi(1, int(area * 160000.0)):
					var a := rng.randf()
					var b := rng.randf() * (1.0 - a)
					pts.append(v[ix[t]] * (1.0 - a - b) + v[ix[t + 1]] * a + v[ix[t + 2]] * b - HEAD)
					nms.append((n[ix[t]] + n[ix[t + 1]] + n[ix[t + 2]]).normalized())
	# thin to an even spread
	var order := range(pts.size())
	for i in range(order.size() - 1, 0, -1):
		var k := rng.randi_range(0, i)
		var h: int = order[i]
		order[i] = order[k]
		order[k] = h
	var kept: Array[int] = []
	var gap: float = {"short": 0.005, "full": 0.0056, "long": 0.0056, "goatee": 0.0036}[kind]
	for i: int in order:
		# Finer and closer toward the edge on the cheek, where a lock as wide as
		# those on the chin reads as a fish scale.
		var near := gap * lerpf(0.6, 1.0, _depth(pts[i], kind))
		if kept.all(func(k: int) -> bool: return pts[k].distance_squared_to(pts[i]) > near * near):
			kept.append(i)
	for i in kept:
		var p := pts[i]
		var n := nms[i]
		var lip := p.y > -0.0165 and absf(p.x) < 0.03 and p.z > 0.04   # moustache
		var low := smoothstep(-0.01, -0.055, p.y)
		var front := smoothstep(-0.01, 0.045, p.z)
		var length := 0.017
		var go := Vector3(p.x * 4.0, -1.0, 0.1)
		if kind == "full":
			length = lerpf(0.02, 0.046, low * front)
			go = Vector3(-p.x * 3.0, -1.0, 0.15)
		elif kind == "long":
			length = lerpf(0.02, 0.12, low * front)
			go = Vector3(-p.x * 9.0, -1.0, 0.12)
		elif kind == "goatee":
			length = lerpf(0.012, 0.04, low)
			go = Vector3(-p.x * 14.0, -1.0, 0.15)
		if lip:
			length = {"short": 0.015, "full": 0.024, "long": 0.034, "goatee": 0.019}[kind]
			go = Vector3(signf(p.x + jit(0.002)) * 1.3, -0.55, 0.0)
		var deep := 1.0 if lip else _depth(p, kind)
		length *= lerpf(0.62, 1.0, deep) * rng.randf_range(0.8, 1.2)
		go += Vector3(0, 0, jit(0.22) * (1.0 - deep))      # strays
		var d := (go - n * go.dot(n)).normalized() + n * (0.1 if kind == "short" else 0.2) * lerpf(0.35, 1.0, deep)
		d = d.normalized()
		var path := PackedVector3Array([p - n * 0.001])
		var seg := 3 if deep < 0.6 else (4 if length < 0.05 else 7)
		for k in seg:
			path.append(path[-1] + d * length / seg)
			d = (d + Vector3(-path[-1].x * (4.0 if kind == "long" else 1.0) if not lip else 0.0, -0.35, 0.0) * 0.5 + (n * 0.12 if lip else Vector3.ZERO)).normalized()
		var wide := 0.003 if kind in ["short", "goatee"] else (0.0046 if length < 0.028 else 0.0068)
		path_lock(path, {"w": lerpf(0.0011, wide, deep), "thick": lerpf(0.25, 0.4, deep), "root": lerpf(0.15, 0.8, deep), "out": n, "tip": 1.0})


## How far inside the beard a point is: 0 at its edge on the cheek and the
## sideburn, 1 on jaw and chin.
func _depth(p: Vector3, kind: String) -> float:
	if kind == "goatee":
		return 1.0
	var ax := absf(p.x)
	var line := lerpf(-0.004, 0.03, clampf((ax - 0.028) / 0.045, 0.0, 1.0))
	return smoothstep(0.004, 0.05, line - p.y) * smoothstep(0.079, 0.06, ax)


## Where hair grows on the face for each kind (model space less the head bone).
func _bearded(p: Vector3, kind: String) -> bool:
	var ax := absf(p.x)
	var lip := ax < 0.0245 and p.y < -0.0065 and p.y > -0.0125 - ax * 0.12 and p.z > 0.04
	var mouth := ax < 0.024 + 0.002 and p.y > -0.021 and p.y < -0.006 and p.z > 0.035
	var soul := ax < 0.006 and p.y < -0.0225 and p.y > -0.03
	if kind == "goatee":
		return lip or soul or (ax < 0.02 and p.y < -0.029 and p.z > 0.02) or (ax > 0.022 and ax < 0.0285 and p.y < -0.008 and p.y > -0.04 and p.z > 0.03)
	if mouth:
		return lip
	# cheek line: from the ear down to the corner of the mouth
	var line := lerpf(-0.004, 0.03, clampf((ax - 0.028) / 0.045, 0.0, 1.0))
	if ax > 0.068:
		line = 0.055
	if ax < 0.028 and p.y > -0.026 and not soul:
		return false
	if p.y > -0.03 and p.z < -0.004:
		return false      # that is the ear
	return p.y < line and p.z > -0.03 and ax < 0.082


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
	var line := lerpf(-0.004, 0.03, clampf((ax - 0.028) / 0.045, 0.0, 1.0))
	line = lerpf(line, 0.058, smoothstep(0.052, 0.07, ax))
	var k := smoothstep(-0.003, 0.011, line - p.y) * smoothstep(-0.034, -0.022, p.z)
	if p.y > -0.03:
		k *= smoothstep(-0.02, -0.007, p.z)
	return k * (1.0 - smoothstep(0.036, 0.026, ax) * smoothstep(-0.034, -0.026, p.y))
