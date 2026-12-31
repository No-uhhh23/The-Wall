extends SceneTree
## The one full playtest: a bot plays the game from the title screen, without
## graphics. Run it with tools/playtest.sh (it also makes a clean save folder,
## runs both parts and keeps the answer short).
##   part 1: new game, climb, tour, first night, menus, through the first gate,
##           a fight with loot, home, selling, out again, dying, home again
##           (`-- --skip-intro` starts after the first night, to look into a failure)
##   part 2 (`-- --reload`, a new process): title, Continue, everything still there
## Waits for loading by the real clock, everything else by game time.

const LOAD_LIMIT := 420.0   # real seconds one loading screen may take
const NOTE := "user://playtest.json"


## Counts the script errors of our own code while the bot plays.
class Errors extends Logger:
	var seen := {}
	var lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _notify: bool,
			type: int, traces: Array[ScriptBacktrace]) -> void:
		if type != Logger.ERROR_TYPE_SCRIPT:
			return
		var at := "%s:%d" % [file, line]
		if not traces.is_empty() and traces[0].get_frame_count() > 0:
			at = "%s:%d" % [traces[0].get_frame_file(0), traces[0].get_frame_line(0)]
		lock.lock()
		var what := "%s (%s)" % [rationale if rationale != "" else code, at]
		seen[what] = int(seen.get(what, 0)) + 1
		lock.unlock()


var errors := Errors.new()
var fails := 0
var part := ""
var t0 := 0


func _initialize() -> void:
	OS.add_logger(errors)
	Engine.max_fps = 0
	_run.call_deferred()


func _run() -> void:
	await process_frame
	if "--reload" in OS.get_cmdline_user_args():
		await _reload()
	else:
		await _play()
	_finish()


func _play() -> void:
	if "--skip-intro" in OS.get_cmdline_user_args():
		if not await _wake_in_town():
			return
	else:
		step("new game")
		if not await _new_game():
			return
		step("climb")
		if not await _climb():
			return
		step("tour and first night")
		if not await _tour():
			return
	step("menus")
	await _menus()
	step("through the first gate")
	if not await _cross():
		return
	step("fight")
	await _fight()
	step("home with loot")
	if not await _walk_home():
		return
	_sell()
	step("dying beyond the Wall")
	if not await _cross() or not await _die():
		return
	step("saving")
	await _save()


# ------------------------------------------------------------------ helpers

func step(what: String) -> void:
	_close_step()
	part = what
	t0 = Time.get_ticks_msec()


func _close_step() -> void:
	if part != "":
		print("[playtest] %-26s %3d s" % [part, (Time.get_ticks_msec() - t0) / 1000])
	part = ""


## A check. Only failures are printed. Returns the check, to stop on.
func ok(good: bool, what: String) -> bool:
	if not good:
		fails += 1
		print("[playtest] FAIL  %s: %s" % [part, what])
	return good


func _finish() -> void:
	_close_step()
	for e in errors.seen:
		fails += 1
		print("[playtest] FAIL  script error, %d times: %s" % [errors.seen[e], e])
	print("[playtest] %s" % ("PART PASSED" if fails == 0 else "%d FAILED" % fails))
	OS.kill(OS.get_process_id())   # a normal exit can take minutes after --script


func wait(sec: float) -> void:
	await create_timer(sec).timeout


## Until `done` says true; `limit` is in game seconds.
func until(done: Callable, limit: float) -> bool:
	var t := 0.0
	while t < limit:
		if done.call():
			return true
		await physics_frame
		t += 1.0 / Engine.physics_ticks_per_second
	return done.call()


## Until the scene is up, built, and the loading curtain is gone.
func arrive(scene: String) -> bool:
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < LOAD_LIMIT * 1000.0:
		await process_frame
		var s := current_scene
		if s and s.scene_file_path.ends_with(scene) and not root.get_node("Loading").busy \
				and s.get("ready_to_play") != false and s.get("is_built") != false:
			await wait(1.5)
			return true
	return ok(false, "%s never finished loading" % scene)


func player() -> Adventurer:
	return current_scene.get("player") as Adventurer


func put(at: Vector3) -> void:
	player().global_position = at
	player().velocity = Vector3.ZERO


## Hands the body to the bot (true) or back to the player's keys.
func drive(on: bool) -> void:
	player().get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	player().move_intent = Vector3.ZERO


## Walks straight at a point until `done`.
func walk(to: Vector3, done: Callable, limit: float) -> bool:
	drive(true)
	var good := await until(func() -> bool:
		if done.call():
			return true
		if player() == null:
			return false
		var d := to - player().global_position
		d.y = 0.0
		player().move_intent = d.normalized() if d.length() > 0.3 else Vector3.ZERO
		return false, limit)
	return good


func journey() -> Node:
	return root.get_node("Journey")


# ------------------------------------------------------------------ the steps

func _new_game() -> bool:
	change_scene_to_file(GameFlow.TITLE)
	if not await arrive("title_menu.tscn"):
		return false
	current_scene._on_new_journey()
	if not await arrive("character_select.tscn"):
		return false
	current_scene._name.text = "Playtest"
	current_scene._start_game()
	if not await arrive("intro.tscn"):
		return false
	current_scene._hurry = true
	if not await arrive("main.tscn"):
		return false
	return ok(SaveGame.char_name == "Playtest" and SaveGame.exists(), "the new character is on disk")


func _wake_in_town() -> bool:
	step("town, intro skipped")
	SaveGame.new_game("shadow", "male", "Playtest")
	journey().reset_for_new_game()
	journey().finish_intro()
	change_scene_to_file(GameFlow.GAME)
	return await arrive("main.tscn")


func _climb() -> bool:
	var trail: Node = current_scene.get_node_or_null("ClimbTrail")
	var director: Node = current_scene.get_node_or_null("IntroDirector")
	if not ok(trail != null and director != null, "the climb is there"):
		return false
	await wait(1.0)
	ok(player().global_position.y < -80.0 and player().is_on_floor(), "you start low on the cliff, standing")
	# One stop on each leg (tests/climb_course_test.gd does every jump).
	for c: Dictionary in trail.checkpoints:
		put(c["pos"] + Vector3(0, 0.5, 0))
		await wait(0.6)
		ok(player().is_on_floor() and absf(player().global_position.y - c["pos"].y) < 1.5, "ground on the climb at y %.0f" % c["pos"].y)
	# The last ledge on foot, turning in under the arch.
	put(trail.road(trail.legs - 1, trail.leg_length - 8.0) + Vector3(0, 0.3, 0))
	var lane: float = trail.road(trail.legs - 1, trail.leg_length - 4.0).z
	drive(true)
	await until(func() -> bool:
		var d: Vector3 = trail.top_point - player().global_position
		d.y = 0.0
		if absf(d.x) > 0.8:
			d = Vector3(signf(d.x) * 4.0, 0, clampf(lane - player().global_position.z, -2.0, 2.0))
		elif player().global_position.z <= 38.6:
			d = Vector3.FORWARD
		player().move_intent = d.normalized()
		return director._stage != "climb", 30.0)
	return ok(director._stage != "climb", "walked in at the top")


## Follows the guide and clicks through every line, then goes to bed.
func _tour() -> bool:
	var director: Node = current_scene.get_node("IntroDirector")
	var hosts: Node = current_scene.get_node("OutpostHosts")
	var talk: DialogueBox = hosts.dialogue
	var lines := 0
	var inside := false
	var t := 0.0
	var stood := Vector3.INF      # where it was, and for how long it has walked without getting off that spot
	var held := 0.0
	drive(true)
	while t < 500.0 and director._stage != "bed":
		var mark = hosts._waypoint_target
		var goal: Vector3 = hosts.guide.global_position
		if mark is Node3D and is_instance_valid(mark):
			goal = mark.global_position
		elif mark is Vector3:
			goal = mark
		var door: bool = mark == hosts.innkeeper and not inside
		if door:   # in by the door, not through the wall beside it
			goal = hosts.spot("InnDoor")
		var to := goal - player().global_position
		to.y = 0.0
		inside = inside or (door and to.length() < 0.8)
		player().move_intent = to.normalized() if to.length() > (0.6 if door else 3.0) else Vector3.ZERO
		held = held + 0.05 if to.length() > 3.0 and not talk.is_open and player().global_position.distance_to(stood) < 0.6 else 0.0
		if held == 0.0:
			stood = player().global_position
		if to.length() > 9.0 or held > 3.0:      # it walks straight on, and can lean on a wall for ever
			if to.length() <= 9.0:
				print("[playtest] led round a wall %.1f m from %s at %s" % [to.length(), goal, player().global_position])
			held = 0.0
			put(goal - to.normalized() * 2.5 + Vector3(0, 0.5, 0))
		if talk.is_open:
			if talk._waiting_choice:
				talk._picked.emit(0)
			else:
				talk._finish_typing()
				talk._advanced.emit()
				lines += 1
		await wait(0.05)
		t += 0.05
	if director._stage != "bed":      # once in 26 tours (Dec 30): most likely it leaned on a wall 6 to 9 m from Odric
		var g: Node = hosts.brain_of(hosts.guide)
		print("[playtest] tour stuck: you %s, guide %s (walking %s to %s), stops %s, talk open %s, asked %s, busy %s, mark %s, duel %s, paused %s" % [player().global_position,
			hosts.guide.global_position, g._moving, g._final, director._stops, talk.is_open, talk._waiting_choice, hosts._busy, hosts._waypoint_target, Combat.duels.size(), paused])
	if not ok(director._stage == "bed", "the tour ends at the inn (stuck at '%s')" % director._stage):
		return false
	ok(lines >= 25, "the tour was spoken (%d lines)" % lines)
	for m in ["InnStairsFoot", "InnUpstairs", "FirstNightRoomDoor", "FirstNightBed"]:
		put(hosts.spot(m) + Vector3(0, 0.3, 0))
		await wait(0.4)
	if not ok(await until(func() -> bool: return SaveGame.intro_done, 40.0), "slept the first night"):
		return false
	await wait(8.0)
	ok(journey().active_quest_id() == journey().QUEST, "the first quest has started")
	ok(not is_instance_valid(director) or director._stage == "done", "the intro lets go of you")
	drive(false)
	return true


func _menus() -> void:
	var menu: GameMenu = current_scene.find_children("*", "GameMenu", true, false)[0]
	for t: Dictionary in GameMenu.TABS:
		menu.open(t.id)
		await wait(0.5)
		ok(menu.is_open and menu.current == t.id, "the %s page opens" % t.id)
	menu.close()
	await wait(0.6)
	ok(not menu.is_open and player().can_process(), "the menu closes and lets you move")


## Walks into the first gate's shaft and comes out beyond.
func _cross() -> bool:
	var shaft := {}
	for s: Dictionary in current_scene.outpost.shafts:
		if s.spawn == GateLocks.FIRST_GATE:
			shaft = s
	if not ok(not shaft.is_empty(), "the first gate is in the cave"):
		return false
	put(shaft.mouth + shaft.out + Vector3(0, 0.5, 0))
	await wait(1.5)
	var from := player().global_position
	if not ok(player().is_on_floor(), "there is ground before the first gate (%s)" % from):
		return false
	var town := current_scene
	if not ok(await walk(shaft.mouth - shaft.out * 12.0, func() -> bool: return town.get("_travelling"), 10.0),
			"walking into the first gate takes you through (from %s to %s)" % [from, player().global_position]):
		return false
	if not await arrive("beyond.tscn"):
		return false
	ok(player().is_on_floor(), "you stand on the ground beyond")
	return ok(not player().is_dead(), "you arrive alive")


## Beats the nearest ordinary creature with the starting weapon, blow by blow.
func _fight() -> void:
	var spawner: Node = current_scene.find_children("*", "MobSpawner", true, false)[0]
	var near := func(a: Node3D, b: Node3D) -> bool:
		return a.global_position.distance_squared_to(player().global_position) < b.global_position.distance_squared_to(player().global_position)
	var foes: Array = []
	await until(func() -> bool:
		foes.assign(spawner.all_mobs().filter(func(m: Mob) -> bool: return not m.is_dead() and not m.is_boss))
		return not foes.is_empty(), 30.0)
	if not ok(not foes.is_empty(), "there are creatures near the first gate"):
		return
	foes.sort_custom(near)
	var foe: Mob = foes[0]
	var me := Combat.combatant_of(player())
	var life := Combat.health_of(player())
	var hurt := [0, 0]   # blows that landed on it, on us
	var bags: Array = []
	var on_hit := func(who: Node, whom: Node, amount: float, _info: Dictionary) -> void:
		if amount > 0.0 and who == player() and whom == foe:
			hurt[0] += 1
		elif amount > 0.0 and whom == player():
			hurt[1] += 1
			life.health = maxf(life.health, life.max_health * 0.6)   # the bot can't dodge
	var on_loot := func(bag: Node) -> void: bags.append(bag)
	Combat.events.hit_landed.connect(on_hit)
	Combat.events.loot_dropped.connect(on_loot)
	var xp := PlayerData.carried_xp + PlayerData.xp + PlayerData.level * 100000
	drive(true)
	put(foe.global_position + Vector3(3, 1.0, 0))
	await until(func() -> bool:
		if not is_instance_valid(foe) or foe.is_dead():
			return true
		var d := foe.global_position - player().global_position
		d.y = 0.0
		if d.length() > 12.0:
			put(foe.global_position + Vector3(3, 1.0, 0))
		player().move_intent = d.normalized() if d.length() > 1.6 else d.normalized() * 0.05
		me.aim_point = Combat.aim_point_of(foe)
		if d.length() < 2.4:
			me.want_light = true
		return false, 90.0)
	player().move_intent = Vector3.ZERO
	var kind := String(foe.id) if is_instance_valid(foe) and "id" in foe else "creature"
	ok(hurt[0] > 0, "your blows land on the %s" % kind)
	ok(not is_instance_valid(foe) or foe.is_dead(), "the %s can be beaten in 90 s (%d blows landed)" % [kind, hurt[0]])
	ok(PlayerData.carried_xp + PlayerData.xp + PlayerData.level * 100000 > xp, "the kill gives experience")
	await wait(1.5)
	# The pack it left: walk up and press E.
	var before := _belongings()
	bags = bags.filter(func(b: Variant) -> bool: return is_instance_valid(b))
	if ok(not bags.is_empty(), "it drops a pack"):
		put(bags[0].global_position + Vector3(0.6, 0.6, 0))
		await wait(0.5)
		player().get_node("PlayerCombatInput")._pickup()   # what E does (keys need a caught mouse, which headless has not)
		await wait(1.0)
		ok(_belongings() != before, "you can pick the pack up")
	Combat.events.hit_landed.disconnect(on_hit)
	Combat.events.loot_dropped.disconnect(on_loot)
	drive(false)


func _walk_home() -> bool:
	PlayerData.add_item(&"cinder_ore", 2)   # something to sell, whatever dropped
	var marker := current_scene.spawns_root.get_node(String(GateLocks.FIRST_GATE)) as Marker3D
	var gate: Node3D = marker.get_node("WayBack")
	var inside := (gate.area.get_child(0) as Node3D).global_position
	put(marker.global_position + Vector3(0, 1.0, 0))
	await wait(1.0)
	var land := current_scene
	if not ok(await walk(inside, func() -> bool: return not land.ready_to_play, 12.0), "walking into the gate takes you home (ended at %s, gate %s)" % [player().global_position if player() else null, inside]):
		return false
	if not await arrive("main.tscn"):
		return false
	ok(player().is_on_floor(), "you stand on the ground at home")
	return ok(PlayerData.count_of(&"cinder_ore") >= 2, "loot came home")


func _sell() -> void:
	var had := PlayerData.gold
	var earned: int = journey().sell_all_loot()
	ok(earned > 0 and PlayerData.gold == had + earned, "Quillon pays for loot (%d gold)" % earned)
	ok(PlayerData.count_of(&"cinder_ore") == 0, "sold loot leaves the bag")


func _die() -> bool:
	PlayerData.add_item(&"cinder_ore", 3)
	await wait(1.0)
	Combat.health_of(player()).take_damage(1.0e9, null, {})
	await wait(1.0)
	if not ok(player() != null and player().is_dead(), "a deadly blow kills"):
		return false
	if not await arrive("main.tscn"):
		return false
	await wait(8.0)
	ok(not player().is_dead() and player().can_process(), "you wake up alive at home")
	ok(player().global_position.y > -5.0, "you wake up above the ground")
	ok(PlayerData.count_of(&"cinder_ore") == 0, "what you carried stays where you fell")
	return ok(FallenPack.has_any(), "your pack is marked beyond")


func _belongings() -> Dictionary:
	return {
		"name": SaveGame.char_name, "class": SaveGame.class_id, "sex": SaveGame.sex,
		"nights": SaveGame.nights_slept, "intro": SaveGame.intro_done,
		"gold": PlayerData.gold, "level": PlayerData.level, "xp": PlayerData.xp,
		"bag": PlayerData.bag, "gear": PlayerData.equipment,
		"quests": journey().quests, "packs": FallenPack.entries().size(),
	}.duplicate(true)


func _save() -> void:
	PlayerData.add_item(&"boar_hide", 4)
	GameFlow.to_title(self)
	if await arrive("title_menu.tscn"):
		var f := FileAccess.open(NOTE, FileAccess.WRITE)
		f.store_string(JSON.stringify(_belongings()))


func _reload() -> void:
	step("save and reload")
	var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(NOTE))
	if not ok(kept is Dictionary, "part 1 left its notes"):
		return
	change_scene_to_file(GameFlow.TITLE)
	if not await arrive("title_menu.tscn"):
		return
	current_scene._on_continue()
	if not await arrive("main.tscn"):
		return
	var now: Dictionary = JSON.parse_string(JSON.stringify(_belongings()))
	for k: String in kept:
		ok(now[k] == kept[k], "%s is the same after Continue (was %s, is %s)" % [k, str(kept[k]).left(300), str(now[k]).left(300)])
	ok(player().is_on_floor() and not player().is_dead(), "you stand in the town")
	var from := player().global_position
	drive(true)
	player().move_intent = Vector3(0, 0, -1)
	await wait(1.5)
	ok(player().global_position.distance_to(from) > 1.0, "you can walk")
