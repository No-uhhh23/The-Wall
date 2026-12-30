extends RefCounted
## Where the stone that fell off the Wall lies: earth thrown up round it, and the grass that has come back
## against it. The stone itself is tour_props.gd's. No class_name on purpose: preload it.

const Kit := preload("res://scripts/outpost/town/places/kit.gd")
const AT := Vector2(3.4, -177.6)
const GATE := Vector2(0, -178)      # OutpostHosts' TourWallGate: you come from there
const HALF := Vector2(1.12, 0.78)   # the block at the ground
const LIP := 0.42                   # as far as the earth lies beyond it


## The way its old face looks along the ground: toward whoever comes from `gate`, a little past them.
static func yaw(at: Vector2, gate: Vector2) -> float:
	return atan2(gate.x - at.x, gate.y - at.y) + 0.22


## Round the block: `out` metres from its side at the angle `a` (0 = its right end, 90 degrees = before the old face).
static func round_it(a: float, out: float) -> Vector2:
	var d := Vector2(cos(a), sin(a))
	var r := pow(pow(absf(d.x) / HALF.x, 3.0) + pow(absf(d.y) / HALF.y, 3.0), -1.0 / 3.0) + out
	var p := Vector3(d.x * r, 0, d.y * r).rotated(Vector3.UP, yaw(AT, GATE))
	return AT + Vector2(p.x, p.z)


static func draw(tm: TownMesh, h: Callable) -> void:
	var r := Kit.J.dice(1180)
	for k in 42:
		var a := TAU * (k + r.randf_range(-0.4, 0.4)) / 42.0
		if sin(a) > 0.75 and r.randf() < 0.8:      # trodden, where everybody stands
			continue
		var p := round_it(a, r.randf_range(0.0, 0.22))
		tm.herb(["tussock", "meadow", "tussock", "tussock"][r.randi() % 4], Kit.on(h, p.x, p.y, 0.0), r.randf_range(0.5, 0.95), r.randf() * TAU, TownMesh.Herbs.petal(r))


## The painted ground itself, heaped against the block: highest there, torn along its outer edge.
static func finish(root: Node3D, h: Callable) -> void:
	const RINGS := 6
	const ROUND := 72
	var town: Node3D = root.get_parent()
	var lumps := FastNoiseLite.new()
	lumps.seed = 118
	lumps.frequency = 1.6
	var mid := Kit.on(h, AT.x, AT.y)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in RINGS + 1:
		for j in ROUND:
			var a := TAU * j / ROUND
			var wide := LIP * (1.0 + 0.7 * lumps.get_noise_2d(cos(a) * 2.0, sin(a) * 2.0))
			var f := float(i) / RINGS
			var p := round_it(a, lerpf(-0.35, wide, f))
			var high := 0.17 * (1.0 - smoothstep(0.35, 1.0, f)) * (1.0 + 0.8 * lumps.get_noise_2dv(p * 1.7)) * (1.0 - 0.6 * smoothstep(0.5, 0.95, sin(a)))
			st.add_vertex(Vector3(p.x, float(h.call(p.x, p.y)) + high - 0.03 * f, p.y) - mid)
	for i in RINGS:
		for j in ROUND:
			var n := (j + 1) % ROUND
			for e: int in [i * ROUND + j, (i + 1) * ROUND + j, (i + 1) * ROUND + n, i * ROUND + j, (i + 1) * ROUND + n, i * ROUND + n]:
				st.add_index(e)
	st.generate_normals()
	var earth := MeshInstance3D.new()
	earth.name = "ThrownEarth"
	earth.mesh = st.commit()
	earth.material_override = town.ground_mat
	earth.position = mid
	earth.visibility_range_end = 90.0
	earth.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(earth)
