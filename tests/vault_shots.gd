extends SceneTree
## Contact sheets of getting on a mount and hopping off it (MountVault), on a bare stage.
##   xvfb-run godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://tests/vault_shots.gd -- --out=DIR --id=courser,ram
##   --from=x,z where they stand first (2.2,0.6), --view=x,y,z the camera, --wear=garb:metal:male, --every=5 frames between pictures
## Prints how far the body jumps between two frames at the worst: over 0.25 m it is a snap, not a movement.

const Motions := preload("res://tests/cloth_motions.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var o := {"out": "", "id": "courser", "from": "-1.6,0.7", "view": "-3.2,2.2,3.9", "wear": "garb:metal:male", "every": "5", "far": "1"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	root.size = Vector2i(400, 440)
	RenderingServer.render_loop_enabled = false      # only the frames that are kept are drawn (needs --fixed-fps)
	var w := Motions.world(root)
	var env := WorldEnvironment.new()
	env.environment = load("res://art/art_style.gd").environment("outpost_day")
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -40, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 60)
	ground.mesh = pm
	ground.material_override = load("res://art/art_style.gd").toon(Color(0.42, 0.5, 0.33))
	w.add_child(ground)
	var cam := Camera3D.new()
	cam.fov = 40
	w.add_child(cam)
	cam.current = true
	var f := String(o.from).split_floats(",")
	var v := String(o.view).split_floats(",")
	for id: String in String(o.id).split(","):
		var p := Motions.person(w, o.wear, "ride")
		Equipment.of(p).set_drawn(false)
		p.global_position = Vector3(f[0], 0.02, f[1])
		var m := Mount.new()
		m.info = MountCatalog.get_mount(id)
		m.player = p
		w.add_child(m)
		var k: float = maxf(m._seat_y / 1.55, 1.0) * float(o.far)
		cam.position = Vector3(v[0], v[1], v[2]) * k
		cam.look_at(Vector3(0, 0.7 * m._seat_y, 0))
		for i in 30:
			await physics_frame
		for way: String in ["on", "off"]:
			if way == "on":
				m.ride(p)
			else:
				m.dismount()
			var shots: Array[Image] = []
			var was: Vector3 = (p.look.get_slot("hips") as Node3D).global_position
			var worst := 0.0
			var secs := 0.0
			var n := 0
			while n < 150:
				await process_frame
				var now: Vector3 = (p.look.get_slot("hips") as Node3D).global_position
				if n > 0:
					worst = maxf(worst, now.distance_to(was))
				was = now
				if p.look.vault:
					secs = n / 60.0
				if o.out != "" and n % int(o.every) == 0 and shots.size() < 24:
					RenderingServer.force_draw(false)
					shots.append(root.get_texture().get_image())
				n += 1
				if p.look.vault == null and n > secs * 60.0 + 20:
					break
			print("%s %s: %.2f s, worst step %.2f m" % [id, way, secs, worst])
			if o.out != "":
				var across := 7
				var sheet := Image.create(400 * across, 440 * ceili(shots.size() / float(across)), false, Image.FORMAT_RGB8)
				for i in shots.size():
					shots[i].convert(Image.FORMAT_RGB8)
					sheet.blit_rect(shots[i], Rect2i(0, 0, 400, 440), Vector2i(i % across * 400, i / across * 440))
				sheet.save_jpg("%s/%s_%s.jpg" % [o.out, id, way], 0.88)
		m.queue_free()
		p.queue_free()
		await process_frame
	OS.kill(OS.get_process_id())
