@tool
class_name TownFx
extends RefCounted
## Small living touches: chimney smoke, drifting motes over the spring
## (GPU particles with the soft-disc shader), lantern light.

const SOFT := preload("res://scenes/outpost/materials/town_soft_particle.gdshader")

static var _smoke_mesh: ArrayMesh
static var _mote_mat: ShaderMaterial
static var _mote_proc: ParticleProcessMaterial


## A chimney's smoke: one card with drifting, curling smoke (the shader the lava
## vents use, without their red light). It darkens at night by itself.
static func smoke(pos: Vector3) -> MeshInstance3D:
	if _smoke_mesh == null:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://art/shaders/vent_smoke.gdshader")
		mat.set_shader_parameter("color", Color(0.86, 0.85, 0.85))
		mat.set_shader_parameter("glow", Color.BLACK)
		mat.set_shader_parameter("thick", 0.6)
		mat.set_shader_parameter("by_day", 1.5)
		mat.set_shader_parameter("full", 0.26)
		mat.set_shader_parameter("by_night", Color(0.32, 0.37, 0.47))
		mat.set_shader_parameter("wind", Vector2(2.6, 0.8))
		var wide := 2.2
		var tall := 6.5
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		const ROWS := 6      # it bends with the wind
		for i in ROWS:
			for c: Vector2 in [Vector2(-0.5, 0), Vector2(-0.5, 1), Vector2(0.5, 1), Vector2(-0.5, 0), Vector2(0.5, 1), Vector2(0.5, 0)]:
				var uv := Vector2(c.x, (i + c.y) / ROWS)
				st.set_uv(uv)
				st.set_uv2(Vector2(wide, tall))
				st.add_vertex(Vector3(uv.x * wide, uv.y * tall, 0))
		st.set_material(mat)
		_smoke_mesh = st.commit()
	var p := MeshInstance3D.new()
	p.name = "Smoke"
	p.position = pos
	p.mesh = _smoke_mesh
	p.custom_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(7, 8, 5))
	p.visibility_range_end = 220.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


## Glowing motes drifting up from a magical place.
static func motes(pos: Vector3, radius: float, color: Color, amount: int = 40) -> GPUParticles3D:
	if _mote_mat == null:
		_mote_mat = ShaderMaterial.new()
		_mote_mat.shader = SOFT
		_mote_mat.set_shader_parameter("tint", Color(1, 1, 1, 0.9))
		_mote_mat.set_shader_parameter("softness", 0.8)
		_mote_mat.set_shader_parameter("glow", 2.0)
		_mote_proc = ParticleProcessMaterial.new()
		_mote_proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_mote_proc.emission_sphere_radius = 1.0
		_mote_proc.direction = Vector3(0, 1, 0)
		_mote_proc.spread = 30.0
		_mote_proc.initial_velocity_min = 0.15
		_mote_proc.initial_velocity_max = 0.5
		_mote_proc.gravity = Vector3(0, 0.05, 0)
		_mote_proc.turbulence_enabled = true
		_mote_proc.turbulence_noise_strength = 0.6
		_mote_proc.turbulence_noise_scale = 3.0
		_mote_proc.scale_min = 0.5
		_mote_proc.scale_max = 1.0
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.0))
		g.set_color(1, Color(1, 1, 1, 0.0))
		g.add_point(0.2, Color(1, 1, 1, 1))
		g.add_point(0.8, Color(1, 1, 1, 0.8))
		var gt := GradientTexture1D.new()
		gt.gradient = g
		_mote_proc.color_ramp = gt
	var p := GPUParticles3D.new()
	p.name = "Motes"
	p.position = pos
	p.amount = amount
	p.lifetime = 7.0
	p.preprocess = 7.0
	var proc: ParticleProcessMaterial = _mote_proc.duplicate()
	proc.emission_sphere_radius = radius
	proc.color = color
	p.process_material = proc
	var q := QuadMesh.new()
	q.size = Vector2(0.14, 0.14)
	q.material = _mote_mat
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(Vector3(-radius - 2, -2, -radius - 2), Vector3(radius * 2 + 4, 10, radius * 2 + 4))
	p.visibility_range_end = 120.0
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return p


static func light(parent: Node, pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 90.0
	l.distance_fade_length = 30.0
	parent.add_child(l)
	return l
