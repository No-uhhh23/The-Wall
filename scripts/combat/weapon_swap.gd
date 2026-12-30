class_name WeaponSwap
extends Node
## Changes between your weapon slots in the field: X for the next one, 6 to 9
## (or the d-pad, to the right) for a slot of your choice. Sits under the
## player's body; GameMenu adds it. The slots themselves are PlayerData's
## (switch_set), opened by harnesses (scripts/items/outfitting.gd).
##
## A change waits until your hands are free: pressed in the middle of a swing,
## a roll or a stagger, it comes right after. A crossbow put away unwound is
## still unwound when you take it out again.

signal switched(index: int)

const Outfitting := preload("res://scripts/items/outfitting.gd")
const KEYS := {"swap_weapon": KEY_X, "weapon_slot_1": KEY_6, "weapon_slot_2": KEY_7, "weapon_slot_3": KEY_8, "weapon_slot_4": KEY_9}
const WAIT := 1.6          # seconds a press is remembered while your hands are busy
const GAP := 0.3           # shortest time between two changes

var body: CharacterBody3D
var _want := -1
var _want_left := 0.0
var _gap := 0.0
var _unwound := {}         # weapon slot -> true: its crossbow has no bolt in
var _strip: WeaponStrip
var _offered := false      # a duel offer was open: the d-pad answers that instead


## The player's, made on first use.
static func of(player: Node) -> WeaponSwap:
	var s := player.get_node_or_null("WeaponSwap") as WeaponSwap
	if s == null:
		s = WeaponSwap.new()
		s.name = "WeaponSwap"
		player.add_child(s)
	return s


func _enter_tree() -> void:
	for action: String in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var ev := InputEventKey.new()
		ev.physical_keycode = KEYS[action]
		InputMap.action_add_event(action, ev)


func _ready() -> void:
	body = get_parent() as CharacterBody3D
	PlayerData.notifier.changed.connect(_on_data_changed)
	_show_strip()


func _on_data_changed(section: String) -> void:
	if section in ["equipment", "all"] and _strip:
		_strip.refresh()


## The row of weapons over your health, once there is more than one slot.
func _show_strip() -> void:
	var hud := body.find_child("CombatHud", true, false) if body else null
	if hud == null or hud.get_child_count() == 0:
		return
	_strip = WeaponStrip.new()
	hud.get_child(0).add_child(_strip)
	_strip.refresh()


func _unhandled_input(event: InputEvent) -> void:
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		return
	if event.is_action_pressed("swap_weapon"):
		if _offered and event is InputEventJoypadButton:
			return
		ask_next()
		get_viewport().set_input_as_handled()
		return
	for i in Outfitting.NUMERALS.size():
		if event.is_action_pressed("weapon_slot_%d" % (i + 1)):
			ask(i)
			get_viewport().set_input_as_handled()
			return


## The next slot with something in it.
func ask_next() -> void:
	var n := PlayerData.weapon_sets.size()
	var from := _want if _want >= 0 else PlayerData.active_set
	for k in range(1, n):
		var i := (from + k) % n
		if i == PlayerData.active_set or not PlayerData.hands_of(i).is_empty():
			_set_want(i)
			return
	if n < 2:
		_say("You have one weapon slot. %s sews harnesses that hold more." % Outfitting.keeper_text("arms"))
	else:
		_say("Your other weapon slots are empty. Fill them from your bag.")


func ask(index: int) -> void:
	if index >= Outfitting.weapon_slots():
		_say("Weapon slot %s is closed. %s sews harnesses that open it." % [Outfitting.NUMERALS[index], Outfitting.keeper_text("arms")])
	elif index != PlayerData.active_set and PlayerData.hands_of(index).is_empty():
		_say("Weapon slot %s is empty. Fill it from your bag." % Outfitting.NUMERALS[index])
	else:
		_set_want(index)


func _set_want(index: int) -> void:
	_want = -1 if index == PlayerData.active_set else index
	_want_left = WAIT
	if _strip:
		_strip.point_at(index)


func _process(delta: float) -> void:
	_gap -= delta
	_offered = not Combat.pending_offer_for(body).is_empty()
	if _want < 0:
		return
	_want_left -= delta
	var c := Combat.combatant_of(body)
	if _want_left <= 0.0 or c == null or c.is_dead():
		_want = -1
		if _strip:
			_strip.point_at(PlayerData.active_set)
		return
	if _gap <= 0.0 and not (c.sip and c.sip.busy()) and c.state in [Combatant.State.IDLE, Combatant.State.BLOCK, Combatant.State.RELOAD, Combatant.State.READY]:
		_switch(c)


func _switch(c: Combatant) -> void:
	var from := PlayerData.active_set
	var to := _want
	_want = -1
	_gap = GAP
	_unwound[from] = c.weapon != null and c.weapon.kind == "crossbow" and not c.loaded
	if c.state != Combatant.State.IDLE:
		c._set_state(Combatant.State.IDLE)
	if not PlayerData.switch_set(to):
		return
	GameMenu.sync_equipment(body)
	if c.weapon and c.weapon.kind == "crossbow" and _unwound.get(to, false):
		c.loaded = false       # the Combatant winds it as soon as it is idle
	if c.has_method("on_weapon_swap"):
		c.call("on_weapon_swap")
	if not c.arms_away():      # in the outpost it goes from sheath to sheath
		CombatSounds.play("draw", body.global_position + Vector3(0, 1.0, 0),
				{"weapon_type": PlayerData.item(StringName(str(PlayerData.equipment.get("main_hand", "")))).weapon_type})
	switched.emit(to)


func _say(text: String) -> void:
	UiSfx.play("deny")
	Notices.quick(text)
