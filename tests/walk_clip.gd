extends SceneTree
## Records a few seconds of walking and sprinting as PNG frames in
## user://clips/<view>/ for side-by-side comparisons (needs a renderer):
##   godot --audio-driver Dummy --path . --fixed-fps 60 --resolution 480x640 --script res://tests/walk_clip.gd
##   optional: -- --view=side|chase  --class=life  --seconds=4

const ADV := "res://scenes/characters/adventurer.tscn"


func _initialize() -> void:
	await process_frame
	var view := "side"
	var cls := "life"
	var seconds := 4.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--view="):
			view = a.substr(7)
		elif a.begins_with("--class="):
			cls = a.substr(8)
		elif a.begins_with("--seconds="):
			seconds = float(a.substr(10))
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 1200)
	shape.shape = box
	shape.position.y = -0.5
	floor_body.add_child(shape)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 1200)
	ground.mesh = pm
	ground.material_override = load("res://art/materials/ground_grass.tres")
	floor_body.add_child(ground)
	for i in range(-500, 61, 1):
		var line := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(400, 0.004, 0.03)
		line.mesh = bm
		line.position = Vector3(0, 0.002, i)
		line.material_override = load("res://art/materials/dirt_path.tres")
		floor_body.add_child(line)
	world.add_child(floor_body)
	var cam := Camera3D.new()
	cam.fov = 45 if view == "side" else 70
	world.add_child(cam)
	ArtStyle.add_post(cam)

	var a: Adventurer = load(ADV).instantiate()
	a.display_name = ""
	a.class_id = cls
	a.sex = "male"
	world.add_child(a)
	a.get_node("NameLabel").visible = false
	var brain := a.get_node_or_null("NpcCombatBrain")
	if brain:
		brain.set_physics_process(false)
		brain.set_process(false)
	for i in 10:
		await process_frame
	DirAccess.make_dir_recursive_absolute("user://clips/" + view)
	var total := int(seconds * 60.0)
	for i in total:
		var t := float(i) / float(total)
		a.move_intent = Vector3.ZERO if t < 0.08 else Vector3(0, 0, -1)
		a.wants_sprint = t > 0.55
		await process_frame
		var at := a.global_position
		if view == "side":
			cam.global_position = at + Vector3(-3.4, 1.1, -0.3)
			cam.look_at(at + Vector3(0, 0.95, -0.3))
		else:
			cam.global_position = at + Vector3(0.0, 2.3, 4.4)
			cam.look_at(at + Vector3(0, 1.4, -2.0))
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://clips/%s/f_%04d.png" % [view, i])
	quit()
