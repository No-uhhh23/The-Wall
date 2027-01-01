extends RefCounted
## The people who come to Moss & Wildflower: who they are, how they talk, what
## they come for, and the story each one tells over their visits.
##
## Every string here is spoken aloud, so each is recorded ahead of time
## (tools/voices/lily_shop.py reads this file through tools/voices/dump_shop.gd).
## Keep them whole: no numbers, names or %s filled in at run time. "Lily" lines
## are hers. A line is recorded in one take, so write it the way it is said.
##
## Keys: name, cls, sex, age, voice (CAST key), features (CharacterLook.features),
## wear (an armour set; no hoods or masks indoors), thrift (0 pays gladly, 1 never),
##   hello   first visit, one is picked
##   back    later visits: [after a poor potion, after a good one]
##   needs   recipe id -> what they say when they need it, or several different
##           problems, told in turn over their visits. What they can ask for
##   yes / wait / bye / up / down   order taken, still waiting, sent away,
##           agrees to pay more, will not
##   hand    on being handed a Cloudy, Fine, Flawless or Masterwork bottle
##   thanks  last words at the door
##   story   five scenes, one a visit, told while the last potion was a good one.
##           A line is [who, words]; "@" is the customer. A {"ask": ...} lets
##           Lily choose: [what she says, what they answer].
##   trade   what they like to pay in (item filters), and trade_line
##   gift    the item they bring at the end of their story, and gift_lines

const LILY := "Lily"
const LILY_VOICE := "lily"
const Townsfolk := preload("res://scripts/alchemy/townsfolk.gd")
## Everyone who may come in: the explorers below and the town's own people.
const PEOPLE := REGULARS + Townsfolk.PEOPLE

const REGULARS := [
	{"name": "Edda Marsh", "cls": "water", "sex": "female", "age": 44, "voice": "edda", "thrift": 0.3,
		"features": {"hair_style": 2, "hair_color": Color(0.36, 0.3, 0.25), "eye_color": Color(0.35, 0.5, 0.42), "skin": 2}, "wear": "crowfoot",
		"hello": ["Oh, it smells like somebody's garden in here. Don't mind the boots, they're mostly mud.",
			"I followed the flowers in. Everyone does, I expect."],
		"back": ["I'm back. That last one was a bit thin, love, if you'll forgive me. It got me home, though. Mostly.",
			"There you are. That last bottle did everything you said it would, and I told the whole landing."],
		"needs": {
			"clearwater_antidote": ["The water where I'm going is green. All of it. And sooner or later I'll have to drink some.",
				"Somebody's cow got into the good spring. I won't say what she did there, but I'd already filled my flask."],
			"mending_draught": ["A pike the size of a door had hold of my arm. It let go first, mind you. Have you something for that?",
				"I caught my hand on a fish hook. My own hook. My own fish. We don't need to talk about it, love."],
			"frostward_cordial": "The fens have frozen early. I'd like something warm in me that isn't soup.",
			"owl_eye_drops": "You can't carry a lamp out there. Things come to look at it. I need to see without one.",
			"venomward": "There are stingers nesting on my best path. I'm fond of that path. I'm not giving it up.",
			"stormglass_draught": "There's a storm sitting on the marsh and it won't move on. I have to walk under it.",
			"moonwell_dew": "I need to see the fen as it was. Before the water. They say there's only one potion that does that.",
			"honeythroat_syrup": "There's a fog out on the fen that gets in your chest and sits there. I sound like a gate.",
			"settlewell_bitters": "I ate the eel. I knew about the eel, and I ate it anyway.",
			"gentlebeast_drops": "There's a heron the size of a hay cart stood on my jetty, and she won't let me past. I don't want her hurt. I just want my boat."},
		"yes": "Bless you. I'll stand over here and drip quietly.",
		"wait": "Take your time. It smells better in here than anywhere I've slept this month.",
		"bye": "Never mind, love. I'll manage. The fen teaches you that much.",
		"up": "Go on, then. Mud's free, but good hands aren't.",
		"down": "I can't, love. I'm paid in eels half the time.",
		"hand": ["It's a little cloudy, isn't it? Well. I've drunk worse out of my own boot.",
			"That's the one. Good colour on it.",
			"Oh, look at that. You can see right through to the other side.",
			"I don't want to drink this. I want to put it in a window and look at it."],
		"thanks": "You've good hands. I'll tell the others at the landing.",
		"story": [
			[["@", "I map the fens past the Wall. Every spring the paths move a little. Last spring one of them moved while I was on it."],
				[LILY, "Moved where?"],
				["@", "Down, mostly."]],
			[["@", "I had a partner once. Joss. He held the string and I held the pencil. Nineteen years."],
				["@", "The string's still out there, tied to a post. I can't seem to go and untie it."]],
			[["@", "I found the post. The string goes into the water, straight down, and it's tight. Something's holding the other end."],
				{"ask": [["Then pull it, Edda. You'd always wonder.", "That's what he'd say. All right. All right, I will."],
					["Leave it be. Let him keep his end.", "He always did like holding it. Maybe you're right."]]}],
			[["@", "Three tugs. That was our signal. Three tugs for come and look at this. I felt it plain as your hand, Lily."],
				[LILY, "What did you do?"],
				["@", "I tugged back. Then I sat down and cried on a frog."]],
			[["@", "There's a village under there. Lamps lit and everything. He's got a garden. He waved at me like I was late for supper."],
				["@", "He can't come up, and I can't stay down. But I know where to put the pencil now. The map's finished."]]],
		"trade": {"weapon_types": ["spear", "bow", "staff"], "ids": ["river_pearl", "fen_pearl"]},
		"trade_line": "I haven't the coin for work like this. But the fen gives things back now and then, and I've been carrying one of them for you.",
		"gift": "deepwater_trident",
		"gift_lines": ["Joss sent this up on the string. It's older than the Wall, he says, and it only ever wanted somebody kind to hold it.",
			"So I thought of you. Don't argue with a drowned man, love. It's rude."]},

	{"name": "Corin Vask", "cls": "metal", "sex": "male", "age": 51, "voice": "corin", "thrift": 0.8,
		"features": {"hair_style": 3, "hair_color": Color(0.42, 0.38, 0.35), "eye_color": Color(0.4, 0.46, 0.55), "skin": 2, "beard": 1}, "wear": "wallwarden",
		"hello": ["You're the new apothecary. The old one charged less.",
			"I've got coin. Not much of it. Let's be quick and honest."],
		"back": ["That last bottle was weak. I'm telling you to your face, because nobody else will.",
			"I'm alive. I put some of that down to you. Don't let it go to your prices."],
		"needs": {
			"mending_draught": ["Something got its teeth in me and it won't close. I'd rather not explain it to a surgeon.",
				"I was showing a new lad how to hold a shield. He learned. I need something for the elbow."],
			"dreamless_sleep": ["I count people in my sleep. I always come up short. I'd like one night with nothing in it.",
				"I've slept in ditches for thirty years. Now I've got a bed, and I can't do it. It's too soft. Give me something."],
			"stoneskin_draught": "There's a beast on the third road that hits like a falling door. I can't go round it.",
			"ramfoot_tonic": "The ledge is about as wide as your counter. Then it isn't. I need steady feet.",
			"quiet_walker": "I have to walk seven people past something that's asleep. It's a very light sleeper.",
			"weavers_clarity": "I keep finding my own camp. I've walked away from it four times. I need to see which path is lying.",
			"drakeheart_elixir": "I'm going back for the ones I left. All of them. I'll need a braver heart than this one.",
			"honeythroat_syrup": "I've been shouting orders into the wind for a week. This is what's left.",
			"candlewatch_tonic": "I've got the watch three nights running, and nobody I'd trust to take one off me. I need to stay sharp.",
			"stoutheart_cordial": "I've been asked to give a speech. To forty people. I'd sooner have the beast.",
			"rememberwell": "There was a lad on my fourth trip who hummed. All day, the same tune. I've lost the tune. I'd like it back."},
		"yes": "Good. I'll wait. I'm good at that.",
		"wait": "I'm not in a hurry. The ones in a hurry are the ones I've had to count.",
		"bye": "Hm. Straight answer, at least. I'll find it somewhere.",
		"up": "That's robbery. It's also my neck. Fine.",
		"down": "No. That's my price, and it was my price before I walked in.",
		"hand": ["It's got bits in it. Should it have bits in it?",
			"Hm. Fair work.",
			"I was going to complain about something. Give me a moment. No. No, it's good.",
			"I've carried potions for thirty years. I've never seen one like this. Who taught you? Never mind. Nobody did."],
		"thanks": "Lock your door at night. Not because of me. Just lock it.",
		"story": [
			[["@", "Twelve trips through the shafts. Nine of us went on the first. I do the counting now, because the one who used to isn't here."]],
			[["@", "I keep a list. Names, and where. People think it's for remembering them."],
				[LILY, "Isn't it?"],
				["@", "It's so I know which way to walk when I finally go back."]],
			[["@", "I read the list to a girl at the inn. Her brother's on it. She thanked me. I'd have preferred it if she'd thrown something."],
				{"ask": [["You gave her somewhere to grieve. That's not nothing.", "It felt like nothing. But I'll take your word. You're better with people."],
					["What do you want them to say to you, Corin?", "I want them to ask why it wasn't me. Then I'd have to have an answer."]]}],
			[["@", "I took a crew in. Seven. I brought back seven. First time the numbers have matched since I started."],
				["@", "I stood at the gate and counted them twice. They thought I'd gone soft."]],
			[["@", "I found the first nine. Sat round a cold fire, as if they'd only just stopped talking. I read them the list, and then I burned it."],
				[LILY, "How did you sleep?"],
				["@", "Like a man who's put something down."]]],
		"trade": {"weapon_types": ["longsword", "crossbow", "shield"], "ids": ["silver_ingot"]},
		"trade_line": "I'm short. But I've a good piece here that wants a better home than my shed. Take it instead, and we're square.",
		"gift": "gatewatch_arbalest",
		"gift_lines": ["This belonged to the one who used to do the counting. It never missed. It just ran out of road.",
			"I don't need to keep it any more. You're on my list now, you know. The other one. People to come back for."]},

	{"name": "Little Hob", "cls": "dragon", "sex": "male", "age": 19, "voice": "hob", "thrift": 0.1,
		"features": {"hair_style": 0, "hair_color": Color(0.8, 0.44, 0.2), "eye_color": Color(0.38, 0.62, 0.45), "skin": 1, "beard": 0, "height": 0.95}, "wear": "traveler",
		"hello": ["Is this the place with the mushroom sign? It is! I told them it was real!",
			"Hello! I've never bought a potion before. Do I bow?"],
		"back": ["Hello again! So, that last one tasted like a pond, but in a good way. Mostly in a pond way.",
			"It worked! It worked, it worked, I was stood there, whole, and I laughed out loud!"],
		"needs": {
			"hearthfire_tonic": ["I'm going up where the snow is, and I'd like to keep all my toes. I've named some of them.",
				"I fell in the horse trough. Then I got out, and it was snowing, so I got back in to get warm. It didn't work."],
			"mending_draught": ["I fell out of a tree. Then I fell out of a different tree. It's been a big day.",
				"There was a goose. I don't want to say any more about the goose."],
			"ramfoot_tonic": "There's a cliff, and the nest is at the top, and I'm at the bottom. Can you help with that?",
			"frostward_cordial": "I sneezed yesterday and it bounced. Have you got anything for cold like that?",
			"featherstep": "If somebody were to fall off something really, really high, is there a potion for that? For a friend. It's me. I'm the friend.",
			"emberblood": "She breathes on me. Only a bit! It's friendly! But my eyebrows aren't growing back.",
			"drakeheart_elixir": "I'm going to touch her nose. I've decided. I need a braver heart, only bigger, and by Thursday.",
			"honeythroat_syrup": "I've been practising my roar, for when I see her. I did it for two days, and now I sound like a duck.",
			"settlewell_bitters": "I ate nine pies. It was a contest! I came second. The man who came first is still lying down.",
			"stoutheart_cordial": "There's somebody I'd like to ask to the dance, and every time I try, I end up talking about turnips.",
			"gentlebeast_drops": "Gran's bull has gone off me. We used to be friends. I think I smell of dragon."},
		"yes": "Can I watch? I'll be so quiet. I'll be the quietest you've ever heard.",
		"wait": "I'm not touching anything. I touched one thing. It's fine. It rolled back.",
		"bye": "Oh. That's all right! I'll just be extra careful. Gran says I've never tried that.",
		"up": "Is that all? I've got loads. Well, I've got that. I've got exactly that!",
		"down": "I haven't got any more. I could give you my hat? It's a good hat.",
		"hand": ["It's got clouds in it! Is it weather? Did you make weather?",
			"It's warm! Look at it! Thank you, miss!",
			"It's glowing. Lily. Lily, it's glowing. Can everyone see that it's glowing?",
			"I'm going to tell my grandchildren about this bottle. I'll need some grandchildren. That's fine. I'll get some."],
		"thanks": "Bye! Bye, bees! Bye, mushroom! Bye, Lily!",
		"story": [
			[["@", "I'm going to see a drake. Not fight it. Just see it. My gran says that's the same thing, with one extra step."]],
			[["@", "I found her nest! She wasn't in. I left a turnip and a note."],
				[LILY, "What did the note say?"],
				["@", "It said, this is a turnip."]],
			[["@", "The turnip was gone. And there was a fish there. Just there, on the rock, like a plate. Lily, I think she's trading with me."],
				{"ask": [["Then you'd better cook it, and take her half.", "That's what friends do! That is exactly what friends do!"],
					["Or it's bait, Hob, and you're the dinner.", "That's what Gran said. But it was a really polite fish."]]}],
			[["@", "The hunters know. They followed my footprints. I've got enormous footprints. There are six of them, and they've got chains."],
				["@", "I'm not brave, Lily. I'm only friendly. I don't know if that's enough."]],
			[["@", "I stood in front of her. I put my arms out, and I said, you'll have to go through me. And they laughed."],
				["@", "Then she stood up behind me. And they stopped."],
				["@", "She walked me home. To the gate! Everyone saw! Gran fainted, and then she asked if she'd eaten."]]],
		"trade": {"weapon_types": ["falchion", "greatblade", "wand"], "ids": ["drake_scale", "ember_shard"]},
		"trade_line": "I haven't got the money, but I've got this, and it's much better than money. You can't hit anything with money.",
		"gift": "emberwyrm_staff",
		"gift_lines": ["She gave me this. She dropped it on my foot, and she looked really pleased about it. It's from her hoard.",
			"But I'm not magic, and you are. So it's from both of us. She says hello. She says it by setting fire to things."]},

	{"name": "Sister Anwen", "cls": "life", "sex": "female", "age": 58, "voice": "anwen", "thrift": 0.2,
		"features": {"hair_style": 0, "hair_color": Color(0.8, 0.79, 0.78), "eye_color": Color(0.45, 0.5, 0.62), "skin": 1}, "wear": "pilgrim",
		"hello": ["Peace on this house, and on the bees out back.",
			"Forgive me, I stood at your fence a while. It has been a long time since I saw so much growing."],
		"back": ["Peace on you, child. The last bottle was not your best, I think. No matter. We walked home slowly.",
			"Peace on this house. Your last potion carried two people home. I thought you should know that."],
		"needs": {
			"dreamless_sleep": "It isn't for me. There's a boy at the shrine who wakes up shouting. I would like him to have one whole night.",
			"mending_draught": ["The ones I find are not always dead. When they aren't, I should like to be ready.",
				"The shovel slipped. It is an old shovel, and I am an old woman, and neither of us was looking."],
			"clearwater_antidote": "Half the camp by the marsh is down with swamp fever. I'm the one who can still walk.",
			"owl_eye_drops": "The dead don't mind the dark. I do. I should like to see their faces when I say the words.",
			"venomward": "There is a burying to do, and the ground there is full of stings. I will not be hurried through a prayer.",
			"quiet_walker": "They sleep so lightly, some of them. I'd like to pass without making them hope.",
			"moonwell_dew": "I have carried so many of them. Just once, I'd like to hear one of them speak.",
			"honeythroat_syrup": "I have sung three burials this week, child, and there is one more tomorrow. I have no voice left to sing it with.",
			"settlewell_bitters": "The pilgrims made me a stew, to say thank you. I ate it, to say you're welcome. I should like that to be the end of it.",
			"candlewatch_tonic": "I am to sit up with someone tonight. It may be a long sitting. I should like to be awake for it.",
			"rememberwell": "There is a stone with no name on it, and I was there when he told me. I have been trying to hear it again ever since."},
		"yes": "Thank you, child. I will sit with your flowers.",
		"wait": "There is no hurry. I have spent my life with people who are never in a hurry.",
		"bye": "Then it was not to be today. Peace on you all the same.",
		"up": "Gladly. What else would I spend it on? I own two dresses and a shovel.",
		"down": "I would if I had it. The shrine's roof ate the rest.",
		"hand": ["It is a humble potion. So am I. We shall get along.",
			"Thank you. It smells of the garden.",
			"You have put something of yourself in this. I can tell. It's kind.",
			"I have seen holy things kept behind glass that had less light in them than this."],
		"thanks": "Then somebody will be carried home who wouldn't have been. Bless you.",
		"story": [
			[["@", "I bury the ones nobody else goes back for. They're no trouble. It's the walk there that frightens me."]],
			[["@", "I talk to them on the way home. Silly things. What's for supper. Who's getting married."],
				[LILY, "Do you think they hear?"],
				["@", "I think I do. That's half of it."]],
			[["@", "There's one I can't lift. A big man, in old armour, kneeling at a well. He's been dead a hundred years, and he's holding the lid shut."],
				{"ask": [["Then somebody should take over from him.", "Yes. That's just what I was afraid you'd say."],
					["Could you say the words from where you stood?", "I did. He didn't move. I think he's still on duty."]]}],
			[["@", "I told him the war was over. I don't know which war. I said it very firmly, the way you'd tell a child to come in."],
				["@", "And he let go, Lily. He just sighed, and let go."]],
			[["@", "There was nothing in the well. Only water, and the moon in it. He'd been guarding a reflection."],
				["@", "Or he'd been guarding it so well that nothing ever came out. I prefer that one. I've put it on his stone."]]],
		"trade": {"weapon_types": ["mace", "staff"], "ids": ["silver_icon", "moonstone"]},
		"trade_line": "People leave things at the shrine, and they ask me to see them put to good use. I think this was left for you.",
		"gift": "bloomcrusher",
		"gift_lines": ["This was the knight's. I set it by his grave, and in the morning it had flowers on it. Growing out of the iron. I swear it.",
			"A thing like that shouldn't lie in the ground. It wants a garden. You have the best one I know."]},

	{"name": "Rusk", "cls": "shadow", "sex": "male", "age": 34, "voice": "rusk", "thrift": 0.6,
		"features": {"hair_style": 5, "hair_color": Color(0.1, 0.09, 0.11), "eye_color": Color(0.5, 0.42, 0.28), "skin": 3, "beard": 4}, "wear": "gravewatch",
		"hello": ["Back door's unlocked. I only looked. You should lock it.",
			"No names. Well. Rusk. But no others."],
		"back": ["Your last one was thin. I noticed at a bad moment. I notice most things at a bad moment.",
			"Evening. Or morning. That last bottle was perfect. I'd say so louder, but I don't do loud."],
		"needs": {
			"owl_eye_drops": "Lamps are for people who want company. Have you got something for the dark?",
			"dreamless_sleep": ["I dream about a door. I'd like a night off from it.",
				"I've gone straight for a week. I can't sleep. It's the quiet. Nobody's looking for me."],
			"quiet_walker": "There are ears out there. I'd like mine to be the only ones that hear me.",
			"ramfoot_tonic": "It's a roof job. Never you mind whose roof. It's a very steep roof.",
			"featherstep": "I may need to leave a tall building without using the stairs.",
			"venomward": "Somebody's put a needle in the lock. Clever. I'd like to be cleverer.",
			"weavers_clarity": "There's a corridor, and it keeps being the same corridor. I need to see the seam in it.",
			"mending_draught": "I went through a window. It was shut. We'll leave it there.",
			"honeythroat_syrup": "I've got a tickle in my throat. In my line of work, that's how people get caught.",
			"settlewell_bitters": "I ate something off a windowsill. That's not a crime. Well. It is. It also wasn't cooked.",
			"candlewatch_tonic": "I've got to watch one house for two nights. Don't ask which. It's not yours. I'd tell you if it was yours.",
			"gentlebeast_drops": "There's a dog. There's always a dog. I like dogs, that's the trouble. I want him asleep and happy."},
		"yes": "I'll be in the corner. You won't see me. That isn't a trick, it's just a dark corner.",
		"wait": "Still here. I've counted your exits. You've got four. The fairy door's a tight squeeze.",
		"bye": "Shame. You never saw me, then. You're good at that already.",
		"up": "You haggle like a fence. I mean that kindly.",
		"down": "No. I know what things cost. It's more or less my whole job.",
		"hand": ["Murky. I can respect murky.",
			"Clean. Good weight. No smell. You'd have done well in my line.",
			"Now that is a professional's bottle. I'd steal that. I'm paying for it, but I'd steal it.",
			"I've been in the Vault. I've seen what kings kept. I'd leave all of it and take this."],
		"thanks": "You never saw me. But if you do, say hello.",
		"story": [
			[["@", "There's a door out there with light under it, and no building round it. I've been three times. It's been closer every time."]],
			[["@", "It was in the alley behind the inn last night. Just standing there, like it was waiting for somebody."],
				[LILY, "Did you knock?"],
				["@", "I'm a thief, Lily. I don't knock."]],
			[["@", "I picked the lock. Best I've ever met. Took me until sunrise. Then it clicked, and I walked away. I've never walked away from an open door in my life."],
				{"ask": [["What did you think was behind it?", "Someone who knew my name. The real one. I didn't want to be told off."],
					["Good. Some doors are bait.", "That's what I keep telling myself. It's what I'd tell somebody else, too."]]}],
			[["@", "I went in. It's a kitchen. Small. A pot on. There's a chair with my coat on it, the one I had when I was six."],
				["@", "Nobody there. But the pot was hot."]],
			[["@", "She was there this time. She said, you took your time. Thirty years I've been opening doors, and it was that one I was looking for."],
				["@", "I've had supper there twice now. She makes me wipe my feet."]]],
		"trade": {"weapon_types": ["dagger", "rapier", "shortsword"], "ids": ["cut_ruby", "cut_emerald", "jewelled_dagger_hilt"]},
		"trade_line": "Coin's a bit warm at the moment. Marked, you might say. This isn't marked. I checked. Would you take it instead?",
		"gift": "widows_kiss",
		"gift_lines": ["The best thing I ever took. I never sold it. I never knew why, until I tried to think who ought to have it.",
			"It's not stolen any more. It's given. That's the first time I've done that. Don't tell anyone. I've a bad name to keep up."]},

	{"name": "Marta Quill", "cls": "water", "sex": "female", "age": 37, "voice": "marta", "thrift": 0.5,
		"features": {"hair_style": 3, "hair_color": Color(0.27, 0.13, 0.1), "eye_color": Color(0.4, 0.3, 0.2), "skin": 1}, "wear": "listener",
		"hello": ["One moment, I'm finishing a sentence. There. Good day!",
			"I'm writing a book on the lands beyond. You may be in it, if you're kind to me."],
		"back": ["Good day! I've described your last potion as brave. It's the kindest word I could find that was still true.",
			"Good day! I've given your last potion a whole paragraph. It would have been a page, but my editor has opinions."],
		"needs": {
			"dreamless_sleep": ["I've been awake for three nights arguing with a chapter. The chapter's winning. Make it stop.",
				"I've started dreaming in footnotes. They have footnotes of their own. I haven't reached the bottom of a page in a week."],
			"owl_eye_drops": "I need to read an inscription in a cave, and the cave eats candles. I don't know how else to put it.",
			"hearthfire_tonic": "I'm off to interview a hermit. He lives in a glacier. On purpose, apparently.",
			"stormglass_draught": "I'm told the lightning in the highlands writes the same word every time. I need to be close enough to read it.",
			"stoneskin_draught": "My next source is a troll. He's very well informed, but he gestures.",
			"weavers_clarity": "The maps disagree, the guides disagree, and I disagree with my own notes. I need to see what's really there.",
			"moonwell_dew": "The last chapter needs a witness, and everyone who saw it is dead. So I need to ask the water.",
			"mending_draught": "It's only a paper cut. It's rather a lot of paper cuts. I fell down the stairs with chapter six.",
			"honeythroat_syrup": "I read the whole of chapter four aloud to the cat. Twice. The cat's fine. I'm not.",
			"settlewell_bitters": "I've had nothing but biscuits and ink since Sunday. The ink was an accident. Both times.",
			"candlewatch_tonic": "My publisher wants it by Friday. It's Thursday. It's been Thursday for some time.",
			"stoutheart_cordial": "I'm to read aloud at the inn tonight, in front of people who can throw things.",
			"rememberwell": "I thought of the perfect last line in the bath, and by the time I'd found a towel, it was gone. I want it back."},
		"yes": "Marvellous. I'll describe your ceiling while I wait. It deserves describing.",
		"wait": "Don't mind me. What's a word for the smell of rain that isn't petrichor? Everyone's used petrichor.",
		"bye": "Ah. Then I shall have to be careful, which makes for a dreadful chapter.",
		"up": "Fine. I shall put it down as research. My publisher will weep.",
		"down": "I'm a writer, Lily. Look at my elbows.",
		"hand": ["I'd call that opalescent. If I were being generous. I am being generous.",
			"Splendid. A good plain sentence of a potion.",
			"Oh, that's lovely. That's the sort of thing one puts at the end of a chapter.",
			"I have no words. Do you know how often that happens to me? I may have to sit down."],
		"thanks": "Is that Wildflower with one L at the end? I want the footnote right.",
		"story": [
			[["@", "Chapter nine is about the singing. Nobody agrees on the tune, so I went to hear it myself. I've decided chapter nine will be short."]],
			[["@", "I found another copy of my book. In a ruin. A hundred years old, with my name on the spine. I haven't written the ending yet, Lily, and it has one."],
				[LILY, "Did you read it?"],
				["@", "I read the first page. It's better than mine. I was furious."]],
			[["@", "I have it here, in my bag. The last chapter's sewn shut. With thread, in my own stitching. I know my own stitching, it's terrible."],
				{"ask": [["Then you sewed it shut for a reason.", "Yes. I'm occasionally quite sensible. It's always a nasty surprise."],
					["Cut it. You'll never sleep otherwise.", "I don't sleep now. That's why I like you, you say the thing."]]}],
			[["@", "I cut one stitch. Only one. It says, dedicated to the apothecary, who told me."],
				[LILY, "Told you what?"],
				["@", "That's where the page stops. What are you going to tell me, Lily?"]],
			[["@", "I've burned the old copy. I'm going to write my own ending, and it can jolly well surprise me."],
				["@", "I've kept the dedication, though. It turned out to be true. You told me to drink something warm and go to bed, and I finished the book in the morning."]]],
		"trade": {"weapon_types": ["wand", "rapier"], "ids": ["wardens_journal", "ancient_tablet", "cut_sapphire"]},
		"trade_line": "I'm between advances. But I've picked up something on my travels, and I only write about them. You might actually use it.",
		"gift": "starfall_wand",
		"gift_lines": ["The first copy arrived this morning, and I sold it for this. A collector. He wept. I may have wept. It was a good trade.",
			"It's a wand that caught a falling star. I looked it up. Every good book should end with somebody being given something."]},

	{"name": "Old Garrick", "cls": "metal", "sex": "male", "age": 76, "voice": "garrick", "thrift": 0.4,
		"features": {"hair_color": Color(0.9, 0.89, 0.87), "eye_color": Color(0.42, 0.52, 0.62), "skin": 2, "beard": 3}, "wear": "outrider",
		"hello": ["Knees first, then the rest of me. There. I'm in.",
			"Forty years I've walked past this plot. Never had a reason to stop till now."],
		"back": ["That last one didn't do much, girl. Nor do I, these days. No harm done.",
			"I took the stairs this morning. The stairs! Two at a time! Well. One at a time. But quick."],
		"needs": {
			"mending_draught": ["It's my hands. Sixty years of stone in them. They want to close, and they won't open after.",
				"I dropped a hammer on my foot. Fifty years I've told lads not to do that. Don't you tell them."],
			"dreamless_sleep": "I hear it creaking, nights. The Wall. My wife says it's me. I'd like a night without either of us.",
			"hearthfire_tonic": "There's a cold gets into a mason and never leaves. I'd like to give it notice.",
			"ramfoot_tonic": "There's one stone up there I set crooked in my first year. I mean to go up and straighten it. Don't tell my wife.",
			"stoneskin_draught": "The boys want me to show them the old high scaffold. I'd like to bounce, if it comes to that.",
			"frostward_cordial": "The top course is all ice this time of year. Mortar won't take. Nor will I.",
			"stormglass_draught": "She talks in a storm. The Wall. I want to stand right up against her and hear what she's saying.",
			"honeythroat_syrup": "It's the dust. It gets in your pipes, and it sets. When I cough, my daughter says she can hear gravel.",
			"settlewell_bitters": "The wife's been trying out a new recipe. It's turnip. It's all turnip, girl, right the way down.",
			"candlewatch_tonic": "There's a grandson coming, any night now. I missed the last two being born, on account of being asleep.",
			"rememberwell": "My wife says I promised her something, and I can't think what. She won't tell me. She's enjoying it."},
		"yes": "Take as long as you like. I'll just lean on this. Is this load-bearing? It is now.",
		"wait": "Don't rush it, girl. Rushed work falls on somebody.",
		"bye": "Right you are. I'll go home the way I came, then. Slower.",
		"up": "Aye, all right. You can't take it with you. I've checked, there's no pockets.",
		"down": "Can't stretch to it. I'm on a mason's pension, and that's mostly gravel.",
		"hand": ["Bit of silt in the bottom. I've had well water like that. It never killed me.",
			"That'll do me. That'll do me very well.",
			"That's true work, that is. Plumb and level. You could build on that.",
			"Sixty years I've been trying to make one thing that good. And you've gone and done it before supper."],
		"thanks": "Mind yourself, girl. And mind that back step, it wants repointing.",
		"story": [
			[["@", "They'll tell you the Wall keeps things out. I've laid stone on it. All the good mortar's on our side, girl. Think about that."]],
			[["@", "There's a mark on every block. Mason's mark, so they know who to pay. There's one mark up there nobody's got. Hundreds of blocks. Nobody ever claimed the money."],
				[LILY, "What does it look like?"],
				["@", "Like a hand. Only the fingers are wrong."]],
			[["@", "I put my hand on it. Daft old man. And the block was warm. And I'll tell you what, girl, it pushed back."],
				{"ask": [["Maybe it wanted to know somebody was there.", "That's what I thought. I gave it a pat. I felt better for it. I think it did too."],
					["Garrick, please don't touch it again.", "You sound like my wife. She's usually right as well."]]}],
			[["@", "I asked it whose side it's on. Just out loud, up there, with the wind blowing. And the whole course settled. A finger's width. You'd have felt it in here."],
				[LILY, "I did. All my bottles rang."]],
			[["@", "I've set my last stone. Right up beside that mark. I cut mine next to it, so it's not on its own up there."],
				["@", "It isn't holding anything out, Lily. I think it's leaning on us. I think it's just tired. I know how it feels."]]],
		"trade": {"weapon_types": ["hammer", "shield", "maul"], "ids": ["rough_garnet", "silver_goblet"]},
		"trade_line": "I'm light on coin, but I've a shed full of things people gave me instead of coin. Have a look at this one.",
		"gift": "wallstone_tower_shield",
		"gift_lines": ["I made this. Last thing I'll make. It's cut from the block next to the warm one, and it never quite goes cold.",
			"Stand behind it when you go over there. Then there's a bit of the Wall that's only ever on your side."]},

	{"name": "Isolde Fenn", "cls": "dragon", "sex": "female", "age": 32, "voice": "isolde", "thrift": 0.7,
		"features": {"hair_style": 1, "hair_color": Color(0.13, 0.1, 0.1), "eye_color": Color(0.62, 0.42, 0.18), "skin": 3}, "wear": "bogiron",
		"hello": ["I'm told you're good. I've been told that about a lot of people.",
			"I leave within the hour, so let's skip the weather."],
		"back": ["Your last potion was adequate. I don't pay twice for adequate. Do better.",
			"It worked. I came back. Take that as the compliment it is."],
		"needs": {
			"stoneskin_draught": "I'm going to be hit. I've made my peace with it. I'd like it to hurt less.",
			"mending_draught": ["I need something for a wound. No, not this one, that's old. The other one.",
				"It's a splinter. Stop looking at me like that. It's a splinter from a siege engine."],
			"hearthfire_tonic": "I've come off the ice, and I can't get warm. Three blankets. Still can't.",
			"venomward": "I've been stung twice. They say the third is the one you remember. Briefly.",
			"emberblood": "The ground smokes where I'm headed. My last boots are still there.",
			"featherstep": "The tower has no stairs. That's rather the point of the tower. I plan to leave by the window.",
			"drakeheart_elixir": "It's as big as the inn. I said I'd do it. I said it in front of people.",
			"settlewell_bitters": "Never eat anything that's still looking at you. I was told that. I thought it was a figure of speech.",
			"candlewatch_tonic": "It only moves when you blink. I intend not to blink until Thursday.",
			"stoutheart_cordial": "My mother is visiting. I've fought things with nine heads. I'd like something for courage.",
			"gentlebeast_drops": "My horse has decided that she's afraid of hats. I work with a great many people who wear hats."},
		"yes": "Good. I'll wait. I'm not good at it, so be quick.",
		"wait": "Is it always this quiet in here? It's not a complaint. I'd forgotten.",
		"bye": "Then you've saved us both some time. I respect that.",
		"up": "Done. I don't haggle over things that go in my mouth.",
		"down": "No. I've bled for that number.",
		"hand": ["I've seen puddles with more conviction. It'll have to do.",
			"Good. It does what it says. Most people don't.",
			"This is better than the Vault's. Don't tell them. They'd want to know why, and then you'd have clerks.",
			"I don't often stop. Give me a moment. I'd like to look at it."],
		"thanks": "Good. I'll come back, then.",
		"story": [
			[["@", "I hunt for the Vault. They pay by the relic, and nothing at all by the scar. I've raised it with them."]],
			[["@", "Do you know what they do with the relics? They put them in a drawer. I carried a dead king's crown forty miles on a broken foot, and it's in a drawer."]],
			[["@", "I've been sent for a music box. That's all. It's in a nursery, in a castle, and something is still rocking the cradle."],
				{"ask": [["Then leave it there, Isolde.", "I'm not paid to leave things."],
					["Wind it up before you take it. Just once.", "That's a ridiculous idea. I'll consider it."]]}],
			[["@", "I wound it up. It played, and the cradle slowed down, and it stopped. And something behind me said thank you, very politely."],
				["@", "I put the box back. I told the Vault it was broken. I have never lied to them before. I rather enjoyed it."]],
			[["@", "I've left the Vault. I still go over. But I take things back now. You'd be surprised how many of them only wanted returning."],
				[LILY, "Does it pay?"],
				["@", "Not remotely. I've never slept so well."]]],
		"trade": {"weapon_types": ["greatsword", "halberd", "saber"], "ids": ["gilded_chalice", "gold_ingot"]},
		"trade_line": "The Vault pays late. I don't. This is worth more than your price, and I'm tired of carrying it.",
		"gift": "moonglaive",
		"gift_lines": ["I went to put this one back. The lady it belonged to looked me up and down and told me to keep it for somebody who mends things.",
			"I only break them. So here. I'd say I'll miss it, but I'll be in on Tuesday."]},

	{"name": "Wim Harrow", "cls": "life", "sex": "male", "age": 23, "voice": "wim", "thrift": 0.2,
		"features": {"hair_style": 2, "hair_color": Color(0.86, 0.74, 0.5), "eye_color": Color(0.42, 0.58, 0.72), "skin": 0, "beard": 0}, "wear": "pilgrim",
		"hello": ["Sorry. Is it all right to come in? The door was open. I can go out again.",
			"I practised what to say on the way here, and it's gone."],
		"back": ["Hello. Um. The last one didn't quite work. It's fine! It's probably me. I probably drank it wrong.",
			"Hello. It's me again. It worked. I wanted to come and say so. I practised it, and I got it right that time."],
		"needs": {
			"dreamless_sleep": "I keep dreaming he's knocking, and I can't get the door open. I'd like to sleep through it, just once.",
			"clearwater_antidote": "I drank from a stream. It was a very pretty stream. I don't think it was a very good one.",
			"mending_draught": ["I'd like to have a thing for wounds before I need it, this time.",
				"I shut my hand in the door. Not your door. A different door. Yours is a lovely door."],
			"ramfoot_tonic": "My knees shake on the high path. Could you do something about my knees?",
			"quiet_walker": "I breathe too loudly. Everyone says so. Out there, I think that matters.",
			"emberblood": "He went into the Ashen Reach. So I suppose that's where I'm going.",
			"weavers_clarity": "I keep seeing him. On ridges, a long way off, waving. I need to know which one's really him.",
			"honeythroat_syrup": "I've lost my voice. I know. I know nobody could tell.",
			"settlewell_bitters": "I get butterflies. Not the nice sort. It's more like bats.",
			"stoutheart_cordial": "I'd like to ask for my wages. I've written it down. I just can't seem to say it while he's looking at me.",
			"gentlebeast_drops": "There's a cat in my bed. She isn't mine. She hisses if I try to get in, so I've been sleeping on the floor."},
		"yes": "Thank you. I'll stand here. Is here all right? I'll stand here.",
		"wait": "I'm all right. I like the sound it makes. The bubbling. It's friendly.",
		"bye": "No, that's fine. I should have asked better. Sorry. Thank you. Sorry.",
		"up": "Yes. Of course. I'd have said yes to double. I shouldn't have told you that.",
		"down": "I'm so sorry. That's all of it. I can show you my pockets.",
		"hand": ["It's got a sort of fog in it. I like fog. Thank you.",
			"Thank you. I feel a bit braver. Is that the potion, or is that just you?",
			"Did you make this for me? Just for me? It's the nicest thing I've ever held.",
			"I don't think I'm important enough for this one. No. No, all right. I'm going to try to be."],
		"thanks": "Goodbye. I'll shut the door quietly. I'm good at that.",
		"story": [
			[["@", "My brother went through the third shaft in autumn. They've stopped saying when he'll be back. So I thought I'd go and ask him."]],
			[["@", "I got as far as the first ridge. I was sick twice. Then I went a bit further, just to be away from the sick."],
				[LILY, "That's how everybody does it, Wim."],
				["@", "Is it? Nobody ever says."]],
			[["@", "I found his scarf. Tied on a branch, the way he used to mark the path for me when I was little. There's another one after it. I can see it from the first."],
				{"ask": [["He knew you'd come looking.", "He always did say I was braver than I looked. I thought he was being kind."],
					["Be careful. Anyone can tie a scarf.", "I know. But nobody else does that knot. He never learned to do it right."]]}],
			[["@", "I found him, Lily. He's alive. He's hurt his leg, and he's got a beard, and he shouted at me for coming. I've never been so happy to be shouted at."],
				["@", "I've got to carry him. I've never carried anything. I'm going to carry him."]],
			[["@", "We're home. It took nine days. He says I talked the whole way. He says I was funny."],
				["@", "They clapped, at the gate. I looked round to see who it was for."]]],
		"trade": {"weapon_types": ["shortsword", "bow", "longsword"], "ids": ["amber_drop", "moonstone"]},
		"trade_line": "I haven't quite got enough. But I found this on the way back, and I'd be so much happier if you had it than if I did.",
		"gift": "argent_oath",
		"gift_lines": ["My brother wants you to have his sword. He says he's staying home now. He says he's got a garden to dig. He's never dug a garden.",
			"It was for whoever got him home, and I said that was you. We argued about it. I won. I never win."]},

	{"name": "Brigid Stone", "cls": "metal", "sex": "female", "age": 41, "voice": "brigid", "thrift": 0.5,
		"features": {"hair_style": 4, "hair_color": Color(0.38, 0.17, 0.09), "eye_color": Color(0.32, 0.5, 0.4), "skin": 4}, "wear": "outrider",
		"hello": ["Hello! Sorry. I work next to a hammer.",
			"My whole crew's outside arguing over who'd come in. I won. Or I lost. Hard to say."],
		"back": ["Right. That last one. I'm not cross. The lads are a bit cross. One of them's a bit green.",
			"That last bottle! I've told everyone! I've told people I don't even like!"],
		"needs": {
			"mending_draught": ["One of the lads dropped a chisel, and one of the lads was under it. Different lad. It's a whole thing.",
				"Three smashed thumbs today. Three. They're all hitting the same nail. I've asked them to take turns."],
			"stoneskin_draught": "We're going under the overhang tomorrow. If it comes down, I'd like it to come off worse.",
			"ramfoot_tonic": "I need steady feet. The rock up there comes away in your hand, and then so do you.",
			"hearthfire_tonic": "It's bitter on the scaffold. I've got a man who's frozen to a bucket. He's all right, he's just attached.",
			"clearwater_antidote": ["The crew's been at the cistern again. I said don't drink from the cistern. I made a sign.",
				"They took the sign down. They needed the wood. And then they had a drink from the cistern, to celebrate."],
			"featherstep": "We've run out of rope, and we've not run out of cliff. You see my problem.",
			"stormglass_draught": "Lightning's hit the crane three times. The same spot. I think it's got a grudge.",
			"honeythroat_syrup": "I've lost my voice. This is me with it lost. The lads say it's been lovely and peaceful.",
			"settlewell_bitters": "It was my turn to cook. I'd rather not say how many are down. It's all of them.",
			"candlewatch_tonic": "We're setting mortar right through the night, and if one of them nods off in it, he'll be a feature.",
			"gentlebeast_drops": "There's a mountain goat living on my scaffold. She's eaten two hats and a set of plans. I'm not angry. I just want a word."},
		"yes": "Lovely. I'll wait here. I'll try and do it quietly. This is quiet. For me.",
		"wait": "No rush! If you hear shouting outside, that's just them being friendly.",
		"bye": "Ah well! Worth a knock. I'll tell them to be careful. They'll laugh.",
		"up": "Go on, then! It's the crew's money. They'll only spend it on pies.",
		"down": "Can't do it, love! There's nine of us, and we eat like eighteen.",
		"hand": ["Bit lumpy! So's the porridge. They'll never know.",
			"Lovely. If you ever need something hit, you call on me.",
			"Ooh, that's tidy. That's a proper tidy bit of work. I like a clean joint, and that's a clean joint.",
			"I've gone quiet. Do you hear that? That's me, being quiet. That's what that bottle's done."],
		"thanks": "Right! Back to it! Mind the door, I shut things hard!",
		"story": [
			[["@", "We're roping a stair down past the second ledge. Every morning there's one more step than we cut. Nobody's owning up."]],
			[["@", "I sat up all night with a lamp to catch them at it. I nodded off for a minute. Three more steps, and somebody'd put a blanket on me."]],
			[["@", "They're good steps, Lily. They're better than ours. Whoever it is, they've been cutting stone a lot longer than I have. And they're cutting upwards."],
				{"ask": [["Up? So they're coming to meet you.", "That's what gave me the shivers! In a nice way. Mostly in a nice way."],
					["Leave them some supper. See who eats it.", "Now that's thinking! Nobody can resist a pie."]]}],
			[["@", "They ate the pie. They left the dish washed, and a drawing. It's our stair and theirs, meeting in the middle. And two little people shaking hands."],
				[LILY, "How many fingers?"],
				["@", "I'm not going to tell you, and I'm not going to think about it."]],
			[["@", "We broke through this morning. I put my hand in the gap, and somebody took it. Big hand. Very careful. Shook it once, and let go."],
				["@", "By the time we'd got the gap wide enough, they'd gone. But that's the best stair on the whole cliff now, and half of it's theirs. I've put a bench on it."]]],
		"trade": {"weapon_types": ["maul", "hammer", "axe", "greataxe"], "ids": ["silver_ingot", "rough_garnet"]},
		"trade_line": "The crew's skint till Friday. But we do find things in the rock. Would you take this? It's cleaned up lovely.",
		"gift": "stormcaller_maul",
		"gift_lines": ["This was on the bottom step this morning, with a bow on it. A bow! Made of wire! The lads all agreed it's for you.",
			"They saw you light up the window every night, I think. Whoever they are. They like your shop. I told you it was good news travels!"]},
]

## Said by whoever comes with a need of no words of their own (guests from
## other stories): every recipe has one.
const NEED := {
	"dreamless_sleep": "I haven't slept since the last trip. Not properly. Have you got something for that?",
	"mending_draught": "Something got its teeth in me and it won't close. Have you anything for that?",
	"clearwater_antidote": "The water where I'm going is green. All of it. And I'll have to drink it.",
	"hearthfire_tonic": "I've come off the ice, and I can't get warm. Three blankets. Still can't.",
	"ramfoot_tonic": "I need steady feet. The rock up there comes away in your hand.",
	"owl_eye_drops": "I have to see in the dark. Properly, I mean. Not just shapes.",
	"frostward_cordial": "I'm bound for the snow, and I'd like to come back with everything I took.",
	"stoneskin_draught": "I'm going to get hit. I've made my peace with it. I'd like it to hurt less.",
	"venomward": "There are nests of stingers, and the only path goes through the middle.",
	"quiet_walker": "I need to walk past something that's asleep. It's a very light sleeper.",
	"featherstep": "It's a long way down, and I'd like to take my time about it.",
	"emberblood": "The ground smokes where I'm headed. My last boots are still there.",
	"stormglass_draught": "There's a storm on the pass, and it knows my face.",
	"weavers_clarity": "The paths out there lie to you. I need to see which one is true.",
	"drakeheart_elixir": "I've found the drake. Now I have to stand in front of it.",
	"honeythroat_syrup": "It's this cough. It's had me up three nights. Have you anything for it?",
	"settlewell_bitters": "Something I ate has fallen out with me. Can you make the peace?",
	"candlewatch_tonic": "I need to stay awake tonight. All of tonight.",
	"stoutheart_cordial": "There's something I have to say to somebody, and I keep not saying it.",
	"gentlebeast_drops": "It's for an animal. It's frightened, and I'd like it not to be.",
	"rememberwell": "There's something I've forgotten, and I know that it mattered.",
	"moonwell_dew": "They say you can brew what the Moonwell gives. I didn't believe it. I'd like to.",
}

## The same for the rest of a guest's words, where they bring none.
const GUEST := {
	"yes": "Thank you. I'll wait here.",
	"wait": "Take your time. I'd rather it was right.",
	"bye": "Ah. Well. I'll manage. People do.",
	"up": "That's a good deal of money. All right. It's my neck, after all.",
	"down": "I haven't got it, I'm afraid. That's all there is.",
	"thanks": "Thank you. I'll tell people where I got it.",
	"hand": ["It looks a little cloudy. Is it meant to?", "That's just what I needed.", "I've never seen one so clear.",
		"I don't know what to say. It's the most beautiful thing I've ever been told to drink."],
}

## What Lily says. Spoken in her own voice.
const SAYS := {
	"welcome": ["Come in, come in. Mind the step.", "Hello there. Sit anywhere that isn't a plant.", "Welcome to Moss and Wildflower."],
	"welcome_back": ["Oh, it's you! Come in.", "Back in one piece. I like that in a customer.", "I was hoping you'd stop by."],
	"brew": ["I can make that. Give me a few minutes.", "I'll brew it for you now.", "Yes. Let me get the pot hot."],
	"shelf": ["You're in luck. I've one on the shelf.", "I made one this morning. Here."],
	"more": ["It's a fiddly one to make. Could you go a little higher?"],
	"tale": ["So, what's the news from over there?"],
	"no": ["I can't help you today. I'm sorry."],
	"take_goods": ["That's a fair trade. More than fair.", "It's beautiful. I'll take good care of it."],
	"take_gold": ["Coin's fine, thank you. You keep that."],
	"gift": ["I don't know what to say. Thank you."],
	# at the bench
	"start": ["Right. Let's see what we've got.", "Clean hands. Clear head. Off we go.", "Hello, pot."],
	"grind": ["Nice and even.", "Round and round. Don't rush it."],
	"add": ["In you go.", "One at a time, now."],
	"simmer": ["Not too hot. Not too cold.", "Come on, little fire."],
	"stir": ["Follow the light.", "There. It's waking up."],
	"pour": ["Steady. Steady."],
	"cloudy": ["Oh dear. Well. It's a potion, technically.", "I've made better soup."],
	"fine": ["That'll do nicely.", "Good. That's a good one."],
	"flawless": ["Oh, look at you.", "Now that is a potion."],
	"masterwork": ["I did that. I actually did that.", "Listen. It's humming."],
	"level": ["I'm getting better at this.", "My hands knew what to do before I did."],
	"low": ["I'm out of something. Time for a walk in the garden."],
	"morning": ["Good morning, house."],
	# the day's coming and going
	"rush": ["Goodness. All right. One at a time, everybody.", "Oh, it's one of those days. Come in, come in, there's room.",
		"Everyone at once, is it? I'd better get the big pot hot."],
	"lull": ["Well. That's gone quiet.", "Quiet out there. I could get a few ahead while it lasts."],
}


static func find(who: String) -> Dictionary:
	for p: Dictionary in PEOPLE:
		if p.name == who:
			return p
	return {}


## Every way this person has of needing that potion.
static func problems(p: Dictionary, recipe: String) -> Array:
	var said: Variant = (p.get("needs", {}) as Dictionary).get(recipe, NEED[recipe])
	return said if said is Array else [said]


## The voice bank's name for one of this shop's people, or "".
static func voice_of(who: String) -> String:
	if who == LILY:
		return LILY_VOICE
	return String(find(who).get("voice", ""))


## Every line one customer can say (and what Lily answers in their story):
## [voice, words]. Works for guests too: words they don't bring come from
## GUEST and NEED, so those are listed in the guest's own voice.
static func lines_of(p: Dictionary) -> Array:
	var out := []
	var v := String(p.get("voice", ""))
	for k: String in ["hello", "back", "hand", "gift_lines"]:
		for s: String in p.get(k, GUEST.get(k, [])):
			out.append([v, s])
	for k: String in ["yes", "wait", "bye", "up", "down", "thanks", "trade_line"]:
		var w := String(p.get(k, GUEST.get(k, "")))
		if w != "":
			out.append([v, w])
	var needs: Dictionary = p.get("needs", {})
	for id: String in (NEED if needs.is_empty() else needs):
		for s: String in problems(p, id):
			out.append([v, s])
	for scene: Array in p.get("story", []):
		for l: Variant in scene:
			if l is Dictionary:
				for a: Array in l.ask:
					out.append([LILY_VOICE, a[0]])
					out.append([v, a[1]])
			else:
				out.append([v if l[0] == "@" else LILY_VOICE, l[1]])
	return out


## Every spoken line in the shop: [voice, words].
static func all_lines() -> Array:
	var out := []
	for p: Dictionary in PEOPLE:
		out.append_array(lines_of(p))
	for list: Array in SAYS.values():
		for s: String in list:
			out.append([LILY_VOICE, s])
	return out
