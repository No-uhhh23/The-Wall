extends RefCounted
## When the lights go out in each building, by who lives or works there.
## TownBuilding asks window() for every window; the answer goes into the glass
## itself as a vertex colour, and town_surface.gdshader compares it with the
## clock (DayNight sets "glass_time"). No lights, no nodes, no extra draws.
##
## trade_look -> [first window dark, last window dark, up again, share of rooms
## with nobody in them all evening]. Hours; past 24 = after midnight.
## A window that goes dark at NEVER burns all night.
const NEVER := 36.0
const HOURS := {
	"baker": [19.5, 21.0, 3.2, 0.2],          # bread before dawn
	"tailor": [21.0, 23.3, 6.0, 0.25],
	"herbalist": [21.5, 23.5, 5.8, 0.15],
	"scribe": [23.0, 26.5, 7.0, 0.3],         # one more chapter
	"fletcher": [20.8, 22.0, 5.5, 0.2],
	"exchange": [21.0, 22.5, 6.0, 0.35],
	"inn": [21.5, 26.0, 5.0, 0.25],           # guests upstairs; the common room never closes
	"runesmith": [23.5, 27.0, 7.0, 0.2],
	"smith": [20.8, 22.2, 4.8, 0.2],
	"armourer": [21.0, 22.5, 5.5, 0.3],
	"stash": [20.0, 22.0, 5.5, 0.4],
	"miller": [20.3, 21.5, 4.3, 0.3],
	"bunk_laundry": [21.5, 23.8, 5.2, 0.1],
	"bunk_sod": [21.2, 23.2, 5.2, 0.1],
	"tavern": [22.0, 24.5, 7.0, 0.25],        # the taproom goes on until half past two
	"baths": [21.5, 23.0, 5.5, 0.2],
	"cartographer": [25.0, 28.5, 7.0, 0.1],
	"vault": [NEVER, NEVER, 7.0, 0.0],        # what's in there doesn't sleep
	"chapel": [NEVER, NEVER, 7.0, 0.0],       # a light for whoever is still out
	"stables": [20.3, 21.4, 4.8, 0.4],
	"wardens": [22.0, 25.0, 5.0, 0.2],
	"lamplighter": [25.5, 28.0, 7.0, 0.2],
	"fisher": [20.0, 21.0, 3.6, 0.2],
	"gardener": [20.5, 21.6, 4.8, 0.2],
	"woodcutter": [20.6, 21.8, 4.9, 0.25],
	"mushrooms": [22.5, 25.0, 6.5, 0.2],
	"beekeeper": [20.6, 21.9, 5.1, 0.25],
	"potter": [21.4, 23.4, 6.0, 0.25],
	"quilter": [21.8, 23.8, 5.8, 0.2],
	"stargazer": [27.0, 29.0, 7.0, 0.55],     # sits in the dark, mostly
	"birds": [20.0, 21.2, 4.4, 0.25],
	"candles": [23.0, 25.8, 5.6, 0.05],
	"cider": [22.0, 24.2, 6.4, 0.2],
	"adventurer": [22.5, 26.0, 7.0, 0.35],
	"musician": [24.0, 26.8, 7.0, 0.2],
	"painter": [22.5, 25.0, 6.6, 0.25],
	"carver": [20.9, 22.2, 5.4, 0.3],
	"hunter": [20.0, 21.3, 3.9, 0.3],
	"cats": [21.6, 23.6, 5.7, 0.25],
	"croft": [NEVER, NEVER, 7.0, 0.2],        # alone beyond the Wall: the lamp stays lit
	"clocks": [22.0, 22.0, 6.0, 0.0],         # ten o'clock. Exactly.
}
const HOME := [21.0, 23.5, 5.6, 0.25]
## Ground floors that keep other hours than the rooms above: [until, share empty].
const DOWNSTAIRS := {"inn": [NEVER, 0.0], "tavern": [26.5, 0.0], "wardens": [NEVER, 0.3], "bunk_laundry": [23.8, 0.0], "bunk_sod": [23.2, 0.0]}
const DAWN := 7.0        # from here on glass is just glass again
const DUSK := 18.6


## 0 at noon .. 1 at the next noon. The shader counts the same way.
static func scale_of(hour: float) -> float:
	return fposmod(hour - 12.0, 24.0) / 24.0


## One window's hours as a colour: r = goes dark, g = lit again, b = how bright.
static func window(look: String, ground: bool, dice: RandomNumberGenerator) -> Color:
	var h: Array = HOURS.get(look, HOME)
	var roll := dice.randf()
	var early := dice.randf()
	var empty := dice.randf()
	var bright := dice.randf_range(0.35, 1.0)
	var out: float
	var share: float = h[3]
	if ground and DOWNSTAIRS.has(look):
		var d: Array = DOWNSTAIRS[look]
		out = d[0]
		share = d[1]
	else:
		# downstairs is put out first, then people read in bed
		var t := roll * 0.55 if ground else 0.45 + roll * 0.55
		out = lerpf(h[0], h[1], t)
	if empty < share:
		out = DUSK
	if out >= NEVER:
		return Color(1, 1, bright, 1)
	# about half the rooms light a candle on getting up, the rest wait for the sun
	var up := minf(float(h[2]) + early * 1.6, DAWN) if early < 0.6 else DAWN
	return Color(scale_of(out), scale_of(up), bright, 1)


## When the last lamp inside goes out and the first is lit: [bed, up], or []
## for a house that never goes dark.
static func bedtime(look: String) -> Array:
	var h: Array = HOURS.get(look, HOME)
	var last: float = h[1]
	if DOWNSTAIRS.has(look):
		last = maxf(last, DOWNSTAIRS[look][0])
	return [] if last >= NEVER else [last, float(h[2])]
