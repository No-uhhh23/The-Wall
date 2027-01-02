extends Node
## Takes the tester anywhere, for the test menu (test_menu.gd): a place, a person or what a quest step waits for, in
## town or beyond the Wall. A jump that changed a quest loads the scene afresh, as Continue would; one within the same
## land only blinks.
##
## A goal: {"beyond": bool, "xz": Vector2}           open ground about "off" metres from there, facing it
##         {"beyond": bool, "who": person key}       beside them, wherever they are standing by then
##         {"beyond": true, "gate": spawn}           out of that gate, open or sealed

const Journeys := preload("res://scripts/testing/test_journey.gd")
const Tales := preload("res://scripts/quests/towns/town_tales.gd")
const Ways := preload("res://scripts/world/ways.gd")
const ROUND := 260.0          # metres round the goal that should stand before you see it
const WAIT := 40.0            # or as many seconds at most

var _goal := {}               # what to do once the scene is up
var _loading := false         # on the way through the loading screen
var _from := 0                # the scene that is being left
var _there := 0               # the scene you are being set down in
var _sheet: ColorRect
var moving := false           # between two places
var is_open: bool:            # in the dark no other menu opens ("modal_ui")
	get:
		return moving and not _loading
var last_word := ""           # why the last journey did not end where it should ("" = it did)


static func step_goal(quest: StringName, step: String) -> Dictionary:
	var t: Dictionary = MainQuest.TARGETS.get("%s/%s" % [quest, step], {})
	if t.has("site"):
		var castle := MainQuest.site_landmark(t.site)
		var off := 30.0
		if castle != "" and BeyondLandmarks.SITES.has(castle) and BeyondLandmarks.SITES[castle][0] == "castle" or String(t.site).begins_with("lair:"):
			off = 85.0
		return {"beyond": true, "xz": MainQuest.site_xz(t.site), "off": off}
	if t.has("npc"):
		return {"beyond": false, "who": String(t.npc)}
	if quest == MainQuest.AFTER:
		match step:
			"cross":
				return {"beyond": false, "gate": GateLocks.FIRST_GATE}
			"loot", "return":
				return {"beyond": true, "gate": GateLocks.FIRST_GATE}
			"sell":
				return {"beyond": false, "who": "quillon"}
			"pay":
				return {"beyond": false, "who": "ilsabet"}
	return {"beyond": false}


static func side_goal(id: StringName) -> Dictionary:
	var s := Journeys.side()
	var st: Dictionary = s.step(id)
	var d: Dictionary = s.def(id)
	if st.has("site") and st.site.has("spawn"):
		return {"beyond": true, "xz": BeyondTravel.SPAWNS[st.site.spawn].xz + st.site.get("off", Vector2.ZERO), "off": 25.0}
	var town := String(d.get("town", ""))
	if st.has("site") and st.site.has("town"):
		return {"beyond": true, "xz": _flat(BeyondTowns.spot(st.site.town, st.site.spot).origin), "off": 4.0}
	if st.has("npc") and Tales.town_of(st.npc) != "":
		return {"beyond": true, "who": String(st.npc), "xz": _flat(BeyondTowns.frame(Tales.town_of(st.npc)).origin), "off": 50.0}
	if town != "":
		return {"beyond": true, "xz": _flat(BeyondTowns.frame(town).origin), "off": 50.0}
	if st.has("npc"):
		return {"beyond": false, "who": String(st.npc)}
	return {"beyond": false}


static func _flat(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _scene(beyond: bool) -> Node:
	var s := get_tree().current_scene
	return s if s and s.scene_file_path == (BeyondTravel.BEYOND_SCENE if beyond else BeyondTravel.OUTPOST_SCENE) else null


## `afresh`: a quest was changed, so the scene is loaded again even when you are in it.
func go(goal: Dictionary, afresh := false) -> void:
	if not SaveGame.in_test() or moving or get_node("/root/Loading").busy:
		return
	moving = true
	last_word = ""
	if not goal.beyond:
		Journeys.journey().came_from_beyond = false      # nobody walked home
	_goal = goal
	if not afresh and _scene(goal.beyond) and not (goal.beyond and goal.has("gate")):
		var fade := Blackout.sheet(_scene(goal.beyond))
		_sheet = fade
		var tw := create_tween()
		tw.tween_property(fade, "color:a", 1.0, 0.25)
		await tw.finished
		_arrive()
		return
	_from = get_tree().current_scene.get_instance_id()
	_loading = true
	PlayerData.save()
	if goal.beyond:
		var spawn: StringName = goal.gate if goal.has("gate") else MainQuest.nearest_spawn(goal.xz)
		BeyondTravel.pending_spawn = spawn      # not enter(): that turns away from a sealed gate
		LoadingScreen.go(get_tree(), BeyondTravel.BEYOND_SCENE, {"spawn": spawn})
	else:
		BeyondTravel.last_spawn = &""
		LoadingScreen.go(get_tree(), BeyondTravel.OUTPOST_SCENE, {"destination": "The Outpost"})


func _process(_delta: float) -> void:
	if moving and not _loading and _there and (get_tree().current_scene == null or get_tree().current_scene.get_instance_id() != _there):
		_there = 0      # the land went away under the journey
		_sheet = null
		moving = false
	if not _loading:
		return
	var s := get_tree().current_scene
	if s == null or s.get_instance_id() == _from:
		return
	if not SaveGame.in_test():      # another character was chosen on the way
		_loading = false
		moving = false
		return
	if _scene(_goal.beyond) == null or not _up(s):
		return
	if _sheet == null and _wants_a_spot():
		_sheet = Blackout.sheet(s, Color.BLACK)      # the curtain rises on the dark, not on the gate
	if not get_node("/root/Loading").busy:
		_loading = false
		_arrive()


func _up(s: Node) -> bool:
	return s.get("ready_to_play") != false and s.get("is_built") != false


func _wants_a_spot() -> bool:
	return _goal.has("xz") or _goal.has("who") or (_goal.has("gate") and not _goal.beyond)


func _arrive() -> void:
	_there = get_tree().current_scene.get_instance_id()
	if _wants_a_spot():
		if _sheet == null:
			_sheet = Blackout.sheet(get_tree().current_scene, Color.BLACK)
		await _set_down(get_tree().current_scene)
	if is_instance_valid(_sheet):
		var layer := _sheet.get_parent()
		var tw := create_tween()
		tw.tween_property(_sheet, "color:a", 0.0, 0.4)
		tw.tween_callback(layer.queue_free)
	_sheet = null
	_there = 0
	moving = false


func _set_down(s: Node) -> void:
	var player := s.get("player") as Adventurer
	if player == null:
		last_word = "nobody to set down"
		return
	var life := Combat.health_of(player)
	var was := life.invulnerable
	life.invulnerable = true
	var beyond: bool = _goal.beyond
	var at := Vector3.INF
	var target := Vector3.INF
	if _goal.has("xz"):
		var xz: Vector2 = _goal.xz
		target = Vector3(xz.x, _ground(s, xz.x, xz.y), xz.y)
		await _let_it_stand(s, xz)
		at = await _open_ground(s, player, target, float(_goal.get("off", 6.0)))
		if at.is_finite():
			_put(player, at, target)
	if _goal.has("gate"):
		for shaft in get_tree().get_nodes_in_group("shafts"):
			if shaft.spawn == _goal.gate:
				var info: Dictionary = s.outpost.return_point(_goal.gate)
				target = info.mouth
				at = target + (info.get("out", Vector3.BACK) as Vector3) * 9.0
				at.y = _ground(s, at.x, at.z)
				_put(player, at, target)
	if _goal.has("who"):
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < WAIT * 1000.0:
			target = _person(s, _goal.who)
			if target.is_finite() and target != Vector3.ZERO:
				break
			await get_tree().process_frame
		if target.is_finite() and target != Vector3.ZERO:
			at = await _beside(player, target)
			_put(player, at, target)
		else:
			at = Vector3.INF
	if not at.is_finite():
		last_word = "no way there"
		Notices.tell("The test menu found nowhere to stand there.")
	for i in 20:      # the floor takes hold of you in the dark
		await get_tree().physics_frame
	if is_instance_valid(life):
		life.invulnerable = was


func _put(player: Adventurer, at: Vector3, face: Vector3) -> void:
	player.global_position = at + Vector3(0, 0.3, 0)
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	var to := face - at
	if Vector2(to.x, to.z).length() > 0.1:
		var yaw := atan2(-to.x, -to.z)
		player.rotation.y = yaw
		var ctl := player.get_node_or_null("PlayerController")
		if ctl:
			ctl._yaw = yaw


func _ground(s: Node, x: float, z: float) -> float:
	if s.scene_file_path == BeyondTravel.BEYOND_SCENE:
		return s.gen.height_at(x, z)
	return s.outpost.town.ground.height(x, z) if absf(x) < ReachShape.FROM else ReachShape.ground(x, z)      # along the Wall


## The land round a place that was kilometres off goes up before anybody sees it (as Beyond._build_round_gate does).
func _let_it_stand(s: Node, xz: Vector2) -> void:
	var player: Adventurer = s.player
	var held := player.disable_mode
	player.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE      # what stands by the gate may still push you
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var until := Time.get_ticks_msec() + int(WAIT * 1000.0)
	var at := Vector3(xz.x, _ground(s, xz.x, xz.y), xz.y)
	if s.scene_file_path == BeyondTravel.BEYOND_SCENE:
		var eye := Node3D.new()
		s.add_child(eye)
		eye.global_position = at
		s.near.viewer = eye
		await s.terrain.refresh_now(at)
		while Time.get_ticks_msec() < until and not (s.rim_ready and s.north_ready and s.near.stands(xz, ROUND)):
			await get_tree().process_frame
		s.near.viewer = player
		eye.queue_free()
	elif absf(xz.x) > ReachShape.FROM - ROUND:
		var land: Node = s.outpost.reach      # goes by the camera, which stays behind while you are held
		var cam := get_viewport().get_camera_3d()
		while Time.get_ticks_msec() < until and not (land.near and land.near.stands(xz, ROUND)):
			if cam:
				cam.global_position = at + Vector3.UP * 3.0
			await get_tree().process_frame
	player.process_mode = Node.PROCESS_MODE_INHERIT
	player.disable_mode = held


## Ground with open sky that one can stand on, about `off` metres from `target`, on the side people come from.
func _open_ground(s: Node, player: Adventurer, target: Vector3, off: float) -> Vector3:
	await get_tree().physics_frame
	var beyond: bool = s.scene_file_path == BeyondTravel.BEYOND_SCENE
	var first := 0.0
	if beyond:
		var gate: Vector2 = BeyondTravel.SPAWNS[MainQuest.nearest_spawn(Vector2(target.x, target.z))].xz
		first = (gate - Vector2(target.x, target.z)).angle()
	else:
		first = PI * 0.5
	for far: float in [1.0, 1.25, 0.8, 1.6, 2.1, 0.5, 2.8]:
		for k in 16:
			var turn := ceilf(k * 0.5) * (1.0 if k % 2 else -1.0) * TAU / 16.0
			var p := target + Vector3(cos(first + turn), 0, sin(first + turn)) * off * far
			p.y = _ground(s, p.x, p.z)
			if beyond and (s._is_lost(p) or p.y < BeyondWorldGen.SEA_LEVEL + 0.2 or Ways.flatness(p.x, p.z) < Ways.STAND):
				continue
			var hit := _ray(player, p + Vector3.UP * 40.0, p + Vector3.DOWN * 3.0)
			if hit.is_finite() and absf(hit.y - p.y) < 0.8 and _roomy(player, hit):
				return hit
	return Vector3.INF


## Within a step or two of somebody, on their floor, with nothing between you.
func _beside(player: Adventurer, who: Vector3) -> Vector3:
	await get_tree().physics_frame
	for r: float in [1.9, 2.4, 1.5, 2.9]:
		for k in 16:
			var p := who + Vector3.BACK.rotated(Vector3.UP, TAU * k / 16.0) * r
			var hit := _ray(player, p + Vector3.UP * 1.6, p + Vector3.DOWN * 2.0)
			if hit.is_finite() and absf(hit.y - who.y) < 0.7 and _roomy(player, hit) \
					and not _ray(player, hit + Vector3.UP * 1.3, who + Vector3.UP * 1.3).is_finite():
				return hit
	return who + Vector3(0, 0.2, 1.4)


func _ray(player: Adventurer, a: Vector3, b: Vector3) -> Vector3:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1)
	var space := player.get_world_3d().direct_space_state
	for i in 8:
		var hit := space.intersect_ray(q)
		if hit.is_empty():
			break
		if not hit.collider is CharacterBody3D:
			return hit.position
		q.exclude = q.exclude + [hit.rid]
	return Vector3.INF


func _roomy(player: Adventurer, at: Vector3) -> bool:
	var ball := SphereShape3D.new()
	ball.radius = 0.45
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball
	q.collision_mask = 1
	q.exclude = [player.get_rid()]
	for up: float in [0.75, 1.5]:
		q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * up)
		for hit in player.get_world_3d().direct_space_state.intersect_shape(q, 4):
			if not hit.collider is CharacterBody3D:
				return false
	return true


## Where somebody stands now; INF while nobody knows.
func _person(s: Node, key: String) -> Vector3:
	if s.scene_file_path == BeyondTravel.BEYOND_SCENE:
		var town := Tales.town_of(key)
		var body := BeyondTowns.person(town, key) if town != "" else null
		return body.global_position if body else Vector3.INF
	var story := s.get_node_or_null("StoryOutpost") as StoryOutpost
	var folk := s.get_node_or_null("SideQuestScene")
	if story == null or folk == null or story.hosts == null:
		return Vector3.INF
	if key in ["maren", "hask", "odric", "ilse", "quillon", "vesper", "aurel"]:
		return story.npc_position(key)
	if key == "ilsabet":
		return story.hosts.innkeeper.global_position if is_instance_valid(story.hosts.innkeeper) else Vector3.INF
	return folk.where(key)
