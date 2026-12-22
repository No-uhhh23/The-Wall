extends BeyondPlace
## The Salt Leviathan: something that swam here when there was a sea. You walk
## in at the jaws and up between the ribs. Where its heart was hangs a lump of
## salt. Lay your hands on it and the sea remembers: light comes down through
## water that is not there, and the shadow of the living thing goes over.

const N := 27                    # vertebrae
const SKULL := 5.4
const HEART := Vector3(0, 6.6, 8.0)

var _sea := 0.0
var _want := 0.0
var _left := 0.0
var _water: ShaderMaterial
var _lights: Array[OmniLight3D] = []
var _whale: Node3D
var _tail: Node3D
var _heart: MeshInstance3D
var _t := 0.0


func build() -> void:
	wake = 190.0
	var bone := stone("leviathan", Color(0.66, 0.61, 0.52), Color(0.54, 0.47, 0.39), Color(0.80, 0.78, 0.79), 0.62, 1.8)
	bone.set_shader_parameter("cracked", 0.2)
	var y := g(0, -34.0)
	# The skull, jaw open on the ground: the way in is between the teeth.
	_piece("place_leviathan_skull", bone, Transform3D(Basis(Vector3.UP, 0.0) * Basis(Vector3.RIGHT, 0.14) * Basis.from_scale(Vector3(1.15, 1.35, 1.25) * SKULL), Vector3(0, y - 2.5, -34.0)), true)
	await breathe()
	for i in N:
		var f := i / float(N - 1)
		var c := _spine(f)
		var way := (_spine(minf(f + 0.02, 1.0)) - _spine(maxf(f - 0.02, 0.0))).normalized()
		var turn := Basis.looking_at(-way, Vector3.UP)
		var size := lerpf(3.0, 0.75, pow(f, 1.4))
		if i > 0 and not (i == 17):
			_piece("vertebra", bone, Transform3D(turn * Basis(Vector3.BACK, rng.randf_range(-0.08, 0.08)) * Basis.from_scale(Vector3.ONE * size), c), size > 1.3)
		if f > 0.10 and f < 0.60:      # none on the neck
			var tall := lerpf(8.0, 4.2, f / 0.6) * (1.0 + 0.25 * sin(f * 5.0))
			for sd: float in [-1.0, 1.0]:
				var broken := rng.randf() < 0.13
				# The sculpt is a bow with both ends over each other: leaned here from its foot in the salt to the spine.
				var foot := c + turn * Vector3(sd * tall * 0.60, 0, 0) + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.25, 0.25))
				foot.y = g(foot.x, foot.z) - tall * 0.10
				var out := turn * Vector3(sd, 0, 0)
				var b := Basis.looking_at(out, Vector3.UP)
				var lean := (c + out * size * 0.22 - foot) / 1.66
				_piece("rib_broken" if broken else "rib", bone, Transform3D(Basis(b.x * sd * tall * 0.75, lean, b.z * tall * 0.62), foot), true)
		if i % 3 == 2:
			await breathe()
	_heart_of_salt()
	await breathe()
	_ghost_sea()
	for i in 17:
		var a := rng.randf() * TAU
		var r := rng.randf_range(9.0, 46.0)
		var p := Vector3(sin(a) * r, 0, cos(a) * r * 1.2)
		if absf(p.x) < 3.0:
			continue
		p.y = g(p.x, p.z)
		_salt_bloom(p, rng.randf_range(0.5, 1.5))
	put("Salt", 300.0)
	var c := Vector3(1.6, 0, 27.0)
	c.y = g(c.x, c.z)
	chest(c, 5, PI)
	use_spot(Vector3(0, 1.4 + g(0, HEART.z), HEART.z), 3.0, func() -> String:
		return "Lay your hands on the salt" if _left <= 0.0 and _sea < 0.05 else "", _remember)


## The backbone from the neck (0) to the last of the tail (1), one long bend.
func _spine(f: float) -> Vector3:
	var z := lerpf(-28.0, 62.0, f)
	var x := 9.0 * pow(maxf(f - 0.45, 0.0) / 0.55, 2.0) + sin(f * 5.0) * 0.7
	var h := lerpf(9.0, 0.35, smoothstep(0.30, 0.86, f)) + 2.8 * sin(clampf(f / 0.55, 0.0, 1.0) * PI) - 7.4 * smoothstep(0.20, 0.0, f)      # down to the joint of the skull
	return Vector3(x, g(x, z) + h, z)


func _piece(what: String, mat: Material, xf: Transform3D, solid_too: bool) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = load(BeyondPlace.BONES % what)
	mi.material_override = mat
	mi.transform = xf
	mi.visibility_range_end = 900.0
	add_child(mi)
	if solid_too:
		var faces: PackedVector3Array = Transform3D(xf.basis, Vector3.ZERO) * (load(BeyondPlace.BONES % (what + "_shape")) as ConcavePolygonShape3D).get_faces()
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(faces)
		body_of(shape, Transform3D(Basis(), xf.origin))


func _heart_of_salt() -> void:
	var y := g(0, HEART.z)
	var top := _spine(0.40).y - 0.6
	for i in 6:                           # what it hangs by: salt-crusted cords
		var a := TAU * i / 6.0
		var o := Vector3(sin(a) * 1.5, 0, cos(a) * 1.5)
		tm.tube([Vector3(0, top, HEART.z) + o * 0.28, Vector3(0, lerpf(top, y + 3.4, 0.5), HEART.z) + o * 0.35, Vector3(0, y + 3.1, HEART.z) + o * 0.42], [0.16, 0.09, 0.16], "salt_cube", 7)
	for i in 42:                           # the lump, all corners
		var q := 1.0 - 2.0 * (i + 0.5) / 42.0
		var a := i * 2.39996
		var r := sqrt(1.0 - q * q)
		var s := rng.randf_range(0.42, 0.85)
		tm.push(Transform3D(Basis.from_euler(Vector3(rng.randf() * 3.0, rng.randf() * 3.0, rng.randf() * 3.0)), Vector3(cos(a) * r * 0.62, y + 2.35 + q * 0.95, HEART.z + sin(a) * r * 0.62)))
		tm.box(Vector3.ZERO, Vector3(s, s * 0.9, s), "salt_cube", Vector3.ZERO, false)
		tm.pop()
	_heart = put("Heart", 260.0)
	_lights.append(lamp(Vector3(0, y + 2.3, HEART.z - 1.6), Color(0.45, 0.80, 1.0), 1.0, 9.0))
	for z: float in [-20.0, -4.0, 20.0]:
		_lights.append(lamp(Vector3(0, y + 7.0, z), Color(0.28, 0.62, 0.95), 0.0, 26.0))


## The water that is not there: a skin of light far overhead, and what swam in it.
func _ghost_sea() -> void:
	var sheet := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(190, 190)
	sheet.mesh = pm
	_water = ShaderMaterial.new()
	_water.shader = load("res://art/shaders/ghost_sea.gdshader")
	sheet.material_override = _water
	sheet.position = Vector3(0, g(0, 0) + 31.0, 12.0)
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.name = "Sea"
	sheet.visible = false
	add_child(sheet)
	_whale = Node3D.new()
	_whale.visible = false
	add_child(_whale)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.015, 0.05, 0.10, 0.82)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# One smooth body along z, a fin each side, and flukes on a node of their own.
	var prof := [[-19.0, 0.3], [-17.5, 2.2], [-14.0, 4.0], [-8.0, 5.2], [0.0, 5.0], [8.0, 3.6], [15.0, 2.0], [20.0, 1.0]]
	var pts: Array = []
	var radii: Array = []
	for p: Array in prof:
		pts.append(Vector3(0, 0, p[0]))
		radii.append(p[1])
	var parts := [[_whale, BeyondShapes.tube(pts, radii, 14, Color.WHITE)]]
	for sd: float in [-1.0, 1.0]:
		parts.append([_whale, BeyondShapes.tube([Vector3(sd * 3.5, -0.6, -7.0), Vector3(sd * 8.0, -1.4, -4.0), Vector3(sd * 13.0, -1.0, 1.5)], [1.5, 1.0, 0.12], 8, Color.WHITE)])
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0, 19.0)
	_whale.add_child(_tail)
	for sd: float in [-1.0, 1.0]:
		parts.append([_tail, BeyondShapes.tube([Vector3(0, 0, 0), Vector3(sd * 3.6, 0, 3.4), Vector3(sd * 7.6, 0, 6.0)], [1.1, 0.8, 0.08], 8, Color.WHITE)])
	for p: Array in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = p[1]
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(p[0] as Node3D).add_child(mi)


func _salt_bloom(at: Vector3, size: float) -> void:
	for i in 8:
		var a := rng.randf() * TAU
		var r := rng.randf() * size * 0.6
		var s := size * rng.randf_range(0.14, 0.42) * (1.2 - r / size)
		tm.push(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6))), at + Vector3(sin(a) * r, s * 0.15, cos(a) * r)))
		tm.box(Vector3.ZERO, Vector3(s, s, s), "salt_cube", Vector3.ZERO, false)
		tm.pop()


func _remember() -> void:
	_left = 26.0
	_t = 0.0
	hear("sea_answer", Vector3(0, 24, 0), 4.0, 1.5, 260.0)


func tick(delta: float, _d: float) -> void:
	var was := _left
	_left = maxf(0.0, _left - delta)
	_want = 1.0 if _left > 3.0 else 0.0
	_sea = move_toward(_sea, _want, delta * 0.4)
	var time := Time.get_ticks_msec() * 0.001
	_lights[0].light_energy = 0.9 + 0.3 * sin(time * 1.1) + _sea * 1.4
	for i in range(1, _lights.size()):
		_lights[i].visible = _sea > 0.01
		_lights[i].light_energy = _sea * (3.0 + 0.9 * sin(time * 2.3 + i * 2.1) + 0.6 * sin(time * 3.7 + i))
	var sheet := get_node("Sea") as Node3D
	sheet.visible = _sea > 0.01
	_water.set_shader_parameter("strength", _sea)
	_whale.visible = _left > 0.0 and _t > 3.0 and _sea > 0.2
	if _left > 0.0:
		_t += delta
		var f := (_t - 3.0) / 20.0                          # it crosses from tail to head
		_whale.position = Vector3(lerpf(26.0, -20.0, f), 23.5 + sin(_t * 0.6) * 1.0, lerpf(95.0, -110.0, f))
		_whale.rotation = Vector3(sin(_t * 0.9) * 0.05, atan2(46.0, 205.0), sin(_t * 0.5) * 0.06)
		_tail.rotation.x = sin(_t * 1.5) * 0.42
		if was > 14.0 and _left <= 14.0:
			hear("sea_answer", _whale.position, 5.0, 1.9, 260.0)
	if was > 0.0 and _left == 0.0:
		if not keepsake(&"place_salt_heart"):
			say("Your clothes are dry. Your hair is not.")


func rest() -> void:
	_left = 0.0
	_sea = 0.0
	_whale.visible = false
	(get_node("Sea") as Node3D).visible = false
