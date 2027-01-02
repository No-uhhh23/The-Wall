extends SceneTree
## Step 1 of the map's drawings of castles, towns and places: looks at each real one from the south and above, and keeps
## its colours, its faces' directions and its depth for tools/map/draw_places.py to draw in ink. About 5 minutes:
##   LOAD_PACE=0 XDG_DATA_HOME=/tmp/shoot xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tools/map/shoot_places.gd -- --out=DIR [--only=Duskhold,Candlewake]
## With --town the houses of the Outpost instead (and the Heart Tree, the Duel Ring...), for art/map/town/; 2 minutes.
var pitch := 42.0        # degrees down; the town's sheet is a plan, so its houses are seen from higher up
const MOST := 1400       # pixels, the longer side
const LAYER := 1 << 19

var out := "/tmp/places"
var only := PackedStringArray()
var scene: Node
var vp := SubViewport.new()
var cam := Camera3D.new()
var facing := ShaderMaterial.new()
var depth := ShaderMaterial.new()
var index := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
	_run.call_deferred()


func _say(t: String) -> void:
	print("SHOOT ", t)


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(out)
	RenderingServer.render_loop_enabled = false
	if "--town" in OS.get_cmdline_user_args():
		pitch = 52.0
		SaveGame.new_game("metal", "male")
		SaveGame.intro_done = true
		root.get_node("Journey").set("intro_pending", false)
		scene = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		current_scene = scene
		var outpost: Node = scene.find_child("Outpost", true, false)
		while not outpost.is_built:
			await process_frame
		for i in 60:
			await process_frame
		_ready_to_shoot()
		for h: Dictionary in MapCharts.TownChart.read(outpost).houses:
			var n := outpost.find_child(h.name, true, false) as Node3D
			if n:
				await _shoot(h.name, n, Vector3(h.at.x, n.global_position.y, h.at.y))
			else:
				_say("no node for " + h.name)
		_finish()
		return
	BeyondTravel.pending_spawn = &"verdant_gate"
	scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
	root.add_child(scene)
	current_scene = scene
	await scene.world_ready
	while not scene.north_ready or not scene.rim_ready:
		await process_frame
	for i in 60:
		await process_frame
	_ready_to_shoot()
	var done := {}
	for l: Node in scene.find_children("*", "Node3D", true, false):
		var nm := String(l.get_meta("landmark_name", ""))
		if nm == "" or nm == "Floating Isle" or done.has(nm) or (not only.is_empty() and not nm in only):
			continue
		if l.has_meta("place") or BeyondTowns.TOWNS.values().any(func(t: Dictionary) -> bool: return t.name == nm):
			continue
		done[nm] = true
		await _shoot(nm, l, (l as Node3D).global_position)
	var keepers := scene.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is BeyondPlaceKeeper)
	for key: StringName in BeyondPlaces.PLACES:
		var t: String = BeyondPlaces.PLACES[key].title
		if BeyondPlaces.PLACES[key].kind == "pass" or (not only.is_empty() and not t in only):
			continue
		var r: Node3D = await keepers[0].raise(key)
		for i in 5:
			await process_frame
		await _shoot(t, r, r.global_position)
	var p: Node3D = scene.get_node_or_null("Player")
	p = p if p else scene.get("player")
	p.process_mode = Node.PROCESS_MODE_DISABLED
	for id: String in BeyondTowns.TOWNS:
		var nm: String = BeyondTowns.TOWNS[id].name
		if not only.is_empty() and not nm in only:
			continue
		p.global_position = BeyondTowns.spot(id, "gate").origin + Vector3.UP
		var life: Node = scene.get_node("Towns")
		await create_timer(6.0).timeout
		await _shoot(nm, life.bodies[id], BeyondTowns.frame(id).origin)
	_finish()


func _finish() -> void:
	FileAccess.open(out + "/index.json", FileAccess.WRITE).store_string(JSON.stringify(index, "\t"))
	_say("done after %d s" % (Time.get_ticks_msec() / 1000))
	OS.kill(OS.get_process_id())


func _ready_to_shoot() -> void:
	_say("land ready after %d s" % (Time.get_ticks_msec() / 1000))
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.disable_3d = true
	var lines := "void fragment() { vec3 v = %s; ALBEDO = mix(v / 12.92, pow((v + 0.055) / 1.055, vec3(2.4)), step(0.04045, v)); }"
	facing.shader = Shader.new()
	facing.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled, fog_disabled;" + lines % "(INV_VIEW_MATRIX * vec4(normalize(FRONT_FACING ? NORMAL : -NORMAL), 0.0)).xyz * 0.5 + 0.5"
	depth.shader = Shader.new()
	depth.shader.code = "shader_type spatial; render_mode unshaded, cull_disabled, fog_disabled; uniform float reach = 400.0;" + lines % "vec3(floor(clamp(-VERTEX.z / reach, 0.0, 1.0) * 255.0) / 255.0, fract(clamp(-VERTEX.z / reach, 0.0, 1.0) * 255.0), 1.0)"
	vp.transparent_bg = true
	vp.world_3d = root.world_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.mesh_lod_threshold = 0.0
	root.add_child(vp)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.cull_mask = LAYER
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	cam.environment = env
	vp.add_child(cam)
	cam.current = true


func _shoot(nm: String, place: Node, at: Vector3) -> void:
	var tilt := Basis.from_euler(Vector3(deg_to_rad(-pitch), 0, 0))
	var lo := Vector2.INF
	var hi := -Vector2.INF
	var parts: Array = []
	for g: GeometryInstance3D in place.find_children("*", "GeometryInstance3D", true, false):
		if g is GPUParticles3D or g is CPUParticles3D or g is Label3D or not g.is_visible_in_tree() or g.visibility_range_begin > 0.0:
			continue
		if g is MeshInstance3D and g.skeleton != NodePath("") and g.get_node_or_null(g.skeleton) is Skeleton3D:
			continue      # people
		var box: AABB = g.global_transform * g.get_aabb()
		if box.size.length() < 0.05 or box.size.length() > 420.0 or Vector2(box.get_center().x - at.x, box.get_center().z - at.z).length() > 110.0:
			continue
		parts.append([g, g.layers, g.visibility_range_end, g.material_override])
		for i in 8:
			var c := (box.get_endpoint(i) - at) * tilt
			lo = lo.min(Vector2(c.x, c.y))
			hi = hi.max(Vector2(c.x, c.y))
	if parts.is_empty():
		_say("%s: nothing stands there" % nm)
		return
	lo = lo.max(Vector2(-110, -110)) - Vector2.ONE
	hi = hi.min(Vector2(110, 130)) + Vector2.ONE
	var wide := hi - lo
	var k := minf(MOST / maxf(wide.x, wide.y), 24.0)
	vp.size = Vector2i((wide * k).ceil())
	cam.keep_aspect = Camera3D.KEEP_HEIGHT
	cam.size = vp.size.y / k
	cam.near = 1.0
	cam.far = 400.0
	var mid := (lo + hi) * 0.5
	cam.global_transform = Transform3D(tilt, at + tilt * Vector3(mid.x, mid.y, 200.0))
	for e: Array in parts:
		e[0].layers = LAYER
		e[0].visibility_range_end = 0.0
	var file := nm.to_lower().replace(" ", "_").replace("'", "")
	var leafy := parts.filter(func(e: Array) -> bool: return _cut_out(e[0]))
	for pass_i in 4 if not leafy.is_empty() else 3:      # leaves are cards with holes: kept apart, told by what goes when they go
		vp.debug_draw = Viewport.DEBUG_DRAW_UNSHADED if pass_i in [0, 3] else Viewport.DEBUG_DRAW_DISABLED
		for e: Array in parts:
			e[0].material_override = e[3] if pass_i in [0, 3] else (facing if pass_i == 1 else depth)
		for e: Array in leafy:
			e[0].layers = LAYER if pass_i == 0 else 0
		await process_frame
		for i in 2:
			RenderingServer.force_draw(false)
		vp.get_texture().get_image().save_png("%s/%s_%s.png" % [out, file, ["colour", "facing", "depth", "bare"][pass_i]])
	for e: Array in parts:
		e[0].layers = e[1]
		e[0].visibility_range_end = e[2]
		e[0].material_override = e[3]
	index[file] = {"name": nm, "x": at.x, "z": at.z, "k": k, "left": lo.x, "top": -hi.y, "wide": vp.size.x / k, "high": vp.size.y / k}
	_say("%s: %d pieces, %d x %d" % [nm, parts.size(), vp.size.x, vp.size.y])


static func _cut_out(g: GeometryInstance3D) -> bool:
	var mats: Array = [g.material_override]
	var mesh: Mesh = g.mesh if g is MeshInstance3D else (g.multimesh.mesh if g is MultiMeshInstance3D and g.multimesh else null)
	if mesh and g.material_override == null:
		for i in mesh.get_surface_count():
			mats.append(g.get_surface_override_material(i) if g is MeshInstance3D and g.get_surface_override_material(i) else mesh.surface_get_material(i))
	for m: Material in mats:
		if m is BaseMaterial3D and m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return true
		if m is ShaderMaterial and m.shader and (m.shader.code.contains("ALPHA_SCISSOR") or m.shader.code.contains("discard")):
			return true
	return false
