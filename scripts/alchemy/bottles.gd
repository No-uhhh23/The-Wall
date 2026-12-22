extends RefCounted
## Lily's bottles: one hand-blown shape per potion, with a real level of brew
## inside, a cork, and a finish that shows how good it is (a plain cork, a
## waxed one, a gold thread, a gold star on a brew with a sky in it).
##   var b := Bottles.make("mending_draught", 2)          # full, on its base
##   Bottles.set_fill(b, 0.4)                             # 0 empty .. 1 brim
## Origin at the middle of the base, +Y up, about 0.2 m tall.

const Items := preload("res://scripts/alchemy/alchemy_items.gd")
const GLASS := preload("res://art/shaders/potion_glass.gdshader")
const LIQUID := preload("res://art/shaders/potion_liquid.gdshader")

## The line each bottle is blown along: [half width, height] in centimetres
## from the base up, smoothed into one curve (outline()). The last three points
## are the top of the neck, the lip and the mouth. "flat" squeezes the depth,
## "flutes" ripples it like a melon, "box" makes it a pillow, "ears" gives it
## two little handles, "thread" winds a glass thread round it, "crescent"
## paints a moon on its face.
const SHAPES := {
	"round": {"p": [[0, 0.5], [2.2, 0.3], [3.1, 0], [3.5, 0.4], [2.5, 1.2], [4.8, 2.4], [6.7, 5.4], [6.2, 8.3], [4.2, 10.4], [2.2, 12.0], [1.45, 13.6], [1.4, 15.6], [2.5, 17.0], [2.2, 17.5]]},
	"heart": {"p": [[0, 0.5], [1.7, 0.3], [2.6, 0], [2.9, 0.4], [1.3, 1.4], [2.5, 3.2], [4.9, 6.2], [6.9, 9.6], [6.6, 12.2], [4.7, 13.5], [2.8, 13.0], [1.7, 13.0], [1.35, 14.4], [1.4, 16.4], [2.3, 17.6], [2.0, 18.0]], "flat": 0.6},
	"drop": {"p": [[0, 0.5], [2.6, 0.2], [3.8, 0], [4.9, 0.6], [6.0, 2.9], [5.7, 5.4], [4.2, 8.2], [2.5, 11.2], [1.5, 14.2], [1.2, 17.0], [1.3, 18.8], [2.2, 20.0], [1.9, 20.4]]},
	"squat": {"p": [[0, 0.6], [3.2, 0.3], [4.8, 0], [6.3, 0.7], [7.2, 2.8], [6.8, 5.0], [5.0, 6.8], [3.0, 8.0], [2.1, 9.3], [2.0, 10.6], [3.2, 12.0], [2.9, 12.5]], "ears": [[2.0, 10.2], [4.2, 10.9], [5.5, 9.4], [5.0, 6.7]]},
	"square": {"p": [[0, 0.5], [3.0, 0.2], [4.0, 0], [4.9, 0.6], [5.4, 2.8], [5.0, 5.8], [5.3, 8.4], [4.6, 10.4], [2.9, 11.6], [1.8, 12.6], [1.5, 14.0], [1.6, 15.2], [2.5, 16.3], [2.2, 16.8]], "box": 1.0},
	"vial": {"p": [[0, 0.5], [1.6, 0.3], [2.5, 0], [2.8, 0.4], [1.4, 1.5], [2.2, 3.0], [3.3, 5.6], [3.4, 8.2], [2.7, 11.4], [1.8, 14.0], [1.4, 15.8], [1.4, 17.0], [2.3, 18.2], [2.0, 18.6]], "thread": [3.2, 14.6, 3.5]},
	"tall": {"p": [[0, 0.5], [2.5, 0.2], [3.5, 0], [4.4, 0.6], [5.1, 3.2], [4.6, 6.0], [3.0, 8.2], [2.8, 9.2], [3.8, 11.4], [3.7, 13.4], [2.4, 15.4], [1.45, 17.0], [1.35, 18.8], [2.2, 20.0], [1.9, 20.4]]},
	"crown": {"p": [[0, 0.5], [2.6, 0.2], [3.6, 0], [4.1, 0.5], [3.1, 1.6], [5.0, 3.2], [6.8, 6.4], [6.4, 8.9], [4.4, 11.0], [2.4, 12.3], [1.65, 13.6], [1.6, 15.2], [2.8, 16.4], [2.4, 16.9]], "flutes": 8},
	"moon": {"p": [[0, 0.5], [2.0, 0.3], [2.9, 0], [3.2, 0.4], [1.5, 1.5], [3.4, 2.7], [6.3, 5.2], [7.3, 8.4], [6.4, 11.6], [4.1, 13.8], [2.2, 15.0], [1.45, 16.2], [1.4, 17.6], [2.3, 18.7], [2.0, 19.1]], "flat": 0.44, "crescent": 8.4},
}
const WALL := 0.0026     # how thick the glass is
const AROUND := 40
const WAX := Vector3(0.24, -0.2, 1.8)     # the cap: how far past the lip, how high it is widest, how tall above that

static var _meshes := {}
static var _mats := {}
static var _lines := {}


static func shape_of(recipe: String) -> String:
	return Items.RECIPES[recipe].bottle


## Height of the neck's mouth, in metres.
static func height(shape: String) -> float:
	return float(SHAPES[shape].p[-1][1]) * 0.01


## The brew's lowest and highest level in this shape.
static func _span(shape: String) -> Vector2:
	var p: Array = SHAPES[shape].p
	return Vector2(0.004, float(p[-3][1]) * 0.01 - 0.004)


## Where the brew stands at `fill`: evenly by height, so a line can be drawn.
static func level_at(shape: String, fill: float) -> float:
	var s := _span(shape)
	return lerpf(s.x, s.y, clampf(fill, 0.0, 1.0))


## The bottle's own curve, centimetres, from the middle of the base to the mouth.
static func outline(shape: String) -> PackedVector2Array:
	if not _lines.has(shape):
		_lines[shape] = _curve(SHAPES[shape].p, 8)
	return _lines[shape]


## Half width of the bottle at a height, in metres.
static func width_at(shape: String, y: float) -> float:
	var p := outline(shape)
	y = clampf(y * 100.0, 0.5, p[-1].y)
	var wide := 0.0
	for i in p.size() - 1:
		var lo := minf(p[i].y, p[i + 1].y)
		var hi := maxf(p[i].y, p[i + 1].y)
		if y >= lo and y <= hi and hi > lo:
			wide = maxf(wide, lerpf(p[i].x, p[i + 1].x, (y - p[i].y) / (p[i + 1].y - p[i].y)))
	return wide * 0.01


static func make(recipe: String, quality := 1, fill := 0.8, corked := true) -> Node3D:
	var r: Dictionary = Items.RECIPES[recipe]
	var shape: String = r.bottle
	var root := Node3D.new()
	root.name = "Bottle"
	root.set_meta("shape", shape)
	var brew := MeshInstance3D.new()
	brew.name = "Brew"
	brew.mesh = _mesh(shape, true)
	var m := ShaderMaterial.new()
	m.shader = LIQUID
	m.set_shader_parameter("color", r.color)
	m.set_shader_parameter("tall", height(shape) * 0.8)
	brew.material_override = m
	brew.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(brew)
	var glass := MeshInstance3D.new()
	glass.name = "Glass"
	glass.mesh = _mesh(shape, false)
	glass.sorting_offset = 0.05
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(glass)
	var top := Node3D.new()
	top.name = "Top"
	top.position.y = height(shape)
	root.add_child(top)
	set_quality(root, quality)
	set_fill(root, fill)
	top.visible = corked
	return root


static func set_fill(b: Node3D, fill: float) -> void:
	var brew: MeshInstance3D = b.get_node("Brew")
	brew.visible = fill > 0.004
	(brew.material_override as ShaderMaterial).set_shader_parameter("level", level_at(b.get_meta("shape"), fill))


static func set_slosh(b: Node3D, amount: float) -> void:
	((b.get_node("Brew") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("slosh", amount)


## Bright-edged glass, for an empty bottle that has to be seen against others.
static func set_shown(b: Node3D, on: bool) -> void:
	var glass: MeshInstance3D = b.get_node("Glass")
	for i in glass.mesh.get_surface_count():
		if glass.mesh.surface_get_material(i) == _mat("glass"):
			glass.set_surface_override_material(i, _mat("glass_shown") if on else null)


static func set_glow(b: Node3D, amount: float) -> void:
	((b.get_node("Brew") as MeshInstance3D).material_override as ShaderMaterial).set_shader_parameter("glow", amount)


## The cork and its dressing, and how clear the brew is.
static func set_quality(b: Node3D, q: int) -> void:
	var shape: String = b.get_meta("shape")
	var m := (b.get_node("Brew") as MeshInstance3D).material_override as ShaderMaterial
	m.set_shader_parameter("cloud", [0.85, 0.12, 0.0, 0.0][q])
	m.set_shader_parameter("glow", [0.12, 0.3, 0.5, 0.75][q])
	m.set_shader_parameter("stars", 1.0 if q == 3 else 0.0)
	var top: Node3D = b.get_node("Top")
	for c in top.get_children():
		top.remove_child(c)
		c.queue_free()
	var neck := float(SHAPES[shape].p[-1][0]) * 0.01
	var n := neck * 100.0
	var bits := ArrayMesh.new()
	var snug := 0.55 if q >= 1 else 1.0
	_lathe(bits, [[0, -1.6], [n * 0.60, -1.6], [n * 0.76, 0.0], [n * 0.86, 1.1 * snug], [n * 0.80, 1.7 * snug], [n * 0.45, 1.95 * snug], [0, 2.0 * snug]], _mat("cork"))
	var throat := float(SHAPES[shape].p[-3][1]) - float(SHAPES[shape].p[-1][1])
	var slim := width_at(shape, float(SHAPES[shape].p[-3][1]) * 0.01 - 0.004) * 100.0
	if q >= 1:      # dipped in wax: snug over the lip, with runs down the neck
		var wide := float(SHAPES[shape].p[-2][0])
		var dome := PackedVector2Array()      # a soft round cap, a little lumpy, as the wax sets
		for k in 9:
			var u := PI / 2 * k / 9.0
			dome.append(Vector2(lerpf(slim + 0.05, wide + WAX.x, sin(u)), lerpf(WAX.y, throat + 0.3, cos(u))))
		for k in 17:
			dome.append(_dome(wide + WAX.x, PI / 2 * k / 16.0))
		var lumps := func(at: Vector3, a: float) -> Vector3: 
			var k := 1.0 + 0.022 * sin(3.0 * a + 1.0) + 0.012 * sin(5.0 * a)
			return Vector3(at.x * k, at.y, at.z * k)
		var wax := [_grid(_thin(dome, 0.01), 36, lumps)]
		for k in 5:
			var a := k * 1.31 + 0.5
			var long: float = [1.7, 0.7, 1.2, 0.5, 2.1][k]
			var d := Vector3(cos(a), 0, sin(a))
			wax.append(_tube(PackedVector3Array([d * (wide + 0.02) + Vector3.UP * -0.3, d * (wide + 0.10) + Vector3.UP * (throat + 0.75), d * (slim + 0.16) + Vector3.UP * (throat - 0.1), d * (slim + 0.12) + Vector3.UP * (throat - long)]), 0.26, 5, 1.35))
		_commit(bits, wax, _mat(["", "wax_red", "wax_plum", "wax_night"][q]))
	if q >= 2:      # a gold thread round the neck, tied in a bow
		var turns := []
		for k in 3:
			turns.append(_ring(slim + 0.16, throat - 0.75 + k * 0.3, 0.17))
		var knot := Vector3(0, throat - 0.45, slim + 0.36)
		for side: float in [-1.0, 1.0]:
			turns.append(_tube(PackedVector3Array([knot, knot + Vector3(side * 0.9, 0.62, 0.35), knot + Vector3(side * 1.75, 0.35, 0.3), knot + Vector3(side * 1.55, -0.4, 0.35), knot + Vector3(side * 0.7, -0.35, 0.3), knot]), 0.13, 5))
			turns.append(_tube(PackedVector3Array([knot, knot + Vector3(side * 0.35, -0.8, 0.42), knot + Vector3(side * 0.85, -1.7, 0.75), knot + Vector3(side * 0.8, -2.4, 1.0)]), 0.12, 4))
		turns.append(_tube(PackedVector3Array([knot + Vector3(-0.22, 0, 0.08), knot + Vector3(0.22, 0, 0.08)]), 0.27, 5))
		_commit(bits, turns, _mat("gold"))
	var mi := MeshInstance3D.new()
	mi.mesh = bits
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top.add_child(mi)
	if q >= 3:      # and a gold star pressed into the front of the wax
		var star := MeshInstance3D.new()
		star.mesh = _star()
		star.material_override = _mat("gold")
		var wide := float(SHAPES[shape].p[-2][0]) + WAX.x
		var on := _dome(wide, 0.62)
		var up := _dome(wide, 0.63) - _dome(wide, 0.61)
		var tip := Vector3(0, up.y, up.x).normalized()      # flat on the wax, one point on top
		var out := Vector3(0, -up.x, up.y).normalized()
		star.transform = Transform3D(Basis(tip, out, tip.cross(out)).scaled(Vector3.ONE * neck * 0.62), Vector3(0, on.y, on.x) * 0.01)
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		top.add_child(star)


## The wax cap over a lip that, with its wax, is `wide`: from its widest (0) to its top (PI / 2).
static func _dome(wide: float, a: float) -> Vector2:
	return Vector2(wide * pow(maxf(cos(a), 0.0), 0.88), WAX.y + WAX.z * pow(sin(a), 0.88))


static func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: ShaderMaterial
	match key:
		"glass":
			m = ShaderMaterial.new()
			m.shader = GLASS
		"glass_shown":
			m = ShaderMaterial.new()
			m.shader = GLASS
			m.set_shader_parameter("shown", 1.0)
		"cork":
			m = ArtStyle.toon(Color(0.72, 0.54, 0.35), {"paint_scale": 90.0, "paint_strength": 0.3})
		"gold":
			m = ArtStyle.toon(Color(0.93, 0.72, 0.3), {"specular_strength": 1.6, "specular_glossiness": 70.0, "rim_strength": 0.7, "paint_strength": 0.04,
				"emission_color": Color(0.9, 0.6, 0.2), "emission_energy": 0.12})
		"enamel":
			m = ArtStyle.toon(Color(0.93, 0.74, 0.36), {"specular_strength": 0.9, "specular_glossiness": 50.0, "rim_strength": 0.3, "paint_strength": 0.05,
				"emission_color": Color(0.95, 0.7, 0.3), "emission_energy": 0.12})
		_:
			var c: Color = {"wax_red": Color(0.6, 0.13, 0.13), "wax_plum": Color(0.42, 0.16, 0.42), "wax_night": Color(0.12, 0.14, 0.34)}[key]
			m = ArtStyle.toon(c, {"specular_strength": 0.7, "specular_glossiness": 34.0, "rim_strength": 0.4, "paint_strength": 0.08, "paint_scale": 40.0})
	_mats[key] = m
	return m


static func _mesh(shape: String, inside: bool) -> ArrayMesh:
	var key := "%s %s" % [shape, inside]
	if _meshes.has(key):
		return _meshes[key]
	var s: Dictionary = SHAPES[shape]
	var line := outline(shape).duplicate()
	var bits := []
	if inside:
		# the same turning, a glass wall smaller and stopping in the neck
		var small := PackedVector2Array()
		var top := float(s.p[-3][1])
		for i in line.size():
			var along := (line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]).normalized()
			var q := line[i] + Vector2(-along.y, along.x) * WALL * 100.0
			if line[i].y > top and i > line.size() / 2.0:
				break
			small.append(Vector2(maxf(0.0, q.x) if i > 0 else 0.0, maxf(q.y, 0.35)))
		small.append(Vector2(0, small[-1].y))
		line = small
	else:
		var lip := line[-1]
		line.append_array([lip + Vector2(-0.3, 0.06), lip + Vector2(-0.55, -0.1), lip + Vector2(-0.7, -0.6)])
	bits.append(_grid(_thin(line, 0.03 if inside else 0.018), 64 if s.has("flutes") else (AROUND - 8 if inside else AROUND), _bend(s)))
	if not inside:
		var throat := float(s.p[-3][1]) - 1.5
		bits.append(_ring(width_at(shape, throat * 0.01) * 100.0 + 0.02, throat, 0.2))
		if s.has("ears"):
			for side: float in [-1.0, 1.0]:
				var ear := PackedVector3Array()
				for q: Array in s.ears:
					ear.append(Vector3(side * float(q[0]), q[1], 0))
				bits.append(_tube(ear, 0.36))
		if s.has("thread"):
			var wind := PackedVector3Array()
			for i in 90:
				var u := i / 89.0
				var y := lerpf(s.thread[0], s.thread[1], u)
				var r := width_at(shape, y * 0.01) * 100.0 + 0.03
				wind.append(Vector3(cos(u * TAU * s.thread[2]) * r, y, sin(u * TAU * s.thread[2]) * r))
			bits.append(_tube(wind, 0.17, 1))
	var m := ArrayMesh.new()
	_commit(m, bits, null if inside else _mat("glass"))
	if not inside and s.has("crescent"):
		_commit(m, _crescent(shape, s.crescent), _mat("enamel"))
	_meshes[key] = m
	return m


## How a shape's rings differ from plain circles.
static func _bend(s: Dictionary) -> Callable:
	var flat: float = s.get("flat", 1.0)
	var box: float = s.get("box", 0.0)
	var flutes: int = s.get("flutes", 0)
	if flat == 1.0 and box == 0.0 and flutes == 0:
		return Callable()
	return func(v: Vector3, a: float) -> Vector3:
		var r := Vector2(v.x, v.z).length()
		var body := smoothstep(0.018, 0.042, r)
		if box > 0.0:      # a soft pillow
			var d := Vector2(cos(a), sin(a))
			var k := lerpf(1.0, 0.93 / pow(pow(absf(d.x), 3.6) + pow(absf(d.y), 3.6), 1.0 / 3.6), box * body)
			v = Vector3(v.x * k, v.y, v.z * k)
		if flutes > 0:
			var k := 1.0 + 0.065 * body * smoothstep(0.012, 0.03, v.y) * (absf(cos(a * flutes * 0.5)) * 1.6 - 1.0)
			v = Vector3(v.x * k, v.y, v.z * k)
		return Vector3(v.x, v.y, v.z * lerpf(1.0, flat, body))


## Turns a profile (centimetres) into a surface of `into`. soft > 1 draws one
## smooth curve through the points; at 1 the corners are only rounded off.
static func _lathe(into: ArrayMesh, profile: Array, mat: Material, flat := 1.0, flutes := 0, box := 0.0, soft := 1) -> void:
	var line := _curve(profile, soft * 2) if soft > 1 else _soften(profile)
	_commit(into, [_grid(_thin(line), AROUND, _bend({"flat": flat, "flutes": flutes, "box": box}))], mat)


## One smooth line through all the points, however unevenly they stand.
static func _curve(p: Array, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var at := func(i: int) -> Vector2: return Vector2(p[i][0], p[i][1])
	for i in p.size() - 1:
		var p1: Vector2 = at.call(i)
		var p2: Vector2 = at.call(i + 1)
		var p0: Vector2 = at.call(i - 1) if i > 0 else Vector2(-p2.x, p2.y)
		var p3: Vector2 = at.call(i + 2) if i + 2 < p.size() else p2 * 2.0 - p1
		var t := sqrt(p1.distance_to(p2))
		for j in steps:
			var q := p1.cubic_interpolate_in_time(p2, p0, p3, float(j) / steps, t, -sqrt(p1.distance_to(p0)), t + sqrt(p2.distance_to(p3)))
			out.append(Vector2(maxf(0.0, q.x), q.y))
	out.append(at.call(p.size() - 1))
	return out


## Straight runs with every corner rounded over.
static func _soften(p: Array) -> PackedVector2Array:
	var out := PackedVector2Array([Vector2(p[0][0], p[0][1])])
	for i in range(1, p.size() - 1):
		var a := Vector2(p[i - 1][0], p[i - 1][1])
		var b := Vector2(p[i][0], p[i][1])
		var c := Vector2(p[i + 1][0], p[i + 1][1])
		var r := minf(a.distance_to(b), b.distance_to(c)) * 0.42
		var from := b + (a - b).normalized() * r
		var to := b + (c - b).normalized() * r
		for k in 4:
			var t := k / 3.0
			out.append(from.lerp(b, t).lerp(b.lerp(to, t), t))
	out.append(Vector2(p[-1][0], p[-1][1]))
	return out


## Leaves out points that a straight line would pass within a hair of.
static func _thin(p: PackedVector2Array, hair := 0.018) -> PackedVector2Array:
	var out := PackedVector2Array([p[0]])
	var from := 0
	for i in range(2, p.size()):
		var off := 0.0
		for j in range(from + 1, i):
			off = maxf(off, p[j].distance_to(Geometry2D.get_closest_point_to_segment(p[j], p[from], p[i])))
		if off > hair or p[from].distance_to(p[i]) > 1.3:
			out.append(p[i - 1])
			from = i - 1
	out.append(p[-1])
	return out


## A turned surface: [points, normals, triangles], in metres.
static func _grid(line: PackedVector2Array, around: int, bend := Callable()) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedInt32Array()
	for q in line:
		for k in around:
			var a := TAU * k / around
			var at := Vector3(cos(a) * q.x, q.y, sin(a) * q.x) * 0.01
			v.append(bend.call(at, a) if bend.is_valid() else at)
	var rows := line.size()
	for i in rows:
		for k in around:
			var up := v[mini(i + 1, rows - 1) * around + k] - v[maxi(i - 1, 0) * around + k]
			var side := v[i * around + (k + 1) % around] - v[i * around + (k + around - 1) % around]
			var out := up.cross(side)
			if line[i].x < 0.001:      # the pole
				out = Vector3(0, -1 if i == 0 else 1, 0)
			n.append(out.normalized())
			if i < rows - 1:
				var k2 := (k + 1) % around
				var a := i * around + k
				var b := i * around + k2
				if line[i].x > 0.001:
					t.append_array([a, b, a + around])
				if line[i + 1].x > 0.001:
					t.append_array([b, b + around, a + around])
	return [v, n, t]


## A little ring of wire round the neck (centimetres).
static func _ring(r: float, y: float, thick: float) -> Array:
	var line := PackedVector2Array()
	for k in 9:
		var a := PI * k / 8.0 - PI / 2
		line.append(Vector2(r + cos(a) * thick, y + sin(a) * thick))
	return _grid(line, 28)


## A drawn thread or handle through `path` (centimetres), smoothed `steps`
## times, with round ends; `drop` > 1 swells it towards the end like a run of wax.
static func _tube(path: PackedVector3Array, r: float, steps := 6, drop := 1.0) -> Array:
	var p := PackedVector3Array()
	for i in path.size() - 1:
		for j in steps:
			p.append(path[i].cubic_interpolate(path[i + 1], path[maxi(i - 1, 0)], path[mini(i + 2, path.size() - 1)], float(j) / steps))
	p.append(path[-1])
	var last := p[-1] - p[-2]
	var first := p[0] - p[1]
	var foot := p[0]
	var tip := p[-1]
	for u: float in [0.5, 0.87, 1.0]:      # round ends
		p.insert(0, foot + first.normalized() * r * u)
		p.append(tip + last.normalized() * r * drop * u)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedInt32Array()
	var side := Vector3.ZERO
	const SIDES := 8
	for i in p.size():
		var along := (p[mini(i + 1, p.size() - 1)] - p[maxi(i - 1, 0)]).normalized()
		side = (side if side != Vector3.ZERO else along.cross(Vector3(0.31, 0.4, 0.86))).slide(along).normalized()
		var other := along.cross(side)
		var u := float(i) / (p.size() - 1)
		var w := r * lerpf(1.0, drop, u * u)
		w *= [0.02, 0.5, 0.87, 1.0][mini(3, mini(i, p.size() - 1 - i))]
		for k in SIDES:
			var a := TAU * k / SIDES
			var d := side * cos(a) + other * sin(a)
			v.append((p[i] + d * w) * 0.01)
			n.append(d)
			if i < p.size() - 1:
				var k2 := (k + 1) % SIDES
				var q := i * SIDES
				t.append_array([q + k, q + k + SIDES, q + k2, q + k2, q + k + SIDES, q + k2 + SIDES])
	return [v, n, t]


## A crescent moon in enamel, lying on the front and the back of the glass.
static func _crescent(shape: String, y: float) -> Array:
	var out := []
	for face: float in [1.0, -1.0]:
		var v := PackedVector3Array()
		var n := PackedVector3Array()
		var t := PackedInt32Array()
		var bend := _bend(SHAPES[shape])
		for i in 33:
			var a := lerpf(-1.9, 1.9, i / 32.0) + 2.7
			var thick := 1.15 * pow(cos((i / 32.0 - 0.5) * PI), 0.8) + 0.02
			for j in 5:
				var u := j / 4.0
				var r := 3.3 - thick * u
				var at := Vector2(cos(a) * r + 0.3, y + sin(a) * r)
				# find the glass behind this spot
				var w := width_at(shape, at.y * 0.01)
				var across := clampf(at.x * 0.01 / w, -1.0, 1.0)
				var q := Vector3(at.x * 0.01, at.y * 0.01, sqrt(maxf(0.0, 1.0 - across * across)) * w)
				q = bend.call(q, atan2(q.z, q.x)) if bend.is_valid() else q
				q.z += 0.0002 + 0.0011 * sin(u * PI)
				v.append(Vector3(q.x, q.y, q.z * face))
				n.append((Vector3(cos(a) * (0.5 - u) * 1.4, sin(a) * (0.5 - u) * 1.4, face)).normalized())
				if i < 32 and j < 4:
					var k := i * 5 + j
					t.append_array([k, k + 1, k + 5, k + 1, k + 6, k + 5] if face > 0.0 else [k, k + 5, k + 1, k + 1, k + 5, k + 6])
		out.append([v, n, t])
	return out


static func _commit(into: ArrayMesh, bits: Array, mat: Material) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedInt32Array()
	for b: Array in bits:
		var from := v.size()
		v.append_array(b[0])
		n.append_array(b[1])
		for i: int in b[2]:
			t.append(from + i)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_INDEX] = t
	into.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	if mat:
		into.surface_set_material(into.get_surface_count() - 1, mat)


## A plump five-pointed star, a unit across the middle to a point.
static func _star() -> ArrayMesh:
	if _meshes.has("star"):
		return _meshes["star"]
	var line := PackedVector2Array()
	for i in 7:
		line.append(Vector2(100.0 * cos(i / 6.0 * PI / 2), 26.0 * sin(i / 6.0 * PI / 2)))
	line[-1].x = 0.0
	var m := ArrayMesh.new()
	_commit(m, [_grid(line, 60, func(v: Vector3, a: float) -> Vector3:
		var k := 0.44 + 0.46 * pow(0.5 + 0.5 * cos(a * 5.0), 1.5)
		return Vector3(v.x * k, v.y, v.z * k))], null)
	_meshes["star"] = m
	return m
