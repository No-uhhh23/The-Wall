extends RefCounted
## A chest that bites: the body of the mimic. The box is the very chest that stood
## there (LootCache hands its nodes over, so waking costs nothing); this grows what
## was folded up inside it: gums, teeth, a throat, eyes, four short legs and a tongue
## far too long for it.
##
## MobRig calls build() instead of drawing a plan, and pose() instead of its walk
## and its death (rig.guest). Chest space: front toward +Z, floor at y 0; the box
## stands turned round inside the rig, whose front is -Z.
## Test: tests/mimic_test.gd

const KINDS := ["footlocker", "trunk", "traveller", "ornate"]
const STAND := 0.21              # how high the legs lift it
const LINKS := 8                 # joints of the tongue
const TONGUE := 0.86             # its length at rest
const REACH := 3.4               # ... and lashed out, from the lip
const AJAR := 0.5

const GUM := Color(0.60, 0.30, 0.30)
const DEEP := Color(0.19, 0.08, 0.10)
const TONGUE_COL := Color(0.76, 0.46, 0.47)
const TOOTH := Color(0.94, 0.89, 0.77)
const TOOTH_ROOT := Color(0.74, 0.60, 0.44)
const LEG := Color(0.50, 0.375, 0.35)

var size := Vector3(1.0, 0.5, 0.6)      # width, height of the rim, depth
var meshes := {}
var box: Node3D                  # the chest: body, lid and all that grew in it
var lid: Node3D
var rig: MobRig

var _lid_at := 0.0
var _up := 0.0                   # 0 a chest, 1 on its feet
var _bones: Skeleton3D
var _legs: Array[Node3D] = []
var _grown: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _blink := 2.0


# ------------------------------------------------------------------ what it is made of

## Works out the shapes for a chest (ChestModels' info). Safe on a worker.
func prepare(info: Dictionary) -> void:
	var hinge: Vector3 = info.hinge
	size = Vector3((info.size as Vector3).x - 0.03, hinge.y, -hinge.z * 2.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	meshes = {"maw": _maw(rng), "lid": _palate(rng), "tongue": _tongue(), "leg": _leg()}


## A skin through rings: `path` its middle, `rad` (sideways, upward) at each point.
static func _loft(st: SurfaceTool, path: Array, rad: Array, sides: int, tint: Callable, up := Vector3.UP) -> void:
	var rings: Array = []
	for i in path.size():
		var along: Vector3 = ((path[mini(i + 1, path.size() - 1)] as Vector3) - (path[maxi(i - 1, 0)] as Vector3)).normalized()
		var side := along.cross(up).normalized()
		var top := side.cross(along)
		var ring: Array = []
		for k in sides:
			var a := TAU * k / sides
			ring.append((path[i] as Vector3) + side * cos(a) * (rad[i] as Vector2).x + top * sin(a) * (rad[i] as Vector2).y)
		rings.append(ring)
	for i in path.size() - 1:
		var f0 := float(i) / (path.size() - 1)
		var f1 := float(i + 1) / (path.size() - 1)
		for k in sides:
			var n := (k + 1) % sides
			var v := float(k) / sides
			for e: Array in [[rings[i][k], f0], [rings[i][n], f0], [rings[i + 1][n], f1], [rings[i][k], f0], [rings[i + 1][n], f1], [rings[i + 1][k], f1]]:
				st.set_color((tint.call(e[1], v) as Color).srgb_to_linear())
				st.add_vertex(e[0])


## A tooth: thick at the root, a little curved, worn at the tip.
static func _tooth(st: SurfaceTool, root: Vector3, to: Vector3, r: float, curl: Vector3) -> void:
	var path := []
	var rad := []
	for i in 6:
		var f := i / 5.0
		path.append(root + to * f + curl * f * f)
		rad.append(Vector2.ONE * r * (1.0 - pow(f, 1.6) * 0.93) * (0.92 if i == 0 else 1.0))
	_loft(st, path, rad, 7, func(f: float, _v: float) -> Color: return TOOTH_ROOT.lerp(TOOTH, smoothstep(0.05, 0.5, f)),
		Vector3.RIGHT if absf(to.normalized().x) < 0.8 else Vector3.BACK)


## A sheet over u, v in 0..1.
static func _sheet(st: SurfaceTool, nu: int, nv: int, at: Callable, tint: Callable, flip := false) -> void:
	for i in nu:
		for k in nv:
			var q := [[i, k], [i + 1, k], [i + 1, k + 1], [i, k], [i + 1, k + 1], [i, k + 1]]
			if flip:
				q.reverse()
			for e: Array in q:
				var u := float(e[0]) / nu
				var v := float(e[1]) / nv
				st.set_color((tint.call(u, v) as Color).srgb_to_linear())
				st.add_vertex(at.call(u, v))


## Round the mouth from the back left corner along the front to the back right one,
## `f` 0..1. [place, which way is out]
func _rim(f: float, inset: float) -> Array:
	var hw := size.x * 0.5 - inset
	var hd := size.z * 0.5 - inset
	var side := hd * 1.7
	var total := side * 2.0 + hw * 2.0
	var s := f * total
	if s < side:
		return [Vector3(-hw, 0, hd - side + s), Vector3.LEFT]
	if s < side + hw * 2.0:
		return [Vector3(-hw + s - side, 0, hd), Vector3.BACK]
	return [Vector3(hw, 0, hd - (s - side - hw * 2.0)), Vector3.RIGHT]


func _gums(st: SurfaceTool, y: float, r: float, rng: RandomNumberGenerator, down: float) -> void:
	var path := []
	var rad := []
	var ph := rng.randf() * TAU
	for i in 45:
		var f := i / 44.0
		var p: Vector3 = _rim(f, 0.055)[0]
		path.append(p + Vector3(0, y - down * 0.006 * sin(f * 70.0 + ph), 0))
		rad.append(Vector2(r * (1.0 + 0.2 * sin(f * 61.0 + ph)), r * (0.85 + 0.22 * sin(f * 88.0))) * (0.45 + 0.55 * smoothstep(0.0, 0.08, minf(f, 1.0 - f))))
	_loft(st, path, rad, 7, func(f: float, v: float) -> Color: return GUM.lerp(DEEP, 0.25 + 0.25 * sin(v * TAU) * down).lightened(0.05 * sin(f * 50.0)))


func _teeth(st: SurfaceTool, y: float, count: int, rng: RandomNumberGenerator, down: float) -> void:
	for i in count:
		var f := (i + (0.5 if down > 0.0 else 0.0) + 0.35) / (count + 0.4) + rng.randf_range(-0.008, 0.008)
		var e := _rim(clampf(f, 0.02, 0.98), 0.052)
		var out: Vector3 = e[1]
		var fang := (i % 4 == 1)
		var l := rng.randf_range(0.065, 0.095) * (1.75 if fang else 1.0)
		var side := out.cross(Vector3.UP) * rng.randf_range(-0.18, 0.18)
		var to := (Vector3(0, -down, 0) + out * rng.randf_range(0.05, 0.28) + side).normalized() * l
		_tooth(st, (e[0] as Vector3) + Vector3(0, y, 0), to, 0.023 if fang else rng.randf_range(0.015, 0.02), -out * l * 0.28)


func _done(flesh: SurfaceTool, teeth: SurfaceTool) -> ArrayMesh:
	flesh.generate_normals()
	var out := flesh.commit()
	if teeth:
		teeth.generate_normals()
		teeth.commit(out)
	return out


func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	return st


## The lower half of the mouth: gums, teeth and a throat that goes down into the dark.
func _maw(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := _begin()
	var tt := _begin()
	var h := size.y
	var hw := size.x * 0.5 - 0.05
	var hd := size.z * 0.5 - 0.05
	_sheet(st, 14, 18, func(u: float, v: float) -> Vector3:
		var r := 1.0 - u          # from the rim in and down
		var a := v * TAU
		var c := Vector2(cos(a), sin(a))
		var sq := 1.0 / maxf(absf(c.x), absf(c.y))      # square at the rim, round below
		c *= lerpf(1.0, sq, r * r) * (0.12 + 0.88 * r)
		var fold := 0.012 * sin(u * 34.0) * smoothstep(0.1, 0.4, u)
		return Vector3(c.x * hw * (1.0 + fold), h - 0.025 - pow(u, 1.3) * 0.36, c.y * hd * (1.0 + fold)),
		func(u: float, _v: float) -> Color: return GUM.lerp(DEEP, smoothstep(0.0, 0.62, u) * (0.9 + 0.1 * sin(u * 34.0))), true)
	_gums(st, h - 0.012, 0.036, rng, -1.0)
	_teeth(tt, h + 0.008, 19, rng, -1.0)
	return _done(st, tt)


## The upper half, under the lid: a ridged palate. In the lid's space (hinge at 0).
func _palate(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := _begin()
	var tt := _begin()
	var hw := size.x * 0.5 - 0.05
	var hd := size.z * 0.5
	_sheet(st, 22, 12, func(u: float, v: float) -> Vector3:
		var x := v * 2.0 - 1.0
		var z := u * 2.0 - 1.0
		var edge := (1.0 - pow(absf(x), 4.0)) * (1.0 - pow(absf(z), 6.0))
		var ridge := 0.011 * maxf(sin(z * 15.0 + x * x * 2.4), -0.3) * edge
		return Vector3(x * hw, -0.004 - 0.034 * edge - ridge, hd + z * (hd - 0.05)),
		func(u: float, v: float) -> Color:
			return GUM.lerp(DEEP, 0.18 + 0.5 * smoothstep(0.7, 0.0, u) + 0.2 * pow(absf(v * 2.0 - 1.0), 2.0)), false)
	st.set_smooth_group(1)
	var t := Transform3D(Basis(), Vector3(0, 0, hd))
	var gum := _begin()
	_gums(gum, -0.016, 0.032, rng, 1.0)
	_teeth(tt, -0.03, 18, rng, 1.0)
	gum.generate_normals()
	st.generate_normals()
	tt.generate_normals()
	var out := SurfaceTool.new()
	out.begin(Mesh.PRIMITIVE_TRIANGLES)
	out.append_from(st.commit(), 0, Transform3D())
	out.append_from(gum.commit(), 0, t)
	var mesh := out.commit()
	var teeth := SurfaceTool.new()
	teeth.begin(Mesh.PRIMITIVE_TRIANGLES)
	teeth.append_from(tt.commit(), 0, t)
	teeth.commit(mesh)
	return mesh


## Flat, with a furrow down the middle and a blunt split tip; one joint every link.
func _tongue() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var n := LINKS * 3
	var sides := 14
	var put := func(i: int, k: int) -> void:
		var f := float(i) / n
		var a := TAU * k / sides
		var wide := lerpf(0.115, 0.075, f) * (0.7 + 0.3 * smoothstep(0.0, 0.2, f)) * sqrt(maxf(1.0 - pow(f, 9.0), 0.0))
		var thick := lerpf(0.05, 0.022, f) * sqrt(maxf(1.0 - pow(f, 12.0), 0.0))
		var furrow := maxf(sin(a), 0.0) * exp(-pow(cos(a) * 3.2, 2.0)) * 0.5
		var p := Vector3(cos(a) * wide, sin(a) * thick * (1.0 - furrow), f * TONGUE)
		var j := f * LINKS
		var b := mini(int(j), LINKS - 1)
		var w := j - b
		var nxt := mini(b + 1, LINKS - 1)
		st.set_bones(PackedInt32Array([b, nxt, 0, 0]))
		st.set_weights(PackedFloat32Array([1.0 - w, w, 0, 0]))
		st.set_color(TONGUE_COL.lerp(GUM, (1.0 - f) * 0.6 + furrow * 0.6).lerp(DEEP, 0.25 * maxf(-sin(a), 0.0)).srgb_to_linear())
		st.add_vertex(p)
	for i in n:
		for k in sides:
			var m := (k + 1) % sides
			for e: Array in [[i, k], [i + 1, m], [i, m], [i, k], [i + 1, k], [i + 1, m]]:
				put.call(e[0], e[1])
	st.generate_normals()
	return st.commit()


## A short crooked leg reaching out along +X from the hip and down to three claws.
func _leg() -> ArrayMesh:
	var st := _begin()
	var tt := _begin()
	var knee := Vector3(0.17, 0.09, 0.0)
	var foot := Vector3(0.205, -STAND - 0.02, 0.0)
	_loft(st, [Vector3(-0.08, -0.01, 0), Vector3(0.0, 0.03, 0), Vector3(0.09, 0.075, 0), knee, knee.lerp(foot, 0.25) + Vector3(0.035, 0.0, 0), knee.lerp(foot, 0.6) + Vector3(0.018, 0, 0), foot + Vector3(0, 0.045, 0), foot + Vector3(0, 0.012, 0)],
		[Vector2(0.05, 0.05), Vector2(0.062, 0.06), Vector2(0.052, 0.05), Vector2(0.046, 0.05), Vector2(0.036, 0.04), Vector2(0.027, 0.028), Vector2(0.034, 0.034), Vector2(0.02, 0.02)], 9,
		func(f: float, v: float) -> Color: return LEG.lightened(0.06 * sin(f * 21.0 + v * 9.0)).lerp(DEEP, 0.3 * f), Vector3.BACK)
	for k in 3:
		var a := (k - 1) * 0.75
		var out := Vector3(cos(a), 0, sin(a))
		var at := foot + Vector3(0, 0.032, 0)
		_loft(st, [at - out * 0.01, at + out * 0.04 + Vector3(0, 0.012, 0), at + out * 0.075 + Vector3(0, -0.004, 0)],
			[Vector2(0.018, 0.018), Vector2(0.021, 0.02), Vector2(0.012, 0.012)], 7, func(_f: float, _v: float) -> Color: return LEG.lerp(DEEP, 0.35))
		_tooth(tt, at + out * 0.066 + Vector3(0, 0.002, 0), out * 0.06 + Vector3(0, 0.004, 0), 0.012, Vector3(0, -0.032, 0))
	return _done(st, tt)


# ------------------------------------------------------------------ putting it on

## Takes over a standing chest: its body and lid move into this one.
func wear(chest: Node3D, chest_lid: Node3D) -> void:
	box = Node3D.new()
	box.name = "Box"
	lid = chest_lid
	for c in chest.get_children():
		if c is Node3D and not c is Light3D:
			c.reparent(box, false)


func build(to: MobRig) -> void:
	rig = to
	if box == null:            # nobody's chest: one of its own
		box = Node3D.new()
		box.name = "Box"
		var info := ChestModels.make(box, "trunk", 3)
		lid = info.pivot
		prepare(info)
	var root := rig._piv(rig, "root", Vector3.ZERO)
	var body := rig._piv(root, "body", Vector3.ZERO)
	body.add_child(box)
	box.rotation.y = PI
	var flesh := _stuff({"specular_strength": 0.4, "specular_glossiness": 60.0, "rim_strength": 0.3, "paint_strength": 0.14}, 0.35)
	var hide := _stuff({"specular_strength": 0.08, "specular_glossiness": 20.0, "rim_strength": 0.25, "paint_strength": 0.4}, 0.3)
	var bone := _stuff({"specular_strength": 0.6, "specular_glossiness": 50.0, "rim_strength": 0.2, "paint_strength": 0.12}, 0.2)
	rig._flash_mats = [flesh, hide, bone]
	_grown.append(_part(box, "maw", flesh, bone))
	_grown.append(_part(lid, "lid", flesh, bone))
	for x: float in [-1.0, 1.0]:
		for z: float in [1.0, -1.0]:
			var hip := Node3D.new()
			hip.position = Vector3(x * (size.x * 0.5 - 0.09), 0.05, z * (size.z * 0.5 - 0.1))
			hip.set_meta("yaw", atan2(-z * 0.62, x))
			box.add_child(hip)
			_part(hip, "leg", hide, bone)
			_legs.append(hip)
	_bones = Skeleton3D.new()
	_bones.name = "Tongue"
	_bones.position = Vector3(0, size.y - 0.075, -size.z * 0.18)
	var skin := Skin.new()
	for i in LINKS:
		_bones.add_bone("t%d" % i)
		if i:
			_bones.set_bone_parent(i, i - 1)
		_bones.set_bone_rest(i, Transform3D(Basis(), Vector3(0, 0, TONGUE / LINKS if i else 0.0)))
		skin.add_bind(i, Transform3D(Basis(), Vector3(0, 0, -TONGUE / LINKS * i)))
	box.add_child(_bones)
	var t := _part(_bones, "tongue", flesh, null)
	t.skin = skin
	t.skeleton = NodePath("..")
	t.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2, REACH + 2))
	# two eyes set in the palate, behind the upper teeth
	for x: float in [-1.0, 1.0]:
		var e := Node3D.new()
		e.position = Vector3(x * size.x * 0.21, -0.03, size.z * 0.60)
		lid.add_child(e)
		rig._ell(e, rig.mat_eye, Vector3.ZERO, Vector3(0.062, 0.042, 0.062))
		rig._ell(e, rig.mat_dark, Vector3(0, -0.034, 0.012), Vector3(0.011, 0.014, 0.045))
		rig._ell(e, flesh, Vector3(0, 0.004, -0.052), Vector3(0.078, 0.036, 0.036))      # the lid of the eye
		_eyes.append(e)
	rig._eye_energy *= 0.4      # the pupils must still read
	rig.mouth = Marker3D.new()
	rig.mouth.position = Vector3(0, size.y, size.z * 0.5)
	box.add_child(rig.mouth)
	pose(0.0)


func _stuff(opts: Dictionary, rim: float) -> ShaderMaterial:
	var m := ArtStyle.creature(Color.WHITE, opts.merged({"use_vertex_color": true}))
	m.next_pass = ArtStyle.outline(1.2)
	m.set_meta("rim", rim)
	return m


func _part(on: Node3D, id: String, flesh: Material, bone: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = id.capitalize()
	mi.mesh = meshes[id]
	mi.set_surface_override_material(0, flesh)
	if bone:
		mi.set_surface_override_material(1, bone)
	on.add_child(mi)
	return mi


# ------------------------------------------------------------------ how it moves

## Left alone it folds itself up and is a chest again.
func _awake() -> bool:
	var m := rig.get_parent()
	return not m is Mob or not (m as Mob).state in [Mob.State.IDLE, Mob.State.WANDER]


func pose(delta: float) -> void:
	if rig.dead:
		_die()
		return
	_up = move_toward(_up, 1.0 if _awake() else 0.0, delta * (4.0 if _awake() else 1.2))
	var t := rig._t
	var up := smoothstep(0.0, 1.0, _up)
	var run := clampf(rig._gait * 1.3, 0.0, 1.0)
	rig._phase += delta * (5.0 + 13.0 * run) * up
	var ph := rig._phase
	var step := run * up
	var y := STAND * up + 0.035 * step * absf(sin(ph)) + 0.008 * sin(t * 2.6) * up
	var z := 0.0
	var pitch := 0.05 * sin(ph * 2.0) * step
	var roll := 0.085 * sin(ph) * step
	var yaw := 0.05 * sin(ph) * step
	var open := (AJAR + 0.07 * sin(t * 2.6) + 0.16 * step * absf(sin(ph))) * up
	var out := 0.0             # how far the tongue is flung
	var lick := 0.35 * (1.0 - step) * up
	var fold := 0.0
	var squash := 0.0
	var w := rig.wind
	var s := rig.strike
	match rig.action:
		&"bite":
			var gape := w if rig.act_phase == 0 else 0.0
			var snap := sin(clampf(rig.act_pt, 0.0, 1.0) * PI * 0.5) if rig.act_phase == 1 else 1.0
			open = lerpf(open, 1.35, gape)
			pitch += 0.34 * gape
			z += 0.14 * gape
			if rig.act_phase >= 1:
				open = lerpf(1.35, 0.03, smoothstep(0.35, 1.0, snap)) if rig.act_phase == 1 else lerpf(open, 0.03, s)
				z -= 0.42 * s
				pitch -= 0.30 * s
				y += 0.16 * sin(clampf(s, 0.0, 1.0) * PI)
			lick = -0.45 * maxf(w, s)
		&"lash":
			open = lerpf(open, 1.05, maxf(w, s))
			pitch += 0.2 * w - 0.12 * s
			out = s
			lick = 0.35 - 0.8 * w
		&"slam":
			if rig.act_phase == 0:
				squash = w
				fold = 0.7 * w
				open = lerpf(open, 0.1, w)
			elif rig.act_phase == 1:
				var arc := sin(rig.act_pt * PI)
				y += 0.95 * arc
				pitch += 0.4 * cos(rig.act_pt * PI)
				open = 0.9 * arc
				fold = -0.4 * arc
			else:
				squash = s * 0.8
				fold = 0.75 * s
				open = lerpf(open, 0.12, s)
		&"alert":              # it was never a chest
			var a := maxf(w, s)
			open = lerpf(open, 1.5, a) + 0.09 * sin(t * 55.0) * a
			pitch += 0.26 * a
			roll += 0.03 * sin(t * 47.0) * a
			lick = lerpf(lick, 0.9, a)
	pitch += 0.22 * rig.flinch
	open += 0.35 * rig.flinch
	y -= STAND * 0.62 * fold * up
	rig._pose("body", Vector3(pitch, yaw, roll), Vector3(0, maxf(y, 0.0), z))
	box.scale = Vector3(1.0 + 0.07 * squash, 1.0 - 0.12 * squash, 1.0 + 0.07 * squash)
	_open_to(open, up, delta)
	_walk(ph, step, fold, up)
	_tongue_pose(lick, out, up)


func _open_to(open: float, up: float, delta: float) -> void:
	_lid_at = lerpf(_lid_at, open, 1.0 if delta <= 0.0 else clampf(delta * 26.0, 0.0, 1.0))
	lid.rotation.x = -maxf(_lid_at, 0.0)
	var there := up > 0.02
	for g in _grown:
		g.visible = there
	_bones.visible = there
	_blink -= delta
	if _blink < -0.13:
		_blink = randf_range(1.6, 4.5)
	for e in _eyes:
		e.visible = there
		e.scale.z = 0.12 if _blink < 0.0 or rig.flinch > 0.45 else 1.0


func _walk(ph: float, step: float, fold: float, up: float) -> void:
	for i in _legs.size():
		var hip := _legs[i]
		var side := 1.0 if i >= 2 else -1.0
		var beat := ph + (PI if i in [0, 3] else 0.0)      # corners across move together
		var lift := maxf(sin(beat), 0.0) * step
		hip.visible = up > 0.03
		hip.scale = Vector3.ONE * maxf(up, 0.05)
		hip.rotation = Vector3(0, float(hip.get_meta("yaw")) - side * cos(beat) * 0.42 * step, 0)
		hip.rotate_object_local(Vector3.BACK, 0.5 * lift + 0.75 * fold + 0.9 * (1.0 - up))


func _tongue_pose(lick: float, out: float, up: float, limp := 0.0) -> void:
	var t := rig._t
	var link := TONGUE / LINKS
	lick = clampf(lick, -0.6, 1.0)
	var far := clampf(0.62 + lick, 0.0, 1.0) * up          # drawn in, or hanging over the lip
	var long := lerpf(lerpf(0.3, 1.0, far), REACH / TONGUE, out)
	for i in LINKS:
		var f := float(i) / (LINKS - 1)
		# up over the teeth, then down outside, the tip curling; flung out, nearly straight
		var over: float = [-0.38, 0.0, 0.12, 0.30, 0.42, 0.34, -0.20, -0.42][i]
		var bend := lerpf(-0.12 if i == 0 else 0.04, over + 0.10 * sin(t * 2.1 - f * 2.0) * smoothstep(0.4, 1.0, f), smoothstep(0.55, 1.0, far))
		bend = lerpf(bend, (-0.12 if i == 0 else 0.0) + 0.03 * sin(f * 9.0 + t * 20.0), out)
		bend = lerpf(bend, [-0.40, 0.02, 0.14, 0.40, 0.55, 0.42, 0.12, -0.10][i], limp)
		var sway := (0.16 * sin(t * 3.1 - f * 3.0) * (0.3 + lick)) * (1.0 - out) * (1.0 - limp) + 0.1 * limp
		_bones.set_bone_pose_position(i, Vector3(0, 0, link * long if i else 0.0))
		_bones.set_bone_pose_rotation(i, Quaternion.from_euler(Vector3(bend, sway, 0)))
		_bones.set_bone_pose_scale(i, Vector3.ONE)


## Rears up, drops, and lies there with its lid thrown back and its tongue out.
func _die() -> void:
	var t := rig._death_t
	var rear := smoothstep(0.0, 0.18, t) * (1.0 - smoothstep(0.2, 0.42, t))
	var fall := smoothstep(0.16, 0.42, t)
	var b := MobDeath._bounce(t, 0.42, 0.07)
	var shake := MobDeath._shake(t, 0.42, 1.5, 0.05)
	rig._pose("body", Vector3(0.45 * rear, 0.0, 0.10 * fall * rig.fall_side + shake), Vector3(0, STAND * (1.0 - fall) + 0.12 * rear + b + 0.025 * fall, 0))
	box.scale = Vector3.ONE
	lid.rotation.x = -(lerpf(AJAR + 0.8 * rear, 1.72, smoothstep(0.35, 0.62, t)) + b)
	for i in _legs.size():
		var hip := _legs[i]
		hip.scale = Vector3.ONE
		hip.rotation = Vector3(0, float(hip.get_meta("yaw")), 0)
		hip.rotate_object_local(Vector3.BACK, 0.78 * fall + 0.12 * sin(t * 26.0 + i) * smoothstep(1.4, 0.4, t))
	for e in _eyes:
		e.scale.z = lerpf(1.0, 0.1, smoothstep(0.7, 1.5, t))
	_tongue_pose(1.0, 0.0, 1.0, smoothstep(0.3, 0.8, t))
