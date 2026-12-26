class_name EssentialsSettings
extends RefCounted
## Options for the genre essentials (accessibility, tips, autosave, music,
## controller look, key bindings), kept in their own file so GameSettings
## (the title screen's) stays untouched: user://essentials.cfg.
##
##     EssentialsSettings.get_value("ui_scale")
##     EssentialsSettings.set_value("colorblind", 2)    # applies live, emits changed
##     EssentialsSettings.save()

const PATH := "user://essentials.cfg"

const COLORBLIND_MODES := ["Off", "Protanopia (red-weak)", "Deuteranopia (green-weak)", "Tritanopia (blue-weak)"]

const DEFAULTS := {
	"ui_scale": 1.0,            # 0.8 .. 1.5, multiplies every 2D screen
	"text_contrast": false,      # darker plates behind HUD text
	"colorblind": 0,             # index into COLORBLIND_MODES
	"colorblind_strength": 1.0,
	"toggle_sprint": false,      # tap Shift / L3 instead of holding
	"toggle_block": false,       # tap RMB / LT instead of holding
	"tips": true,                # first-time tips
	"compass": true,
	"minimap": true,
	"bars_fade": false,          # health, stamina and ability bars leave when nothing happens (CalmFade)
	"quests_hidden": false,      # quest text and every quest marker put away (QuestCorner)
	"autosave_minutes": 3,       # 0 = off
	"dynamic_music": true,
	"songs_favorite": [],        # the outpost playlist, see Songbook
	"songs_off": [],
	"song_repeat": "",
	"stick_look_speed": 1.0,     # right stick camera speed multiplier
	"stick_invert_y": false,
	"vibration": true,
}

static var _values: Dictionary = {}
static var _bindings: Dictionary = {}    # action -> Array of event dicts (see Controls)
static var _by_hand: Array = []           # keys somebody has switched themselves
static var _loaded := false
static var _notifier := _Notifier.new()


class _Notifier:
	extends RefCounted
	signal changed(key: String, value: Variant)


static func changed() -> Signal:
	return _notifier.changed


static func get_value(key: String) -> Variant:
	_ensure_loaded()
	return _values.get(key, DEFAULTS.get(key))


## Set so by hand, not only so from the start.
static func chosen(key: String, to := true) -> bool:
	_ensure_loaded()
	return key in _by_hand and _values[key] == to


static func set_value(key: String, value: Variant) -> void:
	_ensure_loaded()
	if _values.get(key) != value and not key in _by_hand:
		_by_hand.append(key)
	_values[key] = value
	_notifier.changed.emit(key, value)


static func bindings() -> Dictionary:
	_ensure_loaded()
	return _bindings


static func set_bindings(b: Dictionary) -> void:
	_ensure_loaded()
	_bindings = b
	_notifier.changed.emit("bindings", b)


static func save() -> void:
	_ensure_loaded()
	var cf := ConfigFile.new()
	for k in _values:
		cf.set_value("options", k, _values[k])
	cf.set_value("hand", "keys", _by_hand)
	for a in _bindings:
		cf.set_value("bindings", a, _bindings[a])
	cf.save(PATH)


static func reset_to_defaults() -> void:
	_values = DEFAULTS.duplicate()
	_by_hand.clear()
	for k in _values:
		_notifier.changed.emit(k, _values[k])


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_values = DEFAULTS.duplicate()
	_bindings = {}
	_by_hand = []
	var cf := ConfigFile.new()
	if cf.load(PATH) != OK:
		return
	for k in DEFAULTS:
		var v: Variant = cf.get_value("options", k, DEFAULTS[k])
		if typeof(v) == typeof(DEFAULTS[k]) or (v is float and DEFAULTS[k] is int) or (v is int and DEFAULTS[k] is float):
			_values[k] = v
	var hand: Variant = cf.get_value("hand", "keys", [])
	if hand is Array:
		_by_hand = hand
	if cf.has_section("bindings"):
		for a in cf.get_section_keys("bindings"):
			var list: Variant = cf.get_value("bindings", a, [])
			if list is Array:
				_bindings[a] = list
