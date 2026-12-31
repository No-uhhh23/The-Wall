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
const J := preload("res://scripts/outpost/town/joinery.gd")
const Carved := preload("res://scripts/outpost/town/ruin_stones.gd")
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


static func _flat2(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _crystal(at: Vector3, dir: Vector3, radius: float, length: float, mat: String) -> void:
	CrystalCluster.into_town_mesh(tm, at, dir, radius, length, CrystalCluster.palette_for(mat), int(at.x * 131.0 + at.z * 17.0 + length * 7.0))
	if radius > 0.8:
		var c := CylinderShape3D.new()
		c.radius = radius * 0.9
		c.height = length * 0.8
		tm.add_shape(c, Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())), at) * Transform3D(Basis(), Vector3(0, length * 0.35, 0)))


func _obsidian(at: Vector3, dir: Vector3, radius: float, length: float) -> void:
	CrystalCluster.into_town_mesh(tm, at, dir, radius, length, "obsidian", int(at.x * 131.0 + at.z * 17.0 + length * 7.0))
	if radius > 0.8:
		var c := CylinderShape3D.new()
		c.radius = radius * 0.85
		c.height = length * 0.8
		tm.add_shape(c, Transform3D(Basis(Quaternion(Vector3.UP, dir.normalized())), at) * Transform3D(Basis(), Vector3(0, length * 0.35, 0)))


func _rock(p: Vector3, s: Vector3, mat: String, collide := false) -> void:
	# split, chipped stone (TownProps.boulder), not a smooth blob
	TownProps.boulder(tm, p, s, int(p.x * 37.0 + p.z * 11.0 + s.y * 5.0), mat)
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
		var mid := d * maxf(far * 0.5, r * 1.1 + 2.0) + Vector3(0, rng.randf_range(2.5, 4.5), 0)   # always further out than the shoulder
		tm.tube([d * r * 0.6 + Vector3(0, 6.0, 0), d * r * 1.1 + Vector3(0, 3.5, 0), mid, end], [2.2, 1.8, 1.1, 0.5], "bark", 8)
	# The trunk is many trunks grown into one: sinews that climb out of the roots,
	# wind a quarter round and sink into the wood again, burls where a limb was lost.
	for k in 11:
		await Pace.rest("site: elder_tree")
		var a := TAU * k / 11.0 + rng.randf_range(-0.2, 0.2)
		var climb := rng.randf_range(0.42, 0.95)
		var twist := rng.randf_range(0.5, 1.3)
		var rope := []
		var thick := []
		for q in 8:
			var t := q / 7.0
			var y := t * climb * h
			var f := clampf((y + 2.0) / h, 0.0, 1.0)
			var c := Vector3(0, y, 0) + lean * f * f + Vector3(sin(f * 5.0), 0, cos(f * 4.0)) * 0.8
			var girth := r * (1.0 - f * 0.62) * (1.0 + 0.35 * pow(1.0 - minf(f * 7.0, 1.0), 2.0))
			var b := a + twist * t + 0.12 * sin(t * 9.0 + k)
			rope.append(c + Vector3(cos(b), 0, sin(b)) * girth * lerpf(1.02, 0.86, t))
			thick.append(lerpf(1.55, 0.35, t) * (1.0 + 0.16 * sin(t * 11.0 + k * 2.0)))
		tm.tube(rope, thick, "bark", 8)
	for k in 6:
		var y := rng.randf_range(5.0, 26.0)
		var a := rng.randf() * TAU
		var f := (y + 2.0) / h
		var at := Vector3(0, y, 0) + lean * f * f + Vector3(sin(f * 5.0), 0, cos(f * 4.0)) * 0.8 + Vector3(cos(a), 0, sin(a)) * r * (1.0 - f * 0.62) * 0.96
		tm.blob(at, Vector3(1.1, 1.4, 1.1) * rng.randf_range(0.7, 1.3), "bark", 9, 6)
		# shelves of bracket fungus round the old wounds
		for j in 4:
			var b := a + rng.randf_range(-0.5, 0.5)
			var d := Vector3(cos(b), 0, sin(b))
			tm.blob(at + d * 0.9 + Vector3(0, j * 0.65 - 1.6, 0), Vector3(0.75, 0.13, 0.75) * rng.randf_range(0.5, 1.1), "mushroom_cap" if TownMats.SURFACES.has("mushroom_cap") else "wood_pale", 9, 4)
	# moss and ivy climb the shaded side, and creepers hang from the boughs
	for k in 26:
		var a := rng.randf_range(0.4, 2.6)
		var y := pow(rng.randf(), 1.5) * 16.0 + 0.4
		var f := (y + 2.0) / h
		tm.herb("ivy", Vector3(cos(a), 0, sin(a)) * r * (1.12 - f * 0.62) + Vector3(0, y, 0), rng.randf_range(1.6, 3.0), PI * 0.5 - a)
	# Branches and the canopy: sprays of real leaves (the Heart Tree's
	# "crown" plant, grown huge), clustered at the branch tips and domed over
	# the top, open underneath so light falls between them.
	var crown := pts[7] as Vector3
	var leaves := []
	var tints := [Color(0.3, 0.42, 0.2), Color(0.36, 0.48, 0.22), Color(0.26, 0.38, 0.2), Color(0.46, 0.52, 0.24)]
	# Three storeys of limbs, each reaching out under its own flat cloud, so the
	# sky shows between them: low ones long and heavy, the leader leaning away.
	for k in 12:
		await Pace.rest("site: elder_tree")
		var storey: int = [0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2][k]
		var a: float = [0.2, 1.5, 2.6, 4.1, 5.3, 0.9, 2.2, 3.5, 5.0, 0.4, 2.5, 4.6][k] + rng.randfn(0.0, 0.12)
		var d := Vector3(cos(a), 0, sin(a))
		var reach: float = [27.0, 19.0, 11.0][storey] * rng.randf_range(0.82, 1.22) * (1.25 if k in [0, 6] else 1.0)
		var start := crown + Vector3(0, [-17.0, -8.0, -1.5][storey] + rng.randf_range(-2.0, 1.5), 0)
		var tip := start + d * reach + Vector3(0, [3.0, 6.0, 9.0][storey] + rng.randf_range(-1.5, 2.5), 0)
		var knee := start.lerp(tip, 0.38) + Vector3(0, -1.2 if storey == 0 else 1.5, 0) + d.cross(Vector3.UP) * rng.randf_range(-2.5, 2.5)
		var over := start.lerp(tip, 0.75) + Vector3(0, 1.8, 0)
		var thick: float = [1.9, 1.35, 1.0][storey]
		tm.tube([start - d * 1.2, knee, over, tip], [thick, thick * 0.72, thick * 0.42, thick * 0.16], "bark", 8)
		if k == 3:      # lightning had this one: bare, broken off, claws at the end
			for j in 4:
				var q := over.lerp(tip, 0.3 * j)
				tm.tube([q, q + d.rotated(Vector3.UP, 1.1 if j % 2 else -1.0) * 2.5 + Vector3(0, 1.2, 0), q + d.rotated(Vector3.UP, 0.7 if j % 2 else -0.6) * 5.0 + Vector3(0, 0.6 + j, 0)], [0.32, 0.18, 0.04], "bark", 5)
			continue
		for j in 2:      # side boughs, each under leaves of its own
			var from := knee.lerp(over, 0.35 + j * 0.55)
			var end := from + d.rotated(Vector3.UP, 0.95 if j == 0 else -0.9) * reach * rng.randf_range(0.28, 0.42) + Vector3(0, rng.randf_range(1.0, 3.5), 0)
			tm.tube([from, from.lerp(end, 0.5) + Vector3(0, 0.9, 0), end], [thick * 0.42, thick * 0.26, 0.12], "bark", 6)
			leaves.append([end + Vector3(0, -0.4, 0), rng.randf_range(2.6, 3.5)])
		for j in 4:      # the cloud: wide, flat underneath, thickest over the tip
			var spread := d.rotated(Vector3.UP, j * 1.7 + 0.4) * rng.randf_range(2.5, 5.0) * (1.2 if storey == 0 else 0.9)
			leaves.append([tip + spread * (0.0 if j == 0 else 1.0) + Vector3(0, 0.6 if j == 0 else -0.8, 0), rng.randf_range(3.4, 4.6) * (1.12 if j == 0 else 0.85)])
	var away := Vector3(4.5, 0, -3.0)
	for k in 9:
		var a := k * 2.39996
		leaves.append([crown + away + Vector3(cos(a), 0, sin(a)) * 2.1 * sqrt(k) + Vector3(0, 7.5 - 0.7 * k + rng.randf_range(-0.6, 0.6), 0), rng.randf_range(3.0, 4.2)])
	var field := []
	for i in leaves.size():
		var l: Array = leaves[i]
		field.append(["crown", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, 0.68, 1.0) * float(l[1])), l[0]), tints[i % tints.size()]])
	await TownProps.grow(root, field)
	await _heart_hollow(h, r, lean)
	# Glowing mushrooms in rings round the roots.
	for k in 26:
		await Pace.rest("site: elder_tree")
		var a := rng.randf() * TAU
		var d := rng.randf_range(8.0, 24.0)
		if k % 4:      # in troops, not dotted about
			a = (k / 4) * 1.05 + rng.randfn(0.0, 0.07)
			d = 10.5 + 1.7 * (k / 4) + rng.randfn(0.0, 0.8)
		var p := Vector3(cos(a) * d, 0, sin(a) * d)
		p.y = _ground(p.x, p.z)
		var s := 0.22 + 1.0 * pow(rng.randf(), 2.6)
		TownProps.mushroom(tm, p, s * (1.0 if k % 5 else 1.5), rng, k % 6 == 0)
	# A small shrine in the hollow between two roots.
	var sp := Vector3(0, 0, r + 3.5)
	sp.y = _ground(sp.x, sp.z)
	tm.hewn(sp + Vector3(0, 0.4, 0), Vector3(2.6, 0.8, 1.8), "stone", Vector3(0, 4, 0), true)
	tm.hewn(sp + Vector3(0, 1.6, 0.5), Vector3(1.6, 1.6, 0.5), "stone", Vector3(0, 4, -2), true, 0.3)
	tm.push_at(sp + Vector3(0, 1.65, 0.2), 180.0)      # somebody's old face, and the lights people still bring it
	Carved.face(tm, 0.62, 0.5, 31, 0.5)
	tm.pop()
	for k in 7:
		var q := sp + Vector3(rng.randf_range(-1.1, 1.1), 0.8, rng.randf_range(-0.75, -0.2))
		var tall := rng.randf_range(0.12, 0.34)
		tm.lathe(q, [Vector2(0.11, 0), Vector2(0.075, 0.03), Vector2(0.06, tall), Vector2(0, tall)], 7, "wax")
		if k % 3 != 2:
			tm.flame(q + Vector3(0, tall, 0), 0.07, 0.2)
	_lights.append([sp + Vector3(0, 2.0, -0.8), Color(1.0, 0.74, 0.44), 9.0])
	_lights.append([Vector3(0, 3.0, -14.0), Color(0.74, 0.86, 0.66), 14.0])


## The great wound in the tree's face, its lips healed thick, and the old light that lives in it: what you walk
## toward out of Deepwood Hollow, so it looks that way.
func _heart_hollow(h: float, r: float, lean: Vector3) -> void:
	const SIDES := 28
	var to: Vector3 = root.global_transform.affine_inverse() * (gen.arrivals[&"deepwood_hollow"][0] as Vector3)
	var turn := Basis(Vector3.UP, atan2(-to.x, -to.z))
	var lip := []
	var thick := []
	for k in SIDES + 1:
		var u := TAU * k / SIDES
		var y := 12.5 - cos(u) * 7.0
		var f := (y + 2.0) / h
		var across := sin(u) * 3.0 * (1.0 + 0.32 * cos(u)) + 0.35 * sin(y * 0.8)      # pointed above, wide below
		var girth := r * (1.0 - f * 0.62)
		lip.append(lean * f * f + Vector3(sin(f * 5.0), y, cos(f * 4.0)) * Vector3(0.8, 1, 0.8) + turn * Vector3(across, 0, -sqrt(maxf(girth * girth - across * across, 1.0)) - 1.15))
		thick.append(1.0 + 0.22 * sin(k * 1.9) + 0.25 * cos(u))
	tm.tube(lip, thick, "bark", 9)
	var second := []
	for k in SIDES + 1:      # an older ring, sunk half into the bark
		var u := TAU * k / SIDES
		second.append((lip[k] as Vector3) + turn * Vector3(sin(u) * 1.35, -cos(u) * 1.5, 0.75))
	tm.tube(second, thick, "bark", 8)
	await Pace.rest("site: elder_tree")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mid := Vector3.ZERO
	for k in SIDES:
		mid += (lip[k] as Vector3) / SIDES
	for k in SIDES:
		for q: Array in [[mid, Vector2.ZERO], [lip[k + 1], Vector2.from_angle(TAU * (k + 1) / SIDES - PI * 0.5)], [lip[k], Vector2.from_angle(TAU * k / SIDES - PI * 0.5)]]:
			st.set_normal(Vector3.FORWARD)
			st.set_uv(q[1])
			st.add_vertex(turn.inverse() * ((q[0] as Vector3) - mid) + Vector3(0, 0, 0.15))
	var inside := MeshInstance3D.new()
	inside.name = "Hollow"
	inside.mesh = st.commit()
	inside.transform = Transform3D(turn, mid)
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://art/shaders/tree_hollow.gdshader")
	inside.material_override = glow
	inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inside.visibility_range_end = 900.0
	root.add_child(inside)
	for q: Array in [["OldLight", mid + turn * Vector3(0, 0, -2.5), 30.0, 0.8], ["Behind", turn * Vector3(0, 17.0, 11.0), 56.0, 0.6]]:
		var halo := MeshInstance3D.new()
		halo.name = q[0]
		halo.mesh = QuadMesh.new()
		(halo.mesh as QuadMesh).size = Vector2.ONE * float(q[2])
		var shine := ShaderMaterial.new()
		shine.shader = preload("res://art/shaders/sight_glow.gdshader")
		shine.set_shader_parameter("colour", Color(0.45, 1.0, 0.62))
		shine.set_shader_parameter("strength", q[3])
		halo.material_override = shine
		halo.position = q[1]
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo.visibility_range_end = 900.0
		root.add_child(halo)
	_lights.append([mid + turn * Vector3(0, -2.0, -9.0), Color(0.50, 1.0, 0.62), 34.0])


# --- The Drowned Temple ----------------------------------------------------

func _drowned_temple() -> void:
	var stone := "stone_mire"
	var g := _ground(0, 0)
	var base := g - 1.2
	# A black-green mere round the temple: the marsh has taken the lower tiers.
	tm.cyl(Vector3(0, g + 0.3, 0), 38.0, 0.05, "water", 32)
	tm.lathe(Vector3(0, g - 1.5, 0), [Vector2(38.5, 0), Vector2(38.5, 1.9), Vector2(37.9, 1.9), Vector2(37.9, 0)], 32, "stone_mire")
	# where the land falls away, a bank of silt and roots holds the water in
	var bank := []
	for k in 30:
		var a := TAU * k / 30.0
		var at := Vector3(cos(a), 0, sin(a)) * 39.0
		var short := g + 0.35 - _ground(at.x, at.z)
		if short > -0.1:
			bank.append([at, Vector3(7.5, short + 0.55 + 0.25 * sin(k * 2.3), 7.5)])
	if not bank.is_empty():
		_mon.heaps(bank)
	# Three stepped tiers, a little tilted as they sink: a core, faced with
	# laid stones (ragged where courses have fallen into the mere).
	var mire := Hewn.stone("mire", {"style": 3, "base_color": Color(0.42, 0.44, 0.37), "groove_color": Color(0.16, 0.17, 0.13), "pigment_amount": 0.0,
			"moss_amount": 0.75, "lichen_amount": 0.35, "cover_amount": 0.0, "crack_amount": 0.45, "wear": 0.65})
	var faced: Array = []
	for k in 3:
		await Pace.rest("site: drowned_temple")
		var w := 42.0 - k * 11.0
		var y := base + k * 3.0
		tm.box(Vector3(0, y, 0), Vector3(w - 0.6, 4.0, w - 0.6), stone, Vector3(rng.randf_range(-0.5, 0.5), 0, rng.randf_range(-0.6, 0.6)))
		var hw := w * 0.5 - 0.5
		var foot := y - 2.0
		var hi := 4.0 if k > 0 else 3.4
		for side: Array in [[Vector3(-hw, foot, hw), Vector3(hw, foot, hw)], [Vector3(hw, foot, hw), Vector3(hw, foot, -hw)], [Vector3(-hw, foot, -hw), Vector3(-hw, foot, hw)]]:
			await Pace.rest("site: drowned_temple")
			Hewn.wall(faced, side[0], side[1], hi, hi, rng)
		# the front, open where the stair climbs
		await Pace.rest("site: drowned_temple")
		Hewn.wall(faced, Vector3(hw, foot, -hw), Vector3(4.6, foot, -hw), hi, hi, rng)
		Hewn.wall(faced, Vector3(-4.6, foot, -hw), Vector3(-hw, foot, -hw), hi, hi, rng)
	var top := base + 2 * 3.0 + 2.0
	# Broad steps up the front, each a row of worn blocks.
	for k in 11:
		if k % 3 == 0:
			await Pace.rest("site: drowned_temple")
		var at := Vector3(0, base - 0.6 + k * 0.75, -21.5 + k * 1.15)
		var x := -4.0 + rng.randf_range(0.0, 0.5)
		while x < 4.0:
			var bw := minf(rng.randf_range(1.3, 2.4), 4.05 - x)
			if bw > 0.35:
				var turn := Basis.from_euler(Vector3(rng.randfn(0.0, 0.015), rng.randfn(0.0, 0.03), rng.randfn(0.0, 0.02)))
				faced.append([Transform3D(turn.scaled_local(Vector3(bw / 2.5, 0.72 / 1.12, 1.25 / 1.4)), at + Vector3(x + bw * 0.5, 0, rng.randfn(0.0, 0.04))), 0])
			x += bw + 0.04
		var bs := BoxShape3D.new()
		bs.size = Vector3(8.0, 0.75, 1.25)
		tm.add_shape(bs, Transform3D(Basis(), at))
	# Colonnade round the top tier: columns of stone drums, some fallen into the water.
	var drums: Array = []
	for k in 12:
		await Pace.rest("site: drowned_temple")
		var a := TAU * k / 12.0
		var p := Vector3(cos(a), 0, sin(a)) * 12.5 + Vector3(0, top, 0)
		var cs := CylinderShape3D.new()
		cs.radius = 1.2
		cs.height = 10.5
		if rng.randf() < 0.3:
			# the drums lie where they rolled, half in the mere
			var d := Vector3(cos(a + 0.6), 0, sin(a + 0.6))
			var at := Vector3(cos(a), 0, sin(a)) * 21.0 + Vector3(0, g - 0.2, 0)
			var lie := Basis(Quaternion(Vector3.UP, (d + Vector3(0, 0.12, 0)).normalized()))
			var piece: Array = []
			Hewn.chimney(piece, Vector3.ZERO, 1.2, 1.15, rng.randf_range(4.5, 8.0), rng)
			for st: Array in piece:
				drums.append([Transform3D(lie, at) * (st[0] as Transform3D), 0])
			tm.add_shape(cs, Transform3D(lie, at + lie.y * 4.5))
			continue
		var whole := rng.randf() < 0.6
		Hewn.chimney(drums, p, 1.25, 1.15, 10.5 if whole else rng.randf_range(5.5, 9.5), rng)
		if whole:
			faced.append([Transform3D(Basis(Vector3.UP, a + rng.randfn(0.0, 0.05)).scaled_local(Vector3(2.9 / 2.5, 0.7 / 1.12, 2.9 / 1.4)), p + Vector3(0, 10.8, 0)), 0])
		tm.add_shape(cs, Transform3D(Basis(), p + Vector3(0, 5.25, 0)))
	# Broken entablature ring on the columns: long lintel stones, gaps where they fell.
	await Pace.rest("site: drowned_temple")
	for k in 12:
		if rng.randf() < 0.35:
			continue
		var a := TAU * (k + 0.5) / 12.0
		var along := Basis(Vector3.UP, -a + PI * 0.5)
		for i in 3:
			var c := Vector3(cos(a) * 12.5, top + 11.55, sin(a) * 12.5) + along.x * ((i - 1) * 2.4)
			faced.append([Transform3D(along * Basis.from_euler(Vector3(rng.randfn(0.0, 0.02), 0, rng.randfn(0.0, 0.02))).scaled_local(Vector3(0.95, 0.9, 1.15)), c), 0])
	await Hewn.lay(root, faced, Hewn.WALL, mire)
	await Hewn.lay(root, drums, Hewn.ROUND, mire)
	tm.cyl(Vector3(0, top, 0), 6.0, 0.4, "marble", 24)
	# the font is still full, black and quiet; a few lights float on it
	tm.lathe(Vector3(0, top + 0.2, 0), [Vector2(6.1, -0.2), Vector2(6.1, 0.28), Vector2(5.8, 0.5), Vector2(5.1, 0.5), Vector2(4.8, 0.2)], 28, "stone_mire")
	tm.cyl(Vector3(0, top + 0.12, 0), 4.9, 0.45, "still_water", 28)
	for k in 9:
		var a := k * 2.4
		var q := Vector3(cos(a), 0, sin(a)) * sqrt(k + 0.6) * 1.35 + Vector3(0, top + 0.36, 0)
		tm.lathe(q, [Vector2(0.0, 0.0), Vector2(0.2, 0.01), Vector2(0.3, 0.09), Vector2(0.25, 0.08), Vector2(0, 0.04)], 9, "clay")
		tm.flame(q + Vector3(0, 0.05, 0), 0.09, 0.26, "flame_mire")
	_lights.append([Vector3(0, top + 2.4, 0), Color(0.86, 0.84, 0.5), 18.0])
	# a strangler fig has the whole west corner in its grip: roots poured down over the tiers
	var fig := Vector3(-11.5, top + 0.2, 9.0)
	tm.tube([fig + Vector3(0, -0.6, 0), fig + Vector3(0.3, 3.0, 0.2), fig + Vector3(-0.4, 6.5, 0.5), fig + Vector3(0.6, 10.0, -0.2)], [2.0, 1.3, 1.0, 0.6], "bark", 11)
	for k in 13:
		await Pace.rest("site: drowned_temple")
		var a := lerpf(1.7, 4.4, k / 12.0) + rng.randf_range(-0.1, 0.1)
		var d := Vector3(cos(a), 0, sin(a))
		var q := fig + Vector3(0, 0.9, 0)
		var path := [q]
		var thick := [rng.randf_range(0.5, 0.8)]
		for s in 9:
			q += d.rotated(Vector3.UP, 0.35 * sin(s * 1.7 + k)) * rng.randf_range(1.3, 2.3)
			# lies on whichever tier it has reached, spills over the edge to the next
			var out := maxf(absf(q.x), absf(q.z))
			q.y = (top if out < 9.9 else top - 3.0 if out < 15.4 else top - 6.0 if out < 20.9 else g - 0.4) + 0.15
			path.append(q)
			thick.append(lerpf(thick[0], 0.08, (s + 1) / 9.0))
		tm.tube(path, thick, "bark", 6)
	var fig_leaves := []
	for k in 9:
		var a := k * 2.4
		var tip := fig + Vector3(cos(a) * (2.5 + k * 0.45), 9.5 + 2.0 * sin(k * 1.7), sin(a) * (2.5 + k * 0.45))
		tm.tube([fig + Vector3(0.1, 7.0 + k * 0.3, 0.1), fig.lerp(tip, 0.55) + Vector3(0, 4.4, 0), tip], [0.42, 0.26, 0.08], "bark", 5)
		fig_leaves.append(["crown", Transform3D(Basis(Vector3.UP, a).scaled(Vector3.ONE * rng.randf_range(1.5, 2.3)), tip - Vector3(0, 1.2, 0)), Color(0.27, 0.36, 0.19).lerp(Color(0.40, 0.42, 0.2), rng.randf())])
	await TownProps.grow(root, fig_leaves)
	# ivy and fern in the joints
	for k in 34:
		var w := [20.4, 14.9, 9.4][k % 3] as float
		var y := g - 1.2 + (k % 3) * 3.0 + rng.randf_range(0.2, 1.7)
		var u := rng.randf_range(-w, w)
		var side: int = rng.randi() % 4
		var at := [Vector3(u, y, -w - 0.25), Vector3(w + 0.25, y, u), Vector3(u, y, w + 0.25), Vector3(-w - 0.25, y, u)][side] as Vector3
		if side == 0 and absf(u) < 5.5:
			continue
		tm.herb("ivy", at, rng.randf_range(1.0, 2.2), [PI, PI * 0.5, 0.0, -PI * 0.5][side])
	# Idol heads half sunk at the front corners: sculpted sleeping faces in
	# circlets (the outpost's own ruined faces), a bog-light under the lids.
	for sx: float in [-1.0, 1.0]:
		await Pace.rest("site: drowned_temple")
		var p := Vector3(sx * 17.0, g + 0.4, -18.0)
		var size := 3.0
		tm.push_at(p, 180.0 + sx * 14.0, Vector3(-16, 0, sx * 7.0))
		Carved.face(tm, size, 0.8, 7 + int(sx), 0.75)
		for ex: float in [-1.0, 1.0]:
			tm.blob(Vector3(ex * 0.27, 0.05, 0.79) * size, Vector3(0.3, 0.07, 0.12), "bog_glow", 12, 5)
		tm.pop()
	# Reeds in clumps, cattails among them, and lily pads.
	for k in 70:
		await Pace.rest("site: drowned_temple")
		var a := rng.randf() * TAU
		var d := rng.randf_range(23.0, 37.0)
		var p := Vector3(cos(a) * d, g + 0.3, sin(a) * d)
		if k % 3 == 0:
			# a pad with its notch, flat on the water, and now and then a flower
			var pr := rng.randf_range(0.4, 0.9)
			var turn := rng.randf() * TAU
			for i in 10:
				var a0 := turn + 0.35 + (TAU - 0.5) * i / 10.0
				var a1 := turn + 0.35 + (TAU - 0.5) * (i + 1) / 10.0
				tm.tri(p + Vector3(0, 0.07, 0), p + Vector3(cos(a1) * pr, 0.06, sin(a1) * pr), p + Vector3(cos(a0) * pr, 0.06, sin(a0) * pr), "leaf")
			if rng.randf() < 0.3:
				tm.herb("flowers", p + Vector3(0, 0.08, 0), 0.5, turn, Color(0.98, 0.9, 0.94))
		else:
			for i in rng.randi_range(4, 7):
				var o := p + Vector3(rng.randf_range(-0.5, 0.5), -0.3, rng.randf_range(-0.5, 0.5))
				var tall := rng.randf_range(1.6, 2.8)
				var lean := Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))
				tm.tube([o, o + Vector3(0, tall * 0.55, 0) + lean * 0.3, o + Vector3(0, tall, 0) + lean], [0.045, 0.035, 0.008], "leaf_dark", 3)
				if i == 0 and rng.randf() < 0.5:
					var head := o + Vector3(0, tall * 0.8, 0) + lean * 0.7
					tm.tube([head, head + Vector3(0, 0.32, 0) + lean * 0.1], [0.05, 0.05], "wood_dark", 5)
	_boss_spot = Vector3(0, top + 0.3, 0)


# --- The Geode Crown -------------------------------------------------------

func _geode() -> void:
	# The broken shell of a giant geode: slabs of real rock heaved up round
	# the bowl, leaning outward, crystals bursting inward and up from them.
	var n := 22
	var shell := Monuments.cliff_material()
	for k in n:
		await Pace.rest("site: geode")
		var a := TAU * k / n + rng.randf_range(-0.05, 0.05)
		var p := Vector3(cos(a), 0, sin(a)) * rng.randf_range(25.0, 27.5)
		p.y = _ground(p.x, p.z) - rng.randf_range(0.6, 1.4)
		var l := rng.randf_range(3.4, 5.2)
		# the models are tall thin spikes (0.3 x 1.25 x 0.25): stood up and widened into slabs
		var out := Basis(Vector3.UP, -a) * Basis.from_euler(Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.35, 0.35)))
		_mon._piece(["stone1", "stone3", "stone4"][k % 3], Transform3D(out.scaled_local(Vector3(l * 3.6, l * rng.randf_range(0.9, 1.4), l * 3.0)), p), shell)
		if k % 2 == 0:
			var q := p + Vector3(cos(a + 0.12), 0, sin(a + 0.12)) * rng.randf_range(3.0, 5.0)
			q.y = _ground(q.x, q.z) - 0.3
			_mon._piece(["stone3", "stone1"][k % 4 / 2], Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.4, 0.4))).scaled_local(Vector3(4.0, 1.0, 4.0) * rng.randf_range(1.6, 2.6)), q), shell)
		var inward := (-p.normalized() * 0.5 + Vector3(0, 1.0, 0)).normalized()
		inward.x += rng.randf_range(-0.2, 0.2)
		_crystal(p + Vector3(0, 1.8, 0) - p.normalized() * 1.5, inward, 1.0 + 1.9 * pow(rng.randf(), 1.6), 5.0 + 24.0 * pow(rng.randf(), 1.5), "prism" if sin(a * 2.0) > -0.35 else "prism_teal")
	# Glassy floor in the bowl and a crown of crystal spires at the middle.
	_broken_floor(18.5)
	for k in 7:
		await Pace.rest("site: geode")
		var a := TAU * k / 7.0
		var dir := Vector3(cos(a) * 0.35, 1.0, sin(a) * 0.35)
		dir += Vector3(rng.randf_range(-0.2, 0.2), 0, rng.randf_range(-0.2, 0.2))
		var tall: float = [27.0, 11.0, 19.0, 7.0, 23.0, 14.0, 9.0][k]
		_crystal(Vector3(cos(a) * 2.0, _ground(0, 0), sin(a) * 2.0), dir, 0.55 + tall * 0.05, tall, "prism")
	_crystal(Vector3(0, _ground(0, 0), 0), Vector3(0.05, 1, 0.03), 2.4, 40.0, "prism")
	# one of the great ones came down across the floor and broke in three
	for q: Array in [[Vector3(-14.0, 0, 6.5), 1.5, 10.0], [Vector3(-3.6, 0, 9.8), 1.35, 7.0], [Vector3(4.6, 0, 12.6), 1.1, 6.5]]:
		var at: Vector3 = q[0]
		var to: Vector3 = at + Vector3(1.0, 0, 0.32).normalized() * float(q[2])      # it lies along the ground, both ends on it
		at.y = _ground(at.x, at.z) + float(q[1]) * 0.35
		to.y = _ground(to.x, to.z) + float(q[1]) * 0.35
		_crystal(at, to - at, q[1], q[2], "prism_teal")
	_lights.append([Vector3(0, 6.0, 0), Color(0.84, 0.76, 0.92), 22.0])
	_lights.append([Vector3(0, 20.0, 0), Color(0.72, 0.86, 0.86), 22.0])


## Flagstones in rings, whole in the middle. Toward the rim they part, tilt and
## sink, some are gone, and the last ones lie half under the soil.
func _broken_floor(reach: float) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5113
	var r := 2.2
	while r < reach:
		var deep := dice.randf_range(1.7, 2.3)
		var count := int(TAU * r / 2.5)
		var turn := dice.randf() * TAU
		for k in count:
			var worn := smoothstep(0.5, 1.0, (r + dice.randf_range(-2.6, 2.6)) / reach)
			if dice.randf() < worn * 0.62:
				continue
			var a := turn + TAU * (k + dice.randf_range(-0.06, 0.06)) / count
			var at := Vector3(cos(a), 0, sin(a)) * (r + dice.randf_range(-0.5, 0.5) * worn)
			at.y = _ground(at.x, at.z) - 0.02 - worn * dice.randf_range(0.0, 0.16)
			# lie along the ground
			var w := root.global_transform * at
			var nrm := root.global_transform.basis.inverse() * gen.normal_at(w.x, w.z)
			var lie := Basis(Quaternion(Vector3.UP, nrm)) * Basis(Vector3.UP, PI * 0.5 - a + dice.randfn(0, 0.03 + worn * 0.22)) \
				* Basis.from_euler(Vector3(dice.randfn(0, 0.012 + worn * 0.13), 0, dice.randfn(0, 0.012 + worn * 0.13)))
			tm.push(Transform3D(lie, at))
			TownMesh.Stones.block(tm, Vector3.ZERO, Vector3((TAU * r / count - 0.05) * dice.randf_range(0.93, 1.0) * lerpf(1.0, dice.randf_range(0.5, 1.0), worn), 0.24, (deep - 0.05) * lerpf(1.0, dice.randf_range(0.55, 1.0), worn)), "floor_lilac", Vector3.ZERO, 3)
			tm.pop()
		r += deep
	root.set_meta("bare", [[Vector2.ZERO, reach * 0.7]])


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
	# The chain it hung its work from: links as thick as a man, run off the anvil and let fall.
	var hang := [ap + Vector3(4.6, 7.4, 0.4), ap + Vector3(6.8, 4.6, 1.2), ap + Vector3(8.4, 1.4, 2.6), ap + Vector3(8.0, 0.0, 5.6), ap + Vector3(4.6, 0.0, 8.0), ap + Vector3(0.6, 0.0, 7.4), ap + Vector3(-3.4, 0.0, 9.0), ap + Vector3(-7.6, 0.0, 8.0)]
	var run := Curve3D.new()
	for k in hang.size():
		var q: Vector3 = hang[k]
		if k > 2:
			q.y = _ground(q.x, q.z) + 0.35
		run.add_point(q)
	var links := int(run.get_baked_length() / 1.35)
	for k in links:
		var s0 := run.sample_baked(1.35 * k)
		var s1 := run.sample_baked(1.35 * k + 1.5)
		var fwd := (s1 - s0).normalized()
		var across := fwd.cross(Vector3.UP).normalized()
		if k % 2:
			across = across.rotated(fwd, 1.25)
		var ringed := []
		for q in 13:
			var a := TAU * q / 12.0
			ringed.append((s0 + s1) * 0.5 + fwd * cos(a) * 0.98 + across * sin(a) * 0.52)
		tm.tube(ringed, PackedFloat32Array([0.17, 0.17, 0.15, 0.14, 0.15, 0.17, 0.18, 0.17, 0.15, 0.14, 0.15, 0.17, 0.17]), "iron_rust", 7)
	# what it was making when it stopped: a blade half drawn, and spoiled ones thrown in the ash
	for q: Array in [[Vector3(-19.0, 0, -7.0), 0.6, 6.5], [Vector3(-21.5, 0, -4.5), 0.95, 5.0], [Vector3(-17.5, 0, -10.0), 0.25, 4.2]]:
		var at: Vector3 = q[0]
		at.y = _ground(at.x, at.z)
		tm.push(Transform3D(Basis(Vector3.UP, q[1]) * Basis(Vector3.RIGHT, 0.12) * Basis(Vector3.BACK, 0.3), at))
		var long: float = q[2]
		for s: float in [1.0, -1.0]:
			tm.tri(Vector3(-0.45, 0.25, 0), Vector3(0, 0.25 + 0.14 * s, long * 0.4), Vector3(0.45, 0.25, 0), "iron_rust")
			tm.quad(Vector3(-0.45, 0.25, 0), Vector3(-0.34, 0.25, long * 0.8), Vector3(0, 0.25 + 0.12 * s, long * 0.8), Vector3(0, 0.25 + 0.14 * s, 0), "iron_rust")
			tm.quad(Vector3(0, 0.25 + 0.14 * s, 0), Vector3(0, 0.25 + 0.12 * s, long * 0.8), Vector3(0.34, 0.25, long * 0.8), Vector3(0.45, 0.25, 0), "iron_rust")
			tm.quad(Vector3(-0.34, 0.25, long * 0.8), Vector3(0.1, 0.25, long), Vector3(0.1, 0.25, long), Vector3(0.34, 0.25, long * 0.8), "iron_rust")
		tm.tube([Vector3(0, 0.25, 0), Vector3(0, 0.25, -1.3)], [0.13, 0.08], "iron_rust", 6)
		tm.pop()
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
	_mon._piece("giant_head", Transform3D(Basis.from_euler(Vector3(0.12, 0.3, 0.2)).scaled(Vector3.ONE * 11.0), hp + Vector3(0, 1.9, 0)), Monuments.stone_material(true))
	# A great hand reaching out of the sand, one finger lost.
	await Pace.rest("site: colossus")
	_mon._piece("giant_hand", Transform3D(Basis.from_euler(Vector3(-0.16, -0.5, 0.12)).scaled(Vector3.ONE * 6.2), Vector3(22.0, _ground(22.0, -6.0) + 4.4, -6.0)), Monuments.stone_material())
	# His sword, driven into a dune to half its length.
	await Pace.rest("site: colossus")
	_mon._piece("giant_sword", Transform3D(Basis.from_euler(Vector3(0.12, 0.4, -0.18)).scaled_local(Vector3(7.5, 7.5, 9.0)), Vector3(-20.0, _ground(-20.0, 8.0) - 3.5, 8.0)), Monuments.iron_material(Color(0.72, 0.60, 0.46)))
	# travellers have tied their colours to it, year on year, and left what they could spare
	for k in 9:
		var a := k * 0.7
		var tie := Vector3(-20.0, _ground(-20.0, 8.0) + 1.2 + (k % 3) * 0.55, 8.0) + Vector3(cos(a), 0, sin(a)) * 0.8
		var long := rng.randf_range(1.0, 2.4)
		J.cloth(tm, 2, 6, ["cloth_rust", "cloth_oat", "cloth_blue", "cloth_wine"][k % 4], 0, Vector2(0.28, long), func(u: float, v: float) -> Vector3:
			return tie + Vector3((u - 0.5) * 0.28 + v * long * 0.55, -v * long * (0.55 + 0.2 * v), 0.16 * sin(v * 5.0 + k)))
	for k in 14:
		var a := rng.randf() * TAU
		var q := Vector3(-20.0, 0, 8.0) + Vector3(cos(a), 0, sin(a)) * rng.randf_range(2.6, 4.6)
		q.y = _ground(q.x, q.z) + 1.0
		_rock(q, Vector3(0.24, 0.16, 0.2) * rng.randf_range(0.6, 1.5), "sandstone_smooth")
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
	_lights.append([hp + Vector3(0, 18.0, -10.0), Color(1.0, 0.80, 0.56), 12.0])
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
		_crystal(p, Vector3(rng.randf_range(-0.3, 0.3), 1.0, rng.randf_range(-0.3, 0.3)), rng.randf_range(0.5, 1.1), rng.randf_range(2.5, 8.0), "ice_block")
		for j in 3:      # never one alone: smaller ones crowd its foot
			var b := rng.randf() * TAU
			var side := Vector3(cos(b), 0, sin(b))
			var l := rng.randf_range(0.8, 3.0)
			_crystal(p + side * rng.randf_range(0.7, 1.5), Vector3.UP + side * rng.randf_range(0.2, 0.8), l * 0.13, l, "ice_block")
	var sp := Vector3(0, g, 6.0)
	tm.cyl(sp, 4.0, 0.6, "floor_frost", 16)
	var ice := {"base_color": Color(0.66, 0.68, 0.71), "groove_color": Color(0.18, 0.22, 0.32), "pigment_color": Color(0.25, 0.4, 0.75), "pigment_amount": 0.3,
			"moss_amount": 0.0, "lichen_amount": 0.15, "cover_amount": 0.8, "cover_color": Color(0.93, 0.96, 1.0), "crack_amount": 0.5, "wear": 0.4}
	var rime := Hewn.stone("rime", ice.merged({"style": 3}))
	var rune := Hewn.stone("rune", ice.merged({"style": 1, "panel_size": Vector2(1.5, 2.1), "border": 0.13, "motifs": Vector3i(6, 3, 0), "plain_panels": 0.0,
			"glow_color": Color(0.66, 0.84, 0.92), "glow_energy": 0.8}))
	for k in 4:
		await Pace.rest("site: frozen_falls")
		var a := TAU * k / 4.0 + PI * 0.25
		var p := sp + Vector3(cos(a) * 3.0, 0, sin(a) * 3.0)
		var tilt := Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), -a, rng.randf_range(-0.05, 0.05)))
		await Hewn.pillar(root, Transform3D(tilt, p + Vector3(0, 0.5, 0)), 1.0, [4.2, 3.6, 4.2, 2.1][k], rune, rime, k * 9.0)
		var ps := BoxShape3D.new()
		ps.size = Vector3(1.2, 4.6, 1.2)
		tm.add_shape(ps, Transform3D(tilt, p + Vector3(0, 2.6, 0)))
	_lights.append([sp + Vector3(0, 3.0, 0), Color(0.74, 0.88, 0.96), 14.0])


# --- The Giant's Stair -----------------------------------------------------

func _giants_stair() -> void:
	# Basalt columns rising in steps toward the back (local +Z), falling away
	# at the sides into broken stumps.
	var g := _ground(0, 0)
	var lie := FastNoiseLite.new()
	lie.seed = rng.randi()
	lie.frequency = 0.07
	var summit := -INF
	var columns := [BeyondRocks.Shell.new(), BeyondRocks.Shell.new()]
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
			# split into drums, corners chipped, the head broken off askew
			var r := rng.randf_range(1.84, 2.0)
			var turn := PI / 6.0 + rng.randfn(0.0, 0.03)
			var cell := PackedVector2Array()
			for c in 6:
				cell.append(Vector2.from_angle(turn + (c + rng.randf_range(-0.07, 0.07)) * TAU / 6.0) * r * rng.randf_range(0.95, 1.03))
			var stand := Transform3D(Basis.from_euler(Vector3(rng.randfn(0.0, 0.008), 0, rng.randfn(0.0, 0.008))), Vector3(p.x, gy - 2.0, p.z))
			BeyondRocks._column(columns[0 if iz < 2 else 1], rng, cell, stand, -1.5, h + 2.0)
			var sh := CylinderShape3D.new()
			sh.radius = 1.7
			sh.height = h + 2.0
			tm.add_shape(sh, Transform3D(Basis(), Vector3(p.x, gy - 2.0 + (h + 2.0) * 0.5, p.z)))
	for c: BeyondRocks.Shell in columns:
		await Pace.rest("site: giants_stair")
		var stair := MeshInstance3D.new()
		stair.name = "Columns"
		stair.mesh = c.commit(BeyondRocks.material("basalt_bare"), true)
		root.add_child(stair)
	# earth has blown into the steps: fern, heather and a few bent trees hold on up there
	var green := []
	for k in 40:
		var ix := rng.randi_range(-7, 7)
		var iz := rng.randi_range(-4, 7)
		var p := Vector3(ix * 3.4 + (iz % 2) * 1.7, 0, iz * 2.95)
		if p.length() > 19.0 or Vector2(p.x, p.z - 16.0).length() < 7.5:
			continue
		p.y = g + (iz + 5) * 1.6 - 0.15
		if k % 7 == 0:
			green.append(["pine", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(0.42, 0.30, 0.42)), p), Color(0.22, 0.30, 0.19)])
		else:
			green.append(["fern" if k % 3 else "flower_shrub", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 1.0)), p), Color(0.33, 0.40, 0.20)])
	await TownProps.grow(root, green)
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
	# Real cottages from the town's own builder (rooms, doors, thatch, ivy),
	# each set on a footing of hewn stone that follows the slope. The fourth
	# lost its roof: bare walls, fallen rafters, thatch heaped inside.
	var spots := [Vector3(-12, 0, -6), Vector3(10, 0, -10), Vector3(-6, 0, 12), Vector3(14, 0, 8)]
	var walls := ["plaster", "plaster_ochre", "plaster_sage", "plaster_rose"]
	var roofs := ["thatch", "thatch", "shingle_moss", "thatch"]
	var paths := []
	for i in spots.size():
		await Pace.rest("site: hamlet")
		var p: Vector3 = spots[i]
		var yaw := rng.randf_range(-30, 30) + i * 90.0
		var w := 7.0 + rng.randf_range(-0.4, 0.8)
		var d := 5.6 + rng.randf_range(0.0, 0.8)
		var lo := 1e9
		var hi := -1e9
		var basis := Basis(Vector3.UP, deg_to_rad(yaw))
		for c in 9:
			var o := basis * Vector3((c % 3 - 1) * (w * 0.5 + 0.4), 0, (c / 3 - 1) * (d * 0.5 + 0.4))
			var g := _ground(p.x + o.x, p.z + o.z)
			lo = minf(lo, g)
			hi = maxf(hi, g)
		p.y = hi + 0.12
		# trodden from the door to the well; hardly any more from the fallen one
		var out := _flat2(p + basis * Vector3(0, 0, d * 0.5 + 1.4))
		var far := _flat2(p + basis * Vector3(0, 0, d * 0.5 + 4.2))
		var well := Vector2(2.0, 0.0) + (far - Vector2(2.0, 0.0)).normalized() * 2.4
		paths.append([PackedVector2Array([out, far, far.lerp(well, 0.5) + (well - far).orthogonal().normalized() * 0.9, well]), 0.3 if i == 1 else 0.62])
		if i == 1:
			_ruined_cottage(p, yaw, w, d, walls[i], lo)
			continue
		_footing(p, yaw, w + 0.5, d + 0.5, p.y - lo + 0.35)
		await TownBuilding.build(root, {"name": "Cottage%d" % i, "pos": p, "yaw": yaw, "w": w, "d": d,
			"floors": 1 if i != 2 else 2, "kind": "home", "wall": walls[i], "upper": "plaster", "roof": roofs[i],
			"ivy": i == 3, "flowers": i == 3, "porch": i == 0, "chimney": true, "door_x": rng.randf_range(-1.0, 1.0),
			"seed": 7100 + i, "title": ""})
		# steps down from the door to the grass
		var door := p + basis * Vector3(0, 0, d * 0.5 + 0.9)
		var drop := p.y - _ground(door.x, door.z)
		_steps(door, yaw, drop)
	# round the well, on to the mill, past it and out to the trail
	var ring := PackedVector2Array()
	for k in 11:
		ring.append(Vector2(2.0, 0.0) + Vector2.from_angle(TAU * k / 10.0) * 2.6)
	paths.append([ring, 0.7])
	paths.append([PackedVector2Array([Vector2(2.2, -2.6), Vector2(3.4, -8.0), Vector2(2.6, -13.5), Vector2(5.8, -18.0), Vector2(7.0, -23.0), Vector2(5.0, -29.0), Vector2(1.0, -35.0), Vector2(0, -40.0)]), 0.66])
	paths.append([PackedVector2Array([Vector2(2.6, -13.5), Vector2(0.6, -16.6)]), 0.6])
	root.set_meta("paths", paths)
	await _windmill(Vector3(0, 0, -22.0))
	await Pace.rest("site: hamlet")
	_hamlet_fence()
	TownProps.well(tm, Vector3(2.0, 0.0, 0.0), func(x: float, z: float) -> float: return _ground(x, z))
	# a farmyard left as it was: hay, sacks, barrels, a spare wheel, a cart
	var yard := RandomNumberGenerator.new()
	yard.seed = 4417
	for spot: Array in [[Vector3(5.5, 0, -19.5), "hay"], [Vector3(-5.2, 0, -18.0), "sacks"], [Vector3(-16.5, 0, 1.0), "barrels"],
			[Vector3(7.0, 0, 3.5), "crates"], [Vector3(-2.0, 0, 6.0), "wheel"]]:
		var at: Vector3 = spot[0]
		at.y = _ground(at.x, at.z) - 0.04
		match spot[1]:
			"hay": _haystack(at, yard)
			"sacks": TownDetails.sacks(tm, at, yard)
			"barrels": TownDetails.barrels(tm, at, Vector3(0.2, 0, 1).normalized(), yard)
			"crates": TownDetails.crates(tm, at, yard)
			"wheel": _cart(at, 32.0)


## Hewn stone under a cottage, from below the lowest ground up to its floor.
func _footing(top: Vector3, yaw: float, w: float, d: float, h: float) -> void:
	tm.push_at(top, yaw)
	TownMesh.Stones.courses(tm, Vector3(0, -h, 0), Vector3(w, h, d), "stone_warm_cut", rng, 0.42, 0.0, 3)
	var s := BoxShape3D.new()
	s.size = Vector3(w, h, d)
	tm.add_shape(s, Transform3D(Basis(), Vector3(0, -h * 0.5, 0)))
	tm.pop()


## Worn stone steps from a raised doorway down to the ground, with a ramp to walk.
func _steps(door: Vector3, yaw: float, drop: float) -> void:
	if drop < 0.12:
		return
	var n := int(ceil(drop / 0.24))
	var rise := drop / n
	tm.push_at(door - Vector3(0, drop, 0), yaw)
	for k in n:
		var top := drop - k * rise
		TownMesh.Stones.block(tm, Vector3(rng.randf_range(-0.05, 0.05), top * 0.5 - 0.12, -0.3 + k * 0.42 - 0.1),
			Vector3(1.75 + k * 0.12 + rng.randf_range(-0.1, 0.1), top + 0.24, 0.5), "stone_warm_cut", Vector3(0, rng.randfn(0, 2.0), 0), 3)
	var run := n * 0.42 + 0.2
	var ramp := BoxShape3D.new()
	ramp.size = Vector3(2.0, 0.2, sqrt(run * run + drop * drop))
	tm.add_shape(ramp, Transform3D(Basis(Vector3.RIGHT, atan2(drop, run)), Vector3(0, drop * 0.5 - 0.1, -0.3 + run * 0.5 - 0.2)))
	tm.pop()


## Four walls of laid stone, gable ends broken, the roof fallen in.
func _ruined_cottage(p: Vector3, yaw: float, w: float, d: float, wall: String, lo: float) -> void:
	var h := p.y - lo + 0.3
	_footing(p, yaw, w + 0.4, d + 0.4, h)
	tm.push_at(p, yaw)
	var hw := w * 0.5
	var hd := d * 0.5
	# front wall with its doorway, side walls, the back stepped down where it broke
	for side: Array in [[Vector3(-hw * 0.5 - 0.55, 0, hd), Vector3(hw - 1.1, 3.6, 0.5), 0.0, 0.25],
			[Vector3(hw * 0.5 + 0.55, 0, hd), Vector3(hw - 1.1, 2.9, 0.5), 0.0, 0.5],
			[Vector3(0, 0, -hd), Vector3(w, 2.4, 0.5), 0.0, 0.6],
			[Vector3(-hw, 0, 0), Vector3(d - 0.5, 3.8, 0.5), 90.0, 0.3],
			[Vector3(hw, 0, 0), Vector3(d - 0.5, 1.9, 0.5), 90.0, 0.7]]:
		tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(side[2])), side[0]))
		TownMesh.Stones.courses(tm, Vector3.ZERO, side[1], "stone_warm_cut", rng, 0.38, side[3], 3)
		var s := BoxShape3D.new()
		s.size = side[1]
		tm.add_shape(s, Transform3D(Basis(), Vector3(0, (side[1] as Vector3).y * 0.5, 0)))
		tm.pop()
	# the left gable still stands in part
	tm.push(Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-hw, 3.8, 0)))
	TownMesh.Stones.courses(tm, Vector3(-0.6, 0, 0), Vector3(2.4, 1.3, 0.5), "stone_warm_cut", rng, 0.36, 0.8, 3)
	tm.pop()
	# lintel, the door's oak frame
	tm.box(Vector3(0, 2.75, hd + 0.02), Vector3(1.6, 0.3, 0.55), "timber", Vector3(0, 0, 2.5), false)
	# rafters: one still spans the walls, the others hang or lie where they fell
	tm.tube([Vector3(-hw - 0.3, 3.75, -0.4), Vector3(0, 4.9, -0.35), Vector3(hw * 0.6, 4.2, -0.3)], [0.13, 0.12, 0.1], "log", 6)
	tm.tube([Vector3(-hw + 0.3, 3.7, 1.4), Vector3(-0.5, 1.6, 1.0), Vector3(0.6, 0.15, 0.7)], [0.12, 0.12, 0.1], "log", 6)
	tm.tube([Vector3(hw - 0.2, 1.9, -1.6), Vector3(1.0, 0.25, -1.2)], [0.12, 0.1], "log", 6)
	tm.tube([Vector3(-1.8, 0.12, -1.9), Vector3(1.4, 0.16, 0.4)], [0.11, 0.1], "log", 6)
	tm.tube([Vector3(-hw + 0.4, 3.6, -1.6), Vector3(-hw + 1.4, 2.2, -2.0), Vector3(-hw + 2.0, 0.2, -2.1)], [0.1, 0.1, 0.09], "log", 6)
	# the thatch that came down with them, rotted into heaps
	for k in 5:
		var c := Vector3(rng.randf_range(-hw + 1.2, hw - 1.2), 0.1, rng.randf_range(-hd + 1.0, hd - 1.2))
		tm.blob(c, Vector3(rng.randf_range(0.8, 1.4), rng.randf_range(0.3, 0.5), rng.randf_range(0.6, 1.0)), "thatch", 9, 4)
	# a nettle-grown hearth and a cracked pot in the corner
	tm.pot("jar", Vector3(-hw + 0.8, 0.0, -hd + 0.8), 77, 1.0, {}, 20.0, Vector3(14, 0, 0))
	tm.pop()


## A stone tower mill: a footing ring, a tapering tower with a door and
## little windows, a gallery, a thatched cap with a tail pole, and four
## lattice sails (two clothed, two bare) that still turn.
func _windmill(at: Vector3) -> void:
	var mp := at
	mp.y = _ground(mp.x, mp.z)
	var lo := mp.y
	for k in 12:
		lo = minf(lo, _ground(mp.x + cos(TAU * k / 12.0) * 4.8, mp.z + sin(TAU * k / 12.0) * 4.8))
	var base := mp.y - lo + 0.4
	# footing: two courses of big blocks round the foot
	tm.push_at(mp, 0.0)
	var n := 18
	for c in 2:
		var r := 4.55 - c * 0.2
		var y0 := -base + c * (base + 0.45) / 2.0
		var hgt := (base + 0.45) / 2.0
		for k in n:
			var a := TAU * (k + 0.5 * c + rng.randf_range(-0.05, 0.05)) / n
			tm.push(Transform3D(Basis(Vector3.UP, PI * 0.5 - a), Vector3.ZERO))
			TownMesh.Stones.block(tm, Vector3(0, y0 + hgt * 0.5, r - 0.35), Vector3(TAU * r / n - 0.04, hgt - 0.02, 0.8), "stone_big_cut",
				Vector3(rng.randfn(0, 0.6), rng.randfn(0, 1.0), rng.randfn(0, 0.5)), 3)
			tm.pop()
	tm.pop()
	# the tower: rubble stone under lime, drawn in toward the top
	var top := 12.6
	tm.lathe(mp + Vector3(0, 0.4, 0), [Vector2(0, 0), Vector2(4.05, 0), Vector2(3.86, 3.0), Vector2(3.5, 8.0), Vector2(3.15, top), Vector2(0, top)], 20, "stone_warm", Vector3.ZERO, true)
	var tr := func(y: float) -> float: return lerpf(4.05, 3.15, clampf(y / top, 0.0, 1.0))
	# door: oak frame, planked leaf, a worn sill stone
	tm.push_at(mp + Vector3(0, 0.4, 0), 180.0)
	var rf: float = tr.call(0.0)
	tm.box(Vector3(0, 1.25, rf - 0.02), Vector3(1.35, 2.5, 0.25), "void", Vector3.ZERO, false)
	tm.box(Vector3(-0.78, 1.3, rf + 0.04), Vector3(0.22, 2.7, 0.3), "timber", Vector3(0, 0, 1.0), false)
	tm.box(Vector3(0.78, 1.3, rf + 0.04), Vector3(0.22, 2.7, 0.3), "timber", Vector3(0, 0, -0.8), false)
	tm.box(Vector3(0, 2.68, rf + 0.05), Vector3(1.9, 0.26, 0.32), "timber", Vector3(0, 0, 1.5), false)
	tm.box(Vector3(0.42, 1.2, rf + 0.35), Vector3(0.06, 2.35, 0.95), "boards_grey", Vector3(0, -62, 0), false)   # leaf hanging open
	TownMesh.Stones.block(tm, Vector3(0, -0.12, rf + 0.35), Vector3(1.9, 0.3, 0.8), "stone_warm_cut", Vector3(0, 2, 0), 3)
	tm.pop()
	# small deep windows up the tower, each with a timber lintel
	for wv: Array in [[3.6, 40.0], [6.4, 200.0], [9.2, 110.0], [10.4, 300.0]]:
		var y: float = wv[0]
		var r: float = tr.call(y)
		tm.push_at(mp + Vector3(0, 0.4, 0), wv[1])
		tm.box(Vector3(0, y, r - 0.1), Vector3(0.6, 0.9, 0.3), "void", Vector3.ZERO, false)
		tm.box(Vector3(0, y + 0.55, r + 0.02), Vector3(0.95, 0.18, 0.28), "timber", Vector3.ZERO, false)
		TownMesh.Stones.block(tm, Vector3(0, y - 0.52, r + 0.02), Vector3(0.9, 0.16, 0.34), "stone_warm_cut", Vector3.ZERO, 2)
		tm.pop()
	# gallery: a ring of brackets and boards round the tower near the top
	var gy := mp.y + 0.4 + 8.6
	var gr: float = tr.call(8.6)
	for k in 16:
		var a := TAU * k / 16.0
		var dir := Vector3(cos(a), 0, sin(a))
		tm.tube([mp + dir * (gr - 0.1) + Vector3(0, gy - 1.2, 0), mp + dir * (gr + 1.1) + Vector3(0, gy - 0.05, 0)], [0.07, 0.06], "timber", 5)
		tm.box(mp + dir * (gr + 0.6) + Vector3(0, gy, 0), Vector3(TAU * (gr + 0.6) / 16.0 + 0.1, 0.09, 1.25), "boards_grey",
			Vector3(rng.randf_range(-1.5, 1.5), 90.0 - rad_to_deg(a), 0), false)
		var post := mp + dir * (gr + 1.15) + Vector3(0, gy, 0)
		var nxt := mp + Vector3(cos(a + TAU / 16.0), 0, sin(a + TAU / 16.0)) * (gr + 1.15) + Vector3(0, gy, 0)
		tm.tube([post, post + Vector3(0, 1.0, 0)], [0.05, 0.045], "timber", 5)
		if k != 5:
			tm.tube([post + Vector3(0, 0.95, 0), (post + nxt) * 0.5 + Vector3(0, 0.92, 0), nxt + Vector3(0, 0.95, 0)], [0.04, 0.04, 0.04], "timber", 5)
	# the cap: a thatched hood on a timber curb, a finial, and the tail pole that turns it
	var cap := mp + Vector3(0, 0.4 + top, 0)
	tm.cyl(cap - Vector3(0, 0.15, 0), 3.35, 0.35, "timber", 20)
	tm.cone_roof(cap + Vector3(0, 0.15, 0), 3.0, 4.6, "thatch", 16, Vector3(0.0, 0.0, 0.25), 0.45)
	tm.tube([cap + Vector3(0, 4.5, 0.25), cap + Vector3(0, 5.3, 0.3), cap + Vector3(0.05, 5.8, 0.3)], [0.09, 0.06, 0.03], "iron", 6)
	tm.blob(cap + Vector3(0.05, 5.45, 0.3), Vector3(0.16, 0.16, 0.16), "iron", 6, 4)
	tm.tube([cap + Vector3(0, 0.6, 2.9), cap + Vector3(0.2, -3.0, 6.0), cap + Vector3(0.35, -top + 0.4 + (mp.y - _ground(mp.x, mp.z + 9.5)) + 1.2, 9.4)], [0.16, 0.14, 0.12], "log", 7)
	for sgn: float in [-1.0, 1.0]:
		tm.tube([cap + Vector3(sgn * 1.4, 0.2, 2.6), cap + Vector3(0.1, -1.6, 5.0)], [0.08, 0.07], "log", 5)
	tm.cyl(cap + Vector3(0, 0.6, -3.3), 0.32, 1.8, "timber", 10)   # the windshaft's bearing block
	# The sails, on their own turning node.
	var sails := Node3D.new()
	sails.name = "Sails"
	sails.position = cap + Vector3(0, 0.9, -3.9)
	root.add_child(sails)
	var st := TownMesh.new()
	var srng := RandomNumberGenerator.new()
	srng.seed = 31
	for k in 4:
		await Pace.rest("site: hamlet")
		st.push(Transform3D(Basis(Vector3.BACK, TAU * k / 4.0 + 0.12), Vector3.ZERO))
		# the stock: one long tapering timber through the hub
		st.tube([Vector3(0, 0.2, 0), Vector3(0.02, 4.0, 0.0), Vector3(0.0, 10.2, 0.05)], [0.22, 0.17, 0.11], "timber", 6)
		# the whips and the lattice of bars
		st.tube([Vector3(0.28, 1.6, -0.02), Vector3(0.3, 10.0, 0.02)], [0.06, 0.05], "timber", 4)
		st.tube([Vector3(1.75, 2.3, -0.02), Vector3(1.85, 10.0, 0.04)], [0.06, 0.05], "timber", 4)
		st.tube([Vector3(-0.5, 2.3, -0.02), Vector3(-0.55, 10.0, 0.04)], [0.05, 0.045], "timber", 4)
		var y := 2.3
		while y < 10.05:
			st.tube([Vector3(-0.55, y, -0.04), Vector3(1.88, y + 0.02, -0.04)], [0.035, 0.035], "timber", 4)
			y += 0.62
		if k % 2 == 0:
			# canvas spread on the lattice, bellied by the wind, frayed at the tip
			var nu := 4
			var nv := 8
			for i in nu:
				for j in nv:
					var corners := []
					for c: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
						var u: float = float(c[0]) / nu
						var v: float = float(c[1]) / nv
						var x := lerpf(0.32, 1.78, u)
						var yy := lerpf(2.4, 9.6 - (0.9 if u > 0.7 else 0.0) * v * v, v)
						corners.append(Vector3(x, yy, 0.1 + sin(u * PI) * sin(v * PI) * 0.22 + srng.randf_range(-0.01, 0.01)))
					st.quad(corners[0], corners[1], corners[2], corners[3], "sackcloth")
					st.quad(corners[3], corners[2], corners[1], corners[0], "sackcloth")
		else:
			# canvas furled along the whip, tied off
			var pts := []
			var rad := []
			for j in 7:
				pts.append(Vector3(1.6 - j * 0.02, 2.5 + j * 1.15, -0.12))
				rad.append(0.13 + 0.04 * sin(j * 1.7))
			st.tube(pts, rad, "sackcloth", 6)
		st.pop()
	st.blob(Vector3.ZERO, Vector3(0.55, 0.55, 0.45), "timber", 8, 4)
	st.lathe(Vector3(0, 0, -0.3), [Vector2(0, 0), Vector2(0.3, 0), Vector2(0.3, 0.7), Vector2(0, 0.75)], 10, "iron", Vector3.ZERO)
	BeyondMats.commit(st, sails, "SailMesh", true)
	var tw := sails.create_tween() if sails.is_inside_tree() else null
	if tw:
		tw.set_loops()
		tw.tween_property(sails, "rotation:z", -TAU, 18.0).as_relative()
	# a cart left by the mill door
	_cart(mp + Vector3(3.5, 0, 6.0) + Vector3(0, _ground(mp.x + 3.5, mp.z + 6.0) - mp.y, 0), -20.0)


## A haystack: a domed rick of straw on a few poles, raked rough.
func _haystack(at: Vector3, r: RandomNumberGenerator) -> void:
	var prof := [Vector2(0, 0), Vector2(1.5, 0)]
	for k in range(1, 7):
		var t := float(k) / 6.0
		prof.append(Vector2(1.5 * sqrt(1.0 - t * t * 0.96) * (1.0 + 0.04 * sin(k * 2.3)), 2.6 * t))
	prof.append(Vector2(0, 2.65))
	tm.lathe(at, prof, 14, "straw", Vector3(0.05, 0, 0.03), true)
	# forked up in layers, every one hanging ragged over the last
	for j in 11:
		var t := j / 11.0
		var y := 2.6 * t
		var rad := 1.5 * sqrt(1.0 - t * t * 0.96)
		var n := int(maxf(rad * 15.0, 9.0))
		var hem := []
		for k in n:
			hem.append([r.randf_range(-0.16, 0.03), r.randf_range(0.05, 0.13)])
		for k in n:
			var q := []
			for e: Array in [[k, 0], [k + 1, 0], [k + 1, 1], [k, 1]]:
				var a := (float(e[0]) + (j % 2) * 0.5) * TAU / n
				var h: Array = hem[int(e[0]) % n]
				var rr: float = rad + float(h[1]) if e[1] == 0 else 1.5 * sqrt(maxf(1.0 - pow(t + 0.13, 2.0) * 0.96, 0.02)) + 0.02
				q.append(at + Vector3(cos(a) * rr, y + (float(h[0]) if e[1] == 0 else 0.34), sin(a) * rr) + Vector3(0.05, 0, 0.03) * t)
			var o: Vector3 = (((q[0] as Vector3) + q[1]) * 0.5 - at) * Vector3(1, 0, 1)
			var nn: Vector3 = (o.normalized() + Vector3(0, 0.45 + t, 0)).normalized()
			tm.quad(q[0], q[1], q[2], q[3], "straw", [Vector2(k * 0.4, y), Vector2(k * 0.4 + 0.4, y), Vector2(k * 0.4 + 0.4, y + 0.34), Vector2(k * 0.4, y + 0.34)], [nn, nn, nn, nn])
	tm.tube([at + Vector3(0.1, 2.3, 0), at + Vector3(0.15, 3.3, 0.05)], [0.05, 0.04], "log", 5)
	for k in 6:
		var a := r.randf() * TAU
		var p := at + Vector3(cos(a), 0, sin(a)) * r.randf_range(1.5, 2.4)
		tm.blob(p + Vector3(0, 0.06, 0), Vector3(r.randf_range(0.3, 0.6), 0.1, r.randf_range(0.2, 0.4)), "straw", 6, 3)
	TownDetails.hay(tm, at + Vector3(2.4, 0, -0.8), Vector3(0, 0, 1), r)


## A two-wheeled farm cart, shafts down on the grass.
func _cart(at: Vector3, yaw: float) -> void:
	var maker = load("res://scripts/beyond/trail_pieces.gd").new()
	maker.tm = tm
	maker.fine = tm
	maker.rng = rng
	maker.cart(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)) * Basis(Vector3.RIGHT, -0.16), at))      # tipped forward on its shafts
	TownDetails.sacks(tm, at + Vector3(0, 0.78, 0) + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0, 0.05, 0.4), rng)


## Split-rail fencing round the hamlet: crooked posts, sagging rails, some
## fallen, a gate left open.
func _hamlet_fence() -> void:
	var count := 22
	var posts := []
	for k in count:
		var a := TAU * k / count
		var r := 26.0 + sin(a * 3.0 + 1.0) * 1.6
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		p.y = _ground(p.x, p.z)
		posts.append(p)
	for k in count:
		var p: Vector3 = posts[k]
		if k % 9 == 4:
			continue      # the gateway
		var lean := Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
		tm.tube([p - Vector3(0, 0.3, 0), p + Vector3(0, 0.7, 0) + lean * 0.6, p + Vector3(0, 1.3, 0) + lean], [0.1, 0.085, 0.07], "log", 5)
		var q: Vector3 = posts[(k + 1) % count]
		if (k + 1) % 9 == 4:
			continue
		var bad := rng.randf()
		for hy: float in [0.55, 1.05]:
			if bad < 0.15 and hy > 1.0:
				# this rail came down: one end still on the post, the other in the grass
				tm.tube([p + Vector3(0, 0.5, 0) + lean * 0.4, q.lerp(p, 0.1) + Vector3(0, 0.08, 0)], [0.06, 0.055], "log", 5)
				continue
			var mid := (p + q) * 0.5 + Vector3(0, hy - rng.randf_range(0.05, 0.14), 0)
			tm.tube([p + Vector3(0, hy, 0) + lean * hy / 1.3, mid, q + Vector3(0, hy + rng.randf_range(-0.04, 0.04), 0)], [0.055, 0.06, 0.055], "log", 5)
		var s := BoxShape3D.new()
		s.size = Vector3(0.2, 1.2, p.distance_to(q))
		var dlt := q - p
		tm.add_shape(s, Transform3D(Basis(Vector3.UP, atan2(dlt.x, dlt.z)), (p + q) * 0.5 + Vector3(0, 0.6, 0)))


class TownMeshHelpers:
	static func box_shape(size: Vector3) -> BoxShape3D:
		var s := BoxShape3D.new()
		s.size = size
		return s
