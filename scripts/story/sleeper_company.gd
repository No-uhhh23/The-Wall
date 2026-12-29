extends Node3D
## Nobody lies there alone (LongSleep): somebody from the town sits with the first of the sleepers, a neighbour by day and
## Sister Ottoline by night, while she still wakes and isn't walking about somewhere else. They say nothing, and they go
## home when the raid comes. They change places only while nobody is looking.

const Pose := preload("res://scripts/romance/scene_player.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const TownMesh := preload("res://scripts/outpost/town/town_mesh.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
const TownFurniture := preload("res://scripts/outpost/town/town_furniture.gd")
const SEAT := Vector3(1.36, 0, -0.30)      # in the bed's own frame, across from your stool
const HAIR := [Color(0.32, 0.2, 0.11), Color(0.62, 0.44, 0.22), Color(0.2, 0.15, 0.12), Color(0.55, 0.52, 0.5)]
const NEAR := 24.0
const FAR := 34.0                          # m: from here on they may change places

var sleep: Node                            # LongSleep
var body: Adventurer
var who := ""                              # "ottoline", or a day's neighbour
var _t := 0.0
var _making := false


func _ready() -> void:
	set_physics_process(false)
	_change()


func _process(delta: float) -> void:
	_t -= delta
	if _t > 0.0 or _making:
		return
	_t = 1.0
	var bed := _bed()
	var you: Node3D = sleep.hosts.player
	var far := not is_instance_valid(you) or bed == null or you.global_position.distance_to(bed.global_position) > FAR
	if is_instance_valid(body):
		var here: bool = bed != null and sleep.shard < 0.0
		if body.visible != here and (far or not here):
			_show(here)
		var near := here and is_instance_valid(you) and you.global_position.distance_to(bed.global_position) < NEAR
		body.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
	if far and bed != null and (who != _whose_turn() or bed != get_meta("bed", null)):
		_change()


func _show(on: bool) -> void:
	body.visible = on
	var col := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.disabled = not on


## The bed they sit at: whoever has slept longest.
func _bed() -> Node3D:
	for key: String in sleep._lying:
		if is_instance_valid(sleep._lying[key]):
			return sleep._lying[key]
	return null


func _whose_turn() -> String:
	var h: float = WorldTime.hour()
	if h > 6.5 and h < 19.5:
		return "day%d" % (WorldTime.day() % 7)
	if sleep.can_take("ottoline") and not People.is_away("ottoline"):
		var folk: Node = sleep.hosts.get_parent().get_node_or_null("PeopleOutpost")
		var hers: Variant = folk.npcs.get("ottoline") if folk else null
		if not is_instance_valid(hers) or not hers.visible:
			return "ottoline"
	return "night%d" % (WorldTime.day() % 7)


func _change() -> void:
	var bed := _bed()
	if bed == null:
		return
	_making = true
	who = _whose_turn()
	set_meta("bed", bed)
	for c in get_children():
		c.queue_free()
	body = null
	global_transform = bed.global_transform
	var tm := TownMesh.new()
	TownFurniture.stool(tm, SEAT)
	tm.commit(self, "Stool")
	var dice := RandomNumberGenerator.new()
	dice.seed = who.hash()
	var a: Adventurer = load("res://scenes/characters/npc.tscn").instantiate()
	if who == "ottoline":
		var i := PeopleRoster.info(who)
		a.display_name = i.name
		a.class_id = i.cls
		a.sex = i.sex
	else:
		a.display_name = ""
		a.sex = "female" if dice.randf() < 0.5 else "male"
		a.set_meta("features", {"hair_color": HAIR[dice.randi() % HAIR.size()]})
	a.composed = true
	a.built_in_steps = true
	a.visible = false
	a.position = SEAT
	a.rotation.y = PI * 0.5                  # facing the bed
	add_child(a)
	a.set_physics_process(false)
	a.remove_from_group("damageable")
	await Pace.next("company: made")
	if is_instance_valid(a) and a.is_inside_tree():
		await a.look.build_in_steps()
	if not is_instance_valid(a) or not a.is_inside_tree():
		_making = false
		return
	if who == "ottoline":
		Wardrobe.regular(a, who)
	else:
		Wardrobe.plain(a, dice, "folk_coat")
	await Pace.next("company: dressed")
	_making = false
	if not is_instance_valid(a) or not a.is_inside_tree():
		return
	a.set_meta(&"planted", true)
	var fighter := a.get_node_or_null("Combatant")      # it drops any pose it didn't ask for
	if fighter:
		fighter.process_mode = Node.PROCESS_MODE_DISABLED
	var d: Node = a.look.get_driver()
	if d:
		var p := Pose.SIT.duplicate()
		p.merge(Pose.shins(a.look.tall), true)
		p["_name"] = "g_sit_vigil"
		p["spine"] = Vector3(-0.20, 0.06, 0)         # leaning in a little, hands in the lap
		p["head"] = Vector3(-0.26, -0.22, 0.04)
		p["shoulder_l"] = Vector3(0.44, -0.42, -0.04)
		p["shoulder_r"] = Vector3(0.48, 0.42, 0.04)
		p["elbow_l"] = Vector3(0.80, 0, 0)
		p["elbow_r"] = Vector3(0.80, 0, 0)
		d.weight = 1.0
		d.set_pose(p, 20.0)
	var worn: Node = a.look.get_node_or_null("VrmBody")
	if worn:
		worn.lap(true)
	var cloth: Node = a.look.get_node_or_null("ClothDriver")
	if cloth:
		cloth.seat_y = a.global_position.y + 0.48
		cloth.seat_back = 0.13
	body = a
	_show(sleep.shard < 0.0)
	a.reset_physics_interpolation()
