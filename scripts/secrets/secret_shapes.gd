class_name SecretShapes
extends RefCounted
## The natural things of the hidden places, all modelled: the inside of a cave
## as one skin of rock, its trodden floor, loose stones, toadstools, icicles,
## carved tablets, the hooded watchers. SecretBuilder and SecretPlace place them.

const RuinStones := preload("res://scripts/outpost/town/ruin_stones.gd")
const J := preload("res://scripts/outpost/town/joinery.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")

## The sign each region's hidden places are marked with (RuinStones.sign_of).
const SIGNS := {"vale": 9, "deepwood": 8, "frost": 3, "badlands": 10, "mire": 1, "ashen": 5, "shimmer": 6, "highlands": 0, "vault": 5}

static var _mats := {}


## "wall": the region's own rock, bare. "floor": the same under trodden earth.
## "stones": loose stones. "toadstool": caps that glow at the gills.
static func material(kind: String, theme := "") -> ShaderMaterial:
	var id := kind + theme
	if not _mats.has(id):
		var m: ShaderMaterial
		if kind == "toadstool":
			m = ShaderMaterial.new()
			m.shader = load("res://art/shaders/glowcap.gdshader")
			var glow: Color = {"mire": Color(0.55, 0.95, 0.3)}.get(theme, Color(0.3, 0.95, 0.78))
			m.set_shader_parameter("glow", glow)
			m.set_shader_parameter("skin", glow.lerp(Color(0.3, 0.2, 0.14), 0.72))
			_mats[id] = m
			return m
		m = NatureMats.rock().duplicate()
		m.set_shader_parameter("one_rock", true)
		m.set_shader_parameter("instance_tint", 0.0)
		m.set_shader_parameter("piece_uv", true)
		m.set_shader_parameter("ground_match", 0.0)
		match kind:
			"wall":
				m.set_shader_parameter("rock_tile", 3.4)
				m.set_shader_parameter("normal_strength", 1.6)
				m.set_shader_parameter("cap_amount", 0.0)
				m.set_shader_parameter("damp_height", 1.6)
				m.set_shader_parameter("lift", {"ashen": 1.9, "vault": 0.8}.get(theme, 1.3))
			"outcrop":      # as the land's own rocks: its turf on top, bedded in its ground
				m.set_shader_parameter("rock_tile", 2.8)
				m.set_shader_parameter("normal_strength", 1.5)
				m.set_shader_parameter("cap_amount", 0.7)
				m.set_shader_parameter("ground_match", 0.35)
			"floor":
				m.set_shader_parameter("rock_tile", 2.4)
				m.set_shader_parameter("cap_amount", 0.92)
				m.set_shader_parameter("cap_force", {"frost": 2, "ashen": 5, "badlands": 8, "mire": 4}.get(theme, 8))
				m.set_shader_parameter("damp_height", 0.0)
				m.set_shader_parameter("cap_tint", {"frost": Color.WHITE, "ashen": Color.WHITE, "dug": Color(0.62, 0.5, 0.42), "badlands": Color(0.8, 0.7, 0.6), "mire": Color(0.9, 0.9, 0.9), "shimmer": Color(0.8, 0.76, 0.86)}.get(theme, Color(0.78, 0.68, 0.6)))
		_mats[id] = m
	if kind != "toadstool":
		BeyondTerrainTex.apply_to(_mats[id])
	return _mats[id]


static func _add(root: Node3D, mesh: Mesh, mat: Material, name_: String) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = name_
	mi.mesh = mesh
	mi.material_override = mat
	root.add_child(mi)
	return mi


# ---------------------------------------------------------------- the cave

## The rock you stand inside: a chamber of radius R round C under a rough vault
## `top` high, and the passage to the mouth. Seen from within only.
static func cave(root: Node3D, C: Vector3, R: float, top: float, hw: float, mouth_z: float, seed_value: int, theme: String, land: Callable, beside := false) -> void:
	var data := []
	await Pace.on_worker(func() -> void: data.append(_cave_skin(C, R, top, hw, mouth_z, seed_value).commit(null)), "secret: cave skin")
	if data.is_empty() or not is_instance_valid(root):
		return
	_add(root, data[0], material("wall", theme), "CaveRock")
	await Pace.rest("secret: cave rock")
	if not is_instance_valid(root):
		return
	var ground := [null if beside else _cave_floor(C, R, hw, mouth_z, seed_value, land)]      # beside: a worker may ask for the ground
	await Pace.on_worker(func() -> void:
		if beside:
			ground[0] = _cave_floor(C, R, hw, mouth_z, seed_value, land)
		data.append(ground[0].commit(null)), "secret: cave floor")
	if not is_instance_valid(root):
		return
	_add(root, data[1], material("floor", theme), "CaveFloor")


static func _cave_skin(C: Vector3, R: float, top: float, hw: float, mouth_z: float, seed_value: int) -> BeyondRocks.Shell:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.16
	n.fractal_octaves = 4
	var ridge := FastNoiseLite.new()
	ridge.seed = seed_value + 5
	ridge.frequency = 0.11
	ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	ridge.fractal_octaves = 3
	# how far the rock stands back from the plain vault, and how dark the crack there is
	var bite := func(p: Vector3) -> float:
		var beds := sin(p.y * 2.1 + n.get_noise_3dv(p * 0.7) * 5.0)      # ledges, bed over bed
		return n.get_noise_3dv(p) * 1.5 + ridge.get_noise_3dv(p * 1.6) * 0.55 + smoothstep(0.2, 0.9, beds) * 0.22
	var m := BeyondRocks.Shell.new()
	# chamber
	var nu := 104
	var nv := 40
	var pts := PackedVector3Array()
	var deep := PackedFloat32Array()
	for j in nv + 1:
		var v := pow(float(j) / nv, 0.85) * PI * 0.5
		for i in nu:
			var a := TAU * i / nu
			var r := (R + 0.35) * pow(maxf(cos(v), 0.0), 0.5)
			var y := -0.35 + (top + 0.35) * pow(sin(v), 0.92)
			var p := C + Vector3(sin(a) * r, y, cos(a) * r)
			var out := Vector3(sin(a) * cos(v), sin(v) * 0.9, cos(a) * cos(v)).normalized()
			var b: float = bite.call(p)
			# down where people walk the rock may only stand back, not lean in
			var low := 1.0 - smoothstep(1.4, 2.8, y)
			b = lerpf(b, maxf(b * 0.6, -0.12), low)
			pts.append(p + out * clampf(b, -1.5, 1.4))
			deep.append(clampf(b * 0.55, 0.0, 0.8))
	var idx := PackedInt32Array()
	for j in nv:
		for i in nu:
			var a := j * nu + i
			var b := j * nu + (i + 1) % nu
			var mid := (pts[a] + pts[b + nu]) * 0.5 - C
			if mid.z > 0.0 and absf(mid.x) < hw + 0.3 and mid.y < 3.35:
				continue
			for q: int in [a, b, b + nu, a, b + nu, a + nu]:
				idx.append(q)
	m.add(pts, idx, deep, 0.3, false)
	# passage: an arch drawn along from inside the chamber to the door
	var z0 := C.z + R - 1.1
	var nz := maxi(8, int((mouth_z - 0.25 - z0) / 0.32))
	var na := 34
	var tp := PackedVector3Array()
	var td := PackedFloat32Array()
	for j in nz + 1:
		var z := lerpf(z0, mouth_z - 0.25, float(j) / nz)
		var tidy := smoothstep(mouth_z - 1.6, mouth_z - 0.3, z)      # dressed back where the frame stands
		for i in na + 1:
			var a := PI * i / na
			var c := cos(a)
			var x := signf(c) * pow(absf(c), 0.45) * (hw + 0.42)
			var y := -0.35 + 4.25 * pow(maxf(sin(a), 0.0), 0.55)
			var p := Vector3(x, y, z)
			var out := Vector3(c, sin(a), 0).normalized()
			var b: float = bite.call(p) * 0.55
			tp.append(p + out * clampf(b, -0.22 if y < 2.4 else -0.55, 0.9) * (1.0 - tidy * 0.8))
			td.append(clampf(b * 0.8, 0.0, 0.8))
	var ti := PackedInt32Array()
	for j in nz:
		for i in na:
			var a := j * (na + 1) + i
			for q: int in [a, a + 1, a + na + 2, a, a + na + 2, a + na + 1]:
				ti.append(q)
	m.add(tp, ti, td, 0.3, false)
	return m


## Earth trodden hard down the middle, heaped against the rock at the sides.
static func _cave_floor(C: Vector3, R: float, hw: float, mouth_z: float, seed_value: int, land: Callable) -> BeyondRocks.Shell:
	var n := FastNoiseLite.new()
	n.seed = seed_value + 11
	n.frequency = 0.5
	n.fractal_octaves = 3
	var m := BeyondRocks.Shell.new()
	var lift := func(p: Vector3, side: float) -> float:
		return maxf(float(land.call(p.x, p.z)) + 0.05 if p.z < mouth_z - 0.6 else -1.0, 0.12) + n.get_noise_2d(p.x, p.z) * 0.05 + smoothstep(0.62, 1.05, side) * (0.24 + 0.3 * n.get_noise_2d(p.x * 0.6 + 50.0, p.z * 0.6))
	var pts := PackedVector3Array()
	var deep := PackedFloat32Array()
	var idx := PackedInt32Array()
	var nu := 56
	var nr := 18
	for j in nr + 1:
		for i in nu:
			var a := TAU * i / nu
			var r := (R + 1.3) * float(j) / nr
			var p := C + Vector3(sin(a) * r, 0, cos(a) * r)
			var side := r / R
			if p.z > C.z and absf(p.x) < hw + 0.6:      # no heap in the way out
				side = minf(side, absf(p.x) / (hw + 0.4) * 0.9)
			p.y = lift.call(p, side)
			pts.append(p)
			deep.append(0.0)
	for j in nr:
		for i in nu:
			var a := j * nu + i
			var b := j * nu + (i + 1) % nu
			for q: int in [a, b, b + nu, a, b + nu, a + nu]:
				idx.append(q)
	m.add(pts, idx, deep, 0.6, false)
	var sp := PackedVector3Array()
	var sd := PackedFloat32Array()
	var si := PackedInt32Array()
	var z0 := C.z + R + 0.2
	var nz := int((mouth_z + 0.9 - z0) / 0.35)
	for j in nz + 1:
		for i in 13:
			var x := (i / 6.0 - 1.0) * (hw + 0.7)
			var p := Vector3(x, 0, lerpf(z0, mouth_z + 0.9, float(j) / nz))
			p.y = lift.call(p, absf(x) / (hw + 0.4) * 0.9) + 0.004
			sp.append(p)
			sd.append(0.0)
	for j in nz:
		for i in 12:
			var a := j * 13 + i
			for q: int in [a, a + 1, a + 14, a, a + 14, a + 13]:
				si.append(q)
	m.add(sp, si, sd, 0.6, false)
	return m


## Turned earth lying on the land: a low heap `h` high whose edge runs out into
## the ground, clods and all. Pure work, for a worker; lay_earth() puts it down.
static func earth_mesh(c: Vector3, r: float, h: float, land: Callable, seed_value: int) -> Mesh:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 1.4
	n.fractal_octaves = 3
	var pts := PackedVector3Array()
	var deep := PackedFloat32Array()
	for j in 17:
		for i in 40:
			var a := TAU * i / 40.0
			var t := j / 16.0
			var w := r * t * (1.0 + n.get_noise_2d(cos(a) * 1.5, sin(a) * 1.5) * 0.45)
			var p := c + Vector3(sin(a) * w, 0, cos(a) * w)
			p.y = float(land.call(p.x, p.z)) + (1.0 - t * t) * h - 0.05 * t + (n.get_noise_2d(p.x * 2.2, p.z * 2.2) * 0.12) * (1.0 - t * 0.8)
			pts.append(p)
			deep.append(0.0)
	var idx := PackedInt32Array()
	for j in 16:
		for i in 40:
			var a := j * 40 + i
			var b := j * 40 + (i + 1) % 40
			for q: int in [a, b, b + 40, a, b + 40, a + 40]:
				idx.append(q)
	var m := BeyondRocks.Shell.new()
	m.add(pts, idx, deep, 0.5, false)
	return m.commit(null)


static func lay_earth(root: Node3D, m: Mesh) -> void:
	_add(root, m, material("floor", "dug"), "Earth")


const Pace := preload("res://scripts/ui/loading/load_pace.gd")


## Flat stones let into the ground from a to b, two abreast and out of step,
## some gone. `ground` gives the height at (x, z). Await it: it is sliced.
static func flags(tm: TownMesh, a: Vector3, b: Vector3, wide: float, key: String, rng: RandomNumberGenerator, ground: Callable) -> void:
	var along := (b - a) * Vector3(1, 0, 1)
	var length := along.length()
	var d := along / maxf(length, 0.01)
	var side := Vector3(-d.z, 0, d.x)
	var t := 0.3
	while t < length:
		await Pace.rest("secret: flags")
		var step := rng.randf_range(0.62, 0.92)
		var cut := rng.randf_range(-0.22, 0.22) * wide
		for s: float in [-1.0, 1.0]:
			if rng.randf() < 0.14:
				continue
			var w := wide * 0.5 + s * cut - 0.05
			var p := a + d * (t + rng.randf_range(-0.07, 0.07)) + side * (s * wide * 0.25 + cut * 0.5 + rng.randfn(0, 0.03))
			p.y = float(ground.call(p.x, p.z)) + rng.randf_range(-0.035, 0.005)
			Stones.block(tm, p, Vector3(w, 0.16, step - 0.06), key, Vector3(rng.randfn(0, 1.4), rad_to_deg(atan2(d.x, d.z)) + rng.randfn(0, 4.0), rng.randfn(0, 1.4)), 2, 0.09)
		t += step


# ---------------------------------------------------------------- small things

## Loose stones: `list` holds [position, size (Vector3), cut]. One mesh.
static func stones(root: Node3D, list: Array, rng: RandomNumberGenerator, name_ := "Stones", kind := "wall", theme := "") -> MeshInstance3D:
	return _add(root, stones_mesh(list, rng), material(kind, theme), name_)


## The mesh of stones() alone: pure work, safe on a worker thread.
static func stones_mesh(list: Array, rng: RandomNumberGenerator) -> ArrayMesh:
	var m := BeyondRocks.Shell.new()
	for s: Array in list:
		var turn := Basis.from_euler(Vector3(rng.randfn(0, 0.2), rng.randf() * TAU, rng.randfn(0, 0.2)))
		if s.size() > 3:      # laid just so
			turn = s[3]
		BeyondRocks._stone(m, rng, 4 if (s[1] as Vector3).length() > 2.2 else (3 if (s[1] as Vector3).length() > 1.0 else 2), s[2], Transform3D(turn * Basis.from_scale(s[1]), s[0]))
	return m.commit(null, true)


## Dripstone in the cave's own rock: ringed, knobbed, never quite straight.
static func dripstone(root: Node3D, list: Array, rng: RandomNumberGenerator, theme: String) -> void:
	_add(root, dripstone_mesh(list, rng), material("wall", theme), "Dripstone")


## The mesh of dripstone() alone: pure work, safe on a worker thread.
static func dripstone_mesh(list: Array, rng: RandomNumberGenerator) -> ArrayMesh:
	var m := BeyondRocks.Shell.new()
	var n := FastNoiseLite.new()
	n.frequency = 1.1
	for d: Array in list:
		var h: float = d[1]
		var up: float = d[2]
		var r := clampf(h * rng.randf_range(0.13, 0.24), 0.08, 0.34)
		var lean := Vector3(rng.randfn(0, 0.05), 0, rng.randfn(0, 0.05)) * h
		var pts := PackedVector3Array()
		var deep := PackedFloat32Array()
		for j in 19:
			var t := j / 18.0
			for i in 14:
				var a := TAU * i / 14.0
				var o := Vector3(cos(a), 0, sin(a))
				var q: Vector3 = (d[0] as Vector3) + lean * t * t + Vector3(0, up * h * (t * 1.06 - 0.06), 0)
				var w := r * (pow(1.0 - t, 0.85) + 0.9 * exp(-t * 14.0) + 0.05) * (1.0 + 0.6 * n.get_noise_3dv(q * 1.6 + o * 0.5) + 0.12 * sin(t * h * 16.0 + n.get_noise_1d(a * 3.0) * 3.0))
				if j == 18:
					w = 0.0
				pts.append(q + o * w)
				deep.append(0.0)
		var idx := PackedInt32Array()
		for j in 18:
			for i in 14:
				var a := j * 14 + i
				var b := j * 14 + (i + 1) % 14
				for q: int in [a, b, b + 14, a, b + 14, a + 14]:
					idx.append(q)
		m.add(pts, idx, deep, rng.randf(), up < 0.0)
	return m.commit(null, true)


## Skins rings of points with one smooth surface. rings[j][k], closed round k.
## `skip`(j, k) leaves a face out, for another material to fill.
static func skin(tm: TownMesh, rings: Array, key: String, grain := 1.0, skip := Callable()) -> void:
	var rows := rings.size()
	var n: int = rings[0].size()
	var nrm := []
	for j in rows:
		var line := []
		for k in n:
			var a: Vector3 = (rings[j][(k + 1) % n] as Vector3) - rings[j][(k + n - 1) % n]
			var b: Vector3 = (rings[mini(j + 1, rows - 1)][k] as Vector3) - rings[maxi(j - 1, 0)][k]
			line.append(b.cross(a).normalized())
		nrm.append(line)
	var girth := 0.0
	for k in n:
		girth += (rings[rows / 2][k] as Vector3).distance_to(rings[rows / 2][(k + 1) % n])
	girth = maxf(round(girth), 1.0)
	var up := 0.0
	for j in rows - 1:
		var step: float = (rings[j][0] as Vector3).distance_to(rings[j + 1][0])
		for k in n:
			if skip.is_valid() and skip.call(j, k):
				continue
			var i := (k + 1) % n
			var u0 := girth * k / n      # the bark's own width, so its ribs run straight up
			var u1 := girth * (k + 1) / n
			tm.quad(rings[j][k], rings[j][i], rings[j + 1][i], rings[j + 1][k], key,
				[Vector2(u0, up) * grain, Vector2(u1, up) * grain, Vector2(u1, up + step) * grain, Vector2(u0, up + step) * grain],
				[nrm[j][k], nrm[j][i], nrm[j + 1][i], nrm[j + 1][k]])
		up += step


## An old stump on ground given by `ground`: roots that are the trunk itself,
## spreading and going under, a broken rim, a rotten heart.
static func stump(tm: TownMesh, p: Vector3, r: float, h: float, rng: RandomNumberGenerator, ground: Callable) -> void:
	const N := 44
	var ph := rng.randf() * TAU
	var roots := []
	for k in 6:
		roots.append([TAU * k / 6.0 + rng.randfn(0, 0.14), rng.randf_range(0.7, 1.25)])
	var rings := []
	for q: Array in [[-0.45, 1.0], [0.0, 1.0], [0.14, 0.62], [0.3, 0.34], [0.55, 0.12], [1.0, 0.0]]:
		var ring := []
		for k in N:
			var a := TAU * k / N
			var d := Vector3(cos(a), 0, sin(a))
			var out := r * (0.86 + 0.14 * float(q[1]) + 0.04 * sin(a * 9.0 + ph) + 0.03 * sin(a * 17.0 + ph))
			for w: Array in roots:
				out += exp(-pow(wrapf(a - float(w[0]), -PI, PI) / 0.24, 2.0)) * r * (float(w[1]) * float(q[1]) + 0.07)
			var v := p + d * out
			v.y = lerpf(float(ground.call(v.x, v.z)), p.y, 1.0 - float(q[1])) + h * float(q[0])
			if q[0] == 1.0:
				v.y += h * (0.09 * sin(a * 2.0 + ph) + 0.06 * sin(a * 7.0 + ph) + 0.05 * sin(a * 19.0))
			ring.append(v)
		rings.append(ring)
	skin(tm, rings, "great_bark")
	var inside := [rings[-1]]
	for q: Array in [[0.82, -0.05], [0.7, -0.3], [0.0, -0.42]]:
		var ring := []
		for k in N:
			var o: Vector3 = (rings[-1][k] as Vector3) - p
			ring.append(p + Vector3(o.x * float(q[0]), lerpf(o.y, h, 0.6) + h * float(q[1]), o.z * float(q[0])))
		inside.append(ring)
	skin(tm, inside, "bark", 0.6)


## A toadstool: a bent stalk with a skirt, a cap with a rolled rim and gills.
static func toadstool(tm: TownMesh, p: Vector3, h: float, cap_key: String, rng: RandomNumberGenerator) -> void:
	var lean := Vector3(rng.randfn(0, 0.13), 0, rng.randfn(0, 0.13)) * h
	var r := h * rng.randf_range(0.42, 0.66)
	var head := p + lean + Vector3(0, h, 0)
	tm.tube([p - Vector3(0, h * 0.08, 0), p + Vector3(0, h * 0.14, 0), p + lean * 0.35 + Vector3(0, h * 0.5, 0), p + lean * 0.8 + Vector3(0, h * 0.8, 0), head],
		[h * 0.13, h * 0.125, h * 0.075, h * 0.07, h * 0.085], "mushroom_stem", 9)
	tm.lathe(p + lean * 0.7 + Vector3(0, h * 0.68, 0), [Vector2(h * 0.075, 0.04 * h), Vector2(h * 0.15, 0), Vector2(h * 0.155, 0.012 * h), Vector2(h * 0.08, 0.075 * h)], 11, "mushroom_stem")
	var flat := rng.randf_range(0.42, 0.85)
	tm.lathe(head - Vector3(0, r * 0.1, 0), [Vector2(h * 0.07, r * 0.13), Vector2(r * 0.55, r * 0.1), Vector2(r * 0.93, -r * 0.02), Vector2(r, 0.0), Vector2(r * 1.0, r * 0.1),
		Vector2(r * 0.88, r * 0.34 * flat), Vector2(r * 0.62, r * 0.62 * flat), Vector2(r * 0.3, r * 0.82 * flat), Vector2(0, r * 0.9 * flat)], 17, cap_key,
		Vector3(rng.randfn(0, 0.1), 0, rng.randfn(0, 0.1)))


## A clump of them, the biggest in the middle.
static func toadstools(tm: TownMesh, p: Vector3, h: float, cap_key: String, rng: RandomNumberGenerator, ground := Callable()) -> void:
	toadstool(tm, p, h, cap_key, rng)
	for k in rng.randi_range(2, 5):
		var a := rng.randf() * TAU
		var q := p + Vector3(cos(a), 0, sin(a)) * h * rng.randf_range(0.4, 1.0)
		if ground.is_valid():
			q.y = float(ground.call(q.x, q.z))
		toadstool(tm, q, h * rng.randf_range(0.22, 0.6), cap_key, rng)


## Dripstone or an icicle, `h` long from p; `up` = 1 stands, -1 hangs.
static func drip(tm: TownMesh, p: Vector3, h: float, up: float, key: String, rng: RandomNumberGenerator) -> void:
	var pts := []
	var rs := []
	var r := h * rng.randf_range(0.11, 0.2)
	for k in 7:
		var t := k / 6.0
		pts.append(p + Vector3(rng.randfn(0, 0.012) * h, up * (t * h * 1.08 - h * 0.08), rng.randfn(0, 0.012) * h))
		rs.append(maxf(r * pow(1.0 - t, 1.25) * (1.0 + 0.22 * sin(t * 19.0 + p.x * 5.0)), 0.004) * (1.7 if k == 0 else 1.0))
	tm.tube(pts, rs, key, 10)


## A long bone with knuckled ends.
static func bone(tm: TownMesh, p: Vector3, yaw: float, length: float) -> void:
	var d := Vector3(cos(yaw), 0, sin(yaw)) * length * 0.5
	var r := length * 0.055
	tm.tube([p - d, p - d * 0.8, p - d * 0.3, p + d * 0.4, p + d * 0.82, p + d], [r * 1.5, r * 1.25, r * 0.85, r * 0.85, r * 1.2, r * 1.6], "bone", 8)
	for s: float in [-1.0, 1.0]:
		for q: float in [-1.0, 1.0]:
			tm.blob(p + d * s + Vector3(-d.z, 0, d.x).normalized() * r * q, Vector3.ONE * r * 1.35, "bone", 7, 5)


## A sign cut in a flat face at c (looking along +Z), about 2r across.
static func sign_at(tm: TownMesh, c: Vector3, r: float, which: int, mat: String) -> void:
	RuinStones.cut(tm, func(x: float, y: float) -> Vector3: return c + Vector3(x, y, 0), RuinStones.sign_of(which, Vector2.ZERO, r * 2.0), r * 0.13, mat)


## A tall round-headed tablet at `foot` (looking along +Z): the region's sign
## in its head, a cut border, lines of old writing, two of them still alight. Await it.
static func tablet(tm: TownMesh, foot: Vector3, w: float, h: float, which: int, key: String, glow: String, seed_value: int) -> void:
	tm.push(Transform3D(Basis(), foot))
	var front := RuinStones.slab(tm, h, w, 0.5, 1, seed_value, key)
	await Pace.rest("secret: tablet")
	var r := J.dice(seed_value)
	RuinStones.cut(tm, front, RuinStones.sign_of(which, Vector2(0, h * 0.72), w * 0.4), w * 0.022, glow)
	var x := w * 0.41
	RuinStones.cut(tm, front, [[Vector2(-x, h * 0.1), Vector2(-x, h * 0.3), Vector2(-x, h * 0.5), Vector2(-x, h * 0.78)], [Vector2(x, h * 0.1), Vector2(x, h * 0.3), Vector2(x, h * 0.5), Vector2(x, h * 0.78)],
		[Vector2(-x, h * 0.52), Vector2(-x * 0.3, h * 0.525), Vector2(x * 0.4, h * 0.52), Vector2(x, h * 0.525)]], 0.035)
	for k in 6:
		await Pace.rest("secret: tablet")
		RuinStones.cut(tm, front, RuinStones.writing(r, -x * 0.9, x * (0.9 if k < 5 else 0.2), h * (0.47 - k * 0.062), h * 0.042), 0.02, glow if k in [1, 4] else RuinStones.CUT)
	tm.pop()


## A hooded watcher in a long robe, carved from one stone; looks along +Z.
## `sword`: both hands on a great sword stood before it. Otherwise it points.
static func watcher(tm: TownMesh, h: float, key: String, glow: String, sword: bool, seed_value: int) -> void:
	var s := h / 2.65
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.9
	# (the middle of each sheet is at the back, so that is the side that counts)
	# the robe: folds that deepen toward the hem, drawn in at the waist
	var body := [[0.0, 0.60], [0.06, 0.58], [0.4, 0.49], [0.9, 0.41], [1.25, 0.37], [1.5, 0.41], [1.72, 0.45], [1.86, 0.38], [1.98, 0.22]]
	var wide := func(y: float) -> float:
		for k in body.size() - 1:
			if y <= body[k + 1][0]:
				return lerpf(body[k][1], body[k + 1][1], (y - body[k][0]) / (body[k + 1][0] - body[k][0]))
		return 0.22
	J.sheet(tm, 60, 26, key, Vector3.FORWARD, Vector2(3.0, 2.0) * s, func(u: float, v: float) -> Vector3:
		var y := v * 1.98
		var a := u * TAU
		var fold := (sin(a * 9.0 + n.get_noise_1d(y * 2.0) * 3.0 + n.get_noise_1d(a * 3.0) * 4.0) * 0.5 + 0.5) * lerpf(0.075, 0.012, smoothstep(0.0, 1.5, y))
		var r: float = float(wide.call(y)) - fold + n.get_noise_2d(a * 2.0, y * 3.0) * 0.02
		return Vector3(sin(a) * r, y, cos(a) * r * (0.78 if y > 1.2 else 0.9)) * s)
	# the hood: a peak at the back, open at the front over nothing but dark
	J.sheet(tm, 34, 16, key, Vector3.FORWARD, Vector2(1.4, 0.8) * s, func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var y := v * 0.72
		var r := 0.33 * pow(maxf(1.0 - pow(v, 2.6), 0.0), 0.5) * (1.0 + 0.12 * (1.0 - v))
		var front := smoothstep(0.55, 0.95, cos(a))
		var dent := front * smoothstep(0.05, 0.25, v) * smoothstep(0.86, 0.6, v)
		return Vector3(sin(a) * r, 1.84 + y, cos(a) * r * 1.12 * (1.0 - dent * 0.62) - v * v * 0.1) * s)
	tm.tube(range(13).map(func(k: int) -> Vector3:
		var a := PI * (0.04 + 0.92 * k / 12.0)
		return Vector3(cos(a) * 0.235, 2.0 + sin(a) * 0.42, 0.29 - sin(a) * 0.03) * s), range(13).map(func(_k: int) -> float: return 0.045 * s), key, 7)
	for sx: float in [-1.0, 1.0]:
		tm.blob(Vector3(sx * 0.075, 2.2, 0.155) * s, Vector3(0.036, 0.013, 0.012) * s, glow, 8, 4)
	if sword:
		for sx: float in [-1.0, 1.0]:
			tm.tube([Vector3(sx * 0.4, 1.74, 0.0) * s, Vector3(sx * 0.46, 1.42, 0.16) * s, Vector3(sx * 0.32, 1.3, 0.36) * s, Vector3(sx * 0.1, 1.42, 0.46) * s], [0.15 * s, 0.16 * s, 0.155 * s, 0.115 * s], key, 10)
			for k in 4:
				tm.tube([Vector3(sx * 0.07, 1.36 + k * 0.045, 0.47) * s, Vector3(sx * 0.05, 1.36 + k * 0.045, 0.545) * s, Vector3(-sx * 0.02, 1.36 + k * 0.045, 0.55) * s], [0.026 * s, 0.026 * s, 0.02 * s], key, 6)
		var blade := func(x: float, y: float) -> Vector3: return Vector3(x, y, 0.5) * s
		J.sheet(tm, 8, 10, key, Vector3.BACK, Vector2(0.4, 1.2) * s, func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var half := 0.085 * (smoothstep(0.0, 0.1, v) * 0.9 + 0.1)
			return Vector3(cos(a) * half, 0.03 + v * 1.17, 0.5 + sin(a) * 0.026) * s)
		RuinStones.cut(tm, func(x: float, y: float) -> Vector3: return (blade.call(x, y) as Vector3) + Vector3(0, 0, 0.022 * s), [[Vector2(0, 0.3), Vector2(0, 0.7), Vector2(0, 1.1)]], 0.03)
		tm.tube([Vector3(-0.27, 1.17, 0.5) * s, Vector3(-0.1, 1.22, 0.5) * s, Vector3(0.1, 1.22, 0.5) * s, Vector3(0.27, 1.17, 0.5) * s], [0.045 * s, 0.032 * s, 0.032 * s, 0.045 * s], key, 8)
		tm.tube([Vector3(0, 1.2, 0.5) * s, Vector3(0, 1.62, 0.5) * s], [0.03 * s, 0.03 * s], key, 8)
		tm.blob(Vector3(0, 1.66, 0.5) * s, Vector3(0.055, 0.055, 0.05) * s, key, 10, 6)
	else:
		tm.tube([Vector3(-0.4, 1.74, 0.0) * s, Vector3(-0.46, 1.4, 0.12) * s, Vector3(-0.3, 1.22, 0.3) * s, Vector3(-0.02, 1.2, 0.38) * s], [0.15 * s, 0.15 * s, 0.14 * s, 0.1 * s], key, 10)
		tm.tube([Vector3(0.38, 1.76, 0.0) * s, Vector3(0.42, 1.66, 0.3) * s, Vector3(0.36, 1.68, 0.62) * s], [0.14 * s, 0.15 * s, 0.175 * s], key, 11)      # a wide sleeve
		tm.tube([Vector3(0.36, 1.7, 0.56) * s, Vector3(0.35, 1.72, 0.74) * s, Vector3(0.35, 1.72, 0.82) * s], [0.06 * s, 0.05 * s, 0.045 * s], key, 8)
		tm.tube([Vector3(0.36, 1.735, 0.8) * s, Vector3(0.36, 1.74, 0.98) * s], [0.021 * s, 0.014 * s], key, 6)
		for k in 3:
			tm.tube([Vector3(0.335 - k * 0.028, 1.715, 0.8) * s, Vector3(0.335 - k * 0.028, 1.7, 0.88) * s, Vector3(0.34 - k * 0.028, 1.665, 0.84) * s], [0.02 * s, 0.02 * s, 0.015 * s], key, 6)


## A soft puff for dust, spray and motes (instead of a ball).
static func puff(size: float, colour: Color) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.45, Color(1, 1, 1, 0.42))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	var m := StandardMaterial3D.new()
	m.albedo_texture = t
	m.albedo_color = colour
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	q.material = m
	return q
