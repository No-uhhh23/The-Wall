class_name SongbookMenu
extends CanvasLayer
## Choosing the outpost's music. Two parts:
##   * a small plate, bottom right, always there in the outpost: what is
##     playing and the key that changes it,
##   * the songbook itself: every song, one click (or Enter) each, heard at
##     once, with a volume slider.
## Opened with "songbook" (B) or at the Players' Stand (PlayersStand).

signal closed

var is_open := false
var music: MusicDirector
var hosts: Node

var _plate: PanelContainer
var _plate_title: Label
var _plate_key: Label
var _bars: SoundBars
var _shown_song := ""
var _glow: Tween
var _root: Control
var _rows: Dictionary = {}     # choice -> Button
var _now: Label
var _scroll: ScrollContainer
var _slider: HSlider
var _controller: Node
var _saved_mouse := Input.MOUSE_MODE_CAPTURED
var _t := 0.0


func _init() -> void:
	name = "SongbookMenu"
	layer = 51
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	add_to_group("modal_ui")
	_build_plate()
	_build_book()
	_root.visible = false
	_plate.visible = false


# --- The plate ----------------------------------------------------------------

func _build_plate() -> void:
	_plate = UiTheme.panel("Card")
	_plate.name = "NowPlaying"
	_plate.theme = UiTheme.get_theme()
	_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_plate.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_plate.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_plate.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_plate.offset_right = -24
	_plate.offset_bottom = -62      # the "Saving" sign sits below
	add_child(_plate)
	var h := UiTheme.hbox(12)
	_plate.add_child(h)
	_bars = SoundBars.new()
	_bars.custom_minimum_size = Vector2(20, 22)
	_bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_bars)
	var v := UiTheme.vbox(2)
	h.add_child(v)
	_plate_title = UiTheme.label("", "")
	_plate_title.add_theme_color_override("font_color", UiTheme.C.ivory)
	v.add_child(_plate_title)
	var k := UiTheme.key_hint("B", "Change the music")
	_plate_key = k.get_child(0)
	(k.get_child(1) as Label).add_theme_color_override("font_color", UiTheme.C.gold_bright)
	v.add_child(k)


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	_plate.visible = _plate_wanted()
	_bars.playing = _plate.visible or is_open
	var s := music.track if music and music.mood == "calm" else ""
	if s == "" or s == _shown_song:
		return
	_shown_song = s
	_plate_title.text = Songbook.title(s)
	_plate_key.text = Controls.binding_text("songbook").split(" / ")[0]
	if _glow:
		_glow.kill()
	_plate.modulate = Color(1.7, 1.5, 1.15)     # a new song: catch the eye, then settle
	_glow = create_tween()
	_glow.tween_property(_plate, "modulate", Color.WHITE, 2.5)
	_refresh()


## Only while you are walking about, and nothing more urgent is on.
func _plate_wanted() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and can_open() and music.track != ""


func can_open(from_prompt := false) -> bool:
	if is_open or music == null or music.mood != "calm":
		return false
	# OutpostHosts counts as busy while it runs its own prompt.
	if hosts and is_instance_valid(hosts) and (hosts.get("intro_active") or (hosts.get("_busy") and not from_prompt)):
		return false
	for n in get_tree().get_nodes_in_group("modal_ui"):
		if n != self and n.get("is_open"):
			return false
	return true


# --- The songbook -------------------------------------------------------------

func _build_book() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.015, 0.03, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var card := UiTheme.panel("Glass")
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(620, 0)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(card)
	var v := UiTheme.vbox(8)
	card.add_child(v)
	var t := UiTheme.label("The Town Songbook", "HeadingLarge")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_now = UiTheme.label("", "Italic")
	_now.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_now)
	v.add_child(UiTheme.divider())
	var autos := UiTheme.hbox(8)
	v.add_child(autos)
	for a in [[Songbook.DAY, "Follow the time of day"], [Songbook.SHUFFLE, "Shuffle them all"]]:
		var b := UiTheme.button(a[1])
		b.toggle_mode = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_pick.bind(a[0]))
		autos.add_child(b)
		_rows[a[0]] = b
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.follow_focus = true
	_scroll.custom_minimum_size.y = 440
	v.add_child(_scroll)
	var list := UiTheme.vbox(2)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(list)
	for s in Songbook.SONGS:
		var b := _song_row(s)
		b.pressed.connect(_pick.bind(String(s.id)))
		list.add_child(b)
		_rows[s.id] = b
	v.add_child(UiTheme.divider())
	var foot := UiTheme.hbox(12)
	v.add_child(foot)
	foot.add_child(UiTheme.label("Music volume", "Caption"))
	_slider = HSlider.new()
	_slider.min_value = 0.0
	_slider.max_value = 1.0
	_slider.step = 0.01
	_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_slider.value_changed.connect(func(x: float) -> void: GameSettings.set_value("music_volume", x))
	foot.add_child(_slider)
	var done := UiTheme.button("Done", "PrimaryButton")
	done.pressed.connect(close)
	foot.add_child(done)


func _song_row(s: Dictionary) -> Button:
	var b := UiTheme.button("", "ListButton")
	b.toggle_mode = true
	b.custom_minimum_size.y = 54
	var h := UiTheme.hbox(12)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var bars := SoundBars.new()
	bars.name = "Bars"
	bars.custom_minimum_size = Vector2(20, 22)
	bars.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bars)
	var v := UiTheme.vbox(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	var t := UiTheme.label(s.title, "")
	t.add_theme_color_override("font_color", UiTheme.C.ivory)
	v.add_child(t)
	v.add_child(UiTheme.label(s.about, "Caption"))
	b.set_meta("bars", bars)
	return b


func _pick(c: String) -> void:
	Songbook.choose(c)
	if music:
		music.recheck()
	_refresh()


func _refresh() -> void:
	if not is_open:
		return
	var c := Songbook.choice()
	var on := Songbook.song()
	for k in _rows:
		var b: Button = _rows[k]
		b.set_pressed_no_signal(k == c)
		if b.has_meta("bars"):
			var bars: SoundBars = b.get_meta("bars")
			bars.playing = k == on
			bars.modulate.a = 1.0 if k == on else 0.0
	var how := "" if c == on else (" (the players choose by the hour)" if c == Songbook.DAY else " (shuffled)")
	_now.text = "Playing: %s%s" % [Songbook.title(on), how]


func open(from_prompt := false) -> void:
	if not can_open(from_prompt):
		return
	is_open = true
	_saved_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hold_player(true)
	_plate.visible = false
	_slider.set_value_no_signal(float(GameSettings.get_value("music_volume")))
	_refresh()
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.2)
	UiSfx.play("open")
	(_rows[Songbook.choice()] as Button).grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	GameSettings.save()
	Input.mouse_mode = _saved_mouse
	_hold_player(false)
	UiSfx.play("close")
	var tw := create_tween()
	tw.tween_property(_root, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func() -> void: _root.visible = is_open)
	closed.emit()


func _input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("songbook")):
		close()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_open and event.is_action_pressed("songbook") and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and can_open():
		open()
		get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if is_open:
		_hold_player(false)


func _hold_player(hold: bool) -> void:
	if _controller == null or not is_instance_valid(_controller):
		var scene := get_tree().current_scene
		_controller = scene.find_child("PlayerController", true, false) if scene else null
	if _controller == null:
		return
	_controller.process_mode = Node.PROCESS_MODE_DISABLED if hold else Node.PROCESS_MODE_INHERIT
	var body := _controller.get_parent()
	if hold and body and "move_intent" in body:
		body.move_intent = Vector3.ZERO


## Three little bars that dance while something plays.
class SoundBars:
	extends Control
	var playing := false:
		set(v):
			if v != playing:
				playing = v
				queue_redraw()
	var _t := 0.0
	var _next := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if not playing or not is_visible_in_tree():
			return
		_t += delta
		_next -= delta
		if _next <= 0.0:      # twelve times a second is plenty
			_next = 0.083
			queue_redraw()

	func _draw() -> void:
		var w := size.x / 5.0
		for i in 3:
			var a := 0.25 + (0.7 * absf(sin(_t * (3.1 + i * 1.3) + i * 1.7)) if playing else 0.0)
			draw_rect(Rect2(i * w * 2.0, size.y * (1.0 - a), w, size.y * a), UiTheme.C.gold_bright)
