extends SceneTree
## The Heart Tree in the real outpost, by day and by night.
## LOAD_PACE=0 xvfb-run -a -s "-screen 0 1600x900x24" godot --rendering-driver opengl3 --audio-driver Dummy \
##   --resolution 1600x900 --path . --script res://tests/heart_tree_shots.gd -- --out=<dir> [--views=a,b] [--hours=12,23]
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
			print("saved ", v, " ", h)
	OS.kill(OS.get_process_id())
