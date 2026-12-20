extends Node3D
## Lily's land (the Apothecary class): the shop "Moss & Wildflower" on the
## Cliff Walk, its logo carved into a slice of timber by the gate, and a back
## door onto a fenced field of flowers and herbs. main.gd adds it only for a
## class that starts in town. It stands on the Cliffside Row plot PLOT, which
## HomesteadSite leaves alone for her.
##
## Picking and potions come later: `herb_spots` lists what grows where.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Herbs := preload("res://scripts/plants/herbs.gd")
const LOGO := preload("res://textures/apothecary/moss_wildflower_logo.png")
const PLOT := 3                              # Homestead.PLOTS index she lives on
const AT := Vector2(-140.0, 12.5)            # middle of the shop; the door faces +Z
const YARD := Rect2(-150.8, -11.8, 21.6, 34.0)
const FIELD := Rect2(-149.6, -10.8, 19.2, 16.6)
const GATE_HALF := 1.3
const PATH_HALF := 0.95
const ROW := 1.3
const SHOP := {"name": "LilysApothecary", "w": 9.5, "d": 8.0, "floors": 2, "h1": 3.8, "hu": 2.9, "yaw": 0.0,
	"wall": "stone_warm", "upper": "plaster", "timber": true, "roof": "shingle_moss", "kind": "apothecary",
	"goods": "potions", "title": "", "back_door": true, "ivy": true, "flowers": true, "chimney": true, "seed": 777}

var arrival := Vector3.ZERO       # where she stands when the game loads
var front_door := Vector3.ZERO
var back_door := Vector3.ZERO
var field_middle := Vector3.ZERO
var herb_spots: Array = []        # [kind, Vector3]
var _g: TownGround


static func lives_here() -> bool:
	return ClassCatalog.starts_in_town(PlayerChoice.class_id)


func build(town: Node3D) -> void:
	name = "ApothecaryHome"
	_g = town.ground
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var hx: float = SHOP.w * 0.5 + 0.3
	var hz: float = SHOP.d * 0.5 + 0.3
	var base := -INF
	var low := INF
	for ix in 9:
		for iz in 9:
			var h := _gy(AT.x + lerpf(-hx, hx, ix / 8.0), AT.y + lerpf(-hz, hz, iz / 8.0))
			base = maxf(base, h)
			low = minf(low, h)
	base += 0.04
	var spec := SHOP.duplicate()
	spec["pos"] = Vector3(AT.x, base, AT.y)
	await TownBuilding.build(self, spec)
	await Pace.rest("apothecary: shop")

	var tm := TownMesh.new()
	tm.box(Vector3(AT.x, (base + low - 0.6) * 0.5, AT.y), Vector3(hx * 2.0, base - low + 0.6, hz * 2.0), "stone_dark")
	_steps(tm, Vector3(AT.x, base, AT.y + hz), 1.0)
	_steps(tm, Vector3(AT.x, base, AT.y - hz), -1.0)
	var x0 := YARD.position.x
	var x1 := YARD.end.x
	var z0 := YARD.position.y
	var z1 := YARD.end.y
	TownProps.fence(tm, [Vector2(AT.x - GATE_HALF, z1), Vector2(x0, z1), Vector2(x0, z0), Vector2(x1, z0),
		Vector2(x1, z1), Vector2(AT.x + GATE_HALF, z1)], _g, rng)
	# stepping stones from the gate to the door
	var z := z1 - 0.3
	while z > AT.y + hz + 1.2:
		var sx := AT.x + rng.randf_range(-0.22, 0.22)
		tm.box(Vector3(sx, _gy(sx, z) + 0.02, z), Vector3(rng.randf_range(0.75, 1.05), 0.1, rng.randf_range(0.5, 0.62)), "flagstone",
			Vector3(0, rng.randf_range(-14, 14), 0), false)
		z -= 0.85
	_sign(tm, Vector3(AT.x + 3.6, 0, z1 - 1.3))
	tm.commit(self, "Mesh")
	await Pace.rest("apothecary: yard")
	_clear_grass(town)
	_soil()
	await Pace.rest("apothecary: soil")
	_plant(rng)
	arrival = _on(AT.x, z1 - 0.9) + Vector3(0, 0.6, 0)
	front_door = Vector3(AT.x, base, AT.y + SHOP.d * 0.5)
	back_door = Vector3(AT.x, base, AT.y - SHOP.d * 0.5)
	field_middle = _on(AT.x, FIELD.get_center().y)
	var mk := Marker3D.new()
	mk.name = "HomeCompass"
	mk.position = front_door
	mk.set_meta("compass_kind", "land")
	mk.set_meta("compass_label", "Moss & Wildflower")
	mk.add_to_group("compass_markers")
	add_child(mk)
	await Pace.rest("apothecary: flowers")


func _gy(x: float, z: float) -> float:
	return _g.height(x, z)


func _on(x: float, z: float) -> Vector3:
	return Vector3(x, _gy(x, z), z)


## Steps down from a doorway, out along dir (+1 or -1 on Z), with an unseen
## ramp over them: characters don't climb ledges.
func _steps(tm: TownMesh, door: Vector3, dir: float) -> void:
	const SLOPE := 0.5
	var run := 0.0
	while run < 6.0 and door.y - SLOPE * run > _gy(door.x, door.z + dir * run) + 0.02:
		run += 0.05
	var rise := door.y - _gy(door.x, door.z + dir * run)
	if rise < 0.06 or run < 0.1:
		return
	var n := clampi(int(ceil(rise / 0.17)), 1, 12)
	var tread := run / n
	for k in n:
		var top := door.y - rise * float(k + 1) / (n + 1)
		var z := door.z + dir * tread * (k + 0.5)
		var bottom := _gy(door.x, z) - 0.3
		tm.box(Vector3(door.x, (top + bottom) * 0.5, z), Vector3(2.2, top - bottom, tread), "stone_dark", Vector3.ZERO, false)
	var ramp := BoxShape3D.new()
	ramp.size = Vector3(2.2, 0.1, sqrt(run * run + rise * rise) + 0.1)
	tm.add_shape(ramp, Transform3D(Basis(Vector3.RIGHT, dir * atan2(rise, run)),
		Vector3(door.x, door.y - rise * 0.5 - 0.05, door.z + dir * run * 0.5)))


## The shop sign: a thick slice of a trunk with the logo cut into both faces,
## hung between two posts.
func _sign(tm: TownMesh, at: Vector3) -> void:
	const R := 0.85
	const MID := 1.5
	var foot := _gy(at.x, at.z)
	for sx in [-1.0, 1.0]:
		var p := _on(at.x + sx * 1.12, at.z)
		tm.cyl(p + Vector3(0, -0.3, 0), 0.1, 3.0, "log", 9)
		tm.box(p + Vector3(0, 0.04, 0), Vector3(0.42, 0.2, 0.38), "stone_big", Vector3(0, sx * 17.0, 0), false)
	tm.box(Vector3(at.x, foot + 2.62, at.z), Vector3(2.75, 0.15, 0.17), "timber", Vector3(0, 0, 1.2), false)
	for sx in [-0.42, 0.42]:
		tm.cyl(Vector3(at.x + sx, foot + MID + 0.66, at.z), 0.016, 0.42, "iron", 5, -1.0, false, false)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/carved_logo.gdshader")
	mat.set_shader_parameter("logo", LOGO)
	var mi := MeshInstance3D.new()
	mi.name = "CarvedSign"
	mi.mesh = _slab(R, 0.11)
	mi.material_override = mat
	mi.position = Vector3(at.x, foot + MID, at.z)
	add_child(mi)
	var back := mi.duplicate() as MeshInstance3D   # its other face, so the logo reads from the shop too
	back.name = "CarvedSignBack"
	back.rotation.y = PI
	add_child(back)


## One half of the slice: a face in the XY plane looking along +Z and the bark
## round it. The rim is uneven, the same when turned round to make the back.
func _slab(r: float, thick: float) -> ArrayMesh:
	const N := 72
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim := []
	for i in N + 1:
		var a := TAU * (i % N) / N
		var rr := r * (1.0 + 0.022 * cos(4.0 * a) + 0.014 * cos(10.0 * a) + 0.012 * sin(7.0 * a) + 0.008 * sin(23.0 * a))
		rim.append(Vector3(cos(a) * rr, sin(a) * rr, 0.0))
	var zf := Vector3(0, 0, thick * 0.5)
	for i in N:
		var a: Vector3 = rim[i]
		var b: Vector3 = rim[i + 1]
		st.set_color(Color(0, 0, 0))
		for v: Vector3 in [Vector3.ZERO, b * 0.975, a * 0.975]:
			st.set_normal(Vector3.BACK)
			st.add_vertex(v + zf)
		st.set_color(Color(1, 0, 0))
		var za := zf * 0.75
		for q: Array in [[a * 0.975 + zf, b * 0.975 + zf, b + za, a + za], [a + za, b + za, b, a]]:
			for k: int in [0, 1, 2, 0, 2, 3]:
				st.set_normal((q[k] as Vector3).normalized())
				st.add_vertex(q[k])
	return st.commit()


## No turf through the shop floor or the dug beds. The grass belongs to the
## cached town, so this thins a copy.
func _clear_grass(town: Node3D) -> void:
	var grass := town.get_node_or_null("Grass")
	if grass == null:
		return
	var shop := Rect2(AT.x - SHOP.w * 0.5 - 0.8, AT.y - SHOP.d * 0.5 - 0.8, SHOP.w + 1.6, SHOP.d + 1.6)
	var nothing := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0))
	for mmi in grass.get_children():
		if not mmi is MultiMeshInstance3D or mmi.multimesh == null or mmi.multimesh.instance_count == 0:
			continue
		var o: Vector3 = mmi.multimesh.get_instance_transform(0).origin
		if Vector2(o.x, o.z).distance_to(YARD.get_center()) > 60.0:
			continue
		var mm: MultiMesh = null
		for i in mmi.multimesh.instance_count:
			var at: Vector3 = mmi.multimesh.get_instance_transform(i).origin
			var q := Vector2(at.x, at.z)
			if shop.has_point(q) or FIELD.grow(-0.3).has_point(q):
				if mm == null:
					mm = mmi.multimesh.duplicate()
				mm.set_instance_transform(i, nothing)
		if mm:
			mmi.multimesh = mm


## The dug ground: ridged beds either side of a trodden path, on the slope.
func _soil() -> void:
	const S := 0.325
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := int(FIELD.size.x / S)
	var nz := int((FIELD.size.y + 1.2) / S)
	for iz in nz + 1:
		for ix in nx + 1:
			var x := FIELD.position.x + FIELD.size.x * ix / nx
			var z := FIELD.position.y + (FIELD.size.y + 1.2) * iz / nz
			var off := absf(x - AT.x)
			var bed := smoothstep(PATH_HALF - 0.15, PATH_HALF + 0.35, off) * smoothstep(FIELD.end.y + 0.3, FIELD.end.y - 0.4, z)
			var rim := minf(minf(x - FIELD.position.x, FIELD.end.x - x), z - FIELD.position.y)
			if off > PATH_HALF:
				rim = minf(rim, FIELD.end.y + 0.5 - z)
			var ridge := 0.5 + 0.5 * cos((z - FIELD.position.y) / ROW * TAU + PI)
			st.set_color(Color(bed, 0, 0, clampf(rim / 0.7, 0.0, 1.0)))
			st.add_vertex(Vector3(x, _gy(x, z) + 0.035 + bed * ridge * 0.09, z))
	for iz in nz:
		for ix in nx:
			var a := iz * (nx + 1) + ix
			for k: int in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Soil"
	mi.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://art/shaders/garden_soil.gdshader")
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## About a thousand plants in rows, the kinds and colours in loose drifts.
func _plant(rng: RandomNumberGenerator) -> void:
	var h := Herbs.new()
	var drift := FastNoiseLite.new()
	drift.seed = 91
	drift.frequency = 0.11
	var rows := int(FIELD.size.y / ROW)
	for r in rows:
		var z := FIELD.position.y + (r + 0.5) * ROW
		var x := FIELD.position.x + 0.6
		while x < FIELD.end.x - 0.5:
			x += rng.randf_range(0.13, 0.22)
			if absf(x - AT.x) < PATH_HALF + 0.3 or rng.randf() < 0.06:
				continue
			var pz := z + rng.randf_range(-0.22, 0.22)
			var v := drift.get_noise_2d(x, pz * 1.6) + rng.randf_range(-0.07, 0.07)
			var kind := "spikes" if v > 0.14 else ("bush" if v < -0.36 else "flowers")
			var tint: Color = Herbs.PETALS[3] if kind == "spikes" else \
				Herbs.PETALS[int(absf(drift.get_noise_2d(x + 300.0, pz * 2.0)) * 14.0 + rng.randf() * 0.8) % Herbs.PETALS.size()]
			var s := rng.randf_range(0.5, 0.7) if kind == "bush" else rng.randf_range(0.95, 1.5)
			var at := _on(x, pz) + Vector3(0, 0.07, 0)
			h.add(kind, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.85, 1.2), s)), at), tint)
			herb_spots.append([kind, at])
	# a loose border along the front fence and the path
	for k in 46:
		var side := -1.0 if k % 2 else 1.0
		var x := AT.x + side * rng.randf_range(1.6, 10.2)
		var z := YARD.end.y - rng.randf_range(0.35, 0.8)
		if absf(x - AT.x - 3.6) < 1.4:
			continue
		var s := rng.randf_range(0.9, 1.35)
		h.add("spikes" if k % 5 == 0 else "flowers", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), _on(x, z)), Herbs.petal(rng))
	h.commit(self)
