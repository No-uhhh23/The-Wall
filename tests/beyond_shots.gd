extends SceneTree
## Screenshots of the land beyond, saved to user://shots/beyond_*.png.
## Run (needs a window, not --headless):
##   godot --audio-driver Dummy --path . --script res://tests/beyond_shots.gd

const VIEWS := [&"verdant_gate", &"sunscar_mesa", &"deepwood_hollow", &"ashen_verge", &"stonehorn_rise", &"mirefen_shallows", &"glasswind_steppe", &"frostpeak_ledge"]

func _initialize() -> void:
	root.size = Vector2i(1600, 900)
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	DirAccess.make_dir_recursive_absolute("user://shots")
	var p: Adventurer = scene.player
	var ctl = p.get_node("PlayerController")
	ctl.set_physics_process(false)
	for v in VIEWS:
		scene._place_player(v)
		ctl._pitch = -0.12
		for i in 45:
			await process_frame
		await _shot("beyond_" + v)
	# Aerial views from a free camera.
	var cam := Camera3D.new()
	cam.far = 8000.0
	cam.fov = 60.0
	scene.add_child(cam)
	cam.current = true
	var aerials := {
		"aerial_south": [Vector3(0, 700, 1900), Vector3(0, 0, -200)],
		"aerial_beacon": [Vector3(-500, 260, 300), Vector3(-80, 120, -120)],
		"aerial_east": [Vector3(1900, 500, 600), Vector3(400, 0, -300)],
	}
	for a in aerials:
		cam.global_position = aerials[a][0]
		cam.look_at(aerials[a][1])
		scene.terrain.viewer = cam
		scene.terrain.refresh_now(cam.global_position)
		for i in 30:
			await process_frame
		await _shot("beyond_" + a)
	quit()


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png("user://shots/%s.png" % name)
	print("saved ", name)
