extends SceneTree
## Plays the game by itself and names every long stop: town, gate, a long ride
## through several regions (with monsters), menus, saving, home, out again, death.
## Must run with a renderer; headless hides what the graphics card causes.
##   godot --path . --audio-driver Dummy --script res://tests/stop_hunt.gd -- [--ms=100] [--only=cliff,town,beyond,fight,again,death] [--speed=20] [--leg=25] [--no-peek]
## Compare drivers on Windows with --rendering-driver d3d12 / vulkan before "--".
## Lines: STOP <ms> <act> <where> | what it built | pipelines made | memory.  SUM <act> once per act.
## NEW <act>: kinds of drawing (shader + mesh layout) first met there. Each makes the graphics card
## prepare something new, so what is NEW in the middle of a ride can stop the game. Works headless too.
## --no-peek: without scripts/ui/loading/load_peek.gd, to see what that saves.
## Pipelines: "draw" ones are made while the frame waits, the others ahead of time or aside.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const KINDS := ["canvas", "mesh", "surface", "DRAW", "special"]

var act := "title"
var _limit := 100.0
var _speed := 20.0
var _leg := 25.0
var _last := 0
var _made: Array = [0, 0, 0, 0, 0]
var _times: PackedFloat32Array = []
var _gpu := 0.0
var _act_made: Array = [0, 0, 0, 0, 0]
var _came: Array = []
var _loading: Node
var _look_at: Array = []      # drawn nodes that just came in, looked at a frame later (materials are set by then)
var _seen := {}               # kind of drawing -> act it was first met in
var _new := {}                # this act's: kind -> [node, how many frames after the act began]


func _opt(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


func _initialize() -> void:
	_run.call_deferred()


func _pipes() -> Array:
	return range(5).map(func(k: int) -> int: return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS + k))


func _tick() -> void:
	var now := Time.get_ticks_usec()
	var ms := (now - _last) / 1000.0
	var made := _pipes()
	if _last > 0:
		_times.append(ms)
		_gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		if ms >= _limit:
			var pipes := ""
			for k in 5:
				if made[k] > _made[k]:
					pipes += "%s %d " % [KINDS[k], made[k] - _made[k]]
			var parts: Array = []
			var t := _last
			for e: Array in Pace.log:
				parts.append([(e[0] - t) / 1000.0, e[1]])
				t = e[0]
			parts.append([(now - t) / 1000.0, "(rest)"])
			parts.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
			var what := ""
			for p: Array in parts.slice(0, 4):
				if p[0] > ms * 0.05:
					what += "%s %.0f; " % [p[1] if p[1] else "(between)", p[0]]
			var cam := root.get_camera_3d()
			print("STOP %6.0f ms  %s%s  %s | %s | pipelines %s | render-cpu %.0f gpu %.0f | video %d MB, memory %d MB | new %s" % [
				ms, act, " (curtain)" if _loading and _loading.get("busy") else "", str(cam.global_position.round()) if cam else "-", what, pipes if pipes else "none",
				RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()) + RenderingServer.get_frame_setup_time_cpu(),
				RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()),
				RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
				", ".join(_came.slice(0, 6)) + (" +%d" % (_came.size() - 6) if _came.size() > 6 else "")])
	_made = made
	_came.clear()
	if Engine.get_process_frames() % 2 == 0:
		var late := _look_at
		_look_at = []
		for n: Variant in late:
			if is_instance_valid(n) and n.is_inside_tree():
				_kinds(n)
	Pace.log.clear()
	_last = Time.get_ticks_usec()


func _kinds(n: GeometryInstance3D) -> void:
	var mesh: Mesh
	var own: Callable = func(_i: int) -> Material: return null
	var how := ""
	if n is MeshInstance3D:
		mesh = n.mesh
		own = func(i: int) -> Material: return n.get_surface_override_material(i)
	elif n is MultiMeshInstance3D:
		if n.multimesh:
			mesh = n.multimesh.mesh
			how = "multi%d%d " % [int(n.multimesh.use_colors), int(n.multimesh.use_custom_data)]
	elif n is GPUParticles3D:
		mesh = n.draw_pass_1
		how = "particles "
	elif n is CPUParticles3D:
		mesh = n.mesh
		how = "particles "
	if mesh == null:
		return
	if n.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED or n.transparency > 0.0:
		how += "fades "
	for i in mesh.get_surface_count():
		var m: Material = n.material_override if n.material_override else own.call(i)
		if m == null:
			m = mesh.surface_get_material(i)
		var form := "plain"
		if mesh is ArrayMesh:
			form = "%x" % (mesh.surface_get_format(i) & 0x3FFFFFFF)
			if mesh.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
				form += "p%d" % mesh.surface_get_primitive_type(i)
		for mat: Material in [m, n.material_overlay, m.next_pass if m else null]:
			if mat == null:
				continue
			var kind := "%s%s %s" % [how, form, _shader_of(mat)]
			if not _seen.has(kind):
				_seen[kind] = act
				_new[kind] = "%s/%s" % [n.get_parent().name, n.name]


func _shader_of(m: Material) -> String:
	if m is ShaderMaterial:
		return "none" if m.shader == null else m.shader.resource_path.get_file() if m.shader.resource_path else "made in code #%d" % m.shader.code.hash()
	if m is BaseMaterial3D:   # Godot writes one shader per set of switches
		var bits := []
		for p in m.get_property_list():
			if p.usage & PROPERTY_USAGE_STORAGE and (p.type == TYPE_BOOL or (p.type == TYPE_INT and p.hint == PROPERTY_HINT_ENUM)):
				bits.append(int(m.get(p.name)))
			elif p.type == TYPE_OBJECT and String(p.name).ends_with("_texture"):
				bits.append(1 if m.get(p.name) else 0)
		return "standard #%x" % str(bits).hash()
	return m.get_class()


func _begin(name: String) -> void:
	_sum()
	act = name
	_times.clear()
	_gpu = 0.0
	_act_made = _pipes()


func _sum() -> void:
	if _times.is_empty():
		return
	var s := _times.duplicate()
	s.sort()
	var n := s.size()
	var total := 0.0
	for v in s:
		total += v
	if not _new.is_empty():
		print("NEW  %-14s %d kinds" % [act, _new.size()])
		if not act.begins_with("load"):
			for k: String in _new:
				print("       %s   (%s)" % [k, _new[k]])
	_new = {}
	var made := _pipes()
	var pipes := ""
	for k in 5:
		pipes += "%s %d " % [KINDS[k], made[k] - _act_made[k]]
	print("SUM  %-14s %5.0f s, %d frames, median %.1f ms, 99%% %.1f, worst %.0f; over 100 ms: %d, over 500 ms: %d; gpu %.1f ms; pipelines %s; video %d MB" % [
		act, total / 1000.0, n, s[n / 2], s[int(n * 0.99)], s[n - 1], Array(s).filter(func(v: float) -> bool: return v > 100.0).size(),
		Array(s).filter(func(v: float) -> bool: return v > 500.0).size(), _gpu / n, pipes,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])


func _arrive(want: String) -> bool:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(_opt("max", "240")) * 1000:
		await process_frame
		if _loading.get("_waiting_key"):
			_key(KEY_SPACE)
		var s := current_scene
		if s and s.scene_file_path.contains(want) and not _loading.busy and s.get("ready_to_play") != false:
			return true
	print("STUCK on the way to ", want)
	return false


func _key(code: Key) -> void:
	for down in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = down
		root.push_input(k)


func _secs(s: float) -> void:
	await create_timer(s, true, false, true).timeout


func _player() -> Node3D:
	return current_scene.find_child("Player", true, false) as Node3D


## Keep the points away from the gates (BeyondTravel.SPAWNS): passing one takes you home.
## Carries the player along the points, looking ahead and slowly from side to side.
func _ride(points: Array, y_at: Callable, speed: float, most := 1e9) -> void:
	var p := _player()
	var ctl := p.get_node_or_null("PlayerController")
	var at := Vector2(p.global_position.x, p.global_position.z)
	var t := 0.0
	var last := Time.get_ticks_usec()
	p.set_physics_process(false)   # carried, so nothing falls to its death
	for to: Vector2 in points:
		while at.distance_to(to) > 1.0 and t < most:
			await process_frame
			if not is_instance_valid(p) or not p.is_inside_tree():
				return
			var now := Time.get_ticks_usec()
			var d := minf((now - last) / 1e6, 0.1)   # a long stop must not throw the player far ahead
			last = now
			t += d
			at = at.move_toward(to, speed * d)
			p.global_position = Vector3(at.x, y_at.call(at) + 0.1, at.y)
			if ctl and "_yaw" in ctl:
				var way := to - at
				ctl._yaw = atan2(-way.x, -way.y) + sin(t * 0.5) * 1.1
			var h := Combat.health_of(p)
			if h:   # nothing on the way may end the ride
				h.max_health = 1.0e9
				h.health = 1.0e9
	if is_instance_valid(p):
		p.set_physics_process(true)


func _look_out() -> void:
	var p := _player()
	var was := p.global_position
	var ctl := p.get_node_or_null("PlayerController")
	p.set_physics_process(false)
	p.global_position = Vector3(3.0, was.y, 40.5)
	for turn: float in [0.0, 1.0, -1.0]:   # straight out, then to both sides
		if ctl and "_yaw" in ctl:
			ctl._yaw = PI + turn
		await _secs(1.5)
	p.global_position = was
	p.set_physics_process(true)


func _run() -> void:
	_limit = float(_opt("ms", "100"))
	_speed = float(_opt("speed", "20"))
	_leg = float(_opt("leg", "25"))
	var only := _opt("only", "cliff,town,beyond,fight,again,death").split(",")
	GameSettings.load_and_apply()
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
	Pace.record = true
	node_added.connect(func(n: Node) -> void:
		_came.append(String(n.name))
		if n is GeometryInstance3D:
			_look_at.append(n))
	process_frame.connect(_tick)
	print("HUNT ", RenderingServer.get_current_rendering_driver_name(), ", ", RenderingServer.get_video_adapter_name(), ", screen ", DisplayServer.screen_get_refresh_rate(), " Hz, window ", root.size)
	await process_frame
	_loading = root.get_node("Loading")
	if "--no-peek" in OS.get_cmdline_user_args() and _loading.get("_peek"):
		_loading._peek.free()
		_loading.get_node("PeekWarm").free()
		_loading._peek = null
	print("PEEK ", _loading.get("_peek") != null)
	var flow: Script = load("res://scripts/ui/game_flow.gd")
	change_scene_to_file("res://scenes/ui/title_menu.tscn")
	await _secs(6.0)
	SaveGame.new_game("shadow", "female")
	SaveGame.mark_intro_done()
	PlayerData.ensure_started()
	PlayerData.save()
	_begin("load town")
	flow.continue_game(self)
	if not await _arrive("main.tscn"):
		return _end()
	if "cliff" in only:
		_begin("cliff")   # the first look over the edge, out over the far land
		await _look_out()
	if "town" in only:
		_begin("town")
		await _secs(3.0)
		var stops: Array = []
		for n: Node3D in get_nodes_in_group("npcs"):   # they stand on the streets
			stops.append(n.global_position)
		stops.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.x * 0.3 + a.z < b.x * 0.3 + b.z)
		var way: Array = []
		for i in range(0, stops.size(), maxi(stops.size() / 14, 1)):
			way.append(Vector2(stops[i].x, stops[i].z))
		var floor_y := func(at: Vector2) -> float:
			var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, 60, at.y), Vector3(at.x, -40, at.y), 1)
			var hit := _player().get_world_3d().direct_space_state.intersect_ray(q)
			return minf(hit.position.y, 14.0) if hit else 0.0
		await _ride(way, floor_y, _speed * 0.6, _leg * 3.0)
		_begin("save")
		for i in 3:
			PlayerData.save()
			await _secs(0.5)
		_begin("menus")
		await _menus()
	if "beyond" in only:
		_begin("load beyond")
		BeyondTravel.enter(self, &"verdant_gate")
		if not await _arrive("beyond.tscn"):
			return _end()
		await _beyond([Vector2(-700, 0), Vector2(-650, 500), Vector2(-900, 900), Vector2(-200, 1000), Vector2(300, 600), Vector2(700, 1000)])
		if "fight" in only:
			await _fight()
		_begin("save beyond")
		for i in 3:
			PlayerData.save()
			await _secs(0.5)
		_begin("menus beyond")
		await _menus()
		_begin("load home")
		BeyondTravel.return_to_outpost(self)
		if not await _arrive("main.tscn"):
			return _end()
		_begin("town again")
		await _secs(20.0)
	if "again" in only:
		_begin("load beyond 2")
		BeyondTravel.enter(self, &"frostpeak_ledge")
		if not await _arrive("beyond.tscn"):
			return _end()
		await _beyond([Vector2(-1200, -1200), Vector2(1200, 600)], " 2")
	if "death" in only and current_scene.scene_file_path.contains("beyond"):
		_begin("death")
		var hp := Combat.health_of(_player())
		hp.invulnerable = false
		hp.health = 1.0   # the rides give a billion, armour would save them
		hp.take_damage(1.0e9, null, {"true_damage": true})
		await _secs(1.0)
		if await _arrive("main.tscn"):
			await _secs(10.0)
	_end()


func _beyond(points: Array, tag := "") -> void:
	var gen: Object = current_scene.gen
	for i in points.size():
		_begin("ride%s %d" % [tag, i + 1])
		await _ride([points[i]], func(at: Vector2) -> float: return gen.height_at(at.x, at.y), _speed, _leg)


## Every monster and boss comes and dies beside the player, every spell is cast, every weapon drawn.
func _fight() -> void:
	var me := _player() as Adventurer
	var at := me.global_position
	# Dying here would send the player home in the middle of it.
	Combat.health_of(me).invulnerable = true
	var by := func(n: Node3D, off: Vector3) -> void:
		n.position = at + off
		current_scene.add_child(n)
	_begin("monsters")
	for id: StringName in MobCatalog.ids():
		var mob := Mob.create(id, 1)
		by.call(mob, Vector3(0, 0.3, -5))
		await _secs(0.25)
		if is_instance_valid(mob):
			Combat.deal_damage(me, mob, 1e7, {})
			await _secs(0.35)
		if is_instance_valid(mob):
			mob.queue_free()
	_begin("weapons")
	var eq := Equipment.of(me)
	for id: String in ItemCatalog.ids_by_kind("weapon"):
		eq.equip(id)
		await _secs(0.1)
	_begin("spells")
	if not is_instance_valid(me):
		return
	var caster: SkillCaster = me.get_node_or_null("SkillCaster")
	if caster == null:
		caster = SkillCaster.new()
		caster.name = "SkillCaster"
		me.add_child(caster)
		await _secs(0.1)
	for cls: String in ["shadow", "life", "metal", "water", "dragon"]:
		for n: Dictionary in ClassSkillTrees.nodes(cls):
			if n.has("ability"):
				var foe := Mob.create(&"thornkin", 1)
				by.call(foe, Vector3(0, 0.3, -3))
				await _secs(0.1)
				if not is_instance_valid(caster) or not me.is_inside_tree():
					return
				SkillAbilities.cast(caster, String(n.ability.id))
				await _secs(0.8)
				if is_instance_valid(foe):
					foe.queue_free()


func _menus() -> void:
	for action: String in ["menu_inventory", "menu_map", "menu_quests", "menu_skills", "menu_creatures", "menu_friends", "menu_chronicle"]:
		if not InputMap.has_action(action):
			continue
		for i in 2:
			var ev := InputEventAction.new()
			ev.action = action
			ev.pressed = true
			Input.parse_input_event(ev)
			await _secs(1.2)
			ev = ev.duplicate()
			ev.pressed = false
			Input.parse_input_event(ev)
			await _secs(0.2)


func _end() -> void:
	_sum()
	print("HUNT DONE")
	OS.kill(OS.get_process_id())
