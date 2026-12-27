extends SceneTree
## Beyond the Wall no sign lies on another: the name of a land, the card with news over a fight and what somebody says
## come after or under one another, whichever is first, and nothing is lost. Where the story waits, the compass shows
## the story's mark only. In the real land, about a minute:
##   godot --headless --fixed-fps 60 --path . --script res://tests/signs_test.gd

var fails := 0
var land: Node
var hero: Node3D
var it: Node                  # Notices
var laid := 0                 # frames in which one lay on the other
var fighting := false


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	SaveGame.new_game("metal", "male", "T")
	var j := root.get_node("Journey")
	j.reset_for_new_game()
	j.finish_intro()
	PlayerData._start_fresh(0)
	PlayerData.started = true
	j.quests.clear()
	GateLocks.mark(&"glasswind_steppe", "open")
	BeyondTravel.pending_spawn = &"glasswind_steppe"
	load("res://scripts/ui/loading/loading_screen.gd").go(self, "res://scenes/beyond/beyond.tscn", {})
	while not (current_scene and current_scene.get("ready_to_play") and not root.get_node("Loading").busy):
		await process_frame
	land = current_scene
	hero = land.player
	it = Notices._it
	Combat.health_of(hero).invulnerable = true
	process_frame.connect(_look)
	await _sec(8.0)
	for h in root.find_children("*", "CombatHud", true, false) + root.find_children("*", "CombatHUD", true, false):
		h.set_process(false)      # it says 60 times a second that there is no fight
	fighting = true
	# The same second: a border, a creature never met.
	await _new_creature(&"thornkin")
	_border()
	await _shown("New in your journal: Thornkin", "met on the border")
	await _sec(3.0)
	# The note first, the border while it is up.
	await _new_creature(&"shardling")
	while it._notice.is_empty():
		await process_frame
	ok(it._card.get_parent() == it._high, "the note stands at the top, as in a fight")
	_border()
	var t := await _title()
	ok(t < 20.0, "a border crossed under a note still gets its name (%.1f s later)" % t)
	# A word in the middle of a title.
	await _sec(9.0)
	_border()
	await _title()
	Notices.quick("Not enough stamina")
	Notices.say("Odric", "Mind the edge, now.")
	Notices.tell("Something longer that can wait for a moment.")
	await _shown("Not enough stamina", "a quick word during a title")
	await _shown("Mind the edge, now.", "what somebody says during a title")
	await _shown("Something longer that can wait for a moment.", "longer news during a title")
	await _sec(4.0)
	ok(laid == 0, "no sign lay on another (%d frames)" % laid)
	fighting = false
	# The Beacon.
	var hud: Node = root.find_children("*", "EssentialsHud", true, false)[0]
	var story := land.get_node("StoryBeyond")
	var beacons := func() -> Array: return hud._markers.filter(func(m: Dictionary) -> bool: return "Beacon" in m.label).map(func(m: Dictionary) -> String: return m.kind)
	hud._scan()
	ok(beacons.call() == ["beacon"], "without a story step there: the place's own mark %s" % [beacons.call()])
	j.start_quest(&"mq2_wall_remembers")
	for st: Dictionary in j.quests["mq2_wall_remembers"]["steps"]:
		if st["id"] in ["reach_beacon", "defend_beacon"]:
			break
		st["done"] = true
	j.quest_changed.emit(&"mq2_wall_remembers")
	await _sec(2.0)
	hud._scan()
	ok(beacons.call() == ["quest"], "with one: the story's only %s" % [beacons.call()])
	ok(story._waypoint.visible, "and the story's mark stands")
	print("signs: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


func _sec(s: float) -> void:
	for i in int(s * 60.0):
		await process_frame


func _look() -> void:
	if fighting:
		Notices.fight_top = 92.0
	if not is_instance_valid(land) or land.region_label.modulate.a < 0.02:
		return
	var name_at := _words(land.region_label)
	for c: Control in [it._card, it._speech]:
		if c.is_visible_in_tree() and c.modulate.a > 0.02 and c.get_global_rect().intersects(name_at):
			laid += 1
			if laid == 1:
				print("      ", c.get_global_rect(), " on ", name_at)


func _words(l: Label) -> Rect2:
	return l.get_global_rect()


func _border() -> void:
	land._region = -7
	land._region_candidate = -7


func _title() -> float:
	var t := 0.0
	while land.region_label.modulate.a < 0.5 and t < 25.0:
		await process_frame
		t += 1.0 / 60.0
	return t


func _shown(text: String, what: String) -> void:
	var t := 0.0
	while not text in Notices.told and t < 25.0:
		await process_frame
		t += 1.0 / 60.0
	ok(t < 25.0, "%s is shown (%.1f s)" % [what, t])


func _new_creature(id: StringName) -> void:
	var m := Mob.create(id, 1)
	var log_of: Node = land.find_children("*", "BeastLog", true, false)[0] if not land.find_children("*", "BeastLog", true, false).is_empty() else null
	if log_of:
		log_of.book().erase(String(id))
	m.position = land.to_local(hero.global_position + Vector3(4, 0.5, 0))      # before it is added: that is its home
	land.add_child(m)
	await process_frame
