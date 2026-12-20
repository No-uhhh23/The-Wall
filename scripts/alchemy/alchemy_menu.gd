extends CanvasLayer
## The apothecary's station: the recipe book on the left, the chosen recipe in
## the middle, every herb and monster part in stock on the right. Brewing runs
## the game (brew_game.gd) on the same screen. visit() returns when closed.

signal closed

const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const Brewing := preload("res://scripts/alchemy/brewing.gd")
const HerbArt := preload("res://scripts/alchemy/herb_art.gd")
const Game := preload("res://scripts/alchemy/brew_game.gd")

var is_open := false
var wanted: Dictionary = {}     # recipe id -> who is waiting for it
var chosen := "dreamless_sleep"
var game: Control

var _root: Control
var _sheet: Control
var _book: VBoxContainer
var _page: VBoxContainer
var _stores: VBoxContainer
var _purse: HBoxContainer
var _rank: Label
var _note: Label
var _controller: Node
var _mouse := Input.MOUSE_MODE_CAPTURED


func _init() -> void:
	layer = 52
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_ui")


func _ready() -> void:
	_build()
	_root.visible = false


func visit() -> void:
	if is_open:
		return
	is_open = true
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hold(true)
	for id: String in wanted:
		chosen = id
	_root.visible = true
	_sheet.visible = true
	_note.text = ""
	_refresh()
	_sheet.modulate.a = 0.0
	create_tween().tween_property(_sheet, "modulate:a", 1.0, 0.22)
	UiSfx.play("open")
	await closed


func close() -> void:
	if not is_open or game.visible:
		return
	is_open = false
	ShopMenu.closed_frame = Engine.get_process_frames()   # the GameMenu's guard
	_root.visible = false
	_hold(false)
	Input.mouse_mode = _mouse
	UiSfx.play("close")
	Brewing.save()
	closed.emit()


func _input(ev: InputEvent) -> void:
	if not is_open or not ev is InputEventKey:
		return
	if game.visible:
		if ev.physical_keycode == KEY_SPACE and not ev.echo:
			game.key(ev.pressed)
		get_viewport().set_input_as_handled()
	elif ev.pressed and not ev.echo and ev.physical_keycode in [KEY_ESCAPE, KEY_E, KEY_TAB]:
		get_viewport().set_input_as_handled()
		close()


func brew(id: String) -> void:
	if game.visible or not Brewing.can_brew(id):
		return
	Brewing.use_up(id)
	_sheet.visible = false
	game.start(id)
	var score: float = await game.finished
	var q: int = Brewing.finish(id, score)
	Brewing.save()
	_sheet.visible = true
	var what := "%s %s" % [Items.QUALITY[q], Items.RECIPES[id].name]
	_say("%s. Take it to %s." % [what, wanted[id]] if wanted.has(id) else "%s, corked and in your bag." % what, true)
	_refresh()


func _say(text: String, good: bool) -> void:
	_note.text = text
	_note.add_theme_color_override("font_color", UiTheme.C.good if good else UiTheme.C.bad)


func _hold(hold: bool) -> void:
	if not is_instance_valid(_controller):
		var scene := get_tree().current_scene
		_controller = scene.find_child("PlayerController", true, false) if scene else null
	if _controller == null:
		return
	_controller.process_mode = Node.PROCESS_MODE_DISABLED if hold else Node.PROCESS_MODE_INHERIT
	var body := _controller.get_parent()
	if hold and "move_intent" in body:
		body.move_intent = Vector3.ZERO
		body.wants_sprint = false


# ------------------------------------------------------------------- the page

func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _glyph(id: String, px: float) -> Control:
	var g: Control
	if Items.HERBS.has(id):
		g = HerbArt.new()
		g.herb = id
	else:
		g = ItemGlyph.new()
		g.item = PlayerData.item(StringName(id))
	g.custom_minimum_size = Vector2(px, px)
	g.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return g


func _refresh() -> void:
	_clear(_purse)
	_purse.add_child(UiTheme.gold_amount(PlayerData.gold, 22))
	var r: int = Brewing.rank()
	var served := int(Brewing.data().served)
	_rank.text = "%s  -  %d served" % [Items.RANKS[r][0], served]
	if r + 1 < Items.RANKS.size():
		_rank.text += "  -  new recipes after %d more" % (int(Items.RANKS[r + 1][1]) - served)
	_fill_book(r)
	_fill_page()
	_fill_stores(r)


func _choose(id: String) -> void:
	chosen = id
	_refresh()


func _fill_book(r: int) -> void:
	_clear(_book)
	for id: String in Items.RECIPES:
		var rec: Dictionary = Items.RECIPES[id]
		var know := int(rec.rank) <= r
		var b := Button.new()
		b.theme_type_variation = "ListButton"
		b.custom_minimum_size = Vector2(0, 46)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.disabled = not know
		b.text = "      " + (String(rec.name) if know else ["", "For an Apothecary", "For a Trusted Apothecary", "For a Master Apothecary"][int(rec.rank)])
		if id == chosen:
			b.add_theme_color_override("font_color", UiTheme.C.gold_bright)
		var dot := ColorRect.new()
		dot.color = rec.color if know else Color(0.25, 0.23, 0.25)
		dot.size = Vector2(10, 24)
		dot.position = Vector2(10, 11)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(dot)
		if know:
			var tag := UiTheme.label("wanted" if wanted.has(id) else ("ready" if Brewing.can_brew(id) else ""), "Caption")
			b.add_child(tag)
			tag.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
			tag.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			tag.offset_right = -12
			tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
			tag.add_theme_color_override("font_color", UiTheme.C.gold_bright if wanted.has(id) else UiTheme.C.good)
		b.pressed.connect(_choose.bind(id))
		_book.add_child(b)


func _fill_page() -> void:
	_clear(_page)
	var rec: Dictionary = Items.RECIPES[chosen]
	var t := UiTheme.label(rec.name, "HeadingLarge")
	t.add_theme_color_override("font_color", (rec.color as Color).lightened(0.35))
	_page.add_child(t)
	_page.add_child(UiTheme.label(rec["for"], "Italic", true))
	_page.add_child(UiTheme.label("Explorers pay about %d gold. Drink it yourself and it restores %d health." % [rec.price, rec.heal], "Caption", true))
	if wanted.has(chosen):
		var w := UiTheme.label("%s is waiting for this." % wanted[chosen], "")
		w.add_theme_color_override("font_color", UiTheme.C.gold_bright)
		_page.add_child(w)
	_page.add_child(UiTheme.divider())
	for id: String in rec.need:
		var n := int(rec.need[id])
		var have: int = Brewing.stored(id)
		var h := UiTheme.hbox(12)
		h.add_child(_glyph(id, 46))
		var l := UiTheme.label("%s  x%d" % [PlayerData.item(StringName(id)).name, n], "")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var s := UiTheme.label("%d in stock" % have, "Caption")
		s.add_theme_color_override("font_color", UiTheme.C.good if have >= n else UiTheme.C.bad)
		h.add_child(s)
		_page.add_child(h)
		if have < n:
			_page.add_child(UiTheme.label("Pick it in the field out back." if Items.HERBS.has(id) else "Hunt for it past the Wall, or buy one from the hunters on the right.", "Caption", true))
	_page.add_child(UiTheme.spacer(8))
	var go := UiTheme.button("Brew", "PrimaryButton")
	go.custom_minimum_size.y = 52
	go.disabled = not Brewing.can_brew(chosen)
	go.pressed.connect(brew.bind(chosen))
	_page.add_child(go)
	var bag := PlayerData.count_of(StringName(chosen))
	if bag > 0:
		_page.add_child(UiTheme.label("%d already bottled in your bag." % bag, "Caption"))


func _unpack() -> void:
	_say("Put %d away on the shelves." % Brewing.unpack(), true)
	_refresh()


func _buy(id: String) -> void:
	var err: String = Brewing.buy_part(id)
	if err == "":
		UiSfx.play("coin")
		_say("%s: the hunters' runner leaves one on the sill." % PlayerData.item(StringName(id)).name, true)
	else:
		_say(err, false)
	_refresh()


func _fill_stores(r: int) -> void:
	_clear(_stores)
	var carried: int = Brewing.carried_parts()
	if carried > 0:
		var u := UiTheme.button("Unpack %d monster part%s from your bag" % [carried, "" if carried == 1 else "s"], "PrimaryButton")
		u.pressed.connect(_unpack)
		_stores.add_child(u)
	_stores.add_child(UiTheme.label("HERBS", "Subheading"))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	for id: String in Items.HERBS:
		var h := UiTheme.hbox(6)
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(_glyph(id, 36))
		h.add_child(UiTheme.label("%s  %d" % [Items.HERBS[id].name, Brewing.stored(id)], ""))
		grid.add_child(h)
	_stores.add_child(grid)
	_stores.add_child(UiTheme.label("MONSTER PARTS", "Subheading"))
	for id: String in Brewing.parts():
		var useful := false
		for rec: Dictionary in Items.RECIPES.values():
			useful = useful or (rec.need.has(id) and int(rec.rank) <= r)
		if not useful and Brewing.stored(id) == 0:
			continue
		var h := UiTheme.hbox(8)
		h.add_child(_glyph(id, 36))
		var l := UiTheme.label("%s  %d" % [PlayerData.item(StringName(id)).name, Brewing.stored(id)], "")
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		var b := UiTheme.button("Buy  %d gold" % Brewing.part_price(id), "GhostButton")
		b.disabled = PlayerData.gold < Brewing.part_price(id)
		b.pressed.connect(_buy.bind(id))
		h.add_child(b)
		_stores.add_child(h)


func _column(parent: Container, title: String, wide: float) -> VBoxContainer:
	var p := UiTheme.panel("Card")
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.size_flags_stretch_ratio = wide
	parent.add_child(p)
	var v := UiTheme.vbox(8)
	p.add_child(v)
	v.add_child(UiTheme.label(title, "Subheading"))
	v.add_child(UiTheme.divider(false))
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(s)
	var list := UiTheme.vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(list)
	return list


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	var back := ColorRect.new()
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://scenes/ui/menus/menu_backdrop.gdshader")
	mat.set_shader_parameter("fade", 1.0)
	back.material = mat
	_root.add_child(back)
	_sheet = MarginContainer.new()
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		_sheet.add_theme_constant_override("margin_" + side, 54)
	_sheet.add_theme_constant_override("margin_top", 26)
	_sheet.add_theme_constant_override("margin_bottom", 16)
	_root.add_child(_sheet)
	var col := UiTheme.vbox(10)
	_sheet.add_child(col)
	var head := UiTheme.hbox(12)
	var who := UiTheme.vbox(0)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.add_child(UiTheme.label("MOSS & WILDFLOWER", "HeadingLarge"))
	_rank = UiTheme.label("", "Italic")
	who.add_child(_rank)
	head.add_child(who)
	_purse = UiTheme.hbox(4)
	head.add_child(_purse)
	col.add_child(head)
	col.add_child(UiTheme.divider())
	var body := UiTheme.hbox(16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)
	_book = _column(body, "RECIPES", 1.0)
	_page = _column(body, "AT THE BENCH", 1.1)
	_stores = _column(body, "YOUR STORES", 1.15)
	var foot := UiTheme.hbox(18)
	_note = UiTheme.label("", "")
	_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_note)
	foot.add_child(UiTheme.key_hint("Esc", "Leave the bench"))
	col.add_child(foot)
	game = Game.new()
	_root.add_child(game)
