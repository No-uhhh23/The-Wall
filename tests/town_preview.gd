extends SceneTree
## Pictures of one town on plain ground, without the rest of the land. Needs a renderer:
##   LOAD_PACE=0 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/town_preview.gd -- candlewake --views="gate;x,y,z:x,y,z:fov" [--hour=13] [--state=dark] [--out=DIR] [--size=1280x720]
## A view is a name below or camera:target:fov in town space.

const VIEWS := {
	"candlewake": {
		"far": "14,7,-105:0,11,0:50", "gate": "-2,2.2,-52:1,6,0:65", "street": "0.6,1.75,-34:-1,5,4:70", "square": "-9,1.8,-7:8,5,12:75", "two": "-6,1.8,-15:-20,4,-8:65",
		"tavern": "9,1.8,-12:19,4,-4:65", "top": "3,22.8,5:-10,8,-40:70", "heart": "0,1.7,1.2:0.4,2.6,6:80", "back": "20,2.0,36:-4,7,8:65",
	},
}
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _arg(key: String, other: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % key):
			return a.substr(key.length() + 3)
	return other


func _run() -> void:
	var id := OS.get_cmdline_user_args()[0]
	var out := _arg("out", "/tmp/town")
	DirAccess.make_dir_recursive_absolute(out)
	var size := _arg("size", "1280x720").split("x")
	root.size = Vector2i(int(size[0]), int(size[1]))
	RenderingServer.render_loop_enabled = false
	var hour := float(_arg("hour", "13"))
	if _arg("state", "") != "":
		SaveGame.extra = {"town_states": {id: _arg("state", "")}}
	var night := WorldTime.night_amount(hour)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day").duplicate()
	env.environment.volumetric_fog_enabled = false
	if night > 0.5:
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.025, 0.035, 0.08)
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.25, 0.33, 0.6)
		env.environment.ambient_light_energy = 0.28
		env.environment.fog_enabled = false
	root.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.75, 2.5, 0)
	sun.light_energy = lerpf(1.1, 0.22, night)
	sun.light_color = Color(1.0, 0.93, 0.82).lerp(Color(0.55, 0.68, 1.0), night)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	ground.mesh.size = Vector2(400, 400)
	var gm := StandardMaterial3D.new()
	gm.albedo_color = {"candlewake": Color(0.16, 0.15, 0.16), "stillreed": Color(0.10, 0.12, 0.10), "nevertide": Color(0.62, 0.30, 0.18)}[id]
	gm.roughness = 1.0
	ground.mesh.material = gm
	ground.position.y = -0.06
	root.add_child(ground)
	var t0 := Time.get_ticks_msec()
	var town := BeyondTowns.make(id)
	if town == null:
		OS.kill(OS.get_process_id())
	town.hour_held = hour
	root.add_child(town)
	await town.build()
	print("built in %d ms" % (Time.get_ticks_msec() - t0))
	var cam := Camera3D.new()
	cam.far = 600.0
	root.add_child(cam)
	cam.make_current()
	for one in _arg("views", "far").split(";"):
		var spec: String = VIEWS.get(id, {}).get(one, one)
		var p := spec.split(":")
		var a := Array(p[0].split_floats(","))
		var b := Array(p[1].split_floats(","))
		cam.fov = float(p[2])
		cam.look_at_from_position(Vector3(a[0], a[1], a[2]), Vector3(b[0], b[1], b[2]))
		if cam.has_method("reset_physics_interpolation"):
			cam.reset_physics_interpolation()
		town._light()
		town._move_lamps()
		for i in 2:
			await process_frame
			RenderingServer.force_draw(false)
		var file := "%s/%s_%s%s.png" % [out, id, one.replace(":", "_").replace(",", "_") if ":" in one else one, "_night" if night > 0.5 else ""]
		root.get_texture().get_image().save_png(file)
		print(file, "  draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), "  triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	OS.kill(OS.get_process_id())
