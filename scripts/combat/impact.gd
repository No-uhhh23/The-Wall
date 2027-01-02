extends RefCounted
## What a blow meets, and what flies off it: blood from flesh, sparks and
## splinters from stone, ice, crystal and plate, slime, chips of wood.
## Combatant._hit marks each blow (where, which way it shoves, what it met);
## CombatFX, CombatSounds, PoseDriver, MobRig and the camera read the marks:
##   info.at      Vector3, where the weapon touched (world)
##   info.push    Vector3, the way the blow travels (world, unit length)
##   info.met     "flesh", "stone", "ice", "crystal", "wood", "bone", "slime", "plate", "spirit"

const Swings := preload("res://scripts/characters/anim/swings.gd")
const STONY := ["sentinel", "gargant", "golem", "tortoise", "crab", "mantis"]
const WOODEN := ["treant", "thornkin", "rootwarden", "leafmother"]
const COLORS := {
	"stone": Color(0.5, 0.47, 0.43), "ice": Color(0.62, 0.87, 1.0), "crystal": Color(0.72, 0.62, 1.0),
	"wood": Color(0.34, 0.22, 0.12), "bone": Color(0.78, 0.74, 0.63), "plate": Color(1.0, 0.72, 0.34), "spirit": Color(0.7, 0.9, 1.0),
}

static var _met := {}      # monster kind -> what it is made of


static func met(target: Node) -> String:
	var def = target.get("def")
	if def is Dictionary and target.has_method("collision_size"):
		var id := str(target.get("mob_id"))
		if not _met.has(id):
			_met[id] = _made_of(id, def)
		return _met[id]
	var eq := target.get_node_or_null("Equipment") as Equipment
	if eq and str(eq.get_item("chest").get("armor_weight", "")) == "heavy":
		return "plate"
	return "flesh"


static func _made_of(id: String, def: Dictionary) -> String:
	for w: String in STONY:
		if id.contains(w):
			return "stone"
	for w: String in WOODEN:
		if id.contains(w):
			return "wood"
	if id.contains("revenant"):
		return "bone"
	if "armor" in def.get("features", []):
		return "plate"
	match str(def.get("death_fx", "")):
		"shatter":
			return "crystal"
		"spirit":
			return "spirit"
	if id.contains("wisp") or id.contains("wraith"):
		return "spirit"
	if def.get("plan", "") == "blob":
		return "slime"
	return "flesh"


## Fills in where the blow of `swing` touched `target`, and which way it goes.
static func mark(info: Dictionary, body: Node3D, target: Node3D, swing: String, tip: Vector3) -> void:
	var to := target.global_position - body.global_position
	to.y = 0.0
	to = to.normalized() if to.length_squared() > 0.0001 else -body.global_basis.z
	var way := body.global_basis.orthonormalized() * Swings.push_of(swing) if Swings.has(swing) else to
	info["push"] = (way + to * 0.45).normalized()
	var span := Combat.hit_span_of(target)
	var h := span.y - span.x
	var y := clampf(tip.y, target.global_position.y + span.x + h * 0.3, target.global_position.y + span.x + h * 0.82)
	var at := target.global_position - to * Combat.hit_radius_of(target, 0.3) * 0.8
	if target.has_method("nearest_part"):       # a monster's head may be nearer than its flank
		var part: Vector2 = target.call("nearest_part", body.global_position)
		at = body.global_position + Vector3(sin(part.y), 0, cos(part.y)) * maxf(part.x + 0.1, 0.4)
	info["at"] = Vector3(at.x, y, at.z)
	info["met"] = met(target)


## What flies when it lands. `size` about 1; a heavy blow 1.5.
static func burst(parent: Node3D, info: Dictionary, size: float) -> void:
	var at: Vector3 = info.at
	var push: Vector3 = info.push
	var what: String = info.get("met", "flesh")
	var out := (push + Vector3(0, 0.35, 0)).normalized()
	var heavy := size >= 1.3
	match what:
		"flesh", "plate":
			SpellArt.puffs(parent, at, SpellArt.BLOOD, {"amount": int(9 * size) + 4, "life": 0.55, "speed": 5.6 * size, "slow": 1.2, "dir": out, "spread": 26.0,
				"gravity": Vector3(0, -11.0, 0), "size": 0.075 * size, "stretch": 2.2, "damping": 0.6})
			SpellArt.puffs(parent, at, SpellArt.BLOOD, {"amount": 5, "life": 0.3, "speed": 1.8, "slow": 0.5, "spread": 100.0, "gravity": Vector3(0, -6.0, 0), "size": 0.11 * size, "damping": 1.5})
			if what == "plate":
				sparks(parent, at, out, COLORS.plate, size * 0.8, heavy)
			else:
				SpellArt.flash(parent, at, Color(1.0, 0.82, 0.62), 0.5 * size, false)
		"stone", "ice", "crystal", "wood", "bone":
			var col: Color = COLORS[what]
			MobFx.chips(parent, at, col, int(5 * size) + 3, out, 5.0 * size, 0.34 * size)
			if what in ["wood", "bone"]:
				MobFx.dust(parent, at, col.lightened(0.25), 0.25 * size, 5)
			else:
				MobFx.dust(parent, at, col.lightened(0.2), 0.22 * size, 5)
				sparks(parent, at, out, Color(1.0, 0.78, 0.45) if what == "stone" else col, size, heavy)
		"slime":
			SpellArt.puffs(parent, at, SpellArt.SLIME, {"amount": int(8 * size) + 3, "life": 0.7, "speed": 4.6 * size, "slow": 1.0, "dir": out, "spread": 40.0,
				"gravity": Vector3(0, -9.8, 0), "size": 0.15 * size, "tint": info.get("tint", Color(0.45, 0.7, 0.3))})
		_:
			SpellArt.puffs(parent, at, SpellArt.LIGHT, {"amount": int(9 * size) + 4, "life": 0.7, "speed": 3.6 * size, "slow": 0.6, "dir": out, "spread": 45.0,
				"size": 0.13, "damping": 2.5, "tint": COLORS.spirit})
			SpellArt.flash(parent, at, COLORS.spirit, 0.6 * size, heavy)


## Steel on something hard: a spray along the blow, and light on whoever stands near.
static func sparks(parent: Node3D, at: Vector3, out: Vector3, col: Color, size: float, lamp: bool) -> void:
	SpellArt.puffs(parent, at, SpellArt.LIGHT, {"amount": int(12 * size) + 5, "life": 0.42, "speed": 9.0 * size, "slow": 2.0, "dir": out, "spread": 34.0,
		"gravity": Vector3(0, -12.0, 0), "damping": 2.5, "size": 0.034 + 0.014 * size, "stretch": 6.0, "tint": col})
	SpellArt.flash(parent, at, col.lerp(Color.WHITE, 0.3), 0.6 * size, false)
	if lamp:
		SpellArt.cast_light(parent, at, col, size * 1.4, 0.28)
