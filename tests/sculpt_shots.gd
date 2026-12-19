extends SceneTree
## Portraits of the sculpts in models/beyond, alone under a sky, in seconds. Needs a renderer:
##   godot --path . --audio-driver Dummy --windowed --position 12000,12000 --script res://tests/sculpt_shots.gd -- --out=<dir> [--only=giant_head]

const M := preload("res://scripts/beyond/beyond_monuments.gd")
var out := "user://shots"
var only := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.substr(6)
		if a.begins_with("--only="):
			only = a.substr(7)
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	var sky := Sky.new()
	sky.sky_material = ProceduralSkyMaterial.new()
	env.sky = sky
	env.background_mode = Environment.BG_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	we.environment = env
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -140, 0)
	sun.shadow_enabled = true
	sun.light_energy = 1.2
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 40.0
	root.add_child(cam)
	# name -> [size, material, how far below the ground]
	var all := {"giant_head": [11.0, M.stone_material(true)], "giant_hand": [9.0, M.stone_material()], "giant_sword": [8.0, M.iron_material()],
		"giant_hammer": [5.0, M.iron_material()], "giant_anvil": [6.0, M.iron_material()], "ice_fall": [11.0, M.ice_material()],
		"skull": [13.5, M.bone_material()], "rib": [26.0, M.bone_material()]}
	for k: String in all:
		if only != "" and not k in only.split(","):
			continue
		var mi := MeshInstance3D.new()
		mi.mesh = load(M.DIR % k)
		mi.material_override = all[k][1]
		mi.scale = Vector3.ONE * float(all[k][0])
		root.add_child(mi)
		var box := mi.mesh.get_aabb()
		mi.position.y = -box.position.y * mi.scale.y * 0.9
		var mid := mi.transform * box.get_center()
		var far := box.size.length() * mi.scale.x * 1.15
		for v: Array in [["a", Vector3(0.45, 0.12, -1.0)], ["b", Vector3(-1.0, 0.35, 0.25)]]:
			cam.position = mid + (v[1] as Vector3).normalized() * far
			cam.look_at(mid)
			for i in 12:
				await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s_%s.jpg" % [out, k, v[0]], 0.9)
		print("SHOT %s  %d triangles" % [k, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		mi.queue_free()
	quit()
