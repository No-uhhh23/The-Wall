@tool
class_name ClimbGate
extends Node3D
## The gate at the top of the climb. Two boarded leaves with a bar across them,
## between stone piers, so the gap in the cliff wall never reads as a way off
## the edge. It is always shut and barred, except while somebody climbs up in
## the intro (IntroDirector: open_now(), then shut_behind()).
##
## Origin on the ground in the middle of the gateway, +Z out over the drop.
## Saved with the town in its build cache: it finds its parts by name.

const Joinery := preload("res://scripts/outpost/town/joinery.gd")
const Keeper := preload("res://scripts/outpost/town/doors/door_keeper.gd")
const HALF := 1.42               # half the clear width
const WIDE := deg_to_rad(97.0)   # how far the leaves swing into the town
const BAR_Y := 0.86
const CLEAR := 1.9               # everybody is this far inside before it shuts

var who := "ClimbGate"           # DoorKeeper.sound() picks its creak by this
var is_open := false
var _t := 0.0                    # 0 shut .. 1 open
var _left: Node3D
var _right: Node3D
var _bar: Node3D
var _stop: CollisionShape3D
var _wait_for: Array = []


static func make(parent: Node3D, at: Vector3) -> ClimbGate:
	var g := ClimbGate.new()
	g.name = "ClimbGate"
	g.position = at
	for s: float in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.name = "HingeL" if s < 0.0 else "HingeR"
		pivot.position = Vector3(s * HALF, 0, 0)
		var tm := TownMesh.new()
		tm.one_shadow = true
		_draw_leaf(tm, s)
		tm.commit(pivot, "Leaf")
		g.add_child(pivot)
	var bar := Node3D.new()
	bar.name = "Bar"
	var bm := TownMesh.new()
	Joinery.beam(bm, Vector3(-HALF - 0.02, 0, 0), Vector3(HALF + 0.02, 0.012, 0), 0.085, 0.125, "timber", 77, {"arris": 0.02, "rough": 0.006, "bow": Vector3(0, -0.012, 0)})
	bm.commit(bar, "Beam")
	g.add_child(bar)
	bar.transform = _bar_place(0.0)
	# solid to above anybody's jump, for everyone: the leaves themselves are not
	var body := StaticBody3D.new()
	body.name = "Stop"
	var cs := CollisionShape3D.new()
	cs.name = "Shape"
	var box := BoxShape3D.new()
	box.size = Vector3(HALF * 2.0 + 0.1, 3.0, 0.24)
	cs.shape = box
	cs.position = Vector3(0, 1.4, 0)
	body.add_child(cs)
	g.add_child(body)
	parent.add_child(g)
	return g


## A leaf in its own frame: hinge at the origin, reaching to the middle.
static func _draw_leaf(tm: TownMesh, s: float) -> void:
	var r := Joinery.dice(510 + int(s))
	var long := HALF - 0.012
	# upright boards, no two alike, their tops falling away to the middle
	var x := 0.03
	var k := 0
	while x < long - 0.02:
		var w := minf(r.randf_range(0.135, 0.19), long - x)
		if long - x - w < 0.09:
			w = long - x
		var q := (x + w * 0.5) / long
		var top := 1.52 - 0.2 * q * q + r.randf_range(-0.022, 0.022)
		var c := -s * (x + w * 0.5)
		Joinery.beam(tm, Vector3(c, 0.09 + r.randf_range(-0.015, 0.015), 0.024), Vector3(c + r.randf_range(-0.004, 0.004), top, 0.024 + r.randf_range(-0.004, 0.004)),
			w - 0.007, 0.034, "timber_old", 40 + k * 3 + int(s), {"up": Vector3.BACK, "arris": 0.008, "rough": 0.003, "parts": 4})
		x += w
		k += 1
	# ledges and a brace on the town side
	for y: float in [0.32, 1.17]:
		Joinery.beam(tm, Vector3(-s * 0.02, y, -0.018), Vector3(-s * (long - 0.02), y + 0.006, -0.018), 0.05, 0.13, "timber", 60 + int(y * 10.0) + int(s), {"arris": 0.012, "rough": 0.004})
		# the strap hinge, hammered out to a point, with its nails
		tm.tube([Vector3(s * 0.05, y, -0.05), Vector3(-s * 0.4, y, -0.05), Vector3(-s * 0.86, y, -0.048)], [0.021, 0.017, 0.004], "iron", 6)
		tm.cyl(Vector3(s * 0.02, y - 0.075, -0.04), 0.024, 0.15, "iron", 8)
		for n in 4:
			tm.blob(Vector3(-s * (0.12 + n * 0.19), y, -0.066), Vector3(0.015, 0.015, 0.011), "iron", 6, 4)
	Joinery.beam(tm, Vector3(-s * 0.09, 0.39, -0.016), Vector3(-s * (long - 0.14), 1.1, -0.016), 0.1, 0.044, "timber", 70 + int(s), {"up": Vector3.BACK, "arris": 0.01, "rough": 0.004})
	# iron cleat the bar drops into
	var cx := -s * long * 0.56
	tm.tube([Vector3(cx, BAR_Y + 0.12, -0.17), Vector3(cx, BAR_Y - 0.075, -0.17), Vector3(cx, BAR_Y - 0.09, -0.02), Vector3(cx, BAR_Y - 0.02, -0.0)], [0.014, 0.016, 0.016, 0.014], "iron", 6)


## Lying in its cleats, or leaning on the pier beside the open leaf.
static func _bar_place(t: float) -> Transform3D:
	if t <= 0.0:
		return Transform3D(Basis(), Vector3(0, BAR_Y, -0.1))
	var up := Vector3(0.12, 0.945, 0.3).normalized()
	var side := up.cross(Vector3.BACK).normalized()
	return Transform3D(Basis(up, side.cross(up), side), Vector3(1.76, 0.0, -1.0) + up * (HALF + 0.02))


func _ready() -> void:
	set_process(false)
	_left = get_node_or_null("HingeL")
	_right = get_node_or_null("HingeR")
	_bar = get_node_or_null("Bar")
	_stop = get_node_or_null("Stop/Shape")


static func of(tree: SceneTree) -> ClimbGate:
	return tree.root.find_child("ClimbGate", true, false) as ClimbGate


## Stands open at once: a climber is on the way up.
func open_now() -> void:
	is_open = true
	_t = 1.0
	_pose()
	_stop.set_deferred("disabled", true)
	_bar.transform = _bar_place(1.0)


## Shuts and is barred as soon as all of `whom` are well inside.
func shut_behind(whom: Array) -> void:
	if is_open:
		_wait_for = whom
		set_process(true)


func _process(delta: float) -> void:
	if is_open:
		for n: Variant in _wait_for:
			if is_instance_valid(n) and to_local((n as Node3D).global_position).z > -CLEAR:
				return
		is_open = false
		_wait_for = []
		_stop.set_deferred("disabled", false)
	_t = move_toward(_t, 0.0, delta / 1.5)
	_pose()
	if _t <= 0.0:
		_bar.transform = _bar_place(0.0)
		Keeper.sound(self, "close", -6.0)
		set_process(false)


func _pose() -> void:
	var a := WIDE * smoothstep(0.0, 1.0, _t)
	_left.rotation.y = a
	_right.rotation.y = -a
