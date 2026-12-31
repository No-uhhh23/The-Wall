extends Node3D
## The inside of Lily's house: shop floor and upstairs, modelled and lit by
## tools/lily_house/ (models/lily/ground.scn, upper.scn, house.json). Stands in
## the town's Apothecary (spec "rooms": its walls have real window holes), in the
## building's own space: middle of the floor, +Z out of the front door.
##
## All the lamplight, daylight, cauldron light and tree glow is baked into the
## meshes, each on its own, and mixed here (_set_light) as the hour and the brew
## change, so a room full of candles costs no more than a dark one. Only the sun
## and people are lit live.
##
## Alive in here: the brew (ApothecaryHome.brew_look / brew_flash), flames,
## steam, petals, motes, fireflies, butterflies, candles afloat, a spoon that
## stirs and quills that write when nobody is looking after them.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Sfx := preload("res://scripts/alchemy/alchemy_sfx.gd")
const DIR := "res://models/lily/"
const RANGE := 38.0             # beyond this the town's lit panes stand in the windows (TownBuilding.ROOMS_RANGE, less a margin)
const UP := 3.95
const HALF := Vector2(4.75, 4.0)
const FLOORS := ["ground", "upper"]
## hour, daylight at the windows, how bright the lamps are
const HOURS := [
	[0.0, Color(0.10, 0.15, 0.34), 1.0],
	[4.8, Color(0.10, 0.15, 0.34), 1.0],
	[6.0, Color(1.10, 0.86, 0.98), 0.9],
	[7.5, Color(2.90, 2.65, 2.45), 0.7],
	[12.0, Color(4.00, 3.95, 3.90), 0.6],
	[16.5, Color(3.70, 3.35, 2.80), 0.65],
	[18.8, Color(2.60, 1.50, 0.95), 0.85],
	[20.2, Color(0.34, 0.38, 0.80), 1.0],
	[24.0, Color(0.10, 0.15, 0.34), 1.0],
]
## The enchanted ceiling upstairs: hour, how far its painted night has turned to
## day, the colour overhead, the colour along its foot.
const CEILING := [
	[0.0, 0.0, Color("7a76c0"), Color("ffb59a")],
	[4.8, 0.0, Color("7a76c0"), Color("ffb59a")],
	[6.2, 0.9, Color("8c90d0"), Color("ffb898")],
	[7.6, 1.0, Color("7db2e2"), Color("ffe4c6")],
	[12.0, 1.0, Color("66a8e2"), Color("dceef7")],
	[16.5, 1.0, Color("70a8dc"), Color("f8e6cc")],
	[18.8, 0.95, Color("7a70b8"), Color("ffa070")],
	[20.4, 0.0, Color("5a58a8"), Color("e08a90")],
	[24.0, 0.0, Color("7a76c0"), Color("ffb59a")],
]
const DAY_UPSTAIRS := 1.9       # its small windows, helped by that ceiling

var home: Node3D                # ApothecaryHome, or null in a test picture
var plan := {}                  # house.json
var spots := {}                 # name -> Array of Vector3, in this space
var parts := {}                 # name -> Node3D that moves by itself (ChestLid, Spoon...)
var hour := -1.0                # set to hold the light at an hour (tests)
var _mats := {"ground": [], "upper": []}
var _runes: ShaderMaterial
var _pieces := {"ground": [], "upper": []}      # [node, reaches the stair side]
var _brew: ShaderMaterial
var _steam: ShaderMaterial
var _fire: ShaderMaterial
var _drifting: Array[ShaderMaterial] = []
var _candles: Array[ShaderMaterial] = []
var _pot_light: OmniLight3D
var _lamps: Array[OmniLight3D] = []
var _color := Color(0.35, 0.95, 0.6)
var _bubbling := 0.35
var _glow := 0.5
var _flash := 0.0
var _rest := {}                 # part -> its Transform3D at rest
var _t := 0.0
var _look_t := 0.0
var _tucked := false


## Her rugs (tools/lily_house, rug()): the middle and half the size of each.
const RUGS := [[Vector3(-2.95, 0.08, 2.2), Vector2(0.9, 0.9)], [Vector3(0, 0.08, 2.85), Vector2(0.43, 0.68)],
	[Vector3(1.35, 0.08, -1.35), Vector2(0.75, 1.15)], [Vector3(-2.35, 3.97, 0.15), Vector2(0.75, 1.6)],
	[Vector3(-3.05, 3.97, 2.45), Vector2(0.88, 0.88)], [Vector3(1.05, 3.97, 0.75), Vector2(1.35, 1.35)]]


## Starts reading the models while the town is still being built.
static func warm() -> void:
	for f: String in FLOORS:
		Reads.ask(DIR + f + ".scn", "", true)


func setup(p_home: Node3D) -> void:
	home = p_home
	name = "LilyRooms"
	plan = JSON.parse_string(FileAccess.get_file_as_string(DIR + "house.json"))
	for f: String in FLOORS:
		for k: String in plan[f].spots:
			spots[k if not spots.has(k) else k + "2"] = plan[f].spots[k].map(_v)
	for f: String in FLOORS:
		await _floor(f)
	_collide()
	for r: Array in RUGS:
		TownMesh.Underfoot.patch(self, Transform3D(Basis(), r[0]), r[1], "carpet")
	for f: String in FLOORS:
		_flames(f)
	_cauldron()
	_people_lamps()
	_drift()
	for s: String in ["steam", "steam2"]:
		if spots.has(s):
			_wisp(spots[s][0], Vector2(0.05, 0.17), Color(1, 0.97, 0.94), 0.5)
	_sounds()
	add_to_group("lily_chest")
	add_to_group("lily_bed")
	tuck_in(false)
	if home:
		home.brew_flashed.connect(func(c: Color) -> void:
			_color = Color(c, 1.0)
			_flash = maxf(_flash, c.a))
	_set_light()
	_see()


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


# ------------------------------------------------------------------ the models

func _floor(f: String) -> void:
	var path := DIR + f + ".scn"
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var scene: PackedScene = ResourceLoader.load_threaded_get(path) \
			if ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_LOADED else load(path)
	var n: Node3D = scene.instantiate()
	await Pace.rest("apothecary: rooms")
	var own := {}
	for kind: String in ["house", "leaf", "glass", "picture"]:
		own[kind] = _material(kind, f)
		_mats[f].append(own[kind])
	for mi: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
		var kind: String = {"solid": "house", "leaf": "leaf", "glass": "glass", "picture": "picture"}[mi.get_meta("surf")]
		mi.material_override = own[kind]
		mi.visibility_range_end = RANGE
		mi.layers = TownBuilding.ROOMS_LAYER
		var cell := String(mi.name).get_slice("_", 1).to_int() if String(mi.name).begins_with("main_") else -1
		_pieces[f].append([mi, cell >= 20 or (cell < 0 and mi.get_parent() is Node3D and (mi.get_parent() as Node3D).position.x > 0.0)])
	for p in n.get_children():
		if not p is MeshInstance3D:
			parts[String(p.name)] = p
			_rest[String(p.name)] = p.transform
	if parts.has("runes") and _runes == null:
		_runes = _material("house", f)
		_mats[f].append(_runes)
		for mi: MeshInstance3D in parts.runes.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = _runes
	add_child(n)
	await Pace.rest("apothecary: rooms")


func _material(kind: String, f: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/lily_%s.gdshader" % kind)
	m.set_shader_parameter("surfaces", preload("res://art/lily/surfaces.webp"))
	m.set_shader_parameter("relief", preload("res://art/lily/surfaces_relief.webp"))
	m.set_shader_parameter("room", load("res://art/lily/room_%s.png" % f))
	m.set_shader_parameter("house_basis", global_basis.orthonormalized())
	if kind == "picture":
		m.set_shader_parameter("pictures", preload("res://art/lily/pictures.webp"))
	return m


## What she and her customers bump into.
func _collide() -> void:
	var body := StaticBody3D.new()
	body.name = "Furniture"
	for f: String in FLOORS:
		for b: Dictionary in plan[f].boxes:
			var cs := CollisionShape3D.new()
			var s := BoxShape3D.new()
			s.size = _v(b.h) * 2.0
			cs.shape = s
			cs.transform = Transform3D(Basis(Vector3.UP, b.yaw), _v(b.c))
			body.add_child(cs)
	add_child(body)


# ------------------------------------------------------------------- the light

func _set_light() -> void:
	var h := hour if hour >= 0.0 else WorldTime.hour()
	var sky := Color.BLACK
	var lamp := 1.0
	for i in HOURS.size() - 1:
		if h >= HOURS[i][0] and h <= HOURS[i + 1][0]:
			var k := smoothstep(HOURS[i][0], HOURS[i + 1][0], h)
			sky = (HOURS[i][1] as Color).lerp(HOURS[i + 1][1], k)
			lamp = lerpf(HOURS[i][2], HOURS[i + 1][2], k)
	lamp *= 1.0 + 0.018 * sin(_t * 7.7) * sin(_t * 3.1) + 0.012 * sin(_t * 11.3 + 1.0)      # a hundred candles, breathing
	var brew := Color(_color.r, _color.g, _color.b) * (0.25 + 1.1 * _glow + 2.5 * _flash)
	var lv := Vector3(lamp, lamp, lamp)
	var sv := Vector3(sky.r, sky.g, sky.b)
	var bv := Vector3(brew.r, brew.g, brew.b)
	var mv := Vector3(1.0, 0.72, 0.80) * (0.8 + 0.12 * sin(_t * 0.7))
	for f: String in FLOORS:
		for m: ShaderMaterial in _mats[f]:
			m.set_shader_parameter("lamp_light", lv)
			m.set_shader_parameter("sky_light", sv * (DAY_UPSTAIRS if f == "upper" else 1.0))
			m.set_shader_parameter("brew_light", bv)
			m.set_shader_parameter("magic_light", mv)
	for i in CEILING.size() - 1:
		if h >= CEILING[i][0] and h <= CEILING[i + 1][0]:
			var k := smoothstep(CEILING[i][0], CEILING[i + 1][0], h)
			var top: Color = (CEILING[i][2] as Color).lerp(CEILING[i + 1][2], k)
			var low: Color = (CEILING[i][3] as Color).lerp(CEILING[i + 1][3], k)
			for m: ShaderMaterial in _mats.upper:
				m.set_shader_parameter("ceiling_day", lerpf(CEILING[i][1], CEILING[i + 1][1], k))
				m.set_shader_parameter("ceiling_top", Vector3(top.r, top.g, top.b))
				m.set_shader_parameter("ceiling_low", Vector3(low.r, low.g, low.b))
	if _runes:
		_runes.set_shader_parameter("glow_tint", bv * 1.6 + Vector3.ONE * 0.1)
	for l in _lamps:
		l.light_energy = 1.15 * lamp
	var dark := clampf(1.0 - sky.g / 1.6, 0.12, 1.0)
	for m in _drifting:
		m.set_shader_parameter("light", lv * Vector3(0.62, 0.50, 0.40) + sv * 0.10)
		m.set_shader_parameter("dark", dark)
	if _brew:
		_brew.set_shader_parameter("color", _color)
		_brew.set_shader_parameter("bubbling", _bubbling)
		_brew.set_shader_parameter("glow", _glow)
		_brew.set_shader_parameter("flash", _flash)
		_steam.set_shader_parameter("color", _color.lerp(Color.WHITE, 0.55) * (0.5 + 0.4 * _glow))
		_steam.set_shader_parameter("thick", 0.22 + 0.4 * _bubbling + 0.4 * _flash)
		_pot_light.light_color = _color
		_pot_light.light_energy = 0.35 + 0.9 * _glow + 3.0 * _flash


## From inside, the other floor is only seen up or down the stair; from afar,
## nothing in here is.
func _see() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var p := to_local(cam.global_position)
	var near := Vector2(p.x, p.z).length() < RANGE + 6.0
	var inside := absf(p.x) < HALF.x + 0.5 and absf(p.z) < HALF.y + 0.5 and p.y < UP + 7.0
	var on_stair := p.x > 1.6 and p.y > UP - 1.6 and p.y < UP + 2.4
	for f: String in FLOORS:
		var here := (p.y < UP) == (f == "ground")
		for e: Array in _pieces[f]:
			(e[0] as Node3D).visible = near and (not inside or here or on_stair or e[1])
	set_process(true)


func _process(delta: float) -> void:
	_look_t -= delta
	if _look_t <= 0.0:
		_look_t = 0.12
		_see()
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_squared_to(global_position) > RANGE * RANGE * 1.4:
		return
	_t = fmod(_t + delta, 3600.0)
	if home:
		var k := 1.0 - exp(-delta * 2.2)
		_color = _color.lerp(home.brew_color, k)
		_bubbling = lerpf(_bubbling, home.brew_bubbling, k)
		_glow = lerpf(_glow, home.brew_glow, k)
	_flash = maxf(_flash - delta * 0.8, 0.0)
	_set_light()
	_move(delta)
	_murmur(delta)


# ----------------------------------------------------- things that move by themselves

func _put(part: String, xf: Transform3D) -> void:
	if parts.has(part):
		(parts[part] as Node3D).transform = (_rest[part] as Transform3D) * xf


func _move(delta: float) -> void:
	for e: Array in [["FloatsA", 0.0], ["FloatsB", 1.7], ["FloatsC", 3.1], ["FloatsD", 4.6]]:
		var s: float = e[1]
		_put(e[0], Transform3D(Basis(Vector3.UP, 0.10 * sin(_t * 0.17 + s)), Vector3(0.0, 0.055 * sin(_t * 0.55 + s), 0.0)))
	for e: Array in [["HoverBook", 0.0], ["HoverBook2", 2.2]]:
		var s: float = e[1]
		_put(e[0], Transform3D(Basis.from_euler(Vector3(0.10 * sin(_t * 0.5 + s), 0.25 * sin(_t * 0.21 + s), 0.08 * sin(_t * 0.7 + s))), Vector3(0.0, 0.06 * sin(_t * 0.8 + s), 0.0)))
	_put("Mobile", Transform3D(Basis(Vector3.UP, _t * 0.12), Vector3.ZERO))
	_put("MoonSeat", Transform3D(Basis(Vector3.BACK, 0.022 * sin(_t * 0.62)), Vector3.ZERO))
	for e: Array in [["Quill", 0.0], ["Quill2", 5.0]]:
		_put(e[0], _writing(_t + e[1]))
	for e: Array in [["Teapot", 0.0], ["Teapot2", 9.0]]:
		_put(e[0], _pouring(fmod(_t + e[1], 24.0)))
	_stir(delta)


## The spoon goes round by itself, unless she is brewing (BrewStation moves it then).
func _stir(delta: float) -> void:
	if not parts.has("Spoon") or (home and home.has_node("BrewStation") and home.get_node("BrewStation").busy):
		return
	var a := _t * 0.55 + 0.5 * sin(_t * 0.31)
	var out := Vector3(cos(a), 0.0, sin(a)) * 0.19
	var up := (Vector3.UP + Vector3(0.42, 0, 0) - out * 0.6).normalized()
	var side := up.cross(Vector3.BACK).normalized()
	var want := global_transform * Transform3D(Basis(side, up, side.cross(up)), (spots.cauldron[0] as Vector3) + out + Vector3(0, -0.16, 0))
	var s: Node3D = parts.Spoon
	s.global_transform = s.global_transform.interpolate_with(want, 1.0 - exp(-delta * 3.0))


## A quill crossing the page a word at a time, line after line, then a pause for thought.
func _writing(t: float) -> Transform3D:
	const LINE := 5.0
	var k := fmod(t, LINE) / LINE
	var row := floorf(fmod(t, LINE * 6.0) / LINE)
	var busy := smoothstep(0.0, 0.06, k) * smoothstep(1.0, 0.9, k)
	var x := lerpf(-0.055, 0.055, smoothstep(0.03, 0.9, k))
	var up := 0.004 + 0.035 * (1.0 - busy) + 0.006 * maxf(0.0, sin(k * 44.0) - 0.5)
	return Transform3D(Basis.from_euler(Vector3(0.12 * sin(t * 11.0) * busy, 0.2 * sin(t * 1.1), 0.16 * sin(t * 13.7) * busy)),
			Vector3(x, up, -0.05 + row * 0.017 + 0.003 * sin(t * 17.0) * busy))


## Once in a while a teapot rises, bows, and sits down again.
func _pouring(t: float) -> Transform3D:
	var k := smoothstep(0.0, 1.6, t) * smoothstep(8.0, 6.2, t)
	var tip := smoothstep(2.0, 3.0, t) * smoothstep(5.6, 4.6, t)
	return Transform3D(Basis.from_euler(Vector3(0.0, 0.3 * k, -0.55 * tip)), Vector3(0.0, k * (0.15 + 0.012 * sin(t * 3.0)), 0.0))


## Her chest (LilyLife).
func open_lid(open: bool) -> void:
	if not parts.has("ChestLid"):
		return
	var lid: Node3D = parts.ChestLid
	var rest: Transform3D = _rest.ChestLid
	var tw := create_tween()
	tw.tween_method(func(a: float) -> void: lid.transform = rest * Transform3D(Basis(Vector3.RIGHT, a), Vector3.ZERO),
			0.0 if open else -1.85, -1.85 if open else 0.0, 0.7 if open else 0.5).set_trans(Tween.TRANS_BACK if open else Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


## Her bed made up, or with her in it.
func tuck_in(on: bool) -> void:
	_tucked = on
	for e: Array in [["Quilt", not on], ["BedCushions", not on], ["QuiltTucked", on]]:
		if parts.has(e[0]):
			(parts[e[0]] as Node3D).visible = e[1]
	if parts.has("QuiltTucked"):      # it was sewn a hand too low for her: her knees and hips came through
		(parts.QuiltTucked as Node3D).scale.y = 1.33


# ------------------------------------------------------------ fire, brew and steam

func _flames(f: String) -> void:
	var by := {}
	for e: Dictionary in plan[f].flames:
		if not by.has(e.g):
			by[e.g] = []
		by[e.g].append(e)
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/candle_flame.gdshader")
	_candles.append(m)
	for g: String in by:
		var at: Node3D = parts.get(g, self)
		var back := (_rest[g] as Transform3D).affine_inverse() if _rest.has(g) else Transform3D()
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var i := 0
		for e: Dictionary in by[g]:
			for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
				st.set_uv(c)
				st.set_uv2(Vector2(e.h, fposmod(e.p[0] * 3.7 + e.p[2] * 7.1 + i * 0.37, 1.0)))
				st.add_vertex(back * _v(e.p))
			i += 1
		var mi := _card(st.commit(), m)
		mi.name = "Flames"
		at.add_child(mi)
		if at == self:
			_pieces[f].append([mi, true])


func _card(mesh: Mesh, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	mi.visibility_range_end = 25.0
	return mi


func _cauldron() -> void:
	const R := 0.405
	var c: Vector3 = spots.cauldron[0]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const RINGS := 12
	const N := 40
	for r in RINGS + 1:
		for a in N + 1:
			var q := Vector2.from_angle(TAU * a / N) * r / RINGS
			st.set_uv(q)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(q.x * R, 0, q.y * R))
	for r in RINGS:
		for a in N:
			var i := r * (N + 1) + a
			for k: int in [i, i + N + 1, i + 1, i + 1, i + N + 1, i + N + 2]:
				st.add_index(k)
	_brew = ShaderMaterial.new()
	_brew.shader = preload("res://art/shaders/lily_brew.gdshader")
	var mi := _card(st.commit(), _brew)
	mi.name = "Brew"
	mi.position = c
	add_child(mi)
	_steam = _wisp(c + Vector3(0, 0.02, 0), Vector2(0.36, 1.15), Color.WHITE, 0.4)
	# the fire under it, six cards deep
	var fire: Vector3 = spots.fire[0]
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for e: Array in [[-0.10, 0.0, 0.34, 0.34], [0.06, 0.13, 0.20, 0.27], [0.12, -0.14, 0.20, 0.25], [0.24, 0.02, 0.19, 0.22], [0.33, 0.12, 0.13, 0.16], [0.36, -0.11, 0.12, 0.15]]:
		for q: Vector2 in [Vector2(-1, 0), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(1, 0)]:
			st.set_uv(q)
			st.set_uv2(Vector2(e[2], e[3]))
			st.set_color(Color(fposmod(e[0] * 7.3, 1.0), 0, 0))
			st.add_vertex(Vector3(fire.x + e[0], 0.085, fire.z + e[1]))
	_fire = ShaderMaterial.new()
	_fire.shader = preload("res://art/shaders/lily_fire.gdshader")
	mi = _card(st.commit(), _fire)
	mi.name = "Fire"
	add_child(mi)
	_pot_light = _lamp(c + Vector3(0.35, 0.55, 0), 3.2, Color.WHITE)


## Lamps for whoever is in the house: the rooms themselves have theirs baked in.
func _people_lamps() -> void:
	for e: Array in [[Vector3(-0.8, 2.7, 1.7), 5.5], [Vector3(1.6, 2.6, -1.6), 5.0], [Vector3(-2.7, 0.9, -1.0), 3.0],
			[Vector3(-2.7, UP + 2.3, 0.3), 5.5], [Vector3(1.6, UP + 2.4, 0.6), 6.0]]:
		_lamps.append(_lamp(e[0], e[1], Color(1.0, 0.74, 0.48)))


func _lamp(at: Vector3, reach: float, c: Color) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = at
	l.omni_range = reach
	l.omni_attenuation = 1.1
	l.light_color = c
	l.light_cull_mask = 0xFFFFF & ~TownBuilding.ROOMS_LAYER
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 20.0
	l.distance_fade_length = 6.0
	add_child(l)
	return l


func _wisp(at: Vector3, size: Vector2, c: Color, thick: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/lily_steam.gdshader")
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("thick", thick)
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 0.1
	var mi := _card(q, m)
	mi.name = "Steam"
	mi.position = at
	add_child(mi)
	return m


# ------------------------------------------------------------- what's in the air

func _drift() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var pink := [Color(1.0, 0.62, 0.72), Color(1.0, 0.74, 0.78), Color(1.0, 0.86, 0.86)]
	var wings := [Color(0.35, 0.62, 1.0), Color(1.0, 0.62, 0.30), Color(0.78, 0.52, 1.0), Color(1.0, 0.55, 0.70)]
	for f: String in FLOORS:
		var list := []      # [middle, custom, colour]
		var up := f == "upper"
		var tree: Vector3 = spots["petals2" if up else "petals"][0]
		var floor_y := UP + 0.02 if up else 0.08
		for i in 34 if up else 20:
			list.append([tree, Color(rng.randf() * 10.0, 0, 3.4 if up else 2.4, tree.y - floor_y), pink[rng.randi() % 3]])
		for i in 90:
			list.append([Vector3(0, UP + 2.0 if up else 1.9, 0), Color(rng.randf() * 10.0, 1, 8.4, 4.2 if up else 3.2), Color(1.0, 0.86, 0.62)])
		for i in 12 if up else 9:
			list.append([Vector3(rng.randf_range(-2.5, 2.5), UP + 2.2 if up else 2.3, rng.randf_range(-2, 2)), Color(rng.randf() * 10.0, 2, 4.0, 1.8),
					Color(1.0, 0.85, 0.35) if i % 3 else Color(0.55, 1.0, 0.75)])
		for i in 3:
			list.append([Vector3(rng.randf_range(-1.0, 1.5), UP + 1.9 if up else 2.35, rng.randf_range(-1, 1.5)), Color(rng.randf() * 10.0, 3, 4.5, 0.9), wings[rng.randi() % 4]])
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		var q := QuadMesh.new()
		q.size = Vector2.ONE
		mm.mesh = q
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, Transform3D(Basis(), list[i][0]))
			mm.set_instance_custom_data(i, list[i][1])
			mm.set_instance_color(i, list[i][2])
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/lily_drift.gdshader")
		_drifting.append(m)
		var mi := MultiMeshInstance3D.new()
		mi.name = "Air_" + f
		mi.multimesh = mm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-4.8, floor_y - 0.1, -4.1), Vector3(9.6, 5.0 if up else 3.7, 8.2))
		mi.visibility_range_end = 20.0
		add_child(mi)
		_pieces[f].append([mi, true])


# ----------------------------------------------------------------- what you hear

var _boil: AudioStreamPlayer3D
var _next := 4.0
var _hush := 0


## The pot and its fire, very quietly. While she brews, BrewStation has its own.
func _sounds() -> void:
	_boil = _bed("boil", spots.cauldron[0], 0.8)
	_bed("fire", spots.fire[0], 0.95)


func _bed(kind: String, where: Vector3, pitch: float) -> AudioStreamPlayer3D:
	var s := Sfx._pick(kind)
	var p := AudioStreamPlayer3D.new()
	if s is AudioStreamOggVorbis:
		s = s.duplicate()
		s.loop = true
	p.stream = s
	p.pitch_scale = pitch
	p.volume_db = -19.0
	p.unit_size = 2.0
	p.max_distance = 9.0
	p.bus = Sfx._bus()
	p.position = where
	add_child(p)
	p.play()
	return p


## Now and then something in the house stirs: a chime, a page, a cup.
func _murmur(delta: float) -> void:
	_boil.volume_db = -22.0 + 7.0 * _bubbling
	_next -= delta
	if _next > 0.0:
		return
	_next = randf_range(7.0, 19.0)
	var all := [["chime", "Mobile", -24.0, 1.3], ["page", "HoverBook", -20.0, 1.0], ["page", "HoverBook2", -20.0, 0.9], ["clink", "Teapot", -26.0, 1.2], ["clink", "Teapot2", -26.0, 1.1]]
	_hush = (_hush + 1 + randi() % (all.size() - 1)) % all.size()
	var e: Array = all[_hush]
	if parts.has(e[1]):
		Sfx.at(self, e[0], (parts[e[1]] as Node3D).global_position, float(e[3]) * randf_range(0.94, 1.06), e[2])
