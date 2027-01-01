extends SceneTree
## Mounts ridden through the real land beyond: its own ground, rocks and trees, without the rest of the game.
## Numbers (headless): how each ride went over `--rides=40` random stretches of hilly land.
##   godot --headless --path . --fixed-fps 60 --script res://tests/ride_land.gd -- [--rides=40] [--id=courser,cragback,griffin] [--seed=1]
## Pictures (the renderer players use, needs lavapipe), one strip per --at:
##   xvfb-run -a godot --rendering-driver vulkan --audio-driver Dummy --path . --fixed-fps 60 --script res://tests/ride_land.gd -- --out=DIR \
##     --at=name:courser:x:z:yaw[:pace[:hour[:view]]]   yaw in degrees, 0 = north (-Z); pace 0 stand, 1 trot, 2 gallop; view x,y,z the camera
##   --wear=garb:metal:male --shots=4 --every=7 --size=800x560 --fov=38

class Late extends Node:
	signal moved
	func _init() -> void:
		process_priority = 1000
	func _process(_delta: float) -> void:
		moved.emit()

class Land extends Node3D:
	var gen; var player; var terrain; var rim_land; var scatter; var ready_to_play := true

const Motions := preload("res://tests/cloth_motions.gd")

var o := {"rides": "40", "id": "courser,cragback,griffin", "seed": "1", "out": "", "wear": "garb:metal:male", "shots": "4", "every": "7", "size": "800x560", "fov": "38", "scatter": "1"}
var ats: Array[String] = []
var late := Late.new()
var land := Land.new()


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv[0] == "at":
			ats.append(kv[1])
		elif kv.size() == 2:
			o[kv[0]] = kv[1]
	var pictures: bool = o.out != ""
	RenderingServer.render_loop_enabled = false
	land.name = "Beyond"
	land.gen = BeyondWorldGen.new()
	land.gen.load_or_generate()
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	land.add_child(we)
	land.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var eye := Node3D.new()
	land.player = eye
	land.add_child(eye)
	root.add_child(land)
	current_scene = land
	var t := BeyondTerrain.new()
	t.material = load("res://art/materials/terrain_beyond.tres")
	land.add_child(t)
	await t.setup(land.gen)
	land.terrain = t
	t.viewer = eye
	root.add_child(late)
	MountVault.skipped = true
	RideCloth.at_once = true
	Controls.apply()
	if pictures:
		await _pictures(t, eye)
	else:
		await _numbers()
	OS.kill(OS.get_process_id())


func _start(id: String, x: float, z: float, yaw: float) -> Mount:
	var p := Motions.person(land, o.wear, "ride")
	p.global_position = Vector3(x, land.gen.height_at(x, z) + 1.0, z)
	p.rotation.y = yaw
	var m := Mount.new()
	m.info = MountCatalog.get_mount(id)
	m.player = p
	land.add_child(m)
	m.global_position = p.global_position
	m.rotation.y = yaw
	for i in 20:
		await physics_frame
	m._hud.visible = false
	m.ride(p)
	return m


func _numbers() -> void:
	var gen: BeyondWorldGen = land.gen
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o.seed)
	var ids := String(o.id).split(",")
	var cases := String(o.get("case", "")).split(";", false)      # --case=courser:62:644:91:1  one known ride, told picture by picture
	for n in cases.size() if cases else int(o.rides):
		var x := 0.0
		var z := 0.0
		while not cases:
			x = rng.randf_range(-BeyondWorldGen.HALF, BeyondWorldGen.HALF) * 0.85
			z = rng.randf_range(0.0, BeyondWorldGen.HALF) * 0.85
			var up := gen.normal_at(x, z).y
			if gen.height_at(x, z) > 3.0 and up < 0.97 and up > 0.8:
				break
		var yaw := rng.randf() * TAU
		var id: String = ids[n % ids.size()]
		var fast := n % 3 != 0
		if cases:
			var c := cases[n].split(":")
			id = c[0]
			x = float(c[1])
			z = float(c[2])
			yaw = deg_to_rad(float(c[3]))
			fast = c[4] == "2"
		var m := await _start(id, x, z, yaw)
		var p := m.rider
		p.move_intent = Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
		p.wants_sprint = fast
		for i in 40:
			await late.moved
		var wet := 0           # pictures with a sole more than 3 cm under
		var deep := 0.0        # a sole under the ground
		var high := 0.0        # no foot near it while it counts as standing
		var off := 0
		var turn := 0.0        # most the trunk turns from one picture to the next, degrees
		var hop := 0.0         # most the saddle jumps against the smooth line of the pictures around it, cm
		var was := m.rig.global_basis.orthonormalized()
		var ys: Array[float] = []
		for i in 180:
			await late.moved
			var least := 9.0
			var sunk := 0.0
			if m.climbing or m._climb_w > 0.0:
				ys.clear()
			elif m.rig.airborne:
				off += 1
			else:
				for s: Vector3 in m.rig.soles():
					var g := m.floor_under(s, 1.2)
					if is_finite(g):
						var n_y := gen.normal_at(s.x, s.z).y
						sunk = maxf(sunk, (g - s.y) * n_y)
						least = minf(least, (s.y - g) * n_y)
				if least < 9.0 and m._firm >= 1.0:
					high = maxf(high, least)
			deep = maxf(deep, sunk)
			wet += int(sunk > 0.03)
			var now := m.rig.global_basis.orthonormalized()
			turn = maxf(turn, rad_to_deg((was.inverse() * now).get_rotation_quaternion().get_angle()))
			was = now
			ys.append(m.rig.global_position.y)
			if cases and i % 4 == 0:
				print("  %3d slope ahead %4.0f, floor %s %4.0f, speed %4.1f up %5.1f, body %4.0f %4.0f, in the air %s, least %.2f, feet off the plane %s" % [i,
					rad_to_deg(atan(-gen.normal_at(p.global_position.x, p.global_position.z).dot(p.velocity.normalized()))), p.is_on_floor(), rad_to_deg(p.get_floor_angle()),
					Vector2(p.velocity.x, p.velocity.z).length(), p.velocity.y, rad_to_deg(m._ground.pitch), rad_to_deg(m._ground.roll), m.rig.airborne, least, Array(m._ground._more).map(func(q: float) -> String: return "%.2f" % q)])
			if ys.size() > 2:
				hop = maxf(hop, absf(ys[-2] - (ys[-1] + ys[-3]) * 0.5) * 100.0)
		var went := Vector2(p.global_position.x - x, p.global_position.z - z).length()
		print("LAND %-9s %5.0f %5.0f yaw %3.0f: %3.0f m, soles %4.1f cm in (%d pictures over 3), nearest up to %4.1f cm off, %3d of 180 in the air, trunk turns %.1f deg, body hops %.1f cm" % [id, x, z, rad_to_deg(yaw), went, deep * 100.0, wet, high * 100.0, off, turn, hop])
		m.dismount(false)
		m.queue_free()
		p.queue_free()
		await process_frame


func _pictures(t: BeyondTerrain, eye: Node3D) -> void:
	var wh := String(o.size).split("x")
	root.size = Vector2i(int(wh[0]), int(wh[1]))
	DirAccess.make_dir_recursive_absolute(o.out)
	var rim := BeyondRimLand.new()
	land.add_child(rim)
	await rim.setup(t)
	rim.viewer = eye
	land.rim_land = rim
	DayNight.attach(land)
	var air := BeyondAtmosphere.attach(land)
	var cam := Camera3D.new()
	cam.far = 6000.0
	cam.fov = float(o.fov)
	land.add_child(cam)
	cam.make_current()
	if o.scatter == "1":
		var things := BeyondScatter.new()
		things.name = "Scatter"
		land.add_child(things)
		land.scatter = things
		var f0 := ats[0].split(":")
		await things.build(land.gen, [], Vector3(float(f0[2]), 0, float(f0[3])))
	var cover := BeyondGroundCover.attach(land)
	for a in ats:
		var f := a.split(":")
		var yaw := deg_to_rad(float(f[4]))
		var pace := int(f[5]) if f.size() > 5 else 2
		WorldTime.set_time(5, float(f[6]) if f.size() > 6 else 10.0)
		var v := (f[7] if f.size() > 7 else "5.5,1.2,0.4").split_floats(",")
		eye.position = Vector3(float(f[2]), land.gen.height_at(float(f[2]), float(f[3])), float(f[3]))
		var m := await _start(f[1], float(f[2]), float(f[3]), yaw)
		var p := m.rider
		p.move_intent = Vector3.ZERO if pace == 0 else Vector3(0, 0, -1).rotated(Vector3.UP, yaw)
		p.wants_sprint = pace == 2
		var n := int(o.shots)
		var across := 2 if n == 4 else n
		var sheet := Image.create(root.size.x * across, root.size.y * ceili(n / float(across)), false, Image.FORMAT_RGB8)
		for i in 75:
			await late.moved
		eye.position = m.global_position
		air._target = air._mood_at(eye.position)
		air._cur = air._target.duplicate(true)
		await t.refresh_now(eye.position)
		await cover.refresh_now()
		for k in n:
			for i in int(o.every):
				await late.moved
			for l in root.find_children("*", "CanvasLayer", true, false):
				(l as CanvasLayer).offset.x = 9000.0      # the HUD shows itself again when hidden
			RenderingServer.render_loop_enabled = true      # the frame's own drawing: force_draw() knows nothing of the camera's last move
			for i in (24 if k == 0 else 1):                  # materials come in over the first pictures
				await late.moved
				_aim(cam, m, v)
				await RenderingServer.frame_post_draw
			RenderingServer.render_loop_enabled = false
			var shot := root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, root.size), Vector2i(k % across, k / across) * root.size)
		sheet.save_jpg("%s/%s.jpg" % [o.out, f[0]], 0.92)
		print("LAND picture %s at %s" % [f[0], m.global_position])
		m.dismount(false)
		m.queue_free()
		p.queue_free()
		await process_frame


func _aim(cam: Camera3D, m: Mount, v: PackedFloat64Array) -> void:
	var at := m.global_position + Vector3.UP * m.seat_y() * 0.95
	cam.global_position = at + Basis(Vector3.UP, m.rotation.y) * Vector3(v[0], v[1], v[2]) * maxf(m.seat_y() / 1.45, 0.9)
	cam.global_position.y = maxf(cam.global_position.y, land.gen.height_at(cam.global_position.x, cam.global_position.z) + 0.6)
	cam.look_at(at)
