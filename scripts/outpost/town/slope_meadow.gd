extends RefCounted
## The open grass between the last houses and the Wallwood, where one looks up at the fissure from town: heather,
## fern, thorn and half-sunk stone in long drifts that lie along the hill, thicker toward the wood. Comes after
## all the town's own planting and rolls its own dice, so nothing else moves. Nothing tall: the view stays open.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")


static func grow(town, tm: TownMesh) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = town.town_seed + 1230
	for k in 520:
		var c := Vector2(rng.randf_range(-105.0, 105.0), rng.randf_range(-194.0, -118.0))
		var up := smoothstep(-112.0, -190.0, c.y)
		if rng.randf() > 0.5 + 0.5 * up or not _free(town, c, 1.8):
			continue
		await Pace.rest("town: slope meadow")
		var wide := rng.randf_range(2.0, 4.8)
		var turn := rng.randf_range(-0.35, 0.35)      # across the hill, as wind and water leave them
		var sort := k % 5
		if sort < 2:      # stone first, and the drift grows in its lee
			for i in rng.randi_range(2, 5):
				var q := c + Vector2(rng.randfn(0.0, 0.9), rng.randfn(0.0, 0.5)) * wide * 0.6
				var s := rng.randf_range(0.7, 1.5) if i == 0 else rng.randf_range(0.2, 0.6)
				if _free(town, q, s + 1.2):
					TownProps.boulder(tm, Vector3(q.x, town._gy(q.x, q.y) - s * 0.12, q.y), Vector3(1.2, 0.62, 0.9) * s, k * 7 + i)
		for i in int(wide * 7.0):
			var o := Vector2(rng.randfn(0.0, 1.0), rng.randfn(0.0, 0.45))
			if i % 5 == 0:
				o *= rng.randf_range(1.3, 2.4)
			var q := c + o.rotated(turn) * wide
			if not _free(town, q, 1.5):
				continue
			var kind: String = [["heather", "fern"], ["fern", "heather"], ["heather", "heather"], ["heather", "flower_shrub"], ["fern", "shrub"]][sort][0 if i % 6 else 1]
			var s := lerpf(1.05, 0.4, minf(o.length() * 0.45, 1.0)) * rng.randf_range(0.7, 1.15)
			var tint := Color(0.44, 0.44, 0.28) if kind == "heather" else Color(0.34, 0.47, 0.22)
			tm.plants.append([kind, Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, 0.85, 1.0) * s), Vector3(q.x, town._gy(q.x, q.y), q.y)), tint.lightened(rng.randf_range(-0.1, 0.12))])


static func _free(town, p: Vector2, r: float) -> bool:
	return not (town.ground._cell(town.ground.carve, p.x, p.y) > 0.1 or town._hits_footprint(p, r) or town._taken(p, r) \
		or town.nearest_road(p).dist < float(town.nearest_road(p).w) * 0.5 + r or town._in_homestead(p))
