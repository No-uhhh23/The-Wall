extends SceneTree
## Close-up renders of a few town buildings on their own (fast: no full town).
## Run: godot --audio-driver Dummy --path . --script res://tests/building_detail_shots.gd [-- name1,name2]
## Saves PNGs to user://shots/bld_*.png. Needs a renderer, not --headless.

const SPECS := [
	{"name": "Inn", "pos": Vector3(0, 0, 0), "yaw": 0.0, "w": 14, "d": 11, "floors": 3, "kind": "inn", "stairs": true, "title": "The Last Hearth\ninn & lodging",
		"wall": "stone", "upper": "plaster", "roof": "shingle_red", "turret": -1, "porch": true, "ivy": true},
	{"name": "Bakery", "pos": Vector3(-24, 0, 0), "yaw": 0.0, "w": 9, "d": 7.5, "floors": 2, "kind": "bakery", "title": "Crust & Crumb\nbakery",
		"wall": "stone_warm", "upper": "plaster_ochre", "roof": "thatch", "porch": true, "ivy": true},
	{"name": "Forge", "pos": Vector3(22, 0, 0), "yaw": 0.0, "w": 11, "d": 9, "floors": 1, "h1": 4.6, "kind": "smithy", "title": "Emberforge\nblades & hammers forged",
		"wall": "stone_dark", "roof": "slate", "porch": true},
	{"name": "Cottage", "pos": Vector3(-44, 0, 2), "yaw": 0.0, "w": 8, "d": 7, "floors": 2, "kind": "home", "title": "",
		"wall": "plaster_rose", "upper": "plaster_sky", "roof": "shingle_blue", "turret": 0},
	{"name": "Shed", "pos": Vector3(42, 0, 2), "yaw": 0.0, "w": 8, "d": 7, "floors": 1, "kind": "shop", "goods": "goods", "title": "Grey Goose\nbows",
		"wall": "boards", "roof": "shingle_wood", "porch": true},
	{"name": "Tower", "pos": Vector3(60, 0, -4), "yaw": 0.0, "w": 5.5, "round": true, "floors": 4, "h1": 4.0, "hu": 3.4, "kind": "cartographer",
		"title": "Cartographer", "wall": "stone", "roof": "shingle_blue"},
]

const SHOTS := {
	"street": [Vector3(-8, 4.0, 26), Vector3(4, 4.0, 0)],
	"inn": [Vector3(4, 2.0, 13), Vector3(0, 4.0, 0)],
	"inn_wall": [Vector3(-3.5, 1.8, 8.5), Vector3(-5.5, 1.6, 5.4)],
	"bakery": [Vector3(-22, 2.0, 12), Vector3(-24, 3.5, 0)],
	"forge": [Vector3(20, 2.0, 13), Vector3(22, 2.5, 0)],
	"cottage": [Vector3(-38, 2.0, 12), Vector3(-44, 3.5, 2)],
	"roofs": [Vector3(10, 16, 22), Vector3(4, 7, 0)],
	"shed": [Vector3(46, 1.8, 10), Vector3(42, 2.0, 2)],
	"tower": [Vector3(54, 3, 12), Vector3(60, 7, -4)],
}


func _initialize() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	world.add_child(env)
	var sun: Node3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	world.add_child(sun)
	var ground := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(400, 400)
	ground.mesh = pm
	ground.material_override = TownMats.get_mat("cobble")
	world.add_child(ground)
	var t0 := Time.get_ticks_msec()
	for s in SPECS:
		var d: Dictionary = s.duplicate()
		d.seed = hash(d.name)
		await TownBuilding.build(world, d)
	print("buildings: %d ms" % (Time.get_ticks_msec() - t0))
	var cam := Camera3D.new()
	cam.fov = 70.0
	world.add_child(cam)
	ArtStyle.add_post(cam)
	DirAccess.make_dir_recursive_absolute("user://shots")
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		only.append_array(a.split(","))
	for i in 4:
		await process_frame
	for name in SHOTS:
		if not only.is_empty() and not (name in only):
			continue
		cam.make_current()
		cam.global_position = SHOTS[name][0]
		cam.look_at(SHOTS[name][1])
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var p := "user://shots/bld_%s.png" % name
		img.save_png(p)
		print("saved ", ProjectSettings.globalize_path(p))
	quit()
