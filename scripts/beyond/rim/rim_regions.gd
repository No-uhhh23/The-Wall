extends Node3D
## What makes the new regions outside the squares: tundra, black headlands, red desert, volcano slopes.
## Great forms of rock and ice (tools/sculpt/regions.py, in metres), set by hand so that each region
## has something to walk towards and open ground between. Each sinks to where the ground is lowest
## under it, and its shader heaps the ground round its foot by the real height of the land.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const FILES := "res://models/beyond/rim_%s.res"
const SH_ROCK := preload("res://art/shaders/region_rock.gdshader")
const SH_ICE := preload("res://art/shaders/region_ice.gdshader")

## Metres: how far the foot reaches east and north, and how deep the root goes.
const FOOT := {"butte0": Vector3(88, 72, 22), "butte1": Vector3(52, 48, 15), "butte2": Vector3(98, 66, 10), "sisters": Vector3(36, 24, 14), "fin": Vector3(60, 14, 12),
	"seracs": Vector3(22, 14, 8), "ice_wall": Vector3(56, 14, 10), "ice_arch": Vector3(28, 9, 9), "nunatak": Vector3(40, 28, 18), "colonnade": Vector3(35, 13, 8), "buttress": Vector3(30, 14, 0),
	"sea_gate": Vector3(28, 9, 8), "fang": Vector3(18, 13, 14), "dyke": Vector3(58, 11, 12), "glass": Vector3(14, 12, 7)}

## Region -> [form, x, z, turn in degrees, size].
const STANDS := {
	"desert": [
		["butte0", 2560, -4335, 20, 1.0], ["butte1", 2705, -4262, 70, 0.95], ["butte1", 2440, -4470, 140, 0.75], ["butte0", 3140, -4655, 160, 0.9],
		["butte2", 2890, -4735, 10, 0.9], ["butte1", 3275, -4720, 30, 0.7], ["butte1", 3385, -4370, 200, 0.9], ["butte2", 2270, -4640, 75, 0.85],
		["sisters", 2905, -4245, 35, 1.1], ["sisters", 2650, -4690, 110, 0.8], ["fin", 3010, -4305, 65, 1.0], ["fin", 2655, -4560, 150, 0.85],
		["fin", 3420, -4540, 20, 0.7], ["butte1", 2480, -4130, 90, 0.7], ["sisters", 2330, -4850, 0, 0.8]],
	"tundra": [
		["ice_wall", -3790, -345, 8, 1.78], ["ice_wall", -3695, -315, -28, 1.47], ["ice_wall", -3880, -300, 40, 1.40], ["seracs", -3760, -240, 60, 1.55],
		["seracs", -3560, -40, 0, 1.40], ["ice_arch", -3470, -110, 60, 1.78], ["seracs", -3390, 30, 130, 1.08], ["nunatak", -3345, -205, 30, 1.0],
		["nunatak", -3060, -330, 200, 1.1], ["seracs", -2960, 40, 200, 1.24], ["ice_arch", -2850, 5, 100, 1.24], ["ice_wall", -2700, -40, 175, 1.08],
		["seracs", -3203, -350, 30, 0.75], ["seracs", -3160, -385, 100, 1.1], ["ice_arch", -3085, -455, 50, 1.4], ["nunatak", -4130, -650, 70, 1.0], ["nunatak", -2590, -640, 130, 0.9], ["seracs", -2750, -815, 40, 1.55], ["ice_wall", -2880, -900, 5, 1.24],
		["ice_arch", -2610, -870, 20, 1.40], ["seracs", -3180, -850, 0, 1.24], ["nunatak", -3980, -900, 0, 0.8], ["seracs", -4060, -720, 90, 1.24],
				# smaller ones, so that no open slope is empty
		["nunatak", -2432, -768, 0, 0.42], ["seracs", -2136, -24, 67, 0.62], ["nunatak", -4480, -752, 134, 0.55], ["nunatak", -3936, -488, 201, 0.34], ["seracs", -2232, -976, 268, 0.80], ["nunatak", -2176, -704, 335, 0.42], ["nunatak", -3664, -824, 42, 0.62], ["seracs", -4288, -872, 120, 0.55],
		["nunatak", -3128, 112, 176, 0.34], ["seracs", -3496, 176, 310, 0.42], ["nunatak", -3792, -48, 17, 0.62], ["nunatak", -3040, -88, 84, 0.55], ["seracs", -3896, -744, 151, 0.34], ["nunatak", -2864, -168, 218, 0.80], ["nunatak", -2448, -40, 285, 0.42]],
	"headlands": [
		["colonnade", -2890, -3985, 75, 1.0], ["colonnade", -2810, -4080, 160, 0.8], ["sea_gate", -3015, -4060, 20, 1.1], ["fang", -2690, -4015, 200, 1.0],
		["fang", -2510, -4085, 160, 0.85], ["colonnade", -2600, -4400, 20, 0.9], ["sea_gate", -2700, -4310, 110, 0.8], ["colonnade", -3430, -4340, 100, 1.0],
		["sea_gate", -3335, -4450, 80, 1.0], ["fang", -3560, -4470, 340, 1.1], ["colonnade", -3560, -3690, 10, 1.0], ["fang", -3420, -3925, 20, 0.95],
		["sea_gate", -3180, -3800, 170, 0.9], ["colonnade", -3250, -4640, 40, 0.8], ["fang", -3850, -4300, 120, 0.8], ["colonnade", -3700, -4180, 60, 0.9],
		["colonnade", -3976, -4004, 0, 1.0], ["fang", -4130, -3950, 45, 0.8]],
	"volcano": [
		["dyke", 3420, 480, 130, 1.0], ["dyke", 2850, 420, 40, 1.1], ["dyke", 2790, 60, -20, 1.0], ["dyke", 3270, -170, 95, 1.0], ["dyke", 3690, 230, 5, 1.0],
		["dyke", 3060, 640, 115, 0.9], ["dyke", 2560, 270, 10, 0.8], ["dyke", 3560, 10, -40, 0.9], ["fang", 2960, 820, 30, 0.8], ["fang", 3560, 690, 200, 0.9],
		["glass", 2690, 480, 0, 1.0], ["glass", 2640, 520, 80, 0.7], ["glass", 3740, 560, 0, 1.1], ["glass", 3000, -300, 0, 0.9], ["glass", 2540, -60, 200, 1.0],
		["glass", 3830, -40, 40, 1.0], ["glass", 3130, 760, 0, 0.8], ["fang", 2420, 90, 300, 0.7], ["glass", 2470, 420, 10, 0.8],
		# basalt pillars in the western valley, where you first see the mountain
["buttress", 2066, 905, 231, 1.25], ["buttress", 2048, 938, 205, 1.0], ["buttress", 2090, 884, 210, 0.85],
		["buttress", 2034, 745, 51, 1.25], ["buttress", 2023, 792, 73, 1.0], ["buttress", 2050, 703, 44, 1.0], ["buttress", 2330, 742, 240, 1.1],
		["dyke", 2168, 842, 75, 0.55], ["dyke", 2238, 775, 160, 0.5]],
}

## Blocks of basalt stuck between the pillars, each in a notch one could not climb out of (tests/way_out_test.gd): [middle, size].
const WEDGED := [[Vector3(2351.0, 135.8, 719.0), 1.0], [Vector3(2323.0, 128.7, 758.0), 1.6]]

var land: BeyondRimLand
var gen: BeyondWorldGen
var rim: BeyondRim
static var _mats := {}
const TRAILS := preload("res://scripts/beyond/beyond_trails.gd")


## The rim goes up before the trails do: whoever must keep off them asks for the stored map first (on a worker).
static func know_trails() -> void:
	if TRAILS._mask.is_empty():
		var stored := TRAILS.load_stored()
		if not stored.is_empty():
			TRAILS._mask = TRAILS._stored_mask(stored)


## Where a form stands, for whoever plants or places things: [middle, radius].
static func taken() -> Array:
	var out: Array = []
	for region: String in STANDS:
		for s: Array in STANDS[region]:
			var f: Vector3 = FOOT[s[0]] * float(s[4])
			var turn := deg_to_rad(float(s[3]))
			var way := Vector2(cos(turn), -sin(turn))
			var n := maxi(1, roundi(f.x / f.y))        # long ones: a row of circles
			for k in n:
				out.append([Vector2(s[1], s[2]) + way * (f.x - f.y) * (0.0 if n == 1 else 2.0 * k / (n - 1.0) - 1.0), f.y * 0.9])
	return out


func setup(on: BeyondRimLand) -> void:
	land = on
	gen = on.gen
	rim = on.rim
	dress(BeyondMats.get_mat("dune_drift"), land)
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.add_to_group("great_rocks")
	add_child(body)
	for region: String in STANDS:
		for s: Array in STANDS[region]:
			if not is_inside_tree():
				return
			_stand(region, s, body)
			await Pace.rest("rim: great rocks")
	var a := BeyondRocks.boulder(77, BeyondRocks.Cut.SPLIT, null).surface_get_arrays(0)
	var open := PackedColorArray()
	open.resize(a[Mesh.ARRAY_VERTEX].size())
	open.fill(Color(0.45, 0.45, 0.45))        # as shaded as the pillars round it
	a[Mesh.ARRAY_COLOR] = open
	var block := ArrayMesh.new()
	block.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	for w: Array in WEDGED:
		var mi := MeshInstance3D.new()
		mi.name = "Wedged_%d" % get_child_count()
		mi.mesh = block
		mi.material_override = _look("volcano", "buttress")
		mi.transform = Transform3D(Basis.from_scale(Vector3.ONE * float(w[1])), w[0])
		mi.visibility_range_end = 420.0
		add_child(mi)
		var cs := CollisionShape3D.new()
		var hull := ConvexPolygonShape3D.new()
		hull.points = Transform3D(mi.transform.basis, Vector3.ZERO) * mi.mesh.get_faces()
		cs.shape = hull
		cs.position = w[0]
		body.add_child(cs)
	var strewn: Node3D = load("res://scripts/beyond/rim/rim_strewn.gd").new()
	strewn.name = "Strewn"
	add_child(strewn)
	await strewn.setup(land)
	var elders: Node3D = load("res://scripts/beyond/rim/rim_elders.gd").new()
	elders.name = "Elders"
	add_child(elders)
	await elders.setup(land)


func _stand(region: String, s: Array, body: StaticBody3D) -> void:
	var what: String = s[0]
	var size: float = s[4]
	var turn := Basis(Vector3.UP, deg_to_rad(float(s[3])))
	var foot: Vector3 = FOOT[what] * size
	var at := Vector3(s[1], 0, s[2])
	var low := INF
	var sum := 0.0
	for k in 16:
		var a := TAU * k / 16.0
		var r := 0.95 if k % 2 else 0.5
		var p := at + turn * Vector3(cos(a) * foot.x * r, 0, sin(a) * foot.y * r)
		var h := gen.height_at(p.x, p.z)
		low = minf(low, h)
		sum += h / 16.0
	at.y = minf(lerpf(low, sum, 0.5), low + foot.z * 0.6)
	var stretch := Vector3.ONE * size
	if what == "buttress":        # it lies on the wall's slope, whatever that is there
		var down := turn.z * foot.y
		var fall := (gen.height_at(at.x - down.x, at.z - down.z) - gen.height_at(at.x + down.x, at.z + down.z)) / (2.0 * foot.y)
		stretch.z *= clampf(1.6 / maxf(fall, 0.1), 0.55, 1.2)
		at.y = gen.height_at(at.x, at.z)
		_rubble(at, turn, foot)
	var xf := Transform3D(turn * Basis.from_scale(stretch), at)
	var mi := MeshInstance3D.new()
	mi.name = "%s_%d" % [what.to_pascal_case(), get_child_count()]
	mi.mesh = load(FILES % what)
	mi.transform = xf
	mi.material_override = _look(region, what)
	add_child(mi)
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(Transform3D(xf.basis, Vector3.ZERO) * (load(FILES % (what + "_shape")) as ConcavePolygonShape3D).get_faces())
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = at
	body.add_child(cs)


## What has broken off the pillars lies below them, the biggest pieces furthest down.
func _rubble(at: Vector3, turn: Basis, foot: Vector3) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(at)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = BeyondRocks.boulder(77, BeyondRocks.Cut.SLAB, _look("volcano", "colonnade"))
	mm.instance_count = 46
	for k in mm.instance_count:
		var out := rng.randf()
		var p := at + turn * Vector3(rng.randfn(0.0, 0.42) * foot.x, 0, foot.y * lerpf(0.7, 2.6, out))
		var big := rng.randf_range(0.5, 1.3) * lerpf(0.8, 2.0, out)
		p.y = gen.height_at(p.x, p.z) + big * 0.1
		var lie := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf() * TAU, rng.randf_range(-0.6, 0.6)))
		mm.set_instance_transform(k, Transform3D(lie * Basis.from_scale(Vector3(1.5, 1.0, 1.1) * big), p))
	var mi := MultiMeshInstance3D.new()
	mi.name = "Rubble_%d" % get_child_count()
	mi.multimesh = mm
	mi.visibility_range_end = 420.0
	add_child(mi)


func _look(region: String, what: String) -> ShaderMaterial:
	var ice := what in ["seracs", "ice_wall", "ice_arch"]
	var key := region + (what if what in ["glass", "dyke", "buttress"] else "_ice" if ice else "")
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = SH_ICE if ice else SH_ROCK
		var p := {}
		match key:
			"desert":
				p = {"rock_layer": 11, "pale": Color(0.80, 0.45, 0.28), "deep": Color(0.47, 0.17, 0.10), "photo": 0.12, "warp": 0.15, "bed": 2.6, "top_layer": 8, "red_sand": true, "talus": 0.9, "foot": 13.0}
			"tundra":
				p = {"rock_layer": 10, "pale": Color(0.27, 0.28, 0.30), "deep": Color(0.125, 0.13, 0.15), "photo": 0.25, "bands": 0.08, "bed": 3.0, "warp": 0.4, "top_layer": 2, "top_amount": 0.75, "foot": 5.0}
			"headlands":
				p = {"rock_layer": 13, "pale": Color(0.45, 0.48, 0.58), "deep": Color(0.20, 0.22, 0.30), "photo": 0.2, "bands": 0.35, "rock_tile": 5.0, "top_layer": 12,
					"top_tint": Color(0.50, 0.62, 0.66), "foot": 3.0, "gloss": 0.25, "vein": Color(0.10, 0.75, 0.80), "vein_power": 0.8, "vein_top": 26.0}
			"volcano":
				p = {"rock_layer": 13, "pale": Color(0.31, 0.33, 0.355), "deep": Color(0.13, 0.14, 0.155), "photo": 0.2, "top_layer": 5, "top_tint": Color(0.24, 0.29, 0.34), "top_amount": 0.5, "foot": 5.0}
			"volcanobuttress":        # the wall's own stone
				p = {"rock_layer": 13, "pale": Color(0.42, 0.51, 0.68), "deep": Color(0.22, 0.275, 0.37), "photo": 0.2, "bands": 0.0, "top_layer": 5, "top_tint": Color(0.24, 0.29, 0.34), "top_amount": 0.4, "foot": 2.0}
			"volcanodyke":
				p = {"rock_layer": 13, "pale": Color(0.24, 0.265, 0.29), "deep": Color(0.08, 0.095, 0.11), "photo": 0.2, "top_layer": 5, "top_tint": Color(0.24, 0.29, 0.34), "top_amount": 0.4, "foot": 5.0,
					"vein": Color(1.0, 0.24, 0.03), "vein_power": 2.2, "vein_top": 22.0}
			"volcanoglass":
				p = {"rock_layer": 13, "pale": Color(0.07, 0.068, 0.078), "deep": Color(0.028, 0.027, 0.033), "photo": 0.0, "bands": 0.2, "top_layer": 5, "top_tint": Color(0.24, 0.29, 0.34),
					"top_amount": 0.15, "foot": 2.5, "gloss": 0.6, "glass": 1.0}
		for k: String in p:
			m.set_shader_parameter(k, p[k])
		_mats[key] = m
	var out: ShaderMaterial = _mats[key]
	dress(out, land)
	return out


## The ground photos, the noise and the land's heights, for a material that uses terrain_common.
static func dress(out: ShaderMaterial, on: BeyondRimLand) -> void:
	BeyondTerrainTex.apply_to(out)
	for k: String in ["albedo_height", "normal_rough"]:
		out.set_shader_parameter(k, on.material.get_shader_parameter(k))
	out.set_shader_parameter("land_height", on.rim.height_map)
	out.set_shader_parameter("land_from", on.rim.origin)
	out.set_shader_parameter("land_size", Vector2(on.rim.width, on.rim.rows) * BeyondRim.SPACING)
