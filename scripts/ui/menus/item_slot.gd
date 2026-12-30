class_name ItemSlot
extends Control
## One square in the bag or on the paper doll. Shows the item's icon,
## a rarity edge and stack count. Click selects, double-click (or right-click)
## uses it, and items can be dragged between the bag and the equipment slots.

signal selected(slot: ItemSlot)
signal activated(slot: ItemSlot)
signal dropped_on(slot: ItemSlot, data: Dictionary)

## "bag", "equip" or "set" (a weapon slot)
var role := "bag"
## Bag index, equipment slot name, or [weapon slot, "main_hand" / "off_hand"].
var key: Variant = -1
var item: Dictionary = {}
var count := 1
var is_selected := false:
	set(v):
		is_selected = v
		queue_redraw()
## For empty equipment slots: what belongs here.
var slot_name := ""
## Closed until a harness or a bigger pack opens it: shows a lock.
var locked := false:
	set(v):
		if v != locked:
			locked = v
			_glyph.visible = not v
			queue_redraw()

## Not looked at yet: a small dot, until the mouse or the selection rests on it.
var is_new := false:
	set(v):
		if v != is_new:
			is_new = v
			_dot.visible = v

var _glyph: ItemGlyph
var _dot: Control
var _hover := false
var _drop_ok := false


func _init() -> void:
	custom_minimum_size = Vector2(54, 54)
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	focus_mode = Control.FOCUS_ALL
	_glyph = ItemGlyph.new()
	_glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glyph.offset_left = 8
	_glyph.offset_top = 8
	_glyph.offset_right = -8
	_glyph.offset_bottom = -8
	add_child(_glyph)
	_dot = Control.new()          # above the icon, which is a child too
	_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dot.visible = false
	_dot.draw.connect(func():
		_dot.draw_circle(Vector2(9, 9), 6.0, Color(UiTheme.C.gold_bright, 0.22), true, -1.0, true)
		_dot.draw_circle(Vector2(9, 9), 4.4, Color(0.03, 0.025, 0.05, 0.9), true, -1.0, true)
		_dot.draw_circle(Vector2(9, 9), 3.2, UiTheme.C.gold_bright, true, -1.0, true))
	add_child(_dot)
	mouse_entered.connect(func():
		_hover = not item.is_empty() or locked
		if _hover:
			UiSfx.play("hover")
			look()
		queue_redraw())
	mouse_exited.connect(func(): _hover = false; _drop_ok = false; queue_redraw())
	focus_entered.connect(func():
		look()
		selected.emit(self))


## The player has seen it now.
func look() -> void:
	if is_new:
		is_new = false
		PlayerData.look_at(item.id)


## The star and the arrow on the icon.
func mark(worn := false) -> void:
	_glyph.starred = not item.is_empty() and PlayerData.is_favorite(item.id)
	_glyph.better = not worn and not item.is_empty() and GearCompare.beats_worn(item.id)


func set_item(it: Dictionary, n := 1) -> void:
	if n == count and it.get("id") == item.get("id") and it.size() == item.size() and (not it.is_empty() or not item.is_empty() or _glyph.ghost_shape != "" or slot_name == ""):
		item = it
		return   # same thing as before: nothing to redraw
	item = it
	count = n
	_glyph.item = it
	if it.is_empty() and slot_name != "":
		_glyph.ghost_shape = ItemGlyph.shape_for_slot(slot_name)
	else:
		_glyph.ghost_shape = ""
	tooltip_text = "" if not it.is_empty() else PlayerData.SLOT_NAMES.get(slot_name, "")
	queue_redraw()


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var C := UiTheme.C
	var base := Color(0.03, 0.025, 0.05, 0.78)
	if locked:
		base.a = 0.34
	draw_style_box(UiTheme.box(base, Color(1, 1, 1, 0.06), 1, 3), r)
	if locked:
		_draw_lock(size * 0.5, minf(size.x, size.y) * 0.17, Color(C.gold, 0.85 if _hover or is_selected else 0.32))
	if not item.is_empty():
		var rc := UiTheme.rarity_color(item.rarity)
		# Soft rarity light pooling at the bottom of the slot.
		var steps := 10
		for i in steps:
			var t := float(i) / steps
			var y0 := size.y * (0.45 + 0.55 * t)
			draw_rect(Rect2(2, y0, size.x - 4, size.y * 0.055 + 1), Color(rc, 0.11 * t), true)
		draw_style_box(UiTheme.box(Color(0, 0, 0, 0), Color(rc, 0.55 if item.rarity != "common" else 0.18), 1, 3), r)
		if item.rarity in ["epic", "legendary"]:
			UiTheme.draw_diamond(self, Vector2(size.x - 7, 7), 2.5, rc)
	if _hover or _drop_ok:
		draw_style_box(UiTheme.box(Color(C.gold, 0.08), Color(C.gold, 0.8), 1, 3), r)
	if is_selected:
		var sb := UiTheme.box(Color(0, 0, 0, 0), C.gold_bright, 2, 3)
		sb.expand_margin_left = 1
		sb.expand_margin_right = 1
		sb.expand_margin_top = 1
		sb.expand_margin_bottom = 1
		draw_style_box(sb, r)
	if count > 1:
		var f := UiTheme.font("body_bold")
		var txt := str(count)
		var fs := maxi(13, UiTheme.least(self))
		var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string_outline(f, Vector2(size.x - w - 5, size.y - 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.8))
		draw_string(f, Vector2(size.x - w - 5, size.y - 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, C.ivory)


func _draw_lock(at: Vector2, s: float, col: Color) -> void:
	draw_arc(at + Vector2(0, -s * 0.25), s * 0.62, PI, TAU, 16, col, maxf(1.4, s * 0.24), true)
	draw_style_box(UiTheme.box(col, Color(0, 0, 0, 0), 0, 2), Rect2(at.x - s, at.y - s * 0.2, s * 2.0, s * 1.5))
	draw_circle(at + Vector2(0, s * 0.45), s * 0.24, Color(0.03, 0.025, 0.05, col.a), true, -1.0, true)


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			grab_focus()
			selected.emit(self)
			if event.double_click:
				activated.emit(self)
			accept_event()
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			selected.emit(self)
			activated.emit(self)
			accept_event()
	elif event.is_action_pressed("ui_accept"):
		activated.emit(self)
		accept_event()


func _get_drag_data(_at: Vector2) -> Variant:
	if item.is_empty():
		return null
	var preview := ItemGlyph.new()
	preview.item = item
	preview.size = Vector2(48, 48)
	preview.position = Vector2(-24, -24)
	var holder := Control.new()
	holder.add_child(preview)
	set_drag_preview(holder)
	return {"from_role": role, "from_key": key, "item": item}


func _can_drop_data(_at: Vector2, data: Variant) -> bool:
	if not data is Dictionary or not data.has("item"):
		return false
	var ok := false
	if locked:
		ok = false
	elif role == "equip":
		ok = data.item.get("slot", "") == key
	elif role == "set":
		ok = data.from_role == "set" or data.item.get("slot", "") == key[1]
	else:
		ok = data.from_role != "bag"
	if ok != _drop_ok:
		_drop_ok = ok
		queue_redraw()
	return ok


func _drop_data(_at: Vector2, data: Variant) -> void:
	_drop_ok = false
	dropped_on.emit(self, data)
