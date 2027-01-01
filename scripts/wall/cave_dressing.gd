class_name CaveDressing
extends RefCounted
## The way into the caves behind the fissure (WallCavern) and the air inside:
## fangs, veils, mist, a dead giant's ribs, dark fog, and no sun. The caves
## themselves (rock, light, everything standing in them) are CaveModel.

const SEED := 7301
const DARK := Color(0.24, 0.26, 0.31)


static func dress(cave: WallCavern) -> void:
	var root := Node3D.new()
	root.name = "Dressing"
	cave.add_child(root)
	_darkness(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = SEED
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
		if not cave.get_node("Entrance").is_ancestor_of(n) and not n.is_in_group(CaveModel.DAYLIT):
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
		p.add_to_group("cave_probes")      # CavePeopleLight sets their ambient light
		root.add_child(p)


# ------------------------------------------------------------------ rock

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

## The giant's ribs, four on each side: { path, radius, seed, broken (how far up it
## snapped off) }. tools/cave/ribs.gd shapes them: run it again after a change here.
static func ribs() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 515
	var out := []
	for k in 4:
		var z := WallCavern.FACE_Z + 4.0 + k * 4.2
		var span := 15.0 - k * 1.2
		var h := 16.0 - k * 2.2
		for sx: float in [-1.0, 1.0]:
			var a := Vector3(OutpostBuilder.FISSURE_X + sx * span, -2.0, z + rng.randf_range(-0.6, 0.6))
			var b := Vector3(OutpostBuilder.FISSURE_X + sx * span * rng.randf_range(1.0, 1.1), h * rng.randf_range(0.7, 0.8), z - 1.5)
			var c := Vector3(OutpostBuilder.FISSURE_X + sx * rng.randf_range(1.8, 5.0), h * rng.randf_range(0.9, 1.04), z - 3.0 + rng.randf_range(-0.8, 0.8))
			var path := Curve3D.new()      # (a bend through b, as two cubic handles)
			path.add_point(a, Vector3.ZERO, (b - a) * 2.0 / 3.0)
			path.add_point(c, (b - c) * 2.0 / 3.0)
			var rib := {"path": path, "radius": (0.95 - k * 0.1) * rng.randf_range(0.88, 1.08), "seed": 40 + out.size() * 7}
			if out.size() in [3, 6]:
				rib.broken = 0.66 if out.size() == 3 else 0.5
			out.append(rib)
	return out


static func _entrance(cave: WallCavern, root: Node3D, rng: RandomNumberGenerator) -> void:
	var fz := WallCavern.FACE_Z
	var x0 := cave.fx
	for k in 16:
		rng.randf()      # (once drawn for the ribs: what follows stands where it always did)
	# From the town it is black in there: at a slant one saw the sky through the cave's crack, whose far rooms are not drawn from so far off.
	var back := MeshInstance3D.new()
	back.name = "MawBack"
	var bq := QuadMesh.new()
	bq.size = Vector2(64, 100)
	back.mesh = bq
	back.position = Vector3(x0, 38.0, fz - 5.0)
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color.BLACK
	dark.disable_fog = true
	back.material_override = dark
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	back.visibility_range_begin = 78.0      # gone for who walks up to it
	root.add_child(back)
	# Deep in the maw the dark is not quite dark: a cold breath of light behind the last steps of rock, gone for who walks up to it.
	var glow := MeshInstance3D.new()
	glow.name = "MawGlow"
	var gq := QuadMesh.new()
	gq.size = Vector2(74, 92)
	glow.mesh = gq
	glow.position = Vector3(x0 + 1.0, 36.0, fz + 4.0)
	var gm := ShaderMaterial.new()
	gm.shader = preload("res://scenes/wall/materials/maw_glow.gdshader")
	glow.material_override = gm
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(glow)
	# Cold mist the maw breathes out, slowly: it rolls through the hollow and out between the lowest spikes.
	var mist := MawBreath.new()
	mist.name = "Mist"
	mist.position = Vector3(x0, 2.2, fz + 24.0)
	mist.amount = 48
	mist.lifetime = 14.0
	mist.preprocess = 14.0
	mist.visibility_aabb = AABB(Vector3(-70, -12, -30), Vector3(140, 50, 90))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(38, 2.4, 14)
	pm.direction = Vector3(0, 0.05, 1)
	pm.spread = 25.0
	pm.initial_velocity_min = 0.7
	pm.initial_velocity_max = 2.2
	pm.gravity = Vector3.ZERO
	pm.scale_min = 9.0
	pm.scale_max = 20.0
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
	qm.billboard_keep_scale = true      # (or every puff is a metre wide)
	qm.vertex_color_use_as_albedo = true
	qm.albedo_color = Color(0.4, 0.45, 0.5, 0.06)
	qm.proximity_fade_enabled = true      # no edge where it lies against rock
	qm.proximity_fade_distance = 5.0
	qm.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA      # and none in your face
	qm.distance_fade_min_distance = 2.0
	qm.distance_fade_max_distance = 12.0
	var rt := _wisp()
	qm.albedo_texture = rt
	q.material = qm
	mist.draw_pass_1 = q
	mist.skin = qm
	root.add_child(mist)


## A torn wisp, white on nothing.
static func _wisp() -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 5
	n.frequency = 0.045
	n.fractal_octaves = 4
	var im := Image.create_empty(64, 64, true, Image.FORMAT_LA8)
	for y in 64:
		for x in 64:
			var r := Vector2(x - 31.5, y - 31.5).length() / 31.5
			im.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - r, 0.0, 1.0), 0.9) * smoothstep(-0.95, 0.55, n.get_noise_2d(x, y * 1.6))))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


## Out for five seconds, still, and thinner again: thirteen seconds a breath. As grey as the hour allows.
class MawBreath:
	extends GPUParticles3D
	var skin: StandardMaterial3D
	var _t := 0.0
	var _next := 0.0
	var _day := 1.0

	func _process(delta: float) -> void:
		_t += delta
		_next -= delta
		if _next <= 0.0:
			_next = 1.0
			var w := get_world_3d()
			if w and w.environment:
				_day = clampf(w.environment.fog_light_color.srgb_to_linear().get_luminance() * w.environment.fog_light_energy * 2.2, 0.10, 1.0)
		var breath := pow(0.5 + 0.5 * sin(_t * TAU / 13.0), 1.5)
		speed_scale = 0.45 + 1.1 * breath
		skin.albedo_color = Color(0.42 * _day, 0.47 * _day, 0.53 * _day, 0.10 + 0.09 * breath)

# ------------------------------------------------------------------ the way in

## Where the fangs round the mouth grow and how big: from both edges of the
## crack, from the floor beside the way in, from the roof further back.
## tools/cave models them; same rng, same teeth.
static func fangs(cave: WallCavern, rng: RandomNumberGenerator) -> Array:
	var out := []
	var add := func(base: Vector3, dir: Vector3, length: float, r0: float, bend: Vector3) -> void:
		out.append({"base": base, "dir": dir, "length": length, "r0": r0, "bend": bend, "ph": rng.randf() * TAU, "flutes": rng.randi_range(3, 5), "wob": rng.randf_range(0.6, 1.4)})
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
			add.call(base, dir, length, r0, Vector3(0, 0.25 if up else -0.35, 0))
			y += rng.randf_range(1.6, 4.2) * (1.0 + big)
	for k in 10:
		var side := -1.0 if k % 2 == 0 else 1.0
		var z := fz - rng.randf_range(-1.0, 10.0)
		var cx := cave.shape.fissure_centre(2.0)
		var half := cave.shape.fissure_half(2.0)
		var x := cx + side * half * rng.randf_range(0.55, 0.95)
		var big := pow(rng.randf(), 1.5)
		var length := lerpf(1.2, 6.5, big)
		var dir := Vector3(-side * rng.randf_range(0.0, 0.3), 1.0, rng.randf_range(-0.15, 0.15)).normalized()
		add.call(Vector3(x, cave.floor_y(x, z) - 0.3, z), dir, length, length * rng.randf_range(0.2, 0.28), Vector3(0, 0.1, 0))
	for k in 12:
		var z := fz - rng.randf_range(4.0, 40.0)
		var t := clampf((fz - z) / (fz - WallCavern.CRACK_END), 0.0, 1.0)
		var top := lerpf(WallCavern.TOP, 26.0, pow(t, 0.8)) - 1.0
		if top > 60.0:
			continue
		var x := cave.shape.fissure_centre(top) + rng.randf_range(-4.0, 4.0)
		var length := rng.randf_range(3.0, 10.0)
		add.call(Vector3(x, top + 0.5, z), Vector3(rng.randf_range(-0.15, 0.15), -1.0, rng.randf_range(-0.1, 0.1)).normalized(), length, length * 0.2, Vector3(0, -0.2, 0))
	return out


## The crack as a maw: fangs all round it (see fangs()), veils of black that deepen the dark seen from outside
## (they fade away as you step in), and one pair of eyes high in the gloom
## that only shows from a distance.
static func _maw(cave: WallCavern, root: Node3D, outside: Node3D, rng: RandomNumberGenerator) -> void:
	var fz := WallCavern.FACE_Z
	fangs(cave, rng)      # (modelled with the cave; asked here so everything after stands where it always did)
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
	const FOG := Color(0.075, 0.095, 0.13)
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
			# People get the light the rock round them shows, not the outpost's sky.
			var pl := get_tree().get_first_node_in_group("cave_people_light") as CavePeopleLight
			if pl:
				var amb := pl.ambient
				var most := maxf(maxf(amb.x, amb.y), maxf(amb.z, 1e-4))
				_env.ambient_light_color = we2.ambient_light_color.lerp(CavePeopleLight.to_color(amb / most), pl.weight)
				_env.ambient_light_energy = lerpf(we2.ambient_light_energy, most, pl.weight)
				_env.ambient_light_sky_contribution = lerpf(we2.ambient_light_sky_contribution, 0.0, pl.weight)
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


## Stones and gravel across the threshold, so the outpost's ground and the
## cave's floor run into each other.
static func _threshold(cave: WallCavern, root: Node3D, rng: RandomNumberGenerator) -> void:
	var rock := WallProps.rock_mesh(Vector3(1.0, 0.6, 0.9), 7717, 0.32)
	rock.surface_set_material(0, _scree(cave, preload("res://art/shaders/cave_scree.gdshader")))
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
	# Gravel spilling out over the forest floor and in over the cave's: its
	# weight is in the colour, the shader breaks it up stone by stone.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const NX := 44
	const NZ := 30
	var mid := cave.shape.fissure_centre(0.5)
	var hw := cave.shape.fissure_half(0.5)
	var at := func(i: int, j: int) -> void:
		var x := mid + lerpf(-hw - 9.0, hw + 9.0, float(i) / NX)
		var z := lerpf(fz + 17.0, fz - 5.0, float(j) / NZ)
		var out := (z - fz) / 17.0                     # 0 at the face, 1 where it ends
		var side := maxf(absf(x - mid) - hw + 1.0, 0.0) / 10.0
		var lie := minf(1.25 - 1.25 * Vector2(maxf(out, 0.0), side).length(), 1.0 + (z - fz) / 5.0)
		st.set_color(Color(clampf(lie, 0.0, 1.25) * 0.8, 0, 0))
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3(x, (Rise.at(z) - Rise.H if z > fz else maxf(cave.floor_y(x, z), 0.0)) + 0.06, z))
	for j in NZ:
		for i in NX:
			for q: Array in [[0, 0], [0, 1], [1, 0], [1, 0], [0, 1], [1, 1]]:
				at.call(i + q[0], j + q[1])
	st.index()
	var apron := MeshInstance3D.new()
	apron.name = "Gravel"
	apron.mesh = st.commit()
	apron.material_override = _scree(cave, CaveModel.with_define(preload("res://art/shaders/cave_scree.gdshader"), "APRON"))
	apron.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(apron)


static func _scree(cave: WallCavern, shader: Shader) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("surfaces", preload("res://art/cave/rock.webp"))
	m.set_shader_parameter("relief", preload("res://art/cave/rock_relief.webp"))
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	(cave.get_node("Model") as CaveModel).follow_light(m)
	return m
