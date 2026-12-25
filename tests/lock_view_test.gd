extends SceneTree
## What the locked-on view shows: how much of a small foe is hidden behind your own back at fighting distance, whether a
## tall one's head is in the picture, and how far the camera moves in one frame on locking, switching and letting go.
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --fixed-fps 60 --path . --script res://tests/lock_view_test.gd
## --slope=20 does the small ones on a slope instead. --out=DIR keeps the pictures. Runs on older versions too, to compare. About a minute.

const SMALL := [&"shardling", &"mossling", &"thornkin"]
var fails := 0
var out := ""
var slope := 0.0
var p: Adventurer
var c: Combatant
var cam: Camera3D
var world: Node3D
var foe: Mob


func ok(good: bool, what: String) -> void:
	print(("ok    " if good else "FAIL  ") + what)
	fails += int(not good)


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--slope="):
			slope = float(a.get_slice("=", 1))
		if a.begins_with("--out="):
			out = a.get_slice("=", 1)
			DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	root.size = Vector2i(640, 360)
	Controls.apply()
	await _build()
	for id: StringName in SMALL:
		await _small(id)
	if slope == 0.0:
		await _tall()
		await _moves()
	print("lock view: %d failure(s)" % fails)
	OS.kill(OS.get_process_id())


func _build() -> void:
	world = Node3D.new()
	root.add_child(world)
	current_scene = world
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 30, 0)
	world.add_child(sun)
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	ground.add_child(shape)
	var mesh := MeshInstance3D.new()
	mesh.mesh = BoxMesh.new()
	mesh.mesh.size = box.size
	ground.add_child(mesh)
	ground.rotation_degrees.x = slope          # uphill towards the foe
	ground.position = ground.basis * Vector3(0, -0.5, 0)
	world.add_child(ground)
	p = load("res://scenes/characters/player.tscn").instantiate()
	p.position.y = 0.1
	world.add_child(p)
	cam = p.find_child("Camera3D", true, false)
	cam.current = true
	await _frames(60)
	c = p.get_node("Combatant")


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _put(id: StringName, at: float) -> void:
	c.lock_target = null
	if foe:
		foe.queue_free()
	foe = Mob.create(id, 1)
	foe.position = p.global_position + Vector3(0, 6, -9)      # never inside the player, not even for a tick
	world.add_child(foe)
	var gap := at + foe.collision_size().x
	var y := gap * tan(world.get_child(1).rotation.x)
	foe.global_position = p.global_position + Vector3(0, y + 0.1, -gap)
	foe.look_at(Vector3(p.global_position.x, foe.global_position.y, p.global_position.z), Vector3.UP, true)
	await _frames(3)
	foe.process_mode = Node.PROCESS_MODE_DISABLED


func _red(on: bool) -> void:
	var m: StandardMaterial3D = null
	if on:
		m = StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color.MAGENTA
	for g: MeshInstance3D in foe.find_children("*", "MeshInstance3D", true, false):
		g.material_override = m


func _count() -> int:
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	var im := root.get_texture().get_image()
	var n := 0
	for y in im.get_height():
		for x in im.get_width():
			var px := im.get_pixel(x, y)
			n += int(px.r > 0.8 and px.b > 0.8 and px.g < 0.2)
	return n


func _shot(called: String) -> void:
	if out != "":
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, called], 0.9)


func _small(id: StringName) -> void:
	await _put(id, 1.3)
	c.lock_target = foe
	await _frames(90)
	await _shot("%s_%d" % [id, slope])
	var hud := p.find_children("*", "CanvasLayer", true, false)
	for h: CanvasLayer in hud:
		h.visible = false
	_red(true)
	var seen := _count()
	p.look.visible = false
	var all := _count()
	p.look.visible = true
	_red(false)
	for h: CanvasLayer in hud:
		h.visible = true
	var part := float(seen) / maxf(all, 1)
	ok(part >= 0.6 and all > 50, "%s, slope %d: %d %% of it shows (%d of %d)" % [id, slope, part * 100, seen, all])


func _tall() -> void:
	for id: StringName in [&"rimehide_troll", &"old_gnasher", &"rootwarden", &"hoarking"]:
		if not MobCatalog.has(id):
			continue
		await _put(id, 2.0)
		c.lock_target = foe
		await _frames(90)
		await _shot(String(id))
		var top := foe.global_position + Vector3(0, foe.collision_size().y, 0) + (p.global_position - foe.global_position).normalized() * foe.collision_size().x * 0.5
		var on := cam.unproject_position(top)
		ok(on.y > 0.0 and on.y < 360.0 and not cam.is_position_behind(top), "%s, %.1f m tall: the head at %d of 360 lines" % [id, foe.collision_size().y, on.y])


func _moves() -> void:
	await _put(&"shardling", 1.3)
	var other := foe
	foe = null
	await _put(&"thornkin", 1.3)
	foe.global_position += Vector3(3.0, 0, 1.0)
	await _frames(60)
	var worst := 0.0
	var turned := 0.0
	var was := cam.global_position
	var way := cam.global_basis.z
	# A turn the player asked for has to be quick; what nobody asked for must stay small.
	for step: Array in [[other, "locking", 0.12], [foe, "switching", 0.45], [null, "letting go", 0.12]]:
		c.lock_target = step[0]
		worst = 0.0
		turned = 0.0
		for i in 90:
			await process_frame
			worst = maxf(worst, was.distance_to(cam.global_position))
			turned = maxf(turned, way.angle_to(cam.global_basis.z))
			was = cam.global_position
			way = cam.global_basis.z
		ok(worst <= step[2], "%s: the camera moves at most %.3f m and turns %.1f degrees in a frame" % [step[1], worst, rad_to_deg(turned)])
	other.queue_free()
	for each: Array in [[60, 0.4], [90, 0.45], [175, 0.6]]:
		c.lock_target = null
		await _frames(60)
		p.get_node("PlayerController")._yaw = 0.0
		var a := deg_to_rad(each[0])
		foe.global_position = p.global_position + Vector3(sin(a), 0, -cos(a)) * 3.0
		c.lock_target = foe
		var n := 0
		while n < 120 and absf(angle_difference(p.get_node("PlayerController")._yaw, -a)) > deg_to_rad(8.0):
			await process_frame
			n += 1
		ok(n / 60.0 <= each[1], "a foe %d degrees to the side is faced within %.2f s" % [each[0], n / 60.0])
