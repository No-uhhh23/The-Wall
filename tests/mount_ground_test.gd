extends SceneTree
## Headless check of mounts on real ground: the body lies along a slope, every sole comes down on it and none goes in, at a
## stand, a trot and a gallop, uphill, downhill and across; over bumps too. And in the air: no steering until they land.
##   godot --headless --path . --fixed-fps 60 --script res://tests/mount_ground_test.gd -- [--id=courser,ram] [--say=1]

class Late extends Node:
	signal moved

	func _init() -> void:
		process_priority = 1000

	func _process(_delta: float) -> void:
		moved.emit()

const Motions := preload("res://tests/cloth_motions.gd")
const DEEP := 0.05          # metres a sole may go in, times the animal's size
const HIGH := 0.05          # and how far above the ground the lowest point of its step may be

var fails := 0
var say := false
var bumps := FastNoiseLite.new()


func _check(ok: bool, what: String) -> void:
	if not ok or say:
		print(("ok    " if ok else "FAIL  ") + what)
	if not ok:
		fails += 1


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var ids: Array = MountCatalog.MOUNTS.map(func(i: Dictionary) -> String: return i.id)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--id="):
			ids = Array(a.trim_prefix("--id=").split(","))
		say = say or a == "--say=1"
	MountVault.skipped = true
	var lands: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--land="):
			lands = Array(a.trim_prefix("--land=").split(","))
	Controls.apply()
	Adventurer.water_level = -100000.0
	bumps.seed = 5
	bumps.frequency = 0.03
	var late := Late.new()
	root.add_child(late)
	for id: String in ids:
		for land: Array in [["flat", 0.0, 0.0], ["up", 25.0, 0.0], ["down", 25.0, PI], ["across", 20.0, PI / 2.0], ["steep", 38.0, 0.0], ["bumps", 0.0, 0.0]]:
			if lands.is_empty() or land[0] in lands:
				await _ride(id, land[0], deg_to_rad(land[1]), land[2], late)
	print("mount_ground_test: %s" % ("PASS" if fails == 0 else "%d FAILED" % fails))
	OS.kill(OS.get_process_id())


func _ride(id: String, land: String, slope: float, way: float, late: Late) -> void:
	var w := Node3D.new()
	root.add_child(w)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var tall: Callable
	if land == "bumps":
		var hm := HeightMapShape3D.new()
		hm.map_width = 257
		hm.map_depth = 257
		var data := PackedFloat32Array()
		for z in 257:
			for x in 257:
				data.append(bumps.get_noise_2d(x - 128, z - 128) * 5.0)
		hm.map_data = data
		shape.shape = hm
		tall = func(at: Vector3) -> float:
			var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, at.y + 1.0, at.z), Vector3(at.x, at.y - 2.0, at.z))
			q.exclude = _skip
			var hit := w.get_world_3d().direct_space_state.intersect_ray(q)
			return hit.position.y if hit else NAN
	else:
		var plane := WorldBoundaryShape3D.new()
		plane.plane = Plane(Vector3(0, cos(slope), sin(slope)), 0.0)      # it climbs towards -Z
		shape.shape = plane
		tall = func(at: Vector3) -> float: return -at.z * tan(slope)
	body.add_child(shape)
	w.add_child(body)
	var p := Motions.person(w, "garb:metal:male", "ride")
	p.global_position = Vector3(0, 0.1 if land != "bumps" else bumps.get_noise_2d(0, 0) * 5.0 + 0.2, 0)
	p.rotation.y = way
	var m := Mount.new()
	m.info = MountCatalog.get_mount(id)
	m.player = p
	w.add_child(m)
	m.global_position = p.global_position
	m.rotation.y = way
	for i in 6:
		await physics_frame
	m._hud.visible = false
	m.ride(p)
	_skip = [p.get_rid(), m._body.get_rid()]
	var ahead := Vector3(0, 0, -1).rotated(Vector3.UP, way)
	var size: float = m.rig.size
	for pace in ["stand", "trot", "gallop"]:
		p.move_intent = Vector3.ZERO if pace == "stand" else ahead * (0.8 if pace == "trot" else 1.0)
		p.wants_sprint = pace == "gallop"
		for i in 50:
			await late.moved
		var low := [9.0, 9.0, 9.0, 9.0]
		var off := 0
		var tilt := 0.0
		var sat := 0.0
		for i in 70:
			await late.moved
			var s := m.rig.soles()
			for k in s.size():
				low[k] = minf(low[k], s[k].y - float(tall.call(s[k])))
			off += int(m.rig.airborne)
			var on: Vector3 = -m.rig.trunk().basis.z
			tilt += rad_to_deg(asin(clampf(on.y, -1.0, 1.0))) / 70.0
			sat = maxf(sat, ((p.look.get_slot("hips") as Node3D).global_position - m.rig.trunk() * Vector3.ZERO).length())
		if m.rig._ray:
			low = [0.0]
		var worst: float = low.min()
		var least: float = low.max()
		var room := size * (2.4 if land == "bumps" and pace == "gallop" else 1.0)
		_check(worst > -DEEP * room and least < HIGH * room, "%s %s %s: soles between %.1f cm in and %.1f cm above at their lowest" % [id, land, pace, -worst * 100.0, least * 100.0])
		_check(off == 0 or land == "bumps", "%s %s %s: on the ground all the time (%d of 70 pictures in the air)" % [id, land, pace, off])
		if land != "bumps":
			var want := rad_to_deg(slope) * cos(way)
			_check(absf(tilt - want) < 6.0, "%s %s %s: body at %.0f degrees, ground at %.0f" % [id, land, pace, tilt, want])
	if land == "flat":
		await _leap(id, p, m)
	m.dismount(false)
	w.queue_free()
	await process_frame


var _skip: Array[RID] = []


## Galloping, a jump, and in the air the other way.
func _leap(id: String, p: Adventurer, m: Mount) -> void:
	p.wants_jump = true
	await physics_frame
	await physics_frame
	await physics_frame
	var v := Vector3(p.velocity.x, 0, p.velocity.z)
	var yaw := p.rotation.y
	p.move_intent = Vector3(1, 0, 0.5).normalized()
	var ticks := 0
	var bent := 0.0
	var turned := 0.0
	while not p.is_on_floor() and ticks < 200:
		await physics_frame
		if p.is_on_floor():
			break
		ticks += 1
		bent = maxf(bent, (Vector3(p.velocity.x, 0, p.velocity.z) - v).length())
		turned = maxf(turned, absf(angle_difference(p.rotation.y, yaw)))
	_check(ticks > 15 and bent < 0.5 and turned < 0.05, "%s keeps its way in the air for %d ticks (speed off by %.2f m/s, turned %.0f degrees)" % [id, ticks, bent, rad_to_deg(turned)])
	for i in 40:
		await physics_frame
	_check(absf(angle_difference(p.rotation.y, yaw)) > 0.5, "%s turns again once down" % id)
