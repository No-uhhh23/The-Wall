extends RefCounted
## Lily's house, made whimsical (Noah: "it should scream whimsy and fairy, with
## paintings and art"): strings of fairy lights under the beams, her own
## paintings in painted frames (art/shaders/whimsy_painting.gdshader), flower
## garlands, glowing mushrooms, butterflies, a moon-and-stars mobile, a canopy
## over her bed, hanging plants, crystals in the windows and a tiny fairy door.
## Built in the shop's own space (origin mid-floor, +Z out of the front door;
## same frame as TownBuilding), y measured from the shop's floor.

const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const PAINTING := preload("res://art/shaders/whimsy_painting.gdshader")

# the Apothecary's numbers (town_builder.gd spec; TownBuilding.T, STAIR_RUN)
const HW := 4.75
const HD := 4.0
const T := 0.35
const H1 := 3.8
const HU := 2.9
const JETTY := 0.45
const UP := H1 + 0.15
const BULBS := ["lantern", "lantern_rose", "lantern", "lantern_blue"]
const PETALS := ["leaf_blossom", "cloth_rose", "cloth_gold", "cloth_purple", "cloth_cream", "cloth_teal"]

var tm: TownMesh
var rng := RandomNumberGenerator.new()
var _art: Array = []      # [Transform3D, Vector2 size, theme]


static func dress(home: Node3D, base: float) -> void:
	var w := new()
	w._build(home, base)


func _build(home: Node3D, base: float) -> void:
	rng.seed = 4242
	tm = TownMesh.new()
	tm.push(Transform3D(Basis.IDENTITY, Vector3(0, base, 0)))
	_downstairs()
	_upstairs()
	tm.pop()
	tm.commit(home, "Whimsy", false)
	var i := 0
	for a: Array in _art:
		var mi := MeshInstance3D.new()
		mi.name = "Painting%d" % i
		var q := QuadMesh.new()
		q.size = a[1]
		mi.mesh = q
		var m := ShaderMaterial.new()
		m.shader = PAINTING
		m.set_shader_parameter("theme", a[2])
		m.set_shader_parameter("seed", 1.7 + i * 2.3)
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		home.add_child(mi)
		mi.transform = Transform3D(a[0].basis, a[0].origin + Vector3(0, base, 0))
		i += 1
	# a soft rosy glow over each floor from all those little lights
	for e: Array in [[Vector3(-1.0, H1 - 0.5, 0.0), Color(1.0, 0.72, 0.62)], [Vector3(-2.4, UP + HU - 0.5, 1.0), Color(1.0, 0.7, 0.8)]]:
		var l := OmniLight3D.new()
		l.light_color = e[1]
		l.light_energy = 0.55
		l.omni_range = 6.5
		l.shadow_enabled = false
		home.add_child(l)
		l.position = e[0] + Vector3(0, base, 0)


# ------------------------------------------------------------------ the shop

func _downstairs() -> void:
	var ix := HW - T - 0.02
	var iz := HD - T - 0.02
	var top := H1 - 0.12
	# fairy lights looped across the ceiling, front to back and corner to corner
	_string(Vector3(-ix + 0.3, top, iz - 0.3), Vector3(ix - 1.6, top, -iz + 0.3), 0.35, 26)
	_string(Vector3(-ix + 0.3, top, -iz + 0.3), Vector3(ix - 1.6, top, iz - 0.3), 0.35, 26)
	_string(Vector3(-ix + 0.2, top, -iz + 0.2), Vector3(-ix + 0.2, top, iz - 0.2), 0.25, 18)
	_string(Vector3(-ix + 0.3, top, iz - 0.15), Vector3(ix - 1.5, top, iz - 0.15), 0.2, 16)
	# paintings: either side of the garden door, and a little gallery up the stair
	_painting(Vector3(-2.7, 1.95, -iz), 0.0, Vector2(1.0, 0.75), 0)
	_painting(Vector3(2.1, 2.05, -iz), 0.0, Vector2(0.6, 0.8), 2)
	var foot := HD - T - 0.9
	for k in 3:
		# kept below the ceiling: higher up, the upstairs wall is a jetty's width further out
		var z := foot - 0.8 - k * 1.25
		var rise := H1 * (foot - z) / 5.8
		_painting(Vector3(ix, minf(rise + 1.5, H1 - 0.5), z), -90.0, Vector2(0.55, 0.7) if k % 2 == 0 else Vector2(0.7, 0.55), [3, 4, 5][k])
	# garland of flowers along the top of the back wall and over the front door
	_garland(Vector3(-ix + 0.2, H1 - 0.35, -iz + 0.05), Vector3(ix - 1.6, H1 - 0.35, -iz + 0.05), 0.3)
	_garland(Vector3(-1.4, 2.95, iz - 0.05), Vector3(1.4, 2.95, iz - 0.05), 0.25)
	# glowing mushrooms in the corners, and a fairy door by the stair foot
	_mushrooms(Vector3(-ix + 0.25, 0.06, iz - 0.3), 5)
	_mushrooms(Vector3(-ix + 0.3, 0.06, -iz + 0.3), 4)
	_fairy_door(Vector3(ix - 1.5, 0.06, iz), 180.0)
	_hanging_plant(Vector3(-2.2, H1 - 0.15, 1.6))
	_hanging_plant(Vector3(1.4, H1 - 0.15, -1.9))
	for k in 5:
		_butterfly(Vector3(rng.randf_range(-3.5, 2.0), rng.randf_range(2.4, 3.3), rng.randf_range(-3.0, 3.0)), rng.randf() * 360.0)


# ------------------------------------------------------------- her own rooms

func _upstairs() -> void:
	var ix := HW + JETTY - T - 0.02
	var iz := HD + JETTY - T - 0.02
	var y := UP
	var top := UP + HU - 0.12
	var px := -0.9
	# bedroom: canopy bed, lights round the canopy, paintings
	var bed := Vector3(-ix + 1.0, y, iz - 1.15)
	_canopy(bed)
	_painting(Vector3(-ix, y + 1.65, 0.4), 90.0, Vector2(0.9, 0.7), 1)
	_painting(Vector3(px - 0.07, y + 1.55, 2.5), -90.0, Vector2(0.5, 0.65), 3)
	_painting(Vector3(px - 0.07, y + 1.75, -2.4), -90.0, Vector2(0.45, 0.45), 4)
	_string(Vector3(-ix + 0.2, top, -iz + 0.3), Vector3(px - 0.2, top, iz - 0.3), 0.3, 20)
	_garland(Vector3(-ix + 0.1, y + 2.35, -iz + 0.4), Vector3(-ix + 0.1, y + 2.35, iz - 0.4), 0.25)
	_mushrooms(Vector3(px - 0.35, y, -iz + 0.35), 4)
	_crystals(Vector3(-ix + 0.12, y + 0.95, -2.6))
	# sitting room: moon mobile, gallery wall, more lights
	_mobile(Vector3(0.9, top, 1.6))
	_painting(Vector3(px + 0.07, y + 1.6, -1.55), 90.0, Vector2(0.95, 0.7), 5)
	_painting(Vector3(px + 0.07, y + 1.5, -0.2), 90.0, Vector2(0.45, 0.6), 0)
	_painting(Vector3(1.2, y + 1.75, iz), 180.0, Vector2(0.7, 0.55), 2)
	_string(Vector3(px + 0.2, top, -iz + 0.3), Vector3(ix - 1.7, top, iz - 0.3), 0.35, 22)
	_string(Vector3(px + 0.2, top, iz - 0.3), Vector3(ix - 1.7, top, -iz + 0.3), 0.35, 22)
	_garland(Vector3(px + 0.1, y + 2.4, iz - 0.1), Vector3(ix - 1.6, y + 2.4, iz - 0.1), 0.2)
	_hanging_plant(Vector3(2.2, top, -2.6))
	_mushrooms(Vector3(ix - 1.75, y, iz - 0.3), 5)
	for k in 6:
		_butterfly(Vector3(rng.randf_range(-4.0, 2.5), y + rng.randf_range(1.9, 2.6), rng.randf_range(-3.4, 3.4)), rng.randf() * 360.0)


# ------------------------------------------------------------------- pieces

## A string of little glowing bulbs sagging between two points.
func _string(a: Vector3, b: Vector3, sag: float, n: int) -> void:
	var pts := []
	var radii := []
	for k in n + 1:
		var t := float(k) / n
		pts.append(a.lerp(b, t) + Vector3(0, -sag * 4.0 * t * (1.0 - t), 0))
		radii.append(0.006)
	tm.tube(pts, radii, "wood_dark", 4)
	for k in range(1, n):
		var p: Vector3 = pts[k]
		tm.blob(p + Vector3(0, -0.03, 0), Vector3(0.034, 0.045, 0.034), BULBS[(k + int(a.x * 7.0)) % BULBS.size()], 6, 4)


## A framed painting on a wall; `yaw` turns its face (+Z) into the room.
func _painting(at: Vector3, yaw: float, size: Vector2, theme: int) -> void:
	size *= 1.35   # big enough to read from across the room
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	var n := basis * Vector3(0, 0, 1)
	var right := basis * Vector3(1, 0, 0)
	var face := at + n * 0.045
	_art.append([Transform3D(basis, face), size, theme])
	# a painted frame, with a carved flower at the top
	var fw := 0.06
	var frame := "cloth_gold" if theme % 2 == 0 else "wood_dark"
	tm.push_at(at + n * 0.03, yaw)
	tm.box(Vector3(0, size.y / 2 + fw / 2, 0), Vector3(size.x + fw * 2, fw, 0.05), frame, Vector3.ZERO, false)
	tm.box(Vector3(0, -size.y / 2 - fw / 2, 0), Vector3(size.x + fw * 2, fw, 0.05), frame, Vector3.ZERO, false)
	tm.box(Vector3(-size.x / 2 - fw / 2, 0, 0), Vector3(fw, size.y, 0.05), frame, Vector3.ZERO, false)
	tm.box(Vector3(size.x / 2 + fw / 2, 0, 0), Vector3(fw, size.y, 0.05), frame, Vector3.ZERO, false)
	tm.box(Vector3(0, 0, -0.02), Vector3(size.x, size.y, 0.01), "parchment", Vector3.ZERO, false)
	_flower(Vector3(0, size.y / 2 + fw, 0.03), 0.05, PETALS[theme % PETALS.size()])
	tm.pop()
	right = right   # (frame is drawn in its own space)


## A five-petalled flower facing +Z (in the current space).
func _flower(c: Vector3, r: float, petal: String) -> void:
	for k in 5:
		var a := TAU * k / 5.0
		tm.blob(c + Vector3(cos(a), sin(a), 0) * r * 0.75, Vector3(r * 0.55, r * 0.55, r * 0.25), petal, 6, 3)
	tm.blob(c + Vector3(0, 0, 0.01), Vector3(r * 0.4, r * 0.4, r * 0.3), "cloth_gold", 6, 3)


## Leaves and little flowers swagged between two points.
func _garland(a: Vector3, b: Vector3, sag: float) -> void:
	var long := a.distance_to(b)
	var n := int(long / 0.09)
	var pts := []
	var radii := []
	for k in n + 1:
		var t := float(k) / n
		var dip := sag * absf(sin(t * PI * maxf(1.0, round(long / 1.6))))
		pts.append(a.lerp(b, t) + Vector3(0, -dip, 0))
		radii.append(0.012)
	tm.tube(pts, radii, "ivy", 4)
	for k in n:
		var p: Vector3 = pts[k]
		tm.blob(p + Vector3(rng.randf_range(-0.03, 0.03), rng.randf_range(-0.03, 0.02), rng.randf_range(-0.03, 0.03)),
			Vector3(0.05, 0.022, 0.035), "leaf" if k % 2 == 0 else "leaf_dark", 5, 3)
		if k % 3 == 1:
			var c := p + Vector3(0, -0.02, 0.02)
			var petal: String = PETALS[rng.randi() % PETALS.size()]
			for j in 5:
				var an := TAU * j / 5.0
				tm.blob(c + Vector3(cos(an), sin(an), 0.3) * 0.022, Vector3(0.018, 0.018, 0.012), petal, 5, 3)
			tm.blob(c + Vector3(0, 0, 0.01), Vector3(0.012, 0.012, 0.012), "cloth_gold", 5, 3)


## A ring of glowing toadstools.
func _mushrooms(at: Vector3, n: int) -> void:
	for k in n:
		var a := TAU * k / n + rng.randf() * 0.6
		var p := at + Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.22)
		var h := rng.randf_range(0.06, 0.2)
		tm.cyl(p, 0.012 + h * 0.06, h, "mushroom_stem", 6, 0.01 + h * 0.04)
		var cap := rng.randf_range(0.04, 0.08) * (0.6 + h * 2.5)
		tm.blob(p + Vector3(0, h, 0), Vector3(cap, cap * 0.45, cap), "mushroom_glow" if k % 2 == 0 else "mushroom_cap", 8, 4)


## A round little door into the skirting, with a step, a knob and a lantern.
func _fairy_door(at: Vector3, yaw: float) -> void:
	tm.push_at(at, yaw)
	tm.box(Vector3(0, 0.12, 0.015), Vector3(0.18, 0.24, 0.03), "boards_blue", Vector3.ZERO, false)
	tm.cyl(Vector3(0, 0.24, 0.0), 0.09, 0.03, "boards_blue", 12, -1.0, false)
	tm.blob(Vector3(0.05, 0.13, 0.035), Vector3(0.012, 0.012, 0.012), "brass", 5, 3)
	tm.box(Vector3(0, 0.01, 0.06), Vector3(0.24, 0.02, 0.07), "stone_warm", Vector3.ZERO, false)
	tm.blob(Vector3(0.13, 0.3, 0.04), Vector3(0.015, 0.02, 0.015), "lantern", 5, 3)
	_flower(Vector3(-0.12, 0.05, 0.05), 0.025, "leaf_blossom")
	_flower(Vector3(0.12, 0.04, 0.05), 0.02, "cloth_purple")
	tm.pop()


## A pot hung on cords from the ceiling, trailing vines.
func _hanging_plant(top: Vector3) -> void:
	var pot := top + Vector3(0, -0.85, 0)
	for k in 3:
		var a := TAU * k / 3.0
		tm.tube([top, pot + Vector3(cos(a), 0.15, sin(a)) * 0.12], [0.004, 0.004], "rope", 3)
	tm.lathe(pot, [Vector2(0, 0), Vector2(0.08, 0), Vector2(0.13, 0.12), Vector2(0.14, 0.15), Vector2(0, 0.14)], 10, "clay")
	tm.herb("bush", pot + Vector3(0, 0.13, 0), 0.35, rng.randf() * TAU)
	for k in 6:
		var a := TAU * k / 6.0 + rng.randf() * 0.4
		var start := pot + Vector3(cos(a) * 0.13, 0.12, sin(a) * 0.13)
		var long := rng.randf_range(0.3, 0.7)
		var pts := [start]
		for j in 4:
			pts.append(start + Vector3(cos(a) * 0.05 * j, -long * (j + 1) / 4.0, sin(a) * 0.05 * j))
		tm.tube(pts, [0.006, 0.006, 0.005, 0.004, 0.003], "ivy", 3)
		for j in range(1, 5):
			tm.blob(pts[j], Vector3(0.025, 0.012, 0.018), "leaf", 5, 3)


## A butterfly resting on the air (two pairs of wings, a little tilted).
func _butterfly(at: Vector3, yaw: float) -> void:
	var c: String = ["cloth_teal", "leaf_blossom", "cloth_gold", "cloth_purple", "cloth_orange"][rng.randi() % 5]
	tm.push_at(at, yaw, Vector3(rng.randf_range(-20, 20), 0, 0))
	for s: float in [-1.0, 1.0]:
		tm.push_at(Vector3.ZERO, 0.0, Vector3(0, 0, s * 35.0))
		tm.blob(Vector3(s * 0.045, 0.01, 0.0), Vector3(0.045, 0.004, 0.035), c, 6, 3)
		tm.blob(Vector3(s * 0.035, 0.005, -0.04), Vector3(0.03, 0.004, 0.025), c, 6, 3)
		tm.pop()
	tm.blob(Vector3.ZERO, Vector3(0.006, 0.006, 0.04), "ink", 4, 3)
	tm.pop()


## A crescent moon and stars turning on threads.
func _mobile(top: Vector3) -> void:
	var bar := top + Vector3(0, -0.5, 0)
	tm.tube([top, bar], [0.004, 0.004], "rope", 3)
	tm.tube([bar + Vector3(-0.45, 0, 0), bar + Vector3(0.45, 0, 0)], [0.008, 0.008], "wood", 4)
	# the moon: a ring of blobs, fattest in the middle
	for k in 9:
		var a := lerpf(-1.1, 1.1, k / 8.0)
		var r := 0.035 * (1.0 - absf(a) * 0.55)
		tm.blob(bar + Vector3(-0.45 + sin(a) * 0.12, -0.35 + cos(a) * 0.12, 0), Vector3(r, r, r * 0.6), "lantern", 6, 4)
	tm.tube([bar + Vector3(-0.45, 0, 0), bar + Vector3(-0.45, -0.23, 0)], [0.003, 0.003], "rope", 3)
	for k in 4:
		var x := -0.15 + k * 0.2
		var drop := 0.2 + (k % 2) * 0.18
		tm.tube([bar + Vector3(x, 0, 0), bar + Vector3(x, -drop, 0)], [0.003, 0.003], "rope", 3)
		_star(bar + Vector3(x, -drop - 0.05, 0), 0.05)


func _star(c: Vector3, r: float) -> void:
	for k in 5:
		var a := TAU * k / 5.0 + PI / 2.0
		tm.blob(c + Vector3(cos(a), sin(a), 0) * r * 0.55, Vector3(r * 0.45, r * 0.18, r * 0.15), "lantern_rose" if r > 0.04 else "lantern", 4, 3)
	tm.blob(c, Vector3(r * 0.35, r * 0.35, r * 0.2), "lantern", 5, 3)


## A cluster of crystals on a sill.
func _crystals(at: Vector3) -> void:
	for k in 5:
		var h := rng.randf_range(0.08, 0.2)
		tm.cyl(at + Vector3(rng.randf_range(-0.06, 0.06), 0, rng.randf_range(-0.1, 0.1)), 0.025, h, "crystal", 6, 0.0)


## Four slim posts, a gauzy canopy, a string of lights and flowers round it.
func _canopy(bed: Vector3) -> void:
	var w := 0.85
	var l := 1.15
	var h := 2.2
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			tm.cyl(bed + Vector3(sx * w, 0, sz * l), 0.035, h, "wood", 8, 0.03)
			tm.blob(bed + Vector3(sx * w, h + 0.03, sz * l), Vector3(0.05, 0.05, 0.05), "cloth_gold", 6, 4)
	tm.box(bed + Vector3(0, h - 0.02, 0), Vector3(w * 2 + 0.1, 0.03, l * 2 + 0.1), "cloth_rose", Vector3.ZERO, false)
	# drapes gathered at each post
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var p := bed + Vector3(sx * w, 0, sz * l)
			tm.tube([p + Vector3(0, h - 0.05, 0), p + Vector3(-sx * 0.08, h - 0.6, -sz * 0.06), p + Vector3(0, 1.1, 0),
				p + Vector3(sx * 0.02, 0.6, sz * 0.02)], [0.09, 0.1, 0.05, 0.08], "cloth_gauze", 7)
	var corners := [bed + Vector3(-w, h, -l), bed + Vector3(w, h, -l), bed + Vector3(w, h, l), bed + Vector3(-w, h, l)]
	for k in 4:
		_string(corners[k] + Vector3(0, 0.02, 0), corners[(k + 1) % 4] + Vector3(0, 0.02, 0), 0.12, 8)
		_garland(corners[k] + Vector3(0, 0.05, 0), corners[(k + 1) % 4] + Vector3(0, 0.05, 0), 0.06)
