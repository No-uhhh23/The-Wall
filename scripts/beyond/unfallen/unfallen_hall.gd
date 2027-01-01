class_name UnfallenHall
extends Node3D
## Inside the Unfallen: the lined road, and the round hall where the wave holds
## one street of a drowned town. The street was torn up whole and hangs wound
## three times round a raised stone arm, its lamps still lit. In the palm at the
## top lie the people the second titan caught. Built once by Unfallen, in slices.
##
## All places here are in the wave's own frame (Unfallen.AT is the origin).

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Foley := preload("res://scripts/polish/foley.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const C := Unfallen.HALL
const R := 27.0                 # the street's middle line
const HALF := 3.9               # half its width
const A0 := 0.34                # where it leaves the ground and where it ends (radians, 0 = east, growing southward)
const A1 := TAU * 3.0
const CLIMB := 109.0
const PALM := Vector3(-3.0, 209.0, -190.0)
## Level places along it, where the houses stand: [angle, half length in metres]
const LEVEL := [[2.35, 6.5], [4.55, 6.0], [7.35, 7.0], [9.6, 7.5], [12.1, 6.0], [14.2, 5.5], [16.3, 6.5]]
const SOIL := "unfallen_soil"      # torn earth, see _earth()
const ROCK := "unfallen_rock"
const LEAF := Color(0.52, 0.60, 0.22)
const LANTERN := Color(1.0, 0.74, 0.42)

var wave: Unfallen
var runners: UnfallenRunners
var rng := RandomNumberGenerator.new()
var _heights := PackedFloat32Array()
var _sleepers: Array[Adventurer] = []
var _drifting: Node3D


func build() -> void:
	rng.seed = 300
	_measure_street()
	_earth()
	await _shell()
	_light()
	await Pace.rest("unfallen: light")
	await _road()
	await Pace.rest("unfallen: road")
	runners = UnfallenRunners.new()
	runners.name = "Runners"
	runners.wave = wave
	add_child(runners)
	await runners.build()
	for part: Callable in [_street, _houses, _street_life, _floor, _drift]:
		if not is_inside_tree():      # you left meanwhile
			return
		await part.call()
	if not is_inside_tree():
		return
	await Pace.rest("unfallen: adrift")
	_out_of_the_sun(self)
	await _palm()
	wave.slipped.connect(_one_breath)


func _process(delta: float) -> void:
	# From outside only the mouths of the road can be looked into.
	if is_instance_valid(wave.player):
		var p := to_local(wave.player.global_position)
		visible = p.y < 330.0 and Vector2(p.x, p.z - C.z).length() < 420.0
		_open_hall(not wave.built or _looks_in(p))
		_dressed -= delta
		if _dressed < 0.0 and _open:
			_dressed = 1.0
			_let_cast(wave.player)
	if _drifting:
		_drifting.rotate_y(delta * 0.012)


## Can the hall itself be seen from here? Only from inside, or from outside in
## line with the road.
static func _looks_in(p: Vector3) -> bool:
	if Vector2(p.x, p.z - C.z).length() < Unfallen.HALL_RADIUS + 16.0 or p.y > C.y + 80.0:
		return true
	var look: Vector2 = Unfallen.LOOKS[0 if p.z > C.z else 1]
	return Unfallen.sees_through(p, look.x, look.y)


var _dressed := 0.0

## That noon gives the player a shadow too, whatever they have just put on.
static func _let_cast(who: Node) -> void:
	for g: GeometryInstance3D in who.find_children("*", "GeometryInstance3D", true, false):
		g.layers |= Unfallen.INSIDE_LAYER


var _deep: Array[Node3D] = []       # houses, street, floor, lights: all that is not in the road
var _open := true

func _open_hall(on: bool) -> void:
	if on == _open:
		return
	_open = on
	if on:
		for n in _deep:
			if is_instance_valid(n):
				n.visible = true
		_deep.clear()
		return
	for n: Node in get_children():
		if not n is Node3D or not n.visible or n.name in [&"Lining", &"Road", &"Runners"] or n is ReflectionProbe:
			continue
		if n is Light3D and Vector2(n.position.x, n.position.z - C.z).length() > Unfallen.HALL_RADIUS:
			continue         # it lights the road
		n.visible = false
		_deep.append(n)


## Torn earth for the underside of the street, and the stones that hang with it.
func _earth() -> void:
	if TownMats._cache.has(SOIL):
		return
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/unfallen_soil.gdshader")
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	TownMats._cache[SOIL] = m
	m = ShaderMaterial.new()
	m.shader = load("res://art/shaders/monument.gdshader")
	m.set_shader_parameter("buried", 0.0)
	m.set_shader_parameter("bed_size", 0.9)
	m.set_shader_parameter("base", Color(0.66, 0.57, 0.46))
	m.set_shader_parameter("band", Color(0.50, 0.42, 0.35))
	m.set_shader_parameter("deep", Color(0.18, 0.14, 0.12))
	m.set_shader_parameter("dust_amount", 0.5)
	TownMats._cache[ROCK] = m


# --- where the street runs ---------------------------------------------------------

func _measure_street() -> void:
	var n := 600
	var raw := PackedFloat32Array([0.0])
	for i in range(1, n + 1):
		var a := lerpf(A0, A1, float(i) / n)
		var k := 1.0
		for l: Array in LEVEL:
			k *= smoothstep(float(l[1]) - 0.6, float(l[1]) + 1.6, absf(a - float(l[0])) * R)
		raw.append(raw[-1] + k)
	for v in raw:
		_heights.append(v / raw[-1] * CLIMB)


func height(a: float) -> float:
	var f := clampf(inverse_lerp(A0, A1, a), 0.0, 1.0) * (_heights.size() - 1)
	var i := mini(int(f), _heights.size() - 2)
	return lerpf(_heights[i], _heights[i + 1], f - i)


## A spot on the street: angle, distance out from its middle line.
func spot(a: float, out := 0.0, up := 0.0) -> Vector3:
	return C + Vector3(cos(a) * (R + out), height(a) + up, sin(a) * (R + out))


## Yaw in degrees of something whose +Z should look at the hall's middle (or away from it).
func facing(a: float, inward := true) -> float:
	var s := -1.0 if inward else 1.0
	return rad_to_deg(atan2(cos(a) * s, sin(a) * s))


# --- walls and light ----------------------------------------------------------------

func _shell() -> void:
	var lining := MeshInstance3D.new()
	lining.name = "Lining"
	lining.mesh = await wave._loaded("lining.res")
	lining.material_override = wave.inside_material
	lining.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED   # no sun in here but the old one
	lining.layers = Unfallen.SHELL_LAYER
	add_child(lining)
	await Pace.next("unfallen: lining")
	wave._solid("lining_shape.res", self, "stone")
	await Pace.rest("unfallen: lining")
	var arm := MeshInstance3D.new()
	arm.name = "Arm"
	arm.mesh = await wave._loaded("arm.res")
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/monument.gdshader")
	m.set_shader_parameter("base", Color(0.74, 0.62, 0.48))
	m.set_shader_parameter("band", Color(0.56, 0.45, 0.36))
	m.set_shader_parameter("deep", Color(0.15, 0.12, 0.12))
	m.set_shader_parameter("dust", Color(0.72, 0.64, 0.48))
	m.set_shader_parameter("dust_amount", 0.35)
	m.set_shader_parameter("buried", 0.0)
	m.set_shader_parameter("bed_size", 4.5)
	arm.material_override = m
	add_child(arm)
	wave._solid("arm_shape.res", self, "stone")
	await Pace.rest("unfallen: arm")


## Everything in here is lit by the hall's own lights only: the sun neither
## touches it nor draws it into its shadow maps, which saves half the draws.
func _out_of_the_sun(under: Node) -> void:
	for n: Node in under.find_children("*", "GeometryInstance3D", true, false):
		if n.name != &"Lining" and not n is GPUParticles3D:
			(n as GeometryInstance3D).layers = Unfallen.INSIDE_LAYER
	var sun := wave.sun()
	if sun:
		sun.light_cull_mask &= ~Unfallen.INSIDE_LAYER
		if "shadow_caster_mask" in sun:
			sun.set("shadow_caster_mask", int(sun.get("shadow_caster_mask")) & ~Unfallen.INSIDE_LAYER)


func _light() -> void:
	# That afternoon's sun, coming down the well the wave left.
	var noon := SpotLight3D.new()
	noon.position = C + Vector3(-5, 139, 4)
	noon.rotation_degrees = Vector3(-90, 0, 0)
	noon.light_color = Color(1.0, 0.82, 0.54)
	noon.light_energy = 6.5
	noon.spot_range = 200.0
	noon.spot_angle = 56.0
	noon.spot_attenuation = 0.45
	noon.shadow_enabled = true
	noon.shadow_blur = 2.0
	noon.shadow_bias = 0.35             # it grazes the standing fingers
	noon.shadow_normal_bias = 5.0
	# Only what stands in here, and whoever walks in (_let_cast): its cone also
	# reaches the forest outside, which cost more than the hall itself.
	noon.set("shadow_caster_mask", Unfallen.INSIDE_LAYER)
	_fade(noon, 420.0)
	add_child(noon)
	for l: Array in [[C + Vector3(-17, 16, 8), 52.0, 1.5], [C + Vector3(-15, 58, -10), 58.0, 1.4], [C + Vector3(-12, 100, 10), 56.0, 1.5], [C + Vector3(6, 132, 0), 52.0, 1.3],
			[PALM + Vector3(-6, 13, 5), 24.0, 1.1],      # what the standing light gives back
			[Vector3(0, 0, -8), 32.0, 1.2], [Vector3(0, 0, -62), 34.0, 1.3], [Vector3(0, 0, -112), 32.0, 1.2],
			[Vector3(0, 0, -275), 34.0, 1.2], [Vector3(0, 0, -335), 36.0, 1.3], [Vector3(0, 0, -400), 36.0, 1.3], [Vector3(0, 0, -465), 36.0, 1.3], [Vector3(0, 0, -520), 32.0, 1.1]]:
		var o := OmniLight3D.new()
		o.position = l[0] if (l[0] as Vector3).y > 0.0 else Vector3(0, Unfallen.road_y(l[0].z) + 9.0, l[0].z)
		o.light_color = Color(1.0, 0.76, 0.46)
		o.light_energy = float(l[2]) * 1.7
		o.omni_range = l[1]
		o.omni_attenuation = 0.8
		_fade(o, 260.0)
		add_child(o)
	# The sky outside does not light the inside.
	for b: Array in [[C + Vector3(0, 78, 0), Vector3(104, 190, 104)], [Vector3(0, 100, -56), Vector3(34, 60, 160)], [Vector3(0, 78, -390), Vector3(34, 110, 300)]]:
		var p := ReflectionProbe.new()
		p.position = b[0]
		p.size = b[1]
		p.interior = true
		p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		p.ambient_color = Color(0.72, 0.56, 0.42)
		p.ambient_color_energy = 0.62
		p.update_mode = ReflectionProbe.UPDATE_ONCE
		p.intensity = 0.3
		p.cull_mask = 0
		p.max_distance = 60.0
		p.blend_distance = 6.0
		add_child(p)
	var hum := AudioStreamPlayer3D.new()
	hum.bus = Foley.bus()
	hum.stream = Foley.stream("wind")
	hum.pitch_scale = 0.42
	hum.volume_db = -9.0
	hum.unit_size = 40.0
	hum.max_distance = 260.0
	hum.position = C + Vector3(0, 40, 0)
	hum.autoplay = true
	hum.finished.connect(hum.play)
	add_child(hum)


func _fade(l: Light3D, from: float) -> void:
	l.distance_fade_enabled = true
	l.distance_fade_begin = from
	l.distance_fade_shadow = from
	l.distance_fade_length = 60.0


# --- the road --------------------------------------------------------------------------

## What is left of the paving, on the land's own ground: whole in the middle,
## breaking up at its edges.
func _road() -> void:
	var tm := TownMesh.new()
	var z := Unfallen.SOUTH + 34.0
	var row: Array = []
	var noise := FastNoiseLite.new()
	noise.seed = 9
	noise.frequency = 0.11
	while z > Unfallen.NORTH - 26.0:
		var next: Array = []
		var l := -3.3 + noise.get_noise_2d(z, 0.0) * 1.5
		var r := 3.3 + noise.get_noise_2d(z, 90.0) * 1.5
		for k in 5:
			var x := lerpf(l, r, k / 4.0)
			next.append(Vector3(x, wave.ground(x, z) + (0.07 if k in [1, 2, 3] else -0.05), z))
		if not row.is_empty():
			for k in 4:
				var q := [row[k], row[k + 1], next[k + 1], next[k]]
				tm.quad(q[0], q[1], q[2], q[3], "cobble", q.map(func(v: Vector3) -> Vector2: return Vector2(v.x, v.z)), [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
		row = next
		z -= 2.0
		await Pace.rest("unfallen: paving")
	# Kerb stones that kept their place.
	z = Unfallen.SOUTH + 20.0
	while z > Unfallen.NORTH:
		for side: float in [-1.0, 1.0]:
			if rng.randf() < 0.55:
				var x := side * (4.2 + rng.randf() * 0.9)
				var g := wave.ground(x, z)
				TownProps.boulder(tm, Vector3(x, g + 0.05, z), Vector3(rng.randf_range(0.25, 0.5), rng.randf_range(0.16, 0.34), rng.randf_range(0.3, 0.6)), rng.randi(), ROCK)
		z -= rng.randf_range(2.4, 7.0)
		await Pace.rest("unfallen: kerb")
	await tm.commit_paced(self, "Road", false)


# --- the street ------------------------------------------------------------------------

func _street() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 21
	noise.frequency = 0.09
	var lump := FastNoiseLite.new()
	lump.seed = 22
	lump.frequency = 0.21
	lump.fractal_octaves = 3
	var parts := 6      # one mesh for each half turn, so what is out of sight is not drawn
	var steps := int(R * (A1 - A0) / 0.9)
	for part in parts:
		var tm := TownMesh.new()
		var faces := PackedVector3Array()
		var last: Array = []
		var hang: Array = []         # the torn side: places and which way they look
		for i in range(steps * part / parts, steps * (part + 1) / parts + 1):
			var a := lerpf(A0, A1, float(i) / steps)
			var arc := a * R
			var ends := clampf(smoothstep(0.0, 5.0, arc - A0 * R), 0.0, 1.0)
			var inn := -HALF + noise.get_noise_2d(arc, 0.0) * 0.8
			var out := HALF + 0.3 + noise.get_noise_2d(arc, 50.0) * 0.9
			var ring := [spot(a, inn, -0.12), spot(a, -2.6, 0.0), spot(a, 0.0, 0.07), spot(a, 2.6, 0.0), spot(a, out, -0.10)]
			var under := _torn(a, inn, out, ends, lump)
			if not last.is_empty():
				var along := arc - R * (A1 - A0) / steps
				for k in 4:
					var q := [last[k], last[k + 1], ring[k + 1], ring[k]]
					var uvs := [Vector2(k * 2.0, along), Vector2(k * 2.0 + 2.0, along), Vector2(k * 2.0 + 2.0, arc), Vector2(k * 2.0, arc)]
					tm.quad(q[0], q[1], q[2], q[3], "cobble" if k in [1, 2] else "flagstone", uvs, [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
					for v: int in [0, 1, 2, 0, 2, 3]:
						faces.append(q[v])
				# Underneath a head only has to stop somewhere: every third point will do.
				for k in range(0, UNDER - 1, 3):
					for v: Vector3 in [hang[-1][k], hang[-1][k + 3], under[k + 3], hang[-1][k], under[k + 3], under[k]]:
						faces.append(v)
			hang.append(under)
			last = ring
			await Pace.rest("unfallen: street earth")
		_skin(tm, hang)
		await Pace.rest("unfallen: street skin")
		await _hanging(tm, part, parts, steps)
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		tm.add_shape(shape, Transform3D.IDENTITY, "stone")
		tm.one_shadow = true
		await tm.commit_paced(self, "Street%d" % part)
		await Pace.rest("unfallen: street")


## One slice through the earth under the paving, from the outer edge round to
## the inner: cut back under the stones, then in lumps and hollows.
const UNDER := 13

func _torn(a: float, inn: float, out: float, ends: float, lump: FastNoiseLite) -> Array:
	var pts: Array = []
	var arc := a * R
	var deep := (1.7 + 1.5 * absf(lump.get_noise_2d(arc * 0.25, 120.0))) * ends + 0.3
	for k in UNDER:
		var u := float(k) / (UNDER - 1)
		var side := lerpf(out, inn, u)
		var down := pow(sin(PI * u), 0.55) * deep
		if k == 0 or k == UNDER - 1:
			pts.append(spot(a, side - signf(side) * 0.10, -0.13))
			continue
		if k == 1 or k == UNDER - 2:
			side = (out if k == 1 else inn) - signf(side) * 0.55      # the paving stands out over it
			down = 0.42
		var n := lump.get_noise_3d(arc, side * 1.3, 0.0)
		var clods := absf(lump.get_noise_3d(arc * 2.7, side * 2.7, 40.0))
		down += (n * 1.9 + clods * 1.3 - 0.35) * smoothstep(0.0, 0.25, minf(u, 1.0 - u)) * ends
		pts.append(spot(a, side + lump.get_noise_3d(arc * 1.9, side, 80.0) * 0.5, -maxf(down, 0.30)))
	return pts


func _skin(tm: TownMesh, rows: Array) -> void:
	var nrm: Array = []
	for i in rows.size():
		var line: Array = []
		for k in UNDER:
			var du: Vector3 = rows[mini(i + 1, rows.size() - 1)][k] - rows[maxi(i - 1, 0)][k]
			var dv: Vector3 = rows[i][mini(k + 1, UNDER - 1)] - rows[i][maxi(k - 1, 0)]
			line.append(dv.cross(du).normalized())
		nrm.append(line)
	if (nrm[rows.size() / 2][UNDER / 2] as Vector3).y > 0.0:
		for line: Array in nrm:
			for k in UNDER:
				line[k] = -line[k]
	for i in rows.size() - 1:
		for k in UNDER - 1:
			tm.quad(rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], rows[i + 1][k], SOIL, [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN],
				[nrm[i][k], nrm[i][k + 1], nrm[i + 1][k + 1], nrm[i + 1][k]])


## What sticks out of the torn side: paving broken off along the edges, stones, roots.
func _hanging(tm: TownMesh, part: int, parts: int, steps: int) -> void:
	var edge := FastNoiseLite.new()     # the same edges as in _street()
	edge.seed = 21
	edge.frequency = 0.09
	var i := steps * part / parts
	while i < steps * (part + 1) / parts:
		var a := lerpf(A0, A1, float(i) / steps)
		var level := 1.0 if absf(height(a + 0.03) - height(a - 0.03)) < 0.01 else 0.0
		for side: float in [-1.0, 1.0]:
			if rng.randf() < (0.30 if side > 0.0 and level > 0.0 else 0.62):
				var brink := (-HALF + edge.get_noise_2d(a * R, 0.0) * 0.8) if side < 0.0 else (HALF + 0.3 + edge.get_noise_2d(a * R, 50.0) * 0.9)
				var wide := rng.randf_range(0.5, 1.0)
				tm.box(spot(a, brink + side * rng.randf_range(-0.28, 0.10), -0.17 - rng.randf() * 0.05), Vector3(wide, rng.randf_range(0.10, 0.17), rng.randf_range(0.55, 1.0)), "flagstone",
					Vector3(rng.randf_range(-3, 3), -rad_to_deg(a) + rng.randf_range(-20, 20), -side * rng.randf_range(1.0, 13.0)), false)
		i += 1
		await Pace.rest("unfallen: street edge")
	for n in 22:
		var a := lerpf(A0, A1, (part + rng.randf()) / parts)
		if a < A0 + 0.35:
			continue
		var big := pow(rng.randf(), 2.5)
		TownProps.boulder(tm, spot(a, rng.randf_range(-3.0, 3.4), rng.randf_range(-2.3, -1.2) - big * 0.7), Vector3(1, 0.7, 1.2) * (0.22 + 1.1 * big), rng.randi(), "stone_warm" if rng.randf() < 0.6 else ROCK)
		await Pace.rest("unfallen: street stone")
	for n in 20:
		var a := lerpf(A0, A1, (part + rng.randf()) / parts)
		if a >= A0 + 0.35:
			_roots(tm, spot(a, rng.randf_range(-3.2, 3.4), -0.9), rng.randf_range(0.5, 1.25))
		await Pace.rest("unfallen: street root")


## A bundle of torn roots: a stout one that forks, and thin ones round it.
func _roots(tm: TownMesh, from: Vector3, size: float) -> void:
	var lean := Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.9
	for k in rng.randi_range(3, 6):
		var stout := k == 0
		var long := (rng.randf_range(2.8, 4.6) if stout else rng.randf_range(1.4, 3.6)) * size
		var way := lean + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.8
		var at := from + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)) * size
		var pts: Array = [at]
		var radii: Array = [(0.13 if stout else 0.05) * size]
		var bends := 5
		for b in bends:
			way += Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)) * 0.55
			at += (Vector3(0, -1, 0) + way * 0.38) * long / bends
			pts.append(at)
			radii.append(maxf(float(radii[0]) * (1.0 - float(b + 1) / bends), 0.006))
			if stout and b in [1, 2, 3]:
				var off := Vector3(rng.randf_range(-1, 1), -0.9, rng.randf_range(-1, 1)) * long * 0.22
				tm.tube([at, at + off * 0.6, at + off * 1.3 + Vector3(0, -0.2, 0)], [float(radii[-1]) * 0.7, float(radii[-1]) * 0.4, 0.005], "bark", 4)
		tm.tube(pts, radii, "bark", 6 if stout else 4)


## [level place, name, spec]. Every one can be entered, and every one has something in it.
func _houses() -> void:
	var specs := [
		[0, "Bakery", {"w": 8.6, "d": 7.4, "floors": 2, "kind": "bakery", "wall": "stone_warm", "upper": "plaster", "roof": "shingle_red", "chimney": true, "timber": true, "flowers": true, "trade_look": "baker"}],
		[1, "Weaver", {"w": 7.4, "d": 6.8, "floors": 1, "h1": 3.6, "kind": "tailor", "wall": "plaster", "roof": "thatch", "chimney": true, "timber": true, "gable_front": true}],
		[2, "Tipped", {"w": 8.0, "d": 7.0, "floors": 1, "h1": 3.8, "kind": "home", "wall": "stone", "roof": "shingle_wood", "door_x": -2.55, "chimney": true}],
		[3, "Inn", {"w": 12.0, "d": 8.0, "floors": 2, "kind": "tavern", "wall": "stone_warm", "upper": "plaster", "roof": "shingle_moss", "chimney": true, "timber": true, "porch": true, "flowers": true}],
		[4, "Mapmaker", {"w": 7.4, "d": 7.0, "floors": 2, "kind": "cartographer", "wall": "stone_blue", "upper": "plaster", "roof": "slate", "turret": 1, "chimney": false}],
		[6, "Chapel", {"w": 8.0, "d": 7.6, "floors": 1, "h1": 4.8, "kind": "chapel", "wall": "stone_big", "roof": "slate", "gable_front": true}],
	]
	for s: Array in specs:
		if not is_inside_tree():
			return
		var l: Array = LEVEL[s[0]]
		var a: float = l[0]
		var spec: Dictionary = s[2]
		var out := HALF + 0.5 + float(spec.d) * 0.5
		spec.merge({"name": s[1], "pos": spot(a, out, -0.02), "yaw": facing(a), "seed": 4400 + int(s[0]) * 17, "title": "", "stairs": false, "ivy": int(s[0]) % 2 == 0})
		var made: Dictionary = await BeyondHouse.put_up(self, spec)
		if made.is_empty():
			return
		var node: Node3D = made.node
		# The ground it was torn out with.
		var tm := TownMesh.new()
		var under := maxf(float(spec.w), float(spec.d))
		TownProps.boulder(tm, spot(a, out, -3.95), Vector3(under * 0.72, 3.2, under * 0.70), 70 + int(s[0]), SOIL)
		await Pace.rest("unfallen: clump")
		for k in 9:
			var turn := TAU * k / 9.0 + rng.randf() * 0.5
			var far := under * rng.randf_range(0.30, 0.56)
			TownProps.boulder(tm, spot(a, out, rng.randf_range(-5.6, -3.9)) + Vector3(cos(turn), 0, sin(turn)) * far,
				Vector3(rng.randf_range(1.2, 2.7), rng.randf_range(1.2, 2.6), rng.randf_range(1.2, 2.7)), 300 + int(s[0]) * 20 + k, SOIL if k % 3 else ROCK)
			await Pace.rest("unfallen: clump")
		TownProps.boulder(tm, spot(a, out + 0.6, -6.4), Vector3(under * 0.34, 2.6, under * 0.30), 90 + int(s[0]), SOIL)
		await Pace.rest("unfallen: clump")
		for k in 7:
			var from := spot(a, out, -5.0) + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
			_roots(tm, from, rng.randf_range(1.1, 1.7))
			await Pace.rest("unfallen: clump root")
		tm.one_shadow = true
		await tm.commit_paced(self, String(s[1]) + "Ground")
		await Pace.rest("unfallen: clump commit")
		if s[1] == "Tipped":
			# It landed on its side. One walks in along the wall.
			node.basis = node.basis * Basis(Vector3.BACK, PI * 0.5)
			node.position = spot(a, out, 0.0) + Vector3(0, float(spec.w) * 0.5 - 0.38, 0) + node.basis.y * -3.2
		_stock(s[1], node, spec)
		await Pace.rest("unfallen: house")


## What each house still holds.
func _stock(house: String, node: Node3D, spec: Dictionary) -> void:
	var corner := Vector3(float(spec.w) * 0.5 - 1.05, 0.12, float(spec.d) * 0.5 - 1.05)
	match house:
		"Bakery":
			_loot(node, corner, "vale", 2, "hamper", PI)
			UnfallenFinds.place(node, &"unfallen_warm_loaf", Vector3(-1.2, 1.15, 1.6), 0.4, "Take the loaf. It is still warm")
		"Weaver":
			_loot(node, corner, "highlands", 2, "trunk", PI)
			UnfallenFinds.place(node, &"unfallen_light_thread", Vector3(-1.5, 1.05, 1.3), 0.36, "Take the thread")
		"Tipped":
			_loot(node, Vector3(-float(spec.w) * 0.5 + 0.55, 2.2, -1.6), "vale", 3, "traveller", 0.0)
		"Inn":
			_loot(node, corner, "vale", 3, "footlocker", PI)
			UnfallenFinds.place(node, &"unfallen_last_round", Vector3(1.6, 1.2, 2.0), 0.34, "Take the cup somebody was about to drink")
		"Mapmaker":
			_loot(node, corner, "highlands", 3, "ornate", PI)
			UnfallenFinds.place(node, &"unfallen_old_coast", Vector3(-1.2, 1.2, 1.4), 0.4, "Take the map on the table")
		"Chapel":
			_loot(node, Vector3(-corner.x, 0.12, -corner.z + 0.4), "vault", 4, "reliquary", 0.0)


func _loot(parent: Node3D, at: Vector3, theme: String, tier: int, kind := "", yaw := 0.0) -> void:
	var m := Node3D.new()
	m.name = "LootSpot"
	m.position = at
	m.add_to_group("loot_spots")
	m.set_meta("loot_theme", theme)
	m.set_meta("loot_tier", tier)
	m.set_meta("loot_kind", kind)
	parent.add_child(m)
	m.set_meta("loot_yaw", m.global_rotation.y + yaw)


## Lamps along the inner edge, and what people were doing.
func _street_life() -> void:
	var tm := TownMesh.new()
	var a := A0 + 0.5
	var i := 0
	while a < A1 - 0.1:
		var lamp := TownProps.lamp_post(tm, spot(a, -HALF + 0.65, -0.05), facing(a, false) + 90.0, rng)
		if i % 2 == 0:
			var l := OmniLight3D.new()
			l.position = lamp
			l.light_color = LANTERN
			l.light_energy = 1.7
			l.omni_range = 11.0
			_fade(l, 90.0)
			add_child(l)
		a += rng.randf_range(0.62, 0.86)
		i += 1
		await Pace.rest("unfallen: lamp")
	# At the sixth level place no house: a little square with a well, a tree and a bench.
	var sq: float = LEVEL[5][0]
	_yard(tm, sq, 5.5, 3.6)
	await Pace.rest("unfallen: yard")
	TownProps.well(tm, spot(sq + 0.10, 6.2, 0.0), func(_x: float, _z: float) -> float: return spot(sq, 0.0).y)
	await Pace.rest("unfallen: well")
	tm.one_shadow = true
	await tm.commit_paced(self, "StreetLife", true, 60.0)
	await Pace.rest("unfallen: lamps")
	await TownProps.grow(self, [["oak", Transform3D(Basis(Vector3.UP, 1.0).scaled(Vector3.ONE * 0.62), spot(sq - 0.13, 6.4, -0.1)), LEAF]])
	_loot(self, spot(sq + 0.2, 4.6, 0.1), "deepwood", 2, "satchel", 1.0)
	UnfallenFinds.place(self, &"unfallen_kite", spot(sq - 0.2, 3.0, 2.6), 0.9, "Take the kite down. The wind in it has not stopped")
	# A stall, a barrow, washing, dice left in the middle of a throw.
	tm = TownMesh.new()
	for s: Array in [[3.35, "fruit"], [8.35, "pottery"], [10.75, "books"], [13.2, "bread"]]:
		var b: float = s[0]
		tm.push_at(spot(b, 2.5, -0.05), facing(b))
		var goods := tm
		await Pace.on_worker(func() -> void:
			W.wheelbarrow(goods, Vector3(-1.6, 0.1, 0.2), 30.0, "hay")
			TownDetails.crates(goods, Vector3(0.6, 0.0, 0.3), rng)
			W.basket(goods, Vector3(-0.2, 0.05, -0.9), "apple" if s[1] == "fruit" else "bread", rng), "unfallen: barrow")
		tm.pop()
	for b: float in [5.6, 11.1, 15.3]:
		TownDetails.barrels(tm, spot(b, 2.9, 0.0), Vector3(-sin(b), 0, cos(b)), rng)
	await Pace.rest("unfallen: barrels")
	W.lute(tm, spot(9.95, 2.6, 0.35), facing(9.95))
	W.boots(tm, spot(16.75, 2.2, 0.1), facing(16.75))
	W.boots(tm, spot(16.77, 2.6, 0.1), facing(16.77) + 20.0)
	tm.one_shadow = true
	await tm.commit_paced(self, "LeftBehind", true, 60.0)
	await Pace.rest("unfallen: left behind")
	_loot(self, spot(5.95, 2.4, 0.1), "mire", 1, "satchel", 2.0)
	_loot(self, spot(11.4, 2.9, 0.1), "badlands", 2, "crate", 0.6)
	# The end of the street, and a slab bridge across to the hand.
	tm = TownMesh.new()
	var slab := tm
	await Pace.on_worker(func() -> void:      # 126 ms of stones
		TownProps.bridge(slab, spot(A1 - 0.03, -HALF + 0.6, 0.0), Vector3(10.0, PALM.y + 0.2, C.z + 0.4), 2.8, true), "unfallen: bridge")
	tm.one_shadow = true
	await tm.commit_paced(self, "ToTheHand")
	await Pace.rest("unfallen: street things")


## A patch of the same ground beside the street, for a square.
func _yard(tm: TownMesh, a: float, half_len: float, depth: float) -> void:
	TownProps.boulder(tm, spot(a, HALF + depth, -2.75), Vector3(half_len + 1.0, 3.0, depth + 2.0), 171, SOIL)
	var body := CylinderShape3D.new()
	body.radius = half_len
	body.height = 0.5
	tm.add_shape(body, Transform3D(Basis.IDENTITY, spot(a, HALF + depth - 1.2, -0.3)), "grass")
	tm.cyl(spot(a, HALF + depth - 1.2, -0.5), half_len + 0.2, 0.46, "cobble", 28)


# --- the floor of the hall ------------------------------------------------------------

func _floor() -> void:
	var tm := TownMesh.new()
	var on := func(x: float, z: float) -> Vector3: return Vector3(x, wave.ground(x, C.z + z), C.z + z)
	for z: float in [44.0, 14.0, -16.0, -42.0]:
		var p: Vector3 = on.call(-5.6, z)
		var lamp := TownProps.lamp_post(tm, p, 90.0, rng)
		var l := OmniLight3D.new()
		l.position = lamp
		l.light_color = LANTERN
		l.light_energy = 1.4
		l.omni_range = 11.0
		_fade(l, 90.0)
		add_child(l)
		await Pace.rest("unfallen: floor lamp")
	for s: Array in [[-13.0, 8.0, 90.0, "rations"], [-14.5, -9.0, 70.0, "cloth"]]:
		var where: Vector3 = on.call(s[0], s[1])
		await Pace.on_worker(func() -> void: TownProps.stall(tm, where, s[2], s[3], rng), "unfallen: stall")
	TownDetails.sacks(tm, on.call(-17.0, 13.0), rng)
	await Pace.rest("unfallen: sacks")
	TownDetails.hay(tm, on.call(-28.0, 4.0), Vector3(0.3, 0, 1).normalized(), rng)
	await Pace.rest("unfallen: hay")
	TownProps.campfire(tm, on.call(-24.0, -14.0))
	await Pace.rest("unfallen: campfire")
	W.bedroll(tm, on.call(-26.5, -13.0) + Vector3(0, 0.03, 0), 40.0)
	await Pace.rest("unfallen: bedroll")
	W.backpack(tm, on.call(-25.4, -16.4), 200.0, rng)
	await Pace.rest("unfallen: backpack")
	W.cooking_pot(tm, on.call(-24.0, -14.0) + Vector3(0, 0.25, 0))
	await Pace.rest("unfallen: cooking_pot")
	for i in 16:
		var a := rng.randf() * TAU
		var r := rng.randf_range(24.0, 43.0)
		if absf(cos(a) * r) < 7.0:
			continue
		var p: Vector3 = on.call(cos(a) * r, sin(a) * r)
		TownProps.boulder(tm, p, Vector3(rng.randf_range(0.5, 1.8), rng.randf_range(0.4, 1.1), rng.randf_range(0.5, 1.6)), rng.randi(), ROCK)
		await Pace.rest("unfallen: floor stone")
	tm.one_shadow = true
	await tm.commit_paced(self, "Floor", true, 70.0)
	_loot(self, on.call(-22.0, -17.0) + Vector3(0, 0.1, 0), "highlands", 2, "satchel", 0.7)
	_loot(self, on.call(31.0, 22.0) + Vector3(0, 0.1, 0), "deepwood", 3, "rootbound", -2.2)
	_loot(self, on.call(-15.5, 11.2) + Vector3(0, 0.1, 0), "vale", 1, "hamper", 1.6)
	await Pace.rest("unfallen: hall floor")
	await TownProps.grow(self, [
		["oak", Transform3D(Basis(Vector3.UP, 0.4), on.call(-34.0, 16.0)), LEAF],
		["aspen", Transform3D(Basis(Vector3.UP, 2.4), on.call(-31.0, -24.0)), LEAF],
		["aspen", Transform3D(Basis(Vector3.UP, 1.1).scaled(Vector3.ONE * 0.8), on.call(-35.0, -19.0)), LEAF],
		["oak", Transform3D(Basis(Vector3.UP, 3.0).scaled(Vector3.ONE * 0.8), on.call(33.0, -18.0)), LEAF]])


## Things still going round above the hand, very slowly.
func _drift() -> void:
	_drifting = Node3D.new()
	_drifting.name = "Adrift"
	_drifting.position = C + Vector3(0, 118, 0)
	add_child(_drifting)
	var tm := TownMesh.new()
	for i in 34:
		var a := rng.randf() * TAU
		var r := rng.randf_range(15.0, 33.0)
		var at := Vector3(cos(a) * r, rng.randf_range(4.0, 32.0), sin(a) * r)
		tm.push_at(at, rng.randf() * 360.0, Vector3(rng.randf() * 360.0, 0, rng.randf() * 360.0))
		match i % 9:
			0: TownDetails.cart_wheel(tm, Vector3.ZERO, Vector3.RIGHT)
			1: W.open_book(tm, Vector3.ZERO, 0.0, 1.6)
			2:
				tm.box(Vector3.ZERO, Vector3(0.5, 0.05, 0.5), "wood", Vector3.ZERO, false)
				tm.box(Vector3(0, 0.45, -0.23), Vector3(0.5, 0.75, 0.05), "wood", Vector3.ZERO, false)
				for c: Vector3 in [Vector3(-0.2, -0.25, -0.2), Vector3(0.2, -0.25, -0.2), Vector3(-0.2, -0.25, 0.2), Vector3(0.2, -0.25, 0.2)]:
					tm.box(c, Vector3(0.05, 0.5, 0.05), "wood_dark", Vector3.ZERO, false)
			3: W.basket(tm, Vector3.ZERO, "apple", rng, 1.3)
			4: TownProps.boulder(tm, Vector3.ZERO, Vector3(1.4, 1.0, 1.2), i, ROCK)
			5: W.lute(tm, Vector3.ZERO, 0.0)
			6: W.scroll(tm, Vector3.ZERO, 0.0, 0.8)
			7: TownDetails.barrels(tm, Vector3.ZERO, Vector3.RIGHT, rng)
			8: tm.box(Vector3.ZERO, Vector3(1.0, 2.1, 0.09), "wood_dark", Vector3.ZERO, false)
		tm.pop()
		await Pace.rest("unfallen: adrift")
	tm._shapes.clear()     # nobody can reach them, and they move
	await tm.commit_paced(_drifting, "Things", false)


# --- the palm ---------------------------------------------------------------------------

## Eight people asleep where they were caught. Nobody has told them it is over.
func _palm() -> void:
	for k in 2:
		if not is_inside_tree():      # you left meanwhile
			return
		await get_tree().physics_frame
	var ids := [["life", "female"], ["metal", "male"], ["water", "female"], ["shadow", "male"], ["life", "male"], ["water", "female"], ["metal", "female"], ["life", "male"]]
	var spots := [Vector2(-7.5, -4.2), Vector2(-6.8, 1.0), Vector2(-3.6, 4.4), Vector2(0.6, -4.8), Vector2(-9.4, -1.4), Vector2(3.0, 3.6), Vector2(4.6, -2.4), Vector2(-4.0, -6.4)]
	for i in ids.size():
		if not is_inside_tree():
			return
		var b: Adventurer = load("res://scenes/characters/npc.tscn").instantiate()
		b.display_name = ""
		b.class_id = ids[i][0]
		b.sex = ids[i][1]
		add_child(b)
		b.remove_from_group("damageable")
		b.remove_from_group("npcs")
		Wardrobe.stranger(b, rng)
		var hit := _under(Vector3(spots[i].x, PALM.y + 9.0, C.z + spots[i].y))
		var up: Vector3 = hit.get("normal", Vector3.UP)
		var at: Vector3 = to_local(hit.position) if not hit.is_empty() else Vector3(spots[i].x, PALM.y, C.z + spots[i].y)
		var lie := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI * 0.5)
		b.basis = lie
		b.position = at + up * 0.16 - lie.y * 0.85
		b.get_node("NameLabel").visible = false
		var col := b.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col:
			col.disabled = true
		await get_tree().process_frame       # it dresses itself
		b.process_mode = Node.PROCESS_MODE_DISABLED
		for g: Node in b.find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).visibility_range_end = 70.0
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_sleepers.append(b)
		await Pace.rest("unfallen: sleeper")
	var near_them := SecretSpot.new()
	near_them.name = "Sleepers"
	near_them.radius = 4.5
	near_them.position = Vector3(-6.0, PALM.y + 0.9, C.z - 2.0)
	near_them.text = func() -> String: return "" if UnfallenFinds.told("palm") else "Listen to them breathe"
	near_them.action = _tell
	add_child(near_them)
	var ring := _under(Vector3(1.4, PALM.y + 9.0, C.z + 0.6))
	UnfallenFinds.place(self, &"unfallen_ring_chip", (to_local(ring.position) if not ring.is_empty() else PALM) + Vector3(0, 0.4, 0), 0.5, "Take the splinter of its ring")
	var chest := _under(Vector3(6.2, PALM.y + 9.0, C.z + 1.6))
	_loot(self, (to_local(chest.position) if not chest.is_empty() else PALM) + Vector3(0, 0.1, 0), "vault", 4, "casket", -1.2)


func _under(at: Vector3) -> Dictionary:
	var from := to_global(at)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3(0, -30, 0), 1))


func _tell() -> void:
	UnfallenFinds.tell("palm")
	PlayerData.add_xp(260, true)
	for line in ["Eight people, asleep. One breath a day, when the wave slips. They have taken a hundred thousand.",
			"Its arm points north, against the wave. Everyone else was running south.",
			"The mountain that lies in the Ashen Reach was not running away. It had come back for them."]:
		Secrets.notice(line, 6.0)
		await get_tree().create_timer(6.6, false).timeout
		if not is_inside_tree():
			return


## With the slip, the sleepers take their one breath.
func _one_breath() -> void:
	for b in _sleepers:
		if is_instance_valid(b):
			b.process_mode = Node.PROCESS_MODE_INHERIT
			b.set_physics_process(false)
	await get_tree().create_timer(4.0, false).timeout
	for b in _sleepers:
		if is_instance_valid(b):
			b.process_mode = Node.PROCESS_MODE_DISABLED
