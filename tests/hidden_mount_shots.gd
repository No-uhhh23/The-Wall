extends SceneTree
## Pictures of the hidden mounts, one animal a picture, without the game round them.
##   OUT=<folder> godot --audio-driver Dummy --path . --resolution 1500x1000 --script res://tests/hidden_mount_shots.gd -- id[,id] pose[,pose] [view[,view]]
## Poses: stand, walk, run, open, lie, sleep, fly0..fly7 (eighths of a wing beat), glide, dive.
## Views: foot, side, three, front, back, head, top. Needs a renderer.

var world: Node3D
var cam: Camera3D

const VIEWS := {"side": Vector3(1, 0.12, 0.0), "three": Vector3(0.75, 0.28, -0.8), "front": Vector3(0.12, 0.15, -1),
	"back": Vector3(0.65, 0.45, 0.9), "top": Vector3(0.05, 1.0, 0.25), "foot": Vector3(0.75, 0.62, -0.8), "head": Vector3(0.8, 0.15, -0.6), "back2": Vector3(-0.3, 0.6, 1.0)}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	world = Node3D.new()
	root.add_child(world)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.40, 0.46, 0.55)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.75)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, 2.2 if OS.get_environment("LIT") != "" else -0.75, 0)
	sun.light_color = Color(1, 0.93, 0.82)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	(ground.mesh as PlaneMesh).size = Vector2(300, 300)
	ground.material_override = ArtStyle.toon(Color(0.30, 0.32, 0.25))
	world.add_child(ground)
	cam = Camera3D.new()
	cam.fov = 30.0
	world.add_child(cam)
	cam.make_current()
	var args := OS.get_cmdline_user_args()
	var views := args[2].split(",") if args.size() > 2 else PackedStringArray(["three"])
	for id in args[0].split(","):
		for pose in args[1].split(","):
			await _shoot(StringName(id), pose, views)
	OS.kill(OS.get_process_id())


func _shoot(id: StringName, pose: String, views: PackedStringArray) -> void:
	var def: Dictionary = preload("res://scripts/mounts/mount_bodies.gd").get_def(id)
	var r := MobRig.new()
	world.add_child(r)
	r.setup(def)
	r.set_process(false)
	var p: MobPoses = r.motion.poses
	var up := 0.0
	cam.position = Vector3(0, 2, 6)      # close by, or it would skip frames (MobRig._pace)
	match pose:
		"walk": r.move_speed = def.walk
		"run": r.move_speed = def.run
		"open": p.wide = 1.0
		"lie", "sleep":
			p.lie_goal = 1.0
			p.lie_speed = 9.0
			p.asleep = pose == "sleep"
	if pose.begins_with("fly") or pose in ["glide", "dive"]:
		p.fly = 1.0
		r.move_speed = 12.0 if pose.begins_with("fly") else 30.0
		p.rise = 1.5 if pose.begins_with("fly") else (-1.0 if pose == "glide" else -14.0)
		up = def.size * 1.4
	for i in 90:
		r._process(0.03)
	if pose.begins_with("fly"):
		var want := TAU * int(pose.substr(3)) / 8.0
		p._beat = want - 0.02
		r._process(0.001)
	r.position.y = up
	r.sculpt.follow(true)
	var s: float = def.size
	for v in views:
		var close := v == "head"
		var body: Vector3 = def.shape.body
		var c := Vector3(0, up + s * (float(def.shape.leg_len) + body.y), -s * 0.15)
		if close:
			c = (r.pivots["head"] as Node3D).global_position + Vector3(0, 0, -0.1 * s)
		if v == "foot":
			var l: Array = r.sculpt.info.legs[1]
			c = (r.pivots[l[2]] as Node3D).global_position * Vector3(1, 0, 1) + Vector3(0, 0.05 * s, -0.14 * s)
		var far := 1.25 * s if v == "foot" else s * (1.1 if close else (9.5 if p._wings and (p.fly > 0.5 or p.wide > 0.5) else 6.4))
		cam.position = c + (VIEWS[v] as Vector3).normalized() * far
		cam.look_at(c)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s_%s_%s.jpg" % [OS.get_environment("OUT"), id, pose, v], 0.9)
	r.queue_free()
	await process_frame
