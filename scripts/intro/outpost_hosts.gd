class_name OutpostHosts
extends Node
## The people who run the outpost, plus the small HUD bits the intro and the
## lodging loop need. Journey adds one of these to main.tscn every time it loads.
##
##   * NPCs: the guide (Odric), the innkeeper (Ilsabet) and the assessor at
##     the Loot Exchange (Quillon). Placed at the outpost thread's markers.
##   * Interactions (E): talk, pay for a night, sell loot, sleep in your bed.
##   * HUD: dialogue box, quest tracker, "E" prompt, waypoint, toasts, fades.
##
## While the intro runs, IntroDirector sets `intro_active` and drives everything.

const DoorKeeper := preload("res://scripts/outpost/town/doors/door_keeper.gd")
const ADVENTURER := preload("res://scenes/characters/adventurer.tscn")
const L := preload("res://scripts/intro/intro_lines.gd")

## Where things were before the outpost makeover, used if a marker is missing.
const FALLBACK := {
	"OutpostArrival": Vector3(-100, 0, 36),
	"TourMarket": Vector3(6, 0, -8),
	"TourShrine": Vector3(0, 0, -78),
	"TourDuelRing": Vector3(-38, 0, -80),
	"TourExchange": Vector3(48, 0, -95),
	"TourWallGate": Vector3(0, 0, -168),
	"TourInn": Vector3(30, 0, -24),
	"InnDoor": Vector3(34, 0, -24),
	"InnkeeperSpot": Vector3(31, 0, -19),
	"FirstNightBed": Vector3(31, 0, -28),
	"FirstNightRoomDoor": Vector3(32, 0, -27),
}

var intro_active := false

var main: Node
var player: Adventurer
var guide: Adventurer
var innkeeper: Adventurer
var assessor: Adventurer

var dialogue: DialogueBox
var hud: CanvasLayer
var _tracker_title: Label
var _tracker_text: Label
var _tracker_gold: Label
var _tracker: PanelContainer
var _prompt: Label
var _toast: Label
var _center: Label
var _subtitle: Label
var _fade: ColorRect
var _waypoint: Label3D
var _waypoint_target: Variant = null   # Node3D or Vector3

var _interactables: Array = []   # [{pos: Callable -> Vector3, radius, text: Callable, run: Callable, enabled: Callable, priority}]
var _current: Dictionary = {}
var _busy := false
var _intro_objective := ""


func _ready() -> void:
	main = get_parent()
	player = main.get_node_or_null("Player")
	_build_hud()
	dialogue = DialogueBox.new()
	dialogue.player = player
	add_child(dialogue)
	_spawn_people()
	_register_interactions()
	Journey.quest_changed.connect(func(_id: StringName) -> void: _refresh_tracker())
	Journey.gold_changed.connect(func(_g: int) -> void: _refresh_tracker())
	_refresh_tracker()


# ----------------------------------------------------------------- markers

## Global position of an outpost marker by node name (see FALLBACK for names).
func spot(marker: String) -> Vector3:
	var n := _marker(marker)
	if n:
		return n.global_position
	return FALLBACK.get(marker, Vector3.ZERO)


func spot_yaw(marker: String) -> float:
	var n := _marker(marker)
	return n.global_rotation.y if n else NAN


var _marker_cache := {}   # name -> [Node3D or null, msec looked up]


## Finds a marker node; searching the whole outpost is slow, so results
## (including misses) are cached for a few seconds.
func _marker(marker: String) -> Node3D:
	var now := Time.get_ticks_msec()
	var hit: Array = _marker_cache.get(marker, [])
	if not hit.is_empty() and (is_instance_valid(hit[0]) or (hit[0] == null and now - hit[1] < 3000)):
		return hit[0]
	var n := main.find_child(marker, true, false) as Node3D
	_marker_cache[marker] = [n, now]
	return n


# ------------------------------------------------------------------ people

func _spawn_people() -> void:
	guide = _make_npc(L.GUIDE, "metal", "male", spot("TourInn"))
	innkeeper = _make_npc(L.INNKEEPER, "life", "female", spot("InnkeeperSpot"))
	assessor = _make_npc(L.ASSESSOR, "water", "male", _assessor_spot())
	innkeeper.walk_speed = 3.0


## Behind the Loot Exchange counter if the outpost marks one, else beside the stop.
func _assessor_spot() -> Vector3:
	for n in get_tree().get_nodes_in_group("npc_spots"):
		if "Exchange" in String(n.name) or "Loot" in String(n.name):
			return (n as Node3D).global_position
	return spot("TourExchange") + Vector3(2.0, 0, 0)


func _make_npc(npc_name: String, cls: String, sex: String, at: Vector3) -> Adventurer:
	var a: Adventurer = ADVENTURER.instantiate()
	a.name = npc_name
	a.display_name = npc_name
	a.class_id = cls
	a.sex = sex
	a.add_to_group("story_npcs")
	var brain := GuideBrain.new()
	brain.name = "GuideBrain"
	a.add_child(brain)
	main.add_child(a)
	a.global_position = at + Vector3(0, 0.15, 0)
	brain.watch = player
	return a


func brain_of(a: Adventurer) -> GuideBrain:
	return a.get_node("GuideBrain")


# ------------------------------------------------------------ interactions

## Where a person is, or far below the ground once they are gone.
static func place_of(ref: WeakRef) -> Vector3:
	var n: Variant = ref.get_ref()
	return (n as Node3D).global_position if n is Node3D else Vector3(0, -999, 0)


## priority: when several are in reach, the highest priority wins, then the
## nearest (the main questline uses 1 so "Show the lantern to Ilse Vane"
## beats "Trade with Ilse Vane" while that step is waiting).
## For someone who can die or leave, capture a weakref (see place_of), not them.
func add_interaction(where: Callable, radius: float, text: Callable, run: Callable, enabled: Callable = func() -> bool: return true, priority := 0) -> void:
	_interactables.append({"pos": where, "radius": radius, "text": text, "run": run, "enabled": enabled, "priority": priority})


## The town builder, or null in a scene without one.
func town() -> TownBuilder:
	var found := get_parent().find_children("*", "TownBuilder", true, false)
	return found[0] as TownBuilder if not found.is_empty() else null


func _register_interactions() -> void:
	var not_intro := func() -> bool: return not intro_active
	add_interaction(func() -> Vector3: return guide.global_position if is_instance_valid(guide) else Vector3(0, -999, 0), 3.0,
		func() -> String: return "Talk to %s" % L.GUIDE, _talk_guide, not_intro)
	add_interaction(func() -> Vector3: return innkeeper.global_position if is_instance_valid(innkeeper) else Vector3(0, -999, 0), 3.0,
		func() -> String: return "Talk to %s" % L.INNKEEPER, _talk_innkeeper, not_intro)
	add_interaction(func() -> Vector3: return assessor.global_position if is_instance_valid(assessor) else Vector3(0, -999, 0), 3.0,
		func() -> String:
			return "Sell loot (%d gold)" % Journey.loot_value() if Journey.loot_value() > 0 else "Talk to %s" % L.ASSESSOR,
		_talk_assessor, not_intro)
	add_interaction(func() -> Vector3: return spot("FirstNightBed"), 2.6,
		func() -> String: return "Sleep", _use_bed, not_intro)
	# doors (scripts/outpost/town/doors/): anybody to talk to comes first
	add_interaction(func() -> Vector3: return player.global_position if DoorKeeper.at_hand() else Vector3(0, -999, 0), 1.0,
		DoorKeeper.words, DoorKeeper.use, func() -> bool: return true, -1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("interact") and not _current.is_empty() and not _busy and not dialogue.is_open:
		get_viewport().set_input_as_handled()
		_busy = true
		await _current["run"].call()
		_busy = false


func _process(_delta: float) -> void:
	_update_prompt()
	_update_waypoint()


func _update_prompt() -> void:
	_current = {}
	if not is_instance_valid(player) or dialogue.is_open or _busy:
		_prompt.visible = false
		return
	var best := INF
	var best_pri := -1
	for it in _interactables:
		if not it["enabled"].call():
			continue
		var d: float = player.global_position.distance_to(it["pos"].call())
		var pri: int = it.get("priority", 0)
		if d < it["radius"] and (pri > best_pri or (pri == best_pri and d < best)):
			best = d
			best_pri = pri
			_current = it
	_prompt.visible = not _current.is_empty()
	if _prompt.visible:
		_prompt.text = "E   %s" % _current["text"].call()


func _talk_guide() -> void:
	brain_of(guide).face_point(player.global_position)
	await dialogue.say([L.GUIDE_HINTS[randi() % L.GUIDE_HINTS.size()]])


func _talk_innkeeper() -> void:
	var cost := Journey.night_cost()
	if Journey.nights_paid() > 0:
		await dialogue.say([[L.INNKEEPER, L.INNKEEPER_ROOM_READY]])
		return
	var pick := await dialogue.ask(L.INNKEEPER, L.INNKEEPER_NO_ROOM % cost,
		["Pay %d gold for a night (you have %d)" % [cost, Journey.gold()], "Not now."])
	if pick != 0:
		return
	if Journey.pay_night():
		toast("Paid %d gold. A bed for tonight." % cost)
		await dialogue.say([[L.INNKEEPER, L.INNKEEPER_PAID]])
	else:
		await dialogue.say([[L.INNKEEPER, L.INNKEEPER_BROKE % [Journey.gold(), cost]]])


func _talk_assessor() -> void:
	brain_of(assessor).face_point(player.global_position)
	if Journey.loot_value() <= 0:
		await dialogue.say([[L.ASSESSOR, L.ASSESSOR_NOTHING]])
		return
	var names := []
	for e in Journey.sellable():
		names.append(e["name"] if e["count"] == 1 else "%s x%d" % [e["name"], e["count"]])
	var what := ", ".join(names)
	var earned := Journey.loot_value()
	await dialogue.say([[L.ASSESSOR, L.ASSESSOR_SOLD % [what, earned]]])
	Journey.sell_all_loot()
	toast("+%d gold" % earned)


func _use_bed() -> void:
	if Journey.nights_paid() <= 0:
		toast(L.BED_NOT_PAID % Journey.night_cost())
		return
	Journey.sleep_night()
	await sleep_sequence(L.NIGHT.slice(0, 1) + L.NIGHT.slice(2))


## Fade out, show the night lines, fade back in by the bed.
func sleep_sequence(lines: Array) -> void:
	await fade_to(1.0, 1.2)
	for t in lines:
		await show_center(t, 2.4)
	player.global_position = spot("FirstNightBed") + Vector3(0, 0.3, 0)
	player.velocity = Vector3.ZERO
	await fade_to(0.0, 1.4)


# ---------------------------------------------------------------------- HUD

func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = 15
	add_child(hud)

	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.02, 0.03, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_fade)

	_center = _label(46, Color(0.98, 0.9, 0.74))
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_center.modulate.a = 0.0
	hud.add_child(_center)

	_subtitle = _label(24, Color(0.92, 0.9, 0.86))
	_subtitle.anchor_left = 0.15
	_subtitle.anchor_right = 0.85
	_subtitle.anchor_top = 1.0
	_subtitle.anchor_bottom = 1.0
	_subtitle.offset_top = -150
	_subtitle.offset_bottom = -90
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.add_theme_constant_override("outline_size", 8)
	_subtitle.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.7))
	_subtitle.modulate.a = 0.0
	hud.add_child(_subtitle)

	_prompt = _label(22, Color(1, 0.93, 0.78))
	_prompt.anchor_left = 0.5
	_prompt.anchor_right = 0.5
	_prompt.anchor_top = 1.0
	_prompt.anchor_bottom = 1.0
	_prompt.offset_left = -300
	_prompt.offset_right = 300
	_prompt.offset_top = -270
	_prompt.offset_bottom = -236
	_prompt.add_theme_constant_override("outline_size", 8)
	_prompt.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.85))
	_prompt.visible = false
	hud.add_child(_prompt)

	_toast = _label(22, Color(1, 0.86, 0.5))
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_left = -400
	_toast.offset_right = 400
	_toast.offset_top = 90
	_toast.offset_bottom = 130
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.85))
	_toast.modulate.a = 0.0
	hud.add_child(_toast)

	# Quest tracker, top right.
	_tracker = PanelContainer.new()
	_tracker.anchor_left = 1.0
	_tracker.anchor_right = 1.0
	_tracker.offset_left = -380
	_tracker.offset_right = -20
	_tracker.offset_top = 20
	_tracker.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.06, 0.05, 0.62)
	sb.border_color = Color(0.8, 0.62, 0.34, 0.8)
	sb.border_width_left = 3
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 16
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	_tracker.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	_tracker.add_child(col)
	_tracker_title = _label(15, Color(0.95, 0.76, 0.42))
	_tracker_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(_tracker_title)
	_tracker_text = _label(19, Color(0.95, 0.93, 0.88))
	_tracker_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_tracker_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tracker_text.custom_minimum_size.x = 320
	col.add_child(_tracker_text)
	_tracker_gold = _label(15, Color(1, 0.84, 0.4, 0.85))
	_tracker_gold.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	col.add_child(_tracker_gold)
	hud.add_child(_tracker)
	Minimap.sit_below(_tracker)

	_waypoint = Label3D.new()
	_waypoint.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_waypoint.no_depth_test = true
	_waypoint.fixed_size = true
	_waypoint.pixel_size = 0.0009
	_waypoint.font_size = 30
	_waypoint.outline_size = 10
	_waypoint.modulate = Color(1, 0.82, 0.42)
	_waypoint.outline_modulate = Color(0.12, 0.06, 0.02, 0.9)
	_waypoint.render_priority = 10
	_waypoint.visible = false
	main.add_child.call_deferred(_waypoint)


func _label(size: int, color: Color) -> Label:
	var l := Label.new()
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func fade_to(alpha: float, time: float) -> void:
	var tw := create_tween()
	tw.tween_property(_fade, "color:a", alpha, time)
	await tw.finished


func set_black(alpha: float) -> void:
	_fade.color.a = alpha


## Big centred text (chapter titles, night lines). Fades in, holds, fades out.
func show_center(text: String, hold: float, size := 46) -> void:
	_center.text = text
	_center.add_theme_font_size_override("font_size", size)
	var tw := create_tween()
	tw.tween_property(_center, "modulate:a", 1.0, 0.7)
	tw.tween_interval(hold)
	tw.tween_property(_center, "modulate:a", 0.0, 0.7)
	await tw.finished


## Thought lines at the bottom of the screen that do not stop the player.
func subtitle(lines: Array, per_line := 3.6) -> void:
	for line in lines:
		var who: String = line[0]
		_subtitle.text = line[1] if who == "" else "%s:  %s" % [who, line[1]]
		var tw := create_tween()
		tw.tween_property(_subtitle, "modulate:a", 1.0, 0.5)
		tw.tween_interval(per_line)
		tw.tween_property(_subtitle, "modulate:a", 0.0, 0.6)
		await tw.finished


func toast(text: String) -> void:
	_toast.text = text
	var tw := create_tween()
	tw.tween_property(_toast, "modulate:a", 1.0, 0.25)
	tw.tween_interval(2.6)
	tw.tween_property(_toast, "modulate:a", 0.0, 0.6)


## Point the waypoint at a node or a position; null hides it.
func set_waypoint(target: Variant, label := "") -> void:
	_waypoint_target = target
	_waypoint.set_meta("label", label)
	_waypoint.visible = target != null


func _update_waypoint() -> void:
	if _waypoint_target == null or not is_instance_valid(player) or not _waypoint.is_inside_tree():
		return
	var p: Vector3
	if _waypoint_target is Node3D:
		if not is_instance_valid(_waypoint_target):
			_waypoint.visible = false
			return
		p = (_waypoint_target as Node3D).global_position + Vector3(0, 2.9, 0)
	else:
		p = _waypoint_target + Vector3(0, 2.4, 0)
	_waypoint.global_position = p
	_waypoint.text = "▼"   # the words are in the tracker and on the compass
	_waypoint.modulate.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.003))


## During the intro the tracker shows the director's objective instead.
func set_intro_objective(text: String) -> void:
	_intro_objective = text
	_refresh_tracker()


func _refresh_tracker() -> void:
	if intro_active:
		_tracker.visible = _intro_objective != ""
		_tracker_title.text = "ARRIVAL"
		_tracker_text.text = _intro_objective
		_tracker_gold.text = ""
		_tracker_gold.visible = false
		return
	var id := Journey.active_quest_id()
	if id == &"":
		_tracker.visible = false
		return
	var q: Dictionary = Journey.quests[String(id)]
	_tracker.visible = true
	var chapter: String = Journey.quest_def(id).get("chapter", "")
	_tracker_title.text = String(q["title"]).to_upper() if chapter == "" else "%s  ·  %s" % [chapter.to_upper(), String(q["title"]).to_upper()]
	_tracker_text.text = Journey.step_label(Journey.current_step(id))
	_tracker_gold.visible = true
	_tracker_gold.text = "Gold %d     Nights paid %d" % [Journey.gold(), Journey.nights_paid()]
