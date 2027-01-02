extends BeyondPlace
## Moonfall: a small moon lies in the crater it made. It is hollow, and broken outward, but what was in it never got out:
## a skin has grown over every hole, and two things made of the same shell keep watch before it (Orrun and Vael, ordinary
## bosses; when one falls the other goes wild). Kill both and the skin dies back; inside hangs Ulune, by a cord from the
## crown (scripts/bosses/hatchling/). Lay a hand on the wall and the pieces outside remember which way was up.
## memory(): open = the skin is gone for good, felled = the day you killed what was inside, owed = its gift still waits.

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

const KEEPERS := {&"orrun": Vector3(-8.5, 0, -33.0), &"vael": Vector3(9.5, 0, -30.5)}
const GIFT := &"first_crescent"
const Body := preload("res://scripts/bosses/hatchling/hatch_body.gd")
enum { SEALED, ASLEEP, FIGHTING, FELLED }

var keepers := {}                         # id -> Mob, while they live
var hatchling: Body
var boss: Mob
var _is := SEALED
var _caul_mat: ShaderMaterial
var _caul_node: MeshInstance3D
var _caul_body: StaticBody3D
var _open_t := -1.0
var _walls: Array = []                    # plates that burst out when it comes down: {node, home, out, body}
var _burst := 0.0
var _adrift := 0.0                        # seconds the ground has let go of you
var _motes: CPUParticles3D
var _gift_at: Node3D
var _again := 0.0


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
	var inner := stone("moonshell_in", Color(0.235, 0.20, 0.215), Color(0.33, 0.215, 0.20), Color(0.40, 0.36, 0.36), 0.05, 0.3)      # the inside of it is the colour of old liver, so what hangs there stands out
	outer.set_shader_parameter("cracked", 0.3)
	inner.set_shader_parameter("cracked", 0.0)
	var keep: Array = []
	for k in PLATES:
		if not gone.has(k) and not _is_wall(k, gone):
			keep.append(k)
	var shell := MeshInstance3D.new()
	shell.name = "Shell"
	shell.mesh = await _pieces(keep, Transform3D(), true)
	shell.mesh.surface_set_material(0, outer)
	shell.mesh.surface_set_material(1, inner)
	shell.position = MID
	# Inside there is what falls in through the holes and what comes out of its heart, no light from the open sky.
	var dusk := ReflectionProbe.new()
	dusk.interior = true
	dusk.ambient_mode = ReflectionProbe.AMBIENT_COLOR
	dusk.ambient_color = Color(0.085, 0.085, 0.125)
	dusk.intensity = 0.0
	dusk.cull_mask = 0
	dusk.max_distance = 1.0
	dusk.size = Vector3(40, 34, 40)
	dusk.blend_distance = 7.0
	dusk.position = MID
	add_child(dusk)
	add_child(shell)
	await breathe()
	# Its collision in eight parts: the physics engine takes some 50 ms to sort the whole of it.
	var shell_mesh := shell.mesh
	var parts: Array = []
	await Pace.on_worker(_in_parts.bind(shell_mesh, 8, parts), "place: moonfall's shell", true)
	for part: ConcavePolygonShape3D in parts:
		body_of(part, Transform3D(Basis(), MID))
		await breathe()
	for w: Dictionary in _walls:
		var plate := MeshInstance3D.new()
		plate.mesh = await _pieces([w.k], Transform3D(), true)
		plate.mesh.surface_set_material(0, outer)
		plate.mesh.surface_set_material(1, inner)
		plate.position = MID
		add_child(plate)
		var solid: ConcavePolygonShape3D = await shell_of(plate.mesh)
		solid.backface_collision = true
		w["node"] = plate
		w["body"] = body_of(solid, Transform3D(), plate)
		await breathe()
	await _seal(gone)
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
	use_spot(Vector3(1.6, 1.4 + g(1.6, -22.5), -22.5), 4.0, func() -> String:
		return "Push against the skin" if _is == SEALED and _open_t < 0.0 else "", func() -> void:
			hear("heart", MID, 4.0, 0.8, 90.0)
			say("It is warm, and it gives a little, and it does not tear. Something in there turns over. While the two out here live, this stays shut.", 7.0))
	hatchling = Body.new()
	hatchling.anchor = Vector3(-1.0, 36.6, 3.0)
	add_child(hatchling)
	await hatchling.build(breathe)
	_curl_up()
	hatchling.jump_to_goals()
	_float_motes()
	if memory().get("open", false):
		_is = ASLEEP
		_unseal()
		if int(memory().get("felled", -9)) == WorldTime.day():
			_lie_felled()
		elif memory().get("owed", false):
			_offer()


## The plates that will burst: high in the walls, with nothing missing beside them. Where the shell is whole, nobody sees them.
func _is_wall(k: int, gone: Dictionary) -> bool:
	for w: Dictionary in _walls:
		if w.k == k:
			return true
		if (_seeds[w.k] as Vector3).angle_to(_seeds[k]) < 0.55:
			return false
	if _seeds[k].y < 0.12 or _seeds[k].y > 0.72 or _walls.size() >= 6:
		return false
	for o: int in gone:
		if _seeds[o].angle_to(_seeds[k]) < 0.5:
			return false
	_walls.append({"k": k, "out": (_seeds[k] + Vector3(0, 0.25, 0)).normalized()})
	return true


## The skin over the holes.
func _seal(gone: Dictionary) -> void:
	var v := PackedVector3Array()
	var nn := PackedVector3Array()
	var uv := PackedVector2Array()
	var rim := {}                             # which corners of the missing plates lie on a hole's edge
	var out: Array[Vector3] = []
	for k in PLATES:
		if not gone.has(k):
			out.append(_seeds[k])
	for k: int in gone:
		var all: Array = _skin[k]
		for t in range(0, all.size(), 3):
			if t % 600 == 597:
				await breathe()
			if (all[t][0] as Vector3).y * R < -MID.y - 2.6:
				continue
			for q: int in [0, 1, 2]:
				var d: Vector3 = all[t + q][0]
				if not rim.has(d):
					var mine := d.dot(_seeds[k])
					var other := -1.0
					for s in out:
						other = maxf(other, d.dot(s))
					for o: int in gone:
						mine = maxf(mine, d.dot(_seeds[o]))
					rim[d] = clampf((mine - other) * 5.0, 0.0, 1.0)
				var inn: float = rim[d]
				v.append(d * (R - 0.75 - 1.1 * sqrt(inn)))
				nn.append(d)
				uv.append(Vector2(inn, 0))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_TEX_UV2] = uv
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_caul_mat = ShaderMaterial.new()
	_caul_mat.shader = preload("res://art/shaders/moon_caul.gdshader")
	_caul_node = MeshInstance3D.new()
	_caul_node.name = "Seal"
	_caul_node.mesh = mesh
	_caul_node.material_override = _caul_mat
	_caul_node.position = MID
	_caul_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_caul_node)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(v)
	_caul_body = body_of(shape, Transform3D(Basis(), MID))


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


# ------------------------------------------------------------------ the two outside

func _call_keepers() -> void:
	for id: StringName in KEEPERS:
		if keepers.has(id) and is_instance_valid(keepers[id]) and not (keepers[id] as Mob).is_dead():
			continue
		var m := Mob.create(id, EconomyBalance.boss_level(EconomyBalance.zone_t(Vector2(global_position.x, global_position.z))))
		var at: Vector3 = KEEPERS[id]
		add_child(m)
		m.position = Vector3(at.x, g(at.x, at.z) + 0.1, at.z)
		m.home = m.global_position
		m.rotation.y = -0.25 * signf(at.x)      # both look out along the way in, a little apart
		m.died.connect(_keeper_fell)
		keepers[id] = m


func _keeper_fell(m: Mob) -> void:
	for id: StringName in keepers:
		var other = keepers[id]
		if is_instance_valid(other) and other != m and not other.is_dead():
			if other.fight:
				other.fight.force_stage(2)
			say("%s screams. The skin over the shell shivers, and holds." % String(other.display_name).get_slice(",", 0), 5.0)
			hear("heart", MID, 3.0, 1.2, 120.0)
			return
	memory()["open"] = true
	_open_t = 0.0
	shake(0.3, 70.0)
	CombatSounds.play("nova", to_global(MID), {"pitch": 0.5, "volume_db": 4.0})
	say("The skin goes slack. Inside, something draws its first breath.", 7.0)


## One of them is down and you went away: by the time you are back there are two again.
func _mind_keepers(delta: float, d: float) -> void:
	if d < 130.0 and keepers.is_empty():
		_call_keepers()
	var alive := 0
	var quiet := true
	for id: StringName in keepers:
		var m = keepers[id]
		if is_instance_valid(m) and not m.is_dead():
			alive += 1
			quiet = quiet and m.state in [Mob.State.IDLE, Mob.State.WANDER]
			if m.target == player and m.state in [Mob.State.CHASE, Mob.State.ATTACK]:
				PlayerCombatInput.giant_until = Engine.get_physics_frames() + 30
	_again = _again + delta if alive == 1 and quiet and d > 60.0 else 0.0
	if _again > 6.0:
		_again = 0.0
		_call_keepers()


func _unseal() -> void:
	_caul_node.visible = false
	_caul_body.collision_layer = 0
	_caul_body.collision_mask = 0


# ------------------------------------------------------------------ what hangs inside

## Asleep it hangs high under the crown, its arms folded round its own ribs.
func _curl_up() -> void:
	var b := hatchling
	b.mend()
	b.look_at_point = Vector3.INF
	b.chest(Vector3(-0.5, 21.0, 1.0), Vector3(0.1, -1.0, -0.25), Vector3(0, -0.3, -1), 1.2)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		b.hand(i, Vector3(-0.5 - sd * 1.1, 19.4, -2.0), Body.held(Vector3(0, 0.2, 1), Vector3(-sd, 0.5, 0)), 0.6, 1.3)
	b.aim("glow", 0.55, 1.0)
	b.aim("jaw", 0.0)
	b.aim("pace", 0.0)
	b.aim("dead", 0.0)
	b.aim("shake", 0.0)
	b.aim("nod", 0.0)


func _call_it() -> void:
	boss = Mob.create(&"ulune", EconomyBalance.boss_level(EconomyBalance.zone_t(Vector2(global_position.x, global_position.z))))
	boss.ai_enabled = false
	boss.set("body", hatchling)
	boss.set("place", self)
	add_child(boss)
	boss.position = Vector3(0, g(0, 0), 0)
	boss.home = boss.global_position
	boss.remove_from_group("mobs")
	boss.died.connect(_on_died)


## Somebody shot it in its sleep (hatch_mob.gd).
func struck(by: Node) -> void:
	wake_it(by if by is Node3D else player)


func wake_it(at: Node3D) -> void:
	if _is != ASLEEP or not is_instance_valid(boss):
		return
	_is = FIGHTING
	boss.add_to_group("mobs")
	boss.ai_enabled = true
	boss.target = at if boss._valid_target(at) else player
	boss._set_state(Mob.State.ALERT)
	boss._state_t = 3.0
	hatchling.aim("glow", 1.3, 1.5)
	hatchling.aim("jaw", 1.0, 2.0)
	CombatSounds.play("nova", hatchling.mouth(), {"pitch": 0.55, "volume_db": 6.0})
	shake(0.35, 60.0)
	for i in 5:
		rattled(to_global(MID + Vector3(cos(i * 1.3), 0.6, sin(i * 1.3)).normalized() * 23.0))


## Dust and splinters off the inside of the shell.
func rattled(at: Vector3) -> void:
	MobFx.dust(self, at, Color(0.66, 0.65, 0.68), 3.0, 10)
	MobFx.chips(self, at, Color(0.62, 0.60, 0.64), 14, Vector3(0, -1, 0), 3.0, 0.7)


## Its cry: for a while a jump carries you twice as far, and everything small goes up.
func let_go(seconds: float) -> void:
	_adrift = maxf(_adrift, seconds)


func _drift(delta: float) -> void:
	var was := _adrift > 0.0
	_adrift = maxf(0.0, _adrift - delta)
	_motes.emitting = _adrift > 1.5
	if not was or not is_instance_valid(player) or not "gravity_scale" in player:
		return
	if player.get("mount") != null or you().length() > 34.0:
		if is_equal_approx(player.gravity_scale, LIGHT):
			player.gravity_scale = 1.0
		return
	player.gravity_scale = LIGHT if _adrift > 0.0 else 1.0

const LIGHT := 0.42


func _float_motes() -> void:
	var p := CPUParticles3D.new()
	p.amount = 90
	p.lifetime = 5.0
	p.emitting = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(15, 0.2, 15)
	p.direction = Vector3.UP
	p.spread = 12.0
	p.gravity = Vector3(0, 0.5, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 2.4
	p.angular_velocity_min = -60.0
	p.angular_velocity_max = 60.0
	p.particle_flag_rotate_y = true
	p.scale_amount_min = 0.05
	p.scale_amount_max = 0.24
	p.mesh = preload("res://scripts/bosses/colossus/mother_body.gd").slab(1)
	p.material_override = MobFx.moonshell()
	p.position.y = g(0, 0)
	p.visibility_range_end = 90.0
	add_child(p)
	_motes = p


## It has torn its cord: the walls give where it was tied.
func cord_torn() -> void:
	_burst = maxf(_burst, 0.001)
	shake(0.6, 80.0)
	CombatSounds.play("slam", to_global(MID), {"pitch": 0.45, "volume_db": 8.0})
	for w: Dictionary in _walls:
		rattled(to_global(MID + _seeds[w.k] * 23.5))


func _mind_walls(delta: float) -> void:
	var to := 1.0 if _burst > 0.0 and (_is == FIGHTING or _is == FELLED) else 0.0
	if _burst == to or _burst == 0.0:
		return
	_burst = move_toward(_burst, to, delta * (0.55 if to > 0.0 else 0.25))
	_place_walls()


## Out, and there they stay, turning a little: nothing here was ever sure which way is down.
func _place_walls() -> void:
	var k := 1.0 - pow(1.0 - _burst, 3.0)
	for w: Dictionary in _walls:
		var c: Vector3 = _seeds[w.k] * R
		var turn := Basis((w.out as Vector3).cross(Vector3.UP).normalized(), (0.5 + 0.25 * sin(float(w.k))) * k)
		(w.node as Node3D).transform = Transform3D(turn, MID + c + (w.out as Vector3) * 9.0 * k - turn * c)


## You left, or died.
func _settle() -> void:
	_is = ASLEEP
	boss.ai_enabled = false
	boss.health = boss.max_health
	boss.remove_from_group("mobs")
	boss.down = false
	_curl_up()
	_adrift = minf(_adrift, 0.1)


func _on_died(_m: Mob) -> void:
	_is = FELLED
	memory()["felled"] = WorldTime.day()
	if not memory().get("gift", false):
		memory()["owed"] = true
	_adrift = minf(_adrift, 0.1)
	shake(0.5, 70.0)
	CombatSounds.play("nova", hatchling.mouth(), {"pitch": 0.4, "volume_db": 6.0})
	var at := hatchling.chest_at().limit_length(12.0)
	_fall(at, 2.4)
	await get_tree().create_timer(1.1, false).timeout
	shake(0.5, 70.0)
	CombatSounds.play("slam", to_global(at), {"pitch": 0.5, "volume_db": 8.0})
	for i in 6:
		rattled(to_global(Vector3(at.x + cos(i) * 4.0, g(at.x, at.z) + 0.5, at.z + sin(i) * 4.0)))
	await get_tree().create_timer(2.5, false).timeout
	if memory().get("owed", false):
		_offer()


func _fall(at: Vector3, eager: float) -> void:
	var b := hatchling
	if not b.torn:
		b.tear(at + Vector3(0, 8, 4))
	var fwd := Vector3(-at.x, 0, -at.z - 6.0).normalized()
	var side := fwd.cross(Vector3.UP)
	at.y = g(at.x, at.z) + 1.7
	b.look_at_point = Vector3.INF
	b.chest(at, fwd + side * 0.3, Vector3(0, -1, 0) + side * 0.7, eager)
	for i in 2:
		var sd := 1.0 if i == 0 else -1.0
		var p := at + side * sd * 6.5 + fwd * (3.5 + sd * 2.0)
		p.y = g(p.x, p.z) + 0.45
		b.hand(i, p, Body.held(Vector3(side.x * sd, 0.9 * sd, side.z * sd), fwd + side * sd * 0.5), 0.65, eager)
	b.aim("dead", 1.0, 0.8)
	b.aim("glow", 0.0, 0.8)
	b.aim("jaw", 0.7, 2.0)
	b.aim("nod", -0.7, 2.0)
	b.aim("shake", 0.0)


func _lie_felled() -> void:
	_is = FELLED
	_fall(Vector3(3, 0, 4), 2.0)
	hatchling.jump_to_goals()
	_burst = 1.0
	_place_walls()
	if memory().get("owed", false):
		_offer()


## What it leaves: its own first horn, standing in the floor.
func _offer() -> void:
	if is_instance_valid(_gift_at):
		return
	_gift_at = Node3D.new()
	add_child(_gift_at)
	var at := Vector3(0, 0, -11.0)
	at.y = g(at.x, at.z)
	_gift_at.position = at
	var w := WeaponBuilder.build(PlayerData.item(GIFT))
	_gift_at.add_child(w)
	w.scale = Vector3.ONE * 1.25
	w.position = Vector3(0, 0.45, 0)
	w.rotation = Vector3(0.14, 0.5, 0.10)
	var l := lamp(at + Vector3(0, 1.6, 0), Color(0.66, 0.80, 1.0), 1.4, 7.0)
	l.reparent(_gift_at)
	use_spot(at + Vector3(0, 1.0, 0), 2.6, func() -> String:
		return "Take what it leaves you" if is_instance_valid(_gift_at) and not _gift_at.is_queued_for_deletion() else "", _take)


func _take() -> void:
	if not is_instance_valid(_gift_at):
		return
	_gift_at.queue_free()
	memory()["owed"] = false
	memory()["gift"] = true
	PlayerData.add_item(GIFT)
	SecretSfx.play("solved", self, 0.9, -4.0)
	var it := PlayerData.item(GIFT)
	say("%s. %s" % [it.name, it.description], 8.0)


func _mind_it(delta: float, d: float) -> void:
	match _is:
		SEALED:
			_mind_keepers(delta, d)
			if _open_t >= 0.0:
				_open_t += delta
				_caul_mat.set_shader_parameter("gone", smoothstep(0.0, 1.0, clampf((_open_t - 1.0) / 3.5, 0.0, 1.0)))
				if _open_t > 3.0:
					_caul_body.collision_layer = 0
				if _open_t > 4.8:
					_is = ASLEEP
					_unseal()
		ASLEEP:
			if d < 110.0 and not is_instance_valid(boss):
				_call_it()
			hatchling.look_at_point = player.global_position + Vector3(0, 1.4, 0) if d < 32.0 and is_instance_valid(player) else Vector3.INF
			if d < 19.0 and absf(you().y) < 12.0 and is_instance_valid(player) and not Combat.is_dead(player):
				wake_it(player)
		FIGHTING:
			if is_instance_valid(boss) and boss.state == Mob.State.IDLE:
				_settle()
		FELLED:
			if int(memory().get("felled", -9)) != WorldTime.day() and d > 80.0:
				_is = ASLEEP
				boss = null
				_curl_up()
				hatchling.jump_to_goals()
	_mind_walls(delta)
	_drift(delta)
	if d < 120.0:
		hatchling.tick(delta)
		_caul_mat.set_shader_parameter("beat", hatchling.beat)


func tick(delta: float, d: float) -> void:
	_mind_it(delta, d)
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
		_heart[i].light_energy = [1.6, 0.9, 0.9][i] * (0.85 + 0.15 * sin(t * 0.7 + i) + pulse * 2.6 + (0.5 * hatchling.beat if _is != FELLED else 0.0))


func rest() -> void:
	if is_equal_approx(float(player.get("gravity_scale")) if is_instance_valid(player) and "gravity_scale" in player else 1.0, LIGHT):
		player.gravity_scale = 1.0
	_adrift = 0.0
	if is_instance_valid(boss) and not boss.is_dead():
		if _is == FIGHTING:
			_settle()
			hatchling.jump_to_goals()
		boss.queue_free()
		boss = null
	for id: StringName in keepers:
		if is_instance_valid(keepers[id]):
			keepers[id].queue_free()
	keepers.clear()
	_rise = 0.0
	_up = 0.0
	for it: Dictionary in _loose:
		(it.node as Node3D).transform = Transform3D(it.turn, it.home)


## For pictures (tests/place_shots.gd, --view=name:...:pose).
func show_as(pose: String) -> void:
	for id: StringName in keepers:
		if is_instance_valid(keepers[id]):
			keepers[id].queue_free()
	keepers.clear()
	var b := hatchling
	_is = 99                                  # nobody minds it
	if pose == "sealed":
		_caul_node.visible = true
		_call_keepers()
		return
	_unseal()
	if pose == "asleep":
		return
	b.look_at_point = player.global_position + Vector3(0, 1.5, 0)
	b.aim("glow", 1.0)
	var fl := func(x: float, z: float, y: float) -> Vector3: return Vector3(x, g(x, z) + y, z)
	match pose:
		"hang":
			b.chest(fl.call(0, 1, 9.0), Vector3(0, -0.42, -1), Vector3(0, -1, 0))
			b.hand(0, fl.call(4.6, -5, 0.45), Body.held(Vector3.DOWN, Vector3(0.3, 0, -1)), 0.25)
			b.hand(1, fl.call(-5.5, -3.5, 5.0), Body.held(Vector3(0.1, -0.8, -0.5), Vector3(-0.2, -0.2, -1)), 0.5)
			b.aim("jaw", 0.35)
		"crawl", "cry":
			b.tear(Vector3(0, 8, 12))
			_burst = 1.0
			_place_walls()
			b.chest(fl.call(0, -1, 5.2), Vector3(0, 0.5 if pose == "crawl" else 1.2, -1), Vector3(0, -1, -0.3))
			b.hand(0, fl.call(6.0, -7, 0.45), Body.held(Vector3.DOWN, Vector3(0.3, 0, -1)), 0.15)
			b.hand(1, fl.call(-5.4, -4, 0.45), Body.held(Vector3.DOWN, Vector3(-0.3, 0, -1)), 0.15)
			b.aim("jaw", 0.5 if pose == "crawl" else 1.05)
			b.aim("glow", 1.3)
		"dead":
			_lie_felled()
			_offer()
	b.jump_to_goals()
