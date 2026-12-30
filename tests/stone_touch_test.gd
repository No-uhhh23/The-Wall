extends SceneTree
## The stone that fell off the Wall: a hero who lays a hand on it really does, on the place that hands have worn,
## and can walk again afterwards. Tall and small.
##   godot --headless --path . --script res://tests/stone_touch_test.gd

var bad := 0


func ok(good: bool, what: String) -> void:
	print("ok    " if good else "FAIL  ", what)
	bad += int(not good)


func _initialize() -> void:
	await process_frame
	var hosts_script := GDScript.new()      # the hosts, without their town
	hosts_script.source_code = "extends OutpostHosts\nfunc _ready() -> void: pass\nfunc _process(_d: float) -> void: pass\nfunc _physics_process(_d: float) -> void: pass\nfunc spot(_n: String) -> Vector3: return Vector3.ZERO\nfunc town() -> TownBuilder: return null\n"
	hosts_script.reload()
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(60, 1, 60)
	ground.add_child(shape)
	ground.position.y = -0.5
	world.add_child(ground)
	var props = load("res://scripts/intro/tour_props.gd").new()
	props.hosts = hosts_script.new()
	world.add_child(props)
	await physics_frame
	await physics_frame
	props._wall_stone()
	ok(props.stone_at.is_finite(), "the stone found its place")
	for who: Array in [["water", "male"], ["water", "female"], ["shadow", "male"], ["apothecary", "female"]]:
		PlayerChoice.class_id = who[0]
		PlayerChoice.sex = who[1]
		var p = load("res://scenes/characters/player.tscn").instantiate()
		world.add_child(p)
		p.global_position = Vector3(0.6, 0.1, 1.6)
		for i in 30:
			await physics_frame
		props.lay_a_hand(p)
		var driver = p.look.get_driver()
		var nearest := INF
		for i in 330:
			await physics_frame
			if driver._touch_w > 0.9:
				var hand: Node3D = p.look.get_slot("hand_r")
				var palm: Vector3 = hand.global_position - hand.global_basis.orthonormalized().y * 0.075 * p.look.scale.y
				nearest = minf(nearest, palm.distance_to(props._worn))
		ok(nearest < 0.08, "%s %s: the palm comes to %.3f m from the worn place" % [who[0], who[1], nearest])
		ok(driver._touch_w < 0.05 and p.get_node("PlayerController").is_physics_processing(), "...and lets go of it, the keys work again")
		p.queue_free()
		await physics_frame
	print("RESULT %d failed" % bad)
	OS.kill(OS.get_process_id())
