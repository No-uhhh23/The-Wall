extends SceneTree
## The mouth of the fissure in the real outpost, where the outside meets the cave.
## LOAD_PACE=0 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy \
##   --resolution 1280x720 --path . --script res://tests/mouth_shots.gd -- --out=<dir> [--views=a,b] [--hours=12,20]
## A cache made by a headless run has empty MultiMeshes; delete user://cache first.
## Only the pictures are drawn, not the frames between them.

## Eye and aim: x, metres above the ground there, z. The Wall's face is at z -300.
const VIEWS := {
	"noah": [Vector3(9.0, 3.2, -297.5), Vector3(-10, 1.4, -299.5)],     # as in Noah's picture, looking west along the Wall
	"front": [Vector3(0, 2.2, -272), Vector3(0, 5.0, -305)],
	"line": [Vector3(3, 2.4, -290), Vector3(-3, 0.4, -301)],
	"foot": [Vector3(-3, 2.0, -293), Vector3(-13, 1.6, -303)],
	"foot2": [Vector3(4, 2.0, -293), Vector3(14, 1.6, -303)],
	"up": [Vector3(0, 3.0, -285), Vector3(0, 20.0, -303)],
	"in": [Vector3(0, 2.0, -299), Vector3(0, 3.0, -325)],
	"out": [Vector3(1, 2.2, -326), Vector3(0, 3.0, -298)],
	"side": [Vector3(-3, 2.0, -309), Vector3(9, 1.5, -314)],
	"rib": [Vector3(-9.5, 1.8, -288.5), Vector3(-14, 2.2, -293)],
	"back": [Vector3(0, 1.8, -304), Vector3(0, 0.6, -290)],
	"beside": [Vector3(-13, 2.0, -286), Vector3(-15, 7.0, -300)],
	"60m": [Vector3(-6, 9.0, -240), Vector3(0, 13.0, -300)],
	"10m": [Vector3(1, 1.8, -289), Vector3(-2, 5.0, -302)],
	"far": [Vector3(-14, 5.0, -245), Vector3(0, 14.0, -300)],
	"above": [Vector3(0, 30, -285), Vector3(0, 0, -304)],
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
	WorldTime.frozen = true
	for h: float in hours:
		WorldTime.set_time(3, h)
		for v: String in views:
			var eye: Vector3 = VIEWS[v][0]
			var at: Vector3 = VIEWS[v][1]
			eye.y += _ground(world, eye)
			at.y += _ground(world, at)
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


func _ground(world: Node3D, p: Vector3) -> float:
	return Rise.at(p.z) if p.z > -299.0 else (world.find_child("Cavern", true, false) as WallCavern).floor_y(p.x, p.z) + Rise.at(p.z)
