class_name SongbookMenu
extends CanvasLayer
## Choosing the outpost's music. Two parts:
##   * a small plate, top left under the clock, for a few seconds when a song begins and
##     when the book closes: what is playing and the key that changes it,
##   * the songbook itself: every song, one click (or Enter) to hear it now, a
##     heart for favorites, a switch to leave it out, repeat, next and volume.
## Opened with "songbook" (B) or at the Players' Stand (PlayersStand).
##
## Beyond the Wall (`wild`) it is another book, with the two playlists of BeyondSongs:
## pieces for the road, and pieces for a fight (a click lets you hear one, at full
## heat, until you close the book).

signal closed

const HINT := "Songs change every couple of minutes. {Click} on one to hear it now, heart your favourites, switch off any you don't like."

const WILD_HINT := "These come round while you walk. Fight music picks its own moment; {click} one here to hear it."
const PLATE_TIME := 8.0

var is_open := false
var wild := false              # set before it joins the scene
var _plate_t := 0.0
var music: MusicDirector
var hosts: Node

var _plate: PanelContainer
var _holder: Control           # fades it in and out
var _wanted := false
var _plate_title: Label
var _plate_key: Label
var _bars: SoundBars
var _shown_song := ""
var _glow: Tween
var _root: Control
var _rows: Dictionary = {}     # song id -> {play, bars, text, heart, switch}
var _now: Label
var _note: Label
var _repeat: Button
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
	_plate.position = Vector2(28, 152)      # under the day and hour
	var under := CanvasLayer.new()      # with the clock, not with the book: a black screen covers it
	under.layer = 8
	under.add_to_group(DeathCard.ASIDE)
	add_child(under)
	_holder = Control.new()
	_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_holder.modulate.a = 0.0
	under.add_child(_holder)
	_holder.add_child(_plate)
	_plate.add_to_group("now_playing")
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
	var k := UiTheme.key_hint("{songbook}", "Change the music")
	_plate_key = k.get_child(0)
	(k.get_child(1) as Label).add_theme_color_override("font_color", UiTheme.C.gold_bright)
	v.add_child(k)


func _process(delta: float) -> void:
	if not _to_come.is_empty():
		_next_row()
	var up := _holder.modulate.a
	if up != (1.0 if _wanted else 0.0):
		up = move_toward(up, 1.0 if _wanted else 0.0, delta / (0.25 if _wanted or DialogueBox.speaking > 0 else 0.8))
		_holder.modulate.a = up
		_plate.visible = up > 0.0
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.25
	_wanted = _plate_wanted()
	_plate.visible = _wanted or up > 0.0
	_bars.playing = _plate.visible or is_open
	if _wanted:
		_plate_t -= 0.25      # its seconds count while it can be seen
	var s := music.track if music and music.mood == ("wild" if wild else "calm") else ""
	if wild and BeyondSongs.info(s).is_empty():
		_shown_song = ""       # the land's own theme has no name to show
		return
	if s == "" or s == _shown_song:
		return
	_shown_song = s
	_plate_t = PLATE_TIME
	_plate_title.text = BeyondSongs.title(s) if wild else Songbook.title(s)
	_plate_key.text = Controls.key("songbook")
	if _glow:
		_glow.kill()
	_plate.modulate = Color(1.7, 1.5, 1.15)     # a new song: catch the eye, then settle
	_glow = create_tween()
	_glow.tween_property(_plate, "modulate", Color.WHITE, 2.5)
	_refresh()


## Only while you are walking about, nobody talks to you, and nothing more urgent is on.
func _plate_wanted() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED and can_open() and music.track != "" and _plate_t > 0.0 and DialogueBox.speaking == 0 and not Blackout.is_dark() \
			and not get_tree().get_nodes_in_group("tip_card").any(func(t: Control) -> bool: return t.modulate.a > 0.02)


func can_open(from_prompt := false) -> bool:
	if is_open or music == null or music.mood not in (["wild", "hush"] if wild else ["calm"]):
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
	_root.theme = UiTheme.get_theme()
	add_child(_root)
	UiTheme.keep_fit(_root)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.015, 0.03, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(shade)
	var card := UiTheme.panel("Glass")
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.custom_minimum_size = Vector2(900, 0)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	_root.add_child(card)
	var v := UiTheme.vbox(3 if wild else 8)      # two songs and two headings more
	card.add_child(v)
	var t := UiTheme.label("Songs from Beyond the Wall" if wild else "The Town Songbook", "HeadingLarge")
	t.add_theme_color_override("font_color", UiTheme.C.gold_bright)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	_now = UiTheme.label("", "Italic")
	_now.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_now)
	v.add_child(UiTheme.divider())
	if wild:
		v.add_child(UiTheme.label("For the road", "Heading"))
		_add_songs(v, BeyondSongs.ROAD)
		v.add_child(UiTheme.label("For when somebody wants your pack", "Heading"))
		_add_songs(v, BeyondSongs.FIGHTS)
	else:
		_add_songs(v, Songbook.SONGS)
	_note = UiTheme.label("", "Caption")
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_note)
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
	_repeat = UiTheme.button("Repeat this song")
	_repeat.toggle_mode = true
	_repeat.toggled.connect(func(on: bool) -> void:
		Songbook.set_repeat(on)
		_changed())
	foot.add_child(_repeat)
	_repeat.visible = not wild
	var skip := UiTheme.button("Next song")
	skip.pressed.connect(func() -> void:
		if wild:
			music.preview = ""
			music.play_road(BeyondSongs.next_road(music._dark()))
		else:
			Songbook.skip()
		_changed())
	foot.add_child(skip)
	var done := UiTheme.button("Done", "PrimaryButton")
	done.pressed.connect(close)
	foot.add_child(done)


func _add_songs(v: Control, songs: Array) -> void:
	var list := GridContainer.new()      # two columns: every song in sight at once
	list.columns = 2
	v.add_child(list)
	list.add_theme_constant_override("h_separation", 18)
	if wild:
		list.add_theme_constant_override("v_separation", 0)
	for s: Dictionary in songs:
		_to_come.append([list, s])


var _to_come: Array = []         # rows still to be made, one a frame: all at once held the game for 27 ms on arrival


func _next_row() -> void:
	var r: Array = _to_come.pop_front()
	(r[0] as Control).add_child(_song_row(r[1]))


func _song_row(s: Dictionary) -> Control:
	var id := String(s.id)
	var row := UiTheme.hbox(4)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var b := UiTheme.button("", "ListButton")
	b.toggle_mode = true
	b.tooltip_text = "Hear this one" if s.has("dire") else "Play this one now"
	b.custom_minimum_size.y = 50 if wild else 56
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_contents = true
	b.pressed.connect(func() -> void:
		if not wild:
			Songbook.play(id)
		elif s.has("dire"):
			music.preview = id
		else:
			music.preview = ""
			music.play_road(id)
		_changed())
	row.add_child(b)
	var h := UiTheme.hbox(12)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	var bars := SoundBars.new()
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
	h.minimum_size_changed.connect(func() -> void: b.custom_minimum_size.x = h.get_combined_minimum_size().x + 8.0)      # the book widens for large letters
	var heart := Mark.new("heart")
	heart.pressed.connect(func() -> void:
		if wild:
			BeyondSongs.set_favorite(id, not Songbook.is_favorite(id))
		else:
			Songbook.set_favorite(id, not Songbook.is_favorite(id))
		_changed("A favourite now: it plays more often." if Songbook.is_favorite(id) else ""))
	row.add_child(heart)
	var switch := Mark.new("switch")
	switch.pressed.connect(func() -> void:
		var done := BeyondSongs.set_on(id, not Songbook.is_on(id)) if wild else Songbook.set_on(id, not Songbook.is_on(id))
		_changed("" if done else "Leave at least one song on. For quiet, turn the music volume down."))
	row.add_child(switch)
	_rows[id] = {"play": b, "bars": bars, "text": v, "heart": heart, "switch": switch}
	return row


func _changed(note := "") -> void:
	if music:
		music.recheck()
	Controls.say(_note, note if note != "" else (WILD_HINT if wild else HINT))
	_refresh()


func _refresh() -> void:
	if not is_open:
		return
	var now := _now_playing()
	for id in _rows:
		var r: Dictionary = _rows[id]
		var on := Songbook.is_on(id)
		(r.play as Button).set_pressed_no_signal(id == now)
		(r.bars as SoundBars).playing = id == now
		(r.bars as SoundBars).modulate.a = 1.0 if id == now else 0.0
		(r.text as Control).modulate.a = 1.0 if on or id == now else 0.4
		(r.heart as Mark).show_state(Songbook.is_favorite(id), "Favourite: plays more often" if Songbook.is_favorite(id) else "Make it a favourite")
		(r.switch as Mark).show_state(on, "On: in the playlist" if on else "Off: skipped")
	_repeat.set_pressed_no_signal(Songbook.repeating() != "")
	if wild:
		_now.text = "Playing: %s" % BeyondSongs.title(now) if now != "" else "Just now: the land's own theme"
		return
	_now.text = "Playing: %s%s" % [Songbook.title(now), "  (on repeat)" if Songbook.repeating() != "" else ""]


## Beyond the Wall: what was just clicked, or else the road piece whose turn it is.
func _now_playing() -> String:
	if not wild:
		return Songbook.song()
	return music.preview if music.preview != "" else music._road


func open(from_prompt := false) -> void:
	if not can_open(from_prompt):
		return
	while not _to_come.is_empty():
		_next_row()
	is_open = true
	_saved_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_hold_player(true)
	_plate.visible = false
	_slider.set_value_no_signal(float(GameSettings.get_value("music_volume")))
	Controls.say(_note, WILD_HINT if wild else HINT)
	_refresh()
	_root.visible = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.2)
	UiSfx.play("open")
	var at := _now_playing()
	(_rows[at if _rows.has(at) else _rows.keys()[0]].play as Button).grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_plate_t = maxf(_plate_t, 4.0)      # what you chose
	_stop_trying()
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


func _stop_trying() -> void:
	if wild and music and music.preview != "":
		music.preview = ""
		music.recheck()


func _exit_tree() -> void:
	_stop_trying()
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


## A small drawn toggle beside a song: a heart, or an on/off switch.
class Mark:
	extends Button
	var kind := ""
	var on := false

	func _init(k: String) -> void:
		kind = k
		theme_type_variation = "ListButton"
		custom_minimum_size = Vector2(40, 56)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func show_state(v: bool, tip: String) -> void:
		on = v
		tooltip_text = tip
		queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		if kind == "heart":
			var pts := PackedVector2Array()
			for i in 28:
				var a := TAU * i / 28.0
				pts.append(c + Vector2(16.0 * pow(sin(a), 3), -(13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a))) * 0.62)
			if on:
				draw_colored_polygon(pts, UiTheme.C.crimson_bright)
			pts.append(pts[0])
			draw_polyline(pts, UiTheme.C.gold_bright if on else UiTheme.C.dim, 1.5, true)
			return
		var pill := StyleBoxFlat.new()
		pill.set_corner_radius_all(8)
		pill.set_border_width_all(1)
		pill.bg_color = UiTheme.C.chosen.lightened(0.1) if on else UiTheme.C.inset
		pill.border_color = UiTheme.C.gold_bright if on else UiTheme.C.faint
		draw_style_box(pill, Rect2(c - Vector2(14, 8), Vector2(28, 16)))
		draw_circle(c + Vector2(6 if on else -6, 0), 5.5, UiTheme.C.ivory if on else UiTheme.C.dim, true, -1.0, true)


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
