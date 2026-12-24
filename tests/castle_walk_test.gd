extends SceneTree
## Walks a player-sized body through every castle on its own hill (headless,
## about a minute): in at the gate, up the grand stair into the hall, into the
## chapel, up the roof stair and over the bridge to the belvedere. Then the
## hidden weapon: the crypt is shut, three flames open it, the weapon is there,
## goes into the bag once and is remembered.
##   godot --headless --fixed-fps 60 --path . --script res://tests/castle_walk_test.gd [-- --castle=Duskhold]

const ROUTES := {
	"gate to throne": [Vector3(0, 0, -66), Vector3(0, 0, -27), Vector3(0, 0, -15), Vector3(0, 6, 4), Vector3(0, 6, 11), Vector3(0, 6, 34)],
	"chapel": [Vector3(-14, 6, 8), Vector3(-33, 6, 9), Vector3(-33, 6, 30)],
	"roof and belvedere": [Vector3(14, 6, 8), Vector3(25.9, 6, 9), Vector3(25.9, 20, 36), Vector3(30, 20, 35.4), Vector3(36, 20, 32.8), Vector3(38, 20, 30)],
	"keep's roof": [Vector3(25.9, 20.2, 36.5), Vector3(17, 20, 36.5), Vector3(17, 20, 18)],
}

var fails := 0
var checks := 0
var body: CharacterBody3D


func ok(cond: bool, what: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("FAIL: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--castle="):
			only = a.substr(9)
	var gen := BeyondWorldGen.new()
	gen.generate()
	body = CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.38
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	body.add_child(cs)
	body.floor_snap_length = 0.5
	root.add_child(body)
	var weapons := {}
	for castle: String in BeyondWorldGen.CASTLES:
		if only != "" and castle != only:
			continue
		SaveGame.extra.erase("castle_secrets")
		var node := await _raise(gen, castle)
		for r: String in ROUTES:
			var at := await _walk(node, ROUTES[r])
			var want: Vector3 = ROUTES[r][-1]
			ok(Vector2(at.x - want.x, at.z - want.z).length() < 1.0 and at.y > want.y - 1.0, "%s: %s stopped at %s, wanted %s" % [castle, r, at, want])
		await _secret(node, castle, weapons)
		node.free()
		await physics_frame
	print("castle_walk_test: %d checks, %d failed" % [checks, fails])
	OS.kill(OS.get_process_id())


func _raise(gen: BeyondWorldGen, castle: String) -> Node3D:
	var info: Array = BeyondWorldGen.CASTLES[castle]
	var node := Node3D.new()
	node.name = castle.replace(" ", "")
	node.set_meta("landmark_name", castle)
	node.position = Vector3(info[0].x, info[1], info[0].y)
	node.rotation.y = info[2]
	root.add_child(node)
	# the hill, as a height map at the terrain's own 2 m or so
	var hm := HeightMapShape3D.new()
	hm.map_width = 101
	hm.map_depth = 101
	var data := PackedFloat32Array()
	for j in 101:
		for i in 101:
			data.append((gen.height_at(info[0].x + (i - 50) * 2.0, info[0].y + (j - 50) * 2.0)) / 2.0)
	hm.map_data = data
	var hill := StaticBody3D.new()
	var hs := CollisionShape3D.new()
	hs.shape = hm
	hs.scale = Vector3.ONE * 2.0
	hill.add_child(hs)
	hill.top_level = true
	node.add_child(hill)
	hill.global_transform = Transform3D(Basis.IDENTITY, Vector3(info[0].x, 0, info[0].y))
	await BeyondCastles.build(node, gen, BeyondLandmarks.castle_theme(castle, gen.biome_at(info[0].x, info[0].y)), 1234)
	await physics_frame
	await physics_frame
	return node


func _walk(node: Node3D, route: Array) -> Vector3:
	body.global_position = node.to_global(route[0] + Vector3(0, 0.6, 0))
	body.velocity = Vector3.ZERO
	for leg in range(1, route.size()):
		var to: Vector3 = node.to_global(route[leg])
		for i in 500:
			var d := Vector3(to.x - body.global_position.x, 0, to.z - body.global_position.z)
			if d.length() < 0.4:
				break
			d = d.normalized() * 9.0
			body.velocity = Vector3(d.x, -1.0 if body.is_on_floor() else body.velocity.y - 0.5, d.z)
			body.move_and_slide()
			if i % 10 == 0:
				await physics_frame
	return node.to_local(body.global_position)


func _secret(node: Node3D, castle: String, weapons: Dictionary) -> void:
	var s := node.get_node("CastleSecret")
	var flames: Array = node.get_meta("wardflames")
	ok(flames.size() == 3, castle + ": three wardflames")
	var into := [Vector3(-18, 0, -4), Vector3(-18, 0, 5), Vector3(-18, 0, 11)]
	ok((await _walk(node, into)).z < 2.0, castle + ": the crypt is shut")
	# each flame can be reached: stand where the walls or the routes lead and look round it
	for f: Vector3 in flames:
		var near := false
		var space := body.get_world_3d().direct_space_state
		for k in 12:
			var p: Vector3 = f + Vector3(cos(k * TAU / 12), 0.0, sin(k * TAU / 12)) * 1.4
			var q := PhysicsRayQueryParameters3D.create(node.to_global(p + Vector3(0, 1.5, 0)), node.to_global(p + Vector3(0, -0.8, 0)))
			near = near or not space.intersect_ray(q).is_empty()
		ok(near, "%s: floor beside the wardflame at %s" % [castle, f])
	var id: String = s.WEAPONS[castle]
	ok(ItemCatalog.has_item(id) and ItemCatalog.get_item(id).get("hidden", false), castle + ": its weapon exists")
	ok(not weapons.has(id), castle + ": weapon is its own")
	weapons[id] = true
	ok(s.has_node("HiddenWeapon/Turn"), castle + ": weapon lies on the plinth")
	s._take(id)
	ok(not PlayerData.bag.any(func(e: Dictionary) -> bool: return String(e.id) == id), castle + ": not to be had through the wall")
	for i in 3:
		ok(not s.is_open(), castle + ": shut until the last flame")
		s._light_flame(i)
	ok(s.is_open(), castle + ": open")
	for i in 330:
		await physics_frame
	var at := await _walk(node, into)
	ok(at.z > 10.0, "%s: into the crypt, stopped at %s" % [castle, at])
	s._take(id)
	s._take(id)
	ok(PlayerData.bag.filter(func(e: Dictionary) -> bool: return String(e.id) == id).size() == 1, castle + ": one weapon in the bag")
	ok(SaveGame.extra["castle_secrets"][castle].taken and SaveGame.extra["castle_secrets"][castle].lit.size() == 3, castle + ": remembered")
