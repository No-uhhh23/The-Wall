extends Node3D
## Root of the land beyond the wall.
##
## On load: builds the terrain data on a thread (cached after the first run),
## then the ground, vegetation and landmarks, then drops the player at the
## spawn BeyondTravel asked for. Each spawn has a glowing "way back" shaft
## mouth that returns to the outpost.
##
## To test a spawn directly: run this scene with  -- --spawn=frostpeak_ledge

const PLAYER_SCENE := preload("res://scenes/characters/player.tscn")
const FALL_LIMIT := -150.0
const SEA_EDGE := 90.0          # metres from the edge of the world
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

@onready var terrain: BeyondTerrain = $Terrain
@onready var scatter: BeyondScatter = $Scatter
@onready var landmarks: BeyondLandmarks = $Landmarks
@onready var spawns_root: Node3D = $Spawns
@onready var loading: Control = $HUD/Loading
@onready var region_label: Label = $HUD/RegionLabel
@onready var compass_label: Label = $HUD/CompassLabel
@onready var message_label: Label = $HUD/MessageLabel

var gen := BeyondWorldGen.new()
var trails: Node3D = preload("res://scripts/beyond/beyond_trails.gd").new()   # rough trails between places
var wonders := Wonders.new()
var player: Adventurer
var spawn_name: StringName
var ready_to_play := false
signal world_ready
## The land north of the mountains stands too (a few seconds after world_ready).
var north_ready := false
signal north_built

var _thread: Thread
var _turned_back := false
var _region := -1
var _region_candidate := -1
var _region_timer := 0.0
var _beacon: Node3D
var wall: Node3D                # the back of the Wall, behind the land
var structures: BeyondStructures
var _clear: Array = []           # kept clear of grass (the ground cover holds this same list)
var _static_kids := {}           # children that are the land, not the trip (keeping the land)
var _gates_done := false         # all sixteen gates stand
var _kept_day := -1              # game day the land was put aside (keeping the land)
var _kept_slot := -1
var _aside: Array = []           # [parent, child] taken out by put_aside, put back by re_enter
var _art: Script = load("res://art/art_style.gd") if ResourceLoader.exists("res://art/art_style.gd") else null


func _enter_tree() -> void:
	_setup_input()


func _ready() -> void:
	Adventurer.water_level = BeyondWorldGen.SEA_LEVEL
	_apply_art_style()
	spawn_name = BeyondTravel.take_spawn()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--spawn=") and BeyondTravel.SPAWNS.has(StringName(arg.substr(8))):
			spawn_name = StringName(arg.substr(8))
			BeyondTravel.last_spawn = spawn_name
	loading.visible = true
	region_label.modulate.a = 0.0
	region_label.add_theme_font_override("font", UiTheme.font("heading_bold"))
	trails.name = "Trails"
	add_child(trails)
	trails.prepare()   # reads the stored trail network on a worker
	_thread = Thread.new()
	_thread.start(gen.load_or_generate)


func _process(delta: float) -> void:
	if not ready_to_play:
		if _thread != null and not _thread.is_alive():
			_thread.wait_to_finish()
			_thread = null
			_finish_loading()
		return
	_update_region(delta)
	_update_compass()


func _physics_process(delta: float) -> void:
	if not ready_to_play:
		return
	if player.global_position.y < FALL_LIMIT:
		_place_player(spawn_name)
	_hold_at_sea(delta)


## The northern sea has no far shore: past the last rocks a current carries you back.
func _hold_at_sea(delta: float) -> void:
	var p := player.global_position
	if p.z > -BeyondWorldGen.HALF or BeyondWorldGen.inside(p.x, p.z, SEA_EDGE):
		_turned_back = false
		return
	var lim := BeyondWorldGen.HALF - SEA_EDGE
	var home := Vector3(clampf(p.x, -lim, lim), p.y, maxf(p.z, -BeyondWorldGen.NORTH + SEA_EDGE))
	player.global_position = p.move_toward(home, delta * (4.0 + p.distance_to(home) * 1.5))
	if not _turned_back:
		_turned_back = true
		_flash("The current will not let you go further out.")


func _exit_tree() -> void:
	Adventurer.water_level = -INF
	if _thread != null:
		_thread.wait_to_finish()


func _finish_loading() -> void:
	await terrain.setup(gen)
	# The Wall's back face (scripts/wall/): a worker sculpts it while the rest goes up.
	wall = TheWall.attach_back(self, gen)
	await Pace.rest("beyond: wall back")
	await landmarks.build(gen)
	_beacon = landmarks.get_node_or_null("BeaconofAster")
	await _make_spawns()
	var clear := []
	for m in spawns_root.get_children():
		clear.append([Vector2(m.position.x, m.position.z), 30.0, 9.5])   # third: how far short grass stays away
	for l in landmarks.get_children():
		if not String(l.name).begins_with("FloatingIsland"):
			clear.append([Vector2(l.position.x, l.position.z), 94.0 if l.get_meta("landmark_kind", "") == "castle" else 70.0, 0.0, l])   # fourth: trees stay out, but grass and flowers grow up to its walls
	for t: String in BeyondWorldGen.TOWNS:
		clear.append([BeyondWorldGen.TOWNS[t][0], 68.0])
	for k: StringName in BeyondPlaces.PLACES:
		clear.append([BeyondPlaces.PLACES[k].xz, float(BeyondPlaces.PLACES[k].radius)])
	if has_node("/root/Secrets"):  # hidden places (scripts/secrets/), worked out on a worker
		var secrets := get_node("/root/Secrets")
		var lms: Array = secrets.landmark_list(landmarks)
		var found: Array = []
		await Pace.on_worker(func() -> void: found.append_array(secrets.beyond_clearings(gen, lms)), "beyond: secret clearings")
		clear.append_array(found)
		for f in found:
			trails.avoid.append([f[0], minf(f[1], 24.0)])
	await Pace.rest("beyond: secret clearings")
	# Smaller places between the landmarks: camps, towers, shrines, farms (beyond_structures.gd).
	structures = BeyondStructures.new()
	structures.name = "Structures"
	add_child(structures)
	await structures.build(gen, clear.duplicate())
	clear.append_array(structures.clearings())
	await trails.build(self)   # before the scatter, which stays off them
	await Pace.rest("beyond: trails")
	var lying: Array = trails.get_node("Props").clearings()   # grass may grow through a carcass, trees may not
	add_child(wonders)   # strange sights where the trails are emptiest (scripts/wonders/)
	await wonders.choose(self, clear + lying)
	clear.append_array(wonders.clearings())
	clear.append_array(HiddenMounts.clearings())   # far from every trail (scripts/mounts/hidden_mounts.gd)
	await Pace.rest("beyond: wonders")
	await scatter.build(gen, clear + lying)
	clear.append_array(scatter.pool_clearings)   # no grass growing through the pools
	if _art:
		_art.toonify_tree(landmarks)
		_art.toonify_tree(spawns_root)
		await Pace.rest("beyond: toonify")
	for l in landmarks.get_children():
		BeyondReach.fit(l)
		await Pace.rest("beyond: toonify")
	_clear = clear
	for c in get_children():
		_static_kids[c] = true   # the land itself; whatever comes after is this trip's
	await _dress()
	_build_north(clear)


## Everything that belongs to one trip and not to the land: the player, the
## monsters, the menus, the towns' people, the mount. Made on every trip.
func _dress() -> void:
	player = PLAYER_SCENE.instantiate()
	if Pace.active:
		player.process_mode = Node.PROCESS_MODE_DISABLED   # until the land is whole
	add_child(player)
	var cam := player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if cam:
		cam.far = 6000.0
	terrain.viewer = player
	wonders.start(player)
	await Pace.rest("beyond: player")
	add_child(GameMenu.new())   # menus + gear sync + saving, same as the outpost
	await Pace.rest("beyond: menus")
	await _place_player(spawn_name)
	await Pace.rest("beyond: near ground")
	var props := trails.get_node_or_null("Props")
	if props and props.has_method("build_close"):
		await props.build_close(Vector2(player.global_position.x, player.global_position.z))
	Unfallen.attach(self)  # the frozen wave over the mountains, seen from everywhere (scripts/beyond/unfallen/)
	await Pace.rest("beyond: the unfallen")
	MobSpawner.attach(self)  # monsters (scripts/mobs/); run with -- --no-mobs to skip
	await Pace.rest("beyond: mobs")
	GateWardens.attach(self)  # sealed gates and the bands that keep them (gate_locks.gd)
	BeyondAtmosphere.attach(self)  # region fog, sky tint, sun, drifting particles
	await Pace.rest("beyond: atmosphere")
	HiddenMounts.attach(self)  # great animals asleep, to beat and ride
	BeyondPlaceKeeper.attach(self)  # hand-placed wonders of the north (beyond_places.gd)
	BeyondGroundCover.attach(self, _clear)  # grass, flowers, reeds near the player
	await Pace.rest("beyond: ground cover")
	Mount.attach(self)  # your mount waits by the arch you came out of (scripts/mounts/); -- --no-mount skips
	await Pace.rest("beyond: mount")
	LootCache.attach(self)  # chests in castles, sites and "loot_spots" (scripts/loot/); -- --no-loot skips
	await Pace.rest("beyond: chests")
	await PlaceFinds.attach(self)  # something to find in every place (scripts/loot/place_finds.gd)
	preload("res://scripts/water/water_world.gd").attach(self, [landmarks, structures])  # water that reacts to bodies
	await Pace.rest("beyond: water")
	BeyondTownLife.attach(self)  # Candlewake, Stillreed, Nevertide (scripts/beyond/towns/); -- --no-towns skips
	while is_instance_valid(wall) and not wall.is_built():   # never the bare cliff behind it
		await get_tree().process_frame
	while not terrain.solid:   # nobody falls through the land north of the mountains
		await get_tree().process_frame
	if has_node("/root/Secrets"):   # what a map fragment can put an X on (scripts/loot/treasure_maps.gd); all worked out above
		TreasureMaps.remember(gen, wonders.spots, get_node("/root/Secrets").beyond_spots(gen, landmarks), HiddenStashes.spots(gen, landmarks))
	loading.visible = false
	player.process_mode = Node.PROCESS_MODE_INHERIT
	ready_to_play = true
	world_ready.emit()


## Everything north of the Hushback Mountains. You always arrive south of them,
## a good minute's run away, so it goes up in thin slices once you are playing.
func _build_north(clear: Array) -> void:
	await Pace.lifted()
	if not is_inside_tree():
		return
	await terrain.build_north()
	if not is_inside_tree():
		return
	var pools := scatter.pool_clearings.size()
	await scatter.build_north()
	if is_inside_tree():
		clear.append_array(scatter.pool_clearings.slice(pools))   # the ground cover holds this same list
		north_ready = true
		north_built.emit()


## World position of a named spawn, on the ground.
func spawn_position(spawn: StringName) -> Vector3:
	var m := spawns_root.get_node_or_null(String(spawn)) as Marker3D
	return m.global_position if m else Vector3.ZERO


func _make_spawns() -> void:
	for spawn in BeyondTravel.SPAWNS:
		var data: Dictionary = BeyondTravel.SPAWNS[spawn]
		var at: Array = gen.arrivals[spawn]   # the ground there is already level
		var marker := Marker3D.new()
		marker.name = String(spawn)
		marker.add_to_group("beyond_spawns")
		marker.set_meta("title", data.title)
		marker.position = at[0]
		marker.rotation.y = at[1]
		spawns_root.add_child(marker)
	# The gate you come out of is built behind the curtain; the other fifteen
	# are kilometres off and go up in thin slices once you are playing.
	var here := spawns_root.get_node_or_null(String(spawn_name)) as Marker3D
	if here:
		await _make_way_back(here)
		await Pace.rest("beyond: way back")
	_make_other_gates(here)


func _make_other_gates(here: Marker3D) -> void:
	await Pace.lifted()
	for marker: Marker3D in spawns_root.get_children():
		if not is_inside_tree():
			return
		if marker == here or not is_instance_valid(marker):
			continue
		await _make_way_back(marker)
		await Pace.rest("beyond: way back")
	_gates_done = true


## The way back: a grand carved gate cut into a crag of the land's own rock
## (scripts/beyond/beyond_arch.gd), behind the spawn point so the player
## walks out of it. Walk into the mouth to return.
func _make_way_back(marker: Marker3D) -> void:
	var arch_script := load("res://scripts/beyond/beyond_arch.gd") as GDScript
	var root: Node3D = arch_script.new()
	root.name = "WayBack"
	# Behind the spawn point, turned to face it.
	root.position = Vector3(0, 0, BeyondWorldGen.GATE_BACK)
	root.rotation.y = PI
	marker.add_child(root)
	var spawn := StringName(marker.name)
	await root.build(spawn, gen, terrain.material)
	if not is_instance_valid(root):
		return
	BeyondReach.fit(root, BeyondReach.GATE)
	root.area.body_entered.connect(func(b: Node3D) -> void:
		if ready_to_play and b == player and b.has_node("PlayerController"):
			_go_home(spawn))
	# Sealed until its wardens fall (GateLocks, gate_wardens.gd). The gate you
	# arrived by is always open.
	if spawn != spawn_name and GateLocks.is_sealed(spawn):
		var seal := GateSeal.new()
		seal.name = "Seal"
		seal.position = Vector3(0, 0, -1.6)
		root.add_child(seal)
		seal.build(BeyondArch.MOUTH_WIDTH * BeyondArch.GATE_SCALE - 0.4, BeyondArch.MOUTH_HEIGHT * BeyondArch.GATE_SCALE)
		seal.touched.connect(func() -> void:
			_flash("Sealed. Beat the wardens of %s to break it." % GateLocks.title(spawn)))
		marker.set_meta("seal", seal)


## Uses the shared art folder (toon terrain, water, sky, sun) when present;
## the scene's own placeholders stay as a fallback.
func _apply_art_style() -> void:
	if _art == null:
		return
	if ResourceLoader.exists("res://art/materials/terrain_beyond.tres"):
		terrain.material = load("res://art/materials/terrain_beyond.tres")
	if ResourceLoader.exists("res://art/materials/water_lake.tres"):
		($Water as MeshInstance3D).material_override = load("res://art/materials/water_lake.tres")
	if ResourceLoader.exists("res://art/lighting/env_beyond_day.tres"):
		$WorldEnvironment.environment = load("res://art/lighting/env_beyond_day.tres")
	if ResourceLoader.exists("res://art/lighting/sun_rig.tscn"):
		var sun: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate()
		sun.directional_shadow_max_distance = 300.0
		$Sun.queue_free()
		add_child(sun)


func _place_player(spawn: StringName) -> void:
	var m := spawns_root.get_node(String(spawn)) as Marker3D
	var pos := m.global_position
	player.global_position = pos + Vector3(0, 1.2, 0)
	player.velocity = Vector3.ZERO
	player.rotation.y = m.rotation.y
	var ctl := player.get_node_or_null("PlayerController")
	if ctl and "_yaw" in ctl:
		ctl._yaw = m.rotation.y
	await terrain.refresh_now(pos)
	_region = -1
	_region_candidate = -1
	_flash(String(m.get_meta("title")))


## Walked into the gate of `spawn`: home by that gate's shaft, which opens it.
func _go_home(spawn: StringName) -> void:
	ready_to_play = false
	BeyondTravel.last_spawn = spawn
	if GateLocks.mark(spawn, "open"):
		GateLocks.just_opened = spawn
	BeyondTravel.return_to_outpost(get_tree())


## The open gate the player is standing at (GateLocks.AT_GATE_RADIUS), or &"".
func gate_at_player() -> StringName:
	if not ready_to_play:
		return &""
	var p := player.global_position
	for m: Node3D in spawns_root.get_children():
		if GateLocks.is_open(StringName(m.name)) and m.global_position.distance_to(p) < GateLocks.AT_GATE_RADIUS:
			return StringName(m.name)
	return &""


## Keeping the land between trips (KEEP_BEYOND=1, off by default; see
## LoadingScreen). True once nothing is still going up, so the land can be
## put aside whole: a builder that finds itself out of the tree stops.
func settled() -> bool:
	return ready_to_play and north_ready and _gates_done and Pace.in_play == 0 and Pace._held.is_empty()


## Leaving: take away what belongs to this trip and keep the land. Monsters,
## loose loot bags, the player and every plug-in go; chests and finds stay
## (they keep their own "emptied today" in the save, and the land is only
## used again on the same game day).
func put_aside() -> void:
	ready_to_play = false
	var secrets := get_node_or_null("Secrets")
	if secrets and secrets.has_meta("whole"):   # the hidden places are land too, once whole (Secrets reuses them)
		_static_kids[secrets] = true
		var stashes := get_node_or_null("HiddenStashes")
		if stashes:
			_static_kids[stashes] = true
	for c in get_children():
		if not _static_kids.has(c):
			c.free()
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			if c is Mob or (c is LootBag and not c is PlaceFind):
				c.free()
				continue
			# Out of the tree these could still cost the graphics card (a picture
			# drawn by a SubViewport, particles simulating): rest them till re_enter.
			if c is SubViewport:
				c.set_meta("kept_update", c.render_target_update_mode)
				c.render_target_update_mode = SubViewport.UPDATE_DISABLED
			elif c is GPUParticles3D and c.emitting:
				c.set_meta("kept_emitting", true)
				c.emitting = false
			stack.push_back(c)
	player = null
	# Out of the tree in pieces, so re_enter can put them back a slice at a time:
	# twenty thousand nodes entering the tree at once held one frame ~0.2 s.
	_aside.clear()
	for c in get_children():
		if c is Node3D and c.get_child_count() > 0:
			for g in c.get_children():
				c.remove_child(g)
				_aside.append([c, g])
	_kept_day = WorldTime.day()
	_kept_slot = SaveGame.slot


## The kept land is not wanted any more: free it with the pieces put_aside took out.
func let_go() -> void:
	for pair: Array in _aside:
		if is_instance_valid(pair[1]) and not (pair[1] as Node).is_inside_tree() and (pair[1] as Node).get_parent() == null:
			(pair[1] as Node).queue_free()
	_aside.clear()
	queue_free()


## Whether the land put aside still fits: same save, same game day.
func fits_again() -> bool:
	return _kept_day == WorldTime.day() and _kept_slot == SaveGame.slot


## Back on the tree after put_aside(): the trip is made again around the land.
func re_enter() -> void:
	for pair: Array in _aside:   # the land back, a slice per frame
		if is_instance_valid(pair[0]) and is_instance_valid(pair[1]):
			(pair[0] as Node).add_child(pair[1])
		await Pace.rest("keep: land back")
	_aside.clear()
	var stack: Array[Node] = [self]
	while not stack.is_empty():   # what put_aside rested
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		if n.has_meta("kept_update"):
			n.set("render_target_update_mode", n.get_meta("kept_update"))
			n.remove_meta("kept_update")
		if n.has_meta("kept_emitting"):
			n.set("emitting", true)
			n.remove_meta("kept_emitting")
	Adventurer.water_level = BeyondWorldGen.SEA_LEVEL
	spawn_name = BeyondTravel.take_spawn()
	var m := spawns_root.get_node_or_null(String(spawn_name)) as Marker3D
	if m and m.get_node_or_null("WayBack") == null:
		await _make_way_back(m)
	ready.emit()   # the plug-ins (Essentials, Secrets, Journey, People) hook the scene's ready
	await _dress()
	for w in wonders.made.values():
		w.player = player
	structures.watch_again()   # the small places of the north, built as you come near
	for c in get_tree().get_nodes_in_group("loot_caches"):
		if not c.opened and is_ancestor_of(c):
			c.call("_watch")   # a chest stops looking for the player while the land is put aside


## Fast travel between open gates, only while standing at one (map tab).
func fast_travel(spawn: StringName) -> bool:
	if gate_at_player() == &"" or not GateLocks.is_open(spawn):
		return false
	ready_to_play = false
	var fade := ColorRect.new()
	fade.color = Color(0, 0, 0, 0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$HUD.add_child(fade)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.5)
	await tw.finished
	spawn_name = spawn
	BeyondTravel.last_spawn = spawn
	await _place_player(spawn)
	ready_to_play = true
	tw = create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.6)
	tw.tween_callback(fade.queue_free)
	return true


func _update_region(delta: float) -> void:
	var p := player.global_position
	var b := gen.biome_at(p.x, p.z)
	if b != _region_candidate:
		_region_candidate = b
		_region_timer = 1.5 if _region >= 0 else 0.0
	if b != _region:
		_region_timer -= delta
		if _region_timer <= 0.0:
			_region = b
			region_label.text = BeyondWorldGen.BIOME_NAMES[b]
			var tw := create_tween()
			tw.tween_property(region_label, "modulate:a", 1.0, 0.8)
			tw.tween_interval(3.0)
			tw.tween_property(region_label, "modulate:a", 0.0, 1.5)


func _update_compass() -> void:
	var ctl := player.get_node_or_null("PlayerController")
	var yaw: float = ctl._yaw if ctl and "_yaw" in ctl else player.rotation.y
	# yaw 0 looks toward -Z (north).
	var deg := fposmod(-rad_to_deg(yaw), 360.0)
	var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var text := "%s  %d°" % [dirs[int(round(deg / 45.0)) % 8], int(deg)]
	if _beacon:
		var to := _beacon.global_position - player.global_position
		to.y = 0.0
		var bdeg := fposmod(rad_to_deg(atan2(to.x, -to.z)), 360.0)
		text += "     Beacon: %d m, %s" % [int(to.length()), dirs[int(round(bdeg / 45.0)) % 8]]
	compass_label.text = text


func _flash(text: String) -> void:
	message_label.text = text
	await get_tree().create_timer(3.0).timeout
	if is_instance_valid(message_label) and message_label.text == text:
		message_label.text = ""


func _setup_input() -> void:
	# Same bindings as the outpost, so this scene also runs on its own.
	var keys := {
		"move_forward": [KEY_W, KEY_UP],
		"move_back": [KEY_S, KEY_DOWN],
		"move_left": [KEY_A, KEY_LEFT],
		"move_right": [KEY_D, KEY_RIGHT],
		"jump": [KEY_SPACE],
		"sprint": [KEY_SHIFT],
		"toggle_mouse": [KEY_ESCAPE],
	}
	for action in keys:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in keys[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
