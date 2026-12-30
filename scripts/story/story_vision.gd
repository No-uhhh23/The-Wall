class_name StoryVision
extends Node
## A vision, told: its pictures (VisionPlay), its words, and whoever sees it kept from harm.
##
##   await StoryVision.tell(self, lines, StoryVision.BEACON)
##   await StoryVision.tell(self, lines, [], Color(0.2, 0.1, 0))     words alone, on a colour
##
## Any key or button goes on one line, Tab or View ends it. What is still held from before counts for
## nothing, and nothing that is pressed meanwhile reaches the game. Freed with the scene it hangs on.

## One entry a line: picture, what happens in it, how long that takes to see, and a sound with its second.
const BEACON := [
	[VisionPlay.CROWNS, 0, 6.0, "wonders/hill_hum", 0.2],
	[VisionPlay.CROWNS, 1, 6.6, "places/heart", 0.4],
	[VisionPlay.BLADE, 0, 5.2, "wonders/drum_blast", 1.35],
	[VisionPlay.FLOOD, 0, 8.0, "wonders/chimes_all", 0.4],
	[VisionPlay.PASS, 0, 9.0, "wonders/drum_rumble", 3.9],
	[VisionPlay.EYES, 0, 6.4, "wonders/stone_drag", 0.6],
	[VisionPlay.EYES, 1, 7.0, "wonders/stones_down", 0.4],
]
const RIBS := [
	[VisionPlay.SNOW, 0, 5.6, "wonders/hill_hum", 0.2],
	[VisionPlay.SNOW, 1, 6.4, "", 0.0],
	[VisionPlay.SNOW, 2, 6.6, "wonders/drum_rumble", 2.4],
	[VisionPlay.WALKS, 0, 5.6, "wonders/drum_rumble", 1.4],
	[VisionPlay.WALKS, 1, 8.0, "wonders/chimes_all", 2.6],
	[VisionPlay.WALKS, 2, 6.4, "wonders/hum_behind", 0.4],
]
## The endings, a picture to every line; the last of them is for those who sleep at the Shrine, when anybody does.
const ENDINGS := {
	"dawn": [
		[EndingPlay.FEED, 0, 6.6, "wonders/fire_lit", 2.7],
		[EndingPlay.TREE, 0, 8.0, "wonders/chimes_all", 0.4],
		[EndingPlay.RISE, 0, 6.0, "wonders/stone_fall", 1.4],
		[EndingPlay.RISE, 1, 6.4, "wonders/drum_rumble", 0.8],
		[EndingPlay.RISE, 2, 6.6, "wonders/summer_birds", 0.6],
		[EndingPlay.SHRINE, 0, 5.4, "wonders/hush", 0.6],
		[EndingPlay.SHRINE, 1, 5.6, "wonders/snuff", 1.0],
	],
	"warden": [
		[EndingPlay.PALM, 0, 5.0, "wonders/hill_hum", 0.4],
		[EndingPlay.PALM, 1, 7.0, "places/heart", 0.4],
		[EndingPlay.LID, 0, 7.2, "wonders/breath_out", 3.6],
		[EndingPlay.LID, 1, 7.4, "wonders/hum_behind", 0.4],
		[EndingPlay.BENCH, 0, 9.0, "wonders/summer_birds", 0.4],
		[EndingPlay.SHRINE, 0, 5.4, "wonders/hush", 0.6],
	],
	"home": [
		[EndingPlay.CARRY, 0, 5.0, "wonders/hill_hum", 0.4],
		[EndingPlay.FLOCK, 0, 7.6, "wonders/moths_up", 0.4],
		[EndingPlay.CHEST, 0, 6.4, "wonders/breath_in", 1.2],
		[EndingPlay.CHEST, 1, 6.6, "wonders/fire_lit", 0.9],
		[EndingPlay.STAY, 0, 9.0, "wonders/breath_out", 4.8],
		[EndingPlay.GRASS, 0, 8.0, "wonders/leaves_up", 0.9],
		[EndingPlay.SHRINE, 0, 7.4, "wonders/chime", 2.6],
	],
}
const VOLUME := -7.0

var is_open := true
var play: VisionPlay
var words: Label
var hint: Label
var line := -1                 # which line is up, -1 before and after
var _which := ""
var _lying := 0
var _sheet: ColorRect
var _next := false
var _skip := false
var _mouse := Input.MOUSE_MODE_CAPTURED
var _sounds: Array[AudioStreamPlayer] = []


## The pictures of an ending; `lying` is how many sleep at the Shrine.
static func tell_ending(on: Node, lines: Array, which: String, lying: int) -> void:
	await tell(on, lines, ENDINGS[which], Color(0.008, 0.012, 0.03), which, lying)


static func tell(on: Node, lines: Array, plates: Array, colour := Color(0.008, 0.012, 0.03), which := "", lying := 0) -> void:
	var v := StoryVision.new()
	v._which = which
	v._lying = lying
	v.name = "StoryVision"
	v.process_mode = Node.PROCESS_MODE_ALWAYS      # the world is held meanwhile (StoryBeyond._hold_world)
	on.add_child(v)
	await v._run(lines, plates, colour)
	v.queue_free()


func _ready() -> void:
	add_to_group("modal_ui")                        # no menu opens over it
	_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN      # everything in play listens only while it is captured


func _exit_tree() -> void:
	Input.mouse_mode = _mouse
	Controls.spend()


func _input(event: InputEvent) -> void:
	var press := event.is_pressed() and not event.is_echo()
	if event is InputEventMouseButton:
		press = press and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]
	elif event is InputEventKey:
		press = press and not event.physical_keycode in [KEY_ALT, KEY_META, KEY_F11, KEY_PRINT]
		if event.physical_keycode in [KEY_ALT, KEY_META, KEY_F11, KEY_PRINT]:
			return                # the window's own keys
	elif not event is InputEventJoypadButton:
		press = false
	get_viewport().set_input_as_handled()
	if not press or line < 0:
		return
	_next = true
	if event is InputEventKey and event.physical_keycode == KEY_TAB or event is InputEventJoypadButton and event.button_index == JOY_BUTTON_BACK:
		_skip = true


func _run(lines: Array, plates: Array, colour: Color) -> void:
	_sheet = Blackout.sheet(self, Color(colour, 0.0))
	_build_words(not plates.is_empty(), colour)
	await _fade(_sheet, "color:a", 1.0, 0.9)
	if not plates.is_empty():      # made in the dark, a frame before it is needed
		play = VisionPlay.new() if _which == "" else EndingPlay.new()
		if play is EndingPlay:
			play.ending = _which
			play.lying = _lying
		_sheet.add_child(play)
		_sheet.move_child(play, 0)
		for p: Array in plates.slice(0, lines.size()):
			if p[3] != "":
				load("res://audio/%s.ogg" % p[3])
				await get_tree().process_frame
	for i in lines.size():
		if _skip:
			break
		line = i
		var quick := _next
		var least := 0.0
		if i < plates.size():
			var p: Array = plates[i]
			least = p[2]
			if play.picture != p[0]:
				await play.show_scene(p[0], quick)
			play.beat(p[1])
			if p[3] != "":
				_sound(p[3], p[4])
		if _skip:
			break
		words.text = MainQuest.fmt(lines[i])
		_next = false
		create_tween().tween_property(words, "modulate:a", 1.0, 0.45)
		if i == 0:
			create_tween().tween_property(hint, "modulate:a", 1.0, 1.2)
		var t := 0.0
		least = maxf(least, 2.4 + words.text.length() / 15.0)
		while not _next and t < least:
			await get_tree().process_frame
			t += get_process_delta_time()
		await _fade(words, "modulate:a", 0.0, 0.18 if _next else 0.45)
	line = lines.size()
	create_tween().tween_property(hint, "modulate:a", 0.0, 0.3)
	for s in _sounds:
		create_tween().tween_property(s, "volume_db", -60.0, 1.2)
	if play:
		await play.go_dark(0.3 if _skip else 0.9)
		play.queue_free()
		play = null
	Input.mouse_mode = _mouse
	await _fade(_sheet, "color:a", 0.0, 0.5 if _skip else 1.4)
	line = -1


func _fade(what: Object, how: String, to: float, secs: float) -> void:
	var tw := create_tween()
	tw.tween_property(what, how, to, secs)
	await tw.finished


func _sound(file: String, wait: float) -> void:
	var s := AudioStreamPlayer.new()
	s.stream = load("res://audio/%s.ogg" % file)
	s.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
	s.volume_db = VOLUME
	add_child(s)
	_sounds.append(s)
	var tw := create_tween()
	tw.tween_interval(maxf(wait, 0.01))
	tw.tween_callback(s.play)


## The words stand in the dark under the picture; without one, in the middle.
func _build_words(low: bool, colour: Color) -> void:
	var high := _sheet.get_viewport_rect().size.y
	words = Label.new()
	words.set_anchors_preset(Control.PRESET_BOTTOM_WIDE if low else Control.PRESET_FULL_RECT)
	words.offset_left = 90
	words.offset_right = -90
	if low:
		words.offset_top = -high * 0.185
		words.offset_bottom = -maxf(high * 0.045, 36.0)      # clear of the keys
		words.grow_vertical = Control.GROW_DIRECTION_BEGIN
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_font_override("font", TitleTheme.font("body"))
	words.add_theme_font_size_override("font_size", roundi(remap(clampf(high, 432.0, 720.0), 432.0, 720.0, 21.0, 30.0)) + (0 if low else 5))
	words.add_theme_color_override("font_color", Color(0.98, 0.93, 0.82))
	words.add_theme_color_override("font_outline_color", Color(colour.darkened(0.6), 0.9))
	words.add_theme_constant_override("outline_size", 10)
	words.modulate.a = 0.0
	_sheet.add_child(words)
	hint = Label.new()
	hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	hint.offset_left = -420
	hint.offset_right = -20
	hint.offset_top = -30
	hint.offset_bottom = -8
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	Controls.say(hint, "{any}  go on        {skip}  skip")
	hint.add_theme_font_size_override("font_size", 14)
	hint.add_theme_color_override("font_color", Color(0.72, 0.76, 0.88, 0.6))
	hint.modulate.a = 0.0
	_sheet.add_child(hint)
