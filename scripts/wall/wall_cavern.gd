class_name WallCavern
extends Node3D
## The great fissure in the Wall and the caves behind it (Noah, Dec 20).
##
## One gaping crack splits the foot of the Wall (TheWall fissure_x: the face
## mesh leaves it open). Behind it the rock is a cave you wander through:
## winding tunnels between chambers, forks, a few dead ends. The 20 shafts
## start as plain doorways cut into the cave walls (CarvedDoorway): the easy
## lands near the crack, the hard ones deep in.
##
## The plan of the cave is one signed distance field (air < 0): the crack,
## chambers and winding tunnels as noisy shapes, cut by an uneven floor, minus a
## few rock columns, plus a short tunnel behind every doorway. It decides where
## the doorways and the floor are. What you see and bump into is modelled from
## it by tools/cave (CaveModel), out to the Wall's face and round its edge.
##
## Local frame = the outpost's (OutpostBuilder adds this at its origin): the
## Wall's face is at z = FACE_Z, the cave lies behind it (-z).

const Pace := preload("res://scripts/ui/loading/load_pace.gd")

const FACE_Z := -300.0
const HW0 := 11.0            ## fissure half width at the foot
const TOP := 95.0            ## fissure height on the face
const CRACK_END := -372.0    ## where the crack's slot gives way to the tunnels
const DOOR_FACE := 0.7       ## the rock face lies this far behind a doorway's surround
const DOOR_TOP := 11.0       ## clear height before a doorway (its name stone ends at 9.4)

## Chambers: [centre, radii, doors]. Ordered from the crack inward; doors
## fill in this order, so the easy lands are nearest the crack.
const ROOMS := [
	[Vector3(0, 7, -392), Vector3(24, 12, 18), 2],     # first hall, behind the crack
	[Vector3(-58, 6, -420), Vector3(19, 10, 16), 3],   # west hall
	[Vector3(52, 7, -438), Vector3(22, 11, 17), 3],    # east hall
	[Vector3(-30, 6, -498), Vector3(16, 9, 18), 2],    # low gallery
	[Vector3(-96, 8, -505), Vector3(17, 12, 15), 2],   # far west, up a rise
	[Vector3(70, 9, -525), Vector3(20, 14, 18), 2],    # the deep hall
	[Vector3(10, 7, -590), Vector3(18, 10, 16), 2],    # the last chamber
]
## Tunnels: [room a, room b, radius]. Each winds between them.
const LINKS := [[0, 1, 6.5], [0, 2, 7.0], [1, 3, 6.0], [1, 4, 5.5], [2, 5, 6.5], [3, 6, 6.0], [5, 6, 5.5], [3, 2, 5.0]]
## Dead-end passages to wander into: [from room, toward].
const SPURS := [[4, Vector3(-120, 6, -560)], [2, Vector3(105, 6, -412)], [6, Vector3(-40, 5, -630)]]
## The four gates to the lands of the north (Noah, Dec 31), after the sixteen: at the back of a hall
## ("room") or where a dead end ends ("spur", an index into SPURS). Easiest first, like the rest.
const LATE_DOORS := [["spur", 1], ["spur", 0], ["room", 5], ["spur", 2]]
const EARLY := 16
## Rock columns left standing in the halls: [x, z, radius].
const COLUMNS := [[-6, -398, 3.2], [58, -446, 3.6], [74, -520, 3.0], [-62, -414, 2.6]]

var fx := 0.0
var shape: WallShape
var doors: Array = []

var _noise := FastNoiseLite.new()
var _caps: Array = []        # [a: Vector3, b: Vector3, r: float, bounds: AABB]
var _door_spots: Array = []  # [pos: Vector3, out: Vector3]
var _pads: Array = []        # doorways as the field sees them: [pos, out, bounds: AABB]
## For walk tests: the bends of each tunnel (Vector2i(room a, room b) ->
## points a..b, cave-local) and which room each doorway opens from.
var tunnels := {}
var door_rooms: Array[int] = []
var door_spurs := {}          # doorway -> the dead end it stands in (points from its hall outward)
var _spur_ways: Array[PackedVector3Array] = []
var _body: StaticBody3D


## spawns: BeyondTravel spawn keys, easiest first.
func build(p_fx: float, p_shape: WallShape, spawns: Array) -> void:
	plan(p_fx, p_shape, spawns.size())
	_body = StaticBody3D.new()
	_body.name = "Collision"
	add_child(_body)
	var model := CaveModel.new()
	model.name = "Model"
	add_child(model)
	await model.build(_body, spawns)
	CaveDressing.dress(self)
	await Pace.rest("cavern: dressing")
	for k in mini(spawns.size(), _door_spots.size()):
		var spot: Array = _door_spots[k]
		var d := CarvedDoorway.new()
		d.name = "Door%02d" % (k + 1)
		add_child(d)
		d.position = spot[0]
		var out: Vector3 = spot[1]
		d.rotation.y = atan2(out.x, out.z)   # +z out of the doorway, into the cave
		doors.append(d)
	CaveDressing.shade_from_sun(self)


## Works out where the tunnels and the doorways go (no nodes yet).
func plan(p_fx: float, p_shape: WallShape, doorways: int) -> void:
	fx = p_fx
	shape = p_shape
	_noise.seed = 4177
	_noise.frequency = 0.07
	_noise.fractal_octaves = 3
	_plan_tunnels()
	_plan_doors(doorways)


# ------------------------------------------------------------------ the field

## Floor height: uneven everywhere, level with the outpost at the face.
## At the face it starts a little under the outpost ground, so the rock's
## edge never stands up as a lip (it was a 0.2 m, 65 degree ledge that
## stopped everyone walking into the fissure).
func floor_y(x: float, z: float) -> float:
	var ramp := smoothstep(FACE_Z, FACE_Z - 30.0, z)
	# Just under the outpost ground in front of the face, just over it inside
	# (no lip to trip on, and the grass doesn't show through the cave floor).
	var y := lerpf(-0.2, 0.1, smoothstep(FACE_Z + 2.0, FACE_Z - 2.0, z)) + ramp * (1.22 + 0.75 * _noise.get_noise_2d(x * 1.3, z * 1.3) + 0.35 * _noise.get_noise_2d(x * 5.0, z * 5.0))
	# Level before each doorway and along its passage, so no sill is buried.
	for pad: Array in _pads:
		var at: Vector3 = pad[0]
		var out: Vector3 = pad[1]
		var dx := x - at.x
		var dz := z - at.z
		if absf(dx) > 24.0 or absf(dz) > 24.0:
			continue
		var along := dx * out.x + dz * out.z
		var across := dx * out.z - dz * out.x
		var off := Vector2(maxf(absf(across) - 6.5, 0.0), along - clampf(along, -14.0, 6.0)).length()
		y = lerpf(at.y - 0.05, y, smoothstep(0.0, 6.0, off))
	return y


## The rock round a doorway: a flat face just behind the carved surround (the
## surround stands proud of it all round), clear air before it, and a square
## passage behind. Smooth, so the noise never eats into the carving.
func _door_field(p: Vector3, pad: Array) -> float:
	var at: Vector3 = pad[0]
	var out: Vector3 = pad[1]
	var r := p - at
	var along := r.x * out.x + r.z * out.z
	var across := absf(r.x * out.z - r.z * out.x)
	# Bay: from the face out into the cave, narrowing upward like a niche.
	var wide := 6.4 - maxf(r.y - 7.0, 0.0) * 0.35
	var bay := maxf(maxf(across - wide, r.y - DOOR_TOP), maxf(-DOOR_FACE - along, along - 7.0))
	var hall := maxf(maxf(across - 3.3, r.y - 7.2), maxf(-CarvedDoorway.DEPTH - 1.0 - along, along - 1.0))
	return minf(bay, hall)


static func _seg(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var t := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


## Signed distance to the rock: < 0 in the air of the cave.
func sdf(p: Vector3) -> float:
	var d := 1e9
	# The crack: a slot shaped like the hole in the face, its top sinking inward.
	if p.z > CRACK_END - 6.0:
		var t := clampf((FACE_Z - p.z) / (FACE_Z - CRACK_END), 0.0, 1.0)
		var top := lerpf(TOP, 26.0, pow(t, 0.8))
		var yf := clampf(p.y, 0.0, top) * TOP / top
		var half := shape.fissure_half(minf(yf, TOP - 0.01)) + 1.0
		d = maxf(absf(p.x - shape.fissure_centre(yf)) - half, p.y - top)
		d = maxf(d, p.z - (FACE_Z + 3.0))
		d = maxf(d, CRACK_END - 6.0 - p.z)
	for r: Array in ROOMS:
		var rad: Vector3 = r[1]
		var q: Vector3 = (p - (r[0] as Vector3)) / rad
		d = minf(d, (q.length() - 1.0) * minf(rad.x, rad.y))
	for c: Array in _caps:
		var bb: AABB = c[3]
		if bb.has_point(p):
			d = minf(d, _seg(p, c[0], c[1]) - float(c[2]))
	var door := 1e9
	for pad: Array in _pads:
		if (pad[2] as AABB).has_point(p):
			door = minf(door, _door_field(p, pad))
	# Deep in the rock: nothing near can cross the surface (noise is +-1.6),
	# so skip the costly part.
	if d > 4.5 and door > 4.5:
		return minf(d, door)
	# Rough walls.
	d += 1.6 * _noise.get_noise_3d(p.x, p.y * 1.4, p.z)
	d = minf(d, door)
	# The floor: nothing below it.
	d = maxf(d, floor_y(p.x, p.z) - p.y)
	for col: Array in COLUMNS:
		var r := float(col[2]) * (1.0 + 0.5 * smoothstep(4.0, 0.0, p.y) + 0.4 * smoothstep(10.0, 22.0, p.y))
		d = maxf(d, r - Vector2(p.x - float(col[0]), p.z - float(col[1])).length())
	return d


## A capsule of air, with the box beyond which it can't matter (see sdf()).
func _cap(a: Vector3, b: Vector3, r: float) -> void:
	var bb := AABB(a, Vector3.ZERO).expand(b).grow(r + 5.0)
	_caps.append([a, b, r, bb])


func _plan_tunnels() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4177
	_cap(Vector3(fx, 7, CRACK_END - 4.0), ROOMS[0][0], 9.0)   # from the crack into the first hall
	for l: Array in LINKS:
		tunnels[Vector2i(l[0], l[1])] = _wind(ROOMS[l[0]][0], ROOMS[l[1]][0], float(l[2]), rng)
	for s: Array in SPURS:
		_spur_ways.append(_wind(ROOMS[s[0]][0], s[1], 4.5, rng))


## A tunnel that wanders between a and b in a few bends.
func _wind(a: Vector3, b: Vector3, r: float, rng: RandomNumberGenerator) -> PackedVector3Array:
	var pts := PackedVector3Array([a])
	var n := 4
	var side := Vector3(-(b - a).z, 0, (b - a).x).normalized()
	var prev := a
	for i in range(1, n + 1):
		var p := a.lerp(b, float(i) / n)
		if i < n:
			p += side * rng.randf_range(-0.22, 0.22) * a.distance_to(b) + Vector3(0, rng.randf_range(-1.5, 2.5), 0)
		_cap(prev, p, r * rng.randf_range(0.85, 1.15))
		prev = p
		pts.append(p)
	return pts


## Doorways: in each room, march out from the middle until the rock, then cut
## a short tunnel behind each door into the field. Easy lands get the first.
func _plan_doors(all: int) -> void:
	var n := mini(all, EARLY)      # these stand where people have learned to find them
	var rng := RandomNumberGenerator.new()
	rng.seed = 991
	# Doorway 0 (the first, lowest gate) is cut into the side of the crack
	# itself, the first thing you pass on the way in (Noah, Dec 21).
	if n > 0:
		for z: float in [-338.0, -346.0, -330.0, -354.0]:
			if not _door_spots.is_empty():
				break
			for sx: float in [-1.0, 1.0]:
				if _try_door(Vector3(shape.fissure_centre(2.5), 0, z), Vector3(sx, 0, 0), 0):
					break
	for pass_i in 4:
		for ri in ROOMS.size():
			var room: Array = ROOMS[ri]
			var c: Vector3 = room[0]
			var want := int(room[2]) if pass_i == 0 else 1
			var placed := 0
			var tries := 0
			while placed < want and tries < 30 and _door_spots.size() < n:
				tries += 1
				var dir := Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU)
				if _try_door(Vector3(c.x, 0, c.z), dir, ri):
					placed += 1
	for k in all - n:
		_late_door(LATE_DOORS[k], rng)
	if _door_spots.size() < all:
		push_warning("WallCavern: only %d of %d doorways found room" % [_door_spots.size(), all])


func _late_door(spot: Array, rng: RandomNumberGenerator) -> void:
	if spot[0] == "room":
		var c: Vector3 = ROOMS[spot[1]][0]
		for t in 200:
			if _try_door(Vector3(c.x, 0, c.z), Vector3.FORWARD.rotated(Vector3.UP, rng.randf() * TAU), spot[1]):
				return
		return
	var way: PackedVector3Array = _spur_ways[spot[1]]
	var end := way[way.size() - 1]
	var on := (end - way[way.size() - 2]) * Vector3(1, 0, 1)
	for t in 24:      # straight on where the way ends, or a little to one side
		var turn := deg_to_rad(7.0) * ceilf(t * 0.5) * (1.0 if t % 2 else -1.0)
		if _try_door(Vector3(end.x, 0, end.z), on.normalized().rotated(Vector3.UP, turn), SPURS[spot[1]][0]):
			door_spurs[_door_spots.size() - 1] = way
			return


## Walks from `from` along `dir` to the rock and cuts a doorway there if the
## rock behind is solid and no other doorway is near. True when placed.
func _try_door(from: Vector3, dir: Vector3, room: int) -> bool:
	var p := from
	var hit := false
	for step in 90:
		p += dir * 0.5
		p.y = floor_y(p.x, p.z) + 2.5
		if sdf(p) > 0.0:
			hit = true
			break
	if not hit:
		return false
	p -= dir * 1.2
	p.y = floor_y(p.x, p.z)
	# Solid rock behind (not a tunnel mouth), and not crowding another door.
	if sdf(p + dir * 6.0 + Vector3(0, 2.5, 0)) < 1.5:
		return false
	for s: Array in _door_spots:
		if (s[0] as Vector3).distance_to(p) < 12.0:
			return false
	# The carved face is flat and 9 m wide: rock all round the passage too.
	var side := Vector3(-dir.z, 0, dir.x)
	for q: Vector3 in [dir * 11.0, dir * 5.0 + side * 5.0, dir * 5.0 - side * 5.0]:
		if sdf(p + q + Vector3(0, 3.0, 0)) < 0.8:
			return false
	_door_spots.append([p, -dir])
	door_rooms.append(room)
	_pads.append([p, -dir, AABB(p - Vector3(16, 4, 16), Vector3(32, DOOR_TOP + 9.0, 32))])
	return true
