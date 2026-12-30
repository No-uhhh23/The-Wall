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
func open(from: Vector3, by_player := false) -> void:
	if is_open:
		opened_by_player = opened_by_player or by_player
		return
	if _t < 0.02:
		_way = 1.0 if to_local(from).z > hang else -1.0
	is_open = true
	opened_by_player = by_player
	if _stop:
		_stop.set_deferred("disabled", true)
	Keeper.sound(self, "open", -9.0 if by_player else -15.0)
	set_process(true)
	moved.emit(true)


func close(quiet := false) -> void:
	if not is_open:
		return
	is_open = false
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
	_t = move_toward(_t, 1.0 if is_open else 0.0, delta / (0.85 if is_open else 0.7))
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
	var e := 1.0 - pow(1.0 - _t, 2.6) if is_open else pow(_t, 1.5)
	for i in _ajar.size():
		var a: Array = _ajar[i]
		var shut := 1.0 - clampf(e * 1.06 - 0.06 * i, 0.0, 1.0)
		(a[0] as Node3D).transform = (a[1] as Transform3D) * Transform3D(Basis(Vector3.UP, float(a[2]) * shut), Vector3.ZERO)
	for i in _pivots.size():
		var l: Array = leaves[i]
		var lag := clampf(e * 1.06 - 0.06 * i, 0.0, 1.0)      # the second of a pair follows
		var deg: float = float(l[2]) if _way > 0.0 else -float(l[3])
		_pivots[i].rotation.y = deg_to_rad(-float(l[1]) * deg * lag)
