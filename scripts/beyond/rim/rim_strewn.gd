extends Node3D
## What lies about by the hundred in the new regions: drifts the wind has cut and broken ice on the
## tundra, lava that stopped where it was and crust pushed up on edge round the Cinder Horn, scree at the
## feet of the red mesas. Sculpts: tools/sculpt/regions.py. In small squares, so only what is near you is drawn.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Regions := preload("res://scripts/beyond/rim/rim_regions.gd")
const TRAILS := preload("res://scripts/beyond/beyond_trails.gd")
const FILES := "res://models/beyond/rim_%s.res"
const SQUARE := 96.0
const SOLID := 800.0                      # metres: what lies in one such square is one body
const FAR := 230.0
const GRID := 11.0
const WIND := 0.93                       # the way the drifts lie
const TUNDRA := BeyondWorldGen.Biome.FROSTPEAKS
const VOLCANO := BeyondWorldGen.Biome.ASHEN
const SIZES := [0.7, 1.0, 1.4, 1.9]      # collision is kept in these only

var gen: BeyondWorldGen
var _looks := {}
var _shapes := {}
var _meshes := {}


## Everything in one go on a worker: {square: {form: [Transform3D]}}.
func _plan() -> Dictionary:
	Regions.know_trails()
	var out := {}
	var rng := RandomNumberGenerator.new()
	rng.seed = 5150
	var patch := FastNoiseLite.new()
	patch.seed = 41
	patch.frequency = 1.0 / 95.0
	var taken := Regions.taken()
	for k: StringName in BeyondPlaces.PLACES:                                       # nor in anyone's yard
		taken.append([BeyondPlaces.PLACES[k].xz, float(BeyondPlaces.PLACES[k].radius) + 4.0])
	var r := gen.rim.rect()
	for j in int(r.size.y / GRID):
		for i in int(r.size.x / GRID):
			var x := r.position.x + (i + rng.randf()) * GRID
			var z := r.position.y + (j + rng.randf()) * GRID
			var roll := rng.randf()
			if roll > 0.62 or BeyondWorldGen.inside(x, z, 4.0) or not gen.on_land(x, z, 14.0):
				continue
			var b := gen.biome_at(x, z)
			if b != TUNDRA and b != VOLCANO:
				continue
			var thick := smoothstep(-0.32, 0.20, patch.get_noise_2d(x, z))       # they lie in fields, with open ground between
			if roll > (0.16 if b == TUNDRA else 0.05) + 0.46 * thick or gen.height_at(x, z) < 1.5 or TRAILS.near_trail(x, z, 6.5):
				continue
			if taken.any(func(c: Array) -> bool: return Vector2(x, z).distance_to(c[0]) < float(c[1]) * 0.9):
				continue
			var up := gen.normal_at(x, z)
			if up.y < 0.72:
				continue
			var form := "drift%d" % (rng.randi() % 2)
			var turn := WIND + rng.randfn(0.0, 0.16)
			if b == VOLCANO:
				form = "clinker" if rng.randf() < 0.3 else "flow%d" % (rng.randi() % 2)
				turn = atan2(-up.x, -up.z) + rng.randfn(0.0, 0.4)                 # its toes point downhill
			elif patch.get_noise_2d(x * 1.7 + 900.0, z * 1.7) > 0.22:
				form = "floes"
				turn = rng.randf() * TAU
			lay(out, gen, form, Vector2(x, z), turn, SIZES[mini(int(absf(rng.randfn(0.0, 1.35))), 3)] if b == TUNDRA and form != "floes" else SIZES[rng.randi() % 2], up)
	# The mesas shed blocks: big ones lie near, small ones have rolled further out.
	for s: Array in Regions.STANDS.desert:
		var foot: Vector3 = Regions.FOOT[s[0]] * float(s[4])
		for k in int(foot.x * 1.5):
			var a := rng.randf() * TAU
			var out_by := absf(rng.randfn(0.0, 0.17))
			var p := Basis(Vector3.UP, deg_to_rad(float(s[3]))) * Vector3(cos(a) * foot.x, 0, sin(a) * foot.y) * (0.90 + out_by)
			var at := Vector2(float(s[1]) + p.x, float(s[2]) + p.z)
			var size := clampf(rng.randf_range(0.5, 2.4) * (1.25 - out_by * 2.2) * (1.7 if rng.randf() < 0.12 else 1.0), 0.35, 3.6)
			if gen.on_land(at.x, at.y, 14.0) and not BeyondWorldGen.inside(at.x, at.y) and not TRAILS.near_trail(at.x, at.y, 5.0) and gen.height_at(at.x, at.y) > 1.0:
				lay(out, gen, "scree%d" % (rng.randi() % 3), at, rng.randf() * TAU, snappedf(size, 0.25) if size > 0.5 else 0.5, gen.normal_at(at.x, at.y))
	return out


## Lava and snow lie lower than they were sculpted.
static func _scale(form: String, size: float) -> Vector3:
	return Vector3(size, size * (0.58 if form.begins_with("flow") else 0.5 if form.begins_with("drift") else 1.0), size)


## One piece, let into the slope it lies on.
static func lay(out: Dictionary, on: BeyondWorldGen, form: String, at: Vector2, turn: float, size: float, up: Vector3) -> void:
	if _homes.is_empty():
		_homes = RimHomes.taken()
	for h: Array in _homes:                  # nobody's doorstep
		if at.distance_to(h[0]) < float(h[1]) + 3.2 * size:
			return
	var side := Vector3.UP.cross(up)
	var lie := Basis(Vector3.UP, turn)
	if side.length() > 0.001:
		lie = Basis(side.normalized(), Vector3.UP.angle_to(up) * 0.94) * lie
	var y := on.height_at(at.x, at.y) - (0.42 if form == "floes" else 0.05) * size
	for k in 8:                              # no side of it may hang over the edge of anything
		var a := TAU * k / 8.0
		var p := Vector3(at.x, y, at.y) + lie * Vector3(cos(a) * 4.0, -0.35, sin(a) * 3.2) * size
		if p.y > on.height_at(p.x, p.z) + 0.25 * size:
			return
	var sq: Dictionary = out.get_or_add(Vector2i((at / SQUARE).floor()), {})
	(sq.get_or_add(form, []) as Array).append(Transform3D(lie.scaled_local(_scale(form, size)), Vector3(at.x, y, at.y)))

static var _homes: Array = []


func setup(on: BeyondRimLand) -> void:
	gen = on.gen
	for form: String in ["drift", "floes", "flow"]:
		_looks[form] = look(form, on)
	_looks["clinker"] = _looks["flow"]
	_looks["scree"] = look("scree", on)
	for k in 3:
		_meshes["scree%d" % k] = BeyondRocks.boulder(930 + k, BeyondRocks.Cut.SPLIT if k else BeyondRocks.Cut.SLAB, _looks["scree"])
	var got := [{}]
	await Pace.on_worker(func() -> void: got[0] = _plan(), "rim: strewn")
	await put(got[0])


static func look(form: String, on: BeyondRimLand) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://art/shaders/%s.gdshader" % {"floes": "region_ice", "drift": "snow_drift"}.get(form, "region_rock"))
	var p := {}
	match form:
		"floes":
			p = {"foot": 0.35}
		"scree":
			p = {"rock_layer": 11, "rock_tile": 4.0, "pale": Color(0.74, 0.40, 0.24), "deep": Color(0.47, 0.17, 0.10), "photo": 0.12, "bands": 0.3, "top_layer": 8, "red_sand": true, "top_amount": 0.35, "foot": 0.4}
		"flow":
			p = {"rock_layer": 13, "rock_tile": 3.0, "pale": Color(0.38, 0.41, 0.45), "deep": Color(0.21, 0.23, 0.26), "photo": 0.05, "bands": 0.0, "top_layer": 5, "top_tint": Color(0.33, 0.35, 0.38), "top_amount": 0.45, "foot": 0.8, "crease": 0.8}
	for k: String in p:
		m.set_shader_parameter(k, p[k])
	Regions.dress(m, on)
	return m


## Draws a plan and makes it solid.
func put(plan: Dictionary) -> void:
	# Few bodies: every step anybody takes anywhere gets dearer with each one there is (947 of them made it
	# three times as dear). They come in once they have all their shapes: a body is worked out afresh with each.
	var solid := {}
	for sq: Vector2i in plan:
		if not is_inside_tree():
			for b: Node in solid.values():
				b.free()
			return
		var mid := (Vector2(sq) + Vector2.ONE * 0.5) * SQUARE
		var body: StaticBody3D = solid.get(Vector2i((mid / SOLID).floor()))
		if body == null:
			body = StaticBody3D.new()
			body.add_to_group("great_rocks")
			solid[Vector2i((mid / SOLID).floor())] = body
		for form: String in plan[sq]:
			var all: Array = plan[sq][form]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = _meshes[form] if _meshes.has(form) else load(FILES % form)
			mm.instance_count = all.size()
			var here := Vector3(mid.x, (all[0] as Transform3D).origin.y, mid.y)
			for k in all.size():
				var xf: Transform3D = all[k]
				mm.set_instance_transform(k, Transform3D(xf.basis, xf.origin - here))
				PhysicsServer3D.body_add_shape(body.get_rid(), _shape(form, xf.basis.x.length()), xf.orthonormalized())
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.position = here
			mi.material_override = _looks[form.rstrip("0123456789")]
			mi.visibility_range_end = FAR
			mi.visibility_range_end_margin = 30.0
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			add_child(mi)
		await Pace.rest("rim: strewn")
	for b: Node in solid.values():
		if not is_inside_tree():
			b.free()
			continue
		add_child(b)
		await Pace.rest("rim: strewn, solid")


func _shape(form: String, size: float) -> RID:
	var key := "%s %.2f" % [form, size]
	if not _shapes.has(key) and form.begins_with("scree"):
		var ball := SphereShape3D.new()
		ball.radius = size * 0.8
		_shapes[key] = ball
	if not _shapes.has(key):
		var s := ConcavePolygonShape3D.new()
		s.backface_collision = true
		s.set_faces(Transform3D(Basis.from_scale(_scale(form, size)), Vector3.ZERO) * (load(FILES % (form + "_shape")) as ConcavePolygonShape3D).get_faces())
		_shapes[key] = s
	return (_shapes[key] as Shape3D).get_rid()
