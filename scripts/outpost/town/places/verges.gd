extends RefCounted
## The shoulders of the dirt lanes: stones the wheels have thrown out, lying in drifts where the ground is
## hard and hardly at all where it is soft, and the weeds that come up between them.
## Too low to stumble over, so nothing here is solid. No class_name on purpose: preload it.

const Strewn := preload("res://scripts/outpost/town/strewn.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const CHUNK := 28.0
const NEAR := 15.0
const FAR := 58.0
const KINDS := ["round", "field", "flat"]


static func lay(root: Node3D, town: Node3D) -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 9127
	var drift := FastNoiseLite.new()
	drift.seed = 31
	drift.frequency = 0.07
	var chunks := {}
	var weeds := TownMesh.new()
	for name: String in town.roads:
		var road: Dictionary = town.roads[name]
		if road.kind != "dirt":
			continue
		await Pace.rest("verges: " + name)
		var pts: PackedVector2Array = road.pts
		var half: float = road.w * 0.5
		for i in pts.size() - 1:
			var way := (pts[i + 1] - pts[i]).normalized()
			for s: float in [-1.0, 1.0]:
				var thick := drift.get_noise_2d(pts[i].x + s * 90.0, pts[i].y) * 0.5 + 0.5
				var n := int(pow(smoothstep(0.42, 0.78, thick), 1.3) * 7.0) + (1 if r.randf() < 0.25 else 0)
				for k in n:
					var out := half + r.randfn(0.1, 0.36)
					var p := pts[i] + way * r.randf() + way.orthogonal() * s * out
					var size := 0.06 + 0.28 * pow(r.randf(), 3.2) * (0.6 + 0.6 * thick)
					if k == 0 and thick > 0.62 and r.randf() < 0.3:
						size = r.randf_range(0.24, 0.38)
					_stone(chunks, town, r, p, size, 0.35 + 0.4 * thick)
				if r.randf() < 0.34 + 0.4 * thick:
					var p := pts[i] + way.orthogonal() * s * (half + r.randf_range(0.2, 0.8))
					if not _blocked(town, p, 0.9):
						weeds.herb(["meadow", "daisy", "tussock", "globe", "dock", "poppy", "plume", "carpet", "umbel", "nettle"][r.randi() % 10], Vector3(p.x, town._gy(p.x, p.y), p.y), r.randf_range(0.55, 0.95), r.randf() * TAU, TownMesh.Herbs.petal(r))
			if r.randf() < 0.30:      # set in the lane itself, worn level
				var p := pts[i] + way.orthogonal() * r.randf_range(-0.35, 0.35) * (1.0 if r.randf() < 0.6 else half * 2.2)
				_stone(chunks, town, r, p, r.randf_range(0.08, 0.2), 0.1, true)
	for key: String in chunks:
		_draw(root, chunks[key])
	weeds.commit(root, "Weeds")


static func _blocked(town: Node3D, p: Vector2, margin: float) -> bool:
	if town.ground._cell(town.ground.carve, p.x, p.y) > 0.05 or town.in_house(p, margin) or Homestead.on_land(p, margin) or town.Places.bare(p):      # nothing wild comes up through a manor's floor
		return true
	var k := ((roundi(p.y) - int(TownGround.Z0)) * TownGround.SX + roundi(p.x) - int(TownGround.X0)) * 4
	return k < 0 or k + 3 >= town.ground.paint.size() or maxi(town.ground.paint[k + 1], town.ground.paint[k + 2]) > 60


static func _stone(chunks: Dictionary, town: Node3D, r: RandomNumberGenerator, p: Vector2, size: float, moss: float, set_in := false) -> void:
	if _blocked(town, p, 0.4):
		return
	var kind: String = "flat" if set_in else "round"
	var sz := Vector3(size, size * r.randf_range(0.5, 0.8), size * r.randf_range(0.65, 1.0))
	if set_in:
		sz.y = 0.07
	var y: float = town._gy(p.x, p.y) + (-0.022 if set_in else sz.y * r.randf_range(-0.12, 0.05))
	var lean := 3.0 if set_in else 22.0
	var b := Basis.from_euler(Vector3(deg_to_rad(r.randf_range(-lean, lean)), r.randf() * TAU, deg_to_rad(r.randf_range(-lean, lean)))) * Basis.from_scale(sz / (Stones.KINDS[kind][0] as Vector3))
	var key := "%s %d %d" % [kind, floori(p.x / CHUNK), floori(p.y / CHUNK)]
	if not chunks.has(key):
		chunks[key] = []
	chunks[key].append([Transform3D(b, Vector3(p.x, y, p.y)), Color(r.randf_range(0.0, 0.55), clampf(moss * 0.45 + r.randf_range(-0.2, 0.1), 0.0, 0.5), 0.35, 0.0), kind])


static func _draw(root: Node3D, list: Array) -> void:
	var mid: Vector3 = (list[0][0] as Transform3D).origin
	for lod in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true      # or the Compatibility renderer draws them white once they come from the cache
		mm.mesh = Stones.mesh(list[0][2], hash(mid) % 3, 1 if lod == 0 else 2)
		mm.instance_count = list.size()
		for i in list.size():
			var x: Transform3D = list[i][0]
			x.origin -= mid
			Strewn.at(mm, i, x)
			Strewn.tint(mm, i, Color.WHITE)
			Strewn.data(mm, i, list[i][1])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.position = mid
		mi.material_override = TownMats.get_mat("drystone")
		mi.set_meta("town_mat", "drystone")
		mi.visibility_range_begin = 0.0 if lod == 0 else NEAR + 14.0
		mi.visibility_range_end = NEAR + 14.0 if lod == 0 else FAR
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
