extends SceneTree
## Watches customers leave Lily's shop, every physics tick: nobody may hop, and
## nobody may be moved to another spot. They finish talking, turn, go out by the
## door and down the street, wherever she stands and however long they waited.
## They walk, they don't run, and they are gone only when she can't see them.
##   godot --headless --audio-driver Dummy --fixed-fps 60 --path . --script res://tests/shop_leaving_test.gd
## Writes the save slot: run it with APPDATA pointed at a scratch folder.
## "-- --part=0" to "--part=2" are the thirds of the customers and "--part=3" is
## Lily's four, about a minute each, to run side by side.

const HOP := 2.0        # m/s upward: walking up the steepest step here stays under it
const POP := 0.3        # metres in one tick; a sprint is 0.15
## Where she stands from them (degrees from the way out, metres), how long they
## had been standing there, which place they stood at, and up or down the street.
const TRIALS := [
	[0.0, 1.2, 3.1, 0, 1.0], [45.0, 1.2, 4.3, 0, -1.0], [180.0, 1.6, 5.2, 0, -1.0], [-45.0, 1.2, 5.6, 0, 1.0], [0.0, 2.2, 4.8, 0, -1.0],
	[90.0, 1.3, 2.4, 0, -1.0], [-90.0, 1.3, 4.6, 0, 1.0], [0.0, 1.2, 5.4, 1, -1.0], [180.0, 1.6, 3.7, 1, 1.0], [20.0, 1.7, 5.0, 1, -1.0],
	[0.0, 3.4, 5.1, 0, -1.0], [-20.0, 1.2, 1.3, 0, 1.0], [135.0, 1.4, 4.9, 0, 1.0], [-60.0, 1.3, 5.3, 1, -1.0], [0.0, 1.0, 0.6, 0, -1.0],
]

var fails := 0
var part := -1


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	if not cond:
		fails += 1


func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--part="):
			part = int(a.trim_prefix("--part="))
	_run.call_deferred()


func _until(what: Callable, seconds: float) -> bool:
	var end := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < end:
		if what.call():
			return true
		await process_frame
	return false


func _run() -> void:
	load("res://scripts/ui/game_flow.gd").begin_new_game(self, "apothecary", "female")
	if not await _until(func() -> bool: return current_scene != null and current_scene.name == "Main" and current_scene.get("is_built"), 80.0):
		ok(false, "the town loads")
		quit(1)
		return
	var home: Node3D = current_scene.get_node("ApothecaryHome")
	var work: Node3D = home.get_node("ApothecaryWork")
	await _until(func() -> bool: return work.player != null, 20.0)
	load("res://scripts/time/world_time.gd").set_time(1, 11.0)
	work.next_in = 9999.0
	for i in TRIALS.size():
		if part < 0 or i % 3 == part:
			await _trial(home, work, i)
	if part < 0 or part == 3:
		await _loves(home, work)
	print("RESULT shop_leaving: %d failed" % fails)
	OS.kill(OS.get_process_id())


func _trial(home: Node3D, work: Node3D, i: int) -> void:
	var t: Array = TRIALS[i]
	var people: Array = load("res://scripts/alchemy/explorers.gd").PEOPLE
	var she: CharacterBody3D = work.player
	she.global_position = home.station + home.global_basis * Vector3(0.6, 0.3, 0)
	var c: Dictionary = work.come_in(people[i % people.size()], "mending_draught")
	var b: CharacterBody3D = c.body
	c.state = "waiting"      # here already
	c.slot = t[3]
	c.brain.stop()
	c.brain.place(home.stand(t[3]))
	var out: Vector3 = (home.from_door(Vector3(0, 0, -1.3)) - home.stand(t[3])).normalized()
	she.global_position = home.stand(t[3]) + out.rotated(Vector3.UP, deg_to_rad(t[0])) * float(t[1]) + Vector3(0, 0.15, 0)
	await create_timer(t[2]).timeout
	work.talk(c)
	var box: Node = work.hosts.dialogue
	await _until(func() -> bool:
		if box.is_open:
			if box._waiting_choice:
				if box._choices.get_child_count() > 0:
					box._picked.emit(box._choices.get_child_count() - 1)      # "I can't help you today."
			else:
				box._finish_typing()
				box._advanced.emit()
		return c.state == "leaving", 12.0)
	var how := "%s, she stood %d degrees off, %.1f m away, talked after %.1f s" % [c.who.name, t[0], t[1], t[2]]
	await _watch(home, b, how, func() -> bool: return true)


## Juno, Bastian, Cass and Thessaly walk off after a scene at the counter.
func _loves(home: Node3D, work: Node3D) -> void:
	var got: Array[Node] = []
	if not await _until(func() -> bool:
			got.assign(current_scene.find_children("RomanceOutpost", "", true, false))
			return not got.is_empty() and got[0].bodies.size() == 4, 40.0):
		ok(false, "Lily's four are in town")
		return
	var four: Node = got[0]
	var she: CharacterBody3D = work.player
	var way: Array = home.way_in()
	var i := 0
	for key: String in four.bodies:
		var b: CharacterBody3D = four.bodies[key]
		four._busy_with = key         # with her, as in a scene: their own day leaves them be
		four._show(b, true)
		b.get_node("GuideBrain").stop()
		b.get_node("GuideBrain").place(home.stand(0))
		# as a scene leaves them (closer than two bodies fit), beside them, in their way, in the doorway
		she.global_position = [home.stand(0).lerp(way[2], 0.35), home.stand(0) + home.global_basis * Vector3(1.0, 0, 0.6), home.stand(0).lerp(way[2], 0.9), home.from_door(Vector3(0, 0, 0.1))][i] + Vector3(0, 0.1, 0)
		b.get_node("GuideBrain").slip_by(she)
		await create_timer(4.0 + i * 0.4).timeout
		four._walk_off(key)
		await _watch(home, b, "%s walking off" % key, func() -> bool: return four._busy_with == key)
		four._show(b, false)
		i += 1


## Every tick from here until they are gone.
func _watch(home: Node3D, b: CharacterBody3D, how: String, going: Callable) -> void:
	var from := b.global_position
	var last := from
	var hops := []
	var pops := []
	var up := false
	var out_at := -1.0
	var s := 0.0
	var turned := -1.0
	var fastest := 0.0
	var watched := false
	while is_instance_valid(b) and not b.is_queued_for_deletion() and s < 90.0 and going.call():
		await physics_frame
		if not is_instance_valid(b):
			break
		s += 1.0 / Engine.physics_ticks_per_second
		var at := b.global_position
		if at.distance_to(last) > POP:
			pops.append("%.1f m at %.1f s" % [at.distance_to(last), s])
		if b.velocity.y > HOP and not up:
			hops.append("%.2f s" % s)
		up = b.velocity.y > HOP
		fastest = maxf(fastest, Vector2(b.velocity.x, b.velocity.z).length())
		watched = Adventurer.in_view(b, at)
		if turned < 0.0 and at.distance_to(from) > 0.5:
			turned = s
		if out_at < 0.0 and at.distance_to(home.from_door(Vector3(0, 0, 1.6))) < 1.4:
			out_at = s
		last = at
	ok(hops.is_empty(), "no hop: %s %s" % [how, hops])
	ok(pops.is_empty(), "no snapping: %s %s" % [how, pops])
	ok(turned > 0.0 and turned < 2.5 and out_at > 0.0 and out_at < 9.0 and s < 89.0, "under way after %.1f s, out of the door after %.1f, gone after %.1f" % [turned, out_at, s])
	ok(fastest < 2.5, "at a walk, %.1f m/s at most" % fastest)
	ok(not watched, "gone only once out of her sight (%.0f m from her)" % last.distance_to(home.get_parent().get_node("Player").global_position))
