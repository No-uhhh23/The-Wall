extends Node3D
## People of the outpost at their work, so that what is heard has somebody who
## makes it: a smith's hand at the open forge, a sawyer beside the bow shop, and
## of an evening guests at the tables of the inn and the tavern (TownWork moves
## their hands, as in the towns beyond). They come when the player is near and go
## when their hours are over. OutpostSound plays what they do.

## The hammer has come down on the anvil. `hard` 0..1.
signal struck(at: Vector3, hard: float)
## A run of STROKES strokes of the saw begins, one every STROKE seconds.
signal sawing(at: Vector3)

const HERE := 46.0             # metres: somebody is there from here on
const GONE := 60.0
const INDOORS := 0.74          # of that for guests behind walls
## One blow of the hammer: seconds from one to the next, and when in it the arm comes down.
## The hand follows the pose a little later; the ring waits for it (tests/outpost_sound_test.gd).
const BLOW := 0.96
const DOWN := 0.80
const LAG := 0.09
const BLOWS := [4, 9]
const REST := [8.0, 25.0]
const STROKE := 0.42           # tools/sfx/outpost.py, saw()
const STROKES := 11
const WOOL := [Color("6c594a"), Color("4a4341"), Color("726551"), Color("5f6f46"), Color("653628"), Color("45566a"), Color("8a7350")]
## Who, what, in which house's own space (feet, and what they face), from which hour
## to which. The seats are the stools TownBuilding._tavern puts round its tables.
const POSTS := [
	{"what": "smith", "house": "Emberforge", "at": Vector3(-6.72, 0, 1.35), "to": Vector3(-7.5, 0, 1.35), "hours": [7.0, 18.5], "called": "A Striker", "sex": "male", "garb": "folk_smith"},
	{"what": "saw", "house": "Fletcher", "at": Vector3(-2.75, 0, 6.25), "to": Vector3(-2.75, 0, 7.0), "hours": [8.0, 18.0], "called": "A Sawyer", "sex": "male", "garb": "folk_vest"},
	{"what": "table", "house": "LastHearthInn", "at": Vector3(1.894, 0.06, -1.416), "to": Vector3(1.046, 0, -1.845), "hours": [17.0, 23.2], "called": "A Carter", "sex": "male", "garb": "folk_coat"},
	{"what": "table", "house": "LastHearthInn", "at": Vector3(1.238, 0.06, -2.775), "to": Vector3(1.046, 0, -1.845), "hours": [17.6, 22.8], "called": "A Wool-buyer", "sex": "female", "garb": "folk_gown"},
	{"what": "table", "house": "LastHearthInn", "at": Vector3(-2.640, 0.06, -1.381), "to": Vector3(-1.979, 0, -2.063), "hours": [18.0, 23.0], "called": "A Quarryman", "sex": "male", "garb": "folk_vest"},
	{"what": "table", "house": "LastHearthInn", "at": Vector3(-2.393, 0.06, -2.918), "to": Vector3(-1.979, 0, -2.063), "hours": [18.0, 23.0], "called": "A Tinker", "sex": "female", "garb": "folk_vest"},
	{"what": "table", "house": "LedgeTavern", "at": Vector3(-4.070, 0.06, -0.109), "to": Vector3(-3.384, 0, -0.766), "hours": [17.0, 23.4], "called": "A Roofer", "sex": "male", "garb": "folk_vest"},
	{"what": "table", "house": "LedgeTavern", "at": Vector3(-3.765, 0.06, -1.637), "to": Vector3(-3.384, 0, -0.766), "hours": [17.4, 23.4], "called": "A Washerwoman", "sex": "female", "garb": "folk_gown"},
	{"what": "table", "house": "LedgeTavern", "at": Vector3(-0.452, 0.06, -1.608), "to": Vector3(-0.068, 0, -0.740), "hours": [18.0, 23.0], "called": "A Drover", "sex": "male", "garb": "folk_coat"},
	{"what": "table", "house": "LedgeTavern", "at": Vector3(0.764, 0.06, -0.282), "to": Vector3(-0.068, 0, -0.740), "hours": [18.0, 23.0], "called": "A Glazier", "sex": "male", "garb": "folk_coat"},
]

var player: Node3D
var folk: Array = []            # for each of POSTS an Adventurer or null
var _spots: Array = []          # for each a Transform3D in the world, or null
var _things := {}               # post -> what stands there for the work
var _making := false
var _look := 0.0
var _t := 0.0
var _town: Node
# the hammer
var _rest := 4.0
var _left := 0
var _beat := 0.0
var _hard := 1.0
var _rang := true
# the saw
var _saw_rest := 7.0
var _saw_t := -1.0


func _ready() -> void:
	folk.resize(POSTS.size())
	_spots.resize(POSTS.size())


## How many are at it in this house just now.
func at_work(house: String, what: String) -> int:
	var n := 0
	for i in POSTS.size():
		if POSTS[i].house == house and POSTS[i].what == what and folk[i] != null:
			n += 1
	return n


func _reach(i: int) -> float:
	return INDOORS if POSTS[i].what == "table" else 1.0


func _wanted(i: int) -> bool:
	var h := WorldTime.hour()
	return h >= POSTS[i].hours[0] and h < POSTS[i].hours[1] and not Combat.accord_failing


func _process(delta: float) -> void:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	_t += delta
	_look -= delta
	if _look <= 0.0:
		_look = 0.4
		_come_and_go()
	_hammer(delta)
	_saw(delta)
	var cam := get_viewport().get_camera_3d()
	for a: Variant in folk:
		if a != null and a.look and a.look.anim_frame and (cam == null or cam.global_position.distance_squared_to(a.global_position) < 2500.0):
			TownWork.act(a, _t, Vector3.INF)


func _come_and_go() -> void:
	if _town == null and not _find():
		return
	var next := -1
	var least := INF
	for i in POSTS.size():
		if _spots[i] == null:
			continue
		var d: float = player.global_position.distance_to((_spots[i] as Transform3D).origin)
		if folk[i] == null:
			if d < minf(least, HERE * _reach(i)) and _wanted(i):
				least = d
				next = i
		elif d > GONE * _reach(i) or Combat.accord_failing or not _wanted(i) and not Adventurer.in_view(player, (_spots[i] as Transform3D).origin):
			folk[i].queue_free()
			folk[i] = null
			if POSTS[i].what == "smith":
				_things[i].visible = false       # the fire goes out of the bar with them
	if next >= 0 and not _making:
		_hire(next)


func _find() -> bool:
	for n in get_parent().find_children("*", "", true, false):
		if n is TownBuilder:
			_town = n
			break
	if _town == null or (_town.buildings as Array).is_empty():
		_town = null
		return false
	for i in POSTS.size():
		var b: Dictionary = _town.building_named(POSTS[i].house)
		if b.is_empty():
			continue
		var x := (b.node as Node3D).global_transform
		var at: Vector3 = x * (POSTS[i].at as Vector3)
		var to: Vector3 = x * (POSTS[i].to as Vector3)
		if POSTS[i].at.y == 0.0:       # out of doors: on the ground
			at.y = _town._gy(at.x, at.z)
		_spots[i] = Transform3D(Basis.looking_at(Vector3(to.x - at.x, 0, to.z - at.z)), at)
		if POSTS[i].what in ["smith", "saw"]:
			_lay_out(i, to)
	return true


func _hire(i: int) -> void:
	_making = true
	var post: Dictionary = POSTS[i]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(post.called)
	var hair: Color = [Color(0.10, 0.08, 0.07), Color(0.30, 0.19, 0.11), Color(0.52, 0.34, 0.17), Color(0.44, 0.17, 0.08), Color(0.55, 0.53, 0.50)][i * 3 % 5]
	var a := TownFolk._body("candlewake", post.called, post.sex, "life", rng.randf_range(26.0, 60.0),
		{"hair_style": rng.randi() % 5 if post.sex == "female" else [0, 2, 3, 5, 7, 9, 11, 12][rng.randi() % 8], "hair_color": hair, "skin": rng.randi() % 5,
		"beard": rng.randi() % 3 if post.sex == "male" else 0, "height": rng.randf_range(0.95, 1.05)})
	a.name = "Work_" + String(post.called).replace(" ", "")
	a.set_meta("town_id", "outpost")
	a.set_meta("wear", [])
	a.set_meta("garb", [post.garb, WOOL[rng.randi() % WOOL.size()]])
	add_child(a)
	a.global_transform = _spots[i]
	var whole := await TownFolk.make(a)
	_making = false
	_look = 0.0
	if not whole:
		return
	a.remove_from_group("npcs")        # they have their hands full: no strolling, no greeting, no duels
	TownWork.begin(a, post.what, _spots[i], i)
	folk[i] = a
	if _things.has(i):
		_things[i].visible = true


func _worker(what: String) -> Adventurer:
	for i in POSTS.size():
		if POSTS[i].what == what:
			return folk[i]
	return null


## A few blows, then the piece goes back into the coals and is looked over.
func _hammer(delta: float) -> void:
	var a := _worker("smith")
	if a == null:
		_left = 0
		return
	if _left <= 0:
		_rest -= delta
		a.set_meta("arm", move_toward(a.get_meta("arm", 0.0), 0.0, delta * 2.0))
		if _rest <= 0.0:
			_left = randi_range(BLOWS[0], BLOWS[1])
			_beat = 0.0
			_rang = false
		return
	_beat += delta
	var k := _beat / BLOW
	a.set_meta("arm", (smoothstep(0.0, 0.58, k) if k < 0.66 else 1.0 - smoothstep(0.66, DOWN, k)) * _hard)
	if not _rang and _beat >= DOWN * BLOW + LAG:
		_rang = true
		struck.emit(a.global_transform * Vector3(0, 0.95, -0.78), _hard)
	if k >= 1.0:
		_beat -= BLOW
		_rang = false
		_left -= 1
		_hard = 0.62 if _hard > 0.9 and randf() < 0.3 else randf_range(0.92, 1.0)      # now and then a lighter one
		if _left <= 0:
			_rest = randf_range(REST[0], REST[1])


func _saw(delta: float) -> void:
	var a := _worker("saw")
	if a == null:
		_saw_t = -1.0
		return
	if _saw_t < 0.0:
		_saw_rest -= delta
		if _saw_rest <= 0.0:
			_saw_t = 0.0
			sawing.emit(a.global_transform * Vector3(0, 0.9, -0.7))
		return
	_saw_t += delta
	a.set_meta("arm", 0.5 - 0.5 * cos(PI * (_saw_t + LAG) / STROKE))      # out in one stroke, back in the next
	if _saw_t >= STROKE * STROKES:
		_saw_t = -1.0
		_saw_rest = randf_range(6.0, 16.0)


## The bar on the anvil and the horse with the stave on it.
func _lay_out(i: int, to: Vector3) -> void:
	var parts := []
	var paint := TownWork._paint()
	var rod := func(pts: Array, radii: Array, col: Color, sides := 8) -> void:
		parts.append([BeyondShapes.tube(pts, radii, sides, col, 3 + parts.size(), 0.14), Vector3.ZERO, paint])
	if POSTS[i].what == "saw":
		for x: float in [-0.42, 0.42]:
			for s: float in [-1.0, 1.0]:
				rod.call([Vector3(x, 0.0, s * 0.30), Vector3(x, 0.45, s * 0.02), Vector3(x, 0.90, -s * 0.20)], [0.036, 0.034, 0.030], TownWork.WOOD.lightened(0.06 * s))
		rod.call([Vector3(-0.44, 0.40, 0.0), Vector3(0.44, 0.40, 0.0)], [0.028, 0.028], TownWork.WOOD)
		rod.call([Vector3(-0.95, 0.71, 0.0), Vector3(-0.2, 0.72, 0.01), Vector3(0.85, 0.71, 0.0)], [0.055, 0.062, 0.058], Color(0.58, 0.42, 0.26), 10)
		for k in 5:                         # staves already cut, leaning on the end
			rod.call([Vector3(0.62 + k * 0.05, 0.02, 0.28 - k * 0.12), Vector3(0.50 + k * 0.03, 1.15 + 0.07 * (k % 3), 0.02 + 0.02 * k)], [0.024, 0.020], Color(0.62, 0.46, 0.28).darkened(0.07 * (k % 3)), 6)
	else:
		var hot := StandardMaterial3D.new()
		hot.albedo_color = Color(0.9, 0.35, 0.1)
		hot.emission_enabled = true
		hot.emission = Color(1.0, 0.38, 0.08)
		hot.emission_energy_multiplier = 1.6
		rod.call([Vector3(-0.30, 1.17, 0.50), Vector3(-0.21, 1.125, 0.34), Vector3(0.0, 1.06, 0.10)], [0.013, 0.013, 0.014], TownWork.IRON, 6)
		parts.append([BeyondShapes.tube([Vector3(0.0, 1.06, 0.10), Vector3(0.09, 1.044, -0.02), Vector3(0.16, 1.042, -0.10)], [0.014, 0.017, 0.012], 6, Color.WHITE), Vector3.ZERO, hot])
	var mi := MeshInstance3D.new()
	mi.name = "Horse" if POSTS[i].what == "saw" else "Bar"
	mi.mesh = BeyondShapes.compose(parts)
	mi.visibility_range_end = 60.0
	add_child(mi)
	to.y = _town._gy(to.x, to.z)
	var b := (_spots[i] as Transform3D).basis
	mi.global_transform = Transform3D(b, to)
	mi.visible = POSTS[i].what == "saw"
	_things[i] = mi
