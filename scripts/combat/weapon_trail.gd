class_name WeaponTrail
extends MeshInstance3D
## A ribbon that follows the real blade during a swing: each frame it samples
## two points on the weapon (near the hand and the tip) in world space and
## draws a fading strip through the last few samples. Lives in world space
## (top_level), so it trails behind the body as it lunges.
##
##   var t := WeaponTrail.ensure(weapon_model)   # once per weapon model
##   t.start(color, heavy)                       # at the strike
##   t.stop()                                    # after the hold; it fades out

const MAX_SAMPLES := 18
const LIFE := 0.16          # seconds a sample stays visible
const SUBDIV := 3           # Catmull-Rom points between samples

var base_node: Node3D
var tip_node: Node3D
var color := Color(1.0, 0.92, 0.75)
var width_scale := 1.0
var _samples: Array = []    # [base, tip, age]
var _active := false
var _im: ImmediateMesh
var _mat: StandardMaterial3D


## The trail for a weapon model (built by WeaponBuilder or a placeholder):
## needs a "Tip" child; the base sits 25% of the way from grip to tip.
static func ensure(model: Node3D) -> WeaponTrail:
	if model == null:
		return null
	var existing := model.get_node_or_null("WeaponTrail") as WeaponTrail
	if existing:
		return existing
	var tip := model.find_child("Tip", true, false) as Node3D
	if tip == null:
		return null
	var base := Node3D.new()
	base.name = "TrailBase"
	model.add_child(base)
	base.position = tip.position * (0.3 if tip.position.length() > 0.6 else 0.15)
	var t := WeaponTrail.new()
	t.name = "WeaponTrail"
	t.base_node = base
	t.tip_node = tip
	model.add_child(t)
	return t


func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_im = ImmediateMesh.new()
	mesh = _im
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mat.no_depth_test = false
	material_override = _mat
	extra_cull_margin = 16.0
	set_process(false)


func start(col: Color, heavy := false) -> void:
	color = col
	width_scale = 1.25 if heavy else 1.0
	_active = true
	_samples.clear()
	_sample()
	set_process(true)


func stop() -> void:
	_active = false


func is_active() -> bool:
	return _active


func _sample() -> void:
	if not is_instance_valid(tip_node) or not is_instance_valid(base_node):
		return
	_samples.push_front([base_node.global_position, tip_node.global_position, 0.0])
	if _samples.size() > MAX_SAMPLES:
		_samples.resize(MAX_SAMPLES)


func _process(delta: float) -> void:
	for s in _samples:
		s[2] += delta
	if _active:
		_sample()
	while not _samples.is_empty() and float(_samples.back()[2]) > LIFE:
		_samples.pop_back()
	_rebuild()
	if not _active and _samples.is_empty():
		set_process(false)


func _rebuild() -> void:
	_im.clear_surfaces()
	if _samples.size() < 2:
		return
	# Smooth the sampled edge with Catmull-Rom so fast swings stay round.
	var bases := PackedVector3Array()
	var tips := PackedVector3Array()
	var ages := PackedFloat32Array()
	var n := _samples.size()
	for i in n - 1:
		var i0 := maxi(i - 1, 0)
		var i2 := i + 1
		var i3 := mini(i + 2, n - 1)
		for k in SUBDIV:
			var t := float(k) / SUBDIV
			bases.append(_cr(_samples[i0][0], _samples[i][0], _samples[i2][0], _samples[i3][0], t))
			tips.append(_cr(_samples[i0][1], _samples[i][1], _samples[i2][1], _samples[i3][1], t))
			ages.append(lerpf(_samples[i][2], _samples[i2][2], t))
	bases.append(_samples[n - 1][0])
	tips.append(_samples[n - 1][1])
	ages.append(_samples[n - 1][2])
	_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in bases.size():
		var fade := clampf(1.0 - ages[i] / LIFE, 0.0, 1.0)
		fade *= fade
		var along := float(i) / (bases.size() - 1)
		var a := fade * (1.0 - along * 0.85) * 0.85
		# Hot white at the edge, weapon colour toward the hand.
		var edge := Color(1, 1, 1).lerp(color, 0.35)
		var inner := color
		inner.a = a * 0.25
		edge.a = a
		var b := bases[i].lerp(tips[i], 1.0 - 0.7 * width_scale)
		_im.surface_set_color(inner)
		_im.surface_add_vertex(b)
		_im.surface_set_color(edge)
		_im.surface_add_vertex(tips[i])
	_im.surface_end()


static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
