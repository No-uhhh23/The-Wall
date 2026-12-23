extends Node
## Harrow, the outpost's night watch: from dusk to dawn one figure with a
## lantern walks the streets, calls the hour, and has a word for anybody still
## about. Not there on the night the Accord fails, or while the intro runs.

const FROM := 20.5
const UNTIL := 5.6
const BEAT := ["lantern_way", "hearth_lane", "lantern_way", "forge_lane", "lantern_north"]
const REACH := 95.0            # how far along the side lanes the round goes
const CALLS := {
	20: "Lamps lit! Doors to!",
	21: "Nine, and the Wall holds.",
	22: "Ten! Shutters down. Ring if you must.",
	23: "Eleven, and the Wall holds.",
	0: "Midnight. Count your own.",
	1: "One, and all quiet on the ledge.",
	2: "Two, and the Wall holds.",
	3: "Three. If you hear knocking, it is not me.",
	4: "Four, and the Wall holds.",
	5: "Five! Light coming! Up you get!",
}
const TALK := [
	["Shops are shut, but there's a bell on every counter. They'll grumble. Ring it anyway."],
	["I call the hour so folk know somebody's still awake. That's most of the job.", "The rest is counting. Same doors, same lamps. I don't like it when there's one more."],
	["There was two of us on this round. Pask took the north end.", "I still leave him the north end."],
	["You hear a crow on the ledge after dark, you walk the other way. Crows sleep at night."],
	["Inn's warm. Ilsabet leaves the latch up.", "Go on. I've got the street."],
	["The lantern's not for me to see by. I know the way. It's so you can see it's me."],
]

var player: Node3D
var watch: Adventurer
var called := -1               # last hour called (tests)
var _brain: GuideBrain
var _hosts: OutpostHosts
var _town: TownBuilder
var _leg := 0
var _wait := 0.0
var _t := 0.0
var _said := 0
var _busy := false
var _light: OmniLight3D


func _process(delta: float) -> void:
	_t -= delta
	_wait -= delta
	if _t > 0.0:
		return
	_t = 0.5
	if not is_instance_valid(_hosts):
		_hosts = get_parent().get_node_or_null("OutpostHosts") as OutpostHosts
		if _hosts:
			_town = _hosts.town()
		return
	if _town == null or not is_instance_valid(player):
		return
	var h := WorldTime.hour()
	var due := (h >= FROM or h < UNTIL) and not _hosts.intro_active and not Combat.accord_failing
	if not is_instance_valid(watch):
		if due:
			_arrive()
		return
	if Combat.is_dead(watch):
		return
	if not due:
		# Gone once nobody is looking.
		if not _busy and (Combat.accord_failing or not _seen(watch.global_position)):
			watch.queue_free()
			watch = null
		return
	if _busy:
		return
	var near := watch.global_position.distance_to(player.global_position)
	if int(h) != called:
		called = int(h)
		if CALLS.has(called) and near < 40.0:
			PeopleHud.bubble(watch, CALLS[called], 5.0)
	if not _brain.is_moving() and _wait <= 0.0:
		_leg += 1
		_wait = randf_range(2.0, 6.0)
		_brain.go_to(_stop(_leg))


## A stop on the round: the side lanes are walked out and back, the main
## street from one end to the other.
func _stop(i: int) -> Vector3:
	var road: String = BEAT[i % BEAT.size()]
	var n: int = (_town.roads[road].pts as PackedVector2Array).size()
	var s := randf_range(0.15, 0.95) * minf(REACH, n - 3.0)
	var p: Vector2 = _town.road_point(road, s).p
	return Vector3(p.x, _town._gy(p.x, p.y), p.y)


func _arrive() -> void:
	var at := Vector3.INF
	for i in 12:
		_leg = randi() % BEAT.size()
		var p := _stop(_leg)
		if not _seen(p) and p.distance_to(player.global_position) > 18.0:
			at = p
			break
	if at == Vector3.INF:
		return
	watch = _hosts._make_npc("Harrow", "life", "male", at)
	watch.walk_speed = 1.7
	watch.set_meta("wardrobe", "gravewatch")
	_brain = _hosts.brain_of(watch)
	_brain.town = _town
	preload("res://scripts/characters/wardrobe.gd")._put_on(watch, PackedStringArray(["gravewatch_chest", "gravewatch_legs", "gravewatch_feet", "gravewatch_hands", "gravewatch_head"]))
	_hold_lantern()
	called = int(WorldTime.hour())
	var ref: WeakRef = weakref(watch)
	_hosts.add_interaction(func() -> Vector3: return OutpostHosts.place_of(ref), 2.8,
		func() -> String: return "Talk to Harrow, the night watch",
		_talk,
		func() -> bool:
			var body: Variant = ref.get_ref()
			return body != null and not Combat.is_dead(body) and not _hosts.intro_active)


func _talk() -> void:
	if not is_instance_valid(watch):
		return
	_busy = true
	_brain.stop()
	_brain.face_point(player.global_position)
	var lines: Array = TALK[_said % TALK.size()]
	_said += 1
	await _hosts.dialogue.say(lines.map(func(l: String) -> Array: return ["Harrow", l]))
	_wait = 2.0
	_busy = false


func _seen(p: Vector3) -> bool:
	var cam := get_viewport().get_camera_3d()
	return cam != null and cam.global_position.distance_to(p) < 70.0 and cam.is_position_in_frustum(p + Vector3(0, 1.2, 0))


## An iron lantern hanging from the left fist.
func _hold_lantern() -> void:
	_light = lantern_in_hand(watch.look)


## Anybody's lantern: its light, whose parent is the lantern. Call hang_straight() every frame.
static func lantern_in_hand(look: CharacterLook) -> OmniLight3D:
	var hand: Node3D = look.get_slot("hand_l") if look else null
	if hand == null:
		return null
	var root := Node3D.new()
	root.name = "Lantern"
	hand.add_child(root)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.11, 0.1, 0.1)
	iron.roughness = 0.6
	iron.metallic = 0.5
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(1.0, 0.72, 0.35)
	glass.emission_enabled = true
	glass.emission = Color(1.0, 0.6, 0.22)
	glass.emission_energy_multiplier = 2.6
	_piece(root, _cyl(0.004, 0.004, 0.09), iron, -0.1)
	_piece(root, _cyl(0.012, 0.075, 0.05), iron, -0.165)
	_piece(root, _cyl(0.052, 0.052, 0.13), glass, -0.255)
	_piece(root, _cyl(0.07, 0.075, 0.025), iron, -0.33)
	for k in 4:
		var a := k * PI / 2.0
		var rod := _piece(root, _cyl(0.005, 0.005, 0.13), iron, -0.255)
		rod.position += Vector3(cos(a), 0, sin(a)) * 0.062
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.68, 0.36)
	light.light_energy = 1.6
	light.omni_range = 9.0
	light.position.y = -0.25
	light.distance_fade_enabled = true
	light.distance_fade_begin = 70.0
	root.add_child(light)
	return light


## Gravity holds the lantern upright whatever the arm does.
func _physics_process(_delta: float) -> void:
	if is_instance_valid(_light) and is_instance_valid(watch):
		hang_straight(_light, watch)


static func hang_straight(light: OmniLight3D, who: Node3D) -> void:
	if light.is_inside_tree():
		var root := light.get_parent() as Node3D
		var sway := sin(Time.get_ticks_msec() * 0.0034) * 0.09
		root.global_basis = Basis(Vector3.UP, who.rotation.y) * Basis(Vector3.RIGHT, sway)


static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = h
	m.radial_segments = 10
	m.rings = 0
	return m


static func _piece(to: Node3D, mesh: Mesh, mat: Material, y: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position.y = y
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	to.add_child(mi)
	return mi
