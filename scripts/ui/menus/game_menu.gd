class_name GameMenu
extends CanvasLayer
## The in-game menu: Inventory, Quests, Skills, Map, Friends and Settings
## on one sheet of dark glass over the blurred world.
##
## Add it once to any game scene:  add_child(GameMenu.new())
## (main.gd does this). It finds the local player's PlayerController and
## pauses its input while open. The settings page (Esc) holds the world still
## (WorldHold), and so does any page while the game's window is in the
## background; losing the window beyond the Wall opens the settings page. On
## the other pages the world runs on, and the first blow that hurts shuts them.
##
## Keys: Tab / I inventory, J quests, K skills, M map, O friends,
## Esc settings (or close), Q / E previous / next tab, 1-8 jump to a tab.
##
## Feel: every page is built behind the loading curtain (one per frame), so
## the first open never hitches; changes to PlayerData are folded into one
## refresh per frame; UiSfx gives opening, closing, page turns and gear a
## sound.

signal opened
signal closed

const TABS := [
	{"id": "inventory", "title": "Inventory", "script": "res://scripts/ui/menus/tabs/inventory_tab.gd", "action": "menu_inventory"},
	{"id": "quests", "title": "Quests", "script": "res://scripts/ui/menus/tabs/quests_tab.gd", "action": "menu_quests"},
	{"id": "skills", "title": "Skills", "script": "res://scripts/ui/menus/tabs/skills_tab.gd", "action": "menu_skills"},
	{"id": "map", "title": "Map", "script": "res://scripts/ui/menus/tabs/map_tab.gd", "action": "menu_map"},
	{"id": "creatures", "title": "Creatures", "script": "res://scripts/polish/creatures_tab.gd", "action": "menu_creatures"},
	{"id": "chronicle", "title": "Chronicle", "script": "res://scripts/chronicle/chronicle_tab.gd", "action": "menu_chronicle"},
	{"id": "friends", "title": "Friends", "script": "res://scripts/ui/menus/tabs/friends_tab.gd", "action": "menu_friends"},
	{"id": "settings", "title": "Settings", "script": "res://scripts/ui/menus/tabs/settings_tab.gd", "action": ""},
]
const KEYS := {
	"menu_inventory": [KEY_TAB, KEY_I],
	"menu_quests": [KEY_J],
	"menu_skills": [KEY_K],
	"menu_map": [KEY_M],
	"menu_creatures": [KEY_L],
	"menu_friends": [KEY_O],
	"menu_chronicle": [KEY_U],
	"menu_prev_tab": [KEY_Q],
	"menu_next_tab": [KEY_E],
	"menu_close": [KEY_ESCAPE],
}
## Gamepad: Back/Select opens the bag, Start the settings (or closes),
## LB / RB switch tabs, B closes.
const PAD := {
	"menu_inventory": [JOY_BUTTON_BACK],
	"menu_prev_tab": [JOY_BUTTON_LEFT_SHOULDER],
	"menu_next_tab": [JOY_BUTTON_RIGHT_SHOULDER],
	"menu_close": [JOY_BUTTON_START],
	"menu_back": [JOY_BUTTON_B],
}
const BACKDROP_SHADER := "res://scenes/ui/menus/menu_backdrop.gdshader"

var is_open := false
static var heeds_window := false     # tests (whose windows come and go) set it to try what losing the window does
var current := ""

var _root: Control
var _backdrop: ColorRect
var _sheet: Control
var _content: Control
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
var leaving := false                 # on the way out to the title: the world stays held
var _away := false                   # the window is in the background
var _burning := false                # poison or fire was at work when the page opened: its ticks do not shut it
var _shut_msec := -1000              # when a blow shut it (real time)
var _shut_frame := -10
var _feels: Health
var _tabs: Dictionary = {}          # id -> MenuTab (built on first open)
var _tab_buttons: Dictionary = {}   # id -> Button
var _tab_marker: Control
var _hint_box: HBoxContainer
var _gold_box: HBoxContainer
var _level_label: Label
var _name_label: Label
var _xp_bar: ProgressBar
var _place_label: Label
var _motto: Label
var _brief: HBoxContainer        # gold and level at the foot, when the names of the pages need the whole top bar
var _tween: Tween
var _tab_tween: Tween
var _controller: Node
var _saved_mouse := Input.MOUSE_MODE_CAPTURED
var _dirty := {}                     # PlayerData sections changed this frame
var _flush_queued := false


func _init() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	name = "GameMenu"
	add_to_group("game_menu")


func _enter_tree() -> void:
	for action in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in KEYS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
	for action in PAD:
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for b in PAD[action]:
			var jb := InputEventJoypadButton.new()
			jb.button_index = b
			if not InputMap.action_has_event(action, jb):
				InputMap.action_add_event(action, jb)


func _ready() -> void:
	PlayerData.ensure_started()
	_build()
	Pace.mark("menu frame")
	_root.visible = false
	PlayerData.notifier.changed.connect(_on_data_changed)
	Input.joy_connection_changed.connect(_on_pad)
	_sync_gear.call_deferred()
	_add_merchants.call_deferred()
	_prewarm()


## Builds every page now, one per frame, while the scene is still settling
## under the loading screen, so opening the menu (or a page for the first
## time) is instant instead of a 50-200 ms stall.
func _prewarm() -> void:
	for t in TABS:
		await get_tree().process_frame
		if not is_inside_tree():
			return
		if not _tabs.has(t.id):
			_get_tab(t.id)
			await Pace.next("menu page: " + String(t.id))
			if not is_inside_tree():
				return
			_get_tab(t.id).refresh()   # first fill loads gear models, icons, fonts
			await Pace.next("menu page, first fill: " + String(t.id))
			if not is_inside_tree():
				return


## The outpost's shops (ShopCatalog / ShopMenu) come with the menu, so any
## scene with a town gets traders without editing its script.
func _add_merchants() -> void:
	await Pace.rest("menu: merchants")
	if not is_inside_tree():
		return
	var scene := get_parent()
	if scene == null or scene.get_node_or_null("OutpostMerchants"):
		return
	if get_tree().get_nodes_in_group("npc_spots").is_empty():
		return
	var m := OutpostMerchants.new()
	m.name = "OutpostMerchants"
	scene.add_child(m)
	await Pace.rest("menu: stable")
	if not is_inside_tree():
		return
	scene.add_child(MountStable.new())   # the Stables keeper sells mounts (scripts/mounts/)


## True while something else owns the screen: a shop, a conversation, a
## fade. The menu then stays shut so keys go to that instead.
func _blocked() -> bool:
	if Engine.get_process_frames() - ShopMenu.closed_frame <= 1:
		return true
	for n in get_tree().get_nodes_in_group("modal_ui"):
		if n != self and n.get("is_open"):
			return true
	var scene := get_tree().current_scene
	var hosts := scene.get_node_or_null("OutpostHosts") if scene else null
	if hosts:
		var dlg = hosts.get("dialogue")
		if dlg and is_instance_valid(dlg) and dlg.get("is_open"):
			return true
		if hosts.get("_busy"):
			return true
	return false


# --- Open / close -----------------------------------------------------------

func open(tab_id := "") -> void:
	if tab_id == "":
		tab_id = current if current != "" else "inventory"
	if not is_open:
		is_open = true
		_saved_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_hold_player(true)
		_root.visible = true
		_refresh_header()
		_animate(true)
		UiSfx.play("open")
		opened.emit()
		current = ""   # so show_tab plays the page in, but quietly
		show_tab(tab_id, false)
		_watch_health(true)
		return
	show_tab(tab_id)


func close(struck := false) -> void:
	if not is_open:
		return
	is_open = false
	_mind_world()
	_watch_health(false)
	if _tabs.has("settings"):
		_tabs.settings.say_pad_lost(false)
	PlayerData.save(not struck)          # nothing is written to disk in the middle of a fight
	_hold_player(false)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if _saved_mouse == Input.MOUSE_MODE_CAPTURED else _saved_mouse
	_animate(false)
	if struck:
		_sheet.visible = false             # gone in this very frame, and in nobody's way
		_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiSfx.play("close")
	closed.emit()


## Holds the world while it should stand still, and lets it go again.
func _mind_world() -> void:
	WorldHold.hold(self, leaving or is_open and (current == "settings" or _away))


func _watch_health(on: bool) -> void:
	if _feels and is_instance_valid(_feels):
		_feels.damaged.disconnect(_on_hurt)
	_feels = Combat.health_of(_controller.get_parent()) if on and is_instance_valid(_controller) else null
	if _feels:
		_feels.damaged.connect(_on_hurt)
		_burning = Combat.now_msec() - _feels.last_hit_msec < 1500


## Something hurt you while you read: the page shuts and your hands are yours again, in the same frame.
func _on_hurt(amount: float, _source: Node, info: Dictionary) -> void:
	if not is_open or amount <= 0.0 or (_burning and info.get("dot", false)):
		return
	struck()
	close(true)


## A blow shuts a page: from now on, for a moment, what was meant for the page is swallowed (_late).
func struck() -> void:
	_shut_msec = Time.get_ticks_msec()
	_shut_frame = Engine.get_process_frames()
	get_viewport().gui_cancel_drag()
	for a in ["attack", "block"]:                  # a button held down on the page is no swing
		if InputMap.has_action(a):
			Input.action_release(a)


## The window went to the background. An open page holds the world until it is back; in play beyond the Wall the
## settings page opens, so nobody dies while the phone rings.
func _lost_window() -> void:
	_away = true
	if is_open:
		_mind_world()
	elif _playing_beyond():
		open("settings")


## The controller in use dropped out (empty, out of reach): beyond the Wall the page that stops the world opens.
func _on_pad(device: int, there: bool) -> void:
	if there:
		if _tabs.has("settings"):
			_tabs.settings.say_pad_lost(false)
		return
	if not Controls.on_pad or device != Controls.pad:
		return
	Controls.on_pad = false          # the keys to press are the keyboard's until another one is heard
	Controls.refresh(get_tree())
	var beyond: bool = get_tree().current_scene != null and get_tree().current_scene.scene_file_path == BeyondTravel.BEYOND_SCENE
	if _playing_beyond() or (is_open and beyond):
		open("settings")
		_get_tab("settings").say_pad_lost(true)


func _playing_beyond() -> bool:
	var tree := get_tree()
	if tree.current_scene == null or tree.current_scene.scene_file_path != BeyondTravel.BEYOND_SCENE or tree.paused \
			or Input.mouse_mode != Input.MOUSE_MODE_CAPTURED or _blocked():
		return false
	var loading := tree.root.get_node_or_null("Loading")
	if loading and loading.get("busy"):
		return false
	if tree.get_nodes_in_group("dialogue_boxes").any(func(n: Node) -> bool: return n.get("is_open") == true):
		return false
	var ctl := tree.current_scene.find_child("PlayerController", true, false)
	return ctl != null and ctl.process_mode != Node.PROCESS_MODE_DISABLED and not ctl.get("look_held") and not Combat.is_dead(ctl.get_parent())


func toggle(tab_id: String) -> void:
	if is_open and current == tab_id:
		close()
	else:
		open(tab_id)


func show_tab(tab_id: String, sound := true) -> void:
	if _tab_info(tab_id).is_empty():
		return
	var tab := _get_tab(tab_id)
	var changed := tab_id != current
	if changed and sound and is_open:
		UiSfx.play("tab")
	for id in _tabs:
		_tabs[id].visible = id == tab_id
	current = tab_id
	_mind_world()
	for id in _tab_buttons:
		_tab_buttons[id].button_pressed = id == tab_id
	tab.on_shown()
	if _pad_last:
		_focus_first_in.call_deferred(tab)
	_refresh_hints()
	_move_marker(changed)
	if not changed:
		_move_marker.call_deferred(false)
	if changed:
		tab.modulate.a = 0.0
		tab.position.y = 6
		if _tab_tween:
			_tab_tween.kill()   # flicking through pages: drop the last page's fade
		for id in _tabs:
			if id != tab_id:
				_tabs[id].modulate.a = 1.0
				_tabs[id].position.y = 0.0
		_tab_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		_tab_tween.tween_property(tab, "modulate:a", 1.0, 0.14)
		_tab_tween.tween_property(tab, "position:y", 0.0, 0.18)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_EXIT_TREE:
		PlayerData.save()
	if what == NOTIFICATION_EXIT_TREE:
		WorldHold.hold(self, false)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and is_inside_tree() and (heeds_window or get_tree().get_script() == null):
		_lost_window()
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN and _away:
		_away = false
		_mind_world()


func _process(_delta: float) -> void:
	# The rule's diamond needs laid-out tab buttons; the very first open
	# happens before layout, so place it once they have a size.
	if is_open and _tab_marker and (_tab_marker as Rule).marker_x < 0.0:
		_move_marker(false)
	if is_open and _hints_for_pad != Controls.on_pad:      # the other thing is in your hands now
		_refresh_hints()


func step_tab(dir: int) -> void:
	var i := 0
	for k in TABS.size():
		if TABS[k].id == current:
			i = k
	show_tab(TABS[wrapi(i + dir, 0, TABS.size())].id)


## Pad players get focus put on the first thing in a page, so the d-pad
## works at once; mouse and keyboard players keep a clean page.
var _pad_last := false


func _focus_first_in(tab: Control) -> void:
	if not is_open or not is_instance_valid(tab) or not tab.visible:
		return
	var foc := _root.get_viewport().gui_get_focus_owner()
	if foc and tab.is_ancestor_of(foc):
		return
	if tab.has_method("first_focus") and tab.first_focus() != null:
		tab.first_focus().grab_focus()
		return
	var stack: Array = [tab]
	while not stack.is_empty():
		var n: Node = stack.pop_front()
		if n != tab and n is Control and n.is_visible_in_tree() and n.focus_mode == Control.FOCUS_ALL:
			n.grab_focus()
			return
		stack.append_array(n.get_children())


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if event is InputEventJoypadButton or absf(event.axis_value) > 0.5:
			_pad_last = true
	elif event is InputEventMouseButton or event is InputEventKey:
		_pad_last = false
	if not is_open and _late(event):
		get_viewport().set_input_as_handled()
		for a in ["attack", "block"]:              # both are also asked for by state, not only by event
			if event.is_action(a):
				Input.action_release(a)
		return
	if event is InputEventJoypadButton:
		_pad_input(event)
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not is_open and _blocked():
		return
	# Typing into a text box should not flip tabs.
	var focus := _root.get_viewport().gui_get_focus_owner() if _root else null
	if is_open and focus is LineEdit:
		if event.is_action("menu_close"):
			focus.release_focus()
			get_viewport().set_input_as_handled()
		return
	for t in TABS:
		if t.action != "" and event.is_action(t.action):
			toggle(t.id)
			get_viewport().set_input_as_handled()
			return
	# 1-8 (top row or keypad) jump straight to a page while the menu is open.
	if is_open:
		var k: int = event.physical_keycode
		var n := -1
		if k >= KEY_1 and k <= KEY_9:
			n = k - KEY_1
		elif k >= KEY_KP_1 and k <= KEY_KP_9:
			n = k - KEY_KP_1
		if n >= 0 and n < TABS.size():
			show_tab(TABS[n].id)
			get_viewport().set_input_as_handled()
			return
	if event.is_action("menu_close"):
		if not is_open:
			open("settings")
		elif not _get_tab(current).step_back():
			close()
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action("menu_prev_tab"):
		step_tab(-1)
		get_viewport().set_input_as_handled()
	elif is_open and event.is_action("menu_next_tab"):
		step_tab(1)
		get_viewport().set_input_as_handled()


## Pressed for the page that a blow has just shut: a click, a number, a turn of the page. None of it may become a
## swing or a spell. Walking, jumping and dodging always get through.
func _late(event: InputEvent) -> bool:
	var ago := Time.get_ticks_msec() - _shut_msec
	if Engine.get_process_frames() - _shut_frame < 4:
		ago = mini(ago, 100)      # a long frame hands over late what was pressed early
	if ago >= 400 or not event.is_pressed() or event.is_action("dodge"):
		return false
	if _is_menu_key(event):
		return true
	if ago >= 250:
		return false
	if event is InputEventKey:
		var k: int = event.physical_keycode
		if (k >= KEY_1 and k <= KEY_9) or (k >= KEY_KP_1 and k <= KEY_KP_9):
			return true
	return event is InputEventMouseButton or event.is_action("menu_prev_tab") or event.is_action("menu_next_tab") \
			or (event is InputEventJoypadButton and event.is_action("ui_accept"))


func _is_menu_key(event: InputEvent) -> bool:
	return event.is_action("menu_close") or TABS.any(func(t: Dictionary) -> bool: return t.action != "" and event.is_action(t.action))


func _pad_input(event: InputEventJoypadButton) -> void:
	if not event.pressed:
		return
	if not is_open and _blocked():
		return
	if event.is_action("menu_inventory"):
		toggle("inventory")
	elif event.is_action("menu_close"):
		if is_open:
			close()
		else:
			open("settings")
	elif is_open and event.is_action("menu_back"):
		if not _get_tab(current).step_back():
			close()
	elif is_open and event.is_action("menu_prev_tab"):
		step_tab(-1)
	elif is_open and event.is_action("menu_next_tab"):
		step_tab(1)
	else:
		return
	get_viewport().set_input_as_handled()


## Stops the player walking and looking around while the menu is open.
func _hold_player(hold: bool) -> void:
	if _controller == null or not is_instance_valid(_controller):
		var scene := get_tree().current_scene
		_controller = scene.find_child("PlayerController", true, false) if scene else null
	if _controller == null:
		return
	_controller.process_mode = Node.PROCESS_MODE_DISABLED if hold else Node.PROCESS_MODE_INHERIT
	var body = _controller.get_parent()
	if hold and body:
		if "move_intent" in body:
			body.move_intent = Vector3.ZERO
		if "wants_sprint" in body:
			body.wants_sprint = false


## Puts what PlayerData says is worn onto the player's body (Equipment, from
## the armory: models, cloak hiding, combat stats).
func _sync_gear() -> void:
	await Pace.rest("menu: gear")
	if not is_inside_tree():
		return
	var scene := get_tree().current_scene
	var ctl := scene.find_child("PlayerController", true, false) if scene else null
	if ctl:
		sync_equipment(ctl.get_parent())
		WeaponSwap.of(ctl.get_parent())


static var _equipment_script: Variant = null   # Script, or false when the armory isn't in the project


static func _find_equipment() -> Variant:
	if _equipment_script == null:
		_equipment_script = false
		for c in ProjectSettings.get_global_class_list():
			if c["class"] == &"Equipment":
				_equipment_script = load(c["path"])
				break
	return _equipment_script


static func sync_equipment(body: Node) -> void:
	if body == null or PlayerData.catalog() == null:
		return
	var found = _find_equipment()
	if found is Script:
		var eq_script: Script = found
		var eq = eq_script.call("of", body)
		for slot in eq_script.get_script_constant_map().get("SLOTS", []):
			var want: String = String(PlayerData.equipment.get(slot, ""))
			if want != "" and PlayerData.catalog().call("get_item", want).is_empty():
				want = ""   # sample item, no model
			if eq.get_item_id(slot) == want:
				continue
			if want == "":
				eq.unequip(slot)
			else:
				eq.equip(want)
		var waiting: Array = []      # the other weapon slots, the next one first
		for k in range(1, PlayerData.weapon_sets.size()):
			var hands := PlayerData.hands_of((PlayerData.active_set + k) % PlayerData.weapon_sets.size())
			if hands.has("main_hand"):
				waiting.append(String(hands.main_hand))
		eq.set_ready_weapons(waiting)
		return


func _animate(showing: bool) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	var mat := _backdrop.material as ShaderMaterial
	if showing:
		_sheet.visible = true
		_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
		_sheet.modulate.a = 0.0
		_sheet.scale = Vector2(1.015, 1.015)
		mat.set_shader_parameter("fade", 0.0)
		_tween.tween_property(_sheet, "modulate:a", 1.0, 0.24)
		_tween.tween_property(_sheet, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_tween.tween_method(func(v): mat.set_shader_parameter("fade", v), 0.0, 1.0, 0.28)
	else:
		_tween.tween_property(_sheet, "modulate:a", 0.0, 0.16)
		_tween.tween_method(func(v): mat.set_shader_parameter("fade", v), 1.0, 0.0, 0.2)
		_tween.chain().tween_callback(func(): _root.visible = is_open)


# --- Build ------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.name = "MenuRoot"
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	UiTheme.keep_fit(_root)

	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = load(BACKDROP_SHADER)
	_backdrop.material = mat
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_backdrop)

	_sheet = Control.new()
	_sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.resized.connect(func(): _sheet.pivot_offset = _sheet.size * 0.5)
	_root.add_child(_sheet)

	var col := VBoxContainer.new()
	col.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(col)

	col.add_child(_build_top_bar())

	var content_margin := MarginContainer.new()
	content_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		content_margin.add_theme_constant_override("margin_" + side, 34)
	content_margin.add_theme_constant_override("margin_top", 16)
	content_margin.add_theme_constant_override("margin_bottom", 6)
	col.add_child(content_margin)
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content_margin.add_child(_content)

	col.add_child(_build_bottom_bar())


func _build_top_bar() -> Control:
	var bar := Control.new()
	bar.custom_minimum_size.y = 66
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# Who you are (left).
	var who := UiTheme.vbox(1)
	who.position = Vector2(34, 12)
	_name_label = UiTheme.label("", "Heading")
	who.add_child(_name_label)
	var lv := UiTheme.hbox(8)
	_level_label = UiTheme.label("", "Caption")
	lv.add_child(_level_label)
	_xp_bar = ProgressBar.new()
	_xp_bar.custom_minimum_size = Vector2(90, 3)
	_xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_xp_bar.show_percentage = false
	lv.add_child(_xp_bar)
	who.add_child(lv)
	bar.add_child(who)

	# Tabs (centre).
	var tabs_row := UiTheme.hbox(4)
	tabs_row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_KEEP_SIZE)
	tabs_row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	tabs_row.position.y = 18
	tabs_row.alignment = BoxContainer.ALIGNMENT_CENTER
	var q := UiTheme.label("", "KeyCap")
	Controls.say(q, "{page_back}")
	q.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tabs_row.add_child(q)
	tabs_row.add_child(UiTheme.spacer(0, 6))
	var group := ButtonGroup.new()
	for t in TABS:
		var b := UiTheme.button(t.title.to_upper(), "TabButton")
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.set_meta("ui_sfx_click", false)   # show_tab plays the page turn
		b.tooltip_text = "%s   [%s]" % [t.title, _keys_for(t, TABS.find(t) + 1)]
		b.pressed.connect(show_tab.bind(t.id))
		tabs_row.add_child(b)
		_tab_buttons[t.id] = b
	tabs_row.add_child(UiTheme.spacer(0, 6))
	var e := UiTheme.label("", "KeyCap")
	Controls.say(e, "{page_on}")
	e.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tabs_row.add_child(e)
	bar.add_child(tabs_row)

	# Gold and place (right).
	var right := UiTheme.vbox(0)
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.offset_right = -34
	right.offset_top = 12
	right.alignment = BoxContainer.ALIGNMENT_END
	_gold_box = UiTheme.hbox(6)
	_gold_box.alignment = BoxContainer.ALIGNMENT_END
	right.add_child(_gold_box)
	_place_label = UiTheme.label("", "Caption")
	_place_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(_place_label)
	bar.add_child(right)
	# With a large interface the pages' names need the whole bar: who you are, your gold and the place make way.
	var fit := func() -> void:
		var room := bar.size.x - 68.0
		var k := minf(1.0, room / maxf(tabs_row.size.x, 1.0))
		tabs_row.scale = Vector2(k, k)
		tabs_row.position.x = (bar.size.x - tabs_row.size.x * k) * 0.5
		who.visible = tabs_row.position.x > who.position.x + _name_label.get_minimum_size().x + 8.0      # (the rest of it is lower down)
		right.visible = tabs_row.position.x + tabs_row.size.x * k < bar.size.x - 34.0 - _place_label.get_minimum_size().x
		# Large letters make the page key tall enough to reach the line below the name; the bottom bar has the level then.
		var key_ends := tabs_row.position.y + (q.position.y + q.size.y) * k
		lv.visible = right.visible or tabs_row.position.x > who.position.x + _level_label.get_minimum_size().x + 8.0 \
				or key_ends <= who.position.y + _name_label.size.y + 6.0
		if _motto:
			_motto.visible = right.visible and who.visible
			_brief.visible = not _motto.visible
		_move_marker.call_deferred(false)      # once the names have found their places
	for c: Control in [bar, tabs_row, who, right]:
		c.resized.connect(fit)
	q.item_rect_changed.connect(fit)      # it takes its place in the row after the row has its size
	for c: Control in [tabs_row, who, right]:      # they shrink again too, when the letters do
		c.minimum_size_changed.connect(c.reset_size)

	# The long gold rule under the bar, with a diamond under the active tab.
	var rule := Rule.new()
	rule.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	rule.offset_top = -10
	rule.offset_left = 34
	rule.offset_right = -34
	bar.add_child(rule)
	_tab_marker = rule
	return bar


func _build_bottom_bar() -> Control:
	var bar := MarginContainer.new()
	bar.custom_minimum_size.y = 40
	bar.add_theme_constant_override("margin_left", 34)
	bar.add_theme_constant_override("margin_right", 34)
	bar.add_theme_constant_override("margin_bottom", 10)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := UiTheme.hbox(18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_child(row)
	var motto := UiTheme.label("Cross.  Loot.  Return alive.", "Italic")
	UiTheme.letters(motto, 14)
	motto.add_theme_color_override("font_color", UiTheme.C.faint)
	row.add_child(motto)
	_motto = motto
	_brief = UiTheme.hbox(14)
	_brief.visible = false
	row.add_child(_brief)
	row.add_child(UiTheme.spacer())
	_hint_box = UiTheme.hbox(18)
	row.add_child(_hint_box)
	return bar


## "I / Tab / 1" style key list for a tab's tooltip.
func _keys_for(t: Dictionary, number: int) -> String:
	var names: Array = []
	if t.action != "":
		names.append(Controls.binding_text(t.action))
	if t.id == "settings":
		names.append("Esc")
	names.append(str(number))
	return " / ".join(names)


func _get_tab(tab_id: String) -> MenuTab:
	if not _tabs.has(tab_id):
		var info := _tab_info(tab_id)
		var tab: MenuTab = load(info.script).new()
		tab.name = tab_id.capitalize() + "Tab"
		tab.menu = self
		tab.visible = tab_id == current and is_open
		_content.add_child(tab)
		_tabs[tab_id] = tab
	return _tabs[tab_id]


func _tab_info(tab_id: String) -> Dictionary:
	for t in TABS:
		if t.id == tab_id:
			return t
	return {}


# --- Refresh ----------------------------------------------------------------

## PlayerData often changes several things at once (equip = equipment +
## items + stats); fold them into one refresh at the end of the frame.
func _on_data_changed(section: String) -> void:
	_dirty[section] = true
	if is_open and section == "equipment":
		UiSfx.play("equip")
	if not _flush_queued:
		_flush_queued = true
		_flush_changes.call_deferred()


func _flush_changes() -> void:
	_flush_queued = false
	var sections := _dirty
	_dirty = {}
	if not is_inside_tree():
		return
	if sections.has("equipment") or sections.has("all"):
		_sync_gear()
	PlayerData.save(false)   # keep SaveGame.extra current; disk on close
	if not is_open:
		return
	_refresh_header()
	if _tabs.has(current):
		_tabs[current].refresh()


func _refresh_header() -> void:
	var info := ClassCatalog.get_info(PlayerChoice.class_id)
	_name_label.text = PlayerChoice.display_name().to_upper()
	_name_label.add_theme_color_override("font_color", UiTheme.C.ivory)
	var worn := Chronicle.title_text()
	_level_label.text = "Level %d   ·   %s%s" % [PlayerData.level, info.get("element", "") if PlayerChoice.char_name == "" else info.get("name", ""), "   ·   " + worn if worn != "" else ""]
	_xp_bar.max_value = PlayerData.xp_to_next()
	_xp_bar.value = PlayerData.xp
	_xp_bar.tooltip_text = "%d / %d experience" % [PlayerData.xp, PlayerData.xp_to_next()]
	for c in _gold_box.get_children():
		c.queue_free()
	_gold_box.add_child(UiTheme.gold_amount(PlayerData.gold, 19))
	_place_label.text = _where_am_i()
	for c in _brief.get_children():
		c.queue_free()
	_brief.add_child(UiTheme.gold_amount(PlayerData.gold, 17))
	_brief.add_child(UiTheme.label("Level %d" % PlayerData.level, "Caption"))


## For pages that change what the header shows (the Chronicle's title).
func refresh_header() -> void:
	_refresh_header()


func _where_am_i() -> String:
	var scene := get_tree().current_scene
	if scene and scene.scene_file_path == BeyondTravel.BEYOND_SCENE:
		return "Beyond the Wall"
	return "The Outpost  ·  Safe zone"


var _hints_for_pad := false

func _refresh_hints() -> void:
	_hints_for_pad = Controls.on_pad
	for c in _hint_box.get_children():
		c.queue_free()
	var list: Array = []
	if _tabs.has(current):
		list = _tabs[current].hints()
	list.append(["{pages}", "Page"])
	list.append(["{close}", _tabs[current].back_word() if _tabs.has(current) else "Close"])
	for h in list:
		_hint_box.add_child(UiTheme.key_hint(h[0], h[1]))


var _marker_tween: Tween

func _move_marker(animate: bool) -> void:
	if not _tab_buttons.has(current) or _tab_marker == null:
		return
	var b: Button = _tab_buttons[current]
	if b.size.x <= 0.0:
		return
	var rule := _tab_marker as Rule
	var under := func() -> float:
		return (rule.get_global_transform().affine_inverse() * (b.get_global_transform() * (b.size * 0.5))).x
	if _marker_tween:
		_marker_tween.kill()
	if animate:
		# (looked up as it goes: the bar may still be finding its place)
		var from := rule.marker_x
		_marker_tween = create_tween().set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
		_marker_tween.tween_method(func(t: float) -> void: rule.marker_x = lerpf(from, under.call(), t), 0.0, 1.0, 0.28)
	else:
		rule.marker_x = under.call()


## The gold rule under the tab bar. Fades at both ends; a diamond marks the
## open tab.
class Rule extends Control:
	var marker_x := -1.0:
		set(v):
			marker_x = v
			queue_redraw()

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var y := size.y * 0.5
		var gold: Color = UiTheme.C.gold
		var n := 48
		for i in n:
			var a := float(i) / n
			var b := float(i + 1) / n
			var alpha := 0.5 * sin(PI * (a + b) * 0.5)
			draw_line(Vector2(a * size.x, y), Vector2(b * size.x, y), Color(gold, alpha), 1.0)
		if marker_x >= 0.0:
			UiTheme.draw_diamond(self, Vector2(marker_x, y), 5.0, UiTheme.C.ink)
			UiTheme.draw_diamond(self, Vector2(marker_x, y), 5.0, UiTheme.C.gold_bright, false, 1.2)
			UiTheme.draw_diamond(self, Vector2(marker_x, y), 2.2, UiTheme.C.gold_bright)
