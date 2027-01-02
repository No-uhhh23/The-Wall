extends RefCounted
## No class_name on purpose: preload it.
## The photographed stone every natural rock in the outpost wears (rock_prop_pbr, as the land beyond and the climb do),
## with the outpost's own turf and moss on top. The photographs are in memory anyway: the view off the cliff uses them.
##   OutpostRock.look("boulder")     "crag" lies out on the open land and is as big as a cart or a house; "boulder" is
##                                   up to a man's height; "wood" lies under the trees;
##                                   "stream" is washed clean
## Not BeyondTerrainTex.apply_to: with the map of the lands beyond laid on it, a stone in the town would take the
## rock and the ground of whatever region has the same numbers.

const LOOKS := {
	"crag": {"rock_tile": 3.4, "normal_strength": 1.6, "cap_amount": 0.45, "damp_height": -1.0, "own_color": Color(0.425, 0.405, 0.375)},
	"boulder": {"rock_tile": 1.9, "normal_strength": 1.5, "cap_amount": 0.5, "damp_height": -1.0, "own_color": Color(0.435, 0.415, 0.38)},
	"wood": {"rock_tile": 2.2, "normal_strength": 1.5, "cap_amount": 0.9, "damp_height": 0.25, "own_color": Color(0.39, 0.375, 0.35)},
	"stream": {"rock_tile": 1.3, "normal_strength": 1.1, "cap_amount": 0.0, "damp_height": -1.0, "own_color": Color(0.35, 0.325, 0.28)},
}
static var _looks := {}

## The carved rocks (tools/rocks) in the same stone: 0 to 7 about 1 from the middle outward, the even ones bedrock that
## has split where it stands, the odd ones single blocks; 8 to 12 small stones. Lay them in a MultiMesh with
## use_custom_data and seat(), and soil and moss climb their feet (loose_rock.gdshader).
const GREAT := 8
const SMALL := 5
static var _shapes := {}


static func great(k: int) -> ArrayMesh:
	return _shape(posmod(k, GREAT))


static func small(k: int) -> ArrayMesh:
	return _shape(GREAT + posmod(k, SMALL))


static func _shape(k: int) -> ArrayMesh:
	if not _shapes.has(k):
		var m: ArrayMesh = load("res://scripts/outpost/rocks/rock_%d.res" % k)
		m.surface_set_material(0, loose())
		_shapes[k] = m
	return _shapes[k]


## For MultiMesh custom data. over: how far the rock's origin is above the ground there; fall: metres the ground rises
## per metre toward +x and +z; size: metres from its middle to its side.
static func seat(over: float, fall: Vector2, size: float) -> Color:
	return Color(over, fall.x, fall.y, maxf(size, 0.01))


static func loose() -> ShaderMaterial:
	if not _looks.has("loose"):
		var m := ShaderMaterial.new()
		m.shader = preload("res://scenes/outpost/materials/loose_rock.gdshader")
		m.set_shader_parameter("albedo_height", load(NatureMats.TERRAIN_ALB))
		m.set_shader_parameter("normal_rough", load(NatureMats.TERRAIN_NRM))
		m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
		TheWall.light_like_rock(m)
		TheWall._follow_light(m)
		_looks["loose"] = m
	return _looks["loose"]


## The same for what broke off the Wall round the fissure: dark as the face it fell from, or it lay there like chalk.
static func fallen() -> ShaderMaterial:
	if not _looks.has("fallen"):
		var m: ShaderMaterial = loose().duplicate()
		m.set_shader_parameter("stone", Color(0.25, 0.258, 0.27))
		m.set_shader_parameter("own", 0.96)
		m.set_shader_parameter("moss", 0.62)
		TheWall._follow_light(m)
		_looks["fallen"] = m
	return _looks["fallen"]


## A rock or more of one shape as a MultiMeshInstance3D that knows its ground. seats: one seat() for each.
static func lay(mesh: Mesh, at: Array, seats: Array) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
		mm.set_instance_custom_data(i, seats[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi


## The solid of one of the great ones, turned and sized by b.
static func hull(m: Mesh, b: Basis) -> ConvexPolygonShape3D:
	var s := ConvexPolygonShape3D.new()
	s.points = Transform3D(b, Vector3.ZERO) * (m.get_meta(&"solid") as PackedVector3Array)
	return s


static func look(kind: String) -> ShaderMaterial:
	if not _looks.has(kind):
		var m := ShaderMaterial.new()
		m.shader = NatureMats.ROCK_SHADER
		m.set_shader_parameter("albedo_height", load(NatureMats.TERRAIN_ALB))
		m.set_shader_parameter("normal_rough", load(NatureMats.TERRAIN_NRM))
		m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
		m.set_shader_parameter("cap_force", 12)      # moss: near the brink the shader would lay beach sand
		m.set_shader_parameter("cap_tint", Color(0.95, 1.15, 0.62))
		m.set_shader_parameter("instance_tint", 0.0)
		m.set_shader_parameter("one_rock", true)
		m.set_shader_parameter("own_grey", 0.85)      # the photograph is of brown rock; the Wall's is grey
		for k: String in LOOKS[kind]:
			m.set_shader_parameter(k, LOOKS[kind][k])
		_looks[kind] = m
	return _looks[kind]
