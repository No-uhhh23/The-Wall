extends Node3D
## The Cinder Horn's crater: lava, its light, its smoke.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const LAVA := Vector2(3250.0, 230.0)

## Where the melt breaks out of the flanks.
const SPRINGS := [Vector2(3085, 470), Vector2(3300, 520), Vector2(3480, 330), Vector2(3420, 40), Vector2(3180, -110), Vector2(2985, 120), Vector2(2960, 330)]

var land: BeyondRimLand
var gen: BeyondWorldGen
var rim: BeyondRim
var _burning := PackedVector3Array()     # x, reach, z: where a stream lies open


func setup(on: BeyondRimLand) -> void:
	land = on
	gen = on.gen
	rim = on.rim
	_make_lava()
	await Pace.rest("rim: lava")
	await _make_shore()
	await _make_streams()


func _make_lava() -> void:
	var y := gen.height_at(LAVA.x, LAVA.y)
	var low := y
	for k in 16:
		var p := LAVA + Vector2.from_angle(TAU * k / 16.0) * 62.0
		y = maxf(y, gen.height_at(p.x, p.y))
	y = minf(y, low + 11.0)
	var pool := MeshInstance3D.new()
	pool.name = "Lava"
	var disc := PlaneMesh.new()
	disc.size = Vector2(230, 230)
	pool.mesh = disc
	pool.position = Vector3(LAVA.x, y, LAVA.y)
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/lava_lake.gdshader")
	m.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	pool.material_override = m
	add_child(pool)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.42, 0.12)
	light.light_energy = 260.0
	light.omni_range = 330.0
	light.omni_attenuation = 0.9
	light.position = pool.position + Vector3.UP * 26.0
	light.distance_fade_enabled = true
	light.distance_fade_begin = 1800.0
	light.distance_fade_length = 400.0
	add_child(light)
	# Smoke that is seen from half the world away.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 5:
		var size := Vector2(170.0 + k * 45.0, 420.0 + k * 90.0)
		var foot := Vector3(cos(k * 2.4) * 26.0, 0, sin(k * 2.4) * 26.0)
		var corner: Array[Vector2] = [Vector2(-0.5, 0), Vector2(0.5, 0), Vector2(-0.5, 1), Vector2(0.5, 1)]
		for c: Vector2 in corner:
			st.set_uv(c)
			st.set_uv2(size)
			st.add_vertex(foot + Vector3(c.x * size.x, c.y * size.y, 0))
		for q: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(k * 4 + q)
	var smoke := MeshInstance3D.new()
	smoke.name = "Smoke"
	smoke.mesh = st.commit()
	smoke.position = pool.position
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sm := ShaderMaterial.new()
	sm.shader = load("res://art/shaders/vent_smoke.gdshader")
	sm.set_shader_parameter("fade", Vector2(4200.0, 5400.0))
	sm.set_shader_parameter("wind", Vector2(150.0, 60.0))
	sm.set_shader_parameter("full", 0.2)
	sm.set_shader_parameter("color", Color(0.36, 0.33, 0.33))
	smoke.material_override = sm
	add_child(smoke)


## Slabs of crust that have broken and piled up along the shore.
func _make_shore() -> void:
	var pool := get_node("Lava") as Node3D
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var stones: Array = []
	for k in 230:
		var way := Vector2.from_angle(TAU * k / 230.0 + rng.randf_range(-0.01, 0.01))
		for step in 60:            # outwards to where the ground comes up through the melt
			var p := LAVA + way * (24.0 + step * 2.0)
			if gen.height_at(p.x, p.y) > pool.position.y - 0.4:
				var size := rng.randf_range(0.8, 2.2) * (2.0 if rng.randf() < 0.16 else 1.0)
				p += way * rng.randf_range(-3.0, 3.5)
				var y := maxf(gen.height_at(p.x, p.y), pool.position.y - 0.3)
				var tilt := Basis(Vector3(way.y, 0, -way.x), rng.randf_range(-0.5, 0.35)) * Basis(Vector3.UP, rng.randf() * TAU)
				stones.append(Transform3D(tilt.scaled(Vector3(1.5, 0.75, 1.1) * size), Vector3(p.x, y, p.y)))
				break
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/region_rock.gdshader")
	for v: Array in [["rock_layer", 13], ["rock_tile", 4.0], ["pale", Color(0.30, 0.24, 0.23)], ["deep", Color(0.09, 0.075, 0.08)], ["photo", 0.15], ["bands", 0.0], ["top_layer", 5],
			["top_tint", Color(0.4, 0.36, 0.36)], ["top_amount", 0.35], ["foot", 0.5], ["vein", Color(1.0, 0.26, 0.03)], ["vein_power", 3.0], ["vein_top", 7.0],
			["land_height", rim.height_map], ["land_from", rim.origin], ["land_size", Vector2(rim.width, rim.rows) * BeyondRim.SPACING]]:
		m.set_shader_parameter(v[0], v[1])
	BeyondTerrainTex.apply_to(m)
	for kind in 3:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = BeyondRocks.boulder(900 + kind, BeyondRocks.Cut.SLAB if kind else BeyondRocks.Cut.SPLIT, m)
		var mine := stones.filter(func(x: Transform3D) -> bool: return int(absf(x.origin.x) * 7.0) % 3 == kind)
		mm.instance_count = mine.size()
		for k in mine.size():
			mm.set_instance_transform(k, mine[k])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Crust_%d" % kind
		mi.multimesh = mm
		mi.visibility_range_end = 900.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		await Pace.rest("rim: crust")


## Streams of melt that have broken out of the flanks. Each finds its own way down. Every hundred
## metres or so the crust has closed over it: there it is dark, and safe to cross.
func _make_streams() -> void:
	var made: Array = []
	await Pace.on_worker(func() -> void:
		for from: Vector2 in SPRINGS:
			made.append(_stream(_way_down(from))), "rim: streams")
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/lava_stream.gdshader")
	BeyondTerrainTex.apply_to(m)
	for arr: Array in made:
		if not is_inside_tree():
			return
		var mi := MeshInstance3D.new()
		mi.name = "Stream_%d" % get_child_count()
		mi.mesh = BeyondTerrain._mesh(arr)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		await Pace.rest("rim: stream")


func _way_down(from: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array([from])
	var p := from
	var way := (from - LAVA).normalized()
	for k in 95:
		var slope := Vector2.ZERO
		for q in 12:
			var d := Vector2.from_angle(TAU * q / 12.0)
			slope -= d * (gen.height_at(p.x + d.x * 20.0, p.y + d.y * 20.0) + gen.height_at(p.x + d.x * 9.0, p.y + d.y * 9.0))
		way = (way * 1.4 + slope * 0.03 + Vector2(sin(k * 0.55 + from.x), cos(k * 0.41 + from.y)) * 0.16).normalized()
		var next := p + way * 7.0
		if gen.height_at(next.x, next.y) > gen.height_at(p.x, p.y) + 1.6 or gen.height_at(next.x, next.y) < 1.5 or gen.biome_at(next.x, next.y) != BeyondWorldGen.Biome.ASHEN:
			break
		p = next
		out.append(p)
	return out


## 1 where the melt lies open, 0 where crust has closed over it.
static func _open(metres: float, start: float) -> float:
	return smoothstep(-0.62, -0.30, sin(metres / 17.0 + start) + 0.25 * sin(metres / 5.3))


func _stream(line: PackedVector2Array) -> Array:
	const ACROSS := [-1.0, -0.78, -0.55, -0.42, 0.0, 0.42, 0.55, 0.78, 1.0]
	const RISE := [-1.6, 0.9, 1.2, 0.35, 0.5, 0.35, 1.2, 0.9, -1.6]
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var n := line.size()
	for k in n:
		var way := (line[mini(k + 1, n - 1)] - line[maxi(k - 1, 0)]).normalized()
		var side := Vector2(-way.y, way.x)
		var t := float(k) / n
		var wide := (6.0 + 5.5 * t + 1.6 * sin(k * 0.7)) * smoothstep(-0.02, 0.05, t) * (1.0 - 0.75 * smoothstep(0.93, 1.0, t)) + 0.5
		var hot := _open(k * 7.0, line[0].x) * (1.0 - 0.65 * smoothstep(0.55, 1.0, t))
		for j in ACROSS.size():
			var p := line[k] + side * float(ACROSS[j]) * wide
			var y := gen.height_at(p.x, p.y)
			if absf(ACROSS[j]) < 0.5:       # the melt itself lies level from bank to bank
				y = clampf(gen.height_at(line[k].x, line[k].y), y - 0.3, y + 1.1)
			verts.append(Vector3(p.x, y + float(RISE[j]) * (0.7 + 0.5 * absf(sin(k * 1.9 + j))) + (1.0 - _open(k * 7.0, line[0].x)) * (0.7 if absf(ACROSS[j]) < 0.5 else 0.0), p.y))
			uvs.append(Vector2(float(ACROSS[j]) * wide, k * 7.0))
			cols.append(Color(hot * smoothstep(0.62, 0.40, absf(ACROSS[j])), t, absf(ACROSS[j])))
		if hot > 0.45:
			_burning.append(Vector3(line[k].x, wide * 0.36, line[k].y))
	var w := ACROSS.size()
	for k in n - 1:
		for j in w - 1:
			var a := k * w + j
			idx.append_array([a, a + w, a + 1, a + 1, a + w, a + w + 1])
	var norms := PackedVector3Array()
	norms.resize(verts.size())
	for q in idx.size() / 3:
		var f := (verts[idx[q * 3 + 2]] - verts[idx[q * 3]]).cross(verts[idx[q * 3 + 1]] - verts[idx[q * 3]])
		if f.y < 0.0:          # always seen from above
			var swap := idx[q * 3 + 1]
			idx[q * 3 + 1] = idx[q * 3 + 2]
			idx[q * 3 + 2] = swap
			f = -f
		for c in 3:
			norms[idx[q * 3 + c]] += f
	for q in norms.size():
		norms[q] = norms[q].normalized()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	out[Mesh.ARRAY_COLOR] = cols
	out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_INDEX] = idx
	return out


## Somebody who steps into the crater or an open stream burns; asked by Beyond once a frame.
func burns(p: Vector3) -> bool:
	if Vector2(p.x, p.z).distance_squared_to(LAVA) > 900.0 * 900.0:
		return false
	var pool := get_node_or_null("Lava") as Node3D
	if pool != null and p.y < pool.position.y + 0.4 and Vector2(p.x, p.z).distance_to(LAVA) < 112.0:
		return true
	for b in _burning:
		if absf(p.x - b.x) < 5.0 and absf(p.z - b.z) < 5.0 and Vector2(p.x - b.x, p.z - b.z).length() < maxf(b.y, 3.6) and p.y < gen.height_at(p.x, p.z) + 0.9:
			return true
	return false
