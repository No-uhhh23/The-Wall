extends Node
## The people who come to watch a duel in the ring (RingDuel): townspeople who are out anyway, so there is nobody more to
## draw than before. A few are there already, the rest come in by the two gaps and walk round between the kerb and the
## seats to a place of their own. They watch, throw up an arm at a good blow, clap at the end, and go the way they came.

const MOST := 14
const THERE := 5               # of them, already at their place
const LANE := 14.2             # from the middle: outside the kerb (13.3), inside the seats (14.8)
const DOOR := 18.0             # out past the seats
const PACE := 0.62
const STUCK := 2.5
const CHEER := [{"_name": "g_cheer_a", "shoulder_r": Vector3(2.75, 0, 0.25), "elbow_r": Vector3(0.35, 0, 0), "head": Vector3(0.08, 0, 0)},
	{"_name": "g_cheer_b", "shoulder_r": Vector3(2.4, 0, 0.3), "elbow_r": Vector3(0.95, 0, 0), "head": Vector3(0.05, 0, 0)}]
const CLAP := [{"_name": "g_clap_a", "shoulder_l": Vector3(0.55, 0, 0), "shoulder_r": Vector3(0.55, 0, 0), "elbow_l": Vector3(1.35, 0.05, 0), "elbow_r": Vector3(1.35, -0.05, 0)},
	{"_name": "g_clap_b", "shoulder_l": Vector3(0.55, 0, 0.02), "shoulder_r": Vector3(0.55, 0, -0.02), "elbow_l": Vector3(1.35, -0.6, 0), "elbow_r": Vector3(1.35, 0.6, 0)}]

var ring: Vector3
var _who := {}                 # Adventurer -> {way, spot, brain, fight, late, last, arm, left, claps, out}


func _ready() -> void:
	Combat.events.hit_landed.connect(_on_hit)


func _exit_tree() -> void:
	if Combat.events.hit_landed.is_connected(_on_hit):
		Combat.events.hit_landed.disconnect(_on_hit)
	for a: Variant in _who.keys():
		_free(a)


func has(a: Variant) -> bool:
	return _who.has(a)


func is_empty() -> bool:
	return _who.is_empty()


static func strolls(a: Node) -> bool:
	var b := a.get_node_or_null("NpcBrain") as NpcBrain
	return b != null and b.town != null and not b.post.is_finite()


func _at(r: float, angle: float) -> Vector3:
	return ring + Vector3(cos(angle) * r, 0, sin(angle) * r)


## While the picture is dark: those nearest to the ring come.
func call_in(but: Array) -> void:
	var near: Array = []
	for a in get_tree().get_nodes_in_group("npcs"):
		if a is Adventurer and not a in but and a.visible and strolls(a) and a.can_process() and not Combat.is_dead(a) and Combat.duel_of(a).is_empty():
			near.append(a)
	near.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_squared_to(ring) < b.global_position.distance_squared_to(ring))
	near = near.slice(0, MOST)
	# most stand across from you, where you see them; a few at your sides, nobody at your back
	var places: Array = []
	for i in near.size():
		var k := (i + 0.5) / near.size()
		places.append(lerpf(-PI * 1.10, PI * 0.10, k) + randf_range(-0.06, 0.06))
	places = places.filter(func(p: float) -> bool: return absf(angle_difference(p, 0.0)) > 0.16 and absf(angle_difference(p, PI)) > 0.16)
	places.shuffle()
	var lines := [0, 0]
	# who has furthest to go walks in front
	var there := places.slice(0, THERE)
	var come := places.slice(THERE)
	come.sort_custom(func(p: float, q: float) -> bool: return _from_gap(p) > _from_gap(q))
	for i in mini(near.size(), places.size()):
		var a: Adventurer = near[i]
		var place: float = (there + come)[i]
		var gap := _gap(place)
		var way: Array[Vector3] = [_at(LANE, gap + signf(angle_difference(gap, place)) * 0.03)]
		var steps := ceili(absf(angle_difference(gap, place)) / 0.22)
		for s in range(1, steps + 1):
			way.append(_at(LANE, gap + angle_difference(gap, place) * s / steps))
		var brain: NpcBrain = a.get_node("NpcBrain")
		if brain.burden != "" or brain._busy != "":
			brain.burden = ""
			brain._put_to_work("")
		if i < THERE:
			_put(a, way[-1])
		else:
			var line := 0 if gap == 0.0 else 1
			var at := Standing.ground(a, _at(DOOR + 1.0 + lines[line] * 1.9, gap + randf_range(-0.05, 0.05)) + Vector3.UP)
			lines[line] += 1
			if not at.is_finite():
				continue
			_put(a, at)
		if i < THERE:
			way = [way[-1]]
		_hold(a, way)


static func _gap(place: float) -> float:
	return 0.0 if absf(angle_difference(0.0, place)) < PI * 0.5 else PI


static func _from_gap(place: float) -> float:
	return absf(angle_difference(_gap(place), place))


func _put(a: Adventurer, at: Vector3) -> void:
	var hit := a.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.6, at + Vector3.DOWN * 2.5, 1))
	if not hit.is_empty() and not hit.collider is CharacterBody3D:
		at.y = hit.position.y
	a.velocity = Vector3.ZERO
	a.global_position = at + Vector3.UP * 0.05
	a.rotation.y = atan2(at.x - ring.x, at.z - ring.z)
	a.reset_physics_interpolation()


func _hold(a: Adventurer, way: Array[Vector3]) -> void:
	var brain := a.get_node_or_null("NpcBrain")
	if brain == null:
		brain = a.get_node_or_null("GuideBrain")
	if brain:
		brain.set_physics_process(false)
	_who[a] = {"way": way, "brain": brain, "fight": a.get_node_or_null("Combatant"), "late": 0.0, "last": INF, "arm": randf(), "left": 0.0, "claps": false, "out": false}


func _free(a: Variant) -> void:
	var w: Dictionary = _who.get(a, {})
	_who.erase(a)
	if not is_instance_valid(a) or w.is_empty():
		return
	_drop(a, w)
	a.move_intent = Vector3.ZERO
	if is_instance_valid(w.brain):
		w.brain.set_physics_process(true)
		if w.brain is NpcBrain and w.out and strolls(a):
			w.brain._pick_target()


## Off they go, those by the gaps first.
func send_off() -> void:
	for a: Variant in _who.keys():
		if is_instance_valid(a):
			_leave(a, _from_gap(_angle(a)) * 2.5 + randf() * 1.5)


## The other one, out of the ring itself.
func lead_out(a: Adventurer) -> void:
	var gap := 0.0 if a.global_position.x > ring.x else PI
	_hold(a, [_at(10.5, gap), _at(DOOR, gap)] as Array[Vector3])
	_who[a].out = true


func _angle(a: Node3D) -> float:
	return atan2(a.global_position.z - ring.z, a.global_position.x - ring.x)


func _leave(a: Adventurer, wait: float) -> void:
	var w: Dictionary = _who[a]
	if w.out:
		return
	w.out = true
	w["wait"] = wait
	var now := _angle(a)
	var gap := _gap(now)
	var way: Array[Vector3] = []
	var steps := ceili(absf(angle_difference(now, gap)) / 0.22)
	for s in range(1, steps + 1):
		way.append(_at(LANE, now + angle_difference(now, gap) * s / steps))
	way.append(_at(DOOR + randf_range(0.0, 3.0), gap))
	w.way = way
	w.last = INF
	w.late = 0.0


func _physics_process(delta: float) -> void:
	for a: Variant in _who.keys():
		if not is_instance_valid(a):
			_who.erase(a)
			continue
		if Combat.is_dead(a) or Combat.accord_failing:
			_free(a)
			continue
		var w: Dictionary = _who[a]
		if w.get("wait", 0.0) > 0.0:
			w.wait -= delta
			_watch(a, w, delta)
		elif not w.way.is_empty():
			_walk(a, w, delta)
		elif w.out:
			_free(a)
		else:
			_watch(a, w, delta)


func _walk(a: Adventurer, w: Dictionary, delta: float) -> void:
	_drop(a, w)
	var to: Vector3 = (w.way[0] - a.global_position) * Vector3(1, 0, 1)
	var far := to.length()
	if far < (0.35 if w.way.size() == 1 else 0.7):
		w.way.pop_front()
		w.last = INF
		return
	w.late = 0.0 if far < w.last - 0.05 else w.late + delta
	w.last = minf(far, w.last)
	if w.late > STUCK:              # somebody stands there: this is as good a place
		if w.out:
			w.way.pop_front()
		else:
			w.way.clear()
		w.late = 0.0
		w.last = INF
		return
	var go := to / far
	var from := (a.global_position - ring) * Vector3(1, 0, 1)
	if (w.way[0] - ring).length() > 13.0:      # pushed towards the sand by somebody: back off the kerb
		go += from.normalized() * clampf((13.9 - from.length()) * 2.0, 0.0, 1.5)
	a.move_intent = go.normalized() * PACE
	a.nav_goal = Vector3.INF
	a.wants_sprint = false


func _watch(a: Adventurer, w: Dictionary, delta: float) -> void:
	a.move_intent = Vector3.ZERO
	var to := (ring - a.global_position) * Vector3(1, 0, 1)
	if to.length() < 13.6 and not w.out:      # up on the kerb, or shoved over it
		w.way = [_at(LANE, _angle(a))] as Array[Vector3]
		return
	a.rotation.y = lerp_angle(a.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-4.0 * delta))
	if w.left <= 0.0:
		return
	w.left -= delta
	if w.left <= 0.0:
		_drop(a, w)
		return
	w.arm += delta
	var driver: PoseDriver = a.look.get_driver() if a.look else null
	if driver == null:
		return
	if w.fight:
		w.fight.set_process(false)      # at peace it lets go of any pose it didn't ask for
	var beat := 0.17 if w.claps else 0.3
	driver.weight = 1.0
	driver.set_pose((CLAP if w.claps else CHEER)[int(w.arm / beat) % 2], 24.0 if w.claps else 14.0)


## Hands down.
func _drop(a: Adventurer, w: Dictionary) -> void:
	w.left = 0.0
	if w.fight and is_instance_valid(w.fight) and not w.fight.is_processing():
		w.fight.set_process(true)
		var driver: PoseDriver = a.look.get_driver() if a.look else null
		if driver:
			driver.clear()


func _on_hit(attacker: Node, target: Node, amount: float, info: Dictionary) -> void:
	if not Combat.are_dueling(attacker, target) or not holds_ring(attacker):
		return
	var good: bool = info.get("heavy", false) or info.get("crit", false) or info.get("parried", false)
	for a: Adventurer in _who:
		var w: Dictionary = _who[a]
		if w.way.is_empty() and w.left <= 0.0 and randf() < (0.5 if good else 0.1 if amount > 0.0 else 0.0):
			w.left = randf_range(0.9, 1.7)
			w.claps = false


func holds_ring(a: Node) -> bool:
	return a is Node3D and a.global_position.distance_to(ring) < 14.0


func cheer(secs: float) -> void:
	for a: Adventurer in _who:
		if _who[a].way.is_empty():
			_who[a].left = secs + randf_range(-0.8, 0.8)
			_who[a].claps = randf() < 0.65
	var s := AudioStreamPlayer3D.new()
	s.stream = load("res://audio/wonders/applause.ogg")
	s.bus = &"SFX"
	s.volume_db = -3.0
	s.unit_size = 14.0
	add_child(s)
	s.global_position = ring + Vector3(0, 1.4, -LANE)
	s.play()
	s.finished.connect(s.queue_free)
