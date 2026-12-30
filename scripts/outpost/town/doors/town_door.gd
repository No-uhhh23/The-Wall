@tool
class_name TownDoor
extends Node3D
## A doorway that opens and shuts: a carved frame and one or two leaves on
## their hinges (joinery and looks: door_designs.gd). Origin on the ground in
## the middle of the doorway at the wall's outer face, +Z to the street.
##
## The leaves swing away from whoever opens them, so they never sweep through
## anyone. A shut door is solid for the player only (LAYER): townspeople are let
## through by DoorKeeper, and if it is ever late they walk on and never get stuck.
## Saved with the town in its build cache, so everything it needs is exported.

const DoorMesh := preload("res://scripts/outpost/town/doors/door_mesh.gd")
const Designs := preload("res://scripts/outpost/town/doors/door_designs.gd")
const Keeper := preload("res://scripts/outpost/town/doors/door_keeper.gd")
## Physics layer 20. The player's mask gets it from DoorKeeper; nobody else's has it.
const LAYER := 1 << 19
const NEAR_LEAF := 34.0          # past this the leaf is a plain stand-in
const FAR_LEAF := 170.0
const OUTWARD := 88.0

## Half the clear width of the doorway.
@export var half := 0.82
## Where the leaves hang, behind the wall's outer face.
@export var hang := -0.31
## Hinges: [node name, side (-1 left, +1 right as seen from the street), degrees it opens inward, degrees outward]
@export var leaves: Array = []
@export var who := ""

signal moved(open: bool)

var is_open := false
var opened_by_player := false
var _refused: Callable
var _way := 1.0                  # +1 swung into the house, -1 out to the street
var _t := 0.0                    # 0 shut .. 1 open
var pusher: Node3D               # who is pushing it open: it keeps ahead of them, however fast they come
var _push_age := INF             # seconds since a push began; it gives slowly at first
var _hung: Array = []            # see hung()
var _pivots: Array[Node3D] = []
var _stop: CollisionShape3D
var _ajar: Array = []            # adopted leaves only: [Node3D, its open Transform3D, radians from open to shut]


## where: the doorway in the parent's space. o: outer (half width of the hole),
## top (its height), c, h (clear half width and height), back, front (depth of
## the frame), hang, pair, swing (most degrees inward), solids (Array of
## [Shape3D, Transform3D] in the parent's space the leaves must not open into),
## room (Rect2 on the floor they must stay inside).
static func make(parent: Node3D, node_name: String, where: Transform3D, look: Dictionary, o := {}) -> TownDoor:
	var d := TownDoor.new()
	d.name = node_name
	d.transform = where
	d.who = node_name
	d.half = o.get("c", 0.82)
	d.hang = o.get("hang", -0.31)
	var h: float = o.get("h", 2.62)
	var pair: bool = o.get("pair", look.pair)
	look.pair = pair
	var dice := hash(String(parent.name) + node_name)
	var fm := DoorMesh.new()
	fm.dice.seed = dice
	Designs.frame(fm, look, d.half, h, o.get("outer", 0.95), o.get("top", 2.75), o.get("back", -0.36), o.get("front", -0.03))
	var frame := _piece(fm, "Frame", 0.0, 110.0)
	frame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF      # it stands inside the wall
	d.add_child(frame)
	var sides: Array = [-1.0, 1.0] if pair else [-1.0]
	if not pair:
		# hung on whichever side lets it open widest
		var a := d._room_to_swing(where, -1.0, 2.0 * d.half, o)
		var b := d._room_to_swing(where, 1.0, 2.0 * d.half, o)
		if b > a or (b == a and dice % 2 == 0):
			sides = [1.0]
	for s: float in sides:
		var wide := d.half if pair else d.half * 2.0
		var x0 := -d.half if s < 0.0 or not pair else 0.0
		var x1 := d.half if s > 0.0 or not pair else 0.0
		var pivot := Node3D.new()
		pivot.name = "HingeL" if s < 0.0 else "HingeR"
		pivot.position = Vector3(s * d.half, 0, d.hang)
		for far: bool in [false, true]:
			var m := DoorMesh.new()
			m.dice.seed = dice + int(s) + 5
			Designs.leaf(m, look, d.half, h, x0, x1, s, far)
			var piece := _piece(m, "LeafFar" if far else "Leaf", NEAR_LEAF if far else 0.0, FAR_LEAF if far else NEAR_LEAF)
			piece.position.x = -s * d.half
			pivot.add_child(piece)
		d.add_child(pivot)
		d.leaves.append([String(pivot.name), s, d._room_to_swing(where, s, wide, o), OUTWARD])
	d._add_stop(h)
	parent.add_child(d)
	return d


## A doorway whose leaves were modelled elsewhere (Lily's), standing open as they
## came. turns: [Node3D with its hinge at its origin, degrees from open to shut,
## how many of those it is held short of (left out: it opens as far as it was modelled)].
## They only swing the one way they were hung. o: c, h, hang as in make().
static func adopt(parent: Node3D, node_name: String, where: Transform3D, turns: Array, o := {}) -> TownDoor:
	var d := TownDoor.new()
	d.name = node_name
	d.transform = where
	d.who = node_name
	d.half = o.get("c", 0.95)
	d.hang = o.get("hang", -0.31)
	for t: Array in turns:
		var held: float = signf(t[1]) * float(t[2]) if t.size() > 2 else 0.0
		var wide := (t[0] as Node3D).transform * Transform3D(Basis(Vector3.UP, deg_to_rad(held)), Vector3.ZERO)
		d._ajar.append([t[0], wide, deg_to_rad(float(t[1]) - held)])
	d._add_stop(o.get("h", 2.62))
	parent.add_child(d)
	d._pose()
	return d


static func _piece(m: DoorMesh, node_name: String, from: float, to: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = m.mesh()
	mi.visibility_range_begin = from
	mi.visibility_range_end = to
	return mi


func _add_stop(h: float) -> void:
	var body := StaticBody3D.new()
	body.name = "Stop"
	body.collision_layer = LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(half * 2.0, h, 0.08)
	cs.shape = box
	cs.position = Vector3(0, h * 0.5, hang + 0.03)
	body.add_child(cs)
	add_child(body)


## How far (degrees) a leaf can turn into the room before it meets something.
func _room_to_swing(where: Transform3D, side: float, wide: float, o: Dictionary) -> float:
	var most: float = o.get("swing", 155.0)      # past this its inner face would meet the wall
	var solids: Array = o.get("solids", [])
	var room: Rect2 = o.get("room", Rect2())
	var good := 0.0
	for a in range(5, int(most) + 1, 5):
		var dir := Vector3(-side * cos(deg_to_rad(a)), 0, -sin(deg_to_rad(a)))
		for t: float in [0.45, 0.7, 0.85, 1.0]:
			for y: float in [0.35, 0.9, 1.7]:
				var p := where * (Vector3(side * half, y, hang) + dir * wide * t)
				if room.has_area() and a > 20 and not room.has_point(Vector2(p.x, p.z)):
					return good
				for s: Array in solids:
					if s[0] is BoxShape3D:
						var q: Vector3 = ((s[1] as Transform3D).affine_inverse() * p).abs() - (s[0] as BoxShape3D).size * 0.5
						if maxf(q.x, maxf(q.y, q.z)) < 0.03:
							return good
		good = a
	return good


func _ready() -> void:
	set_process(false)
	for l: Array in leaves:
		var p := get_node_or_null(NodePath(String(l[0]))) as Node3D
		if p:
			_pivots.append(p)
	_stop = get_node_or_null("Stop/Shape") as CollisionShape3D
	if not Engine.is_editor_hint():
		Keeper.join(self)


## Somebody at `from` opens it: the leaves go the other way.
## `by`: they walk into it, so it starts under their hand and goes with them.
func open(from: Vector3, by_player := false, by: Node3D = null) -> void:
	if is_open:
		opened_by_player = opened_by_player or by_player
		return
	if _t < 0.02:
		_way = 1.0 if to_local(from).z > hang else -1.0
	_t = 1.0 - pow(1.0 - _swung(), 1.0 / 2.6)      # caught while shutting: on from where it is
	is_open = true
	opened_by_player = by_player
	pusher = by
	_push_age = 0.0 if by else INF
	if _stop:
		_stop.set_deferred("disabled", true)
	Keeper.sound(self, "open", -9.0 if by_player else -15.0)
	set_process(true)
	moved.emit(true)


func close(quiet := false) -> void:
	if not is_open:
		return
	_t = pow(_swung(), 1.0 / 1.5)
	is_open = false
	pusher = null
	if quiet:
		_t = 0.0
		_pose()
		_shut()
	else:
		set_process(true)
	moved.emit(false)


## Bolted from inside against the player: `refused` is called when they try it. No argument: free again.
func bar(refused := Callable()) -> void:
	_refused = refused


func barred() -> bool:
	return _refused.is_valid()


func refuse() -> void:
	if barred():
		Keeper.sound(self, "close", -6.0)
		_refused.call()


## Open, or still on its way shut.
func ajar() -> bool:
	return is_open or _t > 0.0


## How high the way through is: the frame, or the arch, hangs a little into it.
func headroom() -> float:
	return ((_stop.shape as BoxShape3D).size.y if _stop else 2.62) - 0.11


## Is this point in the way of a door that wants to shut?
func in_the_way(p: Vector3) -> bool:
	var q := to_local(p)
	return absf(q.x) < half + 0.35 and absf(q.z - hang) < 0.6 and absf(q.y) < 2.0


func _process(delta: float) -> void:
	var pace := 1.0
	if _push_age < 0.35:
		pace = lerpf(0.15, 1.0, smoothstep(0.0, 0.35, _push_age)) if opens_from(pusher) else 1.8
		_push_age += delta
	_t = move_toward(_t, 1.0 if is_open else 0.0, pace * delta / (0.85 if is_open else 0.7))
	if is_open and is_instance_valid(pusher):
		_t = maxf(_t, 1.0 - pow(1.0 - _clear_of(pusher.global_position), 1.0 / 2.6))
	_pose()
	if is_open and _t >= 1.0:
		set_process(false)
	elif not is_open and _t <= 0.0:
		Keeper.sound(self, "close", -8.0 if opened_by_player else -14.0)
		_shut()


func _shut() -> void:
	set_process(false)
	if _stop:
		_stop.set_deferred("disabled", false)


func _pose() -> void:
	# a push that runs out, and a swing that gathers before the latch
	var e := _swung()
	for i in _ajar.size():
		var a: Array = _ajar[i]
		var shut := 1.0 - clampf(e * 1.06 - 0.06 * i, 0.0, 1.0)
		(a[0] as Node3D).transform = (a[1] as Transform3D) * Transform3D(Basis(Vector3.UP, float(a[2]) * shut), Vector3.ZERO)
	for i in _pivots.size():
		var l: Array = leaves[i]
		var lag := clampf(e * 1.06 - 0.06 * i, 0.0, 1.0)      # the second of a pair follows
		var deg: float = float(l[2]) if _way > 0.0 else -float(l[3])
		_pivots[i].rotation.y = deg_to_rad(-float(l[1]) * deg * lag)


## How far round it is, 0..1.
func _swung() -> float:
	return 1.0 - pow(1.0 - _t, 2.6) if is_open else pow(_t, 1.5)


## Its leaves in the door's own space: [side of the hinge, width, degrees it opens inward,
## outward; 0: it does not go that way], whoever made them.
func hung() -> Array:
	if _hung.is_empty():
		for l: Array in leaves:
			_hung.append([float(l[1]), half * (2.0 if leaves.size() == 1 else 1.0), float(l[2]), float(l[3])])
		for a: Array in _ajar:
			var s := signf(to_local((a[0] as Node3D).global_position).x)
			var inward := s * sin(-float(a[2]) * 0.5) < 0.0
			var deg := absf(rad_to_deg(float(a[2])))
			_hung.append([s, half * (2.0 if _ajar.size() == 1 else 1.0), deg if inward else 0.0, 0.0 if inward else deg])
	return _hung


## Does it swing away from them? Leaves modelled elsewhere go one way only.
func opens_from(them: Node3D) -> bool:
	if not is_instance_valid(them) or hung().is_empty():
		return false
	return float(hung()[0][2 if to_local(them.global_position).z > hang else 3]) > 0.0


func _angle(i: int) -> float:
	var l: Array = hung()[i]
	var way := _way if _ajar.is_empty() else (1.0 if float(l[2]) > 0.0 else -1.0)
	return deg_to_rad(float(l[2 if way > 0.0 else 3])) * clampf(_swung() * 1.06 - 0.06 * i, 0.0, 1.0)


## How far round (0..1) it must be to stay an arm's bend ahead of someone at p.
func _clear_of(p: Vector3) -> float:
	const ARM := 0.5
	var q := to_local(p)
	var way := _way if _ajar.is_empty() else (1.0 if float(hung()[0][2]) > 0.0 else -1.0)
	var deep := (hang - q.z) * way
	if deep < -ARM * 1.5 or deep > 2.0 or absf(q.x) > half + 0.3 or absf(q.y) > 2.0:
		return 0.0
	var e := 0.0
	for i in hung().size():
		var l: Array = _hung[i]
		var most := float(l[2 if way > 0.0 else 3])
		if most <= 0.0:
			continue
		var along := maxf(half - float(l[0]) * q.x, 0.05)
		var need := rad_to_deg(atan2(deep, along) + asin(minf(ARM / Vector2(deep, along).length(), 1.0)))
		e = maxf(e, (clampf(minf(need, 95.0) / most, 0.0, 1.0) + 0.06 * i) / 1.06 if need > 0.0 else 0.0)
	return minf(e, 0.99)


## The spot on leaf i, `along` metres from its hinge and `up` from the sill, on the side of
## whoever pushes (side: +1 from the street): [where, which way it faces], in the world.
func spot(i: int, along: float, up: float, side: float) -> Array:
	var s := float(hung()[i][0])
	var a := _angle(i)
	var way := _way if _ajar.is_empty() else (1.0 if float(_hung[i][2]) > 0.0 else -1.0)
	var tip := Vector3(-s * cos(a), 0, -way * sin(a))
	var out := Vector3(-s * sin(a) * way * side, 0, cos(a) * side)
	return [to_global(Vector3(s * half, up, hang) + tip * along + out * 0.045), (global_basis * out).normalized()]
