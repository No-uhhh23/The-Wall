class_name GreatEye
extends Node3D
## The great eye that opens in the Wall at the end of Act I, and stays (StoryOutpost._open_eye).
## Lids of the Wall's own stone heave out of the face and part; behind them a wet eye with a slit
## pupil that finds you, slowly, and now and then closes. Nothing of it exists before the finale.
##
##   var e := GreatEye.new(); e.wall = wall; e.colour = ...; parent.add_child(e)
##   await e.build()          # a row at a time, hidden
##   e.open(false)            # true: it was open already
##
## The lids are one mesh in the Wall's own space with one blend shape, "open"; the ball is a sphere.
## `frame`: X along the Wall, Y up the lids, Z out of the eye, leaning over to look down at the town.

const HALF := Vector2(56.0, 21.0)      # the opening: half its width, how far each lid draws back
const OUTER := Vector2(112.0, 82.0)    # where the lids are the Wall again
const BALL := 70.0
const FRONT := 27.0                    # how far the ball stands out of the crags round it
const TOWN := Vector3(0, 1.7, -20)     # where most people see it from
const COLS := 112
const ROWS := 26
const EYE := preload("res://art/shaders/great_eye.gdshader")

var wall: TheWall
var colour := Color(1.0, 0.5, 0.12)
var frame := Transform3D()             # in the Wall's space
var how_open := 0.0
var built := false
var _lids: MeshInstance3D
var _ball: MeshInstance3D
var _look: ShaderMaterial
var _light: OmniLight3D
var _gaze := Vector3(0, 0, 1)
var _next := 9.0
var _blink: Tween
var _noise := FastNoiseLite.new()


func _ready() -> void:
	name = "GreatEye"
	visible = false
	set_process(false)
	global_transform = wall.global_transform
	_noise.seed = 77
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_noise.fractal_octaves = 3
	_noise.frequency = 1.0


func build() -> void:
	_set_frame()
	await get_tree().process_frame
	var shut := PackedVector3Array()
	var open_ := PackedVector3Array()
	var tone := PackedColorArray()
	var idx := PackedInt32Array()
	var wide := COLS + 1
	for side in 2:
		var first := shut.size()
		for b in ROWS + 3:                       # two rows more: the thickness of the lid
			for a in wide:
				var u := sin((float(a) / COLS - 0.5) * PI)
				var w := _outside(u, side == 0)
				shut.append(_at(u, b - 2, side == 0, 0.0, w))
				open_.append(_at(u, b - 2, side == 0, 1.0, w))
				# dark and wet along the edge, the Wall's own grey further back
				var k: float = [0.10, 0.16, 0.30, 0.55, 0.80][b] if b < 5 else 1.0
				tone.append(Color(k, k * 0.96, k * 0.93, 0.63))      # as open as the plain face
			if b % 4 == 3:
				await get_tree().process_frame
				if not is_inside_tree():
					return
		for b in ROWS + 2:
			for a in COLS:
				var i := first + b * wide + a
				if side == 0:
					idx.append_array([i, i + wide, i + 1, i + 1, i + wide, i + wide + 1])
				else:
					idx.append_array([i, i + 1, i + wide, i + 1, i + wide + 1, i + wide])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = shut
	arr[Mesh.ARRAY_NORMAL] = _normals(shut, idx)
	arr[Mesh.ARRAY_COLOR] = tone
	arr[Mesh.ARRAY_INDEX] = idx
	await get_tree().process_frame
	var drawn_back := []
	drawn_back.resize(Mesh.ARRAY_MAX)
	drawn_back[Mesh.ARRAY_VERTEX] = open_
	drawn_back[Mesh.ARRAY_NORMAL] = _normals(open_, idx)
	drawn_back.resize(3)
	await get_tree().process_frame
	if not is_inside_tree():
		return
	var mesh := ArrayMesh.new()
	mesh.add_blend_shape("open")
	mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [drawn_back])
	_lids = MeshInstance3D.new()
	_lids.name = "Lids"
	_lids.mesh = mesh
	_lids.material_override = TheWall.rock_material(Color(0.60, 0.585, 0.58))
	_lids.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_lids)
	var ball := SphereMesh.new()
	ball.radius = BALL
	ball.height = BALL * 2.0
	ball.radial_segments = 64
	ball.rings = 32
	_ball = MeshInstance3D.new()
	_ball.name = "Ball"
	_ball.mesh = ball
	_look = ShaderMaterial.new()
	_look.shader = EYE
	_look.set_shader_parameter("amber", colour)
	_look.set_shader_parameter("half_size", HALF)
	_look.set_shader_parameter("ball", BALL)
	_ball.material_override = _look
	_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ball.transform = frame * Transform3D(Basis.IDENTITY, Vector3(0, 0, FRONT - BALL))
	add_child(_ball)
	_light = OmniLight3D.new()                 # on the rock round it, nowhere near the town
	_light.light_color = colour
	_light.light_energy = 0.0
	_light.light_specular = 0.0               # or it lies as an ember in the wet pupil
	_light.omni_range = 105.0
	_light.position = frame * Vector3(0, -6, FRONT + 34.0)
	add_child(_light)
	built = true


## The eye sits as far out as it must for no crag to stand in front of the ball.
func _set_frame() -> void:
	var s := wall.shape
	var spot := wall.great_eye_place()
	var mid := s.point(spot.x, spot.y)
	var out := Vector3(0, 0, 1).lerp((wall.global_transform.affine_inverse() * TOWN - mid).normalized(), 0.55).normalized()
	var along := Vector3.UP.cross(out).normalized()
	frame.basis = Basis(along, out.cross(along), out)
	var top := -INF
	for i in range(-6, 7):
		for k in range(-5, 6):
			var p := s.point(spot.x + i * 9.0, spot.y + k * 8.0)
			top = maxf(top, (p - mid).dot(out))
	frame.origin = mid + out * (top - 2.0)


func _mid(x: float) -> float:
	return -4.0 + x * 0.07 - 5.0 * (1.0 - pow(x / HALF.x, 2.0)) * float(absf(x) < HALF.x)


## The Wall itself, where the lids run out into it: a little under its face.
func _outside(u: float, upper: bool) -> Vector3:
	var side := 1.0 if upper else -1.0
	var x := u * OUTER.x
	var y := side * OUTER.y * sqrt(maxf(1.0 - u * u, 0.0))
	var c := frame * Vector3(x, y, 0)
	return wall.shape.point(c.x, clampf(c.y, 20.0, 1100.0)) - Vector3(0, 0, 12.0)


## One point of a lid: `u` across, `b` rows from its edge (below 0: the edge's own thickness).
func _at(u: float, b: int, upper: bool, o: float, w: Vector3) -> Vector3:
	var side := 1.0 if upper else -1.0
	var t := pow(maxf(float(b), 0.0) / ROWS, 1.35)
	var x0 := u * HALF.x
	var bow := pow(maxf(1.0 - u * u, 0.0), 0.62)
	var lift := HALF.y * (1.12 if upper else 0.95)
	var from := Vector2(x0, _mid(x0) * (1.0 - o * 0.5) + side * lift * bow * o)
	var to := Vector2(u * OUTER.x, side * OUTER.y * sqrt(maxf(1.0 - u * u, 0.0)))
	var p := from.lerp(to, t)
	var deep := (p - from).length()                 # metres back from the edge
	var ball := sqrt(maxf(BALL * BALL - p.length_squared(), 0.0)) + FRONT - BALL
	var e := Vector2(p.x / OUTER.x, p.y / OUTER.y).length()
	var z := maxf(38.0 * (1.0 - smoothstep(0.05, 1.0, e)), ball + 4.0)
	# Folds that lie along the lid, a heavy brow over the upper one, and the crags of the Wall coming in.
	var fold := smoothstep(0.0, 0.25, bow)
	z -= (3.6 + 1.8 * o) * exp(-pow((deep - 9.0) / 2.6, 2.0)) * fold
	z -= 2.4 * exp(-pow((deep - 19.0) / 2.4, 2.0)) * fold
	z += (11.0 if upper else 5.0) * exp(-pow((deep - 33.0) / 10.0, 2.0)) * fold
	var home := from * Vector2(1, 0) + (to - from * Vector2(1, 0)) * t        # it is the same stone, open or shut
	z += (_noise.get_noise_2d(home.x * 0.036, home.y * 0.010) + 0.35) * lerpf(2.5, 24.0, smoothstep(4.0, 38.0, deep))
	z += _noise.get_noise_2d(home.x * 0.11 + 40.0, home.y * 0.035) * lerpf(1.2, 7.0, smoothstep(2.0, 20.0, deep))
	if b < 0:
		z = lerpf(z, ball - 3.0, -b * 0.5)
		p.y -= side * 1.2 * -b * (0.3 + 0.7 * bow)
	return (frame * Vector3(p.x, p.y, z)).lerp(w, smoothstep(0.55, 1.0, t))


static func _normals(v: PackedVector3Array, idx: PackedInt32Array) -> PackedVector3Array:
	var n := PackedVector3Array()
	n.resize(v.size())
	for i in range(0, idx.size(), 3):
		var a := idx[i]
		var b := idx[i + 1]
		var c := idx[i + 2]
		var f := (v[c] - v[a]).cross(v[b] - v[a])
		n[a] += f
		n[b] += f
		n[c] += f
	for i in n.size():
		n[i] = n[i].normalized() if n[i].length_squared() > 0.0 else Vector3(0, 0, 1)
	return n


# --- how it moves -------------------------------------------------------------------------

## The stone heaves out of the face, then parts. About 3.6 s.
func open(at_once: bool) -> void:
	if _lids == null:
		return
	visible = true
	set_process(true)
	if at_once:
		_part(1.0)
		return
	_part(0.0)
	var into := -frame.basis.z * 78.0
	_lids.position = into
	_ball.visible = false
	_dust()
	var tw := create_tween()
	tw.tween_property(_lids, "position", Vector3.ZERO, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_callback(func() -> void: _ball.visible = true)
	tw.tween_method(_part, 0.0, 0.16, 0.6).set_trans(Tween.TRANS_SINE)
	tw.tween_method(_part, 0.16, 1.0, 1.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)


func _part(k: float) -> void:
	how_open = k
	_lids.set("blend_shapes/open", k)
	_look.set_shader_parameter("how_open", k)
	_light.light_energy = 5.0 * k


func _process(delta: float) -> void:
	# It takes its time to find you.
	var goal := Vector3(0, 0, 1)
	var cam := get_viewport().get_camera_3d()
	if cam:
		goal = (_ball.global_transform.affine_inverse() * cam.global_position).normalized()
		goal = Vector3(clampf(goal.x, -0.42, 0.42), clampf(goal.y, -0.05, 0.16), 1.0).normalized()
	_gaze = _gaze.lerp(goal, 1.0 - exp(-0.7 * delta)).normalized()
	_look.set_shader_parameter("gaze", _gaze)
	_next -= delta
	if _next <= 0.0:
		_next = randf_range(7.0, 19.0)
		_blink = create_tween()
		_blink.tween_method(_part, 1.0, 0.0, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_blink.tween_interval(randf_range(0.15, 0.5))
		_blink.tween_method(_part, 0.0, 1.0, 1.5).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Dust out of the seam, and stones that take their time to fall that far.
func _dust() -> void:
	var puff := QuadMesh.new()
	puff.size = Vector2.ONE
	var m := ShaderMaterial.new()
	m.shader = TheWall.SH_PUFF
	m.set_shader_parameter("tint", Color(0.21, 0.20, 0.21, 0.8))
	puff.material = m
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.12, 0.5, 1.0])
	fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0.4), Color(1, 1, 1, 0)])
	_burst("Dust", puff, 60, 7.0, Vector2(18.0, 40.0), Vector3(0, -3.5, 0), 6.0, fade)
	var stone := SphereMesh.new()
	stone.radius = 0.5
	stone.height = 0.8
	stone.radial_segments = 6
	stone.rings = 3
	stone.material = _lids.material_override
	_burst("Stones", stone, 70, 6.5, Vector2(1.6, 5.0), Vector3(0, -22.0, 0), 16.0, null)


func _burst(what: String, mesh: Mesh, amount: int, life: float, size: Vector2, fall: Vector3, speed: float, fade: Gradient) -> void:
	var p := GPUParticles3D.new()
	p.name = what
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.45
	p.transform = frame * Transform3D(Basis.IDENTITY, Vector3(0, 0, FRONT + 6.0))
	p.visibility_aabb = AABB(Vector3(-160, -520, -160), Vector3(320, 640, 460))
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(78, 34, 6)
	pm.direction = Vector3(0, 0.1, 1)
	pm.spread = 50.0
	pm.initial_velocity_min = speed * 0.3
	pm.initial_velocity_max = speed
	pm.gravity = fall
	pm.scale_min = size.x
	pm.scale_max = size.y
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	if fade:
		var g := GradientTexture1D.new()
		g.gradient = fade
		pm.color_ramp = g
	p.process_material = pm
	p.draw_pass_1 = mesh
	add_child(p)
	p.finished.connect(p.queue_free)
	p.emitting = true
