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
	"crag": {"rock_tile": 3.4, "normal_strength": 1.35, "cap_amount": 0.75, "damp_height": -1.0, "own_color": Color(0.425, 0.405, 0.375)},
	"boulder": {"rock_tile": 1.9, "normal_strength": 1.5, "cap_amount": 0.5, "damp_height": -1.0, "own_color": Color(0.435, 0.415, 0.38)},
	"wood": {"rock_tile": 2.2, "normal_strength": 1.5, "cap_amount": 0.9, "damp_height": 0.25, "own_color": Color(0.39, 0.375, 0.35)},
	"stream": {"rock_tile": 1.3, "normal_strength": 1.1, "cap_amount": 0.0, "damp_height": -1.0, "own_color": Color(0.35, 0.325, 0.28)},
}
static var _looks := {}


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
