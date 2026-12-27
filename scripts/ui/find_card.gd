class_name FindCard
extends HBoxContainer
## The card for the first weapon or armour a creature leaves you: its picture, its
## name, what it does better than yours, and the key to the pack. Notices shows it.

const STAY := 7.0

var holds := &""      # what it is filled with

var _box: PanelContainer
var _glyph: ItemGlyph
var _name: Label
var _why: Label
var _key: Control


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 14)
	_box = PanelContainer.new()
	_box.custom_minimum_size = Vector2(76, 76)
	_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(_box)
	_glyph = ItemGlyph.new()
	_box.add_child(_glyph)
	var lines := UiTheme.vbox(1)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(lines)
	var over := _words(lines, 12, UiTheme.C.gold)
	over.add_theme_font_override("font", UiTheme.font("heading"))
	over.text = "YOUR FIRST FIND BEYOND THE WALL"
	_name = _words(lines, 23, UiTheme.C.ivory)
	var under := UiTheme.hbox(10)
	lines.add_child(under)
	_why = _words(under, 16, UiTheme.C.good)
	_key = PanelContainer.new()
	_key.add_theme_stylebox_override("panel", UiTheme.box(Color(0.03, 0.025, 0.05, 0.8), Color(UiTheme.C.ivory, 0.6), 1, 3, Vector4(7, 0, 7, 1)))
	_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	under.add_child(_key)
	var cap := UiTheme.label("")
	cap.add_theme_font_size_override("font_size", 14)
	Controls.say(cap, "{menu_inventory}")
	_key.add_child(cap)


func fill(id: StringName, why: String) -> void:
	holds = id
	var it := PlayerData.item(id)
	var edge := UiTheme.rarity_color(it.rarity)
	_glyph.item = it
	_name.text = it.name
	_name.add_theme_color_override("font_color", edge.lerp(UiTheme.C.ivory, 0.3))
	_box.add_theme_stylebox_override("panel", UiTheme.box(Color(0.03, 0.025, 0.05, 0.72), Color(edge, 0.75), 2, 4, Vector4(6, 6, 6, 6)))
	_why.text = why
	_why.visible = why != ""


## In your hand already: no key, nothing left to do.
func offer() -> void:
	_key.visible = PlayerData.count_of(holds) > 0


func _words(where: Node, size: int, color: Color) -> Label:
	var l := UiTheme.label("")
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.05, 0.85))
	l.add_theme_constant_override("outline_size", 5)
	where.add_child(l)
	return l
