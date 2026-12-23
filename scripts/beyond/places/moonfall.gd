extends BeyondPlace
## Moonfall: a small moon lies in the crater it made. It is hollow. The shell is
## broken outward, and whatever was inside is no longer here. Lay a hand on the
## wall and the pieces outside remember which way was up.

const R := 26.0
const MID := Vector3(0, 12.6, 0)          # the centre of the shell above the crater floor
const THICK := 1.3
const PLATES := 54
const COLD := Color(0.76, 0.86, 1.0)

var _dirs: PackedVector3Array
var _tris: PackedInt32Array
var _high := PackedFloat32Array()         # metres the outside stands out from R, by corner
var _norm := PackedVector3Array()
var _seeds: Array[Vector3] = []
var _skin: Array = []                     # by plate: its triangles' corners, [direction, height, normal] each
var _rims: Array = []                     # by plate: its broken edges, two corners each
var _loose: Array = []                    # {node, home, turn, k}
var _heart: Array[OmniLight3D] = []
var _rise := 0.0
var _up := 0.0
var _beat := 0.0


func build() -> void:
	wake = 160.0
	await _shape()
	# Which plates are gone: a way in at the front, and the crown.
	var gone := {}
	for k in PLATES:
		var s := _seeds[k]
		if s.angle_to(Vector3(0.10, -0.12, -1).normalized()) < 0.52 or s.angle_to(Vector3(-0.35, 0.86, -0.25).normalized()) < 0.46 or s.angle_to(Vector3(0.8, 0.15, 0.55).normalized()) < 0.24:
			gone[k] = true
	var outer := stone("moonshell", Color(0.76, 0.75, 0.76), Color(0.62, 0.61, 0.65), Color(0.78, 0.77, 0.78), 0.45, 1.6)
	var inner := stone("moonshell_in", Color(0.56, 0.54, 0.58), Color(0.62, 0.50, 0.55), Color(0.7, 0.72, 0.8), 0.05, 0.3)
	outer.set_shader_parameter("cracked", 0.3)
	inner.set_shader_parameter("cracked", 0.0)
	var keep: Array = []
	for k in PLATES:
		if not gone.has(k):
			keep.append(k)
	var shell := MeshInstance3D.new()
	shell.name = "Shell"
	shell.mesh = await _pieces(keep, Transform3D(), true)
	shell.mesh.surface_set_material(0, outer)
	shell.mesh.surface_set_material(1, inner)
	shell.position = MID
	add_child(shell)
	await breathe()
	# Its collision in eight parts: the physics engine takes some 50 ms to sort the whole of it.
	var shell_mesh := shell.mesh
	var parts: Array = []
	await Pace.on_worker(_in_parts.bind(shell_mesh, 8, parts), "place: moonfall's shell", true)
	for part: ConcavePolygonShape3D in parts:
		body_of(part, Transform3D(Basis(), MID))
		await breathe()
	# The missing plates: some hang in the air over the crown, the rest were thrown out.
	var n := 0
	for k: int in gone:
		var s := _seeds[k]
		var lay := Basis(Quaternion(s, Vector3.UP))
		var piece := MeshInstance3D.new()
		piece.mesh = await _pieces([k], Transform3D(lay, -(lay * s) * (R - 0.5)), false)
		if piece.mesh.get_surface_count() < 2:
			continue
		piece.mesh.surface_set_material(0, outer)
		piece.mesh.surface_set_material(1, inner)
		add_child(piece)
		var home: Vector3
		var turn: Basis
		if n % 3 == 0:                         # these never came down
			home = Vector3(cos(n * 0.9) * 17.0, 43.0 + n * 1.3, sin(n * 0.9) * 17.0)
			turn = Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.7, 0.7)))
		else:
			var a := -PI * 0.5 + (n * 0.83 + rng.randf_range(-0.15, 0.15)) * (1.0 if n % 2 else -1.0)
			var r := rng.randf_range(36.0, 55.0)
			if absf(wrapf(a + PI * 0.5, -PI, PI)) < 0.3:
				a += 0.55                      # leave the way in clear
			home = Vector3(cos(a) * r, 0, sin(a) * r)
			var tip := rng.randf_range(0.10, 0.5) if n % 4 else PI - 0.25
			turn = Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, tip)
			home.y = g(home.x, home.z) + (0.35 + tip * 0.9 if tip < 1.0 else 0.7)
		piece.transform = Transform3D(turn, home)
		if home.y < 30.0:
			var shape: ConcavePolygonShape3D = await shell_of(piece.mesh)
			shape.backface_collision = true
			var b := body_of(shape, Transform3D(), piece)
			(b as Node).name = "PieceBody"
		_loose.append({"node": piece, "home": home, "turn": turn, "k": n, "sky": home.y >= 30.0})
		n += 1
		await breathe()
	_dirs = PackedVector3Array()
	_skin.clear()
	_rims.clear()
	await _caul()
	await breathe()
	put("Caul", 200.0)
	await breathe()
	for p: Array in [[Vector3(0, 19.0, 2), 2.0, 34.0], [Vector3(-10, 4.0, 9), 1.1, 18.0], [Vector3(9, 3.4, 10), 1.1, 18.0]]:
		_heart.append(lamp(p[0], COLD, p[1], p[2]))
	var c := Vector3(1.5, 0, 16.0)
	c.y = g(c.x, c.z)
	chest(c, 5, PI)
	use_spot(Vector3(-20.6, 1.3 + g(-20.6, 6.0), 6.0), 3.8, func() -> String:
		return "" if _rise > 0.0 else "Lay your hand on the wall", _touch)


## The sphere: its craters, its corners' normals, and how it is cracked into plates.
func _shape() -> void:
	var s: Array = BeyondRocks._sphere(5)
	_dirs = s[0]
	_tris = s[1]
	await breathe()
	var pits: Array = []
	for i in 58:
		var y := rng.randf_range(-0.6, 1.0)
		var a := rng.randf() * TAU
		var q := sqrt(maxf(0.0, 1.0 - y * y))
		pits.append([Vector3(cos(a) * q, y, sin(a) * q), 0.045 + 0.26 * pow(rng.randf(), 3.2)])
	var rough := FastNoiseLite.new()
	rough.seed = 5
	rough.frequency = 1.6
	rough.fractal_octaves = 4
	var warp := FastNoiseLite.new()
	warp.seed = 9
	warp.frequency = 2.4
	for k in PLATES:                           # evenly spread, then nudged
		var y := 1.0 - 2.0 * (k + 0.5) / PLATES
		var a := k * 2.39996 + rng.randf_range(-0.2, 0.2)
		var q := sqrt(1.0 - y * y)
		_seeds.append((Vector3(cos(a) * q, y, sin(a) * q) + Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.16 - Vector3.ONE * 0.08).normalized())
	var count := _dirs.size()
	_high.resize(count)
	_norm.resize(count)
	var plate := PackedInt32Array()
	plate.resize(count)
	var at := PackedVector3Array()             # where each corner falls among the plates
	at.resize(count)
	for i in count:
		var d := _dirs[i]
		var h := rough.get_noise_3dv(d) * 0.75
		for p: Array in pits:
			var c := (p[0] as Vector3).dot(d)
			var r: float = p[1]
			if c > 1.0 - r * r * 1.3:
				var q := acos(clampf(c, -1.0, 1.0)) / r
				h += (minf(q * q - 1.0, 0.0) * 0.9 + 0.42 * exp(-pow((q - 1.0) * 4.5, 2.0))) * minf(r * R * 0.34, 1.3)
		_high[i] = h
		var w := (d + Vector3(warp.get_noise_3dv(d), warp.get_noise_3dv(d + Vector3.ONE * 7.0), warp.get_noise_3dv(d + Vector3.ONE * 13.0)) * 0.22).normalized()
		at[i] = w
		var best := -2.0
		for k in PLATES:
			var q := w.dot(_seeds[k])
			if q > best:
				best = q
				plate[i] = k
		if i % 40 == 39:
			await breathe()
	for t in range(0, _tris.size(), 3):
		var pa := _dirs[_tris[t]] * (R + _high[_tris[t]])
		var face := (_dirs[_tris[t + 2]] * (R + _high[_tris[t + 2]]) - pa).cross(_dirs[_tris[t + 1]] * (R + _high[_tris[t + 1]]) - pa)
		for q in 3:
			_norm[_tris[t + q]] += face
		if t % 1500 == 1497:
			await breathe()
	for k in PLATES:
		_skin.append([])
		_rims.append([])
	for t in range(0, _tris.size(), 3):
		if t % 600 == 597:
			await breathe()
		var v := [_tris[t], _tris[t + 1], _tris[t + 2]]
		var c := v.map(func(i: int) -> Array: return [_dirs[i], _high[i], _norm[i].normalized()])
		var p := v.map(func(i: int) -> int: return plate[i])
		if p[0] == p[1] and p[1] == p[2]:
			(_skin[p[0]] as Array).append_array(c)
			continue
		# A crack runs through: cut each side where it crosses.
		var cut := [null, null, null]
		for q in 3:
			var n := (q + 1) % 3
			if p[q] != p[n]:
				cut[q] = _between(c[q], c[n], v[q], v[n], at, _seeds[p[q]] - _seeds[p[n]])
		if p[0] != p[1] and p[1] != p[2] and p[2] != p[0]:
			var mid := [((c[0][0] as Vector3) + c[1][0] + c[2][0]).normalized(), (c[0][1] + c[1][1] + c[2][1]) / 3.0, ((c[0][2] as Vector3) + c[1][2] + c[2][2]).normalized()]
			for q in 3:
				var before: Array = cut[(q + 2) % 3]
				(_skin[p[q]] as Array).append_array([c[q], cut[q], mid, c[q], mid, before])
				(_rims[p[q]] as Array).append_array([cut[q], mid, mid, before])
			continue
		var one := 0 if p[1] == p[2] else (1 if p[2] == p[0] else 2)      # the corner that is alone
		var n1 := (one + 1) % 3
		var n2 := (one + 2) % 3
		(_skin[p[one]] as Array).append_array([c[one], cut[one], cut[n2]])
		(_rims[p[one]] as Array).append_array([cut[one], cut[n2]])
		(_skin[p[n1]] as Array).append_array([cut[one], c[n1], c[n2], cut[one], c[n2], cut[n2]])
		(_rims[p[n1]] as Array).append_array([cut[n2], cut[one]])


## Where the crack crosses the side between corners a and b, a little rough.
func _between(a: Array, b: Array, ia: int, ib: int, at: PackedVector3Array, across: Vector3) -> Array:
	var da := at[ia].dot(across)
	var db := at[ib].dot(across)
	var f := clampf(da / (da - db) if absf(da - db) > 1e-6 else 0.5, 0.0, 1.0)
	var chip := (float(hash(Vector2i(mini(ia, ib), maxi(ia, ib))) % 1000) / 1000.0 - 0.5) * 0.5
	f = clampf(f + (chip if ia < ib else -chip), 0.04, 0.96)
	return [(a[0] as Vector3).lerp(b[0], f).normalized(), lerpf(a[1], b[1], f), (a[2] as Vector3).lerp(b[2], f).normalized()]


## The mesh of some plates: surface 0 the outside and the broken edges, 1 the
## smooth inside. `whole`: seen as the standing shell, without what is under ground.
func _pieces(which: Array, xf: Transform3D, whole: bool) -> ArrayMesh:
	var on := {}
	for k: int in which:
		var d := RandomNumberGenerator.new()
		d.seed = k * 77
		on[k] = d.randf_range(-0.12, 0.30) if whole else 0.0
	var v := [PackedVector3Array(), PackedVector3Array()]
	var nn := [PackedVector3Array(), PackedVector3Array()]
	var cc := [PackedColorArray(), PackedColorArray()]
	for k: int in on:
		var push: Vector3 = _seeds[k] * float(on[k])
		var all: Array = _skin[k]
		for t in range(0, all.size(), 3):
			if t % 600 == 597:
				await breathe()
			if whole and (all[t][0] as Vector3).y * R < -MID.y - 2.6:
				continue
			for q in 3:
				var c: Array = all[t + q]
				v[0].append(xf * ((c[0] as Vector3) * (R + c[1]) + push))
				nn[0].append((xf.basis * (c[2] as Vector3)).normalized())
				cc[0].append(Color(clampf(0.66 + c[1] * 0.42, 0.12, 1.0), 0, 0))
			for q: int in [0, 2, 1]:
				var c: Array = all[t + q]
				v[1].append(xf * ((c[0] as Vector3) * (R - THICK + c[1] * 0.12) + push))
				nn[1].append(-(xf.basis * (c[0] as Vector3)).normalized())
				cc[1].append(Color(0.72, 0, 0))
		var rim: Array = _rims[k]
		var mid := xf * (_seeds[k] * R + push)
		for e in range(0, rim.size(), 2):
			var a: Array = rim[e]
			var b: Array = rim[e + 1]
			if whole and (a[0] as Vector3).y * R < -MID.y - 2.6:
				continue
			var o0: Vector3 = xf * ((a[0] as Vector3) * (R + a[1]) + push)
			var o1: Vector3 = xf * ((b[0] as Vector3) * (R + b[1]) + push)
			var i0: Vector3 = xf * ((a[0] as Vector3) * (R - THICK + a[1] * 0.12) + push)
			var i1: Vector3 = xf * ((b[0] as Vector3) * (R - THICK + b[1] * 0.12) + push)
			var n: Vector3 = (o1 - o0).cross(i0 - o0).normalized()
			var way: bool = n.dot(o0 - mid) > 0.0
			if not way:
				n = -n
			for w: Vector3 in ([o0, i0, o1, o1, i0, i1] if way else [o0, o1, i0, o1, i1, i0]):
				v[0].append(w)
				nn[0].append(n)
				cc[0].append(Color(0.50, 0, 0))
	var am := ArrayMesh.new()
	for s in 2:
		if v[s].is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v[s]
		arr[Mesh.ARRAY_NORMAL] = nn[s]
		arr[Mesh.ARRAY_COLOR] = cc[s]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return am


## A mesh's triangles as `count` collision shapes. Runs on a worker.
static func _in_parts(mesh: Mesh, count: int, out: Array) -> void:
	var faces := mesh.get_faces()
	var each := ceili(faces.size() / 3.0 / count) * 3
	for from in range(0, faces.size(), each):
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces.slice(from, from + each))
		out.append(shape)


## What held it: dried cords from the roof of the shell, still tied to nothing.
func _caul() -> void:
	for i in 11:
		await breathe()
		var a := TAU * i / 11.0 + rng.randf() * 0.5
		var top := (Vector3(cos(a) * rng.randf_range(0.35, 0.85), 1.0, sin(a) * rng.randf_range(0.35, 0.85) + 0.25)).normalized() * (R - THICK - 0.1) + MID
		var r := rng.randf_range(0.14, 0.44)
		var long := rng.randf_range(6.0, 19.0)
		var pts: Array = []
		var radii: Array = []
		for k in 12:
			var f := k / 11.0
			pts.append(top.lerp(Vector3(top.x * 0.75, 0, top.z * 0.75), 0.08 * f) + Vector3(sin(f * 5.0 + i) * 0.45 * f, -long * f, cos(f * 4.0 + i * 2.0) * 0.45 * f))
			radii.append(r * (2.6 * pow(1.0 - f, 6.0) + 0.75 + 0.30 * sin(f * 19.0 + i)) * lerpf(1.0, 0.25, smoothstep(0.7, 1.0, f)))
		tm.tube(pts, radii, "caul", 10)
	for i in 9:
		await breathe()                              # and what lies shrivelled on the floor
		var a := TAU * i / 9.0 + rng.randf() * 0.3
		var pts: Array = []
		var radii: Array = []
		for k in 10:
			var f := k / 9.0
			var r := lerpf(2.5, 14.0 + 6.0 * sin(i * 2.3) * sin(i * 2.3), f)
			var x := cos(a + sin(f * 4.0 + i) * 0.22) * r
			var z := sin(a + sin(f * 4.0 + i) * 0.22) * r + 1.0
			pts.append(Vector3(x, g(x, z) + 0.02 + 0.10 * sin(f * 9.0 + i), z))
			radii.append(lerpf(0.30, 0.09, f) * (1.0 + 0.3 * sin(f * 15.0 + i)))
		tm.tube(pts, radii, "caul", 9)


func _touch() -> void:
	_rise = 16.0
	_beat = 0.0


func tick(delta: float, _d: float) -> void:
	var t := Time.get_ticks_msec() * 0.001
	var before := _rise
	_rise = maxf(0.0, _rise - delta)
	if before > 0.0 and _rise == 0.0:
		keepsake(&"place_moonshell")
	_up = move_toward(_up, 1.0 if _rise > 4.0 else 0.0, delta * 0.22)
	var lift := smoothstep(0.0, 1.0, _up)
	for it: Dictionary in _loose:
		var node: Node3D = it.node
		var k: float = it.k
		if it.sky:
			node.transform = Transform3D(Basis(Vector3(0.3, 1, 0.1).normalized(), t * 0.05 * (1.0 + k * 0.1)) * (it.turn as Basis), (it.home as Vector3) + Vector3(0, sin(t * 0.3 + k) * 0.7 - lift * 5.0, 0))
		elif _up > 0.0 or node.position != it.home:
			node.transform = Transform3D(Basis(Vector3.UP, lift * 0.5 * sin(k)) * (it.turn as Basis), (it.home as Vector3) + Vector3(0, lift * (4.5 + 2.0 * sin(k * 2.0)) + sin(t * 1.1 + k) * 0.25 * lift, 0))
	var pulse := 0.0
	if _rise > 0.0:                               # a heart, slow
		_beat -= delta
		if _beat <= 0.0:
			_beat = 1.9
			hear("heart", MID, 2.0, 1.0, 130.0)
			shake(0.12, 40.0)
		var f := 1.9 - _beat
		pulse = exp(-pow((f - 0.12) * 7.0, 2.0)) + 0.7 * exp(-pow((f - 0.48) * 7.0, 2.0))
	for i in _heart.size():
		_heart[i].light_energy = [1.6, 0.9, 0.9][i] * (0.85 + 0.15 * sin(t * 0.7 + i) + pulse * 2.6)


func rest() -> void:
	_rise = 0.0
	_up = 0.0
	for it: Dictionary in _loose:
		(it.node as Node3D).transform = Transform3D(it.turn, it.home)
