extends SceneTree
## Somebody riding for real (Mount, RiderMotion, RideCloth) over a bare plain, the camera going along: pictures through the stride.
##   xvfb-run -a godot --path . --rendering-driver opengl3 --fixed-fps 60 --script res://tests/ride_shots.gd -- --out=DIR
##   --id=courser,ram  --wear=garb:metal:male  --speed=0 stand, 1 trot, 2 gallop, 3 flying  --view=x,y,z the camera  --look=height
##   --slope=25 a hill that climbs ahead, --way=180 down it, 90 across (all in degrees)
##   --shots=8 pictures --every=4 frames apart, --across=4, --size=480x440, --from=90 frames before the first, --lily=1

## Speaks up once everything has moved. At SceneTree.process_frame the bodies have taken their step but nothing has
## followed them yet: pictures taken there show the mount a step behind its rider.
class Late extends Node:
	signal moved

	func _init() -> void:
		process_priority = 1000

	func _process(_delta: float) -> void:
		moved.emit()


const Motions := preload("res://tests/cloth_motions.gd")


func _initialize() -> void:
	root.mesh_lod_threshold = 0.0 if "--fine" in OS.get_cmdline_user_args() else 1.0
	_run.call_deferred()


func _run() -> void:
	var o := {"out": "", "id": "courser", "wear": "garb:metal:male", "speed": "2", "view": "4.2,1.4,2.6", "look": "1.35", "shots": "8", "every": "4", "across": "4",
		"size": "480x440", "from": "90", "drawn": "0", "fov": "36", "far": "1", "turn": "0", "slope": "0", "way": "0"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	var wh := String(o.size).split("x")
	var size := Vector2i(int(wh[0]), int(wh[1]))
	root.size = size
	RenderingServer.render_loop_enabled = false      # only the frames that are kept are drawn (needs --fixed-fps)
	var w := Motions.world(root)
	var env := WorldEnvironment.new()
	env.environment = load("res://art/art_style.gd").environment("outpost_day")
	w.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 40, 0)
	sun.shadow_enabled = true
	w.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(900, 900)
	ground.mesh = pm
	ground.material_override = load("res://art/art_style.gd").toon(Color(0.42, 0.5, 0.33))
	w.add_child(ground)
	ground.rotation.x = deg_to_rad(float(o.slope))
	for b in w.get_children():
		if b is StaticBody3D:
			b.rotation.x = ground.rotation.x
	var way := deg_to_rad(float(o.way))
	var late := Late.new()
	w.add_child(late)
	var cam := Camera3D.new()
	cam.fov = float(o.fov)
	w.add_child(cam)
	cam.current = true
	var v := String(o.view).split_floats(",")
	MountVault.skipped = true
	RideCloth.at_once = true
	for id: String in String(o.id).split(","):
		for wear: String in String(o.wear).split(","):
			var p := Motions.person(w, wear, "ride")
			Equipment.of(p).set_drawn(o.drawn == "1")
			p.global_position = Vector3(0, 0.05, 0)
			p.rotation.y = way
			var m := Mount.new()
			m.info = MountCatalog.get_mount(id)
			m.player = p
			w.add_child(m)
			m.rotation.y = way
			for i in 10:
				await physics_frame
			if wear.begins_with("bare"):       # Lily's skirt on the shared body: her own model is only on Noah's PC
				p.look.set_cloak_visible(false)
				var b: Node = p.look.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.get_script() == load("res://scripts/characters/vrm_body.gd"))[0]
				b.skirt = load("res://scripts/characters/lily_skirt.gd").on(b.skel, {"hips": "J_Bip_C_Hips", "leftUpperLeg": "J_Bip_L_UpperLeg", "leftLowerLeg": "J_Bip_L_LowerLeg",
					"leftFoot": "J_Bip_L_Foot", "rightUpperLeg": "J_Bip_R_UpperLeg", "rightLowerLeg": "J_Bip_R_LowerLeg", "rightFoot": "J_Bip_R_Foot"})
			m._hud.visible = false
			m.ride(p)
			for sp: String in String(o.speed).split(","):
				p.move_intent = Vector3.ZERO if sp == "0" else Vector3(0, 0, -1).rotated(Vector3.UP, way)
				p.wants_sprint = sp in ["2", "3"]
				if sp == "3":
					m.take_off()
				var shots: Array[Image] = []
				var lo := 9.0
				var hi := -9.0
				var worst := 0.0
				var took: Array[int] = []
				var n := 0
				var all := int(o.from) + int(o.every) * int(o.shots)
				while n < all:
					if o.turn != "0" and sp != "0":
						p.move_intent = Vector3(0, 0, -1).rotated(Vector3.UP, way + n / 60.0 * float(o.turn))
					await late.moved
					var k: float = maxf(m.seat_y() / 1.45, 0.9) * float(o.far)
					var at: Vector3 = m.global_position
					cam.global_position = at + Basis(Vector3.UP, m.rotation.y) * Vector3(v[0], v[1], v[2]) * k + Vector3(0, float(o.look) * m.seat_y() / 1.35, 0)
					cam.look_at(at + Vector3(0, float(o.look) * m.seat_y() / 1.35, 0))
					if n >= int(o.from):
						var hips: float = (p.look.get_slot("hips") as Node3D).global_position.y - p.global_position.y
						lo = minf(lo, hips)
						hi = maxf(hi, hips)
						var cloth: RideCloth = p.look.get_node("ClothDriver").ride
						if cloth:
							worst = maxf(worst, cloth.strain)
							took.append(cloth.cost)
						if (n - int(o.from)) % int(o.every) == 0 and o.out != "":
							RenderingServer.render_loop_enabled = true      # the frame's own drawing: force_draw() here would come before the moves have reached the renderer
							await RenderingServer.frame_post_draw
							RenderingServer.render_loop_enabled = false
							shots.append(root.get_texture().get_image())
					n += 1
				print("%s %s speed %s: hips go %.1f cm up and down, %.2f strides a second, longest thread %.0f%%, %d us a frame" % [id, wear, sp, (hi - lo) * 100.0, m.rig.pace, worst * 100.0, _middle(took)])
				if o.out != "":
					var across := int(o.across)
					var sheet := Image.create(size.x * across, size.y * ceili(shots.size() / float(across)), false, Image.FORMAT_RGB8)
					for i in shots.size():
						shots[i].convert(Image.FORMAT_RGB8)
						sheet.blit_rect(shots[i], Rect2i(Vector2i.ZERO, size), Vector2i(i % across * size.x, i / across * size.y))
					sheet.save_jpg("%s/%s_%s_%s.jpg" % [o.out, id, wear.replace(":", "-"), sp], 0.9)
			m.dismount(false)
			m.queue_free()
			p.queue_free()
			await process_frame
	OS.kill(OS.get_process_id())   # quit() can hang for minutes in the cloud


static func _middle(of: Array[int]) -> int:
	of.sort()
	return of[of.size() / 2] if of.size() > 0 else 0
