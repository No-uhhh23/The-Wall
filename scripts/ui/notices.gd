class_name Notices
extends CanvasLayer
## Everything the game says in passing, in one place and one style: low in the
## middle of the screen, three rows that never cover each other.
##
##   tell(text)         short notices ("You made it home."). One at a time, in turn.
##   quick(text)        answers to a key press ("Not enough mana."). Shown at once or
##                      not at all: late, they would only confuse.
##   say(who, text)     story lines. In turn, none is ever dropped.
##   shout(who, text)   what people around you call out. Waits for the story, and is
##                      forgotten if that takes too long.
##   ask(from, ...)     "E  Sit with Tam". One at a time, the most important one.
##
## The first find beyond the Wall has a card of its own (FindCard). It comes when no fight is on and nothing else is up.
##
## Notices wait while a menu, a shop or the loading screen would hide them, and
## move up out of the way of the dialogue box. Essentials owns the one instance.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const LOW := -128.0              # above the ability slots
const LOW_FREE := -34.0          # where those are still empty: below your feet, just over the level bar
const LOW_ROAD := -10.0         # on the climb, where nothing else is down there
const OVER_TALK := -300.0        # above the dialogue box
const TEXT_SIZE := 18
const WIDEST := 460.0           # then it wraps
const SPEECH_SIZE := 20
const SPEECH_WIDEST := 720.0
const TWO_ROWS := 64.0          # kept free for what is said, so no key hint jumps
const FADE_IN := 0.2
const FADE_OUT := 0.45
const QUICK_LIFE := 1.6          # a quick answer older than this is not shown any more
const SHOUT_LIFE := 5.0
const LONGEST_QUEUE := 8

const LOW_FIGHT := -48.0        # under the bars, where the ability slots are still empty

static var _it: Notices
## Set by CombatHud while you fight: how far down the bar at the top reaches (0: no fight). News and
## voices then go under that, and the keys to press under the bars, or right of `fight_left` beside them.
static var fight_top := 0.0
static var fight_left := 0.0
static var fight_wide := 0.0      # how wide a foe's name and bar are at the top now; 0 = nobody's


## A fight, and a large interface that leaves no room for what can wait: the clock and the quest panel stand aside.
static func crowded(where: CanvasItem) -> bool:
	return fight_top > 0.0 and where.get_viewport_rect().size.x < 900.0


static func in_fight() -> bool:
	return fight_top > 0.0


static var fought_msec := -100000     # game time of the last frame of a fight (CombatHud)

## Seconds since the last fight.
static func quiet_for() -> float:
	return 0.0 if in_fight() else (Combat.now_msec() - fought_msec) / 1000.0


static var told: Array[String] = []      # tests: the last things shown, newest last

var _notice := {}                # {text, title, for, quick, until, sound}
var _notices: Array[Dictionary] = []
var _later: Array[Dictionary] = []      # praise, for when the fight is over
var _notice_t := 0.0             # how long it has been up
var _line := {}                  # {who, text, for, shout, until}
var _lines: Array[Dictionary] = []
var _line_t := 0.0
var _dark := false
var _asks := {}                  # instance id -> [rank, key, words]
var _scene: Node

var _rows: VBoxContainer
var _high: VBoxContainer         # under the bar at the top, in a fight
var _card: PanelContainer
var _plate: StyleBoxFlat
var _find: FindCard              # in place of the words on the card
var _title: Label
var _text: Label
var _speech: PanelContainer      # as wide as what is said, and no wider
var _said: RichTextLabel
var _room: VBoxContainer
var _prompt: HBoxContainer
var _low := false
var _prompt_key: Label
var _prompt_words: Label
var _or_key: Label
var _or_words: Label


# --- What the rest of the game calls ------------------------------------------------

## `seconds` 0: as long as it takes to read. `title` goes over it in small gold letters.
static func tell(text: String, seconds := 0.0, title := "", sound := &"") -> void:
	if _it and text != "":
		_it._add_notice({"text": text, "title": title, "for": seconds if seconds > 0.0 else _reading(text), "quick": false, "sound": sound})


const FIGHT_OVER := 3.0          # seconds without one

## Praise and the like: not over a fight, but once it has been over for a moment.
static func after_fight(text: String, seconds: float, title := "", sound := &"") -> void:
	if _it and text != "":
		_it._later.append({"text": text, "title": title, "for": seconds, "quick": false, "sound": sound})


## News that must not wait behind the hints and deeds.
static func first(text: String) -> void:
	if _it and text != "":
		_it._add_notice({"text": text, "title": "", "for": _reading(text), "quick": false, "first": true, "sound": &""})


static func quick(text: String) -> void:
	if _it and text != "":
		_it._add_notice({"text": text, "title": "", "for": minf(_reading(text), 2.6), "quick": true, "until": _now() + QUICK_LIFE, "sound": &""})


static func say(who: String, text: String, seconds := 0.0) -> void:
	if _it and text != "":
		_it._lines.append({"who": who, "text": text, "for": stay(text, seconds), "shout": false})


## How long a line is up: never shorter than it takes to read, fifteen letters a second.
static func stay(text: String, seconds := 0.0) -> float:
	return maxf(maxf(seconds, 3.0), 0.6 + text.length() / 15.0)


static func shout(who: String, text: String, seconds := 3.2) -> void:
	if _it == null or text == "":
		return
	# Of everything people call out while they wait for a turn, only the newest counts.
	_it._lines = _it._lines.filter(func(l: Dictionary) -> bool: return not l.shout)
	_it._lines.append({"who": who, "text": text, "for": seconds, "shout": true, "until": _now() + SHOUT_LIFE})


## Offers a key press for as long as it is asked for; empty words take it back.
## `action` "" when the words name their own keys. The highest rank is the one shown. `or_action`, `or_words`: another
## key that does as well, in its own box behind them.
static func ask(from: Object, action: String, words: String, rank := 1, or_action := "", or_words := "") -> void:
	if _it == null:
		return
	if words == "":
		_it._asks.erase(from.get_instance_id())
	else:
		_it._asks[from.get_instance_id()] = [rank, action, words, or_action, or_words]


static func asking() -> String:
	return _it._best_ask()[2] if _it and not _it._best_ask().is_empty() else ""


## What this notice asked for has been done: it may go.
static func done(text: String) -> void:
	if _it and _it._notice.get("text", "") == text and _it._notice_t < float(_it._notice["for"]):
		_it._notice["for"] = maxf(_it._notice_t, 1.5)


## The name of the land you walk into, while it is up (beyond.gd). It and the card over a fight share one place on the
## screen: longer news waits for it, a quick word goes under it, and it waits for a card that is there already.
static var land_title: Label


static func land_shown() -> bool:
	return is_instance_valid(land_title) and land_title.is_visible_in_tree()


static func card_on_high() -> bool:
	return _it != null and not (_it._notice.is_empty() and _it._line.is_empty()) and _it._card.get_parent() == _it._high


## How far down the top of the card over a fight is.
func _under_all() -> float:
	return maxf(fight_top, land_title.get_global_rect().end.y if land_shown() else 0.0) + 8.0


## Something is being told or said, or waits for its turn.
static func busy() -> bool:
	return _it != null and not (_it._notice.is_empty() and _it._notices.is_empty() and _it._line.is_empty() and _it._lines.is_empty())


## Somebody is speaking, or about to.
static func speaking() -> bool:
	return _it != null and not (_it._line.is_empty() and _it._lines.is_empty())


static func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


static func _reading(text: String) -> float:
	return clampf(1.8 + text.length() * 0.045, 2.6, 7.0)


# --- Taking turns -------------------------------------------------------------------

func _add_notice(n: Dictionary) -> void:
	if n.text == _notice.get("text", ""):
		_notice_t = minf(_notice_t, FADE_IN)        # said again: stays a little longer
		return
	for q in _notices:
		if q.text == n.text:
			return
	if n.quick:
		_notices = _notices.filter(func(q: Dictionary) -> bool: return not q.quick)
		_notices.push_front(n)
	elif n.get("first", false):      # before all the others, after what was put first earlier
		var at := 0
		while at < _notices.size() and (_notices[at].quick or _notices[at].get("first", false)):
			at += 1
		_notices.insert(at, n)
	else:
		_notices.append(n)
		if _notices.size() > LONGEST_QUEUE:      # the oldest goes, but never news that was put first
			for i in _notices.size():
				if not _notices[i].get("first", false):
					_notices.remove_at(i)
					break


func _process(delta: float) -> void:
	if get_tree().current_scene != _scene:
		_scene = get_tree().current_scene
		if _scene:
			_scene.tree_exiting.connect(_leave)
	_in_the_dark(Blackout.is_dark())
	var hidden := _covered()
	_rows.visible = not hidden
	_high.visible = not hidden
	if hidden:
		return
	var fight := fight_top > 0.0 and DialogueBox.speaking == 0
	var free := fight_left == 0.0      # no ability slots yet
	_rows.offset_bottom = OVER_TALK if DialogueBox.speaking > 0 else (LOW if not free else LOW_FIGHT if fight else LOW_FREE)
	if _low != RoadQuiet.on and _card.modulate.a + _speech.modulate.a < 0.01 and _card.get_parent() == _rows:
		_go_low(RoadQuiet.on)
	if _low:
		if DialogueBox.speaking == 0:
			_rows.offset_bottom = LOW_ROAD
		_card.visible = not _notice.is_empty()
		_speech.visible = not _line.is_empty()
	elif _room.get_parent() == _rows and _speech.modulate.a < 0.01:      # words under the keys, or over them where the slots are
		var row := 2 if free else 1
		if _room.get_index() != row:
			_rows.move_child(_room, row)
	_rows.offset_left = maxf(60.0, fight_left if fight else 0.0)
	_rows.offset_right = -24.0 if fight and fight_left > 0.0 else -60.0
	if fight != (_card.get_parent() == _high) and _card.modulate.a < 0.01 and _speech.modulate.a < 0.01:
		for c: Control in [_card, _room]:
			c.reparent(_high if fight else _rows, false)
		if not fight:
			_rows.move_child(_card, 0)
			_rows.move_child(_room, 2 if free else 1)
		_room.custom_minimum_size.y = 0.0 if fight else TWO_ROWS
	if _card.modulate.a + _speech.modulate.a <= 0.01:
		_high.offset_top = _under_all()
	elif fight:      # once the fight is over the words stay where they are, off the compass, until they are gone
		_high.offset_top = move_toward(_high.offset_top, _under_all(), delta * 160.0)
	if _dark:      # news and key hints wait for the light; what somebody says does not
		_card.modulate.a = 0.0
		_prompt.modulate.a = 0.0
	elif TalkView.names_away():
		_off_the_face(delta)
		return
	else:
		_tick_notice(delta)
		_show_ask()
	_tick_line(delta)


## Somebody's face is in the picture, right where words would be: news waits until they have done talking, and
## what a passer-by says is not worth keeping for long.
func _off_the_face(delta: float) -> void:
	for c: Control in [_card, _prompt, _speech]:
		c.modulate.a = move_toward(c.modulate.a, 0.0, delta / FADE_OUT)
	_notice_t = 0.0
	_line_t = 0.0
	for l: Dictionary in _lines + ([] if _line.is_empty() else [_line]):
		if not l.has("until"):
			l["until"] = _now() + 4.0
	if not _line.is_empty() and _speech.modulate.a <= 0.0 and _now() > float(_line["until"]):
		_line = {}


## On the climb no bars and slots are down there: words go to the lower edge, under your feet and off your back.
func _go_low(on: bool) -> void:
	_low = on
	_rows.move_child(_prompt, 0 if on else 1)
	_room.custom_minimum_size.y = 0.0 if on else TWO_ROWS
	_card.visible = true
	_speech.visible = true


## Words over a black screen: the box and what is said come out on top of it.
func _in_the_dark(on: bool) -> void:
	if on == _dark:
		return
	_dark = on
	layer = Blackout.LAYER + 1 if on else 15
	for box in get_tree().get_nodes_in_group("dialogue_boxes"):
		(box as CanvasLayer).layer = Blackout.LAYER + 1 if on else 20


## A key hint nobody can see can't be pressed. The key still turns the page of a talk.
func _input(event: InputEvent) -> void:
	if (_dark or DeathCard.up) and DialogueBox.speaking == 0 and event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()


## Words and offers belong to the place you left; news may still be news.
func _leave() -> void:
	_scene = null
	_lines.clear()
	_line = {}
	_asks.clear()


## A menu, a shop or the loading screen is in front.
func _covered() -> bool:
	if Pace.screen or _scene == null or TitleCard.alone or DeathCard.alone():
		return true
	for n in get_tree().get_nodes_in_group("modal_ui") + get_tree().get_nodes_in_group("game_menu"):
		if n.get("is_open"):
			return true
	return false


func _tick_notice(delta: float) -> void:
	if not _later.is_empty() and quiet_for() >= FIGHT_OVER:
		for n in _later:
			_add_notice(n)
		_later.clear()
	if not _notice.is_empty():
		_notice_t += delta
		var stay: float = _notice["for"]
		if not _notices.is_empty() and not _notice.has("find"):         # others wait: only as long as it takes to read fast
			stay = 0.0 if _notice.quick and _notices[0].quick else minf(stay, 1.0 + _notice.text.length() * 0.028)
		_card.modulate.a = _alpha(_notice_t, stay)
		if _notice_t < stay + FADE_OUT:
			return
		_notice = {}
		_show_find(false)
	if not PlayerData.first_card.is_empty() and _find.holds != StringName(str(PlayerData.first_card.id)):
		_find.fill(StringName(str(PlayerData.first_card.id)), str(PlayerData.first_card.why))      # a frame of its own, long before it is shown
		return
	if _find_is_due():
		var id := _find.holds
		_notice = {"text": PlayerData.item(id).name, "title": "", "for": FindCard.STAY, "quick": false, "find": true}
		_notice_t = 0.0
		PlayerData.first_card = {}
		_show_find(true)
		_shade()
		_remember(_notice.text)
		UiSfx.play("equip", 0.9)
		UiSfx.play("coin", 0.7)
		return
	if not PlayerData.first_card.is_empty() and not in_fight() and _card.get_parent() == _high:
		_card.modulate.a = 0.0      # the next frame it is back down there, and the find comes first
		return
	while not _notices.is_empty() and not DeathCard.up and not (RoadQuiet.on and not _line.is_empty()):
		if land_shown() and _card.get_parent() == _high and not _notices[0].quick:
			break
		var n: Dictionary = _notices.pop_front()
		if n.has("until") and _now() > n.until:
			continue
		_notice = n
		_notice_t = 0.0
		_title.text = String(n.title).to_upper()
		_title.visible = n.title != ""
		_text.text = n.text
		var wide := _text.get_theme_font("font").get_string_size(n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, TEXT_SIZE).x > WIDEST
		_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide else TextServer.AUTOWRAP_OFF
		_text.custom_minimum_size.x = WIDEST if wide else 0.0
		_shade()
		_remember(n.text)
		if n.sound != &"":
			if Moments.is_one(n.sound):
				Moments.ring(String(n.sound))
			else:
				UiSfx.play(n.sound, 0.8)
		return
	_card.modulate.a = 0.0


## The hero has it, the fight is over and so is what was being said.
func _find_is_due() -> bool:
	return not PlayerData.first_card.is_empty() and not in_fight() and _line.is_empty() and _lines.is_empty() and not DeathCard.up \
			and not RoadQuiet.on and not land_shown() and _card.get_parent() == _rows and PlayerData.owns(StringName(str(PlayerData.first_card.id)))


func _show_find(on: bool) -> void:
	if on:
		_find.offer()
	_find.visible = on
	_title.get_parent().visible = not on


func _tick_line(delta: float) -> void:
	if RoadQuiet.on and not (_notice.is_empty() and _notices.is_empty()):      # one line at a time, a key you need first
		if _line.is_empty():
			return
		if _line_t < float(_line["for"]):
			if _line_t < float(_line["for"]) * 0.6:      # not yet read: it comes again
				_lines.push_front(_line.duplicate())
			_line["for"] = _line_t
	if not _line.is_empty():
		_line_t += delta
		var stay: float = _line["for"]
		if _line.shout and not _lines.is_empty():
			stay = minf(stay, 1.2)
		_speech.modulate.a = _alpha(_line_t, stay)
		if _line_t < stay + FADE_OUT:
			return
		_line = {}
	while not _lines.is_empty() and not DeathCard.up:
		var l: Dictionary = _lines.pop_front()
		if l.has("until") and _now() > l.until:
			continue
		_line = l
		_line_t = 0.0
		var words := String(l.text).replace("[", "(")
		var who := String(l.who).replace("[", "")
		_said.text = "[center]%s[/center]" % (words if who == "" else "[color=#f0cb85]%s[/color]   %s" % [who, words])
		var wide := _said.get_theme_font("normal_font").get_string_size(words if who == "" else who + "   " + words, HORIZONTAL_ALIGNMENT_LEFT, -1, SPEECH_SIZE).x + 4.0
		var most := minf(SPEECH_WIDEST, get_viewport().get_visible_rect().size.x - 80.0)
		if wide > most:      # two rows of much the same length
			wide = clampf(wide * 0.56 + 20.0, minf(420.0, most), most)
		_said.custom_minimum_size.x = wide
		_shade()
		_remember(l.text)
		return
	_speech.modulate.a = 0.0


static func _alpha(t: float, stay: float) -> float:
	return clampf(t / FADE_IN, 0.0, 1.0) if t < stay else clampf(1.0 - (t - stay) / FADE_OUT, 0.0, 1.0)


static func _remember(text: String) -> void:
	told.append(text)
	if told.size() > 40:
		told.pop_front()


## Where words stand now.
static func taken() -> Array[Rect2]:
	var out: Array[Rect2] = []
	if _it == null or not _it._rows.visible:
		return out
	if _it._card.modulate.a > 0.05:
		out.append(_it._card.get_global_rect())
	if _it._speech.modulate.a > 0.05:
		out.append(_it._speech.get_global_rect())
	if _it._prompt.modulate.a > 0.05:
		var box := Rect2()
		for c: Control in _it._prompt.get_children():
			if c.visible:
				box = c.get_global_rect() if not box.has_area() else box.merge(c.get_global_rect())
		out.append(box)
	return out


func _best_ask() -> Array:
	var best := []
	for id: int in _asks.keys():
		if not is_instance_id_valid(id):
			_asks.erase(id)
		elif best.is_empty() or _asks[id][0] > best[0]:
			best = _asks[id]
	return best


func _show_ask() -> void:
	var a := _best_ask()
	_prompt.modulate.a = 0.0 if a.is_empty() else 1.0      # keeps its room, so nothing above it jumps
	if a.is_empty():
		return
	var k := Controls.key(a[1]) if a[1] != "" else ""
	if _prompt_words.text != a[2]:
		_prompt_words.text = a[2]
	if _prompt_key.text != k:
		_prompt_key.text = k
		_prompt_key.visible = k != ""
	var k2 := Controls.key(a[3]) if a[3] != "" else ""
	if _or_key.text != k2 or _or_words.text != a[4]:
		_or_key.text = k2
		_or_words.text = a[4]
		_or_key.visible = k2 != ""
		_or_words.visible = k2 != ""


# --- The three rows -----------------------------------------------------------------

func _ready() -> void:
	_it = self
	layer = 15
	add_to_group(DeathCard.ASIDE)
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_rows = VBoxContainer.new()
	_rows.theme = UiTheme.get_theme()
	_rows.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_rows.offset_left = 60.0
	_rows.offset_right = -60.0
	_rows.offset_bottom = LOW
	_rows.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_rows.add_theme_constant_override("separation", 8)
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rows)
	_high = VBoxContainer.new()
	_high.theme = _rows.theme
	_high.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_high.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_high)

	_card = PanelContainer.new()
	_card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_plate = StyleBoxFlat.new()
	_plate.bg_color = Color(0.05, 0.045, 0.06, 0.72)
	_plate.set_corner_radius_all(6)
	_plate.content_margin_left = 16
	_plate.content_margin_right = 16
	_plate.content_margin_top = 4
	_plate.content_margin_bottom = 5
	_card.add_theme_stylebox_override("panel", _plate)
	_card.modulate.a = 0.0
	_rows.add_child(_card)
	var col := UiTheme.vbox(0)
	_card.add_child(col)
	_title = _words(12, UiTheme.C.gold)
	_title.add_theme_font_override("font", UiTheme.font("heading"))
	col.add_child(_title)
	_text = _words(TEXT_SIZE, UiTheme.C.ivory)
	col.add_child(_text)
	_find = FindCard.new()
	_find.visible = false
	_card.add_child(_find)

	_speech = PanelContainer.new()
	_speech.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_speech.add_theme_stylebox_override("panel", _plate)
	_speech.modulate.a = 0.0
	_said = RichTextLabel.new()
	_said.bbcode_enabled = true
	_said.fit_content = true
	_said.scroll_active = false
	_said.add_theme_font_size_override("normal_font_size", SPEECH_SIZE)
	_said.add_theme_color_override("default_color", Color(1.0, 0.96, 0.86))
	_said.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.04, 0.9))
	_said.add_theme_constant_override("outline_size", 6)
	_said.add_theme_constant_override("line_separation", -3)
	_speech.add_child(_said)
	_room = VBoxContainer.new()
	_room.alignment = BoxContainer.ALIGNMENT_END
	_room.custom_minimum_size.y = TWO_ROWS
	_room.add_child(_speech)
	_rows.add_child(_room)

	_prompt = UiTheme.hbox(9)
	_prompt.alignment = BoxContainer.ALIGNMENT_CENTER
	_prompt.custom_minimum_size.y = 32.0
	_prompt.modulate.a = 0.0
	_rows.add_child(_prompt)
	_prompt_key = UiTheme.label("E", "KeyCap")
	_prompt_key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_prompt_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_prompt.add_child(_prompt_key)
	_prompt_words = _words(20, Color(1, 0.93, 0.78))
	_prompt.add_child(_prompt_words)
	_or_key = UiTheme.label("", "KeyCap")
	_or_key.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_or_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_or_key.visible = false
	_prompt.add_child(_or_key)
	_or_words = _words(20, Color(1, 0.93, 0.78))
	_or_words.visible = false
	_prompt.add_child(_or_words)
	for k: Label in [_prompt_key, _or_key]:       # over the world, not over a page: dark enough for pale ground
		k.add_theme_font_size_override("font_size", 13)
		k.add_theme_stylebox_override("normal", UiTheme.box(Color(0.05, 0.04, 0.05, 0.72), Color(UiTheme.C.gold, 0.8), 1, 3, Vector4(7, 2, 7, 2)))
	for c: Control in _rows.find_children("*", "Control", true, false):
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE


## Dark enough behind the letters for snow at noon.
func _shade() -> void:
	_plate.bg_color.a = 0.85 if EssentialsSettings.get_value("text_contrast") else 0.72


func _words(size: int, color: Color) -> Label:
	var l := UiTheme.label("")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.05, 0.04, 0.05, 0.85))
	l.add_theme_constant_override("outline_size", 6)
	return l


func _exit_tree() -> void:
	if _it == self:
		_it = null
