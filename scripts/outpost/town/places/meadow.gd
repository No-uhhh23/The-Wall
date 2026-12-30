extends RefCounted
## What grows wild on the town's lawns, and the small stones that lie in them. Flowers stand in drifts of one
## kind with a few strangers among them, tall grass in tussocks, weeds under the bushes, and every great stone
## has shed smaller ones round its foot. Between the drifts the lawn stays open.
##
## Laid after the town is read or built, like the paving: nothing of it is in the town's cache, nothing else in
## town moves by it, and it always comes out the same. Too low to stumble over, so nothing here is solid, and
## it throws no shadow. No class_name on purpose: preload it.

const Verges := preload("res://scripts/outpost/town/places/verges.gd")
const Herbs := preload("res://scripts/plants/herbs.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const CHUNK := 28.0
const SEE := 46.0
const STEP := 1.5
const KINDS_IN_CHUNK := 4      # each is a draw of its own
## [kind, its colours, smallest, biggest]
const FLOWERS := [
	["daisy", [Color(0.93, 0.92, 0.86), Color(0.95, 0.80, 0.86)], 0.7, 1.35],
	["poppy", [Color(0.86, 0.17, 0.08), Color(0.93, 0.36, 0.12)], 0.75, 1.35],
	["globe", [Color(0.88, 0.48, 0.64), Color(0.72, 0.44, 0.80)], 0.8, 1.5],
	["umbel", [Color(0.90, 0.89, 0.80), Color(0.94, 0.90, 0.72)], 0.7, 1.25],
	["carpet", [Color(0.40, 0.50, 0.94), Color(0.66, 0.52, 0.90)], 0.8, 1.7],
	["meadow", [Color(0.98, 0.78, 0.18), Color(0.97, 0.66, 0.16)], 0.8, 1.5],
	["spire", [Color(0.76, 0.40, 0.70), Color(0.48, 0.48, 0.90)], 0.7, 1.2],
	["bells", [Color(0.52, 0.46, 0.92), Color(0.86, 0.88, 0.96)], 0.8, 1.4],
	["carpet", [Color(0.92, 0.92, 0.88), Color(0.95, 0.80, 0.86)], 0.7, 1.6],
	["globe", [Color(0.97, 0.76, 0.22), Color(0.98, 0.86, 0.45)], 0.7, 1.2],
]
const GREENS := [["tussock", 0.8, 1.9], ["plume", 0.75, 1.4], ["dock", 0.7, 1.6], ["nettle", 0.7, 1.4]]


## Works out where everything stands, on a worker, while the paving is laid. Hand the answer to lay().
static func begin(town: Node3D) -> Dictionary:
	var list := town.get_node_or_null("PlantList")      # nodes may only be asked here, not on the worker
	var job := {"done": false, "plants": {}, "stones": {}, "set": [], "built": []}
	if list:
		job.set = list.get_meta("plants", [])
		job.built = list.get_meta("built_on", [])
	if Pace.active:
		Pace.background(func() -> void:
			_plan(town, job)
			job.done = true, "meadow: plan")
	else:
		_plan(town, job)
		job.done = true
	return job


static func lay(town: Node3D, job: Dictionary) -> void:
	while not job.done and not Pace.closing:
		await (Engine.get_main_loop() as SceneTree).process_frame
	await Pace.rest("meadow: planned")
	var root := Node3D.new()
	root.name = "Meadow"
	town.add_child(root)
	for key: String in job.stones:
		Verges._draw(root, job.stones[key])
	for c: Vector2i in job.plants:
		await Pace.rest("meadow: set")
		await _draw(root, c, job.plants[c])


static func _plan(town: Node3D, job: Dictionary) -> void:
	var built: Array = job.built
	var r := RandomNumberGenerator.new()
	r.seed = town.town_seed + 4111
	var drift := FastNoiseLite.new()
	drift.seed = 611
	drift.frequency = 0.045
	drift.fractal_octaves = 2
	var green := drift.duplicate() as FastNoiseLite
	green.seed = 612
	var patch := FastNoiseLite.new()      # which kind: ragged patches some 16 m wide
	patch.seed = 613
	patch.noise_type = FastNoiseLite.TYPE_CELLULAR
	patch.cellular_return_type = FastNoiseLite.RETURN_CELL_VALUE
	patch.fractal_type = FastNoiseLite.FRACTAL_NONE
	patch.frequency = 0.06
	patch.domain_warp_enabled = true
	patch.domain_warp_amplitude = 10.0
	patch.domain_warp_frequency = 0.08
	var plants: Dictionary = job.plants      # chunk -> {kind: [[Transform3D, Color]]}
	var stones: Dictionary = job.stones
	for j in int(228.0 / STEP):
		for i in int(516.0 / STEP):
			var p := Vector2(-258.0 + (i + r.randf()) * STEP, -192.0 + (j + r.randf()) * STEP)
			var roll := r.randf()
			var many := smoothstep(-0.14, 0.26, drift.get_noise_2d(p.x, p.y)) * 0.5
			var leaves := smoothstep(-0.12, 0.30, green.get_noise_2d(p.x, p.y)) * 0.45
			if roll > many + leaves + 0.035:
				continue
			if not _lawn(town, built, p):
				continue
			var kind := posmod(int((patch.get_noise_2d(p.x, p.y) + 1.0) * 5000.0), FLOWERS.size())
			if r.randf() < 0.035:      # a spill of stones the ground has pushed up
				var big := 0.12 + 0.30 * pow(r.randf(), 1.8)
				for k in r.randi_range(2, 8):
					Verges._stone(stones, town, r, p + Vector2.from_angle(r.randf() * TAU) * r.randf() * (0.35 + big * 2.2), big * (1.0 if k == 0 else r.randf_range(0.22, 0.7)), 0.5)
			if roll < many + 0.035:
				if r.randf() < 0.08:
					kind = r.randi() % FLOWERS.size()
				for k in r.randi_range(1, 4):
					var f: Array = FLOWERS[kind]
					var q := p + Vector2.from_angle(r.randf() * TAU) * (0.0 if k == 0 else r.randf_range(0.2, 0.8))
					if k > 0 and not _lawn(town, built, q):
						continue
					var tint: Color = (f[1][0] as Color).lerp(f[1][1], pow(r.randf(), 2.0)) * r.randf_range(0.86, 1.08)
					_plant(plants, town, r, f[0], q, lerpf(f[2], f[3], pow(r.randf(), 1.4)) * (1.0 if k == 0 else 0.8), tint)
			else:
				var g: Array = GREENS[(kind + int(r.randf() < 0.12)) % GREENS.size()]
				_plant(plants, town, r, g[0], p, lerpf(g[1], g[2], pow(r.randf(), 1.6)), Color(0.74, 0.62, 0.42))
	for e: Array in job.set:
		var at := (e[1] as Transform3D).origin
		var here := Vector2(at.x, at.z)
		if e[0] == "stone":
			var big: float = (e[2] as Color).r
			for k in int(2.0 + 7.0 * r.randf()):      # what has come off it lies close by, the smaller the further
				var far := r.randf()
				Verges._stone(stones, town, r, here + Vector2.from_angle(r.randf() * TAU) * big * (0.85 + 1.5 * far), clampf(big * lerpf(0.42, 0.10, far) * r.randf_range(0.5, 1.2), 0.05, 0.42), 0.6)
			if r.randf() < 0.7 and _lawn(town, built, here):
				var g: Array = GREENS[r.randi() % GREENS.size()]
				for k in r.randi_range(1, 3):
					var q := here + Vector2.from_angle(r.randf() * TAU) * big * 0.95
					if _lawn(town, built, q):
						_plant(plants, town, r, g[0], q, r.randf_range(0.6, 1.2), Color(0.74, 0.62, 0.42))
		elif e[0] in ["shrub", "flower_shrub", "fern"] and r.randf() < 0.45:
			var g: Array = GREENS[2 + r.randi() % 2]
			for k in r.randi_range(1, 4):
				var q := here + Vector2.from_angle(r.randf() * TAU) * r.randf_range(0.6, 1.2)
				if _lawn(town, built, q):
					_plant(plants, town, r, g[0], q, r.randf_range(0.7, 1.3), Color(0.74, 0.62, 0.42))


## Open lawn or wood floor: no street, lane, bank, house, stall, court, grave or steep edge.
static func _lawn(town: Node3D, built: Array, p: Vector2) -> bool:
	if p.y > 36.0 or Verges._blocked(town, p, 0.7):
		return false
	var k := ((roundi(p.y) - int(TownGround.Z0)) * TownGround.SX + roundi(p.x) - int(TownGround.X0)) * 4
	if maxi(town.ground.paint[k], town.ground.paint[k + 3]) > 70:
		return false
	return not _built_on(built, p, 0.4) and not town._hits_stall(p, 0.4) and not town.Places.clears(p, -1.0) and not town.in_court(p, 0.5) and not town.Places.bare(p) and town.ground.relief(p.x, p.y) < 1.3 and not Homestead.on_house(p, 0.8)


static func _built_on(built: Array, p: Vector2, r: float) -> bool:
	for f: Array in built:      # [middle, half its size, turned by]
		var d := (p - (f[0] as Vector2)).rotated(f[2]).abs() - (f[1] as Vector2)
		if maxf(d.x, d.y) < r:
			return true
	return false


static func _plant(plants: Dictionary, town: Node3D, r: RandomNumberGenerator, kind: String, p: Vector2, size: float, tint: Color) -> void:
	var c := Vector2i(floori(p.x / CHUNK), floori(p.y / CHUNK))
	if not plants.has(c):
		plants[c] = {}
	if not plants[c].has(kind):
		plants[c][kind] = []
	var lean := Basis.from_euler(Vector3(r.randfn(0.0, 0.07), r.randf() * TAU, r.randfn(0.0, 0.07)))
	plants[c][kind].append([Transform3D(lean.scaled(Vector3(size, size * r.randf_range(0.82, 1.2), size)), Vector3(p.x, town._gy(p.x, p.y) - 0.015, p.y)), tint])


static func _draw(root: Node3D, c: Vector2i, kinds: Dictionary) -> void:
	var most := kinds.keys()
	most.sort_custom(func(a: String, b: String) -> bool: return kinds[a].size() > kinds[b].size() or (kinds[a].size() == kinds[b].size() and a < b))
	for n in range(KINDS_IN_CHUNK, most.size()):      # the odd ones out take the look of the commonest
		var into: Array = kinds[most[n % KINDS_IN_CHUNK]]
		var had := into.size()
		for e: Array in kinds[most[n]]:
			into.append([e[0], into[into.size() % had][1]])
	var mid := Vector3((c.x + 0.5) * CHUNK, 0.0, (c.y + 0.5) * CHUNK)
	for n in mini(KINDS_IN_CHUNK, most.size()):
		var list: Array = kinds[most[n]]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.use_colors = true
		await Pace.rest("meadow: plant")
		mm.mesh = Herbs.mesh(most[n], posmod(c.x + c.y * 3, 2))
		mm.instance_count = list.size()
		mid.y = (list[0][0] as Transform3D).origin.y
		for i in list.size():
			var x: Transform3D = list[i][0]
			x.origin -= mid
			mm.set_instance_transform(i, x)
			mm.set_instance_color(i, Color.WHITE)
			mm.set_instance_custom_data(i, Color(list[i][1], 1.0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.position = mid
		mmi.material_override = Herbs.material()
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mmi.visibility_range_end = SEE
		mmi.visibility_range_end_margin = 5.0
		root.add_child(mmi)
