extends Node
## Footsteps for you and the people close to you, in time with the legs
## (CharacterLook._phase) and fitting the ground (ground_underfoot.gd). In water
## the steps are WaterWorld's. Child of the player's scene.

const Foley := preload("res://scripts/polish/foley.gd")
const Underfoot := preload("res://scripts/polish/ground_underfoot.gd")
const NEAR := 13.0

var player: Node3D
var last_surface := ""
var steps := 0
var _who: Array = []          # nearby bodies, you first
var _foot: Dictionary = {}    # body id -> half step counter
var _air: Dictionary = {}     # body id -> fall speed while in the air
var _patches: Array = []      # rugs and paths close to you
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
		_patches.clear()
		for n: Node3D in get_tree().get_nodes_in_group(Underfoot.PATCHES):
			if n.global_position.distance_squared_to(player.global_position) < 26.0 * 26.0:
				_patches.append(n)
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
		# Both feet, one just after the other, heavier the longer the fall.
		var on := surface_under(b)
		var hard := clampf(linear_to_db(-fell / 9.0), -12.0, 0.0) - 1.0
		_step(on, b, hard, 0.82)
		get_tree().create_timer(0.05, false).timeout.connect(func() -> void:
			if is_instance_valid(b) and is_inside_tree():
				_step(on, b, hard - 3.0, 0.9))
	var v := Vector2(b.velocity.x, b.velocity.z).length()
	if b.look == null or v < 0.9:
		return
	# The left foot comes down at PI/2, when its leg is furthest forward, the right half a turn later.
	var half := floori((b.look._phase - PI * 0.5) / PI)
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
	_step(s, b, lerpf(-12.0, -4.0, clampf((v - 1.0) / 7.0, 0.0, 1.0)) + randf_range(-1.5, 0.5) - (0.0 if b == player else 6.0), randf_range(0.95, 1.06))


func _step(on: String, b: Node3D, db: float, pitch: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if on == "water" and is_instance_valid(Underfoot.WaterWorld.current):
		return
	var take := Foley.step(on)
	if take == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = take
	p.volume_db = db + float(Foley.GROUND.get(on, 0.0))
	p.pitch_scale = pitch
	p.global_position = b.global_position
	p.play()


func surface_under(b: Node3D) -> String:
	return Underfoot.surface(b, _patches)
