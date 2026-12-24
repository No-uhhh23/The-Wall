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


## The top edge of a leaf, q 0 at the hinge and 1 where the two meet: together they make an arch.
static func _arch(q: float) -> float:
	return 1.72 + 0.56 * sqrt(1.0 - pow(1.0 - clampf(q, 0.0, 1.0), 2.2))


## A leaf in its own frame: hinge at the origin, reaching to the middle. Heavy boards below, turned
## bars above them so that whoever keeps the gate can see who is coming.
static func _draw_leaf(tm: TownMesh, s: float) -> void:
	var r := Joinery.dice(510 + int(s))
	var long := HALF - 0.012
	var rail := 1.34
	var at := func(q: float, y: float, z: float) -> Vector3: return Vector3(-s * long * q, y, z)
	# the frame: hinge stile, meeting stile, the bent head they carry
	Joinery.beam(tm, at.call(0.05, 0.06, 0.0), at.call(0.05, _arch(0.06) + 0.05, 0.0), 0.13, 0.085, "timber", 31, {"up": Vector3.BACK, "arris": 0.016, "rough": 0.005})
	Joinery.beam(tm, at.call(0.955, 0.07, 0.0), at.call(0.955, _arch(1.0) - 0.02, 0.0), 0.11, 0.085, "timber", 32, {"up": Vector3.BACK, "arris": 0.016, "rough": 0.005})
	var head := PackedVector3Array()
	for k in 12:
		var q := 0.02 + 0.97 * pow(k / 11.0, 1.4)
		head.append(at.call(q, _arch(q), 0.0))
	Joinery.sweep(tm, head, 0.085, 0.13, "timber", 33, {"arris": 0.016, "rough": 0.004})
	for y: float in [0.2, rail]:
		Joinery.beam(tm, at.call(0.02, y, -0.01), at.call(0.99, y + 0.006, -0.01), 0.075, 0.15, "timber", 60 + int(y * 10.0) + int(s), {"arris": 0.014, "rough": 0.005})
	# upright boards, no two alike
	var x := 0.12
	var k := 0
	while x < long - 0.1:
		var w := minf(r.randf_range(0.15, 0.22), long - 0.09 - x)
		if long - 0.09 - x - w < 0.09:
			w = long - 0.09 - x
		var c := -s * (x + w * 0.5)
		Joinery.beam(tm, Vector3(c, 0.09 + r.randf_range(-0.015, 0.015), 0.034), Vector3(c + r.randf_range(-0.004, 0.004), rail + 0.05, 0.034 + r.randf_range(-0.004, 0.004)),
			w - 0.007, 0.04, "timber_old", 40 + k * 3 + int(s), {"up": Vector3.BACK, "arris": 0.009, "rough": 0.003, "parts": 4})
		for y: float in [0.2, rail]:      # a rose-headed nail through every board
			tm.blob(Vector3(c + r.randf_range(-0.02, 0.02), y + r.randf_range(-0.02, 0.02), 0.058), Vector3(0.017, 0.017, 0.012), "iron", 6, 4)
			tm.blob(Vector3(c, y + r.randf_range(-0.02, 0.02), -0.052), Vector3(0.014, 0.014, 0.01), "iron", 6, 4)
		x += w
		k += 1
	# the bars, turned like the legs of a good chair
	for i in 6:
		var q := 0.17 + 0.13 * i
		var h := _arch(q) - rail - 0.06
		Joinery.turned(tm, at.call(q, rail + 0.05, 0.0), [Vector2(0.026, 0), Vector2(0.026, h * 0.1), Vector2(0.015, h * 0.14), Vector2(0.028, h * 0.3), Vector2(0.017, h * 0.46), Vector2(0.014, h * 0.5), Vector2(0.03, h * 0.53), Vector2(0.014, h * 0.57), Vector2(0.02, h * 0.8), Vector2(0.026, h)], 8, "wood_dark")
	Joinery.beam(tm, at.call(0.09, 0.3, -0.014), at.call(0.92, 1.24, -0.014), 0.12, 0.05, "timber", 70 + int(s), {"up": Vector3.BACK, "arris": 0.012, "rough": 0.005})
	# strap hinges, drawn out by a smith who had a good day: a long bar with a curl to each side and a leaf at its end
	for y: float in [0.2, rail]:
		for z: float in [-0.062, 0.066]:
			tm.tube([Vector3(s * 0.05, y, z), at.call(0.3, y, z), at.call(0.62, y, z), at.call(0.74, y, z)], [0.027, 0.023, 0.017, 0.012], "iron", 6)
			for up: float in [-1.0, 1.0]:
				tm.tube([at.call(0.3, y, z), at.call(0.42, y + up * 0.055, z), at.call(0.5, y + up * 0.13, z), at.call(0.47, y + up * 0.19, z), at.call(0.415, y + up * 0.165, z), at.call(0.43, y + up * 0.125, z)], [0.016, 0.015, 0.013, 0.011, 0.009, 0.006], "iron", 5)
			tm.blob(at.call(0.78, y, z), Vector3(0.075, 0.034, 0.011), "iron", 8, 4)
		tm.cyl(Vector3(s * 0.02, y - 0.09, -0.04), 0.03, 0.18, "iron", 8)
	# a ring to pull it by
	var ring := []
	for i in 13:
		ring.append(at.call(0.9, 1.0, -0.075) + Vector3(cos(TAU * i / 12.0) * 0.075, sin(TAU * i / 12.0) * 0.075 - 0.07, 0.0))
	tm.tube(ring, [0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011], "iron", 5)
	tm.blob(at.call(0.9, 1.0, -0.055), Vector3(0.045, 0.045, 0.016), "iron", 8, 4)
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
