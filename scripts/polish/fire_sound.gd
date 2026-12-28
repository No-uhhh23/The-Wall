extends Node3D
## The nearest fire crackles: one player for all of them. A fire is one of the bodies
## nobody bumps into that TownMesh gives its bigger flames (TalkView.FIRE); a hidden or
## vanished one is out. Through a wall it is only a murmur.

const BURNING := "res://audio/sfx/towns/burning.ogg"
const REACH := 9.0
const LEVEL := -13.0           # dB of a camp fire at your feet
const SILENT := -60.0
const CLOSER := 1.5            # metres another fire must be nearer by before the sound moves there

var at := Vector3.INF          # the fire heard, INF = none
var _p: AudioStreamPlayer3D
var _to := Vector3.INF
var _db := SILENT
var _now := SILENT
var _t := 0.0
var _ball := SphereShape3D.new()


func _ready() -> void:
	ResourceLoader.load_threaded_request(BURNING)
	_ball.radius = REACH
	_p = AudioStreamPlayer3D.new()
	_p.bus = &"Ambience" if AudioServer.get_bus_index("Ambience") >= 0 else &"Master"
	_p.unit_size = 2.2
	_p.max_distance = REACH + 3.0
	_level(SILENT)
	add_child(_p)


func _process(delta: float) -> void:
	_t -= delta
	if _t <= 0.0:
		_t = 0.3
		_look()
	var here := at if _to == at else Vector3.INF      # the old one dies away before the new one is heard
	_now = move_toward(_now, _db if here != Vector3.INF else SILENT, delta * 60.0)
	if _now <= SILENT + 0.5 and _to != at:
		at = _to
		if at != Vector3.INF:
			_p.global_position = at
	if _now <= SILENT + 0.5 and (at == Vector3.INF or _db <= SILENT):
		if _p.playing:
			_p.stop()
		return
	if not _p.playing:
		if _p.stream == null:
			if ResourceLoader.load_threaded_get_status(BURNING) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				return
			var s: AudioStreamOggVorbis = (ResourceLoader.load_threaded_get(BURNING) as AudioStream).duplicate()
			s.loop = true
			_p.stream = s
		_p.play(randf() * _p.stream.get_length())
	_level(_now)


## Godot makes a sound louder than it is once nearer than its unit_size: not here.
func _level(db: float) -> void:
	_p.volume_db = db
	_p.max_db = db


func _look() -> void:
	var cam := get_viewport().get_camera_3d()
	var ear := get_viewport().get_audio_listener_3d()
	if cam == null or BeyondAir.unheard(get_tree()):
		_to = Vector3.INF
		return
	var me := ear.global_position if ear else cam.global_position
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _ball
	q.transform.origin = me
	q.collision_mask = TalkView.FIRE
	var space := get_world_3d().direct_space_state
	var best := Vector3.INF
	var tall := 1.0
	for hit: Dictionary in space.intersect_shape(q, 24):
		var body := hit.collider as CollisionObject3D
		if body == null or not body.is_visible_in_tree():
			continue
		var cs := body.shape_owner_get_owner(body.shape_find_owner(hit.shape)) as CollisionShape3D
		if cs == null:
			continue
		var d := cs.global_position.distance_to(me) - (CLOSER if cs.global_position.is_equal_approx(at) else 0.0)
		if d < best.distance_to(me) or best == Vector3.INF:
			best = cs.global_position
			tall = (cs.shape as CylinderShape3D).height if cs.shape is CylinderShape3D else 1.0
	if best != Vector3.INF and me.distance_to(best) > REACH or best != Vector3.INF and _town_burns(me):
		best = Vector3.INF
	_to = best
	if best == Vector3.INF:
		return
	var wall := space.intersect_ray(PhysicsRayQueryParameters3D.create(me, best.move_toward(me, 0.9), 1))
	_db = LEVEL + clampf(linear_to_db(tall / 1.5) * 1.3, -10.0, 3.0) + (-14.0 if not wall.is_empty() else 0.0)


## Candlewake's fires already have a sound of their own (TownSound).
func _town_burns(me: Vector3) -> bool:
	return get_parent().has_node(^"Atmosphere") and BeyondTowns.town_at(me, 70.0) == "candlewake"
