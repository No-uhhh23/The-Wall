extends SceneTree
## FirstLook: new kinds of things far off stay unseen for a moment, and then really appear.
##   xvfb-run -a godot --audio-driver Dummy --rendering-driver vulkan --resolution 160x90 --path . \
##       --script res://tests/first_look_test.gd      (needs a renderer; under a minute)
var checks := 0
var failed := 0
var cam := Camera3D.new()
var world := Node3D.new()


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	checks += 1
	print("  ", "ok   " if yes else "FAIL ", what)
	if not yes:
		failed += 1
		print("FAIL ", what)


func thing(n: int, at: Vector3, to: Node = world) -> MeshInstance3D:
	return wear(_new_kind(n), at, to)


func _new_kind(n: int) -> ShaderMaterial:
	var sh := Shader.new()
	sh.code = "shader_type spatial;\nrender_mode unshaded;\nvoid fragment() { ALBEDO = vec3(1.0, 0.0, 0.0) + vec3(0.0, 0.0, %f); }" % (0.0001 * n)
	var m := ShaderMaterial.new()
	m.shader = sh
	return m


func wear(m: Material, at: Vector3, to: Node = world) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 12.0
	mi.mesh = box
	mi.material_override = m
	mi.position = at
	to.add_child(mi)
	return mi


func red() -> bool:
	await RenderingServer.frame_post_draw
	var c := root.get_texture().get_image()
	var p := c.get_pixel(c.get_width() / 2, c.get_height() / 2)
	return p.r > 0.7 and p.g < 0.3


func wait(s: float) -> void:
	var until := Time.get_ticks_msec() + int(s * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _run() -> void:
	root.add_child(world)
	world.add_child(cam)
	cam.make_current()
	var look: FirstLook = root.find_child("FirstLook", true, false)
	ok(look != null, "FirstLook runs")
	await wait(3.0)
	var far := Vector3(0, 0, -60)
	var a := thing(1, far)
	ok(not await red(), "a new kind far off is not in its first frame")
	ok(look.holding() == 1 and a.visible, "it is kept back, and its own `visible` is untouched")
	var twin := wear(a.material_override, far + Vector3(0, 0, -20))
	await RenderingServer.frame_post_draw
	ok(look.holding() == 2, "a second of the same kind waits with it")
	await wait(FirstLook.HOLD + FirstLook.SETTLE + 1.0)
	ok(await red() and look.holding() == 0, "both are there after the wait")
	a.free(); twin.free()
	var b := wear(_red(1), far)
	b.free()
	var known := thing(1, far)
	var mat: Material = known.material_override
	await wait(FirstLook.HOLD + FirstLook.SETTLE + 1.0)
	known.free()
	known = wear(mat, far)
	ok(await red() and look.holding() == 0, "a known kind is there at once")
	known.free()
	var near := thing(2, Vector3(0, 0, -12))
	ok(await red() and look.holding() == 0, "near and in the picture: at once")
	near.free()
	var body := CharacterBody3D.new()
	world.add_child(body)
	var alive := thing(3, far, body)
	ok(await red() and look.holding() == 0, "part of something alive: at once")
	alive.free()
	var c := thing(4, far)
	await RenderingServer.frame_post_draw
	c.visible = false
	await wait(FirstLook.HOLD + FirstLook.SETTLE + 1.0)
	ok(not await red(), "hidden by its owner meanwhile: stays hidden")
	c.visible = true
	ok(await red(), "and shown by its owner: shown")
	c.free()
	var d := thing(5, far)
	await RenderingServer.frame_post_draw
	d.free()
	await wait(FirstLook.HOLD + FirstLook.SETTLE + 1.0)
	ok(look.holding() == 0, "freed while it waits: forgotten")
	var e := thing(6, far)
	await RenderingServer.frame_post_draw
	ok(look.holding() == 1, "kept back, far off")
	cam.position = Vector3(0, 0, -45)
	ok(await red() and look.holding() == 0, "a jump right up to it: there at once")
	e.free()
	cam.position = Vector3.ZERO
	var many := MultiMeshInstance3D.new()
	many.multimesh = MultiMesh.new()
	many.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	many.multimesh.mesh = BoxMesh.new()
	many.multimesh.instance_count = 1
	many.multimesh.set_instance_transform(0, Transform3D(Basis(), far))
	world.add_child(many)
	await RenderingServer.frame_post_draw
	ok(look.holding() == 1, "one of many waits too")
	many.multimesh.mesh = null
	await wait(0.3)
	ok(look.holding() == 0, "emptied while it waits: let go")
	many.free()
	# Two stones 400 m apart, you between them: the field is wide and all round you, but nothing of it is near.
	var field := MultiMeshInstance3D.new()
	field.multimesh = MultiMesh.new()
	field.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	field.multimesh.mesh = BoxMesh.new()
	(field.multimesh.mesh as BoxMesh).material = _new_kind(8)
	field.multimesh.instance_count = 2
	field.multimesh.set_instance_transform(0, Transform3D(Basis(), Vector3(200, 0, -60)))
	field.multimesh.set_instance_transform(1, Transform3D(Basis(), Vector3(-200, 0, 60)))
	world.add_child(field)
	await RenderingServer.frame_post_draw
	ok(look.holding() == 1, "a wide field with nothing near waits")
	cam.position = Vector3(194, 0, -60)
	await wait(0.3)
	ok(look.holding() == 0, "beside one of its stones: there at once")
	cam.position = Vector3.ZERO
	field.free()
	# The first start after an update: the programs asked for earlier take longer than HOLD.
	# (Busy workers would hold up the picture too, so only the task it goes by is a slow one.)
	var stop := [false]
	while look._probe >= 0:
		await process_frame
	look._probe = WorkerThreadPool.add_task(func() -> void:
		while not stop[0]:
			OS.delay_msec(5))
	var late := thing(7, far)
	await RenderingServer.frame_post_draw
	await wait(FirstLook.HOLD + 2.0)
	ok(look.holding() == 1 and not await red(), "the programs are not made yet: still kept back")
	stop[0] = true
	await wait(FirstLook.SETTLE * 2.0 + 1.0)
	ok(look.holding() == 0 and await red(), "there once they are made")
	late.free()
	print("first_look_test: %d checks, %d failed" % [checks, failed])
	OS.kill(OS.get_process_id())


func _red(_n: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.RED
	return m
