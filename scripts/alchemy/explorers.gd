extends RefCounted
## The people who come to Moss & Wildflower: who they are, how they talk, and
## what they say when they need each potion.

## thrift: how they take being asked for more (0 pays gladly, 1 never).
const PEOPLE := [
	{"name": "Edda Marsh", "cls": "water", "sex": "female", "thrift": 0.3,
		"hello": ["Oh, it smells like somebody's garden in here. Don't mind the boots, they're mostly mud.", "I followed the flowers. Everyone does, I expect."],
		"tale": "I map the fens past the Wall. Every spring the paths move a little. Last spring one of them moved while I was on it.",
		"thanks": "You've good hands. I'll tell the others at the landing."},
	{"name": "Corin Vask", "cls": "metal", "sex": "male", "thrift": 0.9,
		"hello": ["You're the new apothecary. The old one charged less.", "I've got coin. Not much of it. Let's be quick and honest."],
		"tale": "Twelve trips through the shafts. Nine of us went on the first. I do the counting now, because the one who used to isn't here.",
		"thanks": "Hm. Fair work. Don't let it go to your prices."},
	{"name": "Little Hob", "cls": "dragon", "sex": "male", "thrift": 0.1,
		"hello": ["Is this the place with the mushroom sign? It IS. I told them it was real.", "Hello! I've never bought a potion before. Do I bow?"],
		"tale": "I'm going to see a drake. Not fight it. Just see it. My gran says that's the same thing, with one extra step.",
		"thanks": "It's WARM. Look at it! Thank you, miss. Thank you!"},
	{"name": "Sister Anwen", "cls": "life", "sex": "female", "thrift": 0.2,
		"hello": ["Peace on this house, and on the bees out back.", "Forgive me, I stood at your fence a while. It has been a long time since I saw so much growing."],
		"tale": "I bury the ones nobody else goes back for. They're no trouble. It's the walk there that frightens me.",
		"thanks": "Then somebody will be carried home who wouldn't have been. Bless you."},
	{"name": "Rusk", "cls": "shadow", "sex": "male", "thrift": 0.6,
		"hello": ["Back door's unlocked. I only looked. You should lock it.", "No names. Well. Rusk. But no others."],
		"tale": "There's a door out there with light under it, and no building round it. I've been three times. It's been closer every time.",
		"thanks": "You never saw me. But if you do, say hello."},
	{"name": "Marta Quill", "cls": "water", "sex": "female", "thrift": 0.5,
		"hello": ["One moment, I'm finishing a sentence. There. Good day!", "I'm writing a book on the lands beyond. You may be in it, if you're kind to me."],
		"tale": "Chapter nine is about the singing. Nobody agrees on the tune, so I went to hear it myself. I've decided chapter nine will be short.",
		"thanks": "Splendid. Is that Wildflower with one L at the end? I want the footnote right."},
	{"name": "Old Tam", "cls": "metal", "sex": "male", "thrift": 0.4,
		"hello": ["Knees first, then the rest of me. There. I'm in.", "Forty years I've walked past this plot. Never had a reason to stop till now."],
		"tale": "They'll tell you the Wall keeps things out. I've laid stone on it. All the good mortar's on our side, girl. Think about that.",
		"thanks": "That'll do me. That'll do me very well."},
	{"name": "Isolde Fenn", "cls": "dragon", "sex": "female", "thrift": 0.7,
		"hello": ["I'm told you're good. I've been told that about a lot of people.", "I leave within the hour, so let's skip the weather."],
		"tale": "I hunt for the Vault. They pay by the relic, and nothing at all by the scar. I've raised it with them.",
		"thanks": "Good. I'll come back, then. Take it as the compliment it is."},
	{"name": "Pell", "cls": "life", "sex": "male", "thrift": 0.2,
		"hello": ["Sorry. Is it all right to come in? The door was open. I can go out again.", "I practised what to say on the way here, and it's gone."],
		"tale": "My brother went through the third shaft in autumn. They've stopped saying when he'll be back. So I thought I'd go and ask him.",
		"thanks": "Thank you. I feel a bit braver. Is that the potion, or is that just you?"},
	{"name": "Brigid Stone", "cls": "metal", "sex": "female", "thrift": 0.5,
		"hello": ["HELLO. Sorry. I work next to a hammer.", "My whole crew's outside arguing over who'd come in. I won. Or I lost. Hard to say."],
		"tale": "We're roping a stair down past the second ledge. Every morning there's one more step than we cut. Nobody's owning up.",
		"thanks": "Lovely. If you ever need something hit, you call on me."},
]

const NEED := {
	"dreamless_sleep": ["I lie down and I'm back out there, every night. I just want one with nothing in it.", "I haven't slept since the last trip. Not properly. Have you got something for that?"],
	"mending_draught": ["Something got its teeth in me and it won't close. Have you anything for that?", "I'd like to have a thing for wounds BEFORE I need it, this time."],
	"clearwater_antidote": ["The water where I'm going is green. All of it. And I'll have to drink it.", "Half my camp's down with swamp fever. I'm the one who can still walk."],
	"hearthfire_tonic": ["I've come off the ice, and I can't get warm. Three blankets. Still can't.", "I'm bound for the snow. I'd like to keep all my toes."],
	"ramfoot_tonic": ["There's a ledge I have to cross. It's about as wide as your counter. Then it isn't.", "I need steady feet. The rock up there comes away in your hand."],
	"owl_eye_drops": ["Where I'm going, you can't carry a light. Things come to look at it.", "I have to see in the dark. Properly, I mean. Not just shapes."],
	"stoneskin_draught": ["There's a beast on the road that hits like a falling door. I can't go round it.", "I'm going to get hit. I've made my peace with it. I'd like it to hurt less."],
	"venomward": ["Stingers. Nests of them, and the only path goes through the middle.", "I've been stung twice. They say the third is the one you remember, briefly."],
	"quiet_walker": ["I need to walk past something that's asleep. It's a very light sleeper.", "There are ears out there. I'd like mine to be the only ones that hear me."],
	"emberblood": ["The ground smokes where I'm headed. My last boots are still there.", "I'm going into the Ashen Reach. They say you breathe in and it breathes back."],
	"weavers_clarity": ["The paths out there lie to you. I need to see which one is true.", "I keep finding my own camp. I've walked away from it four times."],
	"drakeheart_elixir": ["I've found the drake. Now I have to stand in front of it. I need a braver heart than this one.", "It's as big as the inn. I said I'd do it. I said it in front of people."],
}

const BACK := [   # by last quality
	"I'm back. That last %s was a bit thin, if you'll forgive me. It got me home, though. Mostly.",
	"I'm back, and I'm in one piece. The %s did just what you said it would.",
	"That %s! I've told everyone. I was stood there, whole, and I laughed out loud.",
]
const HANDOVER := [
	"It's... cloudy. Is it meant to be cloudy? Well. I've swallowed worse.",
	"That's the one. Good colour on it.",
	"Look at that. You can see right through it. It's almost a shame to drink it.",
]
