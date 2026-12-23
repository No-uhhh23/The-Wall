class_name IntroLines
extends RefCounted
## Every line of the intro in one place, so the words can be edited without
## touching the logic. Each line is [speaker, text]; speaker "" is the
## player's own thoughts (shown in italics).
##
## The outpost and the Wall have no proper names yet, so the lines say
## "the outpost" and "the Wall". Change them here when the names are picked.

const GUIDE := "Odric"
const INNKEEPER := "Ilsabet"
const ASSESSOR := "Quillon"
const INN := "the Last Hearth"

const PROLOGUE := [
	"Three weeks on the mountain road.",
	"The last village is a smudge of smoke, far below the clouds.",
	"Somewhere above is the outpost: the last safe ground before the Wall.",
	"Everyone who goes there is looking for something on the other side.",
]
const PROLOGUE_TITLE := "The Last Stretch"

# --- The climb: thoughts as you set foot on each leg of the trail.
const CLIMB := [
	[["", "So this is the road. Rope, rotten planks, and somebody's good intentions."]],
	[["", "The wind up here wants you off the mountain."], ["", "Don't look down. ...Fine. Look down."]],
	[["", "A cairn, and a blade left on it. Someone didn't make the last stretch."]],
	[["", "The pale boards are the rotten ones. Don't stand on them. Run."]],
	[["", "Woodsmoke. Voices. Lamplight above."]],
	[["", "One long bridge left. Whoever hung it had more rope than sense."]],
	[["", "And above all of it, something so tall it blots out half the sky."]],
]
const CLIMB_HINT := "{move} to walk   {sprint} to run   {look} to look"
const CLIMB_HINT_JUMP := "{jump} to jump   A run carries you further"
const SLIPPED := ["Careful. Again.", "Got hold of a rope. Barely.", "That was too close.", "Breathe. Once more."]

# --- Arrival.
const GREETING := [
	[GUIDE, "Easy, easy. The last ten steps are the ones that kill people. Legs go soft when they see the top."],
	[GUIDE, "Name's %s. I meet everyone who makes the climb. Not as many as you'd think." % GUIDE],
	[GUIDE, "Welcome to the outpost. Last warm fire this side of the Wall."],
]
const GREETING_ASK := "First time up? I can walk you through how things work here."
const GREETING_OPTIONS := ["Show me around.", "Just point me to a bed."]
const SHORT_VERSION := [
	[GUIDE, "Short version, then. Three rules, and you'll want to remember all of them."],
	[GUIDE, "No blood is spilled in the outpost. Not a scratch, unless two people both accept a duel at the Ring."],
	[GUIDE, "Past the Wall there are no rules at all. Monsters, beasts, and other crossers who'll kill you for your boots."],
	[GUIDE, "And if someone kills you out there and takes your loot, you can challenge them to a duel back here. Win, and it's yours again. Lose, and they keep it."],
	[GUIDE, "The inn's this way. Come on."],
]
const TOUR_START := [[GUIDE, "Good. Stay close; the market eats newcomers alive."]]

# --- The tour, one entry per stop (marker names from the outpost thread).
const TOUR := {
	"TourMarket": [
		[GUIDE, "Market Row. Armor, blades, hammers, staves, wands, bolts for a crossbow if you're the careful sort."],
		[GUIDE, "Everything on these tables came back through the Wall on somebody's back. Prices go up when fewer people come back."],
	],
	"TourShrine": [
		[GUIDE, "The Shrine of Accord. It's the reason this place is still standing."],
		[GUIDE, "First rule of the outpost: no killing here. Draw steel on someone in the outpost and every soul in it turns on you."],
		[GUIDE, "Only exception is a duel, and only when both sides accept it. That's the Accord."],
	],
	"TourDuelRing": [
		[GUIDE, "The Duel Ring. This is where the second rule lives."],
		[GUIDE, "Say someone cuts you down past the Wall and loots your body. You wake up back here with nothing but a grudge."],
		[GUIDE, "You can challenge them, here, in the Ring. Win, and your loot is yours again. Lose, and they keep it. Fair and final."],
		[GUIDE, "A challenge still has to be accepted. But people remember who turns one down."],
	],
	"TourExchange": [
		[GUIDE, "The Loot Exchange. Bring back relics, gear, map scraps, anything with a story. %s and the other assessors pay in gold." % ASSESSOR],
		[GUIDE, "Gold is what keeps a roof over your head up here. You'll want to remember that sooner than you'd like."],
	],
	"TourWallGate": [
		[GUIDE, "And there it is. The Wall."],
		[GUIDE, "Sixteen shafts run through it, all from one great cave at the far end of the Wallwood. Each one comes out somewhere different on the other side."],
		[GUIDE, "Only the first door is open to you. The rest are sealed, and the seals only break from over there."],
		[GUIDE, "Past this gate, the Accord means nothing. Anything can kill you over there, and anyone."],
		[GUIDE, "Go in, find what you can, come back alive. That's the whole job. But not tonight. Nobody crosses on their first night."],
	],
}
const TOUR_ORDER := ["TourMarket", "TourShrine", "TourDuelRing", "TourExchange", "TourWallGate"]
const FOLLOW := "Follow %s" % GUIDE

# --- The inn.
const INN_GUIDE := [
	[GUIDE, "Last stop. The Last Hearth: best beds in the outpost, and the only ones with doors that lock."],
]
const INN_TALK := [
	[INNKEEPER, "Another one off the mountain? Sit, sit. %s, you're dripping on my floor." % GUIDE],
	[INNKEEPER, "First night under my roof is free. Every climber gets one. It's an old promise and I keep it."],
	[INNKEEPER, "After that it's %d gold a night. No gold, no bed. No exceptions, not even for the charming ones."],
	[GUIDE, "Which is why you'll be crossing tomorrow. Go through the Wall, bring something back, sell it at the Exchange, and pay the lady."],
	[INNKEEPER, "Your room's up the stairs, first door. Sleep while you can."],
	[GUIDE, "I'll be around. Don't die out there; I hate learning new names."],
]
const GO_TO_BED := "Sleep in your room at the Last Hearth"

const NIGHT := [
	"Night falls over the outpost.",
	"Somewhere past the Wall, something howls. Nobody in the inn looks up.",
	"Morning.",
]
const MORNING := [["", "One free night, spent. Today I need gold."]]

# --- After the intro.
const GUIDE_HINTS := [
	[GUIDE, "The way through is north, past the Wallwood. Find the great crack in the Wall and take the first door inside. Bring back something worth selling."],
	[GUIDE, "Watch for other crossers over there. A friendly wave is how most ambushes start."],
]
const INNKEEPER_NO_ROOM := "Your night's not paid for, love. %d gold."
const INNKEEPER_ROOM_READY := "Your bed's made and paid for. Sleep well."
const INNKEEPER_PAID := "That's a night paid. Room's upstairs, same as before."
const INNKEEPER_BROKE := "You've got %d gold. A night is %d. Go find the rest on the other side."
const ASSESSOR_NOTHING := "Nothing to sell? Then nothing to pay you. Come back from the Wall with your pockets full."
const ASSESSOR_SOLD := "%s. I'll give you %d gold for the lot."
const BED_NOT_PAID := "You haven't paid for tonight. " + INNKEEPER + " takes %d gold a night."
