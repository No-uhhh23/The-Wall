@tool
extends RefCounted
## The market stalls of Lantern Way: every one knocked together by its keeper
## out of what was at hand. Crooked poles lashed with rope, uneven planks,
## a roof of old cloth that sags between its poles, patched, frayed and thrown
## over with something from last year. PLANS says how each trade built its own;
## what it sells comes from TownWares.
##
## A stall's own frame: it faces +Z, counter top at 1.08 m (z 0.5 to 1.42), the
## keeper stands at about z 0.1, wares hang on the back wall at z -0.94.
## Nothing hangs lower than HEAD in front of the keeper (|x| < CLEAR): you must
## always be able to see who you are talking to.

const TownWares := preload("res://scripts/outpost/town/town_wares.gd")
const Carving := preload("res://scripts/polish/carving.gd")
const HEAD := 2.45
const CLEAR := 0.62
const BEAM_Y := 2.94                  # the front beam, over a customer's head
const BEAM_Z := 1.42
const SIGN := Vector3(0, 3.36, 1.62)  # middle of the name board

## roof: lean, ridge or hoop. front, back: how the counter and the back are made.
## style: the weave (market_cloth.gdshader), hem: dags, ragged, points or fringe.
## throw: a second cloth over the first [dye, style, from, to, hem].
const PLANS := {
	"plate": {"w": 4.0, "roof": "lean", "spans": 3, "dye": Color(0.50, 0.13, 0.10), "style": 0, "hem": "dags", "front": "stone", "back": "planks",
		"throw": [Color(0.24, 0.22, 0.21), 0, 0.03, 0.27, "ragged"], "strand": "irons"},
	"blades": {"w": 3.9, "roof": "ridge", "spans": 2, "dye": Color(0.17, 0.27, 0.42), "style": 1, "hem": "points", "front": "upright", "back": "planks",
		"throw": [Color(0.42, 0.12, 0.10), 5, 0.66, 0.90, "points"], "strand": "irons"},
	"loot": {"w": 3.7, "roof": "hoop", "spans": 3, "dye": Color(0.66, 0.53, 0.32), "style": 0, "hem": "ragged", "front": "cart", "back": "planks",
		"throw": [Color(0.40, 0.17, 0.15), 4, 0.12, 0.40, "fringe"], "strand": "keys"},
	"relics": {"w": 3.9, "roof": "ridge", "spans": 2, "dye": Color(0.30, 0.15, 0.36), "style": 5, "hem": "fringe", "front": "panels", "back": "cloth",
		"throw": [Color(0.62, 0.45, 0.20), 2, 0.58, 0.84, "fringe"], "strand": "beads"},
	"maps": {"w": 3.8, "roof": "hoop", "spans": 3, "dye": Color(0.76, 0.68, 0.52), "style": 2, "hem": "ragged", "front": "trestle", "back": "planks",
		"throw": [Color(0.21, 0.30, 0.40), 0, 0.70, 0.94, "ragged"], "strand": "scrolls"},
	"brews": {"w": 4.0, "roof": "lean", "spans": 3, "dye": Color(0.24, 0.35, 0.19), "style": 1, "hem": "dags", "front": "barrels", "back": "wattle",
		"throw": [Color(0.55, 0.42, 0.22), 0, 0.10, 0.32, "ragged"], "strand": "herbs"},
	"furs": {"w": 4.0, "roof": "ridge", "spans": 2, "dye": Color(0.58, 0.35, 0.18), "style": 0, "hem": "ragged", "front": "logs", "back": "logs",
		"throw": [Color(0.34, 0.24, 0.16), 0, 0.30, 0.62, "ragged"], "strand": "tails"},
	"gems": {"w": 3.7, "roof": "lean", "spans": 2, "dye": Color(0.13, 0.34, 0.35), "style": 5, "hem": "points", "front": "crates", "back": "planks",
		"throw": [Color(0.58, 0.50, 0.38), 2, 0.05, 0.25, "fringe"], "strand": "crystals"},
	"bolts": {"w": 3.9, "roof": "lean", "spans": 3, "dye": Color(0.30, 0.36, 0.20), "style": 0, "hem": "ragged", "front": "rails", "back": "planks",
		"throw": [Color(0.60, 0.50, 0.34), 4, 0.68, 0.93, "ragged"], "strand": "feathers"},
	"charms": {"w": 3.6, "roof": "hoop", "spans": 3, "dye": Color(0.40, 0.24, 0.42), "style": 2, "hem": "fringe", "front": "wattle", "back": "cloth",
		"throw": [Color(0.20, 0.36, 0.34), 4, 0.20, 0.46, "fringe"], "strand": "charms"},
	"rations": {"w": 4.1, "roof": "lean", "spans": 3, "dye": Color(0.58, 0.20, 0.12), "style": 1, "hem": "dags", "front": "upright", "back": "planks",
		"throw": [Color(0.70, 0.50, 0.24), 4, 0.70, 0.95, "ragged"], "strand": "onions"},
	"rope": {"w": 3.9, "roof": "lean", "spans": 2, "dye": Color(0.68, 0.61, 0.47), "style": 0, "hem": "ragged", "front": "rails", "back": "planks",
		"throw": [Color(0.24, 0.30, 0.34), 0, 0.02, 0.30, "ragged"], "strand": "tackle"},
	"cloth": {"w": 4.0, "roof": "ridge", "spans": 2, "dye": Color(0.60, 0.29, 0.31), "style": 2, "hem": "dags", "front": "trestle", "back": "cloth",
		"throw": [Color(0.18, 0.33, 0.44), 5, 0.08, 0.36, "fringe"], "strand": "ribbons"},
	"shields": {"w": 3.8, "roof": "lean", "spans": 3, "dye": Color(0.20, 0.36, 0.34), "style": 0, "hem": "points", "front": "crates", "back": "planks",
		"throw": [Color(0.60, 0.46, 0.22), 1, 0.60, 0.88, "points"], "strand": "irons"},
}

## The line each roof follows from back to front, as (z, y).
const ROOFS := {
	"lean": [Vector2(-1.30, 3.98), Vector2(-0.40, 3.66), Vector2(0.55, 3.31), Vector2(BEAM_Z, BEAM_Y + 0.05)],
	"ridge": [Vector2(-1.55, 2.72), Vector2(-0.95, 3.28), Vector2(-0.18, 4.04), Vector2(0.62, 3.48), Vector2(BEAM_Z, BEAM_Y + 0.05)],
	"hoop": [Vector2(-1.38, 2.50), Vector2(-1.22, 3.18), Vector2(-0.62, 3.78), Vector2(0.24, 3.86), Vector2(1.00, 3.50), Vector2(BEAM_Z, BEAM_Y + 0.05)],
}


## Builds one stall into tm. Returns its width. What lies on it and round it (wares, stock, the keeper's own
## things) goes into `things` if there is one, so that it need not be drawn from the other end of town.
static func build(tm: TownMesh, pos: Vector3, yaw: float, wares: String, rng: RandomNumberGenerator, things: TownMesh = null) -> float:
	var plan: Dictionary = PLANS[wares]
	var w: float = plan.w
	tm.push_at(pos, yaw)
	var was := tm.fine
	tm.fine = 1.6
	_frame(tm, plan, rng)
	_roof(tm, plan, rng)
	_back(tm, plan, rng)
	_counter(tm, plan, rng)
	_sign_slab(tm, wares, rng)
	tm.fine = was
	tm.pop()
	if things == null:
		things = tm
	things.push_at(pos, yaw)
	was = things.fine
	things.fine = 1.6
	var wrng := RandomNumberGenerator.new()
	wrng.seed = hash(wares)
	TownWares.stall_wares(things, wares, w, wrng)
	TownWares.stall_stock(things, wares, w, wrng)
	_lived_in(things, wares, plan, rng)
	things.fine = was
	things.pop()
	return w


## What throws the stall's shadow: its roof, posts, counter and board with none
## of the detail, so the sun doesn't have to draw every knot and stitch again.
static func shade(tm: TownMesh, pos: Vector3, yaw: float, wares: String) -> void:
	var plan: Dictionary = PLANS[wares]
	var px := _posts(plan.w)
	var line2: Array = ROOFS[plan.roof]
	var rear: Vector2 = line2[0]
	tm.push_at(pos, yaw)
	var sheet := Sheet.new()
	sheet.plan = plan
	sheet.half = px + 0.18
	sheet.px = px
	sheet.drop = 0.27
	var under := Vector3(0, -0.07, 0)       # under the cloth, or it would shade itself
	const NX := 8
	const NT := 6
	for i in NX:
		var hang := [sheet.at(float(i) / NX, 1.0) + under, sheet.at(float(i + 1) / NX, 1.0) + under]
		sheet_quad(tm, hang[0], hang[1], hang[1] - Vector3(0, 0.18, 0), hang[0] - Vector3(0, 0.18, 0))
		for j in NT:
			sheet_quad(tm, sheet.at(float(i) / NX, float(j) / NT) + under, sheet.at(float(i + 1) / NX, float(j) / NT) + under,
				sheet.at(float(i + 1) / NX, float(j + 1) / NT) + under, sheet.at(float(i) / NX, float(j + 1) / NT) + under)
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(sx * px, -0.1, BEAM_Z - 0.13), Vector3(sx * px, BEAM_Y + 0.12, BEAM_Z - 0.12)], [0.066, 0.05], "timber", 4)
		tm.tube([Vector3(sx * px, -0.1, minf(-1.12, rear.x + 0.2)), Vector3(sx * px, rear.y, rear.x + 0.14)], [0.06, 0.045], "timber", 4)
	tm.box(Vector3(0, 0.5, 0.92), Vector3(plan.w - 0.16, 1.0, 0.6), "timber", Vector3.ZERO, false)
	tm.box(Vector3(0, 1.04, 0.96), Vector3(plan.w - 0.04, 0.04, 0.9), "timber", Vector3.ZERO, false)
	tm.box(Vector3(0, 1.0, -1.26), Vector3(plan.w - 0.1, 2.0, 0.03), "timber", Vector3.ZERO, false)
	tm.box(SIGN, Vector3(2.3, 0.38, 0.03), "timber", Vector3.ZERO, false)
	tm.pop()


## A quad seen from both sides.
static func sheet_quad(tm: TownMesh, a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	tm.quad(a, b, c, d, "timber")
	tm.quad(d, c, b, a, "timber")


## The lamp a keeper is seen by: hung from the front beam, a little to the side.
## Without shadows, and only near you.
static func light(parent: Node, at: Vector3, yaw: float) -> void:
	var l := TownFx.light(parent, at + Basis(Vector3.UP, deg_to_rad(yaw)) * Vector3(0.32, 1.98, 1.02), Color(1.0, 0.78, 0.52), 1.0, 3.0)
	l.name = "StallLamp"
	l.omni_attenuation = 0.8
	l.light_specular = 0.2
	l.distance_fade_begin = 34.0
	l.distance_fade_length = 10.0


## The words on the board (_sign_slab). Merchants find their stall by it.
static func sign_words(parent: Node, at: Vector3, yaw: float, title: String, wares: String) -> Node3D:
	var sb := Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)), at) * _sign_at(wares)
	return Carving.cut(parent, sb * Transform3D(Basis(), Vector3(0, 0, 0.042)), title, Vector2(1.98, 0.42), "wood")


# ---------------------------------------------------------------- wood and rope

## One sawn or split board from a to b, its good face along `face`: no straight
## edge, round arrises, a little bowed (never more than max_bow), ends cut by eye.
static func plank(tm: TownMesh, a: Vector3, b: Vector3, face: Vector3, width: float, thick: float, mat: String, rng: RandomNumberGenerator, rough := 1.0, max_bow := INF) -> void:
	var length := a.distance_to(b)
	var ax := (b - a) / length
	var az := (face - ax * face.dot(ax)).normalized()
	tm.push(Transform3D(Basis(ax, az.cross(ax), az), a))
	var n := clampi(ceili(length / 0.24), 3, 12)
	var r := minf(thick * 0.36, 0.016)
	var o := Vector2(rng.randf() * 90.0 + TownMesh.SOLID_WOOD, rng.randf() * 30.0)
	var bow := clampf(rng.randfn(0.0, 0.006) * rough * minf(length, 2.0), -max_bow, max_bow)
	var skew := [rng.randfn(0.0, 0.05), rng.randfn(0.0, 0.05)]
	var rings := []
	for i in n + 1:
		var t := float(i) / n
		var e := 0.007 * rough
		var hi := width * 0.5 + rng.randf_range(-e, e)
		var lo := -width * 0.5 + rng.randf_range(-e, e)
		if (i == 0 or i == n) and rng.randf() < 0.35 * rough:     # a corner split away
			hi -= rng.randf_range(0.0, 0.2) * width
		var z := sin(t * PI) * bow
		var fz := thick * 0.5 + z + rng.randf_range(-0.002, 0.002)
		var bz := -thick * 0.5 + z
		var x := t * length
		var cs := [Vector2(lo + r, fz), Vector2(hi - r, fz), Vector2(hi, fz - r), Vector2(hi, bz + r), Vector2(hi - r, bz), Vector2(lo + r, bz), Vector2(lo, bz + r), Vector2(lo, fz - r)]
		var ring := []
		for c: Vector2 in cs:
			ring.append(Vector3(x + (c.x * float(skew[0 if i == 0 else 1]) if i in [0, n] else 0.0), c.x, c.y))
		rings.append(ring)
	const NRM := [Vector3(0, 0, 1), Vector3(0, 0.7, 0.7), Vector3(0, 1, 0), Vector3(0, 0.7, -0.7), Vector3(0, 0, -1), Vector3(0, -0.7, -0.7), Vector3(0, -1, 0), Vector3(0, -0.7, 0.7)]
	for i in n:
		var v := 0.0
		for k in 8:
			var k2 := (k + 1) % 8
			var q := [rings[i][k], rings[i + 1][k], rings[i + 1][k2], rings[i][k2]]
			var dv: float = (q[3] as Vector3).distance_to(q[0])
			tm.quad(q[0], q[1], q[2], q[3], mat, [o + Vector2(q[0].x, v), o + Vector2(q[1].x, v), o + Vector2(q[2].x, v + dv), o + Vector2(q[3].x, v + dv)], [NRM[k], NRM[k], NRM[k], NRM[k]])
			v += dv
	for i: int in [0, n]:
		var ring: Array = rings[i]
		var out := Vector3.LEFT if i == 0 else Vector3.RIGHT
		for k in range(1, 7):
			tm.tri(ring[0], ring[k], ring[k + 1], mat, [o + Vector2(0, ring[0].y), o + Vector2(ring[k].z, ring[k].y), o + Vector2(ring[k + 1].z, ring[k + 1].y)], [out, out, out])
	tm.pop()


## A pole cut in the wood and barked: never straight, knuckled where branches were.
static func pole(tm: TownMesh, a: Vector3, b: Vector3, r0: float, r1: float, rng: RandomNumberGenerator, mat := "timber", bend := 1.0) -> void:
	var n := clampi(ceili(a.distance_to(b) / 0.32), 4, 14)
	var ax := (b - a).normalized()
	var u := ax.cross(Vector3.RIGHT if absf(ax.x) < 0.8 else Vector3.UP).normalized()
	var v := ax.cross(u)
	var ph := rng.randf() * TAU
	var pts := []
	var rad := []
	for i in n + 1:
		var t := float(i) / n
		var off := sin(t * PI) * 0.022 * bend
		var wob := 0.008 * bend * (0.0 if i in [0, n] else 1.0)
		pts.append(a.lerp(b, t) + u * (cos(ph) * off + rng.randf_range(-wob, wob)) + v * (sin(ph) * off + rng.randf_range(-wob, wob)))
		rad.append(lerpf(r0, r1, t) * (rng.randf_range(1.1, 1.22) if rng.randf() < 0.22 else rng.randf_range(0.94, 1.05)))
	tm.tube(pts, rad, mat, 4)      # (x fine)
	tm.note_pole(pts, rad)
	for e: int in [0, n]:       # the axed ends
		var c: Vector3 = pts[e]
		var out := ax * (-1.0 if e == 0 else 1.0)
		for k in 8:
			var p0 := c + (u * cos(TAU * k / 8.0) + v * sin(TAU * k / 8.0)) * float(rad[e])
			var p1 := c + (u * cos(TAU * (k + 1) / 8.0) + v * sin(TAU * (k + 1) / 8.0)) * float(rad[e])
			tm.tri(c + out * 0.018, p0, p1, "wood", [], [out, out, out])


## Rope wound round a joint, with a knot and a loose end. A pole is crooked: the rope goes
## where the pole really is, and as tight as it is thick (snug = false: round r at `at`).
static func lash(tm: TownMesh, at: Vector3, axis: Vector3, r: float, rng: RandomNumberGenerator, turns := 4, rope := 0.011, snug := true) -> void:
	axis = axis.normalized()
	var on := tm.on_pole(at, axis) if snug else []
	if not on.is_empty():
		at = on[0]
		axis = on[1]
		r = minf(r, float(on[2]) + rope * 0.4)
	var u := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.8 else Vector3.UP).normalized()
	var v := axis.cross(u)
	var pts := []
	var rad := []
	var ph := rng.randf() * TAU
	var n := turns * 6
	for i in n + 1:
		var a := ph + TAU * i / 6.0
		pts.append(at + axis * ((float(i) / n - 0.5) * turns * rope * 2.1 + rng.randf_range(-0.002, 0.002)) + (u * cos(a) + v * sin(a)) * (r + rope * 0.6))
		rad.append(rope)
	tm.tube(pts, rad, "rope", 2)
	var out := (u * cos(ph) + v * sin(ph))
	var knot := at + out * (r + rope * 1.8)
	tm.blob(knot, Vector3(1.7, 1.5, 1.7) * rope, "rope", 5, 3)
	var end := knot + out * 0.02 + Vector3(rng.randf_range(-0.03, 0.03), -rng.randf_range(0.07, 0.16), 0)
	tm.tube([knot, knot + out * 0.025 + Vector3(0, -0.02, 0), end], [rope * 0.8, rope * 0.8, rope * 0.9], "rope", 3)


## A rope hanging in a curve between two points.
static func line(tm: TownMesh, a: Vector3, b: Vector3, drop: float, r := 0.008, mat := "rope") -> void:
	var pts := []
	var rad := []
	for i in 9:
		var t := i / 8.0
		pts.append(a.lerp(b, t) - Vector3(0, 4.0 * t * (1.0 - t) * drop, 0))
		rad.append(r)
	tm.tube(pts, rad, mat, 3)


# ---------------------------------------------------------------- frame

static func _posts(w: float) -> float:
	return w * 0.5 + 0.13


static func _frame(tm: TownMesh, plan: Dictionary, rng: RandomNumberGenerator) -> void:
	var w: float = plan.w
	var px := _posts(w)
	var line2: Array = ROOFS[plan.roof]
	var rear: Vector2 = line2[0]
	for sx: float in [-1.0, 1.0]:
		var top := Vector3(sx * (px + rng.randf_range(-0.03, 0.03)), BEAM_Y + rng.randf_range(0.10, 0.22), BEAM_Z - 0.12)
		var foot := Vector3(sx * (px + rng.randf_range(0.0, 0.06)), -0.12, BEAM_Z - 0.14 + rng.randf_range(-0.04, 0.04))
		pole(tm, foot, top, 0.086, 0.060, rng, "timber", 2.6)
		lash(tm, Vector3(top.x, BEAM_Y - 0.02, BEAM_Z - 0.10), Vector3.UP, 0.078, rng, 5)
		lash(tm, Vector3(top.x, BEAM_Y - 0.02, BEAM_Z - 0.06), Vector3.RIGHT, 0.086, rng, 3)
		var btop := Vector3(sx * px, rear.y + 0.08, rear.x + 0.14)
		pole(tm, Vector3(sx * (px + 0.02), -0.12, minf(-1.12, rear.x + 0.2)), btop, 0.082, 0.058, rng, "timber", 2.2)
		lash(tm, btop - Vector3(0, 0.12, 0), Vector3.UP, 0.075, rng, 4)
		# side rail, and a brace someone added after the first storm
		pole(tm, Vector3(sx * (px + 0.06), 2.42, -1.2), Vector3(sx * (px + 0.06), 2.36, BEAM_Z + 0.05), 0.04, 0.034, rng, "timber", 1.4)
		lash(tm, Vector3(sx * (px + 0.02), 2.36, BEAM_Z - 0.12), Vector3.UP, 0.08, rng, 3)
		pole(tm, Vector3(sx * px, 2.30, BEAM_Z - 0.12), Vector3(sx * (px - 0.52), BEAM_Y - 0.02, BEAM_Z - 0.06), 0.034, 0.03, rng)
		# stones wedged round the feet
		for z: float in [BEAM_Z - 0.14, -1.1]:
			for k in 4:
				var a := TAU * k / 4.0 + rng.randf()
				if z > 0.0 and sin(a) > 0.9:
					continue
				var s := rng.randf_range(0.06, 0.12)
				tm.blob(Vector3(sx * (px + 0.02) + cos(a) * 0.15, s * 0.25, z + sin(a) * 0.15), Vector3(s, s * 0.72, s * 0.9), "boulder", 5, 3)
	# beams, longer than they need to be
	pole(tm, Vector3(-px - rng.randf_range(0.18, 0.32), BEAM_Y + rng.randf_range(-0.02, 0.02), BEAM_Z), Vector3(px + rng.randf_range(0.18, 0.32), BEAM_Y, BEAM_Z), 0.054, 0.042, rng, "timber", 1.7)
	pole(tm, Vector3(-px - 0.2, rear.y - 0.05, rear.x + 0.05), Vector3(px + 0.24, rear.y - 0.05, rear.x + 0.05), 0.05, 0.042, rng)
	if plan.roof == "ridge":
		pole(tm, Vector3(-px - 0.34, 3.95, -0.18), Vector3(px + 0.3, 3.97, -0.18), 0.052, 0.046, rng)
		for sx: float in [-1.0, 1.0]:
			pole(tm, Vector3(sx * (px + 0.02), rear.y - 0.1, rear.x + 0.02), Vector3(sx * (px - 0.02), 4.12, -0.06), 0.04, 0.034, rng)
			pole(tm, Vector3(sx * (px + 0.06), BEAM_Y - 0.06, BEAM_Z + 0.02), Vector3(sx * (px + 0.02), 4.12, -0.3), 0.04, 0.034, rng)
			lash(tm, Vector3(sx * px, 3.97, -0.18), Vector3.RIGHT, 0.075, rng, 5)
	var spans: int = plan.spans
	for k in spans + 1:
		var x := lerpf(-px, px, float(k) / spans)
		if plan.roof == "hoop":
			var pts := []
			var rad := []
			for i in 13:
				var p := Sheet.curve(line2, i / 12.0)
				pts.append(Vector3(x + sin(i * 1.3 + k) * 0.01, p.y - 0.05, p.x))
				rad.append(0.027 + 0.003 * sin(i * 2.1 + k))
			tm.tube(pts, rad, "timber", 4)
		elif plan.roof == "lean" or k % spans != 0:
			for i in line2.size() - 1:
				if plan.roof == "lean" and i > 0:
					break
				if plan.roof == "ridge" and not i in [0, 2]:
					continue
				var a: Vector2 = line2[0] if plan.roof == "lean" else line2[i]
				var b: Vector2 = line2[-1] if plan.roof == "lean" else line2[i + 2]
				pole(tm, Vector3(x, a.y - 0.05, a.x), Vector3(x, b.y - 0.045, b.x + 0.06), 0.034, 0.028, rng, "timber", 0.5)
	# guy ropes at the back, pegged down
	for sx: float in [-1.0, 1.0]:
		var peg := Vector3(sx * (px + 0.38), 0.02, rear.x - 0.55)
		line(tm, Vector3(sx * (px + 0.1), rear.y - 0.02, rear.x + 0.05), peg + Vector3(0, 0.12, 0), 0.05)
		pole(tm, peg + Vector3(0, -0.1, 0.05), peg + Vector3(0, 0.2, -0.05), 0.024, 0.02, rng, "wood_dark", 0.2)


# ---------------------------------------------------------------- the cloth on top

static func _roof(tm: TownMesh, plan: Dictionary, rng: RandomNumberGenerator) -> void:
	var sheet := Sheet.new()
	sheet.plan = plan
	sheet.half = _posts(plan.w) + 0.22
	sheet.px = _posts(plan.w)
	sheet.noise.seed = rng.randi() % 9999
	sheet.noise.frequency = 1.0
	sheet.drop = rng.randf_range(0.24, 0.30)
	sheet.lay(tm, 0.0, 1.0, 0.0, plan.dye, plan.style, plan.hem, 0.0, rng)
	var th: Array = plan.throw
	sheet.lay(tm, th[2], th[3], 0.030, th[0], th[1], th[4], rng.randf_range(0.10, 0.16), rng)
	# patches over the worst holes, each from another cloth
	var dyes := [Color(0.62, 0.53, 0.38), Color(0.36, 0.28, 0.20), Color(0.44, 0.20, 0.15), Color(0.25, 0.32, 0.30), (plan.dye as Color).lightened(0.18)]
	for k in 5:
		var s := rng.randf_range(0.06, 0.92)
		if s > float(th[2]) - 0.09 and s < float(th[3]) + 0.02:
			continue
		sheet.patch(tm, s, rng.randf_range(0.30, 0.90), Vector2(rng.randf_range(0.2, 0.4), rng.randf_range(0.18, 0.34)), rng.randf_range(-0.3, 0.3), dyes[rng.randi() % dyes.size()], rng)
	# where there was cloth to spare, a side curtain, tied back to its post
	if plan.roof != "lean":
		curtain(tm, sheet.px, 1.0, plan.dye, plan.style, rng)
		if plan.back == "cloth":
			curtain(tm, sheet.px, -1.0, plan.dye, plan.style, rng)
	# the cloth is tied down: a loop over the beam at every tie, tails hanging
	for k in 5:
		var x := lerpf(-sheet.px, sheet.px, (k + 0.5) / 5.0) + rng.randf_range(-0.08, 0.08)
		lash(tm, Vector3(x, BEAM_Y + 0.004, BEAM_Z), Vector3.RIGHT, 0.076, rng, 1, 0.009)


## One stall's roof cloth: where it runs, how it sags, and what is laid on it.
class Sheet:
	var plan: Dictionary
	var half := 2.3          # half its width
	var px := 2.1            # where the posts carry it
	var drop := 0.2          # how deep it sags between the poles
	var noise := FastNoiseLite.new()

	## s across (0..1), t from the back edge (0) to the front beam (1).
	func at(s: float, t: float) -> Vector3:
		var p := curve(ROOFS[plan.roof], t)
		var x := lerpf(-half, half, s)
		var u := (x + px) / (2.0 * px)               # 0..1 between the posts
		var over := maxf(absf(x) - px, 0.0)          # out past the end pole
		var f := fposmod(clampf(u, 0.0, 0.9999) * float(plan.spans), 1.0)
		var across := 1.0 - pow(absf(f * 2.0 - 1.0), 1.7)
		if over > 0.0:
			across = 0.0
		var down := pow(sin(PI * t), 0.7)
		if plan.roof == "ridge":
			var h := t / 0.5 if t < 0.5 else (t - 0.5) / 0.5
			down = 0.62 * pow(sin(PI * h), 0.8)
		elif plan.roof == "hoop":
			down = 0.5 * pow(sin(PI * t), 0.4)
		var each := 0.75 + 0.5 * absf(noise.get_noise_2d(floorf(u * float(plan.spans)) * 7.3, 3.0)) * 2.0
		var y := p.y - drop * across * down * each
		y -= over * over * 5.5 + over * 0.35         # and there it hangs
		# folds pulled toward the ties on the front beam, soft creases everywhere
		var near := exp(-(1.0 - t) * 3.2)
		y += near * 0.016 * sin(x * 11.0 + noise.get_noise_2d(x, t * 2.0) * 4.0) * (1.0 - near * 0.6)
		y += noise.get_noise_2d(x * 1.7, t * 3.1) * 0.035 * down
		var z := p.x + noise.get_noise_2d(x * 1.1 + 40.0, t) * 0.03 * (1.0 - t)
		return Vector3(x, y, z)

	func up(s: float, t: float) -> Vector3:
		var e := 0.01
		var a := at(minf(s + e, 1.0), t) - at(maxf(s - e, 0.0), t)
		var b := at(s, minf(t + e, 1.0)) - at(s, maxf(t - e, 0.0))
		var n := b.cross(a).normalized()
		return n if n.y > 0.0 else -n

	## How far the free end hangs below the beam at x.
	func hem(kind: String, x: float, width: float, rnd: float) -> float:
		var wob := noise.get_noise_2d(x * 0.9 + rnd, 9.0)
		match kind:
			"dags":      # round tongues, no two cut alike
				var c := x / 0.36 + noise.get_noise_1d(x * 0.8 + rnd) * 0.5
				var f := fposmod(c, 1.0) * 2.0 - 1.0
				return 0.17 + wob * 0.04 + sqrt(maxf(0.0, 1.0 - pow(absf(f), 2.6))) * (0.13 + 0.07 * noise.get_noise_1d(floorf(c) * 13.7 + rnd))
			"points":    # long, soft-nosed points
				var c := x / 0.52 + noise.get_noise_1d(x * 0.7 + rnd) * 0.4
				var f := absf(fposmod(c, 1.0) * 2.0 - 1.0)
				return 0.15 + wob * 0.03 + pow(1.0 - f, 0.8) * (0.19 + 0.10 * noise.get_noise_1d(floorf(c) * 9.1 + rnd))
			"fringe":
				return 0.24 + wob * 0.05 + 0.03 * cos(x / width * TAU * 2.0)
		# ragged: a straight edge once; torn, trodden on, cut for a bandage
		var tear := maxf(0.0, noise.get_noise_2d(x * 2.6 + rnd, 31.0) - 0.22) * 0.55
		return 0.27 + wob * 0.09 - tear + noise.get_noise_1d(x * 9.0 + rnd) * 0.015

	## Lays a cloth over the roof from s0 to s1 and lets its end hang in front.
	func lay(tm: TownMesh, s0: float, s1: float, lift: float, dye: Color, style: int, kind: String, longer: float, rng: RandomNumberGenerator) -> void:
		var width := (s1 - s0) * half * 2.0
		var nx := maxi(10, ceili(width / 0.062))
		var rnd := rng.randf() * 50.0
		var t0 := 0.0 if lift == 0.0 else rng.randf_range(0.0, 0.2)
		const TOP := 13
		const HANG := 8
		var grid := []       # columns of [point, metres down the cloth, metres to the nearest edge]
		for i in nx + 1:
			var k := float(i) / nx
			var s := lerpf(s0, s1, k)
			if lift > 0.0 and i in [0, nx]:
				s += 0.0
			var x := lerpf(-half, half, s)
			var col := []
			var run := 0.0
			var last := Vector3.INF
			var side := minf(k, 1.0 - k) * width
			var from := t0 + (0.03 * noise.get_noise_2d(x * 1.4 + rnd, 5.0) if lift > 0.0 else 0.0)
			for j in TOP + 1:
				var t := lerpf(maxf(from, 0.0), 1.0, float(j) / TOP)
				var p := at(s, t) + up(s, t) * lift
				if last != Vector3.INF:
					run += p.distance_to(last)
				last = p
				col.append([p, run])
			# over the beam and down
			var long := hem(kind, x, width, rnd) + longer
			# short over the keeper, falling to the posts on either hand
			var out := maxf(absf(x) - 0.7, 0.0) / (half - 0.7)
			long *= 0.86 + 0.95 * pow(out, 1.6)
			long *= 0.35 + 0.65 * smoothstep(0.0, 0.10, side + 0.03)
			var edge: Vector3 = last
			var r := 0.055 + lift * 1.6
			for j in range(1, HANG + 1):
				var h := float(j) / HANG
				var d := h * long
				var fold := smoothstep(0.02, 0.20, d)
				var wave := sin(x * 15.0 + noise.get_noise_2d(x * 1.5, 1.0) * 5.0)     # the same folds in every layer
				var z := r * (1.0 - exp(-d * 22.0)) + fold * (0.020 * wave + 0.012 * sin(x * 31.0)) + d * 0.05
				var y := -d + r * 0.4 * (1.0 - exp(-d * 22.0))
				var p := edge + Vector3(fold * 0.012 * cos(x * 15.0), y, z)
				run += p.distance_to(last)
				last = p
				col.append([p, run])
			var total: float = run
			for q: Array in col:
				var e: float = minf(side, total - q[1])
				if t0 > 0.0 or lift > 0.0:
					e = minf(e, q[1])
				q.append(e)
			grid.append(col)
		sew(tm, grid, s0 * half * 2.0 + rnd, dye, style, width)
		if kind == "fringe":     # knotted tassels
			var x := s0
			while x < s1:
				var i := clampi(roundi((x - s0) / (s1 - s0) * nx), 0, nx)
				var foot: Vector3 = grid[i][-1][0]
				var l := rng.randf_range(0.07, 0.11)
				tm.lathe(foot + Vector3(0, -l, 0), [Vector2(0.017, 0), Vector2(0.013, l * 0.45), Vector2(0.006, l * 0.6), Vector2(0.011, l * 0.75), Vector2(0.004, l), Vector2(0, l)], 4, "rope")
				x += rng.randf_range(0.10, 0.14) / (half * 2.0)

	## A patch: a scrap of another cloth, sewn on a little crooked.
	func patch(tm: TownMesh, s: float, t: float, size: Vector2, turn: float, dye: Color, rng: RandomNumberGenerator) -> void:
		const N := 6
		var deep := 3.1          # metres of cloth from back to front, about
		var grid := []
		var cut := [rng.randf_range(-0.03, 0.03), rng.randf_range(-0.03, 0.03)]
		for i in N + 1:
			var col := []
			for j in N + 1:
				var a := Vector2((float(i) / N - 0.5) * size.x, (float(j) / N - 0.5) * size.y)
				a += Vector2(a.y * float(cut[0]) * 4.0, a.x * float(cut[1]) * 4.0)
				a = a.rotated(turn)
				var ss := clampf(s + a.x / (half * 2.0), 0.005, 0.995)
				var tt := clampf(t + a.y / deep, 0.01, 0.985)
				var p := at(ss, tt) + up(ss, tt) * 0.013
				var e := minf(minf(i, N - i) * size.x, minf(j, N - j) * size.y) / N
				col.append([p, size.y * j / N, e + 0.004])
			grid.append(col)
		sew(tm, grid, rng.randf() * 40.0, dye, 3, size.x)

	## A point on a roof line, t from 0 (back) to 1 (front beam).
	static func curve(pts: Array, t: float) -> Vector2:
		var f := clampf(t, 0.0, 1.0) * (pts.size() - 1)
		var i := mini(int(f), pts.size() - 2)
		var u := f - i
		var p0: Vector2 = pts[maxi(i - 1, 0)]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[i + 1]
		var p3: Vector2 = pts[mini(i + 2, pts.size() - 1)]
		return p1.cubic_interpolate(p2, p0, p3, u)

	## Writes a grid of cloth (columns of [point, metres down, metres to the edge]).
	static func sew(tm: TownMesh, grid: Array, u0: float, dye: Color, style: int, width: float) -> void:
		var nx := grid.size() - 1
		var ny: int = grid[0].size() - 1
		var srf := tm._surf("canvas")
		if not srf.has("c"):
			srf.c = PackedColorArray()
		# vegetable dyes, a few summers old: no colour is left quite itself
		dye = dye.lerp(Color(0.5, 0.45, 0.37), 0.3)
		var c := Color(pow(dye.r, 0.74), pow(dye.g, 0.74), pow(dye.b, 0.74)).srgb_to_linear()
		var pts := []
		var nrm := []
		for i in nx + 1:
			var pc := PackedVector3Array()
			for j in ny + 1:
				pc.append(tm.xf * (grid[i][j][0] as Vector3))
			pts.append(pc)
		for i in nx + 1:
			var nc := PackedVector3Array()
			for j in ny + 1:
				var a: Vector3 = pts[mini(i + 1, nx)][j] - pts[maxi(i - 1, 0)][j]
				var b: Vector3 = pts[i][mini(j + 1, ny)] - pts[i][maxi(j - 1, 0)]
				nc.append(b.cross(a).normalized())
			nrm.append(nc)
		for i in nx:
			for j in ny:
				for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var a := i + q.x
					var b := j + q.y
					srf.v.append(pts[a][b])
					srf.n.append(nrm[a][b])
					var across: float = grid[a][b][3] if grid[a][b].size() > 3 else width * a / nx
					srf.uv.append(Vector2(u0 + across, float(grid[a][b][1]) + 64.0 * style))
					srf.c.append(Color(c.r, c.g, c.b, clampf(float(grid[a][b][2]) / 0.3, 0.0, 1.0)))


## Added to a weave: the cloth lies on a table, the wind leaves it there (market_cloth.gdshader).
const LAID := 8
## Where the cloth lies on the counter: clear of the boards, which come up to 1.083.
const CLOTH_Y := 1.093

## A cloth over the counter: pushed about by a day's trade, its end hanging down
## the front in folds. half: half its width, x: its middle.
static func runner(tm: TownMesh, half: float, dye: Color, style: int, x := 0.0, rnd := 0.0) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = int(rnd * 100.0) + 5
	noise.frequency = 1.0
	var nx := ceili(half * 2.0 / 0.055)
	var grid := []
	for i in nx + 1:
		var k := float(i) / nx
		var px := x + lerpf(-half, half, k)
		var side := minf(k, 1.0 - k) * half * 2.0
		var hang := 0.34 + noise.get_noise_1d(px * 1.3) * 0.12
		var col := []
		var run := 0.0
		var last := Vector3.INF
		var back := 0.56 + noise.get_noise_1d(px * 0.9 + 8.0) * 0.05
		for j in 15:
			var p: Vector3
			if j <= 6:
				var z := lerpf(back, 1.435, j / 6.0)
				p = Vector3(px, CLOTH_Y + maxf(0.0, noise.get_noise_2d(px * 4.0, z * 3.0)) * 0.010, z)
			else:
				var d := (j - 6) / 8.0 * hang
				var f := smoothstep(0.03, 0.2, d)
				p = Vector3(px + f * 0.014 * cos(px * 17.0), CLOTH_Y - 0.002 - d, 1.452 + 0.022 * (1.0 - exp(-d * 30.0)) + f * (0.022 + 0.022 * sin(px * 17.0 + noise.get_noise_1d(px * 1.5) * 4.0)))
			if last != Vector3.INF:
				run += p.distance_to(last)
			last = p
			col.append([p, run])
		for q: Array in col:
			q.append(minf(side, minf(q[1], run - q[1])))
		grid.append(col)
	Sheet.sew(tm, grid, rnd * 7.0, dye, style + LAID, half * 2.0)


## Cloth hung along the side rail, gathered to the front post with a rope.
static func curtain(tm: TownMesh, px: float, side: float, dye: Color, style: int, rng: RandomNumberGenerator) -> void:
	const N := 30
	const M := 12
	var tie := 1.62 + rng.randf_range(-0.08, 0.08)
	var knot := Vector3(side * (px + 0.02), tie, BEAM_Z - 0.16)
	var grid := []
	for i in N + 1:
		var k := float(i) / N
		var col := []
		var run := 0.0
		var last := Vector3.INF
		for j in M + 1:
			var v := float(j) / M
			var rail := Vector3(side * (px + 0.10), 2.44, lerpf(0.42, BEAM_Z - 0.02, k))
			var p: Vector3
			var fold := sin(k * 34.0 + sin(k * 7.0) * 1.5)
			if v < 0.68:         # swept across to the knot
				var u := v / 0.68
				var e := u * u * (3.0 - 2.0 * u)
				var pin := knot + Vector3(side * 0.075, 0, 0) + Vector3(0, 0, (k - 0.5) * 0.10)
				p = rail.lerp(pin, e)
				p.y = lerpf(rail.y, tie, u) - 0.10 * sin(PI * u) * (1.0 - k)
				p.x += side * fold * (0.030 * (1.0 - u * 0.55))
			else:                # and loose below it
				var u := (v - 0.68) / 0.32
				p = knot + Vector3(side * (0.075 + 0.05 * u), -0.50 * u - 0.08 * u * sin(k * 5.0), (k - 0.5) * (0.10 + 0.26 * pow(u, 0.7)))
				p.x += side * fold * (0.014 + 0.028 * u)
			if last != Vector3.INF:
				run += p.distance_to(last)
			last = p
			col.append([p, run])
		for q: Array in col:
			q.append(minf(minf(k, 1.0 - k) * 1.1 + 0.004, run - q[1]))
		grid.append(col)
	Sheet.sew(tm, grid, rng.randf() * 9.0, dye, style, 1.1)
	lash(tm, knot + Vector3(side * 0.03, 0, 0), Vector3.UP, 0.115, rng, 3, 0.011, false)
	for k in 6:
		lash(tm, Vector3(side * (px + 0.08), 2.41, lerpf(0.46, BEAM_Z - 0.1, k / 5.0)), Vector3.BACK, 0.045, rng, 1, 0.008)


# ---------------------------------------------------------------- back wall

static func _back(tm: TownMesh, plan: Dictionary, rng: RandomNumberGenerator) -> void:
	var w: float = plan.w
	var sh := BoxShape3D.new()
	sh.size = Vector3(w, 2.2, 0.3)
	tm.add_shape(sh, Transform3D(Basis(), Vector3(0, 1.1, -1.12)))
	var z := -1.0
	match plan.back:
		"planks":        # whatever boards were going, tops never level
			var x := -w * 0.5
			while x < w * 0.5 - 0.06:
				var bw := minf(rng.randf_range(0.14, 0.30), w * 0.5 - x)
				var top := rng.randf_range(2.12, 2.42)
				plank(tm, Vector3(x + bw * 0.5 + rng.randfn(0, 0.006), -0.03, z), Vector3(x + bw * 0.5 + rng.randfn(0, 0.012), top, z), Vector3.BACK, bw - rng.randf_range(0.004, 0.02), 0.03,
					["boards_grey", "boards_grey", "boards"][rng.randi() % 3], rng)
				x += bw
		"logs":
			var y := 0.06
			while y < 2.2:
				var r := rng.randf_range(0.065, 0.085)
				pole(tm, Vector3(-w * 0.5 - rng.randf_range(0.02, 0.12), y, z - 0.05), Vector3(w * 0.5 + rng.randf_range(0.02, 0.12), y + rng.randfn(0, 0.01), z - 0.05), r, r * 0.92, rng, "boards_grey" if rng.randf() < 0.5 else "timber", 0.4)
				y += r * 1.86
		"wattle":
			wattle(tm, w, 0.02, 2.25, z - 0.03, rng)
		"cloth":         # an old curtain in front of rough boards
			for k in 9:
				var bx := lerpf(-w * 0.5 + 0.15, w * 0.5 - 0.15, k / 8.0)
				plank(tm, Vector3(bx, 0, z - 0.1), Vector3(bx, 2.2, z - 0.1), Vector3.BACK, 0.3, 0.03, "boards_grey", rng)
			var hang := (plan.throw[0] as Color).darkened(0.25)
			var n := ceili(w / 0.06)
			var grid := []
			for i in n + 1:
				var bx := lerpf(-w * 0.5 + 0.02, w * 0.5 - 0.02, float(i) / n)
				var col := []
				for j in 9:
					var t := j / 8.0
					var f := 0.35 + 0.65 * t
					col.append([Vector3(bx, 2.36 - 0.05 * absf(sin(bx * 4.2)) - t * (2.05 + 0.05 * sin(bx * 3.0)), z - 0.01 + f * 0.030 * sin(bx * 19.0 + sin(bx * 3.1) * 2.0)), t * 2.05, minf(minf(i, n - i) * w / n, (1.0 - t) * 2.05 + 0.02)])
				grid.append(col)
			Sheet.sew(tm, grid, 3.0, hang, 5, w)
			pole(tm, Vector3(-w * 0.5 - 0.12, 2.37, z - 0.01), Vector3(w * 0.5 + 0.12, 2.36, z - 0.01), 0.024, 0.022, rng)
			for k in 9:
				lash(tm, Vector3(lerpf(-w * 0.46, w * 0.46, k / 8.0), 2.365, z - 0.01), Vector3.RIGHT, 0.024, rng, 2, 0.007)
	if plan.back == "planks":
		for y: float in [0.45, 2.0]:
			plank(tm, Vector3(-w * 0.5 - 0.06, y + rng.randfn(0, 0.02), z - 0.04), Vector3(w * 0.5 + 0.06, y + rng.randfn(0, 0.02), z - 0.04), Vector3.FORWARD, 0.11, 0.035, "timber", rng)
	if plan.back != "cloth":
		_hanging(tm, plan, rng)
	# three little shelves on brackets cut from forked branches
	for i in 3:
		var x := -1.1 + i * 1.1
		var tilt := rng.randf_range(-0.006, 0.006)
		plank(tm, Vector3(x - 0.34, 1.508 - tilt, -0.82), Vector3(x + 0.34, 1.508 + tilt, -0.82), Vector3.UP, 0.27, 0.034, "boards", rng, 0.5)
		for sx: float in [-0.22, 0.22]:
			pole(tm, Vector3(x + sx, 1.29, -0.97), Vector3(x + sx, 1.485, -0.74), 0.015, 0.012, rng, "timber", 0.4)


## Woven hazel: upright stakes and rods passing in and out of them.
static func wattle(tm: TownMesh, w: float, y0: float, y1: float, z: float, rng: RandomNumberGenerator) -> void:
	var stakes := roundi(w / 0.38)
	for k in stakes + 1:
		var x := lerpf(-w * 0.5, w * 0.5, float(k) / stakes)
		pole(tm, Vector3(x, y0 - 0.05, z), Vector3(x + rng.randfn(0, 0.01), y1 + rng.randf_range(0.02, 0.12), z), 0.024, 0.018, rng, "timber", 0.3)
	var y := y0 + 0.03
	var row := 0
	while y < y1:
		var pts := []
		var rad := []
		for i in stakes * 2 + 1:
			var x := lerpf(-w * 0.5 - 0.05, w * 0.5 + 0.05, float(i) / (stakes * 2))
			var side := cos(PI * i * 0.5 + PI * row) if i % 2 == 0 else 0.0
			pts.append(Vector3(x, y + rng.randf_range(-0.007, 0.007), z + side * 0.028))
			rad.append(rng.randf_range(0.017, 0.022))
		tm.tube(pts, rad, "boards" if rng.randf() < 0.4 else "boards_grey", 3)
		y += rng.randf_range(0.034, 0.042)
		row += 1


# ---------------------------------------------------------------- counter

static func _counter(tm: TownMesh, plan: Dictionary, rng: RandomNumberGenerator) -> void:
	var w: float = plan.w
	var sh := BoxShape3D.new()
	sh.size = Vector3(w - 0.06, 1.0, 0.7)
	tm.add_shape(sh, Transform3D(Basis(), Vector3(0, 0.5, 0.9)))
	# the top: three or four thick planks, ends sticking out as they please, but worn
	# level: a bowed one comes up through the cloth and leaves the goods in the air
	var z := 0.49
	while z < 1.42:
		var d := rng.randf_range(0.21, 0.33)
		if 1.44 - z - d < 0.12:
			d = 1.44 - z
		plank(tm, Vector3(-w * 0.5 - rng.randf_range(0.0, 0.05), 1.045, z + d * 0.5), Vector3(w * 0.5 + rng.randf_range(0.0, 0.05), 1.045, z + d * 0.5), Vector3.UP, d - rng.randf_range(0.004, 0.012), 0.07, "boards" if rng.randf() < 0.7 else "timber", rng, 0.6, 0.001)
		z += d
	var f := 1.27
	var kind: String = plan.front
	if kind == "cart":
		_shelves(tm, w, 0.47, rng)
	elif kind != "trestle" and kind != "barrels":     # you can't see through the rest
		_shelves(tm, w, 0.0, rng)
		for sx: float in [-1.0, 1.0]:
			for k in 3:
				plank(tm, Vector3(sx * (w * 0.5 - 0.05), 0.0, 0.64 + k * 0.24), Vector3(sx * (w * 0.5 - 0.05), 1.0, 0.64 + k * 0.24), Vector3(sx, 0, 0), 0.23, 0.03, "boards_grey", rng)
	if kind in ["upright", "panels", "rails"]:      # the dark behind the gaps
		var b := Vector3.BACK
		tm.quad(Vector3(-w * 0.49, 0.03, f - 0.045), Vector3(w * 0.49, 0.03, f - 0.045), Vector3(w * 0.49, 1.0, f - 0.045), Vector3(-w * 0.49, 1.0, f - 0.045), "wood_dark", [], [b, b, b, b])
	match kind:
		"upright", "panels":
			var x := -w * 0.5
			while x < w * 0.5 - 0.05:
				var bw := minf(rng.randf_range(0.13, 0.29), w * 0.5 - x)
				var short := rng.randf_range(0.02, 0.09)
				plank(tm, Vector3(x + bw * 0.5, short, f + rng.randf_range(-0.01, 0.01)), Vector3(x + bw * 0.5 + rng.randfn(0, 0.008), 1.0, f), Vector3.BACK, bw - rng.randf_range(0.006, 0.02), 0.034,
					["boards", "boards", "boards_grey"][rng.randi() % 3], rng)
				x += bw
			for y: float in [0.24, 0.82]:
				plank(tm, Vector3(-w * 0.5, y + rng.randfn(0, 0.015), f + 0.035), Vector3(w * 0.5, y + rng.randfn(0, 0.015), f + 0.035), Vector3.BACK, 0.1, 0.035, "timber", rng)
				for k in 9:
					_nail(tm, Vector3(lerpf(-w * 0.47, w * 0.47, k / 8.0), y + rng.randf_range(-0.02, 0.02), f + 0.055))
			if kind == "panels":
				plank(tm, Vector3(-w * 0.48, 0.28, f + 0.05), Vector3(-w * 0.16, 0.78, f + 0.05), Vector3.BACK, 0.08, 0.03, "timber", rng)
				plank(tm, Vector3(w * 0.48, 0.28, f + 0.05), Vector3(w * 0.16, 0.78, f + 0.05), Vector3.BACK, 0.08, 0.03, "timber", rng)
		"rails":         # long boards on short posts, gaps between them
			for k in 4:
				var y := 0.14 + k * 0.245
				var split := rng.randf_range(-0.8, 0.8)
				for part: Vector2 in [Vector2(-w * 0.5, split - 0.01), Vector2(split + 0.01, w * 0.5)]:
					plank(tm, Vector3(part.x, y + rng.randfn(0, 0.012), f), Vector3(part.y, y + rng.randfn(0, 0.012), f), Vector3.BACK, rng.randf_range(0.18, 0.235), 0.036, "boards" if rng.randf() < 0.55 else "boards_grey", rng)
			for k in 4:
				var x := lerpf(-w * 0.47, w * 0.47, k / 3.0)
				pole(tm, Vector3(x, -0.05, f + 0.05), Vector3(x + rng.randfn(0, 0.02), 1.0, f + 0.05), 0.05, 0.044, rng, "timber", 0.6)
		"logs":
			var y := 0.05
			while y < 0.98:
				var r := rng.randf_range(0.06, 0.082)
				pole(tm, Vector3(-w * 0.5 - rng.randf_range(0.0, 0.08), y, f - 0.03), Vector3(w * 0.5 + rng.randf_range(0.0, 0.08), y, f - 0.03), r, r * 0.94, rng, "timber" if rng.randf() < 0.6 else "boards", 0.4)
				y += r * 1.86
		"wattle":
			wattle(tm, w - 0.1, 0.02, 0.96, f, rng)
		"stone":         # an old wall, three courses of it, planks on top
			for row in 4:
				var x := -w * 0.5
				while x < w * 0.5 - 0.02:
					var bw := minf(rng.randf_range(0.26, 0.55), w * 0.5 - x)
					if w * 0.5 - x - bw < 0.16:
						bw = w * 0.5 - x
					tm.hewn(Vector3(x + bw * 0.5, 0.125 + row * 0.25, f - 0.05 + rng.randf_range(-0.015, 0.015)), Vector3(bw - 0.012, 0.242, 0.2), "stone_dark" if rng.randf() < 0.3 else "stone", Vector3(0, rng.randfn(0, 1.0), rng.randfn(0, 0.5)), false)
					x += bw
		"crates":
			var n := roundi(w / 0.5)
			var s := w / n
			for k in n:
				for y: float in [0.0, 0.5]:
					TownFurniture.crate(tm, Vector3(-w * 0.5 + (k + 0.5) * s, y, f - 0.24 + rng.randf_range(-0.02, 0.02)), minf(s, 0.5) - rng.randf_range(0.005, 0.03), rng.randf_range(-3, 3))
		"barrels":
			for k in 4:
				cask(tm, Vector3(lerpf(-w * 0.5 + 0.42, w * 0.5 - 0.42, k / 3.0) + rng.randf_range(-0.05, 0.05), 0, 0.93), 0.36, 1.0, rng)
		"trestle":
			for x: float in [-w * 0.40, 0.0, w * 0.40]:
				for sz: float in [-1.0, 1.0]:
					pole(tm, Vector3(x + rng.randfn(0, 0.03), -0.05, 0.94 + sz * 0.40), Vector3(x, 1.02, 0.94 + sz * 0.12), 0.038, 0.034, rng, "timber", 0.6)
				plank(tm, Vector3(x, 0.42, 0.66), Vector3(x, 0.42, 1.22), Vector3.RIGHT, 0.09, 0.03, "boards", rng)
				lash(tm, Vector3(x, 0.94, 0.94), Vector3.BACK, 0.10, rng, 3)
			plank(tm, Vector3(-w * 0.46, 0.49, 0.95), Vector3(w * 0.46, 0.49, 0.95), Vector3.UP, 0.42, 0.035, "boards_grey", rng)
			plank(tm, Vector3(-w * 0.49, 0.95, 1.36), Vector3(w * 0.49, 0.95, 1.36), Vector3.BACK, 0.13, 0.035, "boards", rng)
		"cart":          # it came here on two wheels and never left
			for k in 3:
				plank(tm, Vector3(-w * 0.5, 0.56 + k * 0.18, f), Vector3(w * 0.5, 0.56 + k * 0.18 + rng.randfn(0, 0.01), f), Vector3.BACK, 0.17, 0.04, "boards" if k != 1 else "boards_grey", rng)
			for k in 5:
				var x := lerpf(-w * 0.47, w * 0.47, k / 4.0)
				plank(tm, Vector3(x, 0.44, f + 0.035), Vector3(x + rng.randfn(0, 0.015), 1.0, f + 0.035), Vector3.BACK, 0.08, 0.035, "timber", rng)
			for sx: float in [-1.0, 1.0]:
				wheel(tm, Vector3(sx * w * 0.27, 0.47, f + 0.13), 0.47, rng)
			plank(tm, Vector3(-w * 0.45, 0.40, f - 0.05), Vector3(w * 0.45, 0.40, f - 0.05), Vector3.BACK, 0.12, 0.09, "timber", rng)
			for k in 4:
				tm.blob(Vector3(-w * 0.27 + [-0.42, 0.42, w * 0.54 - 0.42, w * 0.54 + 0.42][k], 0.05, f + 0.13), Vector3(0.11, 0.08, 0.09), "boulder", 6, 4)
	# two iron straps over the edge of the top
	for k in 2:
		var x := lerpf(-w * 0.44, w * 0.44, float(k))
		tm.tube([Vector3(x, 1.083, 1.30), Vector3(x, 1.085, 1.42), Vector3(x, 1.07, 1.452), Vector3(x, 0.98, 1.45)], [0.012, 0.012, 0.012, 0.011], "iron", 4)


## The keeper's side of a counter: a lining of odd boards, a shelf or two, and
## what is kept there, out of the customer's sight.
static func _shelves(tm: TownMesh, w: float, y0: float, rng: RandomNumberGenerator) -> void:
	var own := RandomNumberGenerator.new()      # its own dice: the rest of the stall stays as it was
	own.seed = roundi(w * 100.0) + int(rng.state % 997)
	tm.box(Vector3(0, (y0 + 1.0) * 0.5, 1.2), Vector3(w - 0.12, 1.0 - y0, 0.02), "boards_grey", Vector3.ZERO, false, 16 + 4 + 8)
	var levels := [y0 + 0.05, 0.54] if y0 < 0.1 else [y0 + 0.05]
	for y: float in levels:
		plank(tm, Vector3(-w * 0.5 + 0.08, y, 0.93), Vector3(w * 0.5 - 0.08, y + own.randfn(0, 0.008), 0.93), Vector3.UP, 0.5, 0.032, "boards_grey", own, 0.6)
		var x := -w * 0.5 + 0.3
		while x < w * 0.5 - 0.3:
			var at := Vector3(x, y + 0.016, own.randf_range(0.86, 1.0))
			match own.randi() % 6:
				0:
					TownWares.sack(tm, at, own.randf() * 360.0, "sackcloth", 0.62)
				1:
					TownWares.bucket(tm, at, false)
				2:
					for k in 3:      # cloth folded and put by
						tm.box(at + Vector3(own.randf_range(-0.01, 0.01), 0.025 + k * 0.05, 0), Vector3(0.34, 0.044, 0.28), ["sackcloth", "leather", "sackcloth"][k], Vector3(0, own.randf_range(-6, 6), 0), false)
				3:
					tm.lathe(at, [Vector2(0.09, 0), Vector2(0.14, 0.08), Vector2(0.13, 0.2), Vector2(0.07, 0.26), Vector2(0.085, 0.3), Vector2(0, 0.29)], 9, "clay")
				4:
					TownFurniture.crate(tm, at, 0.3, own.randf_range(-9, 9))
			x += own.randf_range(0.42, 0.75)
	for x: float in [-w * 0.17, w * 0.18]:
		plank(tm, Vector3(x, y0 + 0.02, 0.72), Vector3(x, 1.0, 0.72), Vector3.FORWARD, 0.075, 0.05, "timber", own, 0.6)


## A length of the keeper's own weaving pinned up behind them, edges uneven, a
## charm or a coil hung on the pegs beside it.
static func _hanging(tm: TownMesh, plan: Dictionary, rng: RandomNumberGenerator) -> void:
	var own := RandomNumberGenerator.new()
	own.seed = roundi(plan.w * 77.0) + hash(plan.front)
	var c := lerpf((plan.throw[0] as Color).v, 0.4, 0.5)
	var dye := (plan.throw[0] as Color).lerp(Color(c, c * 0.92, c * 0.8), 0.3)
	var wide := own.randf_range(0.7, 0.95)
	var x0 := own.randf_range(-0.5, 0.0)
	var grid := []
	for i in 9:
		var u := i / 8.0
		var col := []
		for j in 7:
			var t := j / 6.0
			col.append([Vector3(x0 + u * wide, 1.42 - t * 0.78 - 0.03 * sin(u * 6.0) * t, -0.955 + 0.022 * sin(u * 9.0 + t * 2.0) * (0.3 + t)), t * 0.78, minf(minf(u, 1.0 - u) * wide, (1.0 - t) * 0.78) + 0.002])
		grid.append(col)
	Sheet.sew(tm, grid, own.randf() * 8.0, dye, 5, wide)


static func _nail(tm: TownMesh, at: Vector3) -> void:
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2), at))
	tm.lathe(Vector3.ZERO, [Vector2(0.011, 0), Vector2(0.008, 0.006), Vector2(0, 0.008)], 4, "iron")
	tm.pop()


## A coopered cask: separate staves you can count, hoops of beaten iron.
static func cask(tm: TownMesh, pos: Vector3, r: float, h: float, rng: RandomNumberGenerator) -> void:
	const STAVES := 13
	tm.push_at(pos, rng.randf() * 360.0)
	var at := func(t: float, rr: float) -> float: return (r + r * 0.17 * sin(PI * t)) * rr
	for k in STAVES:
		var a0 := TAU * k / STAVES + 0.012
		var a1 := TAU * (k + 1) / STAVES - 0.012
		var o := Vector2(TownMesh.SOLID_WOOD + rng.randf() * 80.0, rng.randf() * 20.0)
		var top := h + rng.randf_range(-0.008, 0.008)
		var out := rng.randf_range(0.99, 1.012)
		for j in 6:
			var t0 := j / 6.0
			var t1 := (j + 1) / 6.0
			var am := (a0 + a1) * 0.5
			for half: Vector2 in [Vector2(a0, am), Vector2(am, a1)]:
				var q := []
				var n := []
				var uv := []
				for c: Vector2 in [Vector2(half.x, t0), Vector2(half.y, t0), Vector2(half.y, t1), Vector2(half.x, t1)]:
					var rr: float = at.call(c.y, out if c.x == am else out * 0.985)
					q.append(Vector3(cos(c.x) * rr, c.y * top, sin(c.x) * rr))
					n.append(Vector3(cos(c.x), -0.45 * cos(PI * c.y), sin(c.x)).normalized())
					uv.append(o + Vector2(c.y * h, c.x * r))
				tm.quad(q[0], q[1], q[2], q[3], "boards", uv, n)
	tm.cyl(Vector3(0, 0.02, 0), r * 0.97, h - 0.07, "timber", 10)
	tm.lathe(Vector3.ZERO, [Vector2(r * 0.985, h - 0.004), Vector2(r * 0.94, h - 0.004), Vector2(r * 0.94, h - 0.06)], 13, "boards")      # the staves' ends and inner side
	for y: float in [0.10, 0.27, 0.73, 0.90]:
		var rr: float = at.call(y, 1.0) + 0.006
		var tilt := rng.randf_range(-0.008, 0.008)
		tm.lathe(Vector3(0, y * h + tilt, 0), [Vector2(rr - 0.004, -0.02), Vector2(rr + 0.004, -0.018), Vector2(rr + 0.004, 0.018), Vector2(rr - 0.004, 0.02)], 14, "iron")
	tm.pop()


static func wheel(tm: TownMesh, at: Vector3, r: float, rng: RandomNumberGenerator, round_ := 16, tyre := "iron") -> void:
	tm.push(Transform3D(Basis(Vector3.RIGHT, PI / 2) * Basis(Vector3.UP, rng.randf()), at))
	if round_ <= 16:      # (a farm cart has a rim of bent pieces instead: farm_things.gd)
		tm.lathe(Vector3.ZERO, [Vector2(r - 0.075, -0.03), Vector2(r - 0.012, -0.034), Vector2(r - 0.012, 0.034), Vector2(r - 0.075, 0.03), Vector2(r - 0.075, -0.03)], round_, "timber")
	tm.lathe(Vector3.ZERO, [Vector2(r - 0.014, -0.036), Vector2(r, -0.034), Vector2(r, 0.034), Vector2(r - 0.014, 0.036)], round_, tyre)
	tm.lathe(Vector3(0, -0.09, 0), [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.075, 0.04), Vector2(0.075, 0.13), Vector2(0.05, 0.19), Vector2(0.03, 0.2), Vector2(0, 0.2)], 10, "timber")
	for k in 10:
		var a := TAU * k / 10.0
		if k == 7:       # one spoke went for firewood; a stick stands in
			tm.tube([Vector3(cos(a), 0, sin(a)) * 0.05, Vector3(cos(a + 0.09), 0, sin(a + 0.09)) * (r - 0.05)], [0.013, 0.011], "boards_grey", 4)
			continue
		tm.tube([Vector3(cos(a), 0, sin(a)) * 0.05, Vector3(cos(a), 0, sin(a)) * r * 0.5, Vector3(cos(a), 0, sin(a)) * (r - 0.05)], [0.022, 0.018, 0.02], "timber", 4)
	tm.pop()


# ---------------------------------------------------------------- name board

## Where the board ended up: nobody used a level.
static func _sign_at(wares: String) -> Transform3D:
	var h := hash(wares)
	var tilt := (0.9 + float(h % 100) * 0.014) * (1.0 if h % 2 else -1.0)
	return Transform3D(Basis(Vector3.BACK, deg_to_rad(tilt)), SIGN + Vector3(float((h / 7) % 100) * 0.003 - 0.15, 0, 0))


## One worn slab with a split and chewed outline, tied to two stakes.
static func _sign_slab(tm: TownMesh, wares: String, rng: RandomNumberGenerator) -> void:
	var place := _sign_at(wares)
	for sx: float in [-1.0, 1.0]:
		var x := place.origin.x + sx * rng.randf_range(0.84, 0.95)
		pole(tm, Vector3(x, BEAM_Y - 0.24, SIGN.z - 0.075), Vector3(x + rng.randfn(0, 0.03), SIGN.y + rng.randf_range(0.33, 0.42), SIGN.z - 0.075), 0.036, 0.03, rng)
		lash(tm, Vector3(x, BEAM_Y - 0.02, SIGN.z - 0.075), Vector3.UP, 0.045, rng, 4)
		# rope through the board and round the stake
		for y: float in [0.165, -0.165]:
			var u := x - place.origin.x
			tm.tube([place * Vector3(u - 0.035, y, -0.06), place * Vector3(u - 0.03, y, 0.045), place * Vector3(u + 0.03, y + 0.01, 0.045), place * Vector3(u + 0.035, y + 0.01, -0.06)], [0.011, 0.011, 0.011, 0.011], "rope", 4)
	slab(tm, place, Vector2(1.20, 0.27), rng)


## One slab of old wood to carve a name in, its face 0.04 in front of `place`.
static func slab(tm: TownMesh, place: Transform3D, half: Vector2, rng: RandomNumberGenerator) -> void:
	Carving.slab(tm, place * Transform3D(Basis(), Vector3(0, 0, 0.0025)), Vector3(half.x * 2.0, half.y * 2.0, 0.075), "signboard", rng.randi())


# ---------------------------------------------------------------- signs of life

static func _lived_in(tm: TownMesh, wares: String, plan: Dictionary, rng: RandomNumberGenerator) -> void:
	var w: float = plan.w
	var px := _posts(w)
	# lanterns: one on the front beam, one by the back wall
	for at: Vector3 in [Vector3(1.05, BEAM_Y - 0.10, BEAM_Z - 0.2), Vector3(-px + 0.42, 2.40, -0.55)]:
		lash(tm, Vector3(at.x, BEAM_Y, BEAM_Z), Vector3.RIGHT, 0.055, rng, 2, 0.008) if at.z > 0.0 else null
		var hook := Vector3(at.x, BEAM_Y - 0.05, BEAM_Z) if at.z > 0.0 else at + Vector3(0, 0.27, 0)
		if at.z < 0.0:       # on a stick tied to the back post
			var post: Vector2 = (ROOFS[plan.roof] as Array)[0]
			var butt := Vector3(-px, 2.34, minf(-1.12, post.x + 0.17))
			pole(tm, butt - (hook - butt) * 0.12, hook + (hook - butt) * 0.10, 0.032, 0.024, rng, "timber", 0.6)
			lash(tm, butt, Vector3.UP, 0.072, rng, 4)
		tm.tube([hook, at + Vector3(0, 0.02, 0)], [0.006, 0.006], "iron", 3)
		tm.fine = 1.0
		TownFurniture.lantern(tm, at, "lantern", 0.82)
		tm.fine = 1.6
	# a string of the trade under the beam, left and right of the keeper
	line(tm, Vector3(-px, 2.80, 1.26), Vector3(-CLEAR, 2.84, 1.26), 0.05)
	line(tm, Vector3(px, 2.80, 1.26), Vector3(CLEAR, 2.84, 1.26), 0.05)
	for x: float in [-1.52, -1.28, -1.02, -0.78, 0.76, 1.34, 1.56]:
		var u := absf(x)
		if u > CLEAR + 0.05:
			_strand(tm, Vector3(x + rng.randf_range(-0.03, 0.03), 2.79, 1.26), plan.strand, rng)
	# prices, scratched on slips of wood
	for k in 3:
		tag(tm, TownWares.on_cloth(wares, w, Vector3([-w * 0.36, w * 0.07 + 0.32, w * 0.44][k], 1.088, 1.385)), rng.randf_range(-14, 14), rng)
	# the dish the money goes in, and a bell
	var dish := TownWares.on_cloth(wares, w, Vector3(-CLEAR - 0.18, 1.088, 1.36))
	tm.lathe(dish, [Vector2(0, 0), Vector2(0.05, 0), Vector2(0.078, 0.022), Vector2(0.082, 0.026), Vector2(0.066, 0.016), Vector2(0, 0.010)], 9, "wood")
	for k in 4:
		tm.cyl(dish + Vector3(cos(k * 1.9) * 0.025, 0.012 + k * 0.004, sin(k * 1.9) * 0.025), 0.013, 0.004, "brass", 6)
	# straw and chips trodden into the ground, weeds along the foot of the boards
	for k in 16:
		var p := Vector3(rng.randf_range(-w * 0.55, w * 0.55), 0.012, rng.randf_range(1.45, 1.95))
		var d := Vector3(rng.randfn(0, 1), 0, rng.randfn(0, 1)).normalized() * rng.randf_range(0.05, 0.12)
		tm.tube([p, p + d * 0.5 + Vector3(0, 0.008, 0), p + d], [0.003, 0.003, 0.002], "straw", 3)
	for k in 5:
		var side := -1.0 if k % 2 else 1.0
		tm.herb("bush", Vector3(side * (px + rng.randf_range(0.02, 0.2)), -0.02, [1.05, -0.9, 0.3, -1.3, 0.75][k] + rng.randf_range(-0.1, 0.1)), rng.randf_range(0.22, 0.42), rng.randf() * TAU)
	# what stands beside it
	if wares in ["plate", "furs", "gems", "loot", "rations", "shields", "cloth"]:
		TownFurniture.crate(tm, Vector3(px + 0.52, 0, -0.45), 0.66, rng.randf_range(0, 40))
		match wares:
			"rations", "furs":
				cat(tm, Vector3(px + 0.52, 0.665, -0.45), rng.randf() * 360.0, "fur_dark" if wares == "furs" else "fur")
			"gems":
				TownWares.pickaxe(tm, Vector3(px + 0.12, 0.02, 0.05), 90, Vector3(8, 0, 0))
			_:
				TownWares.sack(tm, Vector3(px + 0.52, 0.665, -0.45), 20, "sackcloth", 0.62)
	else:
		cask(tm, Vector3(px + 0.5, 0, -0.4), 0.29, 0.82, rng)
		TownWares.bucket(tm, Vector3(px + 0.5, 0.80, -0.4), false)
	# the keeper's stool, a broom, a cloak on a peg: somebody lives behind this counter
	TownFurniture.stool(tm, Vector3(-w * 0.32, 0, -0.35))
	TownWares.broom(tm, Vector3(w * 0.5 - 0.12, 0, -0.62), 0, 13.0)


## Things threaded on string, no longer than 0.4 m.
static func _strand(tm: TownMesh, top: Vector3, kind: String, rng: RandomNumberGenerator) -> void:
	var l := rng.randf_range(0.20, 0.36)
	var foot := top - Vector3(0, l, 0)
	tm.tube([top + Vector3(0, 0.02, 0), foot], [0.004, 0.004], "rope", 3)
	match kind:
		"irons":
			match rng.randi() % 3:
				0: TownWares.horseshoe(tm, foot, 0, Vector3(0, rng.randf_range(-40, 40), 180))
				1:        # chain
					for k in 5:
						TownFurniture._hoop(tm, foot + Vector3(0, 0.10 - k * 0.032, 0), 0.02, 0.005, true)
				_:
					tm.lathe(foot + Vector3(0, -0.06, 0), [Vector2(0.045, 0), Vector2(0.038, 0.02), Vector2(0.024, 0.06), Vector2(0.008, 0.075), Vector2(0, 0.076)], 7, "brass")
		"keys":
			for k in 3:
				var a := rng.randf_range(-0.4, 0.4)
				var d := Vector3(sin(a), -cos(a), 0)
				TownFurniture._hoop(tm, foot + d * 0.02, 0.016, 0.004, true)
				tm.tube([foot + d * 0.036, foot + d * 0.12], [0.005, 0.005], "brass" if k == 1 else "iron", 4)
				tm.box(foot + d * 0.112 + Vector3(0.012, 0, 0), Vector3(0.024, 0.018, 0.005), "brass" if k == 1 else "iron", Vector3(0, 0, rad_to_deg(a)), false)
		"beads", "charms":
			var mats := ["bone", "clay", "leather_dark", "feather_red", "wax"] if kind == "charms" else ["brass", "bone", "clay", "ink"]
			var y := l * 0.85
			while y > 0.02:
				var r := rng.randf_range(0.010, 0.019)
				tm.blob(foot + Vector3(0, y, 0), Vector3(r, r * 0.8, r), mats[rng.randi() % mats.size()], 5, 3)
				y -= r * rng.randf_range(2.0, 3.6)
			if kind == "charms":
				_feather(tm, foot, rng.randf_range(-0.2, 0.2), "feather", 0.12)
				_feather(tm, foot + Vector3(0.012, 0.01, 0), rng.randf_range(0.1, 0.5), "feather_dark", 0.10)
			else:
				tm.lathe(foot + Vector3(0, -0.03, 0), [Vector2(0, 0), Vector2(0.018, 0.015), Vector2(0.018, 0.02), Vector2(0, 0.034)], 6, "brass")
		"feathers":
			for k in 3:
				_feather(tm, foot + Vector3(0, k * 0.02, 0), (k - 1) * 0.35, ["feather", "feather_red", "feather_dark"][k], 0.15)
		"scrolls":
			TownWares.scroll(tm, foot + Vector3(0, -0.08, 0), 0, 0.26, Vector3(0, 0, 90) if rng.randf() < 0.0 else Vector3(90, 0, 0))
		"herbs":
			tm.herb("bundle", foot + Vector3(0, 0.05, 0), 0.75, rng.randf() * TAU, tm.Herbs.petal(rng))
		"tails":
			tm.tube([foot + Vector3(0, 0.05, 0), foot + Vector3(0.008, -0.04, 0), foot + Vector3(-0.006, -0.13, 0.01), foot + Vector3(0.012, -0.21, 0)], [0.012, 0.03, 0.036, 0.006], ["fur", "fur_dark", "fur_pale"][rng.randi() % 3], 5)
		"crystals":
			tm.push(Transform3D(Basis(Vector3.BACK, rng.randf_range(-0.2, 0.2)), foot))
			tm.lathe(Vector3(0, -0.09, 0), [Vector2(0, 0), Vector2(0.017, 0.03), Vector2(0.02, 0.07), Vector2(0, 0.10)], 4, ["gem_blue", "gem_violet", "gem_green"][rng.randi() % 3])
			tm.pop()
		"onions":
			var y := l * 0.8
			while y > -0.02:
				var a := rng.randf() * TAU
				var r := rng.randf_range(0.026, 0.036)
				tm.lathe(foot + Vector3(cos(a) * 0.02, y - r, sin(a) * 0.02), [Vector2(0, 0), Vector2(r * 0.8, r * 0.35), Vector2(r, r * 0.9), Vector2(r * 0.6, r * 1.55), Vector2(r * 0.12, r * 2.0), Vector2(0, r * 2.4)], 6, ["bread", "clay", "garlic"][rng.randi() % 3])
				y -= 0.042
		"tackle":
			if rng.randf() < 0.5:     # a pulley block
				tm.blob(foot, Vector3(0.05, 0.065, 0.03), "wood", 7, 4)
				tm.tube([foot + Vector3(0, 0.0, -0.035), foot + Vector3(0, 0, 0.035)], [0.014, 0.014], "iron", 5)
			else:
				tm.tube([foot + Vector3(0, 0.03, 0), foot + Vector3(0, -0.05, 0), foot + Vector3(0.03, -0.09, 0), foot + Vector3(0.062, -0.06, 0), foot + Vector3(0.066, -0.025, 0)], [0.008, 0.009, 0.010, 0.008, 0.003], "iron", 4)
		"ribbons":
			var dye: Color = [Color(0.55, 0.16, 0.18), Color(0.18, 0.34, 0.45), Color(0.66, 0.5, 0.2), Color(0.3, 0.42, 0.24)][rng.randi() % 4]
			var grid := []
			for i in 4:
				var col := []
				for j in 7:
					var t := j / 6.0
					var a := t * 1.6 + rng.randf() * 0.05
					var x := (i / 3.0 - 0.5) * 0.09
					col.append([top + Vector3(cos(a) * x + 0.02 * sin(t * 6.0), -t * (l + 0.05), sin(a) * x), t * l, minf(minf(i, 3 - i) * 0.03 + 0.012, (1.0 - t) * l + 0.01)])
				grid.append(col)
			Sheet.sew(tm, grid, rng.randf() * 9.0, dye, 0, 0.09)


static func _feather(tm: TownMesh, at: Vector3, lean: float, mat: String, l: float) -> void:
	tm.push(Transform3D(Basis(Vector3.BACK, lean) * Basis().scaled(Vector3(1, 1, 0.2)), at))
	tm.lathe(Vector3(0, -l, 0), [Vector2(0, 0), Vector2(0.012, l * 0.18), Vector2(0.016, l * 0.5), Vector2(0.009, l * 0.8), Vector2(0.002, l), Vector2(0, l)], 5, mat)
	tm.pop()


const FURS := {"fur": Color(0.52, 0.34, 0.20), "fur_dark": Color(0.27, 0.22, 0.19), "fur_pale": Color(0.70, 0.64, 0.54)}


## A hide with the fur on, legs and all, in the XY plane facing +Z, head up.
## drape(p) moves each point of it to where it lies.
static func hide(tm: TownMesh, xf: Transform3D, s: float, mat: String, rng: RandomNumberGenerator, drape := Callable()) -> void:
	const AROUND := 40
	const RINGS := 6
	tm.push(xf)
	var jag := []
	for i in AROUND:
		jag.append(rng.randf_range(-0.05, 0.05))
	var grid := []
	for i in AROUND + 1:
		var a := TAU * i / AROUND
		var rr: float = 1.0 + float(jag[i % AROUND])
		for leg: float in [PI * 0.24, PI * 0.76, PI * 1.22, PI * 1.78]:
			rr += 0.36 * exp(-pow(angle_difference(a, leg) * 3.1, 2.0))
		rr += 0.30 * exp(-pow(angle_difference(a, PI * 0.5) * 4.0, 2.0)) + 0.42 * exp(-pow(angle_difference(a, PI * 1.5) * 7.0, 2.0))
		var reach := Vector2(cos(a) * 0.25, sin(a) * 0.34) * rr * s
		var col := []
		for j in RINGS + 1:
			var t := float(j) / RINGS
			var p := Vector3(reach.x * t, reach.y * t, 0.045 * s * (1.0 - t * t) + 0.012 + 0.008 * sin(a * 5.0) * t)
			if drape.is_valid():
				p = drape.call(p)
			col.append([p, 2.0 - reach.y * t, reach.length() * (1.0 - t) + 0.004, reach.x * t * (1.0 + 0.25 * t * sin(a))])
		grid.append(col)
	Sheet.sew(tm, grid, rng.randf() * 9.0, FURS.get(mat, FURS.fur), 6, TAU * 0.24 * s)
	tm.pop()


## Hides laid one on the other, legs hanging out of the pile.
static func hides(tm: TownMesh, p: Vector3, rng: RandomNumberGenerator, n: int, s := 0.85) -> void:
	for k in n:
		var y := 0.012 + k * 0.034
		var lie := func(q: Vector3) -> Vector3:
			var d := Vector2(q.x, q.y).length() / s
			return Vector3(q.x, q.y, q.z + y - minf(y, maxf(0.0, d - 0.24) * 0.42) + 0.006 * sin(q.x * 40.0))
		hide(tm, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, -PI / 2), p + Vector3(rng.randfn(0, 0.02), 0, rng.randfn(0, 0.015))), s * rng.randf_range(0.9, 1.05), ["fur", "fur_pale", "fur_dark"][(k + n) % 3], rng, lie)


## A chart on the wall: thumbed, curling, one corner gone. Coast, hills, a road
## of dashes and the place somebody marked.
static func chart(tm: TownMesh, p: Vector3, size: Vector2, rng: RandomNumberGenerator, nailed := true) -> void:
	tm.push_at(p, 0.0, Vector3(0, 0, rng.randf_range(-3, 3)))
	var grid := []
	for i in 15:
		var col := []
		for j in 11:
			var u := i / 14.0
			var v := j / 10.0
			var e := minf(minf(u, 1.0 - u) * size.x, minf(v, 1.0 - v) * size.y)
			var curl := pow(absf(u - 0.5) * 2.0, 4.0) * 0.05 + pow(v, 6.0) * 0.06
			col.append([Vector3((u - 0.5) * size.x, (0.5 - v) * size.y, 0.014 + curl + 0.004 * sin(u * 9.0 + v * 4.0)), v * size.y, e + 0.006])
		grid.append(col)
	Sheet.sew(tm, grid, rng.randf() * 9.0, Color(0.66, 0.55, 0.37), 0, size.x)
	var ink := func(pts: Array, r: float, mat := "ink") -> void:
		var out := []
		var rad := []
		for q: Vector2 in pts:
			var u := q.x + 0.5
			var v := 0.5 - q.y
			out.append(Vector3(q.x * size.x, q.y * size.y, 0.0165 + pow(absf(u - 0.5) * 2.0, 4.0) * 0.05 + pow(v, 6.0) * 0.06 + 0.004 * sin(u * 9.0 + v * 4.0)))
			rad.append(r * rng.randf_range(0.7, 1.3))
		tm.tube(out, rad, mat, 2)
	var coast := []
	var y := rng.randf_range(-0.1, 0.12)
	for i in 23:
		y += rng.randf_range(-0.055, 0.055) - y * 0.12
		coast.append(Vector2(lerpf(-0.44, 0.40, i / 22.0), y))
	ink.call(coast, 0.0035)
	ink.call(coast.map(func(q: Vector2) -> Vector2: return q - Vector2(0, 0.045)), 0.0016)
	for k in 6:         # hills
		var c := Vector2(rng.randf_range(-0.36, 0.30), rng.randf_range(0.18, 0.38))
		ink.call([c + Vector2(-0.035, 0), c + Vector2(-0.008, 0.06), c + Vector2(0.004, 0.062), c + Vector2(0.04, -0.005)], 0.0025)
	for k in 9:         # the road
		var a := Vector2(-0.34 + k * 0.07, -0.30 + 0.055 * k + 0.03 * sin(k * 1.4))
		ink.call([a, a + Vector2(0.032, 0.02)], 0.003, "feather_red")
	var x := Vector2(0.31, 0.20)
	ink.call([x + Vector2(-0.025, -0.035), x + Vector2(0.025, 0.035)], 0.005, "feather_red")
	ink.call([x + Vector2(-0.025, 0.035), x + Vector2(0.025, -0.035)], 0.005, "feather_red")
	var rose := []
	for k in 13:
		rose.append(Vector2(0.33, -0.31) + Vector2(cos(TAU * k / 12.0) * 0.06, sin(TAU * k / 12.0) * 0.06 * size.x / size.y))
	ink.call(rose, 0.0018)
	ink.call([Vector2(0.33, -0.42), Vector2(0.33, -0.19)], 0.0025)
	ink.call([Vector2(0.26, -0.31), Vector2(0.40, -0.31)], 0.0018)
	for sx: float in ([-1.0, 1.0] if nailed else []):
		tm.blob(Vector3(sx * size.x * 0.45, size.y * 0.44, 0.045), Vector3(0.012, 0.012, 0.012), "iron", 5, 3)
	tm.pop()


## A breastplate on a stand: a keel down the front, rolled neck, lames below,
## shoulder plates on straps, dents.
static func cuirass(tm: TownMesh, p: Vector3, yaw: float, metal: String) -> void:
	tm.push_at(p, yaw)
	pole(tm, Vector3.ZERO, Vector3(0, 0.34, 0), 0.022, 0.02, RandomNumberGenerator.new(), "timber", 0.4)
	tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.12, 0), Vector2(0.115, 0.022), Vector2(0.03, 0.035), Vector2(0, 0.035)], 9, "timber")
	const A := 30
	var prof := [Vector2(0.150, 0.0), Vector2(0.147, 0.03), Vector2(0.158, 0.09), Vector2(0.183, 0.17), Vector2(0.196, 0.24), Vector2(0.190, 0.30), Vector2(0.166, 0.35), Vector2(0.120, 0.385), Vector2(0.088, 0.40), Vector2(0.084, 0.412)]
	var shape := func(k: int, j: int) -> Vector3:
		var a := TAU * k / A
		var r: Vector2 = prof[j]
		var x := cos(a) * r.x
		var z := sin(a) * r.x * 0.66
		z += maxf(0.0, sin(a)) * 0.030 * pow(absf(sin(a)), 14.0) * sin(PI * clampf(r.y / 0.36, 0.0, 1.0))
		var arm := pow(absf(cos(a)), 6.0) * smoothstep(0.20, 0.33, r.y) * smoothstep(0.42, 0.34, r.y)
		return Vector3(x * (1.0 - 0.20 * arm), 0.24 + r.y, z)
	for k in A:
		for j in prof.size() - 1:
			var q := []
			var n := []
			for c: Vector2i in [Vector2i(k, j), Vector2i(k + 1, j), Vector2i(k + 1, j + 1), Vector2i(k, j + 1)]:
				q.append(shape.call(c.x, c.y))
				var du: Vector3 = shape.call(c.x + 1, c.y) - shape.call(c.x - 1, c.y)
				var dv: Vector3 = shape.call(c.x, mini(c.y + 1, prof.size() - 1)) - shape.call(c.x, maxi(c.y - 1, 0))
				n.append(dv.cross(du).normalized())
			tm.quad(q[0], q[1], q[2], q[3], metal, [], n)
	tm.push(Transform3D(Basis().scaled(Vector3(1, 1, 0.68)), Vector3.ZERO))
	for k in 3:         # the skirt of lames, each under the last
		tm.lathe(Vector3(0, 0.205 - k * 0.042, 0), [Vector2(0.158 + k * 0.012, 0), Vector2(0.162 + k * 0.012, 0.004), Vector2(0.149 + k * 0.012, 0.052)], 14, metal)
	tm.lathe(Vector3(0, 0.262, 0), [Vector2(0.150, 0), Vector2(0.158, 0.008), Vector2(0.158, 0.026), Vector2(0.150, 0.034)], 14, "leather_dark")
	tm.pop()
	tm.blob(Vector3(0, 0.279, 0.106), Vector3(0.022, 0.018, 0.008), "brass", 6, 3)
	var neck := []
	var nr := []
	for k in 17:
		neck.append(Vector3(cos(TAU * k / 16.0) * 0.086, 0.652, sin(TAU * k / 16.0) * 0.060))
		nr.append(0.009)
	tm.tube(neck, nr, metal, 4)
	for sx: float in [-1.0, 1.0]:
		for k in 3:
			tm.push(Transform3D(Basis(Vector3.BACK, -sx * (0.55 + k * 0.30)) * Basis().scaled(Vector3(1, 1, 1.05)), Vector3(sx * (0.150 + k * 0.026), 0.575 - k * 0.030, 0)))
			tm.lathe(Vector3.ZERO, [Vector2(0.082 - k * 0.006, 0), Vector2(0.078 - k * 0.006, 0.022), Vector2(0.055, 0.045), Vector2(0, 0.054)], 9, metal)
			tm.pop()
		tm.tube([Vector3(sx * 0.10, 0.63, 0.045), Vector3(sx * 0.115, 0.60, 0.085), Vector3(sx * 0.12, 0.55, 0.112)], [0.010, 0.010, 0.010], "leather", 4)
		tm.blob(Vector3(sx * 0.118, 0.555, 0.116), Vector3(0.012, 0.012, 0.006), "brass", 5, 3)
	tm.pop()


## A helmet that has been worn. kinds: 0 kettle hat, 1 barbute, 2 nasal helm with cheek plates.
static func helm(tm: TownMesh, p: Vector3, yaw: float, metal: String, kind: int) -> void:
	tm.push_at(p, yaw, Vector3(0, 0, [2.0, -1.5, 0.0][kind]))
	match kind:
		0:
			tm.lathe(Vector3.ZERO, [Vector2(0.215, 0.012), Vector2(0.222, 0.018), Vector2(0.205, 0.035), Vector2(0.150, 0.070), Vector2(0.138, 0.082), Vector2(0.135, 0.125), Vector2(0.112, 0.185), Vector2(0.060, 0.222), Vector2(0, 0.236)], 14, metal)
			tm.lathe(Vector3.ZERO, [Vector2(0.148, 0.068), Vector2(0.196, 0.032), Vector2(0.212, 0.014)], 14, metal)
			for k in 10:
				var a := TAU * k / 10.0
				tm.blob(Vector3(cos(a) * 0.140, 0.095, sin(a) * 0.140), Vector3(0.008, 0.008, 0.008), "brass", 4, 2)
			tm.tube([Vector3(0, 0.075, -0.142), Vector3(0, 0.17, -0.122), Vector3(0, 0.232, -0.045), Vector3(0, 0.243, 0.0), Vector3(0, 0.232, 0.045), Vector3(0, 0.17, 0.122), Vector3(0, 0.075, 0.142)], [0.008, 0.010, 0.013, 0.014, 0.013, 0.010, 0.008], metal, 4)
		1:
			tm.push(Transform3D(Basis().scaled(Vector3(0.88, 1, 1.08)), Vector3.ZERO))
			tm.lathe(Vector3.ZERO, [Vector2(0.142, 0.0), Vector2(0.135, 0.03), Vector2(0.137, 0.12), Vector2(0.140, 0.19), Vector2(0.122, 0.25), Vector2(0.078, 0.295), Vector2(0.03, 0.315), Vector2(0, 0.32)], 14, metal)
			tm.pop()
			# the T of the face: dark inside, a rolled edge round it
			var hole := [Vector2(-0.018, 0.0), Vector2(-0.020, 0.13), Vector2(-0.075, 0.150), Vector2(-0.082, 0.185), Vector2(-0.018, 0.180), Vector2(0, 0.165), Vector2(0.018, 0.180), Vector2(0.082, 0.185), Vector2(0.075, 0.150), Vector2(0.020, 0.13), Vector2(0.018, 0.0)]
			var on := func(q: Vector2, out: float) -> Vector3: return Vector3(q.x, q.y, sqrt(maxf(0.0, 1.0 - pow(q.x / 0.123, 2.0))) * 0.151 + out)
			for q: Array in [[0, 1, 9, 10], [2, 3, 4, 1], [4, 5, 9, 1], [5, 6, 8, 9], [6, 7, 8, 8]]:
				tm.quad(on.call(hole[q[0]], 0.004), on.call(hole[q[1]], 0.004), on.call(hole[q[2]], 0.004), on.call(hole[q[3]], 0.004), "void", [], [Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK])
			tm.tube(hole.map(func(q: Vector2) -> Vector3: return on.call(q, 0.003)), hole.map(func(_q: Vector2) -> float: return 0.0055), "brass", 3)
			tm.tube([Vector3(0, 0.19, 0.152), Vector3(0, 0.27, 0.115), Vector3(0, 0.323, 0.0), Vector3(0, 0.27, -0.115), Vector3(0, 0.12, -0.15)], [0.006, 0.010, 0.013, 0.010, 0.006], metal, 4)
		_:
			tm.lathe(Vector3.ZERO, [Vector2(0.140, 0.08), Vector2(0.146, 0.085), Vector2(0.146, 0.110), Vector2(0.139, 0.116), Vector2(0.128, 0.175), Vector2(0.094, 0.238), Vector2(0.040, 0.282), Vector2(0.012, 0.30), Vector2(0.010, 0.33), Vector2(0, 0.335)], 14, metal)
			for k in 4:       # riveted bands
				var a := TAU * k / 4.0 + PI * 0.25
				var d := Vector3(cos(a), 0, sin(a))
				tm.tube([d * 0.144 + Vector3(0, 0.10, 0), d * 0.133 + Vector3(0, 0.175, 0), d * 0.099 + Vector3(0, 0.238, 0), d * 0.044 + Vector3(0, 0.284, 0)], [0.008, 0.008, 0.008, 0.007], "brass", 3)
			tm.tube([Vector3(0, 0.12, 0.146), Vector3(0, 0.06, 0.160), Vector3(0, 0.02, 0.158)], [0.011, 0.012, 0.018], metal, 4)
			for sx: float in [-1.0, 1.0]:
				tm.push(Transform3D(Basis(Vector3.UP, sx * PI * 0.36) * Basis().scaled(Vector3(1, 1, 0.22)), Vector3(sx * 0.128, 0.0, 0.052)))
				tm.lathe(Vector3.ZERO, [Vector2(0, 0), Vector2(0.030, 0.012), Vector2(0.044, 0.05), Vector2(0.040, 0.09), Vector2(0, 0.095)], 8, metal)
				tm.pop()
			tm.lathe(Vector3.ZERO, [Vector2(0.142, 0.0), Vector2(0.136, 0.04), Vector2(0.138, 0.084)], 14, "mail")
	tm.pop()


## A smoked ham in its net, hung by the hock.
static func ham(tm: TownMesh, top: Vector3, s: float, rng: RandomNumberGenerator) -> void:
	const SHAPE := [Vector2(0, 0), Vector2(0.066, 0.012), Vector2(0.118, 0.07), Vector2(0.140, 0.16), Vector2(0.128, 0.26), Vector2(0.088, 0.36), Vector2(0.050, 0.44), Vector2(0.036, 0.52), Vector2(0.040, 0.555), Vector2(0, 0.56)]
	var hock := top - Vector3(0, 0.16, 0)
	line(tm, top + Vector3(0, 0.03, 0), hock, 0.0, 0.007)
	tm.push(Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), rng.randf() * TAU, rng.randf_range(0.05, 0.12))) * Basis.from_scale(Vector3(s, s, s * 0.74)), hock - Vector3(0, 0.55 * s, 0)))
	tm.lathe(Vector3.ZERO, SHAPE, 9, "leather", Vector3(0.05, 0, 0))
	tm.blob(Vector3(0.05, 0.57, 0), Vector3(0.026, 0.03, 0.03), "bone", 6, 3)
	lash(tm, Vector3(0.046, 0.50, 0), Vector3.UP, 0.036, rng, 2, 0.007)
	for k in 6:
		var pts := []
		var rad := []
		for i in range(1, 8):
			var a := TAU * k / 6.0 + i * 0.16
			pts.append(Vector3(0.05 * pow(SHAPE[i].y / 0.56, 2.0) + cos(a) * (SHAPE[i].x + 0.003), SHAPE[i].y, sin(a) * (SHAPE[i].x + 0.003)))
			rad.append(0.0045)
		tm.tube(pts, rad, "rope", 2)
	for i in [2, 4]:
		var pts := []
		var rad := []
		for k in 13:
			var a := TAU * k / 12.0
			pts.append(Vector3(0.05 * pow(SHAPE[i].y / 0.56, 2.0) + cos(a) * (SHAPE[i].x + 0.003), SHAPE[i].y + 0.006 * sin(a * 3.0), sin(a) * (SHAPE[i].x + 0.003)))
			rad.append(0.0045)
		tm.tube(pts, rad, "rope", 2)
	tm.pop()


static func skull(tm: TownMesh, p: Vector3, yaw: float, s := 1.0) -> void:
	tm.push(Transform3D(Basis(Vector3.UP, deg_to_rad(yaw)).scaled(Vector3.ONE * s), p))
	tm.blob(Vector3(0, 0.105, -0.018), Vector3(0.070, 0.066, 0.088), "bone", 8, 5)
	tm.blob(Vector3(0, 0.072, 0.042), Vector3(0.050, 0.046, 0.034), "bone", 7, 4)      # cheeks and jaw
	tm.lathe(Vector3(0, 0.0, 0.030), [Vector2(0, 0), Vector2(0.036, 0.0), Vector2(0.041, 0.02), Vector2(0.040, 0.05), Vector2(0, 0.055)], 7, "bone")
	for sx: float in [-1.0, 1.0]:
		tm.blob(Vector3(sx * 0.024, 0.092, 0.066), Vector3(0.0165, 0.0150, 0.012), "void", 6, 3)
		tm.tube([Vector3(sx * 0.008, 0.112, 0.074), Vector3(sx * 0.026, 0.114, 0.070), Vector3(sx * 0.047, 0.104, 0.052)], [0.006, 0.007, 0.006], "bone", 4)
	tm.lathe(Vector3(0, 0.058, 0.070), [Vector2(0.009, 0), Vector2(0.006, 0.010), Vector2(0, 0.020)], 3, "void")
	for k in 6:
		tm.blob(Vector3(-0.0225 + k * 0.009, 0.034, 0.0705 - 0.008 * pow(absf(k - 2.5) / 2.5, 2.0)), Vector3(0.0042, 0.0085, 0.004), "feather", 4, 2)
	tm.tube([Vector3(-0.028, 0.0335, 0.064), Vector3(0, 0.0335, 0.0735), Vector3(0.028, 0.0335, 0.064)], [0.0016, 0.0016, 0.0016], "void", 3)
	tm.pop()


## A mail shirt on its bar: heavy, sleeves hanging, hem cut in steps.
static func hauberk(tm: TownMesh, hook: Vector3) -> void:
	tm.push_at(hook)
	tm.tube([Vector3(-0.36, 0.0, 0.10), Vector3(0, 0.02, 0.10), Vector3(0.36, 0.0, 0.10)], [0.016, 0.018, 0.016], "timber", 4)
	tm.tube([Vector3(0, 0, -0.02), Vector3(0, 0.01, 0.10)], [0.014, 0.012], "iron", 4)
	tm.push(Transform3D(Basis().scaled(Vector3(1, 1, 0.42)), Vector3(0, -0.72, 0.11)))
	tm.lathe(Vector3.ZERO, [Vector2(0.235, 0), Vector2(0.228, 0.02), Vector2(0.215, 0.20), Vector2(0.200, 0.38), Vector2(0.212, 0.54), Vector2(0.205, 0.64), Vector2(0.14, 0.71), Vector2(0.075, 0.745), Vector2(0.07, 0.73)], 14, "mail")
	tm.pop()
	for sx: float in [-1.0, 1.0]:
		tm.tube([Vector3(sx * 0.13, -0.055, 0.11), Vector3(sx * 0.24, -0.10, 0.11), Vector3(sx * 0.315, -0.22, 0.115), Vector3(sx * 0.345, -0.36, 0.12)], [0.052, 0.068, 0.066, 0.072], "mail", 6)
	for k in 9:
		var x := lerpf(-0.20, 0.20, k / 8.0)
		tm.blob(Vector3(x, -0.725, 0.11 + 0.095 * sqrt(1.0 - pow(x / 0.235, 2.0))), Vector3(0.024, 0.030, 0.008), "mail", 5, 3)
	tm.tube([Vector3(-0.07, 0.015, 0.125), Vector3(0, -0.045, 0.165), Vector3(0.07, 0.015, 0.125)], [0.009, 0.009, 0.009], "leather", 4)
	tm.pop()


## A slip of wood leaning on its own little foot, marks scratched into it.
static func tag(tm: TownMesh, at: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	tm.push_at(at, yaw, Vector3(-18, 0, rng.randf_range(-3, 3)))
	plank(tm, Vector3(-0.065, 0.045, 0), Vector3(0.065, 0.045, 0), Vector3.BACK, 0.085, 0.012, "boards_grey", rng, 0.4)
	for k in rng.randi_range(2, 4):
		var x := -0.035 + k * 0.02
		tm.box(Vector3(x, 0.048, 0.0075), Vector3(0.005, rng.randf_range(0.03, 0.045), 0.002), "ink", Vector3(0, 0, rng.randf_range(-12, 12)), false)
	tm.tube([Vector3(0.01, 0.04, -0.008), Vector3(0.01, -0.004, -0.04)], [0.005, 0.005], "wood", 3)
	tm.pop()


## The market's cats, asleep on whatever is warm.
static func cat(tm: TownMesh, at: Vector3, yaw: float, mat: String) -> void:
	tm.push_at(at, yaw)
	var pts := []
	var rad := []
	for i in 11:       # curled up: haunch to shoulder round a ring
		var t := i / 10.0
		var a := lerpf(-0.5, 3.6, t)
		pts.append(Vector3(cos(a) * 0.105, 0.075 + 0.012 * sin(t * PI), sin(a) * 0.09))
		rad.append(0.02 + 0.07 * pow(sin(PI * clampf(t * 0.86 + 0.1, 0.0, 1.0)), 0.55))
	tm.tube(pts, rad, mat, 7)
	var head := Vector3(0.095, 0.075, -0.065)
	tm.blob(head, Vector3(0.052, 0.045, 0.05), mat, 8, 5)
	tm.blob(head + Vector3(0.045, -0.012, 0.012), Vector3(0.02, 0.016, 0.02), mat, 6, 3)
	for s: float in [-1.0, 1.0]:
		tm.lathe(head + Vector3(-0.004, 0.03, s * 0.027), [Vector2(0.018, 0), Vector2(0.010, 0.022), Vector2(0, 0.040)], 4, mat)
	var tail := []
	var tr := []
	for i in 8:
		var a := lerpf(-0.7, -3.4, i / 7.0)
		tail.append(Vector3(cos(a) * 0.17, 0.028, sin(a) * 0.15))
		tr.append(lerpf(0.026, 0.012, i / 7.0))
	tm.tube(tail, tr, mat, 5)
	tm.pop()
