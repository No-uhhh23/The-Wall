extends CanvasLayer
## The hidden test menu (F3), to try the whole game quickly: money, levels, gear, any place, any quest step.
##
## On the title screen F3 starts or continues the test journey, a character in a place of its own on disk
## (SaveGame.TEST_SLOT, user://test_journey.cfg) that no list of saves shows. Only while that one is played does F3 open
## the menu itself; with any other character it says so and does nothing. What the buttons do is in test_journey.gd
## and test_travel.gd, which check the same thing again.
##
## Made by Essentials, which lives as long as the game. The world stands still while the menu is open.

const Journeys := preload("res://scripts/testing/test_journey.gd")
const Travel := preload("res://scripts/testing/test_travel.gd")
const KEY := KEY_F3
const PAGES := [["me", "Character"], ["items", "Items"], ["story", "Story"], ["side", "Side quests"], ["places", "Places"], ["world", "World"]]
const KINDS := [["weapon", "Weapons"], ["armor", "Armour"], ["consumable", "Food and potions"], ["loot", "Loot"], ["", "Everything"]]
const LEVELS := [1, 5, 10, 15, 20, 25, 30, 35, 40]
const HOURS := [["Dawn", 6.0], ["Noon", 12.0], ["Dusk", 19.0], ["Midnight", 0.0]]
const WEATHER := [["Clear", ""], ["Rain", "rain"], ["Blizzard", "blizzard"], ["Sandstorm", "sandstorm"], ["Ashfall", "ashfall"], ["Glassfall", "glassfall"]]
const MOST_ROWS := 60
const SWIFT := 5.0

var is_open := false             # for the other menus ("modal_ui")
var travel := Travel.new()
var _root: Control
var _card: PanelContainer
var _page := "me"
var _kind := "weapon"
var _search := ""
var _open_row: StringName = &""      # the quest whose steps are shown
var _class := "shadow"
var _sex := "male"
var _sure := false               # asked once whether the old test journey may go
var _controller: Node
var _was_mode := Node.PROCESS_MODE_INHERIT
var _mouse := Input.MOUSE_MODE_VISIBLE
var _focus: Control
var _runner: WeakRef             # who runs fast, and how fast they used to
var _paces := Vector2.ZERO
var _guarded: WeakRef            # whose health can't be hurt
var _t := 0.0


func _init() -> void:
	name = "TestMenu"
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	add_to_group("modal_ui")
	travel.name = "Travel"
	travel.add_to_group("modal_ui")
	add_child(travel)


func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k and k.pressed and not k.echo and k.physical_keycode == KEY:
		get_viewport().set_input_as_handled()
		if is_open:
			close()
		else:
			open()
	elif is_open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("menu_back")):
		get_viewport().set_input_as_handled()
		close()


func _unhandled_input(_event: InputEvent) -> void:
	if is_open:
		get_viewport().set_input_as_handled()      # no key reaches the world or the title behind it


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	_keep_gifts()


## "Nothing hurts you" and "run fast" hold from scene to scene, and end with the test journey.
func _keep_gifts() -> void:
	var player := _player() if SaveGame.in_test() else null
	if not SaveGame.in_test():
		Journeys.unhurt = false
		Journeys.swift = false
	var life := Combat.health_of(player) if player else null
	var was: Object = _guarded.get_ref() if _guarded else null
	if Journeys.unhurt and life and not travel.moving:
		life.invulnerable = true
		_guarded = weakref(life)
	elif was and not Journeys.unhurt:
		was.invulnerable = false
		_guarded = null
	var ran: Object = _runner.get_ref() if _runner else null
	if Journeys.swift and player and player.mount == null and (ran != player or not is_equal_approx(player.sprint_speed, _paces.y * SWIFT)):      # new gear sets the pace anew
		_paces = Vector2(player.walk_speed, player.sprint_speed)
		_runner = weakref(player)
		player.walk_speed *= SWIFT * 0.5
		player.sprint_speed *= SWIFT
	elif not Journeys.swift and ran:
		ran.set_foot_speeds(_paces.x, _paces.y)      # in the saddle they wait
		_runner = null


func _player() -> Adventurer:
	var s := get_tree().current_scene
	return s.get("player") as Adventurer if s and s.scene_file_path in [GameFlow.GAME, BeyondTravel.BEYOND_SCENE] else null


func _on_title() -> bool:
	var s := get_tree().current_scene
	return s != null and s.scene_file_path == GameFlow.TITLE


# ------------------------------------------------------------- opening, closing

func _may_open() -> bool:
	if travel.moving or get_node("/root/Loading").busy:
		return false
	for n in get_tree().get_nodes_in_group("modal_ui") + get_tree().get_nodes_in_group("game_menu"):
		if n != self and n.get("is_open"):
			return false
	if _on_title():
		var title := get_tree().current_scene
		return not title._busy and title._overlay == null
	var s := get_tree().current_scene
	if _player() == null or not s.get("is_built") and not s.get("ready_to_play"):
		return false
	if get_tree().get_nodes_in_group("dialogue_boxes").any(func(n: Node) -> bool: return n.get("is_open") == true):
		return false
	var hosts := s.get_node_or_null("OutpostHosts")
	return not Combat.is_dead(_player()) and not (hosts and (hosts.get("_busy") or hosts.get("intro_active"))) and Combat.duels.is_empty()


func open() -> void:
	if is_open or not _may_open():
		return
	if not _on_title() and not SaveGame.in_test():
		Notices.tell("The test menu only works in the test journey. Press F3 on the title screen to start one.")
		return
	is_open = true
	_sure = false
	_mouse = Input.mouse_mode
	_focus = get_viewport().gui_get_focus_owner()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var player := _player()
	_controller = player.get_node_or_null("PlayerController") if player else null
	if _controller:
		_was_mode = _controller.process_mode
		_controller.process_mode = Node.PROCESS_MODE_DISABLED
		player.move_intent = Vector3.ZERO
	WorldHold.hold(self, player != null)
	_build()
	UiSfx.play("open")


func close() -> void:
	if not is_open:
		return
	is_open = false
	_root.queue_free()
	_root = null
	WorldHold.hold(self, false)
	if is_instance_valid(_controller):
		_controller.process_mode = _was_mode
	Input.mouse_mode = _mouse
	if is_instance_valid(_focus) and _focus.is_inside_tree():
		_focus.grab_focus()
	if SaveGame.in_test() and not _on_title():
		Journeys.journey().save()
	UiSfx.play("close")


# ------------------------------------------------------------------- the pages

func _build() -> void:
	_root = Control.new()
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	UiTheme.keep_fit(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.015, 0.03, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	_card = UiTheme.panel("Glass")
	_card.set_anchors_preset(Control.PRESET_CENTER)
	_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(_card)
	_fill()


## Draws the page again, at the same place in its list.
func _fill() -> void:
	var at := 0
	var old := _card.find_child("Scroll", true, false) as ScrollContainer
	if old and old.get_meta("page") == _page:
		at = old.scroll_vertical
	var lit := get_viewport().gui_get_focus_owner()
	var lit_name := String(lit.name) if lit and _card.is_ancestor_of(lit) else ""
	for c in _card.get_children():
		_card.remove_child(c)
		c.queue_free()
	var v := UiTheme.vbox(10)
	_card.add_child(v)
	if _on_title():
		_title_page(v)
	else:
		_card.custom_minimum_size = Vector2(940, 600)
		var top := UiTheme.hbox(8)
		v.add_child(top)
		top.add_child(UiTheme.label("Test menu", "HeadingLarge"))
		top.add_child(UiTheme.spacer(0, 10))
		for p: Array in PAGES:
			var b := _button(top, p[1], func() -> void:
				_page = p[0]
				_fill(), "TabButton", "Page_" + p[0])
			b.toggle_mode = true
			b.set_pressed_no_signal(p[0] == _page)
		v.add_child(UiTheme.divider())
		if _page == "items":
			_item_tools(v)
		var scroll := ScrollContainer.new()
		scroll.name = "Scroll"
		scroll.set_meta("page", _page)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.follow_focus = true
		v.add_child(scroll)
		var beside := MarginContainer.new()
		beside.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		beside.add_theme_constant_override("margin_right", 14)
		scroll.add_child(beside)
		var list := UiTheme.vbox(8)
		list.name = "List"
		beside.add_child(list)
		call("_page_" + _page, list)
		v.add_child(UiTheme.divider())
		var foot := UiTheme.label("Test journey only. Your own characters are never touched.      F3 or Esc closes.", "Caption")
		foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_child(foot)
		_scroll_to.call_deferred(scroll, at)
	var again := _card.find_child(lit_name, true, false) as Control if lit_name != "" else null
	if again == null:
		var all := _card.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.name == "Page_" + _page or _on_title())
		again = all[0] if not all.is_empty() else null
	if again:
		_focus_on.call_deferred(again)


func _focus_on(what: Variant) -> void:
	if is_instance_valid(what) and what.is_inside_tree():
		what.grab_focus()


func _scroll_to(scroll: ScrollContainer, at: int) -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = at


func _title_page(v: Control) -> void:
	_card.custom_minimum_size = Vector2(760, 0)
	_heading(v, "Test journey", "HeadingLarge")
	_note(v, "For trying things out: money, levels, any place, any quest step. It has a save of its own, so your characters are never touched. In the game, F3 opens the menu.")
	v.add_child(UiTheme.divider())
	var there := SaveGame.exists(SaveGame.TEST_SLOT)
	if there:
		var s := SaveGame.peek(SaveGame.TEST_SLOT)
		_button(v, "Continue the test journey" if s.ok else "The test save can't be read", func() -> void:
			close()
			GameFlow.continue_game(get_tree(), SaveGame.TEST_SLOT), "PrimaryButton", "Continue").disabled = not s.ok
		if s.ok:
			_note(v, "%s, level %d" % [SaveGame.title(s), int((s.extra.get("player_data", {}) as Dictionary).get("level", 1))])
		v.add_child(UiTheme.divider())
	_heading(v, "Start a new one")
	var row := _flow(v)
	for id: String in ClassCatalog.IDS:
		_pick(row, ClassCatalog.get_info(id).name, id == _class, func() -> void:
			_class = id
			_sex = ClassCatalog.get_info(id).get("only_sex", _sex)
			_sure = false
			_fill(), "Class_" + id)
	row = _flow(v)
	for x: String in ClassCatalog.SEXES:
		if ClassCatalog.get_info(_class).get("only_sex", x) == x:
			_pick(row, x.capitalize(), x == _sex, func() -> void:
				_sex = x
				_fill(), "Sex_" + x)
	_button(v, "Replace the old test journey?  Press again to start" if _sure else "Start in town", func() -> void:
		if there and not _sure:
			_sure = true
			_fill()
			return
		close()
		GameFlow.begin_test_journey(get_tree(), _class, _sex), "" if there else "PrimaryButton", "Start")
	_button(v, "Back", close, "GhostButton", "Back")


static func _spaced(n: int) -> String:
	var s := str(n)
	for i in range(s.length() - 3, 0, -3):
		s = s.insert(i, ",")
	return s


func _page_me(v: Control) -> void:
	_heading(v, "Gold: " + _spaced(PlayerData.gold))
	var row := _flow(v)
	for n: int in [100, 1000, 10000, 100000]:
		_button(row, "+" + _spaced(n), func() -> void:
			Journeys.set_gold(PlayerData.gold + n)
			_fill(), "", "Gold%d" % n)
	_button(row, "None", func() -> void:
		Journeys.set_gold(0)
		_fill(), "", "Gold0")
	_heading(v, "Level: %d      Skill points to spend: %d" % [PlayerData.level, PlayerData.skill_points])
	row = _flow(v)
	for n: int in LEVELS:
		_pick(row, str(n), n == PlayerData.level, func() -> void:
			Journeys.set_level(n)
			_fill(), "Level%d" % n)
	_button(row, "One less", func() -> void:
		Journeys.set_level(PlayerData.level - 1)
		_fill(), "", "LevelDown")
	_button(row, "One more", func() -> void:
		Journeys.set_level(PlayerData.level + 1)
		_fill(), "", "LevelUp")
	_heading(v, "Body")
	row = _flow(v)
	_pick(row, "Nothing hurts you", Journeys.unhurt, func() -> void:
		Journeys.unhurt = not Journeys.unhurt
		_keep_gifts()
		_fill(), "Unhurt")
	_pick(row, "Run very fast", Journeys.swift, func() -> void:
		Journeys.swift = not Journeys.swift
		_keep_gifts()
		_fill(), "Swift")
	_button(row, "Full health, stamina and mana", func() -> void: Journeys.refresh(_player()), "", "Refresh")
	_button(row, "Strike down monsters near you", func() -> void:
		var player := _player()
		close()      # they fall where you can see it
		Journeys.fell_monsters(player), "", "Fell")
	_heading(v, "Gear")
	row = _flow(v)
	_button(row, "Weapon and armour for level %d" % PlayerData.level, func() -> void:
		Journeys.fit_out()
		_fill(), "", "FitOut")
	var worn := PlayerData.SLOTS.filter(func(s: String) -> bool: return PlayerData.equipment.has(s)).map(func(s: String) -> String: return PlayerData.item(StringName(str(PlayerData.equipment[s]))).name)
	_note(v, "You wear: %s" % (", ".join(worn) if not worn.is_empty() else "nothing"))


func _item_tools(v: Control) -> void:
	var row := UiTheme.hbox(8)
	v.add_child(row)
	for k: Array in KINDS:
		_pick(row, k[1], k[0] == _kind, func() -> void:
			_kind = k[0]
			_fill(), "Kind_" + k[1].replace(" ", ""))
	var find := LineEdit.new()
	find.name = "Find"
	find.placeholder_text = "Search by name"
	find.text = _search
	find.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	find.text_changed.connect(func(t: String) -> void:
		_search = t
		var list := _card.find_child("List", true, false)
		for c in list.get_children():
			list.remove_child(c)
			c.queue_free()
		_page_items(list))
	row.add_child(find)


func _page_items(v: Control) -> void:
	var words := _search.strip_edges().to_lower()
	var all := Journeys.all_items().filter(func(it: Dictionary) -> bool: return (_kind == "" or it.kind == _kind) and (words == "" or words in it.name.to_lower()))
	_note(v, "Showing %d of %d. Search to find the rest." % [MOST_ROWS, all.size()] if all.size() > MOST_ROWS else "%d to choose from." % all.size())
	for it: Dictionary in all.slice(0, MOST_ROWS):
		var row := UiTheme.hbox(8)
		v.add_child(row)
		var l := UiTheme.label(it.name)
		l.add_theme_color_override("font_color", UiTheme.rarity_color(it.rarity))
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(l)
		var have := UiTheme.label("", "Caption")
		have.text = "%s      you carry %d" % [it.rarity.capitalize(), PlayerData.count_of(it.id)]
		row.add_child(have)
		for n: int in [1, 10]:
			if n == 1 or not it.kind in ["weapon", "armor"]:
				_button(row, "Take" if n == 1 else "Take 10", func() -> void:
					Journeys.give(it.id, n)
					have.text = "%s      you carry %d" % [it.rarity.capitalize(), PlayerData.count_of(it.id)], "", "Take%d_%s" % [n, it.id])


func _page_story(v: Control) -> void:
	var c := MainQuest.current()
	var now: StringName = c.get("quest", &"")
	var step := String((c.get("step", {}) as Dictionary).get("id", ""))
	if now == &"" and not Journeys.journey().current_step(MainQuest.AFTER).is_empty():
		now = MainQuest.AFTER
		step = Journeys.journey().current_step(now).id
	_note(v, "Pick a chapter, then the step to begin at. What came before counts as done, its things are in your bag, and you are brought up to the level it wants.")
	if now != &"":
		_button(v, "Take me to the step I am on", func() -> void: _leave(Travel.step_goal(now, step), false), "PrimaryButton", "GoNow")
	for id: StringName in Journeys.chapters():
		var d: Dictionary = Journeys.journey().quest_def(id)
		_quest_row(v, id, "%s%s" % [d.chapter + ": " if d.has("chapter") else "", d.title], "you are here" if id == now else "", d.steps.map(func(s: Array) -> String: return Journeys.journey()._quest_text(s[1])),
			d.steps.find_custom(func(s: Array) -> bool: return s[0] == step) if id == now else -1,
			func(i: int) -> void:
				Journeys.tell_story(id, i)
				_leave(Travel.step_goal(id, d.steps[i][0]), true))
	_button(v, "After the end: the whole story is told", func() -> void:
		Journeys.tell_story(&"", 0)
		_leave({"beyond": false}, true), "", "TheEnd")


func _page_side(v: Control) -> void:
	_note(v, "Pick a quest, then the step to begin at. It starts afresh from there.")
	var s := Journeys.side()
	for g: Dictionary in Journeys.side_groups():
		_heading(v, g.title)
		for id: StringName in g.ids:
			var d: Dictionary = s.def(id)
			var st: Dictionary = s.state(id)
			var texts: Array = d.steps.map(func(x: Dictionary) -> String: return s.fmt(x.text))
			texts.append("Done and paid")
			_quest_row(v, id, d.title, {"active": "begun", "done": "done"}.get(st.get("state", ""), ""), texts, int(st.i) if st.get("state", "") == "active" else -1,
				func(i: int) -> void:
					Journeys.tell_side(id, i)
					_leave(Travel.side_goal(id), true))


func _quest_row(v: Control, id: StringName, title: String, word: String, steps: Array, at: int, go: Callable) -> void:
	var b := _button(v, "%s%s" % [title, "      (%s)" % word if word != "" else ""], func() -> void:
		_open_row = &"" if _open_row == id else id
		_fill(), "ListButton", "Quest_" + String(id))
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if _open_row != id:
		return
	for i in steps.size():
		var inset := MarginContainer.new()
		inset.add_theme_constant_override("margin_left", 30)
		v.add_child(inset)
		var s := _button(inset, "%d.  %s%s" % [i + 1, steps[i], "      (now)" if i == at else ""], go.bind(i), "", "Step_%s_%d" % [id, i])
		s.alignment = HORIZONTAL_ALIGNMENT_LEFT
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _page_places(v: Control) -> void:
	_heading(v, "In the outpost")
	var row := _flow(v)
	_place(row, "The Lookout", {"beyond": false, "xz": Vector2(0, 30), "off": 3.0})
	for p: Array in [["Odric", "odric"], ["Maren at the Shrine", "maren"], ["Ilsabet at the inn", "ilsabet"], ["Quillon, Loot Exchange", "quillon"], ["Warden Hask", "hask"], ["Ilse, maps", "ilse"], ["Aurel, Relic Vault", "aurel"], ["Finch, bounties", "finch"]]:
		_place(row, p[0], {"beyond": false, "who": p[1]})
	_heading(v, "Along the Wall")
	row = _flow(v)
	for n: String in ReachPlaces.NAMES:
		_place(row, ReachPlaces.NAMES[n][0], {"beyond": false, "xz": ReachPlaces.at(n), "off": 9.0})
	_heading(v, "Gates, from beyond the Wall")
	row = _flow(v)
	for s: StringName in BeyondTravel.SPAWNS:
		_place(row, BeyondTravel.SPAWNS[s].title, {"beyond": true, "gate": s})
	_heading(v, "Towns beyond")
	row = _flow(v)
	for t: String in BeyondTowns.TOWNS:
		_place(row, BeyondTowns.TOWNS[t].name, {"beyond": true, "xz": Travel._flat(BeyondTowns.frame(t).origin), "off": 50.0})
	_heading(v, "Castles and landmarks")
	row = _flow(v)
	for l: String in BeyondLandmarks.SITES:
		_place(row, l, {"beyond": true, "xz": BeyondLandmarks.placed_xz(l), "off": 85.0 if BeyondLandmarks.SITES[l][0] == "castle" else 45.0})
	_heading(v, "Boss lairs")
	row = _flow(v)
	for id: StringName in MobCatalog.ids():
		if MobCatalog.get_def(id).has("lair"):
			_place(row, MobCatalog.get_def(id).name, {"beyond": true, "xz": MainQuest.site_xz("lair:" + String(id)), "off": 85.0})
	_heading(v, "Wonders and passes")
	row = _flow(v)
	for k: StringName in BeyondPlaces.PLACES:
		_place(row, BeyondPlaces.PLACES[k].title, {"beyond": true, "xz": BeyondPlaces.PLACES[k].xz, "off": float(BeyondPlaces.PLACES[k].radius) + 8.0})


func _place(row: Control, title: String, goal: Dictionary) -> void:
	_button(row, title, _leave.bind(goal, false), "", "Place_" + title.validate_node_name().replace(" ", ""))


func _page_world(v: Control) -> void:
	_heading(v, "Day %d, %s" % [WorldTime.day(), WorldTime.clock_text()])
	var row := _flow(v)
	for h: Array in HOURS:
		_button(row, h[0], func() -> void:
			if SaveGame.in_test():
				WorldTime.advance_to_hour(h[1])
			_fill(), "", "Hour" + h[0])
	_button(row, "Next morning", func() -> void:
		if SaveGame.in_test():
			WorldTime.sleep_until_morning()
		_fill(), "", "NextDay")
	_heading(v, "Weather")
	var sky := _weather()
	if sky:
		row = _flow(v)
		for w: Array in WEATHER:
			_pick(row, w[0], (sky.kind if sky.raging() else "") == w[1], func() -> void:
				if SaveGame.in_test():
					sky.bring(w[1], 600.0)
				close(), "Weather" + w[0])
	else:
		_note(v, "Only beyond the Wall.")
	_heading(v, "Gates")
	var shut := BeyondTravel.SPAWNS.keys().filter(func(s: StringName) -> bool: return not GateLocks.is_open(s)).size()
	row = _flow(v)
	_button(row, "Open every gate (%d still sealed)" % shut, func() -> void:
		Journeys.open_gates()
		_fill(), "", "Gates").disabled = shut == 0
	_note(v, "Gates near you open the next time you arrive here.")
	_heading(v, "Saving")
	row = _flow(v)
	_button(row, "Save and go to the title screen", func() -> void:
		close()
		GameFlow.to_title(get_tree()), "", "ToTitle")


func _weather() -> Node:
	var s := get_tree().current_scene
	return s.get_node_or_null("Atmosphere/Weather") if s and s.scene_file_path == BeyondTravel.BEYOND_SCENE else null


func _leave(goal: Dictionary, afresh: bool) -> void:
	close()
	travel.go(goal, afresh)


# --------------------------------------------------------------------- pieces

func _heading(v: Control, text: String, kind := "Heading") -> void:
	v.add_child(UiTheme.label(text, kind))


func _note(v: Control, text: String) -> void:
	v.add_child(UiTheme.label(text, "Caption", true))


func _flow(v: Control) -> HFlowContainer:
	var f := HFlowContainer.new()
	f.add_theme_constant_override("h_separation", 8)
	f.add_theme_constant_override("v_separation", 8)
	v.add_child(f)
	return f


func _button(parent: Control, text: String, action: Callable, kind := "", called := "") -> Button:
	var b := UiTheme.button(text, kind)
	if called != "":
		b.name = called
	b.pressed.connect(action)
	parent.add_child(b)
	return b


## One of several, or a switch: the chosen one is lit and carries a mark, so colour is not all that tells it.
func _pick(parent: Control, text: String, on: bool, action: Callable, called := "") -> Button:
	var b := _button(parent, ("◆  " if on else "") + text, action, "ChipButton", called)
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	return b
