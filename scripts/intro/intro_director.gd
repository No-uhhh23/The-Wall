class_name IntroDirector
extends Node
## Runs the first evening: the climb up the cliff, the meeting with the guide,
## the tour and the rules, the innkeeper and the free first night.
## Journey adds it to main.tscn until SaveGame.intro_done is true.
##
## Stages: climb -> greet -> tour -> inn -> bed -> morning (intro done).

const L := preload("res://scripts/intro/intro_lines.gd")

var hosts: OutpostHosts
var skip_climb := false

var main: Node
var player: Adventurer
var trail: ClimbTrail
var _checkpoint := 0          # the highest leg reached
var _falls := 0
var _beats_shown := {}
var _stage := "climb"
var _saved_fall_limit := -40.0
var _zone_label: CanvasItem
var _wind: GPUParticles3D


func _ready() -> void:
	main = get_parent()
	player = main.get_node("Player")
	hosts.intro_active = true
	player.fall.off = true   # the climb and the tour have their own way of picking you up
	if SaveGame.nights_paid <= 0 and not SaveGame.intro_done:
		SaveGame.nights_paid = 1   # the free first night (running main.tscn directly)
	_zone_label = main.get_node_or_null("HUD/ZoneLabel")
	if "fall_limit" in main:
		_saved_fall_limit = main.fall_limit
	# The guide waits at the top of the trail.
	var arrive := hosts.spot("OutpostArrival")
	var g := hosts.brain_of(hosts.guide)
	g.place(arrive + Vector3(0, 0, -9))
	g.watch = null
	g.town = hosts.town()   # lead along the streets, not through the houses
	if skip_climb:
		_start_at_top.call_deferred(arrive)
	else:
		_start_climb.call_deferred(arrive)


# ------------------------------------------------------------------- climb

func _start_climb(arrive: Vector3) -> void:
	hosts.set_black(1.0)
	var gate := ClimbGate.of(get_tree())
	if gate:
		gate.open_now()
	if "fall_limit" in main:
		main.fall_limit = -10000.0
	if _zone_label:
		_zone_label.visible = false
	trail = ClimbTrail.new()
	trail.name = "ClimbTrail"
	trail.arrival = Vector3(arrive.x, 0.0, arrive.z)
	trail.vista = main.get_node_or_null("Vista")
	main.add_child(trail)
	if not trail.is_built:
		# The trail builds over several frames behind the loading screen: keep
		# the player still until its ground exists.
		var was: Node.ProcessMode = player.process_mode
		player.process_mode = Node.PROCESS_MODE_DISABLED
		await trail.built
		if not is_instance_valid(player):
			return
		player.process_mode = was
	_put_player(trail.start_point, trail.start_yaw)
	_add_wind()
	trail.course.hazards.start(player)
	hosts.set_intro_objective("Climb the last stretch to the outpost")
	hosts.set_waypoint(trail.top_point, "Outpost")
	await preload("res://scripts/ui/loading/load_pace.gd").lifted()   # the title opens with the curtain
	await get_tree().create_timer(0.4).timeout
	hosts.fade_to(0.0, 2.5)
	await hosts.show_center(L.PROLOGUE_TITLE, 1.6, 54)
	await hosts.toast(Controls.fill(L.CLIMB_HINT))
	if _stage == "climb":
		hosts.toast(Controls.fill(L.CLIMB_HINT_JUMP))


func _start_at_top(arrive: Vector3) -> void:
	_put_player(arrive + Vector3(0, 0.3, -1), PI if arrive.z > 0 else 0.0)
	_arrive()


func _put_player(p: Vector3, yaw: float) -> void:
	player.global_position = p
	player.velocity = Vector3.ZERO
	player.rotation.y = yaw
	var ctl := player.get_node_or_null("PlayerController")
	if ctl and "_yaw" in ctl:
		ctl._yaw = yaw


func _add_wind() -> void:
	_wind = GPUParticles3D.new()
	_wind.amount = 90
	_wind.lifetime = 2.2
	_wind.visibility_aabb = AABB(Vector3(-40, -20, -40), Vector3(80, 40, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(18, 8, 14)
	pm.direction = Vector3(1, 0.08, 0.2)
	pm.spread = 8.0
	pm.initial_velocity_min = 9.0
	pm.initial_velocity_max = 15.0
	pm.gravity = Vector3.ZERO
	pm.scale_min = 0.6
	pm.scale_max = 1.4
	_wind.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.025)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1, 1, 1, 0.22)
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	_wind.draw_pass_1 = q
	player.add_child(_wind)
	_wind.position = Vector3(-8, 2, 0)


## How far you drop before the screen goes dark, and how far a landing may be
## below where you left the road and still count as staying on it.
const FALLS := 9.0
const HOP := 4.0

var _footing := Vector3.INF      # the last place on the road you stood
var _airborne := 0.0
var _astray := 0.0


func _physics_process(delta: float) -> void:
	if _stage != "climb" or trail == null or not trail.is_built:
		return
	var p := player.global_position
	if not _footing.is_finite() or p.distance_to(_footing) > 60.0:   # just put here
		_footing = p
	if player.is_on_floor():
		_airborne = 0.0
		# Landed on the leg below, or on some rock that is not the road.
		var at := trail.locate(p)
		var way := trail.road(int(at.x), clampf(at.y, 0.0, trail.leg_length))
		_astray = _astray + delta if p.y < way.y - 1.5 else 0.0
		if p.y < _footing.y - HOP or _astray > 1.0:
			_respawn()
			return
		if _astray == 0.0:
			_footing = p
			_think(int(at.x))
	else:
		_airborne += delta
		if p.y < _footing.y - FALLS or _airborne > 3.0:
			_respawn()
			return
	# At the top?
	if p.y > trail.arrival.y - 0.6 and Vector2(p.x - trail.top_point.x, p.z - trail.top_point.z).length() < 7.0:
		_arrive()


## A thought the first time you set foot on each leg.
func _think(leg: int) -> void:
	_checkpoint = maxi(_checkpoint, leg)
	if not _beats_shown.has(leg) and leg < L.CLIMB.size():
		_beats_shown[leg] = true
		hosts.subtitle(L.CLIMB[leg])


## Back to the ledge before the place you slipped. No loading, nothing lost.
func _respawn() -> void:
	_stage = "respawn"
	var spot := trail.safe_spot(trail.locate(_footing))
	await hosts.fade_to(1.0, 0.25)
	if not is_instance_valid(player):
		return
	_put_player(spot["pos"], spot["yaw"])
	trail.course.hazards.mend()
	_footing = spot["pos"]
	_airborne = 0.0
	_astray = 0.0
	await get_tree().create_timer(0.15).timeout
	_stage = "climb"
	hosts.fade_to(0.0, 0.45)
	_falls += 1
	if _falls <= 2 or _falls % 4 == 0:
		hosts.subtitle([["", L.SLIPPED[(_falls - 1) % L.SLIPPED.size()]]], 1.6)


# ------------------------------------------------------------- arrival

func _arrive() -> void:
	if _stage == "greet":
		return
	_stage = "greet"
	if "fall_limit" in main:
		main.fall_limit = _saved_fall_limit
	if _zone_label:
		_zone_label.visible = true
	if _wind:
		_wind.emitting = false
	if trail:
		trail.course.hazards.stop()
	hosts.set_waypoint(hosts.guide, L.GUIDE)
	hosts.set_intro_objective("Talk to the stranger waiting at the top")
	hosts.show_center("THE OUTPOST", 2.0, 60)
	hosts.toast("Last safe ground before the Wall")
	var gate := ClimbGate.of(get_tree())
	if gate:
		gate.shut_behind([player, hosts.guide])
	var g := hosts.brain_of(hosts.guide)
	g.watch = player
	# The guide walks over to meet you.
	var meet := player.global_position + (hosts.guide.global_position - player.global_position).normalized() * 2.6
	await g.go_to(Vector3(meet.x, hosts.guide.global_position.y, meet.z))
	await _wait_near(hosts.guide, 4.5)
	g.face_point(player.global_position)
	await hosts.dialogue.say(L.GREETING)
	var pick := await hosts.dialogue.ask(L.GUIDE, L.GREETING_ASK, L.GREETING_OPTIONS)
	if pick == 0:
		await hosts.dialogue.say(L.TOUR_START)
		await _tour()
	else:
		await hosts.dialogue.say(L.SHORT_VERSION)
	await _inn()


## Horizontal distance, but a floor apart counts as far.
func _dist_xz_y(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length() + maxf(absf(a.y - b.y) - 1.2, 0.0) * 4.0


func _wait_near(who: Node3D, dist: float) -> void:
	while player.global_position.distance_to(who.global_position) > dist:
		await get_tree().physics_frame


# ------------------------------------------------------------------- tour

func _tour() -> void:
	_stage = "tour"
	var g := hosts.brain_of(hosts.guide)
	hosts.set_intro_objective(L.FOLLOW)
	hosts.set_waypoint(hosts.guide, L.GUIDE)
	for stop in L.TOUR_ORDER:
		await _leave_building(g)
		await g.go_to(hosts.spot(stop), player)
		await _wait_near(hosts.guide, 6.0)
		g.face_point(player.global_position)
		await hosts.dialogue.say(L.TOUR[stop])


## If the guide is standing inside a building (the Loot Exchange counter),
## walk out through its door first instead of into a wall.
func _leave_building(g: GuideBrain) -> void:
	var here := hosts.guide.global_position
	var best: Node3D = null
	var best_d := 14.0
	for n in get_tree().get_nodes_in_group("building_doors"):
		var d := (n as Node3D).global_position.distance_to(here)
		if d < best_d:
			best_d = d
			best = n
	if best == null or best_d < 1.5:
		return
	var door := best.global_position
	await g.go_to(door, player)
	# One more step out, away from where we were.
	var out := door - here
	out.y = 0.0
	await g.go_to(door + out.normalized() * 2.5, player)


# -------------------------------------------------------------------- inn

func _inn() -> void:
	_stage = "inn"
	var g := hosts.brain_of(hosts.guide)
	hosts.set_intro_objective(L.FOLLOW + " to %s" % L.INN)
	hosts.set_waypoint(hosts.guide, L.GUIDE)
	await _leave_building(g)
	await g.go_to(hosts.spot("TourInn"), player)
	_evening()
	await _wait_near(hosts.guide, 6.0)
	g.face_point(player.global_position)
	await hosts.dialogue.say(L.INN_GUIDE)
	# In through the door to the bar, where the innkeeper stands.
	var door := hosts.spot("InnDoor")
	var keeper := hosts.spot("InnkeeperSpot")
	await g.go_to(door, player)
	var at_bar := keeper + (door - keeper).normalized() * 2.2
	await g.go_to(Vector3(at_bar.x, keeper.y, at_bar.z) + (door - keeper).cross(Vector3.UP).normalized() * 1.2, player)
	hosts.set_waypoint(hosts.innkeeper, L.INNKEEPER)
	hosts.set_intro_objective("Talk to %s, the innkeeper" % L.INNKEEPER)
	await _wait_near(hosts.innkeeper, 5.0)
	hosts.brain_of(hosts.innkeeper).face_point(player.global_position)
	var lines := []
	for line in L.INN_TALK:
		var text: String = line[1]
		lines.append([line[0], text % Journey.night_cost() if "%d" in text else text])
	await hosts.dialogue.say(lines)
	# Odric heads back out and waits by the door for the morning.
	g.go_to(hosts.spot("TourInn"))
	_stage = "bed"
	hosts.set_intro_objective(L.GO_TO_BED)
	# Waypoints up the stairs to Room 1 (markers from the outpost's inn).
	for m in ["InnStairsFoot", "InnUpstairs", "FirstNightRoomDoor", "FirstNightBed"]:
		if m != "FirstNightBed" and hosts._marker(m) == null:
			continue
		var p := hosts.spot(m)
		hosts.set_waypoint(p, "Room 1" if m != "FirstNightBed" else "Your bed")
		while _dist_xz_y(player.global_position, p) > (2.6 if m == "FirstNightBed" else 1.8):
			await get_tree().physics_frame
	Notices.ask(hosts, "", "")
	hosts.set_waypoint(null)
	await _sleep()


## Light goes golden while the tour ends at the inn.
func _evening() -> void:
	var env := main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env and ResourceLoader.exists(ArtStyle.ENVIRONMENTS["golden_hour"]):
		env.environment = ArtStyle.environment("golden_hour")


func _morning() -> void:
	var env := main.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env and ResourceLoader.exists(ArtStyle.ENVIRONMENTS["outpost_day"]):
		env.environment = ArtStyle.environment("outpost_day")


func _sleep() -> void:
	Journey.sleep_night()
	await hosts.fade_to(1.0, 1.4)
	for t in L.NIGHT:
		if t == L.NIGHT[L.NIGHT.size() - 1]:
			_morning()
		await hosts.show_center(t, 2.4, 38)
	_put_player(hosts.spot("FirstNightBed") + Vector3(0, 0.3, 0), player.rotation.y)
	hosts.brain_of(hosts.guide).place(hosts.spot("TourInn"))
	hosts.intro_active = false
	player.fall.off = false
	Journey.finish_intro()
	hosts.set_intro_objective("")
	await hosts.fade_to(0.0, 1.6)
	hosts.toast("Quest started: %s" % Journey.QUEST_DEFS[Journey.QUEST]["title"])
	await hosts.subtitle(L.MORNING, 2.6)
	hosts.set_waypoint(hosts.spot("TourWallGate"), "The Wallwood")
	_stage = "done"
	# Drop the waypoint once the player is through the gate.
	while is_inside_tree() and player.global_position.distance_to(hosts.spot("TourWallGate")) > 10.0:
		await get_tree().create_timer(0.5).timeout
	hosts.set_waypoint(null)
	queue_free()
