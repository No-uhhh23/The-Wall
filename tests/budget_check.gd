extends SceneTree
## Is anything in the game too heavy? Loads a scene once, stands at fixed spots, and counts what every single
## asset costs there. Names whatever is over its limit (docs/QUALITY_BAR.md, "Speed") and ends with exit code 1.
##   LOAD_PACE=0 XDG_DATA_HOME=/tmp/save xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/budget_check.gd -- --scene=outpost|beyond|mobs [--top=8] [--only=lantern,plaza]
## Counting, not timing: the same on every computer, no graphics card needed. About 2 minutes for the outpost,
## 4 beyond the Wall, seconds for the monsters. Triangles are what is drawn at that distance (detail levels and distance fades counted);
## shadows are listed on their own. Freezes and frame times: tests/load_stall_test.gd, tests/perf_probe.gd.

## One asset, all of it: [triangles, draw calls, lights, scripts running every frame] up close,
## then [triangles, draw calls] that are left of it FAR metres away. Small things must be gone by then.
const FAR := 200.0
const KIND := {
	"person": [125000, 22, 0, 12, 0, 0], "player": [125000, 26, 0, 40, 0, 0],
	"monster": [40000, 36, 1, 4, 10000, 24], "boss": [90000, 60, 3, 8, 90000, 60],
	"house": [300000, 100, 6, 2, 60000, 25], "prop": [60000, 16, 2, 2, 10000, 6],
	"small place": [200000, 80, 5, 2, 40000, 25], "hidden place": [250000, 60, 5, 3, 40000, 15],
	"landmark": [350000, 120, 12, 3, 150000, 60], "castle": [320000, 145, 24, 3, 150000, 80],
	"gate": [300000, 60, 5, 2, 60000, 20], "wonder": [300000, 40, 3, 2, 150000, 30],
	"town": [3000000, 350, 32, 12, 600000, 120], "find": [25000, 12, 1, 1, 0, 0]}
## One frame, from any of the spots: [triangles, draw calls, lights on screen, shadow triangles],
## then what the renderer really drew, shadows and all: [draw calls, triangles]
const VIEW := {"outpost": [8000000, 2500, 16, 6000000, 5000, 19000000], "beyond": [4000000, 2000, 16, 2500000, 3000, 6000000]}
## Everything that runs every frame while you stand still: nodes with a _process or _physics_process
const RUNNING := {"outpost": 400, "beyond": 300}
## A light with a shadow draws its surroundings again, up to six times
const SHADOW_LIGHTS := 0
## Over the limit on purpose: asset name -> why. Keep it short.
const ALLOWED := {
	"Windhallow": "counted whole it is 1.0M triangles, but 420k of them are the loose stones along 130 m of road and wall, drawn a cell at a time within 40 m, and 120k its rooms; seen from any one spot it draws no more than before its rebuilding",
}

const SPOTS := {
	"outpost": {   # eye xz + height above ground, target xz + height
		"lantern": [-3, 30, 2.2, 6, -10, 2.0], "market": [8, -12, 2.0, 0, -55, 2.5], "plaza": [0, -80, 2.6, 30, -124, 4],
		"forge": [82, -35, 2.5, 64, -60, 3], "north": [0, -110, 3, -40, -150, 5], "overlook": [0, 30, 25, 0, -40, 4]},
	"beyond": {
		"verdant_gate": [], "vale": [-1035, 412, 3, -1035, 300, 3], "thornwatch": [885, 1390, 5, 816, 1292, 8],
		"millbrook": [-814, 780, 5, -883, 682, 4], "mirefen_shallows": [], "shimmer_glade": [], "old_root_grove": [],
		"stonehorn_rise": [], "sunscar_mesa": []}}
var args := {"scene": "outpost", "top": "8", "only": ""}
var meshes := {}
var boxes := {}
var worst := {}      # "kind: what is over" -> [how many, the worst one, by how much]
var cam: Camera3D
var scene: Node
var bad: Array[String] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	RenderingServer.render_loop_enabled = false
	WorldTime.set_time(2, 14.0)
	if args.scene == "mobs":
		_mobs()
	else:
		await _load_scene()
		_assets()
		for n: String in SPOTS[args.scene]:
			if args.only == "" or n in args.only.split(","):
				await _view(n, SPOTS[args.scene][n])
	for w: String in worst:
		var l: Array = worst[w].slice(1)
		l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		bad.append("%s, limit %d, %d over: %s" % [w, worst[w][0], l.size(), ", ".join(l.slice(0, 5).map(func(e: Array) -> String: return "%s %d" % [e[1], e[0]]))])
	print("BUDGET %s: %s" % [args.scene, "PASS" if bad.is_empty() else "FAIL, %d over" % bad.size()])
	for b in bad:
		print("BUDGET over: ", b)
	quit(0 if bad.is_empty() else 1)


func _load_scene() -> void:
	if args.scene == "beyond":
		scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
		BeyondTravel.pending_spawn = &"verdant_gate"
	else:
		scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	if args.scene == "beyond":
		await scene.world_ready
		while not scene.north_ready:
			await process_frame
	else:
		var town := scene.find_child("Town", true, false) as TownBuilder
		while town.buildings.size() < 39 or town.cache_status == "":
			await process_frame
	var p: Node = scene.get("player") if scene.get("player") else scene.get_node_or_null("Player")
	if p:      # nobody kills them (a dead player is sent home, and the land with them)
		p.process_mode = Node.PROCESS_MODE_DISABLED
	await create_timer(12.0).timeout      # people and creatures arrive
	cam = Camera3D.new()
	cam.far = 6000.0
	cam.fov = 70.0
	scene.add_child(cam)
	print("BUDGET ready after %.0f s" % (Time.get_ticks_msec() / 1000.0))


## Detail levels of a mesh: per surface [[edge length, triangles], ...], the full one first.
func _mesh(m: Mesh) -> Array:
	if not meshes.has(m):
		var out: Array = []
		for s in m.get_surface_count():
			var d := RenderingServer.mesh_get_surface(m.get_rid(), s)
			var n: int = d.get("index_count", 0)
			if n == 0:
				n = d.get("vertex_count", 0)
			var wide: int = 4 if int(d.get("vertex_count", 0)) > 65535 else 2
			var l: Array = [[0.0, n / 3]]
			for e: Dictionary in d.get("lods", []):
				l.append([float(e.edge_length), (e.index_data as PackedByteArray).size() / wide / 3])
			out.append(l)
		meshes[m] = out
	return meshes[m]


## [mesh, how many times it is drawn] of a node, or nothing.
func _drawn(n: Node) -> Array:
	if n is MeshInstance3D and n.mesh:
		return [n.mesh, 1]
	if n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
		var mm: MultiMesh = n.multimesh
		return [mm.mesh, mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count]
	return []


## Triangles of what `_drawn` found, `away` metres from the camera, on a 1080p screen: the detail level the game picks.
func _tris(g: GeometryInstance3D, d: Array, away: float) -> int:
	var px := 2.0 * tan(deg_to_rad(70.0) * 0.5) / 1080.0     # size of one pixel, one metre away
	var size := g.global_basis.get_scale().x if g.is_inside_tree() else 1.0
	var sum := 0
	for l: Array in _mesh(d[0]):
		var t: int = l[0][1]
		for e: Array in l:
			if e[0] * size <= away * px * root.mesh_lod_threshold / maxf(g.lod_bias, 0.001):
				t = mini(t, e[1])
		sum += t * d[1]
	return sum


## Where it is. A MultiMesh often does not know its own box from here, so it is worked out once.
func _box(g: GeometryInstance3D) -> AABB:
	var b := g.get_aabb()
	if g is MultiMeshInstance3D and not b.has_volume():
		if not boxes.has(g):
			var mm: MultiMesh = g.multimesh
			var one := mm.mesh.get_aabb()
			for i in mm.instance_count:
				var t: Transform3D = mm.get_instance_transform(i)
				b = t * one if i == 0 else b.merge(t * one)
			boxes[g] = b
		b = boxes[g]
	return g.global_transform * b


## Everything a node and its children cost seen from close by: [triangles, draws, lights, running, far triangles, far draws, shadow lights]
func _cost(top: Node) -> Array:
	var c := [0, 0, 0, 0, 0, 0, 0]
	var stack: Array[Node] = [top]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n.is_processing() or n.is_physics_processing():
			c[3] += 1
		if n is OmniLight3D or n is SpotLight3D:
			c[2] += 1
			if n.shadow_enabled:
				c[6] += 1
		var d := _drawn(n)
		if d.is_empty() or not n.visible or n.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		if n.visibility_range_begin <= 5.0:
			c[0] += _tris(n, d, 0.0)
			c[1] += _mesh(d[0]).size()
		if n.visibility_range_begin <= FAR and (n.visibility_range_end == 0.0 or n.visibility_range_end > FAR):
			c[4] += _tris(n, d, FAR)
			c[5] += _mesh(d[0]).size()
	return c


func _judge(kind: String, nm: String, top: Node) -> void:
	var c := _cost(top)
	var lim: Array = KIND[kind]
	var words := ["triangles", "draws", "lights", "running scripts", "triangles from far away", "draws from far away"]
	print("ASSET %-12s %-28s %7d tris %4d draws %3d lights %3d running, far %7d tris %4d draws" % [kind, nm, c[0], c[1], c[2], c[3], c[4], c[5]])
	if ALLOWED.has(nm):
		return
	for i in 6:
		if c[i] > lim[i]:
			_over("%s: %s" % [kind, words[i]], nm, c[i], lim[i])
	if c[6] > SHADOW_LIGHTS:
		_over(kind + ": lights with shadows", nm, c[6], SHADOW_LIGHTS)


## Keeps one line per kind and fault: how many are over, and the five worst by name.
func _over(what: String, nm: String, n: int, limit: int) -> void:
	if not worst.has(what):
		worst[what] = [limit]
	worst[what].append([n, nm])


func _kids(path: String) -> Array:
	var n := scene.get_node_or_null(path)
	return n.get_children() if n else []


func _name(n: Node) -> String:
	var s: Variant = n.get("display_name")
	if s is String and s != "":
		return s
	if not String(n.name).begins_with("@"):
		return String(n.name)
	var called := String(n.get_child(0).name) if n.get_child_count() > 0 else n.get_class()      # says what it is and where
	return "%s at %.0f,%.0f" % [called if not called.begins_with("@") else n.get_child(0).get_class(), n.global_position.x, n.global_position.z] if n is Node3D else String(n.name)


func _assets() -> void:
	if args.scene == "outpost":
		for n: Node in _kids("NPCs"):
			_judge("person", _name(n), n)
		var town := scene.find_child("Town", true, false)
		var names := {}
		for b: Variant in town.buildings:
			names[String(b.get("node", b.get("root")).name)] = true
		for n: Node in town.get_children():
			if String(n.name) in GROUND or n is Light3D:
				continue
			_judge("house" if names.has(String(n.name)) else "prop", _name(n), n)
	else:
		for g: Array in [["Landmarks", "landmark"], ["Spawns", "gate"], ["Structures", "small place"], ["Wonders", "wonder"],
				["Towns", "town"], ["Secrets", "hidden place"], ["HiddenStashes", "find"], ["FallenNotes", "find"], ["Mobs", "monster"]]:
			for n: Node in _kids(g[0]):
				if n is Node3D and _cost(n)[1] > 0:
					var castle: bool = g[0] == "Landmarks" and BeyondWorldGen.CASTLES.keys().any(func(c: Variant) -> bool: return String(c).replace(" ", "") == String(n.name))
					_judge("castle" if castle else g[1], _name(n), n)
	var run := {}
	var stack: Array[Node] = [root]
	var total := 0
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if (n.is_processing() or n.is_physics_processing()) and n.can_process():
			total += 1
			var k: String = n.get_script().resource_path.get_file() if n.get_script() else n.get_class()
			run[k] = run.get(k, 0) + 1
	var keys := run.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return run[a] > run[b])
	print("RUNNING %d every frame: %s" % [total, ", ".join(keys.slice(0, 14).map(func(k: String) -> String: return "%s %d" % [k, run[k]]))])
	if total > RUNNING[args.scene]:
		bad.append("%d scripts run every frame (limit %d)" % [total, RUNNING[args.scene]])


## The laid ground, water and rock: only judged in a view
const GROUND := ["Grass", "Cobbles", "CliffWall", "Ground", "Plants", "Stream", "Terraces"]


func _ground(x: float, z: float) -> float:
	if args.scene == "beyond":
		return maxf(scene.gen.height_at(x, z), 0.0)
	return (scene.find_child("Town", true, false) as TownBuilder).ground.height(x, z)


## The asset a node belongs to: the child of its area ("Scatter/BOULDER" for scattered things).
func _owner(n: Node) -> String:
	var up: Array[String] = []
	var p := n
	while p and p != scene:
		up.push_front(String(p.name))
		p = p.get_parent()
	while up.size() > 1 and up[0] in ["Outpost", "Town"]:
		up.remove_at(0)
	if up[0] == "Scatter" and up.size() > 1 and up[1].begins_with("Cell_"):
		return "Scatter/" + up[1].get_slice("_", 3)
	return "/".join(up.slice(0, 2)) if up[0] in ["Landmarks", "Spawns", "Structures", "Wonders", "Towns", "Secrets", "Scatter", "Cavern"] else up[0]


func _view(nm: String, s: Array) -> void:
	var eye: Vector3
	var to: Vector3
	if s.is_empty():
		var g: Node3D = scene.get_node("Spawns/" + nm)
		eye = g.global_position + Vector3.UP * 2.5
		to = eye + g.global_basis.z * -20.0
	else:
		eye = Vector3(s[0], _ground(s[0], s[1]) + s[2], s[1])
		to = Vector3(s[3], _ground(s[3], s[4]) + s[5], s[4])
	cam.global_position = eye
	cam.look_at(to)
	cam.make_current()
	if args.scene == "beyond":
		var p: Node3D = scene.get("player")
		if p:
			p.global_position = eye + cam.global_basis.z * 3.0
		scene.terrain.viewer = cam
		scene.terrain.refresh_now(eye)
		var gc := scene.get_node_or_null("GroundCover")
		if gc:
			await gc.refresh_now()
	await create_timer(2.0).timeout
	cam.make_current()
	for i in 3:
		RenderingServer.force_draw(false)
		await process_frame
	var planes := cam.get_frustum()
	var sun_far := 0.0
	for l: DirectionalLight3D in scene.find_children("*", "DirectionalLight3D", true, false):
		if l.visible and l.shadow_enabled:
			sun_far = maxf(sun_far, l.directional_shadow_max_distance)
	var by := {}
	var sum := [0, 0, 0, 0]
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if (n is OmniLight3D or n is SpotLight3D) and n.is_visible_in_tree() and n.light_energy > 0.01:
			var r: float = n.omni_range if n is OmniLight3D else n.spot_range
			var far: float = n.global_position.distance_to(eye)
			if (not n.distance_fade_enabled or far < n.distance_fade_begin + n.distance_fade_length) \
					and far < 200.0 and planes.all(func(pl: Plane) -> bool: return pl.distance_to(n.global_position) < r):
				sum[2] += 1
		var d := _drawn(n)
		if d.is_empty() or not n.is_visible_in_tree():
			continue
		var g: GeometryInstance3D = n
		var box := _box(g)
		var mid := box.get_center().distance_to(eye)
		if mid < g.visibility_range_begin or (g.visibility_range_end > 0.0 and mid > g.visibility_range_end):
			continue
		var near := eye.distance_to(eye.clamp(box.position, box.end))
		var tris := _tris(g, d, near)
		var who := _owner(n)
		if not by.has(who):
			by[who] = [0, 0, 0]
		var seen: bool = g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY \
			and planes.all(func(pl: Plane) -> bool: return pl.distance_to(box.get_support(-pl.normal)) < 0.0)
		if seen:
			by[who][0] += tris
			by[who][1] += _mesh(d[0]).size()
			sum[0] += tris
			sum[1] += _mesh(d[0]).size()
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and near < sun_far:
			by[who][2] += tris
			sum[3] += tris
	print("VIEW %s: %.2fM tris, %d draws, %d lights, %.2fM shadow tris within %.0f m. Really drawn: %d draws, %.1fM tris" % [nm, sum[0] / 1e6, sum[1], sum[2], sum[3] / 1e6, sun_far,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])
	for i: int in [0, 1, 2]:
		var keys := by.keys()
		keys.sort_custom(func(a: String, b: String) -> bool: return by[a][i] > by[b][i])
		print("   most %s: %s" % [["triangles", "draws", "shadow triangles"][i], ", ".join(keys.slice(0, int(args.top)).map(func(k: String) -> String: return "%s %s" % [k, ("%.0fk" % (by[k][i] / 1000.0)) if i != 1 else str(by[k][i])]))])
	sum.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	sum.append(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	var lim: Array = VIEW[args.scene]
	for i in 6:
		if sum[i] > lim[i]:
			_over("view: " + ["triangles", "draws", "lights", "shadow triangles", "draws with shadows", "triangles with shadows"][i], nm, sum[i], lim[i])


func _mobs() -> void:
	scene = Node3D.new()
	root.add_child(scene)
	var bosses := MobCatalog.bosses()
	# A boss's armour is built on a worker thread. Without this only its bare body is counted.
	(load("res://scripts/bosses/boss_look.gd") as GDScript).set("build_now", true)
	for id: StringName in MobCatalog.ids():
		var m := Mob.create(id, 1)
		scene.add_child(m)
		_judge("boss" if id in bosses else "monster", String(id), m)
		m.free()
