extends Node
## Now and then, on a quiet stretch beyond the Wall, a Filch (filch.gd) comes to see
## what you carry. One at a time, never in a fight, near a gate, a town or a lair,
## and never while you fly. The clock only runs while things are quiet.

const FIRST := Vector2(150.0, 280.0)
const AFTER := Vector2(400.0, 700.0)
const TICK := 2.0
const FROM := Vector2(52.0, 66.0)        # metres: out of the corner of your eye
const LAIR := 150.0

const Filch := preload("res://scripts/mobs/filch.gd")

var spawner: MobSpawner
var out: Mob                             # the one that is about
var _wait := 0.0
var _t := 0.0


static func attach(beyond: Node3D, mobs: MobSpawner) -> Node:
	if "--no-filch" in OS.get_cmdline_user_args():
		return null
	var v: Node = load("res://scripts/mobs/filch_visits.gd").new()
	v.name = "FilchVisits"
	v.spawner = mobs
	v._wait = randf_range(FIRST.x, FIRST.y)
	beyond.add_child(v)
	return v


func _ready() -> void:
	set_process(false)
	var timer := Timer.new()
	timer.wait_time = TICK
	timer.autostart = true
	timer.timeout.connect(_tick)
	add_child(timer)


func _tick() -> void:
	if is_instance_valid(out) or not is_instance_valid(spawner) or not is_instance_valid(spawner.player):
		return
	if not quiet():
		return
	_wait -= TICK
	if _wait <= 0.0:
		_wait = randf_range(AFTER.x, AFTER.y) if come() else 10.0


func quiet() -> bool:
	var p := spawner.player
	if Combat.is_dead(p) or p.get("in_safe_zone") == true or p.get("swimming") == true:
		return false
	var c := Combat.combatant_of(p)
	if c and c.in_combat():
		return false
	var ride: Variant = p.get("mount")
	return not (ride is Mount and (ride as Mount).flying)


## Brings one. False: no good ground for it here.
func come() -> bool:
	var p := spawner.player
	var here := Vector2(p.global_position.x, p.global_position.z)
	for l: Vector3 in spawner._lairs.values():
		if here.distance_to(Vector2(l.x, l.z)) < LAIR:
			return false
	if not spawner._spot_ok(here):
		return false
	var fwd := -p.global_basis.z
	var way := Vector2(fwd.x, fwd.z).normalized()
	for i in 10:
		var xz := here + way.rotated(randf_range(-1.2, 1.2)) * randf_range(FROM.x, FROM.y)
		if not BeyondWorldGen.inside(xz.x, xz.y, 60.0) or not spawner._spot_ok(xz):
			continue
		var at := Vector3(xz.x, spawner.gen.height_at(xz.x, xz.y) + 0.2, xz.y)
		if absf(at.y - p.global_position.y) > 14.0 or not Mob.Ways.clear_walk(at, p.global_position):
			continue
		out = Mob.create(&"filch", spawner.level_at(xz))
		out.ground_height = spawner.gen.height_at
		out.position = at
		out.home = at
		Filch.hang(out, p)
		spawner.let_in(out)
		return true
	return false
