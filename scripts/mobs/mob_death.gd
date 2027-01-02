class_name MobDeath
extends RefCounted
## How monsters die. MobRig calls pose() every frame once a mob is dead and
## layers the death on top of the plan's own (now still) pose.
##
## Each body plan has several deaths (STYLES); MobRig.die() picks one at
## random, leaning on how the mob was killed: a heavy blow from the front
## throws bipeds backwards, and so on. A catalog entry can narrow the choice
## with "deaths": [...]. Bosses always get "boss": a long death with stagger,
## a last roar, a collapse in stages, a ground-shaking impact and the soul
## leaving the body.
##
## A dying monster goes limp: nothing tips over stiff or flips on its back.
## Here a few curves say how its trunk comes down; MobLimp hangs the rest of it
## (legs, arms, neck, tail) from that by its own weight.
##
## The death effect (def "death_fx", or guessed from the body by default_fx):
##   dust     a puff in the monster's colour (the default)
##   embers   the body chars dark with glowing cracks; sparks rise
##   shatter  crystal flare, then the body bursts into shards and is gone
##   frost    frosts over pale blue; ice shards and cold mist
##   spirit   a ghostly glow; the soul rises out of the armour
##   spores   a cloud of spores in the monster's colour
##   petals   leaves and petals scatter
##   splash   a wet splat (oozes, bog things)

const STYLES := {
	"quadruped": [&"topple", &"buckle", &"rear", &"slump"],
	"biped": [&"forward", &"backward", &"kneel", &"spin", &"crumble"],
	"blob": [&"melt", &"burst", &"deflate"],
	"flyer": [&"spiral", &"plummet", &"flutter"],
	"serpent": [&"thrash", &"coil", &"rear_fall"],
	"arachnid": [&"splay", &"crumple"],
}

## Deaths that read well after a big hit.
const VIOLENT := [&"rear", &"backward", &"spin", &"burst", &"plummet", &"rear_fall"]

## [time, kind, strength] per style. "land" is the final impact.
const BEATS := {
	&"topple": [[0.48, &"impact", 0.8], [0.80, &"land", 0.9]],
	&"buckle": [[0.38, &"impact", 0.4], [0.68, &"impact", 0.6], [0.95, &"land", 0.9]],
	&"rear": [[0.40, &"impact", 0.4], [0.72, &"impact", 0.6], [1.0, &"land", 0.9]],
	&"slump": [[0.52, &"land", 0.9]],
	&"sink": [[0.7, &"impact", 0.7], [1.35, &"impact", 0.9], [2.1, &"land", 1.2]],
	&"fold": [[0.32, &"impact", 0.3], [0.61, &"impact", 0.4], [0.95, &"land", 0.8]],
	&"forward": [[0.42, &"impact", 0.4], [0.90, &"land", 1.0]],
	&"backward": [[0.50, &"impact", 0.5], [0.88, &"land", 1.0]],
	&"kneel": [[0.44, &"impact", 0.5], [1.55, &"land", 1.0]],
	&"spin": [[0.48, &"impact", 0.4], [0.90, &"land", 1.0]],
	&"crumble": [[0.42, &"impact", 0.5], [0.95, &"land", 0.8]],
	&"melt": [[0.8, &"land", 0.7]],
	&"burst": [[0.4, &"land", 1.0]],
	&"deflate": [[1.3, &"land", 0.7]],
	&"spiral": [],          # flyers land when they reach the ground
	&"plummet": [],
	&"flutter": [],
	&"shatter_orb": [[0.3, &"land", 1.0]],
	&"thrash": [[0.45, &"land", 1.0]],
	&"coil": [[1.1, &"land", 0.6]],
	&"rear_fall": [[0.95, &"land", 1.1]],
	&"splay": [[0.36, &"land", 0.9]],
	&"crumple": [[0.6, &"land", 0.9]],
}

## Bodies thicker than their torso says: a cap, a hunch, a coat (tests/death_rest.gd finds them).
const DEEPER := {&"snuffling": 3.2, &"sporecap": 1.45, &"fen_witch": 2.0, &"kharzul": 1.5, &"rimehide_troll": 1.25, &"hrimgar": 1.3}

## These say when in seconds; every other fall on legs takes as long as the body is high (pace).
const OWN_TIME := [&"sink", &"fold"]

## Boss deaths, per plan: [roar time, knee impact, final impact, release].
const BOSS_BEATS := {
	"quadruped": [0.55, 2.0, 3.3, 4.2],
	"biped": [0.55, 2.1, 3.35, 4.2],
	"blob": [0.45, 1.4, 2.3, 3.2],
	"flyer": [0.45, -1.0, -1.0, 3.6],
	"serpent": [0.45, 1.9, 2.7, 3.6],
	"arachnid": [0.5, 1.8, 2.5, 3.4],
}


# --- Choosing --------------------------------------------------------------

static func pick(rig: MobRig, heavy: bool, from_front: bool) -> StringName:
	if rig.def.get("boss", false):
		return &"boss"
	if rig.plan == "flyer" and String(rig.shape.get("style", "")) == "orb":
		return &"shatter_orb"
	var options: Array = []
	for s in rig.def.get("deaths", STYLES.get(rig.plan, [&"topple"])):
		options.append(StringName(s))
	var rng := rig._death_rng
	if heavy:
		var violent := options.filter(func(s: StringName) -> bool: return s in VIOLENT)
		if not violent.is_empty() and rng.randf() < 0.7:
			options = violent
	if rig.plan == "biped" and options.size() > 1:
		# A killing blow from behind never throws it backwards into you.
		if not from_front:
			options.erase(&"backward")
	return options[rng.randi() % options.size()]


static func default_fx(def: Dictionary) -> String:
	var f: Array = def.get("features", [])
	if "seams" in f:
		return "embers"
	if "crystals" in f:
		return "shatter"
	if "armor" in f:
		return "spirit"
	if "flowers" in f or "roots" in f:
		return "petals"
	if def.get("plan", "") == "blob":
		return "splash"
	return "dust"


static func beats(rig: MobRig) -> Array:
	var out: Array = []
	if rig.death_style == &"boss":
		var b: Array = BOSS_BEATS.get(rig.plan, [0.5, 1.8, 3.0, 4.0])
		out.append([b[0], &"roar", 3.0])
		if b[1] > 0.0:
			out.append([b[1], &"impact", 1.6])
		if b[2] > 0.0:
			out.append([b[2], &"land", 3.0])
		out.append([b[3], &"release", 3.0])
	else:
		for e: Array in BEATS.get(rig.death_style, [[0.8, &"land", 1.0]]):
			var beat := e.duplicate()
			if rig.plan in ["quadruped", "biped"] and not rig.death_style in OWN_TIME:
				beat[0] *= pace(rig)
			out.append(beat)
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return out


## 0..1: how hard a dying boss is roaring right now (eyes flare, jaw wide).
static func roar_amount(rig: MobRig) -> float:
	if rig.death_style != &"boss":
		return 0.0
	var t := rig._death_t
	var b: Array = BOSS_BEATS.get(rig.plan, [0.5])
	return _k(t, b[0] - 0.35, b[0] + 0.1) * (1.0 - _k(t, b[0] + 0.7, b[0] + 1.1))


# --- Curves ----------------------------------------------------------------

## Smooth 0 -> 1 between a and b.
static func _k(t: float, a: float, b: float) -> float:
	if b <= a:
		return 1.0 if t >= a else 0.0
	var x := clampf((t - a) / (b - a), 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## Accelerating 0 -> 1 (falling under its own weight).
static func _fall(t: float, a: float, b: float) -> float:
	var x := clampf((t - a) / maxf(b - a, 0.001), 0.0, 1.0)
	return x * x


## Decelerating 0 -> 1.
static func _out(t: float, a: float, b: float) -> float:
	var x := clampf((t - a) / maxf(b - a, 0.001), 0.0, 1.0)
	return 1.0 - (1.0 - x) * (1.0 - x)


## The rebound after an impact at `at`: quick, small, gone in half a second.
static func _bounce(t: float, at: float, amp: float) -> float:
	if t < at:
		return 0.0
	var u := t - at
	return amp * exp(-u * 7.0) * absf(sin(u * 16.0))


## Fading spasms between a and b. Irregular on purpose: bursts, not a buzz.
static func _twitch(t: float, a: float, b: float, freq: float, ph: float) -> float:
	if t < a or t > b:
		return 0.0
	var env := 1.0 - (t - a) / (b - a)
	var gate := clampf(sin(t * 2.3 + ph * 1.7) * 2.0 + 0.4, 0.0, 1.0)
	return sin(t * freq + ph) * env * env * gate


## Death-throe shudder, fading out by b.
static func _shake(t: float, a: float, b: float, amp: float) -> float:
	if t < a or t > b:
		return 0.0
	var env := 1.0 - (t - a) / (b - a)
	return (sin(t * 47.0) * 0.6 + sin(t * 31.0 + 1.3) * 0.4) * amp * env


# --- Per frame -------------------------------------------------------------

static func pose(rig: MobRig, delta: float) -> void:
	match rig.plan:
		"quadruped": _quadruped(rig)
		"biped": _biped(rig)
		"blob": _blob(rig)
		"flyer": _flyer(rig)
		"serpent": _serpent(rig)
		"arachnid": _arachnid(rig)
	if rig.limp:
		rig.limp.hang(delta, rig._land_t + 0.4)
	if rig.death_fx == &"shatter":
		rig._vanish = _k(rig._death_t, rig._land_t, rig._land_t + 0.16)
	elif rig.death_fx == &"cloud":      # what it was made of goes home; the last of it shrinks inside the mist
		rig._vanish = _k(rig._death_t, rig._land_t + 0.45, rig._land_t + 1.5)


## Death colouring per effect: char, frost, ghost glow, crystal flare.
static func tint(rig: MobRig) -> void:
	var t := rig._death_t
	var fx := rig.death_fx
	if fx == &"cloud":
		for m: ShaderMaterial in rig._flash_mats:
			var own: Color = m.get_meta("base", m.get_shader_parameter("base_color"))
			m.set_shader_parameter("base_color", own.lerp(Color(1.7, 1.75, 1.85), 0.85 * _k(t, 0.1, rig._land_t + 0.4)))
		return
	if fx == &"dust" or fx == &"spores" or fx == &"petals" or fx == &"splash":
		return
	var lt := rig._land_t
	if fx == &"embers" and rig.mat_glow != null:      # frills and furnaces go out with the rest
		if not rig.mat_glow.has_meta("lit"):
			rig.mat_glow.set_meta("lit", [rig.mat_glow.get_shader_parameter("base_color"), rig.mat_glow.get_shader_parameter("emission_energy")])
		var lit: Array = rig.mat_glow.get_meta("lit")
		var out := _k(t, lt + 0.3, lt + 3.0)
		rig.mat_glow.set_shader_parameter("base_color", (lit[0] as Color).lerp(Color(0.10, 0.095, 0.09), out))
		rig.mat_glow.set_shader_parameter("emission_energy", float(lit[1]) * (1.0 - out))
		rig.mat_glow.set_shader_parameter("rim_strength", 1.2 * (1.0 - out))
	for m: ShaderMaterial in rig._flash_mats:
		var base: Color = m.get_meta("base", m.get_shader_parameter("base_color"))
		match fx:
			&"embers":
				var c := _k(t, 0.0, lt + 1.2)
				var cold := _k(t, lt + 0.5, lt + 3.5)      # burns out as it lies there: dark ash
				m.set_shader_parameter("base_color", base.lerp(Color(0.12, 0.09, 0.09).lerp(Color(0.24, 0.23, 0.225), cold), lerpf(0.85, 0.95, cold) * c))
				if m.shader.resource_path.ends_with("mob_hide.gdshader"):
					m.set_shader_parameter("ash", 0.9 * cold)
					m.set_shader_parameter("heat", 0.8 * (1.0 - 0.94 * cold))      # the fire in its cracks dies too
				elif m.shader.resource_path.ends_with("toon_cloth.gdshader"):      # a sail or a wing: no light comes through ash
					m.set_shader_parameter("translucency", 0.7 * (1.0 - cold))
					m.set_shader_parameter("inner_color", Color(0.9, 0.9, 0.94).lerp(Color(0.10, 0.12, 0.13), cold))
					m.set_shader_parameter("base_color", base.lerp(Color(0.10, 0.12, 0.13), c * 0.5 + cold * 0.5))
				m.set_shader_parameter("emission_color", Color(1.0, 0.42, 0.1))
				var glow := c * (1.0 - cold) * (0.75 + 0.25 * sin(t * 7.0 + base.r * 10.0))
				m.set_shader_parameter("emission_energy", 0.16 * glow)
			&"frost":
				var c := _k(t, 0.1, lt + 0.6)
				m.set_shader_parameter("base_color", base.lerp(Color(0.8, 0.9, 1.0), 0.65 * c))
				m.set_shader_parameter("rim_color", Color(0.6, 0.85, 1.0))
				m.set_shader_parameter("rim_strength", 0.4 + 1.4 * c)
				m.set_shader_parameter("specular_strength", 0.8 * c)
			&"spirit":
				var eye: Color = rig.def.colors.get("glow", rig.def.colors.get("eye", Color(0.5, 1.0, 0.85)))
				var c := _k(t, 0.0, 0.3) * (1.0 - _k(t, lt + 0.6, lt + 3.0))
				m.set_shader_parameter("emission_color", eye)
				m.set_shader_parameter("emission_energy", _seams(m, c, 1.5, 0.05) * c)
				m.set_shader_parameter("base_color", base.lerp(base.darkened(0.5), _k(t, lt, lt + 2.0)))
			&"shatter":
				var eye: Color = rig.def.colors.get("glow", rig.def.colors.get("detail", Color(0.7, 0.9, 1.0)))
				m.set_shader_parameter("emission_color", eye)
				var c := _k(t, lt * 0.4, lt + 0.5)
				m.set_shader_parameter("emission_energy", _seams(m, c, 2.6, 0.25) * c)


## Light that breaks out of a dying body does so along seams: hides and boss
## armour know how (burst), anything else only gets a breath of it.
static func _seams(m: ShaderMaterial, how_far: float, bright: float, plain: float) -> float:
	var path := m.shader.resource_path
	if path.ends_with("mob_hide.gdshader") or path.ends_with("boss_matter.gdshader"):
		m.set_shader_parameter("burst", maxf(how_far, 0.002))
		return bright
	return plain


# --- Quadruped -------------------------------------------------------------

## Everything alive that stands on four legs dies the same way: the legs stop
## holding it. One end goes before the other, the weight comes straight down, and
## it rolls on over its belly onto its side. Broad, low bodies stay on the belly.
## MobLimp hangs the legs, the neck and the tail from it.
static func _quadruped(r: MobRig) -> void:
	var t := r._death_t
	var s := r.fall_side
	var B: Vector3 = r.shape.get("body", Vector3(0.4, 0.4, 0.7))
	var stand := (r._p("body") as Node3D).position.y
	var q := t / pace(r)
	var side := side_roll(r)
	var f := 0.0          # front down
	var b := 0.0          # haunches down
	var roll := 0.0
	var rise := 0.0       # a boss throws itself up once more
	var neck := 0.0
	var jaw := 0.0
	var wing := 0.0
	var shake := 0.0
	var land := 0.62      # belly on the ground
	match r.death_style:
		&"topple":
			f = _fall(q, 0.06, 0.50)
			b = _fall(q, 0.0, 0.46)
			roll = _roll_over(q, 0.16, 0.80)
			land = 0.48
		&"buckle":
			f = _fall(q, 0.0, 0.38)
			b = _fall(q, 0.18, 0.68)
			roll = _roll_over(q, 0.36, 0.95)
			land = 0.66
		&"rear":              # the haunches go first
			f = _fall(q, 0.22, 0.72)
			b = _fall(q, 0.0, 0.40)
			roll = _roll_over(q, 0.40, 1.0)
			land = 0.70
		&"slump":
			f = _fall(q, 0.05, 0.55)
			b = _fall(q, 0.0, 0.50)
			roll = _roll_over(q, 0.30, 0.90)
			side = minf(side, 0.30)
			land = 0.55
		&"sink", &"fold":     # to its knees, then its haunches, then over: a great weight takes its time
			var u := t if r.death_style == &"sink" else t * 2.2
			f = _fall(u, 0.1, 0.70)
			b = _fall(u, 0.70, 1.35)
			roll = _roll_over(u, 1.15, 2.1)
			land = 1.35
			q = u
		&"boss":
			var at: Array = BOSS_BEATS.quadruped
			var roar := roar_amount(r)
			f = 0.25 * _k(t, 0.0, 0.3) * (1.0 - roar) * (1.0 - _k(t, at[0], at[0] + 0.3)) + _fall(t, at[1] - 0.45, at[1])
			b = _fall(t, at[1] + 0.35, at[2] - 0.15)
			roll = _roll_over(t, at[2] - 0.65, at[2])
			rise = 0.32 * roar
			neck = 0.6 * roar
			jaw = 0.9 * roar
			wing = roar
			shake = _shake(t, 0.0, at[1], 0.05)
			land = at[2] - 0.15
			q = t
	f = minf(f, 1.0)
	var roll_a := side * roll
	var low := lying_height(r, roll_a)
	var hf := lerpf(stand, low, f)
	var hb := lerpf(stand, low, b)
	var pitch := atan2(hf - hb, maxf(B.z * 1.5, 0.1)) + rise
	var jolt := _bounce(q, land, 0.05 * stand)
	var turned := Vector3(pitch, s * 0.12 * roll, s * roll_a + shake)
	# About its middle, not its feet: it comes down where it stands.
	var mid := Vector3(-s * lying_height(r, 0.0) * 0.7 * roll_a, (hf + hb) * 0.5 + jolt + rise * B.z * 0.4, 0.0)
	r._nudge("root", turned, mid - Basis.from_euler(turned) * Vector3(0, stand, 0))
	var limp := _k(q, 0.0, 0.4)
	r._nudge("neck", Vector3(neck - 0.25 * limp * (1.0 - roll), 0, 0))
	r._nudge("jaw", Vector3(-jaw - 0.22 * _k(q, land, land + 0.5), 0, 0))
	if "antlers" in r.features:      # they prop the head up: it can't lie on its cheek
		r._nudge("head", Vector3(0.35 * roll, 0, -s * roll_a * 0.92))
	# How the legs would lie if they weighed nothing: a little bent; on the
	# belly they are pushed out from under it, on the side they hang together.
	var i := 0
	for L: Array in r._legs:
		var k: String = L[0]
		var fs := 1.0 if L[2] else -1.0
		var end := f if L[2] else b
		var out := 1.0 if float(r._rest[k + "_u"][0].x) >= 0.0 else -1.0
		var flat := end * (1.0 - roll_a / 1.5)
		var stagger: float = [0.0, 0.16, 0.10, -0.08][i % 4]
		r._nudge(k + "_u", Vector3(fs * (0.75 * flat + 0.25 * roll) + stagger * roll, 0, out * 0.75 * flat))
		r._nudge(k + "_l", Vector3(-fs * (0.55 * flat + 0.30 * roll) + stagger * roll, 0, 0))
		i += 1
	for j in 4:
		if r.pivots.has("trunk%d" % j):
			r._nudge("trunk%d" % j, Vector3(0.2 * limp, 0, 0))
	for sk in ["l", "r"]:
		var sgn := 1.0 if sk == "r" else -1.0
		r._nudge("wing_" + sk, Vector3(0, 0, sgn * (wing - 0.45 * limp)))


## Over onto its side: slow to start, then its weight takes it, and it rocks back a little.
static func _roll_over(t: float, a: float, b: float) -> float:
	var x := _fall(t, a, b)
	if t <= b:
		return x
	var u := (t - b) / maxf(b - a, 0.05)
	return 1.0 - 0.07 * exp(-u * 3.5) * sin(minf(u * 6.0, PI * 2.0))


## Big bodies fall as fast as small ones, so they take longer to get down.
static func pace(rig: MobRig) -> float:
	var high := float(rig.shape.get("leg_len", 0.5)) * rig.size
	return clampf(sqrt(high / 0.5), 0.8, 1.7)


## How far over it ends up: long-legged beasts on their side, broad ones on the belly.
static func side_roll(rig: MobRig) -> float:
	var B: Vector3 = rig.shape.get("body", Vector3(0.4, 0.4, 0.7))
	var ll := float(rig.shape.get("leg_len", 0.4))
	if "shell" in rig.features or ll < B.x * 0.85:
		return 0.16
	return 1.36


## Height of the middle of a body lying there, turned by `roll`.
static func lying_height(rig: MobRig, roll: float) -> float:
	var B: Vector3 = rig.shape.get("body", rig.shape.get("torso", Vector3(0.4, 0.4, 0.7)))
	return Vector2(B.x * 0.92 * sin(roll), B.y * 0.92 * cos(roll)).length() * float(rig.shape.get("lies", 1.0))      # plates on its back hold it up


# --- Biped -----------------------------------------------------------------

## The knees give, the hips come down between the feet, and the upper body goes
## the way it was leaning. MobLimp hangs the legs, the arms and the head from it.
static func _biped(r: MobRig) -> void:
	var t := r._death_t
	var s := r.fall_side
	var T: Vector3 = r.shape.get("torso", Vector3(0.4, 0.4, 0.3))
	var ll: float = r.shape.get("leg_len", 0.6)
	var hips := r._p("hips")
	var stand := hips.position.y
	var q := t / pace(r)
	var sit := 0.0        # hips down onto the knees or the heels
	var over := 0.0       # the upper body all the way down
	var way := Vector3(-1, 0, 0)      # pitch, yaw, roll it ends up with, of a quarter turn
	var bow := 0.0        # the back bends before the hips turn
	var kneel := 0.52     # height of the hips on its knees
	var jaw := 0.0
	var arms := 0.0
	var shake := 0.0
	var head := 0.0
	var land := 0.85
	var step := Vector3.ZERO
	match r.death_style:
		&"forward":
			sit = _fall(q, 0.0, 0.42)
			over = _roll_over(q, 0.26, 0.90)
			bow = 0.45 * _k(q, 0.05, 0.45)
			way = Vector3(-1, s * 0.15, s * 0.10)
			step.z = -0.35 * ll
			land = 0.90
		&"backward":          # thrown back a step, sits down hard, goes over
			sit = _fall(q, 0.04, 0.50)
			over = _roll_over(q, 0.26, 0.88)
			bow = 0.30 * _k(q, 0.0, 0.14) * (1.0 - _k(q, 0.3, 0.6))
			kneel = 0.30
			way = Vector3(0.96, s * -0.12, s * 0.06)
			step.z = 0.55 * ll
			land = 0.88
		&"kneel":
			sit = _fall(q, 0.0, 0.44)
			over = _roll_over(q, 0.95, 1.55)
			bow = 0.35 * _k(q, 0.2, 0.6) + 0.20 * _k(q, 0.6, 1.1)
			way = Vector3(-0.35, s * 0.2, s * 0.92)
			step.x = -s * 0.15 * ll
			land = 1.55
		&"spin":              # turned half round by the blow as it goes down
			sit = _fall(q, 0.04, 0.48)
			over = _roll_over(q, 0.24, 0.90)
			bow = 0.30 * _k(q, 0.05, 0.4)
			way = Vector3(-0.55, s * 0.55, s * 0.78)
			step = Vector3(-s * 0.25 * ll, 0, -0.15 * ll)
			land = 0.90
		&"crumble":           # strings cut: straight down, then whichever way
			sit = _fall(q, 0.0, 0.42)
			over = _roll_over(q, 0.34, 0.95)
			bow = 0.65 * _k(q, 0.0, 0.5)
			kneel = 0.38
			way = Vector3(-0.60, s * 0.3, s * 0.72)
			step.x = -s * 0.12 * ll
			land = 0.95
		&"boss":
			var at: Array = BOSS_BEATS.biped
			var roar := roar_amount(r)
			sit = 0.22 * _k(t, 0.0, 0.3) * (1.0 - _k(t, at[0] - 0.3, at[0])) + _fall(t, at[1] - 0.45, at[1])
			over = _roll_over(t, at[2] - 0.75, at[2])
			bow = -0.40 * roar + 0.40 * _k(t, at[1] - 0.2, at[1] + 0.7)
			way = Vector3(-1, s * 0.12, s * 0.08)
			step.z = -0.35 * ll
			jaw = 0.8 * roar
			head = 0.5 * roar
			arms = roar
			shake = _shake(t, 0.0, at[1] + 0.4, 0.04)
			land = at[2]
			q = t
		_:
			sit = _fall(q, 0.0, 0.42)
			over = _roll_over(q, 0.3, 0.9)
	sit = minf(sit, 1.0)
	# On its chest or back it is as thick as it is deep, on its side as broad.
	var thick := Vector2(T.z * way.x, T.x * way.z).length() * 0.95 * float(DEEPER.get(StringName(r.def.get("id", "")), 1.0))
	var high := lerpf(lerpf(stand, stand * kneel, sit), thick, over) + _bounce(q, land, 0.035 * stand)
	var turned := Vector3(way.x * 1.46 * over, way.y * over, way.z * 1.40 * over + shake)
	r._nudge("hips", turned, step * maxf(sit * 0.6, over) + Vector3(0, high - stand, 0))
	r._nudge("torso", Vector3(-bow * (1.0 - 0.75 * over), 0, 0))
	r._nudge("head", Vector3(head, 0, 0))
	r._nudge("jaw", Vector3(-jaw - 0.2 * _k(q, land, land + 0.4), 0, 0))
	for sk: String in ["l", "r"]:
		var sgn := 1.0 if sk == "r" else -1.0
		var odd := 0.18 if sk == "l" else -0.10       # never both alike
		var bent := sit * (1.0 - 0.72 * over)
		r._nudge("arm_" + sk, Vector3(0.5 * arms, 0, sgn * (1.0 * arms + 0.25 * over)))
		r._nudge("thigh_" + sk, Vector3((0.95 + odd) * bent + odd * over, 0, sgn * (0.12 * sit + 0.10 * over)))
		r._nudge("knee_" + sk, Vector3(-(1.7 + odd) * bent - (0.30 + odd) * over, 0, 0))


# --- Blob ------------------------------------------------------------------

static func _blob(r: MobRig) -> void:
	var t := r._death_t
	var R: float = r.shape.get("radius", 0.5)
	var sy := 1.0
	var sxz := 1.0
	var mouth := 0.0
	var spin := 0.0
	match r.death_style:
		&"melt":
			var m := _out(t, 0.0, 0.8)
			var wob := sin(t * 18.0) * 0.08 * (1.0 - m)
			sy = lerpf(1.0, 0.16, m) + wob
			sxz = lerpf(1.0, 1.6, m) - wob * 0.5
			mouth = 0.5 * (1.0 - m)
		&"burst":
			var swell := _k(t, 0.0, 0.38)
			var pop := _out(t, 0.38, 0.5)
			var wob := sin(t * 40.0) * 0.06 * swell * (1.0 - pop)
			sy = lerpf(1.0 + 0.35 * swell + wob, 0.1, pop)
			sxz = lerpf(1.0 + 0.3 * swell - wob, 1.9, pop)
			mouth = swell * (1.0 - pop)
		&"deflate":
			var m := _out(t, 0.0, 1.3)
			var wob := sin(t * 23.0) * 0.1 * (1.0 - m)
			sy = lerpf(1.0, 0.2, m) + wob
			sxz = lerpf(1.0, 1.25, m) - wob
			spin = 2.5 * m
			mouth = 0.8 * (1.0 - m)
		&"boss":
			var b: Array = BOSS_BEATS.blob
			var roar := roar_amount(r)
			var heave := sin(t * 9.0) * 0.12 * _k(t, 0.0, 0.3) * (1.0 - _k(t, b[1] - 0.2, b[1]))
			var swell := _k(t, b[1], b[2] - 0.1)
			var pop := _out(t, b[2] - 0.1, b[2] + 0.15)
			sy = lerpf(1.0 + heave + 0.25 * roar + 0.35 * swell, 0.14, pop)
			sxz = lerpf(1.0 - heave * 0.5 + 0.3 * swell, 1.9, pop)
			mouth = maxf(roar, swell) * (1.0 - pop)
		_:
			sy = lerpf(1.0, 0.18, _out(t, 0.0, 0.9))
			sxz = lerpf(1.0, 1.55, _out(t, 0.0, 0.9))
	var b: Node3D = r.pivots["body"]
	b.scale *= Vector3(sxz, sy, sxz)
	r._nudge("body", Vector3(0, spin, 0), Vector3(0, -(1.0 - sy) * R * 0.9, 0))
	var m: Node3D = r.pivots.get("mouth")
	if m:
		m.scale = Vector3(1.0 + mouth * 0.2, 1.0 + mouth * 3.5, 1.0)


# --- Flyer -----------------------------------------------------------------

static func _flyer(r: MobRig) -> void:
	var t := r._death_t
	var s := r.fall_side
	var style: String = r.shape.get("style", "bird")
	if r.death_style == &"shatter_orb":
		var o: Node3D = r.pivots.get("orbit")
		var o2: Node3D = r.pivots.get("orbit2")
		var fly := _out(t, 0.2, 0.32)
		if o:
			# The ring pulls in tight, then flies apart (the shards take over).
			o.scale = Vector3.ONE * maxf(1.0 - 0.6 * _k(t, 0.0, 0.2) + 1.2 * fly, 0.05)
			o2.scale = o.scale
			o.visible = fly < 0.95
			o2.visible = o.visible
		r._nudge("body", Vector3(0, 0, 0), Vector3(0, -0.15 * _k(t, 0.0, 0.2), 0))
		return
	var fell := r._landed_at >= 0.0
	var air_t := t if not fell else r._landed_at
	var ground := 0.0 if not fell else _k(t, r._landed_at, r._landed_at + 0.25)
	var root_rot := Vector3.ZERO
	var wing_flap := 0.0
	var trail := _k(air_t, 0.05, 0.45)      # the air it falls through lifts its slack wings
	match r.death_style:
		&"spiral":            # one wing still catches the air: it circles down
			root_rot = Vector3(-0.45 * trail, s * 2.2 * air_t * trail, s * 0.45 * trail)
			wing_flap = sin(t * 9.0) * 0.3 * (1.0 - _k(t, 0.0, 0.7))
		&"plummet":           # drops like a stone, head first
			root_rot = Vector3(-0.95 * _k(air_t, 0.0, 0.7), s * 0.5 * air_t, s * 0.30 * trail)
		&"flutter":           # still tries, weaker and weaker
			var weak := 1.0 - _k(air_t, 0.0, 1.2)
			wing_flap = sin(t * (14.0 if style == "moth" else 9.0)) * 0.6 * weak * (1.0 - ground)
			root_rot = Vector3(0.18 * sin(t * 5.0) * weak - 0.25 * trail, 0, s * (0.25 * (1.0 - weak) + 0.15 * sin(t * 4.0) * weak))
			trail *= 1.0 - weak
		&"boss":
			var roar := roar_amount(r)
			trail = _k(air_t, 1.0, 1.6)
			wing_flap = sin(t * 7.0) * 0.9 * roar
			root_rot = Vector3(0.5 * roar - 0.8 * trail, s * 0.5 * trail * air_t, s * 0.3 * trail)
		_:
			root_rot = Vector3(-0.8 * trail, 0, s * 0.3 * trail)
	# On the ground: it lies ON its belly, a little to one side, each wing drooping
	# from the shoulder until its tip rests on the earth, a last few flaps.
	var B: Vector3 = r.shape.get("body", Vector3(0.2, 0.2, 0.4))
	var span := float(r.shape.get("span", 1.0))
	var lean := s * 0.10
	var rot := root_rot.lerp(Vector3(0.03, root_rot.y, lean), ground)
	var up := B.y * 0.92
	var droop := -asin(clampf(up * 0.8 / maxf(span, 0.1), 0.0, 0.6))
	r._nudge("root", rot, Vector3(0, up * ground + _bounce(t, maxf(r._landed_at, 0.0), B.y * 0.6) * float(fell), 0))
	var last_flaps := _twitch(t, maxf(r._landed_at, 0.0), maxf(r._landed_at, 0.0) + 0.7, 12.0, 0.7) * 0.2 * float(fell)
	for sk: String in ["l", "r"]:
		var sgn := 1.0 if sk == "r" else -1.0
		var up_air := trail * (1.0 - ground)
		var shiver := 0.08 * sin(t * 17.0 + sgn * 1.3) * up_air
		r._nudge("wing_" + sk, Vector3(0, -sgn * 0.35 * up_air, sgn * (wing_flap + 0.75 * up_air + shiver)))
		r._nudge("wing_" + sk + "_tip", Vector3(0, -sgn * 0.30 * up_air, sgn * (0.35 * up_air + shiver * 2.0)))
		var beat := maxf(last_flaps * (0.5 + 0.5 * sgn * s), 0.0)
		_settle(r, "wing_" + sk, Vector3(0, -sgn * 0.18, sgn * (droop + beat) - lean), ground)
		_settle(r, "wing_" + sk + "_tip", Vector3(0, -sgn * 0.22, sgn * beat * 0.5), ground)
		r._nudge("talon_" + sk, Vector3(1.2 * ground, 0, 0))
	_settle(r, "neck", Vector3(-0.35, s * 0.6, 0), ground)
	_settle(r, "head", Vector3(-0.10, s * 0.2, s * 0.3), ground)
	_settle(r, "tail0", Vector3(0.02, -s * 0.25, 0), ground)


## Eases a joint from where the moment has it to a fixed place, `k` 0..1.
static func _settle(r: MobRig, key: String, rot: Vector3, k: float) -> void:
	var p: Node3D = r.pivots.get(key)
	if p and k > 0.0:
		p.rotation = p.rotation.lerp((r._rest[key][1] as Vector3) + rot, k)


# --- Serpent ---------------------------------------------------------------

static func _serpent(r: MobRig) -> void:
	var t := r._death_t
	var s := r.fall_side
	var rear := 0.0      # front raised (radians per segment)
	var slam := 0.0      # front driven into the ground
	var thrash := 0.0
	var roll := 0.0
	var coil := 0.0
	var jaw := 0.0
	var frill := 0.0
	match r.death_style:
		&"thrash":
			# One last writhe runs down the body and dies out; it stays the right way up.
			thrash = 0.26 * _k(t, 0.0, 0.2) * (1.0 - _k(t, 0.3, 1.6))
			roll = 0.16 * _k(t, 0.4, 1.4)
			jaw = 0.45 * (1.0 - 0.6 * _k(t, 0.5, 1.4))
			coil = 0.35 * _k(t, 0.0, 1.2)
		&"coil":
			coil = _out(t, 0.0, 1.1)
			rear = 0.15 * (1.0 - coil)
			jaw = 0.35 * coil
			thrash = 0.15 * (1.0 - _k(t, 0.0, 1.0))
		&"rear_fall":
			var up := _out(t, 0.0, 0.4)
			var f := _fall(t, 0.55, 0.95)
			rear = 0.35 * up * (1.0 - f) + sin(t * 6.0) * 0.05 * up * (1.0 - f)
			slam = 0.22 * f * (1.0 - 0.85 * float(r.shape.get("tall", 0.0)))
			jaw = 0.8 * up * (1.0 - f * 0.7)
			frill = up * (1.0 - f)
			roll = 0.16 * _k(t, 1.0, 1.6)
			thrash = 0.06 * _k(t, 0.95, 1.1) * (1.0 - _k(t, 1.1, 2.0))
		&"boss":
			var b: Array = BOSS_BEATS.serpent
			var roar := roar_amount(r)
			var up := maxf(roar, _k(t, 0.0, 0.3) * (1.0 - _k(t, b[1] - 0.6, b[1])))
			var f := _fall(t, b[2] - 0.45, b[2])
			rear = 0.42 * up * (1.0 - f) + 0.2 * _k(t, b[1], b[2] - 0.5) * (1.0 - f)
			thrash = 0.45 * _k(t, b[1] - 0.6, b[1]) * (1.0 - _k(t, b[1] + 0.3, b[2] - 0.4))
			slam = 0.25 * f
			jaw = 0.95 * roar + 0.3 * f
			frill = maxf(roar, 0.4 * up)
			roll = 0.2 * _k(t, b[2] + 0.2, b[2] + 1.2)
	r._nudge("root", Vector3(0, 0, s * roll * PI * 0.5))
	var n := r._front.size()
	for i in n:
		r._nudge(r._front[i], Vector3(rear * (1.0 if i < n - 1 else -0.5) - slam, sin(t * 13.0 + i) * thrash * 0.6 + s * coil * 0.55, 0))
	r._nudge("head", Vector3(slam - rear * 0.8, s * coil * 0.6, 0))
	r._nudge("jaw", Vector3(-jaw, 0, 0))
	for sk in ["l", "r"]:
		var sgn := 1.0 if sk == "r" else -1.0
		r._nudge("frill_" + sk, Vector3(0, -sgn * frill * 0.8, 0))
	var j := 0
	for L: Array in r._seg_legs:
		var side: float = L[2]
		var tw := _twitch(t, 0.2, 2.6, 16.0 + j * 0.7, j * 1.3) * 0.35
		r._nudge(L[0], Vector3(0, tw * side, side * (0.9 * _k(t, 0.2, 1.2) + tw)))
		j += 1
	for i in r._segments.size():
		var wave := sin(t * 14.0 - i * 0.9) * thrash
		r._nudge(r._segments[i], Vector3(0, wave + s * coil * 0.5, 0))


# --- Arachnid --------------------------------------------------------------

## The legs of a dead spider lose their hold and slide out, the body comes down
## between them, and then they slowly draw in. It stays the right way up.
static func _arachnid(r: MobRig) -> void:
	var t := r._death_t
	var s := r.fall_side
	var hh: float = r.shape.get("hip_h", 0.5)
	var th: float = r.shape.get("thorax", 0.3)
	var drop := 0.0      # body down to the ground
	var curl := 0.0      # legs draw in
	var splay := 0.0     # legs flatten out
	var tilt := 0.0
	var fang := 0.0
	var rise := 0.0
	var land := 0.36
	match r.death_style:
		&"crumple":           # one side gives before the other
			drop = _fall(t, 0.05, 0.60)
			splay = drop
			tilt = s * 0.30 * _fall(t, 0.0, 0.36) * (1.0 - 0.6 * _fall(t, 0.36, 0.62))
			curl = _k(t, 0.9, 2.8)
			land = 0.60
		&"boss":
			var b: Array = BOSS_BEATS.arachnid
			var roar := roar_amount(r)
			var c := _fall(t, b[1] - 0.35, b[1])
			var f := _fall(t, b[2] - 0.45, b[2])
			drop = 0.45 * c * (1.0 - f) + f
			tilt = s * 0.16 * c * (1.0 - 0.5 * f)
			splay = maxf(0.5 * c, f)
			curl = _k(t, b[2] + 0.4, b[2] + 2.2)
			fang = roar
			rise = 0.2 * roar
			land = b[2]
		_:                    # all at once
			drop = _fall(t, 0.0, 0.36)
			splay = drop
			tilt = s * 0.08 * _k(t, 0.3, 0.7)
			curl = _k(t, 0.8, 2.6)
	var low := minf(th * 0.62, hh)
	r._nudge("root", Vector3(rise, 0, tilt), Vector3(0, _bounce(t, land, hh * 0.07), 0))
	r._nudge("body", Vector3.ZERO, Vector3(0, -(hh - low) * drop, 0))
	r._nudge("abdomen", Vector3(-0.35 * rise - 0.12 * drop, 0, 0))
	var i := 0
	for L: Array in r._legs:
		var key: String = L[0]
		var own := 0.8 + 0.4 * absf(sin(i * 2.7 + 0.6))      # each in its own time
		var c := clampf(curl * own, 0.0, 1.0)
		r._nudge(key + "_h", Vector3(0, 0, -0.45 * splay + 0.55 * c))
		r._nudge(key + "_k", Vector3(0, 0, 0.75 * splay - 1.25 * c))
		i += 1
	for sk in ["l", "r"]:
		r._nudge("fang_" + sk, Vector3(-fang * 0.6, 0, 0))
		r._nudge("claw_" + sk, Vector3(-0.35 * drop, 0, 0))
		r._nudge("finger_" + sk, Vector3(0, (1.0 if sk == "r" else -1.0) * 0.25 * drop, 0))
	for k in r._tail:
		r._nudge(k, Vector3(0.30 * drop, 0, 0))
