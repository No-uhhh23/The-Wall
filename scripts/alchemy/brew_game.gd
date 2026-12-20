extends Control
## Brewing one potion by hand, in four short steps:
##   grind   circle the pestle, neither rushing nor dawdling
##   add     drop each ingredient in as the ring closes on the pot
##   simmer  hold to work the bellows and keep the fire in the gold
##   pour    hold to pour, let go at the line
## Mouse only (Space works for the drops, the bellows and the pour).
## start(recipe) ... finished(score 0..1). autoplay plays it well, for tests.

signal finished(score: float)

const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const HerbArt := preload("res://scripts/alchemy/herb_art.gd")
const Sfx := preload("res://scripts/alchemy/alchemy_sfx.gd")
const STEPS := ["grind", "add", "simmer", "pour"]
const SAY := {
	"grind": ["Grind", "Move the mouse in circles. Keep the needle in the gold."],
	"add": ["Add", "Click (or press Space) as the ring closes on the rim."],
	"simmer": ["Simmer", "Hold the mouse (or Space) to work the bellows. Keep the fire in the gold."],
	"pour": ["Pour", "Hold to pour. Let go at the line."],
	"done": ["", ""],
}
const TURNS := 8.0          # times round the mortar
const SIMMER_TIME := 7.5
const RING_TIME := 1.25
const FILL_LINE := 0.82
const STONE := Color(0.62, 0.58, 0.52)
const IRON := Color(0.25, 0.25, 0.28)
const GOLD := Color(1.0, 0.82, 0.45)
const FLASK := [Vector2(30, -176), Vector2(34, -168), Vector2(27, -156), Vector2(27, -96), Vector2(50, -66), Vector2(104, -14),
	Vector2(124, 46), Vector2(108, 102), Vector2(62, 130), Vector2(34, 134)]

var autoplay := false
var step := "done"
var scores: Array[float] = []
var _r: Dictionary = {}
var _col := Color.WHITE
var _things: Array = []      # ids to add, one per kind
var _t := 0.0                # time in this step
var _clock := 0.0
var _turned := 0.0
var _speed := 0.0
var _last_a := NAN
var _angle := 0.0
var _good := 0.0
var _seen := 0.0
var _added := 0
var _ring := 0.0
var _heat := 0.0
var _heat_v := 0.0
var _fill := 0.0
var _poured := false
var _held := false
var _tap := false
var _shake := 0.0
var _flash := 0.0
var _judge := ""
var _judge_t := 0.0
var _sound_t := 0.0
var _bits: Array = []        # [pos, vel, life, max life, colour, size, gravity]
var _fly: Array = []         # [id, t, landed]
var _meshes := {}
var _bench: ColorRect
var _font: Font
var _rest := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bench = ColorRect.new()
	_bench.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bench.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bench.show_behind_parent = true
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/brew_bench.gdshader")
	_bench.material = m
	add_child(_bench)
	_font = UiTheme.font("heading")
	visible = false


func start(id: String) -> void:
	_r = Items.RECIPES[id]
	_col = _r.color
	_things = _r.need.keys()
	scores.clear()
	_bits.clear()
	_fly.clear()
	_fill = 0.0
	_added = 0
	_judge = ""
	visible = true
	_begin("grind")


func _begin(s: String) -> void:
	step = s
	_t = 0.0
	_turned = 0.0
	_good = 0.0
	_seen = 0.0
	_last_a = NAN
	_ring = 0.0
	_heat = 0.15
	_heat_v = 0.0
	_poured = false
	_held = false
	_tap = false
	_rest = 0.0


func _score(v: float) -> void:
	v = clampf(v, 0.0, 1.0)
	scores.append(v)
	_judge = "Perfect" if v >= 0.9 else ("Good" if v >= 0.65 else ("Fair" if v >= 0.4 else "Rough"))
	_judge_t = 1.0
	if v >= 0.65:
		_flash = v
		Sfx.play(self, "chime", 0.8 + v * 0.4, -16.0)
	_rest = 0.9


func total() -> float:
	var s := 0.0
	for v in scores:
		s += v
	return s / maxi(1, scores.size())


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		key(ev.pressed)
		accept_event()


func key(pressed: bool) -> void:
	_held = pressed
	_tap = _tap or pressed


# ------------------------------------------------------------------ playing

func _process(delta: float) -> void:
	if not visible:
		return
	delta = minf(delta, 0.05)
	_clock += delta
	_t += delta
	_sound_t -= delta
	_judge_t = maxf(0.0, _judge_t - delta * 0.9)
	_flash = maxf(0.0, _flash - delta * 1.6)
	_shake = maxf(0.0, _shake - delta * 5.0)
	_move_bits(delta)
	if _rest > 0.0:
		_rest -= delta
		_speed = lerpf(_speed, 0.0, delta * 6.0)
		if _rest <= 0.0:
			_next()
	else:
		match step:
			"grind": _grind(delta)
			"add": _add(delta)
			"simmer": _simmer(delta)
			"pour": _pour(delta)
			"done":
				if _t > 1.9:
					visible = false
					finished.emit(total())
	_tap = false
	var m := _bench.material as ShaderMaterial
	m.set_shader_parameter("aspect", size.x / maxf(1.0, size.y))
	m.set_shader_parameter("heat", _heat if step == "simmer" else (0.35 if step == "add" else 0.0))
	m.set_shader_parameter("tint", Color(_col, _flash * 0.5 if step == "grind" else 0.25 + _flash * 0.75))
	queue_redraw()


func _next() -> void:
	var i := STEPS.find(step)
	if i < STEPS.size() - 1:
		_begin(STEPS[i + 1])
		return
	_begin("done")
	Sfx.play(self, "cork", 1.0, -6.0)
	Sfx.play(self, "chime", 1.0, -8.0)
	_burst(_mid() + Vector2(0, -0.05) * size.y, 46, _col.lightened(0.3), 300.0, 120.0)
	_flash = 1.0


func _mid() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.55)


func _rim() -> Vector2:
	return _mid() + Vector2(0, -78) * (size.y / 720.0)


func _grind(delta: float) -> void:
	var k := size.y / 720.0
	var bowl := _mid() + Vector2(0, -70) * k
	var d := (get_local_mouse_position() - bowl) / Vector2(1.0, 0.55)
	if autoplay:
		d = Vector2.from_angle(_clock * 8.0) * 60.0
	var a := d.angle()
	var moved := 0.0
	if not is_nan(_last_a) and d.length() > 12.0:
		moved = absf(angle_difference(_last_a, a))
	_last_a = a
	_speed = lerpf(_speed, moved / maxf(delta, 0.001) / TAU, 1.0 - exp(-delta * 7.0))   # turns a second
	if moved > 0.001:
		_angle = a
	_turned += minf(moved, TAU * 2.4 * delta) / TAU
	if _turned > 0.5:
		_seen += delta
		_good += delta * clampf(1.6 - absf(_speed - 1.3) / 0.45, 0.0, 1.0)
	if _speed > 0.3 and _sound_t <= 0.0:
		_sound_t = 0.17 / clampf(_speed, 0.5, 2.5)
		Sfx.play(self, "grind", randf_range(0.8, 1.15) + _speed * 0.1, -15.0)
		_burst(bowl + Vector2(cos(_angle) * 60, sin(_angle) * 22) * k, 3, _thing_color(_things.pick_random()), 90.0, 300.0)
	if _turned >= TURNS:
		_score(_good / maxf(_seen, 0.01) * 1.08)


func _add(delta: float) -> void:
	for f: Array in _fly:
		f[1] += delta * 2.6
		if f[1] >= 1.0 and not f[2]:
			f[2] = true
			_shake = 1.0
			Sfx.play(self, "plop", randf_range(0.85, 1.15), -7.0)
			_burst(_rim(), 22, _thing_color(f[0]).lerp(_col, 0.4), 260.0, 620.0)
	_fly = _fly.filter(func(f: Array) -> bool: return f[1] < 1.0)
	if _added >= _things.size():
		if _fly.is_empty():
			_score(_good / _things.size())
		return
	_ring += delta / RING_TIME
	if _tap or (autoplay and _ring >= 0.985):
		if _ring > 0.35:
			_drop(clampf(1.15 - absf(_ring - 1.0) / 0.2, 0.0, 1.0))
	elif _ring > 1.22:
		_drop(0.0)


func _drop(v: float) -> void:
	_good += v
	_judge = "Perfect" if v >= 0.9 else ("Good" if v > 0.5 else "Off the beat")
	_judge_t = 0.8
	_fly.append([_things[_added], 0.0, false])
	_added += 1
	_ring = -0.35


func _zone() -> float:
	return clampf(float(_r.heat) + sin(_t * 1.1) * 0.07 + sin(_t * 0.47 + 1.0) * 0.05, 0.16, 0.86)


func _simmer(delta: float) -> void:
	var on := _held
	if autoplay:
		on = _heat + _heat_v * 0.25 < _zone()
	_heat_v += (1.5 if on else -1.1) * delta
	_heat_v *= exp(-delta * 2.2)
	_heat += _heat_v * delta
	if _heat < 0.0 or _heat > 1.0:
		_heat = clampf(_heat, 0.0, 1.0)
		_heat_v = 0.0
	if _t > 1.8:
		_seen += delta
		if absf(_heat - _zone()) < 0.1:
			_good += delta
	if _sound_t <= 0.0:
		_sound_t = randf_range(0.1, 0.4) / (0.5 + _heat)
		Sfx.play(self, "bubble", randf_range(0.6, 1.5), -19.0)
		_bits.append([_rim() + Vector2(randf_range(-90, 90) * size.y / 720.0, 4), Vector2(randf_range(-12, 12), -70), 1.1, 1.1,
			Color(_col.lightened(0.5), 0.35), randf_range(8, 20), -20.0])
	if _t >= SIMMER_TIME + 1.8:
		_score(_good / _seen * 1.1)


func _pouring() -> bool:
	return _rest <= 0.0 and step == "pour" and ((_t > 0.3 and _fill < FILL_LINE - 0.012) if autoplay else _held)


func _pour(delta: float) -> void:
	var on := _pouring()
	if on:
		_poured = true
		_fill += delta * (0.26 + _fill * 0.16)   # the neck fills faster
		if _sound_t <= 0.0:
			_sound_t = 0.16
			Sfx.play(self, "pour", 0.8 + _fill * 0.9, -12.0)
	if _fill >= 1.0:
		_burst(_mid() + Vector2(0, -0.22) * size.y, 26, _col, 240.0, 700.0)
		_score(0.15)
	elif _poured and not on and _fill > 0.12:
		_score(1.12 - absf(_fill - FILL_LINE) / 0.2)


func _thing_color(id: String) -> Color:
	return Items.HERBS[id].color if Items.HERBS.has(id) else Color(0.75, 0.68, 0.55)


func _burst(at: Vector2, n: int, col: Color, speed: float, grav: float) -> void:
	for i in n:
		var v := Vector2.from_angle(randf_range(-PI, 0.0)) * randf_range(0.3, 1.0) * speed
		var l := randf_range(0.4, 0.95)
		_bits.append([at, v, l, l, col.darkened(randf() * 0.25), randf_range(2.0, 5.5), grav])


func _move_bits(delta: float) -> void:
	for b: Array in _bits:
		b[1].y += b[6] * delta
		b[0] += b[1] * delta
		b[2] -= delta
	_bits = _bits.filter(func(b: Array) -> bool: return b[2] > 0.0)


# ------------------------------------------------------------------ drawing

## A turned shape (pot, bowl, bottle) seen a little from above: profile is
## [half width, y] from top to bottom, lit from the upper left. One mesh each.
func _turned_mesh(id: String, profile: Array, col: Color, shine: float, alpha := 1.0, tilt := 0.2) -> ArrayMesh:
	if _meshes.has(id):
		return _meshes[id]
	const N := 28
	var smooth := PackedVector2Array()
	for i in profile.size() - 1:
		var p0: Vector2 = profile[maxi(i - 1, 0)]
		var p1: Vector2 = profile[i]
		var p2: Vector2 = profile[i + 1]
		var p3: Vector2 = profile[mini(i + 2, profile.size() - 1)]
		for j in 5:
			smooth.append(p1.cubic_interpolate(p2, p0, p3, j / 5.0))
	smooth.append(profile[-1])
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var lamp := Vector3(-0.55, -0.55, 0.63)
	for i in smooth.size():
		var p := smooth[i]
		var dn := smooth[mini(i + 1, smooth.size() - 1)] - smooth[maxi(i - 1, 0)]
		var ny := -dn.x / maxf(dn.length(), 0.01)      # faces up where it widens downwards
		var band := rng.randf_range(-0.035, 0.035)
		for j in N + 1:
			var u := -cos(PI * j / N)
			var front := sqrt(maxf(0.0, 1.0 - u * u))
			var n := Vector3(u * sqrt(1.0 - ny * ny * 0.8), ny, front).normalized()
			var spec := pow(maxf(0.0, n.dot(Vector3(-0.42, -0.4, 0.81))), 26.0) * shine
			var lit := 0.26 + 0.95 * maxf(0.0, n.dot(lamp)) + band + rng.randf_range(-0.02, 0.02) + pow(1.0 - front, 3.0) * 0.18
			var c := Color(col.r * lit, col.g * lit, col.b * lit).lerp(Color(1.0, 0.95, 0.85), clampf(spec, 0.0, 0.9))
			c.a = minf(1.0, alpha + (1.0 - alpha) * (pow(1.0 - front, 2.0) * 0.5 + clampf(spec, 0.0, 0.8)))
			verts.append(Vector3(p.x * u, p.y + front * p.x * tilt, 0))
			cols.append(c)
	for i in smooth.size() - 1:
		for j in N:
			var a := i * (N + 1) + j
			idx.append_array(PackedInt32Array([a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	_meshes[id] = m
	return m


func _ellipse(c: Vector2, rx: float, ry: float, col: Color, wobble := 0.0) -> void:
	var pts := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry) * (1.0 + wobble * sin(a * 5.0 + _clock * 4.0)))
	draw_colored_polygon(pts, col)


func _arc(c: Vector2, rx: float, ry: float, col: Color, w: float, a0 := 0.0, a1 := TAU) -> void:
	var pts := PackedVector2Array()
	for i in 49:
		var a := lerpf(a0, a1, i / 48.0)
		pts.append(c + Vector2(cos(a) * rx, sin(a) * ry))
	draw_polyline(pts, col, w, true)


func _dot(c: Vector2, r: float, col: Color) -> void:
	draw_circle(c, r, col, true, -1.0, true)


func _text(at: Vector2, s: String, px: int, col: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string_outline(_font, at - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 8, Color(0.05, 0.03, 0.02, col.a * 0.8))
	draw_string(_font, at - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _draw() -> void:
	if _r.is_empty():
		return
	var k := size.y / 720.0
	var c := _mid() + Vector2(randf_range(-1, 1), randf_range(-1, 1)) * _shake * 4.0 * k
	match step:
		"grind": _draw_mortar(c, k)
		"add", "simmer": _draw_pot(c, k)
		"pour", "done": _draw_bottle(c, k)
	for b: Array in _bits:
		_dot(b[0], b[5] * k, Color(b[4], b[4].a * clampf(b[2] / b[3] * 1.6, 0.0, 1.0)))
	_text(Vector2(size.x * 0.5, 62 * k), String(_r.name), int(30 * k), GOLD)
	if step != "done":
		_text(Vector2(size.x * 0.5, 100 * k), SAY[step][1], int(19 * k), Color(0.95, 0.9, 0.8))
	for i in STEPS.size():
		var p := Vector2(size.x * 0.5 + (i - 1.5) * 96 * k, size.y - 30 * k)
		var now: bool = STEPS[i] == step
		var past := i < scores.size()
		_dot(p + Vector2(0, -28 * k), 8 * k, _col if past else Color(0.1, 0.07, 0.05))
		draw_arc(p + Vector2(0, -28 * k), 10 * k, 0, TAU, 24, GOLD if now or past else Color(0.5, 0.42, 0.3), 2.0 * k, true)
		_text(p, SAY[STEPS[i]][0], int(15 * k), GOLD if now else Color(0.75, 0.68, 0.56))
	if _judge_t > 0.0 and _judge != "":
		_text(Vector2(size.x * 0.5, size.y * 0.26 - (1.0 - _judge_t) * 30 * k), _judge, int(38 * k), Color(GOLD, minf(1.0, _judge_t * 2.0)))


## An upright copper tube with a gold band and a needle.
func _gauge(at: Vector2, long: float, v: float, zone: float, half: float, k: float) -> void:
	var w := 13.0 * k
	draw_rect(Rect2(at.x - w - 4 * k, at.y - long - 4 * k, w * 2 + 8 * k, long + 8 * k), Color(0.42, 0.24, 0.13))
	draw_rect(Rect2(at.x - w, at.y - long, w * 2, long), Color(0.07, 0.05, 0.05))
	for i in 24:
		draw_rect(Rect2(at.x - w, at.y - long * (i + 1) / 24.0, w * 2, long / 24.0), Color(Color(0.25, 0.3, 0.5).lerp(Color(0.85, 0.2, 0.08), i / 23.0), 0.5))
	var z1 := at.y - long * clampf(zone + half, 0.0, 1.0)
	var z0 := at.y - long * clampf(zone - half, 0.0, 1.0)
	draw_rect(Rect2(at.x - w, z1, w * 2, z0 - z1), Color(1.0, 0.85, 0.4, 0.95 if absf(v - zone) < half else 0.55))
	var y := at.y - long * clampf(v, 0.0, 1.0)
	draw_line(Vector2(at.x - w, y), Vector2(at.x + w, y), Color.WHITE, 3.0 * k, true)
	draw_colored_polygon(PackedVector2Array([Vector2(at.x + w + 3 * k, y), Vector2(at.x + w + 23 * k, y - 10 * k), Vector2(at.x + w + 23 * k, y + 10 * k)]), Color(0.98, 0.95, 0.88))


func _draw_mortar(c: Vector2, k: float) -> void:
	_ellipse(c + Vector2(14, 152) * k, 190 * k, 36 * k, Color(0, 0, 0, 0.4))
	var top := c + Vector2(0, -70) * k
	var done := clampf(_turned / TURNS, 0.0, 1.0)
	_ellipse(top, 158 * k, 50 * k, STONE.lightened(0.12))
	_ellipse(top + Vector2(0, 4) * k, 140 * k, 42 * k, STONE.darkened(0.62))
	# what is in the bowl goes from whole to paste
	_ellipse(top + Vector2(0, 14) * k, 112 * k, 28 * k, _col.darkened(0.45).lerp(_col.darkened(0.1), done), 0.02)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in 34:
		var a := rng.randf() * TAU + _turned * 0.8 * rng.randf()
		var d := sqrt(rng.randf())
		var at := top + Vector2(cos(a) * 100 * d, 12 + sin(a) * 22 * d) * k
		var s := lerpf(16.0, 3.0, clampf(done * 1.3 + rng.randf() * 0.2, 0.0, 1.0)) * k
		HerbArt._leaf(self, at, at + Vector2.from_angle(rng.randf() * TAU) * s * 1.6, s * 0.4,
			_thing_color(_things[i % _things.size()]).lerp(_col, done * 0.7).darkened(rng.randf() * 0.3))
	var tip := top + Vector2(cos(_angle) * 72, 12 + sin(_angle) * 20) * k
	var hand := tip + Vector2(70 + cos(_angle) * 34, -215 + sin(_angle) * 14) * k
	draw_set_transform(tip, (hand - tip).angle() + PI / 2, Vector2(k, k))
	draw_mesh(_turned_mesh("pestle", [Vector2(5, -228), Vector2(17, -220), Vector2(19, -200), Vector2(12, -170), Vector2(12, -70),
		Vector2(19, -32), Vector2(24, -10), Vector2(17, 4), Vector2(4, 9)], STONE.lightened(0.15), 0.5, 1.0, 0.1), null)
	draw_set_transform(c, 0.0, Vector2(k, k))
	draw_mesh(_turned_mesh("mortar", [Vector2(158, -70), Vector2(163, -58), Vector2(150, -40), Vector2(146, 10), Vector2(126, 62),
		Vector2(88, 94), Vector2(80, 104), Vector2(102, 122), Vector2(106, 134)], STONE, 0.25, 1.0, 0.3), null)
	draw_set_transform(Vector2.ZERO)
	_arc(top, 152 * k, 47 * k, STONE.lightened(0.35), 3.0 * k, 0.15, PI - 0.15)
	_gauge(c + Vector2(330, 120) * k, 250 * k, _speed / 2.6, 0.5, 0.14, k)
	_arc(top, 196 * k, 76 * k, Color(0, 0, 0, 0.35), 8 * k)
	_arc(top, 196 * k, 76 * k, GOLD, 5 * k, -PI / 2, -PI / 2 + TAU * maxf(done, 0.002))


func _draw_pot(c: Vector2, k: float) -> void:
	_ellipse(c + Vector2(10, 168) * k, 230 * k, 42 * k, Color(0, 0, 0, 0.5))
	var fire := _heat if step == "simmer" else 0.3
	for layer in 3:
		for i in 13:
			var x := (i - 6) * 31.0
			var f := 0.6 + 0.4 * sin(_clock * (9.0 + i % 4) + i * 2.1 + layer)
			var h: float = (80.0 + 150.0 * fire) * f * (1.0 - absf(x) / 330.0) * [1.0, 0.7, 0.42][layer]
			var col: Color = [Color(0.85, 0.22, 0.05, 0.75), Color(1.0, 0.5, 0.1, 0.85), Color(1.0, 0.86, 0.45, 0.95)][layer]
			var foot := c + Vector2(x, 176) * k
			HerbArt._leaf(self, foot, foot + Vector2(sin(_clock * 6.0 + i) * 9.0, -h) * k, (21.0 - layer * 5.0) * k, col)
	for i in 5:
		var a := c + Vector2(-140 + i * 52, 172 + (i % 2) * 8) * k
		var b := a + Vector2(80, (-1 if i % 2 else 1) * 12) * k
		draw_line(a, b, Color(0.13, 0.07, 0.05), 20 * k, true)
		draw_line(a + Vector2(0, -6) * k, b + Vector2(0, -6) * k, Color(0.5, 0.17, 0.05).lerp(Color(1.0, 0.5, 0.1), fire), 4 * k, true)
	draw_set_transform(c, 0.0, Vector2(k, k))
	draw_mesh(_turned_mesh("pot", [Vector2(172, -84), Vector2(180, -74), Vector2(160, -58), Vector2(170, -20), Vector2(182, 30),
		Vector2(162, 86), Vector2(110, 124), Vector2(60, 134)], IRON, 0.5, 1.0, 0.26), null)
	draw_set_transform(Vector2.ZERO)
	var top := _rim() + (c - _mid())
	_ellipse(top, 172 * k, 46 * k, IRON.lightened(0.18))
	_ellipse(top + Vector2(0, 4) * k, 154 * k, 38 * k, IRON.darkened(0.6))
	var mixed := float(_added) / maxi(1, _things.size()) if step == "add" else 1.0
	var liquid := Color(0.3, 0.36, 0.34).lerp(_col, mixed * 0.9)
	_ellipse(top + Vector2(0, 12) * k, 142 * k, 30 * k, liquid.darkened(0.3), 0.012)
	_ellipse(top + Vector2(-12, 10) * k, 112 * k, 20 * k, liquid, 0.03)
	_ellipse(top + Vector2(-42, 5) * k, 42 * k, 6 * k, Color(liquid.lightened(0.55), 0.55), 0.06)
	for i in 9:
		var ph := fposmod(_clock * (0.5 + fire) + i * 0.37, 1.0)
		var at := top + Vector2(sin(i * 4.1) * 112, 12 + cos(i * 2.7) * 17) * k
		draw_arc(at, (3.0 + 10.0 * ph) * k, 0, TAU, 18, Color(liquid.lightened(0.5), 1.0 - ph), 2.0 * k, true)
	_arc(top, 166 * k, 43 * k, Color(0.75, 0.72, 0.7, 0.7), 3.0 * k, 0.2, PI - 0.6)
	if step == "simmer":
		_gauge(c + Vector2(330, 120) * k, 250 * k, _heat, _zone(), 0.1, k)
		_arc(top, 210 * k, 74 * k, Color(0, 0, 0, 0.35), 8 * k)
		_arc(top, 210 * k, 74 * k, GOLD, 5 * k, -PI / 2, -PI / 2 + TAU * clampf(_t / (SIMMER_TIME + 1.8), 0.002, 1.0))
		return
	# the ingredients laid out on the left, and the one in the air
	for i in _things.size():
		var at := c + _tray(i) * k
		var gone := i < _added
		_ellipse(at + Vector2(0, 26) * k, 46 * k, 14 * k, Color(0, 0, 0, 0.35))
		_ellipse(at + Vector2(0, 20) * k, 46 * k, 14 * k, Color(0.5, 0.36, 0.22))
		_ellipse(at + Vector2(0, 17) * k, 38 * k, 10 * k, Color(0.3, 0.2, 0.12))
		if not gone:
			_thing(_things[i], at + Vector2(0, -8) * k, 72 * k * (1.12 if i == _added else 1.0))
		if i == _added:
			_arc(at + Vector2(0, 20) * k, 54 * k, 19 * k, GOLD, 3 * k)
		_text(at + Vector2(0, 54) * k, "%s x%d" % [PlayerData.item(StringName(_things[i])).name, int(_r.need[_things[i]])], int(14 * k), Color(0.9, 0.84, 0.72, 0.4 if gone else 1.0))
	for f: Array in _fly:
		var p: Vector2 = (c + _tray(_things.find(f[0])) * k).lerp(top, f[1]) + Vector2(0, -190 * sin(f[1] * PI)) * k
		_thing(f[0], p, 70 * k * (1.0 - f[1] * 0.35))
	if _added < _things.size() and _ring > 0.0:
		var s := lerpf(2.3, 1.0, _ring)
		var near := clampf(1.0 - absf(_ring - 1.0) / 0.15, 0.0, 1.0)
		_arc(top, 166 * k, 43 * k, Color(1, 1, 1, 0.5), 3 * k)
		_arc(top, 166 * k * s, 43 * k * s, GOLD.lerp(Color.WHITE, near), (4 + near * 5) * k)


func _tray(i: int) -> Vector2:
	return Vector2(-400, (i - (_things.size() - 1) * 0.5) * 116)


func _thing(id: String, at: Vector2, s: float) -> void:
	if Items.HERBS.has(id):
		HerbArt.draw_herb(self, id, at, s)
		return
	var tex := ItemGlyph._icon(String(PlayerData.item(StringName(id)).get("icon", "")))
	if tex:
		draw_texture_rect(tex, Rect2(at - Vector2(s, s) * 0.5, Vector2(s, s)), false)
	else:
		_ellipse(at, s * 0.3, s * 0.26, _thing_color(id), 0.04)


## Half width of the flask at height y (its own units).
func _flask_w(y: float) -> float:
	for i in FLASK.size() - 1:
		if y <= FLASK[i + 1].y:
			return cubic_interpolate(FLASK[i].x, FLASK[i + 1].x, FLASK[maxi(i - 1, 0)].x, FLASK[mini(i + 2, FLASK.size() - 1)].x,
				clampf((y - FLASK[i].y) / (FLASK[i + 1].y - FLASK[i].y), 0.0, 1.0))
	return FLASK[-1].x


func _draw_bottle(c: Vector2, k: float) -> void:
	var done := step == "done"
	var g := maxf(_flash, 0.55 if done else 0.0)
	if g > 0.0:
		for i in 7:
			_dot(c + Vector2(0, 30) * k, (130 + i * 26) * k, Color(_col, 0.06 * g))
	_ellipse(c + Vector2(12, 146) * k, 140 * k, 26 * k, Color(0, 0, 0, 0.45))
	# the liquid: slices of the flask up to the fill height
	const BOTTOM := 128.0
	var level := lerpf(BOTTOM, -150.0, clampf(_fill, 0.0, 1.0))
	if _fill > 0.005:
		const ROWS := 26
		var edge := PackedVector2Array()
		var tones := PackedColorArray()
		var back := PackedVector2Array()
		var back_tones := PackedColorArray()
		for i in ROWS + 1:
			var f := float(i) / ROWS
			var y := lerpf(level, BOTTOM, f)
			var w := maxf(4.0, _flask_w(y) - 8.0)
			var shade := _col.lightened(0.18 * (1.0 - f)).darkened(0.3 * f)
			edge.append(c + Vector2(-w, y) * k)
			tones.append(shade.lightened(0.15))
			back.append(c + Vector2(w, y) * k)
			back_tones.append(shade.darkened(0.35))
		back.reverse()
		back_tones.reverse()
		edge.append_array(back)
		tones.append_array(back_tones)
		draw_polygon(edge, tones)
		var top_w := maxf(4.0, _flask_w(level) - 8.0)
		_ellipse(c + Vector2(0, level) * k, top_w * k, top_w * 0.2 * k, _col.lightened(0.4), 0.01)
		for i in 12:
			var y := lerpf(BOTTOM - 8.0, level + 4.0, fposmod(_clock * 0.35 + i * 0.29, 1.0))
			_dot(c + Vector2(sin(i * 3.3 + _clock) * maxf(0.0, _flask_w(y) - 20.0) * 0.8, y) * k, (2.0 + i % 3) * k, Color(_col.lightened(0.6), 0.6))
	draw_set_transform(c, 0.0, Vector2(k, k))
	draw_mesh(_turned_mesh("flask", FLASK, Color(0.75, 0.88, 0.86), 1.3, 0.1, 0.16), null)
	draw_set_transform(Vector2.ZERO)
	_arc(c + Vector2(0, -174) * k, 30 * k, 7 * k, Color(0.9, 0.97, 0.95, 0.8), 3 * k)
	_arc(c + Vector2(-58, 30) * k, 26 * k, 62 * k, Color(1, 1, 1, 0.4), 7 * k, PI * 0.95, PI * 1.45)
	if done:
		draw_set_transform(c + Vector2(0, -178 - 120 * maxf(0.0, 0.25 - _t)) * k, 0.0, Vector2(k, k))
		draw_mesh(_turned_mesh("cork", [Vector2(27, -26), Vector2(29, -20), Vector2(25, 14), Vector2(22, 22)], Color(0.72, 0.52, 0.32), 0.1, 1.0, 0.22), null)
		_ellipse(Vector2(0, -26), 27, 6, Color(0.82, 0.63, 0.4))
		draw_set_transform(Vector2.ZERO)
		for i in 3:
			_arc(c + Vector2(0, -116 + i * 5) * k, 29 * k, 6 * k, Color(0.75, 0.62, 0.4), 3 * k, 0.0, PI)
		HerbArt.draw_herb(self, _things[0], c + Vector2(34, -86) * k, 64 * k)
		var q := 2 if total() >= Items.FLAWLESS else (1 if total() >= Items.FINE else 0)
		_text(c + Vector2(0, 205) * k, Items.QUALITY[q], int(34 * k), GOLD if q > 0 else Color(0.75, 0.72, 0.66))
		return
	var line_y := lerpf(BOTTOM, -150.0, FILL_LINE)
	var line_w := _flask_w(line_y) + 26.0
	draw_dashed_line(c + Vector2(-line_w, line_y) * k, c + Vector2(line_w, line_y) * k, GOLD, 3 * k, 8 * k)
	_text(c + Vector2(line_w + 34, line_y + 6) * k, "fill", int(16 * k), GOLD)
	# the ladle above, and the stream
	var lip := c + Vector2(6, -214) * k
	var tip := -0.3 if _pouring() else 0.0
	draw_set_transform(lip, tip, Vector2(k, k))
	draw_line(Vector2(84, -14), Vector2(330, -80), Color(0.3, 0.18, 0.1), 15, true)
	draw_mesh(_turned_mesh("ladle", [Vector2(62, -34), Vector2(64, -28), Vector2(54, 4), Vector2(26, 22), Vector2(6, 25)], Color(0.72, 0.42, 0.24), 0.9, 1.0, 0.28), null, Transform2D(0.0, Vector2(54, 0)))
	_ellipse(Vector2(54, -34), 56, 13, _col)
	draw_set_transform(Vector2.ZERO)
	if _pouring():
		var from := lip + Vector2(-6, -14) * k
		var to := c + Vector2(0, level) * k
		draw_line(from, to, _col.darkened(0.1), (11 + sin(_clock * 30.0) * 1.5) * k, true)
		draw_line(from + Vector2(-2, 0) * k, to + Vector2(-2, 0) * k, _col.lightened(0.45), 3 * k, true)
