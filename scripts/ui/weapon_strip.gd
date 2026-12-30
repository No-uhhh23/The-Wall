class_name WeaponStrip
extends Control
## The weapons you can switch to, in a row over your health bar: the one in
## hand is large and gold-edged, the others smaller, each with its number.
## Empty slots are left out, and the row is hidden with fewer than two weapons.
## WeaponSwap adds it to CombatHud.

const Outfitting := preload("res://scripts/items/outfitting.gd")
const BIG := 50.0
const SMALL := 40.0
const GAP := 7.0

var _glyphs: Array[ItemGlyph] = []
var _sizes: Array[float] = []
var _pointed := 0
var _tween: Tween


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_top = 1.0
	anchor_bottom = 1.0
	offset_left = 28
	offset_right = 260
	offset_top = -190 - BIG - 6
	offset_bottom = -190 - 6


func refresh() -> void:
	var n := PlayerData.weapon_sets.size()
	var filled := 0
	for i in n:
		filled += int(not PlayerData.hands_of(i).is_empty())
	visible = filled > 1
	if not visible:
		return
	while _glyphs.size() < n:
		var g := ItemGlyph.new()
		g.pips = false
		add_child(g)
		_glyphs.append(g)
		_sizes.append(SMALL)
	for i in _glyphs.size():
		_glyphs[i].visible = i < n and not PlayerData.hands_of(i).is_empty()
		if _glyphs[i].visible:
			var hands := PlayerData.hands_of(i)
			var id: String = str(hands.get("main_hand", hands.get("off_hand", "")))
			_glyphs[i].item = PlayerData.item(StringName(id)) if id != "" else {}
	point_at(PlayerData.active_set)


## Grows slot `index`; the change of weapon itself follows when hands are free.
func point_at(index: int) -> void:
	_pointed = index
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in _sizes.size():
		var want := BIG if i == index else SMALL
		if not is_equal_approx(_sizes[i], want):
			_tween.tween_method(func(v: float) -> void: _sizes[i] = v; _lay_out(), _sizes[i], want, 0.16)
	_tween.tween_interval(0.01)      # a tween needs something to do
	_lay_out()


func _lay_out() -> void:
	var x := 0.0
	for i in _glyphs.size():
		if not _glyphs[i].visible:
			continue
		var s := _sizes[i]
		_glyphs[i].position = Vector2(x + s * 0.07, BIG - s + s * 0.07)
		_glyphs[i].size = Vector2.ONE * s * 0.86
		_glyphs[i].modulate = Color(1.7, 1.7, 1.7)      # the pictures are dark steel and wood
		x += s + GAP
	queue_redraw()


func _draw() -> void:
	var x := 0.0
	var f := UiTheme.font("body_bold")
	for i in _glyphs.size():
		if not _glyphs[i].visible:
			continue
		var s := _sizes[i]
		var k := (s - SMALL) / (BIG - SMALL)
		var r := Rect2(x, BIG - s, s, s)
		draw_style_box(UiTheme.box(Color(0.13, 0.12, 0.17, 0.9), UiTheme.C.gold.lerp(Color(UiTheme.C.gold, 0.35), 1.0 - k), 1, 3), r)
		var at := r.position + Vector2(4, 11)
		draw_string_outline(f, at, Outfitting.NUMERALS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, 4, Color(0, 0, 0, 0.8))
		draw_string(f, at, Outfitting.NUMERALS[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiTheme.C.gold_bright if k > 0.5 else UiTheme.C.ivory)
		x += s + GAP
