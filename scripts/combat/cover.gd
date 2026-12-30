class_name Cover
extends RefCounted
## What stands in the way of a harm: the same rule for the hero's powers and for creatures.

const SHOULDER := 0.24     # m from the middle


## Whether rock, wall or a thick trunk stands between a harm that starts at `from` and `t`: only when
## the head and both shoulders are behind it. People and creatures cover nobody. Asked about somebody
## who would be hit, so it costs one ray where nothing is in the way.
static func hides(t: Node3D, from: Vector3, by: CollisionObject3D) -> bool:
	var space := by.get_world_3d().direct_space_state
	var to := t.global_position - from
	var side := Vector3(to.x, 0, to.z).normalized().cross(Vector3.UP) * SHOULDER
	var tall := head_height(t)
	var skip: Array[RID] = [by.get_rid()]
	if t is CollisionObject3D:
		skip.append((t as CollisionObject3D).get_rid())
	for part: Vector3 in [Vector3(0, tall, 0), side + Vector3(0, tall * 0.7, 0), Vector3(0, tall * 0.7, 0) - side]:
		var q := PhysicsRayQueryParameters3D.create(from, t.global_position + part, 1, skip)
		q.hit_back_faces = false
		var hit := space.intersect_ray(q)
		while hit and is_alive(hit.collider) and skip.size() < 12:
			skip.append(hit.rid)
			q.exclude = skip
			hit = space.intersect_ray(q)
		if hit.is_empty() or is_alive(hit.collider):
			return false
	return true


static func head_height(t: Node3D) -> float:
	return 1.6 if not t is Mob else (t as Mob).collision_size().y * 0.9


static func is_alive(c: Object) -> bool:      # null: rocks and trees that are bodies without a node
	return c != null and (c is CharacterBody3D or c.is_in_group("damageable"))
