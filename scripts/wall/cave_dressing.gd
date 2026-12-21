class_name CaveDressing
extends RefCounted
## Mood and clutter for the caves behind the fissure (WallCavern), and a
## frightening way in (Noah, Dec 21: "the floor and walls and lighting are a
## bit underwhelming. The entrance should be more scary").
##
## - Darkness: reflection probes over the crack and the caves set the ambient
##   light inside to near black, so the cave is lit only by what glows in it.
## - Glow: clusters of pale fungus and crystals in the chambers, each group
##   with one small light; doorways keep their own.
## - Rock: stalagmites, stalactites and fallen rubble (three MultiMeshes),
##   still black pools on the floor.
## - The way in: the ribs of something enormous arch over the mouth of the
##   crack, bones lie in the grass, cold mist crawls out, and deep in the dark
##   pairs of eyes open, watch and close.
## All of it is a few draw calls and about a dozen small lights.

const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
const DARK := Color(0.07, 0.072, 0.085)


static func dress(cave: WallCavern) -> void:
	var root := Node3D.new()
	root.name = "Dressing"
	cave.add_child(root)
	_darkness(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7301
	var spots := _floor_spots(cave, rng, 900)
	_rock_teeth(cave, root, spots, rng)
	_glow(cave, root, spots, rng)
	_pools(root, spots, rng)
	_tunnel_glow(cave, root, rng)
	var outside := Node3D.new()
	outside.name = "Entrance"   # in daylight: keeps the sun (see shade_from_sun)
	cave.add_child(outside)
	_entrance(cave, outside, rng)


## The sun and moon don't reach inside: every mesh of the cave (but the bones
## at the mouth) moves to its own render layer, which the scene's directional
## lights leave out. Self-shadowing from a sun above the roof only gave a
## blotchy checkerboard and stray daylight on the floor.
const CAVE_LAYER := 1 << 19

static func shade_from_sun(cave: WallCavern) -> void:
	for n: Node in cave.find_children("*", "GeometryInstance3D", true, false):
		if not cave.get_node("Entrance").is_ancestor_of(n):
			(n as GeometryInstance3D).layers = CAVE_LAYER
	var keeper := SunKeeper.new()
	keeper.name = "SunKeeper"
	cave.add_child(keeper)


## Takes the cave's layer out of every directional light in the scene, now and
## a few times as the scene finishes building (sun, moon, storm flashes).
class SunKeeper:
	extends Node
	var _left := 6

	func _ready() -> void:
		_strip()
		var t := Timer.new()
		t.wait_time = 2.0
		t.timeout.connect(func() -> void:
			_strip()
			_left -= 1
			if _left <= 0:
				t.stop())
		add_child(t)
		t.start()

	func _strip() -> void:
		var top := get_tree().current_scene if get_tree() else null
		if top == null:
			return
		for l: Node in top.find_children("*", "DirectionalLight3D", true, false):
			(l as DirectionalLight3D).light_cull_mask &= ~CAVE_LAYER


## Glowing fungus along the tunnels, every so often on alternate walls, each
## patch with a small light, so the way on is always faintly lit.
static func _tunnel_glow(cave: WallCavern, root: Node3D, rng: RandomNumberGenerator) -> void:
	var cap := SphereMesh.new()
	cap.radius = 0.3
	cap.height = 0.26
	cap.radial_segments = 10
	cap.rings = 4
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.7, 0.62)
	fm.emission_enabled = true
	fm.emission = Color(0.3, 0.9, 0.8)
	fm.emission_energy_multiplier = 1.0
	cap.material = fm
	var xforms: Array[Transform3D] = []
	var side := 1.0
	for key: Vector2i in cave.tunnels:
		var pts: PackedVector3Array = cave.tunnels[key]
		var run := 10.0
		for i in range(1, pts.size()):
			var a := pts[i - 1]
			var b := pts[i]
			var seg := a.distance_to(b)
			run += seg
			if run < 22.0 or seg < 0.01:
				continue
			run = 0.0
			side = -side
			var dir := (b - a).normalized()
			var across := Vector3(-dir.z, 0, dir.x) * side
			# Walk out to the tunnel wall.
			var p := Vector3(b.x, 0, b.z)
			for step in 40:
				p += across * 0.4
				p.y = cave.floor_y(p.x, p.z) + 0.6
				if cave.sdf(p) > -0.3:
					break
			p -= across * 0.6
			for k in rng.randi_range(8, 15):
				var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 1.6)
				var q := Vector3(p.x + off.x, 0, p.z + off.y)
				q.y = cave.floor_y(q.x, q.z) + rng.randf_range(0.0, 0.2)
				var sc := rng.randf_range(0.4, 1.3)
				xforms.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.6, 1.0), sc)), q))
			_light(root, p - across * 0.8 + Vector3(0, 1.0, 0), Color(0.4, 0.95, 0.85), 1.4, 9.0)
	_multi(root, "TunnelFungus", cap, xforms, false)


# ------------------------------------------------------------------ light

## Near-black ambient inside (the sky no longer lights the caves).
static func _darkness(root: Node3D) -> void:
	for b: Array in [[Vector3(0, 40, -342), Vector3(52, 90, 72)], [Vector3(0, 18, -512), Vector3(290, 56, 290)]]:
		var p := ReflectionProbe.new()
		p.position = b[0]
		p.size = b[1]
		p.interior = true
		p.ambient_mode = ReflectionProbe.AMBIENT_COLOR
		p.ambient_color = DARK
		p.ambient_color_energy = 1.0
		p.update_mode = ReflectionProbe.UPDATE_ONCE
		p.intensity = 0.35
		p.blend_distance = 14.0
		p.max_distance = 120.0
		root.add_child(p)


## Points on the cave floor with open air above: [pos, headroom].
static func _floor_spots(cave: WallCavern, rng: RandomNumberGenerator, tries: int) -> Array:
	var out: Array = []
	for i in tries:
		var x := rng.randf_range(-130.0, 130.0)
		var z := rng.randf_range(-640.0, -380.0)
		var y := cave.floor_y(x, z)
		var p := Vector3(x, y + 0.6, z)
		if cave.sdf(p) > -0.4 or cave.sdf(p + Vector3(0, 2.0, 0)) > -0.4:
			continue
		var top := p
		var room := 0.0
		for k in 24:
			top.y += 1.5
			if cave.sdf(top) > 0.0:
				break
			room += 1.5
		out.append([Vector3(x, y, z), room])
	return out


static func _glow(cave: WallCavern, root: Node3D, spots: Array, rng: RandomNumberGenerator) -> void:
	# Fungus: pale caps on thin stems, glowing from beneath, in clusters.
	var cap := SphereMesh.new()
	cap.radius = 0.32
	cap.height = 0.28
	cap.radial_segments = 10
	cap.rings = 4
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(0.3, 0.7, 0.62)
	fm.emission_enabled = true
	fm.emission = Color(0.35, 0.95, 0.85)
	fm.emission_energy_multiplier = 1.1
	cap.material = fm
	var xforms: Array[Transform3D] = []
	var clusters := 0
	for s: Array in spots:
		if clusters >= 9 or rng.randf() > 0.12:
			continue
		var c: Vector3 = s[0]
		# Against a wall is where fungus grows: skip the middle of the floor.
		if cave.sdf(c + Vector3(0, 1.0, 0)) < -4.0:
			continue
		clusters += 1
		for k in rng.randi_range(10, 22):
			var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 2.6)
			var p := Vector3(c.x + off.x, cave.floor_y(c.x + off.x, c.z + off.y) + rng.randf_range(0.0, 0.25), c.z + off.y)
			var sc := rng.randf_range(0.4, 1.4)
			xforms.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.6, 1.0), sc)), p))
		_light(root, c + Vector3(0, 0.8, 0), Color(0.35, 0.95, 0.85), 1.3, 7.0)
	_multi(root, "Fungus", cap, xforms, false)
	# Crystals in the deep halls (CrystalCluster), each with a light.
	var deep: Array = [cave.ROOMS[4][0], cave.ROOMS[5][0], cave.ROOMS[6][0]]
	for k in deep.size():
		var c: Vector3 = deep[k]
		for t in 30:
			var dir := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
			var p := Vector3(c.x, 0, c.z)
			for step in 60:
				p += dir * 0.5
				p.y = cave.floor_y(p.x, p.z) + 0.5
				if cave.sdf(p) > -0.6:
					break
			if cave.sdf(p) > 1.0:
				continue
			var pal: String = ["teal", "violet", "blue"][k]
			CrystalCluster.place(root, Transform3D(Basis(), p - dir * 0.6), rng.randf_range(1.6, 2.6), pal, 300 + k, -1.0, 1.4)
			_light(root, p - dir * 2.0 + Vector3(0, 1.2, 0), CrystalCluster.PALETTES[pal][1], 1.6, 10.0)
			break


static func _light(root: Node3D, p: Vector3, c: Color, e: float, r: float) -> void:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = c
	l.light_energy = e
	l.omni_range = r
	l.omni_attenuation = 1.6
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 20.0
	root.add_child(l)


# ------------------------------------------------------------------ rock

static func _rock_teeth(cave: WallCavern, root: Node3D, spots: Array, rng: RandomNumberGenerator) -> void:
	var wet := wall_material()
	# One lumpy spike, used for both: point up from the floor, down from the roof.
	var pts := PackedVector3Array()
	var radii := PackedFloat32Array()
	for i in 7:
		var t := i / 6.0
		pts.append(Vector3(sin(t * 5.0) * 0.08, t, cos(t * 4.0) * 0.08))
		radii.append(lerpf(0.5, 0.03, pow(t, 0.7)) * (1.0 + 0.15 * sin(t * 13.0)))
	var spike := WallProps.tube_mesh(pts, radii, "rock_dark", 7)
	spike.surface_set_material(0, wet)
	var up: Array[Transform3D] = []
	var down: Array[Transform3D] = []
	var body := StaticBody3D.new()
	body.name = "RockTeeth"
	root.add_child(body)
	for s: Array in spots:
		var p: Vector3 = s[0]
		var room: float = s[1]
		if room < 4.0:
			continue
		if rng.randf() < 0.16:   # stalagmite
			var h := rng.randf_range(1.0, minf(room * 0.45, 6.0))
			var w := h * rng.randf_range(0.35, 0.6)
			up.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, h, w)), p - Vector3(0, 0.2, 0)))
			if h > 2.0:
				var cs := CollisionShape3D.new()
				var cyl := CylinderShape3D.new()
				cyl.radius = w * 0.45
				cyl.height = h * 0.6
				cs.shape = cyl
				cs.position = p + Vector3(0, h * 0.3, 0)
				body.add_child(cs)
		if rng.randf() < 0.3 and room < 34.0:   # stalactite from the roof above
			var h2 := rng.randf_range(1.0, minf(room * 0.35, 5.5))
			var w2 := h2 * rng.randf_range(0.25, 0.45)
			var top := p + Vector3(0, room + 0.6, 0)
			down.append(Transform3D(Basis(Vector3.RIGHT, PI).rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w2, h2, w2)), top))
	_multi(root, "Stalagmites", spike, up, true)
	_multi(root, "Stalactites", spike, down, true)
	# Fallen rubble.
	var rubble := WallProps.rock_mesh(Vector3(1.0, 0.7, 0.9), 5151, 0.3)
	rubble.surface_set_material(0, wet)
	var rx: Array[Transform3D] = []
	for s: Array in spots:
		if rng.randf() < 0.28:
			var sc := rng.randf_range(0.25, 1.4)
			rx.append(Transform3D(Basis.from_euler(Vector3(rng.randf() * 0.6, rng.randf() * TAU, rng.randf() * 0.6)).scaled(Vector3.ONE * sc), (s[0] as Vector3) + Vector3(0, sc * 0.15, 0)))
	_multi(root, "Rubble", rubble, rx, true)


## Black water lying in low places: dark, glassy.
static func _pools(root: Node3D, spots: Array, rng: RandomNumberGenerator) -> void:
	var disc := CylinderMesh.new()
	disc.top_radius = 1.0
	disc.bottom_radius = 1.0
	disc.height = 0.02
	disc.radial_segments = 20
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.015, 0.02, 0.025)
	m.roughness = 0.04
	m.metallic_specular = 0.9
	disc.material = m
	var xf: Array[Transform3D] = []
	for s: Array in spots:
		if xf.size() < 14 and rng.randf() < 0.03:
			var r := rng.randf_range(1.2, 3.2)
			xf.append(Transform3D(Basis().scaled(Vector3(r, 1, r * rng.randf_range(0.6, 1.0))).rotated(Vector3.UP, rng.randf() * TAU), (s[0] as Vector3) + Vector3(0, 0.08, 0)))
	_multi(root, "Pools", disc, xf, false)


## Dark, wet cave rock: veined, cracked, streaked with seep, a little moss.
static func wall_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = ShaftGate.SHADER
	m.set_shader_parameter("style", 3)
	m.set_shader_parameter("base_color", Color(0.25, 0.23, 0.24))
	m.set_shader_parameter("groove_color", Color(0.05, 0.045, 0.05))
	m.set_shader_parameter("tint_variation", 0.0)   # per-block tint read as a checkerboard
	m.set_shader_parameter("pigment_amount", 0.0)
	m.set_shader_parameter("relief", 2.2)
	m.set_shader_parameter("wear", 0.45)
	m.set_shader_parameter("crack_amount", 0.75)
	m.set_shader_parameter("moss_amount", 0.12)
	m.set_shader_parameter("moss_color", Color(0.12, 0.18, 0.1))
	m.set_shader_parameter("lichen_amount", 0.08)
	m.set_shader_parameter("lichen_color", Color(0.5, 0.55, 0.45))
	m.set_shader_parameter("cover_amount", 0.0)
	m.set_shader_parameter("streak_amount", 0.7)
	m.set_shader_parameter("glow_energy", 0.0)
	return m


static func _multi(root: Node3D, nm: String, mesh: Mesh, xforms: Array[Transform3D], shadows: bool) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = nm
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mmi)


# ------------------------------------------------------------------ the way in

static func _entrance(cave: WallCavern, root: Node3D, rng: RandomNumberGenerator) -> void:
	var fz := WallCavern.FACE_Z
	var x0 := cave.fx
	# Ribs of a dead giant arching over the mouth, the biggest nearest the Wall.
	var ribs: Array = []
	for k in 4:
		var z := fz + 4.0 + k * 4.2
		var span := 15.0 - k * 1.2
		var h := 16.0 - k * 2.2
		for sx: float in [-1.0, 1.0]:
			var a := Vector3(x0 + sx * span, -0.8, z + rng.randf_range(-0.6, 0.6))
			var b := Vector3(x0 + sx * span * 1.05, h * 0.75, z - 1.5)
			var c := Vector3(x0 + sx * rng.randf_range(2.5, 4.5), h, z - 3.0)
			ribs.append([WallProps.bezier(a, b, c, 12), WallProps.taper(13, 0.95 - k * 0.1, 0.18, 1.3)])
	var bones := WallProps.tubes_mesh(ribs, "bone_old", 8)
	var bi := MeshInstance3D.new()
	bi.name = "GiantRibs"
	bi.mesh = bones
	root.add_child(bi)
	var body := StaticBody3D.new()
	root.add_child(body)
	for r: Array in ribs.slice(0, 8):
		var base: Vector3 = (r[0] as PackedVector3Array)[0]
		var cs := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.9
		cyl.height = 6.0
		cs.shape = cyl
		cs.position = base + Vector3(0, 2.5, 0)
		body.add_child(cs)
	# Cold mist crawling out of the crack.
	var mist := GPUParticles3D.new()
	mist.name = "Mist"
	mist.position = Vector3(x0, 0.6, fz - 6.0)
	mist.amount = 28
	mist.lifetime = 14.0
	mist.preprocess = 14.0
	mist.visibility_aabb = AABB(Vector3(-30, -2, -10), Vector3(60, 10, 50))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(7, 0.4, 3)
	pm.direction = Vector3(0, 0.05, 1)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.6
	pm.initial_velocity_max = 1.3
	pm.gravity = Vector3.ZERO
	pm.scale_min = 4.0
	pm.scale_max = 9.0
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.add_point(0.25, Color(1, 1, 1, 1))
	fade.set_color(fade.get_point_count() - 1, Color(1, 1, 1, 0))
	var ft := GradientTexture1D.new()
	ft.gradient = fade
	pm.color_ramp = ft
	mist.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	var qm := StandardMaterial3D.new()
	qm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	qm.vertex_color_use_as_albedo = true
	qm.albedo_color = Color(0.5, 0.56, 0.6, 0.12)
	var g2 := Gradient.new()
	g2.set_color(0, Color(1, 1, 1, 1))
	g2.set_color(1, Color(1, 1, 1, 0))
	var rt := GradientTexture2D.new()
	rt.gradient = g2
	rt.fill = GradientTexture2D.FILL_RADIAL
	rt.fill_from = Vector2(0.5, 0.5)
	rt.fill_to = Vector2(0.5, 0.0)
	rt.width = 64
	rt.height = 64
	qm.albedo_texture = rt
	q.material = qm
	mist.draw_pass_1 = q
	root.add_child(mist)
