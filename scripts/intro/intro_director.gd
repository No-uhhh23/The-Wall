class_name IntroDirector
extends Node
## Runs the first evening: the climb up the cliff, the meeting with the guide,
## the tour and the rules, the innkeeper and the free first night.
## Journey adds it to main.tscn until SaveGame.intro_done is true.
##
## Stages: climb -> greet -> tour -> inn -> bed -> morning (intro done).
## Each safe ledge, stage and stop of the tour is kept in SaveGame.extra["intro"], and Continue takes the evening up
## there: {stage, ledge (Vector2: leg, metres), falls, skipped, stops (heard), toured, pos, yaw}.

const L := preload("res://scripts/intro/intro_lines.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

var hosts: OutpostHosts
var skip_climb := false

var main: Node
var player: Adventurer
var trail: ClimbTrail
var _checkpoint := 0          # the highest leg reached
var _falls := 0
var _beats_shown := {}
var _stage := "climb"
var _saved_fall_limit := -40.0
var _zone_label: CanvasItem
var _stops: Array = []         # of the tour, heard
var _ledge_u := -INF           # the highest safe ledge kept


const FOOT := Vector2(-1, 0)     # before the first ledge: where the trail begins

func _keep(stage: String, ledge := FOOT) -> void:
	SaveGame.extra["intro"] = {"stage": stage, "ledge": ledge, "falls": _falls, "skipped": skip_climb,
		"stops": _stops.duplicate(), "toured": _toured, "pos": player.global_position, "yaw": player.rotation.y}
	Journey.save()


func _ready() -> void:
	main = get_parent()
	player = main.get_node("Player")
	hosts.intro_active = true
	RoadQuiet.end()
	player.fall.off = true   # the climb and the tour have their own way of picking you up
	if SaveGame.nights_paid <= 0 and not SaveGame.intro_done:
		SaveGame.nights_paid = 1   # the free first night (running main.tscn directly)
	_zone_label = main.get_node_or_null("HUD/ZoneLabel")
	if "fall_limit" in main:
		_saved_fall_limit = main.fall_limit
	# The guide waits at the top of the trail.
	var arrive := hosts.spot("OutpostArrival")
	var g := hosts.brain_of(hosts.guide)
	g.place(arrive + Vector3(0, 0, -9))
	g.watch = null
	g.town = hosts.town()   # lead along the streets, not through the houses
	var kept: Dictionary = SaveGame.extra.get("intro", {}) if SaveGame.intro_stage(SaveGame.extra) != "" and SaveGame.loaded else {}
	_falls = kept.get("falls", 0)
	_stops = (kept.get("stops", []) as Array).duplicate()
	_toured = kept.get("toured", false)
	skip_climb = skip_climb or kept.get("skipped", false)
	match kept.get("stage", ""):
		"tour", "inn", "bed":
			_take_up.call_deferred(kept)
		"greet":
			_start_at_top.call_deferred(arrive)
		_:
			if skip_climb:
				_start_at_top.call_deferred(arrive)
			else:
				_start_climb.call_deferred(arrive, kept.get("ledge", FOOT))


## Goes on with Odric where the two of you were.
func _take_up(kept: Dictionary) -> void:
	var gate := ClimbGate.of(get_tree())
	if gate:
		gate.shut_behind([player, hosts.guide])
	_put_player(kept.pos + Vector3(0, 0.1, 0), kept.yaw)
	var g := hosts.brain_of(hosts.guide)
	var stage: String = kept.stage
	_stage = stage
	if stage == "tour":
		g.place(hosts.spot(_stops.back()) if not _stops.is_empty() else hosts.spot("OutpostArrival") + Vector3(0, 0, -9))
	elif stage == "inn" and _toured:
		g.place(hosts.spot(L.TOUR_ORDER.back()))
	elif stage == "bed":
		g.place(hosts.spot("TourInn"))
	g.watch = player
	await preload("res://scripts/ui/loading/load_pace.gd").lifted()
	if stage == "tour":
		await _tour()
	if stage == "bed":
		_evening()
		await _to_bed()
	else:
		await _inn()


# ------------------------------------------------------------------- climb

func _exit_tree() -> void:
	RoadQuiet.end()


func _start_climb(arrive: Vector3, ledge: Vector2) -> void:
	RoadQuiet.begin()
	hosts.set_black(1.0)
	var gate := ClimbGate.of(get_tree())
	if gate:
		gate.open_now()
	if "fall_limit" in main:
		main.fall_limit = -10000.0
	if _zone_label:
		_zone_label.visible = false
	trail = ClimbTrail.new()
	trail.name = "ClimbTrail"
	trail.arrival = Vector3(arrive.x, 0.0, arrive.z)
	trail.vista = main.get_node_or_null("Vista")
	main.add_child(trail)
	if not trail.is_built:
		# The trail builds over several frames behind the loading screen: keep
		# the player still until its ground exists.
		var was: Node.ProcessMode = player.process_mode
		player.process_mode = Node.PROCESS_MODE_DISABLED
		Pace.must += 1
		await trail.built
		Pace.must -= 1
		if not is_instance_valid(player):
			return
		player.process_mode = was
	var from := trail.safe_spot(ledge)
	_put_player(from.pos, from.yaw)
	_ledge_u = from.u
	_keep("climb", ledge)
	trail.course.hazards.start(player)
	_offer_mark()
	hosts.set_intro_objective("Climb the last stretch to the outpost")
	hosts.set_waypoint(trail.top_point, "The road")
	await preload("res://scripts/ui/loading/load_pace.gd").lifted()   # the title opens with the curtain
	await get_tree().create_timer(0.4, false).timeout
	hosts.fade_to(0.0, 2.5)
	_seen = true
	if ledge != FOOT:
		_key(L.KEYS_WALK)
		hosts.show_objective(7.0)
		return
	await hosts.show_title(L.CLIMB_TITLE, "", 1.4, false, true)
	if _stage != "climb":
		return
	_key(L.KEYS_WALK)
	hosts.show_objective(7.0)
	await hosts.subtitle(L.CANDLE_THOUGHT, 6.0)


## A key hint, once each.
func _key(words: String) -> void:
	if not _beats_shown.has(words):
		_beats_shown[words] = true
		Tips.mark("do_walk")
		var said := Controls.fill(words)
		Notices.tell(said, 6.0)
		_told[words] = {"text": said, "from": player.global_position, "yaw": _yaw(), "ran": 0.0}


var _told := {}              # key hints still up: they go once you have done it


func _yaw() -> float:
	var ctl := player.get_node_or_null("PlayerController")
	return float(ctl.get("_yaw")) if ctl and "_yaw" in ctl else 0.0


func _watch_keys(delta: float) -> void:
	for words: String in _told.keys():
		var k: Dictionary = _told[words]
		var flat := Vector2(player.velocity.x, player.velocity.z).length()
		k.ran += delta if player.is_on_floor() and Input.is_action_pressed("sprint") and flat > 1.0 else 0.0
		var did: bool = {
			L.KEYS_WALK: player.global_position.distance_to(k.from) > 5.0 and absf(angle_difference(_yaw(), k.yaw)) > 0.25,
			L.KEYS_RUN: k.ran > 1.0,
			L.KEYS_JUMP: not player.is_on_floor() and player.velocity.y > 1.0,
		}.get(words, false)
		if did:
			Notices.done(k.text)
			_told.erase(words)


## The road leads up by itself. Whoever stands still for long or walks back down is shown it again.
const STILL := 20.0
const BACK := 14.0
const AHEAD_OF_YOU := 16.0
var _still := 0.0
var _stood := Vector3.INF
var _furthest := 0.0
var _lost_at := -1.0
var _seen := false           # the loading screen is gone: from here on you can stand about
var _bend := -1


func _show_the_way(leg: int, s: float, delta: float) -> void:
	if leg != _bend and _lost_at < 0.0:         # for the compass of whoever keeps it on: the next bend
		_bend = leg
		hosts.set_waypoint(trail.road(leg, trail.leg_length) if leg < trail.legs - 1 else trail.top_point, "The road")
	var p := player.global_position
	_still = 0.0 if p.distance_to(_stood) > 1.5 else _still + delta
	if _still == 0.0:
		_stood = p
	var way := leg * trail.leg_length + s
	_furthest = maxf(_furthest, way)
	if _lost_at < 0.0 and (_still > STILL or way < _furthest - BACK):
		_lost_at = way
		var on := way + AHEAD_OF_YOU      # a stretch up the road from here, round the bend too, never through the rock
		var l := int(on / trail.leg_length)
		hosts.set_waypoint(trail.road(l, on - l * trail.leg_length) if l < trail.legs else trail.top_point, "The road")
		hosts.waypoint_needed = true
		hosts.show_objective(6.0)
	elif _lost_at >= 0.0 and way > _lost_at + 8.0:
		_lost_at = -1.0
		_bend = -1
		_furthest = way
		hosts.waypoint_needed = false
	RoadQuiet.lost = move_toward(RoadQuiet.lost, 1.0 if _lost_at >= 0.0 else 0.0, delta / RoadQuiet.COMING)


func _start_at_top(arrive: Vector3) -> void:
	var at := arrive + Vector3(0, 0.3, -1)
	var to := hosts.guide.global_position - at      # looking at who has come to meet you
	_put_player(at, atan2(-to.x, -to.z))
	_arrive()


func _put_player(p: Vector3, yaw: float) -> void:
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	var ctl := player.get_node_or_null("PlayerController")
	if ctl and "_yaw" in ctl:
		ctl._yaw = yaw


## How far you drop before the screen goes dark, and how far a landing may be
## below where you left the road and still count as staying on it.
const FALLS := 9.0
const HOP := 4.0

var _footing := Vector3.INF      # the last place on the road you stood
var _airborne := 0.0
var _astray := 0.0


func _physics_process(delta: float) -> void:
	if _stage in ["tour", "inn"]:
		_keep_going(delta)
	if _stage != "climb" or trail == null or not trail.is_built:
		return
	var p := player.global_position
	_watch_keys(delta)
	if not _footing.is_finite() or p.distance_to(_footing) > 60.0:   # just put here
		_footing = p
	if player.is_on_floor():
		_airborne = 0.0
		# Landed on the leg below, or on some rock that is not the road.
		var at := trail.locate(p)
		var way := trail.road(int(at.x), clampf(at.y, 0.0, trail.leg_length))
		_astray = _astray + delta if p.y < way.y - 1.5 else 0.0
		if p.y < _footing.y - HOP or _astray > 1.0:
			_respawn()
			return
		if _astray == 0.0:
			_footing = p
			_think(int(at.x), at.y)
		if _seen:
			_show_the_way(int(at.x), clampf(at.y, 0.0, trail.leg_length), delta)
	else:
		_airborne += delta
		if p.y < _footing.y - FALLS or _airborne > 3.0:
			_respawn()
			return
	# At the top?
	if p.y > trail.arrival.y - 0.6 and Vector2(p.x - trail.top_point.x, p.z - trail.top_point.z).length() < 7.0:
		_arrive()


const NEAR_A_FIND := 3.4
const RUN_FROM := 12.0       # metres up the road before running is told
const AHEAD := 5.0           # metres before a crossing where its keys are told

## What you notice on the way: the things others left, and how to get over what is ahead.
func _think(leg: int, s: float) -> void:
	_checkpoint = maxi(_checkpoint, leg)
	var ledge: Dictionary = trail.safe_spot(Vector2(leg, s))
	if ledge.u > maxf(_ledge_u, 0.0):
		_ledge_u = ledge.u
		_keep("climb", Vector2(leg, s))
	if leg == 0 and s > RUN_FROM:
		_key(L.KEYS_RUN)
	var p := player.global_position
	for f: Dictionary in trail.wayside.finds:
		if not _beats_shown.has(f.key) and p.distance_to(f.pos) < NEAR_A_FIND:
			_beats_shown[f.key] = true
			hosts.subtitle(L.LEFT_BEHIND[f.key], 5.0)
	if leg == trail.legs - 2 and s > trail.leg_length * 0.5 and not _beats_shown.has("smoke"):
		_beats_shown["smoke"] = true
		hosts.subtitle(L.NEARLY_THERE, 3.6)
	for c: Dictionary in trail.crossings[leg]:
		if s > float(c["s0"]) - AHEAD and s < float(c["s0"]) + 1.0:
			_key(L.KEYS_JUMP)
			if c["kind"] == "stones":
				_key(L.KEYS_STONES)
			elif c["kind"] == "bridge" and leg > 0:
				_key(L.KEYS_LOOSE)


## On the last bend there is a stone with everybody's mark on it, and a space.
func _offer_mark() -> void:
	var wall: Node3D = trail.wayside.mark_wall
	if wall == null:
		return
	hosts.add_interaction(func() -> Vector3: return wall.global_position + Vector3(0, 0.6, 0.6) if is_instance_valid(wall) else Vector3(0, -999, 0), 2.6,
		func() -> String: return L.MARK_PROMPT, _cut_mark, func() -> bool: return _stage == "climb" and not Journey.flags.get("cut_mark", false))


func _cut_mark() -> void:
	Journey.flags["cut_mark"] = true
	player.velocity = Vector3.ZERO
	await trail.wayside.cut_yours(SaveGame.class_id)
	hosts.subtitle(L.MARK_CUT, 4.0)


## Back to the ledge before the place you slipped. No loading, nothing lost.
func _respawn() -> void:
	_stage = "respawn"
	var spot := trail.safe_spot(trail.locate(_footing))
	await hosts.fade_to(1.0, 0.25)
	if not is_instance_valid(player):
		return
	_put_player(spot["pos"], spot["yaw"])
	trail.course.hazards.mend()
	_footing = spot["pos"]
	_airborne = 0.0
	_astray = 0.0
	await get_tree().create_timer(0.15, false).timeout
	_stage = "climb"
	hosts.fade_to(0.0, 0.45)
	_falls += 1
	if _falls <= 10 or _falls % 5 == 0:       # then you stop counting, mostly
		hosts.subtitle([["", L.SLIPPED[mini(_falls - 1, 9) if _falls <= 10 else 10 + (_falls / 5) % 2]]], 2.6)


# ------------------------------------------------------------- arrival

func _arrive() -> void:
	if _stage == "greet":
		return
	_stage = "greet"
	_keep("greet")
	RoadQuiet.begin()
	if "fall_limit" in main:
		main.fall_limit = _saved_fall_limit
	if _zone_label:
		_zone_label.visible = false        # the carved sign says it better
	if trail:
		trail.course.hazards.stop()
	hosts.set_waypoint(hosts.guide, L.GUIDE)
	hosts.set_intro_objective("Talk to the stranger waiting at the top")
	var gate := ClimbGate.of(get_tree())
	if gate:
		gate.shut_behind([player, hosts.guide])
	var g := hosts.brain_of(hosts.guide)
	g.watch = player
	# The guide walks over to meet you.
	var meet := player.global_position + (hosts.guide.global_position - player.global_position).normalized() * 2.6
	await g.go_to(Vector3(meet.x, hosts.guide.global_position.y, meet.z))
	await _wait_near(hosts.guide, 4.5)
	g.face_point(player.global_position)
	Journey.flags["falls"] = _falls
	var hello: Array = L.GREETING.duplicate()
	if not skip_climb:
		hello += L.FELL["never" if _falls == 0 else "few" if _falls < 5 else "many" if _falls < 11 else "most"]
		if Journey.flags.get("cut_mark", false):
			hello += L.MARK_SEEN
	hello += L.NAMES_HIMSELF
	if L.NOTICED.has(SaveGame.class_id):
		hello += L.NOTICED[SaveGame.class_id] + L.SOME_PEOPLE
	await hosts.dialogue.say(hello)
	var why: String = L.WHY_KEYS[await hosts.dialogue.ask(L.GUIDE, L.GUIDE_WHY, L.WHY_OPTIONS)]
	Journey.record_choice(&"why_climb", StringName(why))
	await hosts.dialogue.say(L.WHY_ANSWER[why])
	var pick := await hosts.dialogue.ask(L.GUIDE, L.GUIDE_ASK, L.GREETING_OPTIONS)
	if pick == 0:
		await hosts.dialogue.say(L.TOUR_START)
		_name_the_place()
		await _tour()
	else:
		await hosts.dialogue.say(L.SHORT_VERSION)
		_name_the_place()
	await _inn()


## Horizontal distance, but a floor apart counts as far.
func _dist_xz_y(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length() + maxf(absf(a.y - b.y) - 1.2, 0.0) * 4.0


func _wait_near(who: Node3D, dist: float) -> void:
	_waits_by = who
	while player.global_position.distance_to(who.global_position) > dist:
		await get_tree().physics_frame
	_waits_by = null


var _waits_by: Node3D        # the one you are awaited beside
var _idle := 0.0
var _idle_at := Vector3.INF
var _guide_carried := 0      # times it was needed (tests)
const IDLE_MOST := 14.0          # seconds; his own ways round a wall take up to 7

## The first evening must never stand still. When nobody talks, you are with him and he has not moved for a
## while, he is put where he was going; and if you are under or over him, you are put beside him.
func _keep_going(delta: float) -> void:
	var at := hosts.guide.global_position if is_instance_valid(hosts.guide) else Vector3.INF
	var who := _waits_by if is_instance_valid(_waits_by) else hosts.guide
	if not at.is_finite() or not _stage in ["tour", "inn"] or hosts.dialogue.is_open or hosts._busy or at.distance_to(_idle_at) > 1.0 \
			or GuideBrain._flat(player.global_position - who.global_position).length() > (6.0 if _waits_by else 10.0):
		_idle = 0.0
		_idle_at = at
		return
	_idle += delta
	if _idle < IDLE_MOST:
		return
	_idle = 0.0
	var g := hosts.brain_of(hosts.guide)
	print("[intro] %s stood still at %s (awaited %s, walking %s to %s), you at %s" % [L.GUIDE, at, g.awaited, g._moving, g._final, player.global_position])
	if g.awaited and _waits_by == null:
		_guide_carried += 1
		g.give_up()
	elif _waits_by and player.global_position.distance_to(who.global_position) > 6.0:
		_guide_carried += 1
		var beside := player._free_ground(who.global_position + (who.global_basis.z * -1.6) + Vector3.UP * 0.3)
		player.global_position = beside if beside.is_finite() else who.global_position + Vector3.UP * 0.5
		player.velocity = Vector3.ZERO


# ------------------------------------------------------------------- tour

func _tour() -> void:
	_stage = "tour"
	_toured = true
	_keep("tour")
	var g := hosts.brain_of(hosts.guide)
	hosts.set_intro_objective(L.FOLLOW)
	hosts.set_waypoint(hosts.guide, L.GUIDE)
	for stop in L.TOUR_ORDER:
		if stop in _stops:
			continue
		_chat(stop)
		await _leave_building(g)
		await g.go_to(hosts.spot(stop), player)
		await _wait_near(hosts.guide, 6.0)
		_hush()
		g.face_point(player.global_position)
		await hosts.dialogue.say(_seen_things(L.TOUR[stop] if stop != "TourWallGate" else L.TOUR[stop].slice(0, -1)))
		if stop == "TourShrine":
			await _shard_leans()
		elif stop == "TourWallGate":
			await _touch_the_stone(g)
		_stops.append(stop)
		_keep("tour")
		if stop == "TourDuelRing":
			await _bout()
			if not is_inside_tree():
				return


## Wooden swords in the Ring, if you like. Whatever comes of it, the tour goes on.
func _bout() -> void:
	if await hosts.dialogue.ask(L.BOUT_OFFER[0], L.BOUT_OFFER[1], L.BOUT_OPTIONS) != 0:
		await hosts.dialogue.say([L.BOUT_DECLINED])
		return
	var bout := PracticeBout.new()
	bout.hosts = hosts
	add_child(bout)
	await bout.fight()
	if not is_inside_tree():
		return
	bout.queue_free()
	hosts.set_intro_objective(L.FOLLOW)
	hosts.set_waypoint(hosts.guide, L.GUIDE)


## Once you have been let in and walk up into it, clear of the name over the gate.
func _name_the_place() -> void:
	await get_tree().create_timer(1.6, false).timeout
	await hosts.show_title(L.ARRIVAL_TITLE, L.ARRIVAL_SUBTITLE, 1.8, true, true)
	if _zone_label:
		_zone_label.visible = true
	RoadQuiet.lift()


## Something he says on the way, if there is time to say it before the next stop.
func _chat(stop: String) -> void:
	var line: Array = L.ON_THE_WAY[stop][0]
	var to := hosts.spot(stop)
	_chatting = true
	await get_tree().create_timer(7.0 if stop == "TourMarket" else 2.0, false).timeout
	var secs: float = String(line[1]).length() / 13.0
	if not _chatting or not is_instance_valid(hosts.guide) or hosts.dialogue.is_open or hosts.guide.global_position.distance_to(to) < secs * 4.0:
		return
	People.voice.say_at(line[0], line[1], hosts.guide)
	Notices.say(line[0], line[1], secs + 1.0)


var _chatting := false
var _toured := false

func _hush() -> void:
	_chatting = false
	var mouth := hosts.guide.get_node_or_null("BarkVoice") as AudioStreamPlayer3D
	People.voice.forget(mouth)
	if mouth and mouth.playing:
		create_tween().tween_property(mouth, "volume_db", -40.0, 0.3).finished.connect(func() -> void: mouth.stop())


## The great crystal goes over toward you, as the candle did. Neither of them says what it is.
func _shard_leans() -> void:
	var heart := main.find_child("ShrineCrystal", true, false) as Node3D
	var gem := heart.get_node_or_null("Gem") as Node3D if heart else null
	if gem and hosts.props:
		var follow := func(f: float) -> void:      # it keeps pointing at you, wherever you walk meanwhile
			if is_instance_valid(heart) and is_instance_valid(player):
				hosts.props.lean(heart, player.global_position - heart.global_position, f)
		var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tw.tween_method(follow, 0.0, 1.0, 2.4)
		tw.tween_method(follow, 1.0, 1.0, 9.0)
		tw.tween_method(follow, 1.0, 0.0, 4.0)
		await get_tree().create_timer(1.3, false).timeout
	await hosts.dialogue.say(_seen_things(L.SHARD_LEANS))


## The lines with the things they name in place of their words for them.
func _seen_things(lines: Array) -> Array:
	return lines.map(func(line: Array) -> Array: return line if line.size() < 3 else [line[0], line[1], _thing(line[2])])


func _thing(called: String) -> Node3D:
	if called == "shrine":
		return main.find_child("ShrineCrystal", true, false) as Node3D
	return hosts.props.things.get(called) if hosts.props else null


func _touch_the_stone(g: GuideBrain) -> void:
	if hosts.props and hosts.props.stone_at.is_finite():
		g.face_point(hosts.props.stone_at)
	var last: Array = L.TOUR["TourWallGate"].back()
	var pick := await hosts.dialogue.ask(last[0], last[1], L.TOUCH_OPTIONS, {}, _thing(last[2]))
	Journey.flags["touched_stone"] = pick == 0
	if pick == 0 and hosts.props and hosts.props.stone_at.is_finite():
		await hosts.props.lay_a_hand(player)
	await hosts.dialogue.say((L.TOUCHED if pick == 0 else L.NOT_TOUCHED) + L.PAST_THE_GATE)


## If the guide is standing inside a building (the Loot Exchange counter),
## walk out through its door first instead of into a wall.
func _leave_building(g: GuideBrain) -> void:
	var here := hosts.guide.global_position
	var best: Node3D = null
	var best_d := 14.0
	for n in get_tree().get_nodes_in_group("building_doors"):
		var d := (n as Node3D).global_position.distance_to(here)
		if d < best_d:
			best_d = d
			best = n
	if best == null or best_d < 1.5:
		return
	var door := best.global_position
	await g.go_to(door, player)
	# One more step out, away from where we were.
	var out := door - here
	out.y = 0.0
	await g.go_to(door + out.normalized() * 2.5, player)


# -------------------------------------------------------------------- inn

func _inn() -> void:
	_stage = "inn"
	_keep("inn")
	var g := hosts.brain_of(hosts.guide)
	hosts.set_intro_objective(L.FOLLOW + " to %s" % L.INN)
	hosts.set_waypoint(hosts.guide, L.GUIDE)
	if _toured:
		_chat("TourInn")
	await _leave_building(g)
	await g.go_to(hosts.spot("TourInn"), player)
	_evening()
	await _wait_near(hosts.guide, 6.0)
	_hush()
	g.face_point(player.global_position)
	await hosts.dialogue.say(L.INN_GUIDE)
	# In through the door to the bar, where the innkeeper stands.
	var door := hosts.spot("InnDoor")
	var keeper := hosts.spot("InnkeeperSpot")
	await g.go_to(door, player)
	var at_bar := keeper + (door - keeper).normalized() * 2.2
	await g.go_to(Vector3(at_bar.x, keeper.y, at_bar.z) + (door - keeper).cross(Vector3.UP).normalized() * 1.2, player)
	hosts.set_waypoint(hosts.innkeeper, L.INNKEEPER)
	hosts.set_intro_objective("Talk to %s, the innkeeper" % L.INNKEEPER)
	await _wait_near(hosts.innkeeper, 5.0)
	hosts.brain_of(hosts.innkeeper).face_point(player.global_position)
	var why: String = Journey.flags.get("choices", {}).get("why_climb", "gold")
	await hosts.dialogue.say(_seen_things(L.INN_TALK) + L.INN_WHY[why] + L.INN_CLASS.get(SaveGame.class_id, []) + L.INN_TERMS)
	if hosts.props:
		hosts.props.refresh()
	# Odric heads back out and waits by the door for the morning.
	g.go_to(hosts.spot("TourInn"))
	await _to_bed()


func _to_bed() -> void:
	_stage = "bed"
	_keep("bed")
	hosts.set_intro_objective(L.GO_TO_BED)
	# Waypoints up the stairs to Room 1 (markers from the outpost's inn).
	for m in ["InnStairsFoot", "InnUpstairs", "FirstNightRoomDoor", "FirstNightBed"]:
		if m != "FirstNightBed" and hosts._marker(m) == null:
			continue
		var p := hosts.spot(m)
		hosts.set_waypoint(p, "Room 1" if m != "FirstNightBed" else "Your bed")
		while _dist_xz_y(player.global_position, p) > (2.6 if m == "FirstNightBed" else 1.8):
			await get_tree().physics_frame
	Notices.ask(hosts, "", "")
	hosts.set_waypoint(null)
	await _sleep()


## Light goes golden while the tour ends at the inn.
func _evening() -> void:
	var env := main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env and ResourceLoader.exists(ArtStyle.ENVIRONMENTS["golden_hour"]):
		env.environment = ArtStyle.environment("golden_hour")


func _morning() -> void:
	var env := main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env and ResourceLoader.exists(ArtStyle.ENVIRONMENTS["outpost_day"]):
		env.environment = ArtStyle.environment("outpost_day")


func _sleep() -> void:
	Journey.sleep_night()
	await hosts.fade_to(1.0, 1.4)
	await hosts.dream(L.DREAM)
	_morning()
	_put_player(hosts.spot("FirstNightBed") + Vector3(0, 0.3, 0), player.rotation.y)
	hosts.brain_of(hosts.guide).place(hosts.spot("TourInn"))
	hosts.intro_active = false
	player.fall.off = false
	SaveGame.extra.erase("intro")
	Journey.finish_intro()
	hosts.set_intro_objective("")
	hosts.set_waypoint(hosts.spot("TourWallGate"), "The Wallwood")
	_stage = "done"
	await hosts.fade_to(0.0, 1.6)
	await hosts.show_title(L.MORNING_TITLE, "", 1.0)
	await hosts.subtitle(L.MORNING, 5.0)
	hosts.toast("Quest started: %s" % Journey.QUEST_DEFS[Journey.QUEST]["title"])
	# Drop the waypoint once the player is through the gate.
	while is_inside_tree() and player.global_position.distance_to(hosts.spot("TourWallGate")) > 10.0:
		await get_tree().create_timer(0.5, false).timeout
	hosts.set_waypoint(null)
	queue_free()
