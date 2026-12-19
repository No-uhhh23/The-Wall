@tool
class_name OutpostKit
extends RefCounted
## Small helpers that turn primitive meshes into outpost props.
## Every helper adds its node under `parent` and returns it.
##
## Materials come from PALETTE through mat(). To restyle the outpost (for
## example with the project's art-style shaders) change mat() or PALETTE in one
## place; every building picks it up.

const PALETTE := {
	"ground": Color(0.42, 0.52, 0.27),
	"ground_dark": Color(0.33, 0.43, 0.22),
	"dirt": Color(0.52, 0.42, 0.29),
	"stone": Color(0.58, 0.56, 0.52),
	"stone_dark": Color(0.42, 0.4, 0.38),
	"rock": Color(0.46, 0.42, 0.38),
	"rock_dark": Color(0.33, 0.3, 0.28),
	"wood": Color(0.47, 0.32, 0.19),
	"wood_dark": Color(0.3, 0.2, 0.12),
	"plaster": Color(0.86, 0.8, 0.68),
	"iron": Color(0.25, 0.25, 0.27),
	"bark": Color(0.36, 0.25, 0.16),
	"leaf": Color(0.32, 0.55, 0.24),
	"pine": Color(0.17, 0.36, 0.22),
	"water": Color(0.25, 0.5, 0.65),
	"cloth_red": Color(0.68, 0.18, 0.14),
	"cloth_blue": Color(0.17, 0.36, 0.62),
	"cloth_purple": Color(0.45, 0.22, 0.55),
	"cloth_gold": Color(0.8, 0.62, 0.22),
	"cloth_green": Color(0.24, 0.5, 0.3),
	"cloth_teal": Color(0.16, 0.52, 0.5),
	"cloth_cream": Color(0.9, 0.85, 0.72),
	"roof_red": Color(0.6, 0.2, 0.14),
	"roof_slate": Color(0.3, 0.34, 0.4),
	"roof_thatch": Color(0.7, 0.58, 0.32),
	"roof_green": Color(0.25, 0.4, 0.28),
	"ring": Color(0.55, 0.2, 0.15),
}

## Emissive materials: name -> [albedo, emission, energy]
const GLOW := {
	"window": [Color(1.0, 0.75, 0.4), Color(1.0, 0.62, 0.3), 1.6],
	"fire": [Color(1.0, 0.5, 0.15), Color(1.0, 0.45, 0.1), 4.0],
	"portal": [Color(0.05, 0.02, 0.1), Color(0.4, 0.25, 0.95), 2.5],
	"rune": [Color(0.5, 0.8, 1.0), Color(0.45, 0.75, 1.0), 3.0],
	"crystal": [Color(0.6, 0.9, 1.0), Color(0.4, 0.8, 1.0), 2.0],
	"relic": [Color(0.8, 0.5, 1.0), Color(0.7, 0.35, 1.0), 2.5],
	"void": [Color(0.0, 0.0, 0.0), Color(0.0, 0.0, 0.0), 0.0],
}

## Keys that use a ready-made material from the art style (res://art/).
const ART_MATS := {
	"ground": "res://art/materials/ground_grass.tres",
	"dirt": "res://art/materials/dirt_path.tres",
	"stone": "res://art/materials/stone_wall.tres",
	"rock": "res://art/materials/rock.tres",
	"rock_dark": "res://art/materials/rock_dark.tres",
	"wood": "res://art/materials/wood.tres",
	"wood_dark": "res://art/materials/wood_dark.tres",
	"plaster": "res://art/materials/plaster.tres",
	"iron": "res://art/materials/iron.tres",
	"roof_red": "res://art/materials/roof_red.tres",
	"roof_slate": "res://art/materials/roof_blue.tres",
	"roof_thatch": "res://art/materials/roof_ochre.tres",
	"roof_green": "res://art/materials/roof_plum.tres",
	"cloth_cream": "res://art/materials/cloth_canvas.tres",
	"cloth_red": "res://art/materials/cloth_banner_crimson.tres",
	"portal": "res://art/materials/portal_glow.tres",
	"relic": "res://art/materials/relic_glow.tres",
}

## Set false to see plain StandardMaterial3D (handy when debugging shapes).
static var use_art_style := true
static var _cache := {}


static func mat(key: String) -> Material:
	if _cache.has(key):
		return _cache[key]
	var m: Material = null
	if use_art_style and ART_MATS.has(key) and ResourceLoader.exists(ART_MATS[key]):
		m = load(ART_MATS[key])
	else:
		var std := _standard(key)
		m = ArtStyle.from_standard(std) if use_art_style else std
	_cache[key] = m
	return m


static func _standard(key: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if GLOW.has(key):
		var g: Array = GLOW[key]
		m.albedo_color = g[0]
		m.emission_enabled = true
		m.emission = g[1]
		m.emission_energy_multiplier = g[2]
	else:
		m.albedo_color = PALETTE.get(key, Color.MAGENTA)
		m.roughness = 0.9
	if key == "iron":
		m.metallic = 0.6
		m.roughness = 0.5
	if key.begins_with("cloth_"):
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


## Foliage tinted by per-instance color (for MultiMesh trees).
static func foliage_mat(key: String) -> Material:
	var k := "fol_" + key
	if _cache.has(k):
		return _cache[k]
	var m: Material
	if use_art_style:
		m = ArtStyle.foliage(Color.WHITE, Color(1.35, 1.3, 1.0), {"use_vertex_color": true})
	else:
		var std := StandardMaterial3D.new()
		std.vertex_color_use_as_albedo = true
		m = std
	_cache[k] = m
	return m


static func group(parent: Node, name: String, pos: Vector3, yaw_deg: float = 0.0) -> Node3D:
	var n := Node3D.new()
	n.name = name
	n.position = pos
	n.rotation_degrees.y = yaw_deg
	parent.add_child(n)
	return n


static func _place(parent: Node, mesh: Mesh, pos: Vector3, mat_key: String, rot_deg: Vector3, scale: Vector3 = Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scale
	if mat_key != "":
		mi.material_override = mat(mat_key)
	parent.add_child(mi)
	return mi


static func _add_body(mi: MeshInstance3D, shape: Shape3D) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	mi.add_child(body)


static func box(parent: Node, pos: Vector3, size: Vector3, mat_key: String, rot_deg: Vector3 = Vector3.ZERO, collide: bool = true) -> MeshInstance3D:
	var m := BoxMesh.new()
	m.size = size
	var mi := _place(parent, m, pos, mat_key, rot_deg)
	if collide:
		var s := BoxShape3D.new()
		s.size = size
		_add_body(mi, s)
	return mi


static func cyl(parent: Node, pos: Vector3, radius: float, height: float, mat_key: String, collide: bool = true, top_radius: float = -1.0, sides: int = 16, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var m := CylinderMesh.new()
	m.bottom_radius = radius
	m.top_radius = radius if top_radius < 0.0 else top_radius
	m.height = height
	m.radial_segments = sides
	m.rings = 1
	var mi := _place(parent, m, pos, mat_key, rot_deg)
	if collide:
		var s := CylinderShape3D.new()
		s.radius = maxf(radius, m.top_radius)
		s.height = height
		_add_body(mi, s)
	return mi


static func sphere(parent: Node, pos: Vector3, radius: float, mat_key: String, scale: Vector3 = Vector3.ONE, collide: bool = false) -> MeshInstance3D:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = 16
	m.rings = 8
	var mi := _place(parent, m, pos, mat_key, Vector3.ZERO, scale)
	if collide:
		# Physics can't scale a sphere unevenly, so bake the squash into a hull.
		var pts := PackedVector3Array()
		for v in m.get_mesh_arrays()[Mesh.ARRAY_VERTEX]:
			pts.append(v * scale)
		var s := ConvexPolygonShape3D.new()
		s.points = pts
		var body := StaticBody3D.new()
		body.position = pos
		var cs := CollisionShape3D.new()
		cs.shape = s
		body.add_child(cs)
		parent.add_child(body)
	return mi


## Gable roof. The ridge runs along local Z.
static func roof(parent: Node, pos: Vector3, size: Vector3, mat_key: String) -> MeshInstance3D:
	var m := PrismMesh.new()
	m.size = size
	var mi := _place(parent, m, pos, mat_key, Vector3.ZERO)
	var s := ConvexPolygonShape3D.new()
	s.points = PackedVector3Array([
		Vector3(-size.x / 2, -size.y / 2, -size.z / 2), Vector3(size.x / 2, -size.y / 2, -size.z / 2),
		Vector3(0, size.y / 2, -size.z / 2), Vector3(-size.x / 2, -size.y / 2, size.z / 2),
		Vector3(size.x / 2, -size.y / 2, size.z / 2), Vector3(0, size.y / 2, size.z / 2)])
	_add_body(mi, s)
	return mi


static func label(parent: Node, pos: Vector3, text: String, font_size: int = 64, color: Color = Color(1, 0.92, 0.75)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.font_size = font_size
	l.outline_size = maxi(8, font_size / 5)
	l.modulate = color
	l.pixel_size = 0.01
	l.no_depth_test = false
	parent.add_child(l)
	return l


static func light(parent: Node, pos: Vector3, color: Color = Color(1, 0.65, 0.3), energy: float = 2.0, reach: float = 10.0) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.shadow_enabled = false
	parent.add_child(l)
	return l


## A post with a glowing lantern on top.
static func lamp(parent: Node, pos: Vector3, height: float = 3.2) -> void:
	cyl(parent, pos + Vector3(0, height / 2, 0), 0.12, height, "wood_dark", true, -1.0, 8)
	box(parent, pos + Vector3(0, height + 0.25, 0), Vector3(0.45, 0.5, 0.45), "window", Vector3.ZERO, false)
	box(parent, pos + Vector3(0, height + 0.56, 0), Vector3(0.6, 0.1, 0.6), "iron", Vector3.ZERO, false)
	light(parent, pos + Vector3(0, height + 0.2, 0), Color(1, 0.7, 0.4), 1.6, 11.0)


static func barrel(parent: Node, pos: Vector3) -> void:
	cyl(parent, pos + Vector3(0, 0.55, 0), 0.45, 1.1, "wood", true, 0.4, 12)


static func crate(parent: Node, pos: Vector3, s: float = 0.9, yaw: float = 0.0) -> void:
	box(parent, pos + Vector3(0, s / 2, 0), Vector3(s, s, s), "wood", Vector3(0, yaw, 0))


static func bench(parent: Node, pos: Vector3, yaw: float = 0.0, length: float = 2.4) -> void:
	var g := group(parent, "Bench", pos, yaw)
	box(g, Vector3(0, 0.45, 0), Vector3(length, 0.12, 0.5), "wood")
	box(g, Vector3(-length / 2 + 0.2, 0.2, 0), Vector3(0.12, 0.4, 0.45), "wood_dark", Vector3.ZERO, false)
	box(g, Vector3(length / 2 - 0.2, 0.2, 0), Vector3(0.12, 0.4, 0.45), "wood_dark", Vector3.ZERO, false)


static func banner(parent: Node, pos: Vector3, cloth: String, height: float = 6.0) -> void:
	cyl(parent, pos + Vector3(0, height / 2, 0), 0.1, height, "wood_dark", true, -1.0, 8)
	box(parent, pos + Vector3(0.65, height - 1.4, 0), Vector3(1.2, 2.4, 0.05), cloth, Vector3.ZERO, false)


static func campfire(parent: Node, pos: Vector3) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		box(parent, pos + Vector3(cos(a) * 1.0, 0.15, sin(a) * 1.0), Vector3(0.4, 0.3, 0.35), "stone_dark", Vector3(0, rad_to_deg(-a), 0), false)
	for i in 3:
		box(parent, pos + Vector3(0, 0.2, 0), Vector3(1.4, 0.18, 0.18), "wood_dark", Vector3(0, i * 60.0, 12), false)
	cyl(parent, pos + Vector3(0, 0.55, 0), 0.35, 0.8, "fire", false, 0.0, 8)
	light(parent, pos + Vector3(0, 1.2, 0), Color(1, 0.55, 0.2), 2.5, 12.0)


## Simple house: four walls, door on +Z, windows, gable roof, optional chimney.
static func house(parent: Node, name: String, pos: Vector3, yaw: float, size: Vector3, wall_mat: String, roof_mat: String, chimney: bool = true) -> Node3D:
	var g := group(parent, name, pos, yaw)
	box(g, Vector3(0, size.y / 2, 0), size, wall_mat)
	# timber frame accents
	for sx in [-1, 1]:
		box(g, Vector3(sx * size.x / 2, size.y / 2, size.z / 2), Vector3(0.35, size.y, 0.35), "wood_dark", Vector3.ZERO, false)
		box(g, Vector3(sx * size.x / 2, size.y / 2, -size.z / 2), Vector3(0.35, size.y, 0.35), "wood_dark", Vector3.ZERO, false)
	box(g, Vector3(0, size.y - 0.15, size.z / 2 + 0.02), Vector3(size.x, 0.3, 0.3), "wood_dark", Vector3.ZERO, false)
	box(g, Vector3(0, 1.3, size.z / 2 + 0.05), Vector3(1.6, 2.6, 0.12), "wood_dark", Vector3.ZERO, false)
	var nwin := maxi(1, int(size.x / 5.0))
	for i in nwin:
		var wx := -size.x / 2 + (i + 0.5) * size.x / nwin
		if absf(wx) < 1.6:
			continue
		box(g, Vector3(wx, size.y * 0.6, size.z / 2 + 0.05), Vector3(1.0, 1.1, 0.1), "window", Vector3.ZERO, false)
	for sx in [-1, 1]:
		box(g, Vector3(sx * (size.x / 2 + 0.05), size.y * 0.6, 0), Vector3(0.1, 1.1, 1.0), "window", Vector3.ZERO, false)
	var rh := minf(size.x, size.z) * 0.45
	roof(g, Vector3(0, size.y + rh / 2, 0), Vector3(size.x + 1.2, rh, size.z + 1.2), roof_mat)
	if chimney:
		box(g, Vector3(size.x * 0.28, size.y + rh * 0.8, -size.z * 0.2), Vector3(1.0, rh * 1.4, 1.0), "stone_dark")
	return g


## Market stall facing local +Z: counter, posts, sloped awning, goods.
static func stall(parent: Node, name: String, pos: Vector3, yaw: float, title: String, cloth: String, goods: Array) -> Node3D:
	var g := group(parent, name, pos, yaw)
	box(g, Vector3(0, 0.5, 0.9), Vector3(3.8, 1.0, 0.8), "wood")
	box(g, Vector3(0, 1.0, -1.1), Vector3(3.8, 2.0, 0.4), "wood_dark")
	for x in [-1.8, 1.8]:
		for z in [-1.2, 1.2]:
			box(g, Vector3(x, 1.4 if z > 0 else 1.6, z), Vector3(0.15, 2.8 if z > 0 else 3.2, 0.15), "wood_dark", Vector3.ZERO, false)
	box(g, Vector3(0, 3.0, 0.1), Vector3(4.4, 0.08, 3.4), cloth, Vector3(-12, 0, 0), false)
	box(g, Vector3(0, 2.62, 1.82), Vector3(4.4, 0.5, 0.05), cloth, Vector3.ZERO, false)
	for i in goods.size():
		var gx := -1.4 + i * (2.8 / maxf(1.0, goods.size() - 1.0))
		var gk: String = goods[i]
		if i % 2 == 0:
			box(g, Vector3(gx, 1.18, 0.9), Vector3(0.5, 0.36, 0.4), gk, Vector3(0, 15.0 * i, 0), false)
		else:
			sphere(g, Vector3(gx, 1.22, 0.9), 0.22, gk)
	for i in 3:
		box(g, Vector3(-1.2 + i * 1.2, 1.6, -0.85), Vector3(0.6, 0.5, 0.3), goods[(i + 1) % goods.size()], Vector3.ZERO, false)
	crate(g, Vector3(2.4, 0, -0.6), 0.8, 20)
	label(g, Vector3(0, 4.0, 0.6), title, 48)
	return g
