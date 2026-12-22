extends BeyondPlace
## The Throat: at the bottom of the sinkhole the ground has a mouth. It
## breathes. People used to feed it: their posts and lamps still stand round
## it. Give it a coin and it gives something back. Step in, and it spits you
## out again, for now.

const LIPS := 96
const MOUTH := 6.6
const GLOW := Color(0.62, 0.95, 0.55)
const PRICE := 25

## The lip from outside in: [distance from the middle, height].
const PROFILE := [[24.0, -0.9], [20.5, 0.0], [18.0, 0.75], [16.0, 1.75], [14.2, 2.85], [12.9, 3.75], [11.9, 4.25], [11.0, 4.30], [10.3, 3.95], [9.8, 3.35], [9.2, 2.6], [8.4, 1.85], [7.6, 1.15], [6.9, 0.55], [6.2, 0.10], [5.6, -0.25]]

var _well: ShaderMaterial
var _lip: MeshInstance3D
var _spores: CPUParticles3D
var _lamps: Array[OmniLight3D] = []
var _clock := 0.0
var _was := 0.0
var _gulp := -1.0
var _fed := 0.0
var _dark: ColorRect
var _folds := FastNoiseLite.new()


func build() -> void:
	wake = 130.0
	_folds.seed = 3
	_folds.frequency = 1.0
	var flesh := stone("throat", Color(0.30, 0.165, 0.17), Color(0.21, 0.10, 0.125), Color(0.10, 0.115, 0.13), 0.8, 3.2)
	flesh.set_shader_parameter("cracked", 0.0)
	var rows: Array = []
	for r in PROFILE.size():
		var row := PackedVector3Array()
		for i in LIPS:
			row.append(_lip_at(r, TAU * i / LIPS))
		rows.append(row)
	rows = _finer(rows)
	_lip = await skin(rows, flesh, "Lip", func(r: int, i: int) -> float:
		var a := TAU * i / LIPS
		return 0.62 + 0.36 * sin(a * 31.0 + _folds.get_noise_2d(cos(a) * 3.0, sin(a) * 3.0) * 5.0) * smoothstep(6.0, 20.0, float(r)) - 0.22 * smoothstep(22.0, 30.0, float(r)), true, true)
	await breathe()
	var disc := MeshInstance3D.new()
	var round_ := CylinderMesh.new()
	round_.top_radius = MOUTH
	round_.bottom_radius = MOUTH
	round_.height = 0.01
	round_.radial_segments = 48
	round_.cap_bottom = false
	disc.mesh = round_
	disc.position.y = 0.32
	_well = ShaderMaterial.new()
	_well.shader = load("res://art/shaders/throat_well.gdshader")
	_well.set_shader_parameter("radius", MOUTH)
	disc.material_override = _well
	disc.visibility_range_end = 220.0
	add_child(disc)
	_teeth()
	put("Teeth", 400.0)
	await breathe()
	_posts()
	put("Posts", 300.0)
	await breathe()
	_breath_dust()
	var red := lamp(Vector3(0, 1.6, 0), Color(1.0, 0.28, 0.16), 1.1, 13.0)
	red.name = "Deep"
	_lamps.append(red)
	var c := Vector3(21.5, 0, 14.0)
	c.y = g(c.x, c.z)
	chest(c, 4, -0.9)
	use_spot(Vector3(0, 1.9, -10.5), 3.0, func() -> String:
		return "" if _gulp >= 0.0 or _fed > 0.0 else "Drop %d gold into the Throat" % PRICE, _feed)


## Way in: the corner of the mouth is torn, and faces the path.
func _lip_at(r: int, a: float) -> Vector3:
	var out: float = PROFILE[r][0]
	var h: float = PROFILE[r][1]
	var dir := Vector3(sin(a), 0, -cos(a))
	var torn := 1.0 - smoothstep(0.13, 0.42, absf(wrapf(a, -PI, PI)))
	var lump := _folds.get_noise_2d(dir.x * 1.1, dir.z * 1.1)
	var fine := _folds.get_noise_2d(dir.x * 4.0 + 9.0, dir.z * 4.0 + r * 0.4)
	var inside := smoothstep(12.5, 9.0, out)
	out += lump * 2.6 * smoothstep(5.0, 13.0, out) + fine * 0.5
	h = h * (1.0 + lump * 0.75) + fine * 0.35 * smoothstep(0.3, 2.0, h)
	h += sin(a * 31.0 + _folds.get_noise_2d(dir.x * 3.0, dir.z * 3.0) * 5.0) * 0.13 * inside
	h = lerpf(h, minf(h, 0.62), torn)
	var p := dir * out
	p.y = h + g(p.x, p.z) * smoothstep(9.0, 17.0, out)
	return p


## Rows between the rows, on a curve, so the lip is round.
func _finer(rows: Array) -> Array:
	var out: Array = []
	for r in rows.size() - 1:
		for s in 2:
			var row := PackedVector3Array()
			for i in LIPS:
				row.append((rows[r][i] as Vector3).cubic_interpolate(rows[r + 1][i], rows[maxi(r - 1, 0)][i], rows[mini(r + 2, rows.size() - 1)][i], s * 0.5))
			out.append(row)
	out.append(rows[rows.size() - 1])
	return out


## Three rows, bent inward, uneven: some broken, some missing, new ones between.
func _teeth() -> void:
	for row: Array in [[7, 23, 2.5, 0.40], [9, 29, 1.7, 0.29], [12, 25, 1.05, 0.21]]:
		for i in int(row[1]):
			var a := TAU * (i + rng.randf_range(-0.26, 0.26)) / int(row[1])
			if rng.randf() < 0.13 or absf(wrapf(a, -PI, PI)) < 0.30:
				continue
			var foot := _lip_at(row[0], a)
			var inward := -Vector3(sin(a), 0, -cos(a))
			var long: float = row[2] * rng.randf_range(0.55, 1.2)
			var wide: float = row[3] * rng.randf_range(0.8, 1.2)
			var broken := rng.randf() < 0.16
			var side := inward.cross(Vector3.UP) * rng.randf_range(-0.2, 0.2)
			var pts: Array = []
			var radii: Array = []
			for k in 9:
				var f := k / 8.0 * (0.55 if broken else 1.0)
				pts.append(foot - Vector3(0, 0.25, 0) + (Vector3.UP * (f * (1.0 - 0.28 * f)) + inward * f * f * 0.75 + side * f) * long)
				radii.append(wide * pow(maxf(1.0 - f, 0.0), 0.72) + 0.012)
			if broken:
				radii[8] = radii[7] * 0.55
			tm.tube(pts, radii, "tooth", 9)


## What the feeders left: leaning posts, a lamp on each that nobody lights,
## and a rope from one to the next to hold on to.
func _posts() -> void:
	var tops: Array = []
	for i in 9:
		var a := 0.42 + (TAU - 0.84) * i / 8.0
		var r := 27.0 + rng.randf_range(-1.2, 1.8)
		var p := Vector3(sin(a) * r, 0, -cos(a) * r)
		p.y = g(p.x, p.z)
		var lean := Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35)) - Vector3(sin(a), 0, -cos(a)) * 0.35      # they lean toward it
		var top := p + Vector3(0, rng.randf_range(2.7, 3.4), 0) + lean
		beam([p - Vector3(0, 0.5, 0), p.lerp(top, 0.5) + Vector3(0.05, 0, 0.04), top], 0.21, 0.19, "wreck_rib", Vector3.RIGHT, 0.75)
		var s := CylinderShape3D.new()
		s.radius = 0.16
		s.height = 3.0
		tm.add_shape(s, Transform3D(Basis(), p + Vector3(0, 1.5, 0) + lean * 0.5), "wood")
		var inward := -Vector3(sin(a), 0, -cos(a))
		var hook := top + inward * 0.75 + Vector3(0, -0.12, 0)
		beam([top + Vector3(0, -0.45, 0) - inward * 0.15, top + Vector3(0, -0.18, 0) + inward * 0.35, hook], 0.09, 0.10, "wreck_rib", Vector3.UP, 0.7)
		if i % 4 != 3:
			var at := hook + Vector3(0, -0.62, 0)
			tm.tube([hook, hook + Vector3(0, -0.36, 0)], [0.012, 0.012], "wreck_iron", 5)
			tm.push_at(at)
			tm.lathe(Vector3.ZERO, [Vector2(0.0, 0.26), Vector2(0.05, 0.25), Vector2(0.16, 0.16), Vector2(0.165, 0.14)], 8, "wreck_iron")
			tm.lathe(Vector3.ZERO, [Vector2(0.165, -0.19), Vector2(0.15, -0.16), Vector2(0.0, -0.16)], 8, "wreck_iron")
			tm.blob(Vector3(0, -0.02, 0), Vector3(0.075, 0.12, 0.075), "bog_glow", 9, 6)
			for k in 4:
				var q := TAU * k / 4.0
				tm.tube([Vector3(cos(q) * 0.14, -0.17, sin(q) * 0.14), Vector3(cos(q) * 0.15, 0.15, sin(q) * 0.15)], [0.011, 0.011], "wreck_iron", 4)
			tm.pop()
			_lamps.append(lamp(at, GLOW, 1.0, 8.0))
		tops.append(p.lerp(top, 0.62))
	for i in tops.size() - 1:
		if i == 4:
			continue                       # here it has been pulled down
		var a: Vector3 = tops[i]
		var b: Vector3 = tops[i + 1]
		var pts: Array = []
		var radii: Array = []
		for k in 9:
			var f := k / 8.0
			var q := a.lerp(b, f)
			q.y = maxf(q.y - sin(f * PI) * 1.05, g(q.x, q.z) + 0.05)
			pts.append(q)
			radii.append(0.035)
		tm.tube(pts, radii, "wreck_rope", 6)
	for k in 13:                            # bowls and jars, set down in ones and twos
		var a := rng.randf_range(0.5, TAU - 0.5)
		var r := rng.randf_range(25.2, 26.6)
		var p := Vector3(sin(a) * r, 0, -cos(a) * r)
		p.y = g(p.x, p.z)
		tm.pot(["bowl", "jar", "jug", "amphora"][k % 4], p, 300 + k, rng.randf_range(0.8, 1.25), {"broken": 0.7 if k % 3 == 0 else 0.0, "plant": ""}, rng.randf() * TAU)


func _breath_dust() -> void:
	_spores = CPUParticles3D.new()
	_spores.amount = 70
	_spores.lifetime = 4.2
	_spores.preprocess = 3.0
	_spores.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	_spores.emission_ring_radius = 17.0
	_spores.emission_ring_inner_radius = 9.0
	_spores.emission_ring_height = 3.5
	_spores.emission_ring_axis = Vector3.UP
	_spores.direction = Vector3.UP
	_spores.spread = 60.0
	_spores.gravity = Vector3(0, 0.05, 0)
	_spores.initial_velocity_min = 0.1
	_spores.initial_velocity_max = 0.4
	_spores.scale_amount_min = 0.4
	_spores.scale_amount_max = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.055, 0.055)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_texture = _dot()
	m.albedo_color = Color(0.72, 0.95, 0.68, 0.6)
	q.material = m
	_spores.mesh = q
	_spores.position.y = 3.2
	_spores.visibility_range_end = 90.0
	add_child(_spores)


static func _dot() -> GradientTexture2D:
	var t := GradientTexture2D.new()
	t.width = 32
	t.height = 32
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(0.5, 0.0)
	t.gradient = Gradient.new()
	t.gradient.set_color(0, Color.WHITE)
	t.gradient.set_color(1, Color(1, 1, 1, 0))
	return t


func _feed() -> void:
	if PlayerData.gold < PRICE:
		say("Your purse is too light. It waits.")
		return
	PlayerData.gold -= PRICE
	_fed = 7.0
	say("You never hear it land.", 4.0)


func tick(delta: float, d: float) -> void:
	_clock += delta
	# In for four seconds, held for one, out for five, and a rest.
	var f := fposmod(_clock, 11.5)
	var breath := -sin(clampf(f / 4.2, 0.0, 1.0) * PI) if f < 5.0 else (sin(clampf((f - 5.2) / 5.0, 0.0, 1.0) * PI) if f < 10.2 else 0.0)
	if f < _was or (_was < 5.2 and f >= 5.2):
		var out := f >= 5.2
		sound("breath_out" if out else "breath_in", Vector3(0, 2, 0), 1.0, 0.62, 80.0)
		if d < 30.0:
			shake(0.08, 30.0)
	_was = f
	_well.set_shader_parameter("breath", breath)
	_lip.scale = Vector3(1.0 + breath * 0.012, 1.0 + breath * 0.045, 1.0 + breath * 0.012)
	_spores.radial_accel_min = breath * 1.6
	_spores.radial_accel_max = breath * 2.6
	for i in _lamps.size():
		_lamps[i].light_energy = (0.9 + breath * 0.6) if i == 0 else 1.0 + 0.12 * sin(_clock * 1.3 + i * 1.7) + minf(breath, 0.0) * 0.45      # it draws the lamps down too
	if _fed > 0.0:
		_fed -= delta
		if _fed <= 0.0:
			_give()
	if _gulp >= 0.0:
		_swallow(delta)
	elif is_instance_valid(player):
		var p := you()
		if Vector2(p.x, p.z).length() < MOUTH - 1.2 and p.y < 2.0 and p.y > -4.0:
			_gulp = 0.0
			sound("breath_in", Vector3(0, 1, 0), 5.0, 0.8, 60.0)
			shake(0.6)


## It gives back something it could not digest.
func _give() -> void:
	sound("breath_out", Vector3(0, 2, 0), 5.0, 0.9, 80.0)
	shake(0.35)
	if keepsake(&"place_milk_tooth"):
		return
	var luck := rng.randf()
	var what := LootTables.pick(6, "gem" if luck < 0.22 else ("curio" if luck < 0.34 else ("herb" if luck < 0.7 else "ore")), 2, rng)
	if what != &"":
		PlayerData.add_item(what)
		say("It gives back: %s. It is wet." % PlayerData.item(what).name)


## Dark, then outside again, a little the worse for it.
func _swallow(delta: float) -> void:
	if _dark == null:
		var layer := CanvasLayer.new()
		layer.layer = 90
		_dark = ColorRect.new()
		_dark.color = Color(0.03, 0.0, 0.005, 0.0)
		_dark.set_anchors_preset(Control.PRESET_FULL_RECT)
		_dark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		layer.add_child(_dark)
		add_child(layer)
	var before := _gulp
	_gulp += delta
	_dark.color.a = clampf(_gulp / 0.55, 0.0, 1.0) * clampf((3.4 - _gulp) / 0.9, 0.0, 1.0)
	if before < 1.3 and _gulp >= 1.3:
		var out := Vector3(0, 0, -27.0)
		out.y = g(out.x, out.z) + 0.4
		if "velocity" in player:
			player.set("velocity", Vector3.ZERO)
		player.global_position = to_global(out)
	if before < 2.2 and _gulp >= 2.2:
		sound("breath_out", Vector3(0, 2, 0), 5.0, 0.8, 80.0)
		say("It did not like the taste of you.")
	if _gulp > 3.5:
		_gulp = -1.0


func rest() -> void:
	_gulp = -1.0
	if _dark:
		_dark.color.a = 0.0
