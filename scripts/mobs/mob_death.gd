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
## Every death is a few keyed curves (stagger, fall, impact bounce, twitch)
## turned into a handful of body parameters, and one applier per plan turns
## those into pivot rotations. Timings follow art/STYLE_GUIDE.md: anticipation
## (a stagger), a fast fall that accelerates into the ground, a small rebound
## on impact, then settling (twitches that fade, the head lolling last).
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
	"arachnid": [&"flip", &"splay", &"crumple"],
}

## Deaths that read well after a big hit.
const VIOLENT := [&"rear", &"backward", &"spin", &"burst", &"plummet", &"rear_fall", &"flip"]

## [time, kind, strength] per style. "land" is the final impact.
const BEATS := {
	&"topple": [[0.75, &"land", 1.0]],
	&"buckle": [[0.35, &"impact", 0.4], [0.85, &"land", 1.0]],
	&"rear": [[0.95, &"land", 1.1]],
	&"slump": [[0.6, &"land", 0.8]],
	&"sink": [[0.7, &"impact", 0.7], [1.35, &"impact", 0.9], [2.45, &"land", 1.2]],
	&"fold": [[0.34, &"impact", 0.3], [1.0, &"land", 0.8]],
	&"forward": [[0.4, &"impact", 0.35], [0.85, &"land", 1.0]],
	&"backward": [[0.72, &"land", 1.1]],
	&"kneel": [[0.45, &"impact", 0.5], [1.75, &"land", 1.0]],
	&"spin": [[0.85, &"land", 1.0]],
	&"crumble": [[0.5, &"land", 0.9]],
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
	&"flip": [[0.62, &"land", 1.0]],
	&"splay": [[0.3, &"land", 0.9]],
	&"crumple": [[0.6, &"land", 0.9]],
}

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
			out.append(e.duplicate())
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

static func pose(rig: MobRig) -> void:
	match rig.plan:
		"quadruped": _quadruped(rig)
		"biped": _biped(rig)
		"blob": _blob(rig)
		"flyer": _flyer(rig)
		"serpent": _serpent(rig)
		"arachnid": _arachnid(rig)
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

static func _quadruped(r: MobRig) -> void:
	var t := r._death_t
	var s := r.fall_side
	var B: Vector3 = r.shape.get("body", Vector3(0.4, 0.4, 0.7))
	var ll: float = r.shape.get("leg_len", 0.4)
	var body_y := ll + B.y * 0.6
	var p := {"pitch": 0.0, "roll": 0.0, "sway": 0.0, "drop": 0.0, "fold_f": 0.0, "fold_b": 0.0,
		"neck": 0.0, "loll": 0.0, "jaw": 0.0, "kick": 0.0, "legs_out": 0.0, "wing": 0.0, "bounce": 0.0, "shake": 0.0, "tuck": 0.0}
	match r.death_style:
		&"topple":
			var st := _k(t, 0.0, 0.3)
			var a := _fall(t, 0.3, 0.75)
			p.sway = -0.14 * st * (1.0 - a)
			p.fold_f = 0.2 * st * (1.0 - a)
			p.roll = a
			p.neck = -0.35 * st - 0.25 * _k(t, 0.75, 1.3)
			p.loll = _k(t, 0.8, 1.6)
			p.jaw = 0.25 * st + 0.2 * _k(t, 0.8, 1.2)
			p.legs_out = a
			p.kick = 0.35
			p.bounce = _bounce(t, 0.75, 0.1 * ll)
		&"buckle":
			var f := _out(t, 0.0, 0.35)
			var a := _fall(t, 0.45, 0.85)
			p.pitch = -0.32 * f * (1.0 - a * 0.7)
			p.drop = 0.35 * f
			p.fold_f = 0.9 * f * (1.0 - a * 0.6)
			p.fold_b = 0.25 * f * (1.0 - a)
			p.roll = a
			p.neck = -0.55 * f
			p.loll = _k(t, 0.9, 1.7)
			p.jaw = 0.3 * _k(t, 0.85, 1.2)
			p.legs_out = a * 0.7
			p.kick = 0.3
			p.bounce = _bounce(t, 0.35, 0.05 * ll) + _bounce(t, 0.85, 0.1 * ll)
		&"rear":
			var up := _out(t, 0.0, 0.35)
			var a := _fall(t, 0.4, 0.95)
			p.pitch = 0.6 * up * (1.0 - _k(t, 0.4, 0.95))
			p.fold_b = 0.45 * up * (1.0 - a)
			p.roll = a
			p.neck = 0.55 * up * (1.0 - a) - 0.3 * _k(t, 0.95, 1.5)
			p.jaw = 0.7 * up * (1.0 - a * 0.6)
			p.loll = _k(t, 1.0, 1.8)
			p.legs_out = a
			p.kick = 0.5
			p.wing = 0.9 * up * (1.0 - a)
			p.bounce = _bounce(t, 0.95, 0.12 * ll)
		&"slump":
			var c := _out(t, 0.0, 0.6)
			p.fold_f = c
			p.fold_b = c
			p.drop = 0.85 * c
			p.neck = -0.25 * c - 0.45 * _k(t, 0.6, 1.3)
			p.loll = _k(t, 0.7, 1.5) * 0.6
			p.roll = 0.22 * _k(t, 1.1, 1.8)
			p.jaw = 0.25 * _k(t, 0.6, 1.0)
			p.bounce = _bounce(t, 0.6, 0.04 * ll)
		&"sink", &"fold":
			# On its knees, then its haunches, and only then over on its side,
			# with the legs under it. A great weight takes its time.
			var q := t if r.death_style == &"sink" else t * 2.2
			var f := _out(q, 0.05, 0.7)
			var c := _out(q, 0.75, 1.35)
			var a := _fall(q, 1.65, 2.45)
			p.sway = 0.07 * sin(q * 5.0) * f * (1.0 - a)
			p.pitch = -0.26 * f * (1.0 - c)
			p.drop = 0.34 * f + 0.38 * c
			p.tuck = 1.0
			p.fold_f = f * (1.0 - 0.22 * a)
			p.fold_b = c * (1.0 - 0.18 * a)
			p.roll = 0.86 * a
			p.neck = 0.18 * f * (1.0 - c) - 0.34 * c - 0.12 * _k(q, 2.5, 3.2)
			p.loll = _k(q, 2.4, 3.3)
			p.jaw = 0.35 * f * (1.0 - c) + 0.22 * _k(q, 2.45, 2.9)
			p.kick = 0.08
			p.bounce = _bounce(q, 0.7, 0.03 * ll) + _bounce(q, 1.35, 0.04 * ll) + _bounce(q, 2.45, 0.05 * ll)
			for i in 4:
				if r.pivots.has("trunk%d" % i):
					r._nudge("trunk%d" % i, Vector3(0.45 * f * (1.0 - c) + [0.5, 0.45, 0.35, 0.3][i] * c * (1.0 - 0.75 * a), 0.0, s * -0.12 * a))
		&"boss":
			var b: Array = BOSS_BEATS.quadruped
			var roar := roar_amount(r)
			var f := _out(t, b[1] - 0.45, b[1])
			var c := _out(t, b[1] + 0.2, b[1] + 0.7)
			var a := _fall(t, b[2] - 0.55, b[2])
			p.shake = _shake(t, 0.0, b[1], 0.05)
			p.pitch = 0.35 * roar - 0.3 * f * (1.0 - c)
			p.neck = 0.7 * roar - 0.4 * f - 0.3 * _k(t, b[2], b[2] + 0.8)
			p.jaw = 0.9 * roar + 0.25 * _k(t, b[2], b[2] + 0.5)
			p.wing = 1.0 * roar - 0.5 * a
			p.fold_f = maxf(0.9 * f, c)
			p.fold_b = c
			p.drop = 0.3 * f + 0.55 * c
			p.roll = a
			p.legs_out = a
			p.loll = _k(t, b[2] + 0.1, b[2] + 1.2)
			p.kick = 0.15
			p.bounce = _bounce(t, b[1], 0.05 * ll) + _bounce(t, b[2], 0.12 * ll)
		_:
			p.roll = _fall(t, 0.0, 0.7)
	var roll: float = p.roll
	r._nudge("root", Vector3(p.pitch, 0.0, s * (PI * 0.5 * roll + p.sway) + p.shake),
		Vector3(s * -body_y * 0.55 * roll, B.x * 0.95 * roll * roll - p.drop * ll * (1.0 - roll) + p.bounce, 0.0))
	r._nudge("neck", Vector3(p.neck, s * 0.5 * p.loll * roll, 0))
	r._nudge("head", Vector3(-0.2 * p.loll, 0, s * 0.2 * p.loll))
	r._nudge("jaw", Vector3(-p.jaw, 0, 0))
	var i := 0
	for L: Array in r._legs:
		var k: String = L[0]
		var front: bool = L[2]
		var fs := 1.0 if front else -1.0
		var fold: float = p.fold_f if front else p.fold_b
		var kick: float = _twitch(t, r._land_t, r._land_t + 1.8, 13.0 + i * 2.0, i * 1.9) * p.kick
		r._nudge(k + "_u", Vector3(fs * ((1.25 + 0.2 * p.tuck) * fold + 0.45 * p.legs_out) + kick, 0, 0))
		r._nudge(k + "_l", Vector3(-fs * (2.2 + 0.6 * p.tuck) * fold - 0.25 * p.legs_out + kick * 0.6, 0, 0))
		i += 1
	for k in r._tail:
		r._nudge(k, Vector3(0.12 * roll, s * 0.2 * roll, 0))
	for side in ["l", "r"]:
		var sgn := 1.0 if side == "r" else -1.0
		r._nudge("wing_" + side, Vector3(0, 0, sgn * p.wing - sgn * 0.4 * roll))


# --- Biped -----------------------------------------------------------------

static func _biped(r: MobRig) -> void:
	var t := r._death_t
	var s := r.fall_side
	var T: Vector3 = r.shape.get("torso", Vector3(0.4, 0.4, 0.3))
	var ll: float = r.shape.get("leg_len", 0.6)
	var p := {"pitch": 0.0, "roll": 0.0, "yaw": 0.0, "crouch": 0.0, "torso": 0.0, "head": 0.0,
		"jaw": 0.0, "arms_up": 0.0, "arms_out": 0.0, "limp": 0.0, "bounce": 0.0, "lift": 0.0, "shake": 0.0,
		"head_side": 0.0}
	match r.death_style:
		&"forward":
			var c := _out(t, 0.0, 0.4)
			var f := _fall(t, 0.42, 0.85)
			p.crouch = 0.55 * c * (1.0 - f * 0.4)
			p.torso = -0.35 * c
			p.head = -0.3 * c
			p.pitch = -PI * 0.47 * f
			p.arms_up = 0.5 * c - 0.3 * f
			p.arms_out = 0.5 * f
			p.limp = 1.0
			p.jaw = 0.3 * c
			p.head_side = _k(t, 0.9, 1.5)
			p.bounce = _bounce(t, 0.85, 0.12 * ll)
		&"backward":
			var j := _out(t, 0.0, 0.18)
			var f := _fall(t, 0.12, 0.72)
			p.torso = 0.55 * j * (1.0 - f * 0.6)
			p.head = 0.5 * j
			p.arms_up = 1.4 * j * (1.0 - _k(t, 0.72, 1.1) * 0.6)
			p.arms_out = 0.6 * j
			p.pitch = PI * 0.47 * f
			p.lift = 0.25 * f * (1.0 - _k(t, 0.72, 1.0))
			p.jaw = 0.5 * j
			p.head_side = _k(t, 0.85, 1.4)
			p.bounce = _bounce(t, 0.72, 0.14 * ll)
		&"kneel":
			var c := _out(t, 0.0, 0.45)
			var sway := sin(t * 3.0) * 0.06 * _k(t, 0.45, 0.8) * (1.0 - _k(t, 1.3, 1.5))
			var f := _fall(t, 1.3, 1.75)
			p.crouch = 0.95 * c
			p.torso = -0.2 * c - 0.25 * _k(t, 0.6, 1.2) + sway
			p.head = -0.45 * _k(t, 0.5, 1.1)
			p.limp = 1.0
			p.roll = 0.92 * f
			p.arms_out = 0.3 * f
			p.head_side = _k(t, 1.8, 2.3)
			p.bounce = _bounce(t, 0.45, 0.05 * ll) + _bounce(t, 1.75, 0.1 * ll)
		&"spin":
			var w := _out(t, 0.0, 0.55)
			var f := _fall(t, 0.3, 0.85)
			p.yaw = s * 1.7 * w
			p.crouch = 0.45 * _k(t, 0.0, 0.4) * (1.0 - f * 0.5)
			p.roll = 0.95 * f
			p.arms_out = 0.9 * w
			p.arms_up = 0.4 * w
			p.torso = -0.2 * w
			p.limp = f
			p.head_side = _k(t, 0.9, 1.4)
			p.bounce = _bounce(t, 0.85, 0.12 * ll)
		&"crumble":
			# Strings cut: everything folds straight down into a heap.
			var c := _fall(t, 0.0, 0.5)
			p.crouch = 1.15 * c
			p.torso = -0.7 * _out(t, 0.1, 0.6)
			p.head = -0.6 * _k(t, 0.2, 0.7)
			p.limp = 1.0
			p.arms_out = 0.2 * c
			p.roll = 0.3 * _k(t, 0.55, 1.1)
			p.pitch = -0.35 * _k(t, 0.5, 1.0)
			p.head_side = _k(t, 0.6, 1.2)
			p.bounce = _bounce(t, 0.5, 0.06 * ll)
		&"boss":
			var b: Array = BOSS_BEATS.biped
			var roar := roar_amount(r)
			var stagger := _k(t, 0.0, 0.3) * (1.0 - roar)
			var c := _out(t, b[1] - 0.4, b[1])
			var f := _fall(t, b[2] - 0.5, b[2])
			var sway := sin(t * 2.2) * 0.07 * _k(t, b[1], b[1] + 0.3) * (1.0 - _k(t, b[2] - 0.6, b[2] - 0.4))
			p.shake = _shake(t, 0.0, b[1] + 0.5, 0.04)
			p.crouch = 0.25 * stagger * (1.0 - c) + 0.95 * c
			p.torso = 0.45 * roar - 0.25 * stagger + sway - 0.3 * c
			p.head = 0.6 * roar - 0.4 * _k(t, b[1], b[1] + 0.6)
			p.jaw = 0.8 * roar + 0.2 * f
			p.arms_up = 0.6 * roar
			p.arms_out = 1.1 * roar + 0.4 * f
			p.limp = maxf(c, f)
			p.pitch = -PI * 0.47 * f
			p.head_side = _k(t, b[2] + 0.1, b[2] + 0.8)
			p.bounce = _bounce(t, b[1], 0.05 * ll) + _bounce(t, b[2], 0.12 * ll)
		_:
			p.pitch = -PI * 0.47 * _fall(t, 0.0, 0.7)
	var pitch: float = p.pitch
	var roll: float = p.roll
	var lying := maxf(absf(pitch) / (PI * 0.47), roll)
	# Lying down: lift by the torso's depth so it rests on the ground, not in it.
	var rest_h := (T.z if absf(pitch) > 0.0 else T.x) * 1.1 * lying * lying
	r._nudge("root", Vector3(pitch, p.yaw, s * roll * PI * 0.47 + p.shake),
		Vector3(0, rest_h + p.bounce + p.lift * ll, 0))
	var crouch: float = p.crouch
	r._nudge("hips", Vector3.ZERO, Vector3(0, -crouch * ll * 0.95, 0))
	r._nudge("torso", Vector3(p.torso, 0, 0))
	r._nudge("head", Vector3(p.head, s * 0.5 * p.head_side, -s * 0.35 * p.head_side))
	r._nudge("jaw", Vector3(-p.jaw, 0, 0))
	var limp: float = p.limp
	var i := 0
	for sk: String in ["l", "r"]:
		var sgn := 1.0 if sk == "r" else -1.0
		var tw := _twitch(t, r._land_t, r._land_t + 1.4, 11.0 + i * 3.0, i * 2.4) * 0.25
		r._nudge("arm_" + sk, Vector3(p.arms_up + tw, 0, sgn * (p.arms_out + 0.15 * limp)))
		r._nudge("elbow_" + sk, Vector3(0.35 * limp, 0, 0))
		r._nudge("thigh_" + sk, Vector3(crouch * 1.4 - 0.15 * lying + tw * 0.5, 0, sgn * 0.08 * lying))
		r._nudge("knee_" + sk, Vector3(-crouch * 2.6 - 0.2 * lying, 0, 0))
		i += 1
	for k in r._tail:
		r._nudge(k, Vector3(0.2 * lying, 0, 0))
	if r._land_t > 0.0 and r.is_inside_tree():
		_drop_arms(r, _k(t, r._land_t - 0.05, r._land_t + 0.4) * clampf(lying, 0.0, 1.0))


## Nothing holds a dead arm up: whichever way the body fell, each arm swings
## down about its shoulder until the hand lies on the ground.
static func _drop_arms(r: MobRig, amount: float) -> void:
	if amount <= 0.0:
		return
	var up := r.global_basis.y.normalized()      # off the ground it lies on, which may slope
	var thick: float = float(r.shape.get("fist", 0.12)) * 0.8 * r.global_basis.get_scale().y
	for sk: String in ["l", "r"]:
		var arm := r._p("arm_" + sk)
		var hand := r._p("hand_" + sk)
		if arm == null or hand == null:
			continue
		var from := arm.global_position
		var way := hand.global_position - from
		var reach := way.length()
		var high := (from - r.global_position).dot(up) - thick
		if reach < 0.01 or way.dot(up) <= -high:      # already down
			continue
		var flat := way.slide(up)
		if flat.length() < reach * 0.2:         # straight up: let it fall to the front
			flat -= r._p("torso").global_basis.z.slide(up).normalized() * reach * 0.3
		var down := clampf(high, -0.2 * reach, 0.96 * reach)
		var want := flat.normalized() * sqrt(reach * reach - down * down) - up * down
		var turn := Quaternion(way / reach, want / reach)
		arm.global_basis = Basis(Quaternion.IDENTITY.slerp(turn, amount)) * arm.global_basis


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
	var wing_fold := 0.0
	var wing_flap := 0.0
	match r.death_style:
		&"spiral":
			root_rot = Vector3(-0.5 * _k(air_t, 0.0, 0.3), air_t * 9.0 * s, s * 0.9 * _k(air_t, 0.0, 0.3))
			wing_flap = sin(t * 11.0) * 0.4 * (1.0 - _k(t, 0.0, 1.0)) * (1.0 - ground)
			wing_fold = 0.3
		&"plummet":
			root_rot = Vector3(-1.3 * _out(air_t, 0.0, 0.35) - air_t * 1.5, 0, s * air_t * 2.0)
			wing_fold = 1.0 * _out(t, 0.0, 0.2) * (1.0 - ground * 0.5)
		&"flutter":
			var weak := 1.0 - _k(air_t, 0.0, 1.2)
			wing_flap = sin(t * (14.0 if style == "moth" else 9.0)) * 0.7 * weak * (1.0 - ground)
			root_rot = Vector3(0.3 * sin(t * 5.0) * weak, 0, s * (0.5 * (1.0 - weak) + 0.25 * sin(t * 4.0)))
		&"boss":
			var roar := roar_amount(r)
			wing_flap = sin(t * 7.0) * 0.9 * roar
			root_rot = Vector3(0.5 * roar - 1.0 * _k(air_t, 1.0, 1.6), 0, s * air_t * 1.2 * _k(air_t, 1.0, 1.6))
		_:
			root_rot = Vector3(-air_t * 2.0, 0, s * air_t * 3.0)
	# On the ground: it lies ON its belly, a little to one side, each wing drooping
	# from the shoulder until its tip rests on the earth, a last few flaps.
	var B: Vector3 = r.shape.get("body", Vector3(0.2, 0.2, 0.4))
	var span := float(r.shape.get("span", 1.0))
	var lean := s * 0.10
	var rot := root_rot.lerp(Vector3(0.03, root_rot.y, lean), ground)
	var up := B.y * 0.92
	var droop := -asin(clampf(up * 0.8 / maxf(span, 0.1), 0.0, 0.6))
	r._nudge("root", rot, Vector3(0, up * ground + _bounce(t, maxf(r._landed_at, 0.0), B.y * 0.6) * float(fell), 0))
	var last_flaps := _twitch(t, maxf(r._landed_at, 0.0), maxf(r._landed_at, 0.0) + 1.6, 12.0, 0.7) * 0.5 * float(fell)
	for sk: String in ["l", "r"]:
		var sgn := 1.0 if sk == "r" else -1.0
		var wf := wing_fold * (1.0 - ground)
		r._nudge("wing_" + sk, Vector3(0, sgn * wf * 0.9, sgn * (wing_flap - 0.9 * wf)))
		r._nudge("wing_" + sk + "_tip", Vector3(0, sgn * wf * 0.5, 0))
		var beat := maxf(last_flaps * (0.5 + 0.5 * sgn * s), 0.0)
		_settle(r, "wing_" + sk, Vector3(0, -sgn * 0.18, sgn * (droop + beat) - lean), ground)
		_settle(r, "wing_" + sk + "_tip", Vector3(0, -sgn * 0.22, sgn * beat * 0.5), ground)
		r._nudge("talon_" + sk, Vector3(1.2 * ground + 0.4 * _twitch(t, 0.0, 2.5, 15.0, sgn), 0, 0))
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
	var rad: float = r.shape.get("radius", 0.2)
	var rear := 0.0      # front raised (radians per segment)
	var slam := 0.0      # front driven into the ground
	var thrash := 0.0
	var roll := 0.0
	var coil := 0.0
	var jaw := 0.0
	var frill := 0.0
	var lift := 0.0
	match r.death_style:
		&"thrash":
			thrash = 0.55 * (1.0 - _k(t, 0.2, 2.0))
			rear = 0.25 * _out(t, 0.0, 0.15) * (1.0 - _fall(t, 0.15, 0.45))
			roll = 0.9 * _k(t, 0.3, 1.2)
			jaw = 0.6 * (1.0 - _k(t, 0.5, 1.4))
			lift = rad * 0.6 * roll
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
			roll = 0.35 * _k(t, 1.0, 1.6)
			thrash = 0.12 * _k(t, 0.95, 1.1) * (1.0 - _k(t, 1.1, 2.0))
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
			roll = 0.5 * _k(t, b[2] + 0.2, b[2] + 1.2)
			lift = rad * 0.3 * roll
	r._nudge("root", Vector3(0, 0, s * roll * PI * 0.5), Vector3(0, lift, 0))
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

static func _arachnid(r: MobRig) -> void:
	var t := r._death_t
	var s := r.fall_side
	var hh: float = r.shape.get("hip_h", 0.5)
	var flip := 0.0      # 0..1 onto its back
	var hop := 0.0
	var drop := 0.0      # body down to the ground
	var curl := 0.0      # legs curl in
	var splay := 0.0     # legs flatten out
	var tilt := 0.0
	var twitch := 0.5
	var abd := 0.0
	var fang := 0.0
	match r.death_style:
		&"flip":
			var up := _out(t, 0.0, 0.25)
			var f := _k(t, 0.1, 0.62)
			hop = hh * 0.6 * up * (1.0 - _fall(t, 0.25, 0.62))
			flip = f
			curl = _out(t, 0.62, 1.6)
			fang = 0.5 * (1.0 - curl)
		&"splay":
			var f := _fall(t, 0.0, 0.3)
			splay = f
			drop = f
			abd = -0.25 * _k(t, 0.3, 0.8)
			curl = 0.35 * _k(t, 1.0, 2.2)
			twitch = 0.7
		&"crumple":
			var c := _out(t, 0.0, 0.6)
			drop = c * 0.85
			tilt = s * 0.45 * c
			curl = 0.75 * c
			abd = 0.25 * c
			fang = 0.4 * c
		&"boss":
			var b: Array = BOSS_BEATS.arachnid
			var roar := roar_amount(r)
			var f := _fall(t, b[2] - 0.45, b[2])
			var c := _out(t, b[1] - 0.35, b[1])
			drop = 0.5 * c * (1.0 - f) + f
			tilt = s * 0.3 * f
			splay = f
			curl = 0.8 * _k(t, b[2] + 0.3, b[2] + 1.5)
			fang = roar
			abd = -0.4 * roar
	# Flip about the body's centre, not the feet: keep the centre where it
	# should be (up in the hop, then resting on its back).
	var th: float = r.shape.get("thorax", 0.3)
	var lying := flip
	var ang := PI * flip
	var centre_h := lerpf(hh, th * 0.7, flip) + hop
	r._nudge("root", Vector3(0, 0, s * ang + tilt),
		Vector3(s * hh * sin(ang), centre_h - hh * cos(ang) + _bounce(t, r._land_t, hh * 0.25), 0))
	r._nudge("body", Vector3.ZERO, Vector3(0, -hh * 0.8 * drop * (1.0 - lying), 0))
	r._nudge("abdomen", Vector3(abd, 0, 0))
	var i := 0
	for L: Array in r._legs:
		var key: String = L[0]
		var tw := _twitch(t, r._land_t, r._land_t + 2.2, 15.0 + i * 1.3, i * 1.7) * twitch * 0.35
		r._nudge(key + "_h", Vector3(0, 0, -curl * 0.7 - splay * 0.7 + tw))
		r._nudge(key + "_k", Vector3(0, 0, -curl * 0.9 + splay * 1.6 + tw * 0.6))
		i += 1
	for sk in ["l", "r"]:
		r._nudge("fang_" + sk, Vector3(-fang * 0.6, 0, 0))
		r._nudge("finger_" + sk, Vector3(0, (1.0 if sk == "r" else -1.0) * -0.5 * curl, 0))
	var j := 0
	for k in r._tail:
		r._nudge(k, Vector3(-0.25 * maxf(curl, drop) * (1.0 if j > 0 else 0.5), 0, 0))
		j += 1
