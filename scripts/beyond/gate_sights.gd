extends Node3D
## What stands in the mist before each gate beyond the Wall: the first thing one sees on stepping out, and
## something to walk towards. A different sight for each of the eight lands, sculpts of models/beyond grown
## to many times a man's height, set where the ground carries them and off every trail.
##
## plan() is asked before the trees are sown (it says where nothing may grow), raise() builds one gate's sight.

const Monuments := preload("res://scripts/beyond/beyond_monuments.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Trails := preload("res://scripts/beyond/beyond_trails.gd")
const DIR := "res://models/beyond/%s.res"
const SEEN := 1500.0        # metres
const RAISED := 1700.0      # and from where they are built

## Each piece: [sculpt, metres ahead of the gate, metres to the right, size, turn from facing the gate (degrees),
## leaning (degrees), sunk (share of its height), lifted off the ground (metres)].
const SIGHTS := {
	# Two robed watchers with bowed heads, and a hand that did not make it out of the hill.
	"verdant": [["wonder_onlooker0", 70.0, -31.0, 15.0, 16.0, Vector2(2, -3), 0.05, 0.0],
		["wonder_onlooker2", 88.0, 24.0, 19.0, -14.0, Vector2(4, 4), 0.09, 0.0],
		["giant_hand", 128.0, -12.0, 11.0, 30.0, Vector2(-14, 9), 0.18, 0.0],
		["wonder_onlooker1", 25.0, -8.5, 1.7, -70.0, Vector2(9, -6), 0.06, 0.0],
		["wonder_onlooker3", 27.0, 8.0, 1.6, 75.0, Vector2(-4, 5), 0.05, 0.0],
		["wonder_onlooker3", 39.0, -7.5, 1.8, -80.0, Vector2(3, 9), 0.08, 0.0],
		["wonder_onlooker1", 43.0, 9.0, 1.6, 85.0, Vector2(20, -8), 0.12, 0.0]],
	# The skull of what the wood grew over, and those who still come to it.
	"deepwood": [["far_beast_skull", 78.0, 8.0, 2.9, -12.0, Vector2(6, 4), 0.10, 0.0],
		["wonder_onlooker1", 52.0, -19.0, 2.3, 150.0, Vector2(0, 2), 0.03, 0.0],
		["wonder_onlooker3", 58.0, -13.0, 2.0, 165.0, Vector2(0, -2), 0.03, 0.0],
		["wonder_onlooker2", 55.0, 22.0, 2.5, 200.0, Vector2(2, 0), 0.03, 0.0]],
	# Swords, one for each of a rank that never came back down.
	"frost": [["giant_sword", 62.0, -21.0, 6.2, 25.0, Vector2(7, -8), 0.12, 0.0],
		["giant_sword", 84.0, 17.0, 8.4, -20.0, Vector2(-5, 6), 0.10, 0.0],
		["giant_sword", 112.0, -14.0, 7.2, 60.0, Vector2(4, 13), 0.16, 0.0],
		["giant_sword", 138.0, 34.0, 10.5, 5.0, Vector2(-3, -5), 0.08, 0.0]],
	# Hands, reaching up out of the fen.
	"mire": [["giant_hand", 48.0, 17.0, 3.4, 20.0, Vector2(-10, 12), 0.10, 0.0],
		["giant_hand", 66.0, -20.0, 5.2, -35.0, Vector2(12, -8), 0.14, 0.0],
		["giant_hand", 88.0, 10.0, 7.4, 70.0, Vector2(-16, -6), 0.12, 0.0],
		["giant_hand", 74.0, 36.0, 2.6, -80.0, Vector2(22, 4), 0.10, 0.0]],
	# A chain nobody could have forged, running off under the sand, and the one who wore it.
	"sunscar": [["wonder_link", 40.0, -15.0, 6.0, 10.0, Vector2(62, 0), 0.0, 1.4],
		["wonder_link", 45.0, -13.0, 6.0, 80.0, Vector2(8, 60), 0.0, 1.0],
		["wonder_link", 50.5, -10.5, 6.0, 20.0, Vector2(70, 10), 0.0, 1.0],
		["wonder_link", 56.0, -8.0, 6.0, 95.0, Vector2(20, 48), 0.0, 0.6],
		["place_leviathan_skull", 82.0, 10.0, 6.4, 14.0, Vector2(8, -6), 0.14, 0.0]],
	# A line of people turned to cinder on their way to the gate. The last one is very large.
	"ashen": [["place_ash_kneel", 118.0, 6.0, 11.0, 0.0, Vector2(6, 0), 0.10, 0.0],
		["place_ash_trudge", 24.0, 6.6, 1.0, 8.0, Vector2(4, 0), 0.05, 0.0],
		["place_ash_child", 25.5, 8.2, 1.0, -6.0, Vector2.ZERO, 0.05, 0.0],
		["place_ash_carry", 30.0, 7.0, 1.0, 14.0, Vector2(3, 2), 0.05, 0.0],
		["place_ash_back", 35.0, 8.4, 1.0, 0.0, Vector2(0, 3), 0.05, 0.0],
		["place_ash_staff", 40.0, 6.8, 1.0, -9.0, Vector2(5, 0), 0.05, 0.0],
		["place_ash_ahead", 46.0, 8.6, 1.0, 5.0, Vector2(2, -2), 0.05, 0.0],
		["place_ash_shield", 53.0, 7.2, 1.0, 0.0, Vector2(4, 0), 0.05, 0.0],
		["place_ash_kneel", 61.0, 9.0, 1.0, 20.0, Vector2(0, 0), 0.05, 0.0]],
	# Faces hanging in the air, each looking at whoever comes out.
	"shimmer": [["place_mask0", 58.0, -22.0, 4.2, 14.0, Vector2(-6, 8), 0.0, 11.0],
		["place_mask1", 80.0, 15.0, 6.4, -9.0, Vector2(-8, -5), 0.0, 17.0],
		["place_mask2", 104.0, -12.0, 5.0, 4.0, Vector2(-4, 12), 0.0, 25.0],
		["place_mask0", 128.0, 40.0, 7.5, -14.0, Vector2(-6, -10), 0.0, 20.0]],
	# Two giants who hold up a doorway with nothing behind it.
	"stonehorn": [["place_door_frame", 86.0, 0.0, 4.3, 0.0, Vector2(3, 2), 0.05, 0.0],
		["giant_hammer", 60.0, 24.0, 4.2, 40.0, Vector2(0, 14), 0.10, 0.0]],
}

const FLOATING: Array[String] = ["place_mask0", "place_mask1", "place_mask2"]

var _solid := PackedVector3Array()


## Where the pieces of one gate stand: [sculpt, Transform3D in the world, its ring's radius on the ground].
static func plan(spawn: StringName, gen: BeyondWorldGen, clear: Array) -> Array:
	var out := []
	var at: Vector3 = gen.arrivals[spawn][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[spawn][1]))
	var region := ShaftGate.region_for_spawn(spawn)
	# A land's second gate has the same kind of sight the other way round, further off and in other sizes.
	var again := false
	for s: StringName in ShaftGate.SPAWN_REGION:
		if s == spawn:
			break
		again = again != (ShaftGate.SPAWN_REGION[s] == region)
	var i := 0
	for p: Array in SIGHTS[region]:
		i += 1
		var size: float = float(p[3]) * ([0.85, 1.2, 1.0][i % 3] if again else 1.0)
		var wide := size * (3.2 if p[0] == "far_beast_skull" else 2.7 if p[0] == "place_door_frame" else 1.0) + 0.6
		var spot := _spot(gen, at, at + face * Vector3(-float(p[2]) if again else float(p[2]), 0, -float(p[1]) * (1.12 if again else 1.0)), wide, clear, float(p[7]) > 4.0)
		if not spot.is_finite():
			continue
		var turn := face * Basis(Vector3.UP, PI + deg_to_rad(-float(p[4]) - 6.0 if again else float(p[4]))) * Basis.from_euler(Vector3(deg_to_rad(p[5].x), 0, deg_to_rad(p[5].y)))
		out.append([p[0], Transform3D(turn.scaled_local(Vector3.ONE * size), spot + Vector3.UP * (float(p[7]) - float(p[6]) * size * 3.0)), wide])
	return out


## The best ground near `want`: level, dry, off the trails and clear of what stands there.
static func _spot(gen: BeyondWorldGen, gate: Vector3, want: Vector3, wide: float, clear: Array, floats: bool) -> Vector3:
	var best := Vector3.INF
	var least := INF
	for i in 60:
		var q := want + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * sqrt(i) * clampf(wide * 0.5, 1.0, 3.4)
		if Vector2(q.x - gate.x, q.z - gate.z).length() < 19.0 + wide:
			continue
		var low := INF
		var high := -INF
		for k in 9:
			var r := 0.0 if k == 8 else wide
			var h := gen.height_at(q.x + cos(k * TAU / 8.0) * r, q.z + sin(k * TAU / 8.0) * r)
			low = minf(low, h)
			high = maxf(high, h)
		if low < 0.6 or (not floats and Trails.near_trail(q.x, q.z, wide + 3.0)):
			continue
		var bad := (0.0 if floats else (high - low) / wide) * 22.0 + sqrt(i) * 1.2
		for c: Array in clear:
			var d := (c[0] as Vector2).distance_to(Vector2(q.x, q.z))
			if d < float(c[1]) + wide and (c[0] as Vector2).distance_to(Vector2(gate.x, gate.z)) > 6.0:
				bad += 60.0
		if bad < least:
			least = bad
			best = Vector3(q.x, lerpf(low, gen.height_at(q.x, q.z), 0.4), q.z)
	return best if least < 40.0 else Vector3.INF


## Every gate's pieces: {spawn: plan()}. Slow enough for a worker.
static func lay_out(gen: BeyondWorldGen, clear: Array) -> Dictionary:
	var all := {}
	for spawn: StringName in gen.arrivals:
		all[spawn] = plan(spawn, gen, clear)
	return all


## Bare ground under the pieces, in the form the trees and the grass want it.
static func clearings(all: Dictionary) -> Array:
	var out := []
	for spawn in all:
		for p: Array in all[spawn]:
			if p[0] not in FLOATING:
				out.append([Vector2(p[1].origin.x, p[1].origin.z), float(p[2]) + 1.5, float(p[2]) * 0.5])
	return out


## Where no tree may stand, so that the sight is seen from the gate. Grass and flowers may.
static func openings(all: Dictionary, gen: BeyondWorldGen) -> Array:
	var out := []
	for spawn in all:
		var gate: Vector3 = gen.arrivals[spawn][0]
		for p: Array in all[spawn]:
			var to: Vector3 = p[1].origin - gate
			var far := Vector2(to.x, to.z).length()
			if float(p[2]) < 3.0:
				continue
			for d in range(34, int(far), 9):
				out.append([Vector2(gate.x, gate.z) + Vector2(to.x, to.z) / far * d, 3.5 + float(p[2]) * d / far])
	return out


static func _material(what: String, region: String) -> Material:
	if what in ["giant_sword", "wonder_link", "giant_hammer"]:
		return Monuments.iron_material({"frost": Color(0.80, 0.86, 0.94), "sunscar": Color(0.72, 0.60, 0.46)}.get(region, Color(0.34, 0.36, 0.26)))
	if what in ["far_beast_skull", "place_leviathan_skull"]:
		return Monuments.bone_material()
	return stone(region)


static var _stones := {}

## The land's own stone, with what the land lays on it.
static func stone(region: String) -> ShaderMaterial:
	if not _stones.has(region):
		var m: ShaderMaterial = Monuments.stone_material().duplicate()
		var c: Array = {"verdant": [Color(0.50, 0.49, 0.43), Color(0.40, 0.41, 0.34), Color(0.24, 0.31, 0.12), 0.75],
			"deepwood": [Color(0.36, 0.39, 0.34), Color(0.28, 0.31, 0.26), Color(0.15, 0.22, 0.09), 0.9],
			"mire": [Color(0.33, 0.35, 0.29), Color(0.25, 0.27, 0.20), Color(0.17, 0.21, 0.07), 0.9],
			"ashen": [Color(0.17, 0.16, 0.165), Color(0.12, 0.11, 0.115), Color(0.40, 0.38, 0.37), 0.5],
			"shimmer": [Color(0.72, 0.68, 0.80), Color(0.52, 0.48, 0.66), Color(0.86, 0.82, 0.94), 0.3],
			"stonehorn": [Color(0.47, 0.46, 0.44), Color(0.37, 0.36, 0.35), Color(0.33, 0.35, 0.18), 0.6]}.get(region, [Color(0.5, 0.48, 0.44), Color(0.4, 0.38, 0.35), Color(0.3, 0.3, 0.25), 0.4])
		m.set_shader_parameter("base", c[0])
		m.set_shader_parameter("band", c[1])
		m.set_shader_parameter("dust", c[2])
		m.set_shader_parameter("dust_amount", c[3])
		_stones[region] = m
	return _stones[region]


## Builds them. This node stands at the world's origin.
func raise(pieces: Array, region: String) -> void:
	for p: Array in pieces:
		var path: String = DIR % p[0]
		var got := []
		await Pace.on_worker(func() -> void:
			var mesh: Mesh = load(path)
			var faces := (load(DIR % (p[0] + "_shape")) as ConcavePolygonShape3D).get_faces()
			got.append_array([mesh, (p[1] as Transform3D) * faces]), "gate sight: read", false, get_instance_id())
		if not is_inside_tree() or got.is_empty():
			return
		var mi := MeshInstance3D.new()
		mi.name = String(p[0]).to_pascal_case()
		mi.mesh = got[0]
		mi.material_override = _material(p[0], region)
		mi.transform = p[1]
		mi.visibility_range_end = SEEN if (p[1] as Transform3D).basis.x.length() > 1.6 else 260.0
		add_child(mi, true)
		_solid.append_array(got[1])
		await Pace.rest("gate sight")
		if not is_inside_tree():
			return
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(_solid)
	_solid.clear()
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.set_meta("surface", "stone")
	body.add_child(cs)
	add_child(body)
