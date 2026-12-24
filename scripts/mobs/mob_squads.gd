extends Node3D
## Wandering squads: warbands of monsters that march the trails of the land
## beyond (beyond_trails.gd) in a loose column behind a named leader.
##
## Far from the player a squad is only a point moving along a trail (a few
## numbers, twice a second). Within SHOW of the player its monsters are there;
## past HIDE they are put away again, the fallen stay fallen. Wipe a squad out
## and another gathers on some other trail later.
##
##   squads          [{name, theme, edge, s, dir, ids, mobs, level, gone_until}]
##   squad_xz(q)     where it is now (map, quests)
##   signal broken(squad)

signal broken(squad: Dictionary)

const SQUADS := 16
const ROUND_LAND := 5             # more of them outside the two old squares, on ways of their own (rim_ways.gd)
const PACE := 1.7                 # metres a second
const SHOW := 190.0
const HIDE := 330.0
const TOO_CLOSE := 55.0           # never appears in your face
const MAX_LIVE := 2
const GATHER_SEC := 480.0
const REST := Vector2(8.0, 25.0)  # a halt at a crossroads
const SPACING := 2.7

## region -> bands: [name, leader, followers (picked from), how many, banner colour]
const BANDS := {
	0: [["The Bramble Court", "bramble_bear", ["briar_hound"], [3, 4], "#3d5a24"], ["Thornkin Levy", "thornkin", ["thornkin"], [4, 5], "#7a8a2a"]],
	1: [["The Root Tithe", "barkhide_treant", ["thornkin"], [3, 4], "#2e4a2a"], ["The Dusk Hunt", "hollow_stalker", ["hollow_stalker", "duskwing_bat"], [2, 4], "#3a2a52"]],
	2: [["The Long Cold", "rimehide_troll", ["rimefang_wolf"], [3, 4], "#8fb8d0"], ["Rimefang Outriders", "rimefang_wolf", ["rimefang_wolf"], [4, 5], "#c8d8e0"]],
	3: [["The Sunscar Toll", "sandscale_raider", ["sandscale_raider"], [3, 5], "#b5482a"], ["The Dune Column", "dunecarver", ["sandscale_raider"], [2, 3], "#c79a52"]],
	4: [["The Witch's Errand", "fen_witch", ["fen_strider"], [2, 3], "#6a7a2a"], ["The Drowned Muster", "revenant_shieldbearer", ["revenant", "revenant_archer"], [2, 4], "#3a5a52"]],
	5: [["The Ember Walk", "cinder_wraith", ["cinder_imp"], [3, 4], "#d4602a"], ["Magma Pack", "magma_hound", ["magma_hound", "cinder_imp"], [3, 4], "#8a2a1c"]],
	6: [["The Glass Procession", "glassblade_mantis", ["shardling"], [3, 4], "#8f7ed0"]],
	7: [["The Headless Clan", "revenant_shieldbearer", ["revenant", "revenant_archer"], [3, 4], "#5a6a7a"], ["Highland Wolves", "rimefang_wolf", ["rimefang_wolf"], [3, 5], "#8a8478"]],
	8: [["The Last Harvest", "fen_witch", ["thornkin", "briar_hound"], [4, 5], "#c26a1c"], ["The Leaf Wake", "barkhide_treant", ["hollow_stalker"], [3, 4], "#8a3a1a"]],
	9: [["The White Caravan", "hoodoo_gargant", ["glassblade_mantis", "shardling"], [3, 5], "#e8dcd4"]],
	10: [["The Lampless", "revenant_shieldbearer", ["revenant", "revenant_archer", "cinder_wraith"], [4, 5], "#3a4a8a"], ["The Quiet Hunt", "hollow_stalker", ["hollow_stalker", "duskwing_bat"], [4, 6], "#5a3a7a"]],
	11: [["The Drowned Watch", "revenant_shieldbearer", ["revenant", "revenant_archer"], [4, 5], "#4a6a72"], ["Tide Wolves", "rimefang_wolf", ["rimefang_wolf"], [4, 6], "#8a9aa0"]],
}

## The same for the round land, by the land's name (RimLife.names_at).
const ROUND_BANDS := {
	"The Pale Reach": [["The Tusk Takers", "rimehide_troll", ["rimefang_wolf", "drift_lynx"], [3, 4], "#dfe6ee"], ["Ysolde's Far Watch", "gale_guard", ["gale_guard", "gale_bowman"], [3, 4], "#5f8fb0"]],
	"The Black Headlands": [["The Borrowed Lights", "false_lamp", ["false_lamp"], [2, 3], "#ffb45a"], ["The Egg Tax", "gale_bowman", ["gale_guard", "gale_bowman"], [2, 3], "#5f8fb0"]],
	"The Red Dunes": [["The Dry Sailors", "sandscale_raider", ["sandscale_raider"], [3, 5], "#c9a24a"], ["The Glass Drovers", "sandscale_raider", ["sandscale_raider", "sunjar_scarab"], [3, 4], "#2f7a68"]],
	"The East Cape": [["The Reeve's Rent", "gale_guard", ["gale_guard", "gale_bowman"], [4, 5], "#5f8fb0"]],
	"The Cinder Horn": [["The Coal Choir", "cinder_wraith", ["cinder_imp", "vent_crawler"], [3, 4], "#d4602a"]],
}

var squads: Array = []
var trails: Node3D
var ways: RefCounted = preload("res://scripts/mobs/rim_ways.gd").new()
var spawner: MobSpawner
var _tick := 0.0
var _time := 0.0
var _rng := RandomNumberGenerator.new()


static func attach(beyond: Node3D, mobs: MobSpawner) -> Node3D:
	var tr: Node3D = beyond.get("trails")
	if tr == null or mobs == null or (tr.edges as Array).is_empty() or "--no-squads" in OS.get_cmdline_user_args():
		return null
	var q: Node3D = load("res://scripts/mobs/mob_squads.gd").new()
	q.name = "Squads"
	q.trails = tr
	q.spawner = mobs
	beyond.add_child(q)
	return q


func _ready() -> void:
	_rng.randomize()
	for i in SQUADS + ROUND_LAND:
		await preload("res://scripts/ui/loading/load_pace.gd").rest("squads")
		var q := {"gone_until": -1.0, "road": trails if i < SQUADS else ways}
		if _gather(q):
			squads.append(q)


func _physics_process(delta: float) -> void:
	_tick -= delta
	if _tick > 0.0 or not is_instance_valid(spawner.player):
		return
	var dt := 0.5 - _tick
	_tick = 0.5
	_time += dt
	var p := spawner.player.global_position
	var here := Vector2(p.x, p.z)
	for q: Dictionary in squads:
		if float(q.gone_until) >= 0.0:
			if _time >= float(q.gone_until):
				_gather(q, here)
			continue
		var mobs: Array = q.mobs
		if mobs.is_empty():
			_advance(q, dt)
			var d := squad_xz(q).distance_to(here)
			# Warbands leave new players alone around the first gate.
			if d < SHOW and d > TOO_CLOSE and live_squads() < MAX_LIVE \
					and not (EconomyBalance.is_start_area(here) or EconomyBalance.is_start_area(squad_xz(q))):
				_show(q)
		else:
			_lead(q, dt, here)


func live_squads() -> int:
	var n := 0
	for q in squads:
		if not (q.mobs as Array).is_empty():
			n += 1
	return n


func squad_xz(q: Dictionary) -> Vector2:
	return q.road.point_at(q.edge, q.s)


## Every monster the squads have out now.
func all_mobs() -> Array:
	var out: Array = []
	for q in squads:
		for m in q.mobs:
			if is_instance_valid(m) and m.is_inside_tree():
				out.append(m)
	return out


## Puts a new band on a random long, open trail, out of the player's sight.
func _gather(q: Dictionary, away_from := Vector2.INF) -> bool:
	for attempt in 40:
		var i := _rng.randi() % (q.road.edges as Array).size()
		var e: Dictionary = q.road.edges[i]
		var open: Vector2 = e.open
		if open.y - open.x < 60.0:
			continue
		var s := _rng.randf_range(open.x, open.y)
		var at: Vector2 = q.road.point_at(i, s)
		if away_from != Vector2.INF and at.distance_to(away_from) < HIDE:
			continue
		var bands: Array = BANDS[spawner.gen.biome_at(at.x, at.y)]
		if q.road == ways:
			bands = ROUND_BANDS.get(RimLife.names_at(spawner.gen, at)[0], [])
			if bands.is_empty():
				continue
		bands = bands.filter(func(x: Array) -> bool: return not squads.any(func(o: Dictionary) -> bool: return o != q and o.get("name", "") == x[0])) if q.road == ways else bands
		if bands.is_empty():
			continue
		var b: Array = bands[_rng.randi() % bands.size()]
		var ids: Array = [StringName(b[1])]
		for k in _rng.randi_range(int(b[3][0]), int(b[3][1])):
			ids.append(StringName(b[2][_rng.randi() % (b[2] as Array).size()]))
		q.merge({"name": b[0], "color": Color(String(b[4])), "ids": ids, "mobs": [], "edge": i, "s": s, "strength": ids.size(),
			"dir": 1.0 if _rng.randf() < 0.5 else -1.0, "rest": 0.0, "gone_until": -1.0,
			"elite": Mob.ELITES.keys()[_rng.randi() % Mob.ELITES.size()]}, true)
		return true
	q["gone_until"] = _time + 60.0
	return not squads.is_empty() and q in squads


## Moves the squad's point on, across crossroads, turning back where the open
## stretch ends (arches are safe ground).
func _advance(q: Dictionary, dt: float) -> void:
	if float(q.rest) > 0.0:
		q.rest = float(q.rest) - dt
		return
	q.s = float(q.s) + PACE * dt * float(q.dir)
	var e: Dictionary = q.road.edges[q.edge]
	var open: Vector2 = e.open
	if float(q.s) > open.x and float(q.s) < open.y:
		return
	q.s = clampf(float(q.s), open.x, open.y)
	q.rest = _rng.randf_range(REST.x, REST.y)
	var out := float(q.dir) > 0.0
	var node: int = e.b if out else e.a
	# the open stretch reaches the crossroads: maybe take another trail
	if absf(float(q.s) - (float(e.len) if out else 0.0)) < (6.0 if q.road == trails else 20.0):
		var ways: Array = []
		for i: int in q.road.links[node]:
			if i == int(q.edge):
				continue
			var n: Dictionary = q.road.edges[i]
			var from_a: bool = n.a == node
			if n.open.y - n.open.x > 40.0 and (q.road != trails or (n.open.x < 6.0 if from_a else n.len - n.open.y < 6.0)):
				ways.append([i, from_a])
		if not ways.is_empty():
			var w: Array = ways[_rng.randi() % ways.size()]
			q.edge = w[0]
			q.s = q.road.edges[w[0]].open.x if w[1] else q.road.edges[w[0]].open.y
			q.dir = 1.0 if w[1] else -1.0
			return
	q.dir = -float(q.dir)


## Where member i walks: two loose files behind the leader.
func _slot(q: Dictionary, i: int) -> Vector3:
	var back := ceilf(i * 0.5) * SPACING
	var s := clampf(float(q.s) - back * float(q.dir), 0.0, float(q.road.edges[q.edge].len))
	var at: Vector2 = q.road.point_at(q.edge, s)
	if i > 0:
		var side: Vector2 = (q.road.heading_at(q.edge, s) as Vector2).orthogonal()
		at += side * (1.3 if i % 2 == 0 else -1.3) + Vector2(sin(i * 5.1), cos(i * 3.7)) * 0.5
	return Vector3(at.x, _ground(at), at.y)


## The ground, or the deck of a bridge.
func _ground(at: Vector2) -> float:
	return maxf(spawner.gen.height_at(at.x, at.y), BeyondWorldGen.SEA_LEVEL)


func _show(q: Dictionary) -> void:
	var at := squad_xz(q)
	var level := spawner.level_at(at, 1)
	for i in (q.ids as Array).size():
		var m := Mob.create(q.ids[i], level + (1 if i == 0 else 0))
		m.ground_height = spawner.gen.height_at
		m.position = _slot(q, i) + Vector3(0, 0.4 + (float(MobCatalog.MOBS[q.ids[i]].get("hover", 3.0)) if MobCatalog.MOBS[q.ids[i]].get("flying", false) else 0.0), 0)
		m.home = m.position
		m.march = m.position
		if i == 0:
			m.elite = String(q.elite)
			m.set_meta("squad_leader", true)
		m.set_meta("squad", String(q.name))
		var first := i == 0
		spawner.let_in(m, func() -> void:
			if first and String(m.def.get("plan", "")) == "biped":
				_banner(m, q.color))
		(q.mobs as Array).append(m)
		m.died.connect(_on_died.bind(q))


## While they are out: the point waits for the column, a fight stops the march,
## and one alarm wakes everybody.
func _lead(q: Dictionary, dt: float, here: Vector2) -> void:
	var fighting: Node3D = null
	var near := false
	var close := false
	for m in q.mobs:
		if not is_instance_valid(m) or m.is_dead():
			continue
		if not m.is_inside_tree():   # still on its way in (MobSpawner.let_in)
			close = true
			continue
		if m.state in [Mob.State.ALERT, Mob.State.CHASE, Mob.State.ATTACK, Mob.State.STAGGER] and m._valid_target(m.target):
			fighting = m.target
		var mp := Vector2(m.global_position.x, m.global_position.z)
		near = near or mp.distance_to(squad_xz(q)) < 7.0
		close = close or mp.distance_to(here) < HIDE
	if not close:
		_hide(q)
		return
	if fighting == null and near:
		_advance(q, dt)
	for i in (q.mobs as Array).size():
		var m = q.mobs[i]
		if not is_instance_valid(m) or not m.is_inside_tree() or m.is_dead():
			continue
		if fighting:
			if m.state in [Mob.State.IDLE, Mob.State.WANDER]:
				m.target = fighting
				m._set_state(Mob.State.ALERT)
				m._state_t = 0.3 + 0.2 * i
			continue
		m.march = _slot(q, i)
		m.home = m.march


func _hide(q: Dictionary) -> void:
	var left: Array = []
	for m in q.mobs:
		if is_instance_valid(m):
			if not m.is_dead():
				left.append(m.mob_id)
			m.queue_free()
	q.mobs = []
	if left.is_empty():
		q.gone_until = _time + GATHER_SEC
	else:
		q.ids = left


func _on_died(_m: Mob, q: Dictionary) -> void:
	for m in q.mobs:
		if is_instance_valid(m) and not m.is_dead():
			return
	q.mobs = []      # the corpses look after themselves
	q.gone_until = _time + GATHER_SEC
	# A whole band is worth more than its parts.
	var p := spawner.player
	if is_instance_valid(p) and Vector2(p.global_position.x, p.global_position.z).distance_to(squad_xz(q)) < HIDE:
		var gold := int(q.strength) * 4 + spawner.level_at(squad_xz(q)) * 2
		PlayerData.add_gold(gold)
		Combat.events.notice.emit("%s broken. You take their toll chest: %d gold." % [q.name, gold])
	broken.emit(q)


## A ragged standard on the leader's back.
func _banner(m: Mob, col: Color) -> void:
	var h := m.collision_size().y
	var pole := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.025
	cyl.bottom_radius = 0.035
	cyl.height = 1.9
	cyl.radial_segments = 6
	cyl.rings = 1
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.2, 0.14, 0.1)
	wood.roughness = 0.9
	cyl.material = wood
	pole.mesh = cyl
	pole.position = Vector3(0.12, h + 0.35, 0.28)
	pole.rotation_degrees = Vector3(8, 0, -5)
	pole.visibility_range_end = 120.0
	var cloth := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# a swallow-tailed strip, torn unevenly
	var edge := [0.0, 0.16, 0.32, 0.48, 0.62]
	for k in edge.size() - 1:
		var y0 := 0.9 - float(edge[k]) * 1.5
		var y1 := 0.9 - float(edge[k + 1]) * 1.5
		var w0 := 0.46 - 0.05 * (k % 2)
		var w1 := 0.46 - 0.05 * ((k + 1) % 2)
		var quad := [Vector3(0, y0, 0), Vector3(w0, y0, 0.05 * sin(k * 1.7)), Vector3(w1, y1, 0.05 * sin((k + 1) * 1.7)), Vector3(0, y1, 0)]
		for v: int in ([0, 1, 2, 0, 2, 3] if k < edge.size() - 2 else [0, 1, 3]):
			st.add_vertex(quad[v])
	st.generate_normals()
	cloth.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col.darkened(0.25)
	mat.roughness = 1.0
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloth.material_override = mat
	pole.add_child(cloth)
	m.add_child(pole)
