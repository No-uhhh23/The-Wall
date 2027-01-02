extends MenuTab
## Map: two charts, The Outpost (drawn from the plan of the
## plateau, inked) and The Beyond (a painted survey of the land past the
## Wall). Wheel to zoom, drag to pan, click a place in the list to find it.

const Carving := preload("res://scripts/polish/carving.gd")

var _mode := ""
var _view: MapView
var _legend: VBoxContainer
var _mode_buttons: Dictionary = {}
var _status: Label
var _title: Label
var _subtitle: Label
var _fresh: Dictionary = {}   # an X just read off a fragment, until the chart is there to draw it on
var _fresh_text := ""
var _habitat := ""            # the creature whose country is shown (show_habitat), "" for the plain chart
var _unfolded := false        # the whole sheet has been laid out for it


func _ready() -> void:
	var row := UiTheme.hbox(22)
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(row)

	var left := UiTheme.vbox(10)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	var frame := UiTheme.panel("Inset")
	frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame.add_theme_stylebox_override("panel", UiTheme.box(Color(0.03, 0.025, 0.04, 0.9), UiTheme.C.gold_line, 1, 3, Vector4(4, 4, 4, 4)))
	left.add_child(frame)
	_view = MapView.new()
	frame.add_child(_view)
	_view.chosen.connect(_on_chosen)
	_status = UiTheme.label("", "Italic")
	_status.set_anchors_preset(Control.PRESET_CENTER)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_view.add_child(_status)

	var side := UiTheme.vbox(10)
	side.custom_minimum_size.x = 260
	row.add_child(side)
	var modes := UiTheme.hbox(4)
	var group := ButtonGroup.new()
	for m in [["outpost", "THE OUTPOST"], ["beyond", "THE BEYOND"]]:
		var b := UiTheme.button(m[1], "TabButton")
		b.toggle_mode = true
		b.button_group = group
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			_set_mode(m[0])
			if menu and menu._pad_last and not _view.doors().is_empty():
				_view.grab_focus())
		modes.add_child(b)
		_mode_buttons[m[0]] = b
	side.add_child(modes)
	_title = UiTheme.label("", "HeadingLarge", true)
	side.add_child(_title)
	_subtitle = UiTheme.label("", "Italic", true)
	side.add_child(_subtitle)
	side.add_child(UiTheme.divider(false))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	_legend = UiTheme.vbox(0)
	_legend.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_legend)


func hints() -> Array:
	return [["Click", "Travel by an arch"], ["Wheel", "Zoom"], ["Drag", "Pan"], ["C", "Centre on you"]]


func on_shown() -> void:
	_habitat = ""
	var in_beyond := _in_beyond()
	if _mode == "":
		_set_mode("beyond" if in_beyond else "outpost")
	else:
		_set_mode(_mode)


func _unhandled_key_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.pressed and not event.echo and event.physical_keycode == KEY_C:
		_view.center_on_player()
		get_viewport().set_input_as_handled()


func _in_beyond() -> bool:
	var s := get_tree().current_scene
	return s != null and s.scene_file_path == BeyondTravel.BEYOND_SCENE


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _mode == "beyond" and _view.texture == null:
		var t := MapCharts.beyond()
		if t:
			_view.set_chart(t, false)
			_status.text = ""
			_fill_legend()
	_view.player = _find_player() if (_mode == "beyond") == _in_beyond() else null
	if _habitat != "" and not _unfolded and _view.texture and _view.size.x > 0.0:
		_unfolded = true
		_view.show_all()
	if not _fresh.is_empty() and _mode == "beyond" and _view.texture and _view.size.x > 0.0:
		_view.draw_mark(_fresh)
		_flash(_fresh_text)
		_fresh = {}


## Turns to the Beyond and draws this X (TreasureMaps mark) on it, stroke by stroke.
func show_mark(m: Dictionary, text: String) -> void:
	_set_mode("beyond")
	_view.unfinished = m.key
	_fresh = m
	_fresh_text = text


## Where this creature lives, from the Creatures page: its country in red ink, its lairs marked, the rest quiet.
func show_habitat(id: String) -> void:
	_habitat = id
	_unfolded = false
	_set_mode("beyond")
	if menu:
		menu._refresh_hints()


func _leave_habitat() -> void:
	_habitat = ""
	_set_mode("beyond")
	if menu:
		menu._refresh_hints()


## Back to the creature it was opened from.
func step_back() -> bool:
	if _habitat == "" or menu == null:
		return false
	menu.show_tab("creatures")
	return true


func back_word() -> String:
	return "Creatures" if _habitat != "" else "Close"


func _flash(text: String) -> void:
	var l := UiTheme.label(text, "Heading")
	l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	l.grow_horizontal = Control.GROW_DIRECTION_BOTH
	l.position.y += 46
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_color_override("font_color", Color(0.4, 0.05, 0.06))
	l.add_theme_color_override("font_outline_color", Color(0.95, 0.88, 0.72, 0.95))
	l.add_theme_constant_override("outline_size", 10)
	_view.add_child(l)
	var tw := l.create_tween()
	tw.tween_interval(4.0)
	tw.tween_property(l, "modulate:a", 0.0, 0.8)
	tw.tween_callback(l.queue_free)


func _set_mode(m: String) -> void:
	var first := m != _mode
	_mode = m
	if m != "beyond":
		_habitat = ""
	_mode_buttons[m].button_pressed = true
	_view.pins.clear()
	_view.aim = {}
	_view.texture = null
	_view.player = _find_player() if (m == "beyond") == _in_beyond() else null
	_status.text = ""
	if m == "beyond":
		_title.text = "The Beyond"
		_subtitle.text = "Surveyed by those who came back: twenty shafts, twenty ways in, and the long land north of the mountains."
		var t := MapCharts.beyond()
		if t:
			_view.set_chart(t, false)
		else:
			_status.text = "Charting the land beyond the Wall..."
	else:
		_title.text = "The Outpost"
		_subtitle.text = "Safe ground between the Wall and the drop. No blood is spilled here, save in the Duel Ring."
		if _in_beyond():
			if MapCharts.outpost_texture:
				_view.set_chart(MapCharts.outpost_texture, true)
			else:
				_status.text = "You have no chart of the Outpost with you."
		else:
			if MapCharts.outpost_texture == null:
				_status.text = "Sketching the Outpost..."
				await MapCharts.capture_outpost(self)
				_status.text = ""
			if MapCharts.side_textures.is_empty():
				_status.text = "Sketching the Outpost..."
				await MapCharts.capture_sides(self)
				_status.text = ""
			if _mode == "outpost":
				_view.set_chart(MapCharts.outpost_texture, true)
	if _view.texture and first:
		_view.reset_view()
	_fill_legend()


func _fill_legend() -> void:
	for c in _legend.get_children():
		c.queue_free()
	_view.pins.clear()
	_view.set_habitat(null)
	if _habitat != "":
		_habitat_legend()
		_view.queue_redraw()
		return
	_quest_pin()
	_travel_section()
	if _mode == "beyond":
		TreasureMaps.sweep()
		var marks := TreasureMaps.marks()
		if not marks.is_empty():
			_legend_header("X marks the spot")
			for m: Dictionary in marks:
				var region := String(BeyondWorldGen.BIOME_NAMES[int(m.region)]).trim_prefix("The ")
				_view.pins.append({"name": TreasureMaps.label(m), "xz": TreasureMaps.xz(m), "kind": "treasure", "rank": m.rank, "key": m.key})
				_legend_row(TreasureMaps.label(m), region, TreasureMaps.xz(m), "treasure")
		_legend_header("Regions")
		for r in MapCharts.beyond_regions:
			_view.pins.append({"name": String(r.name).trim_prefix("The ").to_upper(), "xz": r.xz, "kind": "region"})
			_legend_row(String(r.name), "", r.xz, "region")
		_legend_header("Gates")
		var names: Array = BeyondTravel.SPAWNS.keys()
		names.sort_custom(func(a, b): return BeyondTravel.SPAWNS[a].title < BeyondTravel.SPAWNS[b].title)
		var me := _find_player() if _in_beyond() else null
		var home := GateLocks.nearest_open(get_tree(), me.global_position) if me else null
		for k in names:
			if not GateLocks.is_open(k):
				continue   # gates you haven't unlocked stay off the map
			var sp: Dictionary = BeyondTravel.SPAWNS[k]
			var nearest: bool = home != null and home.name == k
			var sub := "nearest to you" if nearest else ""
			_view.pins.append({"name": sp.title, "xz": sp.xz, "kind": "spawn", "home": nearest, "to": k, "why": _why_not(k)})
			_legend_row(sp.title, sub, sp.xz, "spawn")
		_view.pins.append({"name": "THE WALL", "xz": Vector2(0, BeyondWorldGen.HALF - 60), "kind": "wall"})
		# Where you died and left your pack (scripts/combat/fallen_pack.gd).
		var fallen := FallenPack.map_points()
		if not fallen.is_empty():
			_legend_header("Lost belongings")
			for f in fallen:
				_view.pins.append({"name": f.label, "xz": f.xz, "kind": "fallen"})
				_legend_row(f.label, f.sub, f.xz, "fallen")
	else:
		var outpost := _find_outpost()
		var robbers := get_tree().get_nodes_in_group("robbers")
		if not robbers.is_empty():
			_legend_header("They have your things")
			for r: Node3D in robbers:
				var xz := Vector2(r.global_position.x, r.global_position.z)
				_view.pins.append({"name": Combat.display_name_of(r), "xz": xz, "kind": "robber"})
				_legend_row(Combat.display_name_of(r), "", xz, "robber")
		var places := _outpost_places(outpost)
		if not places.is_empty():
			var cave := Vector2(0, -291)
			places.push_front({"name": "The Cave", "sub": "the way beyond the Wall", "xz": cave, "sign": "cave"})
			if Homestead.owns():
				places.push_front({"name": Homestead.manor_name(), "sub": "home", "xz": Homestead.plot_info().at, "sign": "own"})
			_legend_header("Places")
			for p in places:
				_view.pins.append({"name": p.name, "xz": p.xz, "kind": "place", "sign": p.sign})
				if p.sign == "own" and Homestead.can_travel():
					_view.pins[-1].merge({"to": &"", "why": ""})
				_legend_row(p.name, p.sub, p.xz, p.sign)
		elif Homestead.owns():      # from beyond the Wall
			var own := {"name": Homestead.manor_name(), "xz": Homestead.plot_info().at, "kind": "place", "sign": "own"}
			if Homestead.can_travel():
				own.merge({"to": &"", "why": _why_not(&"")})
			_view.pins.append(own)
			_legend_header("Places")
			_legend_row(own.name, "home", own.xz, "own")
		if outpost and "shafts" in outpost:
			_legend_header("Shafts through the Wall")
			for s in outpost.shafts:
				if not GateLocks.is_open(s.spawn):
					continue   # locked shafts stay off the map: players learn where they are
				var xz := Vector2(s.mouth.x, maxf(s.mouth.z, -292.0))   # inside the cavern: pinned at the fissure on the chart
				var sub: String = "to " + s.title
				_view.pins.append({"name": s.name, "xz": xz, "kind": "shaft", "sub": sub, "to": s.spawn, "why": ""})
				_legend_row(s.name, sub, xz, "shaft")
	_secret_pins()
	_view.focus_mode = Control.FOCUS_NONE if _view.doors().is_empty() else Control.FOCUS_ALL
	_view.queue_redraw()


## Where the tracked quest leads: the compass's star, on the chart of the land you are in.
func _quest_pin() -> void:
	var scene := get_tree().current_scene
	var hud: Node = scene.get_node_or_null("EssentialsHud") if scene else null
	if hud == null or (_mode == "beyond") != _in_beyond():
		return
	for m: Dictionary in hud._markers:
		if m.kind == "quest":
			var title: String = m.label if m.label != "" else "Your quest"
			_view.pins.append({"name": title, "xz": Vector2(m.pos.x, m.pos.z), "kind": "quest"})
			_legend_header("Your quest")
			_legend_row(title, "", Vector2(m.pos.x, m.pos.z), "quest")


func _habitat_legend() -> void:
	var id := StringName(_habitat)
	_title.text = String(MobCatalog.MOBS[id].name)
	var note := Habitats.note(id)
	_subtitle.text = note if note != "" else "Hatched where it is found, cross-hatched where it is likeliest."
	for w: Array in [["Back to creatures", func() -> void: step_back()], ["Show the whole map", _leave_habitat]]:
		var b := UiTheme.button(w[0], "GhostButton")
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(w[1])
		_legend.add_child(b)
	var at := {}
	for r in MapCharts.beyond_regions:
		at[r.name] = r.xz
		_view.pins.append({"name": String(r.name).trim_prefix("The ").to_upper(), "xz": r.xz, "kind": "region"})
	var places := Habitats.places(id)
	if not places.is_empty() or Habitats.at_first_gate(id):
		_legend_header("Lives in")
	if Habitats.at_first_gate(id):
		_legend_row("Near the first gate", "", BeyondTravel.SPAWNS[GateLocks.FIRST_GATE].xz, "region")
	for p: Array in places:
		if at.has(p[0]):
			var part: float = p[1] / places[0][1]
			_legend_row(p[0], "often" if part > 0.75 else ("sometimes" if part > 0.35 else "rarely"), at[p[0]], "region")
	var dens := Habitats.dens(id)
	if dens.any(func(d: Dictionary) -> bool: return d.main):
		_legend_header("Lairs" if MobCatalog.MOBS[id].get("boss", false) else "Found at")
	for d: Dictionary in dens:
		_view.pins.append({"name": d.name, "xz": d.xz, "kind": "den", "main": d.main})
		if d.main:
			_legend_row(d.name, "", d.xz, "den")
	for k: StringName in BeyondTravel.SPAWNS:      # the ways in that are open to you, and no other
		if GateLocks.is_open(k):
			_view.pins.append({"name": BeyondTravel.SPAWNS[k].title, "xz": BeyondTravel.SPAWNS[k].xz, "kind": "spawn"})
	_view.pins.append({"name": "THE WALL", "xz": Vector2(0, BeyondWorldGen.HALF - 60), "kind": "wall"})
	var m := Habitats.mask(id)
	if m:
		_view.set_habitat(ImageTexture.create_from_image(m))


## Fast travel (GateLocks): click a gate's arch, or your manor's sign, on the chart itself (Noah, Dec 31).
## From anywhere in the Outpost to the far side of any open gate; beyond the Wall only while standing at an
## open gate, to another open gate. Never from beyond back to the Outpost, but for your own front door.
func _travel_section() -> void:
	_legend_header("Fast travel")
	var others := GateLocks.open_list().size() > 1
	if _in_beyond():
		if _gate_here() == &"":
			var me := _find_player()
			var gate := GateLocks.nearest_open(get_tree(), me.global_position) if me else null
			_legend_note("Stand at an open gate to travel to another.%s" % (" The nearest is %s." % GateLocks.title(StringName(gate.name)) if gate else ""))
			return
		if others:
			_legend_note("Choose another gate's arch on the map to step out of it.")
	elif _mode == "beyond":
		_legend_note("Choose a gate's arch on the map to step out of it.")
	else:
		_legend_note("Turn to The Beyond and choose a gate's arch on the map to step out of it.")
	if Homestead.can_travel():
		if _in_beyond() and MapCharts.outpost_texture == null:      # no chart to choose it on
			var h := UiTheme.button("Home to %s" % Homestead.manor_name(), "GhostButton")
			h.alignment = HORIZONTAL_ALIGNMENT_LEFT
			h.pressed.connect(_travel_home)
			_legend.add_child(h)
		else:
			_legend_note("Your manor's sign on the map of the Outpost takes you home.")
	if not others:
		_legend_note("No other gate is open yet. Find sealed gates beyond the Wall, beat their wardens and walk through.")


## The open gate you stand at, beyond the Wall.
func _gate_here() -> StringName:
	var scene := get_tree().current_scene
	return scene.gate_at_player() if _in_beyond() and scene.has_method("gate_at_player") else &""


## Why you can't travel to this gate right now ("" when you can; &"" is your own manor).
func _why_not(spawn: StringName) -> String:
	if not _in_beyond():
		return ""
	var at := _gate_here()
	if at == &"":
		return "Stand at an open gate to travel"
	return "You are here" if at == spawn else ""


## An arch or the manor's sign was chosen on the chart.
func _on_chosen(pin: Dictionary) -> void:
	var why := _why_not(pin.to)
	if why != "":
		_flash(why)
		return
	UiSfx.play("tab")
	if pin.to == &"":
		_travel_home()
	else:
		_travel(pin.to)


## A controller lands on the chart when there is something to choose on it.
func first_focus() -> Control:
	return _view if not _view.doors().is_empty() else _mode_buttons.get(_mode)


func _legend_note(text: String) -> void:
	var l := UiTheme.label(text, "Italic", true)
	UiTheme.letters(l, 14)
	_legend.add_child(l)
	_legend.add_child(UiTheme.spacer(6))


func _travel(spawn: StringName) -> void:
	var menu: Node = self
	while menu and not menu is GameMenu:
		menu = menu.get_parent()
	if menu:
		menu.close()
	var scene := get_tree().current_scene
	if _in_beyond():
		scene.fast_travel(spawn)
	else:
		BeyondTravel.enter(get_tree(), spawn)


## To your own front door, once the manor has its second storey: from anywhere in the Outpost, or through
## the open gate you stand at.
func _travel_home() -> void:
	var menu: Node = self
	while menu and not menu is GameMenu:
		menu = menu.get_parent()
	if menu:
		menu.close()
	var scene := get_tree().current_scene
	if _in_beyond():
		var gate: StringName = scene.gate_at_player() if scene.has_method("gate_at_player") else &""
		if gate == &"":
			return
		Homestead.going_home = true
		BeyondTravel.last_spawn = gate
		BeyondTravel.return_to_outpost(get_tree())
		return
	scene.travel_home()


## Hidden places you've found, or that a chart marked (scripts/secrets/).
func _secret_pins() -> void:
	if _mode == "beyond":
		var towns := BeyondTowns.TOWNS.keys().filter(BeyondTowns.is_found)
		var seen_sites: Array = MapSeen.known(MapView.InkChart.book())
		if not seen_sites.is_empty():
			_legend_header("Castles and landmarks")
			for e in seen_sites:
				_view.pins.append({"name": e.name, "xz": e.xz, "kind": "drawn"})
				_legend_row(e.name, "", e.xz, "")
		if not towns.is_empty():
			_legend_header("Towns")
			for id: String in towns:
				var t: Dictionary = BeyondTowns.TOWNS[id]
				var at := BeyondTowns.frame(id).origin
				_view.pins.append({"name": t.name, "xz": Vector2(at.x, at.z), "kind": "town"})
				_legend_row(t.name, "", Vector2(at.x, at.z), "town")
		var places: Array = BeyondPlaceKeeper.known()
		if not places.is_empty():
			_legend_header("Places")
			for e in places:
				_view.pins.append({"name": e.name, "xz": e.xz, "kind": "place"})
				_legend_row(e.name, "", e.xz, "place")
		var seen := Wonders.known()
		if not seen.is_empty():
			_legend_header("Wonders")
			for e in seen:
				_view.pins.append({"name": e.name, "xz": e.xz, "kind": "place"})
				_legend_row(e.name, "", e.xz, "place")
	var secrets := get_node_or_null("/root/Secrets")
	if secrets == null:
		return
	var list: Array = secrets.known_places("beyond" if _mode == "beyond" else "outpost")
	if list.is_empty():
		return
	_legend_header("Hidden places")
	for e in list:
		_view.pins.append({"name": e.name, "xz": e.xz, "kind": "place"})
		_legend_row(e.name, "found" if e.found else "rumoured", e.xz, "place")

func _legend_header(text: String) -> void:
	_legend.add_child(UiTheme.spacer(8))
	var l := UiTheme.label(text.to_upper(), "Subheading")
	l.add_theme_color_override("font_color", UiTheme.C.dim)
	_legend.add_child(l)


func _legend_row(title: String, sub: String, xz: Vector2, kind: String) -> void:
	var b := Button.new()
	b.theme_type_variation = "ListButton"
	# Sign texts carry a line break ("The Ledge\ntavern"): one line here,
	# the second part as the dim kind.
	var shown := title.strip_edges()
	if "\n" in shown:
		var parts := shown.split("\n", false)
		shown = parts[0].strip_edges()
		if sub == "" and parts.size() > 1:
			sub = " ".join(parts.slice(1)).strip_edges().to_lower()
	b.text = shown if sub == "" else "%s   ·   %s" % [shown, sub]
	b.tooltip_text = title.replace("\n", " ")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	UiTheme.letters(b, 15)
	b.add_theme_stylebox_override("normal", UiTheme.box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 3, Vector4(8, 3, 8, 3)))
	b.add_theme_stylebox_override("hover", UiTheme.box(Color(1, 1, 1, 0.04), Color(0, 0, 0, 0), 0, 3, Vector4(8, 3, 8, 3)))
	b.add_theme_stylebox_override("pressed", UiTheme.box(Color(1, 1, 1, 0.08), Color(0, 0, 0, 0), 0, 3, Vector4(8, 3, 8, 3)))
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var plain := MarkSigns.has(kind)
	if plain or Signs.has(kind):
		for state: String in ["normal", "hover", "pressed", "focus"]:
			var box: StyleBox = b.get_theme_stylebox(state).duplicate()
			box.content_margin_left = 34.0
			b.add_theme_stylebox_override(state, box)
		b.draw.connect(func() -> void:
			if plain:
				MarkSigns.draw(b, kind, Vector2(17, b.size.y * 0.5), 7.5)
			else:
				Signs.draw(b, kind, Vector2(17, b.size.y * 0.5), 9.5))
	b.focus_entered.connect(func(): _view.highlight = title; _view.queue_redraw())   # pad / keys
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.clip_text = true
	b.pressed.connect(func(): _view.focus_on(xz, title))
	b.mouse_entered.connect(func(): _view.highlight = title; _view.queue_redraw())
	b.mouse_exited.connect(func(): _view.highlight = ""; _view.queue_redraw())
	_legend.add_child(b)


func _find_outpost() -> Node:
	var s := get_tree().current_scene
	return s.find_child("Outpost", true, false) if s else null


## Named buildings, read from the outpost's own carved signs (Carving.place), so the map
## follows whatever the outpost builder makes.
## How far south of its middle a house's drawing reaches, in metres.
static func _foot(h: Dictionary) -> float:
	if h.round:
		return h.half.x * 0.8
	return (absf(h.half.x * sin(h.yaw)) + absf(h.half.y * cos(h.yaw))) * 0.8


func _outpost_places(outpost: Node) -> Array:
	var out: Array = []
	if outpost == null:
		return out
	var seen := {}
	var shaft_names := {}
	if "shafts" in outpost:
		for s in outpost.shafts:
			shaft_names[s.name] = true
	for l in get_tree().get_nodes_in_group(Carving.GROUP):
		var t := String(l.get_meta("place")).strip_edges()
		if t == "" or shaft_names.has(t) or not outpost.is_ancestor_of(l):
			continue
		var r := OUTPOST_RECT_CHECK
		var p: Vector3 = l.get_meta("anchor") if not l.get_parent() is Node3D or (l.get_parent() as Node3D).global_position.length() < 0.01 else (l as Node3D).global_position
		if not r.has_point(Vector2(p.x, p.z)):
			continue
		# The name is the first line; what the trade is follows on the next ones.
		# ("Chapel of the / Long Way Home" is all name.)
		var lines := t.split("\n", false)
		var name := lines[0].strip_edges()
		var sub := ""
		for i in range(1, lines.size()):
			var line := lines[i].strip_edges()
			if sub == "" and line.left(1) != line.left(1).to_lower():
				name += " " + line
			else:
				sub += (" " if sub else "") + line
		# A sign has two faces, but there are two bunkhouses.
		var xz := Vector2(p.x, p.z)
		if seen.get(name, []).any(func(q: Vector2) -> bool: return q.distance_to(xz) < 5.0):
			continue
		seen[name] = seen.get(name, []) + [xz]
		# A house is marked on its roof, not where its sign hangs.
		var sign := ""
		var near := 25.0
		for h: Dictionary in MapCharts.outpost_houses:
			if h.title != "" and name.begins_with(String(h.title).get_slice("\n", 0).strip_edges()) and Vector2(p.x, p.z).distance_to(h.at) < near:
				near = Vector2(p.x, p.z).distance_to(h.at)
				sign = h.kind
				xz = h.at + Vector2(0, 2.0 + _foot(h))      # below it: the house itself is drawn there
		for k: String in Signs.OPEN_AIR:
			if sign == "" and name.begins_with(k):
				sign = Signs.OPEN_AIR[k]
				xz.y += {"duel": 23.0, "shrine": 9.0}.get(sign, 0.0)
		out.append({"name": name, "sub": TRADES.get(name, sub), "xz": xz, "sign": sign})
	for n: String in ReachPlaces.NAMES:
		out.append({"name": ReachPlaces.NAMES[n][0], "sub": ReachPlaces.NAMES[n][1], "xz": ReachPlaces.at(n), "sign": ReachPlaces.NAMES[n][2]})
	out.sort_custom(func(a, b): return Signs.rank(a.sign) < Signs.rank(b.sign) if a.sign != b.sign else a.xz.y > b.xz.y)
	return out

## What people look for, where the sign says it in fancier words.
const Signs := preload("res://scripts/ui/menus/map_signs.gd")
const MarkSigns := preload("res://scripts/ui/mark_signs.gd")      # the compass's own signs
const SIGN_INK := Color(0.2, 0.11, 0.09)
const SIGN_PAPER := Color(0.96, 0.90, 0.74)
const TRADES := {"Emberforge": "blacksmith", "Wallstone Armory": "armour & shields", "Cartographer": "maps", "The Loot Exchange": "sells & buys loot",
	"Inkwell & Quill": "books & letters", "Vell the Runesmith": "staffs, rings & amulets", "Needle & Hem": "clothes, harnesses & backpacks", "Grey Goose": "bows & arrows", "The Stash House": "storage", "Shaft Wardens": "advice on shafts"}
const OUTPOST_RECT_CHECK := Rect2(-280, -295, 560, 340)


func _find_player() -> Node3D:
	var s := get_tree().current_scene
	if s == null:
		return null
	var ctl := s.find_child("PlayerController", true, false)
	return ctl.get_parent() as Node3D if ctl else null


## The chart itself: a paper sheet that can be zoomed and dragged, with pins
## and the player's arrow drawn on top.
class MapView extends Control:
	signal chosen(pin: Dictionary)     # a pin with "to" (a gate's spawn, or &"" for your manor) was clicked
	const REACH := 20.0                # px round an arch that count as on it
	var aim: Dictionary = {}           # the one pointed at, by mouse or controller
	var _moved := 0.0                  # px dragged since the button went down
	var texture: Texture2D
	var world_rect := Rect2()
	var _main_rect := Rect2()
	var pins: Array = []
	var player: Node3D
	var highlight := ""
	var _zoom := 1.0
	var _min_zoom := 1.0
	var _center := Vector2.ZERO        # world xz at the middle of the view
	var _drag := false
	var _unplaced := false             # the chart came before the page had a size
	const InkChart := preload("res://scripts/ui/menus/ink_chart.gd")
	var _paper := InkChart.new()       # the drawing itself, made anew for whatever part is looked at
	var _deep := 8.0                   # how much closer than it is opened one can go
	var _wash: TextureRect             # a creature's country, over the paper and under the pins
	var _overlay: Control
	var _tw: Tween
	var unfinished := ""               # key of the X being drawn; hidden until its strokes go down
	var drawn := 0.0                   # how much of it is on the paper, 0..1

	## Glides to a new X, then puts it down in two strokes.
	func draw_mark(m: Dictionary) -> void:
		unfinished = m.key
		drawn = 0.0
		focus_on(TreasureMaps.xz(m), "")
		var tw := create_tween()
		tw.tween_interval(0.55)
		for i in 2:
			tw.tween_callback(UiSfx.play.bind("tab", 0.8 + i * 0.12))
			tw.tween_method(func(v: float) -> void: drawn = v; _overlay.queue_redraw(), i * 0.5, i * 0.5 + 0.5, 0.22)
			tw.tween_interval(0.08)
		tw.tween_callback(func() -> void: unfinished = ""; _overlay.queue_redraw())

	func _init() -> void:
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_STOP
		size_flags_vertical = Control.SIZE_EXPAND_FILL
		add_child(_paper)
		_wash = TextureRect.new()
		_wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_wash.stretch_mode = TextureRect.STRETCH_SCALE
		_wash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_wash.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_wash.material = ShaderMaterial.new()
		(_wash.material as ShaderMaterial).shader = load("res://scenes/ui/menus/map_habitat.gdshader")
		_wash.visible = false
		add_child(_wash)
		_overlay = Overlay.new()
		_overlay.view = self
		_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
		add_child(_overlay)
		resized.connect(_apply)

	func set_habitat(t: Texture2D) -> void:
		_wash.texture = t
		_wash.visible = t != null

	## The whole sheet at once.
	func show_all() -> void:
		if _tw:
			_tw.kill()
		_unplaced = false
		_zoom = 0.0
		_center = world_rect.get_center()
		_apply()

	## Lays out the land beyond, or the town with the land on both its sides.
	func set_chart(t: Texture2D, town: bool) -> void:
		texture = t
		_close = 1.0 if town else 2.2
		_deep = 8.0 if town else 16.0
		_main_rect = MapCharts.OUTPOST_RECT if town else MapCharts.world_rect()
		world_rect = _main_rect
		if town:
			for r: Rect2 in MapCharts.SIDE_RECTS if not MapCharts.side_sheets.is_empty() else []:
				world_rect = world_rect.merge(r)
			if not MapCharts.side_sheets.is_empty():      # far wider than it is deep: opened as close as the town alone would be
				_close = world_rect.size.x / _main_rect.size.x
			_paper.show_outpost()
		else:
			_paper.show_beyond()
		reset_view()

	func reset_view() -> void:
		if texture == null:
			return
		_unplaced = size.x <= 0 or size.y <= 0
		if _unplaced:
			return
		_min_zoom = minf(size.x / world_rect.size.x, size.y / world_rect.size.y)
		_zoom = _min_zoom * tall()
		_center = world_rect.get_center()
		if tall() > 1.0:      # a wide land: open on you when you are in it
			if player and is_instance_valid(player):
				_center = Vector2(player.global_position.x, player.global_position.z)
			else:      # looked at from the other side of the Wall: the town, or the twenty gates
				_center = Vector2.ZERO if _paper.which == "beyond" else _main_rect.get_center()
		_apply()

	var _close := 1.0

	## What can be chosen on the chart as it is now.
	func doors() -> Array:
		return pins.filter(func(p: Dictionary) -> bool: return p.has("to") and (p.kind != "shaft" or shows_shafts() or p.name == highlight))

	## The shafts all lie behind the one cave: only from close by.
	func shows_shafts() -> bool:
		return _zoom >= _min_zoom * tall() * 3.0

	func aimed(p: Dictionary) -> bool:
		return not aim.is_empty() and p.has("to") and p.name == aim.name and p.kind == aim.kind

	func door_at(at: Vector2) -> Dictionary:
		var best := {}
		var best_d := REACH
		for p: Dictionary in doors():
			var d := to_screen(p.xz).distance_to(at)
			if d < best_d:
				best_d = d
				best = p
		return best

	func _aim_at(p: Dictionary) -> void:
		if not aimed(p) or p.is_empty():
			aim = p
			_overlay.queue_redraw()

	## Controller and arrow keys: the next arch that way. False when there is none.
	func _step(way: Vector2) -> bool:
		var best := {}
		var best_d := INF
		var from := to_screen(aim.xz) if not aim.is_empty() else size * 0.5
		for p: Dictionary in doors():
			var off := to_screen(p.xz) - from
			var along := off.dot(way)
			if along < 1.0 or aimed(p):
				continue
			var d := along + absf(off.dot(way.orthogonal())) * 2.0
			if d < best_d:
				best_d = d
				best = p
		if best.is_empty():
			return false
		_choose_by_pad(best)
		return true

	func _choose_by_pad(p: Dictionary) -> void:
		_aim_at(p)
		if not Rect2(Vector2.ZERO, size).grow(-40.0).has_point(to_screen(p.xz)):
			_center = p.xz
			_apply()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_FOCUS_ENTER and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			# the nearest to you that leads somewhere, or to the middle of the chart
			var from := to_world(size * 0.5)
			if player and is_instance_valid(player):
				from = Vector2(player.global_position.x, player.global_position.z)
			var list := doors()
			list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
				return a.xz.distance_to(from) < b.xz.distance_to(from) if (a.why == "") == (b.why == "") else a.why == "")
			if not list.is_empty():
				_choose_by_pad(list[0])
		elif what in [NOTIFICATION_FOCUS_EXIT, NOTIFICATION_MOUSE_EXIT] and _overlay:
			_aim_at({})

	## How much closer than the whole sheet a chart is opened (1: the whole of it).
	func tall() -> float:
		return _close

	## Pixels per world metre is _zoom.
	func to_screen(xz: Vector2) -> Vector2:
		return size * 0.5 + (xz - _center) * _zoom

	func to_world(p: Vector2) -> Vector2:
		return _center + (p - size * 0.5) / _zoom

	func _apply() -> void:
		if texture == null:
			_paper.visible = false
			_overlay.queue_redraw()
			return
		if _unplaced and size.x > 0 and size.y > 0:
			reset_view()
			return
		if _min_zoom <= 0.0 or size.x > 0 and absf(_min_zoom - minf(size.x / world_rect.size.x, size.y / world_rect.size.y)) > 0.0001:
			var old_min := _min_zoom
			_min_zoom = minf(size.x / world_rect.size.x, size.y / world_rect.size.y)
			if _zoom <= old_min + 0.0001:
				_zoom = _min_zoom
		_zoom = clampf(_zoom, _min_zoom, _min_zoom * _deep * tall())
		# Keep the chart on screen.
		var half_view := size * 0.5 / _zoom
		var lo := world_rect.position + half_view
		var hi := world_rect.end - half_view
		_center.x = world_rect.get_center().x if lo.x > hi.x else clampf(_center.x, lo.x, hi.x)
		_center.y = world_rect.get_center().y if lo.y > hi.y else clampf(_center.y, lo.y, hi.y)
		_paper.visible = true
		_paper.look(_center, _zoom)
		_wash.position = to_screen(world_rect.position)
		_wash.size = world_rect.size * _zoom
		_overlay.queue_redraw()

	func focus_on(xz: Vector2, name: String) -> void:
		highlight = name
		if _tw:
			_tw.kill()
		_tw = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_tw.tween_method(func(v): _center = v; _apply(), _center, xz, 0.35)
		_tw.tween_method(func(v): _zoom = v; _apply(), _zoom, maxf(_zoom, _min_zoom * 2.5 * tall()), 0.35)

	func center_on_player() -> void:
		if player and is_instance_valid(player):
			focus_on(Vector2(player.global_position.x, player.global_position.z), "")

	func _gui_input(event: InputEvent) -> void:
		if texture == null:
			return
		if has_focus() and not event is InputEventMouse:
			for w: Array in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
				if event.is_action_pressed(w[0], true):
					if _step(w[1]) or w[0] != "ui_right":      # past the last one on the right: over to the list
						accept_event()
					return
			if event.is_action_pressed("ui_accept") and not aim.is_empty():
				accept_event()
				chosen.emit(aim)
			return
		if event is InputEventMouseButton:
			if event.button_index == MOUSE_BUTTON_LEFT:
				_drag = event.pressed
				if event.pressed:
					_moved = 0.0
				elif _moved < 6.0:      # a click, not a drag
					var p := door_at(event.position)
					if not p.is_empty():
						accept_event()
						chosen.emit(p)
						return
				mouse_default_cursor_shape = Control.CURSOR_DRAG if _drag else Control.CURSOR_ARROW
			elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				var before := to_world(event.position)
				_zoom *= 1.18 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.18
				_zoom = clampf(_zoom, _min_zoom, _min_zoom * _deep * tall())
				_center += before - to_world(event.position)
				_apply()
				accept_event()
		elif event is InputEventMouseMotion and _drag:
			_moved += event.relative.length()
			_center -= event.relative / _zoom
			_apply()
		elif event is InputEventMouseMotion:
			_aim_at(door_at(event.position))
			mouse_default_cursor_shape = Control.CURSOR_ARROW if aim.is_empty() else Control.CURSOR_POINTING_HAND

	func _process(_d: float) -> void:
		if player and is_visible_in_tree():
			_overlay.queue_redraw()


class Overlay extends Control:
	var view
	var _taken: Array[Rect2] = []
	var _dots: Array = []
	var _wide: FontVariation
	var named: Array[String] = []      # what the last drawing wrote (for tests)

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if view == null or view.texture == null:
			return
		var C := UiTheme.C
		var hf := UiTheme.font("heading_bold")
		var bf := UiTheme.font("body_bold")
		if _wide == null:      # the lands' names stand wide, as on any chart
			_wide = FontVariation.new()
			_wide.base_font = hf
			_wide.spacing_glyph = 4
		var rf := _wide
		var z: float = view._zoom / (view._min_zoom * view.tall())
		_taken.clear()
		named.clear()
		# Highlighted pin first so its label always wins.
		var top := func(p: Dictionary) -> bool: return p.name == view.highlight or view.aimed(p)
		var ordered: Array = view.pins.filter(top)
		ordered.append_array(view.pins.filter(func(p): return not top.call(p) and p.kind in ["quest", "fallen", "robber", "treasure", "den"]))
		ordered.append_array(view.pins.filter(func(p): return not top.call(p) and p.kind in ["town", "spawn", "shaft", "place", "drawn"]))
		ordered.append_array(view.pins.filter(func(p): return not top.call(p) and not p.kind in ["quest", "fallen", "robber", "treasure", "den", "town", "spawn", "shaft", "place"]))
		# what a place is for: signs first, and no name may cover one
		var signs: Array = view.pins.filter(func(p): return p.get("sign", "") != "")
		var big := clampf(7.6 * sqrt(z), 7.6, 17.0) * clampf(size.y / 620.0, 0.85, 1.3)
		_dots = view.pins.filter(func(p): return p.kind == "place" and p.get("sign", "") == "").map(func(p): return view.to_screen(p.xz))
		var stood: Array[Vector2] = []
		var hidden := {}
		for p in signs:      # (the first are what people look for most)
			var s: Vector2 = view.to_screen(p.xz)
			if not top.call(p) and stood.any(func(o: Vector2) -> bool: return o.distance_to(s) < big * 1.7):
				hidden[p] = true
				continue
			stood.append(s)
			_taken.append(Rect2(s - Vector2.ONE * big * 0.75, Vector2.ONE * big * 1.5))
		if view._paper.which == "beyond" and view.tall() > 1.0:      # nor under the two banners
			if view.to_screen(view.world_rect.position).y < -40.0:
				_taken.append(Rect2(size.x * 0.5 - 175.0, 6.0, 350.0, 36.0))
			if view.to_screen(view.world_rect.end).y > size.y + 40.0:
				_taken.append(Rect2(size.x * 0.5 - 175.0, size.y - 42.0, 350.0, 36.0))
		for p in ordered:      # no name over an arch either
			if p.kind == "spawn":
				_taken.append(Rect2(view.to_screen(p.xz) - Vector2.ONE * 8.0, Vector2.ONE * 16.0))
		for p in ordered:
			var s: Vector2 = view.to_screen(p.xz)
			if p.kind == "drawn" and z < 1.6 and not (p.name == view.highlight):
				continue      # from far off the land's own names come first
			if p.kind == "wall" and s.y < size.y + 14:
				s.y = minf(s.y, size.y - 16)
			if p.kind in ["region", "wall"] and (s.y < 14 or s.y > size.y - 14):
				continue      # a whole name or none, never one cut through
			var room := 60.0 if p.kind == "region" else 6.0      # names keep to the sheet: one whose place is off it would stand for nothing
			if s.x < -room or s.y < -20 or s.x > size.x + room or s.y > size.y + 20:
				continue
			var hl: bool = p.name == view.highlight or String(p.name).to_upper() == view.highlight.to_upper().trim_prefix("THE ") or view.aimed(p)
			match p.kind:
				"region" when z < 0.8 and not hl and (p.name.contains("LAKE") or p.name.ends_with("CAPE") or p.name.ends_with("HEADLANDS")):
					continue      # the whole land in view: the great lands' names only
				"region":
					var fs := int(clampf(12.0 * sqrt(z), 12, 22))
					if view._wash.visible:      # the sheet is darkened: light ink
						_text_centered(hf, s, p.name, fs, Color(0.97, 0.93, 0.82) if not hl else C.gold_bright, Color(0.1, 0.06, 0.06, 0.75))
					else:
						_text_centered(rf, s, p.name, fs, Color(0.20, 0.12, 0.09) if not hl else C.crimson, Color(0.92, 0.85, 0.70, 0.85))
				"wall":
					var fs := int(clampf(14.0 * sqrt(z), 14, 26))
					_text_centered(hf, s, p.name, fs, SIGN_INK, Color(0.92, 0.85, 0.7, 0.95))
				"spawn", "shaft":
					if p.kind == "shaft" and not hl and not view.shows_shafts():
						continue      # all of them lie behind the one cave
					var near: bool = p.get("home", false)      # the nearest to you is ringed
					if view.aimed(p):      # stands up on a round plate of its own
						_plate(s, 20.0)
					MarkSigns.draw(self, "gate", s, 12.5 if view.aimed(p) else ((9.5 if hl or p.get("why", "-") == "" else 7.5) * (1.0 if hl or z > 0.8 else 0.72)), SIGN_INK, SIGN_PAPER, near and not view.aimed(p))
					if hl or z > 1.8 or (p.kind == "spawn" and z > 0.8):      # (the whole land in view: only where they are)
						var wide := bf.get_string_size(p.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x * 0.5 + 15.0
						for o: Vector2 in [Vector2(0, -30.0 if view.aimed(p) else (-23.0 if near else -19.0)), Vector2(0, 21), Vector2(-wide, 0), Vector2(wide, 0)]:      # over it, or where no other name stands
							if _text_centered(bf, s + o, p.name, 13 if not hl else 15, Color(0.16, 0.1, 0.08), Color(0.94, 0.88, 0.74, 0.85)):
								break
				"robber":
					var beat := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
					draw_circle(s, 10.0 + 8.0 * beat, Color(C.crimson, 0.28 * (1.0 - beat)))
					MarkSigns.draw(self, "robber", s, 8.5, C.crimson, SIGN_PAPER)
					_text_centered(bf, s + Vector2(0, -17), p.name, 14 if not hl else 16, C.crimson.darkened(0.25), Color(0.94, 0.88, 0.74, 0.9))
				"quest":
					_text_centered(bf, s + Vector2(0, -23), p.name, 15 if not hl else 17, Color(0.16, 0.1, 0.08), Color(0.94, 0.88, 0.74, 0.9))
				"den":
					MarkSigns.draw(self, "den", s, (9.0 if p.main else 6.0) + (2.0 if hl else 0.0), SIGN_INK, SIGN_PAPER)
					if hl or p.main or z > 1.4:
						_text_centered(bf, s + Vector2(0, -15), p.name, 14 if not hl else 16, Color(0.16, 0.1, 0.08), Color(0.94, 0.88, 0.74, 0.9))
				"fallen":
					# Pulsing soul-blue ring around a dark pack mark: easy to spot.
					var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.004)
					var soul := FallenPack.SOUL
					draw_circle(s, 10.0 + 8.0 * pulse, Color(soul, 0.28 * (1.0 - pulse)))
					MarkSigns.draw(self, "fallen", s, 9.0, Color(0.1, 0.14, 0.2), SIGN_PAPER)
					_text_centered(bf, s + Vector2(0, -17), p.name, 14 if not hl else 16, Color(0.08, 0.16, 0.26), Color(0.94, 0.88, 0.74, 0.9))
				"town", "place", "drawn" when view._paper.box_of(p.name).size.x * view._zoom > (0.0 if p.kind == "drawn" else 54.0):
					# the place itself is drawn there: only its name, at its foot
					var foot: Rect2 = view._paper.box_of(p.name)
					var at := Vector2(s.x, view.to_screen(foot.end).y + 9.0)
					_text_centered(hf if p.kind != "place" else bf, at, p.name, (14 if p.kind != "place" else 13) + (2 if hl else 0), Color(0.16, 0.1, 0.08), Color(0.94, 0.88, 0.74, 0.9))
				"town":
					MarkSigns.draw(self, "town", s, 11.0 if hl else 9.5, SIGN_INK, SIGN_PAPER)      # the name always shown
					_text_centered(hf, s + Vector2(0, -17), p.name, 15 if not hl else 17, Color(0.16, 0.1, 0.08), Color(0.94, 0.88, 0.74, 0.9))
				"treasure":
					if p.key != view.unfinished:
						_text_centered(bf, s + Vector2(0, -15 - p.rank * 2.5), p.name, 14 if not hl else 16, TreasureMaps.INK.darkened(0.25), Color(0.94, 0.88, 0.74, 0.9))
				"place" when p.get("sign", "") != "":
					if hidden.has(p):
						continue
					if hl:
						big *= 1.25
					if view.aimed(p):
						_plate(s, big + 5.0)
					Signs.draw(self, p.sign, s, big, hl)
					_name_by(bf, s, big, p.name, int(clampf(13.0 * sqrt(sqrt(z)), 13, 17)) + (2 if hl else 0), hl or Signs.rank(p.sign) < 4)
					if hl:
						big /= 1.25
				"place" when not hl and z < 1.3:
					continue      # a stall or a bench says nothing from so far
				"place":
					draw_circle(s, 3.5 if not hl else 5.0, Color(0.2, 0.12, 0.1))
					draw_circle(s, 2.0, Color(0.94, 0.86, 0.66))
					if hl or z > 1.4:
						_text_centered(bf, s + Vector2(0, -11), p.name, 13 if not hl else 15, Color(0.16, 0.1, 0.08), Color(0.94, 0.88, 0.74, 0.85))
		for p in ordered:       # over every name and pin
			if p.kind == "treasure":
				TreasureMaps.draw_x(self, view.to_screen(p.xz), 6.0 + p.rank * 2.0 + (2.0 if p.name == view.highlight else 0.0),
						TreasureMaps.INK, Color(0.95, 0.88, 0.7, 0.9), 1.0 if p.key != view.unfinished else view.drawn)
		for p in ordered:
			if p.kind == "quest":      # the star, over everything
				var at: Vector2 = view.to_screen(p.xz)
				MarkSigns.draw(self, "quest", at, 13.0 if p.name == view.highlight else 11.0)
		_more_land(hf)
		_say_travel(bf)
		var pl: Node3D = view.player
		if pl and is_instance_valid(pl):
			var pp := Vector2(pl.global_position.x, pl.global_position.z)
			if view.world_rect.has_point(pp):
				var s: Vector2 = view.to_screen(pp)
				var fwd := -pl.global_transform.basis.z
				var ctl := pl.get_node_or_null("PlayerController")
				if ctl and "_yaw" in ctl:
					fwd = Vector3(0, 0, -1).rotated(Vector3.UP, ctl._yaw)
				var d := Vector2(fwd.x, fwd.z).normalized()
				var n := Vector2(-d.y, d.x)
				var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.005)
				draw_circle(s, 12 + 5 * pulse, Color(C.gold_bright, 0.18 * (1.0 - pulse)))
				var tri := PackedVector2Array([s + d * 11, s - d * 7 + n * 7, s - d * 3, s - d * 7 - n * 7])
				draw_colored_polygon(tri, C.gold_bright)
				tri.append(tri[0])
				draw_polyline(tri, C.ink, 1.5, true)

	## The plate under the sign that is pointed at.
	func _plate(at: Vector2, r: float) -> void:
		draw_circle(at, r, Color(0.96, 0.9, 0.74), true, -1.0, true)
		draw_circle(at, r, UiTheme.C.crimson, false, 2.5, true)

	## Under it: where a click takes you, or why it doesn't.
	func _say_travel(f: Font) -> void:
		if view.aim.is_empty() or not view.pins.any(view.aimed):
			return
		var t: String = view.aim.why if view.aim.why != "" else "Travel to %s" % (view.aim.name if view.aim.kind != "shaft" else String(view.aim.sub).trim_prefix("to "))
		var fs := maxi(15, UiTheme.least(self))
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 20.0
		var at: Vector2 = view.to_screen(view.aim.xz)
		var h := fs + 11.0
		var y := at.y + 26.0 if at.y + 30.0 + h < size.y else at.y - 48.0 - h
		var box := Rect2(clampf(at.x - w * 0.5, 4.0, maxf(size.x - w - 4.0, 4.0)), y, w, h)
		draw_style_box(UiTheme.box(Color(0.12, 0.07, 0.08, 0.94), UiTheme.C.gold_line, 1, 3, Vector4.ZERO), box)
		draw_string(f, box.position + Vector2(10.0, h * 0.5 + fs * 0.35), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.97, 0.92, 0.8))
		named.append(t)

	## A long sheet that runs on past the edge says so, and which way.
	func _more_land(f: Font) -> void:
		if view.tall() <= 1.0 or view._paper.which != "beyond":
			return
		var paper := Rect2(view.to_screen(view.world_rect.position), view.world_rect.size * view._zoom).intersection(Rect2(Vector2.ZERO, size))
		var x := paper.get_center().x
		var ahead: float = -view.to_screen(view.world_rect.position).y
		var behind: float = view.to_screen(view.world_rect.end).y - size.y
		if ahead > 40.0:
			var beyond_peaks: bool = view.to_world(Vector2.ZERO).y > BeyondWorldGen.HALF * -1.2
			_signpost(f, Vector2(x, 24), "NORTH OF THE MOUNTAINS" if beyond_peaks else "FURTHER NORTH", -1.0)
		if behind > 40.0:
			_signpost(f, Vector2(x, size.y - 24), "TOWARDS THE WALL", 1.0)

	func _signpost(f: Font, at: Vector2, t: String, way: float) -> void:
		var fs := maxi(14, UiTheme.least(self))
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_style_box(UiTheme.box(Color(0.94, 0.88, 0.74, 0.88), UiTheme.C.gold_line, 1, 3, Vector4.ZERO), Rect2(at.x - w * 0.5 - 30, at.y - 14, w + 60, 28))
		draw_string(f, at + Vector2(-w * 0.5, 5), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.24, 0.16, 0.12))
		for sd: float in [-1.0, 1.0]:
			var c := at + Vector2(sd * (w * 0.5 + 15), 0)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-5, -way * 3), c + Vector2(0, way * 5), c + Vector2(5, -way * 3)]), UiTheme.C.crimson)

	## A place's name beside its sign: under it, over it, right or left, wherever there is room.
	func _name_by(f: Font, s: Vector2, r: float, t: String, fs: int, must := false) -> void:
		fs = maxi(fs, UiTheme.least(self))
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var up := -r - fs * 0.55
		var down := r + fs * 0.75
		var beside := r + 5 + w * 0.5
		var spots := [Vector2(0, down), Vector2(0, up), Vector2(beside, 0), Vector2(-beside, 0)]
		for y: float in [up, down]:
			for x: float in [-0.25, 0.25, -0.45, 0.45, -0.6, 0.6]:
				spots.append(Vector2(w * x, y))
		for clear: bool in [true, false]:      # off the market's little dots too, if it can be
			for off: Vector2 in spots:
				var at := s + off
				if clear and _dots.any(func(d: Vector2) -> bool: return absf(d.x - at.x) < w * 0.5 + 5.0 and absf(d.y - at.y) < fs * 0.6 + 3.0):
					continue
				if _text_centered(f, at, t, fs, Color(0.16, 0.1, 0.08), Color(0.95, 0.90, 0.76, 0.92)):
					return
		if not must:
			return
		for far: float in [1.6, 2.6, 3.8, 5.0]:      # no room beside it: further off, with a line to it
			for turn: float in [-1.0, 1.0, -2.2, 2.2, -0.4, 0.4, 0.0, PI]:
				var way := Vector2.UP.rotated(turn)
				var at := s + way * (r + fs * far) + Vector2(signf(way.x) * w * 0.4 if absf(way.x) > 0.3 else 0.0, 0)
				if _text_centered(f, at, t, fs, Color(0.16, 0.1, 0.08), Color(0.95, 0.90, 0.76, 0.92)):
					draw_line(s + way * r, s + way * (r + fs * (far - 0.75)), Color(0.16, 0.1, 0.08, 0.9), 1.6, true)
					return

	func _text_centered(f: Font, at: Vector2, t: String, fs: int, col: Color, halo: Color) -> bool:
		fs = maxi(fs, UiTheme.least(self))
		var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# Names stay on the paper.
		var left: float = maxf(view.to_screen(view.world_rect.position).x, 0.0) + 8.0
		var right: float = minf(view.to_screen(view.world_rect.end).x, size.x) - 8.0
		if right - left > w:
			at.x = clampf(at.x, left + w * 0.5, right - w * 0.5)
		var p := at + Vector2(-w * 0.5, fs * 0.35)
		# Skip labels that would sit on top of one already drawn.
		var r := Rect2(p.x - 3, p.y - fs * 0.9, w + 6, fs * 1.15)
		for o in _taken:
			if o.intersects(r):
				return false
		_taken.append(r)
		named.append(t)
		if view._paper.visible and not view._wash.visible:      # the ink round a name is scraped thin, or nobody could read it
			draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.95), Color(halo, 0.28))
			draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, int(fs * 0.5), Color(halo, 0.55))
		draw_string_outline(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, halo)
		draw_string(f, p, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		return true
