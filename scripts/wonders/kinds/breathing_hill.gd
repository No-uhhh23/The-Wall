extends Wonder
## The Hill That Breathes: a grassy hill beside the trail that rises and falls,
## very slowly. Low in its flank is a closed eye, nine metres across. Come close
## and the breathing stops, the lid lifts, and it looks at you until you go.

const RX := 25.0
const RZ := 21.0
const TOP := 8.2
const EYE := 3.0                              # metres per unit of the sculpt
const EYE_AT := Vector3(0.0, 2.7, -14.6)

var _hill := Node3D.new()                     # swells with each breath
var _face := Node3D.new()
var _up: Node3D
var _low: Node3D
var _eye: MeshInstance3D
var _look: ShaderMaterial
var _breath := 0.0
var _hold := 0.0                              # seconds it still holds its breath
var _open := 0.0
var _want := 0.0
var _gaze := Vector3(0, 0, -1)
var _seen := 0.0                              # how long it has looked at you this time
var _blink := 0.0
var _said := 0.0
var _tear: Node3D


func build() -> void:
	add_child(_hill)
	_hillside()
	await breathe()
	var skin := _skin()
	_hill.add_child(_face)
	_face.transform = Transform3D(Basis(Vector3.RIGHT, 0.14).scaled(Vector3.ONE * EYE), EYE_AT)
	sculpt("socket", skin, Transform3D(), _face)
	solid("socket", _hill.transform * _face.transform)
	await breathe()
	_up = Node3D.new()
	_low = Node3D.new()
	_face.add_child(_up)
	_face.add_child(_low)
	sculpt("lid_up", skin, Transform3D(), _up)
	sculpt("lid_low", skin, Transform3D(), _low)
	_look = look("eye", "wonder_eye")
	var ball := SphereMesh.new()
	ball.radius = 1.035
	ball.height = 2.07
	ball.radial_segments = 64
	ball.rings = 32
	_eye = MeshInstance3D.new()
	_eye.mesh = ball
	_eye.material_override = _look
	_face.add_child(_eye)
	var s := SphereShape3D.new()
	s.radius = EYE * 1.05
	body_of(s, Transform3D(Basis(), EYE_AT))
	await breathe()
	# Turf, bushes and two old trees grow on it: it has not moved for a long time.
	var plants: Array = []
	var green := Color(0.36, 0.52, 0.22) if biome != BeyondWorldGen.Biome.DEEPWOOD else Color(0.24, 0.42, 0.2)
	for t: Array in [["spreading", 4.5, 5.0, 0.9], ["blossom" if biome == BeyondWorldGen.Biome.VALE else "mossy", -9.0, 1.5, 0.85], ["oak", 13.0, 9.0, 0.7]]:
		plants.append([t[0], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * float(t[3])), Vector3(t[1], _h(t[1], t[2]) - 0.15, t[2])), green])
	for i in 34:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.92
		var p := Vector2(cos(a) * RX * r, sin(a) * RZ * r)
		if p.distance_to(Vector2(EYE_AT.x, EYE_AT.z)) < 10.5:
			continue
		var kind: String = ["shrub", "fern", "shrub", "flower_shrub", "fern"][rng.randi() % 5]
		plants.append([kind, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.5, 1.05)), Vector3(p.x, _h(p.x, p.y) - 0.05, p.y)), green.lightened(rng.randf() * 0.12)])
	TownProps.grow(_hill, plants)
	_overgrow(green)
	await breathe()
	boulders([[11.5, -13.5, 1.3], [13.2, -11.8, 0.7], [-12.5, -12.0, 1.1], [-14.0, -10.0, 0.5], [21.0, 2.0, 1.2], [-21.5, 4.0, 0.9], [8.6, -17.2, 0.45]])
	# Under the oak on its back, where only the curious climb.
	chest(Vector3(11.2, _h(11.2, 10.4) + 0.02, 10.4), 2, 2.2)
	use_spot(Vector3(5.6, 1.0, -19.4), 3.0, func() -> String: return "Pick up the tear" if is_instance_valid(_tear) else "", func() -> void:
		_tear.queue_free()
		_tear = null
		keepsake(&"wonder_tear"))


## Tufts, ferns and a few bushes over brow, folds and lids, down to the ground.
func _overgrow(green: Color) -> void:
	var arr := (load(DIR % "socket") as Mesh).surface_get_arrays(0)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var tuft: Array = []
	var bush: Array = []
	var used: Array[Vector3] = []
	var face := _face.transform
	for attempt in 5200:
		var i := rng.randi() % v.size()
		var at := face * v[i]
		var up := (face.basis * n[i]).normalized()
		if up.y < 0.30 or at.y < _h(at.x, at.z) - 0.1 or (absf(v[i].x) < 0.95 and absf(v[i].y) < 0.55 and v[i].z < -0.9):
			continue
		if used.any(func(u: Vector3) -> bool: return u.distance_squared_to(at) < 0.09):
			continue
		used.append(at)
		var b := Basis(Quaternion(Vector3.UP, up.lerp(Vector3.UP, 0.6).normalized())) * Basis(Vector3.UP, rng.randf() * TAU)
		if up.y > 0.72 and bush.size() < 9 and rng.randf() < 0.05:
			bush.append([["shrub", "fern", "flower_shrub"][rng.randi() % 3], Transform3D(b.scaled(Vector3.ONE * rng.randf_range(0.45, 0.85)), at - up * 0.08), green.lightened(rng.randf() * 0.1)])
		elif tuft.size() < 900:
			tuft.append(Transform3D(b.scaled(Vector3(1, rng.randf_range(0.7, 1.35), 1) * rng.randf_range(0.8, 1.25)), at - up * 0.05))
	for i in 1100:                            # and all over its back
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 1.02
		var p := Vector2(cos(a) * RX * r, sin(a) * RZ * r)
		if p.distance_to(Vector2(EYE_AT.x, EYE_AT.z)) < 6.0:
			continue
		tuft.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.4)), Vector3(p.x, _h(p.x, p.y) - 0.04, p.y)))
	TownProps.grow(_hill, bush)
	_grass(tuft, _hill)
	# A fringe on the upper lid, that lifts with it.
	var fringe: Array = []
	for i in 34:
		var a := rng.randf_range(-0.95, 0.95)
		var e := rng.randf_range(0.02, 0.62)
		var d := Vector3(sin(a), sin(e), -cos(a) * cos(e)).normalized()
		fringe.append(Transform3D(Basis(Quaternion(Vector3.UP, (d + Vector3(0, 0.5, 0)).normalized())) * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 0.24), d * 1.165))
	_grass(fringe, _up)


## Tufts of the land's own grass colour: seven bent blades each.
func _grass(at: Array, parent: Node3D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 5
	for i in 9:
		var a := TAU * i / 9.0 + r.randf() * 0.5
		var out := Vector3(cos(a), 0, sin(a))
		var side := out.cross(Vector3.UP) * r.randf_range(0.010, 0.017)
		var h := r.randf_range(0.26, 0.52)
		var bend := r.randf_range(0.10, 0.30)
		var last := [out * 0.03 - side, out * 0.03 + side]
		for k in 3:
			var t := (k + 1) / 3.0
			var c := out * (0.03 + bend * t * t) + Vector3(0, h * (t - 0.18 * t * t), 0)
			var w := side * (1.0 - t * 0.92)
			for q: Array in [[last[0], t - 0.33], [last[1], t - 0.33], [c + w, t], [last[0], t - 0.33], [c + w, t], [c - w, t]]:
				st.set_normal((Vector3.UP + out * 0.3).normalized())
				st.set_color(Color(q[1], q[1], q[1]))
				st.add_vertex(q[0])
			last = [c - w, c + w]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = st.commit()
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	var top: Color = BeyondWorldGen.GROUND_COLORS[mini(biome, 7)]
	mi.material_override = look("tuft%d" % biome, "wonder_tuft", {"low": top.lerp(Color(0.16, 0.20, 0.05), 0.6).darkened(0.35), "high": top.lerp(Color(0.42, 0.50, 0.14), 0.6)})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 95.0
	parent.add_child(mi)


## The land's own stone and soil, with moss (snow, ash) on whatever looks up.
func _skin() -> ShaderMaterial:
	var rock: Color = BeyondWorldGen.ROCK_COLORS[mini(biome, 7)]
	var top: Color = BeyondWorldGen.GROUND_COLORS[mini(biome, 7)]
	return stone("sleeper%d" % biome, rock.lerp(Color(0.42, 0.36, 0.28), 0.5).darkened(0.12), rock.darkened(0.35), top.lerp(Color(0.34, 0.38, 0.13), 0.6).darkened(0.12), 0.9, 2.6)


## Height of the hill over this wonder's origin, before it breathes.
func _h(x: float, z: float) -> float:
	var a := atan2(z, x)
	var wob := 1.0 + 0.07 * sin(a * 3.0 + 1.0) + 0.05 * sin(a * 5.0 + 2.6)
	var t := Vector2(x / RX, z / RZ).length() / wob
	var f := 1.0 - smoothstep(0.0, 1.0, t)
	var lump := sin(x * 0.31 + 1.7) * cos(z * 0.27) * 0.55 + sin(x * 0.11 - z * 0.17) * 0.8
	# It is heaped up round the eye as well, so that shut it is only a hillside.
	var heap := 1.0 - smoothstep(0.15, 1.0, Vector2(x / 17.0, (z + 5.5) / 13.5).length())
	return maxf(lerpf(g(x, z) - 0.7, TOP + g(0, 0), f) + lump * f * (1.3 - f), g(x, z) - 0.7 + 9.3 * heap)


func _hillside() -> void:
	const N := 58
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var step := Vector2(RX, RZ) * 2.3 / N
	for j in N + 1:
		for i in N + 1:
			var x := (i - N * 0.5) * step.x
			var z := (j - N * 0.5) * step.y
			v.append(Vector3(x, _h(x, z), z))
			c.append(_ground_colour(x, z))
	var n := PackedVector3Array()
	for j in N + 1:
		for i in N + 1:
			var k := j * (N + 1) + i
			var l := v[k - (1 if i > 0 else 0)]
			var r := v[k + (1 if i < N else 0)]
			var d := v[k - ((N + 1) if j > 0 else 0)]
			var u := v[k + ((N + 1) if j < N else 0)]
			n.append((u - d).cross(r - l).normalized())
	var faces := PackedVector3Array()
	for j in N:
		for i in N:
			var a := j * (N + 1) + i
			if Vector2((i + 0.5 - N * 0.5) * step.x / RX, (j + 0.5 - N * 0.5) * step.y / RZ).length() > 1.16:
				continue
			for q: int in [a, a + 1, a + N + 1, a + 1, a + N + 2, a + N + 1]:
				idx.append(q)
				faces.append(v[q])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_NORMAL] = n
	arr[Mesh.ARRAY_COLOR] = c
	arr[Mesh.ARRAY_INDEX] = idx
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.name = "Hill"
	mi.mesh = am
	mi.material_override = beyond.terrain.material if beyond and beyond.get("terrain") else SecretMats.get_mat("mound_vale")
	_hill.add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	body_of(shape, Transform3D())


func _ground_colour(x: float, z: float) -> Color:
	var w := global_transform * Vector3(x, 0, z)
	var b: int = mini(gen.biome_at(w.x, w.z), 7)
	var i := -1
	if gen is BeyondWorldGen:
		var xi := clampi(roundi((w.x + BeyondWorldGen.HALF) / BeyondWorldGen.SPACING), 0, BeyondWorldGen.SIZE - 1)
		var zi := clampi(roundi((w.z + BeyondWorldGen.HALF) / BeyondWorldGen.SPACING), 0, BeyondWorldGen.SIZE - 1)
		i = (zi * BeyondWorldGen.SIZE + xi) * 3
	if i >= 0 and i + 2 < gen.ground.size():
		return Color8(gen.ground[i], gen.ground[i + 1], gen.ground[i + 2])
	return BeyondWorldGen.GROUND_COLORS[b]


func tick(delta: float, _d: float) -> void:
	var p := you()
	var eye := EYE_AT
	var off := p - eye
	var dist := off.length()
	var before := p.z < eye.z + 1.0        # on the side it can see
	# Breathing: in, a pause, a long way out.
	var was := _breath
	if _hold > 0.0:
		_hold -= delta
	else:
		_breath = fposmod(_breath + delta / 9.5, 1.0)
		if was > _breath:
			sound("breath_in", eye, -5.0, 1.0, 80.0)
		elif was < 0.5 and _breath >= 0.5:
			sound("breath_out", eye, -3.0, 1.0, 80.0)
	var air := smoothstep(0.0, 0.42, _breath) * (1.0 - smoothstep(0.5, 0.98, _breath))
	_hill.scale = Vector3(1.0 + air * 0.004, 1.0 + air * 0.022, 1.0 + air * 0.006)
	# The lid.
	var near := before and dist < 21.0
	if near:
		if _open < 0.02 and _want <= 0.0:
			_hold = 5.0                       # it has heard you
			sound("lid", eye, -2.0, 1.0, 60.0)
			shake(0.18, 40.0)
			_seen = 0.0
		_seen += delta
		_want = 0.30 if _seen < 3.2 else (1.0 if dist < 12.0 else 0.72)
	else:
		_want = 0.0 if not (night() > 0.5 and before and dist < 48.0) else 0.22
	_blink -= delta
	var goal := _want
	if _blink < 0.16 and _want > 0.25:
		goal = 0.05
	if _blink < 0.0:
		_blink = rng.randf_range(4.0, 11.0)
	_open = move_toward(_open, goal, delta * (5.5 if goal == 0.05 else (0.24 if goal > _open else 0.45)))
	_up.rotation.x = _open * 0.66
	_low.rotation.x = -_open * 0.52
	# Its gaze: late, heavy, and then exactly on you.
	var to := (_face.global_transform.affine_inverse() * (player.global_position + Vector3(0, 1.4, 0))).normalized()
	if not near and _want <= 0.0:
		to = Vector3(sin(_t() * 0.31) * 0.35, sin(_t() * 0.47) * 0.12, -1.0).normalized()      # dreaming
	to = (to * Vector3(1, 0.8, 1)).normalized()
	if to.z > -0.55:
		to = Vector3(to.x, to.y, -0.55).normalized()
	_gaze = _gaze.slerp(to, clampf(delta * (2.6 if near else 0.8), 0.0, 1.0)).normalized()
	_look.set_shader_parameter("gaze", _gaze)
	_look.set_shader_parameter("pupil", clampf(remap(dist, 6.0, 24.0, 0.10, 0.75) + night() * 0.15, 0.08, 0.9))
	_look.set_shader_parameter("shine", 0.45 + 1.35 * night())
	# Stay long enough and it weeps.
	if _seen > 14.0 and _tear == null and not memory().get("kept", false):
		_drop_tear()


func _t() -> float:
	return Time.get_ticks_msec() * 0.001


func _drop_tear() -> void:
	_tear = Node3D.new()
	add_child(_tear)
	var m := SphereMesh.new()
	m.radius = 0.24
	m.height = 0.5
	var mi := MeshInstance3D.new()
	mi.mesh = m
	var wet := StandardMaterial3D.new()
	wet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wet.albedo_color = Color(0.22, 0.34, 0.40, 0.42)
	wet.roughness = 0.03
	wet.metallic_specular = 1.0
	wet.rim_enabled = true
	wet.rim = 1.0
	wet.rim_tint = 0.2
	wet.emission_enabled = true
	wet.emission = Color(0.10, 0.17, 0.20)
	mi.material_override = wet
	_tear.add_child(mi)
	lamp(Vector3(0, 0.2, 0), Color(0.6, 0.85, 1.0), 0.8, 3.0, _tear)
	sound("tear", EYE_AT, 0.0, 1.0, 50.0)
	var tw := create_tween()
	_tear.position = Vector3(2.9, 2.2, -17.6)
	tw.tween_property(_tear, "position", Vector3(4.4, 1.2, -18.4), 1.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(_tear, "position", Vector3(5.6, g(5.6, -19.4) + 0.2, -19.4), 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
