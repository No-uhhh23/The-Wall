extends Node
## Footsteps for you and the people close to you, in time with the legs
## (CharacterLook._phase) and fitting the ground (ground_underfoot.gd). In water
## the steps are WaterWorld's. Child of the player's scene.

const Foley := preload("res://scripts/polish/foley.gd")
const Underfoot := preload("res://scripts/polish/ground_underfoot.gd")
const NEAR := 13.0
## Where in its half turn a foot meets the ground, walking and running (tests/step_contact.gd):
## PI/2 is the leg furthest forward, still in the air at a run.
const DOWN_WALK := 0.62 * PI
const DOWN_RUN := 0.78 * PI
## Under everything else you do (Noah, Dec 30: steps drowned the rest).
const LEVEL := -12.0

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
var _own: Array[AudioStreamPlayer] = []     # your own feet
var _own_next := 0
var _turn: Dictionary = {}    # body id -> [phase, seconds since it last moved, radians a second]
var _lead := 0.03


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer3D.new()
		p.bus = Foley.bus()
		p.unit_size = 5.0
		p.max_distance = 22.0
		p.max_polyphony = 1
		p.attenuation_filter_db = -8.0      # far steps lose a little air, not all of it
		add_child(p)
		_pool.append(p)
	for i in 4:
		_own.append(Foley.close_player(self))


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	_scan -= delta
	if _scan <= 0.0:
		_scan = 0.7
		_lead = Foley.lead()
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
			_turn.clear()
	for b in _who:
		if is_instance_valid(b) and b is Adventurer:
			_walk(b as Adventurer, delta)


## Where the legs will be when a sound started now is heard.
func _ahead(id: int, phase: float, delta: float) -> float:
	var t: Array = _turn.get_or_add(id, [phase, 0.0, 0.0])
	t[1] += delta
	if phase != t[0]:       # people further off move their legs only every few frames
		var rate: float = (phase - float(t[0])) / maxf(float(t[1]), 0.001)
		if absf(rate) < 30.0:      # not the wrap
			t[2] = lerpf(t[2], rate, 0.5)
		t[0] = phase
		t[1] = 0.0
	elif t[1] > 0.2:
		t[2] = 0.0
	return phase + (float(t[1]) + _lead) * float(t[2])


func _walk(b: Adventurer, delta: float) -> void:
	var id := b.get_instance_id()
	var grounded := b.is_on_floor()
	if not grounded and not b.swimming:
		_air[id] = minf(float(_air.get(id, 0.0)), b.velocity.y)
		return
	var fell := float(_air.get(id, 0.0))
	_air[id] = 0.0
	if b.look == null:
		return
	# The left foot comes down first in its turn, the right half a turn later.
	var at := _ahead(id, b.look._phase, delta)
	var half := floori((at - lerpf(DOWN_WALK, DOWN_RUN, b.look._run)) / PI)
	if grounded and fell < -4.0:
		_foot[id] = half
		# Both feet, one just after the other, heavier the longer the fall.
		var on := surface_under(b)
		var hard := clampf(linear_to_db(-fell / 9.0), -12.0, 0.0) - 1.0
		_step(on, b, hard, 0.82)
		get_tree().create_timer(0.05, false).timeout.connect(func() -> void:
			if is_instance_valid(b) and is_inside_tree():
				_step(on, b, hard - 3.0, 0.9))
	var v := Vector2(b.velocity.x, b.velocity.z).length()
	if v < 0.9:
		return
	var on_by := half - int(_foot.get_or_add(id, half))
	if on_by == 0:
		return
	# Slowing down pulls the look ahead back over a foot already heard: that is no step.
	if absi(on_by) <= 2 and signf(on_by) != signf(float(_turn[id][2])):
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
	db += LEVEL + float(Foley.GROUND.get(on, 0.0))
	if b == player:
		var o := _own[_own_next]
		_own_next = (_own_next + 1) % _own.size()
		o.stream = take
		o.volume_db = db
		o.pitch_scale = pitch
		o.play()
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = take
	p.volume_db = db
	p.pitch_scale = pitch
	p.global_position = b.global_position
	p.play()


func surface_under(b: Node3D) -> String:
	return Underfoot.surface(b, _patches)
