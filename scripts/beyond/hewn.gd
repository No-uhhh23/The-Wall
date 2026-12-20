extends RefCounted
## Sculpted masonry for the sites beyond the Wall: ruins laid stone by stone
## and carved rune pillars, from the same cut blocks as the shaft gates
## (carved_block.gd, ancient_stone.gdshader).

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Block := preload("res://scripts/wall/carved_block.gd")
const FADE := 420.0

static var _mats := {}


## Rough stone (motifs all negative) or stone carved with glowing signs.
static func stone(key: String, look: Dictionary) -> ShaderMaterial:
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://scenes/wall/materials/ancient_stone.gdshader")
		for k: String in look:
			m.set_shader_parameter(k, look[k])
		_mats[key] = m
	return _mats[key]


## Puts down many stones at once. `stones`: [Transform3D, kind], kind an index
## into `sizes`; one draw for each size.
static func lay(parent: Node3D, stones: Array, sizes: Array, mat: Material, step := 0.26) -> void:
	for k in sizes.size():
		var at := stones.filter(func(s: Array) -> bool: return s[1] == k)
		if at.is_empty():
			continue
		var m: Array = []
		await Pace.on_worker(func() -> void: m.append(Block.mesh(sizes[k], step)), "site: hewn stone")
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = m[0]
		mm.instance_count = at.size()
		for i in at.size():
			mm.set_instance_transform(i, at[i][0])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = mat
		mi.visibility_range_end = FADE
		mi.set_instance_shader_parameter("sculpted", 1.0)
		mi.set_instance_shader_parameter("gate_seed", 11.0 + k * 23.0)
		parent.add_child(mi)


const COURSE := 1.15
const WALL := [Vector3(2.5, 1.12, 1.4), Vector3(1.9, 1.12, 1.4), Vector3(1.35, 1.12, 1.4)]
const ROUND := [Vector3(1.6, 1.14, 1.1)]


## A wall from a to b in broken courses, `h0` high at a and `h1` at b; the top
## is ragged. Adds to `out` for lay(..., WALL, ...).
static func wall(out: Array, a: Vector3, b: Vector3, h0: float, h1: float, rng: RandomNumberGenerator) -> void:
	var along := (b - a).normalized()
	var yaw := Basis(Vector3.UP, atan2(-along.z, along.x))
	var length := a.distance_to(b)
	for row in int(maxf(h0, h1) / COURSE) + 1:
		var x := -0.6 * (row % 2)
		while x < length:
			var k := rng.randi() % WALL.size()
			var w: float = WALL[k].x
			var mid := x + w * 0.5
			x += w + 0.03
			if (row + 0.5) * COURSE > lerpf(h0, h1, clampf(mid / length, 0.0, 1.0)) + rng.randf_range(-1.3, 0.6) and row > 0:
				continue
			# no two stones sit quite alike
			var b_at := yaw * Basis.from_euler(Vector3(rng.randfn(0.0, 0.012), rng.randfn(0.0, 0.025), rng.randfn(0.0, 0.012)))
			if rng.randf() < 0.5:
				b_at = b_at * Basis(Vector3.UP, PI)
			out.append([Transform3D(b_at, a + along * mid + Vector3(0, (row + 0.5) * COURSE, 0) + yaw.z * rng.randfn(0.0, 0.05)), k])


## A round chimney of wedge-laid stones, drawing in as it rises. For ROUND.
static func chimney(out: Array, foot: Vector3, r0: float, r1: float, h: float, rng: RandomNumberGenerator) -> void:
	var rows := int(h / COURSE)
	for row in rows:
		var r := lerpf(r0, r1, float(row) / rows)
		var n := int(round(TAU * r / 1.62))
		for k in n:
			if row > rows - 4 and rng.randf() < (row - rows + 4) * 0.22:
				continue      # the crown has crumbled
			var a := TAU * (k + 0.5 * (row % 2)) / n + rng.randfn(0.0, 0.012)
			var s := TAU * r / n / 1.6
			out.append([Transform3D(Basis(Vector3.UP, PI * 0.5 - a).scaled_local(Vector3(s * 1.05, 1.0, 1.0)), foot + Vector3(cos(a) * (r - 0.45), (row + 0.5) * COURSE, sin(a) * (r - 0.45))), 0])


## One standing pillar: plinth, carved shaft and cap.
static func pillar(parent: Node3D, at: Transform3D, w: float, h: float, carved: Material, rough: Material, seed_k: float) -> void:
	for part: Array in [[Vector3(w * 1.5, 0.5, w * 1.5), 0.15, rough, Vector2.ZERO, 0.0], [Vector3(w, h, w), 0.4 + h * 0.5, carved, Vector2(1.5, 2.1), 0.16],
			[Vector3(w * 1.25, 0.42, w * 1.25), 0.55 + h, rough, Vector2.ZERO, 0.0]]:
		var m: Array = []
		await Pace.on_worker(func() -> void: m.append(Block.mesh(part[0], 0.075, part[3], part[4])), "site: pillar")
		var mi := MeshInstance3D.new()
		mi.mesh = m[0]
		mi.transform = at * Transform3D(Basis(), Vector3(0, part[1], 0))
		mi.material_override = part[2]
		mi.visibility_range_end = FADE
		mi.set_instance_shader_parameter("sculpted", 1.0)
		mi.set_instance_shader_parameter("gate_seed", seed_k + float(part[1]))
		parent.add_child(mi)
