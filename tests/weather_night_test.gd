extends SceneTree
## A snowstorm at night: thick, lit by its own snow, its flakes brighter than the air; coming and going without a step,
## and nothing of it in the other kinds. Headless, about 30 s:
##   godot --headless --fixed-fps 60 --path . --script res://tests/weather_night_test.gd

class Stage extends Node3D:
	var gen: BeyondWorldGen
	var player: Node3D

var checks := 0
var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(yes: bool, what: String) -> void:
	checks += 1
	bad += int(not yes)
	print(("  ok   " if yes else "  FAIL ") + what)


func _run() -> void:
	WorldTime.frozen = true
	var w := Stage.new()
	w.gen = BeyondWorldGen.new()
	w.gen.load_or_generate()
	w.player = Node3D.new()
	root.add_child(w)
	w.add_child(w.player)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	w.add_child(we)
	w.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	DayNight.attach(w)
	var air := BeyondAtmosphere.attach(w)
	var weather: Node3D = load("res://scripts/polish/weather.gd").attach(air)
	for hour: float in [14.0, 19.0, 23.0, 5.0]:
		WorldTime.set_time(2, hour)
		var night := WorldTime.night_amount(hour)
		for kind: String in weather.KINDS:
			weather.bring(kind, 9999.0)
			weather._mix = {kind: 1.0}
			var was := -1.0
			var step := 0.0
			for i in 101:      # it comes and goes
				weather.amount = 0.02 + 0.98 * (1.0 - absf(i / 50.0 - 1.0))
				weather._goal = weather.amount
				await process_frame
				await process_frame
				var env: Environment = air.env
				var c := env.fog_light_color.srgb_to_linear()
				var now := c.get_luminance() * env.fog_light_energy
				if i > 1:
					step = maxf(step, absf(now - was))
				was = now
				if i != 50:
					continue
				var veil := float(weather.KINDS[kind].get("veil", 0.0)) * night
				var grey := float(weather.KINDS[kind].get("depth", 0.0)) * (1.0 - night)
				ok(is_equal_approx(env.fog_aerial_perspective, lerpf(lerpf(lerpf(0.65, 0.95, night), 0.42, grey), 0.1, veil)), "%02d h %s: takes %.2f of the sky's colour" % [hour, kind, env.fog_aerial_perspective])
				if kind == "blizzard":
					ok(env.fog_density > 0.02, "   as thick as by day: %.4f" % env.fog_density)
					var flake: Vector3 = (weather._fx._layers[kind][0].get_meta("mat") as ShaderMaterial).get_shader_parameter("light")
					ok(flake.x > c.r * 1.3 and flake.y > c.g * 1.3 and flake.z > c.b * 1.3, "   flakes %s before air %s" % [flake.snappedf(0.001), Vector3(c.r, c.g, c.b).snappedf(0.001)])
			ok(step < 0.03, "   comes and goes in small steps, the biggest %.4f" % step)
	weather.bring("")
	for i in 600:
		await process_frame
	ok(air.weather.is_empty() and air.env.fog_aerial_perspective > 0.6, "over: the night sky is back in the far land")
	print("RESULT %d checks, %d failed" % [checks, bad])
	OS.kill(OS.get_process_id())
