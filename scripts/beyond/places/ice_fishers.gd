extends "res://scripts/beyond/places/stead.gd"
## The Breathing Ice: tents of skin on whale ribs round five holes that never freeze.
## The fishers have left their lines in. One of them is taut.

const HOLES := [Vector2(0.5, 5.0), Vector2(-5.2, 9.5), Vector2(6.8, 8.8), Vector2(2.0, 13.5), Vector2(-9.5, 3.5)]
const HOLE := preload("res://art/shaders/ice_hole.gdshader")

var _taut: MeshInstance3D
var _water: ShaderMaterial
var _pull := -1.0
var _spot := Vector3.ZERO


func tint() -> Dictionary:
	return {"stone_a": Color(0.72, 0.80, 0.86), "stone_b": Color(0.52, 0.66, 0.76), "stone_c": Color(0.84, 0.89, 0.92), "moss_color": Color(0.93, 0.95, 0.97)}


func draw() -> void:
	var tents := [[Vector2(-1.5, -6.0), 8.0, 1.0, "leather"], [Vector2(-10.5, -4.0), 48.0, 0.78, "fur_pale"], [Vector2(8.5, -3.0), -38.0, 0.85, "fur"]]
	for q: Array in tents:
		var home: bool = q[2] == 1.0
		var p := k._at(q[0].x, q[0].y, 0.0)
		p.y = k._span(p, 5, 6, q[1]).x - 0.05
		k.into(p, q[1])
		var s: float = q[2]
		var rows := []
		for i in 5:
			var t := i / 4.0
			rows.append([lerpf(-3.6, 3.4, t) * s, (2.5 + 0.35 * sin(t * PI)) * s, (2.7 + 0.75 * sin(t * PI * 0.9 + 0.25)) * s])
		k.hide_over(rows, {"skin": q[3], "lining": "leather_dark", "over": 1.5 * s, "r": 0.12 * s})
		k.hide_end(rows[-1], 1.0, [0.62, 1.9 * minf(1.0, s * 1.1), 0.8 if home else 0.0], q[3], "" if home else "ancient_dark")
		k.hide_end(rows[0], -1.0, [0.02, 0.05, 1.0], q[3], "")
		if home:      # one is still lived in: furs, a stone lamp, a carving begun
			k.tm.box(Vector3(0, 0.02, -0.1), Vector3(4.5, 0.14, 6.8), "fur_dark", Vector3.ZERO, false)
			for i in 3:
				Kit.TownWares.pelt(k.fine, Vector3([-1.2, 1.2, 0.1][i], 0.13, [-1.2, -1.0, -2.6][i]), [10.0, -14.0, 85.0][i], ["fur", "fur_pale", "fur"][i], 1.15)
			Kit.TownWares.bedroll(k.fine, Vector3(1.3, 0.14, -2.2), 80.0, "cloth_slate")
			Kit.Stones.block(k.tm, Vector3(0, 0.22, 0.4), Vector3(0.7, 0.3, 0.5), "stone_dark_cut", Vector3.ZERO, 3)
			k.tm.flame(Vector3(0, 0.38, 0.4), 0.35, 0.40)
			k.lights.append([k.here(Vector3(0, 1.3, 0.4)), Color(1.0, 0.62, 0.32), 5.5, 2.4])
			TownFurniture.crate(k.fine, Vector3(-1.5, 0.1, 1.4), 0.6, 20.0)
			Kit.TownWares.boots(k.fine, Vector3(-0.9, 0.12, 2.3), 170.0)
			k.dry_fish(Vector3(0.7, 2.6, -0.5), 0.5)
			k.dry_fish(Vector3(0.95, 2.6, -0.1), 0.45)
		else:
			k._box_shape(Vector3(0, 1.0, 0), Vector3(4.0, 2.0, 6.6) * s, "wood")
		# held down: ropes to blocks of ice, a smoke hole gone black
		for sx: float in [-1.0, 1.0]:
			for z: float in [-2.2, 0.4, 2.7]:
				var peg := Vector3(sx * 4.3 * s, 0.25, z * s * 1.15)
				k.rope(Vector3(sx * 1.7 * s, 2.5 * s, z * s), peg, 0.06, 0.022)
				var w := k.here(peg)
				k.stones.put("round", k._at(w.x, w.z, 0.12), Vector3(0.75, 0.6, 0.65), Kit.Loose.turned(0, z * 70.0, 0), 0.6, 0.2)
		k.fine.lathe(Vector3(0, 3.35 * s, -0.6), [Vector2(0.38, 0), Vector2(0.24, 0.22), Vector2(0.0, 0.18)], 9, "coal")
		k.out()
	for i in HOLES.size():
		var c: Vector2 = HOLES[i]
		var r := 1.55 if i == 0 else 0.95
		for j in 16 if i == 0 else 11:      # cut blocks, thrown out all round, wet and frozen again
			var a := TAU * j / (16.0 if i == 0 else 11.0) + rng.randf() * 0.2
			var rr := r + 0.30 + rng.randf() * 0.35
			var size := Vector3(rng.randf_range(0.5, 0.95), rng.randf_range(0.35, 0.6), rng.randf_range(0.45, 0.8))
			k.stones.put("field", k._at(c.x + cos(a) * rr, c.y + sin(a) * rr, 0.10), size, Kit.Loose.turned(rng.randfn(0, 9), -rad_to_deg(a) + rng.randfn(0, 14), rng.randfn(0, 9)), 0.55, 0.1, 0.4)
		if i == 0:
			continue
		# a rod over the hole, wedged under a slab, and somebody's seat
		var b := k._at(c.x - 1.9, c.y, 0.0)
		k.pole(b + Vector3(-0.5, 0.15, 0), Vector3(c.x + 0.1, b.y + 1.5, c.y), 0.045, 0.02, "pole_grey", null, 6, 0.05)
		k.rope(Vector3(c.x + 0.1, b.y + 1.5, c.y), Vector3(c.x + 0.05, k._g(c.x, c.y) + 0.1, c.y), 0.0, 0.007)
		k.stones.put("flat", b + Vector3(-0.4, 0.28, 0), Vector3(0.8, 0.25, 0.6), Kit.Loose.turned(5, 30, 0), 0.6, 0.2)
		TownFurniture.crate(k.fine, k._at(c.x - 0.4, c.y - 2.3, 0.0), 0.45, i * 33.0)
		Kit.TownWares.bucket(k.fine, k._at(c.x - 1.3, c.y - 2.0, 0.0), true)
		if i % 2:
			Kit.TownWares.pelt(k.fine, k._at(c.x - 0.4, c.y - 2.3, 0.47), i * 40.0, "fur", 0.6)
	# the great line: a gallows of ribs over the big hole, a drum of rope, the brake just holding
	var g := k._at(HOLES[0].x, HOLES[0].y, 0.0)
	for sx: float in [-1.0, 1.0]:
		var pts := []
		for j in 8:
			var t := j / 7.0
			pts.append(g + Vector3(sx * (2.5 * cos(t * PI * 0.5) - 0.05), 4.9 * sin(t * PI * 0.5) - 0.4 * (1.0 - t), 0.12 * sx))
		k.tm.tube(pts, [0.24, 0.23, 0.22, 0.20, 0.18, 0.16, 0.13, 0.08], "old_bone", 9)
		k.pole_shape(pts[0], pts[3], 0.25)
	k.lashing(g + Vector3(0, 4.45, 0), Vector3.RIGHT, 0.2)
	k.tm.lathe(g + Vector3(0, 3.95, -0.09), [Vector2(0.24, 0.0), Vector2(0.15, 0.05), Vector2(0.15, 0.13), Vector2(0.24, 0.18)], 14, "timber_old")
	var w := k._at(HOLES[0].x + 0.2, HOLES[0].y - 3.4, 0.0)
	for sx: float in [-1.0, 1.0]:
		k.pole(w + Vector3(sx * 0.75, -0.4, -0.35), w + Vector3(sx * 0.70, 1.15, 0.05), 0.10, 0.08, "timber_old", null, 7)
		k.pole(w + Vector3(sx * 0.75, -0.4, 0.45), w + Vector3(sx * 0.70, 1.15, 0.05), 0.10, 0.08, "timber_old", null, 7)
	k.tm.tube([w + Vector3(-1.0, 1.05, 0.05), w + Vector3(1.0, 1.05, 0.05)], [0.08, 0.08], "timber_old", 8)
	k.tm.tube([w + Vector3(-0.5, 1.05, 0.05), w + Vector3(-0.3, 1.05, 0.05), w + Vector3(0.0, 1.05, 0.05), w + Vector3(0.3, 1.05, 0.05), w + Vector3(0.5, 1.05, 0.05)], [0.24, 0.31, 0.33, 0.30, 0.24], "rope", 12)
	for j in 4:
		var a := j * PI * 0.5 + 0.3
		k.pole(w + Vector3(0.95, 1.05, 0.05), w + Vector3(0.95, 1.05 + sin(a) * 0.6, 0.05 + cos(a) * 0.6), 0.03, 0.025, "timber_old", null, 6, 0.0)
	_spot = w + Vector3(0, 1.0, -0.3)
	k.rope(w + Vector3(0, 1.3, 0.2), g + Vector3(0, 4.15, 0), 0.04, 0.02)
	# racks of the last catch, a sled half loaded, a fire that somebody banked
	for q: Array in [[Vector2(12.5, 3.0), 80.0, 5], [Vector2(-13.0, 9.0), 60.0, 4]]:
		k.into(k._at(q[0].x, q[0].y), q[1])
		for x: float in [-2.6, 2.6]:
			k.pole(Vector3(x, -0.5, -0.8), Vector3(x, 2.3, 0.05), 0.06, 0.05, "old_bone", null, 7)
			k.pole(Vector3(x, -0.5, 0.8), Vector3(x, 2.3, -0.05), 0.06, 0.05, "old_bone", null, 7)
		for y: float in [1.35, 2.05]:
			k.strung(Vector3(-2.6, y + 0.1, (2.2 - y) * 0.35), Vector3(2.6, y + 0.1, (2.2 - y) * 0.35), 0.10, 13, func(i: int, p: Vector3) -> void: k.dry_fish(p, 0.42 + 0.1 * (i % 3), "leather" if i % 4 else "feather_dark"))
		k.out()
	k.into(k._at(-4.5, 1.6, 0.05), 115.0)
	for sx: float in [-0.42, 0.42]:
		k.tm.tube([Vector3(sx, 0.08, -1.7), Vector3(sx, 0.05, -0.6), Vector3(sx, 0.05, 0.9), Vector3(sx, 0.20, 1.5), Vector3(sx * 0.9, 0.62, 1.75)], [0.045, 0.05, 0.05, 0.045, 0.03], "old_bone", 7)
		for z: float in [-1.3, -0.3, 0.7]:
			k.pole(Vector3(sx, 0.05, z), Vector3(sx, 0.36, z), 0.03, 0.03, "pole_grey", null, 6, 0.0)
	k._decking(-0.5, 0.5, 0.38, -1.6, 1.0, "boards_grey", 0.03)
	Kit.TownWares.sack(k.fine, Vector3(0.05, 0.42, -1.1), 10.0)
	TownFurniture.crate(k.fine, Vector3(0, 0.42, 0.3), 0.5, 4.0)
	Kit.TownWares.rope_coil(k.fine, Vector3(0.0, 0.93, 0.3), 0.22, 5)
	k.out()
	k.campfire(k._at(2.8, -0.6))
	Kit.TownWares.cooking_pot(k.fine, k._at(4.0, -1.3))
	# harpoons in the snow, and the skull of the one whose ribs these are
	for i in 4:
		var h := k._at(5.6 + i * 0.28, 0.6 + 0.2 * (i % 2), -0.3)
		k.pole(h, h + Vector3(0.1 * (i - 1.5), 2.5, 0.05), 0.026, 0.022, "pole_grey", null, 6, 0.01)
		k.fine.tube([h + Vector3(0.1 * (i - 1.5), 2.5, 0.05), h + Vector3(0.11 * (i - 1.5), 2.78, 0.05), h + Vector3(0.115 * (i - 1.5), 2.95, 0.05)], [0.026, 0.045, 0.002], "iron_rust", 5)
	k.stones.heap(Vector2(14, 11), 2.4, 16, 0.9, 0.3, 0.8)
	k.stones.heap(Vector2(-15, 1), 2.0, 12, 0.8, 0.3, 0.8)
	k.flags.streamer(k._at(-1.5, -9.4, 0.0) + Vector3(0, 4.6, 0), Vector3(1, 0.05, 0.3), 2.6, 0.34, Kit.Flags.RUST, true)
	k.pole(k._at(-1.5, -9.4, -0.5), k._at(-1.5, -9.4, 4.8), 0.07, 0.05, "old_bone")


func dress() -> void:
	carved("skull", stone("fisher_bone", Color(0.78, 0.74, 0.65), Color(0.62, 0.57, 0.48), Color(0.90, 0.92, 0.95), 0.4, 0.5), Transform3D(Basis(Vector3.UP, 2.5).scaled(Vector3.ONE * 1.25), k._at(-14.5, 13.0, -0.25)), 260.0)
	for i in HOLES.size():
		var m := MeshInstance3D.new()
		var disc := PlaneMesh.new()
		var r := 1.72 if i == 0 else 1.05
		disc.size = Vector2.ONE * r * 2.0
		m.mesh = disc
		var mat := ShaderMaterial.new()
		mat.shader = HOLE
		mat.set_shader_parameter("offset", i * 23.7)
		m.material_override = mat
		m.position = k._at(HOLES[i].x, HOLES[i].y, 0.10)
		m.visibility_range_end = 180.0
		add_child(m)
		if i == 0:
			_water = mat
	_taut = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.02
	cyl.bottom_radius = 0.02
	cyl.height = 4.0
	cyl.radial_segments = 5
	_taut.mesh = cyl
	_taut.material_override = TownMats.get_mat("rope")
	_taut.position = k._at(HOLES[0].x, HOLES[0].y, 2.05)
	add_child(_taut)
	use_spot(_spot, 2.2, func() -> String: return "" if _pull >= 0.0 else "Haul the line", func() -> void:
		_pull = 0.0
		sound("chain_groan", _spot, 0.0, 0.9, 50.0))


func tick(delta: float, _d: float) -> void:
	if _taut == null:
		return
	var t := Time.get_ticks_msec() * 0.001
	_taut.rotation.z = 0.012 * sin(t * 7.0) * (3.0 if _pull >= 0.0 and _pull < 4.0 else 1.0)
	if _pull < 0.0 or _pull > 9.0:
		return
	var was := _pull
	_pull += delta
	_water.set_shader_parameter("eye", smoothstep(1.6, 3.0, _pull) * (1.0 - smoothstep(6.0, 6.8, _pull)))
	if was < 3.2 and _pull >= 3.2:
		sound("near_breath", k._at(HOLES[0].x, HOLES[0].y, 0.3), 2.0, 0.55, 60.0)
		shake(0.25, 20.0)
	if was < 6.4 and _pull >= 6.4:
		sound("snuff", k._at(HOLES[0].x, HOLES[0].y, 0.3), 0.0, 0.7, 50.0)
		_taut.visible = false
		chest(k._at(HOLES[0].x - 2.6, HOLES[0].y - 1.2, 0.0), 3, 60.0)
		say("It looks at you for a while. Then the line goes slack, and what the hook brings up is a box that somebody lost long before you.", 7.0)
