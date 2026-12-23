extends RefCounted
## Everything that keeps people back from the cliff where the old wall doesn't:
## the piers and frame of the gate at the top of the climb, rails across the
## Lookout's broken parapet, hurdles tied over the places where the wall has
## come down, and a grating across the stream where it goes over the edge.
## Nothing along the edge may look like a way off it.
## Called by cliff_wall.gd. No class_name on purpose: preload it.

const J := preload("res://scripts/outpost/town/joinery.gd")
const Stones := preload("res://scripts/outpost/town/stones.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const SEE := 190.0


## Solid for townspeople and companions only (Adventurer.KEEP_BACK), and higher
## than they can jump. runs: [x from, x to, z from, z to]
static func fence_off(root: Node3D, runs: Array) -> void:
	var body := StaticBody3D.new()
	body.name = "KeepBack"
	body.collision_layer = Adventurer.KEEP_BACK
	body.collision_mask = 0
	for r: Array in runs:
		var cs := CollisionShape3D.new()
		var b := BoxShape3D.new()
		b.size = Vector3(r[1] - r[0], 8.0, r[3] - r[2])
		cs.shape = b
		cs.position = Vector3((r[0] + r[1]) * 0.5, 2.0, (r[2] + r[3]) * 0.5)
		body.add_child(cs)
	root.add_child(body)


# ---------------------------------------------------------------- the gate

## Two stone piers closing the wall up to the gateway, and a timber frame in
## it that carries the name of the place (to those who climb) and a warning
## (to those who live here).
static func gateway(town: Node3D, root: Node3D, tm: TownMesh, at: Vector3, rng: RandomNumberGenerator) -> void:
	for sx: float in [-1.0, 1.0]:
		tm.push_at(at + Vector3(sx * 2.2, 0, 0.04), rng.randf_range(-2, 2), Vector3(0, 0, sx * 0.8))
		Stones.courses(tm, Vector3(0, -0.2, 0), Vector3(1.04, 1.72, 0.84), "stone_big_cut", rng, 0.4, 0.0, 5)
		Stones.block(tm, Vector3(0, 1.6, 0), Vector3(1.2, 0.2, 1.02), "stone_big_cut", Vector3(0, 3.0 * sx, 0), 6, 0.06)
		tm.pop()
		tm.add_shape(TownMesh.box_shape(Vector3(1.15, 3.0, 0.9)), Transform3D(Basis(), at + Vector3(sx * 2.2, 1.4, 0.04)), "stone")
	# posts, with the head beam over them and a brace each
	var x := ClimbGate.HALF + 0.12
	for sx: float in [-1.0, 1.0]:
		var n := 31 + int(sx)
		var post := J.beam(tm, at + Vector3(sx * x, -0.4, 0), at + Vector3(sx * (x + 0.01), 3.22, 0), 0.2, 0.2, "timber", n, {"up": Vector3.BACK, "arris": 0.024, "rough": 0.009, "taper": 0.92})
		J.wind(tm, post, 2.98, 4, 0.016)
		J.beam(tm, at + Vector3(sx * (x + 0.02), 2.3, 0), at + Vector3(sx * (x + 0.62), 3.2, 0), 0.09, 0.1, "timber", n + 7, {"arris": 0.016, "rough": 0.005, "bow": Vector3(sx * 0.05, -0.05, 0)})
	J.beam(tm, at + Vector3(-x - 0.78, 3.29, 0), at + Vector3(x + 0.78, 3.31, 0), 0.22, 0.2, "timber", 45, {"arris": 0.028, "rough": 0.01, "bow": Vector3(0, 0.05, 0)})
	# the board on two short ropes
	var board := Transform3D(Basis(Vector3.BACK, deg_to_rad(-1.4)), at + Vector3(0, 2.78, 0))
	for sx: float in [-0.86, 0.86]:
		tm.tube([board * Vector3(sx, 0.2, 0.062), at + Vector3(sx, 3.45, 0.13), at + Vector3(sx, 3.45, -0.13), board * Vector3(sx, 0.2, -0.062)], [0.013, 0.013, 0.013, 0.013], "rope", 5)
	var sign_root := Carving.board(town, board, Vector3(2.3, 0.66, 0.09), "The Outpost\nwelcome, climber", false)
	var back := Basis(Vector3.UP, PI)
	Carving.cut(sign_root, Transform3D(back, back * Vector3(0, 0, 0.047)), "Cliff Edge\nkeep the gate barred", Carving.room_on(Vector2(2.3, 0.66)))
	# a lantern at each end of the beam: the edge is lit at night
	for sx: float in [-1.0, 1.0]:
		var hang := at + Vector3(sx * (x + 0.66), 3.2, 0)
		TownFurniture.lantern(tm, hang, "lantern", 1.25)
	TownFx.light(root, at + Vector3(0, 2.5, -1.3), Color(1, 0.7, 0.4), 1.3, 9.0)
	ClimbGate.make(root, at)


# ------------------------------------------------------- where the wall is down

## Sheep hurdles stood against the wall and lashed to stakes, over a break
## `half` wide to each side of x.
static func mend(tm: TownMesh, x: float, half: float, z: float, height: Callable) -> void:
	var r := J.dice(int(x * 10.0) + 9000)
	var wide := half * 2.0 + 0.9
	var n := maxi(1, roundi(wide / 1.75))
	var step := wide / n
	for i in n + 1:
		var p := Vector3(x - wide * 0.5 + i * step, 0, z + r.randf_range(-0.03, 0.03))
		p.y = float(height.call(p.x, p.z))
		var lean := Vector3(r.randf_range(-0.05, 0.05), 0, r.randf_range(0.0, 0.05))
		var stake := J.beam(tm, p + Vector3(0, -0.3, 0), p + Vector3(0, r.randf_range(1.26, 1.42), 0) + lean, 0.095, 0.085, "timber_old", r.randi_range(0, 300), {"up": Vector3.BACK, "arris": 0.02, "rough": 0.009, "taper": 0.8})
		J.wind(tm, stake, p.y + 0.3 + r.randf_range(-0.03, 0.03), 3, 0.012)
		J.wind(tm, stake, p.y + 0.98 + r.randf_range(-0.03, 0.03), 3, 0.012)
		if i == n:
			break
		var a := p + Vector3(0, 0, 0.07)
		var q := a + Vector3(step, 0, 0)
		q.y = float(height.call(q.x, q.z))
		var way := q - a
		var v := r.randi_range(0, 3)
		J.stamp(tm, "hurdle/%d" % v, Transform3D(Basis(way, Vector3.UP * r.randf_range(0.95, 1.05), Vector3.BACK), a), r.randi_range(0, 200), _draw_hurdle.bind(v))


## One hurdle, 1 long along +X (drawn out to its length): cleft rails, close
## enough together that no child gets through.
static func _draw_hurdle(t: TownMesh, v: int) -> void:
	var r := J.dice(820 + v)
	for k in 6:
		var y := 0.13 + k * 0.187 + r.randf_range(-0.014, 0.014)
		J.beam(t, Vector3(-0.02, y + r.randf_range(-0.02, 0.02), 0), Vector3(1.02, y + r.randf_range(-0.02, 0.02), 0), 0.03, r.randf_range(0.055, 0.075), "timber_old", v * 9 + k,
			{"arris": 0.01, "rough": 0.005, "bow": Vector3(0, r.randf_range(-0.02, 0.012), 0)})
	for x: float in [0.09, 0.5, 0.91]:      # drawn wide, so these are cut thin
		J.beam(t, Vector3(x, 0.05, 0.032), Vector3(x, 1.17, 0.032), 0.04, 0.03, "timber", v + int(x * 20.0), {"up": Vector3.BACK, "arris": 0.007, "rough": 0.003})
	J.beam(t, Vector3(0.1, 0.16, 0.054), Vector3(0.9, 1.05, 0.054), 0.045, 0.022, "timber", v + 40, {"up": Vector3.BACK, "arris": 0.006, "rough": 0.003})


## Two rails let into the sound stones on both sides of a gap in the parapet.
static func rails(tm: TownMesh, from: Vector3, to: Vector3) -> void:
	for k in 3:
		var y := 0.5 + k * 0.23
		J.beam(tm, from + Vector3(0, y, 0), to + Vector3(0, y + (0.02 if k % 2 else -0.015), 0), 0.085, 0.075, "timber_old", 610 + k, {"arris": 0.018, "rough": 0.007, "bow": Vector3(0, -0.015, 0)})


# ---------------------------------------------------------------- the stream

## A water gate: a beam from bank to bank with bars hanging from it into the
## stream, which lets the water over the edge and nothing else.
static func water_gate(tm: TownMesh, x0: float, x1: float, z: float, water: float, height: Callable) -> void:
	var r := J.dice(1440)
	var tops := 1.22
	var at := [x0, lerpf(x0, x1, 0.335), lerpf(x0, x1, 0.665), x1]
	for i in 4:
		var foot := float(height.call(at[i], z)) - 0.5
		var post := J.beam(tm, Vector3(at[i], foot, z), Vector3(at[i] + r.randf_range(-0.03, 0.03), tops + 0.26, z), 0.2, 0.19, "timber", 90 + i, {"up": Vector3.BACK, "arris": 0.03, "rough": 0.012, "taper": 0.9})
		J.wind(tm, post, tops - 0.09, 4, 0.017)
		if i in [1, 2]:      # stones packed round the ones that stand in the water
			for k in 5:
				var a := TAU * k / 5.0 + i
				tm.hewn(Vector3(at[i] + cos(a) * 0.24, foot + 0.54, z + sin(a) * 0.24), Vector3(0.28, 0.3, 0.24), "stone_dark", Vector3(7, rad_to_deg(-a), 5), false, 0.2)
	for i in 3:
		for row: Array in [[tops, 0.13], [water + 0.5, 0.1]]:
			J.beam(tm, Vector3(at[i] - 0.14, row[0] + r.randf_range(-0.02, 0.02), z + 0.1), Vector3(at[i + 1] + 0.14, row[0] + r.randf_range(-0.02, 0.02), z + 0.1), 0.09, row[1], "timber", 120 + i * 5 + int(row[1] * 100.0), {"arris": 0.02, "rough": 0.008})
		var x: float = at[i] + 0.2
		while x < float(at[i + 1]) - 0.12:
			var low := maxf(water - 0.12, float(height.call(x, z)) + 0.04)
			J.beam(tm, Vector3(x, tops + r.randf_range(0.1, 0.17), z + 0.035), Vector3(x + r.randf_range(-0.015, 0.015), low, z + 0.035 + r.randf_range(0.0, 0.03)), 0.05, 0.036, "timber_old", r.randi_range(0, 300), {"up": Vector3.BACK, "arris": 0.01, "rough": 0.005, "parts": 4})
			x += r.randf_range(0.18, 0.215)
	tm.add_shape(TownMesh.box_shape(Vector3(x1 - x0 + 0.6, 3.6, 0.4)), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, -0.4, z)), "timber")
