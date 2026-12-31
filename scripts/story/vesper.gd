class_name Vesper
extends RefCounted
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## Vesper the Lamplighter, the same person wherever the story meets them: on the ridge above the Beacon,
## at the Drowned Temple, at the Shrine, on Highcrag Pass and at the end. A long charcoal cloak edged
## in old gold, the hood up, a pale face under ash hair, and a lantern whose flame never moves.
##
##   var v := Vesper.make(parent, at, player)      # stands there and turns to the player when near
##   await Vesper.leave(v)                         # the lantern flares, and there is nobody
##
## Face, hair and gown: PeopleRoster.LOOKS.vesper. Cloak and hood: CloakBuilder "vesper".

const Lamp := preload("res://scripts/story/steady_lantern.gd")
const ADVENTURER := "res://scenes/characters/adventurer.tscn"
const OWN_LAYER := 1 << 10      # what only their own small light falls on
const LOCKS := "res://models/people/hair_hooded.res"
const COLD := Color(0.70, 0.95, 1.0)


## Built a piece a frame out of sight; with `flare` the lantern blooms when they are ready.
static func make(parent: Node, at: Vector3, watch: Node3D = null, flare := false) -> Adventurer:
	var v: Adventurer = load(ADVENTURER).instantiate()
	v.name = "Vesper"
	v.display_name = "Vesper"
	v.class_id = "shadow"
	v.sex = "female"
	v.composed = true
	v.built_in_steps = true
	v.visible = false
	v.set_meta("story", true)
	v.add_to_group("story_npcs")
	v.add_to_group("story_voice")
	var brain := GuideBrain.new()
	brain.name = "GuideBrain"
	v.add_child(brain)
	parent.add_child(v)
	v.global_position = at + Vector3(0, 0.05, 0)
	brain.watch = watch
	if is_instance_valid(watch):
		var to := watch.global_position - at
		v.rotation.y = atan2(-to.x, -to.z)
	# Words are all that reach them here.
	for g in ["damageable", "players"]:
		v.remove_from_group(g)
	for n in ["Combatant", "NpcCombatBrain"]:
		if v.has_node(n):
			v.get_node(n).process_mode = Node.PROCESS_MODE_DISABLED
	_appear(v, flare)
	return v


static var _files := {}      # kept, so that the next time costs nothing


## Reads and sews what they wear on other threads; built without it, the first one stopped the picture for 57 ms.
static func read_ahead(tree: SceneTree) -> void:
	var people := CharacterLook.PEOPLE
	var need := [people + "body_female.res", people + "head_female.res", LOCKS, Wonder.DIR % "lantern", people + "patterns.res", people + "fabrics.res"]
	for slot: String in CharacterLook.GARB_SLOTS:
		need.append(people + ("folk_%s_female.res" if slot in ["legs", "feet"] else "folk_coat_%s_female.res") % slot)
	need = need.filter(func(p: String) -> bool: return not _files.has(p) and ResourceLoader.exists(p))
	for path: String in need:
		Reads.ask(path)
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await tree.process_frame
		_files[path] = ResourceLoader.load_threaded_get(path)
	if _hood == null:
		var id := PaceJobs.add_task(func() -> void: _scarf = _sew_scarf(); _hood = _sew_hood(), false, "vesper's hood")
		while not PaceJobs.task_done(id):
			await tree.process_frame
		PaceJobs.task_wait(id)
	if _bare.is_empty():
		var chest: Mesh = _files.get(people + CHEST)
		if chest:
			var id := PaceJobs.add_task(func() -> void: _bare[chest] = _without_collar(chest), false, "vesper's coat")
			while not PaceJobs.task_done(id):
				await tree.process_frame
			PaceJobs.task_wait(id)
	await CloakBuilder.warm("vesper", "female")


const CHEST := "folk_coat_chest_female.res"
static var _bare := {}      # their coat, and the same without its stand-up collar

## The scarf lies where the coat's collar stood; together they came through each other whenever the head moved.
static func take_collar(garb: MeshInstance3D) -> void:
	if _bare.has(garb.mesh):
		garb.mesh = _bare[garb.mesh]


static func _without_collar(coat: Mesh) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in coat.get_surface_count():
		var arr := coat.surface_get_arrays(s)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var kept := PackedInt32Array()
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		for i in range(0, idx.size(), 3):
			var mid := (verts[idx[i]] + verts[idx[i + 1]] + verts[idx[i + 2]]) / 3.0
			if mid.y < COLLAR or absf(mid.x) > 0.11:
				kept.append_array([idx[i], idx[i + 1], idx[i + 2]])
		arr[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, coat.surface_get_format(s) & ~((1 << Mesh.ARRAY_FORMAT_CUSTOM_BASE) - 1))
	return out


static func _appear(v: Adventurer, flare: bool) -> void:
	await read_ahead(v.get_tree())
	if not is_instance_valid(v) or not v.is_inside_tree():
		return
	await v.look.build_in_steps()
	if not is_instance_valid(v) or not v.is_inside_tree():
		return
	give_lantern(v)
	if flare:
		await _bloom(v, true)
	else:
		v.visible = true


## The lantern in their hand, or at their hip where hands are for fighting.
static func give_lantern(v: Adventurer, at_hip := false) -> void:
	var lamp := Lamp.new()
	lamp.name = "SteadyLantern"
	lamp.at_hip = at_hip
	v.add_child(lamp)


## Gone the way they always go. Frees them.
static func leave(v: Node3D) -> void:
	if not is_instance_valid(v):
		return
	await _bloom(v, false)
	if is_instance_valid(v):
		v.queue_free()


## Light swells out of the lantern until it hides them; when it draws in again they are there, or not.
static func _bloom(v: Node3D, there: bool) -> void:
	var parent := v.get_parent()
	var halo := Wonder.glint(1.0, COLD)
	parent.add_child(halo)
	halo.global_position = v.global_position + Vector3(0, 1.0, 0)
	var cam := v.get_viewport().get_camera_3d()
	if cam:      # in front of them, whoever looks
		halo.global_position += ((cam.global_position - halo.global_position) * Vector3(1, 0, 1)).normalized() * 0.8
	var soft := halo.material_override as StandardMaterial3D
	soft.proximity_fade_enabled = true
	soft.proximity_fade_distance = 0.7
	halo.scale = Vector3.ONE * 0.05
	var light := v.find_child("Lamp", true, false) as OmniLight3D
	var glow := light.light_energy if light else 0.0
	var tw := halo.create_tween().set_parallel()
	tw.tween_property(halo, "scale", Vector3.ONE * 6.0, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if light:
		tw.tween_property(light, "light_energy", 16.0, 0.30)
	await tw.finished
	if not is_instance_valid(v):
		return
	v.visible = there
	var out := halo.create_tween().set_parallel()
	out.tween_property(halo, "scale", Vector3(0.05, 9.0, 0.05) if not there else Vector3.ONE * 0.05, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if light:
		out.tween_property(light, "light_energy", glow, 0.45)
	await out.finished
	halo.queue_free()


## The sculpted lantern with its flame, standing on its foot at the origin; the ring to hold it by is RING up.
const RING := 0.352
const COLLAR := 1.385      # metres up the coat, where its collar begins

static func lantern(flame_col := COLD) -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "Iron"
	body.mesh = load(Wonder.DIR % "lantern")
	body.material_override = Wonder.look("vesper_lantern", "wonder_ware", {"base": Color(0.27, 0.20, 0.095), "deep": Color(0.05, 0.035, 0.02), "high": Color(0.62, 0.48, 0.24), "spot": Color(0.12, 0.10, 0.07), "spots": 0.5, "grain": Vector3.ONE * 45.0, "grain_amount": 0.4, "gloss": 0.5, "metal": 0.5, "baked": 0.0})
	root.add_child(body)
	var flame := MeshInstance3D.new()
	flame.name = "Flame"
	flame.mesh = _flame_mesh()
	flame.material_override = ArtStyle.glow(flame_col, 5.0)
	flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	flame.position.y = 0.075
	root.add_child(flame)
	var halo := Wonder.glint(1.15, flame_col)
	halo.name = "Halo"
	halo.position.y = 0.13
	halo.visibility_range_end = 160.0
	root.add_child(halo)
	return root


static var _flame: ArrayMesh

static func _flame_mesh() -> ArrayMesh:
	if _flame == null:
		var t := TownMesh.new()
		t.lathe(Vector3.ZERO, [Vector2(0.002, 0), Vector2(0.018, 0.014), Vector2(0.022, 0.032), Vector2(0.015, 0.064), Vector2(0.006, 0.092), Vector2(0, 0.112)], 12, "candle")
		var holder := Node3D.new()
		_flame = SecretMats.commit(t, holder, "Flame", false).mesh
		holder.free()
	return _flame


# --- the hood ------------------------------------------------------------------------------

static var _hood: ArrayMesh
static var _scarf: ArrayMesh

## A deep hood in the head's own space (CharacterLook.SCULPT_HEAD): over the crown, forward past the
## brow, close under the chin and out over the shoulders.
static func hood() -> MeshInstance3D:
	if _hood == null:
		_scarf = _sew_scarf()
		_hood = _sew_hood()
	var mi := MeshInstance3D.new()
	mi.name = "Hood"
	mi.mesh = _hood
	mi.material_override = CharacterMaterials.cloak("vesper", {"hood": 1.0, "cape_lift": 0.09, "flutter": 0.0, "cloth_length": 0.0001, "size": Vector2(0.9, 0.5)})
	var scarf := MeshInstance3D.new()
	scarf.name = "Scarf"
	scarf.mesh = _scarf
	scarf.material_override = mi.material_override.duplicate()
	(scarf.material_override as ShaderMaterial).set_shader_parameter("wool", Color(0.20, 0.155, 0.17))
	(scarf.material_override as ShaderMaterial).set_shader_parameter("rim_strength", 0.0)
	(scarf.material_override as ShaderMaterial).set_shader_parameter("cape_lift", 0.0)
	(scarf.material_override as ShaderMaterial).set_shader_parameter("worn", Color(0.31, 0.25, 0.26))
	mi.add_child(scarf)
	return mi


## Wool wound twice round the throat, under the chin and behind the hood's edges, down over the top of the coat.
static func _sew_scarf() -> ArrayMesh:
	const COLS := 48
	# height, half width, back, front: up the inside, over the first turn, a crease, over the second
	const CUT := [
		[-0.105, 0.056, 0.060, 0.040], [-0.066, 0.058, 0.062, 0.050], [-0.043, 0.069, 0.070, 0.070], [-0.047, 0.081, 0.080, 0.089],
		[-0.080, 0.089, 0.088, 0.103], [-0.098, 0.089, 0.089, 0.105], [-0.106, 0.084, 0.086, 0.100], [-0.104, 0.092, 0.092, 0.110],
		[-0.116, 0.103, 0.100, 0.124], [-0.140, 0.110, 0.106, 0.133], [-0.166, 0.110, 0.106, 0.133], [-0.186, 0.098, 0.096, 0.118]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_custom_format(0, SurfaceTool.CUSTOM_RGBA_FLOAT)
	for i in CUT.size():
		var c: Array = CUT[i]
		var turn := 0.0 if i < 7 else 1.0
		for j in COLS + 1:
			var a := TAU * j / COLS      # 0 is straight behind
			var ahead := maxf(-cos(a), 0.0)
			var out := smoothstep(1.0, 4.0, float(i))
			var soft := out * (0.0045 * sin(a * 5.0 + i * 1.1) + 0.0026 * sin(a * 11.0 - i * 1.7))
			var p := Vector3(sin(a) * (c[1] + soft), c[0], cos(a) * (lerpf(c[2], c[3], smoothstep(0.0, 0.7, ahead)) + soft))
			p.y += (0.010 * sin(a + 0.7) * (1.0 - 2.0 * turn) - 0.014 * ahead) * out      # wound aslant, lower before the throat
			st.set_uv(Vector2(float(j) / COLS, float(i) / CUT.size()))
			st.set_uv2(Vector2(0.2, 0.0))
			st.set_custom(0, Color(p.x, p.y, p.z, 0.0))
			st.add_vertex(p)
	for i in CUT.size() - 1:
		for j in COLS:
			var a := i * (COLS + 1) + j
			for q: int in [a, a + 1, a + COLS + 1, a + 1, a + COLS + 2, a + COLS + 1]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()


static func _sew_hood() -> ArrayMesh:
	const COLS := 44
	const ROWS := 30
	# down it: height, half width, how far back, how far forward, half the opening (radians)
	const CUT := [
		[0.000, 0.306, 0.004, 0.066, 0.010, 0.00], [0.060, 0.300, 0.056, 0.116, 0.072, 0.00], [0.140, 0.272, 0.104, 0.154, 0.138, 0.00],
		[0.225, 0.218, 0.130, 0.172, 0.190, 0.00], [0.300, 0.158, 0.140, 0.174, 0.208, 0.36], [0.400, 0.090, 0.141, 0.164, 0.200, 0.60],
		[0.510, 0.018, 0.134, 0.144, 0.172, 0.64], [0.620, -0.040, 0.116, 0.112, 0.130, 0.56], [0.720, -0.082, 0.124, 0.122, 0.112, 0.26],
		[0.840, -0.122, 0.190, 0.185, 0.124, 0.12], [1.000, -0.185, 0.240, 0.225, 0.146, 0.16]]
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	for i in ROWS + 1:
		var v := float(i) / ROWS
		var k := 0
		while k < CUT.size() - 2 and v > CUT[k + 1][0]:
			k += 1
		var t := smoothstep(0.0, 1.0, inverse_lerp(CUT[k][0], CUT[k + 1][0], v)) * 0.5 + inverse_lerp(CUT[k][0], CUT[k + 1][0], v) * 0.5
		var c: Array = []
		for q in range(1, 6):
			c.append(lerpf(CUT[k][q], CUT[k + 1][q], t))
		for j in COLS + 1:
			var u := float(j) / COLS
			var a := lerpf(-PI + float(c[4]), PI - float(c[4]), u)      # 0 is straight behind
			var ahead := maxf(-cos(a), 0.0)
			var deep: float = lerpf(c[2], c[3], smoothstep(0.0, 0.6, ahead))
			var fold := 0.0045 * sin(a * 9.0 + v * 7.0) * smoothstep(0.55, 0.9, v) + 0.003 * sin(a * 4.0 + v * 16.0)
			var p := Vector3(sin(a) * (float(c[1]) + fold), c[0], cos(a) * (deep + fold))
			p.y += 0.020 * ahead * smoothstep(0.36, 0.20, v) * smoothstep(0.0, 0.12, v)       # the brow's peak
			p.y -= 0.030 * maxf(cos(a), 0.0) * smoothstep(0.7, 1.0, v)                        # longer behind
			if i == 0:      # the crown is sewn shut: both sides end on one line, or the sky shows through it from below
				p = Vector3(0.0, c[0], cos(a) * deep)
			verts.append(p)
			uv.append(Vector2(u, v))
	for i in ROWS + 1:
		for j in COLS + 1:
			var w := i * (COLS + 1)
			var here := verts[w + j]
			var open := smoothstep(0.02, 0.45, _opening(CUT, float(i) / ROWS))
			var side := minf(here.distance_to(verts[w]), here.distance_to(verts[w + COLS])) + (1.0 - open) * 0.2
			var hem := here.distance_to(verts[ROWS * (COLS + 1) + j])
			uv2.append(Vector2(minf(side, hem) * 1.5, here.y if side < hem else sin(lerpf(-2.7, 2.7, float(j) / COLS) * 0.5) * 0.4))
	var idx := PackedInt32Array()
	var normals := PackedVector3Array()
	normals.resize(verts.size())
	var spots := PackedFloat32Array()
	for p in verts:
		spots.append_array([p.x, p.y, p.z, 0.0])
	for i in ROWS:
		for j in COLS:
			var a := i * (COLS + 1) + j
			for f: Array in [[a, a + 1, a + COLS + 1], [a + 1, a + COLS + 2, a + COLS + 1]]:
				idx.append_array(f)
				var n := (verts[f[2]] - verts[f[0]]).cross(verts[f[1]] - verts[f[0]])
				for q: int in f:
					normals[q] += n
	for i in normals.size():
		normals[i] = normals[i].normalized() if normals[i].length_squared() > 0.0 else Vector3.UP
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_TEX_UV2] = uv2
	arr[Mesh.ARRAY_CUSTOM0] = spots
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return mesh


static func _opening(cut: Array, v: float) -> float:
	for k in cut.size() - 1:
		if v <= cut[k + 1][0]:
			return lerpf(cut[k][5], cut[k + 1][5], inverse_lerp(cut[k][0], cut[k + 1][0], v))
	return cut[-1][5]
