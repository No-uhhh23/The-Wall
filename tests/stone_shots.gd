extends SceneTree
## Every kind of stone side by side (town_surface.gdshader, sheets from
## tools/sculpt/stonework.py): walls standing on a floor of their own land,
## single blocks and round pieces before them. About a minute in the cloud:
##   xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/stone_shots.gd -- --out=/tmp/stone [town_close castle ...]

const Stones := preload("res://scripts/outpost/town/stones.gd")
## name -> [where from the row's origin the camera stands, what it looks at]
const VIEWS := {"row": [Vector3(6, 2.4, 9), Vector3(6, 0.9, 0)], "close": [Vector3(1.9, 1.65, 2.6), Vector3(2.8, 0.75, 0)], "floor": [Vector3(7.5, 1.7, 5.5), Vector3(8.5, 0.0, 2.2)]}
## name -> [materials' source, walls, floors, round pieces]
const ROWS := {
	"town": ["town", ["stone", "stone_warm", "ancient", "stone_big"], ["cobble", "ancient_slab", "flagstone", "bridge_cobble"], ["ancient_smooth", "ancient_statue", "boulder", "slab_stone"]],
	"castle": ["beyond", ["stone_sand", "stone_frost", "stone_black", "sandstone_red"], ["sand_floor", "floor_frost", "floor_black", "marble"], ["stone_sand_cut", "stone_frost_cut", "stone_black_cut", "sandstone_red_cut"]],
	"trim": ["beyond", ["trim_vale", "trim_badlands", "frieze_vale", "tracery_highlands"], ["sand_floor", "floor_frost", "floor_black", "marble"], ["trim_frost", "trim_ashen", "trim_mire", "trim_vale"]],
}


func _initialize() -> void:
	var out := "/tmp/stone"
	var only: Array[String] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		else:
			only.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	root.size = Vector2i(1280, 720)
	RenderingServer.render_loop_enabled = false
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var cam := Camera3D.new()
	cam.fov = 65.0
	world.add_child(cam)
	var z := 0.0
	var shots := []
	for name: String in ROWS:
		var row: Array = ROWS[name]
		var tm := TownMesh.new()
		if row[0] == "beyond":
			for key: String in row[1] + row[2] + row[3]:
				tm._mats_ready[key] = BeyondMats.get_mat(key)
		for i in 4:
			var x := i * 3.2 + 1.6
			tm.quad(Vector3(x - 1.6, 0, z), Vector3(x + 1.6, 0, z), Vector3(x + 1.6, 2.6, z), Vector3(x - 1.6, 2.6, z), row[1][i])
			tm.quad(Vector3(x - 1.6, 0, z + 5), Vector3(x + 1.6, 0, z + 5), Vector3(x + 1.6, 0, z), Vector3(x - 1.6, 0, z), row[2][i])
			Stones.block(tm, Vector3(x - 0.7, 0.35, z + 0.9), Vector3(1.0, 0.7, 0.6), (row[1][i] as String) + ("_cut" if name != "trim" else ""), Vector3(0, 12, 0), 4)
			tm.blob(Vector3(x + 0.6, 0.4, z + 0.9), Vector3(0.42, 0.42, 0.42), row[3][i], 20, 12)
		tm.commit(world, name)
		for v: String in VIEWS:
			shots.append([name + "_" + v, VIEWS[v][0] + Vector3(0, 0, z), VIEWS[v][1] + Vector3(0, 0, z)])
		z -= 40.0
	for i in 5:
		await process_frame
	for s: Array in shots:
		if not only.is_empty() and not s[0] in only:
			continue
		cam.global_position = s[1]
		cam.look_at(s[2])
		cam.make_current()
		await process_frame
		RenderingServer.force_draw(false)
		RenderingServer.force_draw(false)
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, s[0]], 0.92)
		print("saved %s/%s.jpg" % [out, s[0]])
	OS.kill(OS.get_process_id())   # a normal quit hangs for minutes in the cloud
