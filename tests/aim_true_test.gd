extends SceneTree
## What the crosshair covers is what gets hit: fires crossbow and bow at walls
## near and far, looking up, down and level, resting and aiming, over the
## shoulder and in first person, and measures how far from the middle of the
## screen each shot landed. (headless)

var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	_box(world, Vector3(0, -0.5, 0), Vector3(400, 1, 400))
	var p: CharacterBody3D = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	for i in 30:
		await physics_frame
	var pc := p.get_node("PlayerController")
	var pci := p.get_node("PlayerCombatInput")
	var cb := p.get_node("Combatant")
	var cam: Camera3D = pc.camera
	pci.set_physics_process(false)     # no captured mouse here: drive it by hand
	var settings: GDScript = load("res://scripts/ui/game_settings.gd")
	var was: bool = settings.get_value("aim_first_person")
	var weapon_data: GDScript = load("res://scripts/combat/weapon_data.gd")
	var worst := 0.0
	for dist: float in [5.0, 60.0]:
		var wall := _box(world, Vector3(0, 30, -dist - 0.5), Vector3(300, 80, 1))
		for kind: String in ["crossbow", "bow"]:
			cb.equip(weapon_data.make(kind))
			for mode: String in ["resting", "aiming", "first person"]:
				settings.set_value("aim_first_person", mode == "first person")
				for pitch: float in [-0.12, 0.0, 0.16]:
					for yaw: float in [0.0, 0.35]:
						cb.want_block = mode != "resting"
						pc._yaw = yaw
						pc._pitch = pitch
						for i in 24:
							pc._yaw = yaw
							pc._pitch = pitch
							await physics_frame
						cb.aim_point = pci._screen_aim_point()
						cb.loaded = true
						cb.state = 0
						var before := world.get_children()
						if kind == "crossbow":
							cb._fire_crossbow()
						else:
							cb.draw_amount = 1.0
							cb.hold_attack = false
							cb._tick_draw(0.001)
						var shot: Node3D
						for n in world.get_children():
							if not before.has(n) and n.get("velocity") != null and n.get("shooter") == p:
								shot = n
						if shot == null:
							print("FAIL no shot from ", kind)
							fails += 1
							continue
						var eye := cam.get_camera_transform()
						var at := shot.global_position
						var vel: Vector3 = shot.velocity
						while is_instance_valid(shot) and not shot._done:
							at = shot.global_position
							vel = shot.velocity
							await physics_frame
						# from the last step to the surface it met
						var q := PhysicsRayQueryParameters3D.create(at, at + vel.normalized() * (vel.length() / 60.0 + 0.5))
						q.exclude = [p.get_rid()]
						var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
						if hit:
							at = hit.position
						var l := eye.affine_inverse() * at
						var off := rad_to_deg(Vector2(l.x, l.y).length() / maxf(-l.z, 0.01))
						worst = maxf(worst, off)
						if off > 0.6:
							fails += 1
							print("FAIL %s %s, wall %.0f m, pitch %.2f yaw %.2f: %.2f deg off (%.2f right, %.2f up)" % [kind, mode, dist, pitch, yaw, off, l.x, l.y])
		wall.queue_free()
		await physics_frame
	settings.set_value("aim_first_person", was)
	print("aim: worst %.2f degrees from the crosshair, %d problem(s)" % [worst, fails])
	quit(1 if fails else 0)


func _box(world: Node3D, at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	s.shape = shape
	b.add_child(s)
	b.position = at
	world.add_child(b)
	return b
