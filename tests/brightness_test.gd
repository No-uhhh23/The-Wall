extends SceneTree
## The Brightness setting reaches whatever environment the picture is drawn with,
## leaves nothing behind at 1.0, and survives a restart; the night's contrast and
## the moon's shadows ease off while noon stays as the scene made it.
##   godot --headless --path . --script res://tests/brightness_test.gd

var _bad := 0


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("ok   " if ok else "FAIL ") + what)
	_bad += 0 if ok else 1


func _drawn() -> void:
	for i in 3:
		await process_frame
	RenderingServer.force_draw(false)      # no window here, so nothing is drawn by itself


func _run() -> void:
	var place := Node3D.new()
	root.add_child(place)
	var we := WorldEnvironment.new()
	we.environment = load("res://art/lighting/env_outpost_day.tres").duplicate()
	place.add_child(we)
	var sun := DirectionalLight3D.new()
	place.add_child(sun)
	var cam := Camera3D.new()
	place.add_child(cam)
	cam.current = true
	var town := we.environment
	GameSettings.load_and_apply()
	GameSettings.set_value("brightness", 1.0)
	await _drawn()
	_check(town.adjustment_color_correction == null, "no curve at 100 %")

	GameSettings.set_value("brightness", 1.3)
	await _drawn()
	var lut := town.adjustment_color_correction
	_check(lut != null, "the place's environment has the curve")
	var im: Image = lut.get_image()
	_check(im.get_pixel(0, 0).r == 0.0 and im.get_pixel(255, 0).r == 1.0, "black stays black, white white")
	_check(im.get_pixel(40, 0).r > 45.0 / 255.0, "what is dark gets lighter (%.0f of 255 from 40)" % (im.get_pixel(40, 0).r * 255.0))

	# A cave: the camera's own air, copied from the place's, curve and all.
	var cave: Environment = town.duplicate()
	cam.environment = cave
	GameSettings.set_value("brightness", 0.9)
	await _drawn()
	_check(cave.adjustment_color_correction != null and cave.adjustment_color_correction != lut, "the camera's own environment follows the slider")
	# A fight: another environment under the place, without adjustments.
	var plain := Environment.new()
	cam.environment = null
	we.environment = plain
	await _drawn()
	_check(plain.adjustment_enabled and plain.adjustment_color_correction != null, "an environment without adjustments too")
	GameSettings.set_value("brightness", 1.0)
	await _drawn()
	_check(not plain.adjustment_enabled and plain.adjustment_color_correction == null, "and it is as it was at 100 %")
	we.environment = town
	await _drawn()
	_check(town.adjustment_color_correction == null and town.adjustment_enabled, "back in the first place: no curve left over")
	cam.environment = cave
	await _drawn()
	_check(cave.adjustment_color_correction == null, "nor in the cave")
	cam.environment = null

	# Kept over a restart: written, forgotten, read again.
	GameSettings.set_value("brightness", 1.2)
	GameSettings.save()
	GameSettings.reset_to_defaults()
	await _drawn()
	_check(town.adjustment_color_correction == null, "defaults put it back")
	GameSettings.load_and_apply()
	await _drawn()
	_check(is_equal_approx(GameSettings.get_value("brightness"), 1.2) and town.adjustment_color_correction != null, "120 % is there after a restart")
	GameSettings.set_value("brightness", 1.0)
	GameSettings.save()

	# Night and noon.
	we.name = "WorldEnvironment"
	sun.light_energy = 1.2
	var dn: Node = load("res://scripts/time/day_night.gd").attach(place)
	await _drawn()
	var wt: GDScript = load("res://scripts/time/world_time.gd")
	for h in [[12.0, 1.09, 1.0], [23.5, 1.0, 0.64]]:
		wt.set_time(2, h[0])
		dn.update_now()
		_check(is_equal_approx(we.environment.adjustment_contrast, h[1]) and is_equal_approx(sun.shadow_opacity, h[2]),
				"%.1f h: contrast %.2f, moon or sun shadows %.2f" % [h[0], we.environment.adjustment_contrast, sun.shadow_opacity])
	print("BRIGHTNESS TEST %s" % ("PASSED" if _bad == 0 else "FAILED, %d" % _bad))
	quit(0 if _bad == 0 else 1)
