extends SceneTree
## Nothing beyond the Wall may flash. DayNight sets the plain light every 4th frame and BeyondAtmosphere (100) lays the
## land's tint over it; whoever reads the light between the two sees plain and tinted by turns, a strobe of 15 Hz.
## Goes through every weather, at several hours, and compares what is drawn with from one frame to the next.
##   godot --headless --fixed-fps 60 --path . --script res://tests/no_flicker_test.gd
const MOST := 0.03      # a step from one frame to the next, as a share of the value
class Land extends Node3D:
	var gen; var player; var terrain; var rim_land; var scatter; var spawns_root; var ready_to_play := true
const PLACES := {"rain": BeyondWorldGen.Biome.VALE, "blizzard": BeyondWorldGen.Biome.FROSTPEAKS, "sandstorm": BeyondWorldGen.Biome.BADLANDS,
	"ashfall": BeyondWorldGen.Biome.ASHEN, "glassfall": BeyondWorldGen.Biome.SHIMMER}
func _initialize() -> void: _run.call_deferred()

func _run() -> void:
	var land := Land.new(); land.name = "Beyond"
	land.gen = BeyondWorldGen.new(); land.gen.load_or_generate()
	var we := WorldEnvironment.new(); we.name = "WorldEnvironment"; we.environment = load("res://art/lighting/env_beyond_day.tres"); land.add_child(we)
	var sun: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate(); land.add_child(sun)
	land.player = Node3D.new(); land.add_child(land.player)
	root.add_child(land); current_scene = land
	var cam := Camera3D.new(); land.add_child(cam); cam.make_current()
	WorldTime.set_time(2, 12.0)
	DayNight.attach(land)
	var air := BeyondAtmosphere.attach(land)
	var weather: Node3D = load("res://scripts/polish/weather.gd").attach(air)
	var wave := Unfallen.attach(land)
	var bad := 0
	var n := 0
	for kind: String in PLACES:
		land.player.position = _place(land.gen, PLACES[kind])
		for storm in [0.0, 1.0]:
			for hour in [2.75, 6.37, 12.0, 18.5]:
				WorldTime.set_time(2, hour)
				weather._mix = {kind: 1.0}
				weather.kind = kind if storm > 0.0 else ""
				weather._goal = storm; weather.amount = storm; weather._left = 999.0
				air._target = air._mood_at(land.player.position); air._cur = air._target.duplicate(true)
				for i in 8: await process_frame
				var was := {}
				var worst := 0.0
				var by := ""
				for i in 24:
					await process_frame
					var now := _seen(we.environment, sun, wave, weather)
					for k: String in now:
						var step: float = (now[k] - was.get(k, now[k])).length() / maxf(now[k].length(), 0.02)
						if step > worst:
							worst = step; by = k
					was = now
				n += 1
				if worst > MOST:
					bad += 1
				print("%s  %-9s %-5s %5.2f h: most %.3f %s" % ["FAIL" if worst > MOST else "ok  ", kind, "storm" if storm > 0.0 else "clear", hour, worst, by])
	print("no_flicker: %d checks, %d failed" % [n, bad])
	OS.kill(OS.get_process_id())

## Everything the picture is painted with.
func _seen(env: Environment, sun: DirectionalLight3D, wave: Unfallen, weather: Node3D) -> Dictionary:
	var out := {"fog": _v(env.fog_light_color), "density": Vector3.ONE * env.fog_density * 100.0, "sky fog": Vector3.ONE * env.fog_sky_affect, "ambient": _v(env.ambient_light_color) * env.ambient_light_energy,
		"sun": _v(sun.light_color) * sun.light_energy}
	for p in ["horizon_color", "zenith_color", "haze_color"]:
		out["sky " + p] = _v((env.sky.sky_material as ShaderMaterial).get_shader_parameter(p))
	for p in ["haze_color", "sky_top", "behind_low", "behind_mid", "behind_high", "sun_light", "sun_dir"]:
		out["wave " + p] = wave.far_material.get_shader_parameter(p)
	for p in ["haze_max", "storm", "night"]:
		out["wave " + p] = Vector3.ONE * float(wave.far_material.get_shader_parameter(p))
	if weather.kind != "":
		for l in weather._fx._layers[weather.kind]:
			out["flakes %s" % l.get_index()] = (l.get_meta("mat") as ShaderMaterial).get_shader_parameter("light")
	return out

func _v(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b)

func _place(gen: BeyondWorldGen, biome: int) -> Vector3:
	for x in range(-1800, 1800, 90):
		for z in range(-1800, 1800, 90):
			if [Vector2(0, 0), Vector2(90, 0), Vector2(-90, 0), Vector2(0, 90), Vector2(0, -90)].all(func(d: Vector2) -> bool: return gen.biome_at(x + d.x, z + d.y) == biome):
				return Vector3(x, gen.height_at(x, z), z)
	return Vector3.ZERO
