extends SceneTree
## Close looks at the ground beyond the Wall (slopes where grass turns to
## dirt and rock), saved to user://shots/ground_*.png. Needs a renderer.
## Run: godot --audio-driver Dummy --path . --script res://tests/ground_shots.gd [-- --only=a,b]

const VIEWS := {
	# name: [target xz or landmark name, camera offset from target (y is above the ground)]
	"ribs": [Vector2(1450, -250), Vector3(-55, 14, 55)],
	"p600": [Vector2(600, 300), Vector3(40, 10, 50)],
	"p600_low": [Vector2(600, 300), Vector3(-20, 3, 30)],
	"glimmer": [Vector2(-480, -150), Vector3(30, 8, 45)],
	# Landmark crystals and the Mirefen's hanging moss.
	"geode": ["The Geode Crown", Vector3(55, 18, 55)],
	"geode_close": ["The Geode Crown", Vector3(14, 4, 18)],
	"falls_a": ["The Frozen Falls", Vector3(0, 12, -75)],
	"falls_b": ["The Frozen Falls", Vector3(0, 12, 75)],
	"mire": [Vector2(600, -1240), Vector3(25, 4, 30)],
}


func _initialize() -> void:
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
	root.size = Vector2i(1600, 900)
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	DirAccess.make_dir_recursive_absolute("user://shots")
	scene.player.get_node("PlayerController").set_physics_process(false)
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = 60.0
	scene.add_child(cam)
	cam.current = true
	ArtStyle.add_post(cam)
	for v in VIEWS:
		if only.size() > 0 and not v in only:
			continue
		var t: Vector2 = BeyondLandmarks.placed_xz(VIEWS[v][0]) if VIEWS[v][0] is String else VIEWS[v][0]
		var o: Vector3 = VIEWS[v][1]
		var target := Vector3(t.x, scene.gen.height_at(t.x, t.y), t.y)
		var eye := target + Vector3(o.x, 0, o.z)
		eye.y = scene.gen.height_at(eye.x, eye.z) + o.y
		cam.global_position = eye
		cam.look_at(target)
		scene.player.global_position = eye
		scene.terrain.viewer = cam
		scene.terrain.refresh_now(cam.global_position)
		for i in 30:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://shots/ground_%s.png" % v)
		print("saved ground_", v)
	quit()
