class_name CaveModel
extends Node3D
## The inside of the caves behind the fissure (WallCavern): modelled rock,
## loose stones, lanterns, fungus and pools with their light baked in, made by
## tools/cave (see HANDOFF.md "The inside of the cave").
##
## The bake holds three lights, mixed here as time passes: daylight or
## moonlight through the roof and the mouth, lanterns (they flicker) and the
## glow of fungus and crystals (it breathes). The gates are rock like the rest,
## worked and written on (GATE in cave_rock, tools/cave/gates.py); CavePeopleLight
## gives people the light the rock round them shows.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const CAVE_LAYER := 1 << 19
const DIR := "res://models/cave/"
const MOUTH_Z := -314.0         ## the pieces of rock that end before this stand partly in daylight
const DAYLIT := &"cave_daylit"
const DEEP_Z := -345.0          ## rock that ends before this can't be made out from the town...
const TOWN_Z := -150.0          ## ...which starts here: it isn't drawn from there
const LAMP := Color(1.0, 0.62, 0.30)
const DAY := Color(1.0, 0.95, 0.84)
const MOON := Color(0.36, 0.52, 0.95)

var _mats: Array[ShaderMaterial] = []
var _pools: Array[ShaderMaterial] = []
var _fungus: ShaderMaterial
var _beams: Array[ShaderMaterial] = []
var _sky_lights: Array[Light3D] = []
var _t := 0.0
var _deep: Array[MeshInstance3D] = []
var _deep_on := true
var _people: CavePeopleLight


## spawns: where each gate leads, in the order of the gates.
func build(body: StaticBody3D, spawns: Array) -> void:
	var got := [null, null]
	await Pace.on_worker(func() -> void:
		got[0] = load(DIR + "cave.scn")
		got[1] = (load(DIR + "solid.scn") as PackedScene).instantiate(), "cavern: model")
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "cave.json"))
	var rock := ShaderMaterial.new()
	rock.shader = preload("res://art/shaders/cave_rock.gdshader")
	rock.set_shader_parameter("relief", preload("res://art/cave/rock_relief.webp"))
	rock.set_shader_parameter("ground", preload("res://art/cave/rock.webp"))
	rock.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	var things := ShaderMaterial.new()
	things.shader = preload("res://art/shaders/cave_things.gdshader")
	var mouth := rock.duplicate() as ShaderMaterial
	mouth.shader = with_define(rock.shader, "MOUTH")
	mouth.shader.code = mouth.shader.code.replace("ambient_light_disabled, ", "")      # its outer edge is the Wall's rock and takes the sky's light
	TheWall.wear_face(mouth)
	var gate := rock.duplicate() as ShaderMaterial
	gate.shader = with_define(rock.shader, "GATE")
	gate.set_shader_parameter("carving", preload("res://art/cave/gates.webp"))
	gate.set_shader_parameter("keepers", preload("res://art/cave/keepers.webp"))
	gate.set_shader_parameter("runes", preload("res://art/cave/ward.webp"))
	_mats = [rock, mouth, gate, things]
	for m in _mats:
		m.set_shader_parameter("surfaces", preload("res://art/cave/rock.webp"))
	var model: Node3D = (got[0] as PackedScene).instantiate()
	for mi: MeshInstance3D in model.get_children():
		mi.material_override = {"rock": rock, "gate": gate}.get(mi.get_meta("surf"), things)
		mi.layers = CAVE_LAYER
		if mi.get_meta("surf") == "gate":
			var door := mi.name.get_slice("_", 1).to_int()
			mi.set_instance_shader_parameter("own", fposmod(door * 0.381, 1.0))
			mi.set_instance_shader_parameter("out_way", Vector2(info.outs[door][0], info.outs[door][1]))
			mi.set_instance_shader_parameter("warded", 0.0 if door < spawns.size() and GateLocks.is_open(spawns[door]) else 1.0)
		elif mi.get_meta("surf") != "rock":
			mi.visibility_range_end = 95.0
		elif mi.get_aabb().end.z > MOUTH_Z:      # daylight reaches these, and they keep it off the floor behind them
			mi.material_override = mouth
			mi.layers = CAVE_LAYER | 1
			mi.add_to_group(DAYLIT)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
		if mi.get_aabb().end.z < DEEP_Z:
			_deep.append(mi)
	add_child(model)
	await Pace.rest("cavern: model in")
	var solid: Node3D = got[1]
	for cs: CollisionShape3D in solid.get_children():
		cs.owner = null
		cs.reparent(body, false)
		await Pace.rest("cavern: solid rock")
	solid.free()
	for i in (info.pools as Array).size():
		_pool(info.pools[i], i)
	for q: Dictionary in info.fungi:
		_mushrooms(q)
	for s: Dictionary in info.shafts:
		_shaft(s)
	_shade(info.box)
	_people = CavePeopleLight.new()
	add_child(_people)
	_set_light(0.0)
	await Pace.rest("cavern: lights")


## Things outside the model that should share its daylight and moonlight.
func follow_light(m: ShaderMaterial) -> void:
	_mats.append(m)
	_set_light(_t)


## The same shader with one more #define.
static func with_define(s: Shader, what: String) -> Shader:
	var out := Shader.new()
	out.code = s.code.replace("shader_type spatial;", "shader_type spatial;\n#define %s" % what)
	return out


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var near := cam.global_position.z < TOWN_Z
	if near != _deep_on:
		_deep_on = near
		for mi in _deep:
			mi.visible = near
	_fog(cam)
	if cam.global_position.z > WallCavern.FACE_Z + 30.0:
		return
	_t += delta
	_set_light(_t, delta)


## The rock fogs itself: as the scene does for someone inside, a quarter of it from outside.
func _fog(cam: Camera3D) -> void:
	var env := cam.environment if cam.environment else get_viewport().world_3d.environment
	if env == null:
		return
	var within := clampf((WallCavern.FACE_Z + 8.0 - cam.global_position.z) / 22.0, 0.0, 1.0)
	var c := env.fog_light_color.srgb_to_linear() * env.fog_light_energy
	var f := Vector4(c.r, c.g, c.b, env.fog_density * lerpf(0.25, 1.0, within) if env.fog_enabled else 0.0)
	for m: ShaderMaterial in _mats.slice(0, 3):      # the rock (none yet while the cave loads)
		m.set_shader_parameter("fog", f)


## Mixes the baked light for this moment.
func _set_light(t: float, delta := 0.0) -> void:
	var night := WorldTime.night_amount()
	var sky := DAY.lerp(MOON * 0.7, night)
	var flick := 1.0 + 0.07 * sin(t * 7.3) * sin(t * 3.1 + 1.0) + 0.05 * sin(t * 12.7 + 2.0)
	var breath := 1.0 + 0.12 * sin(t * 0.7)
	var lamp := LAMP * flick
	for m in _mats:
		m.set_shader_parameter("sky_light", Vector3(sky.r, sky.g, sky.b))
		m.set_shader_parameter("lamp_light", Vector3(lamp.r, lamp.g, lamp.b))
		m.set_shader_parameter("glow_light", Vector3.ONE * breath)
	for m in _pools:
		m.set_shader_parameter("sky_light", Vector3(sky.r, sky.g, sky.b))
	for m in _beams:
		m.set_shader_parameter("tint", Color(sky.r, sky.g, sky.b))
	for l in _sky_lights:
		l.light_color = sky
	if delta > 0.0:
		_people.update(delta, Vector3(sky.r, sky.g, sky.b), Vector3(lamp.r, lamp.g, lamp.b), breath)


## A patch of glowing mushrooms: copies of one mesh, each bent, squashed and
## turned its own way. The mesh carries its own simpler versions for far off.
func _mushrooms(q: Dictionary) -> void:
	if _fungus == null:
		_fungus = ShaderMaterial.new()
		_fungus.shader = preload("res://art/shaders/cave_mushroom.gdshader")
		_mats.append(_fungus)
	var c: Array = q.at[0]
	var mid := Vector3(c[0], c[1], c[2])
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = load(DIR + "mushroom.res")
	mm.instance_count = q.at.size()
	for i in mm.instance_count:
		var a: Array = q.at[i]      # foot x y z, height, cap radius, lean x z, brightness
		var own := fposmod(float(a[0]) * 7.31 + float(a[2]) * 3.17, 1.0)
		var h: float = a[3]
		var up := Vector3(a[5], h, a[6]).normalized()
		var side := up.cross(Vector3(cos(own * TAU), 0, sin(own * TAU))).normalized()
		mm.set_instance_transform(i, Transform3D(Basis(side, up, side.cross(up)) * h, Vector3(a[0], a[1], a[2]) - mid))
		mm.set_instance_color(i, Color(q.c[0], q.c[1], q.c[2]))
		mm.set_instance_custom_data(i, Color(float(a[4]) / h / 0.42, fposmod(own * 5.0, 1.0), own, a[7]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = _fungus
	mi.position = mid
	mi.layers = CAVE_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 95.0
	add_child(mi)


## Black water, shaped to its basin, mirroring the hall baked from its middle.
func _pool(q: Dictionary, i: int) -> void:
	var p: Array = q.p
	var c := Vector3(p[0], float(p[4]) + 0.10, p[1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line: Array = q.line
	for k in line.size():
		var a: Array = line[k]
		var b: Array = line[(k + 1) % line.size()]
		for v: Vector3 in [Vector3.ZERO, Vector3(a[0] - c.x, 0, a[1] - c.z), Vector3(b[0] - c.x, 0, b[1] - c.z)]:
			st.set_normal(Vector3.UP)
			st.add_vertex(v)
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/cave_pool.gdshader")
	m.set_shader_parameter("room", load("res://art/cave/pool_%d.webp" % i))
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	m.set_shader_parameter("half_pool", Vector2(minf(p[2], p[3]), minf(p[2], p[3])))
	_pools.append(m)
	var mi := MeshInstance3D.new()
	mi.name = "Pool%d" % i
	var mesh := st.commit()
	mesh.surface_set_name(0, "cave_water")      # WaterWorld finds it by this, and people make waves in it
	mi.mesh = mesh
	mi.material_override = m
	mi.position = c
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.layers = CAVE_LAYER
	mi.visibility_range_end = 120.0
	add_child(mi)


## Daylight falling through the roof: the beam you see, dust drifting in it,
## and a real light for whoever walks through.
func _shaft(s: Dictionary) -> void:
	var top := Vector3(s.p[0], s.p[1], s.p[2])
	var foot := Vector3(s.to[0], s.to[1], s.to[2])
	var h := top.distance_to(foot)
	var spread := tan(deg_to_rad(float(s.w) * 0.5 * 0.8))
	var cone := CylinderMesh.new()
	cone.top_radius = 1.2
	cone.bottom_radius = 1.2 + spread * h
	cone.height = h
	cone.radial_segments = 32
	cone.cap_top = false
	cone.cap_bottom = false
	var m := ShaderMaterial.new()
	m.shader = preload("res://scenes/wall/materials/cave_beam.gdshader")
	m.set_shader_parameter("strength", 0.16)
	_beams.append(m)
	var mi := MeshInstance3D.new()
	mi.mesh = cone
	mi.material_override = m
	mi.layers = CAVE_LAYER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var up := (top - foot).normalized()
	mi.transform = Transform3D(Basis(Quaternion(Vector3.UP, up)), (top + foot) * 0.5)
	add_child(mi)
	var sp := SpotLight3D.new()
	sp.spot_range = h + 4.0
	sp.spot_angle = float(s.w) * 0.5
	sp.light_energy = 7.0
	_only_people(sp, 60.0)
	add_child(sp)
	sp.position = top
	sp.basis = Basis.looking_at(foot - top, Vector3.RIGHT)
	_sky_lights.append(sp)
	var dust := GPUParticles3D.new()
	dust.amount = 70
	dust.lifetime = 12.0
	dust.preprocess = 12.0
	dust.position = foot + up * 5.0
	dust.layers = CAVE_LAYER
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(cone.bottom_radius * 0.6, 5.0, cone.bottom_radius * 0.6)
	pm.gravity = Vector3(0, -0.02, 0)
	pm.initial_velocity_max = 0.12
	pm.spread = 180.0
	pm.scale_min = 0.5
	pm.scale_max = 1.6
	dust.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.035, 0.035)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.9, 0.95, 1.0, 0.45)
	q.material = dm
	dust.draw_pass_1 = q
	add_child(dust)


func _only_people(l: Light3D, far: float) -> void:
	l.light_cull_mask = 0xFFFFF & ~CAVE_LAYER
	l.distance_fade_enabled = true
	l.distance_fade_begin = far
	l.distance_fade_length = 10.0


## The modelled rock casts no shadows (it is large and never sees the sun).
## Plain slabs keep the sun and moon off people inside instead.
func _shade(_box: Array) -> void:
	for b: Array in [[Vector3(-13, 60, -514), Vector3(300, 6, 285)], [Vector3(-13, 28, -657), Vector3(300, 70, 4)],
			[Vector3(-162, 28, -514), Vector3(4, 70, 285)], [Vector3(136, 28, -514), Vector3(4, 70, 285)],
			[Vector3(-89, 28, -374), Vector3(145, 70, 4)], [Vector3(75, 28, -374), Vector3(118, 70, 4)],
			[Vector3(0, 60, -318), Vector3(56, 134, 2)]]:      # (the last: a sun behind the Wall lit the floor at the mouth from the back)
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = b[1]
		mi.mesh = bm
		mi.position = b[0]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
		add_child(mi)
