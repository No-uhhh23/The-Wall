class_name BeyondArch
extends Node3D
## The way back: where each shaft comes out in the land beyond.
##
## The twin of the gate you went into in the cave, with the same carving, name
## and keepers, only grander (models/gates, tools/cave/far_gates.py), hewn into a
## crag of the land's own rock. ShaftGate lays its forecourt. The crag is built here: a cluster of noise-shaped rock masses with
## ledges, shoulders that curve forward around the forecourt like arms, a
## brow over the gate, spires behind it and boulders spilling out into the
## grass. The tunnel and the gate's front are carved out of it.
##
## The crag is drawn with the terrain's own material and vertex colours taken
## from the ground it stands on (rock on steep faces, grass, sand or snow on
## top), so it reads as part of the land, and picks up whatever the terrain
## shader does.
##
## Local frame (same as ShaftGate): +z out of the gate toward the land, the
## tunnel runs to -z. Beyond._make_way_back turns it to face the spawn.

## How much bigger than the gates in the Wall.
const FarLater := preload("res://scripts/beyond/far_later.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const GATE_SCALE := 1.25
const MOUTH_WIDTH := 8.0
const MOUTH_HEIGHT := 12.0
const TUNNEL_DEPTH := 18.0
const ARCH_FROM := 7.95      # where the mouth's round head begins

## The trigger inside the mouth (walk in to go home).
var area: Area3D
var gate: ShaftGate

var _rng := RandomNumberGenerator.new()
var _noise := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _block := FastNoiseLite.new()      # the blocks the rock is split into
var _crack := FastNoiseLite.new()      # and the clefts between them
var _ground := Color(0.45, 0.62, 0.27)
var _rock := Color(0.53, 0.5, 0.45)
# Keep-out sizes in this node's frame (metres).
var _hw := 0.0     # half mouth width
var _h := 0.0      # mouth height
var _d := 0.0      # tunnel depth
var _fw := 0.0     # facade half width
var _top := 0.0    # top of the facade
var _verts := PackedVector3Array()
var _cols := PackedColorArray()
var _idx := PackedInt32Array()
var _faces := PackedVector3Array()
var _forward := 17.0      # how far a mass may come forward round the gate
var _terrain_mat: Material
# The land round the crag in this frame, every LAND_STEP metres (empty: flat).
var _land := PackedFloat32Array()
var _land_x := 0.0     # half its width; it runs from -_land_x to _land_x
const LAND_STEP := 3.0
const LAND_BACK := 57.0
const LAND_AHEAD := 33.0


## spawn: BeyondTravel.SPAWNS key. gen: the world (ground colours).
## terrain_mat: the terrain's material (the crag is drawn with it).
func build(spawn: StringName, gen: BeyondWorldGen, terrain_mat: Material) -> void:
	await build_crag(spawn, gen, terrain_mat)
	await build_gate(spawn)


## The rock alone, which is all there is to see of it from kilometres off.
func build_crag(spawn: StringName, gen: BeyondWorldGen, terrain_mat: Material) -> void:
	_terrain_mat = terrain_mat
	var seed_v := _seed_of(spawn)
	_rng.seed = seed_v
	_noise.seed = seed_v
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	_noise.fractal_octaves = 4
	_noise.frequency = 0.045
	_ridge.seed = seed_v + 11
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 3
	_ridge.frequency = 0.03
	for n: FastNoiseLite in [_block, _crack]:
		n.seed = seed_v + 23
		n.noise_type = FastNoiseLite.TYPE_CELLULAR
		n.frequency = 0.16
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.domain_warp_enabled = false
	_block.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	_crack.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	if gen != null and is_inside_tree():
		var p := global_position
		var s: Array = gen.sample(p.x, p.z)
		_ground = s[2]
		_rock = s[3]

	gate = ShaftGate.new()
	gate.name = "Gate"
	gate.mouth_width = MOUTH_WIDTH
	gate.mouth_height = MOUTH_HEIGHT
	gate.tunnel_depth = TUNNEL_DEPTH
	gate.scale = Vector3.ONE * GATE_SCALE
	gate.position.y = -0.12   # flagstones sit in the ground, not on it
	gate.hewn = spawn
	gate.own_stone = _rock
	gate.own_cover = (ShaftGate.STYLES[ShaftGate.region_for_spawn(spawn)].cover_color as Color).lerp(_ground, 0.8).darkened(0.3 if _ground.get_luminance() < 0.55 else 0.0)
	add_child(gate)
	_hw = MOUTH_WIDTH * 0.5 * GATE_SCALE
	_h = MOUTH_HEIGHT * GATE_SCALE
	_d = TUNNEL_DEPTH * GATE_SCALE
	_fw = (MOUTH_WIDTH * 0.5 + 4.4) * GATE_SCALE
	_top = gate.top_of(ShaftGate.region_for_spawn(spawn)) * GATE_SCALE
	if gen != null and is_inside_tree():
		_read_land(gen)
	await Pace.on_worker(_build_crag, "way back: crag")   # numbers only, half a second on slow machines
	await _commit_crag(terrain_mat)


static func _seed_of(spawn: StringName) -> int:
	return absi(hash(String(spawn))) % 100000


## The gate in it, the rock's collision and the way home.
func build_gate(spawn: StringName) -> void:
	_stone = _stone_of(spawn)
	var bare := _stone.duplicate() as ShaderMaterial
	bare.set_shader_parameter("uncut", 1.0)
	gate.own_rock = bare
	_about = (JSON.parse_string(FileAccess.get_file_as_string("res://models/gates/gates.json")) as Dictionary)[String(spawn)]
	gate.front = PackedFloat32Array(_about.front)
	for k: Dictionary in _about.keepers:
		var g := float(k.get("great", 1.0)) * 2.15      # (far_gates.SIZE)
		gate.great.append(Vector3(k.at[0], g * 0.80, g * 3.6) / GATE_SCALE)
	await gate.build(ShaftGate.region_for_spawn(spawn), _seed_of(spawn))
	if not is_inside_tree():
		return
	await _hew(spawn)
	if not is_inside_tree():
		return
	for l in gate.find_children("*", "OmniLight3D", true, false):
		var ol := l as OmniLight3D
		ol.distance_fade_enabled = true
		ol.distance_fade_begin = 140.0
		ol.distance_fade_length = 40.0

	await Pace.rest("way back: gate")
	await _make_solid()
	if not is_inside_tree():
		return

	# Trigger a few metres into the tunnel.
	area = Area3D.new()
	area.name = "Trigger"
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(_hw * 2.0 - 0.6, _h * 0.6, 4.0)
	cs.shape = shape
	cs.position = Vector3(0, _h * 0.3, -4.5)
	area.add_child(cs)
	Adventurer.watch_for_people(area)
	add_child(area)


## The gate itself: its face, its way in and its keepers, all of the land's own rock.
func _hew(spawn: StringName) -> void:
	var want := ["res://models/gates/%s.res" % spawn, "res://models/gates/%s_solid.res" % spawn, "res://art/beyond/gates/%s.webp" % spawn, "res://art/beyond/gates/way.webp", "res://art/cave/keepers.webp", "res://models/gates/%s_way.res" % spawn]
	var who: Array = _about.keepers
	for k: Dictionary in who:
		want.append("res://models/gates/keeper_%d.res" % int(k.kind))
	var got := []
	await Pace.on_worker(func() -> void:
		for path: String in want:
			got.append(load(path)), "way back: hewn gate")
	if not is_inside_tree():
		return
	var m := _stone
	m.set_shader_parameter("carving", got[2])
	m.set_shader_parameter("way_carving", got[3])
	m.set_shader_parameter("keepers", got[4])
	var face := MeshInstance3D.new()
	face.name = "Hewn"
	face.mesh = got[0]
	face.material_override = m
	add_child(face)
	# Close to it no haze lies in the way in, or its dark would look like a wall; from afar it has the haze of the rock round it.
	var clear := m.duplicate() as ShaderMaterial
	clear.shader = hewn_shader(m.shader, true)
	for near: bool in [true, false]:
		var way := MeshInstance3D.new()
		way.name = "Way" if near else "WayFar"
		way.mesh = got[5]
		way.material_override = clear if near else m
		if near:
			way.visibility_range_end = HAZE_FROM
		else:
			way.visibility_range_begin = HAZE_FROM
		add_child(way)
	await Pace.rest("way back: hewn gate")
	var body := StaticBody3D.new()
	body.name = "HewnBody"
	for i in who.size():
		var at := Vector3(who[i].at[0], who[i].at[1], who[i].at[2])
		var mi := MeshInstance3D.new()
		mi.name = "Keeper%d" % i
		mi.mesh = got[6 + i]
		mi.material_override = m
		mi.position = at
		var great := float(who[i].get("great", 1.0))      # (how much larger than in the cave)
		mi.scale = Vector3(-great if who[i].turned else great, great, great)
		mi.visibility_range_end = 420.0
		add_child(mi)
		var round_ := CollisionShape3D.new()
		var post := CylinderShape3D.new()
		post.radius = 1.0 * great
		post.height = 6.0 * great
		round_.shape = post
		round_.position = at + Vector3(0, 2.6, 0.3) * great
		body.add_child(round_)
	add_child(body)
	var faces := (got[1] as ConcavePolygonShape3D).get_faces()
	for from in range(0, faces.size(), 1200 * 3):      # (in parts, as in _make_solid)
		await Pace.rest("way back: hewn shape")
		if not is_inside_tree():
			return
		var cs := CollisionShape3D.new()
		var part := ConcavePolygonShape3D.new()
		part.backface_collision = true
		part.set_faces(faces.slice(from, from + 1200 * 3))
		cs.shape = part
		body.add_child(cs)


var _stone: ShaderMaterial
var _about := {}      # models/gates/gates.json

## The land's rock with what lies and grows on it there.
func _stone_of(spawn: StringName) -> ShaderMaterial:
	var st: Dictionary = ShaftGate.STYLES[ShaftGate.region_for_spawn(spawn)]
	var m := _terrain_mat.duplicate() as ShaderMaterial
	m.shader = hewn_shader(m.shader)
	m.set_shader_parameter("stone_color", _rock)
	m.set_shader_parameter("soil_color", _ground)
	m.set_shader_parameter("moss_color", st.get("moss_color", Color(0.33, 0.44, 0.2)))
	m.set_shader_parameter("moss_much", st.moss)
	m.set_shader_parameter("cover_color", gate.own_cover)      # (what blows about there is what lies on the ground there)
	m.set_shader_parameter("cover_much", st.cover if st.cover > 0.25 else 0.0)      # (a mere dusting read as painted on)
	return m


const HAZE_FROM := 110.0
static var _hewn: Shader
static var _clear: Shader

## The land's own shader, with the carving in it. clear: without haze.
static func hewn_shader(land: Shader, clear := false) -> Shader:
	if clear:
		if _clear == null:
			_clear = Shader.new()
			_clear.code = hewn_shader(land).code.replace("render_mode cull_back,", "render_mode fog_disabled, cull_back,")
		return _clear
	if _hewn == null:
		_hewn = Shader.new()
		_hewn.code = land.code.replace("shader_type spatial;", "shader_type spatial;\n#define GATE")
	return _hewn


# ------------------------------------------------------------------ the crag

func _read_land(gen: BeyondWorldGen) -> void:
	_land_x = ceilf((_fw + 33.0) / LAND_STEP) * LAND_STEP
	var at := global_transform
	for z in range(int((LAND_BACK + LAND_AHEAD) / LAND_STEP) + 1):
		for x in range(int(_land_x * 2.0 / LAND_STEP) + 1):
			var w := at * Vector3(x * LAND_STEP - _land_x, 0.0, z * LAND_STEP - LAND_BACK)
			_land.append(gen.drawn_height_at(w.x, w.z) - w.y)


## Height of the land at a place in this frame.
func land(x: float, z: float) -> float:
	if _land.is_empty():
		return 0.0
	var wide := int(_land_x * 2.0 / LAND_STEP) + 1
	var fx := clampf((x + _land_x) / LAND_STEP, 0.0, wide - 1.001)
	var fz := clampf((z + LAND_BACK) / LAND_STEP, 0.0, float(_land.size() / wide) - 1.001)
	var i := int(fz) * wide + int(fx)
	return lerpf(lerpf(_land[i], _land[i + 1], fx - int(fx)), lerpf(_land[i + wide], _land[i + wide + 1], fx - int(fx)), fz - int(fz))


## A rock that stands by itself: `c.y` counted from the lowest land under it, not from the gate.
func _laid(c: Vector3, radii: Vector3) -> Vector3:
	var low := land(c.x, c.z)
	for k in 4:
		var d := Vector2.from_angle(k * PI * 0.5) * 0.7
		low = minf(low, land(c.x + d.x * radii.x, c.z + d.y * radii.z))
	return c + Vector3(0, low, 0)

func _build_crag() -> void:
	var fw := _fw
	var top := _top
	var d := _d
	# The mass the gate is cut into: rises behind and above the facade.
	_forward = 4.0
	_mass(Vector3(0, top * 0.42, -d * 0.55), Vector3(fw + 9.0, top * 0.95, d * 0.75 + 6.0), 5, 1.0)
	_forward = 17.0
	# Shoulders: curve forward on both sides of the forecourt, like arms.
	for sx: float in [-1.0, 1.0]:
		var lean := _rng.randf_range(0.85, 1.15)
		_mass(Vector3(sx * (fw + 13.0), top * 0.28 * lean, -4.0), Vector3(10.0, top * 0.62 * lean, 13.0), 5, 1.0)
		_mass(Vector3(sx * (fw + 15.0), top * 0.12, 9.0), Vector3(7.0, top * 0.34 * lean, 8.0), 3, 0.9)
		# lower spur reaching furthest out, breaking into the grass
		var spur := Vector3(4.5, 4.5, 5.5)
		_mass(_laid(Vector3(sx * (fw + 13.0 + _rng.randf_range(-2, 2)), 0.5, 18.0), spur), spur, 3, 0.8)
	# Spires behind and above: the silhouette you see from far away.
	var n_spires := _rng.randi_range(2, 3)
	for k in n_spires:
		var x := lerpf(-fw - 4.0, fw + 4.0, (k + 0.5) / n_spires) + _rng.randf_range(-3, 3)
		var ht := top * _rng.randf_range(0.55, 0.85)
		_mass(Vector3(x, top * 0.95 + ht * 0.4, -d * 0.6 - _rng.randf_range(2, 9)), Vector3(_rng.randf_range(5, 7.5), ht, _rng.randf_range(5, 7.5)), 4, 1.1, false)
	# Boulders spilled around the outside of the forecourt.
	for k in _rng.randi_range(9, 13):
		var sx := -1.0 if k % 2 == 0 else 1.0
		var x := sx * _rng.randf_range(fw + 3.0, fw + 24.0)
		var z := _rng.randf_range(-2.0, 22.0)
		if absf(x) < fw + 8.0 and z > -1.0:
			x = sx * (fw + 8.0 + _rng.randf_range(0, 6))
		var r := _rng.randf_range(0.8, 2.6)
		var size := Vector3(r * 1.2, r * 0.8, r)
		_mass(_laid(Vector3(x, r * 0.25, z), size), size, 2, 0.6)


## One rock mass: a subdivided icosahedron pushed about by noise, cut into
## ledges, then carved clear of the gate.
## `rooted`: where the land falls away under it, its foot goes down after it.
func _mass(c: Vector3, radii: Vector3, detail: int, rough: float, rooted := true) -> void:
	var ico := _icosphere(detail)
	var pts: PackedVector3Array = ico[0]
	var tris: PackedInt32Array = ico[1]
	var base := _verts.size()
	var off := Vector3(_rng.randf() * 100.0, _rng.randf() * 100.0, _rng.randf() * 100.0)
	var step := _rng.randf_range(2.2, 3.4)
	var avg_r := (radii.x + radii.y + radii.z) / 3.0
	for p in pts:
		var q := c + p * radii
		var w := q + off
		var n := _noise.get_noise_3dv(w)
		var rd := _ridge.get_noise_3dv(w * 1.6)
		var amp := clampf(avg_r * 0.22, 0.4, 5.0) * rough
		var disp := n * amp + rd * amp * 0.45
		if avg_r > 4.0:
			var lies := Vector3(w.x, w.y * 1.7, w.z)      # lying blocks, wider than high
			disp += _block.get_noise_3dv(lies) * 0.85 - smoothstep(-0.72, -1.0, _crack.get_noise_3dv(lies)) * 0.9
		var v := q + p * disp
		# Strata: flatten toward ledges every few metres (not on boulders).
		if avg_r > 4.0:
			var ty := roundf(v.y / step) * step
			v.y = lerpf(v.y, ty, 0.35)
			# and pull faces in a little between ledges so they overhang
			var frac := absf(v.y / step - roundf(v.y / step))
			v.x -= p.x * frac * 0.6
			v.z -= p.z * frac * 0.6
		var under := land(v.x, v.z)
		var deep := minf(under, 0.0) - 1.5
		if rooted and p.y < 0.0:
			v.y = minf(v.y, lerpf(v.y, deep, smoothstep(0.0, -0.6, p.y)))
		v = _carve(v)
		v.y = maxf(v.y, minf(-4.0, deep))
		_verts.append(v)
		_cols.append(Color(n * 0.5 + 0.5, rd * 0.5 + 0.5, v.y - under))   # stash for shading
	var kept := PackedInt32Array()
	var cut := false
	for t in range(0, tris.size(), 3):
		var ta := _verts[base + tris[t]]
		var tb := _verts[base + tris[t + 1]]
		var tc := _verts[base + tris[t + 2]]
		# Drop anything left across the passage (a face whose corners were
		# pushed to opposite walls); the tunnel lining hides the hole.
		if _in_passage((ta + tb + tc) / 3.0) or _in_passage((ta + tb) * 0.5) or _in_passage((tb + tc) * 0.5) or _in_passage((tc + ta) * 0.5):
			cut = true
			continue
		kept.append_array([tris[t], tris[t + 1], tris[t + 2]])
	if cut and detail > 2:
		kept = _without_crumbs(kept, pts.size())
	for i in kept:
		_idx.append(base + i)


## What the passage cut off from the rest of a mass would hang there by itself.
static func _without_crumbs(tris: PackedInt32Array, n: int) -> PackedInt32Array:
	var root := PackedInt32Array(range(n))
	var find := func(i: int) -> int:
		while root[i] != i:
			root[i] = root[root[i]]
			i = root[i]
		return i
	for t in range(0, tris.size(), 3):
		var a: int = find.call(tris[t])
		root[find.call(tris[t + 1])] = a
		root[find.call(tris[t + 2])] = a
	var size := {}
	for t in range(0, tris.size(), 3):
		var a: int = find.call(tris[t])
		size[a] = size.get(a, 0) + 1
	var out := PackedInt32Array()
	for t in range(0, tris.size(), 3):
		if size[find.call(tris[t])] > 200:
			out.append_array([tris[t], tris[t + 1], tris[t + 2]])
	return out


## The tunnel and the way up to it from the forecourt.
func _in_passage(p: Vector3) -> bool:
	var far := smoothstep(-6.0, -18.0, p.z)      # further in the way turns aside
	return absf(p.x) < _hw + 0.3 + 9.5 * far and p.y < _h + 0.3 + 2.5 * far and p.z > -_d - 4.0


## Keep the rock out of the tunnel, off the gate's face and away from the
## guardians and the forecourt.
func _carve(v: Vector3) -> Vector3:
	# Tunnel: push out through the nearest side (walls, roof, or the far end).
	var hw := _hw + 1.7
	var h := _h + 1.7
	if absf(v.x) < hw and v.y < h and v.z > -_d - 1.5:
		var dx := hw - absf(v.x)
		var dy := h - v.y
		var dz := v.z + _d + 1.5
		if dx <= dy and dx <= dz:
			v.x = signf(v.x if v.x != 0.0 else 1.0) * hw
		elif dy <= dz:
			v.y = h
		else:
			v.z = -_d - 1.5
	# Behind the gate's face it stays back; round it the face bends away into the rock (far_gates.py: its
	# rim lies 18 m out from the mouth), and there the crag closes over it, more at the sides than above.
	var out := (absf(v.x) if v.y < ARCH_FROM else Vector2(v.x, v.y - ARCH_FROM).length()) - _hw
	var high := clampf((v.y - ARCH_FROM) / maxf(out + _hw, 1.0), 0.0, 1.0)
	if _forward > 10.0 and v.z > -2.6 and v.y < ARCH_FROM + 6.0:      # the arms stand aside: pressed back flat they would lie in folds over the face
		var t := minf((v.z + 2.6) / _forward, 1.0)
		out = 9.5 + 8.0 * (0.5 - sin(asin(1.0 - 2.0 * t) / 3.0)) - out
		if out > 0.0:
			v.x += signf(v.x) * out
		return v
	v.z = minf(v.z, -2.6 + lerpf(_forward, minf(_forward, 6.0), high) * smoothstep(9.5, 17.5, out))
	return v


func _commit_crag(mat: Material) -> void:
	# Normals, colours and the collision faces are worked out on a worker: the
	# other fifteen gates go up while you play, and this was 40 ms in a frame.
	var tb := global_transform.basis if is_inside_tree() else basis
	var out: Array = []
	await Pace.on_worker(_crag_arrays.bind(_verts, _cols, _idx, tb, _rock, _ground, out), "way back: crag arrays")
	if out.is_empty():
		return
	var nrm: PackedVector3Array = out[0]
	var cols: PackedColorArray = out[1]
	_faces = out[2]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _verts
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = _idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = "Crag"
	mi.mesh = mesh
	if mat != null:
		mi.material_override = mat
	else:
		var sm := StandardMaterial3D.new()
		sm.vertex_color_use_as_albedo = true
		mi.material_override = sm
	add_child(mi)
	FarLater.add(mi, [arrays])
	await Pace.rest("way back: crag mesh")


func _make_solid() -> void:
	var faces := _faces
	var body := StaticBody3D.new()
	body.name = "CragBody"
	add_child(body)
	# Added whole, the engine builds all 27,000 triangles in one go (33 ms).
	var each := 1200 * 3
	for from in range(0, faces.size(), each):
		var cs := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(faces.slice(from, from + each))
		cs.shape = shape
		body.add_child(cs)
		await Pace.rest("way back: crag shape")
		if not is_inside_tree():
			return


## Smooth normals, colours and collision faces of the crag: [normals, colours, faces].
static func _crag_arrays(verts: PackedVector3Array, stash_cols: PackedColorArray, idx: PackedInt32Array,
		tb: Basis, rock: Color, ground: Color, out: Array) -> void:
	var nrm := PackedVector3Array()
	nrm.resize(verts.size())
	for t in range(0, idx.size(), 3):
		var a := verts[idx[t]]
		var b := verts[idx[t + 1]]
		var c := verts[idx[t + 2]]
		var fn := (c - a).cross(b - a)   # clockwise from outside (Godot front faces)
		for k in 3:
			nrm[idx[t + k]] += fn
	var cols := PackedColorArray()
	cols.resize(verts.size())
	for i in verts.size():
		var n := nrm[i].normalized() if nrm[i].length_squared() > 1e-10 else Vector3.UP
		nrm[i] = n
		var wn := (tb * n).normalized()
		var stash := stash_cols[i]
		# Rock on the faces, the land's own ground on anything flat enough
		# to hold soil; recesses darker, ridges and ledge lips lighter.
		var rk := rock * (0.78 + stash.r * 0.4)
		rk = rk.lerp(rock.lightened(0.25), clampf(stash.g - 0.55, 0.0, 1.0) * 0.8)
		var cover := smoothstep(0.62, 0.8, wn.y + (stash.r - 0.5) * 0.25)
		# the foot of the rock fades into the ground it stands in
		cover = maxf(cover, smoothstep(1.2, -0.6, stash.b) * 0.85)
		var col := rk.lerp(ground, cover)
		cols[i] = Color(col.r, col.g, col.b).srgb_to_linear()
	var faces := PackedVector3Array()
	faces.resize(idx.size())
	for i in idx.size():
		faces[i] = verts[idx[i]]
	out.append_array([nrm, cols, faces])


static var _ico_cache := {}

## Unit icosphere subdivided `level` times: [verts, indices] (outward winding
## for Godot: clockwise seen from outside).
static func _icosphere(level: int) -> Array:
	if _ico_cache.has(level):
		return _ico_cache[level]
	var t := (1.0 + sqrt(5.0)) / 2.0
	var v: Array[Vector3] = [
		Vector3(-1, t, 0), Vector3(1, t, 0), Vector3(-1, -t, 0), Vector3(1, -t, 0),
		Vector3(0, -1, t), Vector3(0, 1, t), Vector3(0, -1, -t), Vector3(0, 1, -t),
		Vector3(t, 0, -1), Vector3(t, 0, 1), Vector3(-t, 0, -1), Vector3(-t, 0, 1),
	]
	for i in v.size():
		v[i] = v[i].normalized()
	var f: Array = [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]
	for l in level:
		var mids := {}
		var nf: Array = []
		for tri in f:
			var m: Array[int] = []
			for e in 3:
				var a: int = tri[e]
				var b: int = tri[(e + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not mids.has(key):
					mids[key] = v.size()
					v.append(((v[a] + v[b]) * 0.5).normalized())
				m.append(mids[key])
			nf.append([tri[0], m[0], m[2]])
			nf.append([tri[1], m[1], m[0]])
			nf.append([tri[2], m[2], m[1]])
			nf.append([m[0], m[1], m[2]])
		f = nf
	var pv := PackedVector3Array(v)
	var pi := PackedInt32Array()
	for tri in f:
		# the list above winds counter-clockwise from outside; Godot culls those
		pi.append_array([tri[0], tri[2], tri[1]])
	var res := [pv, pi]
	_ico_cache[level] = res
	return res


## Which way the spawn at `pos` should face so that its arch (7 m behind it)
## has its tunnel clear of rising ground and its forecourt on the ground.
## Tries turns either side of `yaw`, preferring the smallest.
static func best_yaw(gen: BeyondWorldGen, pos: Vector3, yaw: float) -> float:
	var best := yaw
	var best_score := INF
	for k in 24:
		var turn := (k + 1) / 2 * (1 if k % 2 == 1 else -1) * deg_to_rad(15.0)
		var b := Basis(Vector3.UP, yaw + turn)
		var score := absf(turn) * 0.4
		for lx: float in [-6.0, 0.0, 6.0]:
			for lz: float in [1.0, -3.0, -8.0, -14.0, -22.0]:
				var w := pos + b * Vector3(-lx, 0, 7.0 - lz)
				score += maxf(gen.height_at(w.x, w.z) - pos.y - 0.15, 0.0) * 4.0
			for lz: float in [3.0, 7.0, 11.0]:
				var w := pos + b * Vector3(-lx * 2.0, 0, 7.0 - lz)
				var h := gen.height_at(w.x, w.z) - pos.y
				score += maxf(h - 0.2, 0.0) + maxf(-h - 0.5, 0.0) * 0.6
		if score < best_score - 0.01:
			best_score = score
			best = yaw + turn
	return best
