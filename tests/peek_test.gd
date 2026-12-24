extends SceneTree
## The first 3D frame after a loading screen must not have to get everything ready at
## once (scripts/ui/loading/load_peek.gd). Needs real drawing, about 20 s a run:
##   godot --path . --audio-driver Dummy --resolution 320x180 --script res://tests/peek_test.gd -- [--old] [--kinds=60]
## Puts up things with shaders of their own while nothing 3D is drawn, a few a frame,
## then shows them. --old: without the peek, the way it was. FAIL: over a third of the
## surface pipelines come in the frames after the reveal.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")


func _initialize() -> void:
	_run.call_deferred()


func _surfaces() -> int:
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE)


func _run() -> void:
	var kinds := 60
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--kinds="):
			kinds = int(a.trim_prefix("--kinds="))
	var old := "--old" in OS.get_cmdline_user_args()
	root.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
	root.scaling_3d_scale = 0.5      # as on a 4K screen: the hidden picture has to be big enough for FSR 2 even so
	var loading := root.get_node("Loading")
	var peek: SubViewport = loading._peek
	if old and peek:   # before its first frame
		peek.free()
		loading.get_node("PeekWarm").free()
		loading._peek = null
		peek = null
	for i in 30:
		await process_frame
	root.disable_3d = true
	if peek:
		peek.start()
	var world := Node3D.new()
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.ssao_enabled = true
	world.add_child(env)
	var cam := Camera3D.new()
	cam.position.z = 14.0
	world.add_child(cam)
	var lamp := OmniLight3D.new()
	lamp.shadow_enabled = true
	lamp.omni_range = 30.0
	lamp.position.z = 8.0
	world.add_child(lamp)
	root.add_child(world)
	var before := _surfaces()
	for i in kinds:
		var sh := Shader.new()
		sh.code = "shader_type spatial;\nuniform float a = %d.0;\nvoid vertex() { VERTEX.y += sin(TIME + a) * 0.1; }\nvoid fragment() { ALBEDO = vec3(fract(a * %d.7 + UV.x)); }" % [i, i]
		var m := ShaderMaterial.new()
		m.shader = sh
		var box := MeshInstance3D.new()
		box.mesh = BoxMesh.new()
		box.material_override = m
		box.position = Vector3(i % 12 - 6, i / 12 - 3, 0) * 1.3
		world.add_child(box)
		if i % 2 == 0:
			await process_frame
	if peek:
		await peek.last_look()
	await Pace.shaders_compiled()
	var hidden := _surfaces() - before
	root.disable_3d = false
	if peek:
		peek.stop()
	var worst := 0
	var t0 := Time.get_ticks_msec()
	for i in 12:
		var t := Time.get_ticks_msec()
		await process_frame
		worst = maxi(worst, Time.get_ticks_msec() - t)
	var shown := _surfaces() - before - hidden
	print("video memory %d MB" % (RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) >> 20))
	print("%s: %d surface pipelines ordered behind the curtain, %d after it; longest frame after it %d ms, first 12 frames %d ms" % [
		"PASS" if shown * 2 < hidden else "FAIL", hidden, shown, worst, Time.get_ticks_msec() - t0])
	quit()
