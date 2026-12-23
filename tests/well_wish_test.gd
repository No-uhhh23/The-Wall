extends SceneTree
## A coin in the Moonwell (scripts/polish/well_wish.gd, well_gifts.gd): once a day, one
## small gift, kept until you are home from beyond.
##   godot --headless --path . --script res://tests/well_wish_test.gd
## With a window and OUT=<dir> it also takes pictures of the throw.
## Set XDG_DATA_HOME to a scratch folder.

const Gifts := preload("res://scripts/polish/well_gifts.gd")
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print("ok    " if good else "FAIL  ", what)
	if not good:
		bad += 1


func shot(name: String, cam: Camera3D) -> void:
	if OS.get_environment("OUT") == "" or DisplayServer.get_name() == "headless":
		return
	cam.make_current()
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("OUT"), name], 0.9)


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	SaveGame.new_game("warrior", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	WorldTime.set_time(2, 10.0)
	WorldTime.frozen = true
	var rng := RandomNumberGenerator.new()
	var got := {}
	for i in 200:
		rng.seed = i
		Gifts.data().day = 0
		Gifts.data().gift = ""
		var words := Gifts.wish(rng)
		ok(words != "" and words.length() < 90, words) if not got.has(Gifts.data().gift) else null
		got[Gifts.data().gift] = true
	ok(got.size() == Gifts.GIFTS.size() + 1, "every gift comes up, and now and then the coin comes back")
	SaveGame.extra.erase(Gifts.KEY)
	PlayerData.gold = 50

	change_scene_to_file("res://scenes/main.tscn")
	for i in 1500:
		await create_timer(0.1).timeout
		if current_scene and current_scene.get("is_built") != false and current_scene.get_node_or_null("WellWish"):
			break
	var main := current_scene
	var p: Adventurer = main.get_node("Player")
	var hosts: Node = main.get_node("OutpostHosts")
	var ww: Node = main.get_node("WellWish")
	await create_timer(1.0).timeout
	ok(ww._rim().y < -900.0, "nothing to throw at anywhere else")
	var well: Vector3 = main.outpost.town.to_global(MoonwellWake.WELL)
	p.global_position = well + Vector3(-1.2, 1.2, 4.95)
	p.rotation.y = 0.6
	await create_timer(1.5).timeout
	hosts._update_prompt()
	ok(hosts._prompt.text.contains("Toss a coin in"), "at the rim: %s" % hosts._prompt.text)
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 50
	cam.global_position = p.global_position + Vector3(2.9, 1.9, 1.6)
	cam.look_at(p.global_position + Vector3(0.5, 1.1, -2.0))
	var seen := [0]
	var water: Node = load("res://scripts/water/water_world.gd").current
	water.event.connect(func(kind: StringName, _b: Node3D, _at: Vector3, _s: float) -> void: seen[0] += int(kind == &"impact"))
	var purse := PlayerData.gold
	ww.toss()
	for i in 5:
		await create_timer(0.33).timeout
		shot("toss_%d" % i, cam)
	await create_timer(2.0).timeout
	ok(seen[0] == 1, "the coin lands in the water, with a splash")
	ok(Gifts.data().day == WorldTime.day() and hosts._toast.text != "" and PlayerData.gold != purse, "told: %s" % hosts._toast.text)
	ok(not ww._ready_to_wish(), "one coin a day")
	Gifts.data().gift = "hardy"
	PlayerData.notifier.changed.emit("skills")
	var after := SkillRuntime.total("max_health")
	Gifts.data().gift = ""
	PlayerData.notifier.changed.emit("skills")
	ok(is_equal_approx(after - SkillRuntime.total("max_health"), 12.0), "the gift counts in your health")
	Gifts.data().gift = "hardy"
	SkillRuntime.on_arrive(false)
	ok(not Gifts.mods().is_empty(), "loading the outpost again does not lose it")
	SkillRuntime.on_arrive(true)
	ok(not Gifts.mods().is_empty(), "it goes with you beyond the Wall")
	SkillRuntime.on_arrive(false)
	ok(Gifts.mods().is_empty(), "and is gone once you are home")
	WorldTime.set_time(WorldTime.day() + 1, 9.0)
	ok(ww._ready_to_wish(), "another day, another coin")
	PlayerData.gold = 0
	ok(not ww._ready_to_wish(), "not with an empty purse")
	print("FAILED %d" % bad if bad else "all good")
	OS.kill(OS.get_process_id())
