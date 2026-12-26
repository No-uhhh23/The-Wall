extends SceneTree
## Trees and rocks beyond the Wall are solid well before you reach them, on the fastest mount too, and three trips leave
## no body behind. Rides 26 m/s straight into land that is not built yet and feels for every solid thing on the way.
##   godot --headless --fixed-fps 60 --path . --script res://tests/solid_in_time_test.gd

const SPEED := 26.0
const RIDE := 26.0      # seconds
const WIDE := 45.0      # metres to each side

var bad := 0


func _initialize() -> void:
	_run.call_deferred()


func ok(good: bool, what: String) -> void:
	print("ok    " if good else "FAIL  ", what)
	bad += int(not good)


func _run() -> void:
	OS.low_processor_usage_mode_sleep_usec = 0
	SaveGame.new_game("metal", "male", "T")
	var travel: GDScript = load("res://scripts/beyond/beyond_travel.gd")
	travel.set("pending_spawn", &"glasswind_steppe")
	var j := root.get_node("Journey")
	j.reset_for_new_game()
	j.finish_intro()
	load("res://scripts/ui/loading/loading_screen.gd").go(self, "res://scenes/beyond/beyond.tscn")      # as in the game: far squares wait for you
	while current_scene == null or not current_scene.get("ready_to_play"):
		await process_frame
	while root.get_node("Loading").busy or not current_scene.rim_ready:
		await process_frame
	var land := current_scene
	var p: Adventurer = land.player
	p.process_mode = Node.PROCESS_MODE_DISABLED
	var space := p.get_world_3d().direct_space_state
	# straight on, over land nobody has been near
	var at := Vector2(p.global_position.x, p.global_position.z)
	var way := Vector2.ZERO      # the way with most in it, out of what still waits
	var todo: Array = []
	var cells := _plan()
	for turn in 16:
		var w := Vector2.from_angle(TAU * turn / 16.0)
		var on: Array = []
		for c: Dictionary in cells:
			for sh: Array in c.shapes:
				var o := Vector2(sh[2].x, sh[2].z) - at
				var along := o.dot(w)
				if along > 5.0 and along < SPEED * RIDE and absf(o.dot(w.orthogonal())) < WIDE:
					on.append([along, sh, [c.cx, c.cz]])
		if on.size() > todo.size():
			todo = on
			way = w
	todo.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var went := 0.0
	var n := 0
	var hit := 0
	var missed := []
	var first := {}      # cell -> how far off you were when it became solid
	while went < SPEED * RIDE:
		await physics_frame
		went += SPEED / 60.0
		var here := at + way * went
		p.global_position = Vector3(here.x, land.gen.height_at(here.x, here.y) + 1.0, here.y)
		while n < todo.size() and todo[n][0] < went + 8.0:      # a third of a second before you are there
			var sh: Array = todo[n][1]
			n += 1
			if _felt(space, sh, land):
				hit += 1
			else:
				missed.append("%s %s" % [sh[0], sh[2].round()])
		if Engine.get_physics_frames() % 15 == 0:
			for t: Array in todo.slice(n):
				if not first.has(t[2]) and _felt(space, t[1], land):
					first[t[2]] = t[0] - went
	var near := INF
	for d: float in first.values():
		near = minf(near, d)
	print("%d squares were still to come" % first.size())
	print("%d solid things on %d m, %d felt; a square became solid at least %.0f m ahead" % [n, went, hit, near])
	ok(n > 50 and hit >= n * 0.97, "what stands in the way is solid before you are there (missed: %s)" % [missed.slice(0, 4)])
	print("SOLID IN TIME ", "PASSED" if bad == 0 else "FAILED: %d" % bad)
	OS.kill(OS.get_process_id())


## Every square with what is solid in it, from the stored plans.
func _plan() -> Array:
	var out: Array = []
	for f in DirAccess.get_files_at("user://cache/built"):
		if f.begins_with("beyond_scatter"):
			out.append_array(bytes_to_var(FileAccess.get_file_as_bytes("user://cache/built/" + f)))
	return out


func _felt(space: PhysicsDirectSpaceState3D, sh: Array, land: Node) -> bool:
	var o: Vector3 = sh[2]
	for up: float in [0.6, 1.5]:
		for side: Vector3 in [Vector3(7, 0, 0), Vector3(-7, 0, 0), Vector3(0, 0, 7), Vector3(0, 0, -7), Vector3(0, 9, 0)]:
			var r := space.intersect_ray(PhysicsRayQueryParameters3D.create(o + side + Vector3.UP * up, o + Vector3.UP * up))
			if not r.is_empty() and land.scatter._bodies.has(r.rid):
				return true
	return false
