class_name UiTheme
extends RefCounted
## The Wall: one shared look for every screen (menus, HUD, shops). Noah's pick
## of Dec 31: near-black violet panels in a dark iron frame (FrameBox), lilac
## headings, gold for names and numbers, violet for what is chosen, crimson for
## the one thing that matters. The title screen has its own (TitleTheme).
##
## Use:
##     root_control.theme = UiTheme.get_theme()
##     var l := UiTheme.label("THE OUTPOST", "Heading")
##     box.add_child(UiTheme.divider())
##     var b := UiTheme.button("Equip", "PrimaryButton")
##
## Type variations (set theme_type_variation on a control):
##   Label:          TitleLabel, HeadingLarge, Heading, Subheading, Caption,
##                   Italic, Muted, StatValue, KeyCap
##   Button:         PrimaryButton, GhostButton, TabButton, ChipButton,
##                   ListButton, SlotButton
##   PanelContainer: Card, Inset, Glass, TooltipCard, TopBar
##
## Fonts: Cinzel (headings) and EB Garamond (body) from res://scenes/ui/fonts/
## when present, otherwise a system serif.

const FONT_DIR := "res://scenes/ui/fonts/"

## Colours. Calm darks, loud accents.
const C := {
	"ink": Color(0.045, 0.04, 0.07),
	"glass": Color(0.075, 0.066, 0.105, 0.96),
	"card": Color(0.075, 0.066, 0.105, 0.95),
	"card_low": Color(0.052, 0.045, 0.075, 0.97),
	"card_hover": Color(0.14, 0.12, 0.20, 0.96),
	"inset": Color(0.105, 0.085, 0.175, 0.80),
	"iron": Color(0.150, 0.147, 0.170),
	"iron_line": Color(0.355, 0.340, 0.405),
	"lilac": Color(0.80, 0.715, 1.0),
	"slot": Color(0.172, 0.142, 0.280),
	"slot_low": Color(0.090, 0.075, 0.165),
	"chosen": Color(0.385, 0.255, 0.720),
	"chosen_low": Color(0.215, 0.140, 0.450),
	"gold": Color(0.85, 0.66, 0.30),
	"gold_bright": Color(1.0, 0.84, 0.50),
	"gold_line": Color(0.85, 0.66, 0.30, 0.45),
	"gold_faint": Color(0.85, 0.66, 0.30, 0.16),
	"crimson": Color(0.62, 0.08, 0.12),
	"crimson_bright": Color(0.80, 0.17, 0.20),
	"ivory": Color(0.95, 0.91, 0.82),
	"text": Color(0.90, 0.86, 0.78),
	"dim": Color(0.76, 0.72, 0.65),
	"faint": Color(0.61, 0.58, 0.555),
	"good": Color(0.56, 0.86, 0.50),
	"bad": Color(0.92, 0.42, 0.36),
	"violet": Color(0.55, 0.38, 1.0),
	"teal": Color(0.30, 0.95, 0.85),
}

## Fallback rarity colours (ItemCatalog.RARITY_COLORS wins when it exists).
const RARITY := {
	"common": Color(0.82, 0.79, 0.73),
	"uncommon": Color(0.52, 0.84, 0.46),
	"rare": Color(0.42, 0.66, 1.0),
	"epic": Color(0.74, 0.50, 1.0),
	"legendary": Color(1.0, 0.70, 0.28),
}

static var _fonts: Dictionary = {}



## A whole page on a screen with less than `room` for it (a large interface on a small screen): the page shrinks until
## everything is on it. The page itself has no anchors; what is inside keeps its own. Call again when the view changes.
## The letters don't shrink with it below LEAST, the smallest there are at interface 1.0: at 1.5 they stand half as large
## again on the screen. Everything on the page takes part by itself if it uses the theme; sizes of its own go through
## `letters`, drawn ones through `least`, a page inside the page with a theme of its own through `wear`.
const LEAST := 10.7
static var _themes := {}      # smallest size -> theme


static func fit(page: Control, room: Vector2) -> void:
	var view := page.get_viewport_rect().size
	var k := minf(1.0, minf(view.x / room.x, view.y / room.y))
	page.scale = Vector2(k, k)
	page.size = view / k
	var small := roundi(LEAST / k)
	if small == int(page.get_meta(&"least", 0)):
		return
	page.set_meta(&"least", small)
	if page.theme and page.theme in _themes.values():
		page.theme = get_theme(small)
	for c: Node in page.find_children("*", "Control", true, false):
		if c.has_meta(&"letters") or c.has_meta(&"wears"):
			_grow(c)
	page.propagate_call(&"queue_redraw")
	page.propagate_call(&"_letters_changed")


## The same for as long as the page lives.
static func keep_fit(page: Control, room := Vector2(1152, 648)) -> void:
	page.set_anchors_preset(Control.PRESET_TOP_LEFT)
	var again := func() -> void: fit(page, room)
	var view := page.get_viewport()
	view.size_changed.connect(again)
	page.tree_exiting.connect(func() -> void: view.size_changed.disconnect(again), CONNECT_ONE_SHOT)
	again.call()


## The smallest letters allowed where this stands: 11 at interface 1.0 and off the fitted pages, up to 16 at 1.5.
static func least(at: Node) -> int:
	while at:
		if at.has_meta(&"least"):
			return at.get_meta(&"least")
		at = at.get_parent()
	return roundi(LEAST)


## Letters of a size of their own, never smaller than the page allows. `what`: the theme's name for the size.
static func letters(c: Control, size: int, what := &"font_size") -> void:
	c.set_meta(&"letters", [what, size])
	_keep_grown(c)


## A theme set on something inside a page (the page's own follows by itself).
static func wear(c: Control) -> void:
	c.set_meta(&"wears", true)
	_keep_grown(c)


static func _keep_grown(c: Control) -> void:
	_grow(c)
	var again := _grow.bind(c)
	if not c.tree_entered.is_connected(again):
		c.tree_entered.connect(again)


static func _grow(c: Control) -> void:
	var small := least(c)
	if c.has_meta(&"wears"):
		c.theme = get_theme(small)
	if c.has_meta(&"letters"):
		var own: Array = c.get_meta(&"letters")
		c.add_theme_font_size_override(own[0], maxi(own[1], small))


static func get_theme(small := 0) -> Theme:
	small = maxi(small, roundi(LEAST))
	if not _themes.has(small):
		var t := _build()
		t.default_font_size = maxi(t.default_font_size, small)
		for type in t.get_font_size_type_list():
			for what in t.get_font_size_list(type):
				if type != "ProgressBar":
					t.set_font_size(what, type, maxi(t.get_font_size(what, type), small))
		_themes[small] = t
	return _themes[small]


static func color(key: String) -> Color:
	return C.get(key, Color.WHITE)


static func rarity_color(rarity: String) -> Color:
	var cat := PlayerData.catalog()
	if cat != null:
		var rc = cat.get_script_constant_map().get("RARITY_COLORS")
		if rc is Dictionary and rc.has(rarity):
			return rc[rarity]
	return RARITY.get(rarity, RARITY.common)


# --- Fonts ------------------------------------------------------------------

## "heading", "heading_bold", "body", "body_bold", "italic"
static func font(kind: String) -> Font:
	if _fonts.has(kind):
		return _fonts[kind]
	var f: Font
	match kind:
		"heading":
			f = _spaced(_load_font(["Cinzel-Regular.ttf", "Cinzel.ttf"], ["Cinzel", "Trajan Pro", "Georgia", "serif"], 400), 1)
		"heading_bold":
			f = _spaced(_load_font(["Cinzel-Bold.ttf", "Cinzel-SemiBold.ttf"], ["Cinzel", "Trajan Pro", "Georgia", "serif"], 700), 2)
		"body":
			f = _load_font(["EBGaramond-Regular.ttf", "EBGaramond.ttf"], ["EB Garamond", "Garamond", "Georgia", "serif"], 400)
		"body_bold":
			f = _load_font(["EBGaramond-SemiBold.ttf", "EBGaramond-Bold.ttf"], ["EB Garamond", "Garamond", "Georgia", "serif"], 600)
		"italic":
			f = _load_font(["EBGaramond-Italic.ttf"], ["EB Garamond", "Garamond", "Georgia", "serif"], 400, true)
		_:
			f = ThemeDB.fallback_font
	_fonts[kind] = f
	return f


static func _load_font(files: Array, system_names: Array, weight: int, italic := false) -> Font:
	for file in files:
		var path: String = FONT_DIR + file
		if ResourceLoader.exists(path):
			var ff := load(path) as FontFile
			if ff:
				return ff
	# Same family, other weight: lean on the variable axis or fake it.
	for file in ["Cinzel-Regular.ttf", "EBGaramond-Regular.ttf"]:
		var base_path: String = FONT_DIR + file
		var wants_cinzel: bool = String(files[0]).begins_with("Cinzel")
		if wants_cinzel != file.begins_with("Cinzel") or not ResourceLoader.exists(base_path):
			continue
		var fv := FontVariation.new()
		fv.base_font = load(base_path)
		if weight > 450:
			fv.variation_embolden = 0.6 if weight >= 700 else 0.35
		if italic:
			fv.variation_transform = Transform2D(Vector2(1, 0), Vector2(0.2, 1), Vector2.ZERO)
		return fv
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(system_names)
	sf.font_weight = weight
	sf.font_italic = italic
	return sf


static func _spaced(base: Font, spacing: int) -> Font:
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	return fv


# --- Style boxes ------------------------------------------------------------

static func box(bg: Color, border: Color = Color(0, 0, 0, 0), border_w := 0,
		radius := 3, margin := Vector4(12, 10, 12, 10)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.content_margin_left = margin.x
	s.content_margin_top = margin.y
	s.content_margin_right = margin.z
	s.content_margin_bottom = margin.w
	s.anti_aliasing = true
	s.corner_detail = 6
	return s


static func _line_box(top: bool, bottom: bool, col: Color, w := 1) -> StyleBoxFlat:
	var s := box(Color(0, 0, 0, 0), col, 0, 0, Vector4(10, 6, 10, 6))
	s.border_width_top = w if top else 0
	s.border_width_bottom = w if bottom else 0
	return s


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = font("body")
	t.default_font_size = 17

	# Label
	t.set_color("font_color", "Label", C.text)
	t.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.35))
	t.set_constant("shadow_offset_x", "Label", 0)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_constant("line_spacing", "Label", 1)
	_label_var(t, "TitleLabel", font("heading_bold"), 34, C.ivory)
	_label_var(t, "HeadingLarge", font("heading_bold"), 26, C.ivory)
	_label_var(t, "Heading", font("heading_bold"), 18, C.ivory)
	_label_var(t, "Subheading", font("heading_bold"), 12, C.lilac)
	_label_var(t, "Caption", font("body"), 14, C.dim)
	_label_var(t, "Italic", font("italic"), 16, C.dim)
	_label_var(t, "Muted", font("body"), 15, C.faint)
	_label_var(t, "StatValue", font("body_bold"), 17, C.ivory)
	_label_var(t, "KeyCap", font("heading_bold"), 11, C.ivory)
	t.set_stylebox("normal", "KeyCap", box(Color(0.95, 0.91, 0.82, 0.07),
			Color(0.95, 0.91, 0.82, 0.45), 1, 3, Vector4(5, 1, 5, 1)))

	# RichTextLabel (descriptions)
	t.set_font("normal_font", "RichTextLabel", font("body"))
	t.set_font("italics_font", "RichTextLabel", font("italic"))
	t.set_font("bold_font", "RichTextLabel", font("body_bold"))
	t.set_font_size("normal_font_size", "RichTextLabel", 17)
	t.set_font_size("italics_font_size", "RichTextLabel", 17)
	t.set_font_size("bold_font_size", "RichTextLabel", 17)
	t.set_color("default_color", "RichTextLabel", C.text)
	t.set_constant("line_separation", "RichTextLabel", 2)

	# Panels
	var glass := FrameBox.make(C.glass, C.card_low, 4.0, Vector4(20, 18, 20, 18))
	t.set_stylebox("panel", "PanelContainer", glass)
	t.set_stylebox("panel", "Panel", glass)
	t.set_type_variation("Glass", "PanelContainer")
	t.set_stylebox("panel", "Glass", glass)
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", FrameBox.make(C.card, C.card_low, 4.0, Vector4(20, 18, 20, 18)))
	# The bar across the top of a page: from one side of the screen to the other, iron along its foot only.
	t.set_type_variation("TopBar", "PanelContainer")
	var bar := FrameBox.make(Color(0.047, 0.041, 0.070, 0.97), Color(0.105, 0.088, 0.155, 0.97), 4.0, Vector4(0, 6, 0, 12))
	bar.foot_only = true
	t.set_stylebox("panel", "TopBar", bar)
	t.set_type_variation("Inset", "PanelContainer")
	t.set_stylebox("panel", "Inset", box(C.inset, Color(C.iron_line, 0.55), 1, 2, Vector4(10, 8, 10, 8)))
	t.set_type_variation("TooltipCard", "PanelContainer")
	t.set_stylebox("panel", "TooltipCard", box(Color(0.06, 0.05, 0.09, 0.98), C.iron_line, 1, 2, Vector4(14, 12, 14, 12)))

	# Tooltips
	t.set_stylebox("panel", "TooltipPanel", box(Color(0.06, 0.05, 0.09, 0.98), C.iron_line, 1, 2, Vector4(10, 6, 10, 6)))
	t.set_color("font_color", "TooltipLabel", C.text)
	t.set_font("font", "TooltipLabel", font("body"))
	t.set_font_size("font_size", "TooltipLabel", 15)

	# Buttons: ghost by default. Each sits in a thin iron frame; what is chosen is violet.
	var pad := Vector4(14, 8, 14, 8)
	_button(t, "Button", font("heading"), 13,
			FrameBox.make(C.slot_low.lightened(0.03), C.slot_low, 2.0, pad),
			FrameBox.make(C.slot.lightened(0.08), C.slot, 2.0, pad),
			FrameBox.make(C.chosen, C.chosen_low, 2.0, pad),
			C.text, Color.WHITE)
	t.set_type_variation("GhostButton", "Button")
	pad = Vector4(18, 9, 18, 9)
	_button(t, "PrimaryButton", font("heading_bold"), 14,
			FrameBox.make(Color(0.70, 0.125, 0.18), Color(0.43, 0.047, 0.094), 2.0, pad, C.gold),
			FrameBox.make(Color(0.82, 0.19, 0.23), Color(0.55, 0.07, 0.12), 2.0, pad, C.gold_bright),
			FrameBox.make(Color(0.45, 0.05, 0.08), Color(0.34, 0.035, 0.07), 2.0, pad, C.gold_bright),
			C.ivory, Color(1, 0.97, 0.9))
	t.set_type_variation("PrimaryButton", "Button")
	pad = Vector4(12, 8, 12, 8)
	_button(t, "TabButton", font("heading"), 14,
			box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, pad),
			box(Color(C.lilac, 0.07), Color(0, 0, 0, 0), 0, 0, pad),
			FrameBox.make(C.chosen, C.chosen_low, 2.0, pad),
			C.dim, C.ivory)
	t.set_type_variation("TabButton", "Button")
	t.set_color("font_pressed_color", "TabButton", Color.WHITE)
	pad = Vector4(12, 5, 12, 5)
	_button(t, "ChipButton", font("heading"), 11,
			box(Color(C.slot_low, 0.6), Color(C.iron_line, 0.8), 1, 2, pad),
			box(C.slot, C.lilac, 1, 2, pad),
			box(C.chosen, C.lilac, 1, 2, pad),
			C.dim, C.ivory)
	t.set_type_variation("ChipButton", "Button")
	t.set_color("font_pressed_color", "ChipButton", Color.WHITE)
	pad = Vector4(12, 8, 12, 8)
	_button(t, "ListButton", font("body"), 17,
			box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 2, pad),
			box(Color(C.lilac, 0.07), Color(C.lilac, 0.18), 1, 2, pad),
			_chosen_row(pad),
			C.text, C.ivory)
	t.set_type_variation("ListButton", "Button")
	t.set_constant("h_separation", "ListButton", 10)
	t.set_color("font_pressed_color", "ListButton", Color.WHITE)
	# Drop-down lists, which wore Godot's own grey.
	for what in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		t.set_stylebox(what, "OptionButton", t.get_stylebox(what, "Button"))
	t.set_font("font", "OptionButton", font("body"))
	t.set_font_size("font_size", "OptionButton", 17)
	t.set_color("font_color", "OptionButton", C.ivory)
	var list := box(Color(0.06, 0.05, 0.09, 0.99), C.iron_line, 1, 2, Vector4(8, 8, 8, 8))
	t.set_stylebox("panel", "PopupMenu", list)
	t.set_stylebox("hover", "PopupMenu", box(C.chosen_low, Color(0, 0, 0, 0), 0, 2))
	t.set_color("font_color", "PopupMenu", C.text)
	t.set_color("font_hover_color", "PopupMenu", Color.WHITE)
	t.set_font_size("font_size", "PopupMenu", 17)

	# Inputs and bars
	t.set_stylebox("normal", "LineEdit", box(C.slot_low, C.iron_line, 1, 2, Vector4(10, 6, 10, 6)))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0), C.gold, 1, 3))
	t.set_color("font_color", "LineEdit", C.ivory)
	t.set_color("font_placeholder_color", "LineEdit", C.faint)
	t.set_color("caret_color", "LineEdit", C.gold_bright)
	t.set_stylebox("background", "ProgressBar", box(C.slot, Color(0, 0, 0, 0), 0, 1, Vector4.ZERO))
	t.set_stylebox("fill", "ProgressBar", fill_box())
	t.set_font_size("font_size", "ProgressBar", 1)
	t.set_color("font_color", "ProgressBar", Color(0, 0, 0, 0))

	# Scrollbars: a thin violet thread.
	for sb in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", sb, box(Color(1, 1, 1, 0.03), Color(0, 0, 0, 0), 0, 3, Vector4(3, 3, 3, 3)))
		t.set_stylebox("grabber", sb, box(Color(C.lilac, 0.38), Color(0, 0, 0, 0), 0, 3, Vector4(3, 3, 3, 3)))
		t.set_stylebox("grabber_highlight", sb, box(C.lilac, Color(0, 0, 0, 0), 0, 3, Vector4(3, 3, 3, 3)))
		t.set_stylebox("grabber_pressed", sb, box(Color.WHITE, Color(0, 0, 0, 0), 0, 3, Vector4(3, 3, 3, 3)))

	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 8)
	t.set_constant("h_separation", "GridContainer", 6)
	t.set_constant("v_separation", "GridContainer", 6)
	t.set_stylebox("separator", "HSeparator", _line_box(true, false, Color(C.iron_line, 0.6)))
	# Sliders and ticks
	var track := box(C.slot, Color(0, 0, 0, 0), 0, 1, Vector4(0, 2, 0, 2))
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill_box(2.0))
	t.set_stylebox("grabber_area_highlight", "HSlider", fill_box(2.0))
	var title := TitleTheme.get_theme()      # the knobs and the diamonds to tick are the title's
	for what in ["grabber", "grabber_highlight", "grabber_disabled"]:
		t.set_icon(what, "HSlider", title.get_icon(what, "HSlider"))
	for what in ["checked", "unchecked"]:
		t.set_icon(what, "CheckBox", title.get_icon(what, "CheckBox"))
	for what in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(what, "CheckBox", box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 0, Vector4(6, 4, 6, 4)))
	t.set_stylebox("focus", "CheckBox", t.get_stylebox("focus", "Button"))
	t.set_font("font", "CheckBox", font("body"))
	t.set_font_size("font_size", "CheckBox", 17)
	return t


static func _label_var(t: Theme, name: String, f: Font, size: int, col: Color) -> void:
	t.set_type_variation(name, "Label")
	t.set_font("font", name, f)
	t.set_font_size("font_size", name, size)
	t.set_color("font_color", name, col)


static func _button(t: Theme, type: String, f: Font, size: int, normal: StyleBox,
		hover: StyleBox, pressed: StyleBox, col: Color, hover_col: Color) -> void:
	t.set_font("font", type, f)
	t.set_font_size("font_size", type, size)
	t.set_stylebox("normal", type, normal)
	t.set_stylebox("hover", type, hover)
	t.set_stylebox("pressed", type, pressed)
	t.set_stylebox("hover_pressed", type, pressed)
	var dis: StyleBox = normal.duplicate()
	if dis is FrameBox:
		(dis as FrameBox).strength = 0.45
	if dis is StyleBoxFlat:
		(dis as StyleBoxFlat).bg_color.a *= 0.4
		(dis as StyleBoxFlat).border_color.a *= 0.4
	t.set_stylebox("disabled", type, dis)
	var focus := box(Color(0, 0, 0, 0), C.gold_bright, 1, 3)
	focus.expand_margin_left = 2
	focus.expand_margin_right = 2
	focus.expand_margin_top = 2
	focus.expand_margin_bottom = 2
	t.set_stylebox("focus", type, focus)
	t.set_color("font_color", type, col)
	t.set_color("font_hover_color", type, hover_col)
	t.set_color("font_focus_color", type, hover_col)
	t.set_color("font_pressed_color", type, hover_col)
	t.set_color("font_hover_pressed_color", type, hover_col)
	t.set_color("font_disabled_color", type, Color(col, 0.35))
	t.set_color("icon_normal_color", type, col)
	t.set_color("icon_hover_color", type, hover_col)
	t.set_color("icon_pressed_color", type, hover_col)


## What fills a bar: violet running to pale lilac.
static func fill_box(pad := 0.0) -> StyleBox:
	var f := FrameBox.make(C.chosen.lightened(0.12), C.chosen.lightened(0.12), 0.0, Vector4(0, pad, 0, pad))
	f.right = Color(0.89, 0.82, 1.0)
	return f


static func _chosen_row(pad: Vector4) -> StyleBox:
	var s := box(Color(C.chosen_low, 0.75), C.lilac, 0, 2, pad)
	s.border_width_left = 3
	return s


## A box that runs from one colour at the top to another at its foot, in an iron frame with a fine line on either side
## of it. `iron` is the width of the frame, 0 for none; `ring` colours the outer line. Drawn, not a picture: it stays
## sharp at any size of screen. The frame lies inside the box, so nothing beside it moves.
class FrameBox extends StyleBox:
	@export var top: Color
	@export var low: Color
	@export var iron := 4.0
	@export var ring: Color
	@export var strength := 1.0
	@export var right := Color(0, 0, 0, 0)       # set: the colours run to the side instead
	@export var foot_only := false               # the bar at the top of a page: iron along its foot, past both edges of the screen

	static func make(from: Color, to: Color, width: float, pad: Vector4, outer := Color(0, 0, 0, 0)) -> FrameBox:
		var f := FrameBox.new()
		f.top = from
		f.low = to
		f.iron = width
		f.ring = outer if outer.a > 0.0 else UiTheme.C.iron_line
		f.content_margin_left = pad.x
		f.content_margin_top = pad.y
		f.content_margin_right = pad.z
		f.content_margin_bottom = pad.w
		return f

	func _draw(on: RID, r: Rect2) -> void:
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			return
		var inner := r
		if foot_only:
			r = r.grow_individual(400.0, 0.0, 400.0, 0.0)
			inner = Rect2(r.position, r.size - Vector2(0, iron + 2.0))
			RenderingServer.canvas_item_add_rect(on, Rect2(r.position.x, inner.end.y, r.size.x, iron + 2.0), Color(UiTheme.C.iron_line, strength))
			RenderingServer.canvas_item_add_rect(on, Rect2(r.position.x, inner.end.y + 1.0, r.size.x, iron), Color(UiTheme.C.iron, strength))
		elif iron > 0.0:
			_rim(on, r, 1.0, ring)
			_rim(on, r.grow(-1.0), iron, UiTheme.C.iron)
			_rim(on, r.grow(-1.0 - iron), 1.0, Color(UiTheme.C.iron_line, 0.75) if ring == UiTheme.C.iron_line else Color(ring, 0.35))
			inner = r.grow(-2.0 - iron)
		if inner.size.x <= 0.0 or inner.size.y <= 0.0:
			return
		var a := Color(top, top.a * strength)
		var b := Color(low, low.a * strength)
		var pts := PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)])
		var cols := PackedColorArray([a, a, b, b])
		if right.a > 0.0:
			var c := Color(right, right.a * strength)
			cols = PackedColorArray([a, c, c, b])
		RenderingServer.canvas_item_add_polygon(on, pts, cols)

	func _rim(on: RID, r: Rect2, w: float, col: Color) -> void:
		if r.size.x <= w * 2.0 or r.size.y <= w * 2.0:
			return
		col.a *= strength
		for side: Rect2 in [Rect2(r.position, Vector2(r.size.x, w)), Rect2(Vector2(r.position.x, r.end.y - w), Vector2(r.size.x, w)),
				Rect2(r.position + Vector2(0, w), Vector2(w, r.size.y - w * 2.0)), Rect2(Vector2(r.end.x - w, r.position.y + w), Vector2(w, r.size.y - w * 2.0))]:
			RenderingServer.canvas_item_add_rect(on, side, col)


# --- Little builders --------------------------------------------------------

static func label(text: String, variation := "", wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = variation
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


static func button(text: String, variation := "") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = variation
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


static func panel(variation := "Glass") -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = variation
	return p


static func vbox(sep := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func hbox(sep := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func spacer(h := 0, w := 0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(w, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if h == 0 and w == 0:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


## A fine line across.
static func divider(centered := true, width := 0.0) -> Control:
	var d := Divider.new()
	d.centered = centered
	d.custom_minimum_size = Vector2(width, 12)
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL if width == 0.0 else Control.SIZE_SHRINK_CENTER
	return d


## A thing up close: large, on plain violet, the full width of the card.
static func item_banner(it: Dictionary, high := 98.0) -> Control:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", FrameBox.make(Color(0.150, 0.110, 0.300), Color(0.325, 0.220, 0.610), 2.0, Vector4(8, 7, 8, 7)))
	p.custom_minimum_size.y = high
	var g := ItemGlyph.new()
	g.pips = false      # its worth is in the line under the name
	g.item = it
	g.custom_minimum_size = Vector2(high - 14.0, high - 14.0)
	g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	p.add_child(g)
	return p


## What scrolls keeps a little way off its scroll bar.
static func off_bar(what: Control, gap := 10) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.mouse_filter = Control.MOUSE_FILTER_PASS
	m.add_theme_constant_override("margin_right", gap)
	m.add_child(what)
	return m


## A keyboard key drawn as a small cap, followed by its meaning.
static func key_hint(key: String, meaning: String) -> HBoxContainer:
	var h := hbox(6)
	var k := label("", "KeyCap")
	Controls.say(k, key)      # "{action}" shows whatever key that is bound to
	k.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	h.add_child(k)
	var m := label(meaning, "Caption")
	h.add_child(m)
	return h


## A small coin + amount.
static func gold_amount(amount: int, size := 17) -> HBoxContainer:
	var h := hbox(6)
	var coin := Coin.new()
	coin.custom_minimum_size = Vector2(size * 0.9, size * 0.9)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(coin)
	var l := label(str(amount), "StatValue")
	letters(l, size)
	l.add_theme_color_override("font_color", C.gold_bright)
	h.add_child(l)
	return h


## Draws a diamond (lozenge) shape, used as bullets, markers and checkboxes.
## An item's worth without its colour: nothing for a common thing, one diamond for an uncommon one, up to four for a
## legendary one. Drawn in a row from `at`, the middle of the first. Loot's light carries the same (loot_beam.gdshader).
const RANK := {"common": 0, "uncommon": 1, "rare": 2, "epic": 3, "legendary": 4}


static func draw_pips(ci: CanvasItem, at: Vector2, rarity: String, r: float) -> void:
	var n: int = RANK.get(rarity, 0)
	if n == 0:
		return
	var col := rarity_color(rarity).lerp(Color.WHITE, 0.35)
	for i in n:
		draw_diamond(ci, at + Vector2(i * r * 2.5, 0), r + 1.5, Color(0.03, 0.025, 0.05, 0.92))
	for i in n:
		draw_diamond(ci, at + Vector2(i * r * 2.5, 0), r, col)


## The same as a thing of its own, for lines of text without a picture.
static func pips(rarity: String, r := 3.2) -> Control:
	var c := Control.new()
	var n: int = RANK.get(rarity, 0)
	c.custom_minimum_size = Vector2(n * r * 2.5, r * 2.0)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.visible = n > 0
	c.draw.connect(func() -> void: draw_pips(c, Vector2(r * 1.25, c.size.y * 0.5), rarity, r))
	return c


## A difference of a stat, after an arrow: up for better, down for worse, whatever its sign.
static func difference(text: String, better: bool) -> Control:
	var col: Color = C.good if better else C.bad
	var row := hbox(4)
	var l := label(text, "Caption")
	l.add_theme_color_override("font_color", col)
	var arrow := Control.new()
	arrow.custom_minimum_size = Vector2(14, 10)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.draw.connect(func() -> void:
		var up := 1.0 if better else -1.0
		var at := Vector2(5, arrow.size.y * 0.5)
		var pts := PackedVector2Array()
		for p: Vector2 in [Vector2(0, -5), Vector2(4.5, 0), Vector2(1.7, 0), Vector2(1.7, 5), Vector2(-1.7, 5), Vector2(-1.7, 0), Vector2(-4.5, 0)]:
			pts.append(at + p * Vector2(1, up))
		arrow.draw_colored_polygon(pts, col))
	row.add_child(arrow)
	row.add_child(l)
	return row


static func draw_diamond(ci: CanvasItem, center: Vector2, r: float, col: Color, filled := true, w := 1.0) -> void:
	var pts := PackedVector2Array([center + Vector2(0, -r), center + Vector2(r, 0),
			center + Vector2(0, r), center + Vector2(-r, 0)])
	if filled:
		ci.draw_colored_polygon(pts, col)
	else:
		pts.append(pts[0])
		ci.draw_polyline(pts, col, w, true)


class Divider extends Control:
	var centered := true

	## A fine line; the left-hand kind fades out to the right.
	func _draw() -> void:
		var y := size.y * 0.5
		var line: Color = UiTheme.C.iron_line
		if centered:
			draw_line(Vector2(0, y), Vector2(size.x, y), Color(line, 0.55), 1.0)
			return
		var pts := PackedVector2Array([Vector2(0, y), Vector2(size.x, y)])
		draw_polyline_colors(pts, PackedColorArray([Color(line, 0.9), Color(line, 0.12)]), 1.0)


class Coin extends Control:
	func _draw() -> void:
		var r := minf(size.x, size.y) * 0.5
		var c := size * 0.5
		draw_circle(c, r, Color(0.55, 0.38, 0.12))
		draw_circle(c + Vector2(-0.5, -0.5), r * 0.86, UiTheme.C.gold)
		draw_arc(c, r * 0.62, 0, TAU, 20, Color(1.0, 0.9, 0.6, 0.8), 1.0, true)
		UiTheme.draw_diamond(self, c, r * 0.3, Color(0.55, 0.38, 0.12))
