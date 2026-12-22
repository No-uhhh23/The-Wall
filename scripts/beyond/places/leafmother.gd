extends BeyondPlace
## The Leafmother: on a lone hill sits a woman as tall as a tower, or a tree
## that has spent a very long time trying to become one. Her eyes are shut and
## her hands are open. Put a fallen leaf in them and she breathes out.

const S := 7.4                         # metres to one unit of her body
const HEAD := 3.6
const NECK := Vector3(0, 27.4, -2.2)   # the middle of her head

var _head := Node3D.new()
var _leaves: Array[CPUParticles3D] = []
var _hold: OmniLight3D
var _breath := -1.0
var _calm := 0.0
var _t := 0.0


func build() -> void:
	wake = 180.0
	var wood := stone("leafmother", Color(0.43, 0.30, 0.19), Color(0.30, 0.20, 0.125), Color(0.27, 0.29, 0.09), 0.62, 2.5)
	wood.set_shader_parameter("cracked", 0.0)
	wood.set_shader_parameter("lichen", 0.08)
	figure("mother_body", wood, Transform3D(Basis.from_scale(Vector3.ONE * S), Vector3(0, 0.6, 0)))
	await breathe()
	add_child(_head)
	_head.position = NECK
	_head.rotation.x = -0.30                 # bowed over whoever comes
	var high := wood.duplicate() as ShaderMaterial      # the same wood, far from the ground
	high.set_shader_parameter("buried", 0.0)
	figure("mother_head", high, Transform3D(Basis.from_scale(Vector3.ONE * HEAD), Vector3.ZERO), false, _head)
	await breathe()
	for sd: float in [-1.0, 1.0]:            # hands side by side, palms up
		var turn := Basis(Vector3.UP, sd * -0.10) * Basis(Vector3.BACK, sd * -0.20) * Basis(Vector3.RIGHT, 0.10)
		figure("mother_hand", wood, Transform3D(turn * Basis.from_scale(Vector3(sd * 2.05, 2.05, 2.05)), Vector3(sd * 1.75, 2.35, -13.2)))
		await breathe()
	_crown()
	put("Boughs", 900.0, _head)
	await breathe()
	var field: Array = []
	var tints := [Color(0.62, 0.30, 0.07), Color(0.72, 0.42, 0.10), Color(0.52, 0.17, 0.05), Color(0.70, 0.52, 0.16)]
	for i in 46:                              # her crown, open under the brow
		var y := 1.0 - 1.05 * (i + 0.5) / 46.0
		var a := i * 2.39996
		var r := sqrt(maxf(0.0, 1.0 - y * y))
		var at := NECK + Vector3(cos(a) * r * 14.5, 12.0 + y * 8.5, sin(a) * r * 11.5 + 5.0)
		if at.z < 5.0 and at.y < NECK.y + 13.0 - minf(at.z, 0.0) * 0.45:       # lifted well clear of her face
			continue
		field.append(["crown", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(2.7, 4.0)), at), tints[i % 4]])
	for i in 26:                              # ferns and seedlings between her roots
		var a := rng.randf() * TAU
		var r := rng.randf_range(15.0, 25.0)
		var p := Vector3(cos(a) * r, 0, sin(a) * r)
		if p.z < -9.0 and absf(p.x) < 5.0:
			continue
		p.y = g(p.x, p.z)
		field.append(["fern", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.6)), p), tints[i % 4].lightened(0.1)])
	await TownProps.grow(self, field)
	for q: Vector3 in [Vector3(0, 30, 2), Vector3(0, 26, -10)]:
		_leaves.append(_fall(q, 90 if q.z > 0.0 else 150, q.z > 0.0))
	lamp(NECK + Vector3(-3.5, -4.5, -9.5), Color(1.0, 0.90, 0.78), 3.4, 17.0)       # the day coming back up off the leaves
	_hold = lamp(Vector3(0, 3.9, -13.6), Color(1.0, 0.78, 0.42), 0.9, 9.0)
	_offerings()
	put("Offerings", 160.0)
	var c := Vector3(-9.0, 0, 17.0)
	c.y = g(c.x, c.z)
	chest(c, 4, PI + 0.4)
	use_spot(Vector3(0, 1.4 + g(0, -17.5), -17.5), 3.4, func() -> String:
		return "Lay a fallen leaf in her hands" if _breath < 0.0 and _calm <= 0.0 else "", _lay)


## Boughs growing on from the stumps on her head (in the head's own space).
func _crown() -> void:
	for sd: float in [-1.0, 1.0]:
		for k in 7:
			var a := deg_to_rad(10.0 + k * 27.0)
			var d := Vector3(sin(a) * sd, 0, -cos(a))
			var foot := Vector3(d.x * 0.80, 1.55 + 0.08 * (k % 2), d.z * 0.84 + 0.18) * HEAD
			var pts: Array = [foot]
			var radii: Array = [0.27]
			var way := (d * 0.75 + Vector3.UP).normalized()
			var p := foot
			for j in 5:
				way = (way + Vector3(rng.randf_range(-0.3, 0.3), 0.10, rng.randf_range(-0.3, 0.3)) + d * 0.16).normalized()
				p += way * rng.randf_range(1.5, 2.4)
				pts.append(p)
				radii.append(lerpf(0.25, 0.05, (j + 1) / 5.0))
				if j > 0:
					var side := (way.cross(Vector3.UP) * (1.0 if j % 2 else -1.0) + way * 0.5 + Vector3(0, 0.4, 0)).normalized()
					var long := rng.randf_range(1.6, 3.0)
					tm.tube([p, p + side * long * 0.5 + Vector3(0, 0.25, 0), p + side * long], [radii[j + 1] * 0.75, radii[j + 1] * 0.45, 0.02], "bark", 6)
			tm.tube(pts, radii, "bark", 9)


## Leaves in the air: a few always, a great many when she breathes.
func _fall(at: Vector3, count: int, always: bool) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = count
	p.lifetime = 11.0 if always else 7.0
	p.preprocess = 8.0 if always else 0.0
	p.emitting = always
	p.one_shot = not always
	p.explosiveness = 0.0 if always else 0.55
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(13, 4, 11) if always else Vector3(2.5, 1.0, 1.0)
	p.direction = Vector3(0, -0.35, -1)
	p.spread = 40.0 if always else 34.0
	p.initial_velocity_min = 0.1 if always else 4.0
	p.initial_velocity_max = 0.6 if always else 11.0
	p.gravity = Vector3(0.25, -0.55, 0.1) if always else Vector3(0.4, -0.7, 0)
	p.damping_min = 0.0 if always else 1.0
	p.damping_max = 0.1 if always else 2.0
	p.particle_flag_rotate_y = true
	p.angle_min = -180.0
	p.angle_max = 180.0
	p.angular_velocity_min = -130.0
	p.angular_velocity_max = 130.0
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.5
	p.color_ramp = null
	var tint := Gradient.new()
	tint.set_color(0, Color(0.72, 0.25, 0.05))
	tint.set_color(1, Color(0.86, 0.60, 0.16))
	p.color_initial_ramp = tint
	p.mesh = _leaf()
	p.position = at
	p.visibility_range_end = 260.0
	add_child(p)
	return p


## One leaf, folded along its rib.
static func _leaf() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rib := [Vector3(0, 0, -0.17), Vector3(0, 0.012, -0.06), Vector3(0, 0.016, 0.05), Vector3(0, 0, 0.16)]
	for sd: float in [-1.0, 1.0]:
		var edge := [Vector3(sd * 0.075, 0.05, -0.05), Vector3(sd * 0.085, 0.055, 0.05)]
		for f: Array in [[rib[0], edge[0], rib[1]], [rib[1], edge[0], edge[1]], [rib[1], edge[1], rib[2]], [rib[2], edge[1], rib[3]]]:
			for v: Vector3 in f:
				st.add_vertex(v)
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.75
	st.set_material(m)
	return st.commit()


## People have been here: ribbons on a root, candles, bowls, small carved things.
func _offerings() -> void:
	for i in 15:
		var a := rng.randf_range(-1.15, 1.15)
		var r := rng.randf_range(17.5, 21.0)
		var p := Vector3(sin(a) * r, 0, -cos(a) * r)
		if absf(p.x) < 2.4:
			continue
		p.y = g(p.x, p.z)
		if i % 3 == 0:
			tm.pot(["bowl", "jug", "jar"][i % 9 / 3], p, 500 + i, rng.randf_range(0.7, 1.1), {"plant": "", "broken": 0.0}, rng.randf() * TAU)
		else:
			for k in rng.randi_range(2, 4):                    # candles, melted into each other
				var q := p + Vector3(rng.randf_range(-0.17, 0.17), 0, rng.randf_range(-0.17, 0.17))
				var h := rng.randf_range(0.09, 0.30)
				tm.lathe(q - Vector3(0, 0.03, 0), [Vector2(0.075, 0.0), Vector2(0.05, 0.04), Vector2(0.034, 0.07), Vector2(0.032, h), Vector2(0.026, h + 0.02), Vector2(0.0, h + 0.008)], 9, "tallow")
				if k < 2:
					tm.flame(q + Vector3(0, h - 0.02, 0), 0.05, 0.11)
	for q: Vector3 in [Vector3(-6.5, 0.6, -18.2), Vector3(7.2, 0.6, -17.4)]:
		lamp(q + Vector3(0, g(q.x, q.z), 0), Color(1.0, 0.72, 0.38), 0.9, 7.0)


func _lay() -> void:
	_breath = 0.0
	_calm = 60.0
	sound("breath_in", NECK, 3.0, 0.5, 140.0)


func tick(delta: float, _d: float) -> void:
	_t += delta
	_calm = maxf(0.0, _calm - delta)
	var up := 0.0
	if _breath >= 0.0:
		var was := _breath
		_breath += delta
		up = smoothstep(0.0, 3.4, _breath) * (1.0 - smoothstep(3.8, 8.0, _breath))
		if was < 3.9 and _breath >= 3.9:
			sound("breath_out", NECK, 4.0, 0.5, 160.0)
			_leaves[1].restart()
			shake(0.10, 40.0)
			var h := Combat.health_of(player) if is_instance_valid(player) else null
			if h:
				h.heal(99999.0)
		if was < 7.5 and _breath >= 7.5:
			if not keepsake(&"place_last_leaf"):
				say("The air smells of rain and apples. Nothing hurts.")
		if _breath > 9.0:
			_breath = -1.0
	_head.rotation.x = -0.30 + up * 0.16 + sin(_t * 0.35) * 0.012
	_head.rotation.z = sin(_t * 0.21) * 0.010
	_hold.light_energy = 0.8 + 0.2 * sin(_t * 0.9) + up * 3.0
