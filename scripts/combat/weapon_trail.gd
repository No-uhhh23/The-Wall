class_name WeaponTrail
extends MeshInstance3D
## A ribbon that follows the real blade during a swing: each frame it samples
## two points on the weapon (the outer third) in world space and
## draws a fading strip through the last few samples. The strip moves along with
## the swinger: left behind in the world, a lunge bent the arc into a hook.
##
##   var t := WeaponTrail.ensure(weapon_model)   # once per weapon model
##   t.start(color, heavy)                       # at the strike
##   t.stop()                                    # after the hold; it fades out

const MAX_SAMPLES := 32
const LIFE := 0.09          # seconds a sample stays visible (a heavy blow: longer)
const SUBDIV := 7           # points between samples

var base_node: Node3D
var tip_node: Node3D
var color := Color(1.0, 0.92, 0.75)
var width_scale := 1.0
var life := LIFE
var _samples: Array = []    # [base, tip, age]
var _active := false
var _im: ImmediateMesh
var _mat: StandardMaterial3D
var _listening := false
var _body: Node3D              # who swings it
var _stood := Vector3.ZERO     # where they stood at the last sample


## The trail for a weapon model (built by WeaponBuilder or a placeholder):
## needs a "Tip" child; the base sits two thirds of the way from grip to
## tip: a wider band hid the fighter at the moment of the hit.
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
	base.position = tip.position * (0.66 if tip.position.length() > 0.6 else 0.45)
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
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX      # added light vanished on snow and bright grass
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.vertex_color_use_as_albedo = true
	_mat.albedo_color = Color(1.7, 1.7, 1.7)      # vertex colours stop at 1
	_mat.no_depth_test = false
	material_override = _mat
	extra_cull_margin = 16.0
	set_process(false)


func _exit_tree() -> void:
	_listen(false)


## The hand is only where you see it once the combat pose has been laid over the
## animation, which happens after every _process. So the blade is read right before
## the frame is drawn; reading it earlier drew the trail up to 1.7 m beside the sword.
func _listen(on: bool) -> void:
	if on == _listening:
		return
	_listening = on
	if on:
		RenderingServer.frame_pre_draw.connect(_before_draw)
	else:
		RenderingServer.frame_pre_draw.disconnect(_before_draw)


func _before_draw() -> void:
	if is_instance_valid(_body) and _body.is_inside_tree():
		var moved := _body.global_position - _stood
		_stood = _body.global_position
		for s in _samples:
			s[0] += moved
			s[1] += moved
	if _active and is_inside_tree():
		_sample()
	_rebuild()


func start(col: Color, heavy := false) -> void:
	color = col
	width_scale = 1.2 if heavy else 1.0
	life = LIFE * (1.5 if heavy else 1.0)
	_active = true
	_samples.clear()
	var n := get_parent()
	while n and not n is CharacterBody3D:
		n = n.get_parent()
	_body = n as Node3D
	_stood = _body.global_position if _body else Vector3.ZERO
	set_process(true)
	_listen(true)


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
	while not _samples.is_empty() and float(_samples.back()[2]) > life:
		_samples.pop_back()
	if not _active and _samples.is_empty():
		set_process(false)
		_listen(false)
		_im.clear_surfaces()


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
			var hand := _cr(_samples[i0][0], _samples[i][0], _samples[i2][0], _samples[i3][0], t)
			bases.append(hand)
			# the point swings round the hand: a blow covers over a metre in one frame, and a straight line would cut the corner
			tips.append(hand + _swing(_samples[i][1] - _samples[i][0], _samples[i2][1] - _samples[i2][0], t))
			ages.append(lerpf(_samples[i][2], _samples[i2][2], t))
	bases.append(_samples[n - 1][0])
	tips.append(_samples[n - 1][1])
	ages.append(_samples[n - 1][2])
	bases = _round_off(bases)
	tips = _round_off(tips)
	# Across the blade: nothing at the hand, the colour, the bright cut, and a thin warm edge that
	# holds against snow, and soft air past the point.
	const ACROSS := [0.0, 0.5, 0.86, 0.97, 1.05]
	# How far behind the blade each piece lies, along the arc: the stroke is widest
	# and brightest at the steel, and the end where it began goes first.
	var behind := PackedFloat32Array([0.0])
	for i in range(1, tips.size()):
		behind.append(behind[i - 1] + tips[i].distance_to(tips[i - 1]))
	var whole := maxf(behind[behind.size() - 1], 0.01)
	var rows := []
	for i in bases.size():
		var fade := clampf(1.0 - ages[i] / life, 0.0, 1.0)
		var along := behind[i] / whole
		var a := pow(fade, 0.8) * pow(1.0 - along, 0.9)
		# Hot white at the edge, weapon colour toward the hand.
		var hot := Color(2.2, 2.1, 1.9).lerp(color, 0.12)
		var b := bases[i].lerp(tips[i], 1.0 - 0.7 * width_scale * (1.0 - along * 0.75))
		rows.append([b, tips[i], [Color(color, 0.0), Color(color.lerp(Color(1, 1, 1), 0.3), a * (0.75 if width_scale > 1.0 else 0.55)), Color(hot, a),
				Color(color.darkened(0.55), a * 0.75), Color(color.darkened(0.55), 0.0)]])
	for band in ACROSS.size() - 1:
		_im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for r: Array in rows:
			for k in [band, band + 1]:
				_im.surface_set_color(r[2][k])
				_im.surface_add_vertex((r[0] as Vector3).lerp(r[1], ACROSS[k]))
		_im.surface_end()


## The wrist turns the blade a frame before the arm brings it down, which leaves a
## dent in the stroke. Each point becomes the mean of its neighbours; both ends stay.
static func _round_off(p: PackedVector3Array) -> PackedVector3Array:
	var out := p.duplicate()
	for i in p.size():
		var r := mini(mini(i, p.size() - 1 - i), SUBDIV * 2)
		var sum := Vector3.ZERO
		for k in range(i - r, i + r + 1):
			sum += p[k]
		out[i] = sum / (2 * r + 1)
	return out


## From one blade direction to the next. Nearly half a turn could go either way
## round: it goes over the front, never through the swinger's back.
func _swing(a: Vector3, b: Vector3, t: float) -> Vector3:
	if a.angle_to(b) < 1.9:
		return a.slerp(b, t)
	var front := Vector3.UP * 0.8
	if is_instance_valid(_body):
		front -= _body.global_basis.z.normalized()
	var mid := ((a.normalized() + b.normalized()) * 0.5 + front).normalized() * lerpf(a.length(), b.length(), 0.5)
	return a.slerp(mid, t * 2.0) if t < 0.5 else mid.slerp(b, t * 2.0 - 1.0)


static func _cr(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, t: float) -> Vector3:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
