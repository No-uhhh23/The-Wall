extends SceneTree
## The far landscape runs on underneath the town. Nowhere may it show through: over the
## whole plateau it has to lie well below whatever people walk on. The middle is left
## out of the far land (CliffVista._build_terrain_arrays), so what is checked is the
## band round it, and that nothing is missing outside that middle. About a minute.
##   LOAD_PACE=0 godot --headless --path . --script res://tests/under_town_test.gd

const CLEAR := 1.0      # metres between the two
const STEP := 1.0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	SaveGame.new_game("warrior", "male")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	change_scene_to_file("res://scenes/main.tscn")
	await create_timer(5.0).timeout
	var vista: CliffVista = current_scene.get_node("Vista")
	while not vista.is_built():
		await process_frame
	var far := _heights(vista)
	var space := vista.get_world_3d().direct_space_state
	var ground: TownGround = (current_scene.find_child("Town", true, false) as TownBuilder).ground
	var holes := _holes(vista, far)
	var bad := 0
	var looked := 0
	var least := INF
	for key: Vector2i in far:
		var at := Vector2(key) * STEP
		var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 1.0 + ground.height(at.x, at.y), at.y), Vector3(at.x, -30.0, at.y))
		var hit := space.intersect_ray(ray)
		if hit.is_empty():
			continue
		looked += 1
		var room: float = hit.position.y - float(far[key])
		least = minf(least, room)
		if room < CLEAR:
			bad += 1
			if bad <= 20:
				print("  far land %.2f m under the floor at %.0f, %.0f" % [room, at.x, at.y])
	print("  land checked x %.0f to %.0f, z %.0f to %.0f" % [_land().position.x, _land().end.x, _land().position.y, _land().end.y])
	print("under_town_test: %s, %d places looked at, %d too close, least room %.2f m, %d missing outside the middle" % ["PASS" if bad == 0 and looked > 12000 and holes == 0 else "FAILED", looked, bad, least, holes])
	OS.kill(OS.get_process_id())


## Places of the town with no far land under them, though they lie outside the left-out middle.
func _holes(vista: CliffVista, far: Dictionary) -> int:
	var land := _land()
	var n := 0
	for i in range(ceili(land.position.x), floori(land.end.x)):
		for j in range(ceili(land.position.y), floori(land.end.y)):
			var p := Vector2(i, j) - Vector2(vista.global_position.x, vista.global_position.z)
			var middle := absf(p.x) < vista.plateau_half_width - 16.0 and p.y < -11.0 and p.y > 16.0 - vista.plateau_depth
			if not middle and not far.has(Vector2i(i, j)):
				n += 1
	return n


func _land() -> Rect2:
	return Rect2(TownGround.X0 + 4, TownGround.Z0, TownGround.SX - 9, TownGround.SZ - 5)


## Height of the far land's own triangles at every whole metre of the town.
func _heights(vista: CliffVista) -> Dictionary:
	var arrays := vista._terrain.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var land := _land()
	var out := {}
	for t in range(0, idx.size(), 3):
		var a := vista.global_transform * v[idx[t]]
		var b := vista.global_transform * v[idx[t + 1]]
		var c := vista.global_transform * v[idx[t + 2]]
		var box := Rect2(a.x, a.z, 0, 0).expand(Vector2(b.x, b.z)).expand(Vector2(c.x, c.z))
		if not land.intersects(box, true):
			continue
		var pa := Vector2(a.x, a.z)
		var ab := Vector2(b.x, b.z) - pa
		var ac := Vector2(c.x, c.z) - pa
		var area := ab.cross(ac)
		if absf(area) < 0.0001:
			continue
		box = box.intersection(land)
		for i in range(ceili(box.position.x), floori(box.end.x) + 1):
			for j in range(ceili(box.position.y), floori(box.end.y) + 1):
				var p := Vector2(i, j) - pa
				var u := p.cross(ac) / area
				var w := ab.cross(p) / area
				if u >= -0.001 and w >= -0.001 and u + w <= 1.001:
					out[Vector2i(i, j)] = a.y + (b.y - a.y) * u + (c.y - a.y) * w
	return out
