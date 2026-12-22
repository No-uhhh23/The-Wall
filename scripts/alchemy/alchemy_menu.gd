extends CanvasLayer
## Lily's recipe book, open over the bench with the room behind it. Five
## ribbons: recipes, stores, shelf, people, bench. Brewing closes the book and
## happens at the station itself (brew_station.gd). visit() returns when closed.

signal closed
signal bottled       # something on the shelf changed

const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const Brewing := preload("res://scripts/alchemy/brewing.gd")
const Explorers := preload("res://scripts/alchemy/explorers.gd")
const HerbArt := preload("res://scripts/alchemy/herb_art.gd")
const BottleArt := preload("res://scripts/alchemy/bottle_art.gd")
const Bottles := preload("res://scripts/alchemy/bottles.gd")
const Station := preload("res://scripts/alchemy/brew_station.gd")
const Sfx := preload("res://scripts/alchemy/alchemy_sfx.gd")

const TABS := [["recipes", "Recipes", Color(0.55, 0.12, 0.14)], ["stores", "Stores", Color(0.24, 0.40, 0.22)], ["shelf", "Shelf", Color(0.20, 0.30, 0.52)],
	["people", "People", Color(0.45, 0.22, 0.46)], ["bench", "Bench", Color(0.62, 0.42, 0.14)]]
const INK := Color(0.25, 0.15, 0.10)
const FADED := Color(0.44, 0.32, 0.22)
const RED := Color(0.58, 0.10, 0.10)
const GREEN := Color(0.20, 0.40, 0.16)
const SIZE := Vector2(1064, 572)

var is_open := false
var wanted: Dictionary = {}     # recipe id -> who is waiting for it
var chosen := "dreamless_sleep"
var tab := "recipes"
var person := ""
var batch := 1
var station: Node3D
var work: Node

var _root: Control
var _shade: ColorRect
var _book: Control
var _left: VBoxContainer
var _right: VBoxContainer
var _ribbons: HBoxContainer
var _note: Label
var _view: SubViewport
var _show_bottle: Node3D
var _player: Node3D
var _controller: Node
var _mouse := Input.MOUSE_MODE_CAPTURED
var _hid: Array = []


func _init() -> void:
	layer = 52
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_ui")


func _ready() -> void:
	_build()
	_root.visible = false


func setup_station(home: Node3D, player: Node3D) -> void:
	_player = player
	station = Station.new()
	station.player = player
	station.setup(home, self)
	station.step_began.connect(_lily_at_work)


func visit() -> void:
	if is_open:
		return
	is_open = true
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hold(true)
	for id: String in wanted:
		chosen = id
		tab = "recipes"
	batch = 1
	_open_book()
	await closed


func _open_book() -> void:
	_root.visible = true
	_note.text = ""
	_refresh()
	_root.modulate.a = 0.0
	_book.pivot_offset = SIZE * 0.5
	_book.scale = Vector2(0.94, 0.94)
	var tw := create_tween().set_parallel()
	tw.tween_property(_root, "modulate:a", 1.0, 0.2)
	tw.tween_property(_book, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	Sfx.play(self, "page", randf_range(0.9, 1.0), -8.0)


func close() -> void:
	if not is_open or (station and station.busy):
		return
	is_open = false
	ShopMenu.closed_frame = Engine.get_process_frames()   # the GameMenu's guard
	_hold(false)
	Input.mouse_mode = _mouse
	Sfx.play(self, "page", 0.8, -11.0)
	Brewing.save()
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.14)
	tw.tween_callback(func() -> void: _root.visible = is_open)
	closed.emit()


func _input(ev: InputEvent) -> void:
	if not is_open or (station and station.busy):
		return
	if ev is InputEventJoypadButton and ev.pressed:
		if ev.button_index == JOY_BUTTON_B:
			get_viewport().set_input_as_handled()
			close()
		elif ev.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]:
			get_viewport().set_input_as_handled()
			var keys := TABS.map(func(t: Array) -> String: return t[0])
			_turn_to(keys[posmod(keys.find(tab) + (1 if ev.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), keys.size())])
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.physical_keycode in [KEY_ESCAPE, KEY_E, KEY_TAB]:
			get_viewport().set_input_as_handled()
			close()
		elif ev.physical_keycode >= KEY_1 and ev.physical_keycode < KEY_1 + TABS.size():
			get_viewport().set_input_as_handled()
			_turn_to(TABS[ev.physical_keycode - KEY_1][0])


func brew(id: String, count := 1) -> void:
	if station == null or station.busy or not Brewing.can_brew(id, count):
		return
	Brewing.use_up(id, count)
	create_tween().tween_property(_root, "modulate:a", 0.0, 0.25)
	_hide_rest(true)
	var score: float = await station.brew(id, count)
	_hide_rest(false)
	Brewing.save()
	bottled.emit()
	if not is_open:
		return
	if score >= 0.0 and wanted.has(id):
		_root.visible = false       # someone is waiting for it: straight back to them
		close()
		return
	batch = 1
	_open_book()
	if score < 0.0:
		_say("You let that one go.", false)
	else:
		var it: Dictionary = PlayerData.item(station.result.id)
		_say("%s, corked and on the shelf." % (it.name if count == 1 else "%s x%d" % [it.name, count]), true)


## The rest of the screen gets out of the way while she works.
func _hide_rest(on: bool) -> void:
	if not on:
		for l in _hid:
			if is_instance_valid(l):
				l.visible = true
		_hid.clear()
		return
	for l: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if l != self and l.visible and l.layer < 100:
			l.visible = false
			_hid.append(l)


## Lily talks to her pot, now and then.
func _lily_at_work(step: String) -> void:
	var key := step
	var often := 0.3
	if step == "grind" and randf() < 0.6:
		key = "start"
		often = 1.0
	elif step == "done":
		key = ["cloudy", "fine", "flawless", "masterwork"][int(station.result.quality)]
		often = 1.0
	if randf() > often:
		return
	var words: String = (Explorers.SAYS[key] as Array).pick_random()
	station.hud.say(words)
	var people := get_node_or_null("/root/People")
	if people and people.get("voice") and is_instance_valid(_player):
		people.voice.say_at(Explorers.LILY, words, _player, _player)


func _say(text: String, good: bool) -> void:
	_note.text = text
	_note.add_theme_color_override("font_color", UiTheme.C.good if good else UiTheme.C.bad)


func _hold(hold: bool) -> void:
	_hush(hold)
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


## The bars, clock and compass of the open world step aside while she works.
func _hush(on: bool) -> void:
	for n: Node in _hid:
		if is_instance_valid(n):
			n.set("visible", true)
	_hid.clear()
	var scene := get_tree().current_scene
	if not on or scene == null:
		return
	for l: CanvasLayer in scene.find_children("*", "CanvasLayer", true, false):
		if l.visible and l.layer > 0 and l.layer < 20:
			_hid.append(l)
	var zone := scene.get_node_or_null("HUD/ZoneLabel") as CanvasItem     # the clock goes by this one
	if zone and zone.visible:
		_hid.append(zone)
	for n: Node in _hid:
		n.set("visible", false)


# ------------------------------------------------------------------ little things

func _clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


func _ink(text: String, px := 17, kind := "body", col := INK, wrap := false) -> Label:
	var l := UiTheme.label(text, "", wrap)
	l.add_theme_font_override("font", UiTheme.font(kind))
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_shadow_color", Color(1, 0.97, 0.85, 0.35))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _row(sep := 10) -> HBoxContainer:
	var h := UiTheme.hbox(sep)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return h


func _grow(c: Control) -> Control:
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


func _rule() -> Control:
	var c := Control.new()
	c.custom_minimum_size.y = 9
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var m := c.size * 0.5
		c.draw_line(Vector2(0, m.y), Vector2(m.x - 9, m.y), Color(INK, 0.45), 1.0, true)
		c.draw_line(Vector2(m.x + 9, m.y), Vector2(c.size.x, m.y), Color(INK, 0.45), 1.0, true)
		UiTheme.draw_diamond(c, m, 4.0, Color(RED, 0.8)))
	return c


## A button written on the page. kind: "line" (a row), "seal" (the main one), "small".
func _button(text: String, kind := "small") -> Button:
	var b := Button.new()
	b.text = text
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var pad := Vector4(8, 3, 8, 3) if kind == "line" else (Vector4(20, 8, 20, 8) if kind == "seal" else Vector4(11, 4, 11, 4))
	var seal := kind == "seal"
	b.add_theme_font_override("font", UiTheme.font("heading_bold" if seal else "body"))
	b.add_theme_font_size_override("font_size", 16 if seal else 15)
	var normal := UiTheme.box(Color(0.52, 0.09, 0.10) if seal else Color(INK, 0.0 if kind == "line" else 0.05), Color(0.30, 0.04, 0.05) if seal else Color(INK, 0.0 if kind == "line" else 0.5), 1, 4, pad)
	var hover := UiTheme.box(Color(0.66, 0.14, 0.14) if seal else Color(INK, 0.10), Color(0.85, 0.62, 0.28) if seal else Color(INK, 0.55), 1, 4, pad)
	var focus := UiTheme.box(Color(0, 0, 0, 0), Color(0.62, 0.38, 0.12), 2, 4)
	for s in [["normal", normal], ["hover", hover], ["pressed", hover], ["focus", focus]]:
		b.add_theme_stylebox_override(s[0], s[1])
	var dis: StyleBoxFlat = normal.duplicate()
	dis.bg_color.a *= 0.35
	dis.border_color.a *= 0.35
	b.add_theme_stylebox_override("disabled", dis)
	var col := Color(1.0, 0.94, 0.82) if seal else INK
	for n in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(n, col)
	b.add_theme_color_override("font_disabled_color", Color(col, 0.5))
	return b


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


func _stars(n: int, of := 5, px := 7.0, col := Color(0.76, 0.50, 0.10)) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(of * px * 2.3, px * 2.2)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		for i in of:
			var pts := PackedVector2Array()
			for k in 11:
				pts.append(Vector2(px * (1.1 + i * 2.3), c.size.y * 0.5) + Vector2.from_angle(-PI / 2 + k * PI / 5.0) * (px if k % 2 == 0 else px * 0.44))
			if i < n:
				c.draw_colored_polygon(pts.slice(0, 10), col)
			c.draw_polyline(pts, Color(INK, 0.75 if i < n else 0.35), 1.0, true))
	return c


func _bar(part: float, px := 8.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(60, px)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(INK, 0.16))
		c.draw_rect(Rect2(Vector2.ZERO, Vector2(c.size.x * part, c.size.y)), Color(0.70, 0.44, 0.10))
		c.draw_rect(Rect2(Vector2.ZERO, c.size), Color(INK, 0.6), false, 1.0))
	return c


func _coins(n: int, px := 17) -> HBoxContainer:
	var h := UiTheme.gold_amount(n, px)
	for l in h.find_children("*", "Label", true, false):
		l.add_theme_color_override("font_color", INK)
		l.add_theme_color_override("font_shadow_color", Color(1, 0.97, 0.85, 0.3))
	h.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return h


func _list(into: VBoxContainer, sep := 4) -> VBoxContainer:
	var s := ScrollContainer.new()
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.follow_focus = true
	into.add_child(s)
	var v := UiTheme.vbox(sep)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(v)
	return v


# --------------------------------------------------------------------- the pages

func _turn_to(which: String) -> void:
	if which == tab:
		return
	tab = which
	_note.text = ""
	Sfx.play(self, "page", randf_range(0.95, 1.1), -9.0)
	_refresh()
	for p: Control in [_left, _right]:
		p.modulate.a = 0.0
		create_tween().tween_property(p, "modulate:a", 1.0, 0.18)


func _refresh() -> void:
	_show_bottle = null
	_clear(_left)
	_clear(_right)
	_fill_ribbons()
	match tab:
		"recipes":
			_page_recipes()
			_page_recipe()
		"stores":
			_page_herbs()
			_page_parts()
		"shelf":
			_page_shelf()
			_page_bag()
		"people":
			_page_people()
			_page_person()
		"bench":
			_page_craft()
			_page_tools()


func _fill_ribbons() -> void:
	_clear(_ribbons)
	for t: Array in TABS:
		var on: bool = t[0] == tab
		var b := Button.new()
		b.text = t[1]
		b.custom_minimum_size = Vector2(118, 40 if on else 32)
		b.size_flags_vertical = Control.SIZE_SHRINK_END
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_font_override("font", UiTheme.font("heading_bold"))
		b.add_theme_font_size_override("font_size", 14)
		for s in ["normal", "hover", "pressed"]:
			var sb := UiTheme.box((t[2] as Color).lightened(0.12 if s == "hover" and not on else 0.0).darkened(0.0 if on else 0.3), Color(0.9, 0.7, 0.36, 0.8 if on else 0.35), 1, 4)
			sb.corner_radius_bottom_left = 0
			sb.corner_radius_bottom_right = 0
			sb.border_width_bottom = 0
			b.add_theme_stylebox_override(s, sb)
		b.add_theme_color_override("font_color", Color(1, 0.95, 0.84) if on else Color(0.92, 0.85, 0.74, 0.85))
		b.pressed.connect(_turn_to.bind(t[0]))
		_ribbons.add_child(b)


func _title(into: VBoxContainer, text: String, right: Control = null) -> void:
	var h := _row()
	h.add_child(_grow(_ink(text, 23, "heading_bold")))
	if right:
		h.add_child(right)
	into.add_child(h)
	into.add_child(_rule())


# --- recipes

func _page_recipes() -> void:
	_title(_left, "Recipes", _coins(PlayerData.gold, 18))
	var list := _list(_left, 1)
	var l: int = Brewing.level()
	for id: String in Items.RECIPES:
		var rec: Dictionary = Items.RECIPES[id]
		var know := int(rec.level) <= l
		var b := _button("", "line")
		b.custom_minimum_size = Vector2(0, 38)
		b.disabled = not know
		if id == chosen:
			b.add_theme_stylebox_override("normal", UiTheme.box(Color(0.72, 0.48, 0.16, 0.24), Color(0.55, 0.34, 0.10, 0.7), 1, 4))
		var h := UiTheme.hbox(8)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 6
		h.offset_right = -8
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		h.add_child(BottleArt.make(id, 34, 1, know))
		if know:
			h.add_child(_grow(_ink(rec.name, 18)))
			var tag := "%s waits" % String(wanted[id]).get_slice(" ", 0) if wanted.has(id) else ("ready" if Brewing.can_brew(id) else "")
			if wanted.has(id) and String(wanted[id]).begins_with("Little"):
				tag = "Hob waits"
			h.add_child(_ink(tag, 14, "italic", RED if wanted.has(id) else GREEN))
			h.add_child(_stars(Brewing.stars(id), 5, 5.0))
		else:
			h.add_child(_grow(_ink("A page still stuck to the next", 16, "italic", Color(FADED, 0.75))))
			h.add_child(_ink("level %d" % int(rec.level), 14, "italic", Color(FADED, 0.85)))
		b.pressed.connect(_choose.bind(id))
		list.add_child(b)
		if id == chosen:
			b.grab_focus.call_deferred()


func _choose(id: String) -> void:
	if id != chosen:
		Sfx.play(self, "page", 1.25, -16.0)
	chosen = id
	batch = mini(batch, maxi(1, _most()))
	_refresh()


## How many bottles one brew could fill, with what is in the jars.
func _most() -> int:
	var n := 0
	for k in Brewing.batch_max():
		if Brewing.can_brew(chosen, k + 1):
			n = k + 1
	return n


func _page_recipe() -> void:
	var rec: Dictionary = Items.RECIPES[chosen]
	_title(_right, rec.name)
	_right.add_child(_ink(rec["for"], 17, "italic", FADED, true))
	var mid := _row(6)
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_right.add_child(mid)
	var needs := UiTheme.vbox(5)
	needs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.add_child(needs)
	mid.add_child(_bottle_window())
	var short := ""
	for id: String in rec.need:
		var n := int(rec.need[id]) * batch
		var have: int = Brewing.stored(id)
		var h := _row(8)
		h.add_child(_glyph(id, 42))
		var v := UiTheme.vbox(0)
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(_ink("%d %s" % [n, PlayerData.item(StringName(id)).name], 17))
		v.add_child(_ink("%d in the jars" % have, 14, "italic", GREEN if have >= n else RED))
		h.add_child(v)
		needs.add_child(h)
		if have < n and short == "":
			short = "%s grows in the field out back." % Items.HERBS[id].name if Items.HERBS.has(id) else "Hunt for %s past the Wall, or buy it from the hunters under Stores." % PlayerData.item(StringName(id)).name
	needs.add_child(UiTheme.spacer(2))
	var know := _row(8)
	know.add_child(_ink("By heart", 15, "italic", FADED))
	know.add_child(_stars(Brewing.stars(chosen), 5, 7.0))
	needs.add_child(know)
	var pays := _row(6)
	pays.add_child(_ink("A fine one fetches about", 15, "italic", FADED))
	pays.add_child(_coins(Brewing.price_for(chosen), 15))
	needs.add_child(pays)
	if short != "":
		_right.add_child(_ink(short, 15, "italic", RED, true))
	elif wanted.has(chosen):
		_right.add_child(_ink("%s is waiting for this." % wanted[chosen], 16, "italic", RED))
	else:
		_right.add_child(_ink("Drink it yourself and it restores %d health." % rec.heal, 15, "italic", FADED))
	var foot := _row(12)
	if Brewing.batch_max() > 1:
		foot.add_child(_ink("Bottles", 15, "italic", FADED))
		for k in Brewing.batch_max():
			var b := _button(str(k + 1))
			b.disabled = not Brewing.can_brew(chosen, k + 1)
			if k + 1 == batch:
				b.add_theme_stylebox_override("normal", UiTheme.box(Color(0.72, 0.48, 0.16, 0.35), INK, 1, 4, Vector4(11, 4, 11, 4)))
			b.pressed.connect(func() -> void:
				batch = k + 1
				_refresh())
			foot.add_child(b)
	var go := _button("Brew it", "seal")
	go.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	go.custom_minimum_size.y = 46
	go.disabled = not Brewing.can_brew(chosen, batch)
	go.pressed.connect(func() -> void: brew(chosen, batch))
	foot.add_child(go)
	_right.add_child(foot)


## The real bottle, turning slowly on the page.
func _bottle_window() -> Control:
	var c := SubViewportContainer.new()
	c.custom_minimum_size = Vector2(186, 262)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.stretch = true
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.transparent_bg = true
	_view.msaa_3d = Viewport.MSAA_4X
	_view.size = Vector2i(186, 262)
	c.add_child(_view)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.93, 0.82)
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	_view.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -35, 0)
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 1.1
	_view.add_child(sun)
	var tall := Bottles.height(Bottles.shape_of(chosen))
	var cam := Camera3D.new()
	cam.fov = 26
	cam.position = Vector3(0, tall * 0.5 + 0.11, 0.62)
	_view.add_child(cam)
	cam.look_at_from_position(cam.position, Vector3(0, tall * 0.5 + 0.008, 0))
	_show_bottle = Bottles.make(chosen, [1, 1, 2, 2, 3, 3][Brewing.stars(chosen)])
	_view.add_child(_show_bottle)
	return c


func _process(delta: float) -> void:
	if is_open and is_instance_valid(_show_bottle):
		_show_bottle.rotate_y(delta * 0.6)


# --- stores

func _page_herbs() -> void:
	_title(_left, "From the garden")
	var list := _list(_left, 5)
	for id: String in Items.HERBS:
		var h := _row(10)
		h.add_child(_glyph(id, 48))
		var v := UiTheme.vbox(-2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		v.add_child(_ink(Items.HERBS[id].name, 18))
		v.add_child(_ink(Items.HERBS[id].note, 15, "italic", FADED))
		h.add_child(v)
		var n: int = Brewing.stored(id)
		h.add_child(_ink(str(n), 22, "heading", INK if n > 0 else Color(RED, 0.8)))
		h.add_child(UiTheme.spacer(0, 8))
		list.add_child(h)


func _page_parts() -> void:
	_title(_right, "From past the Wall", _coins(PlayerData.gold, 18))
	var carried: int = Brewing.carried_parts()
	if carried > 0:
		var u := _button("Put away %d from your bag" % carried, "seal")
		u.pressed.connect(func() -> void:
			_say("%d put away in the jars." % Brewing.unpack(), true)
			Sfx.play(self, "clink", 1.0, -10.0)
			_refresh())
		_right.add_child(u)
	var list := _list(_right, 5)
	var known: Array = Brewing.known()
	for id: String in Brewing.parts():
		var useful: bool = known.any(func(r: String) -> bool: return Items.RECIPES[r].need.has(id))
		if not useful and Brewing.stored(id) == 0:
			continue
		var h := _row(8)
		h.add_child(_glyph(id, 40))
		h.add_child(_grow(_ink(PlayerData.item(StringName(id)).name, 17)))
		h.add_child(_ink(str(Brewing.stored(id)), 20, "heading", INK if Brewing.stored(id) > 0 else Color(RED, 0.8)))
		h.add_child(UiTheme.spacer(0, 4))
		var b := _button("Buy  %d" % Brewing.part_price(id))
		b.custom_minimum_size.x = 78
		b.tooltip_text = "The hunters sell theirs dear."
		b.disabled = PlayerData.gold < Brewing.part_price(id)
		b.pressed.connect(_buy.bind(id))
		h.add_child(b)
		list.add_child(h)


func _buy(id: String) -> void:
	var err: String = Brewing.buy_part(id)
	if err == "":
		UiSfx.play("coin")
		_say("%s: the hunters' runner leaves one on the sill." % PlayerData.item(StringName(id)).name, true)
	else:
		_say(err, false)
	_refresh()


# --- shelf

func _page_shelf() -> void:
	_title(_left, "On the shelf")
	var list := _list(_left, 3)
	var ids: Array = []
	for k: StringName in Brewing.on_shelf():
		if not ids.has(k):
			ids.append(k)
	if ids.is_empty():
		list.add_child(_ink("Nothing yet. What you brew stands here until somebody needs it, or you do.", 17, "italic", FADED, true))
	for k: StringName in ids:
		list.add_child(_bottle_row(k, Brewing.shelf_count(k), "Take one", func() -> void:
			if Brewing.take_off_shelf(k):
				PlayerData.add_item(k, 1)
			_moved()))


func _page_bag() -> void:
	_title(_right, "In your bag")
	_right.add_child(_ink("Bottles you carry will mend you past the Wall. Customers are served from the shelf first, then from here.", 15, "italic", FADED, true))
	var list := _list(_right, 3)
	for id: String in Items.RECIPES:
		for q in [3, 2, 1, 0]:
			var k: StringName = Items.bottle_id(id, q)
			var n := PlayerData.count_of(k)
			if n > 0:
				list.add_child(_bottle_row(k, n, "Put back", func() -> void:
					if PlayerData.remove_item(k, 1):
						Brewing.shelve(k)
					_moved()))


func _bottle_row(k: StringName, n: int, does: String, act: Callable) -> Control:
	var h := _row(8)
	var q: int = Items.quality_of(k)
	h.add_child(BottleArt.make(Items.recipe_of(k), 44, q))
	var v := UiTheme.vbox(-3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.add_child(_ink("%s%s" % [Items.RECIPES[Items.recipe_of(k)].name, "  x%d" % n if n > 1 else ""], 17))
	v.add_child(_ink("%s, restores %d" % [Items.QUALITY[q], int(PlayerData.item(k).stats.heal)], 14, "italic", FADED))
	h.add_child(v)
	var b := _button(does)
	b.pressed.connect(act)
	h.add_child(b)
	return h


func _moved() -> void:
	Sfx.play(self, "clink", randf_range(0.95, 1.05), -10.0)
	bottled.emit()
	_refresh()


# --- people

func _page_people() -> void:
	var today: Dictionary = Brewing.today()
	_title(_left, "People")
	_left.add_child(_ink("Today: %d served, %d gold. %s" % [int(today.get("served", 0)), int(today.get("gold", 0)),
		"That was everyone for today." if int(today.came) >= Brewing.day_limit() else "The door is open until dusk."], 15, "italic", FADED, true))
	var list := _list(_left, 2)
	var met: Array = Explorers.PEOPLE.filter(func(p: Dictionary) -> bool: return not Brewing.memory(p.name).is_empty())
	if met.is_empty():
		person = ""
		list.add_child(_ink("Everyone who buys from you gets a line here. Nobody yet.", 17, "italic", FADED, true))
	elif not met.any(func(p: Dictionary) -> bool: return p.name == person):
		person = met[0].name
	for p: Dictionary in met:
		var b := _button("", "line")
		b.custom_minimum_size = Vector2(0, 42)
		if p.name == person:
			b.add_theme_stylebox_override("normal", UiTheme.box(Color(0.72, 0.48, 0.16, 0.24), Color(0.55, 0.34, 0.10, 0.7), 1, 4))
		var h := UiTheme.hbox(8)
		h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 10
		h.offset_right = -10
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(h)
		h.add_child(_grow(_ink(p.name, 18)))
		h.add_child(_stars(int(Brewing.memory(p.name).get("chapter", 0)), (p.story as Array).size(), 5.0, Color(0.45, 0.22, 0.46)))
		b.pressed.connect(func() -> void:
			person = p.name
			_refresh())
		list.add_child(b)


## What they have told her so far, as she wrote it down.
func _page_person() -> void:
	if person == "":
		return
	var p: Dictionary = Explorers.find(person)
	var m: Dictionary = Brewing.memory(person)
	_title(_right, person)
	_right.add_child(_ink("%d visit%s. Last took home a %s %s." % [int(m.get("visits", 1)), "" if int(m.get("visits", 1)) == 1 else "s",
		String(Items.QUALITY[int(m.get("quality", 1))]).to_lower(), Items.RECIPES[m.get("potion", "mending_draught")].name], 15, "italic", FADED, true))
	var list := _list(_right, 9)
	var told := int(m.get("chapter", 0))
	for i in mini(told, (p.story as Array).size()):
		var words := []
		for l: Variant in p.story[i]:
			if l is Dictionary:
				var pick: Array = l.ask[int(m.get("said%d" % i, 0))]
				words.append("I said: \"%s\"" % pick[0])
				words.append("\"%s\"" % pick[1])
			elif l[0] == "@":
				words.append("\"%s\"" % l[1])
		list.add_child(_ink(" ".join(words), 16, "italic", INK, true))
	if told == 0:
		list.add_child(_ink("Hasn't said much yet. Ask what the news is.", 16, "italic", FADED, true))
	elif told < (p.story as Array).size():
		list.add_child(_ink("There's more to this.", 15, "italic", FADED))
	if m.get("gifted", false):
		var g := _row(8)
		g.add_child(_glyph(p.gift, 44))
		g.add_child(_grow(_ink("Gave me %s." % PlayerData.item(StringName(p.gift)).name, 17, "body", RED, true)))
		_right.add_child(g)


# --- bench

func _page_craft() -> void:
	var l: int = Brewing.level()
	_title(_left, "Your craft")
	_left.add_child(_ink("%s" % Brewing.title(), 21, "heading", RED))
	var h := _row(10)
	h.add_child(_ink("Level %d" % l, 16))
	h.add_child(_bar(Brewing.level_part(), 11.0))
	_left.add_child(h)
	_left.add_child(_ink("Every brew teaches you something, and so does everyone you serve. A better level means wider gold on the gauges, better prices and harder recipes.", 15, "italic", FADED, true))
	_left.add_child(_rule())
	var list := _list(_left, 5)
	for k in range(l + 1, Items.CRAFT_XP.size() + 1):
		var news := []
		if Items.TITLES.has(k):
			news.append(Items.TITLES[k])
		for id: String in Items.RECIPES:
			if int(Items.RECIPES[id].level) == k:
				news.append(Items.RECIPES[id].name)
		if Items.LEVEL_NEWS.has(k):
			news.append(Items.LEVEL_NEWS[k])
		if news.is_empty():
			continue
		var r := _row(10)
		var n := _ink(str(k), 18, "heading", FADED)
		n.custom_minimum_size.x = 26
		n.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		r.add_child(n)
		r.add_child(_grow(_ink(". ".join(news.map(func(s: String) -> String: return s.trim_suffix("."))) + ".", 16, "body", INK, true)))
		list.add_child(r)
	if l >= Items.CRAFT_XP.size():
		list.add_child(_ink("There is nobody left to learn it from. Now they learn it from you.", 17, "italic", INK, true))


func _page_tools() -> void:
	_title(_right, "For the bench", _coins(PlayerData.gold, 18))
	var list := _list(_right, 9)
	for id: String in Items.TOOLS:
		var t: Dictionary = Items.TOOLS[id]
		var own: bool = Brewing.has_tool(id)
		var h := _row(10)
		var v := UiTheme.vbox(-1)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_child(_ink(t.name, 18))
		v.add_child(_ink(t.text, 15, "italic", FADED, true))
		h.add_child(v)
		if own:
			h.add_child(_ink("yours", 16, "italic", GREEN))
		elif Brewing.level() < int(t.level):
			h.add_child(_ink("level %d" % int(t.level), 15, "italic", FADED))
		else:
			var b := _button("Buy  %d" % int(t.price))
			b.disabled = PlayerData.gold < int(t.price)
			b.pressed.connect(func() -> void:
				var err: String = Brewing.buy_tool(id)
				if err == "":
					UiSfx.play("coin")
					_say("%s, set out on the bench." % t.name, true)
				else:
					_say(err, false)
				_refresh())
			h.add_child(b)
		list.add_child(h)


# --------------------------------------------------------------------- the book

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	_shade = ColorRect.new()
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade.color = Color(0.05, 0.03, 0.04, 0.45)
	_root.add_child(_shade)
	var mid := CenterContainer.new()
	mid.set_anchors_preset(Control.PRESET_FULL_RECT)
	mid.offset_top = 14
	_root.add_child(mid)
	_book = Control.new()
	_book.custom_minimum_size = SIZE
	mid.add_child(_book)
	_ribbons = UiTheme.hbox(10)
	_ribbons.position = Vector2(58, -30)
	_ribbons.size = Vector2(SIZE.x - 116, 40)
	_book.add_child(_ribbons)
	var art := ColorRect.new()
	art.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/recipe_book.gdshader")
	mat.set_shader_parameter("px", SIZE)
	art.material = mat
	_book.add_child(art)
	for side in 2:
		var v := UiTheme.vbox(6)
		v.position = Vector2(54 + side * (SIZE.x * 0.5 - 6), 46)
		v.size = Vector2(SIZE.x * 0.5 - 100, SIZE.y - 92)
		_book.add_child(v)
		if side == 0:
			_left = v
		else:
			_right = v
	_note = UiTheme.label("", "")
	_note.position = Vector2(60, SIZE.y + 4)
	_note.size = Vector2(760, 24)
	_book.add_child(_note)
	var hint := UiTheme.key_hint("Esc", "Close the book")
	hint.position = Vector2(SIZE.x - 170, SIZE.y + 4)
	_book.add_child(hint)
