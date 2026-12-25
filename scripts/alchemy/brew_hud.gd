extends Control
## The gauges and words over Lily's station while she brews. It only reads
## brew_station.gd and draws; the game itself is there.

const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const Brewing := preload("res://scripts/alchemy/brewing.gd")
const Bottles := preload("res://scripts/alchemy/bottles.gd")
const NAMES := {"grind": "Grind", "add": "Add", "simmer": "Simmer", "stir": "Stir", "pour": "Pour"}
const HOW := {
	"grind": "Move the pestle in circles, not too fast, not too slow",
	"add": "{Click} as the ring of light meets the rim",
	"simmer": "Hold to squeeze the bellows. Keep the fire in the gold",
	"stir": "Keep the spoon on the light",
	"pour": "Hold to pour. Let go at the line",
}
const GOLD := Color(1.0, 0.82, 0.45)
const PALE := Color(0.97, 0.93, 0.84)
const DARK := Color(0.07, 0.05, 0.06, 0.72)

var station: Node3D
var _head: Font
var _body: Font
var _in_gold := 0.0
var _said := ""
var _said_t := 0.0
var _ask: PanelContainer


func _ready() -> void:
	name = "BrewHud"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_head = UiTheme.font("heading")
	_body = UiTheme.font("body")
	visible = false
	_build_ask()


## Lily's own words at the bench, along the bottom.
func say(words: String) -> void:
	_said = words
	_said_t = 3.4


func _build_ask() -> void:
	_ask = UiTheme.panel("Card")
	_ask.set_anchors_preset(Control.PRESET_CENTER)
	_ask.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_ask.grow_vertical = Control.GROW_DIRECTION_BOTH
	_ask.visible = false
	var v := UiTheme.vbox(14)
	v.custom_minimum_size.x = 420
	_ask.add_child(v)
	var t := UiTheme.label("Leave this brew?", "Heading")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var l := UiTheme.label("What is in the pot already is lost.", "Italic")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	var h := UiTheme.hbox(14)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	var stay := UiTheme.button("Keep brewing", "PrimaryButton")
	stay.pressed.connect(func() -> void:
		station.asking = false
		station._show_mouse())
	var go := UiTheme.button("Leave it", "GhostButton")
	go.pressed.connect(func() -> void: station.leave_early())
	h.add_child(stay)
	h.add_child(go)
	v.add_child(h)
	add_child(_ask)


func _process(delta: float) -> void:
	if not visible:
		return
	_in_gold = move_toward(_in_gold, 1.0 if station.in_gold else 0.0, delta * 7.0)
	_said_t = maxf(0.0, _said_t - delta)
	if _ask.visible != station.asking:
		_ask.visible = station.asking
		if _ask.visible:
			(_ask.find_children("*", "Button", true, false)[0] as Button).grab_focus()


# ------------------------------------------------------------------ small things

func _text(at: Vector2, s: String, px: int, col: Color, font: Font = null, left := false) -> void:
	if font == null:
		font = _head
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at if left else at - Vector2(w * 0.5, 0)
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, maxi(4, px / 5), Color(0.06, 0.035, 0.03, col.a * 0.8))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _lines(s: String, px: int, wide: float) -> Array:
	var out := [""]
	for word in s.split(" "):
		var more: String = word if out[-1] == "" else out[-1] + " " + word
		if out[-1] != "" and _body.get_string_size(more, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > wide:
			out.append("   " + word)
		else:
			out[-1] = more
	return out


func _shade(y0: float, y1: float, a0: float, a1: float) -> void:
	var top := Color(0.05, 0.03, 0.04, a0)
	var low := Color(0.05, 0.03, 0.04, a1)
	draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(size.x, y0), Vector2(size.x, y1), Vector2(0, y1)]), PackedColorArray([top, top, low, low]))


func _at(p: Vector3) -> Vector2:
	return station.cam.unproject_position(p)


## A level circle in the world as a line on the screen.
func _circle(mid: Vector3, r: float, col: Color, w: float, from := 0.0, to := TAU) -> void:
	if col.a < 0.01 or absf(to - from) < 0.01:
		return
	var pts := PackedVector2Array()
	for i in 65:
		var a := lerpf(from, to, i / 64.0)
		pts.append(_at(mid + station.global_basis * Vector3(cos(a) * r, 0, sin(a) * r)))
	draw_polyline(pts, col, w, true)


func _star(c: Vector2, r: float, col: Color, filled: bool) -> void:
	var pts := PackedVector2Array()
	for i in 11:
		pts.append(c + Vector2.from_angle(-PI / 2 + i * PI / 5.0) * (r if i % 2 == 0 else r * 0.44))
	if filled:
		draw_colored_polygon(pts.slice(0, 10), col)
	draw_polyline(pts, col, 1.6, true)


## Pace or fire: a half dial with a band of gold to stay in.
func _dial(c: Vector2, r: float, k: float, low: String, high: String) -> void:
	const A0 := PI * 0.86
	const A1 := PI * 2.14
	var on := _in_gold
	draw_circle(c, r * 1.2, Color(DARK, 0.5), true, -1.0, true)
	draw_arc(c, r, A0, A1, 60, Color(0.05, 0.03, 0.05, 0.9), 17 * k, true)
	for i in 30:
		var f := i / 29.0
		draw_arc(c, r, lerpf(A0, A1, f), lerpf(A0, A1, minf(1.0, f + 0.036)), 3, Color(Color(0.3, 0.42, 0.62).lerp(Color(0.8, 0.27, 0.13), f), 0.55), 11 * k)
	var z0 := lerpf(A0, A1, clampf(station.zone - station.zone_half, 0.0, 1.0))
	var z1 := lerpf(A0, A1, clampf(station.zone + station.zone_half, 0.0, 1.0))
	draw_arc(c, r, z0, z1, 24, Color(1.0, 0.8, 0.36, 0.72 + 0.28 * on), (12 + 4 * on) * k, true)
	if on > 0.0:
		draw_arc(c, r, z0, z1, 24, Color(1.0, 0.9, 0.6, 0.25 * on), 26 * k, true)
	var a := lerpf(A0, A1, clampf(station.needle, 0.0, 1.0))
	var tip := c + Vector2.from_angle(a) * (r + 3 * k)
	var side := Vector2.from_angle(a + PI / 2) * 4.5 * k
	draw_colored_polygon(PackedVector2Array([c + side, tip, c - side]), PALE.lerp(GOLD, on))
	draw_circle(c, 8 * k, Color(0.85, 0.66, 0.3), true, -1.0, true)
	draw_circle(c, 4 * k, Color(0.2, 0.13, 0.08), true, -1.0, true)
	_text(c + Vector2.from_angle(A0) * r + Vector2(0, 26 * k), low, int(14 * k), Color(PALE, 0.8), _body)
	_text(c + Vector2.from_angle(A1) * r + Vector2(0, 26 * k), high, int(14 * k), Color(PALE, 0.8), _body)


# ------------------------------------------------------------------- the picture

func _draw() -> void:
	if station == null or not station.busy or station.step == "" or not is_instance_valid(station.cam):
		return
	var k := size.y / 720.0
	var s: String = station.step
	var rec: Dictionary = Items.RECIPES[station.recipe]
	var ready: bool = station._view_t > 0.6
	# soft shade behind the words, top and bottom
	_shade(0.0, 62 * k, 0.78, 0.6)
	_shade(62 * k, 150 * k, 0.6, 0.0)
	_shade(size.y - 150 * k, size.y - 60 * k, 0.0, 0.6)
	_shade(size.y - 60 * k, size.y, 0.6, 0.78)
	if s == "done":
		_draw_done(k, rec)
		return
	_text(Vector2(size.x * 0.5, 44 * k), rec.name if station.batch == 1 else "%s  x%d" % [rec.name, station.batch], int(28 * k), (rec.color as Color).lerp(PALE, 0.55))
	_text(Vector2(size.x * 0.5, 74 * k), Controls.fill(HOW[s]), int(19 * k), Color(PALE, 0.95), _body)
	if ready:
		match s:
			"grind": _draw_grind(k)
			"add": _draw_add(k, rec)
			"simmer": _draw_simmer(k)
			"stir": _draw_stir(k)
			"pour": _draw_pour(k)
	_draw_steps(k, rec)
	if station.judge_t > 0.0 and station.judge != "":
		var a := minf(1.0, station.judge_t * 2.2)
		var up: float = (1.0 - station.judge_t) * 26 * k
		_text(Vector2(size.x * 0.5, size.y * 0.24 - up), station.judge, int(40 * k), Color(GOLD if station.judge in ["Perfect", "Lovely", "Good"] else Color(0.82, 0.78, 0.74), a))
	if _said_t > 0.0:
		_text(Vector2(size.x * 0.5, size.y - 92 * k), "\"%s\"" % _said, int(20 * k), Color(PALE, minf(1.0, _said_t)), UiTheme.font("italic"))
	_text(Vector2(24 * k, size.y - 22 * k), "Esc   leave the brew", int(14 * k), Color(PALE, 0.55), _body, true)


func _draw_steps(k: float, rec: Dictionary) -> void:
	var n: int = station.steps.size()
	var y := size.y - 44 * k
	var gap := 104.0 * k
	var x0 := size.x * 0.5 - (n - 1) * 0.5 * gap
	draw_line(Vector2(x0, y), Vector2(x0 + (n - 1) * gap, y), Color(0.85, 0.66, 0.3, 0.35), 2 * k, true)
	for i in n:
		var p := Vector2(x0 + i * gap, y)
		var past: bool = i < station.scores.size()
		var now: bool = station.steps[i] == station.step
		draw_circle(p, 11 * k, Color(0.07, 0.05, 0.06), true, -1.0, true)
		if past:
			draw_circle(p, 9 * k * (0.45 + 0.55 * float(station.scores[i])), rec.color, true, -1.0, true)
			if float(station.scores[i]) >= 0.93:
				_star(p, 7 * k, Color(1, 0.97, 0.85), true)
		draw_arc(p, 11 * k, 0, TAU, 30, GOLD if now or past else Color(0.6, 0.5, 0.35, 0.7), 2 * k, true)
		_text(p + Vector2(0, 30 * k), NAMES[station.steps[i]], int(15 * k), GOLD if now else Color(PALE, 0.7), _body)


func _side(k: float) -> Vector2:
	return Vector2(size.x * 0.5 + minf(360 * k, size.x * 0.32), size.y * 0.52)


func _draw_grind(k: float) -> void:
	var m: Vector3 = station.home.mortar_spot + Vector3(0, 0.012, 0)
	var r: float = station.home.mortar_radius * 1.55
	_circle(m, r, Color(0.05, 0.03, 0.05, 0.45), 9 * k)
	_circle(m, r, GOLD.lerp(Color(1, 0.97, 0.85), _in_gold * 0.6), 5 * k, -PI / 2, -PI / 2 + TAU * station.progress)
	_dial(_side(k), 74 * k, k, "slow", "fast")


func _draw_add(k: float, rec: Dictionary) -> void:
	for i in station.things.size():
		var id: String = station.things[i]
		if i == station.added:
			_text(_at(station.tray(i) + Vector3(0, 0.13, 0)) - Vector2(0, 18 * k), "%s  x%d" % [PlayerData.item(StringName(id)).name, int(rec.need[id]) * station.batch], int(21 * k), Color(1.0, 0.93, 0.74), _body)
	var c: Vector3 = station.home.cauldron + Vector3(0, 0.035, 0)
	var r: float = station.home.cauldron_radius
	if station.added < station.things.size() and station.ring > 0.0:
		var near := clampf(1.0 - absf(station.ring - 1.0) / 0.14, 0.0, 1.0)
		_circle(c, r, Color(1, 1, 1, 0.35 + 0.4 * near), (3 + 3 * near) * k)
		var s := lerpf(2.0, 1.0, station.ring)
		_circle(c, r * maxf(0.2, s), Color(GOLD.lerp(Color.WHITE, near), minf(1.0, station.ring * 3.0)), (4 + 4 * near) * k)


func _draw_simmer(k: float) -> void:
	_dial(_side(k), 80 * k, k, "cold", "fierce")
	var c: Vector3 = station.home.cauldron + Vector3(0, 0.035, 0)
	_circle(c, station.home.cauldron_radius * 1.16, Color(0.05, 0.03, 0.05, 0.4), 8 * k)
	_circle(c, station.home.cauldron_radius * 1.16, GOLD, 4.5 * k, -PI / 2, -PI / 2 + TAU * station.progress)


func _draw_stir(k: float) -> void:
	var c: Vector3 = station.home.cauldron + Vector3(0, 0.03, 0)
	var r: float = station.home.cauldron_radius
	_circle(c, r * 0.82 * 0.66, Color(1, 0.95, 0.8, 0.18), 3 * k)
	var m := _at(station._light_mote.global_position)
	draw_arc(m, (24 + 5 * _in_gold) * k, 0, TAU, 34, Color(GOLD, 0.5 + 0.5 * _in_gold), (2 + 2 * _in_gold) * k, true)
	_circle(c, r * 1.16, Color(0.05, 0.03, 0.05, 0.4), 8 * k)
	_circle(c, r * 1.16, GOLD, 4.5 * k, -PI / 2, -PI / 2 + TAU * station.progress)


func _draw_pour(k: float) -> void:
	var shape := Bottles.shape_of(station.recipe)
	var y := Bottles.level_at(shape, station.FILL_LINE)
	var w := Bottles.width_at(shape, y) + 0.022
	var b: Vector3 = station.home.bottling_spot + Vector3(0, y, 0)
	var across: Vector3 = station.cam.global_basis.x
	var l := _at(b - across * w)
	var r := _at(b + across * w)
	var near := _in_gold
	draw_dashed_line(l, r, Color(GOLD.lerp(Color.WHITE, near), 0.95), (3 + 2 * near) * k, 8 * k)
	draw_colored_polygon(PackedVector2Array([r + Vector2(4, 0) * k, r + Vector2(18, -8) * k, r + Vector2(18, 8) * k]), GOLD)
	_text(r + Vector2(26, 6) * k, "to here", int(16 * k), GOLD, _body, true)


func _draw_done(k: float, rec: Dictionary) -> void:
	var res: Dictionary = station.result
	if res.is_empty():
		return
	var t: float = clampf((station.done_t - 0.35) * 2.0, 0.0, 1.0)
	var q := int(res.quality)
	var col: Color = Items.QUALITY_COLORS[q]
	var x := size.x * 0.5
	_text(Vector2(x, 54 * k), Items.QUALITY[q], int(46 * k), Color(col, t))
	_text(Vector2(x, 88 * k), rec.name if station.batch == 1 else "%s  x%d" % [rec.name, station.batch], int(24 * k), Color((rec.color as Color).lerp(PALE, 0.55), t))
	if t <= 0.0:
		return
	# on the right: how it went, and what she learned
	var p := Vector2(size.x * 0.5 + minf(290 * k, size.x * 0.24), size.y * 0.30)
	var w := minf(330 * k, size.x - p.x - 14 * k)
	var news := []        # long news goes on over two lines
	for line: String in res.news:
		news.append_array(_lines(line, int(16 * k), w - 40 * k))
	var h: float = (station.steps.size() * 30 + 150 + news.size() * 24) * k
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.055, 0.07, 0.72 * t)
	box.border_color = Color(0.85, 0.66, 0.3, 0.55 * t)
	box.set_border_width_all(1)
	box.set_corner_radius_all(int(10 * k))
	draw_style_box(box, Rect2(p - Vector2(20, 26) * k, Vector2(w, h)))
	for i in station.steps.size():
		var y := p + Vector2(0, i * 30 * k)
		var v: float = station.scores[i]
		_text(y, NAMES[station.steps[i]], int(18 * k), Color(PALE, t), _body, true)
		var bar := Rect2(y + Vector2(82 * k, -11 * k), Vector2(150 * k, 9 * k))
		draw_rect(bar, Color(0, 0, 0, 0.5 * t))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * v * smoothstep(0.0, 1.0, clampf((station.done_t - 0.5 - i * 0.12) * 2.5, 0.0, 1.0)), bar.size.y)), Color(rec.color, t))
		if v >= 0.93:
			_star(y + Vector2(250 * k, -7 * k), 8 * k, Color(GOLD, t), true)
	var y2 := p + Vector2(0, station.steps.size() * 30 * k + 12 * k)
	_text(y2, "You know this recipe", int(16 * k), Color(PALE, 0.8 * t), _body, true)
	for i in 5:
		var have: bool = i < int(res.stars)
		var fresh: bool = have and res.star_up and i == int(res.stars) - 1
		_star(y2 + Vector2((168 + i * 21) * k, -6 * k), (8 + (3 * absf(sin(station.done_t * 4.0)) if fresh else 0.0)) * k, Color(GOLD, (1.0 if have else 0.35) * t), have)
	var y3 := y2 + Vector2(0, 32 * k)
	_text(y3, "%s, level %d" % [Brewing.title(), int(res.level)], int(18 * k), Color(GOLD, t), _head, true)
	var bar := Rect2(y3 + Vector2(0, 12 * k), Vector2(w - 40 * k, 9 * k))
	draw_rect(bar, Color(0, 0, 0, 0.5 * t))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * Brewing.level_part() * smoothstep(0.0, 1.0, clampf((station.done_t - 0.9) * 1.6, 0.0, 1.0)), bar.size.y)), Color(GOLD, t))
	_text(bar.position + Vector2(0, 30 * k), "+%d craft" % int(res.xp), int(15 * k), Color(PALE, 0.75 * t), _body, true)
	var y4 := bar.position + Vector2(0, 58 * k)
	for i in news.size():
		_text(y4 + Vector2(0, i * 24 * k), news[i], int(16 * k), Color(1.0, 0.92, 0.68, t), _body, true)
	if station.done_t > 1.0:
		_text(Vector2(x, size.y - 40 * k), Controls.fill("{Click} to go on"), int(17 * k), Color(PALE, 0.75 + 0.25 * sin(station.done_t * 3.0)), _body)
	if _said_t > 0.0:
		_text(Vector2(x, size.y - 78 * k), "\"%s\"" % _said, int(20 * k), Color(PALE, minf(1.0, _said_t)), UiTheme.font("italic"))
