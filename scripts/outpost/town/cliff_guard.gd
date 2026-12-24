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
const Gatehouse := preload("res://scripts/outpost/town/places/gatehouse.gd")
const StreetArt := preload("res://scripts/outpost/town/street_art.gd")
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

## The gatehouse (places/gatehouse.gd), the board that carries the name of the place (to those who
## climb) and a warning (to those who live here), and the leaves themselves.
static func gateway(town: Node3D, root: Node3D, tm: TownMesh, at: Vector3) -> void:
	await Gatehouse.raise(tm, at)
	var board := Transform3D(Basis(Vector3.BACK, deg_to_rad(-1.4)), at + Vector3(0, 2.86, 0))
	for sx: float in [-0.86, 0.86]:
		tm.tube([board * Vector3(sx, 0.2, 0.062), at + Vector3(sx, 3.55, 0.15), at + Vector3(sx, 3.55, -0.15), board * Vector3(sx, 0.2, -0.062)], [0.014, 0.014, 0.014, 0.014], "rope", 5)
	var sign_root := Carving.board(town, board, Vector3(2.1, 0.6, 0.09), "The Outpost\nwelcome, climber", false)
	var back := Basis(Vector3.UP, PI)
	Carving.cut(sign_root, Transform3D(back, back * Vector3(0, 0, 0.047)), "Cliff Edge\nkeep the gate barred", Carving.room_on(Vector2(2.1, 0.6)))
	# a lantern under each gable: the edge is lit at night
	for sz: float in [-1.0, 1.0]:
		TownFurniture.lantern(tm, at + Vector3(0.0, 3.62, sz * 1.42), "lantern", 1.25)
	TownFx.light(root, at + Vector3(0, 2.6, -1.5), Color(1, 0.7, 0.4), 1.5, 10.0)
	ClimbGate.make(root, at)


# ------------------------------------------------------- where the wall is down

## A break `half` wide to each side of x, filled with what is heavy, no use to anyone, and rolls: the worn-out
## stones of the windmill, stood on edge between boulders. Each still has its furrows, and something
## has seeded itself in the eye of most.
static func mend(tm: TownMesh, x: float, half: float, z: float, height: Callable) -> void:
	var r := J.dice(int(x * 10.0) + 9000)
	var wide := half * 2.0 + 0.9
	var foot := func(px: float, pz: float) -> Vector3: return Vector3(px, float(height.call(px, pz)), pz)
	var at := x - wide * 0.5
	var k := 0
	while at < x + wide * 0.5 - 0.35:
		var rad := r.randf_range(0.6, 0.86)
		rad = minf(rad, maxf((x + wide * 0.5 - at) * 0.5, 0.46))
		var c: Vector3 = foot.call(at + rad, z + (0.13 if k % 2 else -0.08))
		tm.push(Transform3D(Basis(Vector3.UP, r.randfn(0, 0.12)) * Basis(Vector3.RIGHT, r.randf_range(-0.17, -0.06)) * Basis(Vector3.BACK, r.randf() * TAU), c + Vector3(0, rad * 0.86, 0)))
		_millstone(tm, rad, r.randf_range(0.2, 0.3), r)
		tm.pop()
		if r.randf() < 0.7:
			tm.herb(["flowers", "daisy", "trail", "spikes"][r.randi() % 4], c + Vector3(0, rad * 0.8, -0.16), 0.5, r.randf() * TAU, tm.Herbs.petal(r))
		at += rad * 1.72
		k += 1
	var n := maxi(5, int(wide / 0.42))
	for q in n:      # wedged so they will not roll
		for s: float in [-1.0, 1.0]:
			var g := r.randf_range(0.26, 0.5)
			var p: Vector3 = foot.call(x - wide * 0.5 + wide * (q + 0.5) / n + r.randfn(0, 0.06), z + s * r.randf_range(0.32, 0.46))
			Stones.block(tm, p + Vector3(0, g * 0.24, 0), Vector3(g * 1.35, g * 0.8, g), "ancient_cut" if r.randf() < 0.65 else "stone_dark_cut", Vector3(r.randfn(0, 9), r.randf() * 180.0, r.randfn(0, 9)), 3, 0.14)
	for q in 2 + int(wide):
		var p: Vector3 = foot.call(x + r.randf_range(-0.5, 0.5) * wide, z - r.randf_range(0.6, 0.8))
		tm.herb(["bush", "meadow", "spikes"][r.randi() % 3], p, r.randf_range(0.6, 0.95), r.randf() * TAU, tm.Herbs.petal(r))


## On its edge, the dressed face to -Z (the town).
static func _millstone(tm: TownMesh, rad: float, thick: float, r: RandomNumberGenerator) -> void:
	var bite := r.randf() * TAU
	var face := func(a: float, t: float, side: float) -> Vector3:      # t from the eye to the edge
		var d := lerpf(rad * 0.17, rad, t)
		d *= 1.0 + (0.012 * sin(a * 7.0) - 0.13 * exp(-pow(angle_difference(a, bite) / 0.2, 2.0))) * smoothstep(0.7, 1.0, t)
		var groove := 0.0
		if side < 0.0:      # ten harps of furrows
			var f := fposmod(a / TAU * 10.0 + 0.55 * t, 1.0)
			groove = 0.024 * smoothstep(0.1, 0.0, absf(f - 0.5)) + 0.016 * smoothstep(0.08, 0.0, absf(f - 0.2)) + 0.016 * smoothstep(0.08, 0.0, absf(f - 0.8))
		return Vector3(cos(a) * d, sin(a) * d, side * (thick * 0.5 - groove - 0.03 * smoothstep(0.9, 1.0, t)))
	J.sheet(tm, 60, 5, "ancient_smooth", Vector3.FORWARD, Vector2(TAU * rad, rad), func(u: float, v: float) -> Vector3: return face.call(TAU * u, v, -1.0))
	J.sheet(tm, 22, 2, "ancient_smooth", Vector3.BACK, Vector2(TAU * rad, rad), func(u: float, v: float) -> Vector3: return face.call(TAU * u, v, 1.0))
	J.sheet(tm, 30, 2, "stone_dark_cut", Vector3.UP, Vector2(TAU * rad, thick), func(u: float, v: float) -> Vector3:
		return (face.call(TAU * u, 1.0, -1.0) as Vector3).lerp(face.call(TAU * u, 1.0, 1.0), v) * Vector3(1.0 + 0.02 * sin(PI * v), 1.0 + 0.02 * sin(PI * v), 1.0), true)
	J.sheet(tm, 14, 1, "ancient_dark", Vector3.UP, Vector2(rad, thick), func(u: float, v: float) -> Vector3:
		return (face.call(TAU * u, 0.0, -1.0) as Vector3).lerp(face.call(TAU * u, 0.0, 1.0), v), true)
	tm.tube([Vector3(-rad * 0.2, 0, -thick * 0.5 - 0.004), Vector3(rad * 0.2, 0, -thick * 0.5 - 0.004)], [0.022, 0.022], "iron_rust", 5)


## Two rails let into the sound stones on both sides of a gap in the parapet.
static func rails(tm: TownMesh, from: Vector3, to: Vector3) -> void:
	for k in 3:
		var y := 0.5 + k * 0.23
		J.beam(tm, from + Vector3(0, y, 0), to + Vector3(0, y + (0.02 if k % 2 else -0.015), 0), 0.085, 0.075, "timber_old", 610 + k, {"arris": 0.018, "rough": 0.007, "bow": Vector3(0, -0.015, 0)})


# ---------------------------------------------------------------- the stream

## The old water gate: three low arches the first builders threw across the stream, sunk and mossed over,
## with a grating in each. It lets the water over the edge and nothing else.
static func water_gate(tm: TownMesh, x0: float, x1: float, z: float, water: float, height: Callable) -> void:
	var r := J.dice(1440)
	var mid := (x0 + x1) * 0.5
	var spans := [[mid - 2.75, 1.08, 0.02], [mid, 1.2, 0.16], [mid + 2.7, 1.05, -0.03]]      # [middle, half width, how high its crown sits]
	var spring := water + 0.02
	var deep := 0.86
	var crown := func(px: float) -> float:      # the top of the wall, slumped at one end
		return 1.34 + 0.12 * sin(px * 1.3) - 0.3 * smoothstep(mid + 2.0, x1, px)
	# is this point inside one of the openings?
	var open := func(px: float, py: float, grow: float) -> bool:
		for s: Array in spans:
			var d := Vector2((px - float(s[0])) / (float(s[1]) + grow), maxf(py - spring - float(s[2]), 0.0) / (float(s[1]) * 0.92 + grow))
			if d.length() < 1.0:
				return true
		return false
	for s: Array in spans:
		var n := 9
		for face: float in [-0.5, 0.5]:
			for k in n:
				var a := PI * (k + 0.5) / n
				var rad: float = s[1] + 0.17
				var long := 0.34 + (0.12 if k == n / 2 else r.randf_range(-0.04, 0.05))
				Stones.block(tm, Vector3(float(s[0]) + cos(a) * rad, spring + float(s[2]) + sin(a) * rad * 0.94, z + face * (deep - 0.4) + face * 0.05), Vector3(0.33 * s[1], long, 0.42), "ancient_cut", Vector3(0, r.randfn(0, 1), rad_to_deg(a) - 90.0), 5, 0.05, 0.28)
		# bars, let into the stone and rusted thin at the waterline
		var x: float = s[0] - s[1] + 0.16
		while x < float(s[0]) + float(s[1]) - 0.08:
			var up: float = spring + float(s[2]) + sqrt(maxf(1.0 - pow((x - float(s[0])) / float(s[1]), 2.0), 0.0)) * float(s[1]) * 0.94 + 0.08
			var low := maxf(water - 0.35, float(height.call(x, z)) - 0.05)
			tm.tube([Vector3(x, low, z), Vector3(x + r.randf_range(-0.02, 0.02), water + 0.06, z + r.randf_range(-0.02, 0.02)), Vector3(x, up, z)], [0.022, 0.016, 0.024], "iron_rust", 6)
			x += r.randf_range(0.24, 0.29)
		tm.tube([Vector3(float(s[0]) - float(s[1]) - 0.05, spring + 0.42, z), Vector3(float(s[0]) + float(s[1]) + 0.05, spring + 0.43, z)], [0.024, 0.024], "iron_rust", 6)
	# the wall round them, course by course, left out where the water goes
	var y := -1.5
	var row := 0
	while y < 1.5:
		var ch := r.randf_range(0.26, 0.38)
		var x := x0 - 0.15 - (0.2 if row % 2 else 0.0)
		while x < x1 + 0.1:
			var l := r.randf_range(0.4, 0.8)
			var m := x + l * 0.5
			x += l
			if open.call(m, y + ch * 0.5, 0.36) or y + ch * 0.55 > float(crown.call(m)) or absf(m - mid) > 1.0 and open.call(m, y + ch * 0.5, 0.2):
				continue
			if y + ch < float(height.call(m, z)) - 0.3:
				continue
			for face: float in [-0.5, 0.5]:
				Stones.block(tm, Vector3(m, y + ch * 0.5, z + face * (deep - 0.42)), Vector3(l - 0.012, ch - 0.01, 0.42 + r.randf_range(-0.02, 0.05)), "ancient_cut" if r.randf() < 0.8 else "stone_dark_cut",
					Vector3(r.randfn(0, 1.2), r.randfn(0, 1.5), r.randfn(0, 1.0)), 4, 0.07)
		y += ch
		row += 1
	for i in 2:      # cutwaters on the piers, upstream
		var px := mid + (-1.45 if i == 0 else 1.44)
		for k in 4:
			Stones.block(tm, Vector3(px, water - 0.45 + k * 0.32, z - deep * 0.5 - 0.02 + k * 0.05), Vector3(0.4 - k * 0.03, 0.31, 0.42 - k * 0.05), "ancient_cut", Vector3(0, 45, 0), 5, 0.07)
	# what grows along the top, and a face on the middle keystone that has drunk for a thousand years
	var g := x0 - 0.1
	while g < x1:
		var l := r.randf_range(0.5, 1.1)
		if r.randf() < 0.6:
			tm.herb(["spikes", "flowers", "bush"][r.randi() % 3], Vector3(g + l * 0.4, float(crown.call(g + l * 0.4)) + 0.07, z), r.randf_range(0.5, 0.85), r.randf() * TAU, tm.Herbs.petal(r))
		g += l
	StreetArt._beast_head(tm, Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.35), Vector3(mid, 1.12, z - 0.5)), 1.0, "ancient_statue", 1)
	tm.add_shape(TownMesh.box_shape(Vector3(x1 - x0 + 0.6, 3.6, 0.86)), Transform3D(Basis(), Vector3((x0 + x1) * 0.5, -0.4, z)), "stone")
