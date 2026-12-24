extends SceneTree
## Pictures of a mount from several sides and through its stride.
##   -- --out=<dir> --id=courser [--speed=8] [--views=side,front,back,three,head,top]
##   --rider=1 seats a rider (--wear=garb:metal:male or a set: outrider:metal:female), --fly=1 flies, --far=1.4 stands further back

const Motions := preload("res://tests/cloth_motions.gd")


func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var o := {"out": "user://", "id": "courser", "views": "side,three,front,back,head", "speeds": "0", "rider": "0", "wear": "garb:metal:male", "fly": "0", "far": "1"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	root.size = Vector2i(960, 720)
	var w := Node3D.new()
	root.add_child(w)
	var env := WorldEnvironment.new()
	env.environment = load("res://art/art_style.gd").environment("outpost_day")
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 40, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var floor_ := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	floor_.mesh = pm
	floor_.material_override = load("res://art/art_style.gd").toon(Color(0.42, 0.5, 0.33))
	w.add_child(floor_)
	var cam := Camera3D.new()
	cam.fov = 32
	w.add_child(cam)
	cam.current = true
	var VIEWS := {"side": [Vector3(6.2, 1.5, -0.1), Vector3(0, 1.2, -0.1)], "three": [Vector3(3.7, 2.1, -4.6), Vector3(0, 1.15, -0.2)],
		"front": [Vector3(0.7, 1.7, -6.2), Vector3(0, 1.2, 0)], "back": [Vector3(-3.4, 2.3, 4.8), Vector3(0, 1.1, 0)],
		"head": [Vector3(1.75, 2.05, -2.3), Vector3(0, 1.98, -1.02)], "top": [Vector3(0.6, 6.5, 0.9), Vector3(0, 1, 0)],
		"behind": [Vector3(0.9, 3.0, 4.2), Vector3(0, 1.2, 0.2)], "flank": [Vector3(4.2, 2.6, 2.6), Vector3(0, 1.2, 0.2)],
		"girth": [Vector3(3.2, 0.5, 1.2), Vector3(0, 0.95, 0.0)],
		"legs": [Vector3(2.6, 0.7, -1.5), Vector3(0, 0.55, 0)]}
	for id: String in String(o.id).split(","):
		var rig: Node3D = load("res://scripts/mounts/mount_rig.gd").new()
		w.add_child(rig)
		rig.setup(load("res://scripts/mounts/mount_catalog.gd").get_mount(id).look)
		var rider: Adventurer = null
		if o.rider == "1":
			rider = Motions.person(Motions.world(w), o.wear, "ride")
			rider.look.seated = true
			rig.held_by(rider.look)
			for f in 40:
				Motions.drive(rider, "ride", f)
				rider.look.seat_height = rig.seat_y + 0.05 - float(rider.look._d.hip_y)
				rider.global_position = Vector3(0, 0.02, 0)
				await physics_frame
			for i in 30:                     # a slow renderer draws few frames in that time: let the pose settle
				await process_frame
			rider.process_mode = Node.PROCESS_MODE_DISABLED
			rider.global_transform = Transform3D.IDENTITY      # the ride turned them; the look follows
		rig.fly = float(o.fly)
		for sp: String in String(o.speeds).split(","):
			var shots := 1 if float(sp) == 0.0 else 4
			rig.walk_speed = 7.0
			rig.gallop_speed = 14.0
			for v: String in String(o.views).split(","):
				cam.position = (VIEWS[v][0] - VIEWS[v][1]) * float(o.far) + VIEWS[v][1]
				cam.look_at(VIEWS[v][1])
				for k in shots:
					rig.move_speed = float(sp)
					if rider:      # the clothes as that speed blows them back
						var cloth: Node = rider.look.get_node("ClothDriver")
						cloth.lean = (Vector3.BACK * float(sp) * cloth.DRAG).limit_length(cloth.MOST)
						cloth.hem = cloth.lean * 1.12
						cloth._vel = Vector3.FORWARD * float(sp)
						cloth.apply(2)
					for i in 120 if k == 0 else 1:
						rig.set_process(false)
						rig._process(0.033)
					if k > 0:
						var goal: float = rig._phase + 0.25
						while rig._phase < goal:
							rig._process(0.004)
					if rider and rig.kind == "beast":
						var on: Transform3D = rig.seat_now()
						rider.look.seat_height = rig.seat_y + 0.05 - float(rider.look._d.hip_y) + on.origin.y
						rider.look.seat_shift = Vector3(on.origin.x, 0, on.origin.z)
						rider.look.seat_pitch = on.basis.get_euler().x * 0.8
						rider.look._follow_smoothly()
					for i in 3:
						await process_frame
					await RenderingServer.frame_post_draw
					root.get_texture().get_image().save_jpg("%s/m_%s_%s_%s_%d.jpg" % [o.out, id, sp, v, k], 0.92)
		if rider:
			rider.queue_free()
		rig.queue_free()
		await process_frame
	OS.kill(OS.get_process_id())   # quit() can hang for minutes in the cloud
