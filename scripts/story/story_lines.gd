class_name StoryLines
extends RefCounted
## Every line of the main questline, so the words can be edited without
## touching the logic. Same format as IntroLines: each line is [speaker, text];
## speaker "" is the player's own thoughts.
##
## Names that are not decided yet are tokens, filled in by StoryNames.fmt():
##   {wall} {outpost} {beyond} {realm} {titan}   (see story_names.gd)
## and per-player tokens the story fills in itself:
##   {crown} {castle} {sigil} {shaft}
## A token with a capital first letter ({Wall}) starts a sentence.
##
## The full story (lore, cast, all three acts) is in the design doc linked
## from HANDOFF.md, "The main questline".

const MAREN := "Maren"
const HASK := "Warden Hask"
const ILSE := "Ilse Vane"        # also the Cartographer shopkeeper (ShopCatalog)
const AUREL := "Custodian Aurel" # also the Relic Vault shopkeeper (ShopCatalog)
const QUILLON := IntroLines.ASSESSOR
const VESPER := "Vesper"
const LANTERNBOUND := "Lanternbound"
const ODRIC := IntroLines.GUIDE
const ILSABET := IntroLines.INNKEEPER
const JOURNAL := "Wick's journal"

## One crown per class: the five old kingdoms the Kindled descend from.
## castle = a BeyondLandmarks.SITES name.
const CROWNS := {
	"shadow": {"crown": "Crown of Dusk", "castle": "Duskhold", "sigil": "Sigil of Dusk",
		"line": "Dusk. The Voidborn. Duskhold kept the dark between the stars, and the oaths nobody else would keep. They were the last crown to sign the binding, and the first to regret it."},
	"life": {"crown": "Crown of Thorn", "castle": "Thornwatch", "sigil": "Sigil of Thorn",
		"line": "Thorn. The Verdant. Thornwatch grew the orchards that fed all five crowns. Its Lord-Gardener never forgave us for the binding. He's still out there, in a manner of speaking."},
	"metal": {"crown": "Crown of Frost", "castle": "Frostfang Citadel", "sigil": "Sigil of Frost",
		"line": "Frost. The Argent. Frostfang Citadel forged every Warden's blade. 'Silver keeps an oath better than flesh,' they used to say. They were right, and it cost them."},
	"water": {"crown": "Crown of the Mere", "castle": "Hollowmere Keep", "sigil": "Sigil of the Mere",
		"line": "The Mere. The Tidebound. Hollowmere Keep kept the realm's memory in still water. If anything still remembers what we did up here, it's them."},
	"dragon": {"crown": "Crown of the Wyrm", "castle": "Ruins of Caer Vel", "sigil": "Sigil of the Wyrm",
		"line": "The Wyrm. The Wyrmkin. Caer Vel rode the drakes. Their queen's own drake still circles the Ashen Reach, mad with grief. Don't go looking for it. Not yet."},
}

# ======================================================================
# Hand-off from the first quest: Ilsabet mentions Maren once you have paid.
const ILSABET_POINTS_TO_MAREN := [
	[ILSABET, "Oh, and Maren from the Shrine was in asking after you."],
	[ILSABET, "Said the shard 'leaned' when you walked past it last night. Thirty years she's kept it, and I've never heard her say that about anyone."],
]

# ======================================================================
# Chapter 1: The Dimming Shard
const MAREN_MEET := [
	[MAREN, "You're the one the shard leaned toward. Don't look so worried. It's a compliment. Mostly."],
	[MAREN, "I'm Maren. I keep the Accord, which mostly means I sweep up petals and tell people not to throw coins in the fountain."],
	[MAREN, "Look at the crystal. Really look. See how the light sits low in it, like a candle in a draught?"],
	["", "The crystal turns slowly in its rings of runes. The light inside it does look thin."],
	["", "Like the one in my window at home."],
	[MAREN, "It's dimming. It has been for weeks."],
	[MAREN, "Everyone who sleeps a night in {outpost} is known to the shard. Die over there and it calls you home. You wake in the Moonwell, cold and poor, but alive."],
	[MAREN, "Last week three crossers died beyond {wall}. Tamsa, Callum, and a boy called Wick. None of them woke up here."],
	[MAREN, "That hasn't happened in a hundred years. Not once."],
]
## If you told Odric about the candle (IntroLines.WHY_KEYS), it has got round to her.
const MAREN_CANDLE := [
	[MAREN, "Yes. Odric told me about yours. He wasn't going to. I asked him why he'd dropped his slate."],
]
const MAREN_ASK := "Will you find out what happened to them?"
const MAREN_OPTIONS := ["I'll find them.", "Why me?"]
const MAREN_WHY := [
	[MAREN, "Because it leaned toward you. And because everyone else I asked laughed at me."],
]
const MAREN_SEND := [
	[MAREN, "Warden Hask keeps the ledger at the Warden Lodge, up by the ring road. Every crossing, every shaft. Find out where those three went."],
	[MAREN, "And if you see Wick... tell him he still owes me a poem."],
]
const MAREN_WAITING := [[MAREN, "Hask's ledger first. The Warden Lodge, north, by the ring road. He'll be rude to you. It isn't you he's angry with."]]

const HASK_MEET := [
	[HASK, "Ledger's not for browsing. Shaft Wardens' business."],
	["", "I say that Maren sent me."],
	[HASK, "...Of course she sent you. What's she paying? No, don't say it. It was nothing when she asked me, too."],
	[HASK, "Tamsa, Callum, Wick. All three went through {shaft} on the same morning. Comes out on the Glasswind Steppe."],
	[HASK, "They were following someone. Callum asked me if I'd seen 'the lamp lady'. I hadn't. I don't see much, these days, past the bottom of a cup."],
	[HASK, "We used to guard these shafts, you know. Real Wardens, with oaths. Now I sell directions and mop up after people."],
	[HASK, "{Shaft}. You've been through that door already, so I'll not sell you directions. Their camp can't be far from where you came out."],
]
const HASK_WAITING := [[HASK, "Same door as before. It hasn't moved. Go on."]]

const STEPPE_ARRIVE := [["", "Glass grass chimes in the wind. Somewhere out here, three people made camp and never came home."]]
const CAMP_SPOTTED := [["", "A camp. Bedrolls, a cold fire. Something is picking through it."]]
const CAMP_CLEARED := [["", "Whatever was nosing around is gone. Now. What were they carrying?"]]
const CAMP_JOURNAL := [
	[JOURNAL, "Day one. Callum says the lady with the lamp knows where relics grow like mushrooms. Tamsa says that's what lamp ladies always say."],
	[JOURNAL, "Day three. Saw her again at dusk, up on the ridge. Her lamp doesn't flicker in the wind. Lamps should flicker."],
	[JOURNAL, "Day four. She spoke to us. She knew our names. She says the land remembers what it used to be."],
	[JOURNAL, "Day five. Tamsa's gone. Her bedroll is still warm. Callum went after the light."],
	[JOURNAL, "She said the light would make us whole. I think I'll go and see."],
	["", "An iron lantern lies under the journal. Unlit, and cold as snow, though the sun is full on it."],
]
const CAMP_DONE := [["", "Maren needs to see this. Back through the arch I came in by, then the Shrine."]]

const MAREN_RETURN := [
	[MAREN, "That's Wick's hand. He wrote me a poem once. It was terrible."],
	["", "She turns the lantern over. Frost forms where her fingers touch it."],
	[MAREN, "This isn't cold like iron. It's cold like the space where something used to be."],
	[MAREN, "Someone out there is catching sparks before the shard can call them home. I don't know how, and I don't know who."],
	[MAREN, "These scratches on the base are old marks, not letters. Ilse Vane at the Cartographer's tower can read old marks. Take it to her."],
	[MAREN, "And thank you. For going. You'd be surprised how few people here do anything that doesn't pay."],
]

# ======================================================================
# Chapter 2: What the Wall Remembers
const ILSE_READS := [
	[ILSE, "Map data? Bought and sold, mostly sold. Oh. Where did you get that?"],
	[ILSE, "These aren't scratches. They're Warden route marks. Nobody has cut these in three hundred years."],
	[ILSE, "Three lines under a circle: 'to the light'. And this hook: 'the long way'. Together they point to the Beacon."],
	[ILSE, "The great crystal, out on the plains this side of the mountains. On a clear night you can see it from any arch over there. Nobody goes close. Things gather there."],
	[ILSE, "If someone made this lantern, they made it at the Beacon. Go and look. And if you see anything that isn't on my maps, I want to hear about it."],
]
const ILSE_WAITING := [[ILSE, "The Beacon. Follow the light, you can't miss it. Everyone tries to."]]

const BEACON_NEAR := [["", "The Beacon hums. I can feel it in my teeth, and somewhere deeper than that."]]
## The vision at the Beacon: big centred lines over white.
const VISION := [
	"The light reaches for you, and you remember something that never happened to you.",
	"Five crowns around one burning heart. Five hands on one blade.",
	"They cut. The light screams.",
	"It pours down the mountain like a flood of stars, and everything it touches forgets what it was.",
	"Then something older than the mountains lies down across the pass, and the Wardens sing it into stone.",
	"Its last thought, before the stone closes, is a promise.\n\"Wake me when it is safe.\"",
	"No one ever did.",
]
const VISION_AFTER := [
	["", "My hands are glowing the same colour as the Beacon."],
	["", "What am I?"],
]
const BEACON_SWARM := "Creatures pour toward the light!"
const BEACON_CLEARED := [["", "Quiet again. Except..."]]
const VESPER_GLIMPSE := [["", "Someone is up on the ridge, holding a lantern that doesn't flicker."]]
const VESPER_GONE := [["", "Gone. Odric meets everyone who climbs. He'll know who carries a lamp like that."]]

const ODRIC_CONFESSION := [
	[ODRIC, "You went to the Beacon. I can see it on you. You've got the look of someone who remembered somebody else's nightmare."],
	[ODRIC, "Sit down. No, here, out of the wind. I've had three hundred years to work out how to say this, and I still haven't."],
	[ODRIC, "That thing you saw lie down across the pass. It didn't fall. We asked it to."],
	[ODRIC, "I was a Warden of the Gate. The last one, now. I stood on its shoulder and sang the binding with forty others."],
	[ODRIC, "{Wall} isn't rock. It's {titan}. The mist from the shafts is its breath. We bored those holes so it wouldn't suffocate."],
	[ODRIC, "We promised to wake it when the land was safe. The land never got safe. So we never woke it."],
	[ODRIC, "The shard in the Shrine kept a few of us alive, to watch. One by one the others let go. I didn't. Somebody has to remember the names."],
]
const ODRIC_ASK := "And me? What did the Beacon see in me?"
const ODRIC_KINDLED := [
	[ODRIC, "Your people came from up here, before {wall}. You carry a crown's light, asleep. Up here it wakes. That's why the shard leaned when you walked by. That's why the Beacon knew you."],
	[ODRIC, "{crown_line}"],
	[ODRIC, "Someone catching sparks with a lantern wants the one thing the Kindled carry. There's only one reason to need a spark from every crown."],
	[ODRIC, "They want to light the Beacon again."],
]

# ======================================================================
# Chapter 3: The Warden's Oath
const ODRIC_SENDS := [
	[ODRIC, "Your crown's seat was {castle}. If anything of your bloodline is left, its Sigil will be there, by the old throne."],
	[ODRIC, "Get it before whoever carries that lantern does. And if anything lives in those ruins now... remember it was somebody once. Then do what you have to."],
]
## How the road there is for you as you are (QuestDanger.verdict).
const ODRIC_ROAD := {
	"easy": [[ODRIC, "The road there is easy for you. That's when people get careless."]],
	"fair": [[ODRIC, "The road there is a fair fight for you. Nothing worse than you've met."]],
	"hard": [[ODRIC, "The road there is a hard fight for you. What waits in the castle isn't. It half knows you."]],
	"far": [[ODRIC, "The road there is far too strong for you. Go round what you can, or grow a little first. What waits in the castle isn't so bad. It half knows you."]],
}
const ODRIC_GATE := [[ODRIC, "The nearest gate you've opened is {gate}."]]
const ODRIC_SHUT_GATE := [[ODRIC, "There's a nearer one, but it's sealed. Open it from the far side, and the next walk is shorter."]]
const ODRIC_WAITING := [[ODRIC, "{Castle}. The Sigil. Go on, before I lose my nerve and start apologising again."]]

const CASTLE_ARRIVE := [["", "{Castle}. I've never been here. I know which stair is cracked."]]
const CASTLE_GUARDED := "Things have nested in the ruins."
const CASTLE_CLEARED := [["", "The old throne. Something on it is glowing."]]
const SIGIL_TAKEN := [
	["", "The {sigil} is warm. It turns in my palm until it points south, toward {wall}."],
	["", "Custodian Aurel at the Relic Vault will know what it is. Time to go home."],
]

const AUREL_SEES := [
	[AUREL, "I value relics. I do not, as a rule, gasp at them."],
	[AUREL, "Where did you find this? No. Don't tell me. I'd have to write it down."],
	[AUREL, "This is a Crown Sigil. The {crown}. There are drawings of these in the Vault's oldest ledger, and nothing else. Nobody has ever brought one in."],
	[AUREL, "I could pay you more gold than you've ever seen. But I don't think you'd sell it, and I don't think I'd let you."],
	["", "He sets it on a chain and hands it back, very carefully, the way you'd hand someone a sleeping child."],
	[AUREL, "Wear it. Whatever it's for, it wants to be near you."],
]
const AUREL_WAITING := [[AUREL, "The Relic Vault never closes. Bring me whatever you find."]]

const ODRIC_FINALE := [
	[ODRIC, "So it's real. Then it's started, and I can't pretend it hasn't."],
	[ODRIC, "Whoever has that lantern will come for your Sigil. For you. Keep it on, keep your head down, and..."],
	["", "The ground hums. Every lamp in the plaza sways at once."],
]
## Centre-screen lines for the end of Act I.
const FINALE := [
	"High above the shafts, something vast opens its eye.",
]
const ODRIC_AFTER_EYE := [
	[ODRIC, "In three hundred years it has never opened that one."],
	[ODRIC, "It's looking at you."],
	[ODRIC, "...Tomorrow, talk to Quillon. He's been buying odd glass from odd people. Cold glass."],
]
const ACT_ONE_END := "END OF ACT I\nThe Breathing Stone"
const ACT_TWO_SOON := "Act II begins: Five Sparks."

# --- Small talk once the act is over.
const ODRIC_AFTER_ACT := [
	[ODRIC, "It hasn't closed that eye since. I've stopped sleeping. Not that I did much of it before."],
]
const MAREN_AFTER_ACT := [
	[MAREN, "The shard's a little brighter since you brought Wick's lantern home. Or I'm telling myself it is."],
]
const HASK_AFTER := [
	[HASK, "Ledger's still not for browsing."],
]


# ======================================================================
# ACT II: FIVE SPARKS
# ======================================================================
const ACT_TWO_TITLE := "ACT II\nFive Sparks"

# Chapter 4: The Lantern in the Mirefen
const QUILLON_GLASS := [
	[QUILLON, "If you're here to sell, sell. If you're here to look at me like that, the Ledge serves drinks for it."],
	["", "You set Wick's lantern on his counter. Frost creeps across the wood."],
	[QUILLON, "...Ah."],
	[QUILLON, "Yes, I've bought glass like that. Panes of it. Cold as a grave, never fogs. The buyers below pay a fortune; they make windows nobody can see through from the outside."],
	[QUILLON, "The sellers wear lanterns on their belts. Lanternbound, they call themselves. Polite. Pay their tariffs. Never sleep at the Hearth."],
]
const QUILLON_ASK := "What I tell you depends on what it's worth to me."
const QUILLON_OPTIONS := ["Pay him 30 gold for the rest.", "Tell Maren what he's been buying.", "Three crossers are dead, Quillon."]
const QUILLON_PAID := [[QUILLON, "A pleasure. You're learning how things work up here."]]
const QUILLON_BROKE := [[QUILLON, "You don't have 30 gold. Fine. Consider it an investment in your future custom."]]
const QUILLON_THREAT := [[QUILLON, "Maren. Of course. Everyone runs to Maren. ...I'll remember this, you know. Assessors remember everything."]]
const QUILLON_GUILT := [[QUILLON, "...I know they're dead. I priced their packs when nobody came to claim them. Don't think I enjoyed it."]]
const QUILLON_TELLS := [
	[QUILLON, "They come in through the Mirefen. Lights in the fog at dusk, leading out toward that sunken temple. If you follow lights in a bog, by the way, you deserve what happens."],
	[QUILLON, "And when you meet her, and you will, tell her the price of glass just went up."],
]
const QUILLON_WAITING := [[QUILLON, "The Mirefen. Lights. Temple. I've said all I'm going to say for free."]]

const FEN_ARRIVE := [["", "The fog here glows. Not everywhere. In a line."]]
const LIGHT_FOUND := [
	[["", "The light gutters out as I reach it. Another one blooms further on."]],
	[["", "They're leading me. They want me to see where."]],
	[["", "Footprints in the mud. Light feet, steady stride. No hesitation."]],
	[["", "The temple's ahead, half drowned. Something is singing in there. No. Humming."]],
	[["", "The last light. Someone is waiting."]],
]
const VESPER_MEET := [
	[VESPER, "You're the one the shard leaned toward. Maren never could keep a secret off her face."],
	[VESPER, "Vesper. You'll have heard of me. They say I died in the Deepwood six years ago. I did, mostly. The rest of me kept walking."],
	[VESPER, "Don't reach for that. I'm not here to take your spark. I couldn't if I wanted to: yours is awake. That's rare. That's... wonderful, actually."],
	[VESPER, "Do you know what the monsters are? Not 'were'. Are. Every Hollow Stalker was a hound someone loved. Every Mossling was an orchard."],
	[VESPER, "My brother is a Hollow Stalker. I found him two winters ago, by the Elder Tree. He knew my voice. Then he didn't."],
	[VESPER, "Light the Beacon, and the land remembers what it was. All of it. Him."],
]
const VESPER_ASK := "So. Will you help me, or will you stand with the people who keep a god in a cage?"
const VESPER_OPTIONS := ["Tell me how.", "Wick trusted you. Wick is dead.", "Relighting it wakes the Wall."]
const VESPER_HOW := [[VESPER, "Five sparks, one from each crown. The fallen lords still carry theirs. Free them before the land eats them, and bring them to me."]]
const VESPER_WICK := [[VESPER, "Wick chose. They all chose. I asked every one of them and I will carry every one of them until the Beacon burns. That is more than the Accord ever did for anyone."]]
const VESPER_WALL := [[VESPER, "Yes. And the thing in the Wall agreed to be bound until the land was safe. I'm making it safe. You think Odric told you everything? Ask him what happens to the world below when the Wall wakes. Then ask him why he never minded."]]
const VESPER_LEAVES := [
	[VESPER, "Go free the sparks. Do it for Maren, or for me, or for yourself. It doesn't matter, as long as someone does it before the land swallows them."],
	[VESPER, "My Lanternbound aren't as patient as I am. Forgive them in advance."],
	["", "Her lantern flares, steady and white, and she simply isn't there any more."],
]
const AMBUSH := "Lanternbound close in from the fog!"
const AMBUSH_DONE := [["", "They didn't want my spark. They wanted my bag. Odd sort of faithful."], ["", "Maren needs to hear about Vesper."]]
const MAREN_VESPER := [
	[MAREN, "Vesper. Vesper. I lit a candle for her every night for a year."],
	[MAREN, "She trained half the crossers in this outpost. She trained me to hold a blade, back when I thought I'd cross too."],
	[MAREN, "If she says the land can be healed, she believes it. That's what frightens me. She has never once been wrong about what she believed."],
	[MAREN, "Talk to Odric. If there are five sparks, he knows where."],
]

# Chapter 5: The Gardener's Grief
const ODRIC_SPARKS := [
	[ODRIC, "She's not wrong. That's the worst of it."],
	[ODRIC, "When the Beacon cracked, each crown's lord held their own piece of the light. The light ate them, and they became... what you've seen. The sparks are still in them."],
	[ODRIC, "Thorn first. The Lord-Gardener of Thornwatch. He tried to plant the Beacon's light in his orchards to keep it safe. It grew through him instead."],
	[ODRIC, "Crossers call him the Rootwarden. He walks the Old Root Grove in the Deepwood, guarding a dead orchard that's been dead for three hundred years."],
	[ODRIC, "End it. Gently, if you can. Then take the spark before anyone with a lantern does."],
]
const GROVE_ARRIVE := [["", "Every tree in this grove is planted in a straight line. Someone loved this place very carefully."]]
const ROOTWARDEN_FALLS := [["", "The great thing kneels, and for a moment the bark on its face looks like a tired old man."], ["", "A green light rises out of it. The Thorn spark."]]
const SPARK_RACE := "Lanternbound! They're going for the spark!"
const SPARK_TAKEN := [["", "It's warm, and it smells like apples. Maren will want it for the Shrine. Quillon would pay a fortune."]]
const MAREN_SPARK_ASK := "Put it in the shard? It would steady the Accord for years. Or... it's yours. You earned it. Whatever you decide."
const MAREN_SPARK_OPTIONS := ["Give it to the Shrine.", "I'm keeping it for now."]
const MAREN_SPARK_GIVEN := [
	["", "The spark drifts out of your hands into the crystal. Light floods the rings of runes. Somewhere in the plaza, someone laughs out of nowhere."],
	[MAREN, "Oh. Oh, look at it. I'd forgotten it used to be this colour."],
]
const MAREN_SPARK_KEPT := [[MAREN, "Then keep it close. Closer than that. Vesper's people can smell them."]]
const QUILLON_SPARK_ASK := "Is that... I'll give you 400 gold for it. No questions, no ledger, no Maren."
const QUILLON_SPARK_OPTIONS := ["Sell it for 400 gold.", "Not for sale."]
const QUILLON_SPARK_SOLD := [[QUILLON, "Wise. Sentiment is for people who can afford it."], ["", "Across the plaza, the Shrine's crystal dims, just slightly."]]
const QUILLON_SPARK_NO := [[QUILLON, "Everything is for sale. You just haven't heard the right number."]]

# Chapter 6: Ash and Oath
const ODRIC_ASHMAW := [
	[ODRIC, "Wyrm next. Caer Vel's queen flew a drake called Ashmaw. When the light took the queen, the drake went mad looking for her."],
	[ODRIC, "It still is. It nests in Cinder Hollow, in the Ashen Reach. You won't calm a grieving drake with words."],
	[ODRIC, "But the queen's bridle might. Her hall at Caer Vel, if the place still stands. Get the bridle first."],
]
const ODRIC_ASHMAW_WYRM := [[ODRIC, "And you're Wyrmkin. It may know your smell. That will either save your life or end it very quickly."]]
const BRIDLE_TAKEN := [["", "A bridle of black scales and gold wire, too big for any horse. It's still warm on one side, as if something just lifted its head out of it."]]
const HOLLOW_ARRIVE := [["", "Ash falling like snow. Somewhere above, something enormous is circling."]]
const ASHMAW_FALLS := [["", "The drake lays its head down on the bridle, almost carefully, and is still."], ["", "Fire-coloured light rises out of it. The Wyrm spark."]]
const ODRIC_AFTER_ASHMAW := [
	[ODRIC, "Two sparks. That's two more than anyone's held in three hundred years."],
	[ODRIC, "Vesper asked you to ask me what happens below if the Wall wakes. Fair question. Here's the honest answer."],
	[ODRIC, "The light comes down the mountain. Every village, every field, every child down there forgets what it is. That's why I never minded the cage. I've met the world below. I liked it."],	[ODRIC, "Three lords left. Ilse Vane has mapped every castle in {beyond}. Start with her."],
]

# Chapter 7: Frost, Dusk and the Mere
const ILSE_THREE := [
	[ILSE, "Odric sent you. He says you need three more lords found. I've marked every castle on the map for twenty years and never known what lived in them."],
	[ILSE, "Hrimgar in Frostfang. The Ember Knight in Duskhold. And the Hollow King at Hollowmere Keep. Crossers come back from those three with stories, or not at all."],
	[ILSE, "Bring me back what you find. Not the sparks. What they remember. Anything written."],
]
const BOSS_FALLS := [["", "The light leaves it slowly, like a held breath let go. The spark is mine."]]
const LETTERS_FOUND := [["", "A sealed letter lies where it fell. Crown wax, unbroken for three centuries."]]
const ILSE_READS_LETTERS := [
	[ILSE, "These are letters between the crowns. Written the week before the Sundering."],
	[ILSE, "'The sickness has reached the valleys below. Our cousins down the mountain are dying.' And this one: 'The Beacon could save them, if each crown carried a share down the pass.'"],
	[ILSE, "They didn't split the Beacon out of greed. They were trying to save the world below. All five of them. At once."],
	[ILSE, "And it killed them for it."],
	[ILSE, "Does Vesper know this? Does Odric?"],	[ILSE, "...Maren was here an hour ago, looking for you. She looked frightened. Maren doesn't look frightened."],
]

# Chapter 8: The Wall Opens Its Eyes
const MAREN_ACCORD_FAILING := [
	[MAREN, "It's the shard. Look at it. It's flickering like a candle at the end of its wick."],
	[MAREN, "Every spark you've carried out of a lord, Vesper has been pulling on through her lanterns. The Accord can feel it. Tonight, when the dark comes, I don't think it will hold."],
	[MAREN, "If the Accord fails, there's no rule in this town. None. And her Lanternbound are already inside the walls. I've seen them at the Ledge."],
]
const MAREN_NIGHT_ASK := "Stay with me at the Shrine tonight?"
const MAREN_NIGHT_OPTIONS := ["I'll stand with you. Now, until dark.", "Get Hask and his Wardens too."]
const MAREN_HASK := [[MAREN, "Hask? ...Yes. Yes, if anyone still remembers the oath, it's that old drunk. Go on, then hurry back."]]
const HASK_RALLY := [
	[HASK, "The Accord failing? On my watch? Hah. On nobody's watch, more like. Nobody's watched anything for a hundred years."],
	[HASK, "...Fine. FINE. I'll bring what's left of the Wardens. All three of us."],
]
const NIGHT_FALLS := ["Night falls.", "The Shrine's light goes out."]
const ACCORD_BROKEN := "The Accord has failed. Steel can be drawn in the outpost."
const RAID := "Lanternbound pour into the plaza!"
const SHRINE_HELD := [["", "The last of them falls. The Shrine is dark, but it's still standing. So am I."]]
const VESPER_SHRINE := [
	[VESPER, "Well held. Truly. I told them not to hurt anyone who didn't draw first. Some of them have never been good at listening."],
	[VESPER, "I didn't come for the shard. I came for this."],
	["", "Her lantern swings toward you. Something in your pack goes cold, and a white light slides out of it into the glass."],
	[VESPER, "The Frost spark. One more for the Beacon. You can win it back, if you like. Find me on Highcrag Pass and invoke the Claim, like a proper crosser."],
	[VESPER, "And when you do, ask Odric what he promised the titan. Ask him what he's been feeding it."],
]
const SHRINE_RELIGHTS := ["Her light leaves with her.", "Slowly, the Shrine's crystal begins to glow again."]
const ODRIC_ACT_TWO_END := [
	[ODRIC, "...She's right. About the promise. Not about the rest."],
	[ODRIC, "Come and find me when you're ready to hear it. I've kept it three hundred years. One more night won't hurt."],
]
const ACT_TWO_END := "END OF ACT II\nFive Sparks"
const ACT_THREE_SOON := "Act III begins: The Long Way Home."


# =====================================================================
# Act III: The Long Way Home
# =====================================================================

# --- Chapter 9: The Titan's Ribs -------------------------------------------
const ODRIC_PROMISE := [
	[ODRIC, "Sit. No, really, sit. This one's long, and I've only ever told it to the stone."],
	[ODRIC, "When we bound it, we made it a promise. A hundred years, until the wild light settled. Then we'd sing it awake and let it go home."],
	[ODRIC, "A hundred years came. The light hadn't settled. I asked it to wait. It said yes."],
	[ODRIC, "Two hundred. I asked again. It said yes again, slower. By three hundred I'd stopped asking. I just... didn't come."],
]
const ODRIC_FEEDING_ASK := "And what have you been feeding it?"
const ODRIC_FEEDING_OPTIONS := ["Tell me, Odric.", "You let it think you were coming back."]
# --- The long sleep (long_sleep.gd): {who} = names, {n} = a number ----------------
const BELL := "The bell at the Shrine tolled while you were gone."
const BELL_ONE := "{who} came home from the other side breathing,\nand did not wake."
const BELL_AGAIN := "{who} went to bed last night\nand did not wake."
const MAREN_SLEEPERS_FIRST := [
	[MAREN, "{who} isn't dead. I want to be clear about that, because people keep bringing flowers."],
	[MAREN, "The shard carried the body home and lost the rest on the way. Like a tired man dropping a parcel. It has never dropped anyone before."],
	[MAREN, "I don't know how to bring anyone back from that. I know it stops when the shard stops dimming. So go and make it stop."],
]
const MAREN_SLEEPERS := [
	[MAREN, "{who}. I say the names every morning, in case it helps to be called."],
	[MAREN, "Sit with them a minute if you have one. They're warm. That's the worst part."],
]
const MAREN_NIGHT_SLEEPERS := [
	[MAREN, "{who} can't run. They're lying ten steps from where those lanterns will be."],
	[MAREN, "As long as the shard has some light in it, I can hold on to everyone in this town. If it goes out, even for a moment, I will lose hold of someone. I can't choose who."],
	[MAREN, "So kill them quickly. Every one left standing is drinking from it."],
]
const SHARD_OUT := "The shard is dark."
const SHRINE_LOST := [["", "The last of them falls. Too late. Under the dark crystal, somebody has sat down on the steps as if to rest."],
	["", "{who}. Breathing. Not waking."]]
const ODRIC_ON_LOSS := [[ODRIC, "I carried {who} to the Shrine myself. I used to be able to lift people without thinking about it."]]
const ODRIC_COST_NONE := [
	[ODRIC, "You've never needed it. Not once. Do you know how rare that is? Keep it that way."],
]
const ODRIC_COST := [
	[ODRIC, "It has carried you home {n}. I counted. I count everyone's."],
]
const ODRIC_COST_NOW := [
	[ODRIC, "And now it's dropping people. That's what the sleepers are. It had the strength for one of you, and two of you fell."],
	[ODRIC, "So hear me. If you fall out there now, it will still come for you. It's stubborn, and it likes you. But somebody in this town will pay for the lifting."],
	["", "He doesn't say who. He looks at the tavern, and the forge, and the lit windows, one after the other."],
]
const PAID_FOR := "It carried you home.\n{who} did not wake this morning."
const MAREN_GOODBYE_SLEEPERS := [
	[MAREN, "Look at them before you go. {who}. Whatever you do up there, you do it to them too."],
]
const VESPER_BEACON_SLEEPERS := [
	[VESPER, "Your sleepers back home. Their sparks are in here with the rest. I can hear them. Can't you?"],
	["", "{who}. If the Beacon burns, it will burn whatever is closest to going out. If the light goes to the Wall, it will have the strength to set them down."],
]
const VISION_SLEEPERS := {
	"dawn": ["At the Shrine of Accord, people sit up and ask what day it is.", "One of them does not. {first} slept the longest, and the Beacon was hungry."],
	"dawn_one": ["At the Shrine of Accord, a candle goes out. {first} slept the longest, and the Beacon was hungry."],
	"warden": ["At the Shrine of Accord, {who} wakes with your name in mind, and does not know why."],
	"warden_more": ["At the Shrine of Accord, {who} wake with your name in mind, and do not know why."],
	"home": ["On its way to sleep it stops at the Shrine of Accord and sets down what it has been carrying. {who}. Gently, one at a time."],
}

const ODRIC_FEEDING := [
	[ODRIC, "You. All of you."],
	[ODRIC, "When you die out there and wake up in the Moonwell, where do you think that comes from? The shard is a splinter. It hasn't the strength to drag a soul across a mountain."],
	[ODRIC, "The Sleeper does it. Every crosser who ever woke under the Accord was carried home by the thing in {wall}. Every time, it costs it a little of whatever it has left."],
	[ODRIC, "That's why it's waking. Not the relics. Not Vesper. It's tired of carrying us, and nobody ever said thank you."],
]
const ODRIC_SIBLING := [
	[ODRIC, "There were two of them, you know. On the mountain. The other one wouldn't lie down."],
	[ODRIC, "Its bones are still out in the Ashen Reach. The crossers call them the Titan's Ribs. I've never had the courage to go and stand among them."],
	[ODRIC, "Go for me. If anything out there still remembers the promise, it's those bones."],
]
const RIBS_ARRIVE := [["", "Ribs the size of bridges. The wind sings through them in a key I almost know."]]
const RIB_MARKS := [
	[["", "A Warden mark, cut into the bone: an open hand. 'We ask.'"]],
	[["", "Another, deeper, cut in a hurry: a closed fist. 'We bind.'"]],
	[["", "The last one is half scratched out. An eye, and under it a line of tally marks that goes on and on."]],
]
const RIBS_ECHO := [
	"The bones hum, and the ash lifts off the ground and hangs there.",
	"You are standing on the mountain, three hundred years ago. Two shapes the size of hills are lying in the snow.",
	"The Wardens kneel to the first. It listens. It lies down across the pass.",
	"They kneel to the second. It stands up.",
	"It does not fight them. It just walks away from the song, into the wild light, and the light takes it apart, bone by bone.",
	"Its voice is still here, in the ribs. It is speaking to you, because you carry the light of a crown that knelt.",
]
const SIBLING := "The Ribs"
const SIBLING_ASKS := [
	[SIBLING, "Small spark. Small crown-child. My sibling still carries you all home, does it?"],
	[SIBLING, "I told it the Wardens would forget. I told it a promise to a mountain is a promise to no one."],
	[SIBLING, "It said someone would remember. Was it right?"],
]
const SIBLING_ASK := "What will you tell the one who stayed?"
const SIBLING_OPTIONS := ["I'll set it free. I promise.", "I'll tell it the truth, whatever I choose.", "The world below has to come first."]
const SIBLING_PROMISE := [[SIBLING, "Another promise. ...But a fresh one. It has been a long time since anyone made it a fresh one. Go. It will hear you coming."]]
const SIBLING_TRUTH := [[SIBLING, "The truth. Nobody has brought it that in three hundred years. Go, then. It will know your step."]]
const SIBLING_REFUSE := [[SIBLING, "Honest, at least. The Wardens were never honest. ...It will not trust you. But it will not be surprised."]]
const RIBS_WATCHED := "Lanternbound among the ribs! Vesper's had you followed."
const RIBS_DONE := [["", "They were waiting for me to hear it. Vesper wants me to know what the Wall is owed."], ["", "Odric should hear what the bones said."]]
const ODRIC_RIBS_PROMISE := [
	[ODRIC, "You promised it. ...Out loud, to the bones, where it would hear."],
	[ODRIC, "Good. Somebody had to, and it was never going to be me."],
]
const ODRIC_RIBS_TRUTH := [
	[ODRIC, "The truth. That's all it ever asked of us, and we couldn't manage it."],
	[ODRIC, "Keep that one. It's worth more than any promise I ever made."],
]
const ODRIC_RIBS_REFUSE := [
	[ODRIC, "The world below first. ...That's what I said, too. Three hundred years ago, standing in the snow."],
	[ODRIC, "I'm not going to tell you you're wrong. I'm only going to tell you how heavy it gets."],
]
const ODRIC_TO_PASS := [
	[ODRIC, "Vesper's on Highcrag Pass, on the way to the Beacon. She'll want her Claim."],
	[ODRIC, "Talk to Hask before you go. The Claim is Warden law, and he's the last one who still reads it."],
]

# --- Chapter 10: Highcrag Pass -----------------------------------------------
const HASK_CLAIM := [
	[HASK, "A Claim. A real one, under the old law. My father would have wept to see it."],
	[HASK, "The rules are short. Two people, both willing. A ring nobody else may enter. Steel until one yields. The Accord itself stands witness, even out there."],
	[HASK, "Whoever yields gives up the thing that was claimed. No knife in the back after. No grudge. It's settled."],
	[HASK, "Take this. It's a Warden's token. Show it to her, so she knows you're asking properly."],
]
const HASK_WAITING_CLAIM := [[HASK, "Highcrag Pass, under the northern mountains. Show her the token. And don't yield first."]]
const PASS_ARRIVE := [["", "Highcrag Pass. The air is thin and very bright. The Beacon is so close it throws my shadow behind me."]]
const VESPER_PASS := [
	[VESPER, "You came. And with a Warden's token, no less. Hask always did love the old forms."],
	[VESPER, "I have the Frost spark. You want it back. The law says we settle that with steel, and the loser yields."],
	[VESPER, "If you win, the spark is yours and I won't stand in your way at the Beacon. If I win, I keep it, and you can try again when your pride has healed."],
]
const VESPER_CLAIM_ASK := "Will you invoke the Claim?"
const VESPER_CLAIM_OPTIONS := ["I invoke the Claim.", "Not yet."]
const VESPER_NOT_YET := [[VESPER, "Take your time. The pass isn't going anywhere, and neither am I."]]
const CLAIM_BEGINS := "The Claim is invoked. Steel until one yields."
const CLAIM_WON := [
	[VESPER, "...I yield."],
	[VESPER, "Hask would be proud. Here, take it back. A Claim's a Claim."],
	["", "The Frost spark slides out of her lantern and back into my hand, cold as ever."],
	[VESPER, "I'll be at the Beacon. Not to stop you. To see what you choose. We'll both have to live with it, after all."],
]
const CLAIM_LOST := [
	[VESPER, "Yield accepted. You fight like someone with something to prove."],
	[VESPER, "Rest. Drink something. Come back and invoke it again when you're ready. I'll wait."],
]
const CLAIM_BROKEN := [["", "She's down. That wasn't a Claim, that was a killing. The spark rolls out of the lantern into the snow."]]
const ODRIC_AFTER_CLAIM := [
	[ODRIC, "You won it under the old law. Three hundred years, and that's the first Claim I've heard of that nobody regretted."],
	[ODRIC, "So. The Beacon. You've seen what it was, and you've heard what the Wall is owed. Whatever you do up there, you do it for all of us."],
	[ODRIC, "Say goodbye to Maren first. She'll want to know. She always wants to know."],
]

# --- Chapter 11: The Beacon -----------------------------------------------------
const MAREN_GOODBYE := [
	[MAREN, "Odric told me. All of it. I've been tending a splinter of a god's patience my whole life and calling it a crystal."],
	[MAREN, "I'm not going to tell you what to choose. I've watched too many people walk through those shafts carrying someone else's choice."],
	[MAREN, "Whatever happens, the shard will remember you. So will I."],
]
const MAREN_GOODBYE_THORN := [[MAREN, "And the Thorn spark is still here, in the Shrine. If you need it, it's yours. It was always yours."]]
const BEACON_RETURN := [["", "The Beacon again. It knows me now. The whole mountain is holding its breath."]]
const VESPER_BEACON := [
	[VESPER, "Here we are. Five crowns' worth of light, and two people who can't agree on what to do with it."],
	[VESPER, "Relight it with me, and every Mossling becomes an orchard again. My brother comes home. And the thing in {wall} gets up and walks."],
	[VESPER, "Or give it your spark, like the Wardens did, and it sleeps forever. The land stays broken. The world below never has to know."],
]
const VESPER_BEACON_THIRD := [
	[VESPER, "...Or. You're looking at the Wall like you know something I don't."],
	["", "The Sigil in my hand turns, slowly, until it points at the Wall. Not at the Beacon. At the Wall."],
	["", "The bones said it would know my step. What if the Beacon doesn't have to burn here?"],
]
const ENDING_ASK := "What do you do with the light?"
const ENDING_DAWN := "Relight the Beacon with Vesper."
const ENDING_WARDEN := "Give my spark to the Wall."
const ENDING_HOME := "Carry the light home, into the Wall."
const ENDING_VISION := {
	"dawn": [
		"You and Vesper lift the sparks together, and the Beacon drinks them.",
		"The light runs downhill again, but gold this time, slow as honey. Where it passes, a Mossling shakes itself and stands up as a young apple tree.",
		"Far behind you, {wall} groans. Stone cracks. Something enormous rolls over in its sleep, and wakes.",
		"It stands. The outpost stands on its shoulder. It turns toward the world below.",
		"You have a long walk ahead of you, beside it, talking it out of every step.",
	],
	"warden": [
		"You turn away from the Beacon and press your palm to the cold stone at its foot, facing {wall}.",
		"Your spark goes out of you like a held breath. It runs down the mountain, through every shaft, into the dark.",
		"{Wall} sighs. The great eye closes, slowly, the way a tired child's does.",
		"The wild light stays wild. The land stays broken. The world below sleeps safe, and never knows why.",
		"Somewhere in the outpost, an old man sits down on a bench in the sun and does not get up again. He is smiling.",
	],
	"home": [
		"You do not light the Beacon. You lift it.",
		"The five sparks follow the Sigil like birds follow the first one to turn, down the mountain, toward {wall}.",
		"You walk them into the nearest shaft, all the way in, until the stone is warm and breathing around you.",
		"The Beacon catches inside the titan's chest. For the first time in three hundred years, the Sleeper is not cold.",
		"It could stand. It could leave. It does not. It opens its eyes, all of them, and looks at the little town on its shoulder, and decides to stay.",
		"Outside, very slowly, the grass on the Glasswind Steppe begins to remember being green.",
	],
}
const VESPER_AFTER := {
	"dawn": [[VESPER, "We did it. ...We did it. Go home and tell them. I'm going to find my brother."]],
	"warden": [[VESPER, "So that's your answer. Sleep forever, so no one has to be brave."], [VESPER, "...No. That's not fair. It costs you too. I'll put my lantern out. Go home, Warden."]],
	"home": [[VESPER, "Inside the Wall. I spent six years trying to save this land and never once thought to ask the thing holding it up."], [VESPER, "Go home. I'll keep the lantern lit, just in case anyone else needs carrying."]],
}
const ENDING_GO_HOME := [["", "It's done. Time to go home."]]
const ODRIC_EPILOGUE := {
	"dawn": [
		[ODRIC, "Did you feel the ground move? The whole outpost slid a foot to the left this morning. Ilsabet lost three teapots."],
		[ODRIC, "It's awake. And it's listening. To you, mostly. Funny how that works."],
		[ODRIC, "A frontier town on a walking mountain. I've seen stranger things. Not many."],
	],
	"warden": [
		[ODRIC, "You feel it, don't you? The quiet. The Shrine won't need me any more. It's got you."],
		[ODRIC, "Three hundred years I've been the last Warden. I'm glad it's somebody else's turn."],
		[ODRIC, "I think I'll sit in the sun for a while. Wake me if anything interesting happens. ...Actually, don't."],
	],
	"home": [
		[ODRIC, "It stayed. It could have gone anywhere, and it stayed."],
		[ODRIC, "The Shrine's warm. Maren says the shard hums now, like something purring. Crossers still wake when they die out there, but the land remembers them now. You'll see."],
		[ODRIC, "Three hundred years I owed it a promise. You paid it for me. I don't know how to thank you, so I'm going to buy you a drink and not talk about it."],
	],
}
const ENDING_TITLE := {
	"dawn": "THE LAMPLIGHTER'S DAWN",
	"warden": "THE LAST WARDEN",
	"home": "THE LONG WAY HOME",
}
const THE_END := "END OF ACT III
The Long Way Home"
const AFTER_STORY := "The story is done, but {beyond} is still out there. Keep crossing."

# Idle talk after the ending
const ODRIC_AFTER_END := {
	"dawn": [[ODRIC, "Hold on to something. It's going for a stretch."]],
	"warden": [[ODRIC, "Warden. Sounds strange said to someone else. Suits you."]],
	"home": [[ODRIC, "Listen. Hear it breathing? Steady as a tide now."]],
}
const MAREN_AFTER_END := {
	"dawn": [[MAREN, "The shard's still lit. I don't know what's holding it up now. I've decided not to ask."]],
	"warden": [[MAREN, "The shard remembers you differently now. Like it remembers Odric."]],
	"home": [[MAREN, "The shard is warm. It never used to be warm."]],
}
const ODRIC_WAITING_ACT3 := [[ODRIC, "Go on. I'll still be here. I'm always still here."]]
