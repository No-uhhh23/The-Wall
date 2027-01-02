extends Node3D
## Sets up controls, spawns NPC stand-ins, and runs the simple HUD.

const NPC_SCENE := preload("res://scenes/characters/npc.tscn")

const NameTags := preload("res://scripts/characters/name_tags.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const ApothecaryHome := preload("res://scripts/housing/apothecary_home.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")

@export var npc_count: int = 24
const BURDENS := ["carry", "", "", "shoulder", "", "", "", "carry"]
const SHOPPERS := 9      # of them, those with errands on Market Row by day
@export var fall_limit: float = -40.0

@onready var player: Adventurer = $Player
@onready var spawn_point: Marker3D = $PlayerSpawn
@onready var zone_label: Label = $HUD/ZoneLabel
@onready var outpost: OutpostBuilder = $Outpost

const ZONE_IN := 0.4
const ZONE_HOLD := 4.0
const ZONE_HOLD_DANGER := 8.0      # leaving the safe zone matters more than coming home
const ZONE_OUT := 1.2

const ZONE_GRACE := 0.4

const StoreRooms := preload("res://scripts/outpost/stores/store_rooms.gd")
const EmberforgeRooms := preload("res://scripts/outpost/stores/emberforge_rooms.gd")
const AnvilStation := preload("res://scripts/outpost/stores/anvil_station.gd")
const ArmoryRooms := preload("res://scripts/outpost/stores/armory_rooms.gd")
const GuardStation := preload("res://scripts/outpost/stores/guard_station.gd")
const RunesmithRooms := preload("res://scripts/outpost/stores/runesmith_rooms.gd")
const RuneStation := preload("res://scripts/outpost/stores/rune_station.gd")
const GooseRooms := preload("res://scripts/outpost/stores/goose_rooms.gd")
const RangeStation := preload("res://scripts/outpost/stores/range_station.gd")
const NeedleRooms := preload("res://scripts/outpost/stores/needle_rooms.gd")
const SeamStation := preload("res://scripts/outpost/stores/seam_station.gd")

var _zone_seen := false
var _zone_still := 0.0
var _zone_words := ""
var _zone_age := 0.0
var _zone_hold := 0.0
var _travelling := false

## The outpost is whole and the people are in it. Under a loading screen that is
## many frames after ready; on its own (tests) it happens inside _ready().
## Scene plug-ins wait for it through Pace.done_signal().
signal built
var is_built := false


func _enter_tree() -> void:
	_setup_input()
	ApothecaryHome.LilyRooms.warm()
	StoreRooms.warm("emberforge")
	StoreRooms.warm("armory")
	StoreRooms.warm("runesmith")
	StoreRooms.warm("goose")
	StoreRooms.warm("needle")


## The insides of the big stores that have rooms of their own (scripts/outpost/stores/).
func _open_stores() -> void:
	await _open_store("Emberforge", EmberforgeRooms.new(), AnvilStation.new(), "anvil_station")
	await _open_store("WallstoneArmory", ArmoryRooms.new(), GuardStation.new(), "guard_station")
	await _open_store("Runesmith", RunesmithRooms.new(), RuneStation.new(), "rune_station")
	await _open_store("Fletcher", GooseRooms.new(), RangeStation.new(), "range_station")
	await _open_store("Tailor", NeedleRooms.new(), SeamStation.new(), "seam_station")


## One store's inside, and what one can do there with one's own hands.
func _open_store(house: String, rooms: StoreRooms, station: Node, group: String) -> void:
	var b: Dictionary = outpost.town.building_named(house)
	if b.is_empty():
		rooms.free()
		station.free()
		return
	await rooms.setup(b.node)
	add_child(station)
	station.setup(rooms, player)
	station.add_to_group(group)      # OutpostHosts and the shops look for it there


## The middle of the Lookout (TownBuilder space): where every visit starts.
const LOOKOUT_SPAWN := Vector3(0, 0.6, 36.5)


func _ready() -> void:
	randomize()
	# Died beyond the Wall: wake in the Moonwell (read now; the flag is taken later).
	var revive := Combat.peek_meta_flag("woke_after_death")
	if not outpost.is_built:
		# Nobody falls through ground that isn't there yet.
		player.process_mode = Node.PROCESS_MODE_DISABLED
		set_physics_process(false)
		await outpost.built
	var home := ApothecaryHome.new()   # Moss & Wildflower: the garden, the bench, the sign
	add_child(home)
	await home.build(outpost.town)
	preload("res://scripts/essentials/near_only.gd").watch(home)
	await _open_stores()
	spawn_point.global_position = outpost.town.to_global(LOOKOUT_SPAWN)
	player.get_node("PlayerController")._yaw = PI   # out over the view
	if ApothecaryHome.lives_here():
		# The player is Lily: every load starts at her door.
		spawn_point.global_position = home.arrival
		player.get_node("PlayerController")._yaw = PI * 0.5   # face the shop
	player.global_position = spawn_point.global_position
	if revive:
		BeyondTravel.last_spawn = &""
		player.global_position = MoonwellWake.well_point(outpost.town)
	else:
		_place_returning_player()
	for shaft in get_tree().get_nodes_in_group("shafts"):
		shaft.player_reached.connect(_on_shaft_reached)
		_seal_if_locked(shaft)
	await _spawn_npcs()
	# The basic keys, once, for whoever starts in town without the climb that teaches them.
	if SaveGame.loaded and SaveGame.intro_done and SaveGame.nights_slept <= 1 and not Tips.seen("do_walk"):
		Tips.mark("do_walk")
		Notices.tell(Controls.fill("{move} to walk   {look} to look around   {menu} for the menu"))
		Notices.tell(Controls.fill("{jump} to jump   {sprint} to run"))
	_apply_art_style()
	await Pace.rest("main: art style")
	preload("res://scripts/water/water_world.gd").attach(self, [outpost])   # water that reacts (stream, Moonwell, baths)
	await Pace.rest("main: water")
	add_child(GameMenu.new())   # in-game menus (scripts/ui/menus/): Tab/I/J/K/M/O/Esc
	await Pace.rest("main: menus")
	player.process_mode = Node.PROCESS_MODE_INHERIT
	set_physics_process(true)
	if revive:
		MoonwellWake.start(player, outpost.town, true)
	is_built = true
	if Pace.active and get_parent() == get_tree().root:
		get_tree().current_scene = self
	built.emit()


func _physics_process(delta: float) -> void:
	_watch_zone(delta)
	if player.global_position.y < fall_limit and not player.is_dead() \
			and not (player.fall.went_over_the_edge() and player.fall.kill()):
		player.global_position = spawn_point.global_position
		player.velocity = Vector3.ZERO
		_flash("You fell from the cliff. Careful out there.")
	for npc in get_tree().get_nodes_in_group("npcs"):
		if npc.global_position.y < fall_limit:
			npc.queue_free()


func _spawn_npcs() -> void:
	var names: Array = NpcBrain.NAMES.duplicate()
	var folk := preload("res://scripts/net/townsfolk.gd")
	var rng := folk.draw(get_node_or_null("/root/Together"))
	for i in range(names.size() - 1, 0, -1):      # (Array.shuffle doesn't go by `rng`)
		var k := rng.randi_range(0, i)
		var was: String = names[i]
		names[i] = names[k]
		names[k] = was
	var town: TownBuilder = outpost.town
	for i in npc_count:
		var npc: Adventurer = NPC_SCENE.instantiate()
		npc.display_name = NameTags.unused(names, rng)
		npc.class_id = ClassCatalog.random_id(rng)
		npc.sex = ClassCatalog.random_sex(rng)
		npc.position = town.street_point(rng) + Vector3(0, 0.6, 0)
		var brain: NpcBrain = npc.get_node("NpcBrain")
		brain.area_min = Vector2(-200, -185)
		brain.area_max = Vector2(200, 28)
		brain.shaft_point = outpost.random_trail_start()
		brain.town = town
		brain.stillness = float(Wardrobe.stranger(npc, rng).still)
		npc.display_name = folk.named(i, npc.display_name)
		brain.shopper = i < SHOPPERS
		brain.burden = BURDENS[i] if i < BURDENS.size() else ""
		var errand := brain.begin_errand()
		if errand.is_finite():
			npc.position = errand + Vector3(0, 0.1, 0)
		npc.set_meta("stroller", i)
		$NPCs.add_child(npc)
		await Pace.next("main: townsperson")


## Asks the same question as the minimap's rim and the fighting rules, so all
## three agree: coming home through a gate you stand deep in the cave, still
## outside. A moment's grace, or a load or a step back over the line would flicker.
func _watch_zone(delta: float) -> void:
	var safe := Combat.in_safe_zone(player)
	if safe != _zone_seen:
		_zone_seen = safe
		_zone_still = 0.0
	_zone_still += delta
	if _zone_still >= ZONE_GRACE:
		_set_zone(safe)


## The zone's name comes up when it changes, then fades. Only its alpha goes:
## the clock takes its cue from `visible`. While you are outside the safe zone
## the minimap's rim stays red (Minimap).
func _set_zone(safe: bool) -> void:
	var words := "THE ACCORD HAS FAILED" if Combat.accord_failing else ("OUTPOST - SAFE ZONE" if safe else "OUTSIDE THE SAFE ZONE")
	if words == _zone_words:
		return
	_zone_words = words
	zone_label.text = words
	zone_label.position.y = 108.0 if zone_label.get_viewport_rect().size.x < 900.0 else 16.0      # large interface: under the clock, off the compass
	zone_label.modulate = Color(0.6, 1.0, 0.6, 0.0) if safe else Color(1.0, 0.45, 0.4, 0.0)
	_zone_age = 0.0
	_zone_hold = ZONE_HOLD if safe else ZONE_HOLD_DANGER
	set_process(true)


func _process(delta: float) -> void:
	# Its time only runs while it can be read: not behind a loading screen or in the climb.
	if Pace.screen or not zone_label.is_visible_in_tree():
		return
	_zone_age += minf(delta, 0.1)
	var left := ZONE_IN + _zone_hold + ZONE_OUT - _zone_age
	zone_label.modulate.a = clampf(minf(_zone_age / ZONE_IN, left / ZONE_OUT), 0.0, 1.0)
	if left <= 0.0:
		set_process(false)


func _on_shaft_reached(shaft: ShaftEntrance) -> void:
	if _travelling or not GateLocks.is_open(shaft.spawn):
		return
	_travelling = true
	Notices.tell("%s, to %s" % [shaft.shaft_name, shaft.destination_title])
	var fade := Blackout.sheet(self)
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.8)
	await tw.finished
	BeyondTravel.enter(get_tree(), shaft.spawn)


## A ward across the mouth of a shaft that is still sealed (GateLocks): it
## opens only from the far side, once its wardens are beaten.
func _seal_if_locked(shaft: ShaftEntrance) -> void:
	if GateLocks.is_open(shaft.spawn):
		return
	var g := shaft.get_parent() as Node3D
	var box := (shaft.get_child(0) as CollisionShape3D).shape as BoxShape3D
	var seal := GateSeal.new()
	seal.name = "Seal"
	g.add_child(seal)
	seal.position = Vector3(0, 0, -1.6)
	seal.build(box.size.x + 0.3, box.size.y, Color(0.80, 0.62, 0.42), true)
	var known := GateLocks.is_known(shaft.spawn)
	seal.touched.connect(func() -> void:
		_flash("%s is sealed. Break its seal from the far side: %s." % [shaft.shaft_name,
			"you've seen its wardens out there" if known else "somewhere beyond the Wall, unfound"]))


## Shared look from res://art/ (see art/STYLE_GUIDE.md): environment,
## sun settings and the painterly finishing pass. Done in code so the art
## thread does not have to touch main.tscn.
func _apply_art_style() -> void:
	$WorldEnvironment.environment = ArtStyle.environment("outpost_day")
	var rig: DirectionalLight3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	var sun: DirectionalLight3D = $Sun
	for prop in ["light_color", "light_energy", "light_angular_distance", "shadow_enabled",
			"shadow_bias", "shadow_normal_bias", "shadow_blur", "directional_shadow_mode",
			"directional_shadow_split_1", "directional_shadow_split_2", "directional_shadow_split_3",
			"directional_shadow_blend_splits", "directional_shadow_max_distance"]:
		sun.set(prop, rig.get(prop))
	rig.free()
	# Sun over the player's shoulder when looking off the cliff (+Z), from the
	# left, so the vista is side-lit instead of backlit. Long, warm shadows.
	# The town is 400 m across but nobody sees a shadow edge past 200: sharper and far fewer draws.
	sun.directional_shadow_max_distance = 200.0
	sun.global_transform.basis = Basis.looking_at(Vector3(0.55, -0.5, 0.67).normalized())
	var cam := player.find_child("Camera3D", true, false) as Camera3D
	if cam:
		ArtStyle.add_post(cam)


## Coming back from the land beyond: step out of the shaft you went in by, or before your own door if you
## chose to arrive there (Homestead.arrives_home; also when the game is loaded).
func _place_returning_player() -> void:
	if BeyondTravel.last_spawn == &"":
		if Homestead.arrives_home():      # the game was loaded
			go_home()
		return
	var info := outpost.return_point(BeyondTravel.last_spawn)
	BeyondTravel.last_spawn = &""
	if Homestead.going_home:
		Homestead.going_home = false
		go_home()
		return
	if info.is_empty():
		return
	var home := Homestead.arrives_home()
	if home:
		go_home(false)
	else:
		_step_out(info)
	if GateLocks.just_opened != &"":
		GateLocks.just_opened = &""
		_flash("%s is open now. You can travel to %s from anywhere in the Outpost." % [info["name"], info["title"]])
	else:
		_flash("Back through %s. %s" % [info["name"], "%s, and your own front door." % Homestead.manor_name() if home else "You made it home."])


## Out of the doorway of a shaft (OutpostBuilder.return_point).
func _step_out(info: Dictionary) -> void:
	var out: Vector3 = info.get("out", Vector3.BACK)
	player.global_position = info["mouth"] + Vector3(0, 0.5, 0)
	player.get_node("PlayerController")._yaw = atan2(-out.x, -out.z)   # face out of the doorway


## From the map: a blink, and you are at your own front door.
func travel_home() -> void:
	var hosts := get_node_or_null("OutpostHosts")
	if hosts:
		await hosts.fade_to(1.0, 0.5)
	go_home()
	if hosts:
		await hosts.fade_to(0.0, 0.7)


## Before the player's own front door, looking at it (fast travel, map_tab.gd; arriving).
func go_home(tell := true) -> void:
	var door := Homestead.doorstep()
	var at: Vector3 = outpost.town.to_global(door.origin)
	at.y = outpost.town.ground.height(at.x, at.z) + 0.4
	player.global_position = at
	player.velocity = Vector3.ZERO
	player.reset_physics_interpolation()
	player.get_node("PlayerController")._yaw = door.basis.get_euler().y
	if tell:
		_flash("%s. Home." % Homestead.manor_name())


func _flash(text: String) -> void:
	Notices.tell(text)


func _setup_input() -> void:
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
