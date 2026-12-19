@tool
class_name TownFx
extends RefCounted
## Small living touches: chimney smoke, drifting motes over the spring,
## lantern light. All GPU particles with the soft-disc shader.

const SOFT := preload("res://scenes/outpost/materials/town_soft_particle.gdshader")

static var _smoke_mat: ShaderMaterial
static var _mote_mat: ShaderMaterial
static var _smoke_proc: ParticleProcessMaterial
static var _mote_proc: ParticleProcessMaterial


static func smoke(pos: Vector3) -> GPUParticles3D:
	if _smoke_mat == null:
		_smoke_mat = ShaderMaterial.new()
		_smoke_mat.shader = SOFT
		_smoke_mat.set_shader_parameter("tint", Color(0.92, 0.9, 0.88, 0.45))
		_smoke_mat.set_shader_parameter("softness", 0.9)
		_smoke_proc = ParticleProcessMaterial.new()
		_smoke_proc.direction = Vector3(0.25, 1, 0.1)
		_smoke_proc.spread = 12.0
		_smoke_proc.initial_velocity_min = 0.6
		_smoke_proc.initial_velocity_max = 1.0
		_smoke_proc.gravity = Vector3(0.35, 0.15, 0.1)
		_smoke_proc.damping_min = 0.1
		_smoke_proc.damping_max = 0.2
		_smoke_proc.scale_min = 0.7
		_smoke_proc.scale_max = 1.1
		var curve := Curve.new()
		curve.add_point(Vector2(0, 0.35))
		curve.add_point(Vector2(1, 1.8))
		var ct := CurveTexture.new()
		ct.curve = curve
		_smoke_proc.scale_curve = ct
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 0.0))
		g.set_color(1, Color(1, 1, 1, 0.0))
		g.add_point(0.15, Color(1, 1, 1, 0.8))
		g.add_point(0.6, Color(1, 1, 1, 0.45))
		var gt := GradientTexture1D.new()
		gt.gradient = g
		_smoke_proc.color_ramp = gt
	var p := GPUParticles3D.new()
	p.name = "Smoke"
	p.position = pos
	p.amount = 10
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.process_material = _smoke_proc
	var q := QuadMesh.new()
	q.size = Vector2(1.2, 1.2)
	q.material = _smoke_mat
	p.draw_pass_1 = q
	p.visibility_aabb = AABB(Vector3(-4, -1, -4), Vector3(12, 10, 8))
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
