class_name TitleTheme
extends RefCounted
## Theme for the title screen and the settings panel: midnight-ink panels,
## thin gold trim, ivory serif text, crimson for danger. Colours come from
## ArtStyle.PALETTE (the Belle Époque "jewellery" accents).
##
## The in-game menus thread owns the shared UiTheme; when that exists this
## stays as the title screen's own flavour (larger, more ceremonial).

const FONT_DIR := "res://scenes/ui/fonts/"

const IVORY := Color(0.95, 0.91, 0.82)
const IVORY_DIM := Color(0.78, 0.74, 0.66)
const MUTED := Color(0.62, 0.58, 0.54)
const GOLD := Color(0.85, 0.66, 0.30)
const GOLD_BRIGHT := Color(1.0, 0.84, 0.5)
const CRIMSON := Color(0.62, 0.08, 0.12)
const INK := Color(0.06, 0.05, 0.09)
const MIDNIGHT := Color(0.08, 0.10, 0.22)

static var _theme: Theme
static var _fonts: Dictionary = {}


## "heading" (Cinzel), "heading_bold", "body" (EB Garamond), "body_bold", "italic".
static func font(kind: String) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var files := {
		"heading": "Cinzel-Regular.ttf",
		"heading_bold": "Cinzel-Bold.ttf",
		"body": "EBGaramond-Regular.ttf",
		"body_bold": "EBGaramond-SemiBold.ttf",
		"italic": "EBGaramond-Italic.ttf",
	}
	var f: Font = null
	var path: String = FONT_DIR + String(files.get(kind, ""))
	if ResourceLoader.exists(path):
		f = load(path)
	if f == null:
		var sf := SystemFont.new()
		sf.font_names = PackedStringArray(["Georgia", "Times New Roman", "serif"])
		sf.font_weight = 600 if kind.ends_with("bold") else 400
		sf.font_italic = kind == "italic"
		f = sf
	_fonts[kind] = f
	return f


static func get_theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = 22

	# Labels
	t.set_color("font_color", "Label", IVORY)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.45))
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 2)

	# Panels
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(INK, 0.9)
	panel.border_color = Color(GOLD, 0.55)
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(3)
	panel.shadow_color = Color(0, 0, 0, 0.5)
	panel.shadow_size = 24
	panel.set_content_margin_all(36)
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_stylebox("panel", "Panel", panel)

	# Boxed buttons (settings, dialogs)
	var bn := _box(Color(MIDNIGHT, 0.55), Color(GOLD, 0.35))
	var bh := _box(Color(MIDNIGHT.lightened(0.12), 0.8), Color(GOLD, 0.9))
	var bp := _box(Color(GOLD, 0.25), GOLD_BRIGHT)
	var bd := _box(Color(0.1, 0.1, 0.12, 0.4), Color(MUTED, 0.2))
	var bf := _box(Color(0, 0, 0, 0), GOLD_BRIGHT)
	bf.draw_center = false
	bf.set_border_width_all(2)
	for type in ["Button", "OptionButton"]:
		t.set_stylebox("normal", type, bn)
		t.set_stylebox("hover", type, bh)
		t.set_stylebox("pressed", type, bp)
		t.set_stylebox("hover_pressed", type, bp)
		t.set_stylebox("disabled", type, bd)
		t.set_stylebox("focus", type, bf)
		t.set_color("font_color", type, IVORY_DIM)
		t.set_color("font_hover_color", type, IVORY)
		t.set_color("font_focus_color", type, IVORY)
		t.set_color("font_pressed_color", type, GOLD_BRIGHT)
		t.set_color("font_hover_pressed_color", type, GOLD_BRIGHT)
		t.set_color("font_disabled_color", type, Color(MUTED, 0.5))
		t.set_font_size("font_size", type, 20)

	# Title-screen text entries: no box, they glow gold on hover/focus.
	t.set_type_variation("MenuEntry", "Button")
	var empty := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(s, "MenuEntry", empty)
	t.set_font("font", "MenuEntry", font("heading"))
	t.set_font_size("font_size", "MenuEntry", 30)
	t.set_color("font_color", "MenuEntry", IVORY_DIM)
	t.set_color("font_hover_color", "MenuEntry", GOLD_BRIGHT)
	t.set_color("font_focus_color", "MenuEntry", GOLD_BRIGHT)
	t.set_color("font_pressed_color", "MenuEntry", Color(1, 0.95, 0.8))
	t.set_color("font_hover_pressed_color", "MenuEntry", Color(1, 0.95, 0.8))
	t.set_color("font_disabled_color", "MenuEntry", Color(MUTED, 0.45))
	t.set_color("font_outline_color", "MenuEntry", Color(0, 0, 0, 0.55))
	t.set_constant("outline_size", "MenuEntry", 6)

	# Danger button (confirm overwrite)
	t.set_type_variation("DangerButton", "Button")
	t.set_stylebox("normal", "DangerButton", _box(Color(CRIMSON, 0.45), Color(CRIMSON.lightened(0.3), 0.8)))
	t.set_stylebox("hover", "DangerButton", _box(Color(CRIMSON, 0.75), Color(1.0, 0.55, 0.45)))
	t.set_stylebox("focus", "DangerButton", bf)

	# Headings inside panels
	t.set_type_variation("HeadingLabel", "Label")
	t.set_font("font", "HeadingLabel", font("heading"))
	t.set_font_size("font_size", "HeadingLabel", 30)
	t.set_color("font_color", "HeadingLabel", GOLD_BRIGHT)
	t.set_type_variation("SectionLabel", "Label")
	t.set_font("font", "SectionLabel", font("heading_bold"))
	t.set_font_size("font_size", "SectionLabel", 15)
	t.set_color("font_color", "SectionLabel", GOLD)
	t.set_type_variation("HintLabel", "Label")
	t.set_font("font", "HintLabel", font("italic"))
	t.set_font_size("font_size", "HintLabel", 18)
	t.set_color("font_color", "HintLabel", MUTED)

	# Sliders: hairline track, gold fill, round gold grabber.
	var track := StyleBoxFlat.new()
	track.bg_color = Color(IVORY, 0.18)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	track.set_corner_radius_all(2)
	var fill := track.duplicate()
	fill.bg_color = GOLD
	var fill_hi := track.duplicate()
	fill_hi.bg_color = GOLD_BRIGHT
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill_hi)
	t.set_icon("grabber", "HSlider", _dot(18, GOLD, IVORY))
	t.set_icon("grabber_highlight", "HSlider", _dot(20, GOLD_BRIGHT, Color(1, 1, 1)))
	t.set_icon("grabber_disabled", "HSlider", _dot(18, MUTED, MUTED))

	# Check boxes: diamond, hollow or filled.
	t.set_icon("unchecked", "CheckBox", _diamond(22, false))
	t.set_icon("checked", "CheckBox", _diamond(22, true))
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		t.set_stylebox(s, "CheckBox", empty if s != "focus" else bf)
	t.set_color("font_color", "CheckBox", IVORY_DIM)
	t.set_color("font_hover_color", "CheckBox", IVORY)
	t.set_color("font_pressed_color", "CheckBox", IVORY)
	t.set_color("font_hover_pressed_color", "CheckBox", IVORY)
	t.set_color("font_focus_color", "CheckBox", IVORY)
	t.set_constant("h_separation", "CheckBox", 12)

	# Popups (option button lists)
	var pop := panel.duplicate()
	pop.set_content_margin_all(8)
	t.set_stylebox("panel", "PopupMenu", pop)
	var pop_hover := StyleBoxFlat.new()
	pop_hover.bg_color = Color(GOLD, 0.22)
	t.set_stylebox("hover", "PopupMenu", pop_hover)
	t.set_color("font_color", "PopupMenu", IVORY_DIM)
	t.set_color("font_hover_color", "PopupMenu", GOLD_BRIGHT)
	t.set_font_size("font_size", "PopupMenu", 20)

	t.set_stylebox("separator", "HSeparator", _line(Color(GOLD, 0.35)))
	t.set_constant("separation", "HSeparator", 18)

	_theme = t
	return t


static func _box(bg: Color, border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(2)
	s.content_margin_left = 20
	s.content_margin_right = 20
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s


static func _line(c: Color) -> StyleBoxLine:
	var l := StyleBoxLine.new()
	l.color = c
	l.thickness = 1
	return l


static func _dot(size: int, fill: Color, ring: Color) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) * 0.5
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length()
			var r := c - 0.5
			var a := clampf(r + 0.5 - d, 0.0, 1.0)
			var col := ring if d > r - 2.0 else fill
			img.set_pixel(x, y, Color(col, a))
	return ImageTexture.create_from_image(img)


static func _diamond(size: int, filled: bool) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c := (size - 1) * 0.5
	for y in size:
		for x in size:
			var d := absf(x - c) + absf(y - c)
			var outer := clampf(c - d, 0.0, 1.0)
			var col := Color(GOLD, outer)
			if not filled:
				var inner := clampf(c - 2.0 - d, 0.0, 1.0)
				col.a = outer * (1.0 - inner)
			elif d < c - 4.0:
				col = Color(GOLD_BRIGHT, 1.0)
			img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
