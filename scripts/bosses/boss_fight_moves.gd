extends RefCounted
## Every boss fight as data (boss_fight.gd runs it).
##
## stages: [{at, name, open, tempo, speed, rest, ambient}]
##   at       share of health where it begins (the bar gets a notch there)
##   open     id of the move it opens the stage with, right after the roar
##   tempo    windup and cooldown multiplier (lower = faster), speed = movement
##   rest     [least, most] seconds between strings: your time to breathe or hit
##   ambient  a "rain" (or, with kind "gust", the wind) that keeps falling every `every` seconds in this stage
##
## moves: same fields as MobCatalog attacks. The same id as a catalog attack
## patches it; a new id is a new move. On top of the catalog's kinds:
##   stage / last     first and last stage it is used in
##   s2, s3, s4       fields that change from that stage on
##   combo_stage      its combo/then only chains from this stage on
##   delay [p, s]     chance p to hold the raised blow s seconds longer
##   wave {damage, speed, reach, count, gap}  shockwave ring(s) from a slam/leap
##   pool s           a slam or leap leaves bad ground for s seconds
##   grab             a hit seizes you: crushed twice, then thrown (roll it)
## and the kinds:
##   halo    strikes everything between inner and radius: get in close
##   rain    count blasts round you (area, gap, delay, drop_radius, drop_pool)
##   spokes  spikes run out along `spokes` lanes at once
##   ring    count shots in every direction, `waves` times
##   volley  count shots at you, `gap` apart
##   gust    the wind crosses you from the side in `count` lanes, `apart` metres
##           from each other: it follows you for `aim` seconds, then holds still
##   beam    sweeps arc degrees over dur seconds, `range` long
## Biped anims: smash swipe throw alert. Quadruped: bite gore tail breath alert.
## Serpent: strike alert. Blob: slam spit alert.

const FIGHTS := {
	# Slow and huge. Teaches: wait for the held swing, roll the ring.
	&"rootwarden": {
		"stages": [
			{"at": 1.0, "rest": [1.0, 1.6]},
			{"at": 0.7, "name": "The grove wakes", "open": "rootwheel", "tempo": 0.92, "speed": 1.1, "rest": [0.8, 1.3]},
			{"at": 0.4, "name": "Heartwood laid bare", "open": "uproot", "tempo": 0.82, "speed": 1.25, "rest": [0.5, 0.9],
				"ambient": {"every": 7.0, "count": 4, "area": 7.0, "gap": 0.2, "delay": 1.2, "drop_radius": 2.2, "damage": 18.0, "type": &"nature"}},
		],
		"moves": [
			{"id": "smash", "recover": 1.3, "delay": [0.35, 0.5], "s2": {"wave": {"damage": 22.0, "speed": 9.0, "reach": 15.0}},
				"s3": {"wave": {"damage": 22.0, "speed": 10.0, "reach": 18.0, "count": 2, "gap": 0.65}}},
			{"id": "sweep", "combo": "backhand", "combo_chance": 0.6},
			{"id": "backhand", "anim": "swipe", "damage": 28.0, "range": 7.5, "arc": 200.0, "windup": 0.9, "strike": 0.1, "hold": 0.3,
				"recover": 0.9, "cooldown": 3.0, "type": &"blunt", "knockback": 10.0, "follow_only": true, "combo": "smash", "combo_stage": 2, "combo_chance": 0.5},
			{"id": "grasp", "anim": "swipe", "damage": 50.0, "range": 5.5, "arc": 70.0, "lunge": 3.0, "windup": 1.0, "strike": 0.15, "hold": 0.4,
				"recover": 1.3, "cooldown": 9.0, "type": &"nature", "unblockable": true, "grab": true},
			{"id": "rootwheel", "anim": "smash", "kind": "spokes", "spokes": 6, "spike": "root", "damage": 30.0, "range": 17.0, "radius": 1.5,
				"windup": 1.2, "strike": 0.1, "hold": 0.6, "recover": 1.1, "cooldown": 10.0, "type": &"nature", "knockback": 8.0, "stagger": true, "stage": 2},
			{"id": "sporefall", "anim": "throw", "kind": "rain", "count": 6, "area": 8.0, "gap": 0.15, "delay": 1.1, "drop_radius": 2.3, "drop_pool": 5.0,
				"damage": 18.0, "range": 34.0, "min_range": 5.0, "windup": 0.9, "recover": 0.8, "cooldown": 11.0, "type": &"poison", "stage": 2},
			{"id": "uproot", "anim": "smash", "kind": "leap", "damage": 42.0, "range": 18.0, "min_range": 5.0, "radius": 6.0, "windup": 1.0,
				"strike": 0.6, "hold": 0.4, "recover": 1.4, "cooldown": 9.0, "type": &"blunt", "knockback": 13.0, "stagger": true, "unblockable": true,
				"wave": {"damage": 20.0, "speed": 10.0, "reach": 16.0}, "stage": 3},
		],
	},
	# A giant who cannot walk. Teaches: make her strike the ground, hit the hand, break her, run for the heart.
	&"leafmother": {
		"stages": [
			{"at": 1.0, "rest": [0.9, 1.5]},
			{"at": 0.68, "name": "Her ribs come open", "open": "thorns", "tempo": 0.93, "rest": [0.7, 1.2]},
			{"at": 0.34, "name": "The face splits", "open": "cry", "tempo": 0.85, "rest": [0.45, 0.9],
				"ambient": {"every": 7.5, "count": 4, "area": 7.0, "gap": 0.22, "delay": 1.25, "drop_radius": 2.3, "damage": 18.0, "type": &"nature", "spike": "bough"}},
		],
		"moves": [
			{"id": "palm", "combo": "palm_two", "combo_stage": 2, "combo_chance": 0.6, "delay": [0.25, 0.45]},
			{"id": "palm_two", "anim": "smash", "kind": "palm", "hands": true, "other": true, "follow_only": true, "damage": 36.0, "radius": 3.6, "range": 27.0, "windup": 1.5,
				"strike": 0.17, "hold": 1.6, "recover": 0.8, "cooldown": 1.0, "type": &"blunt", "knockback": 11.0, "stagger": true,
				"combo": "fists", "combo_stage": 3, "combo_chance": 0.45},
			{"id": "fists", "anim": "smash", "kind": "fists", "hands": true, "damage": 50.0, "radius": 5.4, "range": 27.0, "windup": 1.9, "strike": 0.17, "hold": 2.0,
				"recover": 0.9, "cooldown": 11.0, "type": &"blunt", "knockback": 15.0, "stagger": true, "unblockable": true,
				"wave": {"air": true, "damage": 20.0, "speed": 10.0, "reach": 20.0}, "s3": {"wave": {"air": true, "damage": 20.0, "speed": 11.0, "reach": 24.0, "count": 2, "gap": 0.7}}},
			{"id": "leaves", "anim": "throw", "kind": "volley", "count": 9, "gap": 0.13, "damage": 11.0, "range": 60.0, "min_range": 12.0, "speed": 30.0, "windup": 1.2,
				"recover": 0.7, "cooldown": 8.0, "type": &"slash", "projectile": "leaf", "s2": {"count": 13, "gap": 0.11}},
			{"id": "rootfall", "anim": "smash", "kind": "rain", "count": 6, "area": 7.5, "gap": 0.2, "delay": 1.15, "drop_radius": 2.4, "damage": 24.0, "range": 60.0,
				"windup": 0.8, "recover": 0.8, "cooldown": 10.0, "type": &"nature", "spike": "bough"},
			{"id": "thorns", "anim": "smash", "kind": "spokes", "spokes": 9, "spike": "bough", "damage": 30.0, "range": 27.0, "radius": 1.7, "windup": 1.5, "strike": 0.1,
				"hold": 0.9, "recover": 0.9, "cooldown": 12.0, "type": &"nature", "knockback": 8.0, "stagger": true, "stage": 2},
			{"id": "gale", "anim": "throw", "kind": "gust", "count": 3, "apart": 7.5, "radius": 2.5, "reach": 34.0, "damage": 20.0, "range": 60.0, "min_range": 12.0, "windup": 1.5, "aim": 0.5,
				"run": 26.0, "gap": 0.5, "knockback": 15.0, "recover": 0.8, "cooldown": 12.0, "type": &"slash", "stage": 2},
			{"id": "cry", "anim": "alert", "kind": "cry", "damage": 24.0, "range": 60.0, "windup": 1.7, "strike": 0.3, "hold": 2.2, "recover": 0.9, "cooldown": 16.0, "type": &"magic",
				"unblockable": true, "stage": 3, "wave": {"air": true, "damage": 24.0, "speed": 13.0, "reach": 40.0, "count": 3, "gap": 0.85}},
		],
	},
	# Fast jaws up close, fire everywhere else.
	&"ashmaw": {
		"stages": [
			{"at": 1.0, "rest": [0.8, 1.4]},
			{"at": 0.7, "name": "The furnace opens", "open": "cinderfall", "tempo": 0.92, "speed": 1.1, "rest": [0.6, 1.1]},
			{"at": 0.4, "name": "Nothing left but fire", "open": "skyfall", "tempo": 0.82, "speed": 1.2, "rest": [0.4, 0.8],
				"ambient": {"every": 6.0, "count": 3, "area": 8.0, "gap": 0.3, "delay": 1.1, "drop_radius": 2.3, "drop_pool": 3.0, "damage": 16.0, "type": &"fire"}},
		],
		"moves": [
			{"id": "bite", "combo": "snap", "combo_chance": 0.6, "delay": [0.2, 0.35]},
			{"id": "snap", "anim": "bite", "damage": 28.0, "range": 5.5, "lunge": 4.0, "windup": 0.75, "strike": 0.1, "hold": 0.25, "recover": 0.8,
				"cooldown": 2.0, "type": &"pierce", "knockback": 8.0, "follow_only": true, "combo": "tail", "combo_stage": 2, "combo_chance": 0.6},
			{"id": "tail", "recover": 1.0, "s3": {"wave": {"damage": 20.0, "speed": 10.0, "reach": 15.0}}},
			{"id": "pounce", "stage": 2, "recover": 1.3, "pool": 4.0},
			{"id": "seize", "anim": "bite", "damage": 48.0, "range": 5.0, "arc": 60.0, "lunge": 6.0, "windup": 0.9, "strike": 0.18, "hold": 0.4,
				"recover": 1.3, "cooldown": 10.0, "type": &"fire", "unblockable": true, "grab": true},
			{"id": "cinderfall", "anim": "alert", "kind": "rain", "count": 8, "area": 9.0, "gap": 0.12, "delay": 1.1, "drop_radius": 2.4, "drop_pool": 4.0,
				"damage": 20.0, "range": 36.0, "windup": 0.9, "recover": 0.8, "cooldown": 12.0, "type": &"fire", "stage": 2},
			{"id": "firesweep", "anim": "breath", "kind": "beam", "arc": 150.0, "dur": 1.7, "range": 15.0, "damage": 32.0, "windup": 1.0, "strike": 0.1,
				"recover": 1.2, "cooldown": 11.0, "type": &"fire", "unblockable": true, "stage": 2},
			{"id": "skyfall", "anim": "gore", "kind": "leap", "damage": 46.0, "range": 20.0, "min_range": 4.0, "radius": 6.5, "windup": 1.0, "strike": 0.65,
				"hold": 0.4, "recover": 1.4, "cooldown": 11.0, "type": &"fire", "knockback": 14.0, "stagger": true, "unblockable": true,
				"wave": {"damage": 22.0, "speed": 10.0, "reach": 18.0, "count": 2, "gap": 0.6}, "stage": 3},
		],
	},
	# Ice on the ground, ice in the air, and a halo that punishes backing off.
	&"hrimgar": {
		"stages": [
			{"at": 1.0, "rest": [0.9, 1.5]},
			{"at": 0.7, "name": "The cold comes in", "open": "icewheel", "tempo": 0.92, "speed": 1.1, "rest": [0.7, 1.2]},
			{"at": 0.4, "name": "Winter without end", "open": "whiteout", "tempo": 0.82, "speed": 1.25, "rest": [0.45, 0.9],
				"ambient": {"every": 6.5, "count": 5, "area": 8.0, "gap": 0.15, "delay": 1.2, "drop_radius": 2.0, "damage": 17.0, "type": &"frost"}},
		],
		"moves": [
			{"id": "smash", "recover": 1.3, "delay": [0.4, 0.5], "s2": {"wave": {"damage": 20.0, "speed": 9.0, "reach": 15.0}}},
			{"id": "swipe", "combo": "backclaw", "combo_chance": 0.6},
			{"id": "backclaw", "anim": "swipe", "damage": 26.0, "range": 7.0, "arc": 180.0, "lunge": 2.0, "windup": 0.8, "hold": 0.25, "recover": 0.8,
				"cooldown": 2.5, "type": &"frost", "knockback": 9.0, "follow_only": true, "combo": "smash", "combo_stage": 2, "combo_chance": 0.6},
			{"id": "deepfreeze", "anim": "swipe", "damage": 48.0, "range": 5.5, "arc": 70.0, "lunge": 4.0, "windup": 1.0, "strike": 0.15, "hold": 0.4,
				"recover": 1.4, "cooldown": 10.0, "type": &"frost", "unblockable": true, "grab": true},
			{"id": "icewheel", "anim": "smash", "kind": "spokes", "spokes": 5, "spike": "ice", "damage": 28.0, "range": 18.0, "radius": 1.5, "windup": 1.1,
				"strike": 0.1, "hold": 0.5, "recover": 1.1, "cooldown": 10.0, "type": &"frost", "knockback": 8.0, "stagger": true, "stage": 2},
			{"id": "volley", "anim": "throw", "kind": "volley", "count": 3, "gap": 0.4, "damage": 18.0, "range": 40.0, "min_range": 8.0, "speed": 26.0,
				"windup": 0.9, "recover": 0.9, "cooldown": 8.0, "type": &"frost", "projectile": "ice", "stage": 2, "s3": {"count": 5, "gap": 0.32}},
			{"id": "whiteout", "anim": "smash", "kind": "halo", "inner": 5.0, "radius": 14.0, "damage": 44.0, "range": 13.0, "windup": 1.4, "strike": 0.1,
				"hold": 0.5, "recover": 1.4, "cooldown": 12.0, "type": &"frost", "stagger": true, "unblockable": true, "stage": 3},
		],
	},
	# The duellist. Four stages, long strings, the cruellest delays.
	&"hollow_king": {
		"stages": [
			{"at": 1.0, "rest": [0.8, 1.4]},
			{"at": 0.75, "name": "The court is called", "open": "raise", "tempo": 0.94, "speed": 1.1, "rest": [0.7, 1.1]},
			{"at": 0.5, "name": "The crown remembers", "open": "soulring", "tempo": 0.86, "speed": 1.2, "rest": [0.5, 0.9]},
			{"at": 0.25, "name": "A king with no one left", "open": "last_verdict", "tempo": 0.78, "speed": 1.3, "rest": [0.35, 0.7]},
		],
		"moves": [
			{"id": "slash", "combo": "return_cut", "combo_chance": 0.65, "delay": [0.2, 0.35]},
			{"id": "return_cut", "anim": "swipe", "damage": 28.0, "range": 5.2, "arc": 170.0, "lunge": 1.5, "windup": 0.75, "hold": 0.2, "recover": 0.7,
				"cooldown": 2.0, "type": &"slash", "knockback": 7.0, "follow_only": true, "combo": "execution", "combo_stage": 2, "combo_chance": 0.5},
			{"id": "execution", "recover": 1.4, "delay": [0.5, 0.55], "s3": {"wave": {"damage": 20.0, "speed": 11.0, "reach": 14.0}}},
			{"id": "kings_lunge", "anim": "swipe", "damage": 34.0, "range": 11.0, "min_range": 4.0, "arc": 60.0, "lunge": 9.0, "windup": 0.75, "strike": 0.2,
				"hold": 0.3, "recover": 1.0, "cooldown": 6.0, "type": &"pierce", "knockback": 10.0, "combo": "return_cut", "combo_stage": 2, "combo_chance": 0.5},
			{"id": "soul_grip", "anim": "throw", "damage": 46.0, "range": 4.5, "arc": 60.0, "lunge": 3.0, "windup": 0.95, "strike": 0.12, "hold": 0.4,
				"recover": 1.3, "cooldown": 11.0, "type": &"shadow", "unblockable": true, "grab": true, "stage": 2},
			{"id": "soulfire", "s2": {"count": 3, "spread": 36.0}},
			{"id": "soulring", "anim": "alert", "kind": "ring", "count": 12, "waves": 2, "speed": 11.0, "damage": 20.0, "range": 26.0, "windup": 1.0,
				"strike": 0.1, "recover": 1.1, "cooldown": 11.0, "type": &"shadow", "projectile": "bolt", "unblockable": true, "stage": 3},
			{"id": "last_verdict", "anim": "smash", "kind": "leap", "damage": 46.0, "range": 16.0, "min_range": 3.0, "radius": 5.0, "windup": 0.9,
				"strike": 0.5, "hold": 0.3, "recover": 0.6, "cooldown": 9.0, "type": &"shadow", "knockback": 12.0, "stagger": true, "unblockable": true,
				"then": "execution", "wave": {"damage": 20.0, "speed": 11.0, "reach": 16.0}, "stage": 4},
		],
	},
	# The wind fights for her. Teaches: watch the cloak, it knows first.
	&"ysolde_gale": {
		"stages": [
			{"at": 1.0, "rest": [1.0, 1.6]},
			{"at": 0.68, "name": "The wind turns", "open": "drop", "tempo": 0.92, "speed": 1.1, "rest": [0.7, 1.1]},
			{"at": 0.34, "name": "Until the wind drops", "open": "muster", "tempo": 0.84, "speed": 1.2, "rest": [0.5, 0.9],
				"ambient": {"every": 7.0, "kind": "gust", "delay": 1.2, "count": 1, "radius": 2.4, "reach": 26.0, "damage": 20.0, "knockback": 15.0, "type": &"frost"}},
		],
		"moves": [
			{"id": "slash", "combo": "backcut", "combo_chance": 0.65, "delay": [0.2, 0.35]},
			{"id": "backcut", "anim": "swipe", "damage": 27.0, "range": 5.8, "arc": 170.0, "lunge": 1.6, "windup": 0.7, "hold": 0.2, "recover": 0.8,
				"cooldown": 2.0, "type": &"slash", "knockback": 7.0, "follow_only": true, "combo": "thrust", "combo_stage": 2, "combo_chance": 0.45},
			{"id": "thrust", "hold": 0.3, "recover": 1.2, "delay": [0.25, 0.4]},
			{"id": "gust", "kind": "gust", "count": 1, "apart": 5.4, "radius": 2.1, "reach": 24.0, "aim": 0.4, "range": 24.0, "min_range": 0.0, "damage": 24.0,
				"windup": 1.15, "hold": 0.7, "recover": 1.1, "cooldown": 7.5, "s2": {"count": 3, "gap": 0.12}},
			{"id": "drop", "recover": 1.3, "s2": {"wave": {"air": true, "damage": 20.0, "speed": 10.0, "reach": 15.0}}, "s3": {"wave": {"air": true, "damage": 20.0, "speed": 10.0, "reach": 18.0, "count": 2, "gap": 0.65}}},
			{"id": "gone", "next": ["slash", "thrust"]},
			{"id": "muster", "stage": 3, "max": 2, "cooldown": 600.0},
		],
	},
	# Knight with a burning sword: pressure, then the floor catches fire.
	&"varkhul": {
		"stages": [
			{"at": 1.0, "rest": [0.8, 1.4]},
			{"at": 0.7, "name": "The blade is lit", "open": "meteor", "tempo": 0.9, "speed": 1.12, "rest": [0.6, 1.0]},
			{"at": 0.4, "name": "Oath and ember", "open": "emberwheel", "tempo": 0.8, "speed": 1.25, "rest": [0.4, 0.8]},
		],
		"moves": [
			{"id": "slash", "combo": "cross_slash", "combo_chance": 0.65},
			{"id": "cross_slash", "anim": "swipe", "damage": 30.0, "range": 5.4, "arc": 160.0, "lunge": 2.0, "windup": 0.7, "hold": 0.2, "recover": 0.7,
				"cooldown": 2.0, "type": &"fire", "knockback": 7.0, "follow_only": true, "combo": "brand", "combo_stage": 2, "combo_chance": 0.55},
			{"id": "brand", "anim": "smash", "kind": "slam", "damage": 44.0, "radius": 3.6, "offset": 3.2, "range": 6.0, "windup": 1.1, "hold": 0.45,
				"recover": 1.4, "cooldown": 7.0, "type": &"fire", "knockback": 12.0, "stagger": true, "unblockable": true, "delay": [0.45, 0.5], "pool": 4.0},
			{"id": "eruption", "recover": 1.2, "s2": {"wave": {"damage": 22.0, "speed": 10.0, "reach": 16.0}}},
			{"id": "meteor", "recover": 1.3, "pool": 5.0, "s3": {"wave": {"damage": 22.0, "speed": 10.0, "reach": 16.0}}},
			{"id": "charge", "anim": "swipe", "damage": 34.0, "range": 13.0, "min_range": 5.0, "arc": 60.0, "lunge": 11.0, "windup": 0.8, "strike": 0.25,
				"hold": 0.3, "recover": 1.0, "cooldown": 7.0, "type": &"fire", "knockback": 12.0, "stagger": true, "combo": "cross_slash", "combo_stage": 2},
			{"id": "emberwheel", "anim": "smash", "kind": "spokes", "spokes": 7, "spike": "stone", "damage": 30.0, "range": 16.0, "radius": 1.4, "windup": 1.1,
				"hold": 0.5, "recover": 1.1, "cooldown": 10.0, "type": &"fire", "knockback": 9.0, "stagger": true, "stage": 3},
			{"id": "flamewall", "anim": "alert", "kind": "beam", "arc": 170.0, "dur": 1.5, "range": 12.0, "damage": 32.0, "windup": 1.0, "recover": 1.2,
				"cooldown": 12.0, "type": &"fire", "unblockable": true, "stage": 3},
		],
	},
	# A turret that walks. Beams and patterns; safe up close, until it isn't.
	&"glasswarden": {
		"stages": [
			{"at": 1.0, "rest": [1.0, 1.6]},
			{"at": 0.7, "name": "Facets turning", "open": "lance", "tempo": 0.92, "speed": 1.1, "rest": [0.8, 1.3]},
			{"at": 0.4, "name": "Shattered light", "open": "prismburst", "tempo": 0.84, "speed": 1.2, "rest": [0.5, 1.0]},
		],
		"moves": [
			{"id": "smash", "recover": 1.4, "delay": [0.3, 0.5], "s3": {"wave": {"damage": 22.0, "speed": 9.0, "reach": 16.0, "count": 2, "gap": 0.7}}},
			{"id": "sweep", "combo": "smash", "combo_chance": 0.4, "combo_stage": 2},
			{"id": "refract", "anim": "smash", "kind": "halo", "inner": 5.5, "radius": 13.0, "damage": 40.0, "range": 12.0, "windup": 1.4, "hold": 0.4,
				"recover": 1.3, "cooldown": 11.0, "type": &"magic", "stagger": true, "unblockable": true},
			{"id": "lance", "anim": "throw", "kind": "beam", "arc": 160.0, "dur": 1.8, "range": 18.0, "damage": 34.0, "windup": 1.1, "recover": 1.2,
				"cooldown": 10.0, "type": &"magic", "unblockable": true, "stage": 2},
			{"id": "stardrop", "anim": "alert", "kind": "rain", "count": 7, "area": 8.0, "gap": 0.22, "delay": 1.0, "drop_radius": 2.2, "damage": 20.0,
				"range": 34.0, "min_range": 4.0, "windup": 0.9, "recover": 0.8, "cooldown": 11.0, "type": &"magic", "stage": 2},
			{"id": "prismburst", "anim": "alert", "kind": "ring", "count": 14, "waves": 3, "speed": 10.0, "damage": 18.0, "range": 28.0, "windup": 1.1,
				"recover": 1.3, "cooldown": 12.0, "type": &"magic", "projectile": "prism", "unblockable": true, "stage": 3},
			{"id": "fan", "stage": 3},
		],
	},
	&"ulune": {
		"stages": [
			{"at": 1.0, "rest": [0.8, 1.4]},
			{"at": 0.68, "name": "The ground lets go", "open": "cry", "tempo": 0.93, "rest": [0.6, 1.1],
				"ambient": {"every": 9.0, "count": 4, "area": 7.0, "gap": 0.25, "delay": 1.3, "drop_radius": 2.3, "damage": 18.0, "type": &"blunt", "spike": "shell"}},
			{"at": 0.34, "name": "It tears its cord", "open": "swoop", "tempo": 0.84, "rest": [0.35, 0.8],
				"ambient": {"every": 7.5, "count": 5, "area": 7.5, "gap": 0.2, "delay": 1.25, "drop_radius": 2.3, "damage": 19.0, "type": &"blunt", "spike": "shell"}},
		],
		"moves": [
			{"id": "palm", "combo": "palm_two", "combo_stage": 1, "combo_chance": 0.5, "delay": [0.25, 0.4]},
			{"id": "palm_two", "anim": "smash", "kind": "palm", "other": true, "follow_only": true, "damage": 34.0, "radius": 2.9, "range": 42.0, "windup": 1.2,
				"strike": 0.15, "hold": 1.1, "recover": 0.7, "cooldown": 1.0, "type": &"blunt", "knockback": 10.0, "stagger": true,
				"combo": "rake", "combo_stage": 2, "combo_chance": 0.5},
			{"id": "swoop", "s3": {"strike": 0.7, "windup": 1.3}, "combo": "clap", "combo_stage": 3, "combo_chance": 0.5},
			{"id": "clap", "anim": "smash", "kind": "clap", "damage": 48.0, "radius": 4.6, "range": 42.0, "windup": 1.7, "strike": 0.16, "hold": 1.7,
				"recover": 0.8, "cooldown": 11.0, "type": &"blunt", "knockback": 14.0, "stagger": true, "unblockable": true,
				"wave": {"air": true, "damage": 20.0, "speed": 10.0, "reach": 20.0}, "s3": {"wave": {"air": true, "damage": 20.0, "speed": 11.0, "reach": 24.0, "count": 2, "gap": 0.7}}},
			{"id": "shellfall", "anim": "alert", "kind": "rain", "count": 7, "area": 8.0, "gap": 0.2, "delay": 1.2, "drop_radius": 2.4, "damage": 24.0, "range": 60.0,
				"windup": 0.9, "recover": 0.8, "cooldown": 11.0, "type": &"blunt", "spike": "shell"},
			{"id": "cry", "anim": "alert", "kind": "cry", "damage": 22.0, "range": 60.0, "windup": 1.5, "strike": 0.3, "hold": 2.0, "recover": 0.7, "cooldown": 17.0, "type": &"magic",
				"unblockable": true, "stage": 2, "float": 10.0, "wave": {"air": true, "damage": 22.0, "speed": 9.0, "reach": 30.0, "count": 4, "gap": 1.15}},
			{"id": "moonlight", "anim": "breath", "kind": "beam", "dur": 2.6, "arc": 110.0, "damage": 30.0, "range": 34.0, "windup": 1.5, "strike": 0.2, "recover": 1.0,
				"cooldown": 14.0, "type": &"magic", "unblockable": true, "stage": 2},
		],
	},
	# Moonfall's two keepers: made to be fought together. Orrun holds the ground, Vael never stays on it.
	&"orrun": {
		"stages": [
			{"at": 1.0, "rest": [1.3, 2.1]},
			{"at": 0.45, "name": "The shell remembers", "open": "moonquake", "tempo": 0.84, "speed": 1.35, "rest": [0.5, 1.0]},
		],
		"moves": [
			{"id": "ram", "unblockable": true, "combo": "maul", "combo_stage": 2, "combo_chance": 0.5},
			{"id": "maul", "combo": "quake", "combo_chance": 0.35, "delay": [0.3, 0.4]},
			{"id": "quake", "wave": {"air": true, "damage": 18.0, "speed": 9.5, "reach": 14.0}, "s2": {"wave": {"air": true, "damage": 20.0, "speed": 10.5, "reach": 18.0, "count": 2, "gap": 0.65}}},
			{"id": "shards", "anim": "tail", "kind": "spokes", "spokes": 5, "spike": "shell", "damage": 28.0, "range": 17.0, "radius": 1.6, "windup": 1.25, "hold": 0.4,
				"recover": 1.1, "cooldown": 10.0, "type": &"pierce", "knockback": 8.0, "stagger": true, "s2": {"spokes": 7}},
			{"id": "moonquake", "anim": "tail", "kind": "rain", "count": 7, "area": 8.0, "gap": 0.18, "delay": 1.15, "drop_radius": 2.5, "damage": 24.0, "range": 40.0,
				"windup": 1.1, "recover": 1.0, "cooldown": 12.0, "type": &"blunt", "spike": "shell", "stage": 2},
		],
	},
	&"vael": {
		"stages": [
			{"at": 1.0, "rest": [0.9, 1.6]},
			{"at": 0.45, "name": "The needle sings", "open": "flurry", "tempo": 0.8, "speed": 1.2, "rest": [0.35, 0.75]},
		],
		"moves": [
			{"id": "reap_two", "anim": "pinch", "damage": 24.0, "range": 5.4, "arc": 130.0, "lunge": 2.6, "windup": 0.4, "cooldown": 1.0, "type": &"slash", "knockback": 6.0,
				"follow_only": true, "combo": "needle", "combo_stage": 2, "combo_chance": 0.45, "delay": [0.3, 0.3]},
			{"id": "needle", "combo": "needle_back", "combo_stage": 2, "combo_chance": 0.6},
			{"id": "needle_back", "anim": "pounce", "damage": 34.0, "range": 20.0, "arc": 50.0, "lunge": 14.0, "windup": 0.6, "strike": 0.16, "hold": 0.5, "recover": 0.7,
				"cooldown": 3.0, "type": &"pierce", "knockback": 8.0, "stagger": true, "follow_only": true},
			{"id": "drop", "wave": {"air": true, "damage": 14.0, "speed": 11.0, "reach": 9.0}},
			{"id": "flurry", "anim": "pinch", "kind": "volley", "count": 7, "gap": 0.16, "damage": 12.0, "range": 34.0, "min_range": 7.0, "speed": 30.0, "windup": 0.9,
				"recover": 0.6, "cooldown": 9.0, "type": &"slash", "projectile": "sliver", "s2": {"count": 11, "gap": 0.13}},
			{"id": "halfmoon", "anim": "pinch", "kind": "halo", "inner": 3.6, "radius": 9.0, "damage": 30.0, "range": 9.0, "windup": 1.0, "hold": 0.4, "recover": 0.8,
				"cooldown": 11.0, "type": &"slash", "knockback": 8.0, "stagger": true, "stage": 2},
		],
	},
	# A boar the size of a house. It charges, and charges again.
	&"old_gnasher": {
		"stages": [
			{"at": 1.0, "rest": [0.9, 1.5]},
			{"at": 0.7, "name": "Blood on the tusks", "open": "charge", "tempo": 0.9, "speed": 1.15, "rest": [0.6, 1.1]},
			{"at": 0.4, "name": "The Ironhide", "open": "earthbreaker", "tempo": 0.8, "speed": 1.3, "rest": [0.35, 0.8]},
		],
		"moves": [
			{"id": "charge", "range": 16.0, "lunge": 14.0, "strike": 0.4, "recover": 1.1, "combo": "turn_charge", "combo_chance": 0.5, "unblockable": true},
			{"id": "turn_charge", "anim": "gore", "damage": 36.0, "range": 22.0, "arc": 80.0, "lunge": 13.0, "windup": 1.1, "strike": 0.4, "hold": 0.2,
				"recover": 1.4, "cooldown": 4.0, "type": &"pierce", "knockback": 15.0, "stagger": true, "unblockable": true, "follow_only": true,
				"s3": {"combo": "gore", "combo_chance": 0.5}},
			{"id": "gore", "combo": "toss", "combo_chance": 0.6},
			{"id": "toss", "anim": "gore", "damage": 30.0, "range": 5.0, "arc": 110.0, "lunge": 2.0, "windup": 0.8, "hold": 0.25, "recover": 0.8,
				"cooldown": 2.0, "type": &"pierce", "knockback": 14.0, "stagger": true, "follow_only": true, "combo": "stomp", "combo_stage": 2, "combo_chance": 0.5},
			{"id": "stomp", "recover": 1.0, "delay": [0.3, 0.4], "wave": {"damage": 18.0, "speed": 9.0, "reach": 13.0},
				"s3": {"wave": {"damage": 20.0, "speed": 10.0, "reach": 16.0, "count": 2, "gap": 0.6}}},
			{"id": "pounce", "anim": "gore", "kind": "leap", "damage": 38.0, "range": 16.0, "min_range": 6.0, "radius": 5.0, "windup": 0.9, "strike": 0.55,
				"hold": 0.3, "recover": 1.2, "cooldown": 8.0, "type": &"blunt", "knockback": 12.0, "stagger": true, "stage": 2},
			{"id": "earthbreaker", "anim": "tail", "kind": "spokes", "spokes": 6, "spike": "stone", "damage": 30.0, "range": 16.0, "radius": 1.5, "windup": 1.2,
				"hold": 0.4, "recover": 1.2, "cooldown": 10.0, "type": &"blunt", "knockback": 9.0, "stagger": true, "stage": 3},
		],
	},
	# Under you, then through you.
	&"sandmaw": {
		"stages": [
			{"at": 1.0, "rest": [0.9, 1.4]},
			{"at": 0.7, "name": "The sand gives way", "open": "burrow", "tempo": 0.92, "speed": 1.12, "rest": [0.7, 1.1]},
			{"at": 0.4, "name": "The maw opens", "open": "quicksand", "tempo": 0.82, "speed": 1.25, "rest": [0.4, 0.9],
				"ambient": {"every": 7.0, "count": 4, "area": 8.0, "gap": 0.25, "delay": 1.2, "drop_radius": 2.5, "damage": 18.0, "type": &"pierce"}},
		],
		"moves": [
			{"id": "strike", "combo": "thrash", "combo_chance": 0.5, "delay": [0.35, 0.45]},
			{"id": "thrash", "anim": "strike", "damage": 32.0, "range": 7.5, "arc": 200.0, "lunge": 2.0, "windup": 0.85, "strike": 0.12, "hold": 0.3,
				"recover": 0.9, "cooldown": 2.5, "type": &"blunt", "knockback": 12.0, "stagger": true, "follow_only": true},
			{"id": "swallow", "anim": "strike", "damage": 54.0, "range": 7.0, "arc": 50.0, "lunge": 6.0, "windup": 1.0, "strike": 0.15, "hold": 0.4,
				"recover": 1.4, "cooldown": 10.0, "type": &"pierce", "unblockable": true, "grab": true},
			{"id": "spit", "s2": {"count": 3, "spread": 40.0}},
			{"id": "erupt", "unblockable": true, "recover": 1.2, "s2": {"wave": {"damage": 20.0, "speed": 9.0, "reach": 14.0}},
				"s3": {"wave": {"damage": 20.0, "speed": 9.0, "reach": 14.0}, "combo": "burrow", "combo_chance": 0.35}},
			{"id": "bileburst", "anim": "strike", "kind": "volley", "count": 4, "gap": 0.35, "damage": 17.0, "range": 34.0, "min_range": 8.0, "speed": 21.0,
				"windup": 0.9, "recover": 0.9, "cooldown": 9.0, "type": &"poison", "projectile": "bile", "stage": 2},
			{"id": "quicksand", "anim": "alert", "kind": "rain", "count": 6, "area": 8.0, "gap": 0.1, "delay": 1.2, "drop_radius": 2.8, "drop_pool": 7.0,
				"damage": 18.0, "range": 34.0, "windup": 1.0, "recover": 0.9, "cooldown": 14.0, "type": &"pierce", "stage": 3},
		],
	},
	# Doesn't chase. Fills the temple until there is nowhere to stand. Four stages.
	&"bog_mother": {
		"stages": [
			{"at": 1.0, "rest": [0.9, 1.5]},
			{"at": 0.75, "name": "The water rises", "open": "bloat", "tempo": 0.94, "speed": 1.15, "rest": [0.7, 1.2]},
			{"at": 0.5, "name": "Her children answer", "open": "brood", "tempo": 0.88, "speed": 1.3, "rest": [0.6, 1.0]},
			{"at": 0.25, "name": "The drowned heart", "open": "spill", "tempo": 0.8, "speed": 1.5, "rest": [0.4, 0.8],
				"ambient": {"every": 6.0, "count": 4, "area": 7.0, "gap": 0.2, "delay": 1.2, "drop_radius": 2.3, "drop_pool": 4.0, "damage": 16.0, "type": &"poison"}},
		],
		"moves": [
			{"id": "slam", "recover": 1.3, "delay": [0.35, 0.5], "s2": {"wave": {"damage": 20.0, "speed": 8.0, "reach": 15.0}},
				"s4": {"wave": {"damage": 20.0, "speed": 8.5, "reach": 18.0, "count": 3, "gap": 0.75}}},
			{"id": "bile", "weight": 0.6, "s2": {"count": 3, "spread": 34.0}},
			{"id": "engulf", "anim": "slam", "damage": 52.0, "range": 5.0, "arc": 120.0, "lunge": 5.0, "windup": 1.1, "strike": 0.25, "hold": 0.4,
				"recover": 1.4, "cooldown": 9.0, "type": &"poison", "unblockable": true, "grab": true},
			{"id": "bloat", "anim": "spit", "kind": "rain", "count": 7, "area": 8.0, "gap": 0.12, "delay": 1.2, "drop_radius": 2.5, "drop_pool": 7.0,
				"damage": 17.0, "range": 34.0, "windup": 0.9, "recover": 0.9, "cooldown": 12.0, "type": &"poison", "stage": 2},
			{"id": "brood", "stage": 3},
			{"id": "wallow", "anim": "slam", "kind": "leap", "damage": 42.0, "range": 14.0, "min_range": 4.0, "radius": 6.0, "windup": 1.0, "strike": 0.6,
				"hold": 0.4, "recover": 1.4, "cooldown": 9.0, "type": &"blunt", "knockback": 12.0, "stagger": true, "unblockable": true, "pool": 5.0, "stage": 3},
			{"id": "spill", "anim": "spit", "kind": "ring", "count": 12, "waves": 2, "speed": 10.0, "damage": 17.0, "range": 24.0, "windup": 1.1,
				"recover": 1.2, "cooldown": 11.0, "type": &"poison", "projectile": "bile", "unblockable": true, "stage": 4},
		],
	},
	# The smith. Everything is slow, everything is a hammer, everything echoes.
	&"kharzul": {
		"stages": [
			{"at": 1.0, "rest": [1.0, 1.6]},
			{"at": 0.7, "name": "The forge draws breath", "open": "anvil_ring", "tempo": 0.92, "speed": 1.12, "rest": [0.7, 1.2]},
			{"at": 0.4, "name": "White heat", "open": "hammer_of_the_first", "tempo": 0.82, "speed": 1.25, "rest": [0.45, 0.9],
				"ambient": {"every": 7.0, "count": 4, "area": 8.0, "gap": 0.2, "delay": 1.2, "drop_radius": 2.3, "drop_pool": 4.0, "damage": 17.0, "type": &"fire"}},
		],
		"moves": [
			{"id": "forgefall", "recover": 1.4, "delay": [0.45, 0.6], "wave": {"damage": 18.0, "speed": 9.0, "reach": 14.0},
				"s3": {"wave": {"damage": 20.0, "speed": 10.0, "reach": 18.0, "count": 2, "gap": 0.6}}},
			{"id": "sweep", "combo": "backswing", "combo_chance": 0.6},
			{"id": "backswing", "anim": "swipe", "damage": 30.0, "range": 7.0, "arc": 190.0, "windup": 0.95, "hold": 0.3, "recover": 0.9, "cooldown": 3.0,
				"type": &"blunt", "knockback": 11.0, "stagger": true, "follow_only": true, "combo": "forgefall", "combo_stage": 2, "combo_chance": 0.5},
			{"id": "tongs", "anim": "throw", "damage": 48.0, "range": 5.5, "arc": 60.0, "lunge": 4.0, "windup": 1.0, "strike": 0.15, "hold": 0.4,
				"recover": 1.4, "cooldown": 10.0, "type": &"fire", "unblockable": true, "grab": true},
			{"id": "anvil_ring", "anim": "smash", "kind": "halo", "inner": 5.5, "radius": 14.0, "damage": 42.0, "range": 13.0, "windup": 1.4, "hold": 0.4,
				"recover": 1.3, "cooldown": 11.0, "type": &"fire", "stagger": true, "unblockable": true, "stage": 2},
			{"id": "slagburst", "anim": "throw", "kind": "volley", "count": 3, "gap": 0.45, "damage": 20.0, "range": 38.0, "min_range": 8.0, "speed": 22.0,
				"windup": 0.9, "recover": 0.9, "cooldown": 8.0, "type": &"fire", "projectile": "fire", "stage": 2},
			{"id": "hammer_of_the_first", "anim": "smash", "kind": "leap", "damage": 48.0, "range": 18.0, "min_range": 4.0, "radius": 6.5, "windup": 1.1,
				"strike": 0.6, "hold": 0.5, "recover": 1.5, "cooldown": 11.0, "type": &"fire", "knockback": 14.0, "stagger": true, "unblockable": true,
				"pool": 5.0, "wave": {"damage": 22.0, "speed": 10.0, "reach": 18.0}, "stage": 3},
		],
	},
	# The fast wyrm: strings of strikes, a sweeping breath of ice.
	&"rimecoil": {
		"stages": [
			{"at": 1.0, "rest": [0.8, 1.3]},
			{"at": 0.7, "name": "Under the ice", "open": "dive", "tempo": 0.9, "speed": 1.15, "rest": [0.6, 1.0]},
			{"at": 0.4, "name": "The falls break", "open": "frostbreath", "tempo": 0.8, "speed": 1.3, "rest": [0.35, 0.75]},
		],
		"moves": [
			{"id": "strike", "combo": "second_strike", "combo_chance": 0.65},
			{"id": "second_strike", "anim": "strike", "damage": 30.0, "range": 7.5, "lunge": 4.0, "windup": 0.8, "strike": 0.12, "hold": 0.2, "recover": 0.8,
				"cooldown": 2.0, "type": &"frost", "knockback": 9.0, "follow_only": true, "delay": [0.4, 0.4], "combo": "coil_slam", "combo_stage": 2, "combo_chance": 0.6},
			{"id": "coil_slam", "anim": "strike", "kind": "slam", "damage": 38.0, "radius": 6.0, "offset": 2.5, "range": 7.0, "windup": 1.0, "strike": 0.12,
				"hold": 0.4, "recover": 1.3, "cooldown": 7.0, "type": &"frost", "knockback": 12.0, "stagger": true, "unblockable": true,
				"s2": {"wave": {"damage": 20.0, "speed": 10.0, "reach": 15.0}}},
			{"id": "constrict", "anim": "strike", "damage": 48.0, "range": 6.5, "arc": 60.0, "lunge": 5.0, "windup": 0.95, "strike": 0.15, "hold": 0.4,
				"recover": 1.3, "cooldown": 10.0, "type": &"frost", "unblockable": true, "grab": true, "stage": 2},
			{"id": "icicles", "anim": "alert", "kind": "rain", "count": 7, "area": 8.0, "gap": 0.18, "delay": 1.0, "drop_radius": 2.1, "damage": 19.0,
				"range": 34.0, "min_range": 4.0, "windup": 0.9, "recover": 0.8, "cooldown": 10.0, "type": &"frost", "stage": 2},
			{"id": "frostbreath", "anim": "strike", "kind": "beam", "arc": 180.0, "dur": 1.6, "range": 16.0, "damage": 32.0, "windup": 1.0, "recover": 1.3,
				"cooldown": 10.0, "type": &"frost", "unblockable": true, "stage": 3},
		],
	},
	# A commander: spear-long lunges, sand in your eyes, then the sun itself.
	&"sun_scorned": {
		"stages": [
			{"at": 1.0, "rest": [0.8, 1.4]},
			{"at": 0.7, "name": "Call to arms", "open": "warband", "tempo": 0.9, "speed": 1.12, "rest": [0.6, 1.0]},
			{"at": 0.4, "name": "Scorned by the sun", "open": "sunwheel", "tempo": 0.8, "speed": 1.28, "rest": [0.35, 0.75],
				"ambient": {"every": 7.0, "count": 3, "area": 7.0, "gap": 0.35, "delay": 1.1, "drop_radius": 2.6, "damage": 18.0, "type": &"fire"}},
		],
		"moves": [
			{"id": "slash", "combo": "low_cut", "combo_chance": 0.65},
			{"id": "low_cut", "anim": "swipe", "damage": 27.0, "range": 5.4, "arc": 170.0, "lunge": 1.5, "windup": 0.7, "hold": 0.2, "recover": 0.6,
				"cooldown": 2.0, "type": &"slash", "knockback": 6.0, "follow_only": true, "combo": "sunfall", "combo_stage": 2, "combo_chance": 0.5},
			{"id": "sunfall", "recover": 1.3, "unblockable": true, "delay": [0.45, 0.5], "s2": {"wave": {"damage": 20.0, "speed": 10.0, "reach": 15.0}}},
			{"id": "spear_rush", "anim": "swipe", "damage": 34.0, "range": 13.0, "min_range": 4.5, "arc": 60.0, "lunge": 11.0, "windup": 0.75, "strike": 0.22,
				"hold": 0.3, "recover": 1.0, "cooldown": 6.0, "type": &"pierce", "knockback": 11.0, "stagger": true, "combo": "low_cut", "combo_stage": 2},
			{"id": "sunwheel", "anim": "alert", "kind": "ring", "count": 12, "waves": 3, "speed": 11.0, "damage": 18.0, "range": 26.0, "windup": 1.0,
				"recover": 1.2, "cooldown": 11.0, "type": &"fire", "projectile": "fire", "unblockable": true, "stage": 3},
			{"id": "high_noon", "anim": "smash", "kind": "leap", "damage": 44.0, "range": 16.0, "min_range": 4.0, "radius": 5.5, "windup": 0.95, "strike": 0.55,
				"hold": 0.4, "recover": 1.3, "cooldown": 9.0, "type": &"fire", "knockback": 13.0, "stagger": true, "unblockable": true, "pool": 4.0, "stage": 2},
		],
	},
	# --- The hidden mounts (hidden_mounts.gd): beaten, they yield ---
	# The wyrm: jaws and tail on the ground, then wind and burning leaves, then the leap that shakes the hollow.
	&"aldervane": {
		"stages": [
			{"at": 1.0, "rest": [0.9, 1.5]},
			{"at": 0.68, "name": "The leaves catch fire", "open": "leaffall", "tempo": 0.92, "speed": 1.1, "rest": [0.6, 1.1]},
			{"at": 0.34, "name": "Last light of the year", "open": "sweep_of_fire", "tempo": 0.82, "speed": 1.25, "rest": [0.4, 0.85],
				"ambient": {"every": 6.5, "count": 3, "area": 9.0, "gap": 0.35, "delay": 1.2, "drop_radius": 2.4, "damage": 17.0, "type": &"fire"}},
		],
		"moves": [
			{"id": "bite", "combo": "snap", "combo_chance": 0.55, "delay": [0.25, 0.4]},
			{"id": "snap", "anim": "bite", "damage": 30.0, "range": 6.5, "lunge": 3.5, "windup": 0.75, "strike": 0.1, "hold": 0.25, "recover": 0.8,
				"cooldown": 2.0, "type": &"pierce", "knockback": 8.0, "follow_only": true, "combo": "tail", "combo_stage": 2, "combo_chance": 0.6},
			{"id": "tail", "recover": 1.1, "s3": {"wave": {"damage": 20.0, "speed": 10.0, "reach": 16.0}}},
			{"id": "pounce", "recover": 1.4, "s2": {"wave": {"damage": 20.0, "speed": 9.5, "reach": 16.0}}, "s3": {"pool": 4.0}},
			{"id": "leaffall", "anim": "alert", "kind": "rain", "count": 8, "area": 9.0, "gap": 0.14, "delay": 1.1, "drop_radius": 2.3,
				"damage": 19.0, "range": 38.0, "windup": 1.0, "recover": 0.9, "cooldown": 12.0, "type": &"fire", "stage": 2},
			{"id": "sweep_of_fire", "anim": "breath", "kind": "beam", "arc": 160.0, "dur": 1.8, "range": 17.0, "damage": 34.0, "windup": 1.1, "strike": 0.1,
				"recover": 1.4, "cooldown": 11.0, "type": &"fire", "unblockable": true, "stage": 3},
		],
	},
	# The manticore: quick paws, a sting that leaves the ground foul, spines at whoever keeps away.
	&"azkar": {
		"stages": [
			{"at": 1.0, "rest": [0.8, 1.4]},
			{"at": 0.66, "name": "The sting is raised", "open": "spines", "tempo": 0.92, "speed": 1.12, "rest": [0.6, 1.0]},
			{"at": 0.33, "name": "The mane stands", "open": "pounce", "tempo": 0.82, "speed": 1.25, "rest": [0.35, 0.8]},
		],
		"moves": [
			{"id": "swipe", "combo": "bite", "combo_chance": 0.6},
			{"id": "bite", "delay": [0.25, 0.35], "combo": "tail", "combo_stage": 2, "combo_chance": 0.5},
			{"id": "tail", "recover": 1.0, "s2": {"pool": 4.0}},
			{"id": "pounce", "recover": 1.2, "combo": "swipe", "combo_stage": 3, "combo_chance": 0.7},
			{"id": "spines", "anim": "tail", "kind": "volley", "count": 4, "gap": 0.3, "damage": 15.0, "range": 34.0, "min_range": 7.0, "speed": 24.0,
				"windup": 0.9, "recover": 0.9, "cooldown": 8.0, "type": &"poison", "projectile": "bile", "stage": 2, "s3": {"count": 6, "gap": 0.24}},
		],
	},
	# The stag: straight lines and a long reach. Step aside, never back.
	&"hoarking": {
		"stages": [
			{"at": 1.0, "rest": [1.0, 1.6]},
			{"at": 0.66, "name": "Frost under his feet", "open": "frost_lines", "tempo": 0.92, "speed": 1.12, "rest": [0.7, 1.2]},
			{"at": 0.33, "name": "The first snow falls", "open": "hail", "tempo": 0.84, "speed": 1.22, "rest": [0.45, 0.9],
				"ambient": {"every": 7.0, "count": 3, "area": 7.0, "gap": 0.35, "delay": 1.2, "drop_radius": 2.1, "damage": 16.0, "type": &"frost"}},
		],
		"moves": [
			{"id": "gore", "delay": [0.3, 0.4], "combo": "stomp", "combo_stage": 2, "combo_chance": 0.5},
			{"id": "charge", "recover": 1.3, "combo": "charge_back", "combo_stage": 3, "combo_chance": 0.7},
			{"id": "charge_back", "anim": "gore", "damage": 34.0, "range": 15.0, "arc": 55.0, "lunge": 12.0, "windup": 0.8, "strike": 0.34, "hold": 0.3,
				"recover": 1.4, "cooldown": 5.0, "type": &"blunt", "knockback": 13.0, "stagger": true, "follow_only": true},
			{"id": "stomp", "recover": 1.1, "s2": {"wave": {"damage": 18.0, "speed": 9.5, "reach": 14.0}}},
			{"id": "frost_lines", "anim": "gore", "kind": "spokes", "spokes": 5, "spike": "ice", "damage": 26.0, "range": 16.0, "radius": 1.4, "windup": 1.1,
				"strike": 0.1, "hold": 0.5, "recover": 1.1, "cooldown": 10.0, "type": &"frost", "knockback": 8.0, "stagger": true, "stage": 2},
			{"id": "hail", "anim": "alert", "kind": "rain", "count": 7, "area": 8.0, "gap": 0.18, "delay": 1.1, "drop_radius": 2.1, "damage": 17.0,
				"range": 34.0, "windup": 1.0, "recover": 0.8, "cooldown": 11.0, "type": &"frost", "stage": 3},
		],
	},
	# The night cat: almost no warning, almost no weight. It never stays where it struck.
	&"umbrel": {
		"stages": [
			{"at": 1.0, "rest": [0.8, 1.4]},
			{"at": 0.66, "name": "The stars go out", "open": "starfall", "tempo": 0.92, "speed": 1.15, "rest": [0.55, 1.0]},
			{"at": 0.33, "name": "Only the eyes", "open": "pounce", "tempo": 0.84, "speed": 1.3, "rest": [0.35, 0.75]},
		],
		"moves": [
			{"id": "swipe", "combo": "bite", "combo_chance": 0.6},
			{"id": "bite", "delay": [0.3, 0.45]},
			{"id": "pounce", "recover": 1.0, "combo": "second_pounce", "combo_stage": 2, "combo_chance": 0.6},
			{"id": "second_pounce", "anim": "gore", "kind": "leap", "damage": 30.0, "range": 20.0, "radius": 3.4, "windup": 0.65, "strike": 0.5, "hold": 0.25,
				"recover": 1.1, "cooldown": 4.0, "type": &"slash", "knockback": 9.0, "stagger": true, "follow_only": true},
			{"id": "starfall", "anim": "alert", "kind": "rain", "count": 9, "area": 9.0, "gap": 0.11, "delay": 1.0, "drop_radius": 1.8, "damage": 16.0,
				"range": 34.0, "windup": 0.9, "recover": 0.8, "cooldown": 10.0, "type": &"shadow", "stage": 2},
		],
	},
}


static func has(id: StringName) -> bool:
	return FIGHTS.has(id)


static func get_fight(id: StringName) -> Dictionary:
	return (FIGHTS[id] as Dictionary).duplicate(true)
