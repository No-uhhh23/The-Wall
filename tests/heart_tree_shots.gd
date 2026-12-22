extends SceneTree
## The Heart Tree in the real outpost, by day and by night.
## LOAD_PACE=0 xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --audio-driver Dummy \
##   --resolution 1600x900 --path . --script res://tests/heart_tree_shots.gd -- --out=<dir> [--views=a,b] [--hours=12,23]
## --alone: only the tree, small enough for the real (Vulkan) renderer on a processor:
##   VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json ... --rendering-driver vulkan ... -- --alone
## A town cache made by a headless run has empty MultiMeshes; delete user://cache first.
## Only the pictures are drawn, not the frames between them (about a minute in all).

const VIEWS := {
	"noah": [Vector3(6.5, 2.6, -72), Vector3(-10, 11.0, -98)],     # beside the well, as in Noah's picture
	"street": [Vector3(0, 2.0, -48), Vector3(-7, 11, -98)],
	"heart": [Vector3(-4.5, 1.9, -86.5), Vector3(-11, 4.6, -96)],
	"under": [Vector3(-4, 1.8, -89), Vector3(-15, 16, -101)],
	"shrine": [Vector3(20, 2.2, -84), Vector3(-8, 10, -97)],
	"back": [Vector3(-34, 3.0, -112), Vector3(-10, 10, -96)],
	"town": [Vector3(55, 26, -10), Vector3(-10, 10, -98)],
	"cliff": [Vector3(-20, 6, 34), Vector3(-8, 14, -98)],
	"roots": [Vector3(-3, 3.2, -88.5), Vector3(-10, 0.4, -96)],
	"above": [Vector3(-12, 75, -60), Vector3(-10, 0, -97)],
}


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	var hours: Array = [13.0, 23.0]
	var views: Array = VIEWS.keys()
	var out := "user://shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--hours="):
			hours = Array(a.substr(8).split(",")).map(func(x: String) -> float: return float(x))
		if a.begins_with("--views="):
			views = Array(a.substr(8).split(","))
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	if "--alone" in OS.get_cmdline_user_args():
		await _alone(out, hours, views)
		OS.kill(OS.get_process_id())
		return
	SaveGame.intro_done = true
	var world: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	for i in 40:
		await process_frame
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	for l in root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	if world.get_node_or_null("DayNight") == null:
		DayNight.attach(world)
	var pl := world.get_node_or_null("Player")
	if pl:
		pl.process_mode = Node.PROCESS_MODE_DISABLED
		pl.visible = false
	for w in world.find_children("*", "Node3D", true, false):
		if w is TheWall:
			(w as TheWall).finish_now()
	var cam := Camera3D.new()
	cam.fov = 65.0
	cam.far = 30000.0
	world.add_child(cam)
	cam.make_current()
	ArtStyle.add_post(cam)
	var town := world.find_child("Town", true, false) as TownBuilder
	print("town ", town.cache_status)
	WorldTime.frozen = true
	for h: float in hours:
		WorldTime.set_time(3, h)
		for v: String in views:
			var eye: Vector3 = VIEWS[v][0]
			var at: Vector3 = VIEWS[v][1]
			eye.y += town.ground.height(eye.x, eye.z)
			at.y += town.ground.height(-12, -98)
			cam.global_position = eye
			cam.look_at(at)
			await create_timer(1.2).timeout
			for i in 3:
				await process_frame
			RenderingServer.force_draw(false)
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/%s_%02d.jpg" % [out, v, int(h)], 0.9)
			print("saved ", v, " ", h, "  draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
				"  triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	OS.kill(OS.get_process_id())


func _alone(out: String, hours: Array, views: Array) -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 28, 0)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 120.0
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(300, 300)
	ground.mesh = pm
	ground.material_override = ArtStyle.toon(Color(0.33, 0.32, 0.30))
	world.add_child(ground)
	var tm := TownMesh.new()
	var plants := []
	var at := Vector3(-12, 0, -98)
	var tree: Node3D = load("res://scripts/outpost/town/heart_roots.gd").build(world, at)
	await load("res://scripts/outpost/town/heart_crown.gd").build(tree, tm, plants)
	tm.commit(world, "Lanterns")
	var field: Node3D = await TownProps.grow(world, plants)
	print("sprays ", plants.size())
	var cam := Camera3D.new()
	cam.fov = 65.0
	world.add_child(cam)
	cam.make_current()
	ArtStyle.add_post(cam)
	for h: float in hours:
		var night := h > 20.0 or h < 5.0
		sun.light_energy = 0.12 if night else 1.3
		sun.light_color = Color(0.55, 0.65, 1.0) if night else Color(1.0, 0.95, 0.86)
		env.environment.background_energy_multiplier = 0.06 if night else 1.0
		env.environment.ambient_light_energy *= 0.15 if night else 1.0
		for v: String in views:
			cam.global_position = VIEWS[v][0]
			cam.look_at(VIEWS[v][1])
			for i in 4:
				await process_frame
			field.call("follow", cam.global_position)
			for i in 2:
				RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/alone_%s_%02d.jpg" % [out, v, int(h)], 0.9)
			print("saved ", v, " ", h)
