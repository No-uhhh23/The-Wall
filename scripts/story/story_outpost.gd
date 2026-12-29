class_name StoryOutpost
extends Node
## The main questline's side of the outpost. Journey adds one to main.tscn
## (after OutpostHosts) every time the outpost loads.
##
##   * People: Maren at the Shrine of Accord and Warden Hask at the Warden
##     Lodge (new), plus story talks with Odric, Ilse Vane (Cartographer) and
##     Custodian Aurel (Relic Vault), who already stand in the outpost.
##   * Talks: an "E" interaction per person, priority 1 while a story step
##     waits on them, so it wins over "Trade with ..." for that moment.
##   * Waypoint: to whoever the current step needs, or to the trail of the
##     shaft that comes out nearest the next place beyond the Wall.
##   * Chapter title cards, rewards toasts, and the Act I finale (the Wall's
##     great eye opens and stays open).
##
## Words are in StoryLines; quest data in MainQuest.

const L := preload("res://scripts/story/story_lines.gd")
const LongSleep := preload("res://scripts/story/long_sleep.gd")

var hosts: OutpostHosts
var main: Node
var maren: Adventurer
var hask: Adventurer

var _busy := false
var _title_due := false
var _announce_queue: Array[StringName] = []
var _eye: GreatEye
var _waypoint_key := ""
var _waypoint_t := 0.0
var _vesper: Adventurer
var _raid_running := false
var _raid_open := false   # the night has fallen and the first wave is out
var _raid_done := false
var _raiders: Array = []
var sleep: LongSleep


func _ready() -> void:
	main = get_parent()
	if hosts == null:
		hosts = main.get_node_or_null("OutpostHosts")
	# The town builds its markers in its own _ready; wait a frame for them.
	await get_tree().process_frame
	_spawn_people()
	_register_interactions()
	sleep = LongSleep.new()
	sleep.name = "LongSleep"
	sleep.hosts = hosts
	add_child(sleep)
	_bell.call_deferred()
	Journey.story_started.connect(_on_story_started)
	Journey.quest_changed.connect(_on_quest_changed)
	if MainQuest.act_one_done():
		_apply_ending_look()
	# A save from before the questline (or a fresh one) may start it now.
	var started := MainQuest.ensure_started()
	if started != &"":
		_on_story_started(started)


# ------------------------------------------------------------------ people

func _spawn_people() -> void:
	maren = hosts._make_npc(L.MAREN, "water", "female", _maren_spot())
	hask = hosts._make_npc(L.HASK, "metal", "male", _hask_spot())
	maren.walk_speed = 2.6
	hask.walk_speed = 2.6
	_face_away_from(maren, _marker_pos("TourShrine", Vector3.ZERO) + Vector3(0, 0, -8.5))


## Beside the Shrine fountain (TourShrine marks the spot 8.5 m south of it).
func _maren_spot() -> Vector3:
	return _marker_pos("TourShrine", Vector3(0, 0, -78)) + Vector3(3.2, 0, -1.5)


## Inside the Warden Lodge if the town marks a spot, else at its door.
func _hask_spot() -> Vector3:
	var m := main.find_child("WardenLodge_Warden", true, false) as Node3D
	if m:
		return m.global_position
	var door := main.find_child("WardenLodge_Door", true, false) as Node3D
	if door:
		return door.global_position + door.global_basis.z * 2.0
	return Vector3(18, 0, -170)


func _marker_pos(marker: String, fallback: Vector3) -> Vector3:
	var p := hosts.spot(marker)
	return p if p != Vector3.ZERO else fallback


func _face_away_from(a: Node3D, p: Vector3) -> void:
	var to := a.global_position - p
	a.rotation.y = atan2(-to.x, -to.z)


## Where a story character stands now (for waypoints and talk range).
func npc_position(npc: String) -> Vector3:
	match npc:
		"maren":
			return maren.global_position if is_instance_valid(maren) else _maren_spot()
		"hask":
			return hask.global_position if is_instance_valid(hask) else _hask_spot()
		"odric":
			return hosts.guide.global_position if is_instance_valid(hosts.guide) else hosts.spot("TourInn")
		"ilse":
			return _merchant_pos("cartographer", "CartographerTower")
		"quillon":
			return hosts.assessor.global_position if is_instance_valid(hosts.assessor) else hosts.spot("TourExchange")
		"vesper":
			return _vesper.global_position if is_instance_valid(_vesper) else _maren_spot() + Vector3(-5, 0, 3)
		"aurel":
			return _merchant_pos("relic_vault", "RelicVault")
	return Vector3.ZERO


## A shopkeeper's stand from OutpostMerchants (the menus thread), else their
## building's npc spot or door.
func _merchant_pos(shop_id: String, building: String) -> Vector3:
	var om := main.get_node_or_null("OutpostMerchants")
	if om and "stands" in om:
		for st in om.stands:
			if String(st.shop.id) == shop_id:
				return st.pos
	for suffix in ["_Shopkeeper", "_Appraiser", "_Door"]:
		var m := main.find_child(building + suffix, true, false) as Node3D
		if m:
			return m.global_position
	return Vector3.ZERO


func _npc_node(npc: String) -> Node3D:
	match npc:
		"maren": return maren
		"hask": return hask
		"odric": return hosts.guide
		"quillon": return hosts.assessor
		"vesper": return _vesper
		"ilse", "aurel":
			var om := main.get_node_or_null("OutpostMerchants")
			if om and "stands" in om:
				for st in om.stands:
					if String(st.shop.id) == ("cartographer" if npc == "ilse" else "relic_vault") and st.body and is_instance_valid(st.body):
						return st.body
	return null


# ---------------------------------------------------------- the long sleep

func _who(keys: Array) -> Dictionary:
	return {"who": LongSleep.names(keys), "n": {1: "once", 2: "twice"}.get(LongSleep.falls(), "%d times" % LongSleep.falls())}


func _say_with(lines: Array, d: Dictionary) -> void:
	await _say(lines.map(func(l: Array) -> Array: return [l[0], String(l[1]).format(d)]))


## Coming home: who did not wake while you were away.
func _bell() -> void:
	await get_tree().create_timer(1.0, false).timeout   # the regulars take their places first
	if not is_inside_tree():
		return
	var owed := int(Journey.flags.get("sleep_debt", 0)) > 0
	var first := LongSleep.sleepers().is_empty()
	var fresh := sleep.homecoming()
	if fresh.is_empty():
		return
	while _busy or hosts.dialogue.is_open or hosts._busy or hosts.intro_active:
		await get_tree().create_timer(0.3, false).timeout
		if not is_inside_tree():
			return
	_busy = true
	sleep.bell(fresh.size() + 1)
	await hosts.show_center(L.BELL, 2.0, 34)
	for k: String in fresh:
		var line: String = L.PAID_FOR if owed and k == fresh[-1] else (L.BELL_ONE if first else L.BELL_AGAIN)
		await hosts.show_center(line.format({"who": PeopleRoster.display(k)}), 2.6, 34)
	_busy = false
	hosts.toast("They are lying at the Shrine of Accord.")
	_flush_announcements()


# ------------------------------------------------------------ interactions

func _register_interactions() -> void:
	var free := func() -> bool: return not hosts.intro_active and not _busy
	# Maren and Hask are the story's own: always someone to talk to.
	hosts.add_interaction(func() -> Vector3: return npc_position("maren"), 3.0,
		func() -> String: return _prompt("maren", "Talk to %s" % L.MAREN), _talk.bind("maren"), free, 1)
	hosts.add_interaction(func() -> Vector3: return npc_position("hask"), 3.0,
		func() -> String: return _prompt("hask", "Talk to %s" % L.HASK), _talk.bind("hask"), free, 1)
	# Odric, Ilse and Aurel keep their own talk / trade; this one only shows
	# while the story is waiting on them.
	for npc in ["odric", "ilse", "aurel", "quillon", "vesper"]:
		hosts.add_interaction(func() -> Vector3: return npc_position(npc), 3.4,
			func() -> String: return _prompt(npc, ""), _talk.bind(npc),
			func() -> bool: return free.call() and _waiting_on(npc), 1)


func _waiting_on(npc: String) -> bool:
	var c := MainQuest.current()
	if c.is_empty():
		return false
	var t: Dictionary = c["target"]
	if t.has("event") and not _raid_done:
		return false   # Maren is busy holding the Shrine
	if npc == "quillon" and t.get("also", "") == "quillon" and MainQuest.is_foe("quillon"):
		return false   # a Quillon who hates you won't deal
	return t.get("npc", "") == npc or t.get("also", "") == npc


func _prompt(npc: String, idle: String) -> String:
	if not _waiting_on(npc):
		return idle
	var c := MainQuest.current()
	return "%s   ◆" % c["step"]["text"]


func _talk(npc: String) -> void:
	_busy = true
	var who := _npc_node(npc)
	if who and is_instance_valid(who) and who.has_node("GuideBrain"):
		(who.get_node("GuideBrain") as GuideBrain).face_point(hosts.player.global_position)
	elif who and is_instance_valid(who):
		TurnTo.face_point(who, hosts.player.global_position)
	var c := MainQuest.current()
	var key: String = c.get("key", "") if _waiting_on(npc) else ""
	match key:
		"mq1_dimming_shard/talk_maren":
			var meet: Array = MainQuest.lines(L.MAREN_MEET)
			var shard := main.find_child("ShrineCrystal", true, false) as Node3D
			var low: FailingLight = null
			if shard:
				for i in [2, 3, 4]:      # she points at it: the view goes there, and its light sinks as she says
					meet[i] = [meet[i][0], meet[i][1], shard]
				low = FailingLight.on(shard, hosts.dialogue)
			if Journey.flags.get("choices", {}).get("why_climb", "") == "candle":
				meet = meet.slice(0, 5) + MainQuest.lines(L.MAREN_CANDLE) + meet.slice(5)       # right after you say so
			await hosts.dialogue.say(meet)
			if is_instance_valid(low):
				low.let_go()
			var pick := await hosts.dialogue.ask(L.MAREN, MainQuest.fmt(L.MAREN_ASK), L.MAREN_OPTIONS)
			if pick == 1:
				await _say(L.MAREN_WHY)
			await _say(L.MAREN_SEND)
			Journey.complete_step(&"mq1_dimming_shard", "talk_maren")
		"mq1_dimming_shard/ask_hask":
			await _say(L.HASK_MEET)
			Journey.complete_step(&"mq1_dimming_shard", "ask_hask")
		"mq1_dimming_shard/report_maren":
			await _say(L.MAREN_RETURN)
			PlayerData.remove_item(&"wicks_journal", 1)
			Journey.complete_step(&"mq1_dimming_shard", "report_maren")
		"mq2_wall_remembers/show_ilse":
			await _say(L.ILSE_READS)
			Journey.complete_step(&"mq2_wall_remembers", "show_ilse")
		"mq2_wall_remembers/tell_odric":
			await _say(L.ODRIC_CONFESSION)
			var pick := await hosts.dialogue.ask(L.ODRIC, MainQuest.fmt("..."), [MainQuest.fmt(L.ODRIC_ASK), "Why didn't you ever wake it?"])
			if pick == 1:
				await _say([[L.ODRIC, "Because every year there was a reason not to. And every year there were fewer of us left to ask."], [L.ODRIC, "But that's not what you came to ask, is it."]])
			await _say(L.ODRIC_KINDLED)
			Journey.complete_step(&"mq2_wall_remembers", "tell_odric")
			# Chapter 3 starts with Odric still talking.
			await _say(L.ODRIC_SENDS + _road_to_castle())
		"mq3_wardens_oath/show_aurel":
			await _say(L.AUREL_SEES)
			PlayerData.remove_item(&"crown_sigil", 1)
			PlayerData.add_item(MainQuest.sigil_item())
			hosts.toast("Received: %s" % PlayerData.item(MainQuest.sigil_item()).name)
			Journey.complete_step(&"mq3_wardens_oath", "show_aurel")
		"mq3_wardens_oath/tell_odric":
			await _act_one_finale()
		_:
			if key.begins_with("mq9_") or key.begins_with("mq10_") or key.begins_with("mq11_"):
				await _act_three_talk(key)
			elif key != "":
				await _act_two_talk(key)
			else:
				await _idle_talk(npc)
	_busy = false
	_flush_announcements()


func _idle_talk(npc: String) -> void:
	var c := MainQuest.current()
	var quest: StringName = c.get("quest", &"")
	var ending := String(MainQuest.ending())
	if MainQuest.act_three_done() and npc in ["odric", "maren"]:
		await _say((L.ODRIC_AFTER_END if npc == "odric" else L.MAREN_AFTER_END).get(ending, L.ODRIC_WAITING_ACT3))
		return
	match npc:
		"maren":
			var lying := LongSleep.sleepers()
			if not lying.is_empty():
				await _say_with(L.MAREN_SLEEPERS if Journey.flags.get("maren_told", false) else L.MAREN_SLEEPERS_FIRST, _who(lying))
				Journey.flags["maren_told"] = true
			elif MainQuest.act_one_done() or quest != &"mq1_dimming_shard":
				await _say(L.MAREN_AFTER_ACT if Journey.quests.has("mq1_dimming_shard") else [[L.MAREN, "The shard's quiet today. So am I. Come back after you've crossed once or twice."]])
			else:
				await _say(L.MAREN_WAITING)
		"hask":
			if quest == &"mq10_highcrag":
				await _say(L.HASK_WAITING_CLAIM)
			elif quest == &"mq1_dimming_shard" and Journey.quests[String(quest)]["steps"][1]["done"]:
				await _say(L.HASK_WAITING)
			else:
				await _say(L.HASK_AFTER)
		"odric":
			if MainQuest.act_two_done():
				await _say(L.ODRIC_WAITING_ACT3)
			else:
				await _say(L.ODRIC_AFTER_ACT if MainQuest.act_one_done() else L.ODRIC_WAITING + _road_to_castle())


## How dangerous the way to your castle is, and which of your gates to take. Nothing once you have been there.
func _road_to_castle() -> Array:
	if not MainQuest.at(&"mq3_wardens_oath", "reach_castle"):
		return []
	var d := MainQuest.danger()
	var gate: Array = L.ODRIC_GATE.map(func(l: Array) -> Array: return [l[0], l[1].format({"gate": GateLocks.title(d.gate)})])
	return L.ODRIC_ROAD[QuestDanger.verdict(d)] + gate + (L.ODRIC_SHUT_GATE if MainQuest.shut_gate_nearer() else [])


func _say(lines: Array) -> void:
	await hosts.dialogue.say(MainQuest.lines(lines))


# --------------------------------------------------------- announcements

func _on_story_started(id: StringName) -> void:
	_announce_queue.append(id)
	if not _title_due:
		_title_due = true
		TitleCard.due += 1
	_flush_announcements()


func _flush_announcements() -> void:
	if _busy or _announce_queue.is_empty():
		return
	# Wait for whatever conversation is on screen (paying Ilsabet, a talk) to end.
	while hosts.dialogue.is_open or hosts._busy:
		await get_tree().create_timer(0.3, false).timeout
		if not is_inside_tree():
			return
	if _busy:
		return
	_busy = true
	while not _announce_queue.is_empty():
		var id: StringName = _announce_queue.pop_front()
		if id == MainQuest.ORDER[0] and _near(hosts.innkeeper, 8.0):
			await _say(L.ILSABET_POINTS_TO_MAREN)
		await _chapter_card(id)
	_busy = false
	_titles_done()


func _titles_done() -> void:
	if _title_due:
		_title_due = false
		TitleCard.due -= 1


func _near(n: Node3D, r: float) -> bool:
	return is_instance_valid(n) and is_instance_valid(hosts.player) and n.global_position.distance_to(hosts.player.global_position) < r


func _chapter_card(id: StringName) -> void:
	if QuestCorner.hidden():
		return
	var def := MainQuest.def(id)
	var quest := [String(def.get("title", "")), String(def.get("chapter", ""))]
	if MainQuest.ACT_STARTS.has(id):
		var act: PackedStringArray = String(MainQuest.ACT_STARTS[id]).split("\n")
		await hosts.show_chapter(act[1], act[0], quest)
	else:
		await hosts.show_chapter(quest[0], quest[1])
	hosts.toast(MainQuest.fmt("New quest: %s" % Journey.current_step(id).get("text", "")))


func _on_quest_changed(id: StringName) -> void:
	if not MainQuest.is_story(id):
		return
	var q: Dictionary = Journey.quests.get(String(id), {})
	if q.get("state", "") == "done" and not Journey.flags.get("rewarded_" + String(id), false):
		Journey.flags["rewarded_" + String(id)] = true
		var r: Dictionary = MainQuest.def(id).get("rewards", {})
		var bits := []
		if r.has("xp"):
			bits.append("+%d XP" % int(r["xp"]))
		if r.has("gold"):
			bits.append("+%d gold" % int(r["gold"]))
		for it in r.get("items", []):
			bits.append(PlayerData.item(it).name)
		Notices.tell("Chapter complete: %s   %s" % [q["title"], "  ".join(bits)], 0.0, "", &"chapter")
	_waypoint_key = ""   # re-point the waypoint


# -------------------------------------------------------------- waypoint

func _process(delta: float) -> void:
	if hosts == null or hosts.intro_active:
		return
	_tick_raid(delta)
	_waypoint_t -= delta
	if _waypoint_t > 0.0:
		return
	_waypoint_t = 0.5
	var c := MainQuest.current()
	var key: String = c.get("key", "")
	if key == "":
		if _waypoint_key != "":
			hosts.set_waypoint(null)
			_waypoint_key = ""
		return
	var t: Dictionary = c["target"]
	if t.has("npc"):
		var node := _npc_node(t["npc"])
		var label: String = {"maren": L.MAREN, "hask": L.HASK, "odric": L.ODRIC, "ilse": L.ILSE, "aurel": L.AUREL, "quillon": L.QUILLON, "vesper": L.VESPER}.get(t["npc"], "")
		# Merchants come and go with distance; point at the spot until the body exists.
		hosts.set_waypoint(node if node and is_instance_valid(node) else npc_position(t["npc"]), label)
	elif t.has("site"):
		var spawn := MainQuest.nearest_open_spawn(MainQuest.site_xz(t["site"]))
		var shaft := MainQuest.shaft_for(spawn)
		hosts.set_waypoint(_shaft_waypoint(spawn), shaft)
	_waypoint_key = key


## Where the marker for "go through this shaft" sits: the trail's start on the
## ring road until the player reaches it, then the shaft mouth at the Wall.
## (It used to stay at the trail start, so once you walked up the trail the
## quest kept pointing back behind you.)
func _shaft_waypoint(spawn: StringName) -> Vector3:
	var start := _trail_start(spawn)
	var ob := _outpost_builder()
	var s: Dictionary = ob.return_point(spawn) if ob else {}
	var p: Node3D = hosts.player if hosts else null
	if s.is_empty() or p == null or not is_instance_valid(p):
		return start
	var at := p.global_position
	var on_trail := at.z < start.z + 10.0 and absf(at.x - start.x) < 45.0
	if on_trail or Vector2(at.x, at.z).distance_to(Vector2(start.x, start.z)) < 14.0:
		var mouth: Vector3 = s["mouth"]
		var q := PhysicsRayQueryParameters3D.create(mouth + Vector3(0, 30, 0), mouth - Vector3(0, 60, 0))
		q.exclude = [p.get_rid()] if p is CollisionObject3D else []
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		return hit["position"] if not hit.is_empty() else mouth
	return start


## The ring-road start of the trail to the shaft that comes out at spawn.
func _trail_start(spawn: StringName) -> Vector3:
	var ob := _outpost_builder()
	if ob:
		var s: Dictionary = ob.return_point(spawn)
		if not s.is_empty():
			return s["trail_start"]
	return hosts.spot("TourWallGate")


func _outpost_builder() -> OutpostBuilder:
	for n in main.get_children():
		if n is OutpostBuilder:
			return n
		for k in n.get_children():
			if k is OutpostBuilder:
				return k
	return null


# --------------------------------------------------------- Act I finale

func _act_one_finale() -> void:
	_carve_eye()      # while Odric talks
	await _say(L.ODRIC_FINALE)
	_open_eye(false)
	_shake(2.6)
	_look_at_eye()
	await hosts.show_center(L.FINALE[0], 3.0)
	await get_tree().create_timer(1.0, false).timeout
	await _say(L.ODRIC_AFTER_EYE)
	Journey.flags["act1_done"] = true
	Journey.complete_step(&"mq3_wardens_oath", "tell_odric")
	await hosts.fade_to(0.85, 1.2)
	await hosts.show_center(L.ACT_ONE_END, 3.2, 52)
	await hosts.fade_to(0.0, 1.2)
	hosts.toast(L.ACT_TWO_SOON)


## Where the Wall's great eye sits (TheWall picks the crack).
func _eye_position() -> Vector3:
	var ob := _outpost_builder()
	var wall := ob.get_node_or_null("Wall") if ob else null
	if wall is TheWall:
		return (wall as TheWall).global_transform * (wall as TheWall).great_eye_spot()
	return Vector3(40, 560, OutpostBuilder.WALL_Z + 20)


## The great eye (GreatEye), out of sight until it opens. Stays open after Act I
## (instant = already open on load).
func _open_eye(instant: bool, color := Color(1.0, 0.5, 0.12)) -> void:
	await _carve_eye(color)
	if is_instance_valid(_eye) and _eye.is_inside_tree():
		_eye.open(instant)


func _carve_eye(color := Color(1.0, 0.5, 0.12)) -> void:
	if is_instance_valid(_eye):
		while is_instance_valid(_eye) and not _eye.built:
			await get_tree().process_frame
		return
	var ob := _outpost_builder()
	var wall := ob.get_node_or_null("Wall") as TheWall if ob else null
	while wall == null:              # coming back to a town that is still going up
		await get_tree().create_timer(0.5, false).timeout
		ob = _outpost_builder()
		wall = ob.get_node_or_null("Wall") as TheWall if ob else null
	if is_instance_valid(_eye):
		return
	_eye = GreatEye.new()
	_eye.wall = wall
	_eye.colour = color
	main.add_child(_eye)
	await _eye.build()


## The ground hums: shake the player's camera for a moment.
func _shake(time: float) -> void:
	var cam := hosts.player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D if is_instance_valid(hosts.player) else null
	if cam == null:
		return
	var t := 0.0
	while t < time and is_instance_valid(cam):
		var k := 1.0 - t / time
		cam.h_offset = randf_range(-0.12, 0.12) * k
		cam.v_offset = randf_range(-0.1, 0.1) * k
		await get_tree().process_frame
		t += get_process_delta_time()
	if is_instance_valid(cam):
		cam.h_offset = 0.0
		cam.v_offset = 0.0


## Turn the player's view up toward the eye.
func _look_at_eye() -> void:
	var ctl := hosts.player.get_node_or_null("PlayerController") if is_instance_valid(hosts.player) else null
	if ctl == null or not ("_yaw" in ctl):
		return
	var to := _eye_position() - hosts.player.global_position
	var yaw := atan2(-to.x, -to.z)
	var tw := create_tween().set_parallel()
	tw.tween_property(ctl, "_yaw", yaw, 1.6).set_trans(Tween.TRANS_SINE)
	if "_pitch" in ctl:
		tw.tween_property(ctl, "_pitch", deg_to_rad(ctl.max_pitch_deg) if "max_pitch_deg" in ctl else 0.5, 1.6).set_trans(Tween.TRANS_SINE)


# =====================================================================
# Act II in the outpost
# =====================================================================

func _act_two_talk(key: String) -> void:
	match key:
		"mq4_lantern_mirefen/talk_quillon":
			await _say(L.QUILLON_GLASS)
			var pick := await hosts.dialogue.ask(L.QUILLON, MainQuest.fmt(L.QUILLON_ASK), L.QUILLON_OPTIONS)
			match pick:
				0:
					if PlayerData.spend_gold(30):
						Journey.add_gold(0)   # refresh the tracker and save
						MainQuest.choose(&"quillon_glass", &"paid", {"quillon": 1})
						await _say(L.QUILLON_PAID)
					else:
						MainQuest.choose(&"quillon_glass", &"broke", {})
						await _say(L.QUILLON_BROKE)
				1:
					MainQuest.choose(&"quillon_glass", &"threatened", {"quillon": -2, "maren": 1})
					await _say(L.QUILLON_THREAT)
				_:
					MainQuest.choose(&"quillon_glass", &"shamed", {"quillon": -1, "maren": 1})
					await _say(L.QUILLON_GUILT)
			await _say(L.QUILLON_TELLS)
			Journey.complete_step(&"mq4_lantern_mirefen", "talk_quillon")
		"mq4_lantern_mirefen/tell_maren":
			await _say(L.MAREN_VESPER)
			Journey.complete_step(&"mq4_lantern_mirefen", "tell_maren")
		"mq5_gardeners_grief/ask_odric":
			await _say(L.ODRIC_SPARKS)
			Journey.complete_step(&"mq5_gardeners_grief", "ask_odric")
		"mq5_gardeners_grief/bring_spark":
			await _spark_choice()
		"mq6_ash_and_oath/hear_odric":
			await _say(L.ODRIC_ASHMAW)
			if MainQuest.class_id() == "dragon":
				await _say(L.ODRIC_ASHMAW_WYRM)
			Journey.complete_step(&"mq6_ash_and_oath", "hear_odric")
		"mq6_ash_and_oath/tell_odric":
			await _say(L.ODRIC_AFTER_ASHMAW)
			Journey.complete_step(&"mq6_ash_and_oath", "tell_odric")
		"mq7_frost_dusk_mere/talk_ilse":
			await _say(L.ILSE_THREE)
			Journey.complete_step(&"mq7_frost_dusk_mere", "talk_ilse")
		"mq7_frost_dusk_mere/show_letters":
			await _say(L.ILSE_READS_LETTERS)
			PlayerData.remove_item(&"crown_letters", 1)
			Journey.complete_step(&"mq7_frost_dusk_mere", "show_letters")
		"mq8_eyes_open/talk_maren":
			await _say(L.MAREN_ACCORD_FAILING)
			if not LongSleep.sleepers().is_empty():
				await _say_with(L.MAREN_NIGHT_SLEEPERS, _who(LongSleep.sleepers()))
			var pick := await hosts.dialogue.ask(L.MAREN, MainQuest.fmt(L.MAREN_NIGHT_ASK), L.MAREN_NIGHT_OPTIONS)
			if pick == 1:
				MainQuest.choose(&"hask_help", &"asked", {"hask": 1, "maren": 1})
				await _say(L.MAREN_HASK)
				await _say(L.HASK_RALLY)
			else:
				MainQuest.choose(&"hask_help", &"alone", {"maren": 1})
			Journey.complete_step(&"mq8_eyes_open", "talk_maren")
			await _start_raid()
		"mq8_eyes_open/face_vesper":
			await _vesper_at_shrine()
		"mq8_eyes_open/tell_odric":
			if Journey.flags.has("raid_lost"):
				await _say_with(L.ODRIC_ON_LOSS, _who([Journey.flags["raid_lost"]]))
			await _say(L.ODRIC_ACT_TWO_END)
			Journey.flags["act2_done"] = true
			Journey.complete_step(&"mq8_eyes_open", "tell_odric")
			await hosts.fade_to(0.85, 1.2)
			await hosts.show_center(L.ACT_TWO_END, 3.2, 52)
			await hosts.fade_to(0.0, 1.2)
			hosts.toast(L.ACT_THREE_SOON)
		_:
			await _idle_talk("")


## The Thorn spark: Maren wants it for the Shrine, Quillon wants to buy it.
func _spark_choice() -> void:
	var c := MainQuest.current()
	var at_quillon := is_instance_valid(hosts.assessor) and hosts.player.global_position.distance_to(hosts.assessor.global_position) < 4.0
	if at_quillon:
		var pick := await hosts.dialogue.ask(L.QUILLON, MainQuest.fmt(L.QUILLON_SPARK_ASK), L.QUILLON_SPARK_OPTIONS)
		if pick != 0:
			await _say(L.QUILLON_SPARK_NO)
			return
		PlayerData.remove_item(&"spark_thorn", 1)
		Journey.add_gold(400)
		hosts.toast("+400 gold")
		MainQuest.choose(&"thorn_spark", &"sold", {"quillon": 2, "maren": -2})
		await _say(L.QUILLON_SPARK_SOLD)
	else:
		var pick := await hosts.dialogue.ask(L.MAREN, MainQuest.fmt(L.MAREN_SPARK_ASK), L.MAREN_SPARK_OPTIONS)
		if pick == 0:
			PlayerData.remove_item(&"spark_thorn", 1)
			Journey.flags["shrine_thorn"] = true
			MainQuest.choose(&"thorn_spark", &"shrine", {"maren": 2, "quillon": -1, "vesper": -1})
			await _say(L.MAREN_SPARK_GIVEN)
		else:
			MainQuest.choose(&"thorn_spark", &"kept", {"maren": -1})
			await _say(L.MAREN_SPARK_KEPT)
	if not c.is_empty():
		Journey.complete_step(c["quest"], String(c["step"]["id"]))


# --- the night the Accord fails -------------------------------------------

func _shrine_pos() -> Vector3:
	return _marker_pos("TourShrine", Vector3(0, 0, -78)) + Vector3(0, 0, -4)


func _start_raid() -> void:
	if _raid_running:
		return
	_raid_running = true
	await hosts.fade_to(1.0, 1.4)
	# Night, if the game has a clock (scripts/time/, day/night thread).
	if ClassDB.class_exists("WorldTime") or ResourceLoader.exists("res://scripts/time/world_time.gd"):
		var wt: Script = load("res://scripts/time/world_time.gd")
		if wt and wt.has_method("is_night") and not wt.call("is_night"):
			wt.call("advance_to_hour", 22.0)
	for line in L.NIGHT_FALLS:
		await hosts.show_center(line, 1.8)
	_set_shrine_light(false)
	Combat.accord_failing = true
	hosts.player.global_position = _shrine_pos() + Vector3(0, 0.5, 9)
	await hosts.fade_to(0.0, 1.2)
	hosts.toast(L.ACCORD_BROKEN)
	_shake(1.6)
	sleep.start_raid()
	# Hask's Wardens take one of them off your hands.
	if MainQuest.choice(&"hask_help") == &"asked":
		Journey.add_step_progress(&"mq8_eyes_open", "hold_shrine")
		hosts.toast("Hask's Wardens hold the east side of the plaza.")
	_raid_open = true
	_raid_wave()


func _raid_wave() -> void:
	var step := Journey.current_step(&"mq8_eyes_open")
	if step.is_empty() or step["id"] != "hold_shrine":
		return
	var owed := int(step.get("goal", 5)) - int(step.get("count", 0))
	if owed <= 0:
		return
	hosts.toast(L.RAID)
	var on_death := func() -> void:
		Journey.add_step_progress(&"mq8_eyes_open", "hold_shrine")
	# _tick_raid sends the next wave. Asking for it here as well sent two, and
	# the first of them was never counted and fought on after the raid was won.
	_raiders = Lanternbound.ambush(main, _shrine_pos(), mini(owed, 3), hosts.player, on_death, 20.0, 2)


## While the raid runs, keep it going; once the step is past, close it.
func _tick_raid(delta: float) -> void:
	if not _raid_running and not _busy:
		# Back from a saved game in the middle of that night: pick it up again.
		if MainQuest.at(&"mq8_eyes_open", "hold_shrine"):
			_start_raid()
		elif MainQuest.at(&"mq8_eyes_open", "face_vesper") and not is_instance_valid(_vesper):
			_vesper = Vesper.make(main, _shrine_pos() + Vector3(-5, 0.1, 3), hosts.player, true)
	if not _raid_running or _raid_done:
		return
	if sleep.shard > 0.0 and not sleep.drain(_raiders.size(), delta):
		hosts.toast(L.SHARD_OUT)
		sleep.bell(1)
	if MainQuest.at(&"mq8_eyes_open", "hold_shrine"):
		if not _raid_open:
			return   # night is still falling
		_raiders = _raiders.filter(func(n) -> bool: return is_instance_valid(n) and not Combat.is_dead(n))
		if _raiders.is_empty():
			_raid_wave()
		return
	_raid_done = true
	var lost := sleep.end_raid()
	if lost == "":
		hosts.subtitle(MainQuest.lines(L.SHRINE_HELD))
	else:
		hosts.subtitle(L.SHRINE_LOST.map(func(l: Array) -> Array: return [l[0], String(l[1]).format({"who": PeopleRoster.display(lost)})]))
		Journey.flags["raid_lost"] = lost
	if not is_instance_valid(_vesper):
		_vesper = Vesper.make(main, _shrine_pos() + Vector3(-5, 0.1, 3), hosts.player, true)


func _vesper_at_shrine() -> void:
	await _say(L.VESPER_SHRINE)
	# The lantern takes the Frost spark (or whichever one you carry).
	for id in [&"spark_frost", &"spark_dusk", &"spark_mere", &"spark_wyrm", &"spark_thorn"]:
		if PlayerData.count_of(id) > 0:
			PlayerData.remove_item(id, 1)
			Journey.flags["vesper_took"] = String(id)
			hosts.toast("Lost: %s" % PlayerData.item(id).name)
			break
	MainQuest.choose(&"vesper_shrine", &"faced", {"vesper": -1})
	if is_instance_valid(_vesper):
		await Vesper.leave(_vesper)
	for line in L.SHRINE_RELIGHTS:
		await hosts.show_center(line, 1.8)
	Combat.accord_failing = false
	_set_shrine_light(true)
	Journey.complete_step(&"mq8_eyes_open", "face_vesper")


func _set_shrine_light(on: bool) -> void:
	var crystal := main.find_child("ShrineCrystal", true, false) as Node3D
	if crystal:
		crystal.visible = on


func _exit_tree() -> void:
	_titles_done()
	# Never leave the outpost unsafe behind a scene change.
	Combat.accord_failing = false


# =====================================================================
# Act III in the outpost
# =====================================================================

## Eye colours after the ending: the woken titan burns gold, the one that
## stayed is calm sea-green, and the Warden's titan sleeps (eye shut).
const ENDING_EYE := {"dawn": Color(1.0, 0.78, 0.3), "home": Color(0.35, 0.95, 0.8)}


func _apply_ending_look() -> void:
	var ending := String(MainQuest.ending()) if MainQuest.act_three_done() else ""
	if is_instance_valid(_eye):
		_eye.queue_free()
		_eye = null
	if ending == "warden":
		return
	_open_eye(true, ENDING_EYE.get(ending, Color(1.0, 0.5, 0.12)))


func _act_three_talk(key: String) -> void:
	match key:
		"mq9_titans_ribs/ask_odric":
			await _say(L.ODRIC_PROMISE)
			var pick := await hosts.dialogue.ask(L.ODRIC, "...", [MainQuest.fmt(L.ODRIC_FEEDING_ASK), L.ODRIC_FEEDING_OPTIONS[1]])
			if pick == 1:
				MainQuest.choose(&"odric_promise", &"blamed", {"odric": -1})
				await _say([[L.ODRIC, "Yes. I did. Every year I let it think so. Hate me if it helps, but listen first."]])
			else:
				MainQuest.choose(&"odric_promise", &"listened", {"odric": 1})
			await _say(L.ODRIC_FEEDING)
			await _say_with(L.ODRIC_COST if LongSleep.falls() > 0 else L.ODRIC_COST_NONE, _who([]))
			if not LongSleep.sleepers().is_empty():
				await _say_with(L.ODRIC_COST_NOW, {})
			Journey.flags["sleep_known"] = true
			await _say(L.ODRIC_SIBLING)
			Journey.complete_step(&"mq9_titans_ribs", "ask_odric")
		"mq9_titans_ribs/tell_odric":
			match MainQuest.choice(&"sleeper_promise"):
				&"promised":
					await _say(L.ODRIC_RIBS_PROMISE)
				&"truth":
					await _say(L.ODRIC_RIBS_TRUTH)
				_:
					await _say(L.ODRIC_RIBS_REFUSE)
			await _say(L.ODRIC_TO_PASS)
			Journey.complete_step(&"mq9_titans_ribs", "tell_odric")
		"mq10_highcrag/ask_hask":
			await _say(L.HASK_CLAIM)
			PlayerData.add_item(&"warden_token")
			hosts.toast("Received: %s" % PlayerData.item(&"warden_token").name)
			Journey.complete_step(&"mq10_highcrag", "ask_hask")
		"mq10_highcrag/tell_odric":
			await _say(L.ODRIC_AFTER_CLAIM)
			PlayerData.remove_item(&"warden_token", 1)
			Journey.complete_step(&"mq10_highcrag", "tell_odric")
		"mq11_beacon/talk_maren":
			await _say(L.MAREN_GOODBYE)
			if not LongSleep.sleepers().is_empty():
				await _say_with(L.MAREN_GOODBYE_SLEEPERS, _who(LongSleep.sleepers()))
			if Journey.flags.get("shrine_thorn", false):
				await _say(L.MAREN_GOODBYE_THORN)
			Journey.complete_step(&"mq11_beacon", "talk_maren")
		"mq11_beacon/go_home":
			await _epilogue()
		_:
			await _idle_talk("")


func _epilogue() -> void:
	var ending := String(MainQuest.ending())
	if ending == "":
		ending = "warden"
		Journey.flags["ending"] = ending
	await _say(L.ODRIC_EPILOGUE.get(ending, L.ODRIC_EPILOGUE["warden"]))
	Journey.flags["act3_done"] = true
	Journey.complete_step(&"mq11_beacon", "go_home")
	await hosts.fade_to(1.0, 1.6)
	LongSleep.wake_all(ending)
	sleep.rise()
	_apply_ending_look()
	await hosts.show_center(L.ENDING_TITLE.get(ending, ""), 3.0, 52)
	await hosts.show_center(L.THE_END, 3.2, 44)
	await hosts.fade_to(0.0, 1.6)
	if ending != "warden":
		_look_at_eye()
	hosts.toast(MainQuest.fmt(L.AFTER_STORY))
