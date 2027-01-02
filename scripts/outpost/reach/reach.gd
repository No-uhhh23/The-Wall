class_name Reach
extends Node3D
## The outpost beyond the town: the long crescent of land on both sides, out to where the mountain ends (ReachShape).
## Ground and cliff are baked (tools/reach/bake_reach.gd) and always there, coarser from afar. Everything else (what
## you stand on, grass, trees, the brink's wall, the places) goes up on helper threads as the player comes near, so
## the town pays nothing for it.

const OutpostRock := preload("res://scripts/outpost/outpost_rock.gd")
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
const FolkThings := preload("res://scripts/outpost/reach/places/folk_things.gd")
const Cliff := preload("res://scripts/outpost/reach/places/cliff.gd")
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
				got["%s%d" % [side, k]] = load(S.LAND + "%s_%d.res" % [side, k])
		for k in S.TOWN_PIECES:
			got["town%d" % k] = load(S.LAND + "town_%d.res" % k), "reach: land")
	var rock := TheWall.rock_material(Color(0.30, 0.28, 0.272))
	var brow := ShaderMaterial.new()
	brow.shader = preload("res://scenes/outpost/materials/brink_brow.gdshader")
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
		mat.set_shader_parameter("open_land", 1.0)
		mat.set_shader_parameter("shadow_tint", Color(0.56, 0.46, 0.44))      # (the ploughed soil has the same)
		mat.set_shader_parameter("shadow_fill", 0.34)
		ground_mats.append(mat)
		var grass := ShaderMaterial.new()
		grass.shader = preload("res://scenes/outpost/materials/town_grass.gdshader")
		for e: Array in [["mask_tex", mask], ["mask_rect", rect], ["far_share", 14.0 / 80.0], ["flex", 0.2], ["flex_height", 0.3], ["push_ground", 1.0], ["open_land", 1.0]]:
			grass.set_shader_parameter(e[0], e[1])
		grass_mats.append(grass)
		for k in S.PIECES:
			var m: ArrayMesh = got["%s%d" % [side, k]]
			for what: Array in [[m, mat, ""], [m.get_meta("rock"), rock, "_rock"], [m.get_meta("brow"), brow, "_brow"]]:
				var mi := MeshInstance3D.new()
				mi.name = "%s_%d%s" % [side, k, what[2]]
				mi.mesh = what[0]
				mi.material_override = what[1]
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				land.add_child(mi)
		await Pace.rest("reach: land up")
	# the cliff under the town; while the climb of the first hour stands, that has a rock face of its own (ClimbTrail)
	var under := Node3D.new()
	under.name = "TownCliff"
	under.add_to_group(&"town_cliff")
	under.visible = get_tree().get_nodes_in_group(&"climb_trail").is_empty()
	land.add_child(under)
	for k in S.TOWN_PIECES:
		var m: ArrayMesh = got["town%d" % k]
		for what: Array in [[m, rock], [m.get_meta("brow"), brow]]:
			var mi := MeshInstance3D.new()
			mi.mesh = what[0]
			mi.material_override = what[1]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			under.add_child(mi)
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
			near.add(Vector2(mid, -149.0), 1000.0, _strew.bind(side, k))
			near.add(Vector2(mid, -290.0), 560.0, _rockfall.bind(side, k))
	for side: float in [-1.0, 1.0]:
		near.add(Vector2(side * 1050.0, -240.0), 1500.0, Cliff.build.bind(self, side))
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
	_tend_flowers(cam.global_position)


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
				var over := ReachShape.brow_drop(side * ax, S.BACK + jj * S.STEP - e + 0.6)      # it goes down with the brow
				data[j * n + i] = (g[jj * S.NX + ii] - over) / S.STEP if ii < S.NX and jj < S.NZ and S.BACK + jj * S.STEP <= e + S.STEP else NAN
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

## A few stretches of dry wall, 3 m each, laid once and set again and again along the brink. Laid by many hands out of
## whatever lay about, and left alone since: it sags, leans and bulges, and here and there it has come down.
## All of them are as high at their ends (WALL_END), so that any one goes on in any other, either way round.
const WALL_END := 0.80
const WALL_KINDS := 8      ## 0..3 stand, 4 sags, 5 has lost its middle, 6 is little more than its foot, 7 is gone but for what rolled inward
func _wall_pieces() -> void:
	var tms: Array[TownMesh] = []
	await Pace.on_worker(func() -> void:
		for k in WALL_KINDS:
			tms.append(_dry_wall(k)), "reach: dry wall")
	var keep := Node3D.new()
	for tm in tms:
		var mi := tm.commit(keep, "Wall")
		_wall_mesh.append(_with_lods(mi.mesh))
		lift(_wall_mesh[-1])
	keep.free()


static func _dry_wall(k: int) -> TownMesh:
	var tm := TownMesh.new()
	var r := RandomNumberGenerator.new()
	r.seed = 940 + k
	var lost: float = [0.0, 0.10, -0.08, 0.05, 0.30, 0.62, 0.50, 0.9][k]
	var wide: float = [0.8, 0.6, 1.0, 0.5, 1.1, 0.72, 1.25, 9.0][k]
	var mid: float = [0.2, -0.4, 0.3, 0.6, 0.1, -0.2, 0.0, 0.0][k]
	var ph := r.randf() * TAU
	var top := func(x: float) -> float:      # how high it stands at x
		var in_by := smoothstep(1.5, 0.9, absf(x))
		return WALL_END + in_by * (0.07 * sin(x * 3.1 + ph) + 0.05 * sin(x * 7.3 + ph)) - lost * exp(-pow((x - mid) / wide, 2.0)) * (1.0 if k == 7 else smoothstep(1.55, 0.8, absf(x)))
	var bulge := func(x: float, y: float) -> float: return 0.07 * sin(x * 1.9 + ph) * smoothstep(1.5, 0.8, absf(x)) * sin(clampf(y, 0.0, 1.0) * PI)
	var pick := func() -> String:
		var q := r.randf()
		return "ancient_cut" if q < 0.62 else ("boulder" if q < 0.86 else "stone_cut")
	var y := -0.28
	var row := 0
	while y < 1.0:
		var high: float = [0.40, 0.27, 0.23, 0.17, 0.2, 0.15, 0.15][mini(row, 6)] * r.randf_range(0.9, 1.1)
		var x := -1.58 + r.randf_range(0.0, 0.22)
		while x < 1.45:
			var w := r.randf_range(0.20, 0.44) if r.randf() < 0.55 else r.randf_range(0.44, 0.80)
			var c := x + w * 0.5
			x += w
			var t := float(top.call(c))
			if y + high * 0.55 > t:
				continue
			var h := high * r.randf_range(0.86, 1.22)      # no course runs level for long
			var tilt := 3.5 + 7.0 * smoothstep(0.35, 0.0, t - y - high)      # what lies loose on top has shifted
			for face: float in [-1.0, 1.0]:      # two skins, no stone of one behind its like in the other
				var slip := r.randfn(0, 0.05) if face > 0.0 else 0.0
				Stones.block(tm, Vector3(c + slip, y + high * 0.5 + r.randfn(0, 0.016), face * (0.155 - 0.035 * row * 0.5) + float(bulge.call(c, y)) + r.randfn(0, 0.022)), Vector3(w * 1.04, h, 0.33 + r.randf_range(-0.04, 0.06)),
					pick.call(), Vector3(r.randfn(0, tilt), r.randfn(0, 5.0), r.randfn(0, tilt)), 4, 0.17)
			if w < 0.5 and r.randf() < 0.4:      # a pinning driven into the joint
				Stones.block(tm, Vector3(x, y + high * 0.95, 0.26 * (1.0 if r.randf() < 0.5 else -1.0) + float(bulge.call(c, y))), Vector3(0.16, 0.07, 0.14), pick.call(), Vector3(r.randfn(0, 9), r.randf() * 90.0, r.randfn(0, 12)), 2, 0.2)
		y += high * 0.93
		row += 1
	# earth and small stone in the heart of it: no light comes through
	for q in 12:
		var c := -1.5 + 0.25 * (q + 0.5)
		var t := float(top.call(c)) - 0.13
		if t > 0.05:
			tm.box(Vector3(c, (t - 0.3) * 0.5, float(bulge.call(c, 0.4)) * 0.7), Vector3(0.27, t + 0.3, 0.26), "boulder", Vector3.ZERO, false)
	# what is left of the cope: long stones across the top, on edge, fallen over against each other, many of them gone
	var x := -1.42 + r.randf() * 0.3
	while x < 1.4:
		var w := r.randf_range(0.16, 0.42)
		if r.randf() < 0.62:
			var on_edge := r.randf() < 0.4
			var t := float(top.call(x))
			Stones.block(tm, Vector3(x, t + (0.10 if on_edge else 0.03), float(bulge.call(x, t))), Vector3(0.17 if on_edge else w * 1.2, 0.32 if on_edge else 0.17, r.randf_range(0.42, 0.66)), pick.call(),
				Vector3(r.randfn(0, 5), r.randfn(0, 13), r.randfn(14, 9) if on_edge else r.randfn(0, 7)), 4, 0.18)
		x += w + r.randf_range(0.0, 0.16)
	# and what came down lies at its foot, sunk in
	for q in [2, 3, 1, 3, 9, 17, 16, 34][k]:
		var out := absf(r.randfn(0.42, 0.42)) + 0.34
		if k >= 6 and q % 3:
			out = -absf(r.randfn(0.3, 1.15)) / 0.8      # in over the grass
		var s := r.randf_range(0.18, 0.5) * (1.35 if k == 7 and q % 5 == 0 else 1.0)
		Stones.block(tm, Vector3(clampf(mid + r.randfn(0, wide * 0.8), -1.5, 1.5), s * 0.08, out * (1.0 if r.randf() < 0.72 or out < 0.0 else -0.8)), Vector3(s, s * 0.55, s * r.randf_range(0.6, 0.95)), "boulder" if r.randf() < 0.5 else "ancient_cut",
			Vector3(r.randfn(0, 16), r.randf() * 180.0, r.randfn(0, 16)), 4, 0.2)
	return tm


static func _with_lods(from: ArrayMesh) -> ArrayMesh:
	var im := ImporterMesh.new()
	for i in from.get_surface_count():
		im.add_surface(Mesh.PRIMITIVE_TRIANGLES, from.surface_get_arrays(i), [], {}, from.surface_get_material(i))
	im.generate_lods(50.0, 25.0, [])
	return im.get_mesh()


## Which of the walls stands here: mostly whole, worse and worse toward the end of the land.
static func _wall_kind(at: Vector3) -> int:
	var r := absi(hash(Vector2i(roundi(at.x * 4.0), roundi(at.z * 4.0)))) % 1000 / 1000.0
	var worn := 0.17 + 0.36 * smoothstep(1850.0, 2140.0, absf(at.x))
	var beat := fposmod(at.x, 23.0 if at.x < -2040.0 else 38.0)
	if at.x < 0.0 and beat < 5.6:      # here it has come down altogether, two lengths together
		return 7 if at.x < -1700.0 and beat < 2.95 else 6
	if r < worn:
		return 4 + int(r / worn * 2.999)
	return int((r - worn) / (1.0 - worn) * 3.999)


func _brink(side: float, k: int) -> void:
	if _wall_mesh.is_empty():
		await _wall_pieces()
	var out := [[], []]
	await Pace.on_worker(func() -> void:
		var x := S.FROM + k * S.PIECE - (10.6 if k == 0 else 0.0)      # (from the end of the town's own wall, CliffWall.RUNS)
		var end := minf(S.FROM + (k + 1) * S.PIECE, S.TIP - 70.0)
		while x < end:
			var a := Vector2(side * x, ReachShape.edge(side * x) - 2.4 + smoothstep(S.FROM + 1.0, S.FROM - 9.0, x))      # (the town's own stands a metre further out)
			var step := 2.95 / sqrt(1.0 + pow(ReachShape.edge(side * (x + 1.5)) - ReachShape.edge(side * (x - 0.5)), 2.0) * 0.25)
			x += step
			var b := Vector2(side * x, ReachShape.edge(side * x) - 2.4 + smoothstep(S.FROM + 1.0, S.FROM - 9.0, x))      # (the town's own stands a metre further out)
			var pa := Vector3(a.x, _level(a.x, a.y), a.y)
			var pb := Vector3(b.x, _level(b.x, b.y), b.y)
			var along := (pb - pa) / 3.0
			if side < 0.0:
				along = -along
			out[0].append(Transform3D(Basis(along * 1.02, Vector3(0, 0.88 + 0.14 * sin(x * 0.21), 0), Vector3(-along.z, 0, along.x).normalized()), (pa + pb) * 0.5))
		if k == int((S.TIP - 70.0 - S.FROM) / S.PIECE):      # and across the last of the land to the Wall
			var ax := side * end
			var z := ReachShape.edge(ax) - 2.6
			while z > S.WALL_Z + 4.0:
				out[0 if side > 0.0 else 1].append(Transform3D(Basis(Vector3(0, 0, 1), Vector3.UP, Vector3(-1, 0, 0)), Vector3(ax, S.ground(ax, z - 1.5), z - 1.5)))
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
		var mine := xf.filter(func(t: Transform3D) -> bool: return _wall_kind(t.origin) == q)
		mm.instance_count = mine.size()
		for i in mine.size():
			var t: Transform3D = mine[i]
			var turn := hash(Vector2i(t.origin.x * 9.0, 5))
			t = t.scaled_local(Vector3(1.0, 0.86 + 0.045 * (absi(turn / 7) % 8), 1.0))
			if q < 4 and turn % 2:      # the other way round it is another wall
				t = t * Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO)
			mm.set_instance_transform(i, t)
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
	for t: Transform3D in xf + out[1]:      # (out[1]: closed by the rocks that came down there, West.draw_last_bell)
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


## Pieces of the Wall that came down long before anybody lived here, in twos and threes, half sunk and mossed over.
var _crags: Array = []       ## [mesh, shape]
var _crag_look: ShaderMaterial

static func crags_of(side: float, k: int) -> Array:      ## -> [[design, transform]...] of one stretch
	var r := RandomNumberGenerator.new()
	r.seed = 5200 + k * 2 + int(side > 0.0)
	var out: Array = []
	for g in 5:
		var a := S.FROM + 40.0 + WOODS * k + r.randf() * WOODS
		var x := side * a
		if a > S.TIP - 220.0:
			continue
		var z := lerpf(S.WALL_Z + 40.0, ReachShape.edge(x) - 24.0, r.randf())
		var big := r.randf_range(0.65, 1.35)
		for q in r.randi_range(2, 5):
			var p := Vector2(x, z) + Vector2.from_angle(r.randf() * TAU) * (0.0 if q == 0 else r.randf_range(7.0, 15.0) * big)
			var s := big * (1.0 if q == 0 else r.randf_range(0.18, 0.5))
			if ReachShape.off_road(p.x, p.y) < 5.0 + 8.0 * s or ReachShape.edge(p.x) - p.y < 9.0 + 7.0 * s or ReachPlaces.clears(p, 8.0 * s):
				continue
			var low := INF
			for e in 6:
				var c := p + Vector2.from_angle(TAU * e / 6.0) * 5.0 * s
				low = minf(low, S.ground(c.x, c.y))
			var turn := Basis.from_euler(Vector3(r.randfn(0, 0.16), r.randf() * TAU, r.randfn(0, 0.16)))
			out.append([r.randi() % 4, Transform3D(turn.scaled(Vector3.ONE * s), Vector3(p.x, low + 2.6 * s, p.y))])
	if S.FROM + WOODS * (k + 1) >= S.TIP:      # the last strip: rubble along the Wall's foot, or turf and rock met on a ruled line
		var a := S.TIP - 78.0
		while a < S.TIP - 4.0:
			a += r.randf_range(0.25, 0.95)
			var x := side * a
			var off := 5.2 * pow(r.randf(), 1.5)      # most of it close in; the face stands at -297 to -300
			var p := Vector2(x, -299.4 + off)
			var s := r.randf_range(0.03, 0.17) * (1.0 - 0.13 * off)
			if ReachShape.edge(x) - p.y < 0.8 + 6.0 * s:
				continue
			var turn := Basis.from_euler(Vector3(r.randfn(0, 0.4), r.randf() * TAU, r.randfn(0, 0.4)))
			out.append([r.randi() % 4, Transform3D(turn.scaled(Vector3.ONE * s), Vector3(x, S.ground(x, p.y) + r.randf_range(0.4, 2.0) * s, p.y))])
		if side < 0.0:      # and in the west a piece of the Wall itself has come down across the last strip: nobody goes further
			var ax := -(S.TIP - 70.0)
			var z := S.WALL_Z + 2.9
			while z < ReachShape.edge(ax) + 0.4:
				for q in 3:
					var s := (r.randf_range(0.24, 0.44) if q == 0 else r.randf_range(0.07, 0.2)) * (1.0 - 0.35 * smoothstep(S.WALL_Z + 8.0, S.WALL_Z + 24.0, z))
					var p := Vector2(ax + (r.randf_range(-1.6, 0.4) if q == 0 else r.randf_range(-0.5, 5.0)), z + r.randf_range(-1.2, 1.2))
					if ReachShape.edge(p.x) - p.y < 0.6:
						continue
					var turn := Basis.from_euler(Vector3(r.randfn(0, 0.35), r.randf() * TAU, r.randfn(0, 0.35)))
					out.append([r.randi() % 4, Transform3D(turn.scaled(Vector3.ONE * s), Vector3(p.x, S.ground(p.x, p.y) + r.randf_range(1.2, 2.4) * s, p.y))])
				z += r.randf_range(1.5, 2.4)
	for t: Array in tufts(side, S.FROM + WOODS * k):      # a stone or two in the heart of a tuft of scrub
		var c: Vector2 = t[0]
		for q in int(t[2] * 4.0):
			var s := r.randf_range(0.05, 0.10) if q else r.randf_range(0.09, 0.17)
			var p := c + Vector2.from_angle(r.randf() * TAU) * (0.0 if q == 0 else r.randf_range(0.9, 2.4))
			var turn := Basis.from_euler(Vector3(r.randfn(0, 0.3), r.randf() * TAU, r.randfn(0, 0.3)))
			out.append([r.randi() % 4, Transform3D(turn.scaled(Vector3.ONE * s), Vector3(p.x, S.ground(p.x, p.y) + 1.6 * s, p.y))])
	return out


## Low tufts of scrub and stone all over the open turf, so that no lawn lies bare: [middle, kind, 0..1].
static func tufts(side: float, a0: float) -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = 9100 + int(a0) * int(side)
	var out: Array = []
	const STEP := 10.5
	var lay := FastNoiseLite.new()      # in the east: thickets here, open turf there. One tuft to every ten metres looked sown
	lay.seed = 79
	lay.frequency = 0.016
	lay.fractal_octaves = 2
	var a := a0
	while a < minf(a0 + WOODS, S.TIP - 40.0):
		var z := S.WALL_Z + 30.0
		while z < S.FRONT:
			var p := Vector2(side * (a + r.randf() * STEP), z + r.randf() * STEP)
			var kind := r.randf()
			var rich := r.randf()
			z += STEP
			if side > 0.0:
				var thick := lay.get_noise_2dv(p)
				if thick < 0.03 + 0.16 * (kind - 0.5):
					continue
				rich = clampf(0.45 + 0.6 * rich * thick * 4.0, 0.3, 1.0)
				p += Vector2(lay.get_noise_2d(p.x + 1.0, p.y) - thick, lay.get_noise_2d(p.x, p.y + 1.0) - thick) * 160.0      # drawn together
				kind = fposmod(lay.get_noise_2d(p.x * 0.7 + 500.0, p.y * 0.7) * 2.2 + 0.5 + 0.16 * (kind - 0.5), 1.0)      # and each of one kind
			if rich < 0.22 or ReachShape.edge(p.x) - p.y < 6.0 or absf(p.x) < S.FROM + 6.0:
				continue
			if ReachShape.off_road(p.x, p.y) < 5.6 or ReachPlaces.worked(p) or ReachPlaces.clears(p, -0.6 * ReachPlaces.keep(p)) or ReachFolk.busy(p, 3.4) or ReachPlaces.in_field(p, 2.0) or p.x < 0.0 and West.Farms.tilled(p, 1.7):
				continue
			out.append([p, kind, rich])
		a += STEP
	for e: Array in ReachPlaces.HEDGES if side > 0.0 else []:
		var c := ReachPlaces.at(e[0])
		for k in (e[1] as Array).size() - 1:
			var from: Vector2 = c + e[1][k]
			var to: Vector2 = c + e[1][k + 1]
			var t := 0.0
			while t < 1.0:
				var p := from.lerp(to, t) + Vector2(r.randfn(0, 0.5), r.randfn(0, 0.5))
				var rich := r.randf_range(0.16, 0.62)
				var gap := r.randf() < 0.10      # where the sheep go through
				t += (r.randf_range(1.5, 2.9) + (4.0 if gap else 0.0)) / from.distance_to(to)
				if p.x < a0 or p.x >= a0 + WOODS or ReachShape.edge(p.x) - p.y < 6.0 or ReachShape.off_road(p.x, p.y) < 4.6 or ReachPlaces.worked(p) or ReachPlaces.clears(p, -0.6 * ReachPlaces.keep(p)) or ReachFolk.busy(p, 3.4) or ReachPlaces.in_field(p, 2.6):
					continue
				out.append([p, [0.05, 0.95, 0.05, 0.95, 0.75, 0.50, 0.3][r.randi() % 7], rich])
	return out


func _strew(side: float, k: int) -> void:
	if _crags.is_empty():
		var made: Array = []
		await Pace.on_worker(func() -> void:
			for q in 4:
				var m := WallProps.crag_mesh([Vector3(11, 9, 9), Vector3(8, 12, 8), Vector3(14, 7.5, 9), Vector3(9, 10, 12)][q], 930 + q, 0.3, 1.5)
				made.append([_with_lods(m), m.create_trimesh_shape()]), "reach: crags")
		_crag_look = OutpostRock.look("crag")
		_crags = made
	var list: Array = []
	await Pace.on_worker(func() -> void: list.append_array(crags_of(side, k)), "reach: where crags lie")
	if list.is_empty() or not is_inside_tree():
		return
	var body := StaticBody3D.new()
	body.name = "Boulders"
	for q in 4:
		var mine: Array = list.filter(func(e: Array) -> bool: return e[0] == q).map(func(e: Array) -> Transform3D: return e[1])
		# The stones one steps over are the same rocks a tenth as large: in a group of their own, which is told so
		# (lod_bias), or each of two hundred is drawn with every triangle of a crag.
		for some: Array in [mine.filter(func(t: Transform3D) -> bool: return t.basis.y.length() < 0.2), mine.filter(func(t: Transform3D) -> bool: return t.basis.y.length() >= 0.2)]:
			if not some.is_empty():
				var mmi := _many(self, _crags[q][0], some, 900.0)
				mmi.material_override = _crag_look
				mmi.lod_bias = clampf(some.map(func(t: Transform3D) -> float: return t.basis.y.length()).max(), 0.01, 1.0)
		for t: Transform3D in mine:
			if t.basis.y.length() < 0.12:
				continue      # one steps over it
			var cs := CollisionShape3D.new()
			cs.shape = _crags[q][1]
			cs.transform = t
			body.add_child(cs)
	add_child(body, true)


## Broken rock along the Wall's foot, the same as before the fissure (Rockfall).
static var _grit: ShaderMaterial
func _rockfall(side: float, k: int) -> void:
	var a0 := (S.FROM if k else 267.0) + WOODS * k
	var a1 := minf(S.FROM + WOODS * (k + 1), S.TIP - 24.0) - 4.0
	if a1 - a0 < 30.0:
		return
	var clear := func(p: Vector2, r: float) -> bool:      # nothing may hang over the brink, or lie on the road or in a place
		return ReachPlaces.clears(p, r) or ReachShape.off_road(p.x, p.y) < r + 3.0 or minf(ReachShape.edge(p.x), ReachShape.edge(p.x + side * r)) - p.y < r + 1.5
	var fallen := Rockfall.sites(minf(side * a0, side * a1), maxf(side * a0, side * a1), 4100 + k + (50 if side > 0.0 else 0), clear)
	var by := []
	for f: Array in fallen:      # at the narrow ends a rock as big as a house leaves no land
		var at: Vector2 = f[0]
		f[1] = float(f[1]) * lerpf(1.0, [0.06, 0.62, 0.2, 0.32][absi(int(at.x / 9.0)) % 4], smoothstep(1900.0, 2080.0, absf(at.x)))
		if at.x < -2060.0 and at.x > -2072.0:      # two of them came down together, and then a long stretch with none
			by = [Vector2(at.x - 13.8, at.y + 1.2), float(f[1]) * 0.7]
			f[1] *= 0.3
	if not by.is_empty():
		fallen.append(by)
	var heaps := Rockfall.cones(fallen, clear)
	if _grit == null:
		_grit = ShaderMaterial.new()
		_grit.shader = preload("res://scenes/outpost/materials/wallwood_floor.gdshader")
		_grit.set_shader_parameter("mask_rect", Vector4(0, 0, 1, 1))
	var root := Node3D.new()
	root.name = "Rockfall%s%d" % ["East" if side > 0.0 else "West", k]
	add_child(root)
	await Rockfall.build_heaps(root, heaps, _grit, S.ground)
	if is_instance_valid(root) and root.is_inside_tree():
		await Rockfall.cover(root, heaps, 4300 + k, S.ground)
	if is_instance_valid(root) and root.is_inside_tree():
		await Rockfall.build(root, fallen, 4100 + k, func(x: float, z: float) -> float: return S.ground(x, z) + Rockfall.heap(heaps, x, z),
			func(p: Vector2, r: float) -> bool: return ReachPlaces.clears(p, r) or ReachShape.off_road(p.x, p.y) < r + 2.2)


# ---------------------------------------------------------------- flowers

const Meadow := preload("res://scripts/outpost/town/places/meadow.gd")
const BED := 28.0
const BLOOM := 62.0
var _beds := {}              ## Vector2i -> Node3D, or null while it is being planted

func _tend_flowers(eye: Vector3) -> void:
	var here := Vector2(eye.x, eye.z)
	for c: Vector2i in _beds.keys():
		if _beds[c] and ((Vector2(c) + Vector2(0.5, 0.5)) * BED).distance_to(here) > BLOOM + BED * 1.5:
			(_beds[c] as Node).queue_free()
			_beds.erase(c)
	if absf(eye.x) < S.FROM - BLOOM or _beds.values().has(null):
		return
	var best := Vector2i.ZERO
	var near_ := BLOOM
	for j in range(-3, 4):
		for i in range(-3, 4):
			var c := Vector2i(floori(eye.x / BED) + i, floori(eye.z / BED) + j)
			var d := ((Vector2(c) + Vector2(0.5, 0.5)) * BED).distance_to(here)
			if d < near_ and not _beds.has(c):
				best = c
				near_ = d
	if near_ < BLOOM:
		_beds[best] = null
		_plant_bed(best)


func _plant_bed(c: Vector2i) -> void:
	var out := [{}]
	await Pace.on_worker(func() -> void: out[0] = _bed(c), "reach: flowers")
	var root := Node3D.new()
	root.name = "Flowers"
	if not is_inside_tree():
		root.free()
		return
	add_child(root, true)
	if not (out[0] as Dictionary).is_empty():
		await Meadow._draw(root, c, out[0])
	_beds[c] = root


## Drifts of one kind, as on the town's lawns (meadow.gd), broader and with more tall grass between.
static func _bed(c: Vector2i) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = hash(c) + 5
	var drift := FastNoiseLite.new()
	drift.seed = 611
	drift.frequency = 0.028
	drift.fractal_octaves = 2
	var knot := FastNoiseLite.new()      # in clumps, with bare turf between them: spaced out singly they looked planted
	knot.seed = 612
	knot.frequency = 0.15
	var kinds := {}
	const STEP := 1.6
	var n := int(BED / STEP)
	for i in n * n:
		var p := Vector2((c.x + (i % n + r.randf()) / n) * BED, (c.y + (i / n + r.randf()) / n) * BED)
		var many := smoothstep(-0.02, 0.30, drift.get_noise_2d(p.x, p.y)) * 0.55
		var tall := smoothstep(-0.14, 0.28, drift.get_noise_2d(p.x + 900.0, p.y)) * 0.62
		var clump := smoothstep(0.02, 0.30, knot.get_noise_2d(p.x, p.y))
		many *= 0.25 + 1.5 * clump
		tall *= 2.1 * clump
		var roll := r.randf()
		if roll > many + tall + 0.006 or absf(p.x) < S.FROM or absf(p.x) > S.TIP - 34.0 or p.y < S.WALL_Z + 22.0 or p.y > ReachShape.edge(p.x) - 3.4 or ReachShape.off_road(p.x, p.y) < 2.8 or bare(p):
			continue
		var worn := false
		for w: Array in ReachPlaces.WAYS:
			if absf(ReachPlaces.at(w[0]).x - p.x) < 60.0:
				for q: Vector2 in ReachPlaces.way(w):
					worn = worn or q.distance_squared_to(p) < 3.0
		if worn or ReachPlaces.at("shipyard").distance_to(p) < 29.0:
			continue
		var flower := roll < many
		var kind := posmod(floori(p.x / 85.0 + 0.3 * sin(p.y * 0.05)) * 3 + floori(p.y / 90.0), Meadow.FLOWERS.size())
		if r.randf() < 0.07:
			kind = r.randi() % Meadow.FLOWERS.size()
		var f: Array = Meadow.FLOWERS[kind] if flower else []
		var g: Array = Meadow.GREENS[kind % Meadow.GREENS.size()]
		var name_: String = f[0] if flower else g[0]
		var size := lerpf(f[2], f[3], pow(r.randf(), 1.4)) * 1.15 if flower else lerpf(g[1], g[2], pow(r.randf(), 1.3)) * 1.1
		var tint := (f[1][0] as Color).lerp(f[1][1], pow(r.randf(), 2.0)) * r.randf_range(0.86, 1.08) if flower else Color(0.74, 0.62, 0.42)
		if not kinds.has(name_):
			kinds[name_] = []
		kinds[name_].append([Transform3D(Basis.from_euler(Vector3(r.randfn(0.0, 0.07), r.randf() * TAU, r.randfn(0.0, 0.07))).scaled(Vector3(size, size * r.randf_range(0.82, 1.2), size)),
			Vector3(p.x, S.ground(p.x, p.y) - 0.015, p.y)), tint])
	return kinds


## Out here one often looks at the shaded side of things (the sun stands over the cliff). In the town's streets that shade
## is a cool blue; in the open the sunny land throws its warm light back, and neither stones nor old wood are black.
static var _open_mats := {}
static func in_open(root: Node) -> void:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is ArrayMesh and not mi.material_override:
			lift(mi.mesh)


## graves: the small stones are seen against bright straw, and were near black pegs there: theirs is lighter still
static var _grave_mats := {}
static func lift(mesh: ArrayMesh, graves := false) -> void:
	var mats := _grave_mats if graves else _open_mats
	if mats.is_empty():
		for key: String in LIFTED:
			var m := TownMats.get_mat(key) as ShaderMaterial
			if m and not mats.has(m):
				var own := m.duplicate() as ShaderMaterial
				own.set_shader_parameter("shadow_tint", Color(0.75, 0.735, 0.66) if graves else Color(0.66, 0.60, 0.53))
				own.set_shader_parameter("shadow_fill", 0.9 if graves else 0.52)
				if key == "boulder":      # (another shader: no shade of its own to warm)
					own.set_shader_parameter("own_color", Color(0.60, 0.535, 0.45))
				mats[m] = own
	for i in mesh.get_surface_count():
		var own: ShaderMaterial = mats.get(mesh.surface_get_material(i))
		if own:
			mesh.surface_set_material(i, own)
const LIFTED := ["boulder", "stone", "stone_warm", "stone_dark", "ancient", "slab_stone", "walls", "paving", "setts", "ancient_cut", "ancient_smooth", "ancient_statue", "stone_cut", "stone_dark_cut", "stone_warm_cut",
	"weathered", "weathered_dark", "weathered_new", "weathered_red", "weathered_green", "hand_straw", "hand_straw_new", "hand_reed", "straw_old", "reed_mauve", "reed_grey", "reed_brown", "hessian", "clay_daub", "rope_old", "iron_rust",
	"bark", "bark_pale", "bark_felled", "wallstone", "wallstone_dark", "wallstone_pale", "wallstone_low", "wallstone_top", "old_sail", "log_bark", "log_cleft", "split_wood", "log_end", "log_end_split", "log_end_stack"]


func _place(n: String) -> void:
	var from: GDScript = West if ReachPlaces.at(n).x < 0.0 else East
	var root := Node3D.new()
	root.name = n.to_pascal_case()
	add_child(root)
	if from.has_method("draw_" + n):
		var tm := TownMesh.new()
		tm.plants = []
		await Pace.on_worker(func() -> void:
			from.call("draw_" + n, tm, ReachShape.ground)
			FolkThings.draw(n, tm, ReachShape.ground), "reach: " + n)
		if not is_inside_tree():
			return
		await tm.commit_in_squares_paced(root, n, 40.0, SEE, FINE)
		if is_instance_valid(root) and not (tm.plants as Array).is_empty():
			TownProps.grow(root, tm.plants, ReachShape.ground)
	if not is_inside_tree():
		return
	if n.begins_with("barrow"):      # a low sun drew a long dark stripe down the mound from every tuft; the grass round them throws none either
		for mmi: MultiMeshInstance3D in root.find_children("*", "MultiMeshInstance3D", true, false):
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if from.has_method("finish_" + n):
		if from == West and _graves.is_empty() and n in ["rows_a", "rows_b", "kindled"]:
			await _lay_graves()
		from.call("finish_" + n, root, self)
	if n != "lodge":      # (one looks in under its roof: there it is dim)
		in_open(root)
	places[n] = root
	place_up.emit(n, root)


func _lay_graves() -> void:
	var made: Array = []
	await Pace.on_worker(func() -> void: made.append_array(West.stones()), "reach: graves")
	var keep := Node3D.new()
	for tm: TownMesh in made:
		var mi := tm.commit(keep, "Grave", false)
		_graves.append(_with_lods(mi.mesh))
		lift(_graves[-1], true)
		await Pace.rest("reach: grave")
	keep.free()
	_turf = West.turf()


## list: [design, transform, its turf's if the stone leans] ... Each stands on its own turf, solid from the knee down to its head.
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
	var mounds: Array = list.filter(func(e: Array) -> bool: return int(e[0]) < _graves.size() - 2).map(func(e: Array) -> Transform3D: return e[-1])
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
	var share := 0.012 + 0.85 * smoothstep(0.26, 0.44, clump)      # groves, and open land between them
	var kinds := ["oak", "elm", "aspen"]
	if x < 0.0:
		if a < 780.0:
			kinds = ["oak", "poplar", "spruce", "elm"]
			share *= 0.7
		elif a < 1100.0:
			kinds = ["spruce", "aspen", "spruce"]
			share *= 0.6
		elif a < 1480.0:
			kinds = ["oak", "spreading"]
			share *= 0.5
		else:
			kinds = ["elm", "aspen", "spreading", "mossy"]
			share *= 1.1
	elif a < 820.0:
		kinds = ["spruce", "spruce", "aspen"]      # mast timber
	elif a < 1100.0:
		kinds = ["aspen", "oak"]
		share *= 0.5
	elif a < 1460.0:
		kinds = ["blossom", "blossom", "spreading", "elm"]
		share *= 0.9
	else:
		kinds = ["poplar", "aspen"]
		share *= 0.6
	if wallward > 0.3:
		kinds = ["spruce", "mossy", "spruce"]
	return [lerpf(share, 0.85, wallward * (1.0 - smoothstep(1500.0, 1900.0, a))), kinds]


static func _scatter(side: float, a0: float, list: Array, trunks: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 7000 + int(a0) * int(side)
	var clumps := FastNoiseLite.new()
	clumps.seed = 77
	clumps.frequency = 0.012
	var kin := FastNoiseLite.new()      # a grove is of one kind, with a stranger here and there
	kin.seed = 78
	kin.frequency = 0.009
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
				var sp: String = what[1][(kind if kind % 9 == 0 else int((kin.get_noise_2dv(p) + 1.0) * 6.0)) % (what[1] as Array).size()]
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
			elif roll < share + 0.035 + 0.55 * share + 0.30 * smoothstep(0.10, 0.27, clumps.get_noise_2dv(p) + 0.12) * smoothstep(0.42, 0.28, clumps.get_noise_2dv(p) + 0.12):      # thick at a grove's edge
				var sp: String = ["shrub", "fern", "shrub", "heather", "flower_shrub"][kind % 5]
				if sp == "fern" and share < 0.3:
					sp = "heather"
				list.append([sp, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size * 0.85), at),
					Color(0.58, 0.40, 0.50) if sp == "heather" else (Color(0.80, 0.72, 0.60) if sp == "flower_shrub" else Color(0.27, 0.40, 0.18).lerp(Color(0.42, 0.48, 0.22), hue))])
		a += STEP
	for t: Array in tufts(side, a0):
		var c: Vector2 = t[0]
		var on_way := false
		for q: Vector2 in ways:
			on_way = on_way or q.distance_squared_to(c) < 16.0
		if on_way:
			continue
		var main_kind: String = ["shrub", "heather", "fern", "flower_shrub", "shrub"][int(t[1] * 4.99)]
		for q in 2 + int(t[2] * 7.0):
			var p: Vector2 = c + Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * (1.0 + 2.2 * t[2])
			var sp := main_kind if q % 4 else ("shrub" if main_kind != "shrub" else "fern")
			var hue := r.randf()
			list.append([sp, Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.45, 0.95)), Vector3(p.x, S.ground(p.x, p.y) - 0.05, p.y)),
				Color(0.58, 0.40, 0.50) if sp == "heather" else (Color(0.80, 0.72, 0.60) if sp == "flower_shrub" else Color(0.27, 0.40, 0.18).lerp(Color(0.46, 0.50, 0.24), hue))])
	if a0 == S.FROM:
		_join_wood(side, list, trunks)


## The town's wood does not stop where the town does: it goes on here, tree for tree as WallwoodBuilder plants it, and
## thins out over JOIN metres until only the land's own trees are left, which take on its darker leaves near it. With dice of its
## own, so that nothing else moves.
const JOIN := 230.0
static func _town_share(x: float) -> float:
	return 1.0 - smoothstep(0.0, JOIN, absf(x) - S.FROM)


static func _town_leaf(kind: String, t: float, p: Vector2) -> Color:
	var c := Color(0.42, 0.62, 0.26).lerp(Color(0.24, 0.36, 0.22), t)
	if kind == "aspen":
		c = Color(0.62, 0.72, 0.3).lerp(Color(0.5, 0.58, 0.3), t)
	elif kind in ["spruce", "fir", "pine"]:
		c = Color(0.2, 0.4, 0.26).lerp(Color(0.12, 0.24, 0.2), t)
	elif kind in ["dead", "mossy"]:
		c = Color(0.16, 0.14, 0.15)
	return WallwoodBuilder._gloom(c, p).darkened(0.15)


static func _join_wood(side: float, list: Array, trunks: Array) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 6800 + int(side)
	var stand: Array = []      # what stands there already, in squares of 8 m
	stand.resize(64 * 16)
	var square := func(p: Vector2) -> int: return clampi(int((absf(p.x) - 256.0) / 8.0), 0, 63) + 64 * clampi(int((p.y + 304.0) / 8.0), 0, 15)
	for e: Array in list:
		var p := Vector2(e[1].origin.x, e[1].origin.z)
		var near_town := _town_share(p.x) * smoothstep(-176.0, -206.0, p.y)
		if near_town > 0.0 and e[0] not in ["shrub", "heather", "fern", "flower_shrub", "blossom"]:
			e[2] = (e[2] as Color).lerp(_town_leaf(e[0], clampf((-196.0 - p.y) / 104.0, 0.0, 1.0), p), near_town)
			if absf(p.x) < S.FROM + JOIN:
				var q: int = square.call(p)
				stand[q] = [p] if stand[q] == null else stand[q] + [p]
	var z := -198.0
	while z > S.WALL_Z + 9.0:
		var a := S.FROM - 7.0
		while a < S.FROM + JOIN:
			var p := Vector2(side * (a + r.randf_range(-2.2, 2.2)), z + r.randf_range(-2.2, 2.2))
			a += 5.0 * r.randf_range(0.85, 1.2)
			var t := clampf((-196.0 - p.y) / 104.0, 0.0, 1.0)
			var edge := clampf(0.32 + 0.68 * t / 0.8 + 0.2 * sin(p.x * 0.083 + p.y * 0.05) * sin(p.x * 0.029 + 2.0), 0.15, 1.0)
			var roll := r.randf()
			var kind := r.randf()
			var size := r.randf_range(0.8, 1.3) * lerpf(0.85, 1.25, sqrt(t))
			var turn := r.randf() * TAU
			var light := r.randf_range(-0.08, 0.1)
			var low := r.randf()
			var share := _town_share(p.x)
			if absf(p.x) < S.FROM - 7.0 or ReachShape.off_road(p.x, p.y) < 4.6 or ReachPlaces.clears(p, 1.0):
				continue
			var at := Vector3(p.x, (S.ground(p.x, p.y) if absf(p.x) >= S.FROM else Rise.north(p.x, p.y)) - 0.06, p.y)
			if low < 0.55 * share:      # what grows under them
				var o := Vector3(1.9, 0.0, 0.0).rotated(Vector3.UP, turn * 3.0)
				var c := Color(0.42, 0.6, 0.26).lerp(Color(0.22, 0.38, 0.24), t).lightened(light)
				list.append(["fern" if kind < 0.75 else "shrub", Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * lerpf(0.7, 1.4, low / 0.55)),
					Vector3(p.x + o.x, S.ground(p.x + o.x, p.y + o.z) - 0.05, p.y + o.z)), WallwoodBuilder._gloom(c, p)])
			if roll > edge * share:
				continue
			var q: int = square.call(p)
			var free := true
			for n: int in [q - 65, q - 64, q - 63, q - 1, q, q + 1, q + 63, q + 64, q + 65]:
				if n >= 0 and n < stand.size() and stand[n] != null:
					for other: Vector2 in stand[n]:
						free = free and other.distance_squared_to(p) > 10.0
			if not free:
				continue
			var sp := "spruce" if kind < 0.24 else ("fir" if kind < 0.47 else ("oak" if kind < 0.66 else ("spreading" if kind < 0.82 else "aspen")))
			if t > 0.72 and kind > 0.55:
				sp = "mossy" if kind < 0.9 else "oak"
			list.append([sp, Transform3D(Basis(Vector3.UP, turn).scaled(Vector3.ONE * size), at), _town_leaf(sp, t, p).lightened(light)])
			trunks.append([at, 0.5])
			stand[q] = [p] if stand[q] == null else stand[q] + [p]
		z -= 5.0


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
		var rank := FastNoiseLite.new()
		rank.seed = 613
		rank.frequency = 0.11
		rank.fractal_octaves = 2
		var xf: Array[Transform3D] = []
		const STEP := 1.25
		var n := int(CELL / STEP)
		for i in n * n:
			var x := c.x * CELL + (i % n + r.randf()) * STEP
			var z := c.y * CELL + (i / n + r.randf()) * STEP
			var yaw := r.randf() * TAU
			var size := r.randf_range(0.85, 1.25)
			var high := 1.0
			if x < -690.0:      # never mown out here: knee high in some places, trodden short in others, no lawn
				high = lerpf(1.0, 0.74 + 0.95 * smoothstep(0.0, 0.34, rank.get_noise_2d(x, z)), smoothstep(-690.0, -780.0, x))      # (the graveyards are kept)
			if absf(x) < SOWN or z > ReachShape.edge(x) + 1.5 * ReachShape.brow(x) or z < S.WALL_Z + 3.0 or absf(x) > S.TIP or bare(Vector2(x, z)):
				continue
			var past := z - ReachShape.edge(x)
			var over := ReachShape.brow_drop(x, past) if past > 0.0 else 0.0      # down the brow with the turf
			if past > 0.0:
				size *= 0.8
			var up := Vector3(_level(x - 0.7, z) - _level(x + 0.7, z), 1.4, _level(x, z - 0.7) - _level(x, z + 0.7)).normalized()
			var side := up.cross(Vector3.FORWARD).normalized()
			xf.append(Transform3D(Basis(side, up, side.cross(up)) * Basis(Vector3.UP, yaw).scaled(Vector3(size, size * high, size)), Vector3(x, _level(x, z) - 0.01 - over, z)))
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
const FLOORS := {"lodge": [2.0, 0.0, 3.4], "ropewalk": [15.0, 1.6, 2.6], "sail_loft": [5.0, 0.0, 4.2], "beacon": [0.0, 0.0, 5.0]}
static func bare(p: Vector2) -> bool:
	if p.x < 0.0 and West.Farms.tilled(p) or p.x > 0.0 and (East.Farms.soil(p) > 0.3 or ReachPlaces.in_home(p) or ReachPlaces.at_cart(p)):
		return true
	if absf(p.x - ReachPlaces.pool().x) < 7.6 and p.distance_to(ReachPlaces.pool()) < 7.6:
		return true
	if p.x > 2080.0:
		var in_ := (p - ReachPlaces.at("beacon") - ReachPlaces.SHELTER).abs()
		if in_.x < 3.9 and in_.y < 2.7:
			return true
	for n: String in FLOORS:
		var d := (p - ReachPlaces.at(n)).abs()
		var f: Array = FLOORS[n]
		if d.x < f[0] + f[2] and Vector2(maxf(d.x - f[0], 0.0), maxf(d.y - f[1], 0.0)).length() < f[2]:
			return true
	return false
