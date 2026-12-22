extends SceneTree
## Wakes from above and from behind: someone runs an S through flat water.
## xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 \
##   --resolution 1280x720 --path . --script res://tests/wake_shots.gd -- --out=<dir>
## Only the pictures are drawn, not the frames between them (about 20 s).

const SPEED := 5.5
const SHOTS := [40, 85, 125, 150, 180, 215]      # frames: standing, straight, three in the turn, and back


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	RenderingServer.render_loop_enabled = false
	var out := "user://shots"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
	DirAccess.make_dir_recursive_absolute(out)
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 28, 0)
	world.add_child(sun)
	for y: float in [0.0, -1.1]:
		var mi := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(60, 60)
		mi.mesh = pm
		mi.position.y = y
		mi.material_override = load("res://art/materials/water_lake.tres") if y == 0.0 else ArtStyle.toon(Color(0.35, 0.33, 0.27))
		world.add_child(mi)
	Adventurer.water_level = 0.0
	var who := Node3D.new()
	var body := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = 0.28
	cap.height = 1.75
	body.mesh = cap
	body.position.y = 0.87
	who.add_child(body)
	var pc := Node.new()
	pc.name = "PlayerController"
	who.add_child(pc)
	who.add_to_group("players")
	who.position = Vector3(-7, -0.7, 3)
	world.add_child(who)
	var cam := Camera3D.new()
	cam.fov = 60.0
	world.add_child(cam)
	cam.make_current()
	preload("res://scripts/water/water_world.gd").attach(world)
	var yaw := 0.0
	for f in 260:
		await physics_frame
		# straight, a hard left, then round to the right
		yaw = 0.0 if f < 105 else (minf((f - 105) * 0.06, 1.75) if f < 165 else maxf(1.75 - (f - 165) * 0.05, -1.9))
		var way := Vector3(cos(yaw), 0, -sin(yaw))
		if f > 45:
			who.position += way * SPEED / 60.0
		var i := SHOTS.find(f)
		if i < 0:
			continue
		for v: Array in [["above", who.position + Vector3(-1.5, 9.5, 3.0), who.position + Vector3(-1.5, 0, 0)],
				["behind", who.position - way * 4.2 + Vector3(0, 2.7, 0), who.position + Vector3(0, 0.7, 0)]]:
			cam.look_at_from_position(v[1], v[2])
			await process_frame
			RenderingServer.force_draw(false)
			RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg("%s/%s_%d.jpg" % [out, v[0], i], 0.9)
	print("wake pictures done")
	OS.kill(OS.get_process_id())
