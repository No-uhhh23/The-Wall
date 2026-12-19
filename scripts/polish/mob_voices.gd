extends Node
## Gives the monsters near you a voice: a call when they notice you, effort
## when they strike, pain, death, and a mutter now and then. It only watches
## (state and health), so monsters need to know nothing about it.

const Voices := preload("res://scripts/polish/voices.gd")
const Foley := preload("res://scripts/polish/foley.gd")
const NEAR := 46.0
const TICK := 0.08
const LEVEL := {"call": -2.0, "strike": -5.0, "hurt": -4.0, "death": -1.0, "idle": -13.0}
const REST := {"call": 4.0, "strike": 0.9, "hurt": 0.45, "death": 0.0, "idle": 0.0}   # s before the same mob says that again

var player: Node3D
var said := {}                 # act -> times (tests)
var _near: Array = []          # WeakRef
var _seen := {}                # mob id -> {state, health, next: {act: time}, kind, pitch, idle}
var _pool: Array[AudioStreamPlayer3D] = []
var _next := 0
var _t := 0.0
var _scan := 0.0
var _clock := 0.0


func _ready() -> void:
	for i in 8:
		var p := AudioStreamPlayer3D.new()
		p.bus = Foley.bus()
		p.unit_size = 9.0
		p.max_distance = 70.0
		p.attenuation_filter_cutoff_hz = 6000.0
		add_child(p)
		_pool.append(p)


func _exit_tree() -> void:
	Voices.finish()


func _process(delta: float) -> void:
	_clock += delta
	_t -= delta
	_scan -= delta
	if _t > 0.0 or not is_instance_valid(player) or not player.is_inside_tree():
		return
	_t = TICK
	if _scan <= 0.0:
		_scan = 0.6
		_look()
	for ref: WeakRef in _near:
		var m := ref.get_ref() as Mob
		if m and m.is_inside_tree():
			_listen(m)


func _look() -> void:
	_near.clear()
	var keep := {}
	for n in get_tree().get_nodes_in_group("mobs"):
		var m := n as Mob
		if m == null or m.global_position.distance_squared_to(player.global_position) > NEAR * NEAR:
			continue
		_near.append(weakref(m))
		var id := m.get_instance_id()
		if not _seen.has(id):
			var kind := Voices.kind_of(m.def)
			_seen[id] = {"state": m.state, "health": m.health, "next": {}, "kind": kind, "pitch": Voices.pitch_of(m.def),
				"idle": _clock + randf_range(4.0, 25.0)}
			if DisplayServer.get_name() != "headless":
				Voices.warm(kind)
		keep[id] = _seen[id]
	_seen = keep


func _listen(m: Mob) -> void:
	var s: Dictionary = _seen.get(m.get_instance_id(), {})
	if s.is_empty():
		return
	var was: int = s.state
	var hp: float = s.health
	s.state = m.state
	s.health = m.health
	if m.state == Mob.State.DEAD:
		if was != Mob.State.DEAD:
			_say(m, s, "death")
	elif m.health < hp - 0.5:
		_say(m, s, "hurt")
	elif m.state != was and m.state == Mob.State.ATTACK:
		_say(m, s, "strike")
	elif m.state != was and (m.state == Mob.State.ALERT or m.state == Mob.State.CHASE) and was in [Mob.State.IDLE, Mob.State.WANDER]:
		_say(m, s, "call")
	elif _clock > float(s.idle):
		s.idle = _clock + randf_range(14.0, 40.0)
		if m.state in [Mob.State.IDLE, Mob.State.WANDER]:
			_say(m, s, "idle")


func _say(m: Mob, s: Dictionary, act: String) -> void:
	if _clock < float(s.next.get(act, 0.0)):
		return
	s.next[act] = _clock + float(REST[act])
	said[act] = int(said.get(act, 0)) + 1
	if DisplayServer.get_name() == "headless":
		return
	var stream := Voices.get_stream(s.kind, act)
	if stream == null:
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.pitch_scale = float(s.pitch) * randf_range(0.94, 1.06)
	p.volume_db = float(LEVEL[act]) + (4.0 if m.is_boss else 0.0)
	p.unit_size = 22.0 if m.is_boss else 9.0
	p.max_distance = 150.0 if m.is_boss else 70.0
	p.global_position = m.global_position + Vector3(0, m.collision_size().y * 0.8, 0)
	p.play()
