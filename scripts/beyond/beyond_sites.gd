class_name BeyondSites
extends RefCounted
## Hand-shaped places worth the walk, one or more per region of the land
## beyond. Built with TownMesh like the castles (textured, few draw calls).
##
##   elder_tree      The Elder Tree (Deepwood): a colossal tree, buttress roots
##                   you can walk between, glowing mushrooms, a spirit shrine.
##   drowned_temple  The Drowned Temple (Mirefen): a stepped temple sinking into
##                   the marsh, fallen columns, a glowing bog pool. Bog Mother lair.
##   geode           The Geode Crown (Shimmerglass): a ring of giant crystals
##                   round a sunken glass floor.
##   forge           The Ember Forge (Ashen Reach): a giant's anvil by a lava
##                   pool, obsidian spires, a ruined forge hall and chimney.
##   colossus        The Sunken Colossus (Badlands): a stone giant's head and
##                   hand rising from the sand, a broken sword. Sandmaw lair.
##   frozen_falls    The Frozen Falls (Frostpeaks): an ice cliff with a frozen
##                   waterfall, ice spires and a rune shrine.
##   giants_stair    The Giant's Stair (Highlands): hexagonal basalt columns
##                   stepping up to a lone ruined watchtower.
##   hamlet          Millbrook (Verdant Vale): an abandoned hamlet, cottages,
##                   fences, a windmill whose sails still turn.
##
## Each site root gets a "boss_spot" meta (Vector3, world) like the castles.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Monuments := preload("res://scripts/beyond/beyond_monuments.gd")   # the sculpted pieces
const Hewn := preload("res://scripts/beyond/hewn.gd")                  # sculpted masonry
const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
var tm := TownMesh.new()
var rng := RandomNumberGenerator.new()
var root: Node3D
var gen: BeyondWorldGen
var _mon: Monuments
var _lights: Array = []
var _boss_spot := Vector3.ZERO


static func build(node: Node3D, world: BeyondWorldGen, kind: String, seed_value: int) -> void:
	var s := BeyondSites.new()
	s.root = node
	s.gen = world
	s.rng.seed = seed_value
	s._mon = Monuments.new(node, world)
	s._boss_spot = Vector3(0, 0.3, -24.0)
	match kind:
		"elder_tree": await s._elder_tree()
		"drowned_temple": await s._drowned_temple()
		"geode": await s._geode()
		"forge": await s._forge()
		"colossus": await s._colossus()
		"frozen_falls": await s._frozen_falls()
		"giants_stair": await s._giants_stair()
		"hamlet": await s._hamlet()
	await Pace.rest("site: " + kind + " whole")
	await BeyondMats.commit_paced(s.tm, node, "Site")
	s._mon._finish()
	await Pace.rest("site: " + kind + " shapes")
	for l in s._lights:
		var light := OmniLight3D.new()
		light.position = l[0]
		light.light_color = l[1]
		light.light_energy = 1.8
		light.omni_range = l[2]
		light.distance_fade_enabled = true
		light.distance_fade_begin = 120.0
		light.distance_fade_length = 40.0
		node.add_child(light)
	node.set_meta("boss_spot", node.global_transform * s._boss_spot)
	node.set_meta("site_kind", kind)


func _ground(x: float, z: float) -> float:
	var w := root.global_transform * Vector3(x, 0, z)
	return gen.height_at(w.x, w.z) - root.global_position.y


func _crystal(at: Vector3, dir: Vector3, radius: float, length: float, mat: String) -> void:
	CrystalCluster.into_town_mesh(tm, at, dir, radius, length, CrystalCluster.palette_for(mat), int(at.x * 131.0 + at.z * 17.0 + length * 7.0))
	if radius > 0.8:
		var c := CylinderShape3D.new()
		c.radius = radius * 0.9
		c.height = length * 0.8
		tm.add_shape(c, Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())), at) * Transform3D(Basis(), Vector3(0, length * 0.35, 0)))


func _obsidian(at: Vector3, dir: Vector3, radius: float, length: float) -> void:
	CrystalCluster.into_town_mesh(tm, at, dir, radius, length, "obsidian", int(at.x * 131.0 + at.z * 17.0 + length * 7.0), "obsidian")
	if radius > 0.8:
		var c := CylinderShape3D.new()
		c.radius = radius * 0.85
		c.height = length * 0.8
		tm.add_shape(c, Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())), at) * Transform3D(Basis(), Vector3(0, length * 0.35, 0)))


func _rock(p: Vector3, s: Vector3, mat: String, collide := false) -> void:
	tm.blob(p, s, mat, 7, 4)
	if collide:
		var sh := SphereShape3D.new()
		sh.radius = minf(s.x, minf(s.y, s.z))
		tm.add_shape(sh, Transform3D(Basis(), p))


# --- The Elder Tree --------------------------------------------------------

func _elder_tree() -> void:
	var h := 52.0
	var r := 6.5
	var lean := Vector3(2.0, 0, -1.5)
	var pts := []
	var radii := []
	for k in 8:
		await Pace.rest("site: elder_tree")
		var t := k / 7.0
		pts.append(Vector3(0, -2.0 + h * t, 0) + lean * t * t + Vector3(sin(t * 5.0), 0, cos(t * 4.0)) * 0.8)
		radii.append(r * (1.0 - t * 0.62) * (1.35 if k == 0 else 1.0))
	tm.tube(pts, radii, "bark", 14)
	var cs := CylinderShape3D.new()
	cs.radius = r * 0.9
	cs.height = h * 0.6
	tm.add_shape(cs, Transform3D(Basis(), Vector3(0, h * 0.3 - 2.0, 0)))
	# Buttress roots that arch out and dive into the ground.
	for k in 9:
		await Pace.rest("site: elder_tree")
		var a := TAU * k / 9.0 + rng.randf_range(-0.15, 0.15)
		var d := Vector3(cos(a), 0, sin(a))
		var far := rng.randf_range(14.0, 22.0)
		var end := d * far
		end.y = _ground(end.x, end.z) - 1.0
		var mid := d * far * 0.5 + Vector3(0, rng.randf_range(2.5, 4.5), 0)
		tm.tube([d * r * 0.6 + Vector3(0, 6.0, 0), d * r * 1.1 + Vector3(0, 3.5, 0), mid, end], [2.2, 1.8, 1.1, 0.5], "bark", 8)
	# Branches and the canopy: big cloud-like masses.
	var crown := pts[7] as Vector3
	for k in 7:
		await Pace.rest("site: elder_tree")
		var a := TAU * k / 7.0 + rng.randf() * 0.4
		var d := Vector3(cos(a), 0, sin(a))
		var start := crown + Vector3(0, -rng.randf_range(4.0, 14.0), 0)
		var tip := start + d * rng.randf_range(16.0, 26.0) + Vector3(0, rng.randf_range(4.0, 10.0), 0)
		tm.tube([start, start.lerp(tip, 0.5) + Vector3(0, 3.0, 0), tip], [1.6, 1.0, 0.5], "bark", 7)
		tm.blob(tip + Vector3(0, 2.0, 0), Vector3(rng.randf_range(8.0, 11.0), rng.randf_range(5.0, 7.0), rng.randf_range(8.0, 11.0)), "leaf_dark", 12, 6)
		tm.blob(tip + d * 4.0 + Vector3(0, 4.0, 0), Vector3.ONE * rng.randf_range(5.0, 7.0), "leaf", 10, 5)
	tm.blob(crown + Vector3(0, 6.0, 0), Vector3(15.0, 9.0, 15.0), "leaf_dark", 14, 7)
	tm.blob(crown + Vector3(3.0, 12.0, -2.0), Vector3(9.0, 6.0, 9.0), "leaf", 12, 6)
	# Glowing mushrooms in rings round the roots.
	for k in 26:
		await Pace.rest("site: elder_tree")
		var a := rng.randf() * TAU
		var d := rng.randf_range(8.0, 24.0)
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		p.y = _ground(p.x, p.z)
		var s := rng.randf_range(0.4, 1.6)
		TownProps.mushroom(tm, p, s * 1.3, rng, true)
	# A small shrine in the hollow between two roots.
	var sp := Vector3(0, 0, r + 3.5)
	sp.y = _ground(sp.x, sp.z)
	tm.box(sp + Vector3(0, 0.4, 0), Vector3(2.6, 0.8, 1.8), "stone_moss")
	tm.box(sp + Vector3(0, 1.6, 0.5), Vector3(1.6, 1.6, 0.5), "stone_moss")
	tm.blob(sp + Vector3(0, 1.3, -0.2), Vector3(0.35, 0.35, 0.35), "spirit", 8, 4)
	_lights.append([sp + Vector3(0, 2.0, -0.8), Color(0.55, 1.0, 0.75), 14.0])
	_lights.append([Vector3(0, 3.0, -14.0), Color(0.45, 0.95, 0.8), 18.0])


# --- The Drowned Temple ----------------------------------------------------

func _drowned_temple() -> void:
	var stone := "stone_mire"
	var g := _ground(0, 0)
	var base := g - 1.2
	# A black-green mere round the temple: the marsh has taken the lower tiers.
	tm.cyl(Vector3(0, g + 0.3, 0), 38.0, 0.05, "water", 32)
	tm.cyl(Vector3(0, g - 1.5, 0), 38.5, 1.9, "stone_mire", 32, -1.0, false, false)
	# Three stepped tiers, a little tilted as they sink.
	for k in 3:
		await Pace.rest("site: drowned_temple")
		var w := 42.0 - k * 11.0
		var y := base + k * 3.0
		tm.box(Vector3(0, y, 0), Vector3(w, 4.0, w), stone, Vector3(rng.randf_range(-1.5, 1.5), 0, rng.randf_range(-2.0, 2.0)))
	var top := base + 2 * 3.0 + 2.0
	# Broad steps up the front.
	for k in 11:
		await Pace.rest("site: drowned_temple")
		tm.box(Vector3(0, base - 0.6 + k * 0.75, -21.5 + k * 1.15), Vector3(8.0, 0.75, 1.25), stone)
	# Colonnade round the top tier; some columns fallen into the water.
	for k in 12:
		await Pace.rest("site: drowned_temple")
		var a := TAU * k / 12.0
		var p := Vector3(cos(a), 0, sin(a)) * 12.5 + Vector3(0, top, 0)
		if rng.randf() < 0.3:
			var d := Vector3(cos(a + 0.6), 0, sin(a + 0.6))
			tm.push(Transform3D(Basis(Quaternion(Vector3.UP, (d + Vector3(0, 0.12, 0)).normalized())), Vector3(cos(a), 0, sin(a)) * 21.0 + Vector3(0, g - 0.4, 0)))
			tm.cyl(Vector3.ZERO, 1.1, 10.0, stone, 10, 0.95, true)
			tm.pop()
			continue
		tm.cyl(p, 1.2, 10.5, stone, 12, 1.0, true)
		tm.box(p + Vector3(0, 10.8, 0), Vector3(2.8, 0.7, 2.8), stone, Vector3.ZERO, false)
	# Broken entablature ring on the columns, and a central sanctum.
	for k in 12:
		await Pace.rest("site: drowned_temple")
		if rng.randf() < 0.35:
			continue
		var a := TAU * (k + 0.5) / 12.0
		tm.box(Vector3(cos(a) * 12.5, top + 11.6, sin(a) * 12.5), Vector3(1.6, 1.0, 6.8), "stone_dark", Vector3(0, -rad_to_deg(a), 0), false)
	tm.cyl(Vector3(0, top, 0), 6.0, 0.4, "marble", 24)
	tm.cyl(Vector3(0, top + 0.05, 0), 4.8, 0.45, "bog_glow", 24)
	_lights.append([Vector3(0, top + 3.0, 0), Color(0.6, 1.0, 0.4), 26.0])
	# Idol heads half submerged at the front corners.
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("site: drowned_temple")
		var p := Vector3(sx * 17.0, g + 0.5, -18.0)
		tm.blob(p, Vector3(2.8, 3.6, 2.8), stone, 10, 6)
		tm.box(p + Vector3(0, 2.0, -2.2), Vector3(3.2, 0.5, 0.6), stone, Vector3.ZERO, false)
		for ex: float in [-1.0, 1.0]:
			tm.blob(p + Vector3(ex * 0.9, 1.0, -2.45), Vector3(0.45, 0.35, 0.2), "bog_glow", 6, 3)
	# Reeds and lily pads.
	for k in 70:
		await Pace.rest("site: drowned_temple")
		var a := rng.randf() * TAU
		var d := rng.randf_range(23.0, 37.0)
		var p := Vector3(cos(a) * d, g + 0.3, sin(a) * d)
		if k % 3 == 0:
			tm.cyl(p + Vector3(0, 0.06, 0), rng.randf_range(0.4, 0.9), 0.04, "leaf", 8)
		else:
			tm.box(p + Vector3(0, 1.0, 0), Vector3(0.08, 2.0 + rng.randf(), 0.08), "leaf_dark", Vector3(rng.randf_range(-10, 10), 0, rng.randf_range(-10, 10)), false)
	_boss_spot = Vector3(0, top + 0.3, 0)


# --- The Geode Crown -------------------------------------------------------

func _geode() -> void:
	# A rocky rim with crystals bursting inward and up.
	var n := 22
	for k in n:
		await Pace.rest("site: geode")
		var a := TAU * k / n
		var p := Vector3(cos(a), 0, sin(a)) * 26.0
		p.y = _ground(p.x, p.z)
		_rock(p, Vector3(rng.randf_range(4.0, 6.5), rng.randf_range(3.0, 6.0), rng.randf_range(4.0, 6.0)), "rock_lilac", true)
		var inward := (-p.normalized() * 0.5 + Vector3(0, 1.0, 0)).normalized()
		inward.x += rng.randf_range(-0.2, 0.2)
		_crystal(p + Vector3(0, 1.0, 0), inward, rng.randf_range(1.2, 2.8), rng.randf_range(10.0, 28.0), "prism" if k % 3 else "prism_teal")
	# Glassy floor in the bowl and a crown of crystal spires at the middle.
	tm.cyl(Vector3(0, _ground(0, 0) + 0.05, 0), 18.0, 0.2, "floor_lilac", 24)
	for k in 7:
		await Pace.rest("site: geode")
		var a := TAU * k / 7.0
		var dir := Vector3(cos(a) * 0.35, 1.0, sin(a) * 0.35)
		_crystal(Vector3(cos(a) * 2.0, _ground(0, 0), sin(a) * 2.0), dir, 1.6, rng.randf_range(16.0, 30.0), "prism")
	_crystal(Vector3(0, _ground(0, 0), 0), Vector3.UP, 2.4, 40.0, "prism_teal")
	_lights.append([Vector3(0, 6.0, 0), Color(0.7, 0.55, 1.0), 30.0])
	_lights.append([Vector3(0, 20.0, 0), Color(0.4, 0.95, 0.9), 30.0])


# --- The Ember Forge -------------------------------------------------------

func _forge() -> void:
	var g := _ground(0, 0)
	# Lava pool with an obsidian lip.
	var pool := Vector3(-10.0, g - 0.3, 6.0)
	# Slabs of cooled crust shoved up round the edge.
	for k in 15:
		await Pace.rest("site: forge")
		var a := TAU * k / 15.0 + rng.randf_range(-0.12, 0.12)
		var b := Basis(Vector3.UP, -a) * Basis.from_euler(Vector3(PI * 0.5 + rng.randf_range(-0.25, 0.1), 0, rng.randf_range(-0.4, 0.4)))
		var l := rng.randf_range(3.6, 5.4)
		await Pace.rest("site: forge")
		_mon._piece(["stone1", "stone3", "stone4"][k % 3], Transform3D(b.scaled_local(Vector3(l * 2.0, l, l * 1.9)), pool + Vector3(cos(a) * 8.7, rng.randf_range(-0.2, 0.25), sin(a) * 8.7 - 1.0)), Monuments.cliff_material())
	tm.cyl(pool, 8.0, 0.35, "lava", 20)
	_lights.append([pool + Vector3(0, 3.0, 0), Color(1.0, 0.45, 0.15), 26.0])
	# The giant's anvil, on the rock it was bolted to.
	var iron := Monuments.iron_material(Color(0.22, 0.20, 0.20), 0.35)
	var ap := Vector3(10.0, g, -4.0)
	await Pace.rest("site: forge")
	_mon._piece("mound", Transform3D(Basis(Vector3.UP, 0.7).scaled_local(Vector3(7.0, 2.4, 5.0)), ap + Vector3(0, 0.2, 0)), Monuments.rock_material())
	await Pace.rest("site: forge")
	_mon._piece("giant_anvil", Transform3D(Basis.from_euler(Vector3(0.02, -0.12, -0.03)).scaled(Vector3.ONE * 5.0), ap + Vector3(-0.5, 1.4, 0)), iron)
	# A hammer bigger than a house, its handle let fall against the anvil.
	var lean := Basis(Vector3.BACK, -0.66)
	var hammer := Transform3D(lean, ap + Vector3(-12.0, 1.3, 0.2))
	await Pace.rest("site: forge")
	_mon._piece("giant_hammer", hammer * Transform3D(Basis(Vector3.UP, PI * 0.5).scaled(Vector3.ONE * 3.2), Vector3.ZERO), iron)
	tm.push(hammer)
	tm.tube([Vector3(0, -1.9, 0), Vector3(0.05, 3.0, 0), Vector3(-0.1, 8.0, 0.08), Vector3(0.04, 13.5, 0)], [0.66, 0.60, 0.52, 0.62], "great_bark", 12)
	tm.pop()
	var grip := CylinderShape3D.new()
	grip.radius = 0.6
	grip.height = 13.0
	tm.add_shape(grip, hammer * Transform3D(Basis(), Vector3(0, 7.0, 0)))
	# Ruined forge hall with a chimney.
	var hp := Vector3(0, g, 18.0)
	var black := Hewn.stone("forge", {"style": 3, "base_color": Color(0.25, 0.23, 0.24), "groove_color": Color(0.08, 0.07, 0.07), "pigment_amount": 0.0,
			"moss_amount": 0.0, "lichen_amount": 0.1, "cover_amount": 0.3, "cover_color": Color(0.55, 0.53, 0.52), "crack_amount": 0.55, "wear": 0.5})
	var courses: Array = []
	var low := hp      # footings under the lowest ground along the walls
	for q: Vector2 in [Vector2(-8, -6), Vector2(-8, 0), Vector2(-8, 6), Vector2(0, 6), Vector2(8, 6), Vector2(8, 0), Vector2(8, -6), Vector2(-4, 2)]:
		low.y = minf(low.y, _ground(hp.x + q.x, hp.z + q.y))
	low.y -= 0.6
	var more := hp.y - 0.8 - low.y
	Hewn.wall(courses, low + Vector3(-8.0, 0, -6.0), low + Vector3(-8.0, 0, 6.0), 5.0 + more, 8.2 + more, rng)
	Hewn.wall(courses, low + Vector3(8.0, 0, -6.0), low + Vector3(8.0, 0, 6.0), 2.4 + more, 6.4 + more, rng)
	Hewn.wall(courses, low + Vector3(-8.2, 0, 6.0), low + Vector3(8.2, 0, 6.0), 8.2 + more, 5.6 + more, rng)
	for k in 7:      # stones that fell out of the broken top
		var at := hp + Vector3([-1.0, 1.0][k % 2] * rng.randf_range(4.5, 11.0), 0, rng.randf_range(-9.0, 2.0))
		at.y = _ground(at.x, at.z) + 0.3
		courses.append([Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))), at), k % 3])
	await Hewn.lay(root, courses, Hewn.WALL, black)
	for s: Array in [[Vector3(-8.0, 1.0, 0), Vector3(1.4, 11.4, 12.0)], [Vector3(8.0, -0.2, 0), Vector3(1.4, 9.0, 12.0)], [Vector3(0, 1.0, 6.0), Vector3(17.0, 11.4, 1.4)]]:
		var bs := BoxShape3D.new()
		bs.size = s[1]
		tm.add_shape(bs, Transform3D(Basis(), hp + s[0]))
	var stack: Array = []
	Hewn.chimney(stack, low + Vector3(-4.0, 0, 4.5), 2.3, 1.6, 24.5 + more, rng)
	await Hewn.lay(root, stack, Hewn.ROUND, black)
	var flue := CylinderShape3D.new()
	flue.radius = 2.1
	flue.height = 28.0
	tm.add_shape(flue, Transform3D(Basis(), hp + Vector3(-4.0, 10.0, 4.5)))
	var hearth := hp + Vector3(-4.0, 0, 0.9)
	hearth.y = _ground(hearth.x, hearth.z)
	var ring: Array = []
	for k in 10:
		var turn := TAU * k / 10.0
		ring.append([Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.12, 0.12), PI * 0.5 - turn, rng.randf_range(-0.1, 0.1))).scaled_local(Vector3(0.62, 0.62, 0.42)),
				hearth + Vector3(cos(turn) * 1.35, 0.2, sin(turn) * 1.35)), 2])
	await Hewn.lay(root, ring, Hewn.WALL, black)
	tm.blob(hearth + Vector3(0, 0.1, 0), Vector3(1.15, 0.32, 1.15), "lava", 14, 5)
	tm.flame(hearth + Vector3(0, 0.12, 0), 2.2, 3.2)
	_lights.append([hp + Vector3(-4.0, 2.5, 1.0), Color(1.0, 0.55, 0.2), 12.0])
	# Obsidian, broken out of the ground in sheaves.
	for k in 9:
		await Pace.rest("site: forge")
		var a := rng.randf() * TAU
		var d := rng.randf_range(24.0, 40.0)
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		p.y = _ground(p.x, p.z) - 1.0
		var tall := rng.randf_range(10.0, 26.0)
		var tilt := Vector3(rng.randf_range(-0.12, 0.12), 1.0, rng.randf_range(-0.12, 0.12))
		_obsidian(p, tilt, tall * 0.11, tall)
		for j in 4:
			var b := rng.randf() * TAU
			var out := Vector3(cos(b), 0, sin(b))
			var l := tall * rng.randf_range(0.22, 0.55)
			_obsidian(p + out * tall * 0.11, Vector3(0, 1, 0) + out * rng.randf_range(0.25, 0.7), l * 0.13, l)
	_boss_spot = Vector3(0, g + 0.3, -18.0)


# --- The Sunken Colossus ---------------------------------------------------

func _colossus() -> void:
	var g := _ground(0, 0)
	# A stone king, buried to the beard: crown, broken hair, half shut eyes.
	var hp := Vector3(0, g + 4.0, 0)
	await Pace.rest("site: colossus")
	_mon._piece("giant_head", Transform3D(Basis.from_euler(Vector3(0.12, 0.3, 0.2)).scaled(Vector3.ONE * 11.0), hp + Vector3(0, 3.6, 0)), Monuments.stone_material(true))
	# A great hand reaching out of the sand, one finger lost.
	await Pace.rest("site: colossus")
	_mon._piece("giant_hand", Transform3D(Basis.from_euler(Vector3(-0.16, -0.5, 0.12)).scaled(Vector3.ONE * 6.2), Vector3(22.0, _ground(22.0, -6.0) + 4.4, -6.0)), Monuments.stone_material())
	# His sword, driven into a dune to half its length.
	await Pace.rest("site: colossus")
	_mon._piece("giant_sword", Transform3D(Basis.from_euler(Vector3(0.12, 0.4, -0.18)).scaled_local(Vector3(7.5, 7.5, 9.0)), Vector3(-20.0, _ground(-20.0, 8.0) - 3.5, 8.0)), Monuments.iron_material(Color(0.74, 0.54, 0.35)))
	# Dunes heaped against everything.
	var dunes := [[Vector3(-1, 0, -7.5), Vector3(13.0, 2.4, 8.0)], [Vector3(7.5, 0, 3.0), Vector3(9.0, 2.8, 12.0)], [Vector3(-8.0, 0, 4.0), Vector3(8.0, 2.2, 11.0)],
		[Vector3(22.0, 0, -5.0), Vector3(8.0, 1.8, 6.5)], [Vector3(-20.0, 0, 8.0), Vector3(7.5, 2.0, 6.0)]]
	for k in 6:
		await Pace.rest("site: colossus")
		var a := rng.randf() * TAU
		var d := rng.randf_range(14.0, 32.0)
		dunes.append([Vector3(cos(a) * d, 0, sin(a) * d), Vector3(rng.randf_range(6.0, 11.0), rng.randf_range(0.8, 1.9), rng.randf_range(5.0, 9.0))])
	await Pace.rest("site: colossus")
	_mon.heaps(dunes)
	_lights.append([hp + Vector3(0, 18.0, -10.0), Color(0.75, 0.5, 1.0), 14.0])
	_boss_spot = Vector3(0, g + 0.3, -28.0)


# --- The Frozen Falls ------------------------------------------------------

func _frozen_falls() -> void:
	var g := _ground(0, 0)
	# A curved ice-crusted cliff behind (local +Z), with the frozen fall down its middle.
	var rock := Monuments.cliff_material()
	for k in 9:
		await Pace.rest("site: frozen_falls")
		var a := lerpf(-1.1, 1.1, k / 8.0)
		var p := Vector3(sin(a) * 30.0, g - 2.0, cos(a) * 30.0)
		var h := 34.0 - absf(a) * 10.0 + rng.randf_range(-3, 3)
		# Craggy buttresses: great shards of the mountain, shoulder to shoulder.
		for j in 3:
			var kind: String = ["stone1", "stone3", "stone4"][(k + j) % 3]
			var tall: float = h * [1.0, 0.74, 0.46][j]
			var off := Vector3(rng.randf_range(-3.0, 3.0), 0, [0.5, -2.6, -5.0][j])
			var b := Basis(Vector3.UP, a + PI + rng.randf_range(-0.35, 0.35)) * Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.08, 0.08)))
			await Pace.rest("site: frozen_falls")
			_mon._piece(kind, Transform3D(b.scaled_local(Vector3([40.0, 30.0, 22.0][j], tall, [42.0, 30.0, 24.0][j])), p + Basis(Vector3.UP, a) * off), rock)
	# The fall, poured down the middle and stopped, its spray heaped in the pool.
	await Pace.rest("site: frozen_falls")
	_mon._piece("ice_fall", Transform3D(Basis().scaled(Vector3(9.5, 10.4, 10.0)), Vector3(0, g + 0.2, 25.0)), Monuments.ice_material())
	tm.cyl(Vector3(0, g + 0.05, 16.0), 9.0, 0.3, "ice_block", 22)
	# Ice spires and a rune shrine.
	for k in 12:
		await Pace.rest("site: frozen_falls")
		var a := rng.randf_range(-PI, PI)
		var d := rng.randf_range(10.0, 26.0)
		var p := Vector3(sin(a) * d, 0, cos(a) * d - 4.0)
		p.y = _ground(p.x, p.z) - 0.5
		_crystal(p, Vector3(rng.randf_range(-0.3, 0.3), 1.0, rng.randf_range(-0.3, 0.3)), rng.randf_range(0.6, 1.6), rng.randf_range(4.0, 12.0), "ice_block")
	var sp := Vector3(0, g, 6.0)
	tm.cyl(sp, 4.0, 0.6, "floor_frost", 16)
	var ice := {"base_color": Color(0.66, 0.71, 0.79), "groove_color": Color(0.18, 0.22, 0.32), "pigment_color": Color(0.25, 0.4, 0.75), "pigment_amount": 0.3,
			"moss_amount": 0.0, "lichen_amount": 0.15, "cover_amount": 0.8, "cover_color": Color(0.93, 0.96, 1.0), "crack_amount": 0.5, "wear": 0.4}
	var rime := Hewn.stone("rime", ice.merged({"style": 3}))
	var rune := Hewn.stone("rune", ice.merged({"style": 1, "panel_size": Vector2(1.5, 2.1), "border": 0.13, "motifs": Vector3i(6, 3, 0), "plain_panels": 0.0,
			"glow_color": Color(0.55, 0.85, 1.0), "glow_energy": 2.4}))
	for k in 4:
		await Pace.rest("site: frozen_falls")
		var a := TAU * k / 4.0 + PI * 0.25
		var p := sp + Vector3(cos(a) * 3.0, 0, sin(a) * 3.0)
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), -a, rng.randf_range(-0.05, 0.05)))
		await Hewn.pillar(root, Transform3D(tilt, p + Vector3(0, 0.5, 0)), 1.0, [4.2, 3.6, 4.2, 2.1][k], rune, rime, k * 9.0)
		var ps := BoxShape3D.new()
		ps.size = Vector3(1.2, 4.6, 1.2)
		tm.add_shape(ps, Transform3D(tilt, p + Vector3(0, 2.6, 0)))
	_lights.append([sp + Vector3(0, 3.0, 0), Color(0.5, 0.85, 1.0), 18.0])


# --- The Giant's Stair -----------------------------------------------------

func _giants_stair() -> void:
	# Basalt columns rising in steps toward the back (local +Z), falling away
	# at the sides into broken stumps.
	var g := _ground(0, 0)
	var lie := FastNoiseLite.new()
	lie.seed = rng.randi()
	lie.frequency = 0.07
	var summit := -INF
	for ix in range(-9, 10):
		await Pace.rest("site: giants_stair")
		for iz in range(-6, 10):
			var p := Vector3(ix * 3.4 + (iz % 2) * 1.7, 0, iz * 2.95)
			var rim := p.length() / (24.0 + lie.get_noise_2d(p.x, p.z) * 9.0)
			if rim > 1.12:
				continue
			var gy := _ground(p.x, p.z)
			var rise := clampf((iz + 5) * 1.6 + rng.randf_range(-0.6, 0.6), 0.6, 22.0)
			rise *= 1.0 - smoothstep(0.62, 1.1, rim) * rng.randf_range(0.55, 0.95) * (1.0 if iz < 7 else 0.5)
			var on_top := Vector2(p.x, p.z - 16.0).length() < 5.5
			if on_top:
				rise = 17.2 + rng.randf_range(-0.12, 0.12)     # the level the tower stands on
			var h := maxf(0.6, rise + (g - gy))
			if on_top:
				summit = maxf(summit, gy + h)
			# each a little thicker or thinner, jointed, its head worn round
			var r := rng.randf_range(1.8, 1.93)
			var prof: Array = [Vector2(0, 0), Vector2(r, 0)]
			var y := rng.randf_range(1.4, 3.0)
			while y < h + 1.2:
				var q := r * rng.randf_range(0.955, 1.0)
				prof.append_array([Vector2(q, y - 0.07), Vector2(q - 0.09, y), Vector2(q * 0.99, y + 0.07)])
				y += rng.randf_range(1.3, 3.1)
			prof.append_array([Vector2(r * 0.98, h + 1.78), Vector2(r * 0.9, h + 1.96), Vector2(r * 0.5, h + 2.0 + rng.randf_range(-0.05, 0.04)), Vector2(0, h + 1.98)])
			tm.lathe(Vector3(p.x, gy - 2.0, p.z), prof, 6, "basalt", Vector3(rng.randfn(0.0, 0.5), 0, rng.randfn(0.0, 0.5)), false, 1.0, PI / 6.0 + rng.randfn(0.0, 0.03))
			var sh := CylinderShape3D.new()
			sh.radius = 1.7
			sh.height = h + 2.0
			tm.add_shape(sh, Transform3D(Basis(), Vector3(p.x, gy - 2.0 + (h + 2.0) * 0.5, p.z)))
	# A lone watchtower on the summit, its crown fallen in. You can step inside.
	var tp := Vector3(0, summit - 0.35, 16.0)
	var stones: Array = []
	Hewn.chimney(stones, tp, 3.9, 3.3, 14.0, rng)
	stones = stones.filter(func(s: Array) -> bool:
		var o: Vector3 = (s[0] as Transform3D).origin - tp
		return o.z > 0.0 or absf(o.x) > 1.5 or o.y > Hewn.COURSE * 3.0)
	for k in 5:      # what came down from the top
		var a := rng.randf_range(0.0, TAU)
		stones.append([Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), a, rng.randf_range(-0.4, 0.4))), tp + Vector3(cos(a) * 4.5, 0.6, sin(a) * 4.5)), 0])
	var grey := Hewn.stone("watch", {"style": 3, "base_color": Color(0.43, 0.42, 0.43), "pigment_amount": 0.0, "moss_amount": 0.45, "lichen_amount": 0.5,
			"crack_amount": 0.5, "wear": 0.5})
	await Hewn.lay(root, stones, Hewn.ROUND, grey)
	for k in 12:
		var a := TAU * k / 12.0 + PI / 2.0
		var door := k == 6
		var bs := BoxShape3D.new()
		bs.size = Vector3(2.0, 10.2 if door else 14.0, 1.1)
		tm.add_shape(bs, Transform3D(Basis(Vector3.UP, PI * 0.5 - a), tp + Vector3(cos(a) * 3.2, 8.9 if door else 7.0, sin(a) * 3.2)))


# --- Millbrook -------------------------------------------------------------

func _hamlet() -> void:
	var spots := [Vector3(-12, 0, -6), Vector3(10, 0, -10), Vector3(-6, 0, 12), Vector3(14, 0, 8)]
	var walls := ["plaster", "plaster_ochre", "plaster_sage", "plaster_rose"]
	for i in spots.size():
		await Pace.rest("site: hamlet")
		var p: Vector3 = spots[i]
		p.y = _ground(p.x, p.z)
		var yaw := rng.randf_range(-30, 30) + i * 90.0
		tm.push_at(p, yaw)
		var w := 7.0
		var d := 5.0
		tm.box(Vector3(0, -0.5, 0), Vector3(w + 0.6, 1.4, d + 0.6), "stone", Vector3.ZERO, true)
		for s in 4:
			var along := w if s % 2 == 0 else d
			var off := d * 0.5 if s % 2 == 0 else w * 0.5
			tm.push_at(Vector3.ZERO, s * 90.0)
			if s == 0:
				for sx: float in [-1.0, 1.0]:
					tm.box(Vector3(sx * (along * 0.25 + 0.6), 1.9, -off), Vector3(along * 0.5 - 1.2, 3.8, 0.4), walls[i])
				tm.box(Vector3(0, 3.4, -off), Vector3(1.2, 0.8, 0.4), walls[i])
			else:
				tm.box(Vector3(0, 1.9, -off), Vector3(along, 3.8, 0.4), walls[i])
				tm.box(Vector3(0, 2.2, -off - 0.21), Vector3(0.9, 1.0, 0.05), "void", Vector3.ZERO, false)
			tm.pop()
		for c in 4:
			tm.box(Vector3((c % 2 - 0.5) * w, 1.9, (c / 2 - 0.5) * d), Vector3(0.35, 3.9, 0.35), "timber", Vector3.ZERO, false)
		if i != 1:
			tm.gable_roof(Vector3.ZERO, w, d, 3.8, 0.9, "thatch", 0.7, 0.3, 0.25, 0.3, walls[i])
		else:
			# Roof fallen in: bare rafters.
			for k in 5:
				tm.box(Vector3(-w * 0.4 + k * w * 0.2, 4.8, 0), Vector3(0.18, 0.18, d * 1.1), "timber", Vector3(rng.randf_range(-20, 20), 0, 0), false)
		tm.pop()
	# The windmill on a rise, sails turning.
	var mp := Vector3(0, 0, -22.0)
	mp.y = _ground(mp.x, mp.z)
	tm.lathe(mp + Vector3(0, -1.0, 0), [Vector2(0, 0), Vector2(4.2, 0), Vector2(3.0, 13.0), Vector2(0, 13.0)], 12, "stone_warm", Vector3.ZERO, true)
	tm.cone_roof(mp + Vector3(0, 12.0, 0), 3.2, 4.5, "thatch", 12)
	var sails := Node3D.new()
	sails.name = "Sails"
	sails.position = mp + Vector3(0, 11.0, -3.6)
	root.add_child(sails)
	var st := TownMesh.new()
	for k in 4:
		await Pace.rest("site: hamlet")
		st.push(Transform3D(Basis(Vector3.BACK, TAU * k / 4.0), Vector3.ZERO))
		st.box(Vector3(0, 5.0, 0), Vector3(0.25, 10.0, 0.25), "timber", Vector3.ZERO, false)
		st.box(Vector3(0.8, 6.0, -0.05), Vector3(1.4, 7.0, 0.08), "cloth_cream", Vector3.ZERO, false)
		st.pop()
	st.blob(Vector3.ZERO, Vector3(0.5, 0.5, 0.5), "timber", 6, 3)
	BeyondMats.commit(st, sails, "SailMesh", true)
	var tw := sails.create_tween() if sails.is_inside_tree() else null
	if tw:
		tw.set_loops()
		tw.tween_property(sails, "rotation:z", -TAU, 14.0).from(0.0)
	# Fences and a well.
	for k in 14:
		await Pace.rest("site: hamlet")
		var a := TAU * k / 14.0
		var p := Vector3(cos(a), 0, sin(a)) * 26.0
		if k % 5 == 2:
			continue
		p.y = _ground(p.x, p.z)
		tm.box(p + Vector3(0, 0.6, 0), Vector3(0.18, 1.2, 0.18), "timber", Vector3.ZERO, false)
		var q := Vector3(cos(a + TAU / 14.0), 0, sin(a + TAU / 14.0)) * 26.0
		q.y = _ground(q.x, q.z)
		tm.tube([p + Vector3(0, 0.9, 0), q + Vector3(0, 0.9, 0)], [0.07, 0.07], "timber", 4)
	tm.lathe(Vector3(2.0, _ground(2.0, 0.0), 0.0), [Vector2(0, 0), Vector2(1.2, 0), Vector2(1.2, 0.9), Vector2(0.9, 0.9), Vector2(0.9, 0.1), Vector2(0, 0.1)], 12, "stone", Vector3.ZERO, true)


class TownMeshHelpers:
	static func box_shape(size: Vector3) -> BoxShape3D:
		var s := BoxShape3D.new()
		s.size = size
		return s
