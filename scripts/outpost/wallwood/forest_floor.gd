extends RefCounted
## The Wallwood's floor: a painted ground (wallwood_floor.gdshader) and real
## blades of grass over it, thick in the light, thin under the dark trees by
## the Wall, none on the trails or the gate courts.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const FLOOR := preload("res://scenes/outpost/materials/wallwood_floor.gdshader")
const BLADES := preload("res://scenes/outpost/materials/town_grass.gdshader")
const Turf := preload("res://scripts/plants/turf_mesh.gd")
const CHUNK := 24.0
const STEP := 1.35
const NEAR := 34.0

static var _worn := PackedByteArray()     # 0..255 per square metre: the trails
static var _worn_rect := Rect2i()


## Whether a spot is on a trail or a gate court (footsteps).
static func is_trail(x: float, z: float) -> bool:
	var c := Vector2i(roundi(x), roundi(z))
	if not _worn_rect.has_point(c):
		return false
	c -= _worn_rect.position
	return _worn[c.y * _worn_rect.size.x + c.x] > 110


static func build(parent: Node3D, floor_mesh: GeometryInstance3D, trails: Array, gates: Array, half_width: float, near_z: float, wall_z: float, seed_value: int) -> void:
	var x0 := -half_width
	var z0 := wall_z - 1.0
	var w := int(half_width * 2.0)
	var h := int(near_z - wall_z) + 3
	var px := PackedByteArray()
	px.resize(w * h)
	for t: Dictionary in trails:
		await Pace.rest("forest floor: mask")
		for path: PackedVector2Array in [t["main"]] + (t["forks"] as Array):
			for i in range(0, path.size(), 2):
				_dab(px, w, h, path[i] - Vector2(x0, z0), 0.9)
	for gx: float in gates:
		for k in 9:
			_dab(px, w, h, Vector2(gx - 5.6 + k * 1.4 - x0, wall_z + 3.5 - z0), 4.2)
	_worn = px
	_worn_rect = Rect2i(int(x0), int(z0), w, h)
	var mask := ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_R8, px))
	var rect := Vector4(x0 - 0.5, z0 - 0.5, w, h)
	var fm := ShaderMaterial.new()
	fm.shader = FLOOR
	var gm := ShaderMaterial.new()
	gm.shader = BLADES
	for m: ShaderMaterial in [fm, gm]:
		m.set_shader_parameter("mask_tex", mask)
		m.set_shader_parameter("mask_rect", rect)
		m.set_shader_parameter("forest_z", near_z)
		m.set_shader_parameter("wall_z", wall_z)
	var trail := []
	await Pace.on_worker(func() -> void: trail.append_array(trail_picture(trails, wall_z)), "forest floor: trail")
	fm.set_shader_parameter("trail_tex", ImageTexture.create_from_image(trail[0]))
	fm.set_shader_parameter("trail_rect", trail[1])
	floor_mesh.material_override = fm
	gm.set_shader_parameter("forest", true)
	gm.set_shader_parameter("far_share", 0.2)
	gm.set_shader_parameter("thin", Vector2(9.0, 20.0))
	gm.set_shader_parameter("edge", Vector2(40.0, 60.0))
	gm.set_shader_parameter("flex", 0.2)
	gm.set_shader_parameter("flex_height", 0.3)
	gm.set_shader_parameter("push_ground", 1.0)
	var meshes: Array[ArrayMesh] = [Turf.patch(50, 50, 1.7, 0.14, 0.42, 2, seed_value), Turf.patch(10, 50, 1.7, 0.14, 0.42, 0, seed_value)]
	await Pace.rest("forest floor: blades")
	for m in meshes:
		m.surface_set_material(0, gm)
	var root := Node3D.new()
	root.name = "ForestGrass"
	parent.add_child(root)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 19
	var n := int(CHUNK / STEP)
	# where the trail runs at each metre of the way up: the grass stays low beside it, so that it shows
	var runs := {}
	for t: Dictionary in trails:
		for path: PackedVector2Array in [t["main"]] + (t["forks"] as Array):
			for p in path:
				var row: PackedFloat32Array = runs.get(int(floorf(p.y)), PackedFloat32Array())
				row.append(p.x)
				runs[int(floorf(p.y))] = row
	for cz in int(ceilf((near_z - wall_z) / CHUNK)):
		for cx in int(half_width * 2.0 / CHUNK):
			await Pace.rest("forest floor: grass")
			var xf: Array[Transform3D] = []
			for i in n * n:
				var x := x0 + (cx + 0.5) * CHUNK - CHUNK * 0.5 + (i % n + rng.randf()) * STEP
				var z := wall_z + cz * CHUNK + (i / n + rng.randf()) * STEP
				var yaw := rng.randf() * TAU
				var size := rng.randf_range(0.85, 1.12)
				var deep := (near_z - z) / (near_z - wall_z) * (1.0 - Rise.heath(x, z))
				if z > near_z - 0.5 or z < wall_z + 1.0 or rng.randf() < deep * 0.55:
					continue
				if px[clampi(int(z - z0), 0, h - 1) * w + clampi(int(x - x0), 0, w - 1)] > 200:
					continue
				# drifts of long grass out on the heath, and every tuft lies with the land
				var drift := smoothstep(-0.05, 0.75, sin(x * 0.21 + 1.7 * sin(z * 0.11)) * sin(z * 0.17 + 0.9 * sin(x * 0.13)) + 0.35 * rng.randf())
				var open := Rise.heath(x, z)
				var tall := 1.0 + open * (0.12 + 0.36 * drift)
				if open > 0.0:
					var away := 9.0
					for tx in runs.get(int(floorf(z)), PackedFloat32Array()) as PackedFloat32Array:
						away = minf(away, absf(x - tx))
					tall *= lerpf(0.5, 1.0, smoothstep(1.8, 4.6, away))
				var b := Basis(Vector3.UP, yaw).scaled(Vector3(size, size * tall, size))
				var fall := Rise.slope(x, z)
				if open > 0.0:      # and with the trail's banks
					fall += Vector2(TrailBanks.over(x + 0.6, z) - TrailBanks.over(x - 0.6, z), TrailBanks.over(x, z + 0.6) - TrailBanks.over(x, z - 0.6)) / 1.2
				b.x.y += b.x.x * fall.x + b.x.z * fall.y
				b.z.y += b.z.x * fall.x + b.z.z * fall.y
				if rng.randf() < Rise.scree(x, z) * 0.9:
					continue
				var y := 0.01 + TrailBanks.over(x, z)
				xf.append(Transform3D(b, Vector3(x, y, z)))
				if rng.randf() < open * 0.95:      # thicker out in the light
					xf.append(Transform3D(b.scaled_local(Vector3(0.9, rng.randf_range(0.6, 1.2), 0.9)) * Basis(Vector3.UP, 0.7), Vector3(x + 0.6, 0.01 + TrailBanks.over(x + 0.6, z - 0.5), z - 0.5)))
			if xf.is_empty():
				continue
			for far in 2:
				var mm := MultiMesh.new()
				mm.transform_format = MultiMesh.TRANSFORM_3D
				mm.mesh = meshes[far]
				mm.instance_count = xf.size()
				for i in xf.size():
					mm.set_instance_transform(i, xf[i])
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if far:
					mmi.visibility_range_begin = NEAR
				mmi.visibility_range_end = 78.0 if far else NEAR
				root.add_child(mmi)


## Where the worn earth of the trails lies, seen from above, for wallwood_floor.gdshader. R: metres in from its edge
## (0.5 + m / 6), G: metres from its middle (0.5 + m / 8). Returns [Image, rect].
const TRAIL_PX := 4.0

static func trail_picture(trails: Array, wall_z: float) -> Array:
	var box := Rect2((trails[0]["main"] as PackedVector2Array)[0], Vector2.ZERO)
	for t: Dictionary in trails:
		for path: PackedVector2Array in [t["main"]] + (t["forks"] as Array):
			for p in path:
				box = box.expand(p)
	box = box.grow(6.0)
	var w := int(box.size.x * TRAIL_PX)
	var h := int(box.size.y * TRAIL_PX)
	var px := PackedByteArray()
	px.resize(w * h * 2)
	for t: Dictionary in trails:
		for path: PackedVector2Array in [t["main"]] + (t["forks"] as Array):
			var is_main: bool = path == t["main"]
			var total := 0.0
			for i in range(1, path.size()):
				total += path[i].distance_to(path[i - 1])
			var s := 0.0
			for i in path.size() - 1:
				var a := path[i]
				var run := path[i + 1] - a
				var long := maxf(run.length(), 0.01)
				var n := Vector2(-run.y, run.x) / long
				var half := 0.5 * WallwoodTrails.width_at(s, 0.0, total - s if is_main else 99.0, s if is_main else 99.0) + 0.25
				if not is_main:
					half *= 0.45 + 0.3 * sin(PI * s / total)
				half -= 2.5 * smoothstep(wall_z + WallwoodTrails.COURT + 3.5, wall_z + WallwoodTrails.COURT, a.y)      # (the gate court has its own stones)
				var r := half + 2.2
				var lo := ((a.min(path[i + 1]) - Vector2(r, r) - box.position) * TRAIL_PX).floor()
				var hi := ((a.max(path[i + 1]) + Vector2(r, r) - box.position) * TRAIL_PX).ceil()
				for y in range(maxi(0, int(lo.y)), mini(h, int(hi.y))):
					for x in range(maxi(0, int(lo.x)), mini(w, int(hi.x))):
						var q := box.position + (Vector2(x, y) + Vector2(0.5, 0.5)) / TRAIL_PX - a
						var along := clampf(q.dot(run) / (long * long), 0.0, 1.0)
						var into := half - (q - run * along).length()
						var v := clampi(int((0.5 + into / 6.0) * 255.0), 0, 255)
						var k := (y * w + x) * 2
						if v > px[k]:
							px[k] = v
							px[k + 1] = clampi(int((0.5 + q.dot(n) / 8.0) * 255.0), 0, 255)
				s += long
	return [Image.create_from_data(w, h, false, Image.FORMAT_RG8, px), Vector4(box.position.x, box.position.y, w / TRAIL_PX, h / TRAIL_PX)]


static func _dab(px: PackedByteArray, w: int, h: int, c: Vector2, r: float) -> void:
	for j in range(maxi(0, int(c.y - r - 2.0)), mini(h, int(c.y + r + 3.0))):
		for i in range(maxi(0, int(c.x - r - 2.0)), mini(w, int(c.x + r + 3.0))):
			var v := int(255.0 * (1.0 - smoothstep(r - 0.8, r + 1.0, Vector2(i, j).distance_to(c))))
			if v > px[j * w + i]:
				px[j * w + i] = v
