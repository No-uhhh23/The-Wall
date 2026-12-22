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

## Profiles: [half width, height] in centimetres from the base up. "flat"
## squeezes the depth, "sides" > 0 facets it, "box" squares it off.
const SHAPES := {
	"round": {"p": [[0, 0], [3.0, 0], [4.4, 0.7], [6.0, 3.0], [6.3, 5.4], [5.2, 8.0], [3.0, 9.9], [1.75, 11.4], [1.6, 14.6], [2.2, 15.3], [2.2, 16.0]]},
	"heart": {"p": [[0, 0], [1.6, 0], [2.2, 0.5], [4.0, 3.2], [5.9, 6.4], [6.7, 9.0], [6.2, 11.0], [4.3, 12.2], [2.0, 12.7], [1.7, 13.6], [1.6, 15.8], [2.2, 16.5], [2.2, 17.1]], "flat": 0.62},
	"drop": {"p": [[0, 0], [2.8, 0], [4.6, 0.8], [5.8, 2.9], [5.7, 5.0], [4.5, 7.8], [3.0, 10.6], [1.9, 13.2], [1.5, 16.2], [2.1, 17.2], [2.1, 17.9]]},
	"squat": {"p": [[0, 0], [5.0, 0], [6.4, 0.8], [6.9, 2.8], [6.6, 5.2], [5.0, 7.0], [2.7, 7.9], [2.2, 8.8], [2.1, 10.8], [2.8, 11.5], [2.8, 12.2]]},
	"square": {"p": [[0, 0], [4.0, 0], [4.7, 0.5], [4.9, 1.6], [4.9, 9.0], [4.5, 10.2], [2.6, 11.3], [1.8, 12.0], [1.7, 14.6], [2.3, 15.3], [2.3, 16.0]], "box": 1.0},
	"vial": {"p": [[0, 0], [1.3, 0], [2.4, 0.6], [2.9, 1.8], [2.9, 13.4], [2.6, 14.4], [1.7, 15.2], [1.6, 16.6], [2.3, 17.2], [2.3, 17.8]]},
	"tall": {"p": [[0, 0], [3.0, 0], [3.7, 0.6], [3.3, 2.6], [3.9, 6.4], [4.3, 10.6], [3.8, 12.8], [2.1, 14.4], [1.5, 15.8], [1.4, 19.2], [2.0, 19.9], [2.0, 20.6]]},
	"crown": {"p": [[0, 0], [3.4, 0], [4.4, 1.0], [6.3, 5.2], [6.5, 6.4], [5.6, 8.8], [3.4, 10.9], [2.0, 12.0], [1.9, 14.6], [2.6, 15.3], [2.6, 16.1]], "sides": 8},
	"moon": {"p": [[0, 0], [2.6, 0], [3.0, 0.5], [2.6, 1.2], [4.6, 2.6], [6.4, 5.0], [7.0, 7.8], [6.4, 10.6], [4.6, 13.0], [2.3, 14.2], [1.7, 15.2], [1.6, 17.0], [2.2, 17.7], [2.2, 18.3]], "flat": 0.5},
}
const WALL := 0.0028     # how thick the glass is
const AROUND := 28

static var _meshes := {}
static var _mats := {}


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


## Half width of the bottle at a height, in metres.
static func width_at(shape: String, y: float) -> float:
	var p: Array = SHAPES[shape].p
	y *= 100.0
	for i in range(1, p.size() - 1):
		if y <= float(p[i + 1][1]):
			var span := maxf(0.001, float(p[i + 1][1]) - float(p[i][1]))
			return lerpf(p[i][0], p[i + 1][0], clampf((y - float(p[i][1])) / span, 0.0, 1.0)) * 0.01
	return float(p[-1][0]) * 0.01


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
	glass.material_override = _mat("glass")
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
	var bits := ArrayMesh.new()
	_lathe(bits, [[0, -1.6], [neck * 62.0, -1.6], [neck * 80.0, 0.0], [neck * 88.0, 1.0], [neck * 84.0, 1.5], [neck * 60.0, 1.7], [0, 1.75]], _mat("cork"))
	if q >= 1:      # dipped in wax, with a run down the neck
		_lathe(bits, [[neck * 108.0, -1.1], [neck * 113.0, -0.9], [neck * 112.0, 0.1], [neck * 98.0, 1.4], [neck * 72.0, 2.05], [neck * 30.0, 2.2], [0, 2.2]],
			_mat(["", "wax_red", "wax_plum", "wax_night"][q]))
	if q >= 2:      # a gold thread round the neck
		for k in 3:
			var y := -2.3 - k * 0.32
			_lathe(bits, [[neck * 84.0, y - 0.13], [neck * 96.0, y], [neck * 84.0, y + 0.13]], _mat("gold"))
	var mi := MeshInstance3D.new()
	mi.mesh = bits
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	top.add_child(mi)
	if q >= 3:      # and a gold star pressed into the wax
		var star := MeshInstance3D.new()
		star.mesh = _star()
		star.material_override = _mat("gold")
		star.position.y = 0.0222
		star.scale = Vector3.ONE * neck
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		top.add_child(star)


static func _mat(key: String) -> Material:
	if _mats.has(key):
		return _mats[key]
	var m: ShaderMaterial
	match key:
		"glass":
			m = ShaderMaterial.new()
			m.shader = GLASS
		"cork":
			m = ArtStyle.toon(Color(0.72, 0.54, 0.35), {"paint_scale": 90.0, "paint_strength": 0.3})
		"gold":
			m = ArtStyle.toon(Color(0.93, 0.72, 0.3), {"specular_strength": 1.6, "specular_glossiness": 70.0, "rim_strength": 0.7, "paint_strength": 0.04,
				"emission_color": Color(0.9, 0.6, 0.2), "emission_energy": 0.12})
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
	var p: Array = s.p
	if inside:
		# the same turning, a glass wall smaller and stopping in the neck
		p = p.slice(0, p.size() - 2).map(func(q: Array) -> Array: return [maxf(0.0, float(q[0]) - WALL * 100.0) if q[0] > 0 else 0, maxf(0.35, float(q[1]))])
		p.append([0, p[-1][1]])
	var m := ArrayMesh.new()
	_lathe(m, p, null, s.get("flat", 1.0), s.get("sides", 0), s.get("box", 0.0), 5)
	_meshes[key] = m
	return m


## Turns a profile (centimetres) into a surface of `into`. Smoothed `soft`
## times between points; sides > 0 keeps that many flat facets.
static func _lathe(into: ArrayMesh, profile: Array, mat: Material, flat := 1.0, sides := 0, box := 0.0, soft := 1) -> void:
	var line := PackedVector2Array()
	for i in profile.size() - 1:
		var p1 := Vector2(profile[i][0], profile[i][1])
		var p2 := Vector2(profile[i + 1][0], profile[i + 1][1])
		var p0 := Vector2(profile[maxi(i - 1, 0)][0], profile[maxi(i - 1, 0)][1])
		var p3 := Vector2(profile[mini(i + 2, profile.size() - 1)][0], profile[mini(i + 2, profile.size() - 1)][1])
		var hard := soft == 1 or i == 0
		var steps := 1 if hard else soft
		for j in steps:
			line.append(p1 if hard else p1.cubic_interpolate(p2, p0, p3, float(j) / steps))
	line.append(Vector2(profile[-1][0], profile[-1][1]))
	for i in line.size():
		line[i] = Vector2(maxf(0.0, line[i].x), line[i].y) * 0.01
	var n := sides if sides > 0 else AROUND
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if sides > 0:
		st.set_smooth_group(-1)
	var rings: Array = []
	for q in line:
		var ring := PackedVector3Array()
		for k in n:
			var a := TAU * k / n
			var d := Vector2(cos(a), sin(a))
			if box > 0.0:      # a rounded square
				d *= lerpf(1.0, 0.86 / pow(pow(absf(d.x), 5.0) + pow(absf(d.y), 5.0), 0.2), box * smoothstep(0.022, 0.036, q.x))
			ring.append(Vector3(d.x * q.x, q.y, d.y * q.x * lerpf(1.0, flat, smoothstep(0.022, 0.04, q.x))))
		rings.append(ring)
	for i in rings.size() - 1:
		for k in n:
			var k2 := (k + 1) % n
			var a: Vector3 = rings[i][k]
			var b: Vector3 = rings[i][k2]
			var c: Vector3 = rings[i + 1][k]
			var d: Vector3 = rings[i + 1][k2]
			for tri: Array in [[a, b, c], [b, d, c]]:
				if (tri[1] - tri[0]).cross(tri[2] - tri[0]).length_squared() > 1e-16:
					for v: Vector3 in tri:
						st.add_vertex(v)
	st.index()
	st.generate_normals()
	if mat:
		st.set_material(mat)
	st.commit(into)


static func _star() -> ArrayMesh:
	if _meshes.has("star"):
		return _meshes["star"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for k in 10:
		var r0 := 0.85 if k % 2 == 0 else 0.36
		var r1 := 0.36 if k % 2 == 0 else 0.85
		var a := TAU * k / 10.0
		var b := TAU * (k + 1) / 10.0
		for v: Vector3 in [Vector3(0, 0.16, 0), Vector3(cos(a) * r0, 0.0, sin(a) * r0), Vector3(cos(b) * r1, 0.0, sin(b) * r1)]:
			st.add_vertex(v)
	st.generate_normals()
	_meshes["star"] = st.commit()
	return _meshes["star"]
