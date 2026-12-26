extends SceneTree
## Your own death: everything else leaves the screen, the words stay off the middle, what you lost is told, and
## afterwards every panel and every held note is back.
##   godot --headless --path . --script res://tests/death_card_test.gd -- [--town] [--shots=DIR]     (pictures: --rendering-driver opengl3 --fixed-fps 60)

var fails := 0
var dir := ""
var player: Node3D
var input: Node
var life: Node


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print("%s %s" % ["ok  " if good else "FAIL", what])
	fails += int(not good)


func _secs(s: float) -> void:
	while s > 0.0:
		await process_frame
		s -= root.get_process_delta_time()


func _shot(what: String) -> void:
	if dir == "":
		return
	for i in 2:
		await process_frame
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [dir, what], 0.9)


func _layers() -> Array:
	var out := []
	for l: CanvasLayer in root.find_children("*", "CanvasLayer", true, false):
		if l.visible and l.layer >= 0 and l.layer < DeathCard.LAYER and l.find_children("*", "Control", true, false).any(func(c: Control) -> bool: return (c is Label or c is TextureRect or c is PanelContainer) and c.is_visible_in_tree()):
			out.append(l)
	return out


func _veiled(l: CanvasLayer) -> bool:
	return l.get_children().any(func(c: Node) -> bool: return c is CanvasModulate and c.color.a == 0.0)


## One death: how it reads, and that all is as it was after it.
func _die(name: String, scale: float, killer: Node, gold: int, items: int, falling := false) -> void:
	root.content_scale_factor = scale
	PlayerData.bag.clear()
	PlayerData.gold = gold
	for i in items:
		PlayerData.add_item(&"cinder_ore", 1)
	await _secs(0.6)
	var before := _layers()
	if falling:
		player.fall.killed_by_fall = true
	life.take_damage(99999.0, killer)
	input._dead_t = -1.0      # stays down for as long as the pictures take
	Notices.tell("Held for %s." % name)
	await _secs(0.4)
	ok(DeathCard.alone(), "%s: alone on the screen" % name)
	var left := _layers().filter(func(l: CanvasLayer) -> bool: return not _veiled(l))
	ok(left.is_empty(), "%s: nothing else is written there %s" % [name, left.map(func(l: Node) -> String: return str(l.get_path()))])
	if name == "first":
		await _shot(name + "_early")
	await _secs(2.6)
	var c := DeathCard._it
	ok(not root.find_children("*", "TitleCard", true, false).any(func(k: Control) -> bool: return k.visible and k.modulate.a > 0.0), "%s: no title over it" % name)
	print("     '%s' / '%s'" % [c._how, c._cost])
	ok(c._cost != "", "%s: what it cost is told" % name)
	ok(not Notices.told.has("Held for %s." % name), "%s: a note waits" % name)
	await _shot(name)
	input.hud.death_clear()
	life.revive(1.0)
	if falling:
		player.fall.killed_by_fall = false
	for b in get_nodes_in_group("loot_bags"):
		if b.global_position.distance_to(player.global_position) < 12.0:
			b.queue_free()
	await _secs(1.2)
	for i in 100:      # others may be ahead of it
		if Notices.told.has("Held for %s." % name):
			break
		await _secs(0.1)
	ok(Notices.told.has("Held for %s." % name), "%s: and is told afterwards" % name)
	ok(before.all(func(l: Variant) -> bool: return not is_instance_valid(l) or not l.get_children().any(func(n: Node) -> bool: return n is CanvasModulate)) and not DeathCard.up, "%s: every panel is back" % name)
	await _secs(2.0)


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	var town := false
	for a in OS.get_cmdline_user_args():
		town = town or a == "--town"
		if a.begins_with("--shots="):
			dir = a.substr(8)
	SaveGame.new_game("metal", "male", "T")
	var j := root.get_node("Journey")
	j.reset_for_new_game()
	j.finish_intro()
	j.sleep_night()
	PlayerData.started = false
	PlayerData.ensure_started()
	if not town:
		j.notify(&"entered_beyond")
		BeyondTravel.pending_spawn = &"glasswind_steppe"
	change_scene_to_file("res://scenes/main.tscn" if town else "res://scenes/beyond/beyond.tscn")
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < 240000:
		await process_frame
		var s := current_scene
		if s and (s.has_node("OutpostHosts") if town else ("ready_to_play" in s and s.ready_to_play)) and Time.get_ticks_msec() - t > 8000:
			break
	await _secs(8.0)
	player = current_scene.get_node("Player") if town else current_scene.player
	input = player.get_node("PlayerCombatInput")
	life = Combat.health_of(player)
	if town:
		if dir != "":      # the whole way, from the blow to standing up
			life.take_damage(99999.0, null)
			for i in 16:
				await _shot("strip_%02d" % i)
				await _secs(0.6)
			await _secs(6.0)
		await _die("town", 1.0, null, 40, 2)
		await _die("town_fall", 1.0, null, 40, 2, true)
		var hosts := current_scene.get_node("OutpostHosts")
		hosts.dialogue.say([["Maren", "One thing and another."]])
		await _secs(0.5)
		await _die("in_a_talk", 1.0, null, 0, 1)
		ok(hosts.dialogue.is_open, "the talk goes on")
		hosts.dialogue._finish_typing()
		hosts.dialogue._advanced.emit()
		await _secs(0.5)
		hosts.show_title("The Outpost", "Last safe ground before the Wall")
		await _secs(1.0)
		await _die("in_a_title", 1.0, null, 0, 1)
		var menu := get_first_node_in_group("game_menu")
		menu.open("inventory")
		await _secs(0.5)
		await _die("in_a_menu", 1.0, null, 0, 1)
		ok(not menu.is_open, "the menu is shut")
		input.hud.banner("Defeat", "You yield to Odric Vane.")
		await _secs(0.6)
		await _shot("duel_lost")
	else:
		var m := Mob.create(&"shardling", 1)
		m.position = player.global_position + player.global_basis * Vector3(0.6, 0.5, -1.8)
		current_scene.add_child(m)
		await _secs(0.5)
		if dir != "":
			life.take_damage(99999.0, m)
			input._dead_t = -1.0
			for i in 8:
				await _shot("gate_%02d" % i)
				await _secs(0.5)
			input.hud.death_clear()
			life.revive(1.0)
			await _secs(3.0)
		await _die("first", 1.0, m, 0, 4)
		await _die("large", 1.5, m, 128, 4)
		await _die("small", 0.8, m, 0, 0)
		await _die("fall", 1.0, null, 57, 0, true)
		WorldTime.set_time(3, 23.5)
		await _secs(3.0)
		await _die("night", 1.0, m, 12, 4)
		# twice in a row, with no breath between
		life.take_damage(99999.0, m)
		await _secs(0.3)
		input.hud.death_clear()
		life.revive(1.0)
		await process_frame
		await _die("twice", 1.0, m, 0, 1)
		var ride := Mount.new()
		ride.info = MountCatalog.MOUNTS[0]
		ride.player = player
		current_scene.add_child(ride)
		ride.global_position = player.global_position
		await _secs(0.3)
		ride.ride()
		await _secs(1.0)
		await _die("mounted", 1.0, m, 0, 1)
		ok(player.mount == null, "off the mount")
		ok(DeathCard.by(m) == "Slain by a Shardling", "a creature has its article")
		for e: Array in [[&"rootwarden", "Slain by the Rootwarden"], [&"filch", "Slain by Filch"]]:
			if MobCatalog.MOBS.has(e[0]):
				var b := Mob.create(e[0], 1)
				b.position = Vector3(0, -400, 0)
				current_scene.add_child(b)
				ok(DeathCard.by(b) == e[1], "'%s'" % DeathCard.by(b))
				b.queue_free()
	print("DEATH CARD %s" % ("PASSED" if fails == 0 else "FAILED %d" % fails))
	OS.kill(OS.get_process_id())
