extends SceneTree
## Headless check of the Apothecary's start (GameFlow -> her gate in town, no
## climb) and her land: walk gate -> shop -> back door -> flower field.
##   godot --headless --audio-driver Dummy --path . --script res://tests/apothecary_test.gd
## Writes the save slot: run it with APPDATA pointed at a scratch folder.

var fails := 0


func ok(cond: bool, what: String) -> void:
	print("ok: " if cond else "FAIL: ", what)
	if not cond:
		fails += 1


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	load("res://scripts/ui/game_flow.gd").begin_new_game(self, "apothecary", "female")
	var main: Node = null
	var since := Time.get_ticks_msec()      # not a number of frames: without a picture thousands of them pass in seconds
	while Time.get_ticks_msec() - since < 180000:
		await process_frame
		if current_scene and current_scene.name == "Main" and current_scene.get("is_built"):
			main = current_scene
			break
	ok(main != null, "a new Apothecary game loads the town")
	if main == null:
		quit(1)
		return
	var home: Node3D = main.get_node_or_null("ApothecaryHome")
	ok(home != null and main.get_node_or_null("IntroDirector") == null, "her home is there and the intro is not")
	ok(load("res://scripts/ui/save_game.gd").intro_done, "the save says the intro is done")
	for i in 90:
		await physics_frame
	var p: CharacterBody3D = main.player
	ok(p.class_id == "apothecary" and p.sex == "female", "she is Lily")
	ok(p.global_position.distance_to(home.arrival) < 2.0 and p.is_on_floor(), "she stands at her gate %s" % p.global_position)
	ok(home.herb_spots.size() > 600, "%d plants in the field" % home.herb_spots.size())
	var space: PhysicsDirectSpaceState3D = main.get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(13.6, 1.6, 14.6)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(home.global_basis, home.field_middle + home.global_basis * Vector3(-4.1, 1.7, 0))
	var bad := []
	for h in space.intersect_shape(q, 32):
		if not h.collider is CharacterBody3D and not h.collider is Area3D and not home.is_ancestor_of(h.collider) and h.collider.name != "TerrainBody":
			bad.append(str(h.collider.get_path()))
	ok(bad.is_empty(), "nothing else stands in the field %s" % [bad])
	var site := main.find_child("CliffsideRow", true, false)
	for i in 600:      # the row goes up piece by piece
		if site == null or site.get_node_or_null("Plot_" + Homestead.PLOTS[3].id):
			break
		await create_timer(0.05).timeout
	ok(site == null or site.get_node_or_null("Plot_" + Homestead.PLOTS[3].id) != null, "the Oakshade plot is for sale again")
	for i in 600:   # the other keepers come out a moment after you arrive
		if get_nodes_in_group("merchants").size() > 3:
			break
		await physics_frame
	ok(main.get_node_or_null("Merchant_apothecary") == null and get_nodes_in_group("merchants").size() > 3, "no second Lily behind the counter")
	# Walk it: a body pushed along, the way the player moves.
	p.set_physics_process(false)
	for c in p.get_children():
		c.process_mode = Node.PROCESS_MODE_DISABLED
	var b: Vector3 = home.back_door
	var doors: Array = [home.rooms.get_node("FrontDoor"), home.rooms.get_node("BackDoor")]
	ok(not doors[0].is_open and not doors[1].is_open, "both her doors are shut")
	for d: TownDoor in doors:      # half open, the leaves stand clear of the wall on the side they were hung
		for a: Array in d._ajar:
			var half_way: Transform3D = (a[1] as Transform3D) * Transform3D(Basis(Vector3.UP, a[2] * 0.5), Vector3.ZERO)
			var across := Vector3(1 if half_way.origin.x < 0 else -1, 0, 0)
			ok((half_way.basis * across).z < -0.9, "%s of %s swings %s" % [a[0].name, d.name, "into the shop" if d == doors[0] else "out to the garden"])
	ok(p.collision_mask & TownDoor.LAYER != 0, "and solid to her")
	for leg: Array in [["through the front door", home.from_door(Vector3(0, 0, -1.2))], ["round the counter", home.from_door(Vector3(2.4, 0, -2.6))],
			["past it", b + home.global_basis * Vector3(2.4, 0, 2.0)], ["to the back door", b + home.global_basis * Vector3(0, 0, 1.2)], ["out to the field", home.field_middle],
			["back along the wall", home.to_global(Vector3(-0.5, 0, -5.0))], ["to the gate", home.to_global(Vector3(-8.4, 0, -5.2))], ["and out of it", home.to_global(Vector3(-8.4, 0, -2.2))]]:
		ok(await _walk(p, leg[1]), "walk %s" % leg[0])
		if leg[0] == "through the front door":
			ok(doors[0].is_open and doors[0].opened_by_player, "the front pair swung open for her")
			var leaf: Node3D = home.rooms.parts.DoorFrontL
			var wide: Transform3D = doors[0]._ajar[0][1]
			doors[0].close()
			for i in 240:
				await physics_frame
				if doors[0]._t <= 0.0:
					break
			ok(not doors[0].is_open and rad_to_deg(wide.basis.z.angle_to(leaf.transform.basis.z)) > 150.0, "and shuts behind her")
		elif leg[0] == "out to the field":
			ok(doors[1].is_open, "the back pair swung open for her")
		if leg[0] == "round the counter":
			await _upstairs(p, main)
	print("RESULT apothecary: %d failed" % fails)
	quit(1 if fails else 0)


## Up the stair along the right wall to her rooms, into the bedroom, and back down.
func _upstairs(p: CharacterBody3D, main: Node) -> void:
	var bld: Node3D = main.find_child("Apothecary", true, false)
	ok(bld != null, "the Apothecary building is there")
	if bld == null:
		return
	var hw := 9.5 / 2.0
	var x := hw - 0.35 - 0.7
	var start := p.global_position
	for leg: Array in [["to the foot of the stair", Vector3(x, 0, 3.4)], ["up the stair", Vector3(x, 4.0, -3.6)],
			["across the landing", Vector3(1.0, 4.0, -3.4)], ["through the bedroom door", Vector3(-2.0, 4.0, -3.0)],
			["round the foot of the bed", Vector3(-1.5, 4.0, 0.2)], ["to her bed", Vector3(-2.9, 4.0, 1.6)],
			["round the bed again", Vector3(-1.5, 4.0, 0.2)], ["back to the door", Vector3(-2.0, 4.0, -3.0)], ["back to the landing", Vector3(1.0, 4.0, -3.4)],
			["to the top step", Vector3(x, 4.0, -3.6)], ["down the stair", Vector3(x, 0, 3.4)]]:
		ok(await _walk(p, bld.to_global(leg[1])), "walk %s" % leg[0])
		if leg[0] == "to her bed":
			ok(p.global_position.y - bld.global_position.y > 3.5, "she is upstairs (y %.2f)" % (p.global_position.y - bld.global_position.y))
	ok(p.global_position.y - bld.global_position.y < 0.5, "and back down (y %.2f)" % (p.global_position.y - bld.global_position.y))
	ok(await _walk(p, start), "walk back into the shop")


func _walk(p: CharacterBody3D, to: Vector3) -> bool:
	for i in 400:
		var d := Vector2(to.x - p.global_position.x, to.z - p.global_position.z)
		if d.length() < 0.35:
			return true
		d = d.normalized() * 4.0
		p.set("move_intent", Vector3(d.x, 0, d.y))      # leaning on a shut door opens it (DoorKeeper)
		p.velocity = Vector3(d.x, p.velocity.y - 0.4 if not p.is_on_floor() else -0.5, d.y)
		p.move_and_slide()
		await physics_frame
	print("  stuck at ", p.global_position, " going to ", to)
	var b: Node3D = p.get_tree().root.find_child("Apothecary", true, false)
	if b:
		print("  local ", b.to_local(p.global_position), " wall normal ", p.get_last_slide_collision().get_normal() if p.get_last_slide_collision() else Vector3.ZERO, " ", p.get_last_slide_collision().get_collider() if p.get_last_slide_collision() else null)
	return false
