extends Control
## The intro's first screen: a few lines over black, then the game world.
## GameFlow (start menu thread) sends a new game here after class select.
## Any key speeds it up; Tab skips the climb and starts at the top.

const GAME_SCENE := "res://scenes/main.tscn"

var _label: Label
var _hint: Label
var _skip := false
var _hurry := false


func _ready() -> void:
	Journey.reset_for_new_game()
	Journey.intro_pending = true
	Journey.skip_climb = false
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.03, 0.04)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_label = Label.new()
	_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.add_theme_font_size_override("font_size", 34)
	_label.add_theme_color_override("font_color", Color(0.93, 0.87, 0.76))
	_label.modulate.a = 0.0
	add_child(_label)
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.offset_left = -420
	_hint.offset_top = -50
	_hint.offset_right = -24
	_hint.offset_bottom = -20
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.text = "any key  faster      Tab  skip the climb"
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", Color(0.7, 0.62, 0.5, 0.6))
	add_child(_hint)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_play()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_TAB:
			_skip = true
		_hurry = true


func _play() -> void:
	for line in IntroLines.PROLOGUE:
		if _skip:
			break
		_hurry = false
		_label.text = line
		var tw := create_tween()
		tw.tween_property(_label, "modulate:a", 1.0, 1.0)
		await tw.finished
		var t := 0.0
		while t < 2.4 and not _hurry:
			await get_tree().process_frame
			if not is_inside_tree():   # left for the title meanwhile
				return
			t += get_process_delta_time()
		tw = create_tween()
		tw.tween_property(_label, "modulate:a", 0.0, 0.6 if not _hurry else 0.25)
		await tw.finished
	if not is_inside_tree():
		return
	Journey.skip_climb = _skip
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	LoadingScreen.go(get_tree(), GAME_SCENE)
