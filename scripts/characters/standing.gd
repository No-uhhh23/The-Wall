class_name Standing
extends RefCounted
## Where a body fits: asked by everything that sets the player down somewhere
## (Veilstep, Charge, Wingbeat, WayBack).

const HIGHEST := 1.35      # looked for from this far over the feet down: never up on an awning or a sill
const LOWEST := 12.0


## Feet on the ground under `p`, with room for the whole body, or INF. `ignore`: bodies that don't count.
static func ground(body: CollisionObject3D, p: Vector3, ignore: Array[RID] = [], lowest := LOWEST, steepest := 0.6) -> Vector3:
	var space := body.get_world_3d().direct_space_state
	var ray := PhysicsRayQueryParameters3D.create(p + Vector3.UP * HIGHEST, p + Vector3.DOWN * lowest, body.collision_mask, ignore + [body.get_rid()])
	ray.hit_from_inside = true
	var hit := space.intersect_ray(ray)
	if hit.is_empty() or hit.normal.y < steepest:      # nothing, too steep, or the look began inside something
		return Vector3.INF
	return rest(body, hit.position, ignore)


## The body let down onto `at` from a little above, so that steps and slopes lift it just as
## far as they must. INF: no room.
static func rest(body: CollisionObject3D, at: Vector3, ignore: Array[RID] = []) -> Vector3:
	var space := body.get_world_3d().direct_space_state
	var q := _shape(body, ignore)
	for lift: float in [0.6, 0.3]:       # the lower one under a low lintel
		q.transform.origin = at + _node(body).position + Vector3.UP * lift
		q.motion = Vector3.ZERO
		if not space.intersect_shape(q, 1).is_empty():
			continue
		q.motion = Vector3.DOWN * lift
		return at + Vector3.UP * lift * (1.0 - space.cast_motion(q)[0])
	return Vector3.INF


static func fits(body: CollisionObject3D, at: Vector3, ignore: Array[RID] = []) -> bool:
	var q := _shape(body, ignore)
	q.transform.origin = at + _node(body).position
	return body.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()


## Something solid that isn't a person or a creature reaches well into the body.
static func is_inside(body: CollisionObject3D) -> bool:
	var q := _shape(body, [])
	var slim := CapsuleShape3D.new()
	slim.radius = 0.28
	slim.height = 1.4
	q.shape = slim
	q.transform.origin = body.global_position + Vector3.UP
	return body.get_world_3d().direct_space_state.intersect_shape(q, 8).any(func(h: Dictionary) -> bool:
		return not h.collider is CharacterBody3D)


static func _shape(body: CollisionObject3D, ignore: Array[RID]) -> PhysicsShapeQueryParameters3D:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _node(body).shape
	q.collision_mask = body.collision_mask
	q.exclude = ignore + [body.get_rid()]
	return q


static func _node(body: CollisionObject3D) -> CollisionShape3D:
	return body.get_node("Shape" if body is Mob else "CollisionShape3D")
