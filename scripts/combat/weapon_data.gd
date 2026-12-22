class_name WeaponData
extends Resource
## Numbers for one weapon. The combat code reads these; the armour and
## weapons thread (scripts/items/) fills them from its catalogue with
## ItemCatalog.weapon_data(id) and builds the meshes itself.
##
## How a weapon moves comes from `kind` (see CombatMoves). Finer item types
## map onto a kind: a maul is a two-handed "hammer", a halberd is a "spear".
##
## Visuals: if `scene` is set, the Combatant attaches it to the hand. Grip at
## the scene origin, blade/shaft along +Y. Optional children: "Tip" (blade
## tip) and "Muzzle" (where bolts, arrows and spells leave). Leave `scene`
## null when something else (the Equipment node) attaches the mesh.

const MELEE_KINDS := ["fists", "dagger", "sword", "greatsword", "axe", "hammer", "mace", "spear"]
const RANGED_KINDS := ["crossbow", "bow"]
const MAGIC_KINDS := ["staff", "wand"]
const KINDS := ["fists", "dagger", "sword", "greatsword", "axe", "hammer", "mace", "spear",
		"crossbow", "bow", "staff", "wand", "shield"]

@export var id: StringName = &"fists"
@export var display_name: String = "Bare hands"
@export_enum("fists", "dagger", "sword", "greatsword", "axe", "hammer", "mace", "spear",
		"crossbow", "bow", "staff", "wand", "shield") var kind: String = "fists"
## Base damage of a light hit. Combos and heavies multiply it.
@export var damage: float = 8.0
@export_enum("slash", "blunt", "pierce", "magic", "fire", "frost", "shadow", "nature") var damage_type: String = "blunt"
## 1 = normal. 1.3 swings 30% faster.
@export var attack_speed: float = 1.0
## Metres in front of the body that a swing reaches.
@export var reach: float = 1.4
@export var stamina_cost: float = 12.0
## Stagger power. Targets stagger when their poise runs out.
@export var poise: float = 10.0
@export_range(0.0, 1.0) var crit_chance: float = 0.05
@export var two_handed: bool = false
## Share of damage a block stops (shields ~0.9, swords ~0.6, fists ~0.3).
@export_range(0.0, 1.0) var block_reduction: float = 0.5

## Kilograms. Swing sounds, hit-stop and camera kick scale with it.
@export var weight: float = 2.5
## Extras from the item (ItemCatalog "effects"), all optional:
##   bleed / burn: share of the hit dealt again over 3 s (slash / fire DoT)
##   lifesteal: share of damage dealt healed back
##   armor_pierce: armour reduction ignored (0..1)
##   guard_break: extra stamina a blocked hit costs the blocker (multiplier)
##   chill: seconds the target moves at half speed
@export var effects: Dictionary = {}

@export_group("Crossbow and bow")
@export var bolt_speed: float = 60.0
@export var reload_time: float = 1.1
## Bow only: seconds to a full draw. Early release fires weaker.
@export var bow_draw_time: float = 0.8

@export_group("Staff and wand")
@export_enum("bolt", "nova", "lance") var spell: String = "bolt"
@export var mana_cost: float = 12.0
@export var spell_color: Color = Color(0.55, 0.38, 1.0)

@export_group("Visuals")
@export var scene: PackedScene
## A kind of weapon rather than an item: whoever holds it is given a real one to show (Equipment.carry).
var generic := false


func is_melee() -> bool:
	return kind in MELEE_KINDS


func is_ranged() -> bool:
	return kind in RANGED_KINDS


func is_magic() -> bool:
	return kind in MAGIC_KINDS


## A quick weapon without a .tres, for tests, NPCs and placeholders.
static func make(kind_: String, opts: Dictionary = {}) -> WeaponData:
	var w := WeaponData.new()
	w.kind = kind_
	w.id = StringName(kind_)
	w.generic = true
	var base: Dictionary = DEFAULTS.get(kind_, {})
	for k in base:
		w.set(k, base[k])
	for k in opts:
		w.set(k, opts[k])
	return w


## Sensible starting numbers per kind. Real items override these.
const DEFAULTS := {
	"fists": {"display_name": "Bare hands", "damage": 6.0, "damage_type": "blunt", "attack_speed": 1.25, "reach": 1.1, "stamina_cost": 8.0, "poise": 6.0, "block_reduction": 0.3},
	"dagger": {"display_name": "Dagger", "damage": 9.0, "damage_type": "pierce", "attack_speed": 1.4, "reach": 1.2, "stamina_cost": 8.0, "poise": 6.0, "crit_chance": 0.15, "block_reduction": 0.35},
	"sword": {"display_name": "Arming sword", "damage": 14.0, "damage_type": "slash", "attack_speed": 1.0, "reach": 1.7, "stamina_cost": 12.0, "poise": 12.0, "block_reduction": 0.6},
	"greatsword": {"display_name": "Greatsword", "damage": 24.0, "damage_type": "slash", "attack_speed": 0.72, "reach": 2.3, "stamina_cost": 22.0, "poise": 26.0, "two_handed": true, "block_reduction": 0.7},
	"axe": {"display_name": "War axe", "damage": 17.0, "damage_type": "slash", "attack_speed": 0.9, "reach": 1.6, "stamina_cost": 15.0, "poise": 16.0, "crit_chance": 0.08, "block_reduction": 0.5},
	"hammer": {"display_name": "War hammer", "damage": 26.0, "damage_type": "blunt", "attack_speed": 0.68, "reach": 1.9, "stamina_cost": 24.0, "poise": 34.0, "two_handed": true, "block_reduction": 0.6},
	"mace": {"display_name": "Flanged mace", "damage": 15.0, "damage_type": "blunt", "attack_speed": 0.95, "reach": 1.5, "stamina_cost": 14.0, "poise": 20.0, "block_reduction": 0.5},
	"spear": {"display_name": "Spear", "damage": 15.0, "damage_type": "pierce", "attack_speed": 1.0, "reach": 2.6, "stamina_cost": 13.0, "poise": 12.0, "two_handed": true, "block_reduction": 0.5},
	"crossbow": {"display_name": "Crossbow", "damage": 30.0, "damage_type": "pierce", "attack_speed": 1.0, "reach": 1.2, "stamina_cost": 6.0, "poise": 18.0, "two_handed": true, "bolt_speed": 70.0, "reload_time": 1.2, "block_reduction": 0.2},
	"bow": {"display_name": "Hunting bow", "damage": 22.0, "damage_type": "pierce", "attack_speed": 1.0, "reach": 1.2, "stamina_cost": 10.0, "poise": 10.0, "two_handed": true, "bolt_speed": 55.0, "bow_draw_time": 0.8, "block_reduction": 0.2},
	"staff": {"display_name": "Oak staff", "damage": 20.0, "damage_type": "magic", "attack_speed": 0.9, "reach": 1.8, "stamina_cost": 10.0, "poise": 14.0, "two_handed": true, "spell": "bolt", "mana_cost": 14.0, "bolt_speed": 26.0, "block_reduction": 0.45},
	"wand": {"display_name": "Wand", "damage": 11.0, "damage_type": "magic", "attack_speed": 1.4, "reach": 1.0, "stamina_cost": 6.0, "poise": 6.0, "spell": "bolt", "mana_cost": 7.0, "bolt_speed": 34.0, "block_reduction": 0.25},
	"shield": {"display_name": "Round shield", "damage": 7.0, "damage_type": "blunt", "attack_speed": 1.0, "reach": 1.1, "stamina_cost": 10.0, "poise": 14.0, "block_reduction": 0.9},
}
