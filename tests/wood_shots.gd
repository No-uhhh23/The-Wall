extends SceneTree
## Close-ups of every kind of wood (town_surface.gdshader, planks pattern):
## board walls, floors, beams, posts, a sign, furniture, plus a boarded shed.
## Run: godot --audio-driver Dummy --path . --script res://tests/wood_shots.gd
## Saves PNGs to user://shots/wood_*.png. Needs a renderer, not --headless.

const Carving := preload("res://scripts/polish/carving.gd")
const KEYS := ["boards", "boards_grey", "boards_red", "floor", "timber", "wood", "wood_dark", "signboard"]

const SHOTS := {
	"wall": [Vector3(-0.8, 1.6, 7.5), Vector3(-0.8, 1.4, 0)],
	"close": [Vector3(-3.0, 1.5, 1.6), Vector3(-3.0, 1.2, 0)],
	"beams": [Vector3(-1.5, 1.4, 9.5), Vector3(-1.5, 1.4, 6)],
	"post": [Vector3(-3.3, 1.7, 7.3), Vector3(-4.0, 1.6, 6.0)],
	"sign": [Vector3(-1.2, 1.6, 7.6), Vector3(-1.5, 1.5, 6.2)],
	"signclose": [Vector3(12.25, 1.85, 11.1), Vector3(12.1, 1.8, 10)],
	"signpost": [Vector3(12.3, 1.9, 12.6), Vector3(12, 1.75, 10)],
	"floor": [Vector3(6.5, 2.2, 9.5), Vector3(6.5, 0.0, 6.5)],
	"shed": [Vector3(26, 2.0, 10), Vector3(22, 2.0, 2)],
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
	var tm := TownMesh.new()
	# a row of board walls, one per key
	for i in KEYS.size():
		tm.box(Vector3(-8.0 + i * 2.05, 1.5, 0), Vector3(2.0, 3.0, 0.1), KEYS[i], Vector3.ZERO, false)
	# beams and posts
	tm.box(Vector3(-4, 1.5, 6), Vector3(0.3, 3.0, 0.3), "timber", Vector3.ZERO, false)
	tm.box(Vector3(-1.5, 2.6, 6), Vector3(5.5, 0.3, 0.35), "timber", Vector3.ZERO, false)
	tm.box(Vector3(1, 1.5, 6), Vector3(0.25, 3.0, 0.25), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(-1.5, 0.9, 6), Vector3(1.8, 0.08, 0.9), "wood", Vector3.ZERO, false)
	tm.box(Vector3(-1.5, 1.6, 6.2), Vector3(1.6, 0.5, 0.06), "signboard", Vector3.ZERO, false)
	tm.cyl(Vector3(-3.0, 0, 6.8), 0.3, 0.9, "wood", 12)
	# floor
	tm.box(Vector3(6.5, 0.05, 6.5), Vector3(5.0, 0.1, 5.0), "floor", Vector3.ZERO, false)
	tm.commit(world, "Wood")
	Carving.post(world, Vector3(12, 0, 10), 0.0, "Greywater Run\nto Mirefen")
	await TownBuilding.build(world, {"name": "Shed", "pos": Vector3(22, 0, 2), "yaw": 0.0, "w": 8, "d": 7, "floors": 1, "kind": "shop", "goods": "goods",
		"title": "Grey Goose\nbows", "wall": "boards", "roof": "shingle_wood", "porch": true, "seed": 7})
	var cam := Camera3D.new()
	cam.fov = 60.0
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
		var p := "user://shots/wood_%s.png" % name
		img.save_png(p)
		print("saved ", ProjectSettings.globalize_path(p))
	quit()
