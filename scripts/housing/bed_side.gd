class_name BedSide
extends RefCounted
## Whether somebody means a bed: right beside it, and looking at it. Every "Sleep" prompt asks here, so
## nobody lies down on the way to the door.

const NOWHERE := Vector3(0, -999, 0)
const REACH := 0.8       # metres between you and the edge of the bed
const WIDER := 0.2       # the view goes over the shoulder: a glance past the edge still counts
const SINGLE := Vector2(0.5, 1.05)      # half of TownFurniture.bed
const WIDE := Vector2(0.75, 1.05)


## Where the look of `who` meets the bed (at their feet's height, for add_interaction), or NOWHERE.
## bed: its middle, head and foot along Z. half: half its width and length.
static func meets(who: Node3D, bed: Transform3D, half: Vector2) -> Vector3:
	var me := bed.affine_inverse() * who.global_position
	if absf(me.y) > 1.3:
		return NOWHERE
	var at := Vector2(me.x, me.z)
	if at.distance_to(at.clamp(-half, half)) > REACH:
		return NOWHERE
	var l := bed.basis.inverse() * look(who)
	var way := Vector2(l.x, l.z).normalized()
	if absf(at.x) < half.x and absf(at.y) < half.y:
		return who.global_position      # standing on it
	for k in range(1, 16):
		var p := at + way * 0.1 * k
		if at.distance_to(at.clamp(-half, half)) > p.distance_to(p.clamp(-half, half)) and Rect2(-half, half * 2.0).grow(WIDER).has_point(p):
			return bed * Vector3(p.x, me.y, p.y)
	return NOWHERE


## Which way the player's view goes, level.
static func look(who: Node3D) -> Vector3:
	var c := who.get_node_or_null("PlayerController")
	return Basis(Vector3.UP, c._yaw) * Vector3.FORWARD if c else -who.global_basis.z


## Is `who` turned towards this point (within about 50 degrees)?
static func towards(who: Node3D, at: Vector3) -> bool:
	var to := (at - who.global_position) * Vector3(1, 0, 1)
	return to.length() < 0.2 or look(who).dot(to.normalized()) > 0.64
