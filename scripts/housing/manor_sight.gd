extends Node
## Draws only those of the manor's rooms that can be seen from where the camera is: the one it is in, and those
## one looks into through two open doorways in line. From outside the panes let nothing through, so only the
## doors show any of it. The shell, the hall and the landing are always there.

const DOWN := ["west", "east", "northwest", "northeast"]
const UPPER := ["up_west", "up_north", "up_east"]
const WELL := Rect2(-3.6, 1.2, 4.2, 6.9)      # where one looks up or down the stairs
const HALF := 0.9             # of a doorway, with some to spare

var house                     # manor_house.gd
var parts := {}               # room -> its furniture, Node3D
var _doors := {}              # room -> [one side, other side] of its doorway


func setup(p_house) -> void:
	house = p_house
	name = "Sight"
	for w: Array in house.WALLS + house.WALLS_UP:
		if w[4] > 0.0:
			var along := ((w[3] as Vector2) - (w[2] as Vector2)).normalized()
			var m: Vector2 = (w[2] as Vector2) + along * float(w[4])
			for r: String in [w[0], w[1]]:
				if r in DOWN or r in UPPER:
					_doors[r] = [m - along * HALF, m + along * HALF]


func _process(_d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam:
		look_from(cam.global_position)


func look_from(at: Vector3) -> void:
	var home := get_parent() as Node3D
	var p := home.to_local(at)
	var yard := home.get_node_or_null("MeshYard") as Node3D
	if yard:
		yard.visible = _outdoors(p)
	for r: String in parts:
		var show := sees(p, r)
		for n: Node3D in [parts[r], home.get_node_or_null("Shown_" + r)]:
			if n and n.visible != show and (n == parts[r] or n.has_meta("ready")):
				n.visible = show


## The balcony and the terrace, from anywhere but the rooms that have no door to them.
func _outdoors(p: Vector3) -> bool:
	for r: String in parts:
		if r != house.back and (house.CELLS[r] as Rect2).grow(-0.2).has_point(Vector2(p.x, p.z)) and absf(p.y - (5.4 if r in UPPER else 1.8)) < 1.7:
			return false
	return true


## Can anything of room r be seen from p (the house's frame)?
func sees(p: Vector3, r: String) -> bool:
	var q := Vector2(p.x, p.z)
	var up := r in UPPER
	var here := ""
	if p.y < 7.5:
		for k: String in (["landing"] + UPPER if p.y > 3.6 and house.upper else house.have):
			if (house.CELLS[k] as Rect2).grow(0.2).has_point(q) and (here == "" or k == r):
				here = k
	if here == r:
		return true
	if here in ["hall", "landing"]:
		if house.upper and WELL.has_point(q):
			return p.y > 2.4 if up else p.y < 5.0
		return up == (here == "landing")
	if here != "":      # from another room: through its door and then through this one's
		return up == (here in UPPER) and _in_line(q, _doors[here], _doors[r])
	# from outside, through the front door, the balcony's or the back door
	if up != (p.y > 3.4) or absf(p.z) > 26.0:
		return false
	if p.z > 0.0:
		return _in_line(q, [Vector2(-1.1, 8), Vector2(1.1, 8)], _doors[r])
	var out: Vector2 = house._back_door() if house.back != "" else Vector2.INF
	return house.back != "" and p.z < -7.5 and not up and (r == house.back or _in_line(q, [out - Vector2(1.1, 0), out + Vector2(1.1, 0)], _doors[house.back]))


## Is there a line from q that goes through both openings?
static func _in_line(q: Vector2, a: Array, b: Array) -> bool:
	var mid := ((a[0] as Vector2) + (a[1] as Vector2)) * 0.5 - q
	if mid.length() < 1.0:
		return true
	var a0 := mid.angle_to((a[0] as Vector2) - q)
	var a1 := mid.angle_to((a[1] as Vector2) - q)
	var b0 := mid.angle_to((b[0] as Vector2) - q)
	var b1 := mid.angle_to((b[1] as Vector2) - q)
	return absf(b0 - b1) < PI and minf(a0, a1) < maxf(b0, b1) and minf(b0, b1) < maxf(a0, a1)
