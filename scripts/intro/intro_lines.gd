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

# --- Before the game: a play of shadows (intro_prologue.gd), one picture to each line. You do not
# know yet whose voice it is.
const TALE := [
	[GUIDE, "You told me this part later. I'll tell it the way you told me."],
	[GUIDE, "There was a candle in your window at home. It leaned. Window shut, not a breath in the room, and the flame lay over on its side and pointed at the mountain."],
	[GUIDE, "Anybody else would have moved the candle."],
	[GUIDE, "You moved yourself. Three weeks of road, and at the end of it, a cliff."],
	[GUIDE, "There's a path up the cliff. It falls down, and we put it back. At the top is an old man with a slate, counting who comes over the edge."],
	[GUIDE, "That morning I had sharpened the chalk."],
]
const CLIMB_TITLE := "The Last Stretch"
const ARRIVAL_TITLE := "The Outpost"
const ARRIVAL_SUBTITLE := "Last safe ground before the Wall"
const MORNING_TITLE := "The First Morning"

# --- The climb. You talk to yourself plainly, about what is in front of you.
const CANDLE_THOUGHT := [["", "The fire's nearly out. The candle isn't. The wind is blowing down the mountain, and the flame is leaning up it."]]
## Seven people came this way before you. What each of them left (climb_wayside.gd).
const LEFT_BEHIND := {
	"boots": [["", "Boots. Side by side, laces tucked in. You don't take that much care over boots you mean to leave."]],
	"cup": [["", "A cup on a chain, beside the water. Somebody carried a chain up here so that strangers could have a drink."]],
	"cairn": [["", "A grave. The stones are all different, so it wasn't one person who built it. And nobody has taken the sword."]],
	"lantern": [["", "A dead lantern with frost on it. I'm sweating through my shirt, and it has frost on it."]],
	"cage": [["", "A birdcage. The door's tied open, and there's fresh seed in the dish."]],
	"trunk": [["", "A whole trunk. Five bends, on somebody's back. I'd like to know what they said when they put it down."]],
	"marks": [["", "Marks. One for everybody who got this far. There's a space."]],
}
const NEARLY_THERE := [["", "Woodsmoke. Somebody up there is frying onions."]]
const MARK_PROMPT := "Cut your mark"
const MARK_CUT := [["", "There. Now I have to get to the top, or it's a lie."]]

# Keys, each where you first need it.
const KEYS_WALK := "{move} to walk   {look} to look around"
const KEYS_RUN := "Hold {sprint} to run"
const KEYS_JUMP := "{jump} to jump   A run carries you further"
const KEYS_LOOSE := "The pale boards give way. Keep moving."
const KEYS_STONES := "Red rags mark where others have landed"

## What you say to yourself after each fall. The first ten are in order; from then on it is mostly
## nobody's business.
const SLIPPED := [
	"Knees. Elbows. All still mine.",
	"The rope held. I owe somebody up there a drink.",
	"Again. Look at the far side, not the gap.",
	"My hands are shaking. They can shake on the way.",
	"I know this ledge. I know its every stone. I'd like to know a different one.",
	"I think I understand the boots now.",
	"Nobody's watching. That helps.",
	"A crow just looked at me the way you look at weather.",
	"If I'd stayed home I'd be warm. The candle would still be leaning.",
	"Ten. I'm going to stop counting.",
	"Still here.",
	"Up.",
]

# --- Arrival. Odric counts: steps, falls, nails, people. It is how he is fond of you.
const GREETING := [
	[GUIDE, "Stop there. Sit, if you like. It's the last ten steps that kill people. They see the top and their legs go."],
]
## How the climb looked from above.
const FELL := {
	"never": [[GUIDE, "Not one slip. I watched all seven bends. Don't tell them in the market, they'll only be hurt."]],
	"few": [[GUIDE, "You came off it a time or two. I heard the rope take you. Good rope, that. I plait it myself."]],
	"many": [[GUIDE, "I counted you falling until I ran out of fingers. Then I counted you getting up. Same number, so that's all right."]],
	"most": [[GUIDE, "I'll be honest with you. Around the tenth fall I put the chalk away. Had to go and find it again. Never been so glad to look for chalk."]],
}
const MARK_SEEN := [[GUIDE, "And you cut your mark at the last bend. I'll have to go down and see it. I go and see all of them."]]
const NAMES_HIMSELF := [
	[GUIDE, "Odric. I mend the path, and I count who comes up it. You're the first in nine days."],
	["", "He makes one mark on a slate. He takes some care over it."],
]
## What the road does under each kind of hand.
const NOTICED := {
	"shadow": [[GUIDE, "Your shadow got here a little before you did. No, don't look round. I've met worse manners in brighter people."]],
	"life": [[GUIDE, "The handrail's in leaf where you held it. That wood was cut before my knees went. I'll have to prune the bridge."]],
	"metal": [[GUIDE, "Every nail in the last bridge has turned its head to look at you. Four hundred and six nails. Keep on the right side of the smiths."]],
	"water": [[GUIDE, "Each rope you touched is wet through, and we've had no rain in nine days. I'll hang them out."]],
	"dragon": [[GUIDE, "There's scorch on the handrail in the shape of your fingers. All five. I'll send you the bill for the rope."]],
}
const SOME_PEOPLE := [[GUIDE, "Well. This mountain takes some people that way."]]
const GUIDE_WHY := "Now the only question I ask. What did you come up here for?"
const WHY_OPTIONS := ["Gold.", "To get away from something.", "A candle was leaning."]
const WHY_KEYS := ["gold", "away", "candle"]
const WHY_ANSWER := {
	"gold": [[GUIDE, "Good. Gold's honest. You can count it."]],
	"away": [[GUIDE, "Then you've come to the right place. There's one way up, and I'm standing on it."]],
	"candle": [
		["", "The chalk has stopped moving."],
		[GUIDE, "Tell people you came for the gold."],
	],
}
const GUIDE_ASK := "I can walk you round before dark, or I can point at a bed."
const GREETING_OPTIONS := ["Walk me round.", "Point at a bed."]
const SHORT_VERSION := [
	[GUIDE, "Three rules, then. One. Nobody draws steel in the outpost."],
	[GUIDE, "Two. On the far side of the Wall, everybody does."],
	[GUIDE, "Three. If they kill you and take your things, you wake up here, you call them out in the Ring, and you win your things back. That's all of it. Bed's this way."],
]
const TOUR_START := [[GUIDE, "Keep up. If you stand still in the market somebody will sell you your own hat."]]

# --- What he says while you walk (heard, never waited for).
const ON_THE_WAY := {
	"TourMarket": [[GUIDE, "If you get lost, go by the doors. There aren't two alike. That's not vanity, that's fog."]],
	"TourShrine": [[GUIDE, "The tree was here first. We built round it. It's never said if it minds."]],
	"TourDuelRing": [[GUIDE, "Bess Hale has the stables. If a horse follows you, it's hers, and so is the idea."]],
	"TourExchange": [[GUIDE, "Two hundred and twelve steps from the Ring to the money. Somebody thought about that."]],
	"TourWallGate": [[GUIDE, "You hear that hum? You stop hearing it. Then one day you go down to the valley, and you can't sleep for the quiet."]],
	"TourInn": [[GUIDE, "That's the whole of it. I've known people ten years who never let me finish."]],
}

# --- The tour. One thing to look at in each place, and the rule is in the story.
## A third entry names what is looked at while it is said (IntroDirector._seen_things).
const TOUR := {
	"TourMarket": [
		[GUIDE, "Market Row. It was all tables once. Then they got roofs, and prices. It still all comes through the Wall on somebody's back."],
		[GUIDE, "See the boot on the end? One boot. Two years it's been for sale.", "boot"],
		[GUIDE, "Wat Tarrant's. He'd taken it off to shake out a stone, over there, and then he had to run. He comes by every market day to see if it's gone."],
		["", "It's a good boot. The left.", "boot"],
		[GUIDE, "I've told him to buy it back. He says he's not paying twice for a boot."],
	],
	"TourShrine": [
		[GUIDE, "The Shrine of Accord. That's the first rule, and it's the short one. Nobody draws steel in the outpost.", "shrine"],
		[GUIDE, "I saw it broken once. The whole market put down what it was holding and turned round. Nobody shouted. I still think about how quiet it was."],
	],
	"TourDuelRing": [
		[GUIDE, "The Ring. I'll tell you about Sela Voss, and then you'll know how it works.", "ring"],
		[GUIDE, "A man called Brannock killed her on the far side, for a ring and a good coat. She woke in the Moonwell. Everybody does. She walked here in her wet shirt, stood where you're standing, and said his name."],
		[GUIDE, "He didn't have to come. But this is a small town, and we remember who stays home. So he came. She won."],
		[GUIDE, "If he'd won he'd have kept the lot. That's the rule. She took the ring back and let him have the coat. Said it never did fit her."],
	],
	"TourExchange": [
		[GUIDE, "The Loot Exchange. Quillon here will buy what you bring home, and tell you what's wrong with it while he pays."],
		[ASSESSOR, "Ores. Pelts. Maps, provided they were torn honestly. I do not buy teeth, I do not buy anything that hums, and I do not buy wedding rings. People come back for those."],
		[GUIDE, "This one's new."],
		[ASSESSOR, "So I see. Both boots."],
	],
	"TourWallGate": [
		[GUIDE, "And there it is.", "gate"],
		[GUIDE, "The stone by the gate fell off it, one winter. Go on. Everybody wants to. Put your hand on it.", "stone"],
	],
}
## After the Ring's story: a bout with wooden swords (PracticeBout). He counts, of course.
const BOUT_OFFER := [GUIDE, "There's two wooden ones under the bench. I'm eighty-two, and I've lost to children. Humour me."]
const BOUT_OPTIONS := ["Pick up a wooden sword.", "Another day."]
const BOUT_DECLINED := [GUIDE, "They'll keep. They're only sticks."]
const BOUT_OBJECTIVE := "Practise with Odric"
const BOUT := {
	"begin": [GUIDE, "Go on, then. Hit me."],
	"struck": [GUIDE, "One. Now I'm ready for you, so that won't do twice."],
	"heavy": [GUIDE, "Two. That was my good wrist. My turn."],
	"blocked": [GUIDE, "Three. Now this one, don't be there."],
	"rolled": [GUIDE, "Four. That's all there is. The rest is doing it frightened."],
	"enough": [GUIDE, "That'll do."],
}
const TOUCH_OPTIONS := ["Lay a hand on the stone.", "Keep your hands to yourself."]
const TOUCHED := [
	["", "It's warm. Not on the side the sun was on. All the way round."],
	[GUIDE, "Must have been the sun."],
	["", "He says it before I can."],
]
const NOT_TOUCHED := [[GUIDE, "Hm. You're the second who wouldn't. I didn't ask the first one why, either."]]
const PAST_THE_GATE := [
	[GUIDE, "The Accord stops where we're standing. Past the trees there's a crack in the Wall, and a cave, and sixteen doors. One's open. The others only open from the far side."],
	[GUIDE, "Over there anything can kill you, and anyone. You go in, you find something worth carrying, you come home. I like the last part best."],
	[GUIDE, "Not tonight. Nobody crosses on their first night. It isn't a rule. It's just been tried."],
]
const TOUR_ORDER := ["TourMarket", "TourShrine", "TourDuelRing", "TourExchange", "TourWallGate"]
const FOLLOW := "Follow %s" % GUIDE
## The Shrine's crystal, as you come past it. Nobody explains.
const SHARD_LEANS := [
	["", "The light in the crystal has moved. It's lying over on its side, the way the candle did. It's lying toward me.", "shrine"],
	[GUIDE, "It does that."],
	["", "He doesn't look like a man who has seen it do that."],
]

# --- The inn. Ilsabet runs a house: short words, orders, and she notices what you need.
const INN_GUIDE := [
	[GUIDE, "The Last Hearth. Wipe your boots. I've seen her send a duke back out."],
]
const INN_TALK := [
	[INNKEEPER, "Feet, love. Thank you. Sit. Eat that, it's hot. You too, Odric, you're dripping."],
	["", "Behind her is a wall of keys, one to a hook. Some of them have dust on.", "keys"],
	[INNKEEPER, "Those rooms are let. They'll want their keys when they come in."],
	[GUIDE, "Some of those have been let since before the roof was..."],
	[INNKEEPER, "They'll want them when they come in, Odric."],
]
const INN_WHY := {
	"gold": [[INNKEEPER, "Here for the gold, are you? Good. That sort pays on time."]],
	"away": [[INNKEEPER, "Whoever it is you've left, love, they'd have to get past me first. Eat."]],
	"candle": [[INNKEEPER, "Odric says you're here for the gold. He said it twice. He's a shocking liar, that man. Eat."]],
}
## What the house makes of your kind of hand. She has seen five of them this year.
const INN_CLASS := {
	"shadow": [[INNKEEPER, "And whoever that is behind you can have the chair by the door."]],
	"life": [[INNKEEPER, "Elbows off the table, love. It was a tree once and I don't want it getting ideas."]],
	"metal": [[INNKEEPER, "Mind the spoons. They've all turned round to look at you. Put them back when you've done."]],
	"water": [[INNKEEPER, "There's a puddle following you. It can wait outside."]],
	"dragon": [[INNKEEPER, "Don't lean on the bar. I know a scorch when I see one coming."]],
}
const INN_TERMS := [
	[INNKEEPER, "First night is free. Every climber gets one. After that it's ten gold, and don't look at me like that, it doesn't work."],
	["", "She hangs a key on the last hook, by her elbow. It has no dust on it at all."],
	[INNKEEPER, "That's you. On the end, where I can reach. Up the stairs, first door. Go to sleep."],
	[GUIDE, "I'll be about. Try and come back from wherever you go, will you? I've only the one slate."],
]
const GO_TO_BED := "Sleep in your room at the Last Hearth"

# --- The first night: a painted dream (intro_dream.gd). It never says what it is.
const DREAM := [
	"You are lying on a hillside in the dark.",
	"It goes up a little. It goes down a little.",
	"You have been breathing along with it for some time before you notice.",
]
const NIGHT := ["Night falls over the outpost.", "Morning."]
const MORNING := [
	["", "I was breathing in time with something. I can't find it, now that I'm awake."],
	["", "Downstairs my key is back on its hook. No dust on it yet. I'd like to keep it that way."],
]

# --- Coming home the first time. Odric is at the gate; he has been there a while.
const HOME_AGAIN := [
	[GUIDE, "Stand still. Let me look at you."],
	["", "He finds my mark on the slate, and draws a line through it."],
	[GUIDE, "That's a good thing. I strike them off when they come home."],
	["", "It's a big slate. Most of the marks have no line."],
]
const HOME_WHY := {
	"gold": [[GUIDE, "Get your gold, then. Quillon's still open. He'll insult what you've brought. That means he wants it."]],
	"away": [[GUIDE, "Nobody came up after you, if you were wondering. I'd have counted them. Go and see Quillon."]],
	"candle": [[GUIDE, "Which way did it lean, over there? ...No. Don't tell me. Go and see Quillon."]],
}
const HOME_WET := [
	[GUIDE, "Moonwell, was it? Your hair's still dripping."],
	[GUIDE, "I don't strike you off for that one. You have to walk in. Get dry, and go again."],
]

# --- After the intro.
const GUIDE_DIRECTIONS := [[GUIDE, "North, through the trees, into the crack in the Wall. Take the door that's open. It isn't hard to find. It's hard to go in."]]
const GUIDE_HINTS := [
	[GUIDE, "If a stranger waves at you over there, count their hands. Then look for the friend with the bow."],
	[GUIDE, "Two boards gone from the fourth bridge again. It's not the wind. The wind doesn't take the nails out."],
	[GUIDE, "I went down and had a look at the boots. Still there. I give them a polish, now and then."],
	[GUIDE, "Eat before you go through. You'd be surprised how many brave decisions are only hunger."],
]
## And he has not forgotten what your hands did to his bridge.
const GUIDE_CLASS := {
	"shadow": [GUIDE, "Your shadow came by this morning. You were still asleep. It was very civil."],
	"life": [GUIDE, "That handrail of yours has set fruit. Small. Sour. I've had two."],
	"metal": [GUIDE, "I turned those nails back round, all four hundred and six. This morning they were looking at your window."],
	"water": [GUIDE, "Your rope's dry. Four days in full sun. I'd swear it sighed."],
	"dragon": [GUIDE, "I've made out your bill. One rope. I've taken a bit off, it kept my hands warm."],
}
# (No numbers in these: nobody could have recorded them. The price is on the choice itself.)
const INNKEEPER_NO_ROOM := "Tonight's not paid for, love."
const INNKEEPER_ROOM_READY := "Bed's made. Window's open a crack. Go up before you fall down."
const INNKEEPER_PAID := "That's tonight paid. There's your key, love. Same hook. I hadn't moved it."
const INNKEEPER_BROKE := "That's not the price of a bed, love. Go and find the rest of it, and mind your feet on the way back in."
const ASSESSOR_NOTHING := "Nothing? Then we have nothing to discuss. I say that without malice. Come back heavier."
const ASSESSOR_SOLD := "Yes. Hm. Yes. I can find a home for all of that."
const BED_NOT_PAID := "You haven't paid for tonight. " + INNKEEPER + " takes %d gold a night."

# --- Your first sale: Quillon reads each thing like a letter.
const ASSESSOR_FIRST := [[ASSESSOR, "Your first. Put it on the cloth. No, not there. On the cloth."]]
const ASSESSOR_READS := {
	"cinder_ore": [ASSESSOR, "Cinder ore. Still warm, you notice. It takes four days to go cold, so you ran. Sensible."],
	"frostpeak_pelt": [ASSESSOR, "A Frostpeak pelt. Taken off by somebody left handed, in a hurry, some weeks ago. You are right handed. I ask no questions, I merely have several."],
	"map_fragment_deepwood": [ASSESSOR, "Part of a map of the Deepwood. The useful part. In nineteen years I have been sold the useful part twice."],
	"other": [ASSESSOR, "And this, which I shall write down as sundries, and pay for as though I knew what it was."],
}
const ASSESSOR_WHY := {
	"gold": [[ASSESSOR, "Odric says that you came for this. Then count it in front of me. I prefer it."]],
	"away": [[ASSESSOR, "I shall leave the name off the receipt. I find that I often do."]],
	"candle": [[ASSESSOR, "Odric was most particular that you came for the gold. I have not known him particular before."]],
}

# --- The packs lost near the arch, and what was in them besides (beyond_satchels.gd).
const PACKS_HINT := "Three packs, dropped at a run. No people."
const PACK_WORDS := [
	[["", "Sewn into the flap: \"If found, take what you like. Leave the spoon. It was my mother's.\" I leave the spoon."]],
	[["", "A list. Rope, candles, courage, apples. All of it ticked, except the apples."]],
	[["", "A letter, not finished. \"Dear Nell, it isn't as bad as they say.\" That's as far as it goes."]],
	[["", "A child's drawing of somebody with very long legs. On the back: \"so you can run\"."]],
]
const PACK_ONE := "I could go home with just this. Two would be better."
const PACKS_DONE := [["", "That's enough for a bed. I'll take it home for all of us."]]
