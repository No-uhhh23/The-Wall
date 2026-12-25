extends CanvasLayer
## Wallbones: dice with the regulars at The Ledge tavern (a gold sink and a
## breather between trips, the kind of tavern game players of the genre love).
## Five bone dice each. Both roll; you pick dice to throw again (once), then
## your opponent does; the better hand takes the stake. Ties hand stakes back.
## Hands, best first: Five alike, Four alike, Full house, Run (1-5 or 2-6),
## Three alike, Two pairs, Pair, Nothing (highest dice decide ties).
## Opened from the tavern (WallbonesTable.setup). Net winnings: Chronicle
## stat "dice_won" (may go negative); wins: "dice_games"; deed at 10 wins.

signal closed

const STAKES := [5, 20, 50]
const RIVALS := [
	["Old Wick", "plays slow and grins at every throw", 0.0],
	["Mags Pellow", "throws hard and keeps her pairs", 0.15],
	["Corin the Sly", "has never once looked surprised", 0.3],
]
const HAND_NAMES := ["Nothing", "Pair", "Two pairs", "Three alike", "Run", "Full house", "Four alike", "Five alike"]

var is_open := false
var _stake := 0
var _rival: Array = RIVALS[0]
var _mine: Array = [1, 1, 1, 1, 1]
var _theirs: Array = [1, 1, 1, 1, 1]
var _marked: Array = [false, false, false, false, false]
var _phase := "stake"   # stake, choose, done
var _rng := RandomNumberGenerator.new()

var _root: Control
var _info: Label
var _their_row: HBoxContainer
var _my_row: HBoxContainer
var _their_hand: Label
var _my_hand: Label
var _buttons: HBoxContainer
var _controller: Node
var _saved_mouse := Input.MOUSE_MODE_CAPTURED


func _ready() -> void:
	layer = 52
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_to_group("modal_ui")
	_rng.randomize()
	_build()
	_root.visible = false


# --- Scoring -------------------------------------------------------------------------

## [rank, tiebreak values...] (bigger is better, compare in order).
static func score(dice: Array) -> Array:
	var counts := {}
	for d in dice:
		counts[d] = int(counts.get(d, 0)) + 1
	var groups: Array = []   # [count, face]
	for f in counts:
		groups.append([counts[f], f])
	groups.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and a[1] > b[1]))
	var sorted := dice.duplicate()
	sorted.sort()
	var rank := 0
	if groups[0][0] == 5:
		rank = 7
	elif groups[0][0] == 4:
		rank = 6
	elif groups[0][0] == 3 and groups[1][0] == 2:
		rank = 5
	elif sorted == [1, 2, 3, 4, 5] or sorted == [2, 3, 4, 5, 6]:
		rank = 4
	elif groups[0][0] == 3:
		rank = 3
	elif groups[0][0] == 2 and groups[1][0] == 2:
		rank = 2
	elif groups[0][0] == 2:
		rank = 1
	var out := [rank]
	for g in groups:
		out.append(g[1])
	return out


## 1 = a wins, -1 = b wins, 0 = tie.
static func compare(a: Array, b: Array) -> int:
	var sa := score(a)
	var sb := score(b)
	for i in mini(sa.size(), sb.size()):
		if sa[i] != sb[i]:
			return 1 if sa[i] > sb[i] else -1
	return 0


## Which dice the opponent throws again: keeps anything in a group (and a
## near-run), throws the rest. A bolder rival sometimes chases a bigger hand.
static func rival_rerolls(dice: Array, boldness: float, rng: RandomNumberGenerator) -> Array:
	var counts := {}
	for d in dice:
		counts[d] = int(counts.get(d, 0)) + 1
	var s := score(dice)
	var out: Array = []
	if s[0] >= 4 and s[0] != 6:
		return [false, false, false, false, false]   # run, full house, five alike: stand
	for d in dice:
		out.append(int(counts[d]) < 2)
	if s[0] == 0:
		# nothing: keep the four that could make a run, throw the odd one
		# five different faces and no run: both 1 and 6 are there, so throwing
		# either one again chases a run
		var drop := 1 if rng.randf() < 0.5 else 6
		out = []
		for d in dice:
			out.append(d == drop)
	elif s[0] == 2 and rng.randf() < boldness:
		# two pairs: a bold rival throws the lower pair at a full house
		for i in dice.size():
			out[i] = dice[i] != s[1] and dice[i] != s[2]
	return out


# --- Flow -----------------------------------------------------------------------------

func open() -> void:
	if is_open:
		return
	is_open = true
	_rival = RIVALS[_rng.randi() % RIVALS.size()]
	(_their_hand.get_parent().get_child(0) as Label).text = String(_rival[0]).to_upper()
	_saved_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hold_player(true)
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.25)
	UiSfx.play("open")
	_to_stake("%s %s. \"Fancy a throw of the bones?\"" % [_rival[0], _rival[1]])


func close() -> void:
	if not is_open:
		return
	is_open = false
	Input.mouse_mode = _saved_mouse
	_hold_player(false)
	UiSfx.play("close")
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func(): _root.visible = is_open)
	PlayerData.save(false)
	closed.emit()


func _to_stake(text: String) -> void:
	_phase = "stake"
	_info.text = text
	_clear_buttons()
	for s in STAKES:
		var b := UiTheme.button("Stake %d gold" % s, "PrimaryButton" if s == STAKES[0] else "")
		b.disabled = PlayerData.gold < s
		b.pressed.connect(_start.bind(s))
		_buttons.add_child(b)
	var leave := UiTheme.button("Leave the table", "GhostButton")
	leave.pressed.connect(close)
	_buttons.add_child(leave)


func _start(stake: int) -> void:
	if not PlayerData.spend_gold(stake):
		return
	_stake = stake
	_marked = [false, false, false, false, false]
	_mine = _roll_all()
	_theirs = _roll_all()
	_clear_buttons()
	await _tumble(true, true)
	_phase = "choose"
	_info.text = "Click the dice you want to throw again, then throw. Or stand."
	var throw := UiTheme.button("Throw marked", "PrimaryButton")
	throw.pressed.connect(_finish.bind(true))
	_buttons.add_child(throw)
	var stand := UiTheme.button("Stand", "")
	stand.pressed.connect(_finish.bind(false))
	_buttons.add_child(stand)
	_show()


func _finish(reroll: bool) -> void:
	if _phase != "choose":
		return
	_phase = "rolling"
	_clear_buttons()
	if reroll and _marked.has(true):
		for i in 5:
			if _marked[i]:
				_mine[i] = _rng.randi_range(1, 6)
		await _tumble(true, false, _marked)
	_marked = [false, false, false, false, false]
	var theirs_re := rival_rerolls(_theirs, float(_rival[2]), _rng)
	if theirs_re.has(true):
		_info.text = "%s throws again..." % _rival[0]
		for i in 5:
			if theirs_re[i]:
				_theirs[i] = _rng.randi_range(1, 6)
		await _tumble(false, true, theirs_re)
	var r := compare(_mine, _theirs)
	var won := 0
	if r > 0:
		won = _stake
		PlayerData.add_gold(_stake * 2)
		Chronicle.add("dice_games")
		if Chronicle.stat("dice_games") >= 10:
			Chronicle.award("bones")
		UiSfx.play("coin")
		_info.text = "You win %d gold. %s" % [_stake, _rival[0] + " pushes the coins over with a sigh."]
	elif r < 0:
		won = -_stake
		UiSfx.play("deny")
		_info.text = "%s takes the pot. \"Again?\"" % _rival[0]
	else:
		PlayerData.add_gold(_stake, false)
		_info.text = "A tie. Stakes go back to their owners."
	Chronicle.add("dice_won", won)
	_phase = "done"
	_show()
	_clear_buttons()
	var again := UiTheme.button("Another round", "PrimaryButton")
	again.pressed.connect(func(): _to_stake("Same table, fresh bones."))
	_buttons.add_child(again)
	var leave := UiTheme.button("Leave the table", "GhostButton")
	leave.pressed.connect(close)
	_buttons.add_child(leave)


func _roll_all() -> Array:
	var a: Array = []
	for i in 5:
		a.append(_rng.randi_range(1, 6))
	return a


## Shows dice flickering through faces before they settle.
func _tumble(mine: bool, theirs: bool, which: Array = [true, true, true, true, true]) -> void:
	var keep_m := _mine.duplicate()
	var keep_t := _theirs.duplicate()
	for step in 9:
		for i in 5:
			if mine and which[i]:
				_mine[i] = _rng.randi_range(1, 6)
			if theirs and which[i]:
				_theirs[i] = _rng.randi_range(1, 6)
		_show(true)
		UiSfx.play("hover", 0.7 + step * 0.05)
		await get_tree().create_timer(0.05 + step * 0.012).timeout
		if not is_inside_tree():
			return
	_mine = keep_m
	_theirs = keep_t
	UiSfx.play("click", 0.8)


func _show(rolling := false) -> void:
	_fill_row(_my_row, _mine, true)
	_fill_row(_their_row, _theirs, false)
	_my_hand.text = "" if rolling else HAND_NAMES[score(_mine)[0]]
	_their_hand.text = "" if rolling else HAND_NAMES[score(_theirs)[0]]


func _fill_row(row: HBoxContainer, dice: Array, mine: bool) -> void:
	while row.get_child_count() < 5:
		var d := _Die.new()
		d.custom_minimum_size = Vector2(74, 74)
		d.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if mine else Control.CURSOR_ARROW
		if mine:
			d.gui_input.connect(_on_die_input.bind(row.get_child_count()))
			d.focus_mode = Control.FOCUS_ALL
			d.focus_entered.connect(d.queue_redraw)
			d.focus_exited.connect(d.queue_redraw)
		row.add_child(d)
	for i in 5:
		var d := row.get_child(i) as _Die
		d.face = dice[i]
		d.marked = mine and _marked[i]
		d.queue_redraw()


func _on_die_input(event: InputEvent, i: int) -> void:
	if _phase != "choose":
		return
	if (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT) or event.is_action_pressed("ui_accept"):
		_marked[i] = not _marked[i]
		UiSfx.play("click", 1.2 if _marked[i] else 0.9)
		_show()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if Controls.leaves(event):
		if _phase in ["stake", "done"]:
			close()
		get_viewport().set_input_as_handled()
	elif _phase == "choose" and event is InputEventKey and event.pressed and not event.echo and event.physical_keycode >= KEY_1 and event.physical_keycode <= KEY_5:
		var i: int = event.physical_keycode - KEY_1
		_marked[i] = not _marked[i]
		_show()
		get_viewport().set_input_as_handled()


func _hold_player(hold: bool) -> void:
	if _controller == null or not is_instance_valid(_controller):
		var scene := get_tree().current_scene
		_controller = scene.find_child("PlayerController", true, false) if scene else null
	if _controller == null:
		return
	_controller.process_mode = Node.PROCESS_MODE_DISABLED if hold else Node.PROCESS_MODE_INHERIT
	var body = _controller.get_parent()
	if hold and body and "move_intent" in body:
		body.move_intent = Vector3.ZERO


func _clear_buttons() -> void:
	for c in _buttons.get_children():
		c.queue_free()


# --- Look -----------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.015, 0.03, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var card := UiTheme.panel("Card")
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(560, 0)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(card)
	var v := UiTheme.vbox(10)
	card.add_child(v)
	var t := UiTheme.label("WALLBONES", "Heading")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	v.add_child(t)
	var rules := UiTheme.label("Five bones each. Throw any of yours once more. Best hand takes the pot.", "Muted", true)
	rules.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rules.add_theme_font_size_override("font_size", 14)
	v.add_child(rules)
	v.add_child(UiTheme.divider(false))
	_their_hand = _row_head(v, "THEIRS")
	_their_row = _dice_row(v)
	_my_hand = _row_head(v, "YOURS")
	_my_row = _dice_row(v)
	v.add_child(UiTheme.spacer(14))
	_info = UiTheme.label("", "Italic", true)
	_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_info.custom_minimum_size.y = 48
	v.add_child(_info)
	_buttons = UiTheme.hbox(10)
	_buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_buttons)


func _row_head(v: VBoxContainer, title: String) -> Label:
	var h := UiTheme.hbox(10)
	h.add_child(UiTheme.label(title, "Subheading"))
	h.add_child(UiTheme.spacer())
	var hand := UiTheme.label("", "")
	hand.add_theme_color_override("font_color", UiTheme.C.ivory)
	h.add_child(hand)
	v.add_child(h)
	return hand


func _dice_row(v: VBoxContainer) -> HBoxContainer:
	var r := UiTheme.hbox(12)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(r)
	return r


## One bone die, drawn: ivory face, dark pips, crimson ring when marked.
class _Die:
	extends Control
	var face := 1
	var marked := false
	const PIPS := {
		1: [Vector2(0.5, 0.5)], 2: [Vector2(0.27, 0.27), Vector2(0.73, 0.73)],
		3: [Vector2(0.25, 0.25), Vector2(0.5, 0.5), Vector2(0.75, 0.75)],
		4: [Vector2(0.27, 0.27), Vector2(0.73, 0.27), Vector2(0.27, 0.73), Vector2(0.73, 0.73)],
		5: [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.5, 0.5), Vector2(0.25, 0.75), Vector2(0.75, 0.75)],
		6: [Vector2(0.27, 0.22), Vector2(0.73, 0.22), Vector2(0.27, 0.5), Vector2(0.73, 0.5), Vector2(0.27, 0.78), Vector2(0.73, 0.78)],
	}

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size).grow(-4)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.93, 0.88, 0.76)
		sb.set_corner_radius_all(12)
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = 4
		sb.shadow_offset = Vector2(0, 3)
		if marked:
			sb.border_color = Color(0.80, 0.17, 0.20)
			sb.set_border_width_all(4)
		elif has_focus():
			sb.border_color = Color(0.93, 0.72, 0.30)
			sb.set_border_width_all(4)
		draw_style_box(sb, r)
		# a little worn shading, like old bone
		draw_rect(Rect2(r.position + Vector2(6, r.size.y * 0.62), Vector2(r.size.x - 12, r.size.y * 0.3)), Color(0.55, 0.45, 0.3, 0.12))
		for p in PIPS.get(face, []):
			draw_circle(r.position + p * r.size, r.size.x * 0.085, Color(0.16, 0.1, 0.08))
		if marked:
			draw_string(ThemeDB.fallback_font, r.position + Vector2(r.size.x * 0.5 - 18, r.size.y + 18), "throw", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(0.9, 0.4, 0.4))
