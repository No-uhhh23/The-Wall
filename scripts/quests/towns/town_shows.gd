extends Node3D
## What the town stories show: a blink, ripples, the Hark standing up out of
## the mere, eyes outside the light, sharks in a sea with no water, and the
## large moments at the end of each story (act). Nothing here decides anything.

const Creature := preload("res://scripts/quests/towns/town_creature.gd")
const Sounds := preload("res://scripts/quests/towns/town_sounds.gd")
const DARK := "candlewake"
const HARK_GLOW := Color(0.45, 1.0, 0.72)
const TIDE := Color(0.35, 0.75, 1.0)

var side: Node3D             # town_beyond.gd
var _eyes: Array = []        # [Node3D, where it blinks]
var _figure: Node3D          # somebody copying how you stand
var _glows := {}             # node -> its bright material
var _stage: Array = []       # what an act leaves standing until rest()
var _chest: StashMenu


func blink(f: Callable) -> void:
	await side.meter.blink(f)


func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


# --------------------------------------------------------------------- water

## A ring that runs out over the water, or over whatever is there.
func ripple(at: Vector3, strength := 1.0) -> void:
	for i in 3:
		var m := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.94
		t.outer_radius = 1.0
		t.rings = 48
		t.ring_segments = 4
		m.mesh = t
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mat := _light(Color(0.75, 1.0, 0.88), 0.5)
		m.material_override = mat
		add_child(m)
		m.global_position = at + Vector3(0, 0.12, 0)
		m.scale = Vector3(0.1, 0.05, 0.1)
		var r := 9.0 + 7.0 * strength
		var tw := m.create_tween()
		tw.tween_interval(i * 0.5)
		tw.tween_property(m, "scale", Vector3(r, 0.05, r), 3.2).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 3.2)
		tw.tween_callback(m.queue_free)


## Light that adds itself to what is behind it.
func _light(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c, a)
	return m


func _hark(at: Vector3, toward: Vector3, deep: float) -> Node3D:
	var h := Creature.create("hark", HARK_GLOW)
	add_child(h)
	h.global_position = at - Vector3(0, deep, 0)
	var to := toward - at
	h.rotation.y = atan2(-to.x, -to.z)
	var l := OmniLight3D.new()
	l.light_color = HARK_GLOW
	l.light_energy = 1.6
	l.omni_range = 16.0
	l.position = Vector3(0, 7.0, -4.0)
	h.add_child(l)
	_breathe(h)
	return h


## It is never quite still: the neck sways, the head looks about it slowly.
func _breathe(h: Node3D) -> void:
	var t := randf() * 5.0
	while is_instance_valid(h) and h.is_inside_tree():
		t += get_process_delta_time()
		var bow: float = h.get_meta("bow", 0.0)
		h.bend("neck1", Vector3(-0.05 * sin(t * 0.6) - bow * 0.55, 0.07 * sin(t * 0.37), 0))
		h.bend("neck2", Vector3(0.05 * sin(t * 0.6 - 0.7) - bow * 0.45, 0.08 * sin(t * 0.37 - 0.6), 0))
		h.bend("head", Vector3(0.06 * sin(t * 0.5) + bow * 0.55, 0.12 * sin(t * 0.31), 0.10 * sin(t * 0.43)))
		h.bend("jaw", Vector3(float(h.get_meta("sing", 0.0)) * 0.28, 0, 0))
		await get_tree().process_frame


func _rise(h: Node3D, up: float, secs: float) -> void:
	var tw := h.create_tween()
	tw.tween_property(h, "global_position:y", h.global_position.y + up, secs).set_trans(Tween.TRANS_SINE)
	await tw.finished


func _bow(h: Node3D, to: float, secs: float) -> void:
	var tw := h.create_tween()
	tw.tween_method(func(v: float) -> void: h.set_meta("bow", v), float(h.get_meta("bow", 0.0)), to, secs).set_trans(Tween.TRANS_SINE)
	await tw.finished


func _sing(h: Node3D, notes: Array) -> void:
	for n: int in notes:
		h.set_meta("sing", 1.0)
		var secs := Sounds.play("hark", n, h, 2.0)
		ripple(Vector3(h.global_position.x, side.q.player.global_position.y - 0.4, h.global_position.z), 1.5)
		await wait(secs * 0.7)
		h.set_meta("sing", 0.0)
		await wait(secs * 0.5)


## You were loud. It comes to see who called.
func rear_up(at: Vector3) -> void:
	ripple(at, 2.0)
	var p: Vector3 = side.q.player.global_position
	var h := _hark(at, p, 11.0)
	Sounds.play("hark", 0, h, 4.0)
	await _rise(h, 9.5, 1.1)
	await _bow(h, 0.8, 0.5)
	await wait(0.6)
	await _rise(h, -12.0, 1.2)
	h.queue_free()


# --------------------------------------------------------------------- the dark

## Pairs of eyes round you where the light ends, more of them the longer you
## are out of it. They do not come any closer. They don't have to.
func eyes(amount: float, _lights: Array) -> void:
	if amount <= 0.02:
		for e in _eyes:
			e[0].visible = false
		if _figure:
			_figure.visible = false
		return
	while _eyes.size() < 9:
		_eyes.append([_pair(), randf() * 5.0])
	var p: Vector3 = side.q.player.global_position
	var now := Time.get_ticks_msec() * 0.001
	for i in _eyes.size():
		var n: Node3D = _eyes[i][0]
		var on := amount * 11.0 > i + 1.0
		if on and not n.visible:
			var a := randf() * TAU
			n.global_position = side.q.ground(p + Vector3(cos(a), 0, sin(a)) * randf_range(8.5, 13.0)) + Vector3(0, randf_range(1.0, 2.1), 0)
		n.visible = on and fmod(now + _eyes[i][1], 4.2) > 0.16
		if on:
			var to := p + Vector3(0, 1.4, 0) - n.global_position
			if to.length() < 6.0:
				n.visible = false
			n.rotation = Vector3(0, atan2(-to.x, -to.z), 0)
	if amount > 0.45:
		if _figure == null:
			_figure = Creature.create("copier", Color(0.8, 0.85, 1.0))
			add_child(_figure)
			_figure.visible = false
		if not _figure.visible:
			var back: Vector3 = side.q.player.global_basis.z
			_figure.global_position = side.q.ground(p + Vector3(back.x, 0, back.z).normalized() * 11.0)
			_figure.visible = true
		_copy.call_deferred(side.q.player.global_rotation.y)
	elif _figure:
		_figure.visible = false


## Half a second late.
func _copy(yaw: float) -> void:
	await wait(0.5)
	if _figure:
		_figure.global_rotation.y = yaw


func _pair() -> Node3D:
	var n := Node3D.new()
	var s := SphereMesh.new()
	s.radius = 0.042
	s.height = 0.06
	s.radial_segments = 10
	s.rings = 5
	for x: float in [-0.075, 0.075]:
		var m := MeshInstance3D.new()
		m.mesh = s
		m.position = Vector3(x, 0, 0)
		m.rotation.z = -x * 3.0
		m.scale = Vector3(1.25, 0.75, 1.0)
		m.material_override = ArtStyle.glow(Color(1.0, 0.92, 0.7), 2.2)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(m)
	n.visible = false
	add_child(n)
	return n


# ---------------------------------------------------------------------- the tide

func sharks(at: Vector3, n: int, spread: float) -> Array:
	var out: Array = []
	for i in n:
		var s := Creature.create("tideshark", TIDE)
		add_child(s)
		s.circle(at, spread * (0.45 + 0.22 * i), 4.0 + 1.6 * i, i)
		out.append(s)
	return out


## Specks that drift where there ought to be water.
func motes(at: Vector3, r: float, top: float) -> Node3D:
	var p := GPUParticles3D.new()
	p.name = "Motes"
	p.amount = 260
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.visibility_aabb = AABB(Vector3(-r, -1, -r), Vector3(r * 2, top + 3, r * 2))
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(r, top * 0.5, r)
	m.gravity = Vector3(0.12, 0.05, 0.04)
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.6
	m.turbulence_noise_scale = 5.0
	m.scale_min = 0.5
	m.scale_max = 1.6
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0))
	fade.add_point(Vector2(0.3, 1))
	fade.add_point(Vector2(0.7, 1))
	fade.add_point(Vector2(1, 0))
	var tex := CurveTexture.new()
	tex.curve = fade
	m.scale_curve = tex
	p.process_material = m
	var s := SphereMesh.new()
	s.radius = 0.035
	s.height = 0.07
	s.radial_segments = 6
	s.rings = 3
	s.material = ArtStyle.glow(TIDE, 2.0)
	p.draw_pass_1 = s
	add_child(p)
	p.global_position = at + Vector3(0, top * 0.5, 0)
	return p


## The skin of the tide: a sheet of light with a slow swell in it.
func _sheet(at: Vector3, r: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var pl := PlaneMesh.new()
	pl.size = Vector2(r * 2, r * 2)
	pl.subdivide_width = 60
	pl.subdivide_depth = 60
	m.mesh = pl
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, blend_add, depth_draw_never;
uniform vec4 tint : source_color = vec4(0.25, 0.6, 1.0, 1.0);
uniform float amount = 1.0;
uniform float radius = 40.0;
uniform float ebb = 0.0;
varying vec3 w;
void vertex() {
	w = VERTEX;
	VERTEX.y += (sin(w.x * 0.35 + TIME * 0.9) + sin(w.z * 0.27 - TIME * 0.7) + sin((w.x + w.z) * 0.6 + TIME * 1.3) * 0.4) * 0.12;
}
void fragment() {
	float d = length(w.xz) / radius;
	float line = pow(abs(sin(w.x * 0.9 + sin(w.z * 0.7 + TIME * 0.8) * 1.6 + TIME * 0.5)), 18.0) + pow(abs(sin(w.z * 0.8 + sin(w.x * 0.6 - TIME * 0.6) * 1.8)), 18.0);
	float edge = smoothstep(1.0, 0.72, d) * smoothstep(ebb - 0.12, ebb + 0.02, d);
	ALBEDO = tint.rgb;
	ALPHA = (0.16 + 0.35 * line) * edge * amount;
}"
	mat.set_shader_parameter("radius", r)
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	m.global_position = at
	return m


# ------------------------------------------------------------- reeds and bell pulls

func tint(n: Node3D, c: Color) -> void:
	for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count() if m.mesh is ArrayMesh else 0:
			if m.mesh.surface_get_name(i) == "glow":
				var g := ArtStyle.glow(c, 0.9)
				m.set_surface_override_material(i, g)
				_glows[n] = [g, c]


func flare(n: Node3D) -> void:
	if not _glows.has(n) or not is_instance_valid(n):
		return
	var c: Color = _glows[n][1]
	var l := OmniLight3D.new()
	l.light_color = c
	l.omni_range = 5.0
	l.light_energy = 3.0
	l.position = Vector3(0, 1.1, 0)
	n.add_child(l)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3(1.05, 1.12, 1.05), 0.08)
	tw.tween_property(n, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(l, "light_energy", 0.0, 0.6)
	tw.tween_callback(l.queue_free)


# ------------------------------------------------------------------ the large moments

func _keep(n: Node) -> Node:
	_stage.append(n)
	return n


## What an act put up goes away again.
func rest() -> void:
	await wait(1.0)
	for n in _stage:
		if is_instance_valid(n):
			n.queue_free()
	_stage.clear()


func act(what: String, l: Dictionary) -> void:
	if has_method("_" + what):
		await call("_" + what, l)


func _pool() -> Vector3:
	var t := BeyondTowns.spot("stillreed", "bell_pool")
	return t.origin - t.basis.z * 11.0


func _hark_near(_l: Dictionary) -> void:
	ripple(_pool(), 2.5)
	var h := _hark(_pool(), side.q.player.global_position, 13.0)
	await _rise(h, 3.6, 3.0)
	await wait(1.0)
	await _rise(h, -4.0, 2.5)
	h.queue_free()


func _hark_answers(_l: Dictionary) -> void:
	ripple(_pool(), 3.0)
	var h := _hark(_pool(), side.q.player.global_position, 13.0)
	await _rise(h, 12.0, 4.0)
	await _sing(h, [0, 2, 1])
	await _bow(h, 0.5, 1.5)
	await wait(1.0)
	await _rise(h, -12.0, 4.0)
	h.queue_free()


func _hark_leaves(_l: Dictionary) -> void:
	ripple(_pool(), 2.0)
	var h := _hark(_pool(), side.q.player.global_position, 13.0)
	await _rise(h, 11.0, 4.5)
	await _bow(h, 1.0, 2.0)
	await wait(1.2)
	await _bow(h, 0.2, 1.5)
	await _sing(h, [0, 2, 1])
	await _rise(h, -12.0, 5.0)
	ripple(_pool(), 1.0)
	h.queue_free()


func _hark_looks(_l: Dictionary) -> void:
	var h := _hark(_pool(), side.q.player.global_position, 13.0)
	await _rise(h, 10.0, 4.5)
	await _bow(h, 1.0, 2.5)
	await wait(3.0)
	await _bow(h, 0.3, 1.5)
	await _rise(h, -12.0, 5.0)
	h.queue_free()


## The flame on the Long Candle, as tall as it has never been.
func _flame(c: Color, tall: float) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	n.global_position = BeyondTowns.spot("candlewake", "lookout").origin + Vector3(0, 3.0, 0)
	var mesh: ArrayMesh = load(Creature.DIR + "great_flame.res")
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = mesh
		m.material_override = _light(c.lerp(Color.WHITE, 0.15 * i), 0.42)
		m.scale = Vector3(1.0 - i * 0.26, tall * (1.0 - i * 0.2), 1.0 - i * 0.26)
		m.rotation.y = i * 1.9
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(m)
		var tw := m.create_tween().set_loops()
		tw.tween_property(m, "rotation:y", TAU, 5.0 + i).as_relative()
	var l := OmniLight3D.new()
	l.light_color = c
	l.light_energy = 6.0
	l.omni_range = 110.0
	l.omni_attenuation = 0.7
	l.position.y = 3.0
	n.add_child(l)
	return n


func _grow(n: Node3D, secs: float) -> void:
	n.scale = Vector3(0.6, 0.05, 0.6)
	var tw := n.create_tween()
	tw.tween_property(n, "scale", Vector3.ONE, secs).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tw.finished


func _candle_bright(_l: Dictionary) -> void:
	var f: Node3D = _keep(_flame(Color(1.0, 0.97, 0.88), 9.0))
	await _grow(f, 3.0)
	await wait(2.0)


func _candle_lit(l: Dictionary) -> void:
	var osk := BeyondTowns.person(DARK, "osk")
	if osk:
		await blink(func() -> void: osk.visible = false)
	var f: Node3D = _keep(_flame(Color(1.0, 0.72, 0.32), 7.0))
	await _grow(f, 2.4)
	await wait(2.0)


func _candle_out(_l: Dictionary) -> void:
	var f := _flame(Color(1.0, 0.72, 0.32), 1.6)
	var tw := f.create_tween()
	tw.tween_property(f, "scale", Vector3(0.7, 0.02, 0.7), 2.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tw.finished
	f.queue_free()
	var steps := create_tween()
	steps.tween_method(func(v: float) -> void:
		side.meter.dark(v)
		eyes(v, []), 0.0, 0.62, 1.6)
	await steps.finished
	await wait(1.6)
	eyes(0.0, [])
	side.meter.dark(0.0)


func _tide(from: float, to: float, ebb: float, secs: float) -> Node3D:
	var t := BeyondTowns.spot("nevertide", "tide_edge")
	var s := _sheet(t.origin + Vector3(0, from, 0), 70.0)
	var mat: ShaderMaterial = s.material_override
	var tw := s.create_tween().set_parallel()
	tw.tween_property(s, "global_position:y", t.origin.y + to, secs).set_trans(Tween.TRANS_SINE)
	tw.tween_method(func(v: float) -> void: mat.set_shader_parameter("ebb", v), 0.0, ebb, secs)
	await tw.finished
	return s


func _tide_stays(l: Dictionary) -> void:
	_keep(motes(l.at, 34.0, 8.0))
	for f in sharks(l.at - l.face.z * 20.0, 2, 30.0):
		_keep(f)
		f.set_process(true)
		_drift_by(f)
	_keep(await _tide(-0.3, 0.55, 0.0, 5.0))
	await wait(1.5)


func _tide_leaves(l: Dictionary) -> void:
	var m := motes(l.at, 34.0, 8.0)
	_keep(m)
	var s: Node3D = await _tide(1.6, 0.1, 1.15, 7.0)
	m.emitting = false
	s.queue_free()
	await wait(1.0)


func _drift_by(f: Node3D) -> void:
	while is_instance_valid(f) and f.is_inside_tree():
		f._swim_to(get_process_delta_time())
		await get_tree().process_frame


func _lighthouse(l: Dictionary) -> void:
	var n := Node3D.new()
	add_child(n)
	_keep(n)
	n.global_position = BeyondTowns.spot("nevertide", "lookout").origin + Vector3(0, 2.2, 0)
	var c := CylinderMesh.new()
	c.top_radius = 7.0
	c.bottom_radius = 0.5
	c.height = 120.0
	c.radial_segments = 24
	c.rings = 1
	c.cap_top = false
	c.cap_bottom = false
	var beam := MeshInstance3D.new()
	beam.mesh = c
	beam.material_override = _light(Color(1.0, 0.93, 0.7), 0.0)
	beam.rotation.x = -PI / 2
	beam.position.z = -60.0
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(beam)
	var lamp := OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.9, 0.65)
	lamp.omni_range = 40.0
	lamp.light_energy = 0.0
	n.add_child(lamp)
	var tw := n.create_tween()
	tw.tween_property(beam.material_override, "albedo_color:a", 0.22, 1.5)
	tw.parallel().tween_property(lamp, "light_energy", 5.0, 1.5)
	n.create_tween().set_loops().tween_property(n, "rotation:y", TAU, 9.0).as_relative()
	await wait(2.0)
	_keep(motes(l.at, 34.0, 8.0))
	_keep(await _tide(-0.3, 0.9, 0.0, 4.0))
	await wait(1.0)


# ------------------------------------------------------------------- the chest

## The chest in your house in Candlewake.
func chest(_player: Node3D) -> StashMenu:
	if _chest == null:
		_chest = StashMenu.new()
		add_child(_chest)
	return _chest
