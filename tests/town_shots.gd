extends SceneTree
## Renders views of the outpost town (needs a renderer, not --headless).
## Run: godot --audio-driver Dummy --path . --script res://tests/town_shots.gd [-- name1,name2]
## Saves PNGs to user://shots/town_*.png.

const SHOTS := {
	# name: [eye, look-at]
	"aerial": [Vector3(0, 150, 95), Vector3(0, 0, -80)],
	"aerial_west": [Vector3(-60, 90, 40), Vector3(-130, 0, -80)],
	"aerial_east": [Vector3(60, 90, 40), Vector3(130, 0, -80)],
	"market": [Vector3(-3, 2.2, 30), Vector3(6, 2.0, -10)],
	"market_mid": [Vector3(8, 2.0, -12), Vector3(0, 2.5, -55)],
	"plaza": [Vector3(-2, 2.6, -70), Vector3(0, 3.5, -105)],
	"heart_tree": [Vector3(10, 3.0, -82), Vector3(-12, 6.0, -98)],
	"inn_front": [Vector3(10, 2.2, -105), Vector3(34, 5.0, -124)],
	"stream": [Vector3(96, 2.0, -30), Vector3(110, 0.5, -50)],
	"moonwell": [Vector3(55, 3.0, -160), Vector3(68, 1.0, -178)],
	"forge": [Vector3(-60, 2.0, -40), Vector3(-40, 2.0, -58)],
	"cliff": [Vector3(-40, 2.0, 18), Vector3(40, 3.0, 30)],
	"duel": [Vector3(-40, 4.0, -95), Vector3(-58, 1.0, -112)],
	"duel_seats": [Vector3(-46, 1.8, -103), Vector3(-62, 0.8, -94)],
}

var cam: Camera3D


func _initialize() -> void:
	var world: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(world)
	cam = Camera3D.new()
	cam.fov = 70.0
	cam.far = 4000.0
	world.add_child(cam)
	for i in 30:
		await process_frame
	var player := world.get_node_or_null("Player")
	if player:
		player.process_mode = Node.PROCESS_MODE_DISABLED
		player.visible = false
	var pc := world.find_child("Camera3D", true, false) as Camera3D
	if pc and pc.has_node("PainterlyPost"):
		pc.get_node("PainterlyPost").reparent(cam, false)
	DirAccess.make_dir_recursive_absolute("user://shots")
	var only: Array = []
	for a in OS.get_cmdline_user_args():
		only.append_array(a.split(","))
	var shots := SHOTS.duplicate()
	var town := world.find_child("Town", true, false) as TownBuilder
	if town:
		for nm in ["LastHearthInn", "Cottage03", "Emberforge", "LootExchange", "Apothecary"]:
			var b := town.building_named(nm)
			if b.is_empty():
				continue
			var n: Node3D = b.node
			var door: Vector3 = b.door
			var inside := n.global_transform * Vector3(0, 1.7, 0)
			var back := n.global_transform * Vector3(0, 1.2, -3)
			var eye_in := door.lerp(inside, 0.65)
			eye_in.y = n.global_position.y + 1.7
			shots["in_" + nm] = [eye_in, back]
		var inn := town.building_named("LastHearthInn")
		if not inn.is_empty() and inn.markers.has("FirstNightBed"):
			var bed: Vector3 = inn.markers["FirstNightBed"]
			var rd: Vector3 = inn.markers["FirstNightRoomDoor"]
			shots["in_first_night_room"] = [rd + Vector3(0, 1.7, 0), bed + Vector3(0, 0.4, 0)]
	for name in shots:
		if not only.is_empty() and not (name in only):
			continue
		var eye: Vector3 = shots[name][0]
		var at: Vector3 = shots[name][1]
		if town and not name.begins_with("in_") and not name.begins_with("aerial"):
			eye.y += town.ground.height(eye.x, eye.z)
			at.y += town.ground.height(at.x, at.z)
		cam.make_current()
		cam.global_position = eye
		cam.look_at(at)
		for i in 6:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		var p := "user://shots/town_%s.png" % name
		img.save_png(p)
		print("saved ", ProjectSettings.globalize_path(p))
	quit()
