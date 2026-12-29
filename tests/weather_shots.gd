extends SceneTree
## Pictures of the weather beyond the Wall: the real ground, sky, fog and hour,
## with you and three monster-sized shapes at 9, 18 and 30 m, but none of the plants (~1 min).
##   LOAD_PACE=0 xvfb-run -a -s "-screen 0 1280x720x24" godot --audio-driver Dummy --resolution 1280x720 --path . \
##     --script res://tests/weather_shots.gd -- <out dir> <kind@hour[@view],...>
## A fourth part is how wet the rain has made the ground: rain@14@ground@1.
## view: "side" (default, wind across), "down" (looking with the wind), "into", "ground"; kind "clear" = none.

const VIEWS := {"side": 0.0, "down": 1.35, "into": -1.8, "ground": 0.25}

class Stage extends Node3D:
	var gen: BeyondWorldGen
	var player: Node3D


func _initialize() -> void:
	await process_frame
	var args := OS.get_cmdline_user_args()
	RenderingServer.render_loop_enabled = false
	WorldTime.frozen = true
	var world := Stage.new()
	world.gen = BeyondWorldGen.new()
	world.gen.load_or_generate()
	root.add_child(world)
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	world.add_child(we)
	world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	var terrain := BeyondTerrain.new()
	terrain.material = load("res://art/materials/terrain_beyond.tres")
	world.add_child(terrain)
	await terrain.setup(world.gen)
	var p: Node3D = load("res://scenes/characters/player.tscn").instantiate()
	p.process_mode = Node.PROCESS_MODE_DISABLED
	world.add_child(p)
	world.player = p
	var mobs := []   # stand-ins the size of a big wolf: can you still see what hunts you?
	for i in 3:
		var m := MeshInstance3D.new()
		m.mesh = MobRig.capsule_mesh(0.45, 1.7)
		m.material_override = ArtStyle.toon(Color(0.30, 0.22, 0.18))
		world.add_child(m)
		mobs.append(m)
	DayNight.attach(world)
	var atmo := BeyondAtmosphere.attach(world)
	var weather: Node3D = load(OS.get_environment("WEATHER") if OS.has_environment("WEATHER") else "res://scripts/polish/weather.gd").attach(atmo)
	var cam := Camera3D.new()
	cam.fov = 70.0
	cam.far = 6000.0
	world.add_child(cam)
	cam.make_current()
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	print("ready at %.1f s" % (Time.get_ticks_msec() / 1000.0))
	for job: String in args[1].split(","):
		var part := job.split("@")
		var kind := part[0]
		var view := part[2] if part.size() > 2 else "side"
		WorldTime.set_time(2, float(part[1]))
		var at := Vector3.ZERO
		if OS.has_environment("AT"):
			var xz := OS.get_environment("AT").split_floats(",")
			at = Vector3(xz[0], world.gen.height_at(xz[0], xz[1]), xz[1])
		else: at = _spot(world.gen, maxi(weather.BY_BIOME.find(kind), 0) if kind != "clear" else 3)
		p.global_position = at
		var yaw: float = VIEWS[view]
		var ahead := Vector3(sin(yaw), 0, -cos(yaw))
		p.rotation.y = -yaw
		var right := ahead.cross(Vector3.UP)
		for i in 3:
			var m: Vector3 = at + ahead * [9.0, 18.0, 30.0][i] + right * [2.8, -4.0, 5.0][i]
			mobs[i].global_position = Vector3(m.x, world.gen.height_at(m.x, m.z) + 0.85, m.z)
		cam.global_position = at - ahead * 3.6 + Vector3(0, 2.1 if view != "ground" else 0.8, 0) + right * 0.6
		cam.look_at(at + ahead * 6.0 + Vector3(0, 1.4 if view != "ground" else 0.2, 0))
		await terrain.refresh_now(at)
		atmo._cur = atmo._mood_at(at)
		weather.kind = ""
		weather._mix = {}
		weather._fx.stop()
		atmo.weather = {}
		weather.wet = Vector2.ONE * (float(part[3]) if part.size() > 3 else 0.0)
		weather.amount = 0.0
		weather._goal = 0.0
		if kind != "clear":
			weather.bring(kind, 9000.0)
			weather.amount = 1.0
		for i in 40:   # the hour, the fog and the height map settle
			await process_frame
		if kind != "clear":
			RenderingServer.force_draw(false, 0.02)
			for i in 3:
				await process_frame
			for f: GPUParticles3D in atmo.find_children("*", "GPUParticles3D", true, false):
				if f.emitting:
					f.request_particles_process(f.lifetime * 1.5)
		var t := 0
		for i in int(OS.get_environment("FRAMES")) if OS.has_environment("FRAMES") else 3:
			await process_frame
			t = Time.get_ticks_msec()
			RenderingServer.force_draw(false, 0.03)
		var path := "%s/%s.jpg" % [args[0], job.replace("@", "_")]
		root.get_texture().get_image().save_jpg(path, 0.92)
		print("saved %s, last frame %d ms here" % [path, Time.get_ticks_msec() - t])
	OS.kill(OS.get_process_id())


## A flat place in the middle of a region.
func _spot(gen: BeyondWorldGen, biome: int) -> Vector3:
	for r in range(1, 60):
		for k in 24:
			var c := Vector2.from_angle(TAU * k / 24.0) * r * 60.0
			var ok := true
			for d: Vector2 in [Vector2.ZERO, Vector2(90, 0), Vector2(-90, 0), Vector2(0, 90), Vector2(0, -90)]:
				ok = ok and gen.biome_at(c.x + d.x, c.y + d.y) == biome
			var h := gen.height_at(c.x, c.y)
			if ok and h > 8.0 and h < 170.0 and absf(gen.height_at(c.x + 8, c.y) - h) < 2.0 and absf(gen.height_at(c.x, c.y + 8) - h) < 2.0:
				return Vector3(c.x, h, c.y)
	return Vector3.ZERO
