extends SceneTree
## Can you see into anything? Finds shapes whose inside shows: a broken pillar without a top, a pot without a
## bottom, a wall drawn from one side only. Every one-sided surface is drawn black from its front and in a colour of
## its own from its back, and pictures are taken of everything from all round. Any colour is a hole a player can look through.
##   LOAD_PACE=0 XDG_DATA_HOME=/tmp/save xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/hole_check.gd -- --scene=outpost|inside|beyond|castles|climb|items|cast --out=/tmp/holes [--part=0/3] [--only=name] [--at=x,y,z --size=m] [--tile=m]
##   then: python3 tools/holes_report.py /tmp/holes      (what, where, how big; --sheet draws the worst)
## --part=k/n does every n-th view, so that several can run side by side.

const PX := 1024
var TILE := 32.0
const SHADER := """shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
uniform vec3 id;
global uniform float hole_mode;
void fragment() {
	if (hole_mode < -0.5 && !FRONT_FACING) {
		discard;
	}
	if (hole_mode > 1.5) {
		float l = 0.25 + 0.6 * abs(dot(normalize(cross(dFdx(VERTEX), dFdy(VERTEX))), normalize(vec3(0.3, 0.8, 0.5))));
		ALBEDO = FRONT_FACING ? vec3(l) : vec3(1.0, 0.0, 0.7);
	} else if (FRONT_FACING && hole_mode > -0.5) {
		ALBEDO = vec3(0.0);
	} else if (hole_mode == 0.0) {
		ALBEDO = id;
	} else {      // how far away: this back (1), or what the game shows in its place (-1)
		// three digits of 190 steps, all above 64: opengl3 gives darker ones back a little off
		float d = clamp(-VERTEX.z / 1024.0, 0.0, 0.99999) * 190.0;
		float r = floor(d);
		float g = floor(fract(d) * 190.0);
		float b = floor(fract(fract(d) * 190.0) * 190.0);
		ALBEDO = (vec3(r, g, b) + 64.0) / 255.0;
	}
}"""

var args := {"scene": "outpost", "out": "/tmp/holes", "part": "0/1", "only": ""}
var part := 0
var own := 0            # which of them this is, in the names of the files
var parts := 1
var turn := 0
var scene: Node
var cam: Camera3D
var shader: Shader
var two_sided: StandardMaterial3D
var unseen: ShaderMaterial
var kinds := {}          # material -> 0 one-sided, 1 two-sided, 2 see-through or not checked
var dressed := {}        # Mesh -> the same mesh in checking colours
var ids := []            # what each colour is
var log_file: FileAccess
var shots := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	part = int(args.part.get_slice("/", 0))
	own = part
	TILE = float(args.get("tile", "32"))
	parts = int(args.part.get_slice("/", 1))
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(args.out)
	log_file = FileAccess.open("%s/views_%d.jsonl" % [args.out, part], FileAccess.WRITE)
	root.size = Vector2i(PX, PX)
	root.mesh_lod_threshold = 0.0
	RenderingServer.render_loop_enabled = false
	RenderingServer.global_shader_parameter_add("hole_mode", RenderingServer.GLOBAL_VAR_TYPE_FLOAT, 0.0)
	shader = Shader.new()
	shader.code = SHADER
	two_sided = StandardMaterial3D.new()
	two_sided.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	two_sided.albedo_color = Color.BLACK
	two_sided.cull_mode = BaseMaterial3D.CULL_DISABLED
	unseen = ShaderMaterial.new()
	unseen.shader = Shader.new()
	unseen.shader.code = "shader_type spatial;\nrender_mode unshaded;\nvoid vertex() { POSITION = vec4(2.0, 2.0, 2.0, 1.0); }\nvoid fragment() { discard; }"
	await call("_scene_" + args.scene)
	log_file.close()
	print("HOLES %s part %d: %d views, %d surfaces, %.0f s" % [args.scene, part, shots, ids.size(), Time.get_ticks_msec() / 1000.0])
	OS.kill(OS.get_process_id())


func _camera(parent: Node) -> void:
	cam = Camera3D.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	cam.environment = env
	cam.far = 1000.0
	parent.add_child(cam)
	cam.make_current()


# ---------------------------------------------------------------- the scenes

func _scene_outpost() -> void:
	await _load_town()
	var town := scene.find_child("Town", true, false) as TownBuilder
	_dress(scene)
	if args.has("at"):      # a closer look at some places: --at=x,y,z/x,y,z --size=3
		for at: String in args.at.split("/"):
			var f := at.split_floats(",")
			await _all_round(Vector3(f[0], f[1], f[2]), float(args.get("size", "3")), [15.0, 50.0])
		return
	var spots: Array[Vector2] = []
	for x in range(-168, 169, int(TILE)):
		for z in range(-290, 97, int(TILE)):
			spots.append(Vector2(x, z))
	for p in spots:
		if args.only != "" and not Rect2(p - Vector2.ONE * TILE * 0.5, Vector2.ONE * TILE).has_point(_xz(args.only)):
			continue
		await _all_round(Vector3(p.x, town.ground.height(p.x, p.y) + 3.0, p.y), TILE, [28.0, 62.0], 4)


## Inside every house of the town, from many spots at eye height.
func _scene_inside() -> void:
	await _load_town()
	var town := scene.find_child("Town", true, false) as TownBuilder
	_dress(scene)
	for b: Variant in town.buildings:
		var n: Node3D = b.get("node", b.get("root"))
		if args.only != "" and not String(n.name).contains(args.only):
			continue
		var s: Dictionary = b.get("spec", b)
		var size := Vector2(s.get("w", 9.0), s.get("d", 8.0))
		var floors := [1.7, float(s.get("h1", 3.8)) + 1.85] if s.get("stairs", false) else [1.7]
		for y: float in floors:
			for fx: float in [-0.32, 0.0, 0.32]:
				for fz: float in [-0.32, 0.0, 0.32]:
					var eye := n.global_transform * Vector3(fx * size.x, y, fz * size.y)
					for k in 6:
						await _look(String(n.name), eye, eye + n.global_basis * Vector3(sin(TAU * k / 6.0), -0.35, cos(TAU * k / 6.0)), 75.0)


func _scene_beyond() -> void:
	scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
	BeyondTravel.pending_spawn = &"verdant_gate"
	root.add_child(scene)
	current_scene = scene
	await scene.world_ready
	while not scene.north_ready:
		await process_frame
	_still(scene)
	await create_timer(10.0).timeout
	print("HOLES ready after %.0f s" % (Time.get_ticks_msec() / 1000.0))
	paused = true
	_still(scene)      # messages and weather that came meanwhile
	for p in scene.find_children("*", "GPUParticles3D", true, false):
		p.visible = false
	_camera(scene)
	var seen := {}
	for area: Node in scene.get_children():
		if String(area.name) in ["Terrain", "GroundCover", "Mobs", "HUD", "Player"]:
			area.process_mode = Node.PROCESS_MODE_DISABLED
			if area is Node3D:      # hills would stand in the way
				area.visible = false
			continue
		_dress(area)
		for thing: Node in area.get_children():
			var nm := "%s/%s" % [area.name, thing.name]
			if args.only != "" and not Array(args.only.split(",")).any(func(o: String) -> bool: return nm.contains(o)):
				continue
			await _thing(nm, thing, seen)


## The castles as somebody walking through them sees them. No land, so this loads in half a minute.
func _scene_castles() -> void:
	var walk: Dictionary = load("res://tests/castle_walk_test.gd").get_script_constant_map().ROUTES
	scene = Node3D.new()
	root.add_child(scene)
	current_scene = scene
	_camera(scene)
	var gen := BeyondWorldGen.new()
	gen.generate()
	for castle: String in BeyondWorldGen.CASTLES:
		if args.only != "" and castle != args.only:
			continue
		var info: Array = BeyondWorldGen.CASTLES[castle]
		var node := Node3D.new()
		node.name = castle.replace(" ", "")
		node.set_meta("landmark_name", castle)
		scene.add_child(node)
		await BeyondCastles.build(node, gen, BeyondLandmarks.CASTLE_THEMES[gen.biome_at(info[0].x, info[0].y)], 4242)
		_still(scene)
		_dress(node)
		var spots: Array = node.get_meta("garrison_spots", [])
		for r: Array in walk.values():
			for i in r.size():
				spots = spots + [r[i], (r[i] as Vector3).lerp(r[mini(i + 1, r.size() - 1)], 0.5)]
		for p: Vector3 in spots:
			var eye := p + Vector3(0, 1.7, 0)
			for k in 6:
				await _look(castle, eye, eye + Vector3(sin(TAU * k / 6.0), [-0.2, 0.35][k % 2], cos(TAU * k / 6.0)), 80.0)
		for x in range(-60, 61, 40):
			for z in range(-60, 61, 40):
				for y in [10, 40]:
					await _all_round(Vector3(x, y, z), 40.0, [28.0, 62.0], 4)
		node.free()


## The climb of the first evening, from its own road: where the player walks and jumps, looking all round.
func _scene_climb() -> void:
	scene = Node3D.new()
	root.add_child(scene)
	current_scene = scene
	_camera(scene)
	var trail := ClimbTrail.new()
	trail.arrival = Vector3(-70, 0, 38)
	scene.add_child(trail)
	while not trail.is_built:
		await process_frame
	_still(scene)
	_dress(trail)
	var last := Vector3.INF
	for step: Dictionary in trail.course.route:
		var eye: Vector3 = trail.to_global(step.p) + Vector3(0, 2.0, 0)
		if eye.distance_to(last) < 2.5:
			continue
		last = eye
		for k in 8:
			await _look("climb", eye, eye + Vector3(sin(TAU * k / 8.0), [-0.5, 0.3][k % 2], cos(TAU * k / 8.0)), 80.0)


## Whatever a node and its children draw: the whole of it in tiles, scattered things one of each.
func _thing(nm: String, thing: Node, seen: Dictionary) -> void:
	var tiles := {}
	var whole := AABB()
	for g: Node in [thing] + thing.find_children("*", "GeometryInstance3D", true, false):
		if g is MeshInstance3D and g.mesh and g.is_visible_in_tree():
			_tile(tiles, g.global_transform * g.get_aabb())
			whole = g.global_transform * g.get_aabb() if not whole.has_volume() else whole.merge(g.global_transform * g.get_aabb())
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh and g.is_visible_in_tree():
			var mm: MultiMesh = g.multimesh
			if seen.has(mm.mesh) or mm.instance_count == 0:
				continue
			if args.has("count"):
				continue
			seen[mm.mesh] = true
			for i in [0, mm.instance_count / 2]:
				var b: AABB = g.global_transform * mm.get_instance_transform(i) * mm.mesh.get_aabb()
				await _all_round(b.get_center(), clampf(b.size.length(), 0.4, 60.0), [28.0, 60.0], 4)
	if args.has("count"):      # how much there is to look at, without looking
		print("HOLES %5d tiles  %s" % [tiles.size(), nm])
		return
	if whole.has_volume() and whole.size.length() < TILE:      # small enough to see all of it closer by
		await _all_round(whole.get_center(), whole.size.length(), [28.0, 62.0], 4)
		return
	for c: Vector3 in tiles.values():
		await _all_round(c, TILE, [28.0, 62.0], 4)


func _tile(tiles: Dictionary, b: AABB) -> void:
	if b.size.length() > 700.0:
		return
	for x in range(floori(b.position.x / TILE), ceili(b.end.x / TILE)):
		for y in range(floori(b.position.y / TILE), ceili(b.end.y / TILE)):
			for z in range(floori(b.position.z / TILE), ceili(b.end.z / TILE)):
				tiles[Vector3i(x, y, z)] = (Vector3(x, y, z) + Vector3.ONE * 0.5) * TILE


## Everything a player can hold, drop, find or open, each by itself.
func _scene_items() -> void:
	scene = Node3D.new()
	root.add_child(scene)
	_camera(scene)
	var secrets: Script = load("res://scripts/secrets/secret_catalog.gd")
	PlayerData.register_items(secrets.ITEMS)
	var made := {}
	for id in ItemCatalog.all_ids():
		if ItemCatalog.get_item(StringName(id)).get("kind", "") == "weapon":
			made[id] = func() -> Node3D: return ItemVisuals.build(StringName(id))
	for id: Variant in LootCatalog.art_ids():
		made[str(id)] = func() -> Node3D: return LootModels.build(StringName(str(id)))
	for kind: String in ChestModels.KINDS:
		for open in 2:
			made["chest %s %s" % [kind, ["shut", "open"][open]]] = func() -> Node3D:
				var n := Node3D.new()
				scene.add_child(n)
				var info := ChestModels.make(n, kind, 1234)
				if open:
					(info.pivot as Node3D).rotation.x = info.open
					(info.pivot as Node3D).position += info.slide
				return n
	var k := 0
	for id: String in made:
		k += 1
		if k % parts != part or args.only != "" and not id.contains(args.only):
			continue
		var n: Node3D = (made[id] as Callable).call()
		if n == null:
			continue
		if n.get_parent() == null:
			scene.add_child(n)
		n.name = id.validate_node_name()
		_dress(n)
		var box := AABB()
		for g: Node in [n] + n.find_children("*", "MeshInstance3D", true, false):
			if g is MeshInstance3D and g.mesh and g.visible:
				var one: AABB = g.global_transform * g.get_aabb()
				box = one if not box.has_volume() else box.merge(one)
		turn = 0
		var all := parts
		parts = 1      # the things are shared out, not the views
		part = 0
		await _all_round(box.get_center(), maxf(box.size.length(), 0.05), [20.0, 60.0] if id.begins_with("chest") else [20.0, -50.0], 6)
		parts = all
		part = own
		n.free()


## Every monster, mount, set of clothes and named person, each by itself, standing and mid-stride.
func _scene_cast() -> void:
	scene = Node3D.new()
	root.add_child(scene)
	current_scene = scene
	_camera(scene)
	var stage := StaticBody3D.new()
	var ground := CollisionShape3D.new()
	ground.shape = WorldBoundaryShape3D.new()
	stage.add_child(ground)
	scene.add_child(stage)
	var bodies: GDScript = load("res://tests/cloth_motions.gd")
	var clothes: Dictionary = load("res://tests/cloth_test.gd").get_script_constant_map()
	var wardrobe: GDScript = load("res://scripts/characters/wardrobe.gd")
	var made := {}
	for id: StringName in MobCatalog.MOBS:
		made["mob %s" % id] = func() -> Node3D:
			var r := MobRig.new()
			scene.add_child(r)
			r.setup(MobCatalog.get_def(id))
			MobDetail.dress(r)
			for i in 20:
				r._process(0.03)
			if r.sculpt:
				r.sculpt.follow(true)
			return r
	for m: Dictionary in load("res://scripts/mounts/mount_catalog.gd").MOUNTS:
		made["mount %s" % m.id] = func() -> Node3D:
			var r: Node3D = load("res://scripts/mounts/mount_rig.gd").new()
			scene.add_child(r)
			r.setup(m.look)
			for i in 20:
				r._process(0.03)
			return r
	for sex: String in ["male", "female"]:
		for c: String in clothes.CLASSES:
			made["garb %s %s" % [c, sex]] = bodies.person.bind(scene, "garb:%s:%s" % [c, sex], "idle")
		for t: String in clothes.SETS:
			made["set %s %s" % [t, sex]] = bodies.person.bind(scene, "%s:metal:%s" % [t, sex], "idle")
		for i in clothes.FOLK.size():
			if sex == "female" or i < 9:
				made["folk %s %s" % [clothes.FOLK[i], sex]] = bodies.person.bind(scene, "%s:metal:%s" % [clothes.FOLK[i], sex], "idle")
	for key: String in wardrobe.PERSONS:      # their own things: hats, satchels, scarves
		var p: Array = wardrobe.PERSONS[key]
		if p.size() > 2:
			var sex := "male" if ResourceLoader.exists("res://models/people/who_%s_chest_male.res" % p[2]) else "female"
			made["who %s" % p[2]] = func() -> Node3D:
				var a: Node3D = bodies.person(scene, "garb:metal:" + sex, "idle")
				a.look.set_garb(p[0], p[1], p[2])
				return a
	var k := 0
	for id: String in made:
		k += 1
		if k % parts != part or args.only != "" and not Array(args.only.split(",")).any(func(o: String) -> bool: return id.contains(o)):
			continue
		var n: Node3D = (made[id] as Callable).call()
		n.name = id.validate_node_name()
		if n is CharacterBody3D:
			for i in 30:
				await physics_frame
		n.process_mode = Node.PROCESS_MODE_DISABLED
		await process_frame
		for l in n.find_children("*", "Light3D", true, false):
			(l as Light3D).visible = false
		_dress(n)
		var box := AABB()
		for g: Node in n.find_children("*", "MeshInstance3D", true, false):
			if g is MeshInstance3D and g.mesh and g.is_visible_in_tree():
				var one: AABB = g.global_transform * g.mesh.get_aabb()
				box = one if not box.has_volume() else box.merge(one)
		if n is CharacterBody3D:
			box = AABB(Vector3(-0.6, 0, -0.6), Vector3(1.2, 2.1, 1.2))
		var all := parts
		parts = 1
		part = 0
		await _all_round(box.get_center(), box.size.length(), [15.0, -35.0], 4)
		parts = all
		part = own
		n.free()


func _load_town() -> void:
	SaveGame.intro_done = true
	scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	var town := scene.find_child("Town", true, false) as TownBuilder
	while town.buildings.size() < 39 or town.cache_status == "":
		await process_frame
	await create_timer(6.0).timeout
	_still(scene)
	for w in scene.find_children("*", "Node3D", true, false):
		if w is TheWall:      # leans over the town, and the pictures are taken from high up
			(w as TheWall).visible = false
	for n: String in ["NPCs", "Player"]:
		var g := scene.get_node_or_null(n)
		if g:
			g.visible = false
	paused = true
	_camera(scene)
	print("HOLES ready after %.0f s" % (Time.get_ticks_msec() / 1000.0))


func _still(top: Node) -> void:
	for v in root.find_children("*", "SubViewport", true, false):
		(v as SubViewport).render_target_update_mode = SubViewport.UPDATE_DISABLED
	for l in root.find_children("*", "CanvasLayer", true, false):
		(l as CanvasLayer).visible = false
	for l in top.find_children("*", "Light3D", true, false):
		(l as Light3D).visible = false
	var p: Node = top.get("player") if top.get("player") else top.get_node_or_null("Player")
	if p:
		p.process_mode = Node.PROCESS_MODE_DISABLED
		p.visible = false


func _xz(s: String) -> Vector2:
	var f := s.split_floats(",")
	return Vector2(f[0], f[1])


# ---------------------------------------------------------------- the colours

func _kind(m: Material) -> int:
	if m == null:
		return 0
	if not kinds.has(m):
		var k := 0
		if m is ShaderMaterial and m.shader:
			var code: String = m.shader.code
			if "cloth" in m.shader.resource_path:      # its frayed edge is cut away, the rest is whole
				k = 1 if "cull_disabled" in code else 0
			elif "cull_front" in code or RegEx.create_from_string("\\bALPHA\\w*\\s*[-+*]?=|\\bdiscard\\b|blend_(add|mix)").search(code):
				k = 2
			elif "cull_disabled" in code:
				k = 1
		elif m is BaseMaterial3D:
			if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or m.cull_mode == BaseMaterial3D.CULL_FRONT or m.billboard_mode != BaseMaterial3D.BILLBOARD_DISABLED:
				k = 2
			elif m.cull_mode == BaseMaterial3D.CULL_DISABLED:
				k = 1
		kinds[m] = k
	return kinds[m]


func _paint(m: Material, what: String) -> Material:
	match _kind(m):
		1: return two_sided
		2: return unseen
	ids.append(what)
	var n := ids.size()
	var out := ShaderMaterial.new()
	out.shader = shader
	out.set_shader_parameter("id", Vector3((n & 63) * 3 + 66, ((n >> 6) & 63) * 3 + 66, ((n >> 12) & 63) * 3 + 66) / 255.0)
	log_file.store_line(JSON.stringify({"id": n, "what": what}))
	return out


func _called(m: Material) -> String:
	if m == null:
		return "no material"
	if m.resource_name != "":
		return m.resource_name
	if m.resource_path != "":
		return m.resource_path.get_file()
	return m.shader.resource_path.get_file() if m is ShaderMaterial and m.shader else m.get_class()


func _dress(top: Node) -> void:
	for n: Node in [top] + top.find_children("*", "GeometryInstance3D", true, false):
		if not n is GeometryInstance3D:
			continue
		var g: GeometryInstance3D = n
		if g.visibility_range_begin > 0.0 or g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY or not (g is MeshInstance3D or g is MultiMeshInstance3D):
			g.visible = false      # plain stand-ins for far away, particles, writing
			continue
		g.visibility_range_end = 0.0
		var path := String(scene.get_path_to(g))
		if g is MeshInstance3D and g.mesh:
			for s in g.mesh.get_surface_count():
				var m: Material = g.material_override if g.material_override else g.get_active_material(s)
				g.set_surface_override_material(s, _paint(m, "%s | %s | %s" % [path, s if not g.mesh is ArrayMesh else "%d %s" % [s, g.mesh.surface_get_name(s)], _called(m)]))
		elif g is MultiMeshInstance3D and g.multimesh and g.multimesh.mesh:
			var key := [g.multimesh.mesh, g.material_override]
			if not dressed.has(key):
				var copy: Mesh = g.multimesh.mesh.duplicate()
				for s in copy.get_surface_count():
					var m: Material = g.material_override if g.material_override else g.multimesh.mesh.surface_get_material(s)
					var p := _paint(m, "%s | %d | %s" % [path, s, _called(m)])
					if copy is PrimitiveMesh:
						copy.material = p
					else:
						copy.surface_set_material(s, p)
				dressed[key] = copy
			g.multimesh.mesh = dressed[key]
		g.material_override = null
		g.material_overlay = null


# ---------------------------------------------------------------- the pictures

func _all_round(c: Vector3, size: float, pitches := [28.0, 62.0], sides := 8) -> void:
	for k in pitches.size():
		for i in sides if k == 0 else 4:
			var yaw := TAU * (i + 0.5 * k) / (sides if k == 0 else 4)
			var up := deg_to_rad(pitches[k])
			var from := Vector3(sin(yaw) * cos(up), sin(up), cos(yaw) * cos(up))
			cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			cam.size = size * 1.05
			await _take(c + from * (maxf(size * 1.5, 1.5) if args.has("at") or args.scene == "items" else (130.0 if args.scene in ["outpost", "inside"] else 400.0)), c)      # far enough off that no roof is cut open


func _look(_name: String, from: Vector3, to: Vector3, fov: float) -> void:
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = fov
	cam.far = 16.0
	await _take(from, to)


func _take(from: Vector3, to: Vector3) -> void:
	turn += 1
	if turn % parts != part:
		return
	cam.look_at_from_position(from, to)
	RenderingServer.camera_set_transform(cam.get_camera_rid(), cam.global_transform)      # at once, not with the next frame
	RenderingServer.global_shader_parameter_set("hole_mode", 0.0)
	if shots % 40 == 0:
		await process_frame
		cam.make_current()
	RenderingServer.force_draw(false)
	shots += 1
	var what := _picture()
	if what.count(0) == what.size():
		return
	RenderingServer.global_shader_parameter_set("hole_mode", 1.0)
	RenderingServer.force_draw(false)
	var far := _picture()
	RenderingServer.global_shader_parameter_set("hole_mode", -1.0)
	RenderingServer.force_draw(false)
	var behind := _picture()
	RenderingServer.global_shader_parameter_set("hole_mode", 2.0)
	RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/v%d_%05d.jpg" % [args.out, own, shots], 0.8)
	var f := FileAccess.open("%s/v%d_%05d.bin" % [args.out, own, shots], FileAccess.WRITE)
	f.store_buffer(what.compress(FileAccess.COMPRESSION_DEFLATE))
	f.close()
	f = FileAccess.open("%s/v%d_%05d.far" % [args.out, own, shots], FileAccess.WRITE)
	f.store_buffer(far.compress(FileAccess.COMPRESSION_DEFLATE))
	f.close()
	f = FileAccess.open("%s/v%d_%05d.beh" % [args.out, own, shots], FileAccess.WRITE)
	f.store_buffer(behind.compress(FileAccess.COMPRESSION_DEFLATE))
	f.close()
	var t := cam.global_transform
	log_file.store_line(JSON.stringify({"view": "v%d_%05d" % [own, shots], "part": own, "ortho": cam.size if cam.projection == Camera3D.PROJECTION_ORTHOGONAL else 0.0, "fov": cam.fov,
		"o": [t.origin.x, t.origin.y, t.origin.z], "x": [t.basis.x.x, t.basis.x.y, t.basis.x.z], "y": [t.basis.y.x, t.basis.y.y, t.basis.y.z], "z": [t.basis.z.x, t.basis.z.y, t.basis.z.z]}))
	log_file.flush()


func _picture() -> PackedByteArray:
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img.get_data()
