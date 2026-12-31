class_name AimedAt
extends RefCounted
## What E means when several things are in reach: the one the player looks at (the middle of the picture), not the
## nearest. Whoever offers something in the world asks here, so a door, a chest, a mount and a keeper behind a
## counter are all weighed the same way.
##   cost(player, at)      how far from the middle of the view it is, smaller is better
##   first(self, cost)     among everything others offer right now: is mine the one?

const TALL := 1.6            # people and most things: any height up to this will do
const NEARER := 0.03         # radians a metre: of two in line, the one in front
const HOLD := 0.07           # the one offered now keeps the prompt until another is this much better: no flicker
const FRESH := 12            # frames an offer stands without being repeated

static var _offers := {}     # instance id -> [cost, frame]
static var _winner := 0


static func cost(player: Node3D, at: Vector3, tall := TALL) -> float:
	var cam := player.get_viewport().get_camera_3d()
	var eye := cam.get_camera_transform() if cam else Transform3D(player.global_basis, player.global_position + Vector3(0, 1.5, 0))
	var to := at - eye.origin
	var flat := maxf(Vector2(to.x, to.z).length(), 0.1)
	var ahead := -eye.basis.z
	var aside := Vector2(ahead.x, ahead.z).angle_to(Vector2(to.x, to.z)) if absf(ahead.y) < 0.99 else 0.0
	var tilt := asin(clampf(ahead.y, -1.0, 1.0))
	var above := maxf(atan2(to.y, flat) - tilt, 0.0) + maxf(tilt - atan2(to.y + tall, flat), 0.0)
	return Vector2(aside, above * 0.5).length() + NEARER * player.global_position.distance_to(at)


## Say every frame or so what you offer (INF: nothing). True when nobody offers anything the player looks at more.
static func first(from: Object, how_far: float) -> bool:
	var me := from.get_instance_id()
	var now := Engine.get_process_frames()
	if how_far == INF:
		_offers.erase(me)
		return false
	_offers[me] = [how_far, now]
	var best := me
	var least := how_far - (HOLD if _winner == me else 0.0)
	for id: int in _offers.keys():
		if now - int(_offers[id][1]) > FRESH or not is_instance_id_valid(id):
			_offers.erase(id)
			continue
		var c := float(_offers[id][0]) - (HOLD if _winner == id else 0.0)
		if c < least:
			least = c
			best = id
	_winner = best
	return best == me
