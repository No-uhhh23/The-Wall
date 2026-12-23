extends SceneTree
## Headless: every combat sound event loads real recorded takes from audio/combat/.

const EVENTS := ["met_stone", "met_ice", "met_wood", "met_bone", "met_plate", "clash", "swing_great", "swing_thrust", "stomp",
	"effort_m", "effort_f", "hurt_m", "hurt_f", "swing_light", "swing_heavy", "hit_slash", "hit_pierce", "hit_blunt", "hit_magic",
	"hit_crit", "block_metal", "block_wood", "parry", "guard_break", "bow_draw", "bow_release",
	"crossbow_fire", "crossbow_reload", "cast", "cast_heavy", "spell_hit", "nova", "arrow_stick",
	"draw", "sheathe", "exposed", "riposte", "perfect_dodge", "feint", "arrow_whiz", "kill_confirm"]


func _initialize() -> void:
	var bad := 0
	for e: String in EVENTS:
		var s := CombatSounds.streams(e)
		var from_file: bool = not s.is_empty() and s[0].resource_path.begins_with("res://audio/combat/")
		var secs: float = (s[0] as AudioStream).get_length() if not s.is_empty() else 0.0
		print("%-16s %d takes  file=%s  %.2fs" % [e, s.size(), from_file, secs])
		if not from_file:
			bad += 1
	_bad = bad


var _bad := 0
var _frames := 0


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 2:
		CombatSounds.play_2d("hit_slash")
		CombatSounds.play_2d("kill_confirm")
		CombatSounds.play("hit_pierce", Vector3.ZERO)
		CombatSounds.play("arrow_whiz", Vector3(1, 1, 1))
	if _frames == 30:
		print("FAIL %d events without recorded takes" % _bad if _bad else "PASS all combat sounds load and play")
		quit(1 if _bad else 0)
	return false
