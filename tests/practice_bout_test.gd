extends SceneTree
## The practice bout with Odric in the Duel Ring, in the real town.
##   LOAD_PACE=0 godot --headless --fixed-fps 60 --path . --script res://tests/practice_bout_test.gd [-- --only=finish]
## Drawn (xvfb-run, --rendering-driver opengl3), with --only=finish: --shots=DIR plays it with the real keys and saves
## the player's own view as it goes.

const L := preload("res://scripts/intro/intro_lines.gd")
var fails := 0
var main: Node
var d: Node
var hosts: Node
var p: CharacterBody3D
var c: Node
var shots := ""
var leave_at := 300


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _initialize() -> void:
	_go.call_deferred()


func _ticks(n: int) -> void:
	for i in n:
		await physics_frame


func _go() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7)
		if a.begins_with("--at="):
			leave_at = int(a.substr(5))
		if a.begins_with("--shots="):
			shots = a.substr(8)
	RenderingServer.render_loop_enabled = false
	SaveGame.new_game("shadow", "female", "Test")
	var J := root.get_node("Journey")
	J.reset_for_new_game()
	J.intro_pending = true
	SaveGame.extra["intro"] = {"stage": "tour", "ledge": Vector2(-1, 0), "falls": 0, "skipped": true,
		"stops": ["TourMarket", "TourShrine"], "toured": true, "pos": Vector3(-46, 1, -98), "yaw": 0.0}
	change_scene_to_file("res://scenes/main.tscn")
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 300000:
		await process_frame
		var k := InputEventKey.new()
		k.physical_keycode = KEY_ENTER
		k.pressed = true
		root.push_input(k)
		if current_scene != null and current_scene.has_node("IntroDirector") and root.get_node("Loading")._curtain == null:
			break
	main = current_scene
	d = main.get_node("IntroDirector")
	hosts = main.get_node("OutpostHosts")
	p = main.get_node("Player")
	c = p.get_node("Combatant")
	print("loaded after %d s" % ((Time.get_ticks_msec() - t0) / 1000))
	await _ticks(30)
	d.free()          # the bout is tried on its own, without the tour round it
	hosts.brain_of(hosts.guide).stop()
	for how: String in ["finish", "nothing", "walks", "stops", "steel", "leaves"]:
		if only == "" or only == how:
			await _bout(how)
	print("practice bout: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


## Script errors, which stop the game when it is played from the editor.
class Errors extends Logger:
	var seen: Array = []

	func _log_error(_f: String, file: String, line: int, code: String, why: String, _n: bool, type: int, _t: Array[ScriptBacktrace]) -> void:
		if type == Logger.ERROR_TYPE_SCRIPT:
			seen.append("%s (%s:%d)" % [why if why != "" else code, file, line])


## Out to the title in the middle of it (--at=N ticks in): nothing may be raised.
func _leaves(bout: Node) -> void:
	var errors := Errors.new()
	OS.add_logger(errors)
	change_scene_to_file(GameFlow.TITLE)
	for i in 1200:
		await physics_frame
		if current_scene and current_scene.scene_file_path == GameFlow.TITLE:
			break
	await _ticks(240)
	OS.remove_logger(errors)
	ok(current_scene.scene_file_path == GameFlow.TITLE and not is_instance_valid(bout), "leaves: the title is up, the bout is gone")
	ok(errors.seen.is_empty(), "leaves: no script error %s" % [errors.seen])
	ok(Combat.duels.is_empty(), "leaves: no duel left behind")


func _bout(how: String) -> void:
	print("--- ", how)
	var at: Vector3 = hosts.spot("TourDuelRing")
	hosts.guide.global_position = at + Vector3(0, 0.2, 0)
	p.global_position = at + Vector3(2, 0.3, 0)
	if shots == "":
		p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
		p.get_node("PlayerCombatInput").process_mode = Node.PROCESS_MODE_DISABLED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var had: String = Equipment.of(p).get_item_id("main_hand")
	var record := PlayerData.duel_record
	var xp: int = PlayerData.xp
	var bout: Node = load("res://scripts/intro/practice_bout.gd").new()
	bout.hosts = hosts
	(main if how == "leaves" else root).add_child(bout)
	var over := [false]
	var began := Time.get_ticks_msec()
	var run := func() -> void:
		await bout.fight()
		over[0] = true
	run.call()
	var ticks := 0
	var fought := 0
	var armed := false
	var lowest := 1.0
	var seen := {}
	var inside := false
	while not over[0] and ticks < 60 * 200:
		await physics_frame
		ticks += 1
		var he: Node3D = hosts.guide
		var to: Vector3 = (he.global_position - p.global_position) * Vector3(1, 0, 1)
		p.move_intent = Vector3.ZERO
		c.want_block = false
		if bout._d.is_empty():
			if ticks % 240 == 0:
				print("      he %s, you %s" % [he.global_position.snappedf(0.1), p.global_position.snappedf(0.1)])
			if shots != "":
				var spot := Vector3(-42.5, p.global_position.y, -112) if not inside else he.global_position
				inside = inside or p.global_position.distance_to(spot) < 1.0
				var way := spot - p.global_position
				p.get_node("PlayerController")._yaw = atan2(-way.x, -way.z)
				_key("move_forward", to.length() > 3.0)
			elif to.length() > 3.0:
				var gap := Vector3(-42.5, p.global_position.y, -112) - p.global_position      # follows him round the seats
				inside = inside or gap.length() < 1.0
				p.move_intent = to.normalized() if inside or p.global_position.distance_to(he.global_position) < 4.0 else gap.normalized()
			continue
		fought += 1
		lowest = minf(lowest, minf(Combat.health_of(p).ratio(), Combat.health_of(he).ratio()))
		armed = armed or (Equipment.of(p).is_lent() and Equipment.of(he).is_lent() and Equipment.of(p).is_drawn())
		if fought < 60:
			continue
		match how:
			"finish":
				await _play(bout, to, fought, seen)
			"walks":
				p.move_intent = -to.normalized()
			"stops":
				if fought == 100:
					var e := InputEventAction.new()
					e.action = "menu_inventory"
					e.pressed = true
					Input.parse_input_event(e)
			"leaves":
				if fought >= leave_at:
					await _leaves(bout)
					return
				await _play(bout, to, fought, seen)
			"steel":
				if fought == 100:
					Equipment.of(p).equip("arming_sword")
	p.move_intent = Vector3.ZERO
	c.want_block = false
	var secs := fought / 60.0
	print("      took %d ticks in all; %.1f m apart, combatants %s" % [ticks, (p.global_position - hosts.guide.global_position).length(), [bout._mine, bout._his]])
	ok(over[0], "%s: it ends (%.0f s of fighting, passes %s)" % [how, secs, bout.made])
	if how == "finish":
		ok(bout.made == (["struck", "heavy", "blocked", "rolled"] as Array[String]) and secs < 90.0, "finish: all four passes")
	else:
		ok(secs < 30.0 and bout.made.size() < 4, "%s: nobody is held up" % how)
	ok(armed, "%s: wooden swords in both hands" % how)
	ok(lowest >= 0.5, "%s: nobody near losing (lowest health %.2f)" % [how, lowest])
	await _ticks(20)
	ok(Combat.health_of(p).ratio() > 0.999 and Combat.health_of(hosts.guide).ratio() > 0.999, "%s: both whole after it" % how)
	var now: String = Equipment.of(p).get_item_id("main_hand")
	ok(now == ("arming_sword" if how == "steel" else had) and not Equipment.of(p).is_lent() and not Equipment.of(hosts.guide).is_lent(), "%s: your own weapon back (%s)" % [how, now])
	ok(Combat.duels.is_empty() and Combat.arms_away(p) and not hosts._busy, "%s: weapons away again" % how)
	ok(PlayerData.duel_record == record and PlayerData.xp == xp, "%s: nothing counted" % how)
	if how == "steel":
		if had == "":
			Equipment.of(p).unequip("main_hand")
		else:
			Equipment.of(p).equip(had)
	if how == "finish":
		ok(FightLessons.learned(&"do_attack") and FightLessons.learned(&"do_guard"), "finish: those lessons are not given again")
	bout.queue_free()


## A player who does what the key says, a moment late.
func _play(bout: Node, to: Vector3, tick: int, seen: Dictionary) -> void:
	var asked: String = Notices.asking()
	if shots != "":
		await _play_for_real(asked, to, tick, seen)
		return
	var he: Node = hosts.guide.get_node("Combatant")
	if asked != "" and not seen.has(asked):
		seen[asked] = tick
		print("      key: ", asked)
	if c.is_busy():
		return
	if to.length() > 2.2 and asked != "roll clear":
		p.move_intent = to.normalized() * 0.7
	match asked:
		"strike":
			if to.length() < 2.4:
				c.want_light = true
		"hold for a heavy blow":
			if to.length() < 2.6:
				c.want_heavy = true
		"block":
			c.want_block = he.is_winding_up()
		"roll clear":
			if he.is_winding_up() and he.time_to_strike() < 0.22:
				p.move_intent = to.normalized().cross(Vector3.UP)
				c.want_dodge = true


func _key(action: String, on: bool) -> void:
	if on:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _play_for_real(asked: String, to: Vector3, tick: int, seen: Dictionary) -> void:
	var he: Node = hosts.guide.get_node("Combatant")
	if asked != seen.get("last", ""):
		seen["last"] = asked
		seen["since"] = tick
	var t: int = tick - seen.get("since", tick)          # reads the key first, as people do
	var soon: bool = he.is_winding_up() and he.time_to_strike() < 0.2
	if c.lock_target == null and tick % 60 == 0 and to.length() < 6.0:
		var e := InputEventAction.new()        # locked on, as the player learns to fight
		e.action = "lock_on"
		e.pressed = true
		Input.parse_input_event(e)
	_key("move_forward", to.length() > 2.4)
	_key("block", asked == "block" and soon or (asked == "block" and c.state == Combatant.State.BLOCK and he.state == Combatant.State.ATTACK))
	_key("attack", (asked == "strike" and t > 60 and t % 40 < 4) or (asked == "hold for a heavy blow" and t > 50 and t % 70 < 30))
	if asked == "roll clear" and soon:
		_key("move_left", true)
		c.want_dodge = true
	elif c.state != Combatant.State.DODGE:
		_key("move_left", false)
	if tick % 26 == 0 and seen.get("shots", 0) < 40:
		seen["shots"] = seen.get("shots", 0) + 1
		await process_frame
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_png("%s/bout_%02d.png" % [shots, seen.shots])
