extends SceneTree
## Headless check of the ranged aiming camera: right mouse with a bow zooms in
## (narrower FOV, slower mouse, camera pulled to the shoulder), first-person
## mode moves the camera into the eyes and hides the head from view (shadow
## only), and letting go puts everything back.
## Run: godot --headless --path . --script res://tests/aim_camera_test.gd

var fails := 0


func _check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	Controls.apply()
	var world := Node3D.new()
	root.add_child(world)
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(200, 1, 200)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	world.add_child(floor_body)

	var p: Adventurer = load("res://scenes/characters/player.tscn").instantiate()
	world.add_child(p)
	for i in 30:
		await physics_frame
	var pc := p.get_node("PlayerController")
	var pci := p.get_node("PlayerCombatInput")
	var cb: Combatant = p.get_node("Combatant")
	var cam: Camera3D = p.find_child("Camera3D", true, false)
	var arm: SpringArm3D = p.find_child("SpringArm3D", true, false)
	cb.equip(WeaponData.make("bow"))
	# Drive the aim camera by hand: headless has no captured mouse, so stop
	# the input node from clearing want_block every tick.
	pci.set_physics_process(false)
	pci.set_process(false)
	var was_fp: bool = GameSettings.get_value("aim_first_person")
	var base_fov := float(GameSettings.get_value("fov"))
	var rest_arm: float = pci._arm_length * pci.REST_ARM_K

	GameSettings.set_value("aim_first_person", false)
	cb.want_block = true
	for i in 60:
		pci._update_aim_camera(1.0 / 60.0)
	_check(cam.fov < base_fov - 10.0, "aiming zooms in (fov %.1f from %.1f)" % [cam.fov, base_fov])
	_check(pc.aim_sens_scale < 0.8, "mouse slows while zoomed (x%.2f)" % pc.aim_sens_scale)
	_check(arm.spring_length < rest_arm * 0.7 and arm.spring_length > 0.5, "camera pulls to the shoulder (%.2f m)" % arm.spring_length)
	_check(pc.eye_blend < 0.01, "shoulder mode stays third person")
	_check(pc.max_pitch_deg >= 60.0, "can aim higher while aiming (%.0f deg)" % pc.max_pitch_deg)

	GameSettings.set_value("aim_first_person", true)
	for i in 60:
		pci._update_aim_camera(1.0 / 60.0)
	await process_frame
	await process_frame
	_check(pc.eye_blend > 0.99, "first person blends fully into the eyes")
	_check(arm.spring_length < 0.05, "spring arm collapses (%.3f m)" % arm.spring_length)
	var head: Node3D = p.look.get_slot("head")
	var head_geo := head.find_children("*", "GeometryInstance3D", true, false)
	var all_shadow := not head_geo.is_empty()
	for g in head_geo:
		all_shadow = all_shadow and (g as GeometryInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_check(all_shadow, "head drops out of view, keeps its shadow (%d meshes)" % head_geo.size())
	var gap := cam.global_position.distance_to(head.global_position)
	_check(gap < 0.35, "camera sits at the eyes (%.2f m from the head bone)" % gap)

	cb.want_block = false
	for i in 90:
		pci._update_aim_camera(1.0 / 60.0)
	await process_frame
	_check(absf(cam.fov - base_fov) < 0.5, "fov returns (%.1f)" % cam.fov)
	_check(pc.eye_blend < 0.01 and arm.spring_length > rest_arm * 0.9, "camera returns behind (%.2f m)" % arm.spring_length)
	var restored := true
	for g in head_geo:
		restored = restored and (g as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	_check(restored, "head visible again")
	_check(is_equal_approx(pc.aim_sens_scale, 1.0) or pc.aim_sens_scale > 0.97, "mouse speed back to normal")

	# A sword never zooms.
	cb.equip(WeaponData.make("sword"))
	cb.want_block = true
	for i in 60:
		pci._update_aim_camera(1.0 / 60.0)
	_check(absf(cam.fov - base_fov) < 0.5, "blocking with a sword does not zoom")
	_check(InputMap.has_action("aim_view"), "V aim-view action exists")

	GameSettings.set_value("aim_first_person", was_fp)
	print("aim camera: %d failure(s)" % fails)
	quit(1 if fails > 0 else 0)
