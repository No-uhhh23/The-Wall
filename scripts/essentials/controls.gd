class_name Controls
extends RefCounted
## Every rebindable action, its default keyboard/mouse keys and its gamepad
## buttons, plus the logic that writes them into the InputMap.
##
## The game's scripts each add their own actions only when they are missing
## (main.gd, beyond.gd, PlayerCombatInput, GameMenu, Journey). Controls.apply()
## runs after them (Essentials calls it when a scene is ready and when a
## binding changes): it creates anything still missing with the same defaults,
## gives every gameplay action its gamepad buttons, and swaps in the
## keyboard/mouse binding the player chose in the Key bindings screen.
##
## A binding is stored as a small dictionary:
##   {"type": "key", "code": KEY_E}            (physical keycode)
##   {"type": "mouse", "button": MOUSE_BUTTON_LEFT}

## [action, label, section, default keys/mouse, gamepad]
## Gamepad entries: int = button, "+axis"/"-axis" strings = stick or trigger.
const ACTIONS := [
	["move_forward", "Move forward", "Moving", [["key", KEY_W], ["key", KEY_UP]], ["-ly"]],
	["move_back", "Move back", "Moving", [["key", KEY_S], ["key", KEY_DOWN]], ["+ly"]],
	["move_left", "Move left", "Moving", [["key", KEY_A], ["key", KEY_LEFT]], ["-lx"]],
	["move_right", "Move right", "Moving", [["key", KEY_D], ["key", KEY_RIGHT]], ["+lx"]],
	["jump", "Jump", "Moving", [["key", KEY_SPACE]], [JOY_BUTTON_A]],
	["sprint", "Sprint", "Moving", [["key", KEY_SHIFT]], [JOY_BUTTON_LEFT_STICK]],
	["call_mount", "Whistle for your mount, or stroke it", "Moving", [["key", KEY_H]], []],
	["interact", "Talk / use", "Moving", [["key", KEY_E]], [JOY_BUTTON_Y]],
	["attack", "Attack (hold: heavy)", "Fighting", [["mouse", MOUSE_BUTTON_LEFT]], [JOY_BUTTON_RIGHT_SHOULDER, "+rt"]],
	["block", "Block / parry / aim", "Fighting", [["mouse", MOUSE_BUTTON_RIGHT]], ["+lt"]],
	["dodge", "Dodge roll", "Fighting", [["key", KEY_CTRL], ["key", KEY_C]], [JOY_BUTTON_B]],
	["aim_view", "Aim view: shoulder / first person", "Fighting", [["key", KEY_V]], []],
	["lock_on", "Lock on / let go", "Fighting", [["key", KEY_Q], ["mouse", MOUSE_BUTTON_MIDDLE]], [JOY_BUTTON_RIGHT_STICK]],
	["lock_prev", "Locked on: target to the left", "Fighting", [["mouse", MOUSE_BUTTON_WHEEL_UP]], ["-rx"]],
	["lock_next", "Locked on: target to the right", "Fighting", [["mouse", MOUSE_BUTTON_WHEEL_DOWN]], ["+rx"]],
	["quick_heal", "Use the quick slot (potion)", "Fighting", [["key", KEY_5], ["key", KEY_R]], [JOY_BUTTON_DPAD_UP]],
	["quick_next", "Next potion in the quick slot", "Fighting", [["key", KEY_F]], []],
	["skill_1", "Ability 1", "Fighting", [["key", KEY_1]], []],
	["skill_2", "Ability 2", "Fighting", [["key", KEY_2]], []],
	["skill_3", "Ability 3", "Fighting", [["key", KEY_3]], []],
	["skill_4", "Ability 4", "Fighting", [["key", KEY_4]], []],
	["swap_weapon", "Next weapon", "Fighting", [["key", KEY_X]], [JOY_BUTTON_DPAD_RIGHT]],
	["weapon_slot_1", "Weapon slot I", "Fighting", [["key", KEY_6]], []],
	["weapon_slot_2", "Weapon slot II", "Fighting", [["key", KEY_7]], []],
	["weapon_slot_3", "Weapon slot III", "Fighting", [["key", KEY_8]], []],
	["weapon_slot_4", "Weapon slot IV", "Fighting", [["key", KEY_9]], []],
	["loot_pickup", "Take a pack", "Fighting", [["key", KEY_E]], [JOY_BUTTON_Y]],
	["duel_challenge", "Challenge to a duel", "Duels", [["key", KEY_G]], [JOY_BUTTON_X]],
	["duel_accept", "Accept a duel", "Duels", [["key", KEY_Y]], [JOY_BUTTON_DPAD_LEFT]],
	["duel_decline", "Decline a duel", "Duels", [["key", KEY_N]], [JOY_BUTTON_DPAD_RIGHT]],
	["mark_spot", "Mark a spot on the compass", "Finding your way", [["key", KEY_T]], [JOY_BUTTON_DPAD_DOWN]],
	["toggle_quests", "Hide / show quests", "Finding your way", [["key", KEY_Z]], [JOY_BUTTON_DPAD_LEFT]],
	["songbook", "Change the music", "Finding your way", [["key", KEY_B]], []],
	["photo_mode", "Photo mode", "Finding your way", [["key", KEY_P]], []],
	["menu_creatures", "Creatures", "Menus", [["key", KEY_L]], []],
	["menu_inventory", "Inventory", "Menus", [["key", KEY_TAB], ["key", KEY_I]], [JOY_BUTTON_BACK]],
	["menu_quests", "Quests", "Menus", [["key", KEY_J]], []],
	["menu_skills", "Skills", "Menus", [["key", KEY_K]], []],
	["menu_map", "Map", "Menus", [["key", KEY_M]], []],
	["menu_friends", "Friends", "Menus", [["key", KEY_O]], []],
	["menu_chronicle", "Chronicle (deeds and ledger)", "Menus", [["key", KEY_U]], []],
]

## Gamepad-only actions (not shown in the rebinding list).
const PAD_ONLY := {
	"look_left": ["-rx"], "look_right": ["+rx"], "look_up": ["-ry"], "look_down": ["+ry"],
}

## Pressed while LB is held (Essentials sends the action; the button alone keeps its own job).
const HOLD := JOY_BUTTON_LEFT_SHOULDER
const HELD := {JOY_BUTTON_A: "skill_1", JOY_BUTTON_B: "skill_2", JOY_BUTTON_X: "skill_3", JOY_BUTTON_Y: "skill_4",
		JOY_BUTTON_DPAD_UP: "call_mount", JOY_BUTTON_DPAD_DOWN: "songbook", JOY_BUTTON_DPAD_LEFT: "aim_view", JOY_BUTTON_DPAD_RIGHT: "quick_next"}

## Picks and leaves in every menu. The engine only gives these to the keyboard.
const PAD_UI := {"ui_accept": [JOY_BUTTON_A], "ui_cancel": [JOY_BUTTON_B]}

## Actions that move the player: deadzone for sticks.
const DEADZONE := 0.22

const AXES := {"lx": JOY_AXIS_LEFT_X, "ly": JOY_AXIS_LEFT_Y, "rx": JOY_AXIS_RIGHT_X,
		"ry": JOY_AXIS_RIGHT_Y, "lt": JOY_AXIS_TRIGGER_LEFT, "rt": JOY_AXIS_TRIGGER_RIGHT}


static func info(action: String) -> Array:
	for a in ACTIONS:
		if a[0] == action:
			return a
	return []


## Writes defaults, gamepad buttons and the player's own bindings into the
## InputMap. Safe to call any number of times.
static func apply() -> void:
	var custom := EssentialsSettings.bindings()
	for a in ACTIONS:
		var action: String = a[0]
		if not InputMap.has_action(action):
			InputMap.add_action(action, DEADZONE if action.begins_with("move_") else 0.5)
			for d in a[3]:
				InputMap.action_add_event(action, _event({"type": d[0], "code": d[1], "button": d[1]}))
		if custom.has(action) and custom[action] is Array and not (custom[action] as Array).is_empty():
			_replace_desktop_events(action, custom[action])
		_ensure_pad(action, a[4])
	for action in PAD_ONLY:
		if not InputMap.has_action(action):
			InputMap.add_action(action, DEADZONE)
		_ensure_pad(action, PAD_ONLY[action])
	for action in PAD_UI:
		_ensure_pad(action, PAD_UI[action])


## The binding the player sees for an action (first keyboard/mouse event).
static func binding_text(action: String) -> String:
	if not InputMap.has_action(action):
		var a := info(action)
		if a.is_empty() or a[3].is_empty():
			return "-"
		var d: Array = a[3][0]
		return event_text(_event({"type": d[0], "code": d[1], "button": d[1]}))
	var names: Array = []
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			names.append(event_text(ev))
	return " / ".join(names) if not names.is_empty() else "-"


static func pad_text(action: String) -> String:
	var a := info(action)
	var pad: Array = a[4] if not a.is_empty() else PAD_ONLY.get(action, [])
	var names: Array = []
	for p in pad:
		names.append(_pad_name(p))
	for b in HELD:
		if HELD[b] == action:
			names.append("%s + %s" % [_pad_name(HOLD), _pad_name(b)])
	return " / ".join(names) if not names.is_empty() else ""


## True while the last thing the player touched was a controller. Essentials
## tells it about every input (heard).
static var on_pad := false
static var pad := -1               # which one
const FIXED := {"{look}": ["Mouse", "Right stick"], "{menu}": ["Esc", "Menu"], "{favorite}": ["F", "Y"], "{zoom}": ["Wheel", "Left stick"], "{close}": ["Esc", "B"],
		"{pages}": ["Q / E", "LB / RB"], "{page_back}": ["Q", "LB"], "{page_on}": ["E", "RB"],
		"{move_one}": ["Click", "A"], "{move_all}": ["Shift / right-click", "X"], "{Click}": ["Click", "Press A"], "{click}": ["click", "choose"], "{pick}": ["Enter", "A"], "{whole}": ["Shift", "X"], "{skip}": ["Tab", "View"], "{any}": ["any key", "any button"], "{up_down}": ["↑ ↓", "D-pad"]}
const FOLLOWS := &"key_words"      # labels that rewrite themselves (say)


## Notes which device the player is using. True when that just changed.
static func heard(ev: InputEvent) -> bool:
	var was := on_pad
	if ev is InputEventJoypadButton:
		on_pad = true
		pad = ev.device
	elif ev is InputEventJoypadMotion:
		if absf(ev.axis_value) > 0.5:
			on_pad = true
			pad = ev.device
	elif ev is InputEventKey or ev is InputEventMouseButton:
		on_pad = false
	elif ev is InputEventMouseMotion:
		if ev.relative.length_squared() > 9.0:     # a nudged desk doesn't count
			on_pad = false
	return on_pad != was


## True for a press that leaves a menu: Esc, or B or Menu on a controller.
static func leaves(ev: InputEvent) -> bool:
	return (ev is InputEventKey and ev.pressed and not ev.echo and ev.physical_keycode == KEY_ESCAPE) \
			or (ev is InputEventJoypadButton and ev.pressed and ev.button_index in [JOY_BUTTON_B, JOY_BUTTON_START])


## A press that already did something (ended a talk, used an ability) must not make the player jump as well.
static var _spent := -10


static func spend() -> void:
	_spent = Engine.get_physics_frames()


static func is_spent() -> bool:
	return Engine.get_physics_frames() - _spent <= 1


## The one key or button to show for an action right now: the controller's while
## the player is on one (and it has a button for that), else the key they bound.
static func key(action: String) -> String:
	if on_pad:
		var b := pad_text(action).get_slice(" / ", 0)
		if b != "":
			return b
	return binding_text(action).get_slice(" / ", 0)


## Fills every {action} in a text with its key. {move} and the FIXED ones work too.
static func fill(text: String) -> String:
	if not text.contains("{"):
		return text
	for a in ACTIONS:
		var k := "{%s}" % a[0]
		if text.contains(k):
			text = text.replace(k, key(a[0]))
	if text.contains("{move}"):
		var ways: Array = ["move_forward", "move_left", "move_back", "move_right"].map(key)
		var short := ways.all(func(w: String) -> bool: return w.length() == 1)
		text = text.replace("{move}", ways[0] if on_pad else ("" if short else ", ").join(ways))
	text = text.replace("{menu_keys}", _menu_keys())
	for w: String in FIXED:
		text = text.replace(w, FIXED[w][int(on_pad)])
	return text


## True if every {action} in a text has a key or button to show.
static func can_say(text: String) -> bool:
	return ACTIONS.all(func(a: Array) -> bool: return not text.contains("{%s}" % a[0]) or not key(a[0]) in ["", "-"])


## "Tab opens your pack. J for quests, ..." with whatever has a key; on a controller the
## pages are turned from the pack.
static func _menu_keys() -> String:
	if on_pad:
		return "%s opens your pack, and %s turns to quests, skills, the map and friends." % [key("menu_inventory"), FIXED["{pages}"][1]]
	var more: Array = []
	for m: Array in [["menu_quests", "quests"], ["menu_skills", "skills"], ["menu_map", "the map"], ["menu_friends", "friends"]]:
		if key(m[0]) != "-":
			more.append("%s for %s" % [key(m[0]), m[1]])
	var pack := "%s opens your pack." % key("menu_inventory") if key("menu_inventory") != "-" else ""
	return " ".join([pack, ", ".join(more) + "." if not more.is_empty() else ""]).strip_edges()


## Puts a text with {action} keys on a label that stays up, and keeps it right when
## the player rebinds a key or picks up a controller.
static func say(label: Label, text: String) -> void:
	say_on(label, text)


## The same for a button.
static func say_on(label: Control, text: String) -> void:
	label.set_meta(FOLLOWS, text)
	label.add_to_group(FOLLOWS)
	label.text = fill(text)


static func refresh(tree: SceneTree) -> void:
	for l in tree.get_nodes_in_group(FOLLOWS):
		l.text = fill(l.get_meta(FOLLOWS))


## What is printed on keys that the engine names in its own way.
const PRINTED := {KEY_KP_MULTIPLY: "Num *", KEY_KP_DIVIDE: "Num /", KEY_KP_SUBTRACT: "Num -", KEY_KP_ADD: "Num +",
	KEY_KP_PERIOD: "Num .", KEY_KP_ENTER: "Num Enter", KEY_PAGEUP: "Page Up", KEY_PAGEDOWN: "Page Down"}


static func event_text(ev: InputEvent) -> String:
	if ev is InputEventKey:
		var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
		if PRINTED.has(code):
			return PRINTED[code]
		if code >= KEY_KP_0 and code <= KEY_KP_9:
			return "Num %d" % (code - KEY_KP_0)
		var shown := DisplayServer.keyboard_get_label_from_physical(code) if DisplayServer.get_name() != "headless" else code
		var s := OS.get_keycode_string(shown if shown != 0 else code)
		return s if s != "" else "?"
	if ev is InputEventMouseButton:
		match ev.button_index:
			MOUSE_BUTTON_LEFT: return "Left mouse"
			MOUSE_BUTTON_RIGHT: return "Right mouse"
			MOUSE_BUTTON_MIDDLE: return "Middle mouse"
			MOUSE_BUTTON_XBUTTON1: return "Mouse 4"
			MOUSE_BUTTON_XBUTTON2: return "Mouse 5"
			MOUSE_BUTTON_WHEEL_UP: return "Wheel up"
			MOUSE_BUTTON_WHEEL_DOWN: return "Wheel down"
		return "Mouse %d" % ev.button_index
	return "?"


## Stores a new keyboard/mouse binding (replacing the old one) and applies it.
static func rebind(action: String, ev: InputEvent) -> void:
	var d := to_dict(ev)
	if d.is_empty():
		return
	var b := EssentialsSettings.bindings().duplicate(true)
	b[action] = [d]
	EssentialsSettings.set_bindings(b)
	apply()
	refresh(Engine.get_main_loop() as SceneTree)
	EssentialsSettings.save()


## Back to the original keys for every action.
static func reset_all() -> void:
	EssentialsSettings.set_bindings({})
	for a in ACTIONS:
		var defaults: Array = []
		for d in a[3]:
			defaults.append({"type": d[0], "code": d[1], "button": d[1]})
		if InputMap.has_action(a[0]):
			_replace_desktop_events(a[0], defaults)
	refresh(Engine.get_main_loop() as SceneTree)
	EssentialsSettings.save()


## Other actions whose keyboard/mouse binding is the same as `ev`.
static func conflicts(action: String, ev: InputEvent) -> Array:
	var out: Array = []
	var sec: String = info(action)[2] if not info(action).is_empty() else ""
	for a in ACTIONS:
		if a[0] == action or not InputMap.has_action(a[0]):
			continue
		# Menus only listen while a menu is open, so they may share keys with play.
		if (sec == "Menus") != (a[2] == "Menus"):
			continue
		# E is both "talk" and "take a pack" on purpose.
		if [action, a[0]].has("interact") and [action, a[0]].has("loot_pickup"):
			continue
		for e in InputMap.action_get_events(a[0]):
			if _same(e, ev):
				out.append(a[1])
				break
	return out


static func to_dict(ev: InputEvent) -> Dictionary:
	if ev is InputEventKey:
		var code: int = ev.physical_keycode if ev.physical_keycode != 0 else ev.keycode
		return {"type": "key", "code": code}
	if ev is InputEventMouseButton:
		return {"type": "mouse", "button": ev.button_index}
	return {}


static func _same(a: InputEvent, b: InputEvent) -> bool:
	var da := to_dict(a)
	var db := to_dict(b)
	return not da.is_empty() and da == db


static func _event(d: Dictionary) -> InputEvent:
	if d.get("type", "") == "mouse":
		var mb := InputEventMouseButton.new()
		mb.button_index = int(d.get("button", d.get("code", 1)))
		return mb
	var k := InputEventKey.new()
	k.physical_keycode = int(d.get("code", 0))
	return k


static func _replace_desktop_events(action: String, list: Array) -> void:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey or ev is InputEventMouseButton:
			InputMap.action_erase_event(action, ev)
	for d in list:
		if d is Dictionary:
			InputMap.action_add_event(action, _event(d))


static func _ensure_pad(action: String, pad: Array) -> void:
	for p in pad:
		var ev: InputEvent
		if p is String:
			var m := InputEventJoypadMotion.new()
			m.axis = AXES[p.substr(1)]
			m.axis_value = -1.0 if p.begins_with("-") else 1.0
			ev = m
		else:
			var b := InputEventJoypadButton.new()
			b.button_index = int(p)
			ev = b
		ev.device = -1   # any controller
		var have := false
		for e in InputMap.action_get_events(action):
			if e is InputEventJoypadButton and ev is InputEventJoypadButton and e.button_index == ev.button_index:
				have = true
			elif e is InputEventJoypadMotion and ev is InputEventJoypadMotion and e.axis == ev.axis and signf(e.axis_value) == signf(ev.axis_value):
				have = true
		if not have:
			InputMap.action_add_event(action, ev)


static func _pad_name(p: Variant) -> String:
	if p is String:
		return {"-ly": "Left stick", "+ly": "Left stick", "-lx": "Left stick", "+lx": "Left stick",
			"-rx": "Right stick", "+rx": "Right stick", "-ry": "Right stick", "+ry": "Right stick",
			"+lt": "LT", "+rt": "RT"}.get(p, p)
	match int(p):
		JOY_BUTTON_A: return "A"
		JOY_BUTTON_B: return "B"
		JOY_BUTTON_X: return "X"
		JOY_BUTTON_Y: return "Y"
		JOY_BUTTON_LEFT_SHOULDER: return "LB"
		JOY_BUTTON_RIGHT_SHOULDER: return "RB"
		JOY_BUTTON_LEFT_STICK: return "L3"
		JOY_BUTTON_RIGHT_STICK: return "R3"
		JOY_BUTTON_BACK: return "View"
		JOY_BUTTON_START: return "Menu"
		JOY_BUTTON_DPAD_UP: return "D-pad up"
		JOY_BUTTON_DPAD_DOWN: return "D-pad down"
		JOY_BUTTON_DPAD_LEFT: return "D-pad left"
		JOY_BUTTON_DPAD_RIGHT: return "D-pad right"
	return "Button %d" % int(p)
