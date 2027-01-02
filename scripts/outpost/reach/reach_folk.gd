class_name ReachFolk
extends Node3D
## People at work, on their way and at the graves on both sides of the town. Like OutpostWork: they come when the player
## is near and go when they are far off or their hours are over; TownWork moves their hands. Those who walk are led along
## their way without physics, so they cost no more than those who stand. The ground is worn where they are
## (tools/reach/bake_reach.gd paints it from POSTS and WALKS: bake again after a change here).

const West := preload("res://scripts/outpost/reach/places/west.gd")
const HERE := 120.0            ## metres: somebody is there from here on
const GONE := 150.0
const NEARLY := 1.7            ## who walks stops for you here
const WOOL := [Color("6c594a"), Color("4a4341"), Color("726551"), Color("5f6f46"), Color("653628"), Color("45566a"), Color("8a7350")]
const MOURNING := [Color("4d4440"), Color("3a3532"), Color("5a4a42"), Color("565248")]
const DAY := [6.5, 19.0]
const LONG := [5.5, 22.5]
## [place, where they stand and what they face (metres from its middle, x east, z toward the brink), what they do,
## what they are called, sex, clothes, hours, how far above the ground]
const POSTS := [
	# the Moorings: the yard full of people, on her scaffold and round her
	["shipyard", Vector2(-4.0, 5.55), Vector2(-4.0, 0.0), "hammer", "A Shipwright", "male", "folk_smith", DAY, 1.98],
	["shipyard", Vector2(4.4, 5.55), Vector2(4.4, 0.0), "hammer", "A Caulker", "female", "folk_vest", DAY, 3.98],
	["shipyard", Vector2(-2.0, -4.6), Vector2(-2.0, 0.0), "hammer", "A Caulker", "male", "folk_vest", DAY, 0.0],
	["shipyard", Vector2(-46.02, 6.7), Vector2(-46.02, 5.0), "saw", "A Sawyer", "male", "folk_vest", DAY, 0.0],
	["shipyard", Vector2(-14.6, 23.0), Vector2(-16.0, 24.0), "saw", "A Sawyer", "female", "folk_vest", DAY, 0.0],
	["shipyard", Vector2(-17.7, 24.9), Vector2(-16.0, 24.0), "hammer", "A Shipwright", "male", "folk_smith", DAY, 0.0],
	["shipyard", Vector2(-25.0, -20.0), Vector2(-35.0, -27.0), "marvel", "A Shipwright", "female", "folk_smith", DAY, 0.0],
	["shipyard", Vector2(-26.0, 20.6), Vector2(-27.0, 21.5), "wind", "A Rigger", "male", "folk_coat", DAY, 0.0],
	["harbour_gate", Vector2(-6.4, -3.6), Vector2(-6.4, -5.2), "reach", "A Porter", "male", "folk_vest", DAY, 0.0],
	["harbour_gate", Vector2(-8.6, 3.9), Vector2(-7.4, 4.6), "talk", "A Harbour-warden", "female", "folk_coat", DAY, 0.0],
	["harbour_gate", Vector2(-7.3, 4.7), Vector2(-8.6, 3.9), "talk", "A Carter", "male", "folk_smith", DAY, 0.0],
	["ropewalk", Vector2(14.0, 0.2), Vector2(15.2, 0.2), "wind", "A Ropemaker", "male", "folk_vest", DAY, 0.0],
	["sail_loft", Vector2(-3.0, 5.4), Vector2(-3.0, 4.0), "kneel", "A Sailmaker", "female", "folk_gown", DAY, 0.0],
	["sail_loft", Vector2(2.4, 5.6), Vector2(1.6, 4.2), "sew", "A Sailmaker", "male", "folk_vest", DAY, 0.0],
	# Kite Meadow
	["kites", Vector2(3.0, 1.2), Vector2(-2.0, -9.0), "fly", "A Kite-flyer", "female", "folk_vest", DAY, 0.0],
	["kites", Vector2(-1.2, 6.2), Vector2(-1.2, 5.0), "sew", "A Kite-maker", "male", "folk_coat", DAY, 0.0],
	["kites", Vector2(-3.4, 1.6), Vector2(-3.0, -8.0), "fly", "A Kite-flyer", "male", "folk_vest", DAY, 0.0],
	["kites", Vector2(5.4, -0.6), Vector2(4.0, -9.0), "marvel", "An Apprentice", "female", "folk_gown", DAY, 0.0],
	["kites", Vector2(8.8, 1.4), Vector2(7.5, 0.5), "stir", "A Kite-maker", "female", "folk_gown", DAY, 0.0],
	# the orchard, the mills, the beacon
	["wreck_a", Vector2(-2.4, -13.2), Vector2(0.8, -15.0), "marvel", "An Orchard-keeper", "female", "folk_gown", DAY, 0.0],
	["wreck_b", Vector2(3.0, 13.2), Vector2(4.4, 12.0), "sweep", "An Orchard-keeper", "male", "folk_vest", DAY, 0.0],
	["mill_a", Vector2(-32.6, -15.0), Vector2(-31.4, -14.4), "kneel", "A Reaper", "female", "folk_gown", DAY, 0.0],
	["mill_b", Vector2(-32.8, 13.4), Vector2(-31.6, 14.2), "kneel", "A Reaper", "female", "folk_gown", DAY, 0.0],
	["mill_b", Vector2(-31.0, 17.6), Vector2(-29.0, 18.4), "sweep", "A Reaper", "male", "folk_vest", DAY, 0.0],
	["mill_b", Vector2(7.6, 1.2), Vector2(7.6, -0.8), "reach", "A Miller", "male", "folk_smith", DAY, 0.0],
	["beacon", Vector2(-8.8, 4.6), Vector2(-7.0, 3.0), "sweep", "A Beacon-keeper", "female", "folk_coat", LONG, 0.0],
	# the Long Rest
	["lychgate", Vector2(3.4, 4.6), Vector2(4.4, 3.6), "talk", "A Widow", "female", "folk_gown", LONG, 0.0],
	["lychgate", Vector2(4.5, 3.5), Vector2(3.4, 4.6), "mourn", "A Brother", "male", "folk_coat", LONG, 0.0],
	["rows_a", 21, 0, "kneel", "A Mourner", "female", "folk_gown", LONG, 0.0],
	["rows_a", 44, 0, "mourn", "A Mourner", "male", "folk_coat", LONG, 0.0],
	["rows_a", 6, 0, "sweep", "A Grave-tender", "male", "folk_vest", DAY, 0.0],
	["rows_b", 14, 0, "mourn", "A Mourner", "female", "folk_coat", LONG, 0.0],
	["rows_b", 38, 0, "kneel", "A Mourner", "male", "folk_vest", LONG, 0.0],
	["rows_b", 60, 0, "sweep", "A Grave-tender", "female", "folk_gown", DAY, 0.0],
	["kindled", Vector2(1.6, -6.4), Vector2(0.4, 0.0), "mourn", "A Mourner", "female", "folk_gown", LONG, 0.0],
	["kindled", Vector2(-2.2, -5.4), Vector2(-0.6, 0.0), "kneel", "A Mourner", "male", "folk_coat", LONG, 0.0],
	["vigil", Vector2(-1.7, 14.6), Vector2(-0.4, 0.0), "kneel", "A Pilgrim", "female", "folk_gown", LONG, 0.0],
	["vigil", Vector2(1.9, 15.8), Vector2(0.4, 0.0), "kneel", "A Pilgrim", "male", "folk_coat", LONG, 0.0],
	["vigil", Vector2(-2.6, 20.4), Vector2(-0.4, 0.0), "mourn", "A Pilgrim", "male", "folk_vest", LONG, 0.0],
	["barrow_2", Vector2(-1.6, -25.0), Vector2(0.0, -20.0), "marvel", "A Pilgrim", "male", "folk_coat", LONG, 0.0],
	["barrow_1", Vector2(2.0, 24.4), Vector2(1.0, 21.0), "sweep", "A Grave-tender", "male", "folk_vest", DAY, 0.0],
	["willows", Vector2(4.0, -19.0), Vector2(1.0, -9.5), "kneel", "A Lantern-lighter", "female", "folk_gown", LONG, 0.0],
	["willows", Vector2(-3.4, -20.6), Vector2(-1.0, -9.5), "mourn", "A Mourner", "male", "folk_coat", LONG, 0.0],
	["last_bell", Vector2(3.2, 3.4), Vector2(-20.0, 8.0), "mourn", "A Pilgrim", "female", "folk_coat", LONG, 0.0],
	["last_bell", Vector2(-17.6, -2.2), Vector2(-21.0, -3.0), "kneel", "A Pilgrim", "male", "folk_gown", LONG, 0.0],
	# the western farms
	["farm_wicks", Vector2(2.2, 2.6), Vector2(2.6, 6.0), "kneel", "A Lantern-grower", "female", "folk_gown", DAY, 0.0],
	["farm_wicks", Vector2(-2.6, -13.2), Vector2(-4.6, -12.0), "sweep", "A Lantern-grower", "male", "folk_vest", DAY, 0.0],
	["farm_ears", Vector2(0.9, -20.3), Vector2(0.4, -40.0), "marvel", "A Listener", "female", "folk_coat", LONG, 0.0],
	["farm_ears", Vector2(5.4, -2.2), Vector2(5.0, -6.0), "kneel", "A Listener", "male", "folk_vest", DAY, 0.0],
	["farm_bones", Vector2(-2.4, 3.6), Vector2(-2.8, 8.0), "kneel", "A Bone-reaper", "male", "folk_vest", DAY, 0.0],
	["farm_bones", Vector2(0.6, -13.4), Vector2(-1.6, -14.6), "sweep", "A Thresher", "female", "folk_gown", DAY, 0.0],
	["wagon_w2", Vector2(3.4, 5.4), Vector2(2.0, 4.6), "stir", "A Carter", "male", "folk_vest", DAY, 0.0],
	# the farms of the east
	["farm_e0", Vector2(-7.9, -11.4), Vector2(-6.4, -12.8), "kneel", "A Flag-cutter", "female", "folk_gown", DAY, 0.0],
	["farm_e1", Vector2(3.4, -9.9), Vector2(5.0, -8.2), "wind", "A Gourd-keeper", "male", "folk_vest", DAY, 0.0],
	["farm_e1", Vector2(10.6, 0.4), Vector2(11.4, 2.0), "sew", "A Gourd-keeper", "female", "folk_gown", DAY, 0.0],
	["farm_e2", Vector2(7.0, -8.3), Vector2(8.6, -6.6), "reach", "A Leaf-curer", "male", "folk_vest", DAY, 0.0],
	["farm_e3", Vector2(3.9, -8.3), Vector2(4.5, -6.6), "stir", "A Root-washer", "female", "folk_gown", DAY, 0.0],
]
## To and fro: [place, points from its middle ([] = along the Long Walk from x to x), what they carry, called, sex, clothes, pace, hours]
const WALKS := [
	["shipyard", [Vector2(-41.0, 7.5), Vector2(-30.0, 11.0), Vector2(-19.5, 19.5), Vector2(-9.0, 20.0)], "shoulder", "A Shipwright", "male", "folk_smith", 1.15, DAY],
	["harbour_gate", [Vector2(-34.0, 1.2), Vector2(-16.0, 1.0), Vector2(0.0, 1.0), Vector2(16.0, 1.0)], "shoulder", "A Porter", "male", "folk_vest", 1.2, DAY],
	["ropewalk", [Vector2(-14.0, 3.6), Vector2(0.0, 4.2), Vector2(15.0, 3.6)], "", "A Ropemaker", "female", "folk_vest", 0.8, DAY],
	["mill_b", [Vector2(7.2, 4.4), Vector2(1.0, 11.0), Vector2(-9.0, 26.0)], "shoulder", "A Miller's Hand", "male", "folk_vest", 1.1, DAY],
	["wreck_a", [Vector2(1.0, -13.0), Vector2(6.0, -20.0), Vector2(8.0, -36.0)], "carry", "An Apple-picker", "female", "folk_vest", 1.1, DAY],
	["willows", [Vector2(12.0, -22.0), Vector2(0.0, -21.0), Vector2(-11.0, -16.0)], "", "A Mourner", "female", "folk_coat", 0.75, LONG],
	["", [340.0, 560.0], "shoulder", "A Porter", "male", "folk_vest", 1.3, DAY],
	["", [600.0, 860.0], "carry", "A Farmhand", "female", "folk_gown", 1.2, DAY],
	["", [930.0, 1250.0], "", "A Kite-maker", "male", "folk_coat", 1.35, DAY],
	["", [1480.0, 1740.0], "carry", "A Farmhand", "male", "folk_vest", 1.2, DAY],
	["", [-330.0, -600.0], "", "A Mourner", "male", "folk_coat", 1.0, LONG],
	["", [-460.0, -700.0], "", "A Mourner", "female", "folk_gown", 0.95, LONG],
	["", [-930.0, -1240.0], "", "A Pilgrim", "female", "folk_coat", 1.15, LONG],
	["", [-1260.0, -1660.0], "", "A Pilgrim", "male", "folk_vest", 1.2, LONG],
	["farm_e0", [Vector2(-13.0, -11.6), Vector2(-7.0, -9.8), Vector2(-1.5, -9.4), Vector2(3.4, -5.0)], "carry", "A Farmhand", "male", "folk_vest", 1.0, DAY],
	["farm_e3", [Vector2(0.4, -3.4), Vector2(0.0, -7.0), Vector2(3.0, -11.2), Vector2(6.0, -11.6)], "carry", "A Farmhand", "male", "folk_vest", 1.0, DAY],
]

var player: Node3D
var folk: Array = []           ## POSTS, then WALKS: an Adventurer or null
var making := false
var _spots: Array[Transform3D] = []
var _roads: Array[Curve3D] = []
var _gone: Array[float] = []   ## walkers: how far each has walked
var _look := 0.0
var _t := 0.0


func _ready() -> void:
	name = "ReachFolk"
	folk.resize(POSTS.size() + WALKS.size())
	for i in POSTS.size():
		_spots.append(spot(i))
	for i in WALKS.size():
		var road := Curve3D.new()
		road.bake_interval = 0.5
		for p in walk(i):
			road.add_point(Vector3(p.x, ReachShape.ground(p.x, p.y), p.y))
		_roads.append(road)
		_gone.append(road.get_baked_length() * fposmod(i * 0.618 + 0.3, 2.0))


## Where somebody of POSTS stands, feet on the ground.
static func spot(i: int) -> Transform3D:
	var post: Array = POSTS[i]
	var c := ReachPlaces.at(post[0])
	var at: Vector2
	var to: Vector2
	if post[1] is int:         # before one of the stones of a graveyard
		var stones := West.rows(c, 0.0 if post[0] == "rows_a" else 1.9, 61 if post[0] == "rows_a" else 62, ReachShape.ground)
		var s: Transform3D = stones[int(post[1]) % stones.size()][1]
		var out := s.origin + s.basis.z.normalized() * (1.15 if post[3] == "kneel" else 1.45)
		at = Vector2(out.x, out.z)
		to = Vector2(s.origin.x, s.origin.z)
	else:
		at = c + post[1]
		to = c + post[2]
	var feet := Vector3(at.x, ReachShape.ground(at.x, at.y), at.y)
	if float(post[8]) > 0.0:    # on a floor over level ground
		feet.y = ReachShape.ground(c.x, c.y) + float(post[8])
	return Transform3D(Basis.looking_at(Vector3(to.x - at.x, 0, to.y - at.y)), feet)


## The way of somebody of WALKS, a point every few steps.
static func walk(i: int) -> PackedVector2Array:
	var w: Array = WALKS[i]
	var out := PackedVector2Array()
	if w[0] == "":
		var n := int(absf(w[1][1] - w[1][0]) / 3.0)
		for k in n + 1:
			var x := lerpf(w[1][0], w[1][1], float(k) / n)
			out.append(Vector2(x, ReachShape.road(x) + (1.1 if i % 2 else -1.1) + 0.4 * sin(x * 0.07)))
		return out
	var bend := Curve2D.new()
	var on: Array = w[1]
	for k in on.size():
		var lean: Vector2 = (on[mini(k + 1, on.size() - 1)] - on[maxi(k - 1, 0)]) * 0.17
		bend.add_point(ReachPlaces.at(w[0]) + on[k], -lean, lean)
	return bend.tessellate_even_length(5, 2.0)


static var _worn := PackedVector2Array()

## Does somebody stand or walk here (the graves aside: nothing grows between them anyway)?
static func busy(p: Vector2, within: float) -> bool:
	if _worn.is_empty():
		var out := PackedVector2Array()
		for post: Array in POSTS:
			if post[1] is Vector2:
				out.append(ReachPlaces.at(post[0]) + post[1])
		for i in WALKS.size():
			if WALKS[i][0] != "":
				out.append_array(walk(i))
		_worn = out
	for q in _worn:
		if absf(q.x - p.x) < within and q.distance_to(p) < within:
			return true
	return false


func _where(i: int) -> Vector3:
	if i < POSTS.size():
		return _spots[i].origin
	var road := _roads[i - POSTS.size()]
	return road.sample_baked(pingpong(_gone[i - POSTS.size()], road.get_baked_length()))


func _wanted(i: int) -> bool:
	var hours: Array = POSTS[i][7] if i < POSTS.size() else WALKS[i - POSTS.size()][7]
	return WorldTime.hour() >= hours[0] and WorldTime.hour() < hours[1] and not Combat.accord_failing


func _process(delta: float) -> void:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	_look -= delta
	if _look <= 0.0:
		_look = 0.4
		if absf(player.global_position.x) > ReachShape.FROM - HERE:
			_come_and_go()
		elif folk.any(func(a: Variant) -> bool: return a != null):
			_come_and_go()
	_t += delta
	var cam := get_viewport().get_camera_3d()
	var eye := cam.global_position if cam else player.global_position
	for i in folk.size():
		var a: Adventurer = folk[i]
		if a == null:
			continue
		if i >= POSTS.size():
			_lead(i - POSTS.size(), a, delta)
		if a.look and a.look.anim_frame and eye.distance_squared_to(a.global_position) < 6400.0:
			if a.get_meta("work", "") in ["saw", "smith"]:
				a.set_meta("arm", 0.5 - 0.5 * cos(PI * _t / 0.42) if fposmod(_t + i * 3.0, 11.0) < 6.5 else 0.0)
			TownWork.act(a, _t, player.global_position if player.global_position.distance_squared_to(a.global_position) < 30.0 else Vector3.INF)


## One step along the way, and round at its end. They wait for whoever stands before them.
func _lead(k: int, a: Adventurer, delta: float) -> void:
	var road := _roads[k]
	var long := road.get_baked_length()
	var pace := float(WALKS[k][6])
	var back := fposmod(_gone[k], long * 2.0) > long
	var at := road.sample_baked(pingpong(_gone[k], long))
	var next := road.sample_baked(pingpong(_gone[k] + 0.6, long))
	var dir := (next - at) * Vector3(1, 0, 1)
	if dir.length() < 0.2:
		dir = (road.sample_baked(long - 1.0 if back else 1.0) - at) * Vector3(1, 0, 1)
	dir = dir.normalized()
	var you := (player.global_position - a.global_position) * Vector3(1, 0, 1)
	if you.length() < NEARLY and you.dot(dir) > 0.0 and absf(player.global_position.y - a.global_position.y) < 2.0:
		a.velocity = Vector3.ZERO
		return
	_gone[k] += pace * delta
	a.velocity = dir * pace
	a.global_position = at
	a.rotation.y = lerp_angle(a.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-5.0 * delta))


## How many who should be here by now are not (pictures wait for them).
func missing() -> int:
	var n := 0
	for i in folk.size():
		if folk[i] == null and _wanted(i) and player.global_position.distance_to(_where(i)) < HERE:
			n += 1
	return n


func settle() -> void:
	_look = 0.0


func _come_and_go() -> void:
	var next := -1
	var least := HERE
	for i in folk.size():
		var d := player.global_position.distance_to(_where(i))
		if folk[i] == null:
			if d < least and _wanted(i):
				least = d
				next = i
		elif d > GONE or Combat.accord_failing or not _wanted(i) and not Adventurer.in_view(player, _where(i)):
			(folk[i] as Node).queue_free()
			folk[i] = null
	if next >= 0 and not making:
		_hire(next)


func _hire(i: int) -> void:
	making = true
	var walks := i >= POSTS.size()
	var w: Array = WALKS[i - POSTS.size()] if walks else []
	var what: String = w[2] if walks else POSTS[i][3]
	var called: String = w[3] if walks else POSTS[i][4]
	var sex: String = w[4] if walks else POSTS[i][5]
	var garb: String = w[5] if walks else POSTS[i][6]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("reach %d %s" % [i, called])
	var hair: Color = [Color(0.10, 0.08, 0.07), Color(0.30, 0.19, 0.11), Color(0.52, 0.34, 0.17), Color(0.44, 0.17, 0.08), Color(0.55, 0.53, 0.50)][rng.randi() % 5]
	var a := TownFolk._body("candlewake", called, sex, "life", rng.randf_range(24.0, 64.0),
		{"hair_style": rng.randi() % 5 if sex == "female" else [0, 2, 3, 5, 7, 9, 11, 12][rng.randi() % 8], "hair_color": hair, "skin": rng.randi() % 5,
		"beard": rng.randi() % 3 if sex == "male" else 0, "height": rng.randf_range(0.94, 1.06)})
	a.name = "Reach_%d" % i
	a.set_meta("town_id", ("farm" if walks and String(w[0]).begins_with("farm_") else "market") if what == "carry" else "candlewake")      # nobody grows apples at the farms
	a.set_meta("wear", [])
	var wool: Array = MOURNING if called in ["A Mourner", "A Pilgrim", "A Widow", "A Brother"] else WOOL
	a.set_meta("garb", [garb, wool[rng.randi() % wool.size()]])
	add_child(a)
	a.global_position = _where(i)
	var whole := await TownFolk.make(a)
	making = false
	_look = minf(_look, 0.05)
	if not whole:
		return
	a.remove_from_group("npcs")        # no strolling, no greeting, no duels
	TownWork.begin(a, what, Transform3D(a.global_basis, _where(i)) if walks else _spots[i], i)
	folk[i] = a
