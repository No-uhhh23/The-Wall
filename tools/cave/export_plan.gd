extends SceneTree
## Writes down where everything in the cave has to be (halls, tunnels, doorways,
## walkable floor, the crack), for the modeller in tools/cave.
## Run: godot --headless --path . --script res://tools/cave/export_plan.gd -- /tmp/cave

const STEP := 0.5
const X0 := -145.0
const Z0 := -665.0
const NX := 581
const NZ := 741      # to z -295


func _initialize() -> void:
	var out: String = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(out)
	var shape := WallShape.new()
	shape.fissure_x = OutpostBuilder.FISSURE_X
	shape.fissure_hw0 = WallCavern.HW0
	shape.fissure_top = WallCavern.TOP
	var ob := OutpostBuilder.new()
	var spawns: Array = ob._spawns_by_level()
	ob.free()
	var cave := WallCavern.new()
	cave.plan(OutpostBuilder.FISSURE_X, shape, spawns.size())
	var v := func(p: Vector3) -> Array: return [p.x, p.y, p.z]
	var d := {"fx": cave.fx, "face_z": WallCavern.FACE_Z, "crack_end": WallCavern.CRACK_END, "top": WallCavern.TOP}
	d.centre = range(0, 101).map(func(y: int) -> float: return shape.fissure_centre(y))
	d.half = range(0, 101).map(func(y: int) -> float: return shape.fissure_half(y))
	d.rooms = WallCavern.ROOMS.map(func(r: Array) -> Array: return [v.call(r[0]), v.call(r[1])])
	d.caps = cave._caps.map(func(c: Array) -> Array: return [v.call(c[0]), v.call(c[1]), c[2]])
	d.columns = WallCavern.COLUMNS
	d.tunnels = []
	for k: Vector2i in cave.tunnels:
		d.tunnels.append([k.x, k.y, Array(cave.tunnels[k]).map(v)])
	d.doors = []
	for i in cave._door_spots.size():
		var region := ShaftGate.region_for_spawn(spawns[i])
		var g: Color = ShaftGate.STYLES[region].glow
		d.doors.append({"p": v.call(cave._door_spots[i][0]), "out": v.call(cave._door_spots[i][1]), "room": cave.door_rooms[i], "region": region, "glow": [g.r, g.g, g.b]})
	d.floor = [X0, Z0, STEP, NX, NZ]
	var fl := PackedFloat32Array()
	for j in NZ:
		for i in NX:
			fl.append(cave.floor_y(X0 + i * STEP, Z0 + j * STEP))
	# the crack's own roughness, so the new rock meets the old at the mouth
	var no := PackedFloat32Array()
	d.noise = [-22.0, -4.0, -340.0, 1.0, 45, 105, 45]
	for k in 45:
		for j in 105:
			for i in 45:
				var p := Vector3(-22.0 + i, -4.0 + j, -340.0 + k)
				no.append(cave._noise.get_noise_3d(p.x, p.y * 1.4, p.z))
	FileAccess.open(out + "/plan.json", FileAccess.WRITE).store_string(JSON.stringify(d))
	FileAccess.open(out + "/floor.f32", FileAccess.WRITE).store_buffer(fl.to_byte_array())
	FileAccess.open(out + "/noise.f32", FileAccess.WRITE).store_buffer(no.to_byte_array())
	print("doors ", d.doors.size())
	cave.free()
	OS.kill(OS.get_process_id())
