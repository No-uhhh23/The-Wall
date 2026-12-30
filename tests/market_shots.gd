extends SceneTree
## Pictures of Lantern Way and of who stands in each big store, with everybody in place. About 2 min.
##   LOAD_PACE=0 xvfb-run -a -s "-screen 0 1280x720x24" godot --rendering-driver opengl3 --audio-driver Dummy \
##     --resolution 1280x720 --path . --script res://tests/market_shots.gd -- --out=DIR [names of buildings or "street"]

var cam: Camera3D
var out := "user://shots"


func _initialize() -> void:
	RenderingServer.render_loop_enabled = false
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		else:
			only.append(a)
	DirAccess.make_dir_recursive_absolute(out)
	await process_frame
	SaveGame.new_game("metal", "male")
	SaveGame.intro_done = true
	var world: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var om: OutpostMerchants
	for i in 900:
		await process_frame
		om = world.get_node_or_null("OutpostMerchants")
		if om and om.stands.size() >= ShopCatalog.FOLK.size() + 5:
			break
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	for l in root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	world.get_node("Player").visible = false
	om.set_process(false)
	WorldTime.frozen = true
	for w in world.find_children("*", "Node3D", true, false):
		if w is TheWall:
			(w as TheWall).finish_now()
	cam = Camera3D.new()
	cam.far = 30000.0
	cam.near = 0.05
	cam.fov = 75.0
	world.add_child(cam)
	cam.make_current()
	ArtStyle.add_post(cam)
	var town: TownBuilder = om._find_town()
	if only.is_empty() or "street" in only:
		for st: Dictionary in om.stands:
			if st.shop.has("stall") and not is_instance_valid(st.body):
				st.body = om._spawn(st)
		for s in [8, 30, 52, 74, 96]:
			for way: int in [1, -1]:
				var a: Vector2 = town.road_point("lantern_way", s).p
				var b: Vector2 = town.road_point("lantern_way", s + 14 * way).p
				await _shot("street_%d%s" % [s, "n" if way > 0 else "s"], Vector3(a.x, town._gy(a.x, a.y) + 1.9, a.y), Vector3(b.x, town._gy(b.x, b.y) + 1.4, b.y))
	for b: Dictionary in town.buildings:
		var name := String(b.node.name)
		var here := om.stands.filter(func(s: Dictionary) -> bool: return s.shop.get("building", "") == name)
		if here.is_empty() or not (only.is_empty() or name in only):
			continue
		for st: Dictionary in here:
			if not is_instance_valid(st.body):
				st.body = om._spawn(st)
		var x: Transform3D = b.node.global_transform
		var door: Vector3 = x.affine_inverse() * (b.door as Vector3)
		var up := 1.6 if name == "Runesmith" else 0.0      # (the ground before it climbs)
		await _shot(name + "_front", x * Vector3(-3.2, 1.9 + up, door.z + 7.4 - up), x * Vector3(0.3, 2.5, 0))
		await _shot(name + "_in", x * Vector3(0, 1.8, door.z - 1.7), x * Vector3(0, 1.1, -1.0))
		await _shot(name + "_back", x * Vector3(1.0, 2.0, -0.3), x * Vector3(0, 1.0, door.z - 1.2))
	print("done")
	OS.kill(OS.get_process_id())


func _shot(name: String, from: Vector3, to: Vector3) -> void:
	cam.look_at_from_position(from, to)
	for i in 3:
		await process_frame
	RenderingServer.force_draw(false)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, name], 0.88)
