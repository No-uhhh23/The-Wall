class_name CalmFade
extends RefCounted
## For the setting "Fade the bars when nothing is happening" (off at first): how
## visible a part of the fighting display should be. Shows at once, leaves slowly.
## In the outpost, where weapons stay sheathed (`calm_place`), they always leave.

const KEY := "bars_fade"
const LINGER := 4.0
const OUT := 1.2

var alpha := 1.0
var _calm := 0.0


func step(delta: float, busy: bool, calm_place := false) -> float:
	_calm = 0.0 if busy or not (calm_place or EssentialsSettings.get_value(KEY)) else _calm + delta
	alpha = move_toward(alpha, 0.0, delta / OUT) if _calm > LINGER else move_toward(alpha, 1.0, delta / 0.15)
	return alpha


## Fighting, asked to a duel, hurt, winded or low on mana.
static func fighting(c: Combatant) -> bool:
	if c == null:
		return false
	var h := Combat.health_of(c.body)
	return c.in_combat() or Combat.offers.any(func(o: Dictionary) -> bool: return is_same(o.challenger, c.body) or is_same(o.target, c.body)) or c.state != Combatant.State.IDLE or (h != null and h.ratio() < 0.995) \
			or c.stamina < c.max_stamina - 0.5 or c.mana < c.max_mana - 0.5
