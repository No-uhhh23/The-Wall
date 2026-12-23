class_name CarvedDoorway
extends Node3D
## A shaft's way in, cut into the cavern's rock (WallCavern): a plain round-
## headed opening in a broad carved surround flush with the rock, a band of
## the region's symbols (ShaftGate.STYLES, ancient_stone.gdshader) that glow
## faintly, the shaft's name cut in a stone above, and a passage running into
## the dark. No statues, braziers or crests: it reads as carved, not built.
##
## Local frame (same as ShaftGate, so GateSeal and ShaftEntrance fit): the
## opening is x in [-HW, HW], y in [0, height]; +z out into the cavern, the
## passage runs to -z.


const HW := 2.3          ## opening half width
const SPRING := 3.7      ## where the round head starts
const FRAME := 1.5       ## width of the carved surround
const DEPTH := 11.0      ## passage length
const BACK := 3.0        ## how far the surround sinks into the rock
const PALEST := 0.58     ## brightest stone in here (see _aged)

var region := "verdant"
var height := SPRING + HW


func build(p_region: String, p_seed: int, _title: String, _under: String) -> void:
	region = p_region
	var rng := RandomNumberGenerator.new()
	rng.seed = p_seed
	var carved := _aged(ShaftGate.region_material(region, "g_carved"))
	var ashlar := _aged(ShaftGate.region_material(region, "g_ashlar"))
	var frieze := _aged(ShaftGate.region_material(region, "g_frieze"))
	var inner := _outline(HW, SPRING, 40)
	var outer := _outline(HW + FRAME, SPRING, 40)
	var band_out := _outline(HW + FRAME + 0.55, SPRING, 40)
	# Surround: face, then its outer edge sinking back into the rock.
	var st := _begin()
	for i in inner.size() - 1:
		_quad(st, _v(inner[i], 0.0), _v(inner[i + 1], 0.0), _v(outer[i + 1], 0.0), _v(outer[i], 0.0), Vector3.BACK)
	_add(st, carved, "Surround")
	# Symbol band just outside it, set back a hand's width.
	st = _begin()
	for i in outer.size() - 1:
		_quad(st, _v(outer[i], -0.12), _v(outer[i + 1], -0.12), _v(band_out[i + 1], -0.12), _v(band_out[i], -0.12), Vector3.BACK)
		_quad(st, _v(outer[i], 0.0), _v(outer[i + 1], 0.0), _v(outer[i + 1], -0.12), _v(outer[i], -0.12), _side(outer, i))
		_quad(st, _v(band_out[i], -0.12), _v(band_out[i + 1], -0.12), _v(band_out[i + 1], -BACK), _v(band_out[i], -BACK), _side(band_out, i))
	_add(st, frieze, "Band")
	# Passage: walls and head lined with worn blocks, a floor, black at the end.
	st = _begin()
	for i in inner.size() - 1:
		var n := -_side(inner, i)
		_quad(st, _v(inner[i], 0.0), _v(inner[i + 1], 0.0), _v(inner[i + 1], -DEPTH), _v(inner[i], -DEPTH), n)
	_quad(st, Vector3(-HW, 0.02, -0.4), Vector3(HW, 0.02, -0.4), Vector3(HW, 0.02, -DEPTH), Vector3(-HW, 0.02, -DEPTH), Vector3.UP)
	_add(st, ashlar, "Passage")
	var dark := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(HW * 2.0 + 0.2, height + 0.2)
	dark.mesh = q
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color(0.01, 0.01, 0.012)
	dark.material_override = black
	dark.position = Vector3(0, height * 0.5, -DEPTH + 0.05)
	add_child(dark)
	# No name stone: only the symbols round the edge say what this is (Noah).
	# A faint light from the symbols, so the door can be found in the gloom.
	var l := OmniLight3D.new()
	l.light_color = ShaftGate.STYLES[region].glow
	# From inside the passage: the glow spills out of the opening and grazes
	# the carving's edges instead of lighting the face flat.
	l.light_energy = 1.6 + rng.randf() * 0.3
	l.omni_range = 8.0
	l.omni_attenuation = 1.8
	l.position = Vector3(0, height * 0.45, -2.2)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 70.0
	l.distance_fade_length = 20.0
	add_child(l)
	# Solid surround: two jambs and the head, so nobody walks through stone.
	var body := StaticBody3D.new()
	for b: Array in [[Vector3(-HW - FRAME, 0, 0), Vector3(-HW, height + FRAME, 0)],
			[Vector3(HW, 0, 0), Vector3(HW + FRAME, height + FRAME, 0)],
			[Vector3(-HW, height, 0), Vector3(HW, height + FRAME, 0)]]:
		var lo: Vector3 = b[0]
		var hi: Vector3 = b[1]
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(hi.x - lo.x, hi.y - lo.y, DEPTH)
		cs.shape = box
		cs.position = Vector3((lo.x + hi.x) * 0.5, (lo.y + hi.y) * 0.5, -DEPTH * 0.5)
		body.add_child(cs)
	add_child(body)


## The region's stone, dulled by ages underground. The gates out in the sun use
## the same stone, but the pale kinds (shimmer, frost) shone like lamps between
## the cave's dark rock, which takes only baked light.
func _aged(of: Material) -> Material:
	var m := of.duplicate() as ShaderMaterial
	for key: String in ["base_color", "cover_color"]:
		var c: Color = m.get_shader_parameter(key)
		var bright := c.get_luminance()
		if bright > PALEST:
			c *= PALEST / bright
			c.a = 1.0
			m.set_shader_parameter(key, c)
	return m


## Round-headed outline from the left foot, over the head, to the right foot.
func _outline(hw: float, spring: float, n: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var legs := 8
	for i in legs:
		pts.append(Vector2(-hw, spring * i / legs))
	for i in n + 1:
		var a := PI - PI * i / n
		pts.append(Vector2(cos(a) * hw, spring + sin(a) * hw))
	for i in range(legs - 1, -1, -1):
		pts.append(Vector2(hw, spring * i / legs))
	return pts


func _v(p: Vector2, z: float) -> Vector3:
	return Vector3(p.x, p.y, z)


## Outward normal of an outline segment (away from the opening).
func _side(o: PackedVector2Array, i: int) -> Vector3:
	var d := o[i + 1] - o[i]
	var n := Vector2(-d.y, d.x).normalized()
	var mid := (o[i] + o[i + 1]) * 0.5
	if n.dot(mid - Vector2(0, SPRING)) < 0.0:
		n = -n
	return Vector3(n.x, n.y, 0.0)


func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


## Quad a-b-c-d facing `n`; UVs in metres across its face.
func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	for t: Array in [[a, b, c], [a, c, d]]:
		var p0: Vector3 = t[0]
		var p1: Vector3 = t[1]
		var p2: Vector3 = t[2]
		if (p2 - p0).cross(p1 - p0).dot(n) < 0.0:   # Godot's front face
			var tmp := p1
			p1 = p2
			p2 = tmp
		for p: Vector3 in [p0, p1, p2]:
			st.set_normal(n)
			var u := p.x if absf(n.x) < 0.7 else p.z
			var v := p.y if absf(n.y) < 0.7 else p.z
			st.set_uv(Vector2(u, -v))
			st.add_vertex(p)


func _add(st: SurfaceTool, mat: Material, nm: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
