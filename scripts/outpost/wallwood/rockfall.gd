class_name Rockfall
extends RefCounted
## What has come down from the Wall and lies along its foot: slabs and blocks of its own rock, tall as houses, half
## buried where they struck, and scree fanning out from them, coarser the further it rolled. One look for every
## stretch of the Wall: the slope before the fissure (WallwoodBuilder) and whoever else wants it.
##   var sites := Rockfall.sites(-262.0, 262.0, seed, func(p: Vector2, r: float) -> bool: return <p must stay clear by r>)
##   await Rockfall.build(parent, sites, seed, height)      # height: func(x, z) -> float

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const FACE := -294.0       ## the Wall's face stands about here at the ground
const SEE := [420.0, 260.0, 130.0, 60.0]      ## how far each size is drawn

static var _set := {}


## Where it came down, about every 20 m: [[place, size 0..1], ...]. Greatest beside the fissure.
static func sites(x0: float, x1: float, seed_value: int, keep_clear: Callable) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	for hero: Vector2 in [Vector2(-19.5, FACE + 2.5), Vector2(22.0, FACE + 3.0), Vector2(-33.0, FACE + 8.0), Vector2(36.0, FACE + 9.0)]:      # the great ones that came out of the fissure
		if hero.x > x0 and hero.x < x1 and not keep_clear.call(hero, 4.0):
			out.append([hero, 1.25 if absf(hero.x) < 25.0 else 0.8])
	var x := x0
	while x < x1:
		var beside := 1.0 - smoothstep(20.0, 60.0, absf(x))
		var size := clampf(rng.randf_range(0.3, 0.8) + 0.4 * beside, 0.0, 1.0)
		var p := Vector2(x, FACE + rng.randf_range(2.0, 7.5))
		if absf(x) > 15.5 and out.all(func(o: Array) -> bool: return (o[0] as Vector2).distance_to(p) > 9.0) and not keep_clear.call(p, 3.0 + size * 4.0):
			out.append([p, size])
		x += rng.randf_range(13.0, 27.0) * lerpf(1.0, 0.72, beside)
	return out


## The shapes: 0 great, 1 a man's height, 2 to the knee, 3 a fist to a head.
static func _shapes() -> Dictionary:
	if _set.is_empty():
		var mat := TheWall.rock_material(Color(0.40, 0.385, 0.40))
		var great: Array[ArrayMesh] = []
		for k in 4:
			great.append(BeyondRocks.outcrop(910 + k, mat))
			great.append(BeyondRocks.boulder(930 + k, BeyondRocks.Cut.SPLIT if k % 2 else BeyondRocks.Cut.SLAB, mat))
			await Pace.rest("rockfall: shapes")
		var small: Array[ArrayMesh] = []
		for k in 5:
			small.append(BeyondRocks.pebble(950 + k, BeyondRocks.Cut.SPLIT, mat, true))
		_set = {"great": great, "small": small}
	return _set


static func build(parent: Node3D, at: Array, seed_value: int, height: Callable) -> void:
	var shapes: Dictionary = await _shapes()
	var great: Array[ArrayMesh] = shapes.great
	var small: Array[ArrayMesh] = shapes.small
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
		var put := func(kind: int, mesh: ArrayMesh, p: Vector2, b: Basis, sunk: float) -> void:
			var xf := Transform3D(b, Vector3(p.x, height.call(p.x, p.y) - sunk, p.y))
			(lots.get_or_add([kind, mesh], []) as Array).append(xf)
			if kind < 2:
				var pts: PackedVector3Array = mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				var few := PackedVector3Array()
				for i in range(0, pts.size(), maxi(1, pts.size() / 70)):
					few.append(b * pts[i])
				var hull := ConvexPolygonShape3D.new()
				hull.points = few
				var cs := CollisionShape3D.new()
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
			put.call(0, great[rng.randi() % great.size()], p, Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.5, 0.5)) * Basis.from_scale(Vector3(1.1, rng.randf_range(0.8, 1.3), 0.9) * b2), b2 * 0.3)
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
				put.call(1, great[1 + 2 * (rng.randi() % 4)], p, b * Basis.from_scale(Vector3(1.1, 0.8, 0.9) * m), m * 0.2)
			elif r < 0.4:
				put.call(2, small[rng.randi() % small.size()], p, b * Basis.from_scale(Vector3(1.2, 0.8, 1.0) * rng.randf_range(1.0, 2.6)), 0.05)
			else:
				put.call(3, small[rng.randi() % small.size()], p, b * Basis.from_scale(Vector3.ONE * rng.randf_range(0.3, 0.9)), 0.0)
		for key: Array in lots:
			var list: Array = lots[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = key[1]
			mm.instance_count = list.size()
			for i in list.size():
				mm.set_instance_transform(i, Transform3D((list[i] as Transform3D).basis, (list[i] as Transform3D).origin - Vector3(c.x, 0, c.y)))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.position = Vector3(c.x, 0, c.y)
			mmi.visibility_range_end = SEE[key[0]]
			if key[0] > 1:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mmi)
