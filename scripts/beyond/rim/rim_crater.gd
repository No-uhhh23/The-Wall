extends Node3D
## The Cinder Horn's crater: lava, its light, its smoke.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const LAVA := Vector2(3250.0, 230.0)

var land: BeyondRimLand
var gen: BeyondWorldGen
var rim: BeyondRim


func setup(on: BeyondRimLand) -> void:
	land = on
	gen = on.gen
	rim = on.rim
	_make_lava()


func _make_lava() -> void:
	var y := gen.height_at(LAVA.x, LAVA.y)
	var low := y
	for k in 16:
		var p := LAVA + Vector2.from_angle(TAU * k / 16.0) * 62.0
		y = maxf(y, gen.height_at(p.x, p.y))
	y = minf(y, low + 11.0)
	var pool := MeshInstance3D.new()
	pool.name = "Lava"
	var disc := PlaneMesh.new()
	disc.size = Vector2(230, 230)
	pool.mesh = disc
	pool.position = Vector3(LAVA.x, y, LAVA.y)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/lava_lake.gdshader")
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	pool.material_override = m
	add_child(pool)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.42, 0.12)
	light.light_energy = 60.0
	light.omni_range = 230.0
	light.omni_attenuation = 0.7
	light.position = pool.position + Vector3.UP * 30.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 1800.0
	light.distance_fade_length = 400.0
	add_child(light)
	# Smoke that is seen from half the world away.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var size := Vector2(170.0 + k * 45.0, 420.0 + k * 90.0)
		var foot := Vector3(cos(k * 2.4) * 26.0, 0, sin(k * 2.4) * 26.0)
		var corner: Array[Vector2] = [Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(-0.5, 1), Vector2(0.5, 1)]
		for c: Vector2 in corner:
			st.set_uv(c)
			st.set_uv2(size)
			st.add_vertex(foot + Vector3(c.x * size.x, c.y * size.y, 0))
		for q: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(k * 4 + q)
	var smoke := MeshInstance3D.new()
	smoke.name = "Smoke"
	smoke.mesh = st.commit()
	smoke.position = pool.position
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = load("res://art/shaders/vent_smoke.gdshader")
	sm.set_shader_parameter("fade", Vector2(4200.0, 5400.0))
	sm.set_shader_parameter("wind", Vector2(150.0, 60.0))
	sm.set_shader_parameter("full", 0.2)
	sm.set_shader_parameter("color", Color(0.36, 0.33, 0.33))
	smoke.material_override = sm
	add_child(smoke)


## Somebody who steps into the crater burns; asked by Beyond once a frame.
func burns(p: Vector3) -> bool:
	var pool := get_node_or_null("Lava") as Node3D
	return pool != null and p.y < pool.position.y + 0.4 and Vector2(p.x, p.z).distance_to(LAVA) < 112.0
