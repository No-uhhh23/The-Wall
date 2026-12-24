extends RefCounted
## What people have left along the climb: your own camp at the bottom, the waymark, the wayside
## lanterns and what each bend is used for, and on every leg one thing that belonged to somebody who
## came before you. Built once by ClimbTrail into the trail node; all of it stands against the rock,
## out of the way. `finds` says where the seven things are: IntroDirector speaks when you reach one.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const TimberBag := preload("res://scripts/intro/timber_bag.gd")
const Clouds := preload("res://scripts/beyond/rim/rim_clouds.gd")
const CANDLE := preload("res://art/shaders/candle_flame.gdshader")
const FLAME := preload("res://art/shaders/flame.gdshader")
const STONES := 8

const HIDE := {"base": Color(0.27, 0.165, 0.095), "deep": Color(0.07, 0.04, 0.026), "high": Color(0.47, 0.33, 0.21), "spot": Color(0.11, 0.095, 0.05), "spots": 0.55, "grain": Vector3.ONE * 34.0, "grain_amount": 0.5, "gloss": 0.2}
const WOOL := {"base": Color(0.135, 0.165, 0.185), "deep": Color(0.035, 0.045, 0.055), "high": Color(0.27, 0.30, 0.31), "spot": Color(0.18, 0.15, 0.10), "spots": 0.4, "grain": Vector3(20, 90, 90), "grain_amount": 0.4, "gloss": 0.05}
const CANVAS := {"base": Color(0.27, 0.215, 0.135), "deep": Color(0.075, 0.055, 0.035), "high": Color(0.46, 0.39, 0.27), "spot": Color(0.19, 0.17, 0.115), "spots": 0.5, "grain": Vector3.ONE * 70.0, "grain_amount": 0.35, "gloss": 0.12}
const TIN := {"base": Color(0.46, 0.46, 0.44), "deep": Color(0.13, 0.12, 0.11), "high": Color(0.80, 0.80, 0.77), "spot": Color(0.30, 0.25, 0.20), "spots": 0.5, "grain": Vector3.ONE * 50.0, "grain_amount": 0.4, "gloss": 0.6}
const PEWTER := {"base": Color(0.24, 0.235, 0.22), "deep": Color(0.06, 0.057, 0.052), "high": Color(0.50, 0.49, 0.46), "spot": Color(0.15, 0.13, 0.10), "spots": 0.5, "grain": Vector3.ONE * 40.0, "grain_amount": 0.4, "gloss": 0.45, "metal": 0.5}
const WICKER := {"base": Color(0.34, 0.27, 0.18), "deep": Color(0.10, 0.075, 0.05), "high": Color(0.52, 0.45, 0.33), "spot": Color(0.25, 0.23, 0.15), "spots": 0.6, "grain": Vector3.ONE * 50.0, "grain_amount": 0.4, "gloss": 0.12}

## leg -> {"key", "pos"}: the thing lying there.
var finds: Array = []
## Where your own mark goes, on the last leg.
var mark_wall: Node3D
var _mark_img: Image
var _mark_size := Vector2(3.0, 2.25)
var candle_at := Vector3.INF

var t: ClimbTrail
var root: Node3D
var rng := RandomNumberGenerator.new()
var _bag := TimberBag.new()
var _stones: Array = []          # per cut mesh: [Transform3D]
var _tm := TownMesh.new()
var _iron: ShaderMaterial


func build(trail: ClimbTrail) -> void:
	t = trail
	rng.seed = 2121
	_bag.rng.seed = 2122
	_iron = Wonder.look("small_iron", "wonder_ware", SmallWonder.IRON)
	for k in STONES:
		_stones.append([])
	root = Node3D.new()
	root.name = "Wayside"
	t.add_child(root)
	_camp()
	await Pace.rest("climb: camp")
	_waymark()
	await Pace.rest("climb: waymark")
	for i in t.legs - 1:
		_lantern_stone(i)
		_bend(i)
		await Pace.rest("climb: bend")
	for i in t.legs:
		_left_behind(i)
		await Pace.rest("climb: left behind")
	_bag.commit(root, "WaysideTimber", 160.0)
	_tm.commit(root, "WaysideWares", false)
	var mat := ClimbScenery.rock_material(false).duplicate() as ShaderMaterial
	mat.set_shader_parameter("moss_amount", 0.0)
	# One mesh for every stretch of the way; the small ones cut coarser.
	var cuts: Array = []
	for k in STONES * 2:
		var shell := BeyondRocks.Shell.new()
		var dice := RandomNumberGenerator.new()
		dice.seed = 700 + k % STONES
		BeyondRocks._stone(shell, dice, 2 if k < STONES else 1, BeyondRocks.Cut.SPLIT if k % STONES < 6 else BeyondRocks.Cut.WORN, Transform3D())
		cuts.append(shell.commit(mat))
	var heaps := {}
	for k in STONES:
		for xf: Transform3D in _stones[k]:
			var key := Vector2i(floori(xf.origin.x / 24.0), floori(xf.origin.y / 8.0))
			if not heaps.has(key):
				heaps[key] = SurfaceTool.new()
				(heaps[key] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			var big := maxf(xf.basis.x.length(), xf.basis.z.length()) > 0.55
			(heaps[key] as SurfaceTool).append_from(cuts[k if big else k + STONES], 0, xf)
	for key: Vector2i in heaps:
		var mi := MeshInstance3D.new()
		mi.name = "WaysideStones"
		mi.mesh = (heaps[key] as SurfaceTool).commit()
		mi.material_override = mat
		mi.visibility_range_end = 110.0
		root.add_child(mi)
		await Pace.rest("climb: wayside stones")


# ------------------------------------------------------------------ helpers

## On leg i at s metres, `out` metres from the rock behind the road.
func _at(i: int, s: float, out: float) -> Vector3:
	return Vector3(t.lane_x(i, s), t.lane_y(i, s), t.cliff_z + t.lane_inner_d(i, s) + out)


## On the landing after leg i, `past` metres on from where the leg ends.
func _on_bend(i: int, past: float, out: float) -> Vector3:
	var L: Dictionary = t._legs[i]
	var x: float = L["x0"] + L["dir"] * (t.leg_length + past)
	return Vector3(x, L["y1"], t.cliff_z + t.face_d(x, L["y1"]) - 0.3 + out)


func _flat(p: Vector3, size: Vector3, tilt := 0.06, yaw := INF) -> void:
	_put(rng.randi() % 6, p, size * Vector3(1.08, 1.32, 1.08), tilt, yaw)


func _block(p: Vector3, size: Vector3, tilt := 0.15, yaw := INF) -> void:
	_put(rng.randi() % 6, p, size * 1.16, tilt, yaw)


func _round(p: Vector3, size: Vector3) -> void:
	_put(6 + rng.randi() % 2, p, size, 0.3, INF)


func _put(k: int, p: Vector3, size: Vector3, tilt: float, yaw: float) -> void:
	var b := Basis(Vector3.UP, rng.randf() * TAU if yaw == INF else yaw)
	b = b.rotated(Vector3.RIGHT, rng.randfn(0.0, tilt)).rotated(Vector3.BACK, rng.randfn(0.0, tilt))
	_stones[k].append(Transform3D(b * Basis.from_scale(size), p))


func _sculpt(what: String, look: String, params: Dictionary, xf: Transform3D, far := 90.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = what.to_pascal_case()
	mi.mesh = load("res://models/beyond/wonder_%s.res" % what)
	mi.material_override = Wonder.look(look, "wonder_ware", params)
	mi.transform = xf
	mi.visibility_range_end = far
	root.add_child(mi)
	return mi


static func _turn(yaw: float, p: Vector3, s := 1.0) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p)


func _light(p: Vector3, col: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = p
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	l.distance_fade_enabled = true
	l.distance_fade_begin = 45.0
	l.distance_fade_length = 15.0
	root.add_child(l)
	return l


## A candle's flame (candle_flame.gdshader), `lean` the way it is drawn, `h` high.
func _candle(p: Vector3, h: float, lean := Vector3.ZERO) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for q: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		st.set_uv(q)
		st.set_uv2(Vector2(h, 0.37))
		st.add_vertex(Vector3.ZERO)
	var m := ShaderMaterial.new()
	m.shader = CANDLE
	m.set_shader_parameter("lean", lean)
	var mi := MeshInstance3D.new()
	mi.name = "CandleFlame"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.position = p
	mi.custom_aabb = AABB(Vector3.ONE * -0.5, Vector3.ONE)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 60.0
	root.add_child(mi)
	return mi


## The strokes ([PackedVector2Array], metres, y up from the foot) as a picture of how deep they go.
static func cut_picture(size: Vector2, strokes: Array, wide: float, px := 200.0) -> Image:
	var w := int(size.x * px)
	var h := int(size.y * px)
	var img := Image.create_empty(w, h, false, Image.FORMAT_L8)
	add_strokes(img, size, strokes, wide)
	return img


static func add_strokes(img: Image, size: Vector2, strokes: Array, wide: float) -> void:
	var px := img.get_width() / size.x
	var nz := FastNoiseLite.new()
	nz.frequency = 0.09
	var reach := wide * px * 0.75
	for s: PackedVector2Array in strokes:
		for k in s.size() - 1:
			var a := Vector2((s[k].x + size.x * 0.5) * px, img.get_height() - s[k].y * px)
			var b := Vector2((s[k + 1].x + size.x * 0.5) * px, img.get_height() - s[k + 1].y * px)
			for y in range(maxi(0, int(minf(a.y, b.y) - reach)), mini(img.get_height(), int(maxf(a.y, b.y) + reach) + 1)):
				for x in range(maxi(0, int(minf(a.x, b.x) - reach)), mini(img.get_width(), int(maxf(a.x, b.x) + reach) + 1)):
					var p := Vector2(x, y)
					var near := p.distance_to(Geometry2D.get_closest_point_to_segment(p, a, b)) / px + wide * 0.16 * nz.get_noise_2d(x, y)
					var v := smoothstep(wide * 0.6, wide * 0.18, near)
					if v > img.get_pixel(x, y).r:
						img.set_pixel(x, y, Color(v, v, v))


## A standing stone, its face (+Z) laid out over UV for cut_picture. `size` is wide, high, thick.
static func standing_stone(size: Vector3, seed_value: int, grit := 1.0) -> ArrayMesh:
	var nz := FastNoiseLite.new()
	nz.seed = seed_value
	nz.frequency = 1.1 / maxf(size.x, 0.3)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 20
	var ny := int(clampf(20.0 * size.y / size.x, 12, 44))
	var rows: Array = []
	for iy in ny + 1:
		var v := float(iy) / ny
		var row: Array = []
		# its outline: broader at the foot, broken away at the shoulders
		var half := size.x * 0.5 * (1.0 - 0.10 * v + 0.16 * nz.get_noise_2d(3.0, v * size.y * 2.0))
		for ix in nx + 1:
			var u := float(ix) / nx * 2.0 - 1.0
			var x := u * half + 0.05 * size.x * nz.get_noise_2d(v * size.y * 3.0, 50.0) * absf(u)
			var top := 1.0 - 0.15 * smoothstep(0.30, 1.0, absf(u + 0.15)) - 0.10 * absf(nz.get_noise_2d(u * size.x * 3.0, 90.0))
			var y := v * size.y * lerpf(1.0, top, v * v)
			var round_off := pow(absf(u), 8.0) * 0.5 + pow(v, 12.0) * 0.4
			var z := size.z * 0.5 * (1.0 - round_off) + size.z * grit * (0.16 * nz.get_noise_2d(x * 1.3, y * 1.3) + 0.07 * nz.get_noise_2d(x * 5.0, y * 5.0))
			row.append(Vector3(x, y, z))
		rows.append(row)
	var tri := func(a: Vector3, b: Vector3, c: Vector3, face: bool) -> void:
		for q: Vector3 in [a, b, c]:
			st.set_color(Color(clampf(0.30 * (1.0 - q.y / size.y * 1.6), 0.0, 1.0), 0.5, 0.0))
			st.set_uv(Vector2(q.x / size.x + 0.5, 1.0 - q.y / size.y) if face else Vector2.ZERO)
			st.add_vertex(q)
	for iy in ny:
		for ix in nx:
			tri.call(rows[iy][ix], rows[iy + 1][ix], rows[iy][ix + 1], true)
			tri.call(rows[iy][ix + 1], rows[iy + 1][ix], rows[iy + 1][ix + 1], true)
	# sides, top and back: carried straight back from the rim, a little in
	var rim := PackedVector3Array()
	for iy in ny + 1:
		rim.append(rows[iy][0])
	for ix in nx + 1:
		rim.append(rows[ny][ix])
	for iy in range(ny, -1, -1):
		rim.append(rows[iy][nx])
	var mid := Vector3(0, size.y * 0.5, 0)
	st.set_smooth_group(2)
	for k in rim.size() - 1:
		var a1 := (rim[k] - mid) * Vector3(0.94, 0.97, 0) + mid + Vector3(0, 0, -size.z * 0.5)
		var b1 := (rim[k + 1] - mid) * Vector3(0.94, 0.97, 0) + mid + Vector3(0, 0, -size.z * 0.5)
		tri.call(rim[k], a1, rim[k + 1], false)
		tri.call(rim[k + 1], a1, b1, false)
		tri.call(a1, mid + Vector3(0, 0, -size.z * 0.55), b1, false)
	st.generate_normals()
	return st.commit()


## The stone with its signs, standing at xf.
func _cut_stone(size: Vector3, strokes: Array, wide: float, seed_value: int, xf: Transform3D, name: String, grit := 1.0, px := 200.0) -> MeshInstance3D:
	var img := cut_picture(Vector2(size.x, size.y), strokes, wide, px)
	if name == "MarkStone":       # you will add to it
		_mark_img = img.duplicate()
		_mark_size = Vector2(size.x, size.y)
	img.generate_mipmaps()
	var mat := ClimbScenery.rock_material(true).duplicate() as ShaderMaterial
	mat.set_shader_parameter("carved", true)
	mat.set_shader_parameter("cut_tex", ImageTexture.create_from_image(img))
	mat.set_shader_parameter("moss_amount", 0.5)
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = standing_stone(size, seed_value, grit)
	mi.material_override = mat
	mi.transform = xf
	mi.visibility_range_end = 260.0
	root.add_child(mi)
	return mi


## The sign for this road, cut on every waymark: four bends going up and a flame at the top.
static func road_sign(at: Vector2, s: float) -> Array:
	var way := PackedVector2Array()
	for k in 5:
		way.append(at + Vector2((-0.30 if k % 2 == 0 else 0.30) * (1.0 - 0.13 * k), 0.17 * k) * s)
	way.append(at + Vector2(0.0, 0.80) * s)
	var flame := PackedVector2Array()
	for k in 13:
		var a := TAU * k / 12.0
		flame.append(at + Vector2(sin(a) * 0.105 * (1.0 - 0.45 * maxf(-cos(a) * -1.0, 0.0)), 1.03 - 0.17 * cos(a) + 0.05 * maxf(cos(a) * -1.0, 0.0)) * s)
	return [way, flame]


# ------------------------------------------------------------------ your camp

## Where you slept: a sheet of canvas from the rock to two crooked poles, a bedroll still warm, the
## fire burnt down to coals, the kettle, your pack. And the candle from the window at home, standing
## on a stone. Its flame leans uphill, though the wind blows the other way.
func _camp() -> void:
	var d0: float = t._legs[0]["dir"]
	var fire := Vector3(t.start_point.x - d0 * 3.5, t._y0, t.start_point.z + 0.5)
	for k in 9:
		var a := TAU * k / 9.0 + rng.randf_range(-0.12, 0.12)
		_round(fire + Vector3(cos(a) * 0.52, 0.04, sin(a) * 0.52), Vector3(0.20, 0.15, 0.17) * rng.randf_range(0.8, 1.15))
	for k in 5:
		var a := TAU * k / 5.0 + 0.2
		_bag.tube(PackedVector3Array([fire + Vector3(cos(a) * 0.42, 0.05, sin(a) * 0.42), fire + Vector3(cos(a) * 0.2, 0.10, sin(a) * 0.2), fire + Vector3(-cos(a) * 0.04, 0.16, -sin(a) * 0.04)]), 0.045, 0.03, 8, Color(0.055, 0.045, 0.04, 0.8), 0.08, true)
	var ash := CylinderMesh.new()
	ash.top_radius = 0.25
	ash.bottom_radius = 0.46
	ash.height = 0.07
	var bed := MeshInstance3D.new()
	bed.mesh = ash
	bed.material_override = Wonder.look("camp_ash", "wonder_ware", {"base": Color(0.17, 0.155, 0.145), "deep": Color(0.03, 0.024, 0.022), "high": Color(0.34, 0.32, 0.30), "spot": Color(0.05, 0.035, 0.03), "spots": 0.9, "grain": Vector3.ONE * 22.0, "grain_amount": 0.9, "gloss": 0.0, "baked": 0.0})
	bed.position = fire + Vector3(0, 0.03, 0)
	root.add_child(bed)
	for k in 7:
		var a := TAU * k / 7.0 + 0.6
		var mid := float(k < 3)
		_tm.flame(fire + Vector3(cos(a) * (0.20 - 0.12 * mid), 0.06, sin(a) * (0.20 - 0.12 * mid)), 0.34 + 0.10 * mid, rng.randf_range(0.34, 0.50) + 0.22 * mid)
	_light(fire + Vector3(0, 0.75, 0.1), Color(1.0, 0.58, 0.28), 2.1, 10.0)
	# half-burnt ends round it, and more wood to hand
	for k in 4:
		var a := TAU * k / 4.0 + 0.9
		var off := Vector3(cos(a), 0, sin(a))
		_bag.tube(PackedVector3Array([fire + off * 0.24 + Vector3(0, 0.13, 0), fire + off * 0.52 + Vector3(0, 0.10, 0), fire + off * 0.80 + Vector3(0, 0.05, 0)]), 0.05, 0.045, 8, ClimbCourse.wood(rng, 0.45), 0.06, true)
	var pile := fire + Vector3(-d0 * 1.9, 0, 0.75)
	for k in 9:
		var row := 0 if k < 4 else (1 if k < 7 else 2)
		var x := (k if row == 0 else (k - 4 if row == 1 else k - 7)) * 0.13 + row * 0.065
		var turn := Vector3(0.05, 0, 1).rotated(Vector3.UP, rng.randfn(0.0, 0.06)) * rng.randf_range(0.30, 0.38)
		var at := pile + Vector3(x, 0.06 + row * 0.105, rng.randfn(0.0, 0.03))
		_bag.tube(PackedVector3Array([at - turn, at + Vector3(0, 0.008, 0), at + turn]), 0.058, 0.05, 8, ClimbCourse.wood(rng, rng.randf_range(0.55, 0.85)), 0.05, true)
	# three poles over it, a chain, the kettle
	var top := fire + Vector3(0, 1.30, 0)
	for k in 3:
		var a := TAU * k / 3.0 + 0.5
		_bag.pole(fire + Vector3(cos(a) * 0.78, -0.05, sin(a) * 0.78), top + Vector3(-cos(a) * 0.10, 0.15, -sin(a) * 0.10), 0.028, ClimbCourse.wood(rng, 0.62))
	_bag.lash(top + Vector3(0, 0.02, 0), Vector3.UP, 0.05, ClimbCourse.ROPE, 4)
	_tm.tube([top, fire + Vector3(0, 0.80, 0)], [0.006, 0.006], "iron", 5)
	_sculpt("kettle", "small_iron", SmallWonder.IRON, _turn(2.4, fire + Vector3(0, 0.50, 0)))
	# a length of old pine to sit on, its bark still on, and a flat stone opposite
	var seat := PackedVector3Array()
	for k in 5:
		seat.append(fire + Vector3(-0.95 + 0.50 * k, 0.17 + 0.012 * sin(k * 2.0), 1.42 + 0.05 * sin(k * 1.7)))
	root.add_child(ClimbCourse.trunk(seat, 0.215, 0.195, Vector3.BACK, 0.5, 0.35, true))
	_flat(fire + Vector3(d0 * 1.75, 0.10, 0.75), Vector3(0.27, 0.20, 0.23), 0.02)
	# the lean-to, against the rock
	var nook := fire + Vector3(-d0 * 0.4, 0, 0)
	nook.z = t.cliff_z + t.face_d(nook.x, nook.y) + 0.4
	var hi := [nook + Vector3(-1.5, 2.05, -0.3), nook + Vector3(1.4, 2.25, -0.2)]
	var lo := [nook + Vector3(-1.55, 1.15, 1.75), nook + Vector3(1.5, 1.30, 1.65)]
	for k in 2:
		_bag.pole(Vector3(lo[k].x, nook.y - 0.2, lo[k].z), lo[k] + Vector3(0, 0.14, 0), 0.045, ClimbCourse.wood(rng, 0.66))
		_bag.lash(lo[k], Vector3.UP, 0.05, ClimbCourse.ROPE, 3)
		_bag.rope(lo[k], lo[k] + Vector3(-0.5 + k, -1.2, 1.0), 0.03, 0.012, ClimbCourse.ROPE, 4)
	var sheet := SurfaceTool.new()
	sheet.begin(Mesh.PRIMITIVE_TRIANGLES)
	var broad: float = (hi[0] as Vector3).distance_to(hi[1])
	var fall: float = (hi[0] as Vector3).distance_to(lo[0]) + 0.2
	var on := func(u: float, v: float) -> Vector3:
		var p: Vector3 = (hi[0] as Vector3).lerp(hi[1], u).lerp((lo[0] as Vector3).lerp(lo[1], u), v)
		p.y -= 0.34 * sin(PI * u) * (0.45 + 0.55 * sin(PI * v)) + 0.035 * sin(u * 19.0 + v * 4.0) * (0.3 + v) + 0.02 * sin((u - 0.5) * 9.0 / (0.15 + v)) * (1.0 - v)
		p.z += 0.10 * sin(PI * u) * v
		return p + Vector3(0, -(0.20 + 0.10 * sin(u * 13.0)) * smoothstep(0.90, 1.0, v), 0.02 * sin(u * 31.0) * smoothstep(0.90, 1.0, v))
	for a in 28:
		for b in 18:
			for q: Vector2 in [Vector2(a, b), Vector2(a + 1, b), Vector2(a, b + 1), Vector2(a + 1, b), Vector2(a + 1, b + 1), Vector2(a, b + 1)]:
				sheet.set_uv(Vector2(q.x / 28.0 * broad, q.y / 18.0 * fall))
				sheet.add_vertex(on.call(q.x / 28.0, q.y / 18.0))
	sheet.index()
	sheet.generate_normals()
	var canvas := MeshInstance3D.new()
	canvas.name = "LeanTo"
	canvas.mesh = sheet.commit()
	var cm := ShaderMaterial.new()
	cm.shader = preload("res://scenes/intro/materials/climb_canvas.gdshader")
	cm.set_shader_parameter("size", Vector2(broad, fall))
	cm.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	canvas.material_override = cm
	canvas.visibility_range_end = 200.0
	root.add_child(canvas)
	_sculpt("bedroll", "climb_wool", WOOL, _turn(0.12, nook + Vector3(0.2, -0.49, 0.75), 1.0).scaled_local(Vector3(1.5, 1.0, 1.2)))
	_sculpt("pack", "pack_canvas", CANVAS, Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, -0.22), nook + Vector3(-0.95, 0.0, 0.55)))
	_sculpt("boot_low", "climb_hide", HIDE, _turn(2.7, nook + Vector3(1.05, 0.0, 1.0)))
	_camp_traces(fire, nook, d0)
	# the candle, on the flattest stone there was
	var stone := fire + Vector3(d0 * 1.25, 0, -0.75)
	_flat(stone + Vector3(0, 0.12, 0), Vector3(0.42, 0.20, 0.34), 0.0, 0.4)
	_block(stone + Vector3(0.05, 0.03, 0.02), Vector3(0.30, 0.2, 0.26))
	var wick := stone + Vector3(0, 0.40, 0)
	_tm.lathe(stone + Vector3(0, 0.22, 0), [Vector2(0.055, 0.0), Vector2(0.075, 0.012), Vector2(0.06, 0.022), Vector2(0.034, 0.03), Vector2(0.032, 0.10), Vector2(0.030, 0.155), Vector2(0.022, 0.16), Vector2(0.0, 0.15)], 14, "cloth_cream")
	candle_at = wick
	_candle(wick, 0.085, Vector3(d0 * 0.55, 0.25, -0.5))
	_light(wick + Vector3(0, 0.1, 0.05), Color(1.0, 0.72, 0.42), 0.45, 2.6)


## Who slept here, and for how long: a mug and a half loaf by the seat, stockings drying on a line, a
## staff against the rock, the days scratched beside the bed, and boots gone back and forth.
func _camp_traces(fire: Vector3, nook: Vector3, d0: float) -> void:
	var by := fire + Vector3(d0 * 1.75, 0.245, 0.75)
	_sculpt("dish", "climb_tin", TIN, _turn(0.7, by, 0.75), 40.0)
	_sculpt("loaf", "camp_loaf", {"base": Color(0.42, 0.25, 0.11), "deep": Color(0.15, 0.075, 0.03), "high": Color(0.66, 0.47, 0.26), "spot": Color(0.55, 0.42, 0.28), "spots": 0.4, "grain": Vector3.ONE * 30.0, "grain_amount": 0.4, "gloss": 0.05}, _turn(1.9, by + Vector3(0.02, 0.02, 0.0), 0.55), 40.0)
	_sculpt("bowl", "climb_tin", TIN, _turn(0.2, fire + Vector3(0.72, 0.02, 0.92), 0.09), 40.0)
	_sculpt("bottle", "climb_pewter", PEWTER, _turn(0.4, fire + Vector3(-1.35, 0.0, 1.75)), 40.0)
	# the line, from the far pole of the sheet to a peg in the rock
	var a := nook + Vector3(1.50, 1.28, 1.60)
	var b := Vector3(a.x + 2.1, a.y + 0.55, 0.0)
	b.z = t.cliff_z + t._rock_d(b.x, b.y) + 0.05
	_bag.rope(a, b, 0.16, 0.007, ClimbCourse.ROPE, 8)
	_bag.pole(b + Vector3(0, 0.02, -0.25), b + Vector3(0, 0.05, 0.10), 0.022, ClimbCourse.wood(rng, 0.5))
	var wash := SurfaceTool.new()
	wash.begin(Mesh.PRIMITIVE_TRIANGLES)
	for piece: Array in [[0.22, 0.13, 0.42, Color(0.30, 0.27, 0.22)], [0.36, 0.13, 0.40, Color(0.30, 0.27, 0.22)], [0.66, 0.46, 0.58, Color(0.34, 0.15, 0.11)]]:
		var mid := a.lerp(b, piece[0]) - Vector3(0, 0.16 * 4.0 * piece[0] * (1.0 - piece[0]), 0)
		var along := (b - a).normalized()
		for i in 8:
			for j in 8:
				for q: Vector2 in [Vector2(i, j), Vector2(i + 1, j), Vector2(i, j + 1), Vector2(i + 1, j), Vector2(i + 1, j + 1), Vector2(i, j + 1)]:
					var u := q.x / 8.0 - 0.5
					var v := q.y / 8.0
					var narrow: float = 1.0 - (0.35 * smoothstep(0.55, 0.75, v) if piece[1] < 0.2 else 0.10 * v)
					wash.set_color(piece[3] * 0.55 * (1.0 - 0.35 * v))
					var toe: float = 0.13 * smoothstep(0.72, 0.95, v) * (u + 0.5) if piece[1] < 0.2 else 0.0      # a stocking turns at the heel
					wash.add_vertex(mid + along * (u * piece[1] * narrow + toe) + Vector3(0, -v * piece[2] - 0.02 * sin(u * 7.0) * v, 0) + along.cross(Vector3.UP) * (0.035 * sin(u * 14.0 + piece[0] * 9.0) * (0.3 + v) + 0.05 * v * v))
	wash.index()
	wash.generate_normals()
	var linen := MeshInstance3D.new()
	linen.name = "Washing"
	linen.mesh = wash.commit()
	var lm := StandardMaterial3D.new()
	lm.vertex_color_use_as_albedo = true
	lm.roughness = 1.0
	lm.cull_mode = BaseMaterial3D.CULL_DISABLED
	lm.backlight_enabled = true
	lm.backlight = Color(0.25, 0.2, 0.14)
	linen.material_override = lm
	linen.visibility_range_end = 90.0
	root.add_child(linen)
	# a staff, its top polished by a hand
	var lean := nook + Vector3(-1.95, 0, 0.55)
	_bag.pole(lean, Vector3(lean.x - 0.18, lean.y + 1.65, t.cliff_z + t._rock_d(lean.x - 0.18, lean.y + 1.65) + 0.06), 0.024, ClimbCourse.wood(rng, 0.8))
	# days: four strokes and one across, and the last bundle not full
	var days: Array = []
	for d in 13:
		var x := -0.39 + (d / 5) * 0.34 + (d % 5) * 0.055
		if d % 5 == 4:
			x = -0.39 + (d / 5) * 0.34
			days.append(PackedVector2Array([Vector2(x - 0.03, 0.24), Vector2(x + 0.20, 0.39)]))
		else:
			days.append(PackedVector2Array([Vector2(x, 0.22 + rng.randf_range(-0.01, 0.01)), Vector2(x + rng.randfn(0.0, 0.008), 0.42 + rng.randf_range(-0.02, 0.02))]))
	var slab := nook + Vector3(-2.45, 0.02, 0.25)
	_cut_stone(Vector3(1.05, 0.62, 0.20), days, 0.016, 77, Transform3D(Basis(Vector3.UP, 0.12) * Basis(Vector3.RIGHT, -0.16), slab), "Days", 0.7, 420.0)
	# stones kicked aside, chips and twigs, so that the floor has been lived on
	for k in 30:
		var an := rng.randf() * TAU
		var far := rng.randf_range(1.3, 5.5)
		var at := fire + Vector3(cos(an) * far * 1.3, 0.0, sin(an) * far * 0.45 + 0.3)
		if k % 3 == 0:
			_bag.tube(PackedVector3Array([at + Vector3(0, 0.012, 0), at + Vector3(0.10, 0.018, 0.03), at + Vector3(0.22, 0.012, rng.randfn(0.0, 0.08))]), 0.009, 0.004, 5, ClimbCourse.wood(rng, 0.5))
		else:
			_block(at + Vector3(0, 0.015, 0), Vector3(0.05, 0.03, 0.045) * rng.randf_range(0.4, 1.8))


## By the road where it starts to climb: no words. The bends, and the light at the end of them.
func _waymark() -> void:
	var d0: float = t._legs[0]["dir"]
	var x: float = t._legs[0]["x0"] - d0 * 1.6
	var foot := Vector3(x, t._y0 - 0.12, t.cliff_z + t.face_d(x, t._y0) + 0.55)
	_cut_stone(Vector3(0.95, 2.1, 0.34), road_sign(Vector2(0.0, 0.62), 1.05), 0.075, 5, Transform3D(Basis(Vector3.UP, -d0 * 0.45) * Basis(Vector3.BACK, 0.06 * d0) * Basis(Vector3.RIGHT, -0.05), foot), "Waymark")
	for k in 6:
		_block(foot + Vector3(rng.randfn(0.0, 0.5), 0.10, rng.randf_range(0.1, 0.45)), Vector3(0.24, 0.16, 0.2) * rng.randf_range(0.7, 1.3))
	# what people hung on it for luck
	_bag.rope(foot + Vector3(-0.44, 1.52, 0.18), foot + Vector3(0.44, 1.55, 0.18), 0.10, 0.011, ClimbCourse.ROPE, 6)


# ------------------------------------------------------------------ the bends

## A wayside lantern: a pier of flat stones laid dry, a roof of one slab on four short ones, and the
## light sheltered in between. Taller or squatter, leaning, no two alike.
func _lantern_stone(i: int) -> void:
	var p := _on_bend(i, 2.6, 0.85)
	var s := 0.92 + 0.16 * rng.randf()
	var y := 0.0
	var lean := Vector3(rng.randfn(0.0, 0.03), 0, rng.randfn(0.0, 0.03))
	var courses := 6 + i % 3
	for k in courses:
		var h := rng.randf_range(0.13, 0.20)
		var w := lerpf(0.50, 0.36, float(k) / courses) * s
		_flat(p + lean * k + Vector3(0, y + h * 0.4, 0), Vector3(w * rng.randf_range(0.95, 1.15), h * 0.85, w), 0.03)
		if k < 3:      # wedged with small ones
			_block(p + Vector3(rng.randf_range(-w, w) * 0.7, y + h * 0.4, w * 0.75), Vector3(0.12, 0.09, 0.10))
		y += h
	var sill := p + lean * courses + Vector3(0, y, 0)
	_flat(sill + Vector3(0, 0.03, 0), Vector3(0.46, 0.09, 0.44) * s, 0.0)
	for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		for k in 3:
			_block(sill + Vector3(c.x * 0.27 * s, 0.13 + k * 0.145, c.y * 0.25 * s), Vector3(0.10, 0.10, 0.10) * rng.randf_range(0.9, 1.15), 0.08)
	var roof := sill + Vector3(0, 0.57, 0)
	_flat(roof + Vector3(0, 0.04, 0), Vector3(0.62, 0.12, 0.58) * s, 0.05)
	_flat(roof + Vector3(0.03, 0.17, 0), Vector3(0.36, 0.10, 0.33) * s, 0.06)
	_block(roof + Vector3(0.02, 0.28, 0.0), Vector3(0.13, 0.12, 0.12))
	TownFurniture.lantern(_tm, sill + Vector3(0, 0.56, 0), "lantern", 0.86)
	_light(sill + Vector3(0, 0.30, 0.42), Color(1.0, 0.70, 0.40), 1.5, 10.0)


## What the people who mend this road have made of each bend.
func _bend(i: int) -> void:
	var d: float = t._legs[i]["dir"]
	match i:
		0:      # firewood, stacked dry under the rock for whoever sleeps here next
			var a := _on_bend(i, 0.2, 0.75)
			for row in 5:
				for k in 9 - row:
					var p := a + Vector3((k + row * 0.5) * 0.235 - 1.0, 0.11 + row * 0.20, rng.randf_range(-0.08, 0.08))
					_bag.tube(PackedVector3Array([p + Vector3(0, 0, -0.5), p + Vector3(rng.randfn(0, 0.02), rng.randfn(0, 0.01), 0.0), p + Vector3(0, 0, 0.46)]), rng.randf_range(0.095, 0.125), 0.10, 9, Color(0.21, 0.145, 0.10, 0.8), 0.05, true)
			var block := _on_bend(i, 3.8, 1.9)
			_bag.tube(PackedVector3Array([block, block + Vector3(0, 0.45, 0)]), 0.30, 0.28, 14, Color(0.30, 0.22, 0.155, 0.8), 0.04, true)
			_hatchet(block + Vector3(0.03, 0.44, 0.0), d)
		1:      # a bench of one long slab, worn hollow, with its back against the sun
			var c := _on_bend(i, 0.4, 0.95)
			for sx: float in [-0.75, 0.75]:
				_block(c + Vector3(sx, 0.16, 0), Vector3(0.24, 0.24, 0.30), 0.04)
			_flat(c + Vector3(0, 0.44, 0), Vector3(1.25, 0.14, 0.44), 0.015, 0.0)
			_flat(c + Vector3(0.1, 0.75, -0.42), Vector3(1.1, 0.5, 0.14), 0.05, 0.0)
			_sculpt("goblet", "climb_pewter", PEWTER, _turn(0.0, c + Vector3(0.7, 0.55, 0.05), 0.9), 40.0)
		2:      # a wall somebody began to build a house with
			var c := _on_bend(i, -0.6, 0.2)
			for run: Array in [[c + Vector3(0, 0, 0.2), Vector3(0, 0, 1), 2.3, 6], [c + Vector3(d * 0.1, 0, 2.4), Vector3(d, 0, 0), 1.7, 3]]:
				for course in run[3]:
					var m := 0.0
					var long: float = run[2] * (1.0 - 0.13 * course)
					while m < long:
						var w := rng.randf_range(0.30, 0.55)
						var p: Vector3 = run[0] + run[1] * (m + w * 0.5) + Vector3(0, 0.12 + course * 0.205, 0)
						_block(p, Vector3(w * 0.62, 0.125, 0.23) if absf(run[1].x) > 0.5 else Vector3(0.23, 0.125, w * 0.62), 0.05, rng.randfn(0.0, 0.12))
						m += w
			_bag.pole(c + Vector3(0.1, 1.45, 0.3), c + Vector3(d * 2.1, 0.05, 1.9), 0.075, ClimbCourse.wood(rng, 0.50))
			_bag.pole(c + Vector3(0.0, 1.30, 0.9), c + Vector3(d * 1.7, 0.04, 2.7), 0.065, ClimbCourse.wood(rng, 0.46))
		3:      # the hoist: what will not go over the bridges on a back comes up on a rope
			var c := _on_bend(i, 3.2, 6.2)
			var head := c + Vector3(0, 2.6, 0.9)
			for sx: float in [-0.7, 0.7]:
				_bag.pole(c + Vector3(sx, -0.2, -0.6), head + Vector3(sx * 0.15, 0, 0), 0.085, ClimbCourse.wood(rng, 0.54))
			_bag.pole(c + Vector3(0, -0.2, -2.2), head + Vector3(0, 0.05, 0.1), 0.075, ClimbCourse.wood(rng, 0.54))
			_bag.lash(head, Vector3.UP, 0.13, ClimbCourse.ROPE, 6)
			var drum := c + Vector3(0, 0.75, -0.75)
			_bag.tube(PackedVector3Array([drum + Vector3(-0.62, 0, 0), drum + Vector3(0.62, 0, 0)]), 0.10, 0.10, 12, ClimbCourse.wood(rng, 0.7), 0.0, true)
			for k in 9:
				_bag.lash(drum + Vector3(-0.32 + k * 0.08, 0, 0), Vector3.RIGHT, 0.12, ClimbCourse.ROPE, 1)
			for k in 4:
				var a := TAU * k / 4.0 + 0.4
				_bag.pole(drum + Vector3(0.62, 0, 0), drum + Vector3(0.66, cos(a) * 0.42, sin(a) * 0.42), 0.026, ClimbCourse.wood(rng, 0.62))
			_bag.rope(drum + Vector3(0, 0.12, 0), head + Vector3(0, -0.08, 0.1), 0.0, 0.02, ClimbCourse.ROPE, 4)
			_bag.rope(head + Vector3(0, -0.08, 0.12), head + Vector3(0.05, -4.6, 0.25), 0.0, 0.02, ClimbCourse.ROPE, 6)
			_basket(head + Vector3(0.05, -5.35, 0.25))
		4:      # little cairns, dozens: one from everybody who got this far and was glad
			for k in 26:
				var p := _on_bend(i, rng.randf_range(-0.2, 4.0), 0.5 + absf(rng.randfn(0.0, 0.75)))
				if absf(p.x - _on_bend(i, 2.6, 0.0).x) < 0.7:
					continue
				var y := 0.0
				var w := rng.randf_range(0.11, 0.23)
				for q in rng.randi_range(3, 6):
					var h := w * rng.randf_range(0.4, 0.6)
					_flat(p + Vector3(rng.randfn(0, 0.012), y + h * 0.4, rng.randfn(0, 0.012)), Vector3(w, h, w * rng.randf_range(0.8, 1.1)), 0.05)
					y += h * 0.95
					w *= rng.randf_range(0.68, 0.86)
		5:      # the last bend: bare, with a stone cut so you can lean on it and look back down
			var c := _on_bend(i, 1.2, 5.9)
			_cut_stone(Vector3(2.3, 1.05, 0.5), [PackedVector2Array([Vector2(-0.75, 0.30), Vector2(-0.35, 0.52), Vector2(-0.05, 0.38), Vector2(0.3, 0.66), Vector2(0.75, 0.42)])], 0.05, 9, Transform3D(Basis(Vector3.UP, PI), c), "LookingStone")
			for k in 5:
				_block(c + Vector3(rng.randf_range(-1.2, 1.2), 0.06, rng.randf_range(-0.6, 0.5)), Vector3(0.3, 0.2, 0.26) * rng.randf_range(0.7, 1.2))


func _hatchet(p: Vector3, d: float) -> void:
	var way := Vector3(d * 0.55, 0.62, 0.15).normalized()
	_bag.pole(p, p + way * 0.62, 0.02, ClimbCourse.wood(rng, 0.74), 0.9)
	_tm.push(Transform3D(Basis(Vector3.BACK, -d * 0.72), p))
	_tm.box(Vector3(0, 0.02, 0), Vector3(0.045, 0.11, 0.15), "iron", Vector3.ZERO, false)
	_tm.pop()


func _basket(p: Vector3) -> void:
	var mi := _sculpt("cage", "climb_wicker", WICKER, _turn(0.3, p, 1.9), 120.0)
	mi.name = "HoistBasket"
	for k in 3:
		var a := TAU * k / 3.0
		_bag.rope(p + Vector3(cos(a) * 0.28, 0.72, sin(a) * 0.28), p + Vector3(0, 0.98, 0), 0.0, 0.012, ClimbCourse.ROPE, 2)


# ------------------------------------------------------- the seven before you

func _left_behind(i: int) -> void:
	var part: Array = t.ledges[i][1]
	var s: float = (part[0] + part[1]) * 0.5
	var p := _at(i, s, 0.62)
	var d: float = t._legs[i]["dir"]
	var key: String = ["boots", "cup", "cairn", "lantern", "cage", "trunk", "marks"][i % 7]
	match key:
		"boots":       # side by side, toes to the drop, laces tucked in
			_flat(p + Vector3(0, 0.05, 0.0), Vector3(0.55, 0.11, 0.40), 0.0, 0.0)
			for sx: float in [-1.0, 1.0]:
				_sculpt("boot_tall", "climb_hide", HIDE, Transform3D(Basis(Vector3.UP, PI + sx * 0.05).scaled(Vector3(sx, 1, 1) * 1.12), p + Vector3(sx * 0.105, 0.135, 0.02)))
		"cup":         # by the drip, on its chain, so that nobody would carry it off
			_block(p + Vector3(0.02, 0.24, -0.08), Vector3(0.66, 0.62, 0.52), 0.05, 0.12)
			_block(p + Vector3(-0.42, 0.10, 0.10), Vector3(0.34, 0.26, 0.30), 0.2)
			_block(p + Vector3(0.0, 0.68, -0.10), Vector3(0.56, 0.34, 0.46), 0.03, 0.5)
			_sculpt("goblet", "climb_tin", TIN, _turn(0.4, p + Vector3(0.06, 0.835, 0.02), 1.35), 70.0)
			var pts: Array = []
			for k in 13:       # down over the edge to a staple in the stone
				var f := k / 12.0
				pts.append(p + Vector3(0.10 + 0.22 * f, 0.90 - 0.06 * minf(f * 3.0, 1.0) - 0.50 * maxf(f - 0.33, 0.0), 0.05 + 0.20 * smoothstep(0.0, 0.5, f)))
			for k in 12:
				_tm.tube([pts[k], pts[k + 1]], [0.011 if k % 2 else 0.006, 0.006 if k % 2 else 0.011], "iron", 5)
		"cairn":       # somebody lies under it. The blade is a good one, and nobody has taken it
			_put(7, p + Vector3(0, 0.22, 0.08), Vector3(1.10, 0.56, 0.56), 0.0, 0.0)      # what they are heaped on
			_put(6, p + Vector3(0.02, 0.56, 0.08), Vector3(0.50, 0.40, 0.32), 0.0, 0.4)
			var y := 0.0
			for ring in 7:
				var r := lerpf(0.82, 0.10, ring / 6.0)
				var n := maxi(2, int(r * 11.5))
				for k in n:
					var a := TAU * (k + 0.5 * (ring % 2)) / n
					var w := rng.randf_range(0.27, 0.39)
					_put(rng.randi() % 8, p + Vector3(cos(a) * r * 1.2, y + 0.09, sin(a) * r * 0.62 + 0.1), Vector3(w * 1.25, 0.175, w), 0.07, -a)
				y += 0.14
			var blade := WeaponBuilder.build({"id": "cairn_blade", "weapon_type": "longsword"})
			if blade:
				root.add_child(blade)
				blade.transform = Transform3D(Basis(Vector3.BACK, PI - 0.16 * d) * Basis(Vector3.UP, 0.5), p + Vector3(0.02, 1.62, 0.12))
				blade.name = "CairnBlade"
			_flat(p + Vector3(0.66, 0.06, 0.50), Vector3(0.26, 0.07, 0.2), 0.0)
			_sculpt("goblet", "climb_pewter", PEWTER, Transform3D(Basis(Vector3.BACK, 1.45), p + Vector3(0.62, 0.16, 0.50)), 50.0)
			_bag.rope(p + Vector3(-0.18, 1.30, 0.2), p + Vector3(0.22, 1.28, 0.2), 0.14, 0.012, ClimbCourse.ROPE, 6)
		"lantern":     # cold, with rime on the glass, in the middle of summer
			_put(7, p + Vector3(0, 0.09, 0), Vector3(0.70, 0.28, 0.56), 0.02, 0.2)
			_put(6, p + Vector3(0.0, 0.28, 0), Vector3(0.50, 0.19, 0.42), 0.02, 0.9)
			_sculpt("lantern", "climb_rime", {"base": Color(0.20, 0.23, 0.26), "deep": Color(0.03, 0.035, 0.045), "high": Color(0.86, 0.93, 0.98), "spot": Color(0.70, 0.80, 0.88), "spots": 0.75, "grain": Vector3.ONE * 60.0, "grain_amount": 0.6, "gloss": 0.5}, _turn(0.3, p + Vector3(0, 0.365, 0.02), 1.5), 90.0)
			for k in 14:
				var a := TAU * rng.randf()
				_tm.blob(p + Vector3(cos(a) * rng.randf_range(0.12, 0.42), 0.37 - rng.randf_range(0.0, 0.03), sin(a) * rng.randf_range(0.12, 0.32)), Vector3(0.05, 0.012, 0.045) * rng.randf_range(0.6, 1.6), "cloth_white", 7, 4)
		"cage":        # its door open. Seed still in the dish
			_flat(p + Vector3(0, 0.09, 0), Vector3(0.42, 0.18, 0.36), 0.02)
			_sculpt("cage", "climb_wicker", WICKER, _turn(0.5, p + Vector3(0, 0.175, 0.0), 1.15), 90.0)
			for k in 3:
				_sculpt("crow_sit", "climb_crow", {"base": Color(0.03, 0.03, 0.036), "deep": Color(0.008, 0.008, 0.01), "high": Color(0.12, 0.13, 0.16), "spot": Color(0.05, 0.05, 0.07), "spots": 0.4, "grain": Vector3.ONE * 60.0, "grain_amount": 0.35, "gloss": 0.4}, _turn([0.4, 2.2, -1.3][k], p + [Vector3(0.75, 0.0, 0.35), Vector3(-0.95, 0.0, 0.2), Vector3(0.12, 0.79, 0.02)][k], 1.25), 90.0)
		"trunk":       # it came up five legs of this on one back, and no further
			_sculpt("trunk", "climb_hide", HIDE, _turn(0.22, p + Vector3(0, 0.0, 0.18)), 130.0)
			_sculpt("trunk_lid", "climb_hide", HIDE, Transform3D(Basis(Vector3.UP, 0.22) * Basis(Vector3.RIGHT, 0.95), p + Vector3(-0.07, 0.47, -0.13)), 130.0)
			var lay := Transform3D(Basis(Vector3.UP, 0.22), p + Vector3(0, 0, 0.18))
			for k in 4:       # rolled coats, a book or two, and the best boots, never worn
				var roll := lay * Transform3D(Basis(Vector3.UP, PI * 0.5 + rng.randfn(0.0, 0.12)).scaled(Vector3(0.80, 1.0, 1.1)), Vector3(-0.38 + 0.19 * k, -0.17 + 0.035 * (k % 2), 0.0))
				_sculpt("bedroll", "climb_coat%d" % (k % 3), [WOOL, CANVAS, WOOL.merged({"base": Color(0.27, 0.075, 0.055), "deep": Color(0.08, 0.02, 0.016), "high": Color(0.42, 0.17, 0.12)}, true)][k % 3], roll, 60.0)
			_sculpt("boot_low", "climb_hide", HIDE, lay * Transform3D(Basis(Vector3.UP, 1.1) * Basis(Vector3.BACK, 1.3), Vector3(0.40, 0.47, 0.03)), 60.0)
			for sx: float in [-0.30, 0.30]:       # iron bands, and the hasp it was carried by
				_tm.push(lay * Transform3D(Basis(), Vector3(sx, 0.0, 0.0)))
				_tm.box(Vector3(0, 0.245, 0.318), Vector3(0.055, 0.485, 0.016), "iron", Vector3.ZERO, false)
				_tm.pop()
			_bag.rope(p + Vector3(0.60, 0.28, 0.30), p + Vector3(1.05, 0.02, 0.62), 0.14, 0.011, ClimbCourse.ROPE, 8)
		"marks":       # everybody who got this far cut one. There is room
			var strokes: Array = []
			for k in 44:
				var at := Vector2(-1.22 + 0.225 * (k % 11) + rng.randfn(0, 0.02), 0.62 + 0.36 * int(k / 11.0) + rng.randfn(0, 0.03))
				if k == 26 or k == 27:       # yours goes here
					continue
				strokes.append_array(_mark(at, rng))
			mark_wall = _cut_stone(Vector3(3.0, 2.25, 0.5), strokes, 0.03, 21, Transform3D(Basis(Vector3.RIGHT, -0.06), _at(i, s, 0.32) + Vector3(0, -0.15, 0)), "MarkStone", 0.6, 260.0)
			for k in 7:
				_block(p + Vector3(rng.randf_range(-1.7, 1.7), 0.07, rng.randf_range(0.0, 0.25)), Vector3(0.26, 0.17, 0.2) * rng.randf_range(0.6, 1.3))
	finds.append({"leg": i, "key": key, "pos": p})


## Somebody's sign: a few strokes, the kind a knife makes.
static func _mark(at: Vector2, r: RandomNumberGenerator) -> Array:
	var s := r.randf_range(0.055, 0.085)
	var P := func(x: float, y: float) -> Vector2: return at + Vector2(x, y) * s
	match r.randi() % 8:
		0: return [PackedVector2Array([P.call(-1, -1), P.call(1, 1)]), PackedVector2Array([P.call(-1, 1), P.call(1, -1)])]
		1: return [PackedVector2Array([P.call(0, -1.2), P.call(0, 1.2)]), PackedVector2Array([P.call(-0.8, 0.4), P.call(0, 1.2), P.call(0.8, 0.4)])]
		2: return [PackedVector2Array([P.call(-1, -0.9), P.call(0, 1), P.call(1, -0.9), P.call(-1, -0.9)])]
		3: return [PackedVector2Array([P.call(-0.9, -1), P.call(-0.9, 1)]), PackedVector2Array([P.call(-0.3, -1), P.call(-0.3, 1)]), PackedVector2Array([P.call(0.3, -1), P.call(0.3, 1)])]
		4: return [PackedVector2Array([P.call(-1, 0), P.call(-0.3, 0.9), P.call(0.3, -0.9), P.call(1, 0)])]
		5: return [PackedVector2Array([P.call(0, -1), P.call(0.9, 0), P.call(0, 1), P.call(-0.9, 0), P.call(0, -1)])]
		6: return [PackedVector2Array([P.call(-0.8, 1), P.call(-0.8, -1), P.call(0.8, -1)]), PackedVector2Array([P.call(0.3, 0.9), P.call(0.3, 0.1)])]
	return [PackedVector2Array([P.call(-0.9, 0.9), P.call(0, 0), P.call(0.9, 0.9)]), PackedVector2Array([P.call(0, 0), P.call(0, -1.1)])]


## Your own mark, cut into the space on the stone while you watch: the sign of your class.
func cut_yours(cls: String) -> void:
	var mi := mark_wall as MeshInstance3D
	var mat := mi.material_override as ShaderMaterial if mi else null
	if mat == null or _mark_img == null:
		return
	var strokes: Array = OWN.get(cls, OWN["metal"])
	var at := Vector2(-1.22 + 0.225 * 4.5, 0.62 + 0.36 * 2)
	for s: PackedVector2Array in strokes:
		for k in s.size() - 1:
			add_strokes(_mark_img, _mark_size, [PackedVector2Array([at + s[k] * 0.12, at + s[k + 1] * 0.12])], 0.038)
			var tex := _mark_img.duplicate() as Image
			tex.generate_mipmaps()
			mat.set_shader_parameter("cut_tex", ImageTexture.create_from_image(tex))
			await t.get_tree().create_timer(0.11).timeout


## The five signs, as a knife would do them.
static var OWN := {
	"shadow": [_bow(Vector2.ZERO, 1.0, 0.7, 5.6), _bow(Vector2(0.45, 0.0), 0.75, 1.2, 5.1)],
	"life": [PackedVector2Array([Vector2(0, -1), Vector2(0, 0.9)]), PackedVector2Array([Vector2(0, -0.3), Vector2(0.8, 0.3)]), PackedVector2Array([Vector2(0, 0.1), Vector2(-0.8, 0.7)])],
	"metal": [PackedVector2Array([Vector2(-0.9, 0.8), Vector2(0.9, 0.8), Vector2(0.9, 0.2), Vector2(-0.9, 0.2), Vector2(-0.9, 0.8)]), PackedVector2Array([Vector2(0, 0.2), Vector2(0, -1)])],
	"water": [PackedVector2Array([Vector2(-1, 0.5), Vector2(-0.5, 0.8), Vector2(0, 0.5), Vector2(0.5, 0.2), Vector2(1, 0.5)]), PackedVector2Array([Vector2(-1, -0.3), Vector2(-0.5, 0.0), Vector2(0, -0.3), Vector2(0.5, -0.6), Vector2(1, -0.3)])],
	"dragon": [PackedVector2Array([Vector2(-0.6, -0.9), Vector2(-0.8, -0.1), Vector2(-0.2, 0.3), Vector2(0, 1.1), Vector2(0.5, 0.2), Vector2(0.8, -0.3), Vector2(0.5, -0.9), Vector2(-0.6, -0.9)])],
}


static func _bow(at: Vector2, r: float, from: float, to: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 11:
		out.append(at + Vector2.from_angle(lerpf(from, to, k / 10.0)) * r)
	return out
