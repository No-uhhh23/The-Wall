class_name CarryHome
extends FirstPower
## Says once, in the first quiet moment, that experience now has to be carried home: up to
## EconomyBalance.SEASONED_LEVEL it counted on the spot. Child of SkillCaster, beyond the Wall only.

const BREATH := 3.0          # seconds after the fight


func _process(delta: float) -> void:
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = EVERY
	if Tips.seen("carry_home"):
		set_process(false)
		return
	if PlayerData.level >= EconomyBalance.OPEN_LEVEL:      # a journey from before this line: they know
		Tips.mark("carry_home")
		return
	if PlayerData.carried_xp <= 0 or EconomyBalance.is_green():
		return
	_quiet = _quiet + EVERY if calm() else 0.0
	if _quiet >= BREATH:
		_hud().tip("carry_home", Tips.title("carry_home"), Tips.text("carry_home"))
