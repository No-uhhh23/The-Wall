class_name FriendMarks
extends Control
## Your companions on the screen: a name and a thin health line under your own bars while they fight or are hurt, and
## for one on their knees a mark over their head, or at the edge of the picture when they are out of it. While you help
## them up the ring round the mark fills. PeopleBeyond hangs it into CombatHud.

const KIND := Color(0.56, 0.9, 0.76)       # nothing hostile has this colour
const LOW := Color(0.98, 0.74, 0.4)
const LINE := Vector2(132, 5)
const ROW := 21.0
const SIZE := 14
const INSET := 58.0

var host: PeopleBeyond
var rows := Rect2()            # the part of the screen the names take
var places := {}               # key -> where their mark is drawn now
var _alpha := {}
var _shown := {}
var _font: Font
var _drawn := false
var _clock := 0.0


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	name = "FriendMarks"
	_font = UiTheme.font("body_bold")


func _process(delta: float) -> void:
	_clock += delta
	rows = Rect2()
	places.clear()
	var any := false
	var n := 0
	for k: String in host.companions:
		var c: Variant = host.companions[k]
		var fd := FriendDown.of(c)
		if fd == null or Combat.is_dead(c):
			_alpha.erase(k)
			continue
		var h := Combat.health_of(c)
		var on: bool = fd.down or h.ratio() < 0.995 or c.get_node("NpcCombatBrain").mode == NpcCombatBrain.Mode.FIGHT
		_alpha[k] = move_toward(_alpha.get(k, 0.0), 1.0 if on else 0.0, delta * (6.0 if on else 0.8))
		var r := 0.0 if fd.down else h.ratio()
		_shown[k] = move_toward(_shown.get(k, r), r, delta * 0.9)
		if _alpha[k] > 0.0:
			any = true
			n += 1
		if fd.down:
			_place(k, c)
	if n > 0:
		rows = Rect2(_left(), size.y - _foot(), LINE.x + 8.0, n * ROW)
	if any or _drawn:
		_drawn = any
		queue_redraw()


func _left() -> float:
	return 48.0


func _foot() -> float:
	return 76.0


## Over their head, or on a flat oval inside the edges of the picture, in the direction to turn.
func _place(k: String, c: Node3D) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var at := c.global_position + Vector3(0, 1.75 if c.get("swimming") != true else 2.25, 0)
	var mid := size * 0.5
	var out := cam.is_position_behind(at)
	var p := cam.unproject_position(at) if not out else Vector2.INF
	if not out and p.y < 90.0 and p.y > -size.y and p.x > 24.0 and p.x < size.x - 24.0:
		p.y = 90.0      # their head is above the picture, they are not: under the compass
	if not out and Rect2(0, 0, size.x, size.y * 0.7).grow(-24.0).has_point(p):
		places[k] = [p, NAN]
		return
	var to := cam.global_basis.inverse() * (at - cam.global_position)
	var dir := Vector2(to.x, -to.y if not out else maxf(absf(to.y), 0.0) + absf(to.z) * 0.6).normalized()
	if dir == Vector2.ZERO:
		dir = Vector2.DOWN
	# Clear of your bars, the words and the compass.
	places[k] = [Vector2(mid.x, size.y * 0.43) + dir * Vector2(mid.x - INSET, size.y * 0.16), dir.angle()]


func _draw() -> void:
	var ink: Color = ArtStyle.PALETTE.ink
	var y := size.y - _foot()
	for k: String in _alpha:
		var a: float = _alpha[k]
		if a <= 0.0 or not host.companions.has(k):
			continue
		var fd := FriendDown.of(host.companions[k])
		if fd == null:
			continue
		var x := _left()
		var col := KIND if _shown[k] >= FriendDown.HURT else LOW
		if fd.down:
			col = LOW.lerp(KIND, fd.helping)
		var words := PeopleRoster.short(k)
		draw_string_outline(_font, Vector2(x, y + 10.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, 5, Color(ink, a * 0.9))
		draw_string(_font, Vector2(x, y + 10.0), words, HORIZONTAL_ALIGNMENT_LEFT, -1, SIZE, Color(ArtStyle.PALETTE.ivory if not fd.down else col, a))
		var bar := Rect2(x, y + 14.0, LINE.x, LINE.y)
		draw_rect(bar.grow(1.5), Color(ink, 0.8 * a))
		var part: float = fd.helping * FriendDown.HELPED if fd.down else _shown[k]
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * part, bar.size.y)), Color(col, a))
		y += ROW
	for k: String in places:
		_mark(places[k][0], places[k][1], FriendDown.of(host.companions[k]), ink)


## A hand reaching up in a ring; at the edge a point shows the way.
func _mark(p: Vector2, way: float, fd: FriendDown, ink: Color) -> void:
	var beat := 0.5 + 0.5 * sin(_clock * 4.0)
	var a := 0.55 if fd.is_done() else lerpf(0.8, 1.0, beat)
	var col := Color(KIND if fd.is_done() else LOW.lerp(KIND, fd.helping), a)
	var r := 15.0 if fd.helping <= 0.0 else 19.0
	if not is_nan(way):
		var d := Vector2.from_angle(way)
		var s := d.orthogonal()
		var tip := PackedVector2Array([p + d * (r + 12.0), p + d * (r + 3.0) + s * 8.0, p + d * (r + 3.0) - s * 8.0])
		draw_colored_polygon(PackedVector2Array([tip[0] + d * 2.5, tip[1] + s * 2.5 - d * 1.5, tip[2] - s * 2.5 - d * 1.5]), Color(ink, 0.8 * a))
		draw_colored_polygon(tip, col)
	draw_circle(p, r + 2.0, Color(ink, 0.62 * a), true, -1.0, true)
	draw_arc(p, r, 0.0, TAU, 40, Color(col, 0.35 * a), 2.0, true)
	if fd.helping > 0.0:
		draw_arc(p, r, -PI * 0.5, -PI * 0.5 + TAU * fd.helping, 40, Color(KIND, 1.0), 3.5, true)
	for i in 4:      # fingers
		var fx := (i - 1.5) * 3.4
		draw_line(p + Vector2(fx, 1.0), p + Vector2(fx * 1.15, -8.0 + absf(i - 1.5) * 1.6), col, 2.6, true)
	draw_line(p + Vector2(-4.5, 4.0), p + Vector2(-9.0, -1.0), col, 2.6, true)
	draw_rect(Rect2(p + Vector2(-6.2, 0.0), Vector2(12.4, 7.5)), col)
