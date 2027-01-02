class_name TownWork
extends RefCounted
## What the people of the towns do with their hands: dipping candles, weaving,
## mending nets, stirring the pot, sleeping. A place of work is a pair of
## points `work_<kind>` in the town's model (tools/towns/yard.py, `post`):
## where they stand, and what they face. Also what walkers carry about.
##
## Hands are given as (yaw, height, reach) round the body, + yaw to the left
## (PoseDriver, "rh" and "lh").

const VrmFace := preload("res://scripts/characters/vrm_face.gd")
const SEATED := ["weave", "lap", "sit", "table"]
const SIT := {"thigh_l": Vector3(1.5, 0, -0.07), "thigh_r": Vector3(1.5, 0, 0.07), "knee_l": Vector3(-1.5, 0, 0), "knee_r": Vector3(-1.5, 0, 0)}
## On the back, one arm flung out.
const ASLEEP := {
	"spine": Vector3(0.0, 0, 0.04), "chest": Vector3(-0.04, 0, 0), "head": Vector3(-0.05, 0.55, 0.08),
	"thigh_l": Vector3(1.55, 0, -0.10), "thigh_r": Vector3(1.58, 0, 0.16), "knee_l": Vector3(-0.06, 0, 0), "knee_r": Vector3(-0.12, 0, 0),
	"shoulder_l": Vector3(-0.05, 0, -0.95), "shoulder_r": Vector3(-0.05, 0, 0.22), "elbow_l": Vector3(0.10, 0, 0), "elbow_r": Vector3(0.12, 0, 0),
	"hand_l": Vector3.ZERO, "hand_r": Vector3.ZERO,
}
## Who goes on with it after dark.
const BY_NIGHT := {"candlewake": ["dip", "sit", "press"], "stillreed": ["fish", "sleep"], "nevertide": []}

const WOOD := Color(0.36, 0.25, 0.16)
const ROPE := Color(0.55, 0.46, 0.32)
const WAX := Color(0.90, 0.80, 0.58)
const REED := Color(0.62, 0.55, 0.30)
const IRON := Color(0.20, 0.19, 0.20)

static var _meshes := {}
static var _mat: StandardMaterial3D


## The places of work of a town, [kind, Transform3D in the town].
static func places(plan: Dictionary) -> Array:
	var out := []
	for key: String in plan.spots:
		if not key.begins_with("work_"):
			continue
		var pts: Array = plan.spots[key]
		for i in range(0, pts.size() - 1, 2):
			var at := _v(pts[i])
			var to := _v(pts[i + 1]) - at
			out.append([key.trim_prefix("work_"), Transform3D(Basis.looking_at(Vector3(to.x, 0, to.z)), at)])
	return out


static func _v(p: Array) -> Vector3:
	return Vector3(p[0], p[1], p[2])


## Puts somebody to it. They are not moved by anything from now on.
static func begin(a: Adventurer, kind: String, at: Transform3D, seed_: int) -> void:
	a.global_transform = at
	a.set_meta("work", kind)
	a.set_meta("planted", true)             # feet on the ground, though nothing moves them (CharacterLook, PoseDriver)
	a.set_meta("beat", fposmod(seed_ * 0.618, 1.0) * TAU)
	a.velocity = Vector3.ZERO
	a.set_physics_process(false)
	_own(a)
	var c := a.get_node_or_null("Combatant")
	if c:
		c.set_physics_process(false)        # nobody at work fights
	if SEATED.has(kind):
		var worn: Node = a.look.get_node_or_null("VrmBody")
		if worn:
			worn.lap(true)
	var d: PoseDriver = a.look.get_driver()
	if kind == "sleep" and d:
		d.lie = ASLEEP
		d.begin_wake(true)
		VrmFace.shut_eyes(a, true)
	var held := _held(kind, a.get_meta("town_id"))
	if held:
		a.add_child(held)
		a.set_meta("held", held)


## Something to carry along the ways, or nothing.
static func load_up(a: Adventurer, i: int) -> void:
	var how: String = ["", "carry", "", "shoulder"][i % 4]
	if how == "":
		return
	_own(a)
	a.set_meta("work", how)
	a.set_meta("beat", float(i))
	var held := _held(how, a.get_meta("town_id"))
	a.add_child(held)
	a.set_meta("held", held)


static func _own(a: Adventurer) -> void:
	var c := a.get_node_or_null("Combatant")
	if c:
		c.set_process(false)                # it drops any pose it didn't ask for


## One moment of the work. `look_to`: somebody close by to glance at, in the world, or INF.
static func act(a: Adventurer, t: float, look_to: Vector3) -> void:
	var kind: String = a.get_meta("work", "")
	var d: PoseDriver = a.look.get_driver() if a.look else null
	if kind == "" or kind == "sleep" or d == null:
		return
	t += float(a.get_meta("beat"))
	var p := {"_name": "work_" + kind}
	if SEATED.has(kind):
		p.merge(SIT)
	var s := sin(t * 1.6)
	var c := cos(t * 1.6)
	match kind:
		"dip":
			var h := 1.16 + 0.19 * clampf(s * 1.6, -1.0, 1.0)      # down, a wait, up, a wait
			p.merge({"rh": Vector3(-0.48, h, 0.52), "lh": Vector3(0.48, h, 0.52), "spine": Vector3(-0.16, 0, 0), "head": Vector3(-0.28, 0, 0)})
		"press":
			var h := 0.93 + 0.05 * sin(t * 2.4)
			p.merge({"rh": Vector3(-0.30 + 0.2 * c * 0.4, h, 0.52), "lh": Vector3(0.30 + 0.2 * c * 0.4, h, 0.52), "spine": Vector3(-0.36 - 0.05 * sin(t * 2.4), 0.06 * c, 0), "head": Vector3(-0.12, 0, 0)})
		"sew":
			var up := pow(maxf(s, 0.0), 1.5)
			p.merge({"rh": Vector3(-0.22 - 0.25 * up, 0.96 + 0.32 * up, 0.52 - 0.12 * up), "lh": Vector3(0.34, 0.95, 0.52), "spine": Vector3(-0.30, -0.08 * up, 0), "head": Vector3(-0.18, -0.1 * up, 0)})
		"hammer":
			var beat := fposmod(t * 0.95, 1.0)
			var up := 0.0 if fposmod(t * 0.95, 7.0) > 5.0 else (smoothstep(0.0, 0.62, beat) if beat < 0.62 else 1.0 - smoothstep(0.62, 0.74, beat))
			p.merge({"rh": Vector3(-0.28 - 0.15 * up, 0.98 + 0.42 * up, 0.50 - 0.10 * up), "lh": Vector3(0.42, 0.92, 0.50), "spine": Vector3(-0.26 + 0.08 * up, 0, 0), "head": Vector3(-0.20, 0.05, 0)})
		"smith":                            # the arm goes as OutpostWork says, so that it and the ring are one thing
			var up: float = a.get_meta("arm", 0.0)
			p.merge({"rh": Vector3(-0.24 - 0.22 * up, 1.055 + 0.565 * up, 0.50 - 0.12 * up), "lh": Vector3(0.42, 1.02, 0.46), "spine": Vector3(-0.24 + 0.14 * up, -0.10 * up, 0), "head": Vector3(-0.24, 0.05, 0)})
		"saw":
			var out: float = a.get_meta("arm", 0.0)
			p.merge({"rh": Vector3(-0.22, 0.965 - 0.075 * out, 0.30 + 0.24 * out), "lh": Vector3(0.50, 0.84, 0.62), "spine": Vector3(-0.34 - 0.05 * out, 0.10 * out, 0), "head": Vector3(-0.22, 0.05, 0)})
		"table":                            # a mug, a word, a hand that helps the word along
			var turn := fposmod(t * 0.11, 1.0)
			var sip := smoothstep(0.0, 0.05, turn) * (1.0 - smoothstep(0.13, 0.18, turn))
			var talk := smoothstep(0.35, 0.40, turn) * (1.0 - smoothstep(0.62, 0.68, turn))
			p.merge({"rh": Vector3(-0.34 + 0.20 * sip, 0.90 + 0.34 * sip, 0.46 - 0.22 * sip), "lh": Vector3(0.42, 0.88 + talk * (0.14 + 0.05 * sin(t * 4.3)), 0.44 + 0.05 * talk * sin(t * 2.9)), "spine": Vector3(-0.14 + 0.10 * sip, 0.05 * sin(t * 0.5), 0)})
			p["head"] = Vector3(-0.04 + 0.16 * sip + 0.05 * talk * sin(t * 5.0), (1.0 - sip) * 0.6 * signf(sin(t * 0.37 + 0.6)) * smoothstep(0.1, 0.4, absf(sin(t * 0.37 + 0.6))), 0)
		"stir":
			p.merge({"rh": Vector3(-0.12 + 0.16 * c, 1.10, 0.50 + 0.05 * s), "shoulder_l": Vector3(-0.15, 0, -0.55), "elbow_l": Vector3(1.5, 0, 0), "spine": Vector3(-0.14, 0, 0), "head": Vector3(-0.24, 0, 0)})
		"sweep":
			p.merge({"rh": Vector3(-0.20 + 0.22 * s, 1.22, 0.32), "lh": Vector3(0.34 + 0.30 * s, 0.94, 0.40), "spine": Vector3(-0.14, 0.18 * s, 0), "head": Vector3(-0.22, 0, 0)})
		"fish":
			var tug := 0.05 * maxf(0.0, sin(t * 0.7)) * absf(sin(t * 5.0))
			p.merge({"rh": Vector3(-0.35, 0.98, 0.28), "lh": Vector3(0.10, 1.13 + tug, 0.46), "head": Vector3(-0.12, 0.12 * sin(t * 0.31), 0)})
		"weave":
			p.merge({"rh": Vector3(-0.38 + 0.30 * s, 0.86 + 0.10 * maxf(c, 0.0), 0.50), "lh": Vector3(0.38 + 0.30 * s, 0.86 + 0.10 * maxf(-c, 0.0), 0.50), "spine": Vector3(-0.12, 0.10 * s, 0), "head": Vector3(-0.14, 0.12 * s, 0)})
		"lap":
			var up := pow(maxf(s, 0.0), 1.4)
			p.merge({"rh": Vector3(-0.28 - 0.3 * up, 0.70 + 0.20 * up, 0.36), "lh": Vector3(0.28, 0.70 + 0.03 * c, 0.34), "spine": Vector3(-0.22, 0, 0), "head": Vector3(-0.34, 0.05 * s, 0)})
		"sit":
			var warm := sin(float(a.get_meta("beat")) * 7.0) > 0.0
			if warm:
				p.merge({"rh": Vector3(-0.28, 0.80 + 0.012 * s, 0.50), "lh": Vector3(0.28, 0.80 - 0.012 * s, 0.50), "spine": Vector3(-0.20, 0, 0)})
			else:
				p.merge({"rh": Vector3(-0.40, 0.58, 0.42), "lh": Vector3(0.40, 0.58, 0.42), "spine": Vector3(-0.06, 0, 0)})
			p["head"] = Vector3(-0.08, 0.35 * sin(t * 0.23), 0)
		"mourn":                            # hands folded, the head down; now and then a breath, a look up
			var up := smoothstep(0.80, 0.86, sin(t * 0.21)) * 0.30
			p.merge({"rh": Vector3(-0.10, 0.90, 0.27), "lh": Vector3(0.12, 0.93, 0.29), "spine": Vector3(-0.07 - 0.012 * sin(t * 0.9), 0, 0), "head": Vector3(-0.42 + up, 0.05 * sin(t * 0.17), 0.03)})
		"kneel":                            # on one knee, busy with something small before it
			p.merge({"thigh_l": Vector3(1.4, 0, -0.1), "knee_l": Vector3(-1.5, 0, 0), "thigh_r": Vector3(0.0, 0, 0.1), "knee_r": Vector3(-1.6, 0, 0), "ankle_r": Vector3(0.6, 0, 0),
				"rh": Vector3(-0.16 + 0.03 * s, 0.56 + 0.04 * c, 0.44), "lh": Vector3(0.18, 0.55, 0.42), "spine": Vector3(-0.30 - 0.03 * s, 0, 0), "head": Vector3(-0.26, 0.05 * s, 0)})
		"wind":                             # a crank turned with both hands, a rest every few turns
			var on := 0.0 if fposmod(t, 13.0) > 10.5 else 1.0
			var a0 := t * 2.6 * on
			p.merge({"rh": Vector3(-0.18, 1.00 + 0.17 * sin(a0), 0.48 + 0.10 * cos(a0)), "lh": Vector3(0.18, 1.00 + 0.17 * sin(a0), 0.48 + 0.10 * cos(a0)), "spine": Vector3(-0.20 - 0.08 * cos(a0), 0, 0), "head": Vector3(-0.10, 0, 0)})
		"fly":                              # a line that pulls, both hands on it, the eyes far up
			var tug := 0.06 * sin(t * 1.1) + 0.03 * sin(t * 2.7)
			p.merge({"rh": Vector3(-0.12, 1.12 - tug, 0.36 - tug), "lh": Vector3(0.10, 1.36 + tug, 0.46), "spine": Vector3(0.10 + 0.5 * tug, 0.08 * sin(t * 0.6), 0), "head": Vector3(0.36, 0.22 * sin(t * 0.33), 0)})
		"marvel":                           # looking up at something great, a hand over the eyes for a while
			var shade := smoothstep(0.1, 0.3, sin(t * 0.27))
			p.merge({"head": Vector3(0.30, 0.30 * sin(t * 0.29), 0), "spine": Vector3(0.05, 0.06 * sin(t * 0.29), 0)})
			if shade > 0.0:
				p["rh"] = Vector3(-0.30, lerpf(0.86, 1.62, shade), lerpf(0.20, 0.24, shade))
		"talk":                             # a word, a hand that helps it along
			var say := smoothstep(0.0, 0.4, sin(t * 0.45))
			p.merge({"rh": Vector3(-0.30, 0.95 + say * (0.18 + 0.05 * sin(t * 4.1)), 0.30 + 0.05 * say * sin(t * 2.9)), "lh": Vector3(0.20, 0.96, 0.26), "head": Vector3(-0.04 + 0.05 * say * sin(t * 4.7), 0.12 * sin(t * 0.5), 0)})
		"carry":
			p.merge({"rh": Vector3(-0.42, 1.02, 0.40), "lh": Vector3(0.42, 1.02, 0.40), "spine": Vector3(0.07, 0, 0)})
			_browsing(a, p, t)
		"look", "pick":                     # something is taken up, turned in the light and put back; "pick": out of a low barrow
			var turn := fposmod(t * 0.12, 1.0)
			var down := smoothstep(0.02, 0.14, turn) * (1.0 - smoothstep(0.18, 0.30, turn)) + smoothstep(0.66, 0.78, turn) * (1.0 - smoothstep(0.82, 0.94, turn))
			var up := smoothstep(0.18, 0.30, turn) * (1.0 - smoothstep(0.66, 0.78, turn))
			var low := 1.0 if kind == "pick" else 0.0
			var spin := sin(t * 1.7) * up
			p.merge({"rh": Vector3(-0.42 + 0.26 * down + 0.26 * up + 0.07 * spin, 0.98 + 0.34 * up - (0.04 + 0.32 * low) * down, 0.34 + 0.22 * down + 0.02 * up),
				"lh": Vector3(0.40 - 0.18 * up, 0.96 - 0.06 * low * down + 0.24 * up, 0.40 - 0.06 * up),
				"spine": Vector3(-0.08 - (0.20 + 0.28 * low) * down + 0.05 * up, 0.10 * sin(t * 0.4) * (1.0 - up), 0),
				"head": Vector3(-0.20 - 0.10 * down + 0.02 * up, 0.38 * sin(t * 0.75) * (1.0 - up) * (1.0 - down), 0.14 * spin)})
			_show(a, turn > 0.16 and turn < 0.80)
		"reach":                            # a sack lifted from the cart, felt for its weight in both hands, set down again
			var turn := fposmod(t * 0.13, 1.0)
			var up := smoothstep(0.10, 0.26, turn) * (1.0 - smoothstep(0.70, 0.86, turn))
			var feel := 0.05 * absf(sin(t * 2.6)) * up
			p.merge({"rh": Vector3(-0.22, 0.90 + 0.24 * up + feel, 0.54 - 0.18 * up), "lh": Vector3(0.22, 0.90 + 0.24 * up + feel, 0.54 - 0.18 * up),
				"spine": Vector3(-0.32 + 0.30 * up, 0.12 * sin(t * 0.5) * up, 0), "head": Vector3(-0.22 + 0.06 * up, 0.22 * sin(t * 0.9) * up, 0)})
		"weigh":                            # a hand on the pan, eyes on the arm of the scales and down again
			var up := smoothstep(-0.2, 0.5, sin(t * 0.6))
			p.merge({"rh": Vector3(-0.16, 0.92 + 0.02 * s, 0.52), "lh": Vector3(0.40, 0.90 + 0.42 * up, 0.30 - 0.05 * up), "spine": Vector3(-0.12 + 0.07 * up, 0, 0), "head": Vector3(-0.26 + 0.58 * up, 0.12 * up, 0)})
		"chat", "answer":                   # by turns: one tells it with both hands, the other nods, arms folded
			var telling := smoothstep(-0.25, 0.25, sin(Time.get_ticks_msec() * 0.00045)) * (1.0 if kind == "chat" else -1.0) + (0.0 if kind == "chat" else 1.0)
			var h := absf(sin(t * 1.9)) * telling
			p.merge({"rh": Vector3(lerpf(0.10, -0.34, telling), 1.10 + 0.16 * h, lerpf(0.24, 0.40, telling)), "lh": Vector3(lerpf(-0.06, 0.36, telling), 1.05 + 0.12 * absf(sin(t * 1.3)) * telling, lerpf(0.27, 0.38, telling)), "spine": Vector3(-0.02 - 0.04 * telling, 0.06 * sin(t * 0.7) * telling, 0)})
			p["head"] = Vector3(0.03 - 0.10 * (1.0 - telling) * maxf(sin(t * 2.6), 0.0) * float(fposmod(t, 5.0) < 2.2) + 0.03 * telling * sin(t * 3.1), 0.10 * telling * sin(t * 0.9), 0.05 * (1.0 - telling))
		"shoulder":
			p.merge({"rh": Vector3(-0.68, 1.39, 0.31), "spine": Vector3(-0.10, 0, 0)})
			_browsing(a, p, t)
			p["spine"] = (p["spine"] as Vector3) * 0.6 + Vector3(-0.05, 0, 0.05)      # bent under it, the head out of its way
			p["head"] = (p.get("head", Vector3.ZERO) as Vector3) * 0.7 + Vector3(0.03, 0, 0.13)
	if look_to != Vector3.INF and kind in ["sit", "lap", "fish", "stir", "weave", "talk", "wind"]:
		var to := a.global_basis.inverse() * (look_to - a.global_position)
		var yaw := atan2(-to.x, -to.z)
		if absf(yaw) < 1.5:
			p["head"] = Vector3(0.02, clampf(yaw, -0.85, 0.85), 0)
	d.weight = 1.0
	d.set_pose(p, {"hammer": 16.0, "smith": 30.0, "saw": 22.0}.get(kind, 7.0))
	_hold(a, kind, t)


## What they pick up is only there while it is in their hand.
static func _show(a: Adventurer, on: bool) -> void:
	if a.has_meta("held"):
		(a.get_meta("held") as Node3D).visible = on


## Somebody laden who stands before goods: they bend to one thing, then to the next.
static func _browsing(a: Adventurer, p: Dictionary, t: float) -> void:
	if not a.has_meta("browsing"):
		return
	var near := smoothstep(-0.3, 0.5, sin(t * 0.8))
	p["spine"] = Vector3(0.05 - 0.22 * near, 0.22 * sin(t * 0.35), 0)
	p["head"] = Vector3(-0.10 - 0.16 * near, 0.42 * sin(t * 0.35 + 0.5), 0)


## Keeps what they hold in their hands.
static func _hold(a: Adventurer, kind: String, t: float) -> void:
	if not a.has_meta("held"):
		return
	var held: Node3D = a.get_meta("held")
	var back := a.global_transform.affine_inverse()
	var r: Vector3 = back * (a.look.get_slot("hand_r") as Node3D).global_position
	var l: Vector3 = back * (a.look.get_slot("hand_l") as Node3D).global_position
	match kind:
		"dip":
			held.position = (r + l) * 0.5 + Vector3(0, -0.03, -0.05)
			held.basis = _along((l - r).normalized(), Vector3.UP)
		"hammer":
			var up := clampf((r.y - 0.98) / 0.42, 0.0, 1.0)
			held.position = r + Vector3(0, -0.02, -0.03)
			held.basis = Basis(Vector3.RIGHT, lerpf(-0.15, 1.15, up))
		"smith":
			held.position = r + Vector3(0, -0.02, -0.03)
			held.basis = Basis(Vector3.RIGHT, lerpf(-0.15, 1.25, clampf((r.y - 1.19) / 0.52, 0.0, 1.0)))
		"saw":
			held.position = r + Vector3(0, -0.02, -0.04)
			held.basis = Basis(Vector3.RIGHT, -0.30)
		"table":
			held.position = r + Vector3(0, -0.06, -0.05)
			held.basis = Basis(Vector3.RIGHT, 0.9 * clampf((r.y - 1.0) / 0.24, 0.0, 1.0))
		"stir":
			_reach(held, r + Vector3(0, 0.12, 0.05), Vector3(0.06 * cos(t * 1.6), 0.70, -0.82 + 0.06 * sin(t * 1.6)))
		"sweep":
			var end := Vector3(-0.55 * sin(t * 1.6) - 0.1, 0.03, -0.92)
			_reach(held, r + (r - end).normalized() * 0.22, end)
		"fish":
			_reach(held, r - (l - r).normalized() * 0.25, l + (l - r).normalized())
		"lap":
			held.position = Vector3(0, 0.55, -0.30)
		"look", "pick":
			held.position = r + Vector3(0.0, 0.045, -0.035)
			held.basis = Basis(Vector3.UP, t * 1.3)
		"reach":
			held.position = (r + l) * 0.5 + Vector3(0, 0.03, -0.05)
		"carry":
			held.position = (r + l) * 0.5 + Vector3(0, -0.02, -0.04)
		"shoulder":
			var top: Vector3 = back * (a.look.get_slot("shoulder_r") as Node3D).global_position
			held.position = top + Vector3(0.03, 0.065, 0.0)


static func _along(x: Vector3, up: Vector3) -> Basis:
	var z := x.cross(up).normalized()
	return Basis(x, z.cross(x).normalized(), z)


## A long thing from its butt to its end; made along -Z, one metre is one metre.
static func _reach(n: Node3D, from: Vector3, to: Vector3) -> void:
	n.position = from
	n.basis = Basis.looking_at(to - from, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.RIGHT)


# ------------------------------------------------------------------ the things themselves

static func _held(kind: String, town: String) -> MeshInstance3D:
	var key := kind + ("_" + town if kind in ["carry", "shoulder", "lap"] else "")
	if not _meshes.has(key):
		_meshes[key] = _make(key)
	if _meshes[key] == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "Held"
	mi.mesh = _meshes[key]
	mi.visibility_range_end = 45.0
	return mi


static func _paint() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.9
	return _mat


static func _make(key: String) -> ArrayMesh:
	var parts := []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var rod := func(pts: Array, radii: Array, col: Variant, sides := 7) -> void:
		parts.append([BeyondShapes.tube(pts, radii, sides, col, rng.randi() % 99, 0.18), Vector3.ZERO, _paint()])
	match key:
		"dip":
			rod.call([Vector3(-0.42, 0, 0), Vector3(-0.1, 0.012, 0), Vector3(0.42, 0, 0)], [0.013, 0.015, 0.012], WOOD)
			for i in 7:
				var x := -0.27 + i * 0.09
				var long := rng.randf_range(0.30, 0.38)
				rod.call([Vector3(x, 0.01, 0), Vector3(x, -0.07, 0)], [0.003, 0.003], ROPE, 4)
				rod.call([Vector3(x, -0.06, 0), Vector3(x, -0.10, 0), Vector3(x, -long * 0.7, 0), Vector3(x, -long, 0)], [0.006, 0.015, 0.020, 0.013], WAX.darkened(rng.randf() * 0.12), 8)
		"hammer":
			rod.call([Vector3(0, 0, 0.10), Vector3(0, 0, -0.05), Vector3(0, 0, -0.25)], [0.016, 0.013, 0.015], WOOD)
			rod.call([Vector3(0, 0.075, -0.24), Vector3(0, 0.06, -0.24), Vector3(0, -0.05, -0.24), Vector3(0, -0.085, -0.24)], [0.024, 0.030, 0.029, 0.034], WOOD.lightened(0.18), 9)
		"smith":
			rod.call([Vector3(0, 0, 0.12), Vector3(0, 0, -0.08), Vector3(0, 0, -0.31)], [0.018, 0.014, 0.016], WOOD)
			rod.call([Vector3(0, 0.080, -0.30), Vector3(0, 0.03, -0.30), Vector3(0, -0.03, -0.30), Vector3(0, -0.035, -0.30), Vector3(0, -0.075, -0.30)], [0.013, 0.030, 0.029, 0.036, 0.034], IRON.lightened(0.10), 8)
		"saw":                              # a bow saw: blade below, the frame over it, a cord to keep it taut
			rod.call([Vector3(0, -0.02, 0.02), Vector3(0, -0.02, -0.34), Vector3(0, -0.02, -0.70)], [0.006, 0.012, 0.006], IRON.lightened(0.35), 4)
			for z: float in [0.02, -0.70]:
				rod.call([Vector3(0, -0.07, z), Vector3(0, 0.10, z * 0.99), Vector3(0, 0.27, z)], [0.013, 0.015, 0.012], WOOD.lightened(0.1))
			rod.call([Vector3(0, 0.10, 0.02), Vector3(0, 0.10, -0.70)], [0.012, 0.012], WOOD.lightened(0.05))
			rod.call([Vector3(0, 0.26, 0.02), Vector3(0, 0.25, -0.34), Vector3(0, 0.26, -0.70)], [0.004, 0.006, 0.004], ROPE, 5)
		"table":                            # a mug of staves
			rod.call([Vector3(0, -0.055, 0), Vector3(0, -0.05, 0), Vector3(0, 0.055, 0), Vector3(0, 0.06, 0), Vector3(0, 0.058, 0), Vector3(0, 0.02, 0)], [0.004, 0.046, 0.040, 0.040, 0.034, 0.004], WOOD.lightened(0.10), 12)
			for y: float in [-0.03, 0.035]:
				rod.call([Vector3(0, y - 0.006, 0), Vector3(0, y + 0.006, 0)], [0.0475 - 0.03 * (y + 0.05) * 0.6, 0.0475 - 0.03 * (y + 0.05) * 0.6], IRON, 12)
			rod.call([Vector3(0.040, 0.035, 0), Vector3(0.075, 0.025, 0), Vector3(0.078, -0.015, 0), Vector3(0.045, -0.03, 0)], [0.008, 0.008, 0.008, 0.008], WOOD, 6)
		"stir":
			rod.call([Vector3(0, 0, 0), Vector3(0.008, 0, -0.3), Vector3(0, 0, -0.62)], [0.013, 0.010, 0.012], WOOD)
			rod.call([Vector3(0, 0, -0.60), Vector3(0, 0, -0.64), Vector3(0, 0, -0.70), Vector3(0, 0, -0.73)], [0.012, 0.035, 0.036, 0.012], WOOD.lightened(0.08), 8)
		"sweep":
			rod.call([Vector3(0, 0, 0), Vector3(0.01, 0, -0.7), Vector3(0, 0, -1.25)], [0.015, 0.013, 0.015], WOOD)
			rod.call([Vector3(0, 0, -1.12), Vector3(0, 0, -1.18), Vector3(0, 0, -1.22)], [0.025, 0.034, 0.030], ROPE, 8)
			for i in 26:
				var a := i * 2.4
				var q := 0.03 + 0.075 * sqrt(i / 26.0)
				rod.call([Vector3(cos(a) * 0.018, sin(a) * 0.018, -1.16), Vector3(cos(a) * q, sin(a) * q * 0.6, -1.50 - rng.randf() * 0.07)], [0.007, 0.003], REED.darkened(rng.randf() * 0.3), 4)
		"fish":
			rod.call([Vector3(0, 0, 0), Vector3(0, 0, -0.9), Vector3(0, 0.05, -1.9), Vector3(0, -0.03, -2.7)], [0.017, 0.013, 0.008, 0.003], [WOOD, REED.darkened(0.2), REED, REED])
			rod.call([Vector3(0, -0.03, -2.7), Vector3(0, -1.6, -2.45), Vector3(0, -3.6, -1.95)], [0.002, 0.002, 0.002], Color(0.8, 0.8, 0.72), 3)
		"lap_stillreed":                    # the bottom of a basket, its ribs still standing
			for i in 4:
				var ring := []
				var rr := []
				for k in 15:
					var a := k * TAU / 14.0
					ring.append(Vector3(cos(a) * (0.10 + i * 0.025), i * 0.022 + 0.01, sin(a) * (0.10 + i * 0.025)))
					rr.append(0.014)
				rod.call(ring, rr, REED.darkened(0.08 * (i % 2)), 6)
			for k in 14:
				var a := k * TAU / 14.0
				rod.call([Vector3(0, 0, 0), Vector3(cos(a) * 0.10, 0.01, sin(a) * 0.10), Vector3(cos(a) * 0.18, 0.11, sin(a) * 0.18), Vector3(cos(a + 0.1) * 0.22, 0.24 + rng.randf() * 0.07, sin(a + 0.1) * 0.22)], [0.005, 0.006, 0.005, 0.003], REED.lightened(rng.randf() * 0.15), 4)
		"lap_nevertide":                    # a net, gathered over the knees
			for i in 16:
				var a := rng.randf_range(-0.5, 0.5)
				var x := rng.randf_range(-0.20, 0.20)
				rod.call([Vector3(x - 0.10, 0.03, 0.12), Vector3(x, 0.07 + rng.randf() * 0.03, 0.02), Vector3(x + a * 0.2, 0.05, -0.12), Vector3(x + a * 0.3, -0.12, -0.21), Vector3(x + a * 0.4, -0.34 - rng.randf() * 0.12, -0.23)], [0.006, 0.008, 0.007, 0.006, 0.004], Color(0.42, 0.47, 0.42).darkened(rng.randf() * 0.3), 4)
			for i in 6:
				rod.call([Vector3(-0.24, 0.05 - i * 0.075, -0.10 - minf(i, 2) * 0.055), Vector3(0, 0.03 - i * 0.075, -0.13 - minf(i, 2) * 0.055), Vector3(0.24, 0.05 - i * 0.075, -0.10 - minf(i, 2) * 0.055)], [0.004, 0.005, 0.004], Color(0.46, 0.50, 0.44), 4)
		"carry_candlewake":                 # a tray of candles
			rod.call([Vector3(-0.27, 0, 0.13), Vector3(-0.27, 0, -0.16), Vector3(0.27, 0, -0.16), Vector3(0.27, 0, 0.13), Vector3(-0.27, 0, 0.13)], [0.018, 0.018, 0.018, 0.018, 0.018], WOOD)
			for i in 6:
				rod.call([Vector3(-0.27, 0, -0.13 + i * 0.05), Vector3(0, 0.004, -0.13 + i * 0.05), Vector3(0.27, 0, -0.13 + i * 0.05)], [0.016, 0.018, 0.016], WOOD.lightened(rng.randf() * 0.12), 6)
			for i in 15:
				var h := rng.randf_range(0.12, 0.26)
				var at := Vector3(-0.21 + (i % 5) * 0.105, 0.015, -0.11 + (i / 5) * 0.10) + Vector3(rng.randf_range(-0.015, 0.015), 0, 0)
				rod.call([at, at + Vector3(0, h * 0.6, 0), at + Vector3(0, h, 0)], [0.029, 0.026, 0.018], WAX.darkened(rng.randf() * 0.15), 8)
		"goods_apple":
			var red := Color(0.62, 0.13, 0.09)
			parts.append([BeyondShapes.lathe([[-0.034, 0.024, red.darkened(0.25)], [-0.012, 0.046, red], [0.016, 0.046, red.lightened(0.06)], [0.034, 0.024, Color(0.55, 0.42, 0.14)]], 12, 3, 0.05, 0, 0.0, false), Vector3.ZERO, _paint()])
			rod.call([Vector3(0, 0.028, 0), Vector3(0.006, 0.058, 0)], [0.003, 0.004], WOOD, 5)
		"goods_gem":                        # a cut stone in a wooden foot
			var blue := Color(0.32, 0.38, 0.78)
			parts.append([BeyondShapes.lathe([[-0.045, 0.026, WOOD], [-0.030, 0.034, WOOD.lightened(0.1)], [-0.022, 0.024, blue.darkened(0.3)], [0.028, 0.036, blue], [0.078, 0.008, blue.lightened(0.35)]], 6, 3, 0.0, 0, 0.0, false), Vector3.ZERO, _paint()])
		"goods_cloth":                      # a small bolt of dyed wool
			rod.call([Vector3(-0.11, 0, 0), Vector3(-0.105, 0, 0), Vector3(0.105, 0, 0), Vector3(0.11, 0, 0)], [0.012, 0.042, 0.042, 0.012], Color(0.45, 0.20, 0.26), 12)
			rod.call([Vector3(-0.15, 0, 0), Vector3(0.15, 0, 0)], [0.011, 0.011], WOOD, 7)
		"goods_sack":                       # a small sack of meal, tied at the neck
			var flax := Color(0.62, 0.54, 0.40)
			parts.append([BeyondShapes.lathe([[-0.09, 0.07, flax.darkened(0.2)], [-0.07, 0.115, flax.darkened(0.08)], [0.0, 0.13, flax], [0.07, 0.10, flax], [0.115, 0.035, flax.darkened(0.15)], [0.125, 0.032, ROPE], [0.16, 0.06, flax.lightened(0.05)]], 16, 4, 0.08, 7, 0.04, false), Vector3.ZERO, _paint()])
		"carry_market", "carry_farm":       # apples in a basket; at the outpost's farms the flags off a cut reed
			parts.append([BeyondShapes.lathe([[-0.10, 0.13, REED.darkened(0.45)], [-0.04, 0.175, REED.darkened(0.35)], [0.05, 0.20, REED.darkened(0.35)], [0.10, 0.205, REED.darkened(0.3)], [0.115, 0.19, REED.darkened(0.4)]], 18, 5, 0.02, 0, 0.0, false), Vector3.ZERO, _paint()])
			for row in 8:                     # withies in and out of the stakes, every row the other way about
				var y := -0.092 + row * 0.027
				var wide := lerpf(0.137, 0.203, sqrt(clampf((y + 0.10) / 0.18, 0.0, 1.0)))
				var withy := []
				for k in 33:
					withy.append(Vector3(cos(k * TAU / 32.0), 0, sin(k * TAU / 32.0)) * (wide + 0.007 * (1.0 if (k / 2 + row) % 2 == 0 else -1.0)) + Vector3(0, y, 0))
				rod.call(withy, withy.map(func(_p: Vector3) -> float: return 0.0125), REED.lightened(0.10 if row % 2 == 0 else -0.06), 5)
			for ring: Array in [[0.118, 0.212, 0.015], [-0.10, 0.135, 0.012]]:
				var hoop := []
				for k in 25:
					hoop.append(Vector3(cos(k * TAU / 24.0) * ring[1], ring[0], sin(k * TAU / 24.0) * ring[1]))
				rod.call(hoop, hoop.map(func(_p: Vector3) -> float: return ring[2]), REED.darkened(0.15), 6)
			var bow := []
			for k in 13:
				bow.append(Vector3(0, 0.10 + sin(k * PI / 12.0) * 0.20, -cos(k * PI / 12.0) * 0.205))
			rod.call(bow, bow.map(func(_p: Vector3) -> float: return 0.011), REED.darkened(0.2), 7)
			if key == "carry_farm":
				for i in 26:
					var a := i * 2.4
					var q := 0.15 * sqrt(i / 26.0)
					var at := Vector3(cos(a) * q, 0.10, sin(a) * q)
					var d := Vector3(cos(a + 1.3), 0.0, sin(a + 1.3)) * 0.10
					var dye := Color(0.33, 0.38, 0.46).lerp(Color(0.50, 0.29, 0.27), rng.randf())
					rod.call([at - d, at + Vector3(0, 0.07, 0), at + d * 1.1 + Vector3(0, 0.035, 0), at + d * 1.9 + Vector3(0, -0.02, 0)], [0.010, 0.026, 0.021, 0.004], dye, 5)
				return BeyondShapes.compose(parts)
			for i in 17:
				var a := i * 2.4
				var q := 0.15 * sqrt(i / 17.0)
				var col := Color(0.62, 0.13, 0.09).lerp(Color(0.55, 0.52, 0.16), pow(rng.randf(), 2.0))
				parts.append([BeyondShapes.lathe([[-0.030, 0.022, col.darkened(0.25)], [-0.012, 0.042, col], [0.014, 0.042, col.lightened(0.05)], [0.030, 0.022, col.darkened(0.1)]], 9, i, 0.08, 0, 0.0, false), Vector3(cos(a) * q, 0.125 + 0.05 * (1.0 - q / 0.15), sin(a) * q), _paint()])
		"carry_stillreed":                  # an armful of moss in a basket
			parts.append([BeyondShapes.lathe([[-0.10, 0.13, REED.darkened(0.3)], [-0.04, 0.19, REED], [0.05, 0.22, REED.darkened(0.12)], [0.11, 0.225, REED.lightened(0.1)], [0.125, 0.20, REED.darkened(0.2)]], 18, 5, 0.05, 9, 0.03, false, 0.0), Vector3.ZERO, _paint()])
			for i in 22:
				var a := i * 2.4
				var q := 0.17 * sqrt(i / 22.0)
				var b := rng.randf_range(0.05, 0.075)
				var g := Color(0.33, 0.44, 0.16).lerp(Color(0.50, 0.56, 0.24), rng.randf())
				parts.append([BeyondShapes.lathe([[-b * 0.5, b * 0.7, g.darkened(0.3)], [0.0, b, g], [b * 0.5, b * 0.7, g.lightened(0.1)]], 8, i, 0.4, 0, 0.0, false), Vector3(cos(a) * q, 0.15 + 0.05 * (1.0 - q / 0.17), sin(a) * q), _paint()])
		"carry_nevertide":                  # a coil of rope as thick as an arm
			for j in 4:
				var ring := []
				var rr := []
				for k in 21:
					var a := k * TAU / 20.0
					ring.append(Vector3(cos(a) * (0.20 + 0.012 * sin(j * 2.0)), -0.05 + j * 0.045, sin(a) * 0.18))
					rr.append(0.026)
				rod.call(ring, rr, ROPE.darkened(0.10 * (j % 2) + rng.randf() * 0.06), 7)
			for x: float in [-0.19, 0.19]:
				rod.call([Vector3(x, -0.09, 0.03), Vector3(x * 1.18, 0.02, 0.03), Vector3(x, 0.12, 0.03)], [0.012, 0.012, 0.012], ROPE.lightened(0.15), 5)
		"shoulder_candlewake":             # a full sack thrown over the shoulder: its tied neck in the hand before it, its weight down the back
			var flax := Color(0.50, 0.42, 0.30)
			var way := Curve3D.new()
			for p: Array in [[Vector3(0.0, -0.10, -0.27), Vector3(0, 0.05, 0.03)], [Vector3(0.0, 0.035, -0.07), Vector3(0, 0.035, 0.08)], [Vector3(-0.02, -0.07, 0.17), Vector3(-0.01, -0.09, 0.06)],
					[Vector3(-0.05, -0.33, 0.265), Vector3(-0.005, -0.09, 0.01)], [Vector3(-0.055, -0.58, 0.25), Vector3(0, -0.05, -0.01)]]:
				way.add_point(p[0], -p[1], p[1])
			var pts := []
			var rr := []
			var cols := []
			for k in 29:
				var t := k / 28.0
				var full := smoothstep(0.16, 0.72, t) * pow(clampf((1.0 - t) / 0.20, 0.0, 1.0), 0.45)      # drawn in to the neck, round below
				var ruff := smoothstep(0.10, 0.0, t) * 0.045
				pts.append(way.sample_baked(t * way.get_baked_length(), true) + Vector3(0.010 * sin(t * 9.0), 0, 0))
				rr.append(maxf(0.030 + ruff + 0.145 * full * (1.0 + 0.05 * sin(t * 21.0)), 0.004) if k < 28 else 0.004)
				cols.append(flax.darkened(0.30 * (1.0 - smoothstep(0.08, 0.34, t)) + 0.10 * (0.5 + 0.5 * sin(t * 33.0))))
			parts.append([BeyondShapes.tube(pts, rr, 22, cols, 5, 0.09), Vector3.ZERO, _paint()])
			var tie := []
			var at := way.sample_baked(0.11 * way.get_baked_length(), true)
			for k in 13:
				var a := k * TAU / 12.0
				tie.append(at + Vector3(cos(a) * 0.042, sin(a) * 0.030, -sin(a) * 0.030))
			rod.call(tie, tie.map(func(_p: Vector3) -> float: return 0.009), ROPE, 5)
		"shoulder_nevertide":              # a rolled sail
			var col := Color(0.62, 0.30, 0.22)
			var h := 0.95
			rod.call([Vector3(0, 0.0, -h), Vector3(0, 0.02, -h * 0.85), Vector3(0, 0.0, -h * 0.3), Vector3(0, 0.0, h * 0.4), Vector3(0, -0.02, h * 0.9), Vector3(0, -0.03, h)], [0.03, 0.09, 0.115, 0.11, 0.085, 0.03], col, 18)
			for z: float in [-0.62, -0.2, 0.25, 0.65]:
				var ring := []
				var rr := []
				for k in 13:
					var a := k * TAU / 12.0
					ring.append(Vector3(cos(a) * 0.112, 0.005 + sin(a) * 0.112, z))
					rr.append(0.010)
				rod.call(ring, rr, ROPE, 5)
		"shoulder_stillreed":               # cut reed
			for i in 34:
				var a := i * 2.4
				var q := 0.10 * sqrt(i / 34.0)
				var e := rng.randf_range(0.9, 1.15)
				rod.call([Vector3(cos(a) * q * 1.3, sin(a) * q * 1.3, -e), Vector3(cos(a) * q, sin(a) * q, -0.2), Vector3(cos(a) * q, sin(a) * q, 0.3), Vector3(cos(a) * q * 1.6, sin(a) * q * 1.6 - 0.04, e)], [0.006, 0.009, 0.009, 0.004], [Color(0.66, 0.58, 0.34), REED, Color(0.50, 0.54, 0.26), Color(0.40, 0.50, 0.22)], 4)
			for z: float in [-0.35, 0.35]:
				var ring := []
				var rr := []
				for k in 13:
					var a := k * TAU / 12.0
					ring.append(Vector3(cos(a) * 0.11, sin(a) * 0.11, z))
					rr.append(0.012)
				rod.call(ring, rr, ROPE, 5)
	return BeyondShapes.compose(parts) if not parts.is_empty() else null
