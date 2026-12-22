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
const DARK := Color(0.24, 0.26, 0.31)
const FLOOR := preload("res://scenes/wall/materials/cave_floor.gdshader")


static func dress(cave: WallCavern) -> void:
	var root := Node3D.new()
	root.name = "Dressing"
	cave.add_child(root)
	_darkness(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7301
	var outside := Node3D.new()
	outside.name = "Entrance"   # in daylight: keeps the sun (see shade_from_sun)
	cave.add_child(outside)
	_maw(cave, root, outside, rng)
	_threshold(cave, outside, rng)
	var air := CaveAir.new()
	air.name = "CaveAir"
	cave.add_child(air)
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
	for d: Node in cave.doors:      # the doorways take the small lights in the cave, never the sun
		for n: Node in d.find_children("*", "GeometryInstance3D", true, false):
			(n as GeometryInstance3D).layers = CaveModel.LIT_LAYER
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
			(l as DirectionalLight3D).light_cull_mask &= ~(CAVE_LAYER | CaveModel.LIT_LAYER)


## Glowing fungus along the tunnels, every so often on alternate walls, each
## patch with a small light, so the way on is always faintly lit.
static func _tunnel_glow(cave: WallCavern, root: Node3D, rng: RandomNumberGenerator) -> void:
	var cap := mushroom_mesh()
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
				q.y = cave.floor_y(q.x, q.z) - 0.04
				var sc := rng.randf_range(0.4, 1.3)
				xforms.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.6, 1.0), sc)), q))
			_light(root, p - across * 0.8 + Vector3(0, 1.0, 0), Color(0.3, 0.95, 0.8), 2.2, 9.0)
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
	var cap := mushroom_mesh()
	var xforms: Array[Transform3D] = []
	var clusters := 0
	var grng := RandomNumberGenerator.new()   # its own seed: other dressing can't move the fungus
	grng.seed = 5150
	var centres: Array[Vector3] = []
	for r: int in WallCavern.SHAFT_ROOMS:   # a patch in every light shaft
		var rc: Vector3 = cave.ROOMS[r][0]
		var off := Vector2.from_angle(grng.randf() * TAU) * 4.5
		centres.append(Vector3(rc.x + off.x, cave.floor_y(rc.x + off.x, rc.z + off.y), rc.z + off.y))
	for s: Array in spots:
		var c0: Vector3 = s[0]
		# Against a wall is where fungus grows: skip the middle of the floor.
		if centres.size() >= 26 or grng.randf() > 0.2 or cave.sdf(c0 + Vector3(0, 1.0, 0)) < -4.0:
			continue
		var near := false
		for o: Vector3 in centres:
			near = near or o.distance_to(c0) < 12.0
		if not near:
			centres.append(c0)
	for c: Vector3 in centres:
		clusters += 1
		for k in rng.randi_range(10, 22):
			var off := Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 2.6)
			var p := Vector3(c.x + off.x, cave.floor_y(c.x + off.x, c.z + off.y) - 0.04, c.z + off.y)
			var sc := rng.randf_range(0.4, 1.4)
			xforms.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.6, 1.0), sc)), p))
		var hue: Color = [Color(0.3, 0.95, 0.8), Color(0.45, 0.75, 1.0), Color(0.6, 1.0, 0.55)][clusters % 3]
		_light(root, c + Vector3(0, 1.1, 0), hue, 3.2, 12.0)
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
	l.omni_attenuation = 1.1
	l.distance_fade_enabled = true
	l.distance_fade_begin = 60.0
	l.distance_fade_length = 20.0
	root.add_child(l)


# ------------------------------------------------------------------ rock

static func _rock_teeth(cave: WallCavern, root: Node3D, spots: Array, rng: RandomNumberGenerator) -> void:
	var wet := wall_material()
	# One ribbed, flared spike, used for both: up from the floor, down from the roof.
	var sst := SurfaceTool.new()
	sst.begin(Mesh.PRIMITIVE_TRIANGLES)
	spike_into(sst, Vector3.ZERO, Vector3.UP, 1.0, 0.32, Vector3(0.15, 0, 0.1), rng)
	sst.index()
	sst.generate_normals()
	var spike := sst.commit()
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
			up.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU).scaled(Vector3(w, h, w)), p - Vector3(0, 0.25 + h * 0.18, 0)))   # sunk, so no base shows on a slope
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


## One rock tooth: a curved cone from `base` along `dir`, buried a little at
## the root, flared wide where it leaves the rock, ribbed down its length
## (flutes like dripstone) and drawn to a point. `bend` curves it (metres at
## the tip). Smooth normals come from SurfaceTool.generate_normals.
static func spike_into(st: SurfaceTool, base: Vector3, dir: Vector3, length: float, r0: float, bend: Vector3, rng: RandomNumberGenerator) -> void:
	const RINGS := 12
	const SIDES := 14
	var side := dir.cross(Vector3.FORWARD if absf(dir.z) < 0.9 else Vector3.RIGHT).normalized()
	var up := side.cross(dir).normalized()
	var ph := rng.randf() * TAU
	var flutes := float(rng.randi_range(3, 5))
	var wob := rng.randf_range(0.6, 1.4)
	var start := base - dir * r0 * 1.2
	var rings: Array[PackedVector3Array] = []
	for i in RINGS + 1:
		var t := float(i) / RINGS
		var c := start + dir * (length + r0 * 1.2) * t + bend * t * t * length * 0.25
		var r := r0 * pow(1.0 - t, 1.15) * (1.0 + 1.3 * exp(-t * 6.0))
		var ring := PackedVector3Array()
		for k in SIDES:
			var a := TAU * k / SIDES
			var rib := 1.0 + 0.1 * sin(a * flutes + ph + t * 2.5 * wob) + 0.05 * sin(a * 2.0 + ph * 2.0 + t * 7.0)
			ring.append(c + (side * cos(a) + up * sin(a)) * r * rib)
		rings.append(ring)
	for i in RINGS:
		var r1: PackedVector3Array = rings[i]
		var r2: PackedVector3Array = rings[i + 1]
		for k in SIDES:
			var k2 := (k + 1) % SIDES
			st.add_vertex(r1[k]); st.add_vertex(r2[k2]); st.add_vertex(r2[k])
			st.add_vertex(r1[k]); st.add_vertex(r1[k2]); st.add_vertex(r2[k2])


## The cave's rock: the Wall's own rock shader (bedding strata, cracks with
## depth, a wet sheen) so the cave reads as the inside of the cliff. Its
## "bounce" term is a faint cold fill here, so walls show their shape in the
## dark; the deep shadows come from the cave's darkness probes and fog.
static func wall_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = TheWall.MAT_ROCK
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	m.set_shader_parameter("base_color", Color(0.4, 0.37, 0.35))
	TheWall.light_like_rock(m)
	m.set_shader_parameter("bounce_color", Vector3(0.26, 0.28, 0.32))   # cool fill
	m.set_shader_parameter("bounce_dir", Vector3(0.0, 0.3, 0.95))
	m.set_shader_parameter("haze_density", 0.0)
	m.set_shader_parameter("strata_thickness", 1.8)
	m.set_shader_parameter("sheen", 0.4)
	m.set_shader_parameter("ambient_occlusion", 0.7)
	return m


## The cave floor: the same rock without the jointed blocks (on a flat floor
## their cells lit up as small squares under the light shafts).
static func floor_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = FLOOR
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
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
	qm.albedo_color = Color(0.4, 0.45, 0.5, 0.05)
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

## A glowing cave mushroom (stem, domed cap with a lip, gills glowing under
## it), about 0.5 m tall at scale 1. Two surfaces: pale stem, cap.
static func mushroom_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 10
	# stem: slightly curved tube
	var rings := [[0.0, 0.07], [0.18, 0.06], [0.36, 0.05], [0.44, 0.045]]
	for k in rings.size() - 1:
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var y0: float = rings[k][0]
			var y1: float = rings[k + 1][0]
			var r0: float = rings[k][1]
			var r1: float = rings[k + 1][1]
			var bend0 := Vector3(y0 * y0 * 0.25, 0, 0)
			var bend1 := Vector3(y1 * y1 * 0.25, 0, 0)
			var p00 := bend0 + Vector3(cos(a0) * r0, y0, sin(a0) * r0)
			var p01 := bend0 + Vector3(cos(a1) * r0, y0, sin(a1) * r0)
			var p10 := bend1 + Vector3(cos(a0) * r1, y1, sin(a0) * r1)
			var p11 := bend1 + Vector3(cos(a1) * r1, y1, sin(a1) * r1)
			for q: Array in [[p00, a0], [p10, a0], [p01, a1], [p01, a1], [p10, a0], [p11, a1]]:
				st.set_normal(Vector3(cos(q[1]), 0, sin(q[1])))
				st.add_vertex(q[0])
	var stem := st.commit()
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0.62, 0.66, 0.6)
	sm.emission_enabled = true
	sm.emission = Color(0.15, 0.4, 0.35)
	sm.emission_energy_multiplier = 0.6
	stem.surface_set_material(0, sm)
	# cap: dome from the tip down to a lip, then the gills underneath
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c0 := Vector3(0.048, 0.44, 0)
	var prof := [[0.0, 0.62], [0.09, 0.6], [0.17, 0.55], [0.23, 0.47], [0.25, 0.42], [0.04, 0.45]]
	for k in prof.size() - 1:
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var pts := []
			for e: Array in [[k, a0], [k + 1, a0], [k, a1], [k, a1], [k + 1, a0], [k + 1, a1]]:
				var r: float = prof[e[0]][0]
				var y: float = prof[e[0]][1]
				pts.append([c0 + Vector3(cos(e[1]) * r, y - 0.44, sin(e[1]) * r), e[1], e[0]])
			for q: Array in pts:
				var under: bool = int(q[2]) >= 4
				var nn := Vector3(cos(q[1]) * 0.6, 0.8, sin(q[1]) * 0.6).normalized()
				st.set_normal(-nn if under else nn)
				st.set_color(Color(1, 1, 1) if under else Color(0.35, 0.35, 0.35))
				st.add_vertex(q[0])
	var cap := st.commit()
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.2, 0.45, 0.48)
	cm.vertex_color_use_as_albedo = false
	cm.emission_enabled = true
	cm.emission = Color(0.25, 0.95, 0.82)
	cm.emission_energy_multiplier = 1.6
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	cm.rim_enabled = true
	cm.rim = 0.6
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, stem.surface_get_arrays(0))
	out.surface_set_material(0, sm)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, cap.surface_get_arrays(0))
	out.surface_set_material(1, cm)
	return out



# ------------------------------------------------------------------ the way in

## The crack as a maw: fangs of rock jutting from both sides and hanging from
## above near the face, veils of black that deepen the dark seen from outside
## (they fade away as you step in), and one pair of eyes high in the gloom
## that only shows from a distance.
static func _maw(cave: WallCavern, root: Node3D, outside: Node3D, rng: RandomNumberGenerator) -> void:
	# Teeth of the cliff's own rock: curved, ribbed stalactites and stalagmites
	# growing out of the lip on wide flared roots, mostly hanging from above
	# and rising from below, in mixed sizes.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fz := WallCavern.FACE_Z
	for side: float in [-1.0, 1.0]:
		var y := 1.0
		while y < 56.0:
			var z := fz - rng.randf_range(0.5, 7.0)
			var cx := cave.shape.fissure_centre(y)
			var half := cave.shape.fissure_half(y)
			var big := pow(rng.randf(), 1.6)          # mostly small, a few huge
			var length := lerpf(2.0, 11.0, big) * clampf(half / 8.0, 0.6, 1.3)
			var r0 := length * rng.randf_range(0.17, 0.24)
			var base := Vector3(cx + side * (half + 0.3), y, z)
			# low ones rise, the rest hang; all lean into the opening
			var up := y < 7.0 and rng.randf() < 0.7
			var dir := Vector3(-side * rng.randf_range(0.35, 0.8), 1.0 if up else -1.0, rng.randf_range(-0.2, 0.25)).normalized()
			spike_into(st, base, dir, length, r0, Vector3(0, 0.25 if up else -0.35, 0), rng)
			y += rng.randf_range(1.6, 4.2) * (1.0 + big)
	# stalagmites rising from the floor along the sides of the mouth
	for k in 10:
		var side := -1.0 if k % 2 == 0 else 1.0
		var z := fz - rng.randf_range(-1.0, 10.0)
		var cx := cave.shape.fissure_centre(2.0)
		var half := cave.shape.fissure_half(2.0)
		var x := cx + side * half * rng.randf_range(0.55, 0.95)
		var big := pow(rng.randf(), 1.5)
		var length := lerpf(1.2, 6.5, big)
		var dir := Vector3(-side * rng.randf_range(0.0, 0.3), 1.0, rng.randf_range(-0.15, 0.15)).normalized()
		spike_into(st, Vector3(x, cave.floor_y(x, z) - 0.3, z), dir, length, length * rng.randf_range(0.2, 0.28), Vector3(0, 0.1, 0), rng)
	# hanging from where the crack's roof closes over, further in
	for k in 12:
		var z := fz - rng.randf_range(4.0, 40.0)
		var t := clampf((fz - z) / (fz - WallCavern.CRACK_END), 0.0, 1.0)
		var top := lerpf(WallCavern.TOP, 26.0, pow(t, 0.8)) - 1.0
		if top > 60.0:
			continue
		var x := cave.shape.fissure_centre(top) + rng.randf_range(-4.0, 4.0)
		var length := rng.randf_range(3.0, 10.0)
		spike_into(st, Vector3(x, top + 0.5, z), Vector3(rng.randf_range(-0.15, 0.15), -1.0, rng.randf_range(-0.1, 0.1)).normalized(), length, length * 0.2, Vector3(0, -0.2, 0), rng)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, TheWall.rock_material(Color(0.3, 0.28, 0.31)))   # the cliff's own rock, lit like it
	var mi := MeshInstance3D.new()
	mi.name = "Fangs"
	mi.mesh = mesh
	outside.add_child(mi)   # sunlit, so they stand out against the black
	# Black veils deep in the crack.
	var vm := ShaderMaterial.new()
	vm.shader = VEIL
	for k in 4:
		var z := fz - 22.0 - k * 11.0
		var q := QuadMesh.new()
		q.size = Vector2(40, 70)
		var v := MeshInstance3D.new()
		v.name = "Veil%d" % k
		v.mesh = q
		v.material_override = vm
		v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		v.position = Vector3(cave.fx, 35.0, z)
		root.add_child(v)
	var eyes := FarEyes.new()
	eyes.name = "FarEyes"
	root.add_child(eyes)
	eyes.setup(Vector3(cave.shape.fissure_centre(24.0) - 2.0, 24.0, fz - 52.0))


const VEIL := preload("res://scenes/wall/materials/cave_veil.gdshader")


## One pair of ember eyes on a ledge high in the crack: open now and then,
## only while you are well outside (from close up they would be dots).
class FarEyes:
	extends Node3D
	var _pair: Node3D
	var _next := 4.0
	var _t := 0.0
	var _open := false

	func setup(at: Vector3) -> void:
		position = at
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(1.0, 0.45, 0.12)
		m.disable_fog = true
		var s := SphereMesh.new()
		s.radius = 0.16
		s.height = 0.1
		s.radial_segments = 8
		s.rings = 3
		s.material = m
		_pair = Node3D.new()
		add_child(_pair)
		for sx: float in [-1.0, 1.0]:
			var e := MeshInstance3D.new()
			e.mesh = s
			e.position.x = sx * 0.55
			e.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_pair.add_child(e)
		_pair.visible = false

	func _process(delta: float) -> void:
		_t += delta
		var cam := get_viewport().get_camera_3d()
		var far := cam != null and cam.global_position.z > WallCavern.FACE_Z + 25.0
		if not far:
			_pair.visible = false
			return
		if _t >= _next:
			_open = not _open
			_next = _t + (randf_range(3.0, 7.0) if _open else randf_range(5.0, 14.0))
		_pair.visible = _open


## Inside the cave the camera gets its own copy of the scene's environment
## with black, thicker fog, so the dark has depth instead of the outpost's
## sunlit haze. Swapped back on the way out (faded either way, instant on a
## teleport).
class CaveAir:
	extends Node
	const FOG := Color(0.05, 0.055, 0.07)
	var _cam: Camera3D
	var _env: Environment
	var _inside := false
	var _k := 0.0
	var _last := Vector3.INF

	func _process(delta: float) -> void:
		var cam := get_viewport().get_camera_3d()
		if cam == null:
			return
		var p := cam.global_position
		var inside := p.z < WallCavern.FACE_Z - 14.0 and p.z > -680.0 and absf(p.x) < 170.0 and p.y < 90.0
		var jump := _last != Vector3.INF and p.distance_to(_last) > 12.0
		_last = p
		if cam != _cam:
			_drop()
			_cam = cam
		var near := p.z < WallCavern.FACE_Z + 8.0 and absf(p.x) < 40.0
		if (inside or near) and _env == null:
			var we := _world_env()
			if we == null:
				return
			_env = we.duplicate()
			_cam.environment = _env
		if _env == null:
			return
		# Deepens from the mouth inward (no snap at the threshold).
		var want := 1.0 if inside else clampf((WallCavern.FACE_Z + 8.0 - p.z) / 22.0, 0.0, 1.0) * float(absf(p.x) < 40.0 and p.y < 90.0)
		_k = want if jump else move_toward(_k, want, delta / 1.2)
		var we2 := _world_env()
		if we2:
			_env.fog_light_color = we2.fog_light_color.lerp(FOG, _k)
			_env.fog_density = lerpf(we2.fog_density, maxf(we2.fog_density, 0.008), _k)
			_env.fog_sun_scatter = lerpf(we2.fog_sun_scatter, 0.0, _k)
			_env.fog_sky_affect = lerpf(we2.fog_sky_affect, 0.0, _k)
			# Forward+ tints fog by the sky (aerial perspective): inside that
			# turned the dark into a pale blue haze over every wall.
			_env.fog_aerial_perspective = lerpf(we2.fog_aerial_perspective, 0.0, _k)
		if _k <= 0.0 and not inside and not near:
			_drop()

	func _drop() -> void:
		if _cam and is_instance_valid(_cam) and _cam.environment == _env:
			_cam.environment = null
		_env = null

	func _world_env() -> Environment:
		var w := get_viewport().world_3d
		if w and w.environment:
			return w.environment
		return null

	func _exit_tree() -> void:
		_drop()


## Scree across the threshold, so the outpost's ground and the cave floor
## meet under broken rock instead of along a straight line.
static func _threshold(cave: WallCavern, root: Node3D, rng: RandomNumberGenerator) -> void:
	var rock := WallProps.rock_mesh(Vector3(1.0, 0.6, 0.9), 7717, 0.32)
	rock.surface_set_material(0, wall_material())
	var xf: Array[Transform3D] = []
	var fz := WallCavern.FACE_Z
	for k in 46:
		var z := fz + rng.randf_range(-6.0, 4.0)
		var c := cave.shape.fissure_centre(1.0)
		var half := cave.shape.fissure_half(1.0)
		# heavier toward the sides, a clear way through the middle
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var x := c + side * rng.randf_range(half * 0.25, half + 1.5)
		var sc := rng.randf_range(0.5, 2.2) * (0.6 + 0.4 * absf(x - c) / half)
		var y := cave.floor_y(x, z) - sc * 0.25
		xf.append(Transform3D(Basis().rotated(Vector3.UP, rng.randf() * TAU).rotated(Vector3.RIGHT, rng.randf_range(-0.3, 0.3)).scaled(Vector3(sc, sc * rng.randf_range(0.5, 0.9), sc)), Vector3(x, y, z)))
	_multi(root, "Threshold", rock, xf, true)
	# A shadow laid over the first metres of cave floor, darkest at the face,
	# so it meets the shaded ground outside without a line.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var c := cave.shape.fissure_centre(0.5)
	var hw := cave.shape.fissure_half(0.5) + 2.0
	var nx := 24
	var nz := 12
	var z0 := fz + 6.0
	var z1 := fz - 14.0
	var grid: Array = []
	for j in nz + 1:
		var row: Array = []
		for i in nx + 1:
			var x := c - hw + 2.0 * hw * i / nx
			var z := lerpf(z0, z1, float(j) / nz)
			var y := maxf(cave.floor_y(x, z), 0.0) + 0.07
			var t := float(j) / nz   # 0 out on the grass, 0.3 at the face, 1 inside
			var a := 0.7 * smoothstep(0.0, 0.3, t) * (1.0 - smoothstep(0.3, 1.0, t))
			a *= 1.0 - smoothstep(0.7, 1.0, absf(x - c) / hw)
			row.append([Vector3(x, y, z), a])
		grid.append(row)
	for j in nz:
		for i in nx:
			for q: Array in [grid[j][i], grid[j + 1][i], grid[j][i + 1], grid[j][i + 1], grid[j + 1][i], grid[j + 1][i + 1]]:
				st.set_color(Color(0.0, 0.0, 0.0, float(q[1])))
				st.set_normal(Vector3.UP)
				st.add_vertex(q[0])
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.vertex_color_use_as_albedo = true
	sm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var shade := MeshInstance3D.new()
	shade.name = "ThresholdShade"
	shade.mesh = st.commit()
	shade.material_override = sm
	shade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(shade)


## Rock wrapping each doorway: boulders and slabs crowd its outer edge,
## overlapping the carving so it looks cut into the cave, not set in front.
static func wrap_doors(cave: WallCavern) -> void:
	var rock := WallProps.rock_mesh(Vector3(1.0, 0.8, 0.8), 9191, 0.34)
	rock.surface_set_material(0, wall_material())
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401
	var xf: Array[Transform3D] = []
	for d: Node3D in cave.doors:
		var hw := CarvedDoorway.HW + CarvedDoorway.FRAME
		var spring := CarvedDoorway.SPRING
		for k in 14:
			var t := rng.randf()
			var lp: Vector3
			if t < 0.3:   # left leg
				lp = Vector3(-hw - rng.randf_range(0.0, 0.8), rng.randf_range(0.0, spring), 0)
			elif t < 0.6:   # right leg
				lp = Vector3(hw + rng.randf_range(0.0, 0.8), rng.randf_range(0.0, spring), 0)
			else:   # over the head
				var a := rng.randf_range(0.15, PI - 0.15)
				lp = Vector3(cos(a) * (hw + 0.4), spring + sin(a) * (hw + 0.4), 0)
			lp.z = rng.randf_range(-1.3, -0.7)   # buried in the wall: only a low bulge shows
			var sc := rng.randf_range(0.8, 1.6)
			var b := Basis().rotated(Vector3.FORWARD, rng.randf() * TAU).scaled(Vector3(sc, sc * rng.randf_range(0.6, 1.0), sc * 0.55))
			xf.append(Transform3D(d.transform.basis * b, d.transform * lp))
	_multi(cave.get_node("Dressing"), "DoorRock", rock, xf, true)
