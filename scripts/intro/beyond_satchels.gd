class_name BeyondSatchels
extends Node3D
## Loot for the first quest ("A Bed for the Night"): three packs dropped at a run along the trail out of
## the gate the player comes through, each with its owner's lantern still burning beside it and each in
## sight of the one before. Something small noses about the second. Walk up to a pack to take what is
## worth carrying (real PlayerData items, sold later at the Loot Exchange), and to read what else was in it.
##
## Journey.flags["packs"] = {seed, taken: [0..2], met}: a save made in between finds the ones still lying there.
## Only until the loot is sold, so it is a gentle first crossing; mob drops and chests take over after that.

## [item id, count]. Ids from PlayerData / ItemCatalog, all kind "loot" or "map".
const FINDS := [
	[&"cinder_ore", 2], [&"frostpeak_pelt", 1], [&"map_fragment_deepwood", 1], [&"cinder_ore", 3],
]

const L := preload("res://scripts/intro/intro_lines.gd")
const TimberBag := preload("res://scripts/intro/timber_bag.gd")
const Wayside := preload("res://scripts/intro/climb_wayside.gd")

const ALONG: Array[float] = [26.0, 74.0, 112.0]    # metres of trail from the gate
const MOST_SLOPE := 22.0                           # degrees
const DRY := BeyondWorldGen.SEA_LEVEL + 0.6

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
var _satchels: Array = []
var _player: Node3D
var _kept: Dictionary = {}


func _ready() -> void:
	set_process(false)
	var step := Journey.current_step(Journey.QUEST)
	_kept = Journey.flags.get("packs", {})
	if step.is_empty() or not (step["id"] in ["cross", "loot"] or (step["id"] == "return" and not _kept.is_empty() and _kept.taken.size() < 3)):
		return
	_wait_for_player()


func _wait_for_player() -> void:
	var beyond := get_parent()
	while not ("ready_to_play" in beyond and beyond.ready_to_play and is_instance_valid(beyond.player)):
		await get_tree().create_timer(0.25, false).timeout
		if not is_inside_tree():
			return
	_player = beyond.player
	await get_tree().create_timer(1.0, false).timeout   # let terrain collision settle
	_spawn(beyond)


func _spawn(beyond: Node3D) -> void:
	if _kept.is_empty():
		_kept = {"seed": randi(), "taken": [], "met": false}
		Journey.flags["packs"] = _kept
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_kept.seed)
	var finds := _shuffled(FINDS, rng)
	var words := _shuffled(range(L.PACK_WORDS.size()), rng)
	var gate := beyond.spawns_root.get_node_or_null(String(beyond.spawn_name)) as Node3D
	var from := gate.global_position if gate else _player.global_position
	# Where they lie is kept, not worked out again: land read back from the disk differs by a hair from land just made.
	if _kept.get("gate", "") != String(beyond.spawn_name) or not _kept.has("spots"):
		_kept["gate"] = String(beyond.spawn_name)
		_kept["spots"] = lay_out(beyond.trails, beyond.gen, Vector2(from.x, from.z), rng)
	var spots: Array = _kept.spots
	for k in spots.size():
		if not (k in _kept.taken):
			await _make_satchel(spots[k].at, spots[k].up, finds[k], words[k], k, spots[k].trail)
			if is_inside_tree():
				await get_tree().process_frame
			if not is_inside_tree():
				return
	if spots.size() > 1 and not (1 in _kept.taken) and not _kept.met:
		_make_company(beyond, spots[1])
	set_process(true)
	Journey.ask_for_finds(spots.size())
	_point()
	Journey.quest_changed.connect(func(_q: StringName) -> void: _point())
	if _kept.taken.is_empty():
		Notices.say("", L.PACKS_HINT, 4.5)


static func _shuffled(what: Array, rng: RandomNumberGenerator) -> Array:
	var out := what.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var was: Variant = out[i]
		out[i] = out[j]
		out[j] = was
	return out


## Where the three lie: [{at, up, trail (the trail beside it)}], beside the way that leads furthest from the gate.
static func lay_out(trails: Node3D, gen: BeyondWorldGen, gate: Vector2, rng: RandomNumberGenerator) -> Array:
	var way := _way_out(trails, gen, gate)
	var out := []
	var eye := Vector3(gate.x, gen.height_at(gate.x, gate.y) + 1.6, gate.y)
	var after := 0.0
	var fits := clampf((way.size() * 2.0 - 8.0) / ALONG[-1], 0.0, 1.0)      # a trail that ends early: closer together
	for full in ALONG:
		var want := full * fits
		var best := {}
		var least := INF
		for i in range(1, way.size() - 1):
			var s := i * 2.0
			if absf(s - want) > 14.0 or s < after + 20.0 * fits:
				continue
			var along := (way[i + 1] - way[i - 1]).normalized()
			for side: float in [-3.6, -2.6, 2.6, 3.6]:
				var p := way[i] + along.orthogonal() * side
				var h := gen.height_at(p.x, p.y)
				var up := gen.normal_at(p.x, p.y)
				var steep := rad_to_deg(up.angle_to(Vector3.UP))
				var step := absf(h - gen.height_at(way[i].x, way[i].y))
				if h < DRY or steep > MOST_SLOPE or step > 1.2:
					continue
				var at := Vector3(p.x, h, p.y)
				var cost := absf(s - want) * 0.12 + steep * 0.08 + step * 2.0 + rng.randf() * 1.0 + (0.0 if _sees(gen, eye, at + Vector3.UP * 0.8) else 6.0)
				if cost < least:
					least = cost
					best = {"at": at, "up": up, "trail": Vector3(way[i].x, h, way[i].y), "s": s}
		if best.is_empty():
			continue
		after = best.s
		eye = best.at + Vector3.UP * 1.6
		out.append(best)
	return out


static func _sees(gen: BeyondWorldGen, a: Vector3, b: Vector3) -> bool:
	for k in range(1, 12):
		var p := a.lerp(b, k / 12.0)
		if gen.height_at(p.x, p.z) > p.y:
			return false
	return true


## The trail from the gate outwards, a point every two metres: of the ways it can be followed, the one that stays
## dry and easy the longest and gets furthest away.
static func _way_out(trails: Node3D, gen: BeyondWorldGen, gate: Vector2) -> PackedVector2Array:
	var best := PackedVector2Array()
	var most := -INF
	var first: Dictionary = trails.nearest(gate)
	if first.edge < 0:
		return best
	var starts: Array = [first]
	for i in trails.edges.size():
		var pts: PackedVector2Array = trails.edges[i].pts
		for k in [0, pts.size() - 1]:
			if i != first.edge and pts[k].distance_to(gate) < float(first.dist) + 25.0:
				starts.append({"edge": i, "s": trails.edges[i].cum[k], "dist": pts[k].distance_to(gate)})
	var tries: Array = []
	for start: Dictionary in starts:
		tries.append([start, true])
		tries.append([start, false])
	for each: Array in tries:
		var near: Dictionary = each[0]
		var forth: bool = each[1]
		var pts := PackedVector2Array()
		var gap := gate.distance_to(trails.point_at(near.edge, near.s))
		for k in int(gap / 2.0):
			pts.append(gate.lerp(trails.point_at(near.edge, near.s), k * 2.0 / gap))
		var edge: int = near.edge
		var s: float = near.s
		var on := forth
		while pts.size() < 62:
			var e: Dictionary = trails.edges[edge]
			if s < 0.0 or s > float(e.len):
				var node: int = e.b if on else e.a
				var way: Vector2 = trails.heading_at(edge, clampf(s, 2.0, float(e.len) - 2.0)) * (1.0 if on else -1.0)
				var next := -1
				var turn := -INF
				for other: int in trails.links[node]:
					if other == edge:
						continue
					var o: Dictionary = trails.edges[other]
					var out: Vector2 = trails.heading_at(other, 2.0 if o.a == node else float(o.len) - 2.0) * (1.0 if o.a == node else -1.0)
					if out.dot(way) > turn:
						turn = out.dot(way)
						next = other
				if next < 0:
					break
				edge = next
				on = trails.edges[next].a == node
				s = 0.0 if on else float(trails.edges[next].len)
			var p: Vector2 = trails.point_at(edge, s)
			var h := gen.height_at(p.x, p.y)
			if not pts.is_empty() and p.distance_to(pts[-1]) > 5.0:
				break           # trails stop at the edge of a place and go on at its other side
			if h < DRY or (not pts.is_empty() and absf(h - gen.height_at(pts[-1].x, pts[-1].y)) > 0.62 * maxf(p.distance_to(pts[-1]), 1.0)):
				break
			pts.append(p)
			s += 2.0 if on else -2.0
		var score := pts.size() * 2.0 + (0.4 * pts[-1].distance_to(gate) if not pts.is_empty() else 0.0)
		if score > most:
			most = score
			best = pts
	return best


## One small creature, busy with the second pack: the first fight, in the open, with the gate in sight behind you.
func _make_company(beyond: Node3D, spot: Dictionary) -> void:
	var m := Mob.create(&"shardling", 1)
	var past: Vector3 = spot.at + (spot.at - spot.trail).normalized() * 0.6 + Vector3(spot.at.x - _player.global_position.x, 0, spot.at.z - _player.global_position.z).normalized() * 1.8
	past.y = beyond.gen.height_at(past.x, past.z) + 0.4
	m.ground_height = beyond.gen.height_at
	m.position = past
	m.home = past
	m.stay_put = true                    # by the pack, where you are sent
	m.set_meta(Combat.KEPT, true)        # travellers on the trail killed it before you came
	m.name = "PackThief"
	m.died.connect(func(_m: Mob) -> void:
		_kept.met = true
		Journey.save())
	var mobs := beyond.get_node_or_null("Mobs") as MobSpawner
	if mobs:
		mobs.let_in(m, Callable(), self, true)      # built out of sight, a piece a frame
	else:
		m.free()


func _make_satchel(at: Vector3, up: Vector3, find: Array, words: int, which: int, trail: Vector3) -> void:
	var s := Node3D.new()
	s.name = "LostPack%d" % words
	add_child(s)
	var fall := randf() * TAU
	var side := up.cross(Vector3(cos(fall), 0, sin(fall))).normalized()
	s.global_transform = Transform3D(Basis(side, up, side.cross(up)).orthonormalized(), at)
	# a big pack for a long way, set down in a hurry and slumped over, its blanket still strapped on top
	if _strapped == null:       # the same leather and rope on all of them, made once and beside the game
		await _make_harness()
		if not is_inside_tree():
			return
	var pack := Node3D.new()
	pack.name = "Pack"
	pack.transform = Transform3D((Basis(Vector3.UP, 0.35) * Basis(Vector3.RIGHT, 0.24) * Basis(Vector3.BACK, 0.17)).scaled(Vector3.ONE * 1.55), Vector3(0.12, -0.03, 0.0))
	s.add_child(pack)
	_thing(pack, "pack", "lost_canvas", Wayside.CANVAS.merged({"base": Color(0.46, 0.35, 0.20), "deep": Color(0.13, 0.09, 0.05), "high": Color(0.68, 0.56, 0.37)}, true), Transform3D(), 1.0)
	_thing(pack, "bedroll", "lost_blanket", Wayside.WOOL.merged({"base": Color(0.40, 0.085, 0.06), "deep": Color(0.13, 0.025, 0.02), "high": Color(0.62, 0.24, 0.16)}, true), Transform3D(), 1.0)
	for part in _strapped.get_children():
		pack.add_child(part.duplicate())
	await get_tree().process_frame
	if not is_inside_tree():
		return
	# what fell out of it
	for part in _coil.get_children():
		s.add_child(part.duplicate())
	_thing(s, "dish", "climb_tin", Wayside.TIN, Transform3D(Basis(Vector3.UP, 2.1), Vector3(-0.15, 0.012, -0.80)), 0.85)
	match words:
		0: _thing(s, "bowl", "climb_tin", Wayside.TIN, Transform3D(Basis(Vector3.RIGHT, 0.5), Vector3(-0.62, 0.075, 0.20)), 0.10)
		1: _thing(s, "bottle", "climb_pewter", Wayside.PEWTER, Transform3D(Basis(Vector3.BACK, 1.5), Vector3(-0.60, 0.05, 0.12)), 1.2)
		2: _paper(s, Vector3(-0.55, 0.02, 0.10), Vector2(0.21, 0.29))
		3: _paper(s, Vector3(-0.55, 0.02, 0.12), Vector2(0.33, 0.25))
	# the lantern beside it has not gone out
	var lamp := Vector3(-0.50, 0.24, 0.62)
	_thing(s, "lantern", "small_iron", SmallWonder.IRON, Transform3D(Basis(Vector3.UP, 0.8) * Basis(Vector3.BACK, 0.10), Vector3(-0.50, 0.0, 0.62)), 1.45)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.34)
	light.light_energy = 1.6
	light.omni_range = 6.0
	light.position = lamp + Vector3(0, 0.35, 0)
	light.distance_fade_enabled = true
	light.distance_fade_begin = 40.0
	s.add_child(light)
	var wisp := TownFx.smoke(lamp + Vector3(0, 0.10, 0))      # its wick wants trimming, and that is how you find it
	wisp.scale = Vector3(0.62, 0.95, 0.62)
	s.add_child(wisp)
	var halo := Wonder.glint(1.5)
	halo.position = lamp + Vector3(0, 0.10, 0)
	s.add_child(halo)
	_satchels.append({"node": s, "id": find[0], "count": find[1], "words": words, "light": light, "halo": halo, "seed": randf() * 9.0, "which": which, "trail": trail, "seated": false})


func _thing(parent: Node3D, what: String, look: String, params: Dictionary, xf: Transform3D, s: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = what.to_pascal_case()
	mi.mesh = load("res://models/beyond/wonder_%s.res" % what)
	mi.material_override = Wonder.look(look, "wonder_ware", params)
	mi.transform = xf.scaled_local(Vector3.ONE * s)
	mi.visibility_range_end = 90.0
	parent.add_child(mi)


var _strapped: Node3D        # the straps, and the coil of rope: every pack gets a copy
var _coil: Node3D


func _exit_tree() -> void:
	for made: Node3D in [_strapped, _coil]:
		if made:
			made.free()
	_strapped = null
	_coil = null


func _make_harness() -> void:
	var straps := Node3D.new()
	var rope := Node3D.new()
	await _harness(straps)
	var bag := TimberBag.new()
	var coil := Vector3(-0.62, 0.0, -0.42)
	for ring in 4:
		var turn := PackedVector3Array()
		for q in 13:
			var a := TAU * q / 12.0 + ring
			turn.append(coil + Vector3(cos(a) * (0.17 - 0.012 * ring), 0.022 + 0.030 * ring, sin(a) * (0.15 + 0.008 * (ring % 2))))
		bag.tube(turn, 0.018, 0.018, 6, ClimbCourse.ROPE)
	bag.commit(rope, "Coil", 60.0)
	if not is_inside_tree():
		straps.free()
		rope.free()
		return
	_strapped = straps
	_coil = rope
	await get_tree().process_frame


## The pack's leather: a flap buckled down over the front, a strap round the blanket at each end.
func _harness(pack: Node3D) -> void:
	var tm := TownMesh.new()
	var brass := TownMesh.new()
	await Pace.on_worker(_cut_leather.bind(tm, brass), "lost pack: leather")
	for part: Array in [[tm, "lost_leather", {"base": Color(0.27, 0.145, 0.075), "deep": Color(0.12, 0.06, 0.032), "high": Color(0.60, 0.40, 0.24), "baked": 0.0}], [brass, "lost_brass", {"base": Color(0.50, 0.36, 0.14), "deep": Color(0.28, 0.18, 0.07), "high": Color(0.85, 0.66, 0.32), "gloss": 0.6, "baked": 0.0}]]:
		var node := Node3D.new()
		node.name = part[1].to_pascal_case()
		pack.add_child(node)
		await (part[0] as TownMesh).commit_paced(node, "Mesh", false)
		for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			mi.material_override = Wonder.look(part[1], "wonder_ware", Wayside.HIDE.merged(part[2], true))
			mi.visibility_range_end = 60.0


static func _cut_leather(tm: TownMesh, brass: TownMesh) -> void:
	# the flap lies on the sack: over the top, round the edge, down the front to a rounded hem
	var way := [Vector3(0.330, 0.514, 0.05), Vector3(0.334, 0.514, -0.06), Vector3(0.338, 0.506, -0.112), Vector3(0.338, 0.484, -0.146), Vector3(0.336, 0.450, -0.158), Vector3(0.334, 0.38, -0.155), Vector3(0.326, 0.315, -0.151), Vector3(0.296, 0.288, -0.150), Vector3(0.226, 0.268, -0.150)]
	for k in way.size() - 1:
		var a := Vector3(0, way[k].y, way[k].z)
		var b := Vector3(0, way[k + 1].y, way[k + 1].z)
		tm.box((a + b) * 0.5, Vector3(way[k + 1].x, 0.013, a.distance_to(b) + 0.010), "leather_dark", Vector3(rad_to_deg(atan2(b.y - a.y, a.z - b.z)), 0, 0), false)
	for sx: float in [-0.092, 0.092]:
		tm.box(Vector3(sx, 0.375, -0.170), Vector3(0.034, 0.19, 0.010), "leather", Vector3(1, 0, 0), false)
		tm.box(Vector3(sx, 0.222, -0.170), Vector3(0.034, 0.13, 0.010), "leather", Vector3(-6, 0, 0), false)
		brass.box(Vector3(sx, 0.283, -0.176), Vector3(0.054, 0.046, 0.010), "brass", Vector3(1, 0, 0), false)
		tm.box(Vector3(sx, 0.283, -0.181), Vector3(0.030, 0.024, 0.008), "leather", Vector3(1, 0, 0), false)
	for sx: float in [-0.17, 0.17]:
		var loop: Array = []
		var thick: Array = []
		for q in 15:
			var a := TAU * q / 14.0
			loop.append(Vector3(sx, 0.588 + sin(a) * 0.106, -0.010 + cos(a) * 0.103))
			thick.append(0.012)
		tm.tube(loop, thick, "leather", 6)


## A sheet that has been folded in four and carried a long way.
func _paper(parent: Node3D, at: Vector3, size: Vector2) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var lift := func(u: float, v: float) -> Vector3:
		return Vector3((u - 0.5) * size.x, 0.012 + 0.016 * absf(u - 0.5) + 0.02 * absf(v - 0.5) * u, (v - 0.5) * size.y)
	for a in 4:
		for b in 4:
			for c: Vector2 in [Vector2(a, b), Vector2(a + 1, b), Vector2(a, b + 1), Vector2(a + 1, b), Vector2(a + 1, b + 1), Vector2(a, b + 1)]:
				st.add_vertex(lift.call(c.x / 4.0, c.y / 4.0))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Paper"
	mi.mesh = st.commit()
	mi.material_override = Wonder.look("lost_paper", "wonder_ware", {"base": Color(0.72, 0.65, 0.50), "deep": Color(0.40, 0.33, 0.22), "high": Color(0.86, 0.80, 0.66), "spot": Color(0.50, 0.42, 0.30), "spots": 0.5, "grain": Vector3.ONE * 40.0, "grain_amount": 0.3, "gloss": 0.0})
	mi.transform = Transform3D(Basis(Vector3.UP, 0.6), at)
	parent.add_child(mi)


const REACH := 1.6

## The compass shows the next one while the quest still wants something: the second has the first fight beside it.
func _point() -> void:
	var on: Dictionary = {} if String(Journey.current_step(Journey.QUEST).get("id", "")) not in ["cross", "loot"] or _satchels.is_empty() else _satchels[0]
	for it: Dictionary in _satchels:
		if it == on:
			it.node.add_to_group("compass_markers")
			it.node.set_meta("compass_kind", "quest")
			it.node.set_meta("compass_label", "Lost pack")
		elif it.node.is_in_group("compass_markers"):
			it.node.remove_from_group("compass_markers")


## A full pack stops you like anything its size.
func _solid(it: Dictionary) -> void:
	var pack: Node3D = it["node"].get_node("Pack")
	var size := AABB()
	for mi: MeshInstance3D in pack.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = (pack.global_transform.affine_inverse() * mi.global_transform) * mi.get_aabb()
		size = size.merge(box) if size.size != Vector3.ZERO else box
	var grown := pack.basis.get_scale()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = size.size * grown
	shape.transform = Transform3D(pack.basis.orthonormalized(), pack.transform * size.get_center())
	var body := StaticBody3D.new()
	body.name = "Solid"
	body.add_child(shape)
	it["node"].add_child(body)


func _process(_delta: float) -> void:
	if not is_instance_valid(_player):
		return
	var now := Time.get_ticks_msec() * 0.001
	for i in range(_satchels.size() - 1, -1, -1):
		var it: Dictionary = _satchels[i]
		var f: float = 0.88 + 0.12 * sin(now * 6.1 + it["seed"]) * sin(now * 2.3 + it["seed"])
		(it["light"] as OmniLight3D).light_energy = 1.6 * f
		(it["halo"] as MeshInstance3D).scale = Vector3.ONE * f
		var away := (it["node"] as Node3D).global_position.distance_to(_player.global_position)
		if not it["seated"] and away < 45.0:
			it["seated"] = true
			_seat(it)
			_solid(it)
		if away < REACH:
			_satchels.remove_at(i)
			_take(it)


## Down on the ground as it really is once that is near, and off any tree or stone that got there first.
func _seat(it: Dictionary) -> void:
	var node: Node3D = it["node"]
	var space := get_world_3d().direct_space_state
	var ball := SphereShape3D.new()
	ball.radius = 0.7
	var clear := PhysicsShapeQueryParameters3D.new()
	clear.shape = ball
	clear.collision_mask = 1
	clear.exclude = [(_player as CollisionObject3D).get_rid()]
	var off: Vector3 = node.global_position - it["trail"]
	for k: float in [1.0, 0.7, -1.0, -0.7, 0.4, 0.0]:
		var p: Vector3 = it["trail"] + off * k
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * 4.0, p + Vector3.DOWN * 6.0, 1))
		if hit.is_empty() or hit.collider is CharacterBody3D:
			continue
		clear.transform.origin = hit.position + (hit.normal as Vector3) * 1.0
		# Whoever stands there will move; a pack that has been seen must not.
		var there := space.intersect_shape(clear, 8).filter(func(o: Dictionary) -> bool: return not o.collider is CharacterBody3D)
		if (hit.normal as Vector3).y > 0.9 and there.is_empty():
			node.global_position = hit.position
			_kept.spots[it["which"]].at = hit.position
			return


## What is worth something goes in your bag. The rest stays, and the lantern goes out.
func _take(it: Dictionary) -> void:
	_kept.taken.append(it["which"])
	Journey.add_loot(it["id"], it["count"])
	Journey.save()
	LootFeed.took([it])
	(it["node"] as Node).remove_from_group("compass_markers")
	_point()
	var tw := create_tween()
	tw.tween_property(it["light"], "light_energy", 0.0, 0.8)
	tw.parallel().tween_property(it["halo"], "scale", Vector3.ONE * 0.01, 0.8)
	tw.tween_callback((it["light"] as Node).queue_free)
	tw.tween_callback((it["halo"] as Node).queue_free)
	for l: Array in L.PACK_WORDS[it["words"]]:
		Notices.say(l[0], l[1], 6.0)
	if _kept.taken.size() == 1 and String(Journey.current_step(Journey.QUEST).get("id", "")) == "loot":
		Notices.say("", L.PACK_ONE, 4.0)
	if _satchels.is_empty():
		for l: Array in L.PACKS_DONE:
			Notices.say(l[0], l[1], 5.0)
