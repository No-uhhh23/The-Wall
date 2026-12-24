extends SceneTree
## What the town's big materials cost per picture: each fills the screen on its own, near and far, without the
## town. Vulkan only (a real card, or lavapipe, where only ratios count). About a minute.
##   godot --audio-driver Dummy --path . --script res://tests/shader_cost.gd -- [--size=1920x1080] [--only=grass,plaster]
##     [--frames=40] [--out=DIR: pictures too] [--with=DIR: also with the shaders in DIR (tools/flat_shaders.py), side by side]
## "over plain" is what the material costs more than one flat colour in the same place.

const WALLS := ["plaster", "stone", "stone_warm", "ancient", "planks", "timber", "shingle_red", "slate", "thatch", "wood"]
const GROUNDS := {"grass": Color(0, 0, 0, 0), "dirt": Color(1, 0, 0, 0), "cobbled": Color(0, 1, 0, 0), "flagged": Color(0, 0, 1, 0), "lane": Color(0.5, 0, 0, 0), "forest": Color(0, 0, 0, 0),
	"mixed": Color(0, 0, 0, 0), "stream": Color(0, 0, 0, 0), "trail": Color(0, 0, 0, 0)}      # every kind of ground running into the next; the same under water
const EYES := {"near": 7.0, "far": 38.0}

var args := {"size": "1920x1080", "only": "", "frames": "40", "out": "", "with": ""}
var cam := Camera3D.new()
var plain := StandardMaterial3D.new()
var swapped := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	var s: PackedStringArray = args.size.split("x")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	DisplayServer.window_set_size(Vector2i(int(s[0]), int(s[1])))
	root.size = Vector2i(int(s[0]), int(s[1]))
	Engine.max_fps = 0
	if args.out != "":
		DirAccess.make_dir_recursive_absolute(args.out)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	env.environment.ssao_enabled = false
	root.add_child(env)
	var rig: Node3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	root.add_child(rig)
	cam.fov = 65.0
	root.add_child(cam)
	cam.make_current()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	print("SHADER on ", RenderingServer.get_video_adapter_name(), " ", args.size)
	for g: String in GROUNDS:
		if _wanted(g):
			await _ground(g)
	for w: String in WALLS:
		if _wanted(w):
			await _wall(w)
	OS.kill(OS.get_process_id())


func _wanted(n: String) -> bool:
	return args.only == "" or n in args.only.split(",")


func _ground(g: String) -> void:
	var img := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(GROUNDS[g])
	if g in ["mixed", "stream"]:
		img = Image.create_empty(200, 200, false, Image.FORMAT_RGBA8)
		var n := FastNoiseLite.new()
		n.frequency = 0.09
		for y in 200:
			for x in 200:
				var c := Color()
				for k in 4:
					c[k] = clampf(n.get_noise_3d(x, y, k * 100.0) * 3.0 - 0.1, 0.0, 1.0)
				img.set_pixel(x, y, c)
	var lane := Image.create_empty(4, 4, false, Image.FORMAT_RGBA8)
	lane.fill(Color(0.5, 1, 0))
	var m := ShaderMaterial.new()
	m.shader = load("res://scenes/outpost/materials/%s.gdshader" % {"forest": "wallwood_floor", "trail": "wallwood_trail"}.get(g, "town_ground"))
	var z := -220.0 if g in ["forest", "trail"] else 0.0      # where the Wallwood stands
	m.set_shader_parameter("mask_tex", ImageTexture.create_from_image(img))
	m.set_shader_parameter("lane_tex", ImageTexture.create_from_image(lane))
	m.set_shader_parameter("mask_rect", Vector4(-250, z - 250, 500, 500))
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(500, 500)
	mi.mesh = _ribbon() if g == "trail" else pm
	mi.position = Vector3(0, -0.3 if g == "stream" else 0.0, z)
	root.add_child(mi)
	cam.position = Vector3(3, 4.0, z + 6)
	cam.rotation_degrees = Vector3(-38, 20, 0)
	await _card(g + " near", mi, m)
	cam.position = Vector3(3, 14.0, z + 6)
	cam.rotation_degrees = Vector3(-33.5, 20, 0)
	await _card(g + " far", mi, m)
	mi.free()


## A trail 40 m wide and long, fading out at its sides and its far end.
func _ribbon() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i: int in [0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4]:
		var x: float = [-20.0, 0.0, 20.0][i / 2]
		var far := i % 2 == 1
		st.set_normal(Vector3.UP)
		st.set_tangent(Plane(1, 0, 0, 1))
		st.set_uv(Vector2(x * 0.1, 40.0 if far else 0.0))
		st.set_color(Color(0.0 if far else 1.0, 1, 1, 1.0 if x == 0.0 else 0.0))
		st.add_vertex(Vector3(x, 0, -30.0 if far else 10.0))
	return st.commit()


func _wall(key: String) -> void:
	var m := TownMats.get_mat(key)
	var tm := TownMesh.new()
	tm.quad(Vector3(-60, -34, 0), Vector3(60, -34, 0), Vector3(60, 34, 0), Vector3(-60, 34, 0), key)
	var holder := Node3D.new()
	root.add_child(holder)
	tm.commit(holder, "w")
	var mi: MeshInstance3D = holder.find_children("*", "MeshInstance3D", true, false)[0]
	mi.position = Vector3.ZERO
	for e: String in EYES:
		cam.position = Vector3(EYES[e] * 0.3, 1.0, EYES[e])
		cam.look_at(Vector3(0, 0.6, 0))
		await _card(key + " " + e, mi, m)
	holder.free()


func _card(what: String, mi: MeshInstance3D, m: Material) -> void:
	mi.material_override = plain
	var base := await _time("")
	mi.material_override = m
	var now := await _time(what)
	var line := "SHADER %-18s %6.2f ms over plain" % [what, now - base]
	var other := _other(m)
	if other:
		mi.material_override = other
		var was := await _time(what + " other")
		line += "   other %6.2f   now/other %.2f" % [was - base, (now - base) / maxf(was - base, 0.001)]
	print(line)


## The same material with the shader found in --with, or nothing.
func _other(m: Material) -> Material:
	if args["with"] == "" or not m is ShaderMaterial:
		return null
	var path: String = args["with"] + "/" + m.shader.resource_path.get_file()
	if not FileAccess.file_exists(path):
		return null
	if not swapped.has(path):
		swapped[path] = Shader.new()
		swapped[path].code = FileAccess.get_file_as_string(path)
	var o: ShaderMaterial = m.duplicate()
	o.shader = swapped[path]
	for p in m.shader.get_shader_uniform_list():
		o.set_shader_parameter(p.name, m.get_shader_parameter(p.name))
	return o


func _time(shot: String) -> float:
	for i in 4:
		await process_frame
	var ms: Array[float] = []
	for i in int(args.frames):
		await process_frame
		ms.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
	if shot != "" and args.out != "":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [args.out, shot.replace(" ", "_")])
	ms.sort()
	return ms[ms.size() / 2]
