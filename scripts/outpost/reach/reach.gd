class_name Reach
extends Node3D
## The outpost beyond the town: the long crescent of land on both sides, out to where the mountain ends (ReachShape).
## Ground and cliff are baked (tools/reach/bake_reach.gd) and always there, coarser from afar. Everything else (what
## you stand on, grass, trees, the brink's wall, the places) goes up on helper threads as the player comes near, so
## the town pays nothing for it.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const PlantField := preload("res://scripts/plants/plant_field.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const Strewn := preload("res://scripts/outpost/town/strewn.gd")
const S := preload("res://scripts/outpost/reach/reach_shape.gd")
const TILE := 128.0           ## a piece of the solid ground
const WOODS := 246.0
const CELL := 48.0            ## a square of grass
const SEE := 440.0            ## how far a place shows
const FINE := 85.0            ## and the little things in it
const West := preload("res://scripts/outpost/reach/places/west.gd")
const East := preload("res://scripts/outpost/reach/places/east.gd")
const GRASS_SEEN := 96.0
const SOWN := 260.5           ## the town's own grass ends here (TownBuilder._build_grass)

var near: BuildWhenNear
var ground_mats: Array[ShaderMaterial] = []      ## west, east
var grass_mats: Array[ShaderMaterial] = []
var paint: Array[Image] = []
var _blades: Array = []       ## side -> [near mesh, far mesh]
var _cells := {}              ## Vector2i -> Node3D, or null while it is being made
var _look := 0.0
var _wall_mesh: Array[Mesh] = []
var _bodies: Array[RID] = []


## h.call(x, z): the ground, in the shape the town's own tools ask for it.
static func height(x: float, z: float) -> float:
	return S.ground(x, z)


## The town's ground.height: grass begins on its last metres.
var town_height := Callable()

func _level(x: float, z: float) -> float:
	return town_height.call(x, z) if absf(x) < S.FROM and town_height.is_valid() and z > TownGround.Z0 else S.ground(x, z)


func build() -> void:
	name = "Reach"
	var got := {}
	await Pace.on_worker(func() -> void:
		for side: String in ["west", "east"]:
			S.grid(side == "east")
			for part: String in ["paint", "lane"]:
				got[side + part] = load(S.LAND + "%s_%s.res" % [side, part])
			for k in S.PIECES:
				got["%s%d" % [side, k]] = load(S.LAND + "%s_%d.res" % [side, k]), "reach: land")
	var rock := TheWall.rock_material(Color(0.30, 0.28, 0.272))
	var land := Node3D.new()
	land.name = "Land"
	add_child(land)
	for side: String in ["west", "east"]:
		paint.append(got[side + "paint"])
		var mask := ImageTexture.create_from_image(got[side + "paint"])
		var lane := ImageTexture.create_from_image(got[side + "lane"])
		var from := S.FROM if side == "east" else -S.TO
		var rect := Vector4(S.FROM - 0.5, S.BACK - 0.5, mask.get_width(), mask.get_height())
		if side == "west":      # the picture runs outward: read it from the far end
			rect = Vector4(-S.FROM + 0.5, S.BACK - 0.5, -mask.get_width(), mask.get_height())
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://scenes/outpost/materials/town_ground.gdshader")
		mat.set_shader_parameter("mask_tex", mask)
		mat.set_shader_parameter("lane_tex", lane)
		mat.set_shader_parameter("mask_rect", rect)
		ground_mats.append(mat)
		var grass := ShaderMaterial.new()
		grass.shader = preload("res://scenes/outpost/materials/town_grass.gdshader")
		for e: Array in [["mask_tex", mask], ["mask_rect", rect], ["far_share", 14.0 / 80.0], ["flex", 0.2], ["flex_height", 0.3], ["push_ground", 1.0]]:
			grass.set_shader_parameter(e[0], e[1])
		grass_mats.append(grass)
		for k in S.PIECES:
			var m: ArrayMesh = got["%s%d" % [side, k]]
			for what: Array in [[m, mat], [m.get_meta("rock"), rock]]:
				var mi := MeshInstance3D.new()
				mi.name = "%s_%d%s" % [side, k, "" if what[0] == m else "_rock"]
				mi.mesh = what[0]
				mi.material_override = what[1]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				land.add_child(mi)
		await Pace.rest("reach: land up")
	anim = TownAnim.new()
	anim.name = "Anim"
	add_child(anim)
	near = BuildWhenNear.new()
	near.name = "Near"
	add_child(near)
	for side: float in [-1.0, 1.0]:
		var x := S.FROM
		while x < S.TO:
			var out := -INF
			for q in 17:
				out = maxf(out, ReachShape.edge(side * (x + TILE * q / 16.0)))
			for q in 3:
				var c := Vector2(side * (x + TILE * 0.5), S.BACK + TILE * (q + 0.5))
				if c.y - TILE * 0.5 < out + 4.0:
					near.add(c, 260.0, _solid_tile.bind(side, x, c))
			x += TILE
		for k in S.PIECES:
			var mid := side * (S.FROM + S.PIECE * (k + 0.5))
			near.add(Vector2(mid, ReachShape.edge(mid)), 330.0, _brink.bind(side, k))
		var n := ceili((S.TIP - S.FROM) / WOODS)
		for k in n:
			var mid := side * (S.FROM + WOODS * (k + 0.5))
			near.add(Vector2(mid, -150.0), 1500.0, _woods.bind(side, k))
	for n: String in ReachPlaces.SPOTS:
		near.add(ReachPlaces.at(n), SEE + 60.0, _place.bind(n))
	# Loaded here, not named: it knows the people and the save, and tools that only want the land have neither.
	var works: Node3D = (load("res://scripts/outpost/reach/reach_works.gd") as GDScript).new()
	works.name = "Works"
	works.set("reach", self)
	add_child(works)
	set_process(true)


## A thing on a line, leaning about in the wind round where it is tied.
func sway(n: Node3D, far: float, rate: float) -> void:
	_swaying.append([n, far, rate])


func _process(delta: float) -> void:
	_look -= delta
	if not _swaying.is_empty():
		var t := Time.get_ticks_msec() * 0.001
		for e: Array in _swaying:
			var u: float = t * float(e[2])
			(e[0] as Node3D).rotation = Vector3(sin(u * 1.3) * 0.5, sin(u * 0.37) * 1.4, sin(u) + 0.4 * sin(u * 2.7)) * float(e[1])
	if near == null or _look > 0.0:
		return
	_look = 0.25
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	near.viewer = cam
	_tend_grass(cam.global_position)


# ---------------------------------------------------------------- what you stand on

func _solid_tile(side: float, x0: float, c: Vector2) -> void:
	var out := [null]
	await Pace.on_worker(func() -> void:
		var g := ReachShape.grid(side > 0.0)
		var n := int(TILE / S.STEP) + 1
		var data := PackedFloat32Array()
		data.resize(n * n)
		var j0 := int((c.y - TILE * 0.5 - S.BACK) / S.STEP)
		var i0 := int((x0 - S.FROM) / S.STEP)
		for i in n:
			var ii := i0 + (i if side > 0.0 else n - 1 - i)
			var ax := S.FROM + ii * S.STEP
			var e := ReachShape.edge(side * ax) + 1.2
			for j in n:
				var jj := j0 + j
				data[j * n + i] = g[jj * S.NX + ii] / S.STEP if ii < S.NX and jj < S.NZ and S.BACK + jj * S.STEP <= e + S.STEP else NAN
		var hm := HeightMapShape3D.new()
		hm.map_width = n
		hm.map_depth = n
		hm.map_data = data
		out[0] = hm, "reach: solid ground")
	if not is_inside_tree():
		return
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.position = Vector3(c.x, 0, c.y)
	body.scale = Vector3.ONE
	var cs := CollisionShape3D.new()
	cs.shape = out[0]
	cs.scale = Vector3.ONE * S.STEP
	body.add_child(cs)
	add_child(body, true)
	_bodies.append(body.get_rid())


# ---------------------------------------------------------------- the wall along the brink

## A few stretches of dry wall, 3 m each, laid once and set again and again along the brink.
func _wall_pieces() -> void:
	var tms: Array[TownMesh] = []
	await Pace.on_worker(func() -> void:
		for k in 4:
			var tm := TownMesh.new()
			var r := RandomNumberGenerator.new()
			r.seed = 900 + k
			var y := -0.25
			for row in 4:
				var high: float = [0.36, 0.3, 0.27, 0.24][row]
				var x := -1.55 - 0.15 * (row % 2)
				while x < 1.45:
					var w := r.randf_range(0.4, 0.85)
					Stones.block(tm, Vector3(x + w * 0.5, y + high * 0.45, r.randfn(0, 0.02)), Vector3(w * 0.98, high, 0.58 - row * 0.05),
						"stone_cut" if r.randf() < 0.55 else "ancient_cut", Vector3(r.randfn(0, 2), r.randfn(0, 2.5), r.randfn(0, 2)), 3, 0.1)
					x += w
				y += high * 0.93
			var x := -1.5
			while x < 1.5:
				Stones.block(tm, Vector3(x, y + 0.1, 0), Vector3(r.randf_range(0.14, 0.23), r.randf_range(0.26, 0.38), 0.46),
					"ancient_cut" if r.randf() < 0.7 else "stone_dark_cut", Vector3(r.randfn(0, 3), r.randfn(0, 4), r.randfn(9, 5)), 2, 0.14)
				x += 0.22
			tms.append(tm), "reach: dry wall")
	var keep := Node3D.new()
	for tm in tms:
		var mi := tm.commit(keep, "Wall")
		_wall_mesh.append(_with_lods(mi.mesh))
	keep.free()


static func _with_lods(from: ArrayMesh) -> ArrayMesh:
	var im := ImporterMesh.new()
	for i in from.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, from.surface_get_arrays(i), [], {}, from.surface_get_material(i))
	im.generate_lods(50.0, 25.0, [])
	return im.get_mesh()


func _brink(side: float, k: int) -> void:
	if _wall_mesh.is_empty():
		await _wall_pieces()
	var out := [[], []]
	await Pace.on_worker(func() -> void:
		var x := S.FROM + k * S.PIECE - (3.0 if k == 0 else 0.0)
		var end := minf(S.FROM + (k + 1) * S.PIECE, S.TIP - 70.0)
		while x < end:
			var a := Vector2(side * x, ReachShape.edge(side * x) - 2.4)
			var step := 2.95 / sqrt(1.0 + pow(ReachShape.edge(side * (x + 1.5)) - ReachShape.edge(side * (x - 0.5)), 2.0) * 0.25)
			x += step
			var b := Vector2(side * x, ReachShape.edge(side * x) - 2.4)
			var pa := Vector3(a.x, S.ground(a.x, a.y), a.y)
			var pb := Vector3(b.x, S.ground(b.x, b.y), b.y)
			var along := (pb - pa) / 3.0
			if side < 0.0:
				along = -along
			out[0].append(Transform3D(Basis(along * 1.02, Vector3(0, 0.88 + 0.14 * sin(x * 0.21), 0), Vector3(-along.z, 0, along.x).normalized()), (pa + pb) * 0.5))
		if k == int((S.TIP - 70.0 - S.FROM) / S.PIECE):      # and across the last of the land to the Wall
			var ax := side * end
			var z := ReachShape.edge(ax) - 2.6
			while z > S.WALL_Z + 4.0:
				out[0].append(Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(ax, S.ground(ax, z - 1.5), z - 1.5)))
				z -= 2.95, "reach: brink")
	if not is_inside_tree():
		return
	var xf: Array = out[0]
	if xf.is_empty():
		return
	for q in _wall_mesh.size():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _wall_mesh[q]
		var mine := xf.filter(func(t: Transform3D) -> bool: return absi(int(t.origin.x * 3.7 + t.origin.z)) % _wall_mesh.size() == q)
		mm.instance_count = mine.size()
		for i in mine.size():
			mm.set_instance_transform(i, mine[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "BrinkWall"
		mmi.multimesh = mm
		mmi.visibility_range_end = 320.0
		add_child(mmi, true)
	var body := StaticBody3D.new()
	body.name = "BrinkSolid"
	var back := StaticBody3D.new()
	back.name = "KeepBack"
	back.collision_layer = Adventurer.KEEP_BACK
	back.collision_mask = 0
	var low := BoxShape3D.new()
	low.size = Vector3(3.1, 1.5, 0.55)
	var high := BoxShape3D.new()
	high.size = Vector3(3.1, 8.0, 0.6)
	for t: Transform3D in xf:
		var at := Transform3D(Basis(Vector3.UP, atan2(-t.basis.x.z, t.basis.x.x)), t.origin + Vector3(0, 0.35, 0))
		for e: Array in [[body, low, Vector3.ZERO], [back, high, Vector3(0, 2, 0)]]:
			var cs := CollisionShape3D.new()
			cs.shape = e[1]
			cs.transform = at.translated(e[2])
			(e[0] as Node).add_child(cs)
	add_child(body, true)
	add_child(back, true)


# ---------------------------------------------------------------- places

signal place_up(name: String, root: Node3D)
var anim: TownAnim            ## what turns
var _swaying: Array = []      ## [node, how far, how fast]
var places := {}              ## name -> its node, once it stands
var _graves: Array = []       ## the designs of West.stones(), as meshes with coarser versions
var _turf: ArrayMesh


func _place(n: String) -> void:
	var from: GDScript = West if ReachPlaces.at(n).x < 0.0 else East
	var root := Node3D.new()
	root.name = n.to_pascal_case()
	add_child(root)
	if from.has_method("draw_" + n):
		var tm := TownMesh.new()
		tm.plants = []
		await Pace.on_worker(func() -> void: from.call("draw_" + n, tm, ReachShape.ground), "reach: " + n)
		if not is_inside_tree():
			return
		await tm.commit_in_squares_paced(root, n, 40.0, SEE, FINE)
		if is_instance_valid(root) and not (tm.plants as Array).is_empty():
			TownProps.grow(root, tm.plants, ReachShape.ground)
	if not is_inside_tree():
		return
	if from.has_method("finish_" + n):
		if from == West and _graves.is_empty() and n in ["rows_a", "rows_b", "kindled"]:
			await _lay_graves()
		from.call("finish_" + n, root, self)
	places[n] = root
	place_up.emit(n, root)


func _lay_graves() -> void:
	var made: Array = []
	await Pace.on_worker(func() -> void: made.append_array(West.stones()), "reach: graves")
	var keep := Node3D.new()
	for tm: TownMesh in made:
		var mi := tm.commit(keep, "Grave", false)
		_graves.append(_with_lods(mi.mesh))
		await Pace.rest("reach: grave")
	keep.free()
	_turf = West.turf()


## list: [design, transform] ... Each stands on its own turf, solid from the knee down to its head.
func set_graves(root: Node3D, list: Array) -> void:
	var body := StaticBody3D.new()
	body.name = "GravesSolid"
	var box := BoxShape3D.new()
	box.size = Vector3(0.8, 1.6, 0.4)
	var by := {}
	for e: Array in list:
		if not by.has(e[0]):
			by[e[0]] = []
		by[e[0]].append(e[1])
		var cs := CollisionShape3D.new()
		cs.shape = box
		cs.transform = (e[1] as Transform3D).orthonormalized().translated_local(Vector3(0, 0.4, -1.05 if int(e[0]) < _graves.size() - 2 else 0.0))
		body.add_child(cs)
	root.add_child(body)
	for k: int in by:
		_many(root, _graves[k], by[k], 200.0)
	var mounds: Array = list.filter(func(e: Array) -> bool: return int(e[0]) < _graves.size() - 2).map(func(e: Array) -> Transform3D: return e[1])
	if not mounds.is_empty():
		var mmi := _many(root, _turf, mounds, 200.0)
		mmi.material_override = ground_mats[0]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _many(root: Node3D, mesh: Mesh, at: Array, see: float) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_end = see
	root.add_child(mmi)
	return mmi


# ---------------------------------------------------------------- trees

func _woods(side: float, k: int) -> void:
	var list: Array = []
	var trunks: Array = []
	await Pace.on_worker(func() -> void: _scatter(side, S.FROM + k * WOODS, list, trunks), "reach: woods")
	if not is_inside_tree():
		return
	var f := PlantField.new()
	f.name = "Woods"
	f.cell = 128.0
	f.tree_range = 2600.0
	f.ground = ReachShape.ground
	f.litter = false
	add_child(f, true)
	for i in list.size():
		f.add(list[i][0], list[i][1], list[i][2])
		if i % 200 == 199:
			await Pace.rest("reach: trees")
	await f.finish()
	if trunks.is_empty() or not is_inside_tree():
		return
	var mid := Vector2(side * (S.FROM + WOODS * (k + 0.5)), -150.0)
	near.add(mid, 360.0, func() -> void:
		var body := StaticBody3D.new()
		body.name = "Trunks"
		for t: Array in trunks:
			var cs := CollisionShape3D.new()
			var c := CylinderShape3D.new()
			c.radius = t[1]
			c.height = 4.0
			cs.shape = c
			cs.position = t[0] + Vector3(0, 1.6, 0)
			body.add_child(cs)
		add_child(body, true)
		await Pace.rest("reach: trunks"))


## How many trees stand round here (0..1) and which: [share, [species...]]
static func _wood_at(x: float, z: float, clump: float) -> Array:
	var a := absf(x)
	var wallward := smoothstep(-205.0, -262.0, z)
	var share := 0.07 + 0.75 * smoothstep(0.12, 0.5, clump)
	var kinds := ["oak", "elm", "aspen", "pine"]
	if x < 0.0:
		if a < 780.0:
			kinds = ["oak", "poplar", "spruce", "elm"]
			share *= 0.7
		elif a < 1100.0:
			kinds = ["pine", "dead", "aspen"]
			share *= 0.4
		elif a < 1480.0:
			kinds = ["pine", "oak"]
			share *= 0.3
		else:
			kinds = ["elm", "aspen", "spreading", "mossy"]
			share *= 1.1
	elif a < 820.0:
		kinds = ["pine", "fir", "fir", "aspen"]      # mast timber
	elif a < 1100.0:
		kinds = ["aspen", "oak"]
		share *= 0.35
	elif a < 1460.0:
		kinds = ["blossom", "blossom", "spreading", "elm"]
		share *= 0.9
	else:
		kinds = ["poplar", "pine", "aspen"]
		share *= 0.4
	if wallward > 0.3:
		kinds = ["spruce", "spruce", "fir", "pine", "mossy"]
	return [lerpf(share, 0.85, wallward * (1.0 - smoothstep(1500.0, 1900.0, a))), kinds]


static func _scatter(side: float, a0: float, list: Array, trunks: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7000 + int(a0) * int(side)
	var clumps := FastNoiseLite.new()
	clumps.seed = 77
	clumps.frequency = 0.012
	var ways: Array = []
	for w: Array in ReachPlaces.WAYS:
		if absf(absf(ReachPlaces.at(w[0]).x) - a0 - WOODS * 0.5) < WOODS and ReachPlaces.at(w[0]).x * side > 0.0:
			ways.append_array(ReachPlaces.way(w))
	const STEP := 6.4
	var a := a0
	while a < minf(a0 + WOODS, S.TIP - 78.0):
		var z := S.WALL_Z + 20.0
		while z < S.FRONT:
			var x := side * (a + r.randf() * STEP)
			var p := Vector2(x, z + r.randf() * STEP)
			var roll := r.randf()
			var kind := r.randi()
			var size := r.randf_range(0.8, 1.35)
			var turn := r.randf() * TAU
			var hue := r.randf()
			z += STEP
			var inby := ReachShape.edge(x) - p.y
			if inby < 7.0 or absf(x) < S.FROM + 3.0:
				continue
			var off := ReachShape.off_road(x, p.y)
			var what := _wood_at(x, p.y, clumps.get_noise_2dv(p) + 0.12)
			var share: float = what[0]
			if off < 4.4 or ReachPlaces.clears(p, 0.0):
				continue
			var free := true
			for q: Vector2 in ways:
				if q.distance_squared_to(p) < 9.0:
					free = false
					break
			if not free:
				continue
			var at := Vector3(x, S.ground(x, p.y) - 0.06, p.y)
			if roll < share:
				var sp: String = what[1][kind % (what[1] as Array).size()]
				if inby < 26.0:
					size *= 0.72      # the wind keeps them low
				var c := Color(0.27, 0.40, 0.18).lerp(Color(0.44, 0.50, 0.23), hue)
				if sp in ["spruce", "fir", "pine"]:
					c = Color(0.17, 0.29, 0.18).lerp(Color(0.27, 0.36, 0.20), hue)
				elif sp == "blossom":
					c = Color(0.93, 0.74, 0.78).lerp(Color(0.95, 0.88, 0.84), hue)
				elif sp in ["aspen", "elm"] and hue > 0.72:
					c = Color(0.72, 0.58, 0.24)
				list.append([sp, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at), c])
				trunks.append([at, 0.4 * size])
			elif roll < share + 0.10 + 0.25 * share:
				var sp: String = ["shrub", "fern", "shrub", "heather", "flower_shrub"][kind % 5]
				if sp == "fern" and share < 0.3:
					sp = "heather"
				list.append([sp, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size * 0.85), at),
					Color(0.62, 0.42, 0.62) if sp == "heather" else (Color(0.93, 0.86, 0.72) if sp == "flower_shrub" else Color(0.27, 0.40, 0.18).lerp(Color(0.42, 0.48, 0.22), hue))])
		a += STEP


# ---------------------------------------------------------------- grass

func _tend_grass(eye: Vector3) -> void:
	if absf(eye.x) < S.FROM - GRASS_SEEN - 10.0 and _cells.is_empty():
		return
	for c: Vector2i in _cells.keys():
		if _cells[c] and _middle(c).distance_to(Vector2(eye.x, eye.z)) > GRASS_SEEN + CELL * 1.6:
			(_cells[c] as Node).queue_free()
			_cells.erase(c)
	if absf(eye.x) < S.FROM - GRASS_SEEN - 10.0:
		return
	var best := Vector2i.ZERO
	var best_d := GRASS_SEEN + CELL * 0.75
	var here := Vector2i(floori(eye.x / CELL), floori(eye.z / CELL))
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var c := here + Vector2i(dx, dz)
			var d := _middle(c).distance_to(Vector2(eye.x, eye.z))
			if d < best_d and not _cells.has(c) and absf(_middle(c).x) + CELL * 0.5 > SOWN and absf(_middle(c).x) < S.TIP:
				best = c
				best_d = d
	if best_d < GRASS_SEEN + CELL * 0.75:
		_look = 0.0
		_cells[best] = null
		_sow(best)


static func _middle(c: Vector2i) -> Vector2:
	return (Vector2(c) + Vector2(0.5, 0.5)) * CELL


func _sow(c: Vector2i) -> void:
	var k := int(c.x >= 0)
	if _blades.is_empty():
		var turf := preload("res://scripts/plants/turf_mesh.gd")
		var made: Array = []
		await Pace.on_worker(func() -> void:
			for q in 2:
				made.append([turf.patch(80, 80, 1.6, 0.17, 0.42, 2, 71 + q), turf.patch(14, 80, 1.6, 0.17, 0.42, 0, 71 + q)]), "reach: blades")
		if _blades.is_empty():
			for q in 2:
				for m: ArrayMesh in made[q]:
					m.surface_set_material(0, grass_mats[q])
			_blades = made
	var out := [null, null]
	await Pace.on_worker(func() -> void:
		var r := RandomNumberGenerator.new()
		r.seed = hash(c)
		var xf: Array[Transform3D] = []
		const STEP := 1.25
		var n := int(CELL / STEP)
		for i in n * n:
			var x := c.x * CELL + (i % n + r.randf()) * STEP
			var z := c.y * CELL + (i / n + r.randf()) * STEP
			var yaw := r.randf() * TAU
			var size := r.randf_range(0.85, 1.25)
			if absf(x) < SOWN or z > ReachShape.edge(x) - 0.4 or z < S.WALL_Z + 3.0 or absf(x) > S.TIP or bare(Vector2(x, z)):
				continue
			var up := Vector3(_level(x - 0.7, z) - _level(x + 0.7, z), 1.4, _level(x, z - 0.7) - _level(x, z + 0.7)).normalized()
			var side := up.cross(Vector3.FORWARD).normalized()
			xf.append(Transform3D(Basis(side, up, side.cross(up)) * Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), Vector3(x, _level(x, z) - 0.01, z)))
		out[0] = xf, "reach: grass")
	var root := Node3D.new()
	root.name = "Grass"
	var xf: Array[Transform3D] = out[0]
	for far in (2 if not xf.is_empty() else 0):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = _blades[k][far]
		mm.instance_count = xf.size()
		for i in xf.size():
			mm.set_instance_transform(i, xf[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_begin = 43.0 if far else 0.0
		mmi.visibility_range_end = GRASS_SEEN if far else 43.0
		root.add_child(mmi)
	if not is_inside_tree():
		root.free()
		return
	add_child(root, true)
	_cells[c] = root


## Floors, where no grass grows: name -> [how far they reach along x and z, radius]
const FLOORS := {"lodge": [2.0, 0.0, 3.4], "ropewalk": [15.0, 1.6, 2.6], "sail_loft": [5.0, 0.0, 4.2], "beacon": [0.0, 0.0, 3.6]}
static func bare(p: Vector2) -> bool:
	for n: String in FLOORS:
		var d := (p - ReachPlaces.at(n)).abs()
		var f: Array = FLOORS[n]
		if d.x < f[0] + f[2] and Vector2(maxf(d.x - f[0], 0.0), maxf(d.y - f[1], 0.0)).length() < f[2]:
			return true
	return false
