class_name MountStable
extends Node3D
## The Stables in the outpost's north quarter: a stablemaster by the door, a
## pony at the hitching rail and a griffin showing off. Talk to the keeper (E)
## to open the Stables screen (MountShop): buy a mount (MountCatalog) or
## choose which of yours waits beyond the Wall.
##
## GameMenu adds one to any scene with a town. It uses OutpostHosts for the
## prompt and the dialogue box, like the merchants (OutpostMerchants).

const KEEPER := "Maren Hale"
const ADVENTURER := preload("res://scenes/characters/adventurer.tscn")

var keeper: Adventurer
var hosts: Node
var keeper_pos := Vector3.ZERO
var keeper_yaw := 0.0
var display: MountRig
var showpiece: MountRig

var shop: MountShop
var _main: Node


func _init() -> void:
	name = "MountStable"


func _ready() -> void:
	_main = get_parent()
	_setup.call_deferred()


func _setup() -> void:
	# The town builds in its own _ready; wait a frame so its markers exist.
	await get_tree().process_frame
	var door := _main.find_child("Stables_Door", true, false) as Node3D
	var house := _main.find_child("Stables", true, false) as Node3D
	if door == null or house == null:
		return
	var out := door.global_position - house.global_position
	out.y = 0.0
	out = out.normalized() if out.length() > 0.1 else Vector3.BACK
	var side := out.cross(Vector3.UP).normalized()
	var ground := door.global_position.y
	var face_out := atan2(-out.x, -out.z)

	# Keeper beside the door, facing the street.
	keeper_pos = door.global_position + out * 2.2 + side * 1.6
	keeper_pos.y = ground
	keeper_yaw = face_out
	await preload("res://scripts/ui/loading/load_pace.gd").rest("stables")
	if not is_inside_tree():
		return
	keeper = ADVENTURER.instantiate()
	keeper.name = "Stablemaster"
	keeper.display_name = KEEPER
	keeper.class_id = "life"
	keeper.sex = "female"
	keeper.add_to_group("merchants")
	_main.add_child(keeper)
	keeper.global_position = keeper_pos + Vector3(0, 0.15, 0)
	keeper.rotation.y = keeper_yaw

	# Hitching rail on the other side of the door, a pony tied to it.
	var pony_at := _off_road(door.global_position + out * 2.15 - side * 3.2, out, 0.75)
	var rail_at := pony_at - out * 0.85
	rail_at.y = ground
	_rail(rail_at, side)
	await preload("res://scripts/ui/loading/load_pace.gd").rest("stables")
	if not is_inside_tree():
		return
	display = _show_animal("StablePony", MountCatalog.MOUNTS[0].look, pony_at, face_out + PI * 0.5)
	# The showpiece: a griffin standing past the keeper, along the house and off the road, if there is room.
	var show_at := _off_road(door.global_position + out * 1.9 + side * 6.0, out, 0.95)
	show_at.y = ground
	await preload("res://scripts/ui/loading/load_pace.gd").rest("stables")
	if not is_inside_tree():
		return
	if _clear(show_at, 0.9):
		showpiece = _show_animal("StableGriffin", MountCatalog.get_mount("griffin").look, show_at, face_out + PI * 0.5)

	for i in 120:
		hosts = _main.get_node_or_null("OutpostHosts")
		if hosts and hosts.has_method("add_interaction"):
			break
		await get_tree().process_frame
	if hosts and hosts.has_method("add_interaction"):
		hosts.call("add_interaction",
			func() -> Vector3: return keeper_pos,
			3.2,
			func() -> String: return "Talk to %s  (mounts)" % KEEPER,
			talk,
			func() -> bool: return not hosts.get("intro_active"))


func _process(_delta: float) -> void:
	# Shoved off the spot (a crowd, a duel knockback): step back.
	if keeper and is_instance_valid(keeper) and keeper.global_position.distance_to(keeper_pos) > 1.5:
		keeper.global_position = keeper_pos + Vector3(0, 0.15, 0)
		keeper.rotation.y = keeper_yaw


func _show_animal(n: String, look: Dictionary, at: Vector3, yaw: float) -> MountRig:
	var r := MountRig.new()
	r.name = n
	add_child(r)
	r.setup(look)
	r.global_position = at
	r.rotation.y = yaw
	var blocker := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = r.half_size * 2.0 / r.size
	cs.shape = box
	cs.position = Vector3(0, r.half_size.y / r.size, 0)
	blocker.add_child(cs)
	r.add_child(blocker)
	return r


## Nothing solid within `r` metres of `at` (buildings, walls, props).
func _clear(at: Vector3, r: float) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := SphereShape3D.new()
	sh.radius = r
	q.shape = sh
	q.transform = Transform3D(Basis(), at + Vector3(0, r + 0.3, 0))
	var space := get_world_3d().direct_space_state
	if space == null:
		return false
	for hit in space.intersect_shape(q, 4):
		var c = hit.get("collider")
		if c is StaticBody3D or c is CSGShape3D:
			return false
	return true


## `at`, moved towards the house until the animal (`half` wide) stands clear of the road.
func _off_road(at: Vector3, out: Vector3, half: float) -> Vector3:
	var town := _main.find_child("Town", true, false) as TownBuilder
	if town == null:
		return at
	for i in 8:
		var rd := town.nearest_road(Vector2(at.x, at.z))
		if rd.dist > rd.w * 0.5 - 0.2 + half:
			break
		at -= out * 0.15
	return at


func _rail(at: Vector3, side: Vector3) -> void:
	var wood := ArtStyle.toon(Color(0.42, 0.29, 0.18), {"paint_strength": 0.25})
	wood.next_pass = ArtStyle.outline(1.4)
	var yaw := atan2(-side.x, -side.z)
	for k in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.07
		cyl.bottom_radius = 0.08
		cyl.height = 1.2
		post.mesh = cyl
		post.material_override = wood
		add_child(post)
		post.global_position = at + side * k * 1.2 + Vector3(0, 0.6, 0)
	var bar := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.1, 0.1, 2.7)
	bar.mesh = bm
	bar.material_override = wood
	add_child(bar)
	bar.global_position = at + Vector3(0, 1.1, 0)
	bar.rotation.y = yaw


## Talking to the keeper opens the Stables screen (MountShop).
func talk() -> void:
	if keeper and is_instance_valid(keeper) and hosts.get("player"):
		var to: Vector3 = (hosts.get("player") as Node3D).global_position - keeper.global_position
		keeper.rotation.y = atan2(-to.x, -to.z)
	if shop == null or not is_instance_valid(shop):
		shop = MountShop.new()
		add_child(shop)
	await shop.open()
	_reset_keeper()


func _reset_keeper() -> void:
	if keeper and is_instance_valid(keeper):
		keeper.rotation.y = keeper_yaw
