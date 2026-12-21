extends SceneTree
## Slates of the fallen (scripts/chronicle/fallen_notes.gd): counts the cairns
## in the land beyond, reads one, and takes pictures of three. Needs a renderer:
##   xvfb-run godot --rendering-driver opengl3 --audio-driver Dummy --path . --script res://tests/fallen_notes_shots.gd -- --out=/tmp/shots --no-mobs

var out := "user://shots"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	await process_frame
	if scene.get_node_or_null("ChronicleWatch") == null:
		Chronicle.attach(scene, scene.player, true)   # Essentials doesn't plug into --script runs
	var notes: Node = null
	for i in 900:
		notes = scene.get_node_or_null("FallenNotes")
		if notes and notes.get_child_count() > 1 and notes.get("_notes").size() == notes.get_child_count() - 1:
			break
		if i % 25 == 0:
			print("waiting: rtp=%s notes=%s hud=%s watch=%s err" % [scene.get("ready_to_play"), notes != null, scene.get_node_or_null("EssentialsHud") != null, scene.get_node_or_null("ChronicleWatch") != null])
		await create_timer(0.2).timeout
	if notes == null:
		print("FAIL: no FallenNotes in the land beyond")
		quit(1)
		return
	var cairns: Array = notes.find_children("*Cairn*", "Node3D", false, false)
	var purses := 0
	var kinds := {}
	for n in notes.get("_notes"):
		purses += 1 if n.purse else 0
	print("cairns: %d (notes %d, purses %d)" % [cairns.size(), notes.get("_notes").size(), purses])
	scene.player.get_node("PlayerController").set_physics_process(false)
	var cam := Camera3D.new()
	cam.far = 3000.0
	cam.fov = 50.0
	scene.add_child(cam)
	cam.current = true
	scene.terrain.viewer = cam
	var n0: Dictionary = notes.get("_notes")[0]
	notes.call("_read", n0)
	var ok_read := Chronicle.stat("notes_read") >= 1.0
	print("read counted: ", ok_read)
	for i in mini(3, cairns.size()):
		var c := cairns[i * cairns.size() / 3] as Node3D
		var front := c.global_transform * Vector3(0.6, 1.3, 2.6)
		front.y = maxf(front.y, scene.gen.height_at(front.x, front.z) + 1.2)
		cam.global_position = front
		cam.look_at(c.global_position + Vector3(0, 0.4, 0))
		scene.player.global_position = c.global_transform * Vector3(-3, 0.2, 2)
		scene.terrain.refresh_now(cam.global_position)
		for k in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/cairn_%d.jpg" % [out, i], 0.88)
		print("saved cairn_", i)
	quit(0 if ok_read and cairns.size() >= 10 else 1)
