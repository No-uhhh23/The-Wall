extends SceneTree
## Picture of a sealed gate beyond the Wall: user://shots/gate_sealed.png
##   godot --audio-driver Dummy --path . --script res://tests/gate_seal_shots.gd -- --no-mobs

func _initialize() -> void:
	root.size = Vector2i(1600, 900)
	SaveGame.extra = {}
	var scene: Node = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	await scene.world_ready
	DirAccess.make_dir_recursive_absolute("user://shots")
	var ctl = scene.player.get_node("PlayerController")
	ctl.set_physics_process(false)
	var m := scene.get_node("Spawns/stonehorn_rise") as Node3D
	await scene._place_player(&"stonehorn_rise")
	scene.player.global_position = m.global_position - m.global_transform.basis.z * 30.0 + Vector3(0, 1.0, 0)
	ctl._yaw = m.rotation.y + PI
	ctl._pitch = 0.08
	for i in 90:
		await process_frame
	var img := root.get_texture().get_image()
	img.save_png("user://shots/gate_sealed.png")
	print("saved ", ProjectSettings.globalize_path("user://shots/gate_sealed.png"))
	quit()
