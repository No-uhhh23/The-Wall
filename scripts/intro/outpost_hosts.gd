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
var _corner: QuestCorner
var _tracker: QuestCorner.Part
var _center: Label
var _center_dusk: TextureRect
var _card: TitleCard
var props: TourProps              # the boot, the stone and the keys the tour talks about
var _fade: ColorRect
var _waypoint: Label3D
var _waypoint_target: Variant = null   # Node3D or Vector3
var waypoint_needed := false           # on the climb the road leads: only for who seems lost
var _waypoint_asked := false           # directions, not a quest: shown even with quests put away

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
	props = TourProps.new()
	props.name = "TourProps"
	props.hosts = self
	main.add_child(props)
	props.build()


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


## When several are in reach, the one the player looks at wins (AimedAt). priority shifts that by PRIORITY each:
## the main questline uses 1 so "Show the lantern to Ilse Vane" beats "Trade with Ilse Vane" while that step is
## waiting, but not somebody else you are looking at. Below 0: only when nobody to talk to is about as central.
## For someone who can die or leave, capture a weakref (see place_of), not them.
func add_interaction(where: Callable, radius: float, text: Callable, run: Callable, enabled: Callable = func() -> bool: return true, priority := 0) -> void:
	_interactables.append({"pos": where, "radius": radius, "text": text, "run": run, "enabled": enabled, "priority": priority})


## The town builder, or null in a scene without one.
func town() -> TownBuilder:
	var found := get_parent().find_children("*", "TownBuilder", true, false)
	return found[0] as TownBuilder if not found.is_empty() else null


func _register_interactions() -> void:
	var not_intro := func() -> bool: return not intro_active
	for guard: Node in get_tree().get_nodes_in_group("guard_station"):      # the Armory's practice arm
		add_interaction(guard.spot, 1.3, func() -> String: return "Hold a shield against the practice arm", guard.bout,
			func() -> bool: return not intro_active and not guard.is_open, -1)
	for table: Node in get_tree().get_nodes_in_group("rune_station"):      # the slate on Vell's table
		add_interaction(table.spot, 1.2, func() -> String: return "Cut runes into the slate", table.cut,
			func() -> bool: return not intro_active and not table.is_open, -1)
	for clamp_: Node in get_tree().get_nodes_in_group("seam_station"):     # the strap in the clamp at Needle & Hem
		add_interaction(clamp_.spot, 1.2, func() -> String: return "Sew a strap for your pack", clamp_.sew,
			func() -> bool: return not intro_active and not clamp_.is_open, -1)
	for lane: Node in get_tree().get_nodes_in_group("range_station"):       # the Grey Goose's butts
		add_interaction(lane.spot, 1.4, func() -> String: return "Try a bow on the range", lane.round_,
			func() -> bool: return not intro_active and not lane.is_open, -1)
	add_interaction(func() -> Vector3: return guide.global_position if is_instance_valid(guide) else Vector3(0, -999, 0), 3.0,
		func() -> String: return "Talk to %s" % L.GUIDE, _talk_guide, not_intro)
	add_interaction(func() -> Vector3: return innkeeper.global_position if is_instance_valid(innkeeper) else Vector3(0, -999, 0), 3.0,
		func() -> String: return "Talk to %s" % L.INNKEEPER, _talk_innkeeper, not_intro)
	add_interaction(func() -> Vector3: return assessor.global_position if is_instance_valid(assessor) else Vector3(0, -999, 0), 3.0,
		func() -> String:
			return "Sell loot (%d gold)" % Journey.loot_value() if Journey.loot_value() > 0 else "Talk to %s" % L.ASSESSOR,
		_talk_assessor, not_intro)
	add_interaction(_bed_at, 1.5,
		func() -> String: return "Sleep", _use_bed, not_intro)
	# doors (scripts/outpost/town/doors/): anybody to talk to comes first
	add_interaction(DoorKeeper.where, 4.0,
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


const PRIORITY := 0.2      # radians
var _look := 0      # frames until the next look at who and what is near
var _looked := 0    # looks so far
var _looked_from := Vector3.INF


func _update_prompt() -> void:
	if not is_instance_valid(player) or dialogue.is_open or _busy or player.mount != null:      # in the saddle E gets you down first
		_current = {}
		_look = 0
		AimedAt.first(self, INF)
		Notices.ask(self, "", "")
		return
	_look -= 1
	if _look > 0:
		return
	_look = 4
	var last := _current
	_current = {}
	var best := INF
	var cost := INF      # without what holds on to the last one
	# What is across the town needn't be asked about at every look: the further off, the later again
	# (never more than 7 looks, a third of a second).
	_looked += 1
	var from := player.global_position
	var jumped := from.distance_squared_to(_looked_from) > 9.0      # carried off somewhere: everybody anew
	_looked_from = from
	for it: Dictionary in _interactables:
		if it.get("next", 0) > _looked and not jumped:
			continue
		if not it["enabled"].call():
			it["next"] = _looked + 2
			continue
		var at: Vector3 = it["pos"].call()
		var off: float = from.distance_to(at) - it["radius"]
		if off >= 0.0:
			it["next"] = _looked + clampi(int(off / 4.0), 1, 7)
			continue
		var c := AimedAt.cost(player, at) - PRIORITY * int(it.get("priority", 0))
		var held := c - (AimedAt.HOLD if is_same(it, last) else 0.0)
		if held < best:
			best = held
			cost = c
			_current = it
	if not AimedAt.first(self, cost):
		_current = {}
	Notices.ask(self, "interact", "" if _current.is_empty() else String(_current["text"].call()), 2)


var _said := -1

func _talk_guide() -> void:
	brain_of(guide).face_point(player.global_position)
	if String(Journey.current_step(Journey.QUEST).get("id", "")) == "cross":
		await dialogue.say(L.GUIDE_DIRECTIONS)
		return
	var more: Array = L.GUIDE_HINTS.duplicate()
	if L.GUIDE_CLASS.has(SaveGame.class_id):
		more.append(L.GUIDE_CLASS[SaveGame.class_id])
	_said = (_said + 1) % more.size() if _said >= 0 else more.size() - 1      # yours first, and none twice running
	await dialogue.say([more[_said]])


## The first time you come home from over there, Odric is waiting at the gate with his slate. If you
## came home by the Moonwell he is sitting by that instead, once.
func welcome_home() -> void:
	if Journey.flags.get("came_home", false) or not L.NOTICED.has(SaveGame.class_id):
		return
	var by_the_well := player.global_position.distance_to(MoonwellWake.well_point(town())) < 9.0
	if by_the_well and Journey.flags.get("came_wet", false):
		return
	var g := brain_of(guide)
	var at := spot("TourWallGate")
	if by_the_well:
		at = MoonwellWake.well_point(town())
		var to_town := spot("TourInn") - at
		to_town.y = 0.0
		at += to_town.normalized() * 6.4
		at.y = spot("TourWallGate").y + 0.2
	g.place(at)
	g.watch = player
	set_waypoint(guide, L.GUIDE)
	var left := 240.0
	while left > 0.0:
		await get_tree().create_timer(0.3, false).timeout
		if not is_inside_tree() or not is_instance_valid(guide):
			return
		left -= 0.3
		if player.global_position.distance_to(guide.global_position) < 5.5 and not player.has_node("MoonwellWake") and not dialogue.is_open and not _busy:
			break
	if _waypoint_target is Node and _waypoint_target == guide:
		set_waypoint(null)
	if left <= 0.0:
		return
	_busy = true
	g.face_point(player.global_position)
	if by_the_well:
		Journey.flags["came_wet"] = true
		await dialogue.say(L.HOME_WET)
	else:
		Journey.flags["came_home"] = true
		await dialogue.say(L.HOME_AGAIN + L.HOME_WHY.get(Journey.flags.get("choices", {}).get("why_climb", "gold"), []))
		if Journey.has_loot():
			set_waypoint(assessor, L.ASSESSOR)
	_busy = false
	Journey.save()
	g.town = town()
	g.go_to(spot("TourInn"))


func _talk_innkeeper() -> void:
	var cost := Journey.night_cost()
	if Journey.nights_paid() > 0:
		await dialogue.say([[L.INNKEEPER, L.INNKEEPER_ROOM_READY]])
		return
	var pick := await dialogue.ask(L.INNKEEPER, L.INNKEEPER_NO_ROOM,
		["Pay %d gold for a night (you have %d)" % [cost, Journey.gold()], "Not now."])
	if pick != 0:
		return
	if Journey.pay_night():
		toast("Paid %d gold. A bed for tonight." % cost)
		props.refresh()
		await dialogue.say([[L.INNKEEPER, L.INNKEEPER_PAID]])
	else:
		await dialogue.say([[L.INNKEEPER, L.INNKEEPER_BROKE]])


func _talk_assessor() -> void:
	brain_of(assessor).face_point(player.global_position)
	if Journey.loot_value() <= 0:
		await dialogue.say([[L.ASSESSOR, L.ASSESSOR_NOTHING]])
		return
	var earned := Journey.loot_value()
	if Journey.flags.get("sold_first", false):
		await dialogue.say([[L.ASSESSOR, L.ASSESSOR_SOLD]])
	else:       # the first time, piece by piece
		Journey.flags["sold_first"] = true
		var lines: Array = L.ASSESSOR_FIRST.duplicate()
		var odd := false
		for e in Journey.sellable():
			if L.ASSESSOR_READS.has(String(e["id"])):
				lines.append(L.ASSESSOR_READS[String(e["id"])])
			else:
				odd = true
		if odd:
			lines.append(L.ASSESSOR_READS["other"])
		await dialogue.say(lines + L.ASSESSOR_WHY.get(Journey.flags.get("choices", {}).get("why_climb", ""), []))
	Journey.sell_all_loot()
	if _waypoint_target is Node and _waypoint_target == assessor:
		set_waypoint(null)
	toast("+%d gold" % earned)


## The bed in Room 1, while you stand by it and look at it.
func _bed_at() -> Vector3:
	var side := spot("FirstNightBed")
	if player.global_position.distance_to(side) > 4.0:
		return BedSide.NOWHERE
	var t := town()
	var inn: Dictionary = t.building_named("LastHearthInn") if t else {}
	if inn.is_empty():
		return side
	return BedSide.meets(player, Transform3D((inn.node as Node3D).global_basis, side) * Transform3D(Basis(), Vector3(0.9, 0, 0)), BedSide.SINGLE)


func _use_bed() -> void:
	if Journey.nights_paid() <= 0:
		toast(L.BED_NOT_PAID % Journey.night_cost())
		return
	Journey.sleep_night()
	props.refresh()
	await sleep_sequence(L.NIGHT)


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
	hud.layer = Blackout.LAYER
	add_child(hud)

	_fade = ColorRect.new()
	_fade.color = Color(0.02, 0.02, 0.03, 0.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_fade)
	Blackout.watch(_fade)

	_center = _label(46, Color(0.98, 0.9, 0.74))
	_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_center.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_center.modulate.a = 0.0
	hud.add_child(_center)
	_center_dusk = TextureRect.new()       # a soft dark band under the words: they stand before a bright sky too
	_center_dusk.texture = TitleCard.soft_band(Color(0.03, 0.02, 0.05), 0.66)
	_center_dusk.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_center_dusk.stretch_mode = TextureRect.STRETCH_SCALE
	_center_dusk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_center_dusk.show_behind_parent = true
	_center.add_child(_center_dusk)
	_card = TitleCard.new()
	hud.add_child(_card)

	# Quest tracker, under the minimap.
	_corner = QuestCorner.of(main)
	_tracker = _corner.part(Color(0.95, 0.76, 0.42), true)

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
	var room := _center.size
	var wide := minf(_center.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, room.x)
	var tall := _center.get_line_count() * _center.get_line_height()
	_center_dusk.size = Vector2(wide + size * 8.0, tall + size * 2.6)
	_center_dusk.position = (room - _center_dusk.size) * 0.5
	var tw := create_tween()
	tw.tween_property(_center, "modulate:a", 1.0, 0.7)
	tw.tween_interval(hold)
	tw.tween_property(_center, "modulate:a", 0.0, 0.7)
	await tw.finished


## The card a new stretch of the story opens with.
func show_title(title: String, under := "", hold := 2.0, dusk := true, high := false) -> void:
	await _card.play(title, under, hold, dusk, high)


## The same while you stand in the middle of the picture: in the upper third, alone on the screen. `then`: the words
## that follow under the same sign.
func show_chapter(title: String, under: String, then: Array = []) -> void:
	await _card.play(title, under, 1.8, true, true, then)


## The first night's dream (ShadowPlay), over the dark. The words come up one at a time.
func dream(lines: Array) -> void:
	var play := ShadowPlay.new()
	hud.add_child(play)
	hud.move_child(play, _center.get_index())
	await play.show_scene(6)
	for line: String in lines:
		await show_center(line, 2.6, 34)
	await play.go_dark(1.4)
	play.queue_free()


## Thought lines at the bottom of the screen that do not stop the player.
func subtitle(lines: Array, per_line := 3.6) -> void:
	for line in lines:
		Notices.say(line[0], line[1], per_line)
		await create_tween().tween_interval(Notices.stay(line[1], per_line) + 0.5).finished


func toast(text: String) -> void:
	Notices.tell(text)
	await create_tween().tween_interval(3.4).finished


## Point the waypoint at a node or a position; null hides it. `asked` is for
## directions the player asked somebody for.
func set_waypoint(target: Variant, label := "", asked := false) -> void:
	_waypoint_target = target
	_waypoint_asked = asked
	_waypoint.set_meta("label", label)
	_waypoint.visible = _waypoint_wanted()


func _waypoint_wanted() -> bool:
	return _waypoint_target != null and not (RoadQuiet.on and not waypoint_needed) and (_waypoint_asked or not QuestCorner.hidden())


func _update_waypoint() -> void:
	_waypoint.visible = _waypoint_wanted()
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
	_waypoint.pixel_size = 0.0018 if RoadQuiet.on else 0.0009      # nothing else shows the way on the climb
	_waypoint.text = "▼"   # the words are in the tracker and on the compass
	_waypoint.modulate.a = 0.55 + 0.45 * absf(sin(Time.get_ticks_msec() * 0.003))


## During the intro the tracker shows the director's objective instead.
func show_objective(seconds: float) -> void:
	_corner.show_for(seconds)


func set_intro_objective(text: String) -> void:
	_intro_objective = text
	_refresh_tracker()


func _refresh_tracker() -> void:
	if intro_active:
		_tracker.put("Arrival", _intro_objective)
		return
	var id := Journey.active_quest_id()
	if id == &"":
		_tracker.put("", "")
		return
	_tracker.put(Journey.quests[String(id)]["title"], Journey.step_label(Journey.current_step(id)))
