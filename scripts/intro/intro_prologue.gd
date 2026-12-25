extends Control
## The intro's first screen: how you came to be at the foot of the cliff, as a play of shadows on a
## lamplit sheet (ShadowPlay), told by a voice you have not met yet. Then the game world.
## GameFlow (start menu thread) sends a new game here after class select.
## Any key speeds it up; Tab skips the climb and starts at the top.

const GAME_SCENE := "res://scenes/main.tscn"

var _play_of: ShadowPlay
var _words: Label
var _hint: Label
var _skip := false
var _hurry := false


func _ready() -> void:
	Journey.reset_for_new_game()
	Journey.intro_pending = true
	Journey.skip_climb = false
	var bg := ColorRect.new()
	bg.color = Color(0.015, 0.012, 0.012)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_play_of = ShadowPlay.new()
	add_child(_play_of)
	_words = Label.new()
	_words.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_words.offset_left = 140
	_words.offset_right = -140
	_words.offset_top = -168
	_words.offset_bottom = -52
	_words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_words.add_theme_font_override("font", TitleTheme.font("body"))
	_words.add_theme_font_size_override("font_size", 31)
	_words.add_theme_color_override("font_color", Color(0.98, 0.92, 0.80))
	_words.add_theme_color_override("font_outline_color", Color(0.03, 0.02, 0.02, 0.92))
	_words.add_theme_constant_override("outline_size", 12)
	_words.modulate.a = 0.0
	add_child(_words)
	_hint = Label.new()
	_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_hint.offset_left = -420
	_hint.offset_top = -44
	_hint.offset_right = -24
	_hint.offset_bottom = -16
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Controls.say(_hint, "{any}  faster      {skip}  skip the climb")
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", Color(0.78, 0.68, 0.54, 0.62))
	add_child(_hint)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_play()


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_TAB:
			_skip = true
		_hurry = true
	elif event is InputEventJoypadButton and event.pressed:
		if event.button_index == JOY_BUTTON_BACK:
			_skip = true
		_hurry = true


func _play() -> void:
	for i in IntroLines.TALE.size():
		if _skip:
			break
		_hurry = false
		var line: Array = IntroLines.TALE[i]
		await _play_of.show_scene(i)
		if not is_inside_tree():
			return
		if _skip:
			break
		_words.text = line[1]
		create_tween().tween_property(_words, "modulate:a", 1.0, 0.5)
		People.voice.speak(line[0], line[1])
		# the picture stays for as long as the words need, spoken or read
		var t := 0.0
		var least := maxf(3.4, line[1].length() / 13.5)
		while not _hurry and (t < least or (_speaking() and t < 20.0)):
			await get_tree().process_frame
			if not is_inside_tree():   # left for the title meanwhile
				return
			t += get_process_delta_time()
		if _hurry:
			People.voice.stop()
		create_tween().tween_property(_words, "modulate:a", 0.0, 0.25 if _hurry else 0.5)
	People.voice.stop()
	await _play_of.go_dark(0.25 if _hurry else 1.0)
	if not is_inside_tree():
		return
	Journey.skip_climb = _skip
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	LoadingScreen.go(get_tree(), GAME_SCENE)


func _speaking() -> bool:
	var p: AudioStreamPlayer = People.voice._player
	return p != null and p.playing
