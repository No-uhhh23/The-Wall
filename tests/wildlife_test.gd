extends SceneTree
## Voices, mount sounds and small wildlife (scripts/polish/).
##   SHOT_OUT=<dir> with a window also takes pictures.

const Voices := preload("res://scripts/polish/voices.gd")
const Wild := preload("res://scripts/polish/wildlife.gd")
var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("  ok    " if ok else "FAIL  ", what)
	if not ok:
		_bad += 1


func wait(s: float) -> void:
	await create_timer(s).timeout


func shot(name: String) -> void:
	if OS.get_environment("SHOT_OUT") == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [OS.get_environment("SHOT_OUT"), name], 0.88)


func _run() -> void:
	for id in MobCatalog.ids():
		if not Voices.recorded(Voices.kind_of(MobCatalog.get_def(id), id), "call"):
			check(false, "%s has a voice" % id)
	for k: String in Voices.KINDS:
		var w := Voices.make(k, "call", 5)
		var d := w.data.size() / 2
		var sum := 0.0
		var flips := 0
		var last := 0
		for i in d:
			var v := w.data.decode_s16(i * 2)
			sum += v
			flips += int(v >= 0 and last < 0)
			last = v
		# A broken filter squeals at the top of the range or sits off centre.
		check(absf(sum / d) < 900.0 and flips * 22050.0 / d < 7000.0, "voice %s is sane (%d Hz)" % [k, flips * 22050.0 / d])

	SaveGame.new_game("warrior", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	PlayerData.gold = 100000
	for m in MountCatalog.MOUNTS:
		if m.id == "pony":
			MountCatalog.buy(m.id)
	WorldTime.set_time(2, 12.0)
	BeyondTravel.pending_spawn = &"verdant_gate"
	change_scene_to_file(BeyondTravel.BEYOND_SCENE)
	for i in 600:
		await wait(0.1)
		if current_scene and current_scene.get("ready_to_play") and current_scene.get_node_or_null("Wildlife"):
			break
	var scene := current_scene
	var wild: Node3D = scene.get_node("Wildlife")
	var p: Adventurer = scene.player
	Combat.health_of(p).max_health = 1.0e8
	Combat.health_of(p).health = 1.0e8
	scene.get_node("Atmosphere/Weather").set_process(false)
	var at := Vector3(-125, 0, 389)
	at.y = scene.gen.height_at(at.x, at.z) + 1.0
	p.global_position = at
	for i in 120:
		await wait(0.25)
		if wild._flocks.any(func(f: Dictionary) -> bool: return f.state == "down") and (wild._flies[6].home as Vector3).y > -900.0:
			break
	var down: Array = wild._flocks.filter(func(f: Dictionary) -> bool: return f.state == "down")
	check(not down.is_empty(), "a flock settles")
	check((wild._flies[0].home as Vector3).distance_to(p.global_position) < 40.0, "butterflies are about")
	if not down.is_empty():
		var c: Vector3 = down[0].centre
		var cam := Camera3D.new()
		scene.add_child(cam)
		cam.global_position = c + Vector3(0, 1.1, 4.2)
		cam.look_at(c + Vector3(0, 0.3, 0))
		cam.make_current()
		p.global_position = c + Vector3(0, 1.0, 30.0)
		await wait(0.5)
		await shot("flock_down")
		var n: int = wild.bursts
		p.global_position = c + Vector3(0, 1.0, 7.0)
		p.visible = false
		await wait(0.9)
		await shot("flock_up")
		check(wild.bursts > n, "they fly up when you come near")
		await wait(0.8)
		cam.look_at(c + Vector3(0, 5, -12))
		await shot("flock_away")
		check((down[0].birds[0].p as Vector3).y > c.y + 2.0, "and gain height")
		var fly := (wild._fly as MultiMesh).get_instance_transform(0).origin
		cam.global_position = fly + Vector3(0, 0.5, 1.3)
		cam.look_at(fly)
		await process_frame
		await shot("butterflies")
		cam.global_position = p.global_position + Vector3(0, 2, 0)
		cam.look_at(wild._soar_c + Vector3(0, 55, 0))
		await wait(4.5)
		await shot("soar")
		cam.queue_free()
		p.visible = true

	# A monster sees you, strikes, is hurt and dies: four different sounds.
	var v: Node = scene.get_node("MobVoices")
	var m := Mob.create(&"thornback_boar", 1)
	m.position = p.global_position + Vector3(0, 1, 5)
	scene.add_child(m)
	await wait(1.2)
	m.take_damage(5.0, p, {})
	for i in 60:
		await wait(0.25)
		if int(v.said.get("strike", 0)) > 0:
			break
	print("  boar is ", Mob.STATE_NAMES[m.state], " at ", m.global_position.distance_to(p.global_position), " m, said ", v.said)
	check(int(v.said.get("hurt", 0)) > 0, "a hurt monster cries out")
	check(int(v.said.get("strike", 0)) > 0, "it grunts when it strikes")
	m.take_damage(1.0e6, p, {})
	await wait(0.4)
	check(int(v.said.get("death", 0)) > 0, "and it has a last cry")

	var ms: Node = scene.get_node("MountSounds")
	await wait(1.8)
	check(is_instance_valid(ms._mount), "the pony is there")
	if is_instance_valid(ms._mount):
		var mount: Mount = ms._mount
		mount.call_to(p.global_position + Vector3(2, 0, 0))
		p.get_node("PlayerController").process_mode = Node.PROCESS_MODE_DISABLED
		mount.ride(p)
		await wait(0.5)
		for i in 60:
			p.move_intent = -p.global_basis.z
			await physics_frame
		print("  rig speed ", mount.rig._speed, " phase ", mount.rig._phase, " ridden ", mount.is_ridden(), " v ", p.velocity)
		check(ms.beats > 3, "hoofbeats follow the legs (%d)" % ms.beats)
		mount.dismount()
	# Leaving must not trip over the sound workers.
	BeyondTravel.return_to_outpost(self)
	for i in 400:
		await wait(0.1)
		if current_scene and current_scene.scene_file_path.contains("main") and current_scene.get_node_or_null("Wildlife"):
			break
	await wait(10.0)
	var town: Node3D = current_scene.get_node("Wildlife")
	check(town._flocks.any(func(f: Dictionary) -> bool: return f.state != "none"), "doves in town")
	for f: Dictionary in town._flocks:
		if f.state == "down" and OS.get_environment("SHOT_OUT") != "":
			var cam := Camera3D.new()
			current_scene.add_child(cam)
			cam.global_position = (f.centre as Vector3) + Vector3(0, 1.1, 4.0)
			cam.look_at((f.centre as Vector3) + Vector3(0, 0.3, 0))
			cam.make_current()
			await wait(0.3)
			await shot("doves")
			break
	print("wildlife_test: ", "PASS" if _bad == 0 else "FAILED (%d)" % _bad)
	quit(1 if _bad else 0)
