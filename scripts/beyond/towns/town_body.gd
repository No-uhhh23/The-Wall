class_name BeyondTownBody
extends Node3D
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## One town as it stands: the model from tools/towns/ (models/towns/<id>.scn)
## with its light, flames, doors, signs and what its story changed. Its origin
## is the middle of the levelled ground, local -Z the way in.
##
## Every lamp is baked into the model and mixed here by the hour, so a thousand
## candles cost no more than none. The sun and moon are live, and a few real
## lamps light people only.

const SHARE_USEC := 3000                # building goes on for this long in a frame
const TownSound := preload("res://scripts/beyond/towns/town_sound.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const SHADE := 220.0            # its shadow on the ground is too small to see from further off
const LAYER := 1 << 14          # TownBuilding.ROOMS_LAYER: live lamps leave these meshes alone
const SURFACES := preload("res://art/towns/surfaces.webp")
const RELIEF := preload("res://art/towns/surfaces_relief.webp")
const EXTRAS := "res://models/towns/extras.res"      # names on signs and window panes, made beforehand (tools/towns/extras.gd)
const PEOPLE_LAMPS := 9        # at most this many live lamps in a town, the ones near people

signal built

var id := ""
var model: Node3D
var plan := {}
var ready_to_use := false
## Set by the town's own script: how strong each kind of light is just now.
var lamp_level := Vector3.ONE
var great_level := Vector3.ONE
var hour_held := -1.0           # tests hold the light at an hour
var mats: Array[ShaderMaterial] = []
var flame_mats: Array[ShaderMaterial] = []
var great_flame: ShaderMaterial
var _lamps: Array[OmniLight3D] = []
var _since := 0
var _sign_lamps: Array[OmniLight3D] = []
var _spots: Array = []          # [position, colour, power] a live lamp can stand in for
var _t := 0.0
var night := 0.0              # 0 by day .. 1
var watcher: Node3D           # the player: a room they stand in is never put away
var _rooms := {}              # house -> {"pieces": its inside, "box": AABB in town space, "door": TownDoor or null, "on": bool}
var _heard: Array = []        # its sounds, kept from being read again
var _loose: Array = []        # parts of the model still to be put in
var _panes := {}              # house -> Mesh
var _look := 0.0
var street := 5.0             # how much further the lamps outside reach by night


const Pace := preload("res://scripts/ui/loading/load_pace.gd")


func _init(town := "") -> void:
	id = town
	name = "Town_" + town.capitalize()


## Puts it together in slices.
func build() -> void:
	Reads.ask("res://models/towns/%s.scn" % id)
	for path: String in [EXTRAS] + _sounds():
		Reads.ask(path)
	while ResourceLoader.load_threaded_get_status("res://models/towns/%s.scn" % id) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and is_inside_tree():
		await get_tree().process_frame
	var packed: PackedScene = ResourceLoader.load_threaded_get("res://models/towns/%s.scn" % id)
	await _breathe(true)
	model = await _made(packed, get_instance_id())
	if not is_inside_tree():
		return
	Pace.mark("town beyond: instantiate")
	await _breathe(true)
	plan = model.get_meta("plan")
	Pace.mark("town beyond: plan")
	for kind: String in ["solid", "leaf"]:
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/town_beyond_%s.gdshader" % kind)
		m.set_shader_parameter("surfaces", SURFACES)
		m.set_shader_parameter("relief", RELIEF)
		mats.append(m)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("shade"):
			mi.visibility_range_end = SHADE
			continue
		mi.material_override = mats[1 if mi.get_meta("surf", "solid") == "leaf" else 0]
		mi.layers = LAYER
	Pace.mark("town beyond: materials")
	var pieces := model.get_children()
	_loose = pieces.duplicate()            # one by one: whole, it would stop the game for a moment
	for n in pieces:
		n.owner = null
		model.remove_child(n)
	add_child(model)
	Pace.mark("town beyond: model in")
	for n in pieces:
		if n is StaticBody3D:                  # the ground and walls: thousands of faces a piece
			var shapes := n.get_children()
			for c in shapes:
				c.owner = null
				n.remove_child(c)
			_loose.append_array(shapes)
			model.add_child(n)
			for c in shapes:
				n.add_child(c)
				Pace.mark("town beyond: shape")
				await _breathe()
		else:
			model.add_child(n)
			Pace.mark("town beyond: piece " + String(n.name))
		await _breathe()
	while ResourceLoader.load_threaded_get_status(EXTRAS) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and is_inside_tree():
		await get_tree().process_frame
	var extras := ResourceLoader.load_threaded_get(EXTRAS)
	Pace.mark("town beyond: extras loaded")
	Carving.take(extras)
	_panes = extras.get_meta("panes")[id]
	Pace.mark("town beyond: carvings")
	for s: Dictionary in plan.signs:
		await _breathe(true)
		await _sign(s)
		if not is_inside_tree():
			return
		Pace.mark("town beyond: sign")
	for step: Callable in [_flames, _boxes, _doors, _people_lamps, _dress]:
		await _breathe(true)
		if not is_inside_tree():
			return
		await step.call()
		Pace.mark("town beyond: " + step.get_method())
	_find_rooms()
	show_state(BeyondTowns.state(id))
	_light()
	BeyondTowns.events.state_changed.connect(_on_state)
	for path in _sounds():
		while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS and is_inside_tree():
			await get_tree().process_frame
		_heard.append(ResourceLoader.load_threaded_get(path))
	await _breathe(true)
	if not is_inside_tree():
		return
	var sound := TownSound.new()
	sound.name = "Sound"
	sound.town = self
	add_child(sound)
	ready_to_use = true
	built.emit()


## Its model, made on a worker. (static: it goes on, and tidies up, when the town is freed meanwhile)
static func _made(packed: PackedScene, town: int) -> Node3D:
	var whole: Array = [null]
	await Pace.on_worker(func() -> void: whole[0] = packed.instantiate(), "town beyond: instantiate")
	if is_instance_id_valid(town) and not instance_from_id(town).is_queued_for_deletion():
		return whole[0]
	whole[0].free()
	return null


## Left half built: what has not yet gone in would stay behind.
func _exit_tree() -> void:
	for n: Variant in _loose + [model]:
		if is_instance_valid(n) and n.get_parent() == null:
			n.queue_free()
	_loose.clear()


## Lets the game draw a frame: when this one's share is used up, or in any case.
func _breathe(always := false) -> void:
	if not is_inside_tree():
		return
	if always or Time.get_ticks_usec() - _since > SHARE_USEC:
		await get_tree().process_frame
		_since = Time.get_ticks_usec()


func _on_state(which: String, to: String) -> void:
	if which == id:
		show_state(to)


## For each town's own script: what only it has, and how its story shows.
func _dress() -> void:
	pass


func show_state(_state: String) -> void:
	pass


## hour, night 0..1 -> lamp_level, great_level
func _levels(_hour: float, dark: float) -> void:
	lamp_level = Vector3.ONE * lerpf(0.55, 1.0, dark)
	great_level = Vector3.ONE * lerpf(0.4, 1.0, dark)


func _light() -> void:
	var h := hour_held if hour_held >= 0.0 else WorldTime.hour()
	night = WorldTime.night_amount(h)
	_levels(h, night)
	for m in mats:
		m.set_shader_parameter("lamp_light", lamp_level)
		m.set_shader_parameter("great_light", great_level)
		m.set_shader_parameter("street_gain", lerpf(1.0, street, night))
		m.set_shader_parameter("glow_level", lerpf(1.1, 1.5, night))
	for o in _sign_lamps:
		o.visible = night > 0.1
		o.light_energy = 1.1 * night
	for m in flame_mats:
		m.set_shader_parameter("level", lerpf(0.75, 1.0, night))


func _process(delta: float) -> void:
	if not ready_to_use:
		return
	_look -= delta
	if _look <= 0.0:
		_look = 0.1
		_open_rooms()
	_t -= delta
	if _t > 0.0:
		return
	_t = 0.5
	var cam := get_viewport().get_camera_3d()
	if cam and cam.global_position.distance_squared_to(global_position) > 90000.0:
		_t = 3.0                              # from far off the hour changes slowly enough
	_light()
	_move_lamps()


# ---- rooms

## What is inside a house is drawn while its door is open or you are in there or
## right outside (light falls through the crack round a door). Its windows are thick panes that glow by themselves: they stay, nobody
## sees through them, and a shut room costs nothing.
func _find_rooms() -> void:
	for d: Dictionary in plan.doors:
		var door := get_node_or_null("TownDoor_" + String(d.name)) as TownDoor
		var pieces: Array[MeshInstance3D] = []
		var box := AABB()
		for mi: Node in model.get_children():
			if mi is MeshInstance3D and String(mi.name).contains("_in") and _house_of(mi.name) == d.name:
				var b: AABB = mi.transform * (mi as MeshInstance3D).get_aabb()
				box = b if pieces.is_empty() else box.merge(b)
				pieces.append(mi)
		if pieces.is_empty():
			continue
		_rooms[d.name] = {"pieces": pieces, "box": box, "door": door, "airy": airy(d.name), "on": true}
		if _panes.has(d.name):
			var glass := MeshInstance3D.new()
			glass.name = "Panes_" + String(d.name)
			glass.mesh = _panes[d.name]
			glass.material_override = mats[0]
			glass.layers = LAYER
			glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			glass.visible = false
			model.add_child(glass)
			_rooms[d.name].panes = glass
		if door:
			door.moved.connect(func(_open: bool) -> void: _open_rooms())


static func _house_of(piece: String) -> String:
	var n := piece.get_slice("_in", 0)
	while n.length() > 2 and n[-1].is_valid_int() and n[-2] == "_":      # home_a_1_in: the second half of a full house
		n = n.left(-2)
	return n


## A house one can see into from close by, door or no door.
func airy(_house: String) -> bool:
	return false


func _open_rooms() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var back := global_transform.affine_inverse()
	var eye := back * cam.global_position
	var you := back * watcher.global_position if is_instance_valid(watcher) else eye
	for r: Dictionary in _rooms.values():
		var box: AABB = (r.box as AABB).grow(0.8)
		var door: TownDoor = r.door
		var on: bool = box.grow(24.0 if r.airy else 7.0).has_point(eye) or box.has_point(you + Vector3.UP) or (door != null and door.ajar())
		if on != r.on:
			r.on = on
			for mi: MeshInstance3D in r.pieces:
				mi.visible = on
			if r.has("panes"):
				r.panes.visible = not on


## The house whose room this place is in ("" when none), and whether it is put away just now.
func room_at(at: Vector3) -> String:
	var p := global_transform.affine_inverse() * at
	for n: String in _rooms:
		if (_rooms[n].box as AABB).has_point(p + Vector3.UP):
			return n
	return ""


func is_shut_away(room: String) -> bool:
	return _rooms.has(room) and not _rooms[room].on


func _sounds() -> Array:
	return TownSound.files(id)


static func v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


## All of a town's flames, a mesh per 24 m so that far ones can go.
func _flames() -> void:
	var by := {}
	for e: Array in plan.flames:
		var big: bool = float(e[3]) > 0.2
		var k := "%s_%d_%d" % ["Fire" if big else "Candles", floori(e[0] / 24.0), floori(e[2] / 24.0)]
		if not by.has(k):
			by[k] = []
		by[k].append(e)
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/candle_flame.gdshader")
	flame_mats.append(m)
	for k: String in by:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for e: Array in by[k]:
			_flame_card(st, v(e), e[3])
		var mi := card(st.commit(), m, 0.0 if k.begins_with("Fire") else 58.0)
		mi.name = k
		add_child(mi)
		await _breathe()
		if not is_inside_tree():
			return


static func _flame_card(st: SurfaceTool, at: Vector3, h: float) -> void:
	for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
		st.set_uv(c)
		st.set_uv2(Vector2(h, fposmod(at.x * 3.7 + at.z * 7.1 + at.y * 2.3, 1.0)))
		st.add_vertex(at)


func card(mesh: Mesh, m: Material, reach := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 3.0
	mi.visibility_range_end = reach
	return mi


## Furniture and the like: boxes to bump into.
func _boxes() -> void:
	var body := StaticBody3D.new()
	body.name = "Furniture"
	for b: Array in plan.boxes:
		var cs := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(b[3], b[4], b[5]) * 2.0
		cs.shape = s
		cs.transform = Transform3D(Basis(Vector3.UP, b[6]), v(b))
		body.add_child(cs)
	add_child(body)


func _doors() -> void:
	for d: Dictionary in plan.doors:
		if not keep_shut(d.name):
			_open_door(d.name)


## Gives a modelled leaf its hinge.
func _open_door(door: String) -> void:
	for d: Dictionary in plan.doors:
		var leaf := model.get_node_or_null("Door_" + String(d.name)) as Node3D
		if leaf == null or d.name != door:
			continue
		var open := -float(d.side) * float(d.swing)
		leaf.transform = leaf.transform * Transform3D(Basis(Vector3.UP, deg_to_rad(open)), Vector3.ZERO)
		var hung := TownDoor.adopt(self, "TownDoor_" + String(d.name), Transform3D(Basis(Vector3.UP, deg_to_rad(d.yaw)), v(d.p)), [[leaf, -open]], {"c": d.half, "h": d.h, "hang": 0.0})
		if _rooms.has(door):                  # hung later than the others
			_rooms[door].door = hung
			hung.moved.connect(func(_open: bool) -> void: _open_rooms())


## A door that does not open (yet).
func keep_shut(_door: String) -> bool:
	return false


func _sign(s: Dictionary) -> void:
	var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(s.yaw)), v(s.p))
	var board: Node3D = await Carving.board_paced(self, xf, Vector3(s.w, s.h, 0.07), s.text)
	if board == null or not is_inside_tree():
		return
	# The town's model has the beam and two thin rods. A clasp holds each rod to the board, whose
	# edge is chewed; Stillreed's gate hangs lower under its beam than its rods are long,
	# and the Ember Hives' board is nailed to its two posts.
	var up: float = {"Stillreed": 0.66, "Ember Hives": 0.0}.get(s.text, 0.12)
	var tm := TownMesh.new()
	for x: float in [-0.36, 0.36]:
		tm.box(Vector3(x * s.w, s.h * 0.5 + up * 0.5 - 0.04, 0), Vector3(0.03, up + 0.08, 0.03), "iron", Vector3.ZERO, false)
		tm.box(Vector3(x * s.w, s.h * 0.5 - 0.04, 0), Vector3(0.05, 0.1, 0.095), "iron", Vector3.ZERO, false)
	tm.commit(board, "Clasps")
	var o := OmniLight3D.new()           # so that it can be read by night
	o.omni_range = 2.2 + float(s.w) * 0.5
	o.light_color = Color(1.0, 0.8, 0.55) if id != "stillreed" else Color(0.75, 1.0, 0.65)
	o.light_cull_mask = 0xFFFFF & ~LAYER
	o.distance_fade_enabled = true
	o.distance_fade_begin = 26.0
	o.distance_fade_length = 10.0
	o.transform = xf * Transform3D(Basis(), Vector3(0, float(s.h) * 0.3, 1.1))
	add_child(o)
	_sign_lamps.append(o)


func _people_lamps() -> void:
	for l: Array in plan.lamps:
		if l[7] != "great" and float(l[6]) >= 12.0:
			_spots.append([v(l), Color(l[3], l[4], l[5]), float(l[6])])
	for i in mini(PEOPLE_LAMPS, _spots.size()):
		var o := OmniLight3D.new()
		o.omni_range = 9.0
		o.omni_attenuation = 1.2
		o.light_cull_mask = 0xFFFFF & ~LAYER
		o.shadow_enabled = false
		o.visible = false
		add_child(o)
		_lamps.append(o)


## The live lamps stand wherever the camera is: the nearest ones of all the town's.
func _move_lamps() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := global_transform.affine_inverse() * cam.global_position
	var near := _spots.filter(func(s: Array) -> bool: return (s[0] as Vector3).distance_squared_to(eye) < 900.0)
	near.sort_custom(func(a: Array, b: Array) -> bool: return (a[0] as Vector3).distance_squared_to(eye) < (b[0] as Vector3).distance_squared_to(eye))
	for i in _lamps.size():
		var o := _lamps[i]
		o.visible = i < near.size()
		if o.visible:
			o.position = near[i][0]
			o.light_color = (near[i][1] as Color).lerp(Color(1.0, 0.93, 0.82), 0.5)      # skin stays skin beside a green jar
			o.light_energy = clampf(near[i][2] / 28.0, 0.7, 2.6) * lamp_level.x


# ---- small moving things, each kind one mesh that its shader moves

const MOTES := preload("res://art/shaders/town_motes.gdshader")
const SWIMMERS := preload("res://art/shaders/town_swimmers.gdshader")


## Bees, fireflies, eyes: a card round each point, wandering by itself.
## look: "bee", "glow" or "eyes".
func motes(called: String, at: PackedVector3Array, look: String, size: float, color: Color, roam: float, speed: float, reach := 60.0) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in at.size():
		for c: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
			st.set_uv(c)
			st.set_uv2(Vector2(fposmod(i * 0.61803, 1.0), fposmod(i * 0.75487, 1.0)))
			st.add_vertex(at[i])
	var m := ShaderMaterial.new()
	m.shader = MOTES
	m.set_shader_parameter("look", {"bee": 0, "glow": 1, "eyes": 2}[look])
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("tint", color)
	m.set_shader_parameter("roam", roam)
	m.set_shader_parameter("speed", speed)
	var mi := card(st.commit(), m, reach)
	mi.name = called
	mi.extra_cull_margin = roam + 2.0
	add_child(mi)
	return mi


## Ghostly fish going round the town, all in one mesh.
func swimmers(called: String, n: int, lengths: Vector2, orbit: Vector2, heights: Vector2, seed_ := 7, whale := false) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = SWIMMERS
	var mesh := ArrayMesh.new()
	var mi := card(mesh, m)
	mi.name = called
	mi.custom_aabb = AABB(Vector3(-90, -2, -90), Vector3(180, 24, 180))
	add_child(mi)
	# Worked out beside the game, a tenth of a second for the lot; they swim in when ready.
	var made := []
	var task := PaceJobs.add_task(_school.bind(made, n, lengths, orbit, heights, seed_, whale))
	_hatch(task, made, mesh)
	return mi


func _hatch(task: int, made: Array, mesh: ArrayMesh) -> void:
	while not PaceJobs.task_done(task):
		await Engine.get_main_loop().process_frame
	PaceJobs.task_wait(task)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, made[0])


static func _school(made: Array, n: int, lengths: Vector2, orbit: Vector2, heights: Vector2, seed_: int, whale: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		var long := rng.randf_range(lengths.x, lengths.y)
		var way := Color(rng.randf(), rng.randf_range(orbit.x, orbit.y) / 100.0, rng.randf(), 1.0)
		_swimmer(st, long, way, Vector2(rng.randf_range(heights.x, heights.y), 1.0 if whale else 0.0), whale, 2 if long > 2.0 else 1)
	made.append(st.commit_to_arrays())


## How thick a body is along its length: [where, half width, half height, middle]
const FISH := [[0.0, 0.004, 0.006, 0.0], [0.04, 0.026, 0.036, 0.0], [0.12, 0.05, 0.075, 0.002], [0.25, 0.066, 0.112, 0.004], [0.40, 0.064, 0.12, 0.004], [0.58, 0.046, 0.088, 0.002], [0.74, 0.026, 0.05, 0.0], [0.88, 0.011, 0.024, 0.0], [0.95, 0.006, 0.026, 0.0]]
const WHALE := [[0.0, 0.012, 0.010, -0.010], [0.03, 0.045, 0.036, -0.012], [0.10, 0.080, 0.068, -0.014], [0.20, 0.102, 0.095, -0.016], [0.32, 0.106, 0.104, -0.014], [0.46, 0.092, 0.090, -0.006], [0.62, 0.060, 0.062, 0.006], [0.78, 0.030, 0.036, 0.016], [0.90, 0.014, 0.018, 0.020], [0.96, 0.008, 0.008, 0.020]]


## One of them, nose at z 0: a round body, then its fins.
static func _swimmer(st: SurfaceTool, long: float, way: Color, extra: Vector2, whale: bool, fine: int) -> void:
	var body: Array = WHALE if whale else FISH
	var rings := (body.size() - 1) * fine
	var sides := 6 * fine if not whale else 24
	var rows: Array = []
	for r in rings + 1:
		var f := float(r) / fine
		var k := mini(int(f), body.size() - 2)
		var a: Array = body[k]
		var b: Array = body[k + 1]
		var a0: Array = body[maxi(k - 1, 0)]
		var b1: Array = body[mini(k + 2, body.size() - 1)]
		var c := []
		for j in 4:
			c.append(cubic_interpolate(a[j], b[j], a0[j], b1[j], f - k))
		var row: Array = []
		for q in sides + 1:
			var t := TAU * q / sides
			row.append([Vector3(cos(t) * c[1], c[3] + sin(t) * c[2], c[0]) * long, Vector3(cos(t) / maxf(c[1], 0.004), sin(t) / maxf(c[2], 0.004), 0.0).normalized(), c[0], float(q) / sides])
		rows.append(row)
	_sheet(st, rows, long, way, extra, false)
	# fins: [root, along the span, sweep back at the tip, chord at the root]
	var fins: Array
	if whale:
		fins = [[Vector3(0.0, 0.02, 0.90), Vector3(0.17, 0.012, 0), 0.075, 0.085], [Vector3(0.0, 0.02, 0.90), Vector3(-0.17, 0.012, 0), 0.075, 0.085],
			[Vector3(0.085, -0.055, 0.25), Vector3(0.20, -0.075, 0), 0.15, 0.062], [Vector3(-0.085, -0.055, 0.25), Vector3(-0.20, -0.075, 0), 0.15, 0.062],
			[Vector3(0, 0.055, 0.66), Vector3(0, 0.035, 0), 0.05, 0.055]]
	else:
		fins = [[Vector3(0, 0.0, 0.91), Vector3(0, 0.17, 0), 0.11, 0.07], [Vector3(0, 0.0, 0.91), Vector3(0, -0.15, 0), 0.10, 0.07],
			[Vector3(0, 0.10, 0.34), Vector3(0, 0.085, 0), 0.13, 0.17], [Vector3(0, -0.07, 0.62), Vector3(0, -0.05, 0), 0.07, 0.08],
			[Vector3(0.05, -0.03, 0.24), Vector3(0.10, -0.05, 0), 0.10, 0.06], [Vector3(-0.05, -0.03, 0.24), Vector3(-0.10, -0.05, 0), 0.10, 0.06]]
	for fin: Array in fins:
		var span: Vector3 = fin[1]
		var up := span.cross(Vector3.BACK).normalized()
		var steps := 4 * fine if not whale else 14
		rows = []
		for u in steps + 1:
			var t := float(u) / steps
			var row: Array = []
			var chord: float = fin[3] * (pow(1.0 - t, 0.75) * (1.0 + 0.35 * sin(t * PI)) + 0.03)
			for w in 4:
				var x := w / 3.0
				var at: Vector3 = fin[0] + span * t + Vector3(0, 0, float(fin[2]) * pow(t, 1.5) + chord * x) + up * (0.012 * sin(t * PI) + 0.10 * span.length() * t * t)
				row.append([at * long, (up + Vector3(0, 0, x * 2.0 - 0.6)).normalized(), clampf(at.z, 0.0, 1.05), 0.25])
			rows.append(row)
		_sheet(st, rows, long, way, extra, true)


## A net of points [place, normal, along the body, round it] as triangles.
static func _sheet(st: SurfaceTool, rows: Array, long: float, way: Color, extra: Vector2, both: bool) -> void:
	for r in rows.size() - 1:
		for k in rows[r].size() - 1:
			var four := [rows[r][k], rows[r + 1][k], rows[r + 1][k + 1], rows[r][k + 1]]
			for order: Array in ([[0, 1, 2, 0, 2, 3], [0, 2, 1, 0, 3, 2]] if both else [[0, 1, 2, 0, 2, 3]]):
				for q: int in order:
					var e: Array = four[q]
					st.set_color(Color(way.r, way.g, way.b, e[3]))
					st.set_uv(Vector2(e[2], long))
					st.set_uv2(extra)
					st.set_normal(e[1])
					st.add_vertex(e[0])
