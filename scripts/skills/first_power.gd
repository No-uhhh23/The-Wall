class_name FirstPower
extends Node
## Tells a new hero, once in a quiet moment and once more beyond the Wall, that there is a power to choose. Silent for
## good as soon as a first point is spent. Child of SkillCaster. Which key uses the power is told in the fight itself
## (FightLessons); that a point waits to be spent stands beside the level (SkillBar).

const EVERY := 0.5
const QUIET := 15.0          # seconds in which nothing else happens
const LILYS := 45.0          # Lily has a shop to look at first
const AGAIN := 120.0         # the second one never sooner after the first than this

var caster: SkillCaster
var _wait := EVERY
var _quiet := 0.0
var _since := INF


func _process(delta: float) -> void:
	_since += delta
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	if not due():
		if PlayerData.points_spent() > 0:
			Tips.mark("power")
			Tips.mark("power_again")
			if _hud():
				_hud().done_with(Tips.title("power"))
				_hud().done_with(Tips.title("power_again"))
		if Tips.seen("power_again"):
			set_process(false)
		return
	_quiet = _quiet + EVERY if calm() else 0.0
	var first := not Tips.seen("power")
	if _quiet < (LILYS if first and SaveGame.class_id == "apothecary" and not SkillRuntime.beyond else QUIET) or (not first and (not SkillRuntime.beyond or _since < AGAIN)):
		return
	var id := "power" if first else "power_again"
	if _hud().tip(id, Tips.title(id), Tips.text(id).replace("{skills}", way()).replace("{use}", Controls.key("skill_1"))):
		_quiet = 0.0
		_since = 0.0


## A point, nothing learned yet, and something not said yet.
static func due() -> bool:
	return PlayerData.skill_points > 0 and PlayerData.points_spent() == 0 and not Tips.seen("power_again")


## How the Skills page is reached with what is in your hands.
static func way() -> String:
	if Controls.on_pad and Controls.pad_text("menu_skills") == "":
		return Controls.fill("{menu_inventory}, then {page_on} as far as Skills,")
	return Controls.key("menu_skills")


## The shortest form of it, for the badge beside the level.
static func sign_of() -> String:
	return Controls.key("menu_inventory" if Controls.on_pad and Controls.pad_text("menu_skills") == "" else "menu_skills")


func _hud() -> Node:
	var hud: Variant = get_node("/root/Essentials").hud
	return hud if is_instance_valid(hud) else null      # by path: tests name this class before the autoloads are there


func calm() -> bool:
	var c := caster.combatant if is_instance_valid(caster) else null
	if c == null or c.is_dead() or c.in_combat() or c.in_duel() or _hud() == null or _hud().tip_visible():
		return false
	if not SaveGame.intro_done and SaveGame.loaded or get_node("/root/Journey").intro_pending or RoadQuiet.on or Combat.accord_failing:
		return false
	if DialogueBox.speaking > 0 or TitleCard.due > 0 or SkillBar.telling() or Notices.busy() or Blackout.is_dark():
		return false
	return not (get_tree().get_nodes_in_group("modal_ui") + get_tree().get_nodes_in_group("game_menu")).any(func(n: Node) -> bool: return n.get("is_open") == true)
