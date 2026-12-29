class_name TourProps
extends Node3D
## The few things in town that Odric's tour and the innkeeper talk about: Wat Tarrant's one boot on
## a market stall, the stone that fell off the Wall, the keys behind Ilsabet. OutpostHosts builds
## them every time the outpost loads; they stay for good.

const Wayside := preload("res://scripts/intro/climb_wayside.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const BRASS := {"base": Color(0.50, 0.36, 0.14), "deep": Color(0.13, 0.08, 0.03), "high": Color(0.86, 0.70, 0.38), "spot": Color(0.27, 0.19, 0.09), "spots": 0.6, "grain": Vector3.ONE * 70.0, "grain_amount": 0.4, "gloss": 0.6, "metal": 0.6}
const PLANK := {"base": Color(0.24, 0.155, 0.09), "deep": Color(0.07, 0.04, 0.022), "high": Color(0.38, 0.27, 0.165), "spot": Color(0.15, 0.09, 0.05), "spots": 0.5, "grain": Vector3(4.0, 60.0, 60.0), "grain_amount": 0.7, "gloss": 0.15}
const HOOKS := Vector2i(7, 3)
const LAST := Vector3(-0.99, -0.52, 0.030)      # the hook by her elbow

var hosts: OutpostHosts
## The boulder by the Wall gate, and where to stand to touch it (INF when there was no room).
var stone_at := Vector3.INF
var boot_at := Vector3.INF
## What Odric shows on the tour, by the names TOUR (intro_lines.gd) has for them. The view goes there (TalkView).
var things := {}
var _yours: Node3D
var _shine: OmniLight3D


func build() -> void:
	var town := hosts.town()
	if town:
		_boot(town)
	await Pace.rest("tour: boot")
	_wall_stone()
	if stone_at.is_finite():
		_point("stone", stone_at + Vector3(0, 1.3, 0), 3.4, 14.0)
	_point("gate", hosts.spot("TourWallGate") + Vector3(0, 11.0, -14.0), 24.0, 60.0)      # the two posts, and the Wall standing over them
	if town:
		_point("ring", Vector3(PracticeBout.RING.x, town._gy(PracticeBout.RING.x, PracticeBout.RING.z), PracticeBout.RING.z) + Vector3(0, 0.6, 0), 6.5, 30.0)
	await Pace.rest("tour: stone")
	await get_tree().physics_frame
	_keys()
	refresh()


## Something to look at: its middle, how tall the picture takes it to be, and from how far it is worth it.
func _point(called: String, at: Vector3, tall: float, seen_from: float) -> void:
	var n := Marker3D.new()
	n.name = "Look_" + called
	n.position = at
	n.set_meta("tall", tall)
	n.set_meta("seen_from", seen_from)
	add_child(n)
	things[called] = n


const CRATE := 0.62

## One boot, on a crate by the counter nearest to where Odric stops.
func _boot(town: TownBuilder) -> void:
	var here := hosts.spot("TourMarket")
	var best := {}
	var near := INF
	for st: Dictionary in town._stalls:
		var d := Vector2(here.x, here.z).distance_to(st.at)
		if d < near:
			near = d
			best = st
	if best.is_empty():
		return
	var plan: Dictionary = TownProps.MarketStall.PLANS[best.wares]
	var frame := Transform3D(Basis(Vector3.UP, deg_to_rad(best.yaw)), Vector3(best.at.x, town._gy(best.at.x, best.at.y), best.at.y))
	var side := signf((frame.affine_inverse() * here).x)
	# on a crate of its own beside the counter, where nobody can miss it, at the end that is clear of the road
	var foot := Vector3.ZERO
	for end: float in [side, -side]:
		foot = frame * Vector3(end * (float(plan.w) * 0.5 + 0.62), 0.0, 1.45)
		var rd := town.nearest_road(Vector2(foot.x, foot.z))
		if float(rd.dist) > float(rd.w) * 0.5 + 0.1:
			side = end
			break
	foot.y = town._gy(foot.x, foot.z)
	var spot := foot + Vector3(0, CRATE + 0.012, 0)
	# a square of red cloth under it, a price on a string that has been changed more than once
	var tm := TownMesh.new()
	TownFurniture.crate(tm, foot, CRATE, best.yaw + side * 9.0)
	tm.push_at(spot, best.yaw + side * 14.0)
	tm.box(Vector3(0, -0.006, 0), Vector3(0.36, 0.012, 0.42), "cloth_red", Vector3(0, 6, 0), false)
	tm.tube([Vector3(0.05, 0.30, 0.03), Vector3(0.12, 0.24, 0.10), Vector3(0.13, 0.16, 0.13)], [0.003, 0.003, 0.003], "rope", 4)
	tm.box(Vector3(0.132, 0.125, 0.134), Vector3(0.075, 0.075, 0.004), "cloth_cream", Vector3(0, 38, 9), false)
	# somebody keeps a light by it
	tm.lathe(Vector3(-0.12, 0.0, 0.15), [Vector2(0.0, 0.0), Vector2(0.05, 0.0), Vector2(0.058, 0.012), Vector2(0.024, 0.014), Vector2(0.021, 0.085), Vector2(0.0, 0.088)], 12, "cloth_cream")
	tm.flame(Vector3(-0.12, 0.088, 0.15), 0.05, 0.075)
	var glim := OmniLight3D.new()
	glim.position = tm.xf * Vector3(-0.16, 0.30, 0.30)
	glim.light_color = Color(1.0, 0.70, 0.40)
	glim.light_energy = 0.3
	glim.omni_range = 2.2
	glim.distance_fade_enabled = true
	glim.distance_fade_begin = 14.0
	glim.distance_fade_length = 6.0
	add_child(glim)
	tm.pop()
	tm.commit(self, "BootCloth", false)
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * CRATE
	cs.shape = box
	body.add_child(cs)
	body.position = foot + Vector3(0, CRATE * 0.5, 0)
	add_child(body)
	var boot := MeshInstance3D.new()
	boot.name = "TheBoot"
	boot.mesh = load("res://models/beyond/wonder_boot_tall.res")
	boot.material_override = Wonder.look("wats_boot", "wonder_ware", Wayside.HIDE.merged({"base": Color(0.31, 0.20, 0.125), "deep": Color(0.085, 0.05, 0.032), "high": Color(0.56, 0.42, 0.29)}, true))
	boot.transform = Transform3D(frame.basis * Basis(Vector3.UP, PI + side * 0.45), spot)
	boot.visibility_range_end = 60.0
	add_child(boot)
	boot_at = spot
	_point("boot", spot + Vector3(0, 0.22, 0), 0.62, 14.0)


## It came down one winter and nobody could shift it, so the road goes round. A pale patch at the
## height of a hand, where people have touched it.
func _wall_stone() -> void:
	var gate := hosts.spot("TourWallGate")
	var space := get_world_3d().direct_space_state
	for off: Vector3 in [Vector3(3.4, 0, 0.4), Vector3(-3.4, 0, 0.4), Vector3(4.6, 0, -1.0), Vector3(-4.6, 0, -1.0), Vector3(5.6, 0, 2.5), Vector3(-5.6, 0, 2.5)]:
		var p := gate + off
		var down := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3(0, 6, 0), p - Vector3(0, 6, 0)))
		if down.is_empty() or absf(down.position.y - gate.y) > 0.7:
			continue
		p.y = down.position.y
		var room := PhysicsShapeQueryParameters3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 1.25
		room.shape = ball
		room.transform = Transform3D(Basis(), p + Vector3(0, 1.7, 0))
		if not space.intersect_shape(room, 1).is_empty():
			continue
		stone_at = p
		break
	if not stone_at.is_finite():
		return
	var dice := RandomNumberGenerator.new()
	dice.seed = 88
	var face := ((gate - stone_at) * Vector3(1, 0, 1)).normalized()      # you walk up to it from there
	var lie := Transform3D(Basis(Vector3.UP, atan2(face.x, face.z) + 0.22) * Basis(Vector3.BACK, 0.16) * Basis(Vector3.RIGHT, -0.10), stone_at)
	var mesh := _fallen_rib(lie.affine_inverse() * (stone_at + face * 0.8 + Vector3(0, 1.28, 0)))
	var mi := MeshInstance3D.new()
	mi.name = "WallStone"
	mi.mesh = mesh
	mi.material_override = _wall_rock()
	mi.transform = lie
	var chips := MultiMesh.new()      # what broke off it when it landed
	chips.transform_format = MultiMesh.TRANSFORM_3D
	chips.mesh = BeyondRocks.pebble(41, BeyondRocks.Cut.SPLIT, null)
	chips.instance_count = 11
	for i in 11:
		var a := TAU * i / 11.0 + dice.randf_range(-0.25, 0.25)
		var far := dice.randf_range(1.15, 1.75)
		var size := dice.randf_range(0.35, 1.05)
		var at := stone_at + Vector3(cos(a) * far, size * 0.04, sin(a) * far)
		chips.set_instance_transform(i, Transform3D(Basis(Vector3(dice.randf(), 1, dice.randf()).normalized(), dice.randf() * TAU).scaled(Vector3(size, size * 0.7, size)), at))
	var litter := MultiMeshInstance3D.new()
	litter.name = "WallStoneChips"
	litter.multimesh = chips
	litter.material_override = _wall_rock(false)
	litter.visibility_range_end = 60.0
	add_child(litter)
	mi.visibility_range_end = 150.0
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "WallStoneBody"
	var cs := CollisionShape3D.new()
	cs.shape = mesh.create_convex_shape(true, true)
	body.add_child(cs)
	add_child(body)
	var pts := (cs.shape as ConvexPolygonShape3D).points
	for i in pts.size():
		pts[i] = mi.transform * pts[i]
	(cs.shape as ConvexPolygonShape3D).points = pts


## A piece of the Wall itself, a pillar's worth of its ribs: on the side that was the face they still
## stand, weathered; the top, the ends and the back are pale and rough where it tore away. Metres,
## +Z = the old face. `palm`: where hands have worn the ribs smooth.
static func _fallen_rib(palm: Vector3) -> ArrayMesh:
	const ROUND := 120
	const UP := 44
	const CAP := 9
	var chunk := FastNoiseLite.new()        # broken rock: flat bits that meet in edges
	chunk.noise_type = FastNoiseLite.TYPE_CELLULAR
	chunk.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	chunk.frequency = 1.15
	chunk.seed = 12
	chunk.fractal_octaves = 2
	var soft := FastNoiseLite.new()
	soft.seed = 5
	soft.frequency = 0.8
	var pts := PackedVector3Array()
	var cols := PackedColorArray()
	for j in UP + CAP + 1:
		for i in ROUND + 1:
			var an := TAU * (i % ROUND) / ROUND
			var d := Vector2(cos(an), sin(an))
			var r := pow(pow(absf(d.x) / 1.22, 3.4) + pow(absf(d.y) / 0.74, 3.4), -1.0 / 3.4)
			var rim := 2.18 + 0.42 * d.x + 0.45 * absf(chunk.get_noise_2d(d.x * 1.4, d.y * 1.4)) + 0.10 * soft.get_noise_2d(an * 4.0, 0.0)
			var v := minf(float(j) / UP, 1.0)
			var into := 1.0 - maxf(float(j - UP) / CAP, 0.0)
			var y := lerpf(-0.5, rim, v)
			var p := Vector3(d.x * r, y, d.y * r) * Vector3(into, 1.0, into)
			p *= Vector3(1.0 - 0.10 * v, 1.0, 1.0 - 0.16 * v)
			if j > UP:
				p.y = lerpf(2.28, rim, into) + 0.34 * (chunk.get_noise_2d(p.x * 1.5 + 4.0, p.z * 1.5) + 0.6) * (1.0 - into * into)
			# how much of the old face is left here: gone past a torn line on one side and along the top
			var tear := p.x + 0.30 * y + 0.35 * chunk.get_noise_2d(p.y * 1.3, 7.0)
			var skin := smoothstep(0.10, 0.42, d.y) * smoothstep(1.22, 1.10, tear) * into
			var bent := p.x * 6.4 + 0.75 * soft.get_noise_2d(p.x * 0.5, y * 0.9) * 2.2 + 0.25 * sin(y * 2.1)
			var rib := 1.0 - absf(sin(bent))            # sharp crests, round valleys, a finer one between
			rib = 0.78 * rib + 0.22 * (1.0 - absf(sin(bent * 2.7 + 1.0)))
			var worn := smoothstep(0.40, 0.08, Vector2(p.x - palm.x, (y - palm.y) * 0.8).length() + 0.05 * soft.get_noise_2d(p.x * 6.0, y * 6.0)) * float(d.y > 0.0)
			p.z += (rib - 0.35) * 0.27 * skin * (1.0 - 0.6 * worn)
			var out := Vector3(d.x, 0.0, d.y)
			p += out * ((chunk.get_noise_3dv(p) + 0.65) * 0.42 + 0.03 * soft.get_noise_3dv(p * 9.0)) * (1.0 - skin) * into - out * 0.05 * (1.0 - skin)
			pts.append(p)
			# climb_rock's paint: r = how sheltered, g = paler or darker than its own colour, b = worn
			var c := Color(0.95 * smoothstep(0.55, 0.05, rib), lerpf(0.30, 0.56, rib), 0.0).lerp(Color(0.10, 0.86 + 0.3 * soft.get_noise_3dv(p * 5.0), 0.0), 1.0 - skin)
			c = c.lerp(Color(0.0, 1.0, 1.0), worn * 0.8)
			cols.append(Color(c.r, c.g, c.b, 1.0))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in pts.size():
		st.set_color(cols[k])
		st.set_smooth_group(0)
		st.add_vertex(pts[k])
	var row := ROUND + 1
	for j in UP + CAP:
		for i in ROUND:
			var a := j * row + i
			for q: int in [a, a + 1, a + row, a + 1, a + row + 1, a + row]:
				st.add_index(q)
	st.generate_normals()
	return st.commit()


## The Wall's grey, with the cracks and grain of rock seen from an arm's length.
static func _wall_rock(painted := true) -> ShaderMaterial:
	var m := ClimbScenery.rock_material(false).duplicate() as ShaderMaterial
	m.set_shader_parameter("stone_a", Color(0.50, 0.425, 0.400))
	m.set_shader_parameter("stone_b", Color(0.40, 0.34, 0.325))
	m.set_shader_parameter("stone_c", Color(0.60, 0.52, 0.485))
	m.set_shader_parameter("stone_d", Color(0.34, 0.285, 0.280))
	m.set_shader_parameter("moss_amount", 0.0)
	m.set_shader_parameter("streaks", 0.4)
	m.set_shader_parameter("bare", 1.0)
	m.set_shader_parameter("use_vertex_color", painted)
	return m


## Rows of hooks behind the bar, a key on every one, and years of dust on most of them. The last hook
## hangs lower, on a board of its own by Ilsabet's elbow, and its key is the only one that is clean.
func _keys() -> void:
	var k := hosts.spot("InnkeeperSpot") + Vector3(0, 1.75, 0)
	var space := get_world_3d().direct_space_state
	var hit := {}
	var near := 1.6
	for i in 16:
		var d := Vector3(cos(TAU * i / 16.0), 0, sin(TAU * i / 16.0))
		var q := PhysicsRayQueryParameters3D.create(k, k + d * 1.6)
		for who: Node in [hosts.innkeeper, hosts.guide, hosts.player]:
			if who is CollisionObject3D:
				q.exclude += [(who as CollisionObject3D).get_rid()]
		var h := space.intersect_ray(q)
		if not h.is_empty() and absf((h.normal as Vector3).y) < 0.2 and k.distance_to(h.position) < near:
			near = k.distance_to(h.position)
			hit = h
	if hit.is_empty():
		return
	var out: Vector3 = Vector3(hit.normal.x, 0, hit.normal.z).normalized()
	var root := Node3D.new()
	root.name = "KeyWall"
	root.transform = Transform3D(Basis(Vector3.UP, atan2(out.x, out.z)), k - out * (out.dot(k - (hit.position as Vector3))) + Vector3(0, 0.78, 0) + out * 0.03)
	root.position += root.basis.x * 1.0      # between the windows, over the bottles
	add_child(root)
	_point("keys", root.position, 1.5, 9.0)
	var dice := RandomNumberGenerator.new()
	dice.seed = 1204
	var tm := TownMesh.new()
	# a panel of three planks on a back board, in a frame, with a batten along the top to keep the smoke off
	tm.box(Vector3(0, 0, 0.004), Vector3(1.62, 0.92, 0.008), "wood_dark", Vector3.ZERO, false)
	for r in HOOKS.y:
		tm.box(Vector3(0, 0.297 - r * 0.297, 0.018), Vector3(1.60, 0.290, 0.030), "timber", Vector3(0, 0, dice.randf_range(-0.12, 0.12)), false)
		tm.box(Vector3(0, 0.420 - r * 0.297, 0.038), Vector3(1.58, 0.030, 0.026), "wood_dark", Vector3(0, 0, dice.randf_range(-0.12, 0.12)), false)
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(sx * 0.82, 0.0, 0.026), Vector3(0.075, 0.96, 0.052), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, 0.485, 0.045), Vector3(1.80, 0.055, 0.09), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, -0.465, 0.030), Vector3(1.72, 0.050, 0.060), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(LAST.x, LAST.y - 0.12, 0.012), Vector3(0.120, 0.42, 0.024), "timber", Vector3(0, 0, 1.2), false)
	tm.commit(root, "Board", false)
	var iron := TownMesh.new()
	var clean := SurfaceTool.new()
	var dusty := SurfaceTool.new()
	var dust := SurfaceTool.new()
	var one := SurfaceTool.new()
	for st: SurfaceTool in [clean, dusty, dust, one]:
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in HOOKS.y:
		var before := Vector3.INF      # a dusty neighbour, for the spider
		for c in HOOKS.x:
			var at := Vector3(-0.66 + c * 0.22, 0.420 - r * 0.297, 0.054)
			var s := dice.randf_range(1.50, 1.78)
			_hook(iron, at)
			var used := dice.randf() < 0.24
			_key(clean if used else dusty, Transform3D(Basis(Vector3.BACK, dice.randf_range(-0.07, 0.07)), at), s, dice)
			if used:
				before = Vector3.INF
				continue
			# dust lies on the bow and on the ledge over it
			for q in 5:
				var a := -0.9 + 0.45 * q
				var b := a + 0.45
				_rod(dust, Transform3D(Basis(), at + Vector3(0, 0.004, 0)), Vector3(sin(a) * 0.020 * s, (-0.020 + cos(a) * 0.022) * s, 0.016), Vector3(sin(b) * 0.020 * s, (-0.020 + cos(b) * 0.022) * s, 0.016), 0.0052 * s)
			_rod(dust, Transform3D(Basis().scaled(Vector3(1, 0.35, 1)), at + Vector3(0, 0.016, -0.014)), Vector3(-0.10 - dice.randf() * 0.03, 0, 0), Vector3(0.09 + dice.randf() * 0.03, 0, 0), 0.013)
			if before.is_finite() and dice.randf() < 0.7:
				for line in 3:
					var from := before + Vector3(0.018, -0.03 - line * 0.045, 0.016)
					var to := at + Vector3(-0.018, -0.02 - line * 0.050, 0.016)
					for q in 6:
						var u := q / 6.0
						var v := (q + 1) / 6.0
						_rod(dust, Transform3D(), from.lerp(to, u) + Vector3(0, -0.10 * u * (1.0 - u), 0), from.lerp(to, v) + Vector3(0, -0.10 * v * (1.0 - v), 0), 0.0009)
			before = at
	_yours = Node3D.new()
	_yours.name = "YourKey"
	_yours.position = LAST
	root.add_child(_yours)
	_hook(iron, LAST)
	iron.commit(root, "Hooks", false)
	_key(one, Transform3D(Basis(Vector3.BACK, 0.05), Vector3.ZERO), 1.85, dice)
	_put_mesh(_yours, one, "Key", Wonder.look("inn_brass_bright", "wonder_ware", BRASS.merged({"base": Color(0.86, 0.60, 0.22), "deep": Color(0.42, 0.26, 0.09), "high": Color(1.0, 0.86, 0.50), "spots": 0.0, "gloss": 0.75, "metal": 0.35, "baked": 0.0}, true)))
	_put_mesh(root, clean, "Keys", Wonder.look("inn_brass", "wonder_ware", BRASS.merged({"baked": 0.0})))
	_put_mesh(root, dusty, "DustyKeys", Wonder.look("inn_brass_dusty", "wonder_ware", BRASS.merged({"base": Color(0.37, 0.32, 0.25), "high": Color(0.58, 0.55, 0.48), "spot": Color(0.52, 0.48, 0.42), "spots": 1.0, "gloss": 0.03, "metal": 0.0, "baked": 0.0}, true)))
	_put_mesh(root, dust, "Dust", Wonder.look("inn_dust", "wonder_ware", {"base": Color(0.66, 0.62, 0.55), "deep": Color(0.46, 0.42, 0.36), "high": Color(0.8, 0.77, 0.7), "grain": Vector3.ONE * 90.0, "grain_amount": 0.5, "gloss": 0.0, "baked": 0.0}))


func _put_mesh(parent: Node3D, st: SurfaceTool, title: String, mat: Material) -> void:
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = title
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 22.0
	parent.add_child(mi)


static func _hook(tm: TownMesh, at: Vector3) -> void:
	tm.tube([at + Vector3(0, 0.0, -0.012), at + Vector3(0, -0.004, 0.018), at + Vector3(0, 0.008, 0.030), at + Vector3(0, 0.022, 0.030)], [0.0045, 0.004, 0.0035, 0.002], "iron", 5)


## An old warded key hung by its bow: ring, collar, shank, and teeth that differ from key to key.
static func _key(st: SurfaceTool, xf: Transform3D, s: float, dice: RandomNumberGenerator) -> void:
	var z := 0.016
	var n := 14
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		_rod(st, xf, Vector3(sin(a0) * 0.020, -0.020 + cos(a0) * 0.022, z) * Vector3(s, s, 1), Vector3(sin(a1) * 0.020, -0.020 + cos(a1) * 0.022, z) * Vector3(s, s, 1), 0.0042 * s)
	_rod(st, xf, Vector3(0, -0.041, z) * Vector3(s, s, 1), Vector3(0, -0.052, z) * Vector3(s, s, 1), 0.0075 * s)
	_rod(st, xf, Vector3(0, -0.050, z) * Vector3(s, s, 1), Vector3(0, -0.128, z) * Vector3(s, s, 1), 0.0040 * s)
	for t in dice.randi_range(2, 3):
		var y := -0.122 + t * 0.013
		_rod(st, xf, Vector3(0, y, z) * Vector3(s, s, 1), Vector3(dice.randf_range(0.014, 0.027), y, z) * Vector3(s, s, 1), 0.0045 * s)


static func _rod(st: SurfaceTool, xf: Transform3D, a: Vector3, b: Vector3, r: float) -> void:
	var d := (b - a).normalized()
	var u := d.cross(Vector3.BACK if absf(d.z) < 0.9 else Vector3.RIGHT).normalized()
	var v := d.cross(u)
	for i in 6:
		var o0 := (u * cos(TAU * i / 6.0) + v * sin(TAU * i / 6.0)) * r
		var o1 := (u * cos(TAU * (i + 1) / 6.0) + v * sin(TAU * (i + 1) / 6.0)) * r
		for p: Vector3 in [a + o0, b + o0, a + o1, a + o1, b + o0, b + o1]:
			st.add_vertex(xf * p)
		for p: Vector3 in [b, b + o1, b + o0]:
			st.add_vertex(xf * p)


## Your key is on its hook unless the night is paid for and you have it on you.
func refresh() -> void:
	if is_instance_valid(_yours):
		_yours.visible = Journey.nights_paid() <= 0


## The Shrine's crystal swings towards you like a compass needle, `f` of the way, and the light in it
## gathers on your side. It turns as it hangs, so the lean is worked out afresh each time.
func lean(heart: Node3D, to: Vector3, f: float) -> void:
	if not is_instance_valid(heart) or not heart.has_node("Gem"):
		return
	var gem := heart.get_node("Gem") as Node3D
	to = (to * Vector3(1, 0, 1)).normalized()
	var inv := heart.global_basis.inverse()
	gem.transform = Transform3D(Basis((inv * Vector3.UP.cross(to)).normalized(), 0.72 * f), inv * (to * 1.5 + Vector3.DOWN * 0.45) * f)
	if _shine == null:
		_shine = OmniLight3D.new()
		_shine.light_color = Color(0.72, 0.90, 1.0)
		_shine.omni_range = 11.0
		_shine.shadow_enabled = false
		add_child(_shine)
		var glow := Sprite3D.new()
		glow.texture = TitleCard.soft_round(Color(0.80, 0.94, 1.0), 0.9)
		glow.pixel_size = 0.0075
		glow.scale.y = 2.0
		glow.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_shine.add_child(glow)
		var spark := Sprite3D.new()      # a gleam in the stone itself, always on the side you are
		spark.texture = TitleCard.soft_round(Color(1.0, 1.0, 1.0), 1.0)
		spark.pixel_size = 0.0011
		spark.scale.y = 5.0
		spark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spark.no_depth_test = false
		_shine.add_child(spark)
	_shine.visible = f > 0.01
	_shine.global_position = heart.global_position + to * (1.0 + 2.6 * f) + Vector3.UP * 0.9 * f
	_shine.light_energy = 5.0 * f
	(_shine.get_child(0) as Sprite3D).modulate.a = 0.55 * f
	var spark := _shine.get_child(1) as Sprite3D
	spark.modulate.a = f * (0.75 + 0.25 * sin(Time.get_ticks_msec() * 0.004))
	spark.global_position = gem.global_position + to * 0.95 + Vector3.UP * 0.5


## You step up to the stone and put your palm on it. It takes a moment.
func lay_a_hand(player: Adventurer) -> void:
	var to := stone_at - player.global_position
	to.y = 0.0
	var ctl := player.get_node_or_null("PlayerController")
	if ctl and "_yaw" in ctl:
		ctl._yaw = atan2(-to.x, -to.z)
	await get_tree().create_timer(0.8, false).timeout
