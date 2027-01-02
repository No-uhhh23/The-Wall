class_name Rockfall
extends RefCounted
## What has come down from the Wall and lies along its foot: slabs and blocks of its own rock, tall as houses, half
## buried where they struck, and scree fanning out from them, coarser the further it rolled. One look for every
## stretch of the Wall: the slope before the fissure (WallwoodBuilder) and whoever else wants it.
##   var sites := Rockfall.sites(-262.0, 262.0, seed, func(p: Vector2, r: float) -> bool: return <p must stay clear by r>)
##   await Rockfall.build(parent, sites, seed, height)      # height: func(x, z) -> float

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const OutpostRock := preload("res://scripts/outpost/outpost_rock.gd")
const FACE := -294.0       ## the Wall's face stands about here at the ground
const SEE := [420.0, 260.0, 130.0, 60.0]      ## how far each size is drawn

static var _set := {}


## Where the rock stands at x: before the plain face round the fissure, on the great columns (tools/wall/maw.py, mass()).
static func face(x: float) -> float:
	return FACE + 33.0 * beside(x)


## 1 at the fissure, 0 where the plain Wall begins, and in the gully to the crack with the altar (Secrets; maw.py, cleft()).
static func beside(x: float) -> float:
	return (1.0 - smoothstep(92.0, 148.0, absf(x))) * (1.0 - 0.28 * (1.0 - smoothstep(48.0, 100.0, absf(x)))) * smoothstep(7.0, 12.0, absf(x + 95.0))


## Where it came down, about every 20 m: [[place, size 0..1], ...]. Greatest beside the fissure.
static func sites(x0: float, x1: float, seed_value: int, keep_clear: Callable) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	for hero: Vector2 in [Vector2(-53.0, face(53.0) + 3.0), Vector2(57.0, face(57.0) + 3.5), Vector2(-70.0, face(70.0) + 7.0), Vector2(74.0, face(74.0) + 8.0)]:      # the great ones that came out of the fissure
		if hero.x > x0 and hero.x < x1 and not keep_clear.call(hero, 4.0):
			out.append([hero, 1.25 if absf(hero.x) < 60.0 else 0.8])
	for k in 14:      # smaller ones that rolled out of the opening, beside the way in
		var side := -1.0 if k % 2 else 1.0
		var p := Vector2(side * rng.randf_range(17.0, 62.0), rng.randf_range(-258.0, -238.0))
		if p.x > x0 and p.x < x1 and out.all(func(o: Array) -> bool: return (o[0] as Vector2).distance_to(p) > 6.0) and not keep_clear.call(p, 3.0 if k % 3 else 6.5):
			out.append([p, rng.randf_range(0.12, 0.5) if k % 3 else rng.randf_range(0.7, 1.0)])
	var x := x0
	while x < x1:
		var beside := 1.0 - smoothstep(60.0, 110.0, absf(x))
		var size := clampf(rng.randf_range(0.3, 0.8) + 0.4 * beside, 0.0, 1.0)
		var p := Vector2(x, face(x) + rng.randf_range(2.0, 7.5))
		if absf(x) > 46.0 and out.all(func(o: Array) -> bool: return (o[0] as Vector2).distance_to(p) > 9.0) and not keep_clear.call(p, 3.0 + size * 4.0):
			out.append([p, size])
		x += rng.randf_range(13.0, 27.0) * lerpf(1.0, 0.72, beside)
	return out


## The shapes: great ones about 1 from the middle outward, small ones a quarter of that (OutpostRock, tools/rocks).
static func shapes() -> Dictionary:
	if _set.get("great") == null:
		var great: Array[ArrayMesh] = []
		for k in OutpostRock.GREAT:
			great.append(OutpostRock.great(k))
		await Pace.rest("rockfall: shapes")
		var small: Array[ArrayMesh] = []
		for k in OutpostRock.SMALL:
			small.append(OutpostRock.small(k))
		_set["great"] = great
		_set["small"] = small
	return _set


const SPLIT := 125.0      ## the heaps beside the opening, which strew() covers, end here
const SQUARE := 26.0


## Broken blocks all over the heaps beside the opening, great ones low down, so that one climbs between rocks and not past hills of grit.
static func strew(parent: Node3D, list: Array, seed_value: int, height: Callable, keep_clear: Callable) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var body := StaticBody3D.new()
	body.name = "StrewnBody"
	parent.add_child(body)
	var set: Array[ArrayMesh] = []
	for k: int in [1, 3, 5, 7]:
		set.append(OutpostRock.great(k))
	var top := func(x: float, z: float) -> float: return float(height.call(x, z)) + heap(list, x, z)
	var lots := {}      # [shape, stretch of the Wall] -> places: the detail a MultiMesh is drawn with goes by its nearest corner
	for c: Vector3 in list:
		if absf(c.x) > SPLIT:
			continue
		for k in int(c.z * c.z * 0.8):
			var p := Vector2(c.x + rng.randf_range(-1.15, 1.15) * c.z, c.y + rng.randf_range(-0.9, 1.05) * c.z)
			var h := heap(list, p.x, p.y)
			var s := lerpf(0.5, 2.6, pow(rng.randf(), 2.2))
			if (h < 0.05 and rng.randf() < 0.6) or keep_clear.call(p, s * 1.3):
				continue
			var b := Basis.from_euler(Vector3(rng.randfn(0, 0.4), rng.randf() * TAU, rng.randfn(0, 0.4))) * Basis.from_scale(Vector3(1.15, 0.85, 1.0) * s)
			var fall := Vector2(top.call(p.x + s, p.y) - top.call(p.x - s, p.y), top.call(p.x, p.y + s) - top.call(p.x, p.y - s)) / (2.0 * s)
			var sunk := s * (0.15 + 0.4 * minf(1.0, fall.length()))      # on a slope its lower side would hang in the air
			var at := Vector3(p.x, float(height.call(p.x, p.y)) + h - sunk, p.y)
			var kind := rng.randi() % set.size()
			(lots.get_or_add([kind, floori(p.x / SQUARE)], []) as Array).append([Transform3D(b, at), OutpostRock.seat(-sunk, fall, s)])
			if s > 0.9:
				var cs := CollisionShape3D.new()
				cs.shape = OutpostRock.hull(set[kind], b)
				cs.position = at
				body.add_child(cs)
		await Pace.rest("rockfall: strew")
	for key: Array in lots:
		var mid := Vector3((key[1] + 0.5) * SQUARE, 0, face(key[1] * SQUARE))
		var mmi := OutpostRock.lay(set[key[0]], (lots[key] as Array).map(func(t: Array) -> Transform3D: return Transform3D(t[0].basis, t[0].origin - mid)),
				(lots[key] as Array).map(func(t: Array) -> Color: return t[1]))
		mmi.material_override = OutpostRock.fallen()
		mmi.name = "Strewn%d_%d" % [key[0], key[1]]
		mmi.position = mid
		mmi.visibility_range_end = 330.0
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # (it lies in the maw's own shade)
		parent.add_child(mmi)
	print_verbose("rockfall: %d strewn" % lots.values().reduce(func(n: int, l: Array) -> int: return n + l.size(), 0))


## The same, once they have been cut (shapes() has been waited for).
static func known() -> Dictionary:
	return _set


## Where the broken stone is heaped against the Wall: cones of it, highest at the face, falling off behind as before it:
## at the fissure the Wall gives way and one walks round them. ground() is the hill with them.
static func heap(cones: Array, x: float, z: float) -> float:
	var h := 0.0
	for c: Vector3 in cones:      # (x, z, reach)
		var d := Vector2((x - c.x) * 0.85, (z - c.y) * 1.25).length() / c.z
		if d < 1.0:
			h = maxf(h, pow(1.0 - d, 1.35) * c.z * 0.52)
	if h <= 0.0:
		return 0.0
	h += (0.35 * sin(x * 1.1 + z * 0.6) + 0.25 * sin(x * 2.3 - z * 1.7)) * minf(h, 1.0)
	return maxf(0.0, h) * smoothstep(12.5, 17.0, absf(x))


## Heaps for these sites, each as wide as there is room for.
static func cones(at: Array, keep_clear: Callable) -> Array:
	var out: Array = []
	for s: Array in at:
		var c: Vector2 = s[0]
		for reach: float in [15.0, 12.0, 9.0, 6.0]:
			if reach < 8.0 + 9.0 * float(s[1]) and not keep_clear.call(Vector2(c.x, face(c.x) + 1.0), reach * 0.8):
				out.append(Vector3(c.x, face(c.x) + 1.0, reach))
				break
	return out


## The heaps themselves: earth and grit under the stones, in `paint` (the forest floor's), and solid.
static func build_heaps(parent: Node3D, list: Array, paint: ShaderMaterial, height: Callable) -> void:
	const STEP := 0.75
	var mat := paint.duplicate() as ShaderMaterial
	mat.set_shader_parameter("talus", 1.0)
	for group in 8:      # in stretches of the Wall, so that what is out of sight is not drawn
		await Pace.rest("rockfall: heaps")
		var mine := list.filter(func(c: Vector3) -> bool: return clampi(int((c.x + 280.0) / 70.0), 0, 7) == group)
		if mine.is_empty():
			continue
		var x0 := INF
		var x1 := -INF
		for c: Vector3 in mine:
			x0 = minf(x0, c.x - c.z * 1.2)
			x1 = maxf(x1, c.x + c.z * 1.2)
		var w := int((x1 - x0) / STEP) + 2
		var back := 4.0 if mine.all(func(c: Vector3) -> bool: return beside(c.x) <= 0.0) else 16.0      # as far as the hill runs on behind
		var d := int((14.0 + back) / STEP)
		var hs := PackedFloat32Array()
		for j in d:
			for i in w:
				hs.append(heap(mine, x0 + i * STEP, face(x0 + i * STEP) - back + j * STEP))
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for j in d:
			for i in w:
				var x := x0 + i * STEP
				var z := face(x0 + i * STEP) - back + j * STEP
				var h := hs[j * w + i]
				st.set_color(Color(clampf(h * 1.4, 0.0, 1.0), 0, 0))
				st.add_vertex(Vector3(x, float(height.call(x, z)) + h - (0.12 if h < 0.02 else 0.02), z))
		for j in d - 1:
			for i in w - 1:
				var k := j * w + i
				if maxf(maxf(hs[k], hs[k + 1]), maxf(hs[k + w], hs[k + w + 1])) > 0.0:
					for v: int in [k, k + 1, k + w, k + 1, k + w + 1, k + w]:
						st.add_index(v)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.name = "Heap%d" % group
		mi.mesh = st.commit()
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(mi)
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		cs.shape = mi.mesh.create_trimesh_shape()
		body.add_child(cs)
		mi.add_child(body)


## Real stones all over the heaps, thick where they are deep and thinning out into the grass, the big ones low down.
static func cover(parent: Node3D, list: Array, seed_value: int, height: Callable, thick := 4.2) -> void:
	var small: Array[ArrayMesh] = (await shapes()).small
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for c: Vector3 in list:
		await Pace.rest("rockfall: cover")
		var round := beside(c.x) > 0.0      # one sees it from behind as well
		var lots := [[], []]
		for k in int(c.z * c.z * thick):
			var p := Vector2(c.x + rng.randf_range(-1.4, 1.4) * c.z, c.y + rng.randf_range(-0.95 if round else -0.12, 1.2) * c.z)
			var h := heap(list, p.x, p.y)
			var tongue := sin(p.x * 0.9) + sin(p.x * 2.3 + 1.0) * 0.6      # rolled out in tongues, not to one line
			if h < 0.02 and rng.randf() < 0.80 - 0.16 * tongue:
				continue
			var low := 1.0 - clampf(h / (c.z * 0.4), 0.0, 1.0)
			var s := rng.randf_range(0.55, 1.5) + (rng.randf_range(0.4, 2.0) if rng.randf() < 0.10 + 0.16 * low else 0.0)
			var b := Basis.from_euler(Vector3(rng.randfn(0, 0.35), rng.randf() * TAU, rng.randfn(0, 0.35))) * Basis.from_scale(Vector3(1.25, 0.8, 1.0) * s)
			(lots[k % 2] as Array).append(Transform3D(b, Vector3(p.x - c.x, float(height.call(p.x, p.y)) + h - 0.06 * s, p.y - c.y)))
		for q in 2:
			var mmi := OutpostRock.lay(small[(rng.randi() + q) % small.size()], lots[q], lots[q].map(func(t: Transform3D) -> Color: return OutpostRock.seat(-0.05 * t.basis.get_scale().z, Vector2.ZERO, 0.24 * t.basis.get_scale().x)))
			mmi.position = Vector3(c.x, 0, c.y)
			mmi.visibility_range_end = 90.0 if round else 170.0
			if round:
				mmi.material_override = OutpostRock.fallen()
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(mmi)


## keep_clear, as for sites(): the stones that rolled out also stay off what it names.
static func build(parent: Node3D, at: Array, seed_value: int, height: Callable, keep_clear := Callable()) -> void:
	var set: Dictionary = await shapes()
	var small: Array[ArrayMesh] = set.small
	var root := Node3D.new()
	root.name = "Rockfall"
	parent.add_child(root)
	var body := StaticBody3D.new()
	body.name = "RockfallBody"
	root.add_child(body)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 7
	for s: Array in at:
		await Pace.rest("rockfall: site")
		var c: Vector2 = s[0]
		var size: float = s[1]
		var lots := {}
		var great: Array[ArrayMesh] = set.great
		var mid := great[(1 + 2 * (rng.randi() % 4)) % great.size()]      # one shape of each size in a heap, turned every way: few things to draw
		var knee := small[rng.randi() % small.size()]
		var fist := small[rng.randi() % small.size()]
		var slab := great[rng.randi() % great.size()]
		var put := func(kind: int, mesh: ArrayMesh, p: Vector2, b: Basis, sunk: float) -> void:
			if keep_clear.is_valid() and keep_clear.call(p, b.get_scale().x * [1.0, 0.8, 0.3, 0.3][kind]):
				return
			var xf := Transform3D(b, Vector3(p.x, height.call(p.x, p.y) - sunk, p.y))
			(lots.get_or_add([kind, mesh], []) as Array).append(xf)
			var reach := 0.3 + b.get_scale().x * 0.5      # the land it lies on, as wide as it is
			(lots.get_or_add([kind, mesh, 1], []) as Array).append(OutpostRock.seat(-sunk, Vector2(
				float(height.call(p.x + reach, p.y)) - float(height.call(p.x - reach, p.y)), float(height.call(p.x, p.y + reach)) - float(height.call(p.x, p.y - reach))) / (2.0 * reach), b.get_scale().x * (1.0 if kind < 2 else 0.24)))
			if kind < 2:
				LitterMap.stone(xf.origin, b.get_scale().x)
				var cs := CollisionShape3D.new()
				if mesh.has_meta(&"solid"):
					cs.shape = OutpostRock.hull(mesh, b)
				else:
					var pts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					var few := PackedVector3Array()
					for i in range(0, pts.size(), maxi(1, pts.size() / 70)):
						few.append(b * pts[i])
					var hull := ConvexPolygonShape3D.new()
					hull.points = few
					cs.shape = hull
				cs.position = xf.origin
				body.add_child(cs)
		# the slab that broke off, leaning back on the Wall it came from, and one or two that split away from it
		var big := lerpf(2.4, 5.6, size)
		var lean := Basis(Vector3.UP, rng.randf_range(-0.6, 0.6)) * Basis(Vector3.RIGHT, -rng.randf_range(0.15, 0.45)) * Basis(Vector3.BACK, rng.randf_range(-0.35, 0.35))
		put.call(0, great[rng.randi() % great.size()], c, lean * Basis.from_scale(Vector3(rng.randf_range(0.9, 1.2), rng.randf_range(1.3, 1.9), 0.85) * big), big * 0.25)
		for k in 1 + int(size * 2.4):
			var side := 1.0 if k % 2 else -1.0
			var b2 := big * rng.randf_range(0.4, 0.7)
			var p := c + Vector2(side * big * rng.randf_range(1.0, 1.6), rng.randf_range(-0.5, 2.6))
			put.call(0, slab, p, Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5)) * Basis.from_scale(Vector3(1.1, rng.randf_range(0.8, 1.3), 0.9) * b2), b2 * 0.3)
		# the fan: narrow at the Wall and wide below, the heaviest stones furthest out
		var reach := lerpf(6.0, 15.0, size)
		for k in int(lerpf(60.0, 170.0, minf(size, 1.0))):
			var far := sqrt(rng.randf()) * reach
			var p := c + Vector2(rng.randfn(0.0, 0.42) * (big + far), 0.5 + far)
			if absf(p.x) < 11.5 and absf(p.x) < absf(c.x):
				continue
			var r := rng.randf()
			var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.4, 0.4))
			var out := far / reach
			if r < 0.06 + 0.06 * out:
				var m := rng.randf_range(0.55, 1.25) * lerpf(0.8, 1.2, size)
				put.call(1, mid, p, b * Basis.from_scale(Vector3(1.1, 0.8, 0.9) * m), m * 0.2)
			elif r < 0.4:
				put.call(2, knee, p, b * Basis.from_scale(Vector3(1.2, 0.8, 1.0) * rng.randf_range(1.0, 2.6)), 0.05)
			else:
				put.call(3, fist, p, b * Basis.from_scale(Vector3.ONE * rng.randf_range(0.3, 0.9)), 0.0)
		for key: Array in lots:
			if key.size() > 2:
				continue
			var mmi := OutpostRock.lay(key[1], (lots[key] as Array).map(func(t: Transform3D) -> Transform3D: return Transform3D(t.basis, t.origin - Vector3(c.x, 0, c.y))), lots[key + [1]])
			if beside(c.x) > 0.0:
				mmi.material_override = OutpostRock.fallen()
			mmi.position = Vector3(c.x, 0, c.y)
			mmi.visibility_range_end = SEE[key[0]]
			if key[0] > 1:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi)
