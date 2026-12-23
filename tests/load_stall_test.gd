extends SceneTree
## Longest main-thread gaps and total time of every load, with the piece of
## work behind each gap (the names given to Pace.rest, scripts/ui/loading/load_pace.gd).
##   godot --headless --path . --script res://tests/load_stall_test.gd -- [--only=beyond,outpost] [--limit=50] [--top=6]
## In a window (no --headless) it also sees shader compiling and uploads.
## Fails if a gap while the screen is up is longer than --limit ms (0: only report).
## Town cache: every load is measured with the cache as it finds it; the first
## outpost load in a new user folder is the cold one, the later ones are warm.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

var gaps: Array = []        # [ms, name, at ms]
var _last := 0
var _watch := false
var _from := 0
var _top := 6
var _pieces := 3
var _limit := 0.0
var _only := PackedStringArray()
var _bad := 0
var _made: Array = [0, 0, 0, 0, 0]
var _loading: Node


func _initialize() -> void:
	_run.call_deferred()


func _opt(name: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.get_slice("=", 1)
	return def


var totals := {}
var _said := ""
var waits := {}
var light := {}   # --totals: frames that ended after this mark, and their count (where the frames go)


func _tick() -> void:
	var now := Time.get_ticks_usec()
	if _watch:
		# what filled the gap: the two longest named pieces in it
		var parts: Array = []
		var t := _last
		var prev := "frame start"
		var in_order := "--in-order" in OS.get_cmdline_user_args()
		for e in Pace.log:
			var said: String = e[1] if e[1] != "" else "(between)"
			parts.append([(e[0] - t) / 1000.0, ("[after %s] %s" % [prev, said]) if in_order else said])
			prev = said
			t = e[0]
		parts.append([(now - t) / 1000.0, "(rest of the frame)"])
		for p in parts:   # --totals: main-thread time per kind of piece over the whole hop
			var kind: String = String(p[1]).get_slice("] ", 1) if String(p[1]).begins_with("[") else String(p[1])
			kind = kind.get_slice(" ", 0) + " " + kind.get_slice(" ", 1) if kind.contains(":") else kind
			totals[kind] = float(totals.get(kind, 0.0)) + float(p[0])
		var last := "(no mark) since %s" % _said
		if not Pace.log.is_empty():
			last = String(Pace.log[-1][1])
			if last == "":
				last = "(unnamed) after %s" % _said
			for e in Pace.log:
				if String(e[1]) != "":
					_said = String(e[1])
		if not last.begins_with("("):
			last = last.get_slice(" ", 0) + " " + last.get_slice(" ", 1) if last.contains(":") else last
		waits[last] = int(waits.get(last, 0)) + 1
		if now - _last < 10000:   # a frame with next to nothing done in it
			light[last] = int(light.get(last, 0)) + 1
		if not "--in-order" in OS.get_cmdline_user_args():   # --in-order: the pieces as they came, not longest first
			parts.sort_custom(func(a, b) -> bool: return a[0] > b[0])
		var what := ""
		for p in parts.slice(0, _pieces):
			if p[0] > 2.0:
				what += "%s %.0f; " % [p[1], p[0]]
		var made := _pipelines()
		for k in 5:   # pipelines built since the last frame: specialization ones are built aside
			if made[k] > _made[k]:
				what += "%s pipelines %d; " % [["canvas", "mesh", "surface", "DRAW", "special"][k], made[k] - _made[k]]
		_made = made
		gaps.append([(now - _last) / 1000.0, what, (_last - _from) / 1000.0])
	Pace.log.clear()
	_last = now


func _pipelines() -> Array:
	return range(RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS, RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS + 5).map(
			func(k: int) -> int: return RenderingServer.get_rendering_info(k))


func _hop(name: String, go: Callable, want: String, after := 2.0) -> void:
	gaps.clear()
	_from = Time.get_ticks_usec()
	_last = _from
	_watch = true
	_made = _pipelines()
	go.call()
	var t_up := -1.0
	var ok := false
	for i in 200000:
		await process_frame
		if _loading._curtain and t_up < 0.0:
			t_up = (Time.get_ticks_usec() - _from) / 1000.0
		var s := current_scene
		if s and s.scene_file_path.contains(want) and not _loading.busy and s.get("ready_to_play") != false:
			ok = true
			break
		if Time.get_ticks_usec() - _from > float(_opt("max", "90")) * 1e6:
			var c := current_scene
			print("STUCK scene %s, busy %s, arrived %s, waiting for a key %s, builders %d, built %s, ready %s" % [
					c.scene_file_path if c else "none", _loading.busy, _loading._arrived, _loading._waiting_key, Pace.waiting,
					c.get("is_built") if c else null, c.get("ready_to_play") if c else null])
			break
	var total := (Time.get_ticks_usec() - _from) / 1000.0
	var during := gaps.duplicate()
	gaps.clear()
	var early := float(_opt("early", "0"))
	if early > 0.0:   # --early=2: every frame of the first seconds, in order (the curtain coming up)
		for g in during:
			if g[2] < early * 1000.0:
				print("    frame at %6.0f ms took %5.1f ms  %s" % [g[2], g[0], g[1]])
	var t1 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t1 < after * 1000.0:
		await process_frame
	_watch = false
	if "--totals" in OS.get_cmdline_user_args():
		var ks := totals.keys()
		ks.sort_custom(func(a, b) -> bool: return totals[a] > totals[b])
		for k in ks.slice(0, 30):
			print("    TOTAL %8.0f ms  %s" % [totals[k], k])
		var ws := waits.keys()
		ws.sort_custom(func(a, b) -> bool: return waits[a] > waits[b])
		for k in ws.slice(0, 45):
			print("    FRAMES %6d  after %s" % [waits[k], k])
		var ls := light.keys()
		ls.sort_custom(func(a, b) -> bool: return light[a] > light[b])
		for k in ls.slice(0, 30):
			print("    LIGHT %6d  after %s" % [light[k], k])
	totals.clear()
	waits.clear()
	light.clear()
	var worst := _report("%s: %.1f s%s" % [name, total / 1000.0, "" if ok else "  DID NOT ARRIVE"], during, _top)
	_report("  first %.0f s in play" % after, gaps, 3)
	if not ok or (_limit > 0.0 and worst > _limit):
		_bad += 1


func _report(title: String, list: Array, top: int) -> float:
	var l := list.duplicate()
	l.sort_custom(func(a, b) -> bool: return a[0] > b[0])
	var over33 := l.filter(func(g) -> bool: return g[0] > 33.4).size()
	var over50 := l.filter(func(g) -> bool: return g[0] > 50.0).size()
	print("LOAD %s, %d frames, over 33 ms: %d, over 50 ms: %d, worst %.0f ms" % [title, l.size(), over33, over50, l[0][0] if l else 0.0])
	for g in l.slice(0, top):
		if g[0] > 25.0:
			print("       %5.0f ms at %5.1f s: %s" % [g[0], g[2] / 1000.0, g[1]])
	return l[0][0] if l else 0.0


func _run() -> void:
	_top = int(_opt("top", "6"))
	_pieces = int(_opt("pieces", "3"))
	_limit = float(_opt("limit", "50"))
	if _opt("only", "") != "":
		_only = _opt("only", "").split(",")
	Pace.record = true
	if "--nodes" in OS.get_cmdline_user_args():   # finer: also names each scripted node as it arrives
		node_added.connect(func(n: Node) -> void:
			if n.get_script():
				Pace.log.append([Time.get_ticks_usec(), "before %s (%s)" % [n.name, (n.get_script() as Script).resource_path.get_file()]]))
	if "--deferred" in OS.get_cmdline_user_args():   # markers in the message queue, to find slow deferred calls (native ones too)
		node_added.connect(func(n: Node) -> void: Pace.mark.call_deferred("deferred before %s in %s" % [n.name, n.get_parent().name if n.get_parent() else "?"]))
	if _opt("trace", "") != "":   # --trace=SkillCaster,NPC: who adds these nodes, and what came in just before
		var names := Array(_opt("trace", "").split(","))
		var late: Array = []
		node_added.connect(func(n: Node) -> void:
			late.append("%d ms %s" % [Time.get_ticks_msec() % 100000, n.name])
			if late.size() > 12:
				late.pop_front()
			if names.any(func(x: String) -> bool: return String(n.name).begins_with(x)):   # a name or its start
				print("TRACE ", n.name, " after ", late, "\n   ", get_stack().slice(1).map(func(f: Dictionary) -> String: return "%s:%d" % [f.function, f.line])))
	if "--probes" in OS.get_cmdline_user_args():   # splits the nodes' own _process: a marker after each child of the scene, two levels down
		var probe := GDScript.new()
		probe.source_code = "extends Node3D\nvar what := \"\"\nfunc _process(_d: float) -> void:\n\tpreload(\"res://scripts/ui/loading/load_pace.gd\").log.append([Time.get_ticks_usec(), what])\n"
		probe.reload()
		node_added.connect(func(n: Node) -> void:
			var up := n.get_parent()
			if up and current_scene and _opt("probes_in", "main.tscn") in current_scene.scene_file_path and up.get_script() != probe and n.get_script() != probe and (up == current_scene or (up.get_parent() and up.get_parent() == current_scene)):
				var p: Node = probe.new()
				p.set("what", "_process up to " + String(n.name))
				n.add_sibling.call_deferred(p))
	if "--physics" in OS.get_cmdline_user_args():   # split "rest of the frame": what runs before the physics step, and the step itself
		physics_frame.connect(func() -> void: Pace.log.append([Time.get_ticks_usec(), "(process and draw, before physics)"]))
	process_frame.connect(_tick)
	await process_frame
	_loading = root.get_node("Loading")
	var GF: Script = load("res://scripts/ui/game_flow.gd")
	_start_title()
	await create_timer(2.0).timeout
	var only := func(n: String) -> bool: return _only.is_empty() or _only.has(n)
	if only.call("select"):
		await _hop("title to class select", func() -> void: change_scene_to_file(GF.CHARACTER_SELECT), "character_select")
	if only.call("new"):
		await _hop("new journey: class select to the cliff road", func() -> void: GF.begin_new_game(self, "warrior", "female"), "intro.tscn")
		await _hop("new journey: cliff road to outpost, cold town", func() -> void: LoadingScreen.go(self, GF.GAME), "main.tscn", 4.0)
		await _hop("quit to title", func() -> void: GF.to_title(self), "title_menu")
	if only.call("continue"):
		SaveGame.new_game("warrior", "female")
		SaveGame.mark_intro_done()
		PlayerData.ensure_started()
		PlayerData.save()
		await _hop("continue a save" + ("" if only.call("new") else ", cold town"), func() -> void: GF.continue_game(self), "main.tscn", 4.0)
	if only.call("beyond"):
		SaveGame.intro_done = true
		PlayerData.ensure_started()
		await _hop("through a shaft, outpost to beyond", func() -> void: BeyondTravel.enter(self, &"verdant_gate"), "beyond.tscn", 4.0)
		await _survey("beyond")
		await _hop("beyond to outpost", func() -> void: BeyondTravel.return_to_outpost(self), "main.tscn", 4.0)
		await _survey("outpost")
		await _hop("again to beyond", func() -> void: BeyondTravel.enter(self, &"frostpeak_ledge"), "beyond.tscn", 4.0)
		await _hop("death, home again", func() -> void:
			Combat.health_of(current_scene.player).take_damage(1.0e9, null, {}), "main.tscn", 4.0)
	if only.call("keep"):   # KEEP_BEYOND=1: several trips with the land kept, a death, a fast travel, a save switch
		SaveGame.intro_done = true
		PlayerData.ensure_started()
		if "--town-frames" in OS.get_cmdline_user_args():
			RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
			OS.low_processor_usage_mode_sleep_usec = 0
		var gates := [&"verdant_gate", &"frostpeak_ledge", &"verdant_gate", &"frostpeak_ledge", &"verdant_gate"].slice(0, int(_opt("trips", "5")))
		for trip in gates.size():
			await _hop("keep trip %d to beyond" % (trip + 1), func() -> void: BeyondTravel.enter(self, gates[trip]), "beyond.tscn", 4.0)
			_census("beyond, trip %d" % (trip + 1))
			if trip == 1:
				GateLocks.mark(&"verdant_gate", "open")
				var moved: bool = await current_scene.fast_travel(&"verdant_gate")
				print("KEEP fast travel to verdant_gate: %s" % moved)
				var st: Node = current_scene.get("structures")
				var waiting: Array = st.get("_waiting") if st else []
				if not waiting.is_empty():   # a small place of the north must still go up as you come near
					var spot: Node3D = waiting[0][0]
					var at := spot.global_position + Vector3(20, 0, 0)
					at.y = float(current_scene.gen.height_at(at.x, at.z)) + 1.5   # on the ground, not into a fall
					current_scene.player.global_position = at
					await create_timer(15.0).timeout
					if is_instance_valid(spot):
						print("KEEP north place after 15 s nearby: %d children, still waiting %s" % [spot.get_child_count(), not waiting.is_empty() and waiting[0][0] == spot])
					else:
						print("KEEP north place: the land was left meanwhile (the player died?)")
			if not current_scene.scene_file_path.contains("beyond.tscn"):
				print("KEEP trip %d: already home" % (trip + 1))
				continue
			await _wait_settled()
			await create_timer(8.0).timeout   # the plug-ins and hidden places that come after the curtain
			_census("beyond, trip %d, settled" % (trip + 1))
			if trip == 2:
				await _hop("keep trip %d, death home" % (trip + 1), func() -> void:
					Combat.health_of(current_scene.player).take_damage(1.0e9, null, {}), "main.tscn", 4.0)
			else:
				await _hop("keep trip %d home" % (trip + 1), func() -> void: BeyondTravel.return_to_outpost(self), "main.tscn", 4.0)
			print("KEEP home after trip %d: land kept %s" % [trip + 1, is_instance_valid(LoadingScreen._kept_land)])
			if "--kinds" in OS.get_cmdline_user_args() and is_instance_valid(LoadingScreen._kept_land):   # what the kept land holds that could still cost the card
				var kinds := {}
				var stack: Array[Node] = [LoadingScreen._kept_land]
				for pair: Array in LoadingScreen._kept_land.get("_aside"):
					stack.append(pair[1])
				while not stack.is_empty():
					var n: Node = stack.pop_back()
					stack.append_array(n.get_children(true))
					for k in ["GPUParticles3D", "CPUParticles3D", "SubViewport", "Camera3D", "ReflectionProbe", "VoxelGI", "LightmapGI", "FogVolume", "Decal", "OmniLight3D", "SpotLight3D", "DirectionalLight3D", "WorldEnvironment", "VisibleOnScreenNotifier3D", "AudioStreamPlayer3D"]:
						if n.is_class(k):
							kinds[k] = int(kinds.get(k, 0)) + 1
				print("KEEP kept land holds: %s" % kinds)
			_census("outpost, after trip %d" % (trip + 1))
			if "--town-frames" in OS.get_cmdline_user_args():   # frame time in town with (or without) the land kept
				await _frames("outpost, after trip %d" % (trip + 1), 10.0)
		SaveGame.slot = 1 if SaveGame.slot != 1 else 2   # another save: the kept land must not be used
		await _hop("keep, another save to beyond", func() -> void: BeyondTravel.enter(self, &"verdant_gate"), "beyond.tscn", 4.0)
		_census("beyond, another save")
		await _hop("keep, to the title", func() -> void: GF.to_title(self), "title_menu", 2.0)
		await create_timer(1.0).timeout
		print("KEEP at the title: land kept %s" % is_instance_valid(LoadingScreen._kept_land))
		_census("title")
	print("load_stall_test: ", "PASS" if _bad == 0 else "FAILED (%d loads over %d ms)" % [_bad, _limit])
	quit(0 if _bad == 0 else 1)


func _frames(tag: String, secs: float) -> void:
	await create_timer(3.0).timeout   # past the curtain fading
	var ms: Array = []
	var t := Time.get_ticks_usec()
	var t0 := t
	while Time.get_ticks_usec() - t0 < secs * 1e6:
		await process_frame
		var now := Time.get_ticks_usec()
		ms.append((now - t) / 1000.0)
		t = now
	ms.sort()
	var mean: float = ms.reduce(func(a, b): return a + b, 0.0) / maxf(ms.size(), 1)
	print("KEEP %s: %d frames, mean %.1f ms, 95%% %.1f ms, worst %.1f ms, GPU %.1f ms" % [tag, ms.size(), mean,
			ms[int(ms.size() * 0.95)], ms[-1], RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())])
	print("KEEP %s: drawn %d objects, %d draw calls, %d primitives, video mem %.0f MB" % [tag,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0])


func _wait_settled() -> void:
	var t0 := Time.get_ticks_msec()
	while current_scene.has_method("settled") and not current_scene.settled() and Time.get_ticks_msec() - t0 < 180000:
		await process_frame
	print("KEEP settled after %.1f s more: %s" % [(Time.get_ticks_msec() - t0) / 1000.0, current_scene.settled() if current_scene.has_method("settled") else "-"])


## How much is alive, and how many of each per-trip thing (a second copy = a leak).
func _census(tag: String) -> void:
	var s := current_scene
	var dup := {}
	if s:
		for c in s.get_children():
			dup[c.name.rstrip("0123456789@")] = int(dup.get(c.name.rstrip("0123456789@"), 0)) + 1
	if "--names" in OS.get_cmdline_user_args():
		print("KEEP %s names: %s" % [tag, dup])
		var parents := {}
		for c in get_nodes_in_group("loot_caches"):
			var k := String(c.get_parent().name) if c.get_parent() else "-"
			parents[k] = int(parents.get(k, 0)) + 1
		print("KEEP %s chest parents: %s" % [tag, parents])
	var two := dup.keys().filter(func(k) -> bool: return dup[k] > 1 and k != "Find_")
	var mobs := 0
	for n in get_nodes_in_group("mobs"):
		mobs += 1
	print("KEEP %s: video mem %.0f MB (textures %.0f, buffers %.0f)" % [tag, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0,
			Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0, Performance.get_monitor(Performance.RENDER_BUFFER_MEM_USED) / 1048576.0])
	print("KEEP %s: static mem %.0f MB, nodes %d, objects %d, resources %d, chests %d, mobs %d, children %d, doubled %s" % [tag,
			OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
			Performance.get_monitor(Performance.OBJECT_COUNT), Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT),
			get_nodes_in_group("loot_caches").size(), mobs, s.get_child_count() if s else 0, two])


func _start_title() -> void:
	change_scene_to_file("res://scenes/ui/title_menu.tscn")

func _survey(tag: String) -> void:
	if not "--survey" in OS.get_cmdline_user_args():
		return
	await create_timer(6.0).timeout
	var s := current_scene
	print("SURVEY %s static mem %.0f MB, nodes %d, objects %d" % [tag, OS.get_static_memory_usage() / 1048576.0, Performance.get_monitor(Performance.OBJECT_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_COUNT)])
	for top in ["Landmarks", "Structures", "Scatter", "Trails", "Town", "Outpost"]:
		var r := s.find_child(top, false, false)
		if r == null:
			continue
		var n := 0
		var scripts := {}
		var groups := {}
		var conns := 0
		var stack: Array = [r]
		while not stack.is_empty():
			var x: Node = stack.pop_back()
			n += 1
			stack.append_array(x.get_children())
			if x.get_script():
				var k := (x.get_script() as Script).resource_path.get_file()
				scripts[k] = int(scripts.get(k, 0)) + 1
			for g in x.get_groups():
				if not String(g).begins_with("_"):
					groups[g] = int(groups.get(g, 0)) + 1
			for sig in x.get_signal_list():
				conns += x.get_signal_connection_list(sig.name).size()
		print("SURVEY %s/%s nodes %d conns %d\n   scripts %s\n   groups %s" % [tag, top, n, conns, scripts, groups])
