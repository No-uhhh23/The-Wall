extends SceneTree
## Quick pictures of one castle on its own hill, without the rest of the land
## (about a minute a castle). Needs a renderer:
##   xvfb-run -a godot --audio-driver Dummy --rendering-driver opengl3 --path . \
##     --script res://tests/castle_preview.gd -- "--castle=Duskhold,Thornwatch" (or all) [--views=far,front] [--out=DIR] [--lit] [--night] [--guards]
## --cams="roof:0,60,-120>0,40,0;gate:..." adds views of your own (from > at, in the castle's space).
## --lit lights the wardflames and opens the crypt.
## --guards puts its garrison in place, as MobSpawner does,
## and takes pictures of them instead: from outside, from beside, and from over the shoulder.

const VIEWS := {
	"far": [Vector3(95, 45, -150), Vector3(0, 24, 0)],
	"front": [Vector3(26, 9, -88), Vector3(0, 20, 0)],
	"side": [Vector3(-130, 40, 20), Vector3(0, 20, 8)],
	"back": [Vector3(70, 45, 130), Vector3(0, 20, 10)],
	"corner": [Vector3(86, 6, -72), Vector3(40, 10, -30)],
	"gate": [Vector3(5, 2.4, -72), Vector3(0, 8, -48)],
	"ward": [Vector3(-20, 9, -42), Vector3(6, 9, 8)],
	"door": [Vector3(-13, 2.4, -7), Vector3(-18, 1.9, 2)],
	"court": [Vector3(-26, 12, 5), Vector3(-4, 13, 22)],
	"hall": [Vector3(0, 9.4, 17), Vector3(0, 10, 42)],
	"chapel": [Vector3(-33, 8.6, 17), Vector3(-33, 9, 40)],
	"roof": [Vector3(-14, 25, 16), Vector3(6, 24, 34)],
	"belvedere": [Vector3(14, 30, 4), Vector3(38, 20, 32)],
	"crypt": [Vector3(-18, 2.0, 7.6), Vector3(-18, 1.6, 16)],
}


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var castle := "Duskhold"
	var out := "user://shots/castles"
	var only := PackedStringArray()
	var own := {}
	var lit := "--lit" in OS.get_cmdline_user_args()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--castle="):
			castle = a.substr(9)
		elif a.begins_with("--out="):
			out = a.substr(6)
		elif a.begins_with("--views="):
			only = a.substr(8).split(",")
		elif a.begins_with("--cams="):
			for c in a.substr(7).split(";"):
				var at := c.get_slice(":", 1).split(">")
				var f := at[0].split_floats(",")
				var t := at[1].split_floats(",")
				own[c.get_slice(":", 0)] = [Vector3(f[0], f[1], f[2]), Vector3(t[0], t[1], t[2])]
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	root.disable_3d = true
	var gen := BeyondWorldGen.new()
	gen.generate()
	print("land ready ", Time.get_ticks_msec())
	for one in (BeyondWorldGen.CASTLES.keys() if castle == "all" else Array(castle.split(","))):
		await _shoot(gen, one, out, only, lit, own)
	OS.kill(OS.get_process_id())


func _shoot(gen: BeyondWorldGen, castle: String, out: String, only: PackedStringArray, lit: bool, own: Dictionary) -> void:
	root.disable_3d = true
	var info: Array = BeyondWorldGen.CASTLES[castle]
	var xz: Vector2 = info[0]
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day").duplicate()
	env.environment.volumetric_fog_enabled = false
	world.add_child(env)
	var night := "--night" in OS.get_cmdline_user_args()
	RenderingServer.global_shader_parameter_set(&"night_amount", 1.0 if night else 0.0)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.7, -info[2] + PI + 0.9, 0)
	sun.light_energy = 1.0
	sun.light_color = Color(1.0, 0.94, 0.84)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 260.0
	if night:
		sun.light_energy = 0.3
		sun.light_color = Color(0.5, 0.62, 1.0)
		env.environment.background_mode = Environment.BG_COLOR
		env.environment.background_color = Color(0.02, 0.03, 0.07)
		env.environment.fog_enabled = false
		env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.environment.ambient_light_color = Color(0.34, 0.42, 0.66)
		env.environment.ambient_light_energy = 0.4
	world.add_child(sun)
	# the hill
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 110
	var step := 4.0
	for j in n + 1:
		for i in n + 1:
			var x := xz.x + (i - n * 0.5) * step
			var z := xz.y + (j - n * 0.5) * step
			st.add_vertex(Vector3(x, gen.height_at(x, z), z))
	for j in n:
		for i in n:
			var k := j * (n + 1) + i
			for q: int in [k, k + 1, k + n + 1, k + 1, k + n + 2, k + n + 1]:
				st.add_index(q)
	st.generate_normals()
	var ground := MeshInstance3D.new()
	ground.mesh = st.commit()
	ground.material_override = ArtStyle.toon(Color(0.36, 0.42, 0.22))
	world.add_child(ground)
	var node := Node3D.new()
	node.name = castle.replace(" ", "")
	node.set_meta("landmark_name", castle)
	node.position = Vector3(xz.x, info[1], xz.y)
	node.rotation.y = info[2]
	world.add_child(node)
	if lit:
		SaveGame.extra["castle_secrets"] = {castle: {"lit": [0, 1, 2], "taken": false}}
	var t0 := Time.get_ticks_msec()
	await BeyondCastles.build(node, gen, BeyondLandmarks.castle_theme(castle, gen.biome_at(xz.x, xz.y)), 1234)
	print("built %s (%s) in %d ms" % [castle, node.get_meta("castle_theme"), Time.get_ticks_msec() - t0])
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var tris := 0
		for s in m.mesh.get_surface_count():
			var arr := m.mesh.surface_get_arrays(s)
			tris += ((arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() if arr[Mesh.ARRAY_INDEX] else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()) / 3
		if tris > 3000:
			print("  %s: %d surfaces, %d triangles" % [m.name, m.mesh.get_surface_count(), tris])
	var cam := Camera3D.new()
	cam.fov = 60.0
	cam.far = 4000.0
	world.add_child(cam)
	cam.current = true
	root.disable_3d = false
	if "--guards" in OS.get_cmdline_user_args():
		await _guards(node, castle, cam, gen, out)
		world.free()
		return
	var views := VIEWS.merged(own)
	for v: String in views:
		if not (own.has(v) or v in only or (only.is_empty() and own.is_empty())):
			continue
		cam.global_position = node.to_global(views[v][0])
		if own.has(v) or v in ["far", "front", "side", "back", "corner", "gate"]:
			cam.global_position.y = maxf(cam.global_position.y, gen.height_at(cam.global_position.x, cam.global_position.z) + 2.2)
		cam.look_at(node.to_global(views[v][1]))
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s_%s.png" % [out, node.name, v])
		print("saved ", v, " draws=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	world.free()


func _guards(node: Node3D, castle: String, cam: Camera3D, gen: BeyondWorldGen, out: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var c := node.global_position
	var spots: Array = node.get_meta("garrison_spots")
	var highs: Array = node.get_meta("garrison_high", [])
	var up: Array = []
	var low: Array = []
	for i in 3:
		await physics_frame
	for i in spots.size():
		var spot: Vector3 = RimLife.elbow_room(node, spots[i], c)
		if spot != spots[i]:
			print("guards: %d steps aside by %s" % [i, spot - spots[i]])
		var high: bool = highs[i] if i < highs.size() else spot.y > c.y + 3.0
		var m := Mob.create(RimLife.garrison_kind(castle, &"revenant_archer" if high else [&"revenant", &"revenant_shieldbearer"][i % 2]), 20)
		m.position = spot + Vector3(0, 0.1, 0)
		m.home = spot
		RimLife.post(m, c, high, rng)
		m.stay_put = true
		m.ground_height = gen.height_at
		node.get_parent().add_child(m)
		m._plate.scale = Vector3.ONE * 0.001
		(up if high else low).append(m)
	print("guards: %d high, %d low" % [up.size(), low.size()])
	root.disable_3d = true
	for i in 45:
		await process_frame
	root.disable_3d = false
	var n := 0
	for m: Mob in [up[0], up[up.size() / 2], low[0], low[low.size() / 2]]:
		var see := -Vector3(sin(m.post_yaw), 0, cos(m.post_yaw))
		var side := see.cross(Vector3.UP)
		var at := m.global_position
		for v: Array in [["beside", at + side * 4.6 + see * 1.6 + Vector3.UP * 1.9, at + Vector3.UP * 1.1], ["behind", at - see * 3.4 + side * 1.3 + Vector3.UP * 2.5, at + see * 9.0 + Vector3.UP * 0.4], ["outside", at + see * 15.0 + side * 7.0 + Vector3.UP * 1.0, at + Vector3.UP]]:
			cam.global_position = v[1]
			cam.look_at(v[2])
			for i in 2:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s_guard%d_%s.jpg" % [out, node.name, n, v[0]], 0.9)
		n += 1
