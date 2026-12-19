extends Node
## Footsteps for you and the people close to you, in time with the legs
## (CharacterLook._phase) and fitting the ground: grass, leaves, stone, wood,
## sand, snow, mud, ash, glass, water. Child of the player's scene.

const Foley := preload("res://scripts/polish/foley.gd")
const NEAR := 13.0
const WOOD := ["wood", "bridge", "pier", "plank", "deck", "porch", "stair", "floor", "boardwalk", "inn"]
const BIOME_GROUND := ["grass", "leaves", "snow", "sand", "mud", "ash", "glass", "grass"]

var player: Node3D
var last_surface := ""
var steps := 0
var _who: Array = []          # nearby bodies, you first
var _foot: Dictionary = {}    # body id -> half step counter
var _air: Dictionary = {}     # body id -> fall speed while in the air
var _scan := 0.0
var _pool: Array[AudioStreamPlayer3D] = []
var _next := 0


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer3D.new()
		p.bus = Foley.bus()
		p.unit_size = 5.0
		p.max_distance = 22.0
		p.max_polyphony = 1
		add_child(p)
		_pool.append(p)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.7
		_who = [player]
		for n in get_tree().get_nodes_in_group("npcs"):
			if n is Adventurer and (n as Node3D).global_position.distance_squared_to(player.global_position) < NEAR * NEAR:
				_who.append(n)
				if _who.size() >= 5:
					break
		if _foot.size() > 40:
			_foot.clear()
			_air.clear()
	for b in _who:
		if is_instance_valid(b) and b is Adventurer:
			_walk(b as Adventurer)


func _walk(b: Adventurer) -> void:
	var id := b.get_instance_id()
	var grounded := b.is_on_floor()
	if not grounded and not b.swimming:
		_air[id] = minf(float(_air.get(id, 0.0)), b.velocity.y)
		return
	var fell := float(_air.get(id, 0.0))
	_air[id] = 0.0
	if grounded and fell < -4.0:
		_play("land", b, clampf(linear_to_db(-fell / 9.0), -14.0, 2.0), 1.0)
		_play(_take(surface_under(b)), b, 0.0, 0.85)
	var v := Vector2(b.velocity.x, b.velocity.z).length()
	if b.look == null or v < 0.9:
		return
	var half := floori(b.look._phase / PI)
	if half == int(_foot.get(id, half)):
		_foot[id] = half
		return
	_foot[id] = half
	if not grounded:
		return
	var s := surface_under(b)
	if b == player:
		last_surface = s
		steps += 1
	_play(_take(s), b, lerpf(-13.0, -3.0, clampf((v - 1.0) / 7.0, 0.0, 1.0)) - (0.0 if b == player else 5.0), randf_range(0.93, 1.07))


func _take(s: String) -> String:
	return "step_%s_%d" % [s, randi() % Foley.TAKES]


func _play(name: String, b: Node3D, db: float, pitch: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = Foley.stream(name)
	p.volume_db = db
	p.pitch_scale = pitch
	p.global_position = b.global_position
	p.play()


func surface_under(b: Node3D) -> String:
	var at := b.global_position
	if Adventurer.water_level > at.y + 0.05:
		return "water"
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.4, 0), at - Vector3(0, 0.8, 0))
	if b is CollisionObject3D:
		q.exclude = [(b as CollisionObject3D).get_rid()]
	var hit := b.get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or not hit.collider is Node:
		return "dirt"
	var path := String((hit.collider as Node).get_path()).to_lower()
	var scene := get_tree().current_scene
	var gen: Variant = scene.get("gen") if scene else null
	if path.contains("terrain") or path.contains("ground"):
		if gen is BeyondWorldGen and not (gen as BeyondWorldGen).biome.is_empty():
			# A bank by the water is wet whatever the land.
			if at.y < BeyondWorldGen.SEA_LEVEL + 0.5:
				return "mud"
			return BIOME_GROUND[clampi((gen as BeyondWorldGen).biome_at(at.x, at.z), 0, 7)]
		return "grass"
	for w: String in WOOD:
		if path.contains(w):
			return "wood"
	return "stone"
