extends Node3D
## Brewing a potion by hand at Lily's own station. The view glides from Lily to
## the bench and the real things on it are what you use:
##   grind   move the pestle round the mortar at an even pace
##   add     drop each ingredient in as the ring of light closes on the brew
##   simmer  hold to squeeze the bellows and keep the fire in the gold
##   stir    (harder recipes) keep the spoon on the light as it circles
##   pour    hold to pour, let go at the line on the bottle
## Then the bottle is corked and the book notes how it came out.
##   var score: float = await station.brew("mending_draught", 1)   # -1 = left
## Mouse, or a gamepad: left stick for the pestle and spoon, A for the rest.
## The gauges and words are drawn by brew_hud.gd. autoplay plays well, for tests.

signal finished(score: float)
signal step_began(step: String)

const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const Brewing := preload("res://scripts/alchemy/brewing.gd")
const Bottles := preload("res://scripts/alchemy/bottles.gd")
const Ingredients := preload("res://scripts/alchemy/ingredients.gd")
const Sfx := preload("res://scripts/alchemy/alchemy_sfx.gd")
const Hud := preload("res://scripts/alchemy/brew_hud.gd")

const TURNS := 7.0          # times round the mortar
const PACE := 1.3           # turns a second is just right
const PACE_TOP := 2.6       # what the dial shows
const RING_TIME := 1.3
const SIMMER_TIME := 8.0
const STIR_TIME := 8.5
const FILL_LINE := 0.82
const REST := 0.75          # a breath between steps, while the view moves
const HUSH_ORDER := 40.0    # the dusk behind the bottle is drawn after all the glass in the room, the bottle after that

var home: Node3D
var player: Node3D
var hud: Control
var cam: Camera3D
var busy := false
var autoplay := false
var step := ""
var steps: Array = []
var scores: Array[float] = []
var recipe := ""
var batch := 1
var result := {}             # Brewing.finish()'s answer, once the bottle is corked

# what the HUD reads
var needle := 0.0            # 0..1 on the dial
var zone := 0.5
var zone_half := 0.1
var progress := 0.0
var ring := -0.35
var added := 0
var things: Array = []
var fill := 0.0
var judge := ""
var judge_t := 0.0
var asking := false          # "leave the brew?"
var done_t := 0.0
var in_gold := false

var _r: Dictionary = {}
var _steady := 1.0
var _t := 0.0
var _clock := 0.0
var _rest := 0.0
var _good := 0.0
var _seen := 0.0
var _speed := 0.0
var _turned := 0.0
var _last_a := NAN
var _tip := Vector2(0.4, 0.0)      # where the pestle or the spoon is, -1..1 across the bowl
var _heat := 0.0
var _heat_v := 0.0
var _heat_was := false
var _mote := 0.0
var _mote_dir := 1.0
var _mote_t := 0.0
var _poured := false
var _need_fresh := false           # the button must be let go before it counts again
var _down := false
var _tap := false
var _sound_t := 0.0
var _flying: Array = []            # [node, from, t, id, landed]
var _props: Node3D
var _bits: MultiMeshInstance3D
var _bit_seed: Array = []
var _paste: MeshInstance3D
var _bottle: Node3D
var _hush: MeshInstance3D         # dims the shelf behind the bottle being filled
var _extra: Array = []
var _ladle: Node3D
var _stream: MeshInstance3D
var _light_mote: MeshInstance3D
var _sparks: CPUParticles3D
var _splash: CPUParticles3D
var _view_from := Transform3D()
var _view_t := 1.0
var _view_len := 0.8
var _view := Transform3D()
var _fov := 50.0
var _was_cam: Camera3D
var _rest_xf := {}
var _beds := {}                    # boil, fire, pour -> AudioStreamPlayer
var _mouse_was := Input.MOUSE_MODE_CAPTURED
var _next_after_rest := false


func setup(p_home: Node3D, hud_parent: Node) -> void:
	home = p_home
	name = "BrewStation"
	home.add_child(self)
	top_level = true
	global_transform = Transform3D(home.global_basis.orthonormalized(), Vector3.ZERO)
	hud = Hud.new()
	hud.station = self
	hud_parent.add_child(hud)
	set_process(false)
	set_process_input(false)


## Runs one brew. Returns the score 0..1, or -1 if she walked away from it.
func brew(id: String, count := 1) -> float:
	if busy:
		return -1.0
	busy = true
	recipe = id
	batch = count
	_r = Items.RECIPES[id]
	things = _r.need.keys()
	steps = ["grind", "add", "simmer", "stir", "pour"] if _r.get("stir", false) else ["grind", "add", "simmer", "pour"]
	_steady = Brewing.steadiness(id)
	scores.clear()
	result = {}
	added = 0
	fill = 0.0
	judge = ""
	asking = false
	_make_props()
	_enter()
	home.brew_look(_water(), 0.18, 0.12)
	_begin("grind")
	set_process(true)
	set_process_input(true)
	var score: float = await finished
	return score


func total() -> float:
	var s := 0.0
	for v in scores:
		s += v
	return s / maxi(1, scores.size())


# --------------------------------------------------------------- coming and going

func _enter() -> void:
	_mouse_was = Input.mouse_mode
	_was_cam = get_viewport().get_camera_3d()
	cam = Camera3D.new()
	cam.near = 0.03
	cam.far = 400.0
	add_child(cam)
	if _was_cam:
		cam.global_transform = _was_cam.global_transform
		cam.fov = _was_cam.fov
		cam.environment = _was_cam.environment
		cam.attributes = _was_cam.attributes
	cam.make_current()
	for t: String in ["Pestle", "Spoon", "Bellows"]:
		var n: Node3D = home.tools.get_node(t)
		_rest_xf[n] = n.transform
	var top: Node3D = home.tools.get_node("Bellows").get_node("BellowsTop")
	_rest_xf[top] = top.transform
	for b in ["boil", "fire", "pour"]:
		_beds[b] = Sfx.bed(_props, b)
	hud.visible = true
	hud.modulate.a = 0.0
	create_tween().tween_property(hud, "modulate:a", 1.0, 0.5).set_delay(0.35)


func _leave(score: float) -> void:
	set_process_input(false)
	step = ""
	create_tween().tween_property(hud, "modulate:a", 0.0, 0.25)
	for n: Node3D in _rest_xf:
		if is_instance_valid(n):
			create_tween().tween_property(n, "transform", _rest_xf[n], 0.5).set_trans(Tween.TRANS_SINE)
	home.brew_look(_water() if score < 0.0 else (_r.color as Color).lerp(_water(), 0.45), 0.12, 0.15)
	_show_player(true)
	if is_instance_valid(_was_cam):
		var from := cam.global_transform
		var f0 := cam.fov
		_view_t = 1.0
		var tw := create_tween()
		tw.tween_method(func(k: float) -> void:
			if is_instance_valid(_was_cam):
				cam.global_transform = from.interpolate_with(_was_cam.global_transform, k)
				cam.fov = lerpf(f0, _was_cam.fov, k), 0.0, 1.0, 0.6).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tw.finished
		if is_instance_valid(_was_cam):
			_was_cam.make_current()
	set_process(false)
	hud.visible = false
	cam.queue_free()
	_props.queue_free()
	_beds.clear()
	_rest_xf.clear()
	Input.mouse_mode = _mouse_was
	busy = false
	finished.emit(score)


## Lily's own body would stand in the way of her hands.
func _show_player(on: bool) -> void:
	if is_instance_valid(player) and player.get("look") is Node3D:
		player.look.visible = on


func leave_early() -> void:
	if step != "" and step != "done":
		asking = false
		_leave(-1.0)


func _exit_tree() -> void:
	if busy:
		_show_player(true)


## [eye, target] in the station's own directions, for each step.
func _view_for(s: String) -> Array:
	match s:
		"grind":
			return [home.mortar_spot + global_basis * Vector3(0.50, 0.52, 0.07), home.mortar_spot + global_basis * Vector3(0.0, 0.03, 0.0), 40.0]
		"add":
			var tray: Vector3 = home.tray_spots[mini(1, home.tray_spots.size() - 1)]
			var mid: Vector3 = home.cauldron.lerp(tray, 0.42)
			return [mid + global_basis * Vector3(1.18, 0.98, 0.0), mid + global_basis * Vector3(0.03, -0.04, 0.0), 50.0]
		"simmer":
			return [home.cauldron + global_basis * Vector3(1.42, 0.62, 0.12), home.cauldron + global_basis * Vector3(0.0, -0.22, 0.06), 50.0]
		"stir":
			return [home.cauldron + global_basis * Vector3(0.74, 0.98, 0.0), home.cauldron + global_basis * Vector3(0.05, 0.0, 0.0), 50.0]
	var b: Vector3 = home.bottling_spot
	if s == "done":
		return [b + global_basis * Vector3(0.60, 0.20, 0.06), b + global_basis * Vector3(0.0, 0.135, 0.0), 40.0]
	return [b + global_basis * Vector3(0.66, 0.24, 0.05), b + global_basis * Vector3(0.0, 0.135, 0.0), 42.0]


func _look_at_step(s: String, time: float) -> void:
	var v := _view_for(s)
	_view_from = cam.global_transform
	_view = Transform3D(Basis.looking_at((v[1] as Vector3) - (v[0] as Vector3)), v[0])
	_fov = v[2]
	_view_t = 0.0
	_view_len = time


# ------------------------------------------------------------------- the things

func _water() -> Color:
	return Color(0.42, 0.56, 0.54)


func _make_props() -> void:
	_props = Node3D.new()
	_props.name = "Props"
	add_child(_props)
	_flying.clear()
	_extra.clear()
	# leaves in the mortar, and the paste they become
	const BITS := 46
	_bits = Ingredients.bits(things, BITS)
	_props.add_child(_bits)
	_bits.global_position = home.mortar_spot
	_bit_seed.clear()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	for i in BITS:
		_bit_seed.append([rng.randf() * TAU, sqrt(rng.randf()), rng.randf(), rng.randf_range(0.3, 1.0), rng.randf() * TAU])
	_paste = MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = home.mortar_radius * 0.8
	disc.bottom_radius = home.mortar_radius * 0.45
	disc.height = 0.02
	disc.radial_segments = 30
	disc.rings = 1
	_paste.mesh = disc
	_paste.material_override = ArtStyle.toon(_mix_color(), {"paint_scale": 70.0, "paint_strength": 0.35, "specular_strength": 0.35, "specular_glossiness": 24.0})
	_paste.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_props.add_child(_paste)
	# ingredients on the board
	for i in things.size():
		var h := Ingredients.handful(things[i], int(_r.need[things[i]]) * mini(batch, 2))
		_props.add_child(h)
		h.global_position = tray(i)
		h.global_rotation.y = home.global_rotation.y
		h.set_meta("thing", things[i])
	# the bottle and the ladle over it
	_bottle = Bottles.make(recipe, 1, 0.0, false)
	_props.add_child(_bottle)
	_bottle.global_position = home.bottling_spot
	_bottle.global_rotation.y = home.global_rotation.y + PI * 0.5
	for k in batch - 1:
		var b := Bottles.make(recipe, 1, 0.0, false)
		_props.add_child(b)
		b.global_position = home.bottling_spot + global_basis * Vector3(-0.07, 0, 0.17 * (1 if k == 0 else -1))
		b.global_rotation.y = _bottle.global_rotation.y
		_extra.append(b)
	_hush = _make_hush()
	_props.add_child(_hush)
	_hush.global_position = home.bottling_spot + global_basis * Vector3(-0.10, Bottles.height(_r.bottle) * 0.5, 0)
	_hush.global_rotation.y = _bottle.global_rotation.y
	for b: Node3D in [_bottle] + _extra:
		(b.get_node("Glass") as MeshInstance3D).sorting_offset = HUSH_ORDER + 1.0
	_ladle = _make_ladle()
	_props.add_child(_ladle)
	_ladle.visible = false
	_stream = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.0052
	cyl.bottom_radius = 0.0038
	cyl.height = 1.0
	cyl.radial_segments = 8
	cyl.rings = 1
	_stream.mesh = cyl
	_stream.material_override = ArtStyle.toon((_r.color as Color).lightened(0.12), {"emission_color": _r.color, "emission_energy": 0.7, "specular_strength": 1.0})
	_stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_stream.visible = false
	_props.add_child(_stream)
	_light_mote = MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.016
	ball.height = 0.032
	ball.radial_segments = 14
	ball.rings = 7
	_light_mote.mesh = ball
	_light_mote.material_override = ArtStyle.glow(Color(1.0, 0.86, 0.5), 3.2)
	_light_mote.visible = false
	_props.add_child(_light_mote)
	_sparks = _particles(22, 0.7, 0.0022, Color(1.0, 0.86, 0.5), true)
	_sparks.gravity = Vector3(0, 0.12, 0)
	_sparks.initial_velocity_min = 0.03
	_sparks.initial_velocity_max = 0.12
	_sparks.emitting = false
	_splash = _particles(26, 0.6, 0.0075, _r.color, false)
	_splash.one_shot = true
	_splash.explosiveness = 0.95
	_splash.direction = Vector3.UP
	_splash.spread = 38.0
	_splash.initial_velocity_min = 0.6
	_splash.initial_velocity_max = 1.7
	_splash.gravity = Vector3(0, -6.5, 0)
	_splash.emitting = false


func _particles(n: int, life: float, r: float, col: Color, bright: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = n
	p.lifetime = life
	p.local_coords = false
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 8
	m.rings = 4
	p.mesh = m
	p.material_override = ArtStyle.glow(col, 2.6) if bright else ArtStyle.toon(col, {"emission_color": col, "emission_energy": 0.5, "specular_strength": 1.0})
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1.0))
	shrink.add_point(Vector2(0.6, 0.8))
	shrink.add_point(Vector2(1, 0.0))
	p.scale_amount_curve = shrink
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.sorting_offset = HUSH_ORDER + 2.0
	_props.add_child(p)
	return p


## A soft dusk that stands between the bottle and the clutter behind it.
func _make_hush() -> MeshInstance3D:
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	fade.colors = PackedColorArray([Color(0.07, 0.045, 0.05, 0.86), Color(0.07, 0.045, 0.05, 0.62), Color(0.07, 0.045, 0.05, 0.0)])
	var tex := GradientTexture2D.new()
	tex.gradient = fade
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = tex
	var quad := QuadMesh.new()
	quad.size = Vector2(0.62, 0.62)
	quad.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.sorting_offset = HUSH_ORDER
	mi.visible = false
	return mi


func _make_ladle() -> Node3D:
	var silver := Brewing.has_tool("silver_ladle")
	var mat := ArtStyle.toon(Color(0.82, 0.86, 0.92) if silver else Color(0.78, 0.45, 0.27), {"specular_strength": 1.5, "specular_glossiness": 60.0,
		"rim_strength": 0.7, "rim_color": Color(1, 0.9, 0.75), "paint_strength": 0.08, "paint_scale": 30.0})
	var n := Node3D.new()        # origin at the pouring lip, the bowl behind it along +X
	n.name = "Ladle"
	var bowl := ArrayMesh.new()
	Bottles._lathe(bowl, [[0, -2.9], [1.4, -2.75], [2.7, -2.0], [3.5, -0.7], [3.7, 0.3], [3.9, 0.45], [3.55, 0.4], [3.3, -0.6], [2.4, -1.8], [0, -2.5]], mat, 1.0, 0, 0.0, 4)
	var b := MeshInstance3D.new()
	b.mesh = bowl
	b.position = Vector3(0.037, 0.0, 0)
	n.add_child(b)
	var soup := MeshInstance3D.new()
	var d := CylinderMesh.new()
	d.top_radius = 0.0335
	d.bottom_radius = 0.026
	d.height = 0.01
	soup.mesh = d
	soup.position = Vector3(0.037, -0.004, 0)
	soup.material_override = ArtStyle.toon((_r.color as Color).lightened(0.1), {"emission_color": _r.color, "emission_energy": 0.45, "specular_strength": 1.0})
	n.add_child(soup)
	# one long drawn handle, curling over at the end so it can hang
	var rod := MeshInstance3D.new()
	var bent := ArrayMesh.new()
	Bottles._commit(bent, [Bottles._tube(PackedVector3Array([Vector3(7.0, -0.2, 0), Vector3(9.4, 1.6, -0.3), Vector3(13.6, 5.8, -1.1), Vector3(20.0, 9.8, -3.4), Vector3(28.0, 12.6, -7.4), Vector3(34.6, 14.8, -11.0),
		Vector3(37.2, 15.4, -12.5), Vector3(37.9, 14.4, -13.0), Vector3(36.9, 13.5, -12.5), Vector3(35.9, 14.0, -12.0)]), 0.46, 7, 0.75)], mat)
	rod.mesh = bent
	n.add_child(rod)
	return n


func tray(i: int) -> Vector3:
	return home.tray_spots[mini(i, home.tray_spots.size() - 1)]


func _mix_color() -> Color:
	var c := Color(0, 0, 0)
	for id: String in things:
		c += Ingredients.color_of(id)
	return (c / maxf(1.0, things.size())).lerp(_r.color, 0.5)


# ------------------------------------------------------------------ what you do

func _input(ev: InputEvent) -> void:
	if not busy or step == "":
		return
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_ESCAPE or (ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_B):
		if step != "done":
			asking = not asking
			_show_mouse()
			hud.queue_redraw()
		get_viewport().set_input_as_handled()
		return
	if asking:
		return        # the HUD's two buttons
	var press: bool = (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventKey and ev.physical_keycode in [KEY_SPACE, KEY_E, KEY_ENTER] and not ev.echo) \
		or (ev is InputEventJoypadButton and ev.button_index == JOY_BUTTON_A)
	if press and ev.is_pressed():
		_tap = true
	if press or ev is InputEventKey or ev is InputEventMouse or ev is InputEventJoypadButton:
		get_viewport().set_input_as_handled()


## Asked every frame, not remembered: a button let go outside the window, or
## held from one step into the next, is always what it looks like.
func _held() -> bool:
	if not DisplayServer.window_is_focused() and DisplayServer.get_name() != "headless":
		return false
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_physical_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)


func _show_mouse() -> void:
	# the pestle and the spoon are the pointer while they are in your hand
	var own := step in ["grind", "stir"] and not asking
	Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN if own else Input.MOUSE_MODE_VISIBLE


## Where the pointer is across a bowl: its middle 0,0, its edge at 1.
func _across(mid: Vector3, radius: float) -> Vector2:
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if stick.length() > 0.45:
		return Vector2(stick.y, -stick.x)       # up the screen is into the wall (-X)
	var at := get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(at)
	var dir := cam.project_ray_normal(at)
	if absf(dir.y) < 0.02:
		return _tip
	var p := from + dir * ((mid.y - from.y) / dir.y)
	var l := global_basis.inverse() * (p - mid)
	return Vector2(l.x, l.z) / radius


func _begin(s: String) -> void:
	step = s
	_t = 0.0
	_good = 0.0
	_seen = 0.0
	_turned = 0.0
	_speed = 0.0
	_last_a = NAN
	ring = -0.35
	needle = 0.0
	progress = 0.0
	_heat = 0.12
	_heat_v = 0.0
	_mote = PI * 0.25
	_mote_dir = 1.0
	_mote_t = 0.0
	_poured = false
	_need_fresh = s == "pour"
	_tap = false
	_rest = 0.0
	in_gold = false
	_sparks.emitting = false
	_look_at_step(s, 1.0 if s == "grind" else 0.8)
	_show_mouse()
	_light_mote.visible = s == "stir"
	_ladle.visible = s == "pour"
	if s == "pour":
		_hush.visible = true
		create_tween().tween_property((_hush.mesh as QuadMesh).material, "albedo_color:a", 1.0, 0.7).from(0.0)
	for b: Node3D in [_bottle] + _extra:
		Bottles.set_shown(b, s == "pour")
	match s:
		"add":
			_bits.visible = false
			_paste.visible = false
		"simmer":
			home.brew_look(_r.color, 0.25, 0.3)
		"pour":
			home.brew_look(_r.color, 0.3, 0.45)
	step_began.emit(s)


func _score(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	scores.append(v)
	judge = "Perfect" if v >= 0.93 else ("Lovely" if v >= 0.8 else ("Good" if v >= 0.6 else ("Fair" if v >= 0.4 else "Rough")))
	judge_t = 1.0
	in_gold = false
	_sparks.emitting = false
	if v >= 0.6:
		Sfx.play(self, "chime", 0.85 + v * 0.35, -15.0)
	if v >= 0.8:
		home.brew_flash((_r.color as Color).lightened(0.2), 0.3)
	_rest = REST


func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	_clock += delta
	judge_t = maxf(0.0, judge_t - delta * 0.8)
	_move_view(delta)
	if step == "" or asking:
		hud.queue_redraw()
		return
	_t += delta
	_sound_t -= delta
	_down = _held()
	if _need_fresh and not _down:
		_need_fresh = false
	_fly(delta)
	if _rest > 0.0:
		_rest -= delta
		_settle(delta)
		if _rest <= 0.0:
			var i := steps.find(step)
			if i < steps.size() - 1:
				_begin(steps[i + 1])
			else:
				_finish()
	elif _view_t < 1.0 and step != "done" and _t < _view_len * 0.75:
		_settle(delta)       # nothing counts until you can see it
	else:
		call("_do_" + step, delta)
	_pose_ingredients(delta)
	_mix_beds(delta)
	_tap = false
	hud.queue_redraw()


## The pot, the fire and the pour go on sounding under everything else.
func _mix_beds(delta: float) -> void:
	var boil := -60.0
	var fire := -60.0
	var pour := -60.0
	match step:
		"add":
			boil = -27.0
			fire = -30.0
		"simmer":
			boil = lerpf(-30.0, -9.0, _heat)
			fire = lerpf(-27.0, -12.0, _heat)
		"stir":
			boil = -17.0
			fire = -24.0
		"pour":
			boil = -34.0
			if _stream.visible:
				pour = -8.0
				_beds.pour.pitch_scale = 0.85 + 0.75 * fill      # a bottle sings higher as it fills
	for b: String in _beds:
		var p: AudioStreamPlayer = _beds[b]
		var want: float = {"boil": boil, "fire": fire, "pour": pour}[b]
		p.volume_db = lerpf(p.volume_db, want, 1.0 - exp(-delta * (16.0 if b == "pour" else 3.0)))


func _move_view(delta: float) -> void:
	_view_t = minf(1.0, _view_t + delta / _view_len)
	if step == "":
		return
	var k := smoothstep(0.0, 1.0, _view_t)
	var xf := _view_from.interpolate_with(_view, k)
	# breathing, and a little lean towards the pointer
	var m := get_viewport().get_mouse_position() / get_viewport().get_visible_rect().size - Vector2(0.5, 0.5)
	var sway := Vector3(sin(_clock * 0.9) * 0.004 + m.x * 0.018, sin(_clock * 1.3) * 0.003 - m.y * 0.012, 0.0) * k
	cam.global_transform = xf.translated_local(sway)
	cam.fov = lerpf(cam.fov, _fov, 1.0 - exp(-delta * 5.0))
	if step == "grind" and _view_t > 0.45 and is_instance_valid(player) and player.get("look") is Node3D and player.look.visible:
		_show_player(false)


## Things easing to rest between steps.
func _settle(delta: float) -> void:
	_speed = lerpf(_speed, 0.0, delta * 5.0)
	_stream.visible = false
	if step == "pour":
		_pose_ladle(false, delta)
	if step == "simmer":
		_bellows(false, delta)


# --- grind

func _do_grind(delta: float) -> void:
	var want := _across(home.mortar_spot, home.mortar_radius)
	if autoplay:
		want = Vector2.from_angle(_clock * TAU * PACE) * 0.7
	want = want.limit_length(0.78)
	_tip = _tip.lerp(want, 1.0 - exp(-delta * 28.0))
	var a := _tip.angle()
	var moved := 0.0
	if not is_nan(_last_a) and _tip.length() > 0.14:
		moved = absf(angle_difference(_last_a, a))
	_last_a = a
	_speed = lerpf(_speed, moved / maxf(delta, 0.001) / TAU, 1.0 - exp(-delta * 6.0))
	_turned += minf(moved, TAU * PACE_TOP * delta) / TAU
	progress = clampf(_turned / TURNS, 0.0, 1.0)
	needle = _speed / PACE_TOP
	zone = PACE / PACE_TOP
	zone_half = 0.115 * _steady * (1.3 if Brewing.has_tool("river_pestle") else 1.0)
	var off := absf(needle - zone)
	in_gold = off < zone_half
	if _turned > 0.5:
		_seen += delta
		_good += delta * clampf(1.0 - (off - zone_half) / 0.16, 0.0, 1.0)
	if _speed > 0.3 and _sound_t <= 0.0:
		_sound_t = 0.24 / clampf(_speed, 0.6, 2.2)
		Sfx.play(self, "grind", randf_range(0.88, 1.12) + _speed * 0.05, -13.0)
	if _turned >= TURNS:
		_score(_good / maxf(_seen, 0.01) * 1.04)


func _pose_pestle() -> void:
	var p: Node3D = home.tools.get_node("Pestle")
	var r: float = home.mortar_radius * 0.74
	var out := Vector3(_tip.x, 0, _tip.y)
	var low := out.length()
	var at: Vector3 = home.mortar_spot + global_basis * (out * r + Vector3(0, -0.028 + 0.03 * low * low, 0))
	var up := (global_basis * (Vector3.UP + out * 0.32 + Vector3(0.22, 0, 0))).normalized()
	var side := up.cross(global_basis.z).normalized()
	p.global_transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized().scaled(p.global_basis.get_scale()), at)
	_sparks.global_position = at + up * 0.03
	_sparks.emitting = in_gold and _speed > 0.4


## Whole leaves at first, torn small and stirred round as the pestle passes.
func _pose_bits() -> void:
	var mm := _bits.multimesh
	var r: float = home.mortar_radius
	var paste := _mix_color()
	for i in mm.instance_count:
		var s: Array = _bit_seed[i]
		var worn := clampf(progress * 1.35 - float(s[2]) * 0.35, 0.0, 1.0)
		var a: float = s[0] + _turned * TAU * (0.16 + 0.2 * float(s[2]))
		var d: float = float(s[1]) * 0.8
		var at := Vector2.from_angle(a) * d
		var near := clampf(1.0 - at.distance_to(_tip) / 0.45, 0.0, 1.0)
		at += (at - _tip).normalized() * near * 0.16
		var size := lerpf(0.021, 0.0035, worn) * float(s[3])
		var y := -0.03 + 0.034 * d * d + float(s[3]) * 0.022 * (1.0 - worn) + 0.004
		var b := Basis(Vector3.UP, float(s[4]) + a) * Basis(Vector3.RIGHT, sin(float(s[4]) * 3.0) * 0.7 * (1.0 - worn) + near * 0.5)
		mm.set_instance_transform(i, Transform3D(global_basis * b.scaled(Vector3.ONE * size), global_basis * Vector3(at.x * r, y, at.y * r)))
	_paste.global_position = home.mortar_spot + Vector3(0, lerpf(-0.055, -0.026, progress), 0)
	(_paste.material_override as ShaderMaterial).set_shader_parameter("base_color", paste.darkened(0.25 * (1.0 - progress)))


# --- add

func _do_add(delta: float) -> void:
	if added >= things.size():
		if _flying.is_empty():
			_score(_good / things.size())
		return
	ring += delta / RING_TIME
	in_gold = absf(ring - 1.0) < 0.07 * _steady
	if _tap or (autoplay and ring >= 0.985):
		if ring > 0.35:
			_drop(clampf(1.0 - (absf(ring - 1.0) - 0.035 * _steady) / (0.2 * _steady), 0.0, 1.0))
	elif ring > 1.0 + 0.24 * _steady:
		_drop(0.0)


func _drop(v: float) -> void:
	_good += v
	judge = "Perfect" if v >= 0.93 else ("Good" if v > 0.5 else "Off the beat")
	judge_t = 0.9
	for c in _props.get_children():
		if c.get_meta("thing", "") == things[added]:
			_flying.append([c, c.global_position, 0.0, things[added], v])
			break
	Sfx.play(self, "whoosh", randf_range(0.95, 1.1), -18.0)
	added += 1
	progress = float(added) / things.size()
	ring = -0.35


func _fly(delta: float) -> void:
	for f: Array in _flying:
		f[2] += delta * 2.3
		var k := clampf(f[2], 0.0, 1.0)
		var n: Node3D = f[0]
		var to: Vector3 = home.cauldron + global_basis * Vector3(0.0, 0.0, 0.08)
		n.global_position = (f[1] as Vector3).lerp(to, k) + Vector3(0, sin(k * PI) * 0.34 - maxf(0.0, k - 0.93) * 0.8, 0)
		n.rotate_y(delta * 5.0)
		n.rotate_object_local(Vector3.RIGHT, delta * 4.0)
		if f[2] >= 1.0:
			n.visible = false
			_splash.global_position = to
			(_splash.material_override as ShaderMaterial).set_shader_parameter("base_color", Ingredients.color_of(f[3]).lerp(_r.color, 0.5))
			_splash.restart()
			Sfx.play(self, "plop", randf_range(0.85, 1.15), -6.0)
			var k2 := float(added) / things.size()
			home.brew_look(_water().lerp(_r.color, 0.25 + 0.75 * k2), 0.3 + 0.25 * k2, 0.2 + 0.25 * k2)
			if f[4] >= 0.93:
				home.brew_flash(Ingredients.color_of(f[3]), 0.22)
	_flying = _flying.filter(func(f: Array) -> bool: return f[2] < 1.0)


## The next one lifts a little off the board, ready to go.
func _pose_ingredients(_delta: float) -> void:
	if step == "grind":
		_pose_pestle()
		_pose_bits()
	if step != "add":
		return
	for c in _props.get_children():
		var i := things.find(c.get_meta("thing", ""))
		if i < 0 or i < added:
			continue
		var lift := 0.03 + 0.012 * sin(_clock * 3.0) if i == added else 0.0
		(c as Node3D).global_position = (c as Node3D).global_position.lerp(tray(i) + Vector3(0, lift, 0), 0.2)


# --- simmer

func _zone_now() -> float:
	var calm := 0.6 if Brewing.has_tool("dragon_bellows") else 1.0
	return clampf(float(_r.heat) + (sin(_t * 1.05) * 0.075 + sin(_t * 0.47 + 1.0) * 0.05) * calm, 0.17, 0.85)


func _do_simmer(delta: float) -> void:
	zone = _zone_now()
	zone_half = 0.088 * _steady
	var on := _down
	if autoplay:
		on = _heat + _heat_v * 0.25 < zone
	var soft := 0.78 if Brewing.has_tool("dragon_bellows") else 1.0
	_heat_v += (1.5 if on else -1.1) * delta * soft
	_heat_v *= exp(-delta * 2.2)
	_heat += _heat_v * delta
	if _heat < 0.0 or _heat > 1.0:
		_heat = clampf(_heat, 0.0, 1.0)
		_heat_v = 0.0
	needle = _heat
	progress = clampf(_t / (SIMMER_TIME + 1.8), 0.0, 1.0)
	in_gold = absf(_heat - zone) < zone_half
	if _t > 1.8:
		_seen += delta
		_good += delta * clampf(1.0 - (absf(_heat - zone) - zone_half) / 0.08, 0.0, 1.0)
	if on and not _heat_was:
		Sfx.play(self, "bellows", randf_range(0.94, 1.06), -13.0)
	_heat_was = on
	_bellows(on, delta)
	home.brew_look(_r.color, clampf(_heat * 1.05, 0.08, 1.0), 0.3 + 0.35 * _heat)
	if _sound_t <= 0.0:
		_sound_t = randf_range(0.15, 0.6) / (0.4 + _heat)
		Sfx.play(self, "bubble", randf_range(0.7, 1.3), -22.0 + 5.0 * _heat)
	_turn_spoon(delta, 0.5)
	if _t >= SIMMER_TIME + 1.8:
		_score(_good / maxf(_seen, 0.01) * 1.04)


func _bellows(on: bool, delta: float) -> void:
	var b: Node3D = home.tools.get_node("Bellows").get_node("BellowsTop")
	var rest: Transform3D = _rest_xf[b]
	var shut := float(b.get_meta("shut", 0.0))
	shut = lerpf(shut, 1.0 if on else 0.0, 1.0 - exp(-delta * (9.0 if on else 4.0)))
	b.set_meta("shut", shut)
	b.transform = Transform3D(rest.basis * Basis(Vector3.RIGHT, deg_to_rad(16.0) * shut), rest.origin)


func _turn_spoon(_delta: float, pace: float) -> void:
	_pose_spoon(Vector2.from_angle(_clock * TAU * pace * 0.35) * 0.5)


func _pose_spoon(at: Vector2) -> void:
	var s: Node3D = home.tools.get_node("Spoon")
	var r: float = home.cauldron_radius * 0.82
	var out := Vector3(at.x, 0, at.y)
	var foot: Vector3 = home.cauldron + global_basis * (out * r + Vector3(0, -0.16, 0))
	var up := (global_basis * (Vector3.UP + Vector3(0.42, 0, 0) - out * 0.12)).normalized()
	var side := up.cross(global_basis.z).normalized()
	s.global_transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized().scaled(s.global_basis.get_scale()), foot)


# --- stir

func _do_stir(delta: float) -> void:
	# the light goes round, thinks again, and goes the other way
	_mote_t += delta
	if _mote_t > 2.6:
		_mote_t = randf_range(0.0, 0.9)
		_mote_dir = -_mote_dir
	var turn := smoothstep(0.0, 0.35, _mote_t) * smoothstep(2.6, 2.25, _mote_t)
	_mote += delta * _mote_dir * turn * (2.5 + 0.05 * int(_r.level))
	var goal := Vector2.from_angle(_mote) * 0.66
	var want := _across(home.cauldron, home.cauldron_radius * 0.82)
	if autoplay:
		want = goal
	_tip = _tip.lerp(want.limit_length(0.95), 1.0 - exp(-delta * 22.0))
	_pose_spoon(_tip)
	var r: float = home.cauldron_radius * 0.82
	_light_mote.global_position = home.cauldron + global_basis * Vector3(goal.x * r, 0.03 + 0.008 * sin(_clock * 6.0), goal.y * r)
	_light_mote.scale = Vector3.ONE * (1.0 + 0.25 * sin(_clock * 9.0))
	var off := _tip.distance_to(goal)
	var reach := 0.26 * _steady
	in_gold = off < reach
	_sparks.global_position = _light_mote.global_position
	_sparks.emitting = in_gold
	progress = clampf(_t / (STIR_TIME + 0.8), 0.0, 1.0)
	if _t > 0.8:
		_seen += delta
		_good += delta * clampf(1.0 - (off - reach) / 0.3, 0.0, 1.0)
	home.brew_look(_r.color, 0.45, 0.45 + (0.25 if in_gold else 0.0))
	if _sound_t <= 0.0:
		_sound_t = randf_range(0.35, 0.6)
		Sfx.play(self, "stir", randf_range(0.9, 1.1), -17.0)
	if _t >= STIR_TIME + 0.8:
		_light_mote.visible = false
		_score(_good / maxf(_seen, 0.01) * 1.03)


# --- pour

func _do_pour(delta: float) -> void:
	var on := (_t > 1.0 and fill < FILL_LINE - 0.012) if autoplay else (_down and not _need_fresh)
	_pose_ladle(on, delta)
	if on:
		_poured = true
		fill += delta * (0.24 + fill * 0.16) * (0.74 if Brewing.has_tool("silver_ladle") else 1.0)   # the neck fills faster
	in_gold = absf(fill - FILL_LINE) < 0.03 * _steady
	progress = clampf(fill / FILL_LINE, 0.0, 1.0)
	Bottles.set_fill(_bottle, fill)
	Bottles.set_slosh(_bottle, 0.05 if on else 0.02)
	_stream.visible = on
	if on:
		var shape: String = _r.bottle
		var low: Vector3 = home.bottling_spot + Vector3(0, Bottles.level_at(shape, fill), 0)
		var high: Vector3 = home.bottling_spot + Vector3(0, Bottles.height(shape) + 0.045, 0)
		_stream.global_position = (low + high) * 0.5
		_stream.scale = Vector3(1.0 + 0.12 * sin(_clock * 40.0), high.y - low.y, 1.0)
	if fill >= 1.0:
		_splash.global_position = home.bottling_spot + Vector3(0, Bottles.height(_r.bottle), 0)
		_splash.restart()
		Sfx.play(self, "plop", 0.8, -8.0)
		_score(0.15)
	elif _poured and not on and fill > 0.12:
		_score(1.0 - maxf(0.0, absf(fill - FILL_LINE) - 0.02 * _steady) / (0.2 * _steady))


func _pose_ladle(pouring: bool, delta: float) -> void:
	var tilt := float(_ladle.get_meta("tilt", 0.0))
	tilt = lerpf(tilt, 1.0 if pouring else 0.0, 1.0 - exp(-delta * 12.0))
	_ladle.set_meta("tilt", tilt)
	var b := Basis(Vector3.UP, home.global_rotation.y - PI * 0.42) * Basis(Vector3.BACK, deg_to_rad(4.0 + 26.0 * tilt))
	var at: Vector3 = home.bottling_spot + Vector3(0, Bottles.height(_r.bottle) + 0.05 + 0.01 * (1.0 - tilt), 0)
	_ladle.global_transform = Transform3D(b, at)


# --- done

func _finish() -> void:
	result = Brewing.finish(recipe, total(), batch)
	_begin("done")
	done_t = 0.0
	_ladle.visible = false
	_light_mote.visible = false
	Sfx.play(self, "cork", 1.0, -5.0)
	var q := int(result.quality)
	for b: Node3D in [_bottle] + _extra:
		Bottles.set_fill(b, clampf(fill, 0.3, 0.98) if b == _bottle else FILL_LINE)
		Bottles.set_quality(b, q)
		var top: Node3D = b.get_node("Top")
		top.visible = true
		var y := top.position.y
		top.position.y = y + 0.09
		create_tween().tween_property(top, "position:y", y, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await get_tree().create_timer(0.3, false).timeout
	if not is_instance_valid(_bottle) or step != "done":
		return
	home.brew_flash(_r.color)
	Sfx.play(self, ["dull", "chime", "chime", "wonder"][q], 1.0, -8.0)
	_sparks.global_position = home.bottling_spot + Vector3(0, 0.12, 0)
	_sparks.amount = 40
	_sparks.initial_velocity_max = 0.3
	_sparks.emitting = q >= 2


func _do_done(delta: float) -> void:
	done_t += delta
	if done_t > 0.3:
		_bottle.global_position = _bottle.global_position.lerp(home.bottling_spot + Vector3(0, 0.035 + 0.006 * sin(_clock * 1.6), 0), 1.0 - exp(-delta * 4.0))
		_bottle.rotate_y(delta * 0.7)
		Bottles.set_slosh(_bottle, 0.015)
	if (_tap and done_t > 1.0) or (autoplay and done_t > 1.6):
		_leave(total())
