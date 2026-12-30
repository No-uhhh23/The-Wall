class_name ClockHud
extends CanvasLayer
## Small time-of-day plate, top left under the zone label: a half dial with
## the sun or moon riding across it, "Day 3" and "18:40  Evening", and under a
## thin line what you carry in coin and how many inn nights are paid ahead.
## Added by DayNight. Hides while the main HUD's zone label is hidden (the
## intro's climb) so it never clutters a cutscene.

const SIZE := Vector2(236, 78)
const POS := Vector2(20, 54)

var _plate: Control
var _day: Label
var _time: Label
var _gold: Label
var _nights: Label
var _follow: CanvasItem
var _loading: CanvasItem


func _ready() -> void:
	layer = 6
	add_to_group(DeathCard.ASIDE)
	_plate = Control.new()
	_plate.position = POS
	_plate.size = SIZE
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.draw.connect(_draw_plate)
	add_child(_plate)
	_day = _label(Vector2(66, 4), 19, UiTheme.font("heading_bold"), UiTheme.color("gold_bright"))
	_time = _label(Vector2(66, 25), 17, UiTheme.font("body"), UiTheme.color("text"))
	var coin := UiTheme.Coin.new()
	coin.position = Vector2(13, 57)
	coin.size = Vector2(14, 14)
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(coin)
	_gold = _label(Vector2(34, 53), 16, UiTheme.font("body_bold"), UiTheme.color("gold_bright"))
	_nights = _label(Vector2(34, 54), 14, UiTheme.font("body"), UiTheme.color("text"))
	_nights.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var p := get_parent().get_parent() if get_parent() else null
	if p:
		_follow = p.get_node_or_null("HUD/ZoneLabel") as CanvasItem
		_loading = p.get_node_or_null("HUD/Loading") as CanvasItem
	_refresh()


func _label(pos: Vector2, size: int, font: Font, col: Color) -> Label:
	var l := Label.new()
	l.position = pos
	l.size = Vector2(SIZE.x - pos.x - 8, 22)
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.6))
	l.add_theme_constant_override("shadow_offset_y", 1)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.add_child(l)
	return l


func _process(_delta: float) -> void:
	_refresh()


var _drawn := -1


func _refresh() -> void:
	var show_it := true
	if _follow and is_instance_valid(_follow):
		show_it = _follow.visible
	if _loading and is_instance_valid(_loading):
		show_it = not _loading.visible
	# with a large interface there is no room beside a foe's bar at the top
	visible = show_it and DialogueBox.speaking == 0 and not Notices.crowded(_plate)
	var txt_day := "Day %d" % WorldTime.day()
	var txt_time := "%s   %s" % [WorldTime.clock_text(), WorldTime.part_of_day()]
	if _day.text != txt_day:
		_day.text = txt_day
	if _time.text != txt_time:
		_time.text = txt_time
	var txt_gold := "%d gold" % PlayerData.gold
	if _gold.text != txt_gold:
		_gold.text = txt_gold
	var n := SaveGame.nights_paid
	var txt_nights := "" if n <= 0 else "%d inn %s paid" % [n, "night" if n == 1 else "nights"]
	if _nights.text != txt_nights:
		_nights.text = txt_nights
	var now := int(WorldTime.hour() * 60.0)      # sun and moon move a tenth of a pixel in two of these
	if now != _drawn:
		_drawn = now
		_plate.queue_redraw()


func _draw_plate() -> void:
	var ci := _plate
	var r := Rect2(Vector2.ZERO, SIZE)
	ci.draw_style_box(UiTheme.box(UiTheme.color("glass"), UiTheme.color("gold_line"), 1, 4), r)
	ci.draw_line(Vector2(12, 50), Vector2(SIZE.x - 12, 50), UiTheme.color("gold_line"), 1.0)
	# Half dial: horizon line, arc, and the sun or moon on it.
	var c := Vector2(32, 38)
	var rad := 22.0
	var night := WorldTime.night_amount()
	var sky_day := Color(0.45, 0.62, 0.85)
	var sky_night := Color(0.1, 0.12, 0.26)
	var dusk := Color(0.9, 0.5, 0.35)
	var h := WorldTime.hour()
	var sky := sky_day.lerp(sky_night, night)
	if night > 0.15 and night < 0.85:
		sky = sky.lerp(dusk, 0.5 - absf(night - 0.5))
	var pts := PackedVector2Array()
	for i in 25:
		var arc_a := PI + PI * i / 24.0
		pts.append(c + Vector2(cos(arc_a), sin(arc_a)) * rad)
	var fill := pts.duplicate()
	fill.append(c)
	ci.draw_colored_polygon(fill, Color(sky, 0.85))
	ci.draw_polyline(pts, UiTheme.color("gold_line"), 1.0, true)
	ci.draw_line(c - Vector2(rad + 4, 0), c + Vector2(rad + 4, 0), UiTheme.color("gold"), 1.0, true)
	# Sun by day, moon by night, sliding along the arc (sunrise left).
	var a := WorldTime.sun_angle(h)
	var is_sun := a <= PI
	var t := a / PI if is_sun else (a - PI) / PI
	var ang := PI + PI * t
	var p := c + Vector2(cos(ang), sin(ang)) * (rad - 6)
	if is_sun:
		ci.draw_circle(p, 6.5, Color(1.0, 0.86, 0.5, 0.35))
		ci.draw_circle(p, 4.5, Color(1.0, 0.86, 0.5))
	else:
		ci.draw_circle(p, 4.8, Color(0.9, 0.93, 1.0))
		ci.draw_circle(p + Vector2(2.2, -1.4), 4.0, Color(sky, 1.0))
		for i in 5:
			var sp := c + Vector2(-16 + i * 8, -6 - (i * 7 % 11))
			ci.draw_circle(sp, 0.9, Color(1, 1, 1, 0.8))
