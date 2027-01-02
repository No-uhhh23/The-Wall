extends RefCounted
## What a poor farm outside the town is made of, for both sides: ploughed fields and what stands in rows on them, fences
## of whatever was to be had, gates, ricks, carts, ploughs, troughs, skeps. Like yard_things.gd: everything takes a seed
## and no two are alike. Call tm.weather() before drawing and tm.weather(false) after.
##
## A field is a plot: {"at": Vector2 (its middle), "yaw": radians (the rows run along its own Z), "half": Vector2 (half its
## width across the rows, half its length along them), "row": metres between rows, "step": metres between plants in a row,
## "seed": int, and if wanted "skip": func(p: Vector2 in the field's frame) -> bool, "bald": 0..1 how many plants are missing}.
##   on the worker (draw_...):     FarmThings.field_soil(tm, h, plot)
##   on the main thread (finish_): FarmThings.plant(root, plot, meshes, 220.0, {...})      # also lays the soil
## The grass keeps off by itself where ReachPlaces.FIELDS says there is a field.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const J := Kit.J
const Stones := Kit.Stones
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const Stall := preload("res://scripts/outpost/town/market_stall.gd")
const StreetArt := preload("res://scripts/outpost/town/street_art.gd")
const FarVersions := preload("res://scripts/essentials/far_versions.gd")
## Everything drawn after this is old, its ropes too.
static func weather(tm: TownMesh) -> void:
	tm.aged = TownMesh.AGED.merged({"rope": "rope_old"})


const CELL := 9.0          ## plants are drawn in squares of this size, each coarser as it is further off

static var _soil := {}     ## seed -> the field's mesh, from the worker to the main thread
static var _stubs := {}
static var _where := {}    ## seed -> spots(), the same way
static var _earth: ShaderMaterial


# ---------------------------------------------------------------- fields

static func _in(plot: Dictionary, p: Vector2) -> Vector2:      # from the field's frame into the world
	return plot.at + Vector2(p.x * cos(plot.yaw) + p.y * sin(plot.yaw), -p.x * sin(plot.yaw) + p.y * cos(plot.yaw))


static func rows(plot: Dictionary) -> int:
	return maxi(int(plot.half.x * 2.0 / plot.row), 1)


## How far the row at x has wandered off its line, `z` metres along it: ploughed behind a beast, not with a ruler.
static func _wander(plot: Dictionary, z: float) -> float:
	var s := float(int(plot.seed) % 97)
	return 0.30 * sin(z * 0.19 + s) + 0.10 * sin(z * 0.61 + s * 2.0)


## How far inside the field: 0 at its rim, which is nowhere straight, 1 from a metre in.
static func _inside(plot: Dictionary, p: Vector2) -> float:
	var s := float(int(plot.seed) % 89)
	var bx: float = plot.half.x - absf(p.x) + 0.35 * sin(p.y * 0.7 + s) + 0.22 * sin(p.y * 1.9 + s * 3.0)
	var bz: float = plot.half.y - absf(p.y) + 0.45 * sin(p.x * 0.9 + s) + 0.25 * sin(p.x * 2.7 + s * 2.0)
	var lean: float = plot.get("lean", 0.0)      # no side is as long as the other: one was never broken quite so far
	if lean * p.x > 0.0:
		bx -= absf(lean) * plot.half.x * smoothstep(-0.7, 1.0, p.y / float(plot.half.y))
	var round_ := 3.4      # the beast is turned in a bow: no corners
	var c := Vector2(maxf(round_ - bx, 0.0), maxf(round_ - bz, 0.0))
	var edge := minf(bx, bz) if c.x <= 0.0 or c.y <= 0.0 else round_ - c.length()
	for e: Vector3 in plot.get("rocks", []):      # too big to shift: the plough goes round, and leaves a brim of weeds
		edge = minf(edge, Vector2(p.x - e.x, p.y - e.y).length() - e.z + 0.25 * sin(p.x * 2.3 + p.y * 1.7))
	return clampf((edge - 0.5 * absf(sin(p.x * 0.31 + s) * sin(p.y * 0.27 + s * 2.0))) / 1.1, 0.0, 1.0)


## How high the ploughed earth stands there over the land, and how far up its ridge: [metres, 0..1].
static func _furrow(plot: Dictionary, p: Vector2, r: FastNoiseLite) -> Vector2:
	var x: float = (p.x - _wander(plot, p.y) + plot.half.x) / float(plot.row)
	var k := floorf(x)
	var t: float = x - k
	var deep := 0.82 + 0.3 * r.get_noise_2d(k * 37.0, p.y * 2.2)
	# thrown over to one side: steep where the share cut, sloping where the earth fell
	var up := pow(sin(PI * pow(t, 0.82)), 1.25)
	var lump := r.get_noise_2d(p.x * 60.0, p.y * 60.0)
	var high: float = minf(float(plot.row) * 0.24, 0.20)
	return Vector2(0.045 + high * deep * up + 0.045 * lump * (0.4 + 0.6 * up), up)


## The ground of a field, furrow by furrow, following the land. (`tm` stays as it is: the earth has a material of its own.)
static func field_soil(_tm: TownMesh, h: Callable, plot: Dictionary) -> void:
	var r := FastNoiseLite.new()
	r.seed = plot.seed
	r.frequency = 0.05
	r.fractal_octaves = 2
	var out := ArrayMesh.new()
	var hx: float = plot.half.x + 0.7
	var hz: float = plot.half.y + 0.8
	# in pieces, so that what is far off is drawn coarser
	var px := maxi(roundi(hx * 2.0 / 11.0), 1)
	var pz := maxi(roundi(hz * 2.0 / 11.0), 1)
	for a in px:
		for b in pz:
			var x0 := lerpf(-hx, hx, float(a) / px)
			var x1 := lerpf(-hx, hx, (a + 1.0) / px)
			var z0 := lerpf(-hz, hz, float(b) / pz)
			var z1 := lerpf(-hz, hz, (b + 1.0) / pz)
			var nx := int((x1 - x0) / 0.105)
			var nz := int((z1 - z0) / 0.24)
			var v := PackedVector3Array()
			var c := PackedColorArray()
			for j in range(-1, nz + 2):
				for i in range(-1, nx + 2):
					var p := Vector2(lerpf(x0, x1, float(i) / nx), lerpf(z0, z1, float(j) / nz))
					var w := _in(plot, p)
					var in_ := _inside(plot, p)
					var f := _furrow(plot, p, r)
					v.append(Vector3(w.x, h.call(w.x, w.y) + lerpf(0.025, maxf(f.x, 0.025), smoothstep(0.0, 0.8, in_)), w.y))
					c.append(Color(lerpf(0.72, f.y, in_), 0, 0, in_))      # (not dark where it runs out: that is no trench)
			var wide := nx + 3
			var nv := PackedVector3Array()
			var nn := PackedVector3Array()
			var nc := PackedColorArray()
			for j in nz + 1:
				for i in nx + 1:
					var k := (j + 1) * wide + i + 1
					nv.append(v[k])
					nc.append(c[k])
					var nrm := (v[k + wide] - v[k - wide]).cross(v[k + 1] - v[k - 1]).normalized()
					nn.append(nrm if nrm.y > 0.0 else -nrm)
			var ix := PackedInt32Array()
			for j in nz:
				for i in nx:
					var k := j * (nx + 1) + i
					if maxf(maxf(nc[k].a, nc[k + 1].a), maxf(nc[k + nx + 1].a, nc[k + nx + 2].a)) <= 0.0:
						continue
					for e in [k, k + 1, k + nx + 2, k, k + nx + 2, k + nx + 1]:
						ix.append(e)
			if ix.is_empty():
				continue
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = nv
			arr[Mesh.ARRAY_NORMAL] = nn
			arr[Mesh.ARRAY_COLOR] = nc
			arr[Mesh.ARRAY_INDEX] = ix
			var im := ImporterMesh.new()
			im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arr)
			im.generate_lods(50.0, 25.0, [])
			var lods := {}
			for q in im.get_surface_lod_count(0):
				lods[im.get_surface_lod_size(0, q)] = im.get_surface_lod_indices(0, q)
			var one := ArrayMesh.new()
			one.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods)
			out.set_meta("p%d_%d" % [a, b], one)
	_soil[plot.seed] = out
	_where[plot.seed] = spots(plot, h)


## Where the plants of a field stand, on the backs of its ridges, each turned and sized for itself.
## o: turn (degrees either way off the row; 360 = any way round), size (Vector2, from .. to).
static func spots(plot: Dictionary, h: Callable, o := {}) -> Array[Transform3D]:
	var r := J.dice(int(plot.seed) * 7 + 1)
	var noise := FastNoiseLite.new()
	noise.seed = plot.seed
	noise.frequency = 0.05
	noise.fractal_octaves = 2
	var turn: float = o.get("turn", plot.get("turn", 360.0))
	var size: Vector2 = o.get("size", plot.get("size", Vector2(0.84, 1.16)))
	var bald: float = plot.get("bald", 0.05)
	var out: Array[Transform3D] = []
	var stubs: Array[Transform3D] = []
	for k in rows(plot):
		var z: float = -plot.half.y + 0.7 + r.randf() * float(plot.step)
		while z < plot.half.y - 0.6:
			var at_z := z + r.randfn(0, float(plot.step) * 0.10)
			var x: float = -plot.half.x + (k + 0.43) * float(plot.row) + _wander(plot, at_z) + r.randfn(0, 0.03)
			z += plot.step
			var p := Vector2(x, at_z)
			var grown := noise.get_noise_2d(x * 2.4 + 300.0, at_z * 2.4)      # thin in some corners of the field, rank in others
			if _inside(plot, p) < float(plot.get("rim", 0.75)) or r.randf() < bald + 0.5 * smoothstep(-0.12, -0.42, grown) or (plot.has("skip") and plot.skip.call(p)):
				continue
			var w := _in(plot, p)
			if plot.has("reaped"):
				var cut: Array = plot.reaped
				var far := Vector2(x - float(cut[0]) * float(plot.half.x), at_z - float(cut[1]) * float(plot.half.y)).length()
				if far + 5.0 * noise.get_noise_2d(x * 4.0, at_z * 4.0) < float(cut[2]) * 1.15:
					if r.randf() < 0.94:
						stubs.append(Transform3D(Basis(Vector3.UP, r.randf() * TAU).scaled(Vector3.ONE * r.randf_range(0.8, 1.25)), Vector3(w.x, h.call(w.x, w.y) + _furrow(plot, p, noise).x - 0.03, w.y)))
						continue      # one or two were forgotten
			var s := lerpf(size.x, size.y, r.randf()) * (1.0 + float(plot.get("rank", 0.35)) * grown)
			var yaw: float = plot.yaw + (r.randf() * TAU if turn >= 360.0 else deg_to_rad(r.randfn(0, turn)))
			var laid := Vector2.ZERO      # where the wind has pushed a patch of them over
			if plot.has("laid"):
				laid = Vector2(noise.get_noise_2d(x * 1.7 - 90.0, at_z * 1.7), noise.get_noise_2d(x * 1.7, at_z * 1.7 + 170.0)) * float(plot.laid)
			out.append(Transform3D((Basis.from_euler(Vector3(r.randfn(0, 0.035) + laid.x, 0, r.randfn(0, 0.035) + laid.y)) * Basis(Vector3.UP, yaw)).scaled(Vector3(s, s * r.randf_range(0.92, 1.10), s)),
				Vector3(w.x, h.call(w.x, w.y) + _furrow(plot, p, noise).x - 0.035, w.y)))
	if not stubs.is_empty():
		_stubs[plot.seed] = stubs
	return out


## Lays the field's earth and stands its plants on it. meshes: [ArrayMesh, ...] or [[near, far], ...], a few plants of one kind.
## o: mat (their material), dyes ([Color, Color]: each plant's own, in INSTANCE_CUSTOM), from (metres at which the far ones take over).
static func plant(root: Node3D, plot: Dictionary, meshes: Array, see := 220.0, o := {}) -> void:
	_lay(root, plot)
	if meshes.is_empty() or not _where.has(plot.seed):
		return
	var at: Array = _where[plot.seed]
	_where.erase(plot.seed)
	set_out(root, at, meshes, see, o, int(plot.seed) + 5)
	if _stubs.has(plot.seed) and o.has("stubs"):      # what was cut: butts in the rows, and what fell from the cart
		set_out(root, _stubs[plot.seed], o.stubs, 70.0, {"mat": o.get("mat"), "from": 30.0}, int(plot.seed) + 6)
		_stubs.erase(plot.seed)


## Stands the plants (or what was picked of them) where `at` says: [Transform3D, ...].
static func set_out(root: Node3D, at: Array, meshes: Array, see: float, o: Dictionary, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var dyes: Array = o.get("dyes", [Color.WHITE, Color.WHITE])
	var swap: float = o.get("from", 34.0)
	var cells := {}
	var cell: float = o.get("cell", CELL)
	for t: Transform3D in at:
		var v := r.randi() % meshes.size()
		cells.get_or_add(Vector3i(floori(t.origin.x / cell), floori(t.origin.z / cell), v), []).append([t, (dyes[0] as Color).lerp(dyes[1], pow(r.randf(), 1.3))])
	var holder := Node3D.new()
	holder.name = "Crop"
	root.add_child(holder)
	for c: Vector3i in cells:
		var pair: Array = meshes[c.z] if meshes[c.z] is Array else [meshes[c.z]]
		var mid := Vector3.ZERO
		for e: Array in cells[c]:
			mid += (e[0] as Transform3D).origin / float(cells[c].size())
		for k in pair.size():
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true
			mm.use_custom_data = true
			mm.mesh = pair[k]
			mm.instance_count = cells[c].size()
			for i in mm.instance_count:
				mm.set_instance_transform(i, Transform3D((cells[c][i][0] as Transform3D).basis, (cells[c][i][0] as Transform3D).origin - mid))
				mm.set_instance_color(i, Color.WHITE)
				mm.set_instance_custom_data(i, cells[c][i][1])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.position = mid
			mmi.material_override = o.get("mat")
			mmi.extra_cull_margin = 0.8
			if pair.size() > 1:
				mmi.visibility_range_begin = 0.0 if k == 0 else swap
				mmi.visibility_range_end = swap if k == 0 else see
				mmi.visibility_range_begin_margin = 0.0
			else:
				mmi.visibility_range_end = see
			if k > 0:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			holder.add_child(mmi)


static func _lay(root: Node3D, plot: Dictionary) -> void:
	if not _soil.has(plot.seed):
		return
	if _earth == null:
		_earth = ShaderMaterial.new()
		_earth.shader = preload("res://art/shaders/ploughed_soil.gdshader")
		_earth.set_shader_parameter("shadow_tint", Color(0.56, 0.46, 0.44))      # as deep a shade as falls on the yard beside it
		_earth.set_shader_parameter("shadow_fill", 0.34)
	var all: ArrayMesh = _soil[plot.seed]
	for k in all.get_meta_list():
		var mi := MeshInstance3D.new()
		mi.name = "Soil"
		mi.mesh = all.get_meta(k)
		mi.material_override = _earth
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 420.0
		root.add_child(mi, true)
	_soil.erase(plot.seed)


## The masts and yards a field of sailleaf climbs, one to each plant (FarmCrops.sailleaf looks along its own +X).
static func masts(tm: TownMesh, h: Callable, plot: Dictionary) -> void:
	var n := 0
	for t: Transform3D in spots(plot, h):
		var s := J.dice(int(plot.seed) * 31 + n)
		tm.push(t)
		var lean := Vector3(s.randfn(0, 0.05), 0, s.randfn(0, 0.05))
		Kit.limb(tm, [Vector3(0, -0.4, 0), lean * 0.4 + Vector3(0, 1.4, 0), lean * 0.6 + Vector3(-0.02, 3.0 + s.randf_range(0.0, 0.35), 0)], 0.052, 0.034, "timber_fresh", int(plot.seed) + n * 3, 6, 0.08, 0.2)
		var dip := s.randfn(0, 0.05)
		Kit.limb(tm, [Vector3(0.03, 2.70 - dip, -1.16), Vector3(0.05, 2.73, 0), Vector3(0.03, 2.70 + dip, 1.16)], 0.030, 0.022, "timber_fresh", int(plot.seed) + n * 3 + 1, 6, 0.08, 0.1)
		W._bound(tm, Vector3(0.015, 2.72, 0), 0.062, 4, "rope", 0.011)
		tm.add_shape(TownMesh.cyl_shape(0.07, 2.6), Transform3D(Basis(), Vector3(0, 1.3, 0)), "timber")
		tm.pop()
		n += 1


# ---------------------------------------------------------------- fences

## The line of a fence round a field, `margin` metres off it, left open at `gap`: [which side 0..3 (-z, +x, +z, -x in the field's own
## frame), how far along it -1..1, metres wide]. -> points for rib_fence() and the rest, and where the gate belongs: [[Vector2...], Vector2, yaw in degrees]
static func round_field(plot: Dictionary, margin: float, gap: Array) -> Array:
	var hx: float = plot.half.x + margin
	var hz: float = plot.half.y + margin
	var cut := 1.3
	var corner := [Vector2(-hx, -hz), Vector2(hx, -hz), Vector2(hx, hz), Vector2(-hx, hz)]
	var lean: float = plot.get("lean", 0.0)      # and the fence keeps to what was broken
	corner[2 if lean > 0.0 else 3].x -= lean * plot.half.x * 0.9
	var s: int = gap[0]
	var a: Vector2 = corner[s]
	var b: Vector2 = corner[(s + 1) % 4]
	var mid := a.lerp(b, 0.5 + 0.5 * float(gap[1]))
	var d := (b - a).normalized()
	var line: Array = [mid + d * float(gap[2]) * 0.5]
	for k in range(1, 5):      # the corners are cut, as a fence-maker short of wood cuts them
		var c: Vector2 = corner[(s + k) % 4]
		var was: Vector2 = corner[(s + k - 1) % 4]
		var next: Vector2 = corner[(s + k + 1) % 4]
		line.append(c - (c - was).normalized() * cut)
		line.append(c + (next - c).normalized() * cut)
	line.append(mid - d * float(gap[2]) * 0.5)
	var w := line.map(func(p: Vector2) -> Vector2: return _in(plot, p))
	var run: Vector2 = (w[0] as Vector2) - (w[-1] as Vector2)
	return [w, _in(plot, mid), rad_to_deg(atan2(-run.y, run.x))]


static func _walk(pts: Array, step: float, r: RandomNumberGenerator) -> Array:      # posts along a line of points: [Vector2...]
	var out := []
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var n := maxi(roundi(a.distance_to(b) / step), 1)
		for i in n:
			out.append(a.lerp(b, (i + (r.randfn(0, 0.07) if i > 0 else 0.0)) / n))
	out.append(pts[-1])
	return out


static func _solid(tm: TownMesh, a: Vector3, b: Vector3, high: float, thick := 0.22) -> void:
	var d := b - a
	tm.add_shape(TownMesh.box_shape(Vector3(thick, high, d.length())), Transform3D(Basis.looking_at(-d.normalized()), (a + b) * 0.5 + Vector3(0, high * 0.5, 0)), "timber")


## An oar: loom, shaft and blade, from its handle to the end of its blade.
static func oar(tm: TownMesh, a: Vector3, b: Vector3, seed_value: int, face := Vector3.RIGHT, painted := "") -> void:
	var r := J.dice(seed_value)
	var d := b - a
	var long := d.length()
	var blade := minf(long * 0.30, 0.85)
	var neck := b - d.normalized() * blade
	Kit.limb(tm, [a, a.lerp(neck, 0.5) + Vector3(0, -0.012 * long, 0), neck + d.normalized() * 0.1], 0.030, 0.034, "timber_old", seed_value, 8, 0.05, 0.1)
	# the blade: thin at its rims, a ridge down its middle, a corner gone
	var z := d.normalized()
	var x := face.cross(z).normalized()
	var y := z.cross(x)
	var gone := r.randf_range(0.0, 0.3) if r.randf() < 0.5 else 0.0
	var mat: String = painted if painted != "" else "timber_old"
	var at := func(u: float, w: float) -> Vector3:
		var s := u * 2.0 - 1.0
		var wide := lerpf(0.034, 0.105, smoothstep(0.0, 0.5, w)) * (1.0 - 0.28 * pow(w, 6.0))
		var end := w * blade * (1.0 - gone * maxf(s, 0.0) * w)
		return neck + z * end + x * s * wide
	for side: float in [-1.0, 1.0]:
		J.sheet(tm, 6, 8, mat, y * side, Vector2(0.2, blade), func(u: float, w: float) -> Vector3:
			var s := absf(u * 2.0 - 1.0)
			return at.call(u, w) + y * side * (0.005 + 0.020 * (1.0 - s * s) * (1.0 - 0.6 * w)))


## The east's fence: ship's ribs for posts, leaning as they were set, and whatever long wood the yard threw out for rails: oars, spars,
## a strake with its nail holes. pts: [Vector2...] in the world.
static func rib_fence(tm: TownMesh, h: Callable, pts: Array, seed_value: int, collide := true) -> void:
	var r := J.dice(seed_value)
	var posts := _walk(pts, 2.5, r)
	var feet := []
	for k in posts.size():
		var p: Vector2 = posts[k]
		var to: Vector2 = posts[mini(k + 1, posts.size() - 1)] - posts[maxi(k - 1, 0)]
		var along := Vector3(to.x, 0, to.y).normalized()
		var out := along.cross(Vector3.UP) * (1.0 if r.randf() < 0.85 else -1.0)
		var at := Kit.on(h, p.x, p.y)
		var tall := r.randf_range(1.20, 1.62)
		var bow := r.randf_range(0.14, 0.30)
		# a rib grows away from the keel and comes back in at the rail
		var rib := [at - Vector3(0, 0.38, 0), at + out * bow * 0.75 + Vector3(0, tall * 0.35, 0), at + out * bow + along * r.randfn(0, 0.05) + Vector3(0, tall * 0.7, 0), at + out * bow * 0.55 + along * r.randfn(0, 0.08) + Vector3(0, tall, 0)]
		Kit.limb(tm, rib, r.randf_range(0.080, 0.100), r.randf_range(0.050, 0.064), "timber_old", seed_value + k * 5, 11, r.randf_range(0.10, 0.17), 0.5, 0.25, 0.30)
		feet.append([at, out * bow])
	for k in posts.size() - 1:
		var a: Vector3 = feet[k][0]
		var b: Vector3 = feet[k + 1][0]
		var along := (b - a).normalized()
		if collide:
			_solid(tm, a, b, 1.15)
		for row in 2:
			var y := 0.42 + row * 0.46 + r.randfn(0, 0.045)
			var s := 0.75 if row == 0 else 1.0
			var on_a: Vector3 = a + (feet[k][1] as Vector3) * s + Vector3(0, y, 0)
			var on_b: Vector3 = b + (feet[k + 1][1] as Vector3) * s + Vector3(0, y + r.randfn(0, 0.05), 0)
			var side := along.cross(Vector3.UP) * (0.075 if (k + row) % 2 else -0.075)
			var over := along * r.randf_range(0.12, 0.34)
			var kind := r.randf()
			if kind < 0.09 and row == 1:      # this one has come down at one end
				on_b.y = b.y + 0.07
			if kind < 0.34:
				oar(tm, on_a + side - over, on_b + side + over * 1.3, seed_value + 400 + k * 2 + row, along.cross(Vector3.UP), ["", "", "", "weathered_red"][r.randi() % 4])
			elif kind < 0.78:
				Kit.limb(tm, [on_a + side - over, on_a.lerp(on_b, 0.5) + side - Vector3(0, r.randf_range(0.0, 0.05), 0), on_b + side + over], r.randf_range(0.036, 0.05), r.randf_range(0.028, 0.038), "timber_old", seed_value + 400 + k * 2 + row, 7, 0.08, 0.2)
			else:
				J.beam(tm, on_a + side - over, on_b + side + over, r.randf_range(0.13, 0.19), 0.032, "timber_old", seed_value + 400 + k * 2 + row, {"arris": 0.008, "up": along.cross(Vector3.UP), "bow": Vector3(0, -0.03, 0)})
			if k > 0 or row == 1:
				Stall.lash(tm, on_a + side * 0.5, Vector3.UP, 0.088, r, 3, 0.010, false)


## Hurdles: rods woven in and out of stakes, sagging, a rod sprung loose here and there.
static func wattle_fence(tm: TownMesh, h: Callable, pts: Array, seed_value: int, high := 0.95, collide := true) -> void:
	var r := J.dice(seed_value)
	var posts := _walk(pts, 1.9, r)
	for k in posts.size() - 1:
		var a := Kit.on(h, posts[k].x, posts[k].y)
		var b := Kit.on(h, posts[k + 1].x, posts[k + 1].y)
		var d := b - a
		var tall := high * r.randf_range(0.82, 1.06)
		tm.push(Transform3D(Basis(Vector3.UP, atan2(-d.z, d.x)) * Basis(Vector3.RIGHT, r.randfn(0, 0.07)) * Basis(Vector3.BACK, atan2(d.y, Vector2(d.x, d.z).length())), (a + b) * 0.5))
		_hurdle(tm, d.length() + 0.06, tall, r)
		tm.pop()
		if collide:
			_solid(tm, a, b, 0.95)


## Dry wall, knee to hip high, of whatever the plough has turned up: the big ones at the foot, gaps, a stretch that has come down.
static func stone_fence(tm: TownMesh, h: Callable, pts: Array, seed_value: int) -> void:
	var r := J.dice(seed_value)
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var long := a.distance_to(b)
		if long < 0.4:
			continue
		var turn := -rad_to_deg((b - a).angle())
		var side := (b - a).normalized().orthogonal()
		var slip := r.randf() * long if long > 5.0 else -9.0      # here it gave way
		var y := -0.03      # (from the ground up, every course the height of its own stones)
		for row in 4:
			var high: float = [0.27, 0.22, 0.18, 0.15][row]
			var x := [0.0, -0.21, -0.08, -0.27][row] as float
			while x < long:
				var w := r.randf_range(0.28, 0.46) if r.randf() < 0.55 else r.randf_range(0.46, 0.80 - 0.08 * row)
				var t := clampf((x + w * 0.5) / long, 0.0, 1.0)
				x += w
				var low := smoothstep(1.3, 0.2, absf(t * long - slip))
				if float(row) > 3.4 - 2.8 * low:
					continue
				var p := a.lerp(b, t) + side * r.randfn(0, 0.014)
				Stones.block(tm, Kit.on(h, p.x, p.y, y + high * 0.5 + r.randfn(0, 0.006)), Vector3(w * 1.03, high * r.randf_range(1.02, 1.14), 0.50 - row * 0.05 + r.randf_range(-0.03, 0.05)),
					"wallstone_low" if row == 0 and r.randf() < 0.7 else ["wallstone", "wallstone_dark", "wallstone", "wallstone_dark", "wallstone_pale"][r.randi() % 5] as String, Vector3(r.randfn(0, 2.0 + 5.0 * low), turn + r.randfn(0, 3.0), r.randfn(0, 2.0 + 5.0 * low)), 4, 0.13)
			y += high
		var x := 0.06      # the cope: flat stones on edge, leaning on each other like books, and where a few are gone the rest have fallen over
		var lean := r.randf_range(8.0, 16.0) * (1.0 if r.randf() < 0.5 else -1.0)
		while x < long - 0.05:
			var thick := r.randf_range(0.09, 0.17)
			var t := (x + thick * 0.5) / long
			x += thick * 1.06
			if absf(t * long - slip) < 1.25 or r.randf() < 0.05:
				x += r.randf_range(0.0, 0.12)
				continue
			var p := a.lerp(b, t) + side * r.randfn(0, 0.012)
			var tall := r.randf_range(0.20, 0.30)
			Stones.block(tm, Kit.on(h, p.x, p.y, y + tall * 0.42), Vector3(thick, tall, r.randf_range(0.34, 0.44)), ["wallstone_top", "wallstone", "wallstone_dark"][r.randi() % 3], Vector3(r.randfn(0, 3.0), turn + r.randfn(0, 4.0), lean + r.randfn(0, 4.0)), 3, 0.16)
		for q in 7 if slip > 0.0 else 0:
			var s := r.randf_range(0.18, 0.42)
			var p := a.lerp(b, clampf((slip + r.randfn(0, 0.6)) / long, 0.0, 1.0)) + side * (r.randf_range(0.35, 1.0) * (1.0 if r.randf() < 0.7 else -1.0))
			Stones.block(tm, Kit.on(h, p.x, p.y, s * 0.10), Vector3(s, s * 0.6, s * 0.8), "boulder", Vector3(r.randfn(0, 14), r.randf() * 180.0, r.randfn(0, 14)), 3, 0.2)
		var n := ceili(long / 3.0)
		for q in n:
			_solid(tm, Kit.on(h, a.lerp(b, float(q) / n).x, a.lerp(b, float(q) / n).y), Kit.on(h, a.lerp(b, (q + 1.0) / n).x, a.lerp(b, (q + 1.0) / n).y), 0.85, 0.42)


## Oars set in the ground blade up, as they stand in a boat-house, with old hawsers run from one to the next and cork floats left on them.
static func oar_fence(tm: TownMesh, h: Callable, pts: Array, seed_value: int) -> void:
	var r := J.dice(seed_value)
	var posts := _walk(pts, 2.3, r)
	var was := []
	for k in posts.size():
		var at := Kit.on(h, posts[k].x, posts[k].y)
		var to: Vector2 = posts[mini(k + 1, posts.size() - 1)] - posts[maxi(k - 1, 0)]
		var along := Vector3(to.x, 0, to.y).normalized()
		var tip := Vector3(r.randfn(0, 0.13), r.randf_range(1.45, 2.15), r.randfn(0, 0.13))
		if k % 5 == 3:      # a stout stake, where the oars ran out
			Kit.limb(tm, [at - Vector3(0, 0.35, 0), at + tip * 0.35, at + tip * 0.66], 0.062, 0.046, "timber_old", seed_value + k * 3, 9, 0.16, 0.4)
		else:
			oar(tm, at - Vector3(0, 0.30, 0), at + tip, seed_value + k * 3, along.cross(Vector3.UP), ["", "weathered_red", "", "", ""][r.randi() % 5])
		var on := [0.34, 0.68, 1.02].map(func(y: float) -> Vector3: return at + tip * (y / tip.y) + Vector3(0, r.randfn(0, 0.03), 0))
		if k > 0:
			_solid(tm, Kit.on(h, posts[k - 1].x, posts[k - 1].y), at, 1.1)
			for row in 3:
				if row == 1 and r.randf() < 0.10:
					continue      # parted
				var line := Kit.rope(tm, was[row], on[row], r.randf_range(0.03, 0.12), 0.013, "rope", 7)
				if row == 2 and r.randf() < 0.55:
					var p: Vector3 = line[r.randi_range(2, line.size() - 3)]
					J.turned(tm, p - Vector3(0, 0.05, 0), [Vector2(0.018, -0.075), Vector2(0.052, -0.055), Vector2(0.062, 0.0), Vector2(0.050, 0.055), Vector2(0.018, 0.075)], 9, "timber_old")
		for row in 3:
			Stall.lash(tm, on[row], tip.normalized(), 0.046, r, 3, 0.010, false)
		was = on


## What the scythe never reaches: dock, nettles and long grass against a fence.
static func weeds(tm: TownMesh, h: Callable, pts: Array, seed_value: int, tint: Color) -> void:
	var r := J.dice(seed_value)
	var drift := r.randf() * 50.0
	for k in pts.size() - 1:
		var a: Vector2 = pts[k]
		var b: Vector2 = pts[k + 1]
		var side := (b - a).normalized().orthogonal()
		for q in int(a.distance_to(b) * 4.5):
			var t := r.randf()
			var x := drift + k * 7.0 + t * a.distance_to(b)
			if sin(x * 0.9) + 0.6 * sin(x * 2.3) + r.randfn(0, 0.5) < 0.1:      # in beds, with gaps a boot has made
				continue
			var p := a.lerp(b, t) + side * r.randfn(0.0, 0.26)
			tm.herb(["tussock", "meadow", "nettle", "dock", "meadow", "tussock", "spikes"][r.randi() % 7], Kit.on(h, p.x, p.y, -0.03), r.randf_range(0.7, 1.6), r.randf() * TAU, tint)


static func _hurdle(tm: TownMesh, w: float, tall: float, r: RandomNumberGenerator) -> void:
	var stakes := maxi(roundi(w / 0.34), 3)
	for k in stakes + 1:
		var x := lerpf(-w * 0.5, w * 0.5, float(k) / stakes) + r.randfn(0, 0.02)
		var top := tall + r.randf_range(0.04, 0.26)
		Kit.limb(tm, [Vector3(x, -0.25, 0), Vector3(x + r.randfn(0, 0.012), tall * 0.5, 0), Vector3(x + r.randfn(0, 0.03), top, r.randfn(0, 0.02))], 0.023, 0.016, "timber_old", r.randi() % 9000, 5, 0.1, 0.1)
	var y := 0.05
	var row := 0
	var sag := r.randf_range(0.02, 0.09)
	while y < tall:
		var pts := []
		var rad := []
		var thick := r.randf_range(0.013, 0.022)
		var from := 0
		var to := stakes * 2
		if r.randf() < 0.10:      # a short one, its end sprung out
			to = r.randi_range(3, stakes * 2)
		for i in range(from, to + 1):
			var t := float(i) / (stakes * 2)
			var side := (1.0 if (i / 2 + row) % 2 else -1.0) if i % 2 == 0 else 0.0
			pts.append(Vector3(lerpf(-w * 0.5 - 0.05, w * 0.5 + 0.05, t), y - sag * sin(t * PI) * y / tall + r.randfn(0, 0.006), side * 0.034))
			rad.append(thick * lerpf(1.1, 0.75, t if row % 2 else 1.0 - t))
		tm.tube(pts, rad, ["timber_old", "timber_fresh", "timber_old", "bark"][r.randi() % 4], 5)
		y += thick * 1.75 + r.randf_range(0.002, 0.012)
		row += 1


## A gate hung between two stout posts, half open or shut. swing: degrees.
static func gate(tm: TownMesh, h: Callable, at: Vector2, yaw: float, seed_value: int, wide := 2.3, swing := 0.0) -> void:
	var r := J.dice(seed_value)
	tm.push_at(Kit.on(h, at.x, at.y), yaw)
	for s: float in [-1.0, 1.0]:
		var x := s * (wide * 0.5 + 0.10)
		Kit.limb(tm, [Vector3(x, -0.5, 0), Vector3(x + r.randfn(0, 0.02), 0.8, 0), Vector3(x + r.randfn(0, 0.05), r.randf_range(1.5, 1.85), r.randfn(0, 0.04))], 0.115, 0.09, "timber_old", seed_value + int(s) + 2, 10, 0.07, 0.25)
		tm.add_shape(TownMesh.cyl_shape(0.13, 1.6), Transform3D(Basis(), Vector3(x, 0.8, 0)), "timber")
	for y: float in [0.56, 1.20]:      # the irons go round the post; the gate turns in them
		W._hoop(tm, Vector3(-wide * 0.5 - 0.10, y - 0.03, 0), 0.126, 0.05, "iron_rust", 14)
	tm.push_at(Vector3(-wide * 0.5 + 0.02, 0, 0), swing)
	var l := wide - 0.06
	for y: float in [0.22, 0.56, 0.92, 1.22]:
		J.beam(tm, Vector3(0.02, y + r.randfn(0, 0.012), 0), Vector3(l, y - 0.035 + r.randfn(0, 0.02), 0), 0.115, 0.035, "timber_old", seed_value + int(y * 50.0), {"arris": 0.008, "up": Vector3.BACK})
	for x: float in [0.06, l * 0.5, l - 0.05]:
		J.beam(tm, Vector3(x, 0.10, 0.034), Vector3(x, 1.34 + r.randfn(0, 0.03), 0.034), 0.10, 0.036, "timber_old", seed_value + int(x * 9.0) + 80, {"arris": 0.008, "up": Vector3.BACK})
	J.beam(tm, Vector3(0.10, 0.2, -0.034), Vector3(l - 0.1, 1.2, -0.034), 0.10, 0.034, "timber_old", seed_value + 91, {"arris": 0.008, "up": Vector3.BACK})
	for y: float in [0.56, 1.20]:
		tm.box(Vector3(0.14, y, 0.022), Vector3(0.40, 0.045, 0.012), "iron_rust", Vector3.ZERO, false)
	W._hoop(tm, Vector3(l + 0.05, 1.18, 0), 0.10, 0.028, "rope", 12)
	tm.add_shape(TownMesh.box_shape(Vector3(l, 1.25, 0.12)), Transform3D(Basis(), Vector3(l * 0.5, 0.7, 0)), "timber")
	tm.pop()
	tm.pop()


# ---------------------------------------------------------------- what stands about

## A rick: straw built up round a pole, its shoulders rained smooth, its foot pulled out by whoever was hungry, roped down.
static func rick(tm: TownMesh, at: Vector3, s: float, seed_value: int, mat := "straw_old") -> Vector3:      # -> the top of its pole. mat "reed_mauve": of flag reeds
	var reeds := mat == "reed_mauve"
	var pale := "reed_grey" if reeds else "straw"
	var r := J.dice(seed_value)
	tm.push_at(at, r.randf() * 360.0)
	var ph := r.randf() * TAU
	var tall := 2.35 * s
	var bite := r.randf() * TAU
	var at_ := func(a: float, t: float) -> Vector3:
		var prof := lerpf(0.90, 1.08, smoothstep(0.0, 0.36, t)) * (1.0 - 0.94 * pow(smoothstep(0.30, 1.06, t), 0.92) - 0.06 * smoothstep(0.9, 1.0, t))      # broad shoulders, then up to the pole
		var rad := 1.18 * s * prof * (1.0 + 0.05 * sin(a * 3.0 + ph) + 0.03 * sin(a * 7.0 + ph * 2.0 + t * 5.0))
		rad *= 1.0 - 0.30 * exp(-pow(angle_difference(a, bite) / 0.55, 2.0)) * smoothstep(0.55, 0.2, t)      # eaten into on one side
		rad *= 1.0 + 0.035 * sin(a * 2.0 + t * 9.0 + ph) * (1.0 - t)
		return Vector3(cos(a) * rad + 0.10 * t * t * s, t * tall - 0.04, sin(a) * rad)
	_shell(tm, at_, 30, 18, "hand_reed" if reeds else "hand_straw", Vector2(7.0 * s, 2.4 * s), Vector3(0, tall * 0.45, 0))
	for k in int(1900 * s):      # the straw itself, combed down by the rain: wisp upon wisp
		var a := r.randf() * TAU
		var t := lerpf(0.10, 0.99, pow(r.randf(), 1.35))
		var a2 := a + r.randfn(0, 0.07)
		var t2 := maxf(t - r.randf_range(0.10, 0.24), -0.02)
		var p: Vector3 = at_.call(a, t)
		var q: Vector3 = at_.call(a2, t2)
		var out := Vector3(cos(a), 0.35, sin(a))
		tm.tube([p - out * 0.035, p.lerp(q, 0.55) + out * r.randf_range(0.02, 0.065), q + out * r.randf_range(0.01, 0.13)], [0.003, r.randf_range(0.011, 0.023), 0.003], [pale, mat, mat, "reed_brown" if reeds else "wood", mat][r.randi() % 5], 3, true)
	for ring in 3:      # laid in three courses, each hanging over the next like a shaggy coat
		for k in int(150 * s):
			var a := TAU * k / (150.0 * s) + r.randfn(0, 0.03)
			var t: float = [0.13, 0.42, 0.68][ring] + r.randfn(0, 0.025)
			var p: Vector3 = at_.call(a, t)
			var out := Vector3(cos(a), 0.0, sin(a))
			var l := r.randf_range(0.20, 0.42) * s
			tm.tube([p - out * 0.02, p + out * r.randf_range(0.05, 0.09) - Vector3(0, l * 0.4, 0), p + out * r.randf_range(0.05, 0.15) - Vector3(0, minf(l, p.y + 0.02), 0)], [0.016, 0.020, 0.003], pale if r.randf() < 0.35 else mat, 3)
	for k in int(60 * s):      # loose stalks standing off it, and a skirt of them on the ground
		var a := r.randf() * TAU
		var t := pow(r.randf(), 1.6) * 0.96
		var p: Vector3 = at_.call(a, t)
		var out := Vector3(cos(a), 0, sin(a))
		var l := r.randf_range(0.16, 0.42) * s
		var d := (out * r.randf_range(0.4, 1.0) + Vector3(r.randfn(0, 0.4), r.randf_range(-1.0, 0.25), r.randfn(0, 0.4))).normalized()
		tm.tube([p - out * 0.04, p + d * l * 0.55, p + d * l + Vector3(0, -0.10 * l, 0)], [0.010, 0.008, 0.004], pale if r.randf() < 0.45 else mat, 3)
	for k in int(70 * s):
		var a := r.randf() * TAU
		var p := Vector3(cos(a), 0, sin(a)) * (1.05 + absf(r.randfn(0, 0.35))) * s + Vector3(0, 0.015 + 0.03 * r.randf(), 0)
		var b := r.randf() * TAU
		tm.tube([p, p + Vector3(cos(b), 0.08, sin(b)) * r.randf_range(0.1, 0.2), p + Vector3(cos(b), 0.0, sin(b)) * r.randf_range(0.24, 0.4)], [0.008, 0.008, 0.004], pale if r.randf() < 0.5 else mat, 3)
	Kit.limb(tm, [Vector3(0.06 * s, tall * 0.7, 0), Vector3(0.09 * s, tall, 0), Vector3(0.14 * s, tall + 0.55, 0.03)], 0.045, 0.03, "timber_old", seed_value + 3, 7, 0.08, 0.1)
	for k in 3:      # ropes over its shoulders, a stone at either end of each
		var a := ph + k * 1.05
		var line := []
		for q in 15:
			var t := q / 14.0 * 2.0 - 1.0
			var high := 0.90 * (1.0 - t * t * 0.62)
			line.append((at_.call(a + (0.0 if t > 0.0 else PI), high) as Vector3) * Vector3(1.025, 1.0, 1.025) + Vector3(0, 0.02, 0))
		tm.tube(line, line.map(func(_p: Vector3) -> float: return 0.014), "rope", 5)
		for e: Vector3 in [line[0], line[-1]]:
			Kit.rope(tm, e, e - Vector3(0, 0.34, 0), 0.0, 0.012, "rope", 2)
			Stones.block(tm, e - Vector3(0, 0.46, 0), Vector3(r.randf_range(0.19, 0.25), r.randf_range(0.20, 0.27), 0.18), "ballast_cut", Vector3(r.randfn(0, 22), r.randf() * 90.0, r.randfn(0, 30)), 5, 0.42)
			W._hoop(tm, e - Vector3(0, 0.48, 0), 0.135, 0.02, "rope", 10)
	tm.add_shape(TownMesh.cyl_shape(1.05 * s, tall * 0.9), Transform3D(Basis(), Vector3(0, tall * 0.45, 0)), "straw")
	if reeds:      # rags of their flags still on them
		for q in int(150 * s):
			var a := r.randf() * TAU
			var t := r.randf_range(0.06, 0.9)
			var p: Vector3 = at_.call(a, t)
			var out := Vector3(cos(a), 0, sin(a))
			var along := Vector3(-out.z, 0, out.x) * r.randf_range(0.014, 0.034)
			var l := r.randf_range(0.16, 0.34)
			var w0 := p + out * 0.05
			var w1 := w0 + out * r.randf_range(0.02, 0.07) - Vector3(0, l * 0.55, 0) + along * r.randfn(0, 0.6)
			var w2 := w1 + out * r.randf_range(0.0, 0.05) - Vector3(0, l * 0.5, 0)
			var dye: String = ["reed_grey", "reed_mauve", "cloth_deep_wine", "reed_brown"][r.randi() % 4]
			for face: float in [1.0, -1.0]:
				var n := [out * face, out * face, out * face, out * face]
				var quad := [w0 - along, w0 + along, w1 + along * 0.9, w1 - along * 0.8] if face > 0.0 else [w1 - along * 0.8, w1 + along * 0.9, w0 + along, w0 - along]
				tm.quad(quad[0], quad[1], quad[2], quad[3], dye, [], n)
				tm.tri(w1 - along * 0.8 if face > 0.0 else w1 + along * 0.9, w1 + along * 0.9 if face > 0.0 else w1 - along * 0.8, w2 + along * 0.3, dye, [], [out * face, out * face, out * face])
	var tip := Vector3(0.128 * s, tall + 0.44, 0.024)
	W._bound(tm, tip, 0.036, 4, "rope", 0.013)
	tip = tm.xf * tip
	tm.pop()
	return tm.xf.affine_inverse() * tip


## A closed round skin: at_.call(angle, 0..1) -> Vector3.
static func _shell(tm: TownMesh, at_: Callable, nu: int, nv: int, mat: String, uv: Vector2, heart: Vector3) -> void:
	var nrm := func(a: float, t: float) -> Vector3:
		var p: Vector3 = at_.call(a, t)
		var d: Vector3 = ((at_.call(a + 0.06, t) as Vector3) - (at_.call(a - 0.06, t) as Vector3)).cross((at_.call(a, minf(t + 0.03, 1.0)) as Vector3) - (at_.call(a, maxf(t - 0.03, 0.0)) as Vector3))
		if d.length() < 1e-8:
			return (p - heart).normalized()
		return d.normalized() * (1.0 if d.dot(p - heart) > 0.0 else -1.0)
	for j in nv:
		for i in nu:
			var e := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]
			var p := e.map(func(q: Array) -> Vector3: return at_.call(TAU * (q[0] % nu) / nu, float(q[1]) / nv))
			var n := e.map(func(q: Array) -> Vector3: return nrm.call(TAU * (q[0] % nu) / nu, float(q[1]) / nv))
			tm.quad(p[0], p[1], p[2], p[3], mat, e.map(func(q: Array) -> Vector2: return Vector2(uv.x * q[0] / nu, -0.02 - uv.y * q[1] / nv)), n)


## A farm cart on two wheels, tipped on its shafts. load: func(tm, r) drawing into the bed (x -0.95..0.95, y 0.76 its floor, z -0.5..0.5).
static func cart(tm: TownMesh, at: Vector3, yaw: float, seed_value: int, load := Callable(), tip := 8.0) -> void:
	var r := J.dice(seed_value)
	tm.push_at(at, yaw)
	tm.push(Transform3D(Basis(Vector3.BACK, deg_to_rad(-tip)), Vector3(0, 0.56, 0)))
	tm.push_at(Vector3(0, -0.56, 0))
	for s: float in [-1.0, 1.0]:
		Stall.wheel(tm, Vector3(0, 0.56, s * 0.76), 0.58, r, 72, "tyre_rust")
		var was := tm.aged
		tm.aged = {}      # (old wood wanders: six bent pieces would not meet)
		for k in 6:      # its rim: six bent pieces, butted together under the tyre
			var felloe := PackedVector3Array()
			for q in 17:
				var a := TAU * (k + 0.004 + 0.992 * q / 16.0) / 6.0 + 0.2 * s
				felloe.append(Vector3(cos(a) * 0.536, 0.56 + sin(a) * 0.536, s * 0.76))
			J.sweep(tm, felloe, 0.072, 0.066, "weathered" if k % 3 else "weathered_dark", seed_value + 60 + k + int(s) * 7, {"arris": 0.006, "rough": 0.0007, "up": Vector3.BACK})
		tm.aged = was
		J.beam(tm, Vector3(-1.05, 0.66, s * 0.42), Vector3(2.35, 0.70, s * 0.36), 0.085, 0.10, "timber_old", seed_value + int(s), {"arris": 0.016, "taper": 0.7})
		for k in 2:
			if k == 1 and s > 0.0 and seed_value % 3 == 0:
				continue      # a board gone
			J.beam(tm, Vector3(-1.0, 0.90 + k * 0.20, s * (0.55 + k * 0.045)), Vector3(0.95, 0.90 + k * 0.20 + r.randfn(0, 0.02), s * (0.55 + k * 0.045)), 0.18, 0.03, "timber_old", seed_value + 10 + k + int(s) * 3, {"arris": 0.007, "up": Vector3.BACK})
		for x: float in [-0.92, 0.0, 0.88]:
			J.beam(tm, Vector3(x, 0.62, s * 0.52), Vector3(x + r.randfn(0, 0.02), 1.26 + r.randfn(0, 0.05), s * 0.66), 0.055, 0.045, "timber_old", seed_value + 20 + int(x * 9.0) + int(s), {"arris": 0.01})
	Kit.limb(tm, [Vector3(1.72, 0.66, 0.33), Vector3(1.78, 0.30, 0.36), Vector3(1.90, -0.32, 0.40)], 0.034, 0.026, "timber_old", seed_value + 31, 8, 0.10, 0.2)      # a forked stick under one shaft
	J.beam(tm, Vector3(0, 0.56, -0.72), Vector3(0, 0.56, 0.72), 0.10, 0.10, "timber_old", seed_value + 30, {"arris": 0.016})
	for k in 6:
		J.beam(tm, Vector3(-1.02 + r.randfn(0, 0.02), 0.735, -0.44 + k * 0.176), Vector3(0.96 + r.randfn(0, 0.03), 0.735, -0.44 + k * 0.176), 0.168, 0.03, "timber_old", seed_value + 40 + k, {"arris": 0.007, "up": Vector3.UP})
	J.beam(tm, Vector3(-1.02, 0.93, -0.52), Vector3(-1.02, 0.93, 0.52), 0.24, 0.03, "timber_old", seed_value + 50, {"arris": 0.007, "up": Vector3.RIGHT})
	if load.is_valid():
		load.call(tm, r)
	tm.pop()
	tm.pop()
	tm.add_shape(TownMesh.box_shape(Vector3(2.1, 1.25, 1.5)), Transform3D(Basis(), Vector3(0, 0.62, 0)), "timber")
	tm.pop()


## The plough, left where the last furrow ended: a bent beam, one share shod with iron, two stilts worn by hands.
static func plough(tm: TownMesh, at: Vector3, yaw: float, seed_value: int) -> void:
	tm.push_at(at, yaw)
	Kit.limb(tm, [Vector3(-0.55, 0.16, 0), Vector3(-0.15, 0.52, 0), Vector3(0.7, 0.60, 0), Vector3(1.9, 0.34, 0.03)], 0.075, 0.05, "timber_old", seed_value, 9, 0.07, 0.15)
	J.beam(tm, Vector3(-0.75, 0.10, 0), Vector3(0.30, 0.0, 0), 0.10, 0.13, "timber_old", seed_value + 1, {"arris": 0.02})
	J.beam(tm, Vector3(-0.02, 0.0, 0), Vector3(0.10, 0.60, 0), 0.10, 0.05, "timber_old", seed_value + 2, {"arris": 0.012})
	for s: float in [-1.0, 1.0]:
		Kit.limb(tm, [Vector3(-0.50, 0.12, s * 0.05), Vector3(-0.95, 0.55, s * 0.17), Vector3(-1.45, 0.92, s * 0.27), Vector3(-1.62, 0.95, s * 0.28)], 0.036, 0.027, "timber_old", seed_value + 4 + int(s), 8, 0.06, 0.1)
	J.beam(tm, Vector3(-0.98, 0.56, -0.18), Vector3(-0.98, 0.56, 0.18), 0.04, 0.04, "timber_old", seed_value + 6, {"arris": 0.01})
	var a := Vector3(0.62, -0.05, 0)      # the share, and the board that turns the earth over
	for s: float in [-1.0, 1.0]:
		tm.tri(a, Vector3(0.05, 0.16, 0), Vector3(0.0, -0.04, s * 0.13), "iron", [], [Vector3(0.1, 0.4, s), Vector3(0.1, 0.4, s), Vector3(0.1, 0.4, s)])
	J.sheet(tm, 8, 5, "timber_old", Vector3(0.2, 0.3, 1.0), Vector2(0.9, 0.3), func(u: float, v: float) -> Vector3:
		return Vector3(0.32 - u * 0.95, 0.0 + v * 0.30 + 0.05 * u, 0.05 + u * u * 0.34 + 0.10 * u * sin(v * 2.6)), true)
	tm.tube([Vector3(0.42, 0.62, 0), Vector3(0.44, 0.1, 0)], [0.02, 0.012], "iron", 6)
	W._bound(tm, Vector3(0.43, 0.56, 0), 0.075, 3, "rope", 0.011)
	tm.add_shape(TownMesh.box_shape(Vector3(2.2, 0.6, 0.4)), Transform3D(Basis(), Vector3(0.1, 0.3, 0)), "timber")
	tm.pop()


## A trough hewn out of one trunk, on two stones, with water or feed in it.
static func trough(tm: TownMesh, at: Vector3, yaw: float, long: float, seed_value: int, fill := "water") -> void:
	var r := J.dice(seed_value)
	tm.push_at(at, yaw)
	for s: float in [-1.0, 1.0]:
		Stones.block(tm, Vector3(s * long * 0.32, 0.07, 0), Vector3(0.36, 0.26, 0.52), "boulder", Vector3(0, r.randf() * 30.0, 0), 4, 0.15)
	var half := long * 0.5
	var sec := func(a: float, x: float, inner: bool) -> Vector3:      # a from 0 (one rim) over the bottom to 1 (the other)
		var q := PI * a
		var rad := (0.165 if inner else 0.235) * (1.0 + 0.05 * sin(x * 4.0 + seed_value) + 0.03 * sin(q * 5.0 + x * 7.0))
		return Vector3(x, 0.45 - sin(q) * rad * (0.92 if inner else 1.05) + 0.012 * sin(x * 9.0 + a * 3.0), cos(q) * rad * 1.08)
	for inner: bool in [false, true]:
		var l := half - (0.11 if inner else 0.0)
		for i in 12:
			for j in 10:
				var p := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]].map(func(e: Array) -> Vector3: return sec.call(e[1] / 10.0, lerpf(-l, l, e[0] / 12.0), inner))
				var n := p.map(func(v: Vector3) -> Vector3: return (Vector3(0, 0.45 - v.y, -v.z) if inner else Vector3(0, v.y - 0.45, v.z)).normalized())
				tm.quad(p[0], p[1], p[2], p[3], "wood_dark", [], n)
	for s: float in [-1.0, 1.0]:
		for i in 12:      # its rim
			var x0 := lerpf(-half, half, i / 12.0)
			var x1 := lerpf(-half, half, (i + 1) / 12.0)
			var a := 0.0 if s > 0.0 else 1.0
			tm.quad(sec.call(a, x0, false), sec.call(a, x1, false), sec.call(a, x1, true), sec.call(a, x0, true), "wood_dark", [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
		for j in 10:      # its ends, sawn
			var o := Vector3(s, 0, 0)
			tm.tri(sec.call(j / 10.0, s * half, false), sec.call((j + 1) / 10.0, s * half, false), Vector3(s * half, 0.45, 0), "wood_dark", [], [o, o, o])
			tm.tri(sec.call(j / 10.0, s * (half - 0.11), true), sec.call((j + 1) / 10.0, s * (half - 0.11), true), Vector3(s * (half - 0.11), 0.45, 0), "wood_dark", [], [-o, -o, -o])
		tm.quad(Vector3(s * half, 0.45, -0.25), Vector3(s * half, 0.45, 0.25), Vector3(s * (half - 0.11), 0.45, 0.18), Vector3(s * (half - 0.11), 0.45, -0.18), "wood_dark", [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	var top := 0.385
	tm.quad(Vector3(-half + 0.11, top, -0.165), Vector3(half - 0.11, top, -0.165), Vector3(half - 0.11, top, 0.165), Vector3(-half + 0.11, top, 0.165), "water" if fill == "water" else fill, [], [Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP])
	tm.add_shape(TownMesh.box_shape(Vector3(long, 0.5, 0.5)), Transform3D(Basis(), Vector3(0, 0.25, 0)), "timber")
	tm.pop()


## Straw skeps on a plank, each coiled by hand, a cracked pot over one of them against the rain.
static func skeps(tm: TownMesh, at: Vector3, yaw: float, n: int, seed_value: int) -> void:
	var r := J.dice(seed_value)
	tm.push_at(at, yaw)
	var had := {}
	for key: String in ["hand_straw", "hand_straw_new"]:
		had[key] = (tm._surf(key)["uv"] as PackedVector2Array).size()
	var long := n * 0.62 + 0.2
	for s: float in [-1.0, 1.0]:
		for q in 2:
			Stones.block(tm, Vector3(s * long * 0.36, 0.09 + q * 0.17, 0), Vector3(0.34 - q * 0.05, 0.19, 0.34), "boulder", Vector3(0, r.randf() * 40.0, 0), 4, 0.16)
	for e: Array in [[-0.125, 0.235, -0.50, 0.535, 0.0], [0.118, 0.215, -0.545, 0.48, 0.008]]:      # two old boards of a deck, sagged and split at the ends
		var bow := r.randf_range(0.012, 0.026)
		var was := Vector3.ZERO
		J.sweep(tm, [Vector3(e[2] * long, 0.392 + e[4] + bow, e[0]), Vector3(e[2] * long * 0.4, 0.392 + e[4], e[0] + 0.004), Vector3(e[3] * long * 0.4, 0.390 + e[4], e[0] - 0.004), Vector3(e[3] * long, 0.396 + e[4] + bow * 0.6, e[0])], e[1], 0.062, "timber_old", seed_value + int(e[1] * 1000.0))
	for k in n:
		var wide: float = [0.25, 0.185, 0.225, 0.165, 0.24][(k + seed_value) % 5] * r.randf_range(0.95, 1.06)      # no two woven by the same hand
		var high: float = [0.40, 0.44, 0.31, 0.37, 0.50][(k + seed_value) % 5] * r.randf_range(0.94, 1.06)
		tm.push(Transform3D(Basis.from_euler(Vector3(r.randfn(0, 0.05), r.randfn(0, 0.5), r.randfn(0, 0.07))), Vector3((k - (n - 1) * 0.5) * 0.58 + (0.13 if k >= n - 1 - seed_value % 2 else -0.05) + r.randfn(0, 0.05), 0.425, r.randfn(0, 0.05))))
		var c := Vector3.ZERO
		var dent_at := r.randf() * TAU
		var lining := [Vector2(wide * 0.93, 0.0)]      # behind the coils, or one sees through between them
		for q in range(1, 9):
			lining.append(Vector2(maxf(wide * pow(maxf(1.0 - pow(q / 8.0, 2.6), 0.0), 0.55) * 0.87 - 0.008, 0.0), high * q / 8.0))
		J.turned(tm, c, lining, 14, "hand_straw")
		var y := 0.0
		while y < high:
			var t := y / high
			var rad := wide * pow(maxf(1.0 - pow(t, 2.6), 0.0), 0.55)
			if rad < 0.035:
				break
			var ring := []
			var thick := []
			var slip := Vector3(r.randfn(0, 0.004), 0, r.randfn(0, 0.004))      # no row sits quite on the last
			for q in 19:
				var a := TAU * q / 18.0
				var dent := 1.0 - 0.13 * exp(-pow(wrapf(a - dent_at, -PI, PI) / 0.5, 2.0)) * sin(PI * t) + 0.025 * sin(a * 3.0 + y * 9.0 + dent_at)
				ring.append(c + slip + Vector3(cos(a) * rad * dent, y + 0.020 + 0.010 * sin(a + dent_at) * t + 0.004 * sin(a * 2.0 + y * 40.0), sin(a) * rad * dent))
				thick.append(0.0205 + (0.0045 * sin(a * 7.0 + y * 130.0) if q % 18 else 0.0))
			thick[-1] = thick[0]
			tm.tube(ring, thick, "hand_straw_new" if r.randf() < 0.4 else "hand_straw", 6)
			for q in 9:      # ends of straw that have worked loose
				var a := r.randf() * TAU
				var out := Vector3(cos(a), 0, sin(a))
				var dent := 1.0 - 0.13 * exp(-pow(wrapf(a - dent_at, -PI, PI) / 0.5, 2.0)) * sin(PI * t) + 0.025 * sin(a * 3.0 + y * 9.0 + dent_at)
				var p := c + slip + out * (rad * dent + 0.012) + Vector3(0, y + 0.022 + 0.010 * sin(a + dent_at) * t, 0)
				var tip := p + (out * r.randf_range(0.3, 1.0) + Vector3(-out.z, 0, out.x) * r.randfn(0, 1.0) + Vector3(0, r.randfn(-0.3, 0.5), 0)).normalized() * r.randf_range(0.02, 0.06)
				tm.tube([p, p.lerp(tip, 0.5) + out * 0.006, tip], [0.0022, 0.0018, 0.0008], "hand_straw", 3)
			y += 0.036
		tm.blob(c + Vector3(0, high, 0), Vector3(0.05, 0.045, 0.05), "hand_straw", 8, 5)
		if k % 4 != 1:      # daubed with clay where it leaked, most of it on this one
			for q in 3 if k % 4 == 0 else 1:
				var a := r.randf() * TAU
				var up_ := r.randf_range(0.35, 0.7)
				var rad := wide * pow(1.0 - pow(up_, 2.6), 0.55)
				var s0 := r.randf_range(0.5, 1.0)
				J.sheet(tm, 7, 7, "clay_daub", Vector3(cos(a), 0.2, sin(a)), Vector2(0.2, 0.2), func(u: float, v: float) -> Vector3:
					var g := Vector2(u * 2.0 - 1.0, v * 2.0 - 1.0)
					var d2 := g.length()
					var w := atan2(g.y, g.x)
					g *= (0.8 + 0.2 * sin(w * 3.0 + s0 * 9.0)) / maxf(1.0, d2 / maxf(absf(g.x), absf(g.y)) if d2 > 0.01 else 1.0)
					var b := a + g.x * 0.55 * s0
					var hh := up_ + g.y * 0.22 * s0
					var here := wide * pow(maxf(1.0 - pow(clampf(hh, 0.0, 0.97), 2.6), 0.0), 0.55) + 0.022 - 0.035 * pow(minf(d2, 1.0), 4.0)
					return c + Vector3(cos(b) * here, hh * high, sin(b) * here))
		tm.blob(c + Vector3(0, 0.045, wide - 0.004), Vector3(0.042, 0.032, 0.02), "coal", 8, 4)      # the way in
		if k % 3 == 1:      # a rag against the rain, a stone to hold it
			var fall := []      # down over the top of it and along its side: how far out, how high
			for q in 15:
				var t := 1.0 - q / 14.0
				fall.append(Vector2(wide * pow(maxf(1.0 - pow(t, 2.6), 0.0), 0.55) + 0.030, high * t + 0.038))
			var drape := func(x: float, z: float) -> Vector3:
				var w := atan2(z, x)
				var left := Vector2(x, z).length()
				var at2 := Vector2(0.0, high + 0.046)
				var on := Vector2(1, 0)
				for q in range(1, 15):
					var step_: Vector2 = (fall[q] as Vector2) - at2
					var d := step_.length()
					on = step_ / maxf(d, 0.0001)
					if d >= left:
						break
					left -= d
					at2 = fall[q]
				at2 += on * left
				var loose := smoothstep(0.10, 0.34, Vector2(x, z).length())      # it hangs in folds lower down
				at2.x += loose * (0.016 + 0.020 * sin(w * 7.0 + 1.0) + 0.010 * sin(w * 12.0 + 2.0))
				return c + Vector3(cos(w) * at2.x, maxf(at2.y, 0.01) + 0.006 * sin(w * 3.0), sin(w) * at2.x)
			J.sheet(tm, 22, 22, "hessian", Vector3.UP, Vector2(0.62, 0.62), func(u: float, v: float) -> Vector3:
				var q := Vector2(u - 0.5, v - 0.5) * 0.60
				var hem := maxf(absf(u - 0.5), absf(v - 0.5)) * 2.0
				q *= 1.0 - 0.07 * smoothstep(0.85, 1.0, hem) * (0.5 + 0.5 * sin(atan2(q.y, q.x) * 23.0)) - 0.10 * smoothstep(0.5, 1.0, hem) * (0.5 + 0.5 * sin(atan2(q.y, q.x) * 3.0 + 1.0))
				return drape.call(q.x, q.y), true)
			for q in 34:      # its hem comes apart
				var on_side := r.randf_range(-0.28, 0.28)
				var edge: Vector2 = [Vector2(on_side, 0.285), Vector2(on_side, -0.285), Vector2(0.285, on_side), Vector2(-0.285, on_side)][q % 4]
				var p: Vector3 = drape.call(edge.x, edge.y)
				var p2: Vector3 = drape.call(edge.x * 1.12, edge.y * 1.12)
				tm.tube([p, p2 + Vector3(r.randfn(0, 0.008), 0, r.randfn(0, 0.008))], [0.0022, 0.0012], "hessian", 3)
			tm.blob(c + Vector3(0, high + 0.075, 0), Vector3(0.06, 0.03, 0.05), "boulder", 8, 5)
		tm.pop()
	tm.add_shape(TownMesh.box_shape(Vector3(long, 0.85, 0.45)), Transform3D(Basis(), Vector3(0, 0.42, 0)), "straw")
	for key: String in had:      # whole coils, not handfuls with an end (straw.gdshader cuts off what is past 1, nothing below 0)
		var uv: PackedVector2Array = tm._surf(key)["uv"]
		for q in range(had[key], uv.size()):
			uv[q].y = -0.02 - absf(uv[q].y)
		tm._surf(key)["uv"] = uv
	tm.pop()


## An anchor, most of it in the ground: what holds down whatever is lighter than it should be. `up`: how far its shank stands out.
static func anchor(tm: TownMesh, at: Vector3, yaw: float, s: float, seed_value: int) -> Vector3:
	var r := J.dice(seed_value)
	tm.push_at(at, yaw)
	var heap_by := r.randf() * TAU
	for q in 9:      # stones and sods trodden in where it went down
		var a := heap_by + q * 2.4
		var d := 0.10 + 0.045 * q
		Stones.block(tm, Vector3((0.34 + cos(a) * d * 1.2) * s, 0.02, sin(a) * d * s), Vector3(r.randf_range(0.12, 0.24), r.randf_range(0.10, 0.17), r.randf_range(0.11, 0.2)), "boulder", Vector3(r.randfn(0, 14), r.randf() * 180.0, r.randfn(0, 14)), 4, 0.2)
	tm.pop()
	tm.push_at(at + Vector3(0, 0.19 * s, 0), yaw, Vector3(r.randfn(0, 4.0), 0, 38.0))
	var ring := Vector3(0, 1.10 * s, 0)
	tm.tube([Vector3(0, -0.5 * s, 0), Vector3(0, 0.3 * s, 0), Vector3(0, 1.02 * s, 0)], [0.062 * s, 0.050 * s, 0.040 * s], "iron", 8)
	for side: float in [-1.0, 1.0]:      # one arm in the earth, the other's fluke above it
		var arm := []
		for q in 8:
			var a := lerpf(0.0, 1.25, q / 7.0)
			arm.append(Vector3(side * sin(a) * 0.64 * s, (-0.5 + 0.64 * (1.0 - cos(a))) * s, 0))
		if side > 0.0:
			continue      # this one is down in the earth
		tm.tube(arm, [0.064 * s, 0.064 * s, 0.062 * s, 0.058 * s, 0.052 * s, 0.046 * s, 0.040 * s, 0.014 * s], "iron", 8)
		var tip: Vector3 = arm[6]
		var out := ((arm[7] as Vector3) - (arm[5] as Vector3)).normalized()
		var inward := Vector3(-side * 0.82, 0.57, 0)
		for f: float in [-1.0, 1.0]:      # the palm: a shield of iron, a finger thick
			var rim := [tip + out * 0.21 * s, tip + out * 0.05 * s + Vector3(0, 0, 0.145 * s), tip - out * 0.15 * s + Vector3(0, 0, 0.085 * s), tip - out * 0.15 * s - Vector3(0, 0, 0.085 * s), tip + out * 0.05 * s - Vector3(0, 0, 0.145 * s)]
			for q in 5:
				var n := inward * f
				var w := inward * (0.030 + 0.012 * f) * s
				tm.tri(tip + w + inward * 0.012 * s * f, (rim[q] as Vector3) + w, (rim[(q + 1) % 5] as Vector3) + w, "iron", [], [n, n, n])
	J.beam(tm, Vector3(0, 0.86 * s, -0.55 * s), Vector3(0, 0.86 * s, 0.55 * s), 0.10 * s, 0.11 * s, "timber_old", seed_value, {"arris": 0.016})
	W._flat(tm, ring, Vector3(90, 0, 0), 1.0)
	W._hoop(tm, Vector3(0, -0.015, 0), 0.09 * s, 0.03, "iron", 14)
	tm.pop()
	var world: Vector3 = tm.xf * ring
	tm.add_shape(TownMesh.box_shape(Vector3(0.4, 1.0, 0.8) * s), Transform3D(Basis(), Vector3(0, 0.45 * s, 0)), "iron")
	tm.pop()
	return tm.xf.affine_inverse() * world


## A stout stake driven in aslant, for whoever has no anchor left. -> where the rope goes round it
static func stake(tm: TownMesh, at: Vector3, yaw: float, seed_value: int) -> Vector3:
	var r := J.dice(seed_value)
	var away := Vector3(-1, 0, 0).rotated(Vector3.UP, deg_to_rad(yaw))
	var top := at + away * r.randf_range(0.10, 0.2) + Vector3(0, r.randf_range(0.48, 0.66), 0)
	Kit.limb(tm, [at - away * 0.12 - Vector3(0, 0.4, 0), at.lerp(top, 0.5), top], 0.058, 0.046, "timber_old", seed_value, 10, 0.16, 0.5, 0.2, 0.3)
	var ring := at.lerp(top, 0.62)
	W._bound(tm, ring, 0.060, 4, "rope", 0.014)
	return ring


## What the east has for a scarecrow: the head off some ship's stem on a pole, oars for arms, and the rags of her colours.
static func figurehead(tm: TownMesh, at: Vector3, yaw: float, seed_value: int) -> void:
	var r := J.dice(seed_value)
	tm.push_at(at, yaw, Vector3(r.randfn(0, 3.0), 0, r.randfn(0, 4.0)))
	Kit.limb(tm, [Vector3(0, -0.5, 0), Vector3(0.03, 0.8, 0), Vector3(0, 1.75, 0)], 0.085, 0.07, "timber_old", seed_value, 9, 0.07, 0.2)
	StreetArt._beast_head(tm, Transform3D(Basis(), Vector3(0, 1.72, 0.10)), 0.72, "timber_old", seed_value % 2)
	oar(tm, Vector3(0.25, 1.52, 0.07), Vector3(-1.25, 1.66 + r.randfn(0, 0.1), 0.07), seed_value + 1, Vector3.BACK, "paint_red")
	oar(tm, Vector3(-0.25, 1.44, 0.09), Vector3(1.25, 1.60 + r.randfn(0, 0.1), 0.09), seed_value + 2, Vector3.BACK)
	W._bound(tm, Vector3(0, 1.45, 0.05), 0.12, 5, "rope", 0.012)
	for k in 4:
		var x: float = [-0.95, -0.48, 0.42, 0.90][k] + r.randfn(0, 0.03)
		var drop := r.randf_range(0.5, 0.95)
		var wide := r.randf_range(0.26, 0.40)
		var ph := r.randf() * TAU
		J.cloth(tm, 6, 9, ["cloth_oat", "cloth_rust", "cloth_slate", "cloth_oat"][k], 0, Vector2(wide, drop), func(u: float, v: float) -> Vector3:
			return Vector3(x + (u - 0.5) * wide * (1.0 - 0.3 * v), 1.52 + 0.06 * absf(x) - v * drop * (1.0 - 0.22 * absf(sin(u * 7.0 + ph))), 0.085 + 0.05 * sin(u * 8.0 + ph) * v + 0.16 * v * v), "lrb", 16.0 * k)
	for k in 3:      # bells made of bottle necks, on strings: they talk all night
		var p := Vector3([-1.1, 0.70, 1.08][k], 1.50, 0.08)
		Kit.rope(tm, p, p - Vector3(0, 0.26 + 0.07 * k, 0), 0.0, 0.006, "rope", 2)
		tm.lathe(p - Vector3(0, 0.36 + 0.07 * k, 0), [Vector2(0.045, 0.0), Vector2(0.036, 0.04), Vector2(0.018, 0.085), Vector2(0.012, 0.11)], 9, ["clay", "brass", "glass_green"][k])
	tm.add_shape(TownMesh.cyl_shape(0.16, 2.4), Transform3D(Basis(), Vector3(0, 1.2, 0)), "timber")
	tm.pop()
