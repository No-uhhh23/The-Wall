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
const Ways := preload("res://scripts/world/ways.gd")
const GateSights := preload("res://scripts/beyond/gate_sights.gd")
const CASTLE_REACH := 64.0      # metres from a castle's middle that castle_ways.res covers
const TOWN_REACH := 58.0
const FALL_LIMIT := -290.0      # just above the cloud under the rim (BeyondRim.CLOUDS)
const LEDGE_LIMIT := -70.0      # the same for whoever is over the rim already
const ROUND_GATE := 600.0       # metres round a gate that stand before fast travel lets you see it,
const GATE_WAIT := 4.0          # or as many seconds at most
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

@onready var terrain: BeyondTerrain = $Terrain
@onready var scatter: BeyondScatter = $Scatter
@onready var landmarks: BeyondLandmarks = $Landmarks
@onready var spawns_root: Node3D = $Spawns
@onready var loading: Control = $HUD/Loading
@onready var region_label: Label = $HUD/RegionLabel
@onready var compass_label: Label = $HUD/CompassLabel

var gen := BeyondWorldGen.new()
var trails: Node3D = preload("res://scripts/beyond/beyond_trails.gd").new()   # rough trails between places
var wonders := Wonders.new()
var _scald := 0.0
var rim_land := BeyondRimLand.new()   # lakes, capes and the rim round the two squares
var player: Adventurer
var spawn_name: StringName
var ready_to_play := false
signal world_ready
## The land north of the mountains stands too (a few seconds after world_ready).
var north_ready := false
signal north_built
var rim_ready := false              # trees and rocks stand on the land round the squares too
## What goes up only when you come near. The two flags above then mean that it is known where all of it goes.
var near := BuildWhenNear.new()
var _sights := {}          # what looms before each gate: {spawn: GateSights.plan()}

var _thread: Thread
var _region := -1
var _region_candidate := -1
var _region_timer := 0.0
var _beacon: Node3D
var _art: Script = load("res://art/art_style.gd") if ResourceLoader.exists("res://art/art_style.gd") else null


func _enter_tree() -> void:
	_setup_input()


func _ready() -> void:
	Adventurer.water_level = BeyondWorldGen.SEA_LEVEL
	Adventurer.lake_at = _lake_at
	LootBag.ashore = _ashore
	_apply_art_style()
	near.name = "BuildWhenNear"
	near.by_distance = (Pace.screen or "--near" in OS.get_cmdline_user_args()) and not "--whole-land" in OS.get_cmdline_user_args()
	add_child(near)
	var far := preload("res://scripts/beyond/far_later.gd").new()
	far.name = "FarLater"
	add_child(far)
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
	Reads.watch(_thread)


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
	# Over the rim: nobody comes to rest on a ledge down there.
	if player.global_position.y < (FALL_LIMIT if gen.rim.inside_by(player.global_position.x, player.global_position.z) > -4.0 else LEDGE_LIMIT):
		_place_player(spawn_name)
	# The lakes end at the rim: whoever goes over it falls, they do not swim in the air.
	Adventurer.water_level = _lake_at(player.global_position.x, player.global_position.z)
	if rim_land.burns(player.global_position):
		_burn(delta)


func _lake_at(x: float, z: float) -> float:
	return BeyondWorldGen.SEA_LEVEL if gen.rim.inside_by(x, z) > 0.0 else -INF


## `p`, or if nobody gets there alive (over the brink, in the crater) ground that one can stand on: the
## first on the way to the player, or to where they last walked; if nobody is about, the first inland.
func _ashore(p: Vector3) -> Vector3:
	if not _is_lost(p):
		return p
	if player:
		var to := player.global_position
		if player.way_back and (_is_lost(to) or not (player.is_on_floor() or player.swimming)):
			to = player.way_back.last_ground(_is_lost)
		if to.distance_to(p) < 150.0:
			var way := Vector3(to.x - p.x, 0, to.z - p.z)
			for i in range(1, int(way.length())):
				var q := _footing(p + way.normalized() * i)
				if q.is_finite():
					return q
			if not _is_lost(to):
				return to
	for ring in range(1, 40):
		for k in 12:
			var q := _footing(p + Vector3.FORWARD.rotated(Vector3.UP, k * TAU / 12.0) * ring * 8.0)
			if q.is_finite():
				return q
	return p


func _footing(at: Vector3) -> Vector3:
	at.y = gen.height_at(at.x, at.z) + 0.05
	return at if not _is_lost(at) and Ways.flatness(at.x, at.z) >= Ways.STAND else Vector3.INF


func _is_lost(p: Vector3) -> bool:
	return gen.rim.inside_by(p.x, p.z) < 3.0 or rim_land.burns(p)


## The Cinder Horn's crater kills in about two seconds.
func _burn(delta: float) -> void:
	_scald -= delta
	if _scald > 0.0 or player.is_dead():
		return
	_scald = 0.4
	var h := Combat.health_of(player)
	h.take_damage(0.2 * h.max_health, null, {"type": "fire", "true_damage": true, "source": "lava"})


func _exit_tree() -> void:
	Adventurer.water_level = -INF
	Adventurer.lake_at = Callable()
	LootBag.ashore = Callable()
	if terrain._body:
		Ways.clear_land(terrain._body.get_rid())
	if _thread != null and not (Pace.rescuing and _thread.is_alive()):   # a stuck load is taken away without waiting
		_thread.wait_to_finish()


func _finish_loading() -> void:
	await terrain.setup(gen)
	add_child(rim_land)
	await rim_land.setup(terrain)
	var water := $Water as MeshInstance3D
	water.transform = Transform3D.IDENTITY
	if water.material_override == null:
		water.material_override = (water.mesh as PlaneMesh).material
	var lakes := []
	await Pace.on_worker(func() -> void: lakes.append_array(BeyondRimLand.water_arrays(gen.rim)), "beyond: lakes, worked out")
	water.mesh = BeyondTerrain._mesh(lakes)
	await Pace.rest("beyond: lakes")
	Ways.set_land(gen.height_at, BeyondWorldGen.SPACING, terrain._body.get_rid())
	for c: String in BeyondWorldGen.CASTLES:
		Ways.add_place(c, BeyondWorldGen.CASTLES[c][0], CASTLE_REACH)
	for t: String in BeyondTowns.TOWNS:
		var middle := BeyondTowns.frame(t).origin
		Ways.add_place(t, Vector2(middle.x, middle.z), TOWN_REACH)
	# The Wall's back face (scripts/wall/): a worker sculpts it while the rest goes up.
	var wall := TheWall.attach_back(self, gen)
	await Pace.rest("beyond: wall back")
	await landmarks.build(gen)
	_beacon = landmarks.get_node_or_null("BeaconofAster")
	await _make_spawns()
	var clear := []
	for m in spawns_root.get_children():
		clear.append([Vector2(m.position.x, m.position.z), 30.0, 0.1])   # third: how far grass and flowers stay away; the court keeps its own round
		var court: Vector3 = m.transform * Vector3(0, 0, BeyondWorldGen.GATE_BACK)
		clear.append([Vector2(court.x, court.z), 12.2, 12.2])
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
	var structures := BeyondStructures.new()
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
	for l in landmarks.get_children():
		clear.append_array(l.get_meta("clearings", []))   # what a landmark has built outside its own round (Windhallow's road)
	clear.append([StoryBeyond.camp_xz(gen), 9.0, 5.6])      # where Wick and the others slept
	clear.append_array(HiddenMounts.clearings())   # far from every trail (scripts/mounts/hidden_mounts.gd)
	await Pace.rest("beyond: wonders")
	var around := clear.map(func(c: Array) -> Array: return c.slice(0, 2))
	await Pace.on_worker(func() -> void: _sights = GateSights.lay_out(gen, around), "beyond: gate sights")
	clear.append_array(GateSights.clearings(_sights, gen))
	await _raise_sights()
	scatter.near = near
	await scatter.build(gen, clear + lying + GateSights.openings(_sights, gen), spawn_position(spawn_name))
	clear.append_array(scatter.pool_clearings)   # no grass growing through the pools
	if _art:
		_art.toonify_tree(landmarks)
		_art.toonify_tree(spawns_root)
		await Pace.rest("beyond: toonify")
	for l in landmarks.get_children():
		BeyondReach.fit(l)
		await Pace.rest("beyond: toonify")
	player = PLAYER_SCENE.instantiate()
	if Pace.active:
		player.process_mode = Node.PROCESS_MODE_DISABLED   # until the land is whole
	add_child(player)
	var cam := player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	if cam:
		cam.far = 6000.0
	terrain.viewer = player
	rim_land.viewer = player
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
	BeyondGroundCover.attach(self, clear)  # grass, flowers, reeds near the player
	await Pace.rest("beyond: ground cover")
	Mount.attach(self)  # your mount waits by the arch you came out of (scripts/mounts/); -- --no-mount skips
	await Pace.rest("beyond: mount")
	LootCache.attach(self)  # chests in castles, sites and "loot_spots" (scripts/loot/); -- --no-loot skips
	await Pace.rest("beyond: chests")
	await PlaceFinds.attach(self)  # something to find in every place (scripts/loot/place_finds.gd)
	preload("res://scripts/water/water_world.gd").attach(self, [landmarks, structures])  # water that reacts to bodies
	await Pace.rest("beyond: water")
	BeyondTownLife.attach(self)  # Candlewake, Stillreed, Nevertide (scripts/beyond/towns/); -- --no-towns skips
	Pace.last = "beyond: waiting for the Wall to stand"      # what a stuck loading screen names (LoadingScreen._stuck)
	while is_instance_valid(wall) and not wall.is_built():   # never the bare cliff behind it
		await get_tree().process_frame
	Pace.last = "beyond: waiting for solid ground"
	while not terrain.solid:   # nobody falls through the land north of the mountains
		await get_tree().process_frame
	if has_node("/root/Secrets"):   # what a map fragment can put an X on (scripts/loot/treasure_maps.gd); all worked out above
		TreasureMaps.remember(gen, wonders.spots, get_node("/root/Secrets").beyond_spots(gen, landmarks), HiddenStashes.spots(gen, landmarks))
	if gen.arrivals[spawn_name][0].z < -BeyondWorldGen.HALF:      # through a northern gate: the north has to be there already
		await _build_north_now(clear)
	loading.visible = false
	player.process_mode = Node.PROCESS_MODE_INHERIT
	ready_to_play = true
	world_ready.emit()
	if not north_ready:
		_build_north(clear)


## Everything north of the Hushback Mountains. Whoever arrives south of them is
## a good minute's run away, so it goes up in thin slices once you are playing.
func _build_north(clear: Array) -> void:
	await Pace.lifted()
	if not is_inside_tree():
		return
	# Held to the last tree: the loading screen stops slicing once all is quiet
	# for a moment, and between two of these pieces it is.
	Pace.build_in_play()
	await _build_north_now(clear)
	Pace.built_in_play()


func _build_north_now(clear: Array) -> void:
	near.viewer = player
	await terrain.build_north()
	if not is_inside_tree():
		return
	var pools := scatter.pool_clearings.size()
	await scatter.build_north()
	if is_inside_tree():
		clear.append_array(scatter.pool_clearings.slice(pools))   # the ground cover holds this same list
		north_ready = true
		north_built.emit()
		pools = scatter.pool_clearings.size()
		await scatter.build_rim()
		if is_inside_tree():
			clear.append_array(scatter.pool_clearings.slice(pools))
			rim_ready = true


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
	# The gate you come out of is built behind the curtain; the others
	# are kilometres off and go up in thin slices once you are playing.
	var here := spawns_root.get_node_or_null(String(spawn_name)) as Marker3D
	if here:
		await _make_way_back(here)
		await Pace.rest("beyond: way back")
	_make_other_gates(here)


## What looms before each gate: the arrival's behind the curtain, the others once one comes near.
## The Elder Tree looms before Deepwood Hollow like a sight of its own.
func _great_tree() -> Array:
	var tree := landmarks.get_node_or_null("TheElderTree") as Node3D if landmarks else null
	return [["elder_tree", tree.global_transform, 40.0]] if tree else []


func _raise_sights() -> void:
	for spawn: StringName in _sights:
		var sight := GateSights.new()
		sight.name = "Sight_" + spawn
		add_child(sight)
		var job := sight.raise.bind(_sights[spawn], ShaftGate.region_for_spawn(spawn), gen, spawn)
		if spawn == spawn_name:
			await job.call()
		else:
			var at: Vector3 = gen.arrivals[spawn][0]
			near.add(Vector2(at.x, at.z), GateSights.RAISED, job)


func _make_other_gates(here: Marker3D) -> void:
	await Pace.lifted()
	if not is_inside_tree():
		return
	Pace.build_in_play()
	for marker: Marker3D in spawns_root.get_children():
		if not is_inside_tree():
			break
		if marker == here or not is_instance_valid(marker):
			continue
		await _make_way_back(marker, near.by_distance)
		await Pace.rest("beyond: way back")
	Pace.built_in_play()


const GATE_FROM := 1800.0       # metres: from further off a gate is only the crag it is cut into


## The way back: a grand carved gate cut into a crag of the land's own rock
## (scripts/beyond/beyond_arch.gd), behind the spawn point so the player
## walks out of it. Walk into the mouth to return.
## `later`: only the crag now, the gate in it once you come near.
func _make_way_back(marker: Marker3D, later := false) -> void:
	var arch_script := load("res://scripts/beyond/beyond_arch.gd") as GDScript
	var root: Node3D = arch_script.new()
	root.name = "WayBack"
	# Behind the spawn point, turned to face it.
	root.position = Vector3(0, 0, BeyondWorldGen.GATE_BACK)
	root.rotation.y = PI
	marker.add_child(root)
	var spawn := StringName(marker.name)
	await root.build_crag(spawn, gen, terrain.material)
	if not is_instance_valid(root):
		return
	if later:
		near.add(Vector2(marker.global_position.x, marker.global_position.z), GATE_FROM, _make_gate.bind(marker, root))
	else:
		await _make_gate(marker, root)


func _make_gate(marker: Marker3D, root: BeyondArch) -> void:
	if not is_instance_valid(root):
		return
	var spawn := StringName(marker.name)
	await root.build_gate(spawn)
	if not is_instance_valid(root) or not root.is_inside_tree():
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
		seal.build(10.5, 13.4, (ShaftGate.STYLES[ShaftGate.region_for_spawn(spawn)].glow as Color), true)      # the old ward, as on its twin in the cave; its rim is in the rock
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
	# At the court's far lip, where the land falls away: from the gate's own step the paving filled a third of the view.
	var pos := m.global_position - m.global_basis.z * 14.0
	pos.y = gen.height_at(pos.x, pos.z)
	player.global_position = pos + Vector3(0, 1.2, 0)
	player.velocity = Vector3.ZERO
	var facing := m.rotation.y + GateSights.turn_to(_sights.get(spawn, []) + _great_tree(), pos, m.rotation.y)
	player.rotation.y = facing
	var ctl := player.get_node_or_null("PlayerController")
	if ctl and "_yaw" in ctl:
		ctl._yaw = facing
		if "_pitch" in ctl:
			ctl._pitch = GateSights.first_look(StringName(m.name))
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


## Fast travel between open gates, only while standing at one (map tab).
func fast_travel(spawn: StringName) -> bool:
	if gate_at_player() == &"" or not GateLocks.is_open(spawn):
		return false
	ready_to_play = false
	OneMenu.shut_all(get_tree())
	var health := Combat.health_of(player)
	var was := health.invulnerable
	health.invulnerable = true      # from the first step into the gate until you stand at the other and see
	var fade := Blackout.sheet(self)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.5)
	await tw.finished
	await _build_round_gate(spawn)
	spawn_name = spawn
	BeyondTravel.last_spawn = spawn
	await _place_player(spawn)
	ready_to_play = true
	tw = create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.6)
	tw.tween_callback(func() -> void:
		fade.queue_free()
		health.invulnerable = was)
	return true


func _gate_stands(marker: Marker3D) -> bool:
	var way_back := marker.get_node_or_null("WayBack") as BeyondArch
	return way_back != null and way_back.area != null


## Behind the black picture: what stands round the gate you go to, before you step out of it.
func _build_round_gate(spawn: StringName) -> void:
	var gate := spawns_root.get_node(String(spawn)) as Marker3D
	var at := Vector2(gate.global_position.x, gate.global_position.z)
	var health := Combat.health_of(player)
	var was := health.invulnerable
	health.invulnerable = true      # nobody strikes at someone who sees nothing
	near.viewer = gate
	Pace.budget = Pace.BUDGET_USEC
	var until := Time.get_ticks_msec() + int(GATE_WAIT * 1000.0)
	var built := func() -> bool: return north_ready or gate.global_position.z > -BeyondWorldGen.HALF      # the north only matters to who goes there
	while Time.get_ticks_msec() < until and not (rim_ready and built.call() and near.stands(at, ROUND_GATE)):
		await get_tree().process_frame
	while Time.get_ticks_msec() < until + 20000 and not _gate_stands(gate):      # the gate itself in any case
		await get_tree().process_frame
	Pace.budget = Pace.PLAY_BUDGET_USEC
	near.viewer = player
	health.invulnerable = was


func _update_region(delta: float) -> void:
	var p := player.global_position
	var b := gen.biome_at(p.x, p.z)
	var title: String = BeyondRim.land_name(p.x, p.z)
	if title != "":
		b = 100 + title.hash() % 100000
	if b != _region_candidate:
		_region_candidate = b
		_region_timer = 1.5 if _region >= 0 else 0.0
	if b != _region:
		_region_timer -= delta
		if _region_timer <= 0.0 and not Notices.card_on_high():      # one sign at a time up there
			_region = b
			Notices.land_title = region_label
			region_label.text = title if title != "" else BeyondWorldGen.BIOME_NAMES[b]
			var tw := create_tween()
			tw.tween_property(region_label, "modulate:a", 1.0, 0.8)
			tw.tween_interval(3.0)
			tw.tween_property(region_label, "modulate:a", 0.0, 1.5)
			tw.tween_callback(func() -> void: Notices.land_title = null)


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
	Notices.tell(text)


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
