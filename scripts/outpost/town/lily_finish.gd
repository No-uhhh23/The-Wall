extends RefCounted
## Lily's house finished like a cared-for home (Noah: "I want Lily's house to be
## pristine. Much more attention to detail."). Run by TownBuilding at the end of
## _interior() for the Apothecary only, in the building's own space (+Z out of
## the front door, y from the ground).
##
##  * every wall lined: sage wainscot with cream stiles and rails, a skirting
##    board, a chair rail, smooth rose plaster above it downstairs (the stone
##    stays outside) and crown moulding at the ceiling; windows and doorways
##    stay open, each with a painted architrave, a brass rod and tied curtains
##  * the side stair: wood treads with cream risers, a closed panelled side with
##    a little cupboard door, turned balusters and a newel post with a finial
##  * the shop counter gets a panelled front, a top moulding and painted flowers,
##    a bell, a ledger and a posy; a doormat inside the door; ceiling beams

const T := 0.35
const DW := 1.9
const DH := 2.75
const FLOOR_TOP := 0.06
const LINE := 0.02        # plaster lining depth
const PANEL := 0.025      # wainscot board depth
const TRIM := "trim_cream"
const SAGE := "panel_sage"
const CURTAINS := ["cloth_rose", "cloth_gauze"]

const TownWares := preload("res://scripts/outpost/town/town_wares.gd")

var b      # the TownBuilding
var tm: TownMesh
var rng := RandomNumberGenerator.new()


static func dress(builder, room: Rect2, fire: Dictionary) -> void:
	var f := new()
	f.b = builder
	f.tm = builder.tm
	f.rng.seed = 5150
	f._run(room, fire)


func _run(room: Rect2, fire: Dictionary) -> void:
	var sr: Dictionary = b._stair_rect()
	# ground floor: stone outside, lined inside
	_line_floor(FLOOR_TOP, b.h1, b.hw, b.hd, 0.95, true, fire, sr)
	# upper floor (already plaster): wainscot and trims
	if b.floors > 1:
		var ohw: float = b.hw + b.jetty
		var ohd: float = b.hd + b.jetty
		_line_floor(b.h1 + 0.15, b.hu, ohw, ohd, 0.74, false, {}, sr)
		_partition_trim(b.h1 + 0.15, ohd)
	if b.spec.get("stairs", false) and sr.get("side", false):
		_stair(sr)
	_ceiling_beams(sr)
	_counter(room)
	TownFurniture.rug(tm, Vector3(b.door_x, FLOOR_TOP, b.hd - T - 0.75), Vector2(1.5, 0.9), "rug_green")


# ------------------------------------------------------------------- walls

## Lines the four walls of one floor. y0 = floor top, h = wall height above it.
func _line_floor(y0: float, h: float, ohw: float, ohd: float, wain: float, plaster: bool, fire: Dictionary, sr: Dictionary) -> void:
	var ground := plaster
	var faces := [
		[Vector3(0, 0, ohd), 0.0, ohw - T - 0.04],
		[Vector3(0, 0, -ohd), 180.0, ohw - T - 0.04],
		[Vector3(ohw, 0, 0), 90.0, ohd - T],
		[Vector3(-ohw, 0, 0), -90.0, ohd - T],
	]
	for f: Array in faces:
		var f0: Vector3 = f[0]
		var fb := Basis(Vector3.UP, deg_to_rad(f[1]))
		var half: float = f[2]
		var holes: Array = []     # [u0, u1, y0, y1], y from this floor's top
		var wins: Array = []      # [u, wy, wh]
		for e: Array in b.window_spots:
			var p: Vector3 = e[0]
			var n: Vector3 = e[1]
			if n.dot(fb.z) < 0.9 or absf((p - f0).dot(fb.z) - 0.1) > 0.05:
				continue
			var wy: float = p.y - y0
			if wy < 0.0 or wy > h:
				continue
			var wh := 1.25 if ground else 1.15
			var u: float = (p - f0).dot(fb.x)
			if _behind_stair(p, sr):
				holes.append([u - 0.48, u + 0.48, wy - wh / 2 - 0.02, wy + wh / 2 + 0.02])   # lining right up to the glass
			else:
				holes.append([u - 0.58, u + 0.58, wy - wh / 2 - 0.1, wy + wh / 2 + 0.12])    # the architrave covers the edge
				wins.append([u, wy, wh])
		if ground:
			if f[1] == 0.0:
				holes.append([b.door_x - DW / 2 - 0.14, b.door_x + DW / 2 + 0.14, -1.0, DH + 0.14])
				_door_trim(f0, fb, b.door_x, y0)
			elif f[1] == 180.0 and b.spec.get("back_door", false):
				holes.append([-DW / 2 - 0.14, DW / 2 + 0.14, -1.0, DH + 0.14])
				_door_trim(f0, fb, 0.0, y0)
			if not fire.is_empty() and signf(fb.z.x) == fire.side:
				var u: float = (Vector3(0, 0, fire.z) - f0).dot(fb.x)
				holes.append([u - 0.92, u + 0.92, -1.0, 1.52])     # firebox (TownFurniture.fireplace, 1.8 wide)
				holes.append([u - 0.64, u + 0.64, 1.52, 3.62])     # the chimney breast above the mantel
		tm.push(Transform3D(fb, f0 + Vector3(0, y0, 0)))
		_band(-half, half, 0.0, wain, -T - PANEL / 2, PANEL, SAGE, holes)
		_band(-half, half, 0.0, 0.17, -T - 0.035 / 2, 0.035, TRIM, holes)                 # skirting
		_band(-half, half, 0.17, 0.2, -T - 0.045 / 2, 0.045, TRIM, holes)                 # its moulded top
		_band(-half, half, wain - 0.16, wain - 0.1, -T - 0.04 / 2, 0.04, TRIM, holes)     # top rail of the panels
		_band(-half, half, wain - 0.03, wain + 0.04, -T - 0.055 / 2, 0.055, TRIM, holes)  # chair rail
		if plaster:
			_band(-half, half, wain + 0.04, h, -T - LINE / 2, LINE, "plaster_fairy", holes)
		_band(-half, half, h - 0.1, h, -T - 0.05 / 2, 0.05, TRIM, holes)                  # crown, stepped
		_band(-half, half, h - 0.16, h - 0.1, -T - 0.03 / 2, 0.03, TRIM, holes)
		# stiles: little panels all along the wainscot
		var u := -half + 0.03
		while u < half:
			if not _in_holes(u, 0.04, 0.0, wain, holes):
				tm.box(Vector3(u, (0.2 + wain - 0.16) / 2, -T - 0.02), Vector3(0.06, wain - 0.36, 0.04), TRIM, Vector3.ZERO, false)
			u += 0.62
		for wv: Array in wins:
			_window_trim(wv[0], wv[1], wv[2], ground)
		tm.pop()


## Boxes along one wall band (u from a to b, y from ya to yb), leaving gaps for the holes.
func _band(a: float, bb: float, ya: float, yb: float, z: float, depth: float, mat: String, holes: Array) -> void:
	var cuts: Array = []
	for hh: Array in holes:
		if hh[3] > ya and hh[2] < yb and hh[1] > a and hh[0] < bb:
			cuts.append(hh)
	cuts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var u := a
	for c: Array in cuts:
		if c[0] > u + 0.005:
			_piece(u, c[0], ya, yb, z, depth, mat)
		# under and over the hole, inside this band
		if c[2] > ya:
			_piece(maxf(c[0], u), minf(c[1], bb), ya, minf(c[2], yb), z, depth, mat)
		if c[3] < yb:
			_piece(maxf(c[0], u), minf(c[1], bb), maxf(c[3], ya), yb, z, depth, mat)
		u = maxf(u, c[1])
	if bb > u + 0.005:
		_piece(u, bb, ya, yb, z, depth, mat)


func _piece(u0: float, u1: float, y0: float, y1: float, z: float, depth: float, mat: String) -> void:
	if u1 - u0 < 0.005 or y1 - y0 < 0.005:
		return
	tm.box(Vector3((u0 + u1) / 2, (y0 + y1) / 2, z), Vector3(u1 - u0, y1 - y0, depth), mat, Vector3.ZERO, false)


func _in_holes(u: float, r: float, ya: float, yb: float, holes: Array) -> bool:
	for hh: Array in holes:
		if u + r > hh[0] and u - r < hh[1] and hh[3] > ya and hh[2] < yb:
			return true
	return false


func _behind_stair(p: Vector3, sr: Dictionary) -> bool:
	if not b.spec.get("stairs", false) or p.y > b.h1:
		return false
	return p.x > sr.x0 - 0.5 and p.z > sr.z0 - 0.3 and p.z < sr.z1 + 0.3


## Inside a window (wall frame, z out of the room): architrave, a deep sill,
## a brass rod with ball ends and a pair of curtains tied back with ribbons.
func _window_trim(u: float, wy: float, wh: float, ground: bool) -> void:
	var ww := 0.95
	var z := -T
	var top := wy + wh / 2
	var bot := wy - wh / 2
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(u + sx * (ww / 2 + 0.09), wy + 0.03, z - 0.03), Vector3(0.12, wh + 0.12, 0.05), TRIM, Vector3.ZERO, false)
		tm.box(Vector3(u + sx * (ww / 2 + 0.09), bot - 0.12, z - 0.035), Vector3(0.16, 0.05, 0.06), TRIM, Vector3.ZERO, false)   # little plinth block
	tm.box(Vector3(u, top + 0.1, z - 0.035), Vector3(ww + 0.42, 0.1, 0.06), TRIM, Vector3.ZERO, false)       # head
	tm.box(Vector3(u, top + 0.17, z - 0.05), Vector3(ww + 0.52, 0.04, 0.1), TRIM, Vector3.ZERO, false)       # its cornice
	tm.box(Vector3(u, bot - 0.06, z - 0.1), Vector3(ww + 0.36, 0.05, 0.2), TRIM, Vector3.ZERO, false)        # sill board
	tm.box(Vector3(u, bot - 0.11, z - 0.04), Vector3(ww + 0.2, 0.06, 0.05), TRIM, Vector3.ZERO, false)       # apron
	# rod and curtains
	var ry := top + 0.3
	var rz := z - 0.13
	var rl := ww + 0.8
	tm.push(Transform3D(Basis(Vector3.BACK, PI / 2), Vector3(u + rl / 2, ry, rz)))
	tm.cyl(Vector3.ZERO, 0.014, rl, "brass", 6)
	tm.pop()
	for sx: float in [-1.0, 1.0]:
		tm.blob(Vector3(u + sx * (rl / 2 + 0.02), ry, rz), Vector3(0.03, 0.03, 0.03), "brass", 6, 4)
		tm.box(Vector3(u + sx * (rl / 2 - 0.06), ry, z - 0.065), Vector3(0.025, 0.025, 0.13), "brass", Vector3.ZERO, false)
	var cloth: String = CURTAINS[0] if ground else CURTAINS[1]
	var fall := bot - 0.25 if ground else bot - 0.05
	for sx: float in [-1.0, 1.0]:
		var x0 := u + sx * (ww / 2 + 0.16)
		var tie := Vector3(x0 + sx * 0.04, wy - 0.1, rz)
		for k in 3:   # three soft folds per curtain
			var off := sx * (k - 1) * 0.07
			var zz := rz + (0.02 if k == 1 else -0.01)
			tm.tube([Vector3(x0 + off * 1.4 - sx * 0.08, ry - 0.02, zz), Vector3(x0 + off * 0.9 - sx * 0.04, ry - 0.45, zz),
				tie + Vector3(off * 0.3, 0, zz - rz), Vector3(x0 + off * 1.2 + sx * 0.02, fall + 0.25, zz),
				Vector3(x0 + off * 1.6, fall, zz)], [0.05, 0.055, 0.03, 0.06, 0.075], cloth, 6)
		tm.tube([tie + Vector3(-0.13, 0, 0.03), tie + Vector3(0, 0.0, -0.06), tie + Vector3(0.13, 0, 0.03)], [0.016, 0.02, 0.016], "cloth_gold", 5)
		tm.blob(tie + Vector3(0, 0, -0.08), Vector3(0.035, 0.03, 0.02), "cloth_gold", 6, 4)


## A painted architrave round a doorway (wall frame, u = doorway centre).
func _door_trim(f0: Vector3, fb: Basis, u: float, y0: float) -> void:
	tm.push(Transform3D(fb, f0 + Vector3(0, y0, 0)))
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(u + sx * (DW / 2 + 0.07), (DH - y0) / 2, -T - 0.03), Vector3(0.14, DH - y0, 0.05), TRIM, Vector3.ZERO, false)
		tm.box(Vector3(u + sx * (DW / 2 + 0.07), 0.12, -T - 0.04), Vector3(0.18, 0.24, 0.07), TRIM, Vector3.ZERO, false)
	tm.box(Vector3(u, DH - y0 + 0.07, -T - 0.035), Vector3(DW + 0.4, 0.14, 0.06), TRIM, Vector3.ZERO, false)
	tm.box(Vector3(u, DH - y0 + 0.16, -T - 0.05), Vector3(DW + 0.5, 0.05, 0.1), TRIM, Vector3.ZERO, false)
	# the reveal through the stone, lined in painted boards
	for sx: float in [-1.0, 1.0]:
		tm.box(Vector3(u + sx * (DW / 2 - 0.012), (DH - y0) / 2, -T / 2), Vector3(0.024, DH - y0, T - 0.02), TRIM, Vector3.ZERO, false)
	tm.box(Vector3(u, DH - y0 - 0.012, -T / 2), Vector3(DW, 0.024, T - 0.02), TRIM, Vector3.ZERO, false)
	# a carved flower over the door
	_flower(Vector3(u, DH - y0 + 0.07, -T - 0.07), 0.06, "cloth_rose")
	tm.pop()


## Skirting and a chair rail on both faces of the upstairs partition.
func _partition_trim(y: float, ohd: float) -> void:
	var px := -0.9
	var iz0 := -ohd + T
	var iz1 := ohd - T
	var dz0 := iz0 + 0.5
	var dz1 := dz0 + 1.2
	for sx: float in [-1.0, 1.0]:
		var x := px + sx * (0.06 + 0.0175)
		for seg: Array in [[iz0, dz0], [dz1, iz1]]:
			var z0: float = seg[0]
			var z1: float = seg[1]
			tm.box(Vector3(x, y + 0.085, (z0 + z1) / 2), Vector3(0.035, 0.17, z1 - z0), TRIM, Vector3.ZERO, false)
			tm.box(Vector3(x + sx * 0.005, y + 0.76, (z0 + z1) / 2), Vector3(0.045, 0.06, z1 - z0), TRIM, Vector3.ZERO, false)
			tm.box(Vector3(x, y + b.hu - 0.06, (z0 + z1) / 2), Vector3(0.035, 0.12, z1 - z0), TRIM, Vector3.ZERO, false)
	# the doorway gets a frame too
	for z: float in [dz0, dz1]:
		tm.box(Vector3(px, y + 1.075, z), Vector3(0.2, 2.15, 0.1), TRIM, Vector3.ZERO, false)
	tm.box(Vector3(px, y + 2.2, (dz0 + dz1) / 2), Vector3(0.2, 0.1, dz1 - dz0 + 0.2), TRIM, Vector3.ZERO, false)


# ------------------------------------------------------------------- stair

func _stair(sr: Dictionary) -> void:
	var rise: float = b.h1 + 0.15
	var run: float = sr.run
	var n := int(rise / 0.22)
	var x0: float = sr.x0
	var x1: float = sr.x1
	var xc := (x0 + x1) / 2
	var foot: float = sr.z1
	var dz := run / n
	var dy := rise / n
	var ang := atan2(rise, run)
	var rail := func(z: float) -> float: return rise / 2 - 0.1 + (foot - run / 2 - z) * tan(ang) + 0.95
	for i in n:
		var yy := (i + 1) * dy
		var z := foot - (i + 0.5) * dz
		# oak tread with a rounded nose, cream riser below it
		tm.box(Vector3(xc - 0.02, yy + 0.018, z + 0.02), Vector3(1.44, 0.036, dz + 0.04), "wood_dark", Vector3.ZERO, false)
		tm.box(Vector3(xc, yy - dy / 2 + 0.01, z + dz / 2 + 0.006), Vector3(1.38, dy - 0.03, 0.012), TRIM, Vector3.ZERO, false)
		# the closed side, panelled step by step
		tm.box(Vector3(x0 - 0.012, (yy - 0.04) / 2, z), Vector3(0.024, yy - 0.04, dz + 0.002), SAGE, Vector3.ZERO, false)
		# a turned baluster on every tread
		var by := yy + 0.036
		var bh: float = rail.call(z) - 0.035 - by
		tm.lathe(Vector3(x0 + 0.03, by, z), [Vector2(0, 0), Vector2(0.035, 0), Vector2(0.035, 0.08), Vector2(0.02, 0.14),
			Vector2(0.03, bh * 0.4), Vector2(0.018, bh * 0.55), Vector2(0.018, bh - 0.1), Vector2(0.03, bh - 0.05), Vector2(0.03, bh), Vector2(0, bh)], 6, TRIM)
	# stringer along the slope, skirting along the floor under it
	var len := sqrt(rise * rise + run * run)
	var sc := Vector3(x0 - 0.03, rise / 2 + dy - 0.12, foot - run / 2)
	tm.box(sc, Vector3(0.05, 0.26, len + 0.2), TRIM, Vector3(rad_to_deg(ang), 0, 0), false)
	tm.box(Vector3(x0 - 0.03, 0.085, foot - run / 2), Vector3(0.04, 0.17, run), TRIM, Vector3.ZERO, false)
	# stiles on the closed side, cut to fit under the stringer
	var z := foot - 0.35
	while z > foot - run + 0.1:
		var top: float = (foot - z) * tan(ang) + dy - 0.3
		if top > 0.4:
			tm.box(Vector3(x0 - 0.035, (0.17 + top) / 2, z), Vector3(0.03, top - 0.17, 0.06), TRIM, Vector3.ZERO, false)
		z -= 0.62
	# a little cupboard under the high end
	var cz := foot - run + 0.9
	var ch := 1.75
	tm.box(Vector3(x0 - 0.04, 0.17 + ch / 2, cz), Vector3(0.04, ch, 0.72), "boards_blue", Vector3.ZERO, false)
	for k in 2:
		tm.box(Vector3(x0 - 0.065, 0.17 + 0.45 + k * 0.85, cz), Vector3(0.012, 0.6, 0.5), TRIM, Vector3.ZERO, false)
	tm.blob(Vector3(x0 - 0.08, 1.05, cz + 0.26), Vector3(0.03, 0.03, 0.03), "brass", 6, 4)
	_flower(Vector3(x0 - 0.065, 0.17 + ch - 0.18, cz), 0.05, "cloth_rose", -90.0)
	# newel post with an acorn finial at the foot
	var nz := foot + 0.06
	var nh := 1.12
	tm.box(Vector3(x0 - 0.02, nh / 2, nz), Vector3(0.14, nh, 0.14), "wood_dark", Vector3.ZERO, false)   # no collider: Lily and the player cut the corner here
	tm.box(Vector3(x0 - 0.02, nh + 0.03, nz), Vector3(0.18, 0.06, 0.18), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(x0 - 0.02, 0.1, nz), Vector3(0.18, 0.2, 0.18), "wood_dark", Vector3.ZERO, false)
	tm.lathe(Vector3(x0 - 0.02, nh + 0.06, nz), [Vector2(0, 0), Vector2(0.04, 0), Vector2(0.06, 0.06), Vector2(0.055, 0.1), Vector2(0.025, 0.15), Vector2(0, 0.17)], 8, "brass")


# ------------------------------------------------------------- the rest

## Beams across the shop ceiling (the stairwell left open).
func _ceiling_beams(sr: Dictionary) -> void:
	var ihw: float = b.hw - T
	var y: float = b.h1
	for z: float in [-2.3, -0.7, 0.9, 2.5]:
		var x1: float = ihw
		if b.spec.get("stairs", false) and z > sr.z0 - 0.1 and z < sr.z1 + 0.1:
			x1 = sr.x0 - 0.05
		tm.box(Vector3((-ihw + x1) / 2, y - 0.08, z), Vector3(x1 + ihw, 0.16, 0.18), "wood_dark", Vector3.ZERO, false)
		for sx: float in [-1.0]:
			tm.box(Vector3(sx * ihw + 0.12, y - 0.3, z), Vector3(0.24, 0.12, 0.16), "wood_dark", Vector3(0, 0, 45), false)   # bracket


## The shop counter (TownFurniture.counter, centred in the room, 2.6 long),
## dressed for customers: panelled front, mouldings, painted flowers, a bell.
func _counter(room: Rect2) -> void:
	var c := Vector3(room.get_center().x, FLOOR_TOP, room.get_center().y)
	var L := 2.6
	tm.push_at(c, 0)
	tm.box(Vector3(0, 0.07, 0.36), Vector3(L + 0.04, 0.14, 0.03), TRIM, Vector3.ZERO, false)        # plinth
	tm.box(Vector3(0, 0.55, 0.355), Vector3(L - 0.02, 0.8, 0.02), SAGE, Vector3.ZERO, false)        # front board
	tm.box(Vector3(0, 0.97, 0.37), Vector3(L + 0.04, 0.07, 0.04), TRIM, Vector3.ZERO, false)        # rail under the top
	var np := 4
	for i in np + 1:
		var x := -L / 2 + 0.06 + i * (L - 0.12) / np
		tm.box(Vector3(x, 0.55, 0.37), Vector3(0.08, 0.8, 0.03), TRIM, Vector3.ZERO, false)
	for i in np:
		var x := -L / 2 + 0.06 + (i + 0.5) * (L - 0.12) / np
		tm.box(Vector3(x, 0.2, 0.368), Vector3((L - 0.12) / np - 0.08, 0.04, 0.025), TRIM, Vector3.ZERO, false)
		tm.box(Vector3(x, 0.9, 0.368), Vector3((L - 0.12) / np - 0.08, 0.04, 0.025), TRIM, Vector3.ZERO, false)
		_flower(Vector3(x, 0.55, 0.37), 0.07, ["cloth_rose", "cloth_purple", "cloth_gold", "cloth_teal"][i])
		for k in 2:   # leaves
			tm.blob(Vector3(x + (k * 2 - 1) * 0.11, 0.5, 0.37), Vector3(0.055, 0.022, 0.01), "leaf", 6, 3)
	# her side: plain panels and a shelf for paper and string
	tm.box(Vector3(0, 0.55, -0.355), Vector3(L - 0.02, 0.8, 0.02), SAGE, Vector3.ZERO, false)
	tm.box(Vector3(0, 0.07, -0.36), Vector3(L + 0.04, 0.14, 0.03), TRIM, Vector3.ZERO, false)
	tm.box(Vector3(0, 0.97, -0.37), Vector3(L + 0.04, 0.07, 0.04), TRIM, Vector3.ZERO, false)
	for i in np + 1:
		tm.box(Vector3(-L / 2 + 0.06 + i * (L - 0.12) / np, 0.55, -0.37), Vector3(0.08, 0.8, 0.03), TRIM, Vector3.ZERO, false)
	for i in np:
		var x := -L / 2 + 0.06 + (i + 0.5) * (L - 0.12) / np
		tm.box(Vector3(x, 0.2, -0.368), Vector3((L - 0.12) / np - 0.08, 0.04, 0.025), TRIM, Vector3.ZERO, false)
		tm.box(Vector3(x, 0.9, -0.368), Vector3((L - 0.12) / np - 0.08, 0.04, 0.025), TRIM, Vector3.ZERO, false)
	for i in 3:   # paper rolls, a ball of string and a stack of little boxes hanging on hooks
		tm.box(Vector3(-0.7 + i * 0.7, 0.62, -0.385), Vector3(0.03, 0.03, 0.03), "brass", Vector3.ZERO, false)
	tm.blob(Vector3(-0.7, 0.53, -0.41), Vector3(0.07, 0.07, 0.07), "rope", 7, 5)
	tm.cyl(Vector3(0.0, 0.42, -0.41), 0.04, 0.2, "parchment", 8)
	tm.box(Vector3(0.7, 0.5, -0.41), Vector3(0.14, 0.1, 0.06), "boards_red", Vector3.ZERO, false)
	tm.box(Vector3(0.7, 0.6, -0.41), Vector3(0.12, 0.08, 0.05), "boards_blue", Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:   # the ends panelled too
		tm.box(Vector3(sx * (L / 2 + 0.012), 0.55, 0.0), Vector3(0.02, 0.8, 0.62), SAGE, Vector3.ZERO, false)
		tm.box(Vector3(sx * (L / 2 + 0.02), 0.07, 0.0), Vector3(0.03, 0.14, 0.72), TRIM, Vector3.ZERO, false)
	# on top: brass bell, ledger and quill, a posy of her flowers
	var y := 1.12
	tm.lathe(Vector3(-0.95, y, 0.2), [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.07, 0.015), Vector2(0.06, 0.03), Vector2(0.035, 0.08), Vector2(0.02, 0.1), Vector2(0.008, 0.12), Vector2(0, 0.13)], 10, "brass")
	tm.box(Vector3(-0.95, y - 0.004, 0.2), Vector3(0.18, 0.01, 0.18), "wood_dark", Vector3.ZERO, false)
	TownWares.open_book(tm, Vector3(0.85, y, 0.05), 175, 0.7, "book_green")
	tm.cyl(Vector3(1.08, y, -0.05), 0.03, 0.05, "glass_dark", 7)
	tm.tube([Vector3(1.08, y + 0.04, -0.05), Vector3(1.1, y + 0.16, -0.08), Vector3(1.13, y + 0.26, -0.1)], [0.006, 0.02, 0.004], "feather", 4)
	TownWares.vase_flowers(tm, Vector3(1.15, y, 0.22), rng, "clay")
	tm.pop()


## A five-petalled flower facing -Z of the current frame (into the room).
func _flower(c: Vector3, r: float, petal: String, yaw := 0.0) -> void:
	var basis := Basis(Vector3.UP, deg_to_rad(yaw))
	for k in 5:
		var a := TAU * k / 5.0
		var off := basis * Vector3(cos(a) * r, sin(a) * r, 0)
		tm.blob(c + off, Vector3(r * 0.62, r * 0.62, r * 0.25), petal, 6, 3)
	tm.blob(c + basis * Vector3(0, 0, 0.0), Vector3(r * 0.4, r * 0.4, r * 0.35), "cloth_gold", 6, 3)
