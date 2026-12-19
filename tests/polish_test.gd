extends SceneTree
## The polish pack (scripts/polish/): footsteps, weather, low health, the
## Creatures page and photo mode, on the real land beyond.
## With a renderer it also saves pictures to OUT.

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  ok   " if ok else "  FAIL ", what)
	if not ok:
		fails += 1


func wait(s: float) -> void:
	await create_timer(s).timeout


func shot(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.has_environment("OUT"):
		return
	var t := Time.get_ticks_usec()
	for i in 60:
		await process_frame
	print("SHOT %s  %.1f ms a frame" % [name, (Time.get_ticks_usec() - t) / 60000.0])
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), name], 0.9)


func spot(gen: BeyondWorldGen, biome: int) -> Vector3:
	for r in range(1, 60):
		for k in 24:
			var a := TAU * k / 24.0
			var x := cos(a) * r * 60.0
			var z := sin(a) * r * 60.0
			var ok := true
			for d: Vector2 in [Vector2.ZERO, Vector2(90, 0), Vector2(-90, 0), Vector2(0, 90), Vector2(0, -90)]:
				ok = ok and gen.biome_at(x + d.x, z + d.y) == biome
			var h := gen.height_at(x, z)
			if ok and h > 8.0 and h < 170.0 and absf(gen.height_at(x + 8, z) - h) < 2.0 and absf(gen.height_at(x, z + 8) - h) < 2.0:
				return Vector3(x, h + 0.5, z)
	return Vector3.INF


func _run() -> void:
	await process_frame
	SaveGame.new_game("warrior", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	WorldTime.set_time(1, 10.0)
	BeyondTravel.enter(self, BeyondTravel.spawn_names()[0])
	var world: Node = null
	for i in 600:
		await wait(0.1)
		if current_scene and current_scene.scene_file_path.contains("beyond") and current_scene.get("ready_to_play") == true \
				and current_scene.get_node_or_null("PhotoMode"):
			world = current_scene
			break
	check(world != null, "beyond the Wall with the polish pack in place")
	if world == null:
		quit(1)
		return
	var p: Adventurer = world.player
	var gen: BeyondWorldGen = world.gen
	Combat.health_of(p).max_health = 1.0e7   # whatever lives here may hit the bot
	Combat.health_of(p).health = 1.0e7
	var weather := world.get_node_or_null("Atmosphere/Weather")
	check(weather != null, "weather is there")
	await wait(2.0)

	print("footsteps")
	var f := world.get_node("Footsteps")
	var before: int = f.steps
	Input.action_press("move_forward")
	await wait(3.0)
	Input.action_release("move_forward")
	check(f.steps - before >= 4 and f.steps - before < 20, "%d steps in 3 s on %s" % [f.steps - before, f.last_surface])

	print("weather")
	var want := {2: "blizzard", 3: "sandstorm", 5: "ashfall", 6: "glassfall", 0: "rain"}
	for b: int in want:
		var at := spot(gen, b)
		if at == Vector3.INF:
			check(false, "a flat spot in biome %d" % b)
			continue
		weather.bring("")
		weather.amount = 0.01
		p.global_position = at
		p.velocity = Vector3.ZERO
		await wait(5.0)
		for m in get_nodes_in_group("mobs"):   # nothing in the picture but the weather
			m.process_mode = Node.PROCESS_MODE_DISABLED
		await shot("%s_before" % want[b])
		weather.bring(want[b], 60.0)
		weather.amount = 0.9
		await wait(6.0)
		check(weather.kind == want[b] and weather.amount > 0.95, "%s arrives" % want[b])
		check(Mob.sight_scale < 1.0, "monsters see %d%% as far" % roundi(Mob.sight_scale * 100))
		await shot(want[b])
		if b == 3:
			for m in get_nodes_in_group("bosses"):
				m.process_mode = Node.PROCESS_MODE_INHERIT
			await wait(2.5)
			await shot("boss_bar")
		p.global_position.y = maxf(p.global_position.y, gen.height_at(at.x, at.z))
		var s: String = f.surface_under(p)
		print("       ground here: ", s)
	weather.bring("")
	weather.amount = 0.02
	await wait(1.0)
	check(weather.kind == "" and is_equal_approx(Mob.sight_scale, 1.0), "it clears up again")

	print("low health")
	var lh := world.get_node("LowHealth")
	var h := Combat.health_of(p)
	var full: float = h.health
	h.health = h.max_health * 0.12
	await wait(1.2)
	check(lh.power > 0.5, "the edges darken at 12%% health (%.2f)" % lh.power)
	await shot("low_health")
	h.health = full
	await wait(1.6)
	check(lh.power < 0.02, "and clear when healed")

	print("creatures")
	var logbook: GDScript = load("res://scripts/polish/beast_log.gd")
	for id: StringName in MobCatalog.ids().slice(0, 14):
		logbook.note(String(id), "seen")
	var sp := String(MobCatalog.ids()[2])
	for i in 3:
		logbook.note(sp, "killed")
	CombatDepth.bestiary()[sp] = {"fire": "weak", "frost": "resist"}
	check(logbook.killed(sp) == 3 and logbook.met(sp), "kills are written down")
	var menu: Node = world.find_child("GameMenu", true, false)
	check(menu != null, "menu is there")
	if menu:
		menu.open("creatures")
		await wait(0.8)
		var tab: Node = menu._tabs.creatures
		tab._selected = sp
		tab._show_detail()
		await wait(0.5)
		check(tab._detail.get_child_count() > 6, "the page tells about %s" % sp)
		await shot("creatures")
		menu.close()
		await wait(0.5)

	print("photo mode")
	var pm := world.get_node("PhotoMode")
	pm.open()
	await process_frame
	check(paused and pm.active and root.get_camera_3d() == pm.cam, "the world stops and the camera is loose")
	pm.cam.global_position += Vector3(2, 1, 0)
	pm._set_blur(0.1)
	await shot("photo")
	if DisplayServer.get_name() != "headless":
		await pm.take()
		check(FileAccess.file_exists(pm.last_file), "picture saved")
	pm.close()
	await process_frame
	check(not paused and root.get_camera_3d() != pm.cam, "and back to play")
	print("polish_test: ", "PASS" if fails == 0 else "FAILED (%d)" % fails)
	quit(1 if fails else 0)
