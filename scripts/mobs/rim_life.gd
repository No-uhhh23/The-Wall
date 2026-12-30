class_name RimLife
extends RefCounted
## Who lives where in the land round the two old squares. The creatures made for
## it say so themselves (MobCatalog "lands": {land or lake: weight}); GUESTS are
## old kinds that belong there too. MobSpawner asks weights() for every cell and
## hands the new pack to settle(), which makes a family, a flock or an ambush of
## it (MobHabits). flights() keeps rays sailing along the brink.

const GUESTS := {
	"The Pale Reach": {&"rimefang_wolf": 0.5, &"frostwisp": 0.3},
	"Hushback Cape": {&"frostwisp": 0.5, &"rimefang_wolf": 0.3},
	"The Black Headlands": {&"mudclaw_crab": 0.5},
	"The Red Dunes": {&"dune_stinger": 0.35, &"sandscale_raider": 0.5, &"sunscar_vulture": 0.35},
	"The East Cape": {&"stormhorn_aurochs": 0.7, &"stonehorn_ram": 0.4, &"crag_gryphon": 0.3},
	"The Cinder Horn": {&"magma_hound": 0.45, &"ember_salamander": 0.5, &"cinder_imp": 0.3},
	"Wreckers' Lake": {&"mudclaw_crab": 0.6}, "Hushed Lake": {&"fen_strider": 0.4}, "Pale Lake": {&"frostwisp": 0.4},
	"Lake Shimmer": {&"glassmoth": 0.6}, "Moon Lake": {&"glassmoth": 0.5}, "Lake of Reeds": {&"lantern_toad": 0.7, &"fen_strider": 0.6},
}
## Where people live out there without a wall: the cloud fishers' hamlet, the village below Windhallow, the orchard farm.
const QUIET := [[Vector2(-240, -6880), 60.0], [Vector2(4280, -1720), 60.0], [Vector2(-2600, 560), 60.0]]
const LAKE_REACH := 520.0        # a lake's own animals live this near its middle ...
const LAKE_LOW := 14.0           # ... on ground this low
const HOME_REACH := 150.0        # a pack this near one of its homes (RimHomes) goes to live there
const RAYS := 3
const RAY_SEES := 420.0          # nearer than this to the brink, there are rays

static var _cache := {}


## Its land and lake: ["The Red Dunes", "Moon Lake"], "" where there is none.
static func names_at(gen: BeyondWorldGen, xz: Vector2) -> Array:
	if BeyondWorldGen.inside(xz.x, xz.y):
		return ["", ""]
	var land := ""
	var best := INF
	for l: Array in BeyondRim.LANDS:
		var d := xz.distance_to(l[1]) / float(l[2])
		if d < best:
			best = d
			land = l[0]
	var lake := ""
	for l: Array in BeyondRim.LAKES:
		if xz.distance_to(l[1]) < LAKE_REACH and gen.height_at(xz.x, xz.y) < LAKE_LOW:
			lake = l[0]
	return [land, lake]


## {id: weight} for a pack there, or {} inside the old squares.
static func weights(gen: BeyondWorldGen, xz: Vector2, night: float) -> Dictionary:
	var n := names_at(gen, xz)
	if n[0] == "":
		return {}
	var out := weights_in(n[0], n[1], night)
	for id: StringName in out:         # who has a home close by is mostly found there
		if not RimHomes.home_near(id, xz, HOME_REACH).is_empty():
			out[id] *= 5.0
	return out


## The same by name (names_at), without the homes.
static func weights_in(land: String, lake: String, night: float) -> Dictionary:
	var out := {}
	# By a lake its own animals come first, the land's now and then.
	if land != "":
		_add(out, land, 0.25 if lake != "" else 1.0, night)
	if lake != "":
		_add(out, lake, 1.0, night)
	return out


static func _add(out: Dictionary, place: String, share: float, night: float) -> void:
	if _cache.is_empty():
		for id: StringName in MobCatalog.MOBS:
			var lands: Dictionary = MobCatalog.MOBS[id].get("lands", {})
			for l: String in lands:
				_cache.get_or_add(l, {})[id] = float(lands[l])
		for l: String in GUESTS:
			_cache.get_or_add(l, {}).merge(GUESTS[l])
	for id: StringName in _cache.get(place, {}):
		var w: float = _cache[place][id] * share
		if MobCatalog.MOBS[id].get("hours", "") == "night":
			w *= lerpf(0.2, 2.2, night)
		elif (MobCatalog.MOBS[id].get("shy", 0.0) > 0.0 and not MobCatalog.MOBS[id].get("moonlit", false)) or MobCatalog.MOBS[id].get("perch", false):
			w *= lerpf(1.0, 0.45, night)
		out[id] = float(out.get(id, 0.0)) + w


## How many come, given what the dice said: a land the size of this one feeds
## few of the great beasts, and never a second family in the same hollow.
static func settle(gen: BeyondWorldGen, pack: Array, centre: Vector2, rng: RandomNumberGenerator) -> void:
	if pack.is_empty():
		return
	var d: Dictionary = MobCatalog.MOBS[(pack[0] as Mob).mob_id]
	if (pack[0] as Mob).mob_id == &"false_lamp" and _harbour(gen, pack, centre, rng):
		return
	var at_home := _go_home(gen, pack, centre, rng)
	if at_home and d.get("plan", "") == "biped":
		return
	var family: Dictionary = d.get("family", {})
	var calves := 0
	if not family.is_empty() and pack.size() > 1 and rng.randf() < float(family.chance):
		calves = 1 if pack.size() < 4 else 2
	for i in pack.size():
		var m: Mob = pack[i]
		var h := MobHabits.new()
		h.name = "Habits"
		h.gen = gen
		h.kin = pack
		h.origin = m.home
		if m.has_meta("nest"):
			h.nest = m.home
		h.shy = float(d.get("shy", 0.0)) > 0.0
		h.swims = m.mob_id == &"moon_otter"
		h.lurk = d.get("lurk", "")
		h.perch = d.get("perch", false)
		if i > 0 and not h.perch and h.lurk == "":
			h.leader = pack[0]
			h.young = i >= pack.size() - calves
			var far := (2.2 if h.young else 5.0) * float(d.get("size", 1.0)) * rng.randf_range(0.7, 1.2) + 1.0
			h.slot = Vector3(far, 0, 0).rotated(Vector3.UP, TAU * i / pack.size() + rng.randf_range(-0.5, 0.5))
			if h.young:
				m.growth = float(family.young) * rng.randf_range(0.9, 1.12)
				m.elite = ""
		m.add_child(h)
	# A hunter of the shore lies at the water, not on the hill behind it, and so do otters.
	if at_home:
		return
	if d.get("lurk", "") == "shore" or (pack[0] as Mob).mob_id == &"moon_otter":
		var shore := shore_near(gen, Vector3(centre.x, 0, centre.y), 170.0)
		if shore != Vector3.INF:
			for m: Mob in pack:
				var a := rng.randf() * TAU
				var p := shore + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, 7.0)
				p.y = gen.height_at(p.x, p.z)
				if p.y > -0.5 and p.y < 3.0:
					m.position = p + Vector3.UP * 0.2
				else:
					m.position = shore + Vector3.UP * 0.2
				m.home = m.position
				m.get_node("Habits").origin = m.position


## Where the water begins near `p`, looking `way` (or downhill), and which way it lies from there: [point, direction], or [].
static func waterline(gen: BeyondWorldGen, p: Vector3, way := Vector3.ZERO) -> Array:
	const FAR := 5.0
	var down := Vector3(gen.height_at(p.x - FAR, p.z) - gen.height_at(p.x + FAR, p.z), 0.0, gen.height_at(p.x, p.z - FAR) - gen.height_at(p.x, p.z + FAR))
	if way != Vector3.ZERO:
		down = way
	elif down.length() < 0.02:
		return []
	down = down.normalized()
	for i in 60:
		var step := (i + 1) / 2 * (0.5 if i % 2 else -0.5)
		var a := p + down * step
		var b := a + down * 0.5
		if gen.height_at(a.x, a.z) >= 0.04 and gen.height_at(b.x, b.z) < 0.04 \
				and gen.height_at(b.x + down.x * 5.0, b.z + down.z * 5.0) < -0.25:
			return [Vector3(b.x, gen.height_at(b.x, b.z), b.z), down]
	return []


## False Lamps stand far apart along the water, like the lights of a harbour that isn't there.
static func _harbour(gen: BeyondWorldGen, pack: Array, centre: Vector2, rng: RandomNumberGenerator) -> bool:
	var first := shore_near(gen, Vector3(centre.x, 0, centre.y), 170.0)
	if first == Vector3.INF:
		return false
	var edge := waterline(gen, first)
	if edge.is_empty():
		return false
	var ends := [edge, edge]      # the string grows at both
	for i in pack.size():
		var m: Mob = pack[i]
		var here := edge
		for k in 6 if i else 0:
			var go := (i + k) % 2
			var from: Array = ends[go]
			var on := waterline(gen, from[0] + (from[1] as Vector3).cross(Vector3.UP) * (rng.randf_range(17.0, 23.0) + 4.0 * k) * (1.0 if go else -1.0))
			if not on.is_empty() and pack.slice(0, i).all(func(o: Mob) -> bool: return Mob._flat(o.position - on[0]).length() > 15.5):
				here = on
				ends[go] = on
				break
		var at: Vector3 = here[0] - here[1] * rng.randf_range(0.6, 2.2)
		if here == edge and i:      # no more shore: behind the first, up the bank
			at -= here[1] * 16.0 * i
		at.y = gen.height_at(at.x, at.z) + 0.2
		m.position = at
		m.home = at
		var h := MobHabits.new()
		h.name = "Habits"
		h.gen = gen
		h.kin = pack
		h.vigil = true
		h._look = here[1]
		h.slot.x = i * 2.1
		m.rotation.y = atan2(-here[1].x, -here[1].z)
		m.add_child(h)
	return true


## If one of their homes is near, they are there: round it, or at the fire.
static func _go_home(gen: BeyondWorldGen, pack: Array, centre: Vector2, rng: RandomNumberGenerator) -> bool:
	var h := RimHomes.home_near((pack[0] as Mob).mob_id, centre, HOME_REACH)
	if h.is_empty():
		return false
	var k: Dictionary = RimHomes.KINDS[h[0]]
	var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(float(h[3])))     # out of its door
	var door := Vector3(h[1], 0, h[2]) + way * (float(k.stand) * 0.5 + float(k.keep) * float(k.size) * 0.7)
	door.y = gen.height_at(door.x, door.z)
	if h[0] == "raider_camp":
		make_camp(pack, Vector3(h[1], 0, h[2]) + way * 1.1, float(k.keep) + 3.0, gen)
		return true
	if h[0] == "skua_ledge":      # each on a step of its own
		var at := RimHomes.where(gen, h)
		for i in mini(pack.size(), RimHomes.LEDGES.size()):
			var m: Mob = pack[i]
			m.home = at * (RimHomes.LEDGES[i] * float(k.size))
			m.position = m.home + Vector3.UP * 0.4
			m.set_meta("nest", true)
			m.rotation.y = rng.randf() * TAU
		if pack.size() <= RimHomes.LEDGES.size():
			return true
		pack = pack.slice(RimHomes.LEDGES.size())
	for i in pack.size():
		var m: Mob = pack[i]
		var up := m.position.y - gen.height_at(m.position.x, m.position.z)
		var p := door + way.rotated(Vector3.UP, rng.randf_range(-1.2, 1.2)) * (float(k.stand) * 0.7 * i + rng.randf_range(0.5, 2.0))
		p.y = gen.height_at(p.x, p.z)
		if p.y < -0.6:
			p = door
		m.position = p + Vector3.UP * up
		m.home = Vector3(p.x, p.y, p.z)
	return true


## The nearest place where the ground goes under water, or Vector3.INF.
static func shore_near(gen: BeyondWorldGen, from: Vector3, far: float) -> Vector3:
	var r := 12.0
	while r <= far:
		for i in 12:
			var a := TAU * i / 12.0 + r
			var p := from + Vector3(cos(a), 0, sin(a)) * r
			var h := gen.height_at(p.x, p.z)
			if h > 0.15 and h < 1.1 and gen.normal_at(p.x, p.z).y > 0.8 and not waterline(gen, p).is_empty():      # low ground alone is no shore
				return Vector3(p.x, h, p.z)
		r += 18.0
	return Vector3.INF


## Rays along the brink near `p`; `rays` is the spawner's list of them.
static func flights(spawner: MobSpawner, p: Vector3, rays: Array) -> void:
	var gen := spawner.gen
	for i in range(rays.size() - 1, -1, -1):
		if not is_instance_valid(rays[i]):
			rays.remove_at(i)
		elif rays[i].is_inside_tree() and not rays[i].is_dead() and Mob._flat(rays[i].global_position - p).length() > RAY_SEES * 1.7:
			rays[i].queue_free()
			rays.remove_at(i)
	var inside := gen.rim.inside_by(p.x, p.z)
	if not rays.is_empty() or inside > RAY_SEES or p.z > BeyondWorldGen.HALF - 300.0:
		return
	# Walk down the slope of "metres inside" to the brink, then some way along it.
	var at := p
	var g := Vector3.ZERO
	var way := 1.0 if randf() < 0.5 else -1.0
	for step in 14:
		if step == 7:
			at -= g.normalized().cross(Vector3.UP) * way * 190.0
		g = Vector3(gen.rim.inside_by(at.x + 24.0, at.z) - gen.rim.inside_by(at.x - 24.0, at.z), 0.0,
			gen.rim.inside_by(at.x, at.z + 24.0) - gen.rim.inside_by(at.x, at.z - 24.0))
		if g.length_squared() < 0.01:
			return
		at -= g.normalized() * (gen.rim.inside_by(at.x, at.z) + 55.0)
	g = g.normalized()
	var brink := -INF
	for inland: float in [75.0, 95.0, 120.0, 150.0]:
		brink = maxf(brink, gen.height_at((at + g * inland).x, (at + g * inland).z))
	for i in RAYS:
		var m := Mob.create(&"cloud_ray", spawner.level_at(Vector2(at.x, at.z)))
		var q := at - g.cross(Vector3.UP) * way * (17.0 * i) - g * 9.0 * (i % 2)
		m.position = Vector3(q.x, brink + 7.0 + 3.0 * i, q.z)
		m.home = m.position
		m.ground_height = func(_x: float, _z: float) -> float: return brink - 30.0
		if i == 2:
			m.growth = 0.6
		var h := MobHabits.new()
		h.name = "Habits"
		h.gen = gen
		h.kin = rays
		h.mode = MobHabits.Mode.SAIL
		h.sail_at = -55.0 - 9.0 * (i % 2)
		h.sail_y = m.position.y
		h.sail_way = way
		h.slot.x = i * 1.7
		m.add_child(h)
		spawner.let_in(m)
		rays.append(m)


# --- People ----------------------------------------------------------------

## Raiders at their camp: some crouch at the fire, the last one keeps watch.
static func make_camp(pack: Array, centre: Vector3, radius: float, gen: BeyondWorldGen) -> void:
	for i in pack.size():
		var m: Mob = pack[i]
		var watch := i == pack.size() - 1 and pack.size() > 1
		var a := TAU * i / maxf(pack.size(), 1.0) + 0.6
		var p := centre + Vector3(cos(a), 0, sin(a)) * (radius * 0.95 if watch else 2.5)
		p.y = gen.height_at(p.x, p.z) + 0.3
		m.position = p
		m.home = p
		m.stay_put = true
		var to := centre - p if not watch else p - centre
		m.post_yaw = atan2(-to.x, -to.z)
		m.rotation.y = m.post_yaw
		m.at_ease = 0.0 if watch else 1.0
		m.rouses = pack


## A guard's post, a few steps along the wall if something already stands there (a bowl of coals, a chest).
static func elbow_room(by: Node3D, spot: Vector3, castle: Vector3) -> Vector3:
	var space := by.get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var room := CylinderShape3D.new()
	room.radius = 0.6
	room.height = 0.5
	q.shape = room
	q.collision_mask = 1
	var out := Mob._flat(spot - castle).normalized()
	var along := Vector3(signf(out.x), 0, 0) if absf(out.z) > absf(out.x) else Vector3(0, 0, signf(out.z))
	for step: float in [0.0, 1.5, -1.5, 3.0, -3.0]:
		q.transform.origin = spot + along * step + Vector3(0, 0.95, 0)
		if space.intersect_shape(q, 1).is_empty():
			return spot + along * step
	return spot


## The guards on a castle's walls stand close behind the battlements, not in the middle of the walk.
static func at_parapet(by: Node3D, spot: Vector3, castle: Vector3) -> Vector3:
	var out := Mob._flat(spot - castle).normalized()
	var low := spot + Vector3.UP * 1.2
	var hit := by.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(low, low + out * 6.0, 1))
	if hit.is_empty() or absf(hit.normal.y) > 0.3:
		return spot
	var n := Mob._flat(hit.normal).normalized()
	return spot - n * maxf((low - hit.position).dot(n) - 0.8, 0.0)


## Castle guards look out over the wall, not into it.
static func post(m: Mob, castle: Vector3, high: bool, rng: RandomNumberGenerator) -> void:
	var out := Mob._flat(m.position - castle)
	if out.length() < 1.0:
		return
	m.post_yaw = atan2(-out.x, -out.z) + rng.randf_range(-0.25, 0.25) * (1.0 if high else 1.6)
	m.rotation.y = m.post_yaw


## Windhallow keeps its own dead.
static func garrison_kind(castle: String, id: StringName) -> StringName:
	if castle != "Windhallow":
		return id
	return &"gale_bowman" if id == &"revenant_archer" else &"gale_guard"
