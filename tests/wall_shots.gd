extends SceneTree
## Renders the Wall from the places a player will see it.
## Run (needs a renderer): godot --audio-driver Dummy --path . --script res://tests/wall_shots.gd [-- --only=name,name] [--time=secs]
## Saves PNGs to user://shots/wall_*.png. Also checks the face, collision
## and that all 16 shaft mouths stay open.

var cam: Camera3D

const SHOTS := {
	# name: [eye, yaw (0 = north, + = right), pitch]
	"arrival": [Vector3(0, 1.7, 30), 0.0, 14.0],
	"town": [Vector3(30, 1.7, -60), -8.0, 24.0],
	"ring_road": [Vector3(-20, 1.7, -186), 5.0, 38.0],
	"maw": [Vector3(-16, 1.7, -282), 0.0, 22.0],
	"look_up": [Vector3(-16, 1.7, -291), 0.0, 68.0],
	"skull": [Vector3(-150, 330, -40), 0.0, 8.0],
	"far": [Vector3(0, 40, 40), 0.0, 36.0],
	"crest": [Vector3(-300, 650, 300), 20.0, 18.0],
	"aerial": [Vector3(120, 160, 260), -12.0, 12.0],
	"cliff_side": [Vector3(250, 1.7, 30), -38.0, 18.0],
	"beast": [Vector3(-120, 60, -200), 0.0, 48.0],
	"face_close": [Vector3(70, 1.7, -268), 10.0, 34.0],
	"face_mid": [Vector3(-60, 110, -215), 15.0, 12.0],
}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var only: PackedStringArray = []
	var settle := 1.0
	for a in args:
		if a.begins_with("--only="):
			only = a.substr(7).split(",")
		if a.begins_with("--time="):
			settle = float(a.substr(7))
	var world: Node3D = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 30000.0
	world.add_child(cam)
	await process_frame
	var pl := world.get_node_or_null("Player")
	if pl:
		pl.process_mode = Node.PROCESS_MODE_DISABLED
		pl.visible = false
	var hud := world.get_node_or_null("HUD")
	if hud:
		hud.visible = false
	await process_frame
	var walls := world.find_children("*", "Node3D", true, false).filter(func(n): return n is TheWall)
	if walls.is_empty():
		push_error("no TheWall in main.tscn"); quit(1); return
	var wall: TheWall = walls[0]
	var t0 := Time.get_ticks_msec()
	wall.finish_now()
	print("wall face built in %d ms" % (Time.get_ticks_msec() - t0))
	var ok := _checks(world, wall)
	var night := "--night" in args
	if night:
		TheWall.apply_night_preview(world)
	await create_timer(settle).timeout
	DirAccess.make_dir_recursive_absolute("user://shots")
	for name in SHOTS:
		if only.size() > 0 and not name in only:
			continue
		var s: Array = SHOTS[name]
		cam.make_current()
		cam.global_position = s[0]
		cam.rotation = Vector3(deg_to_rad(s[2]), deg_to_rad(-s[1]), 0)
		if "--strike" in args:
			var storm := wall.get_node_or_null("Storm")
			if storm:
				storm.call("strike")
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var p := "user://shots/wall_%s%s.png" % [name, "_night" if night else ""]
		img.save_png(p)
		print("saved ", ProjectSettings.globalize_path(p))
	quit(0 if ok else 1)


func _checks(world: Node3D, wall: TheWall) -> bool:
	var ok := true
	var face := wall.get_node_or_null("Face")
	if face == null:
		push_error("FAIL: face mesh missing"); ok = false
	# Every shaft mouth must be open: ray from in front of the mouth into the
	# tunnel must reach the entrance area, not the face.
	var space := world.get_world_3d().direct_space_state
	for e in world.get_tree().get_nodes_in_group("shafts"):
		var a: Vector3 = (e as Node3D).global_position
		var from := Vector3(a.x, 3.0, -285.0)
		var q := PhysicsRayQueryParameters3D.create(from, Vector3(a.x, 3.0, a.z))
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			push_error("FAIL: shaft at x=%.0f blocked by %s at %s" % [a.x, hit.collider, hit.position]); ok = false
	# The face must be solid between mouths.
	var xs: PackedFloat32Array = wall.shaft_xs
	for i in xs.size() - 1:
		var mx := (xs[i] + xs[i + 1]) * 0.5
		var q := PhysicsRayQueryParameters3D.create(Vector3(mx, 6.0, -285.0), Vector3(mx, 6.0, -330.0))
		if space.intersect_ray(q).is_empty():
			push_error("FAIL: no rock between shafts at x=%.0f" % mx); ok = false
	print("wall checks: ", "OK" if ok else "FAILED")
	return ok
