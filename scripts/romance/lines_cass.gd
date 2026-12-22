extends RefCounted
## Cassian Wick, 29, who used to carry a lantern for Vesper. Wick, the boy in
## the first chapter, was his little brother. Comes over the garden wall after
## dark and makes jokes so that nobody asks him anything. Later on he uses the
## front door. How scenes are written: see the top of romance.gd.

const SCENES := [
	{"id": "cass_1", "stage": 1, "at": "garden", "hours": [20, 25.5], "title": "Someone on the wall",
	"do": [
		["", "There's a man leaning on your garden wall, from the wrong side of it. He's reading your plant labels by moonlight."],
		["cass", "You've spelled comfrey correctly. I want you to know how rare that is. I've been over a lot of garden walls."],
		{"ask": ["cass", "Please don't scream. I've got a headache, and you've got neighbours."], "picks": [
			["Get off my wall.", {"f": 3}, [["", "He gets off your wall. He stays on the inside of it, which isn't what you meant."], ["cass", "I follow instructions beautifully. It's gotten me into all sorts of trouble."]]],
			["We're closed. The shop has a door. It's on the front.", {"f": 3}, [["cass", "I've heard good things about doors. I'm working up to one."]]],
			["Do you often read in strangers' gardens, or am I special?", {"f": 3, "love": 1}, [["cass", "Oh, dear. She's funny.", "surprised"], ["cass", "I was hoping you'd be dull. It would have been so much simpler.", "fun"]]],
		]},
		["", "In the light from your kitchen door he's younger than his voice, and pale as paper. He doesn't look as though he has slept since harvest."],
		["cass", "I want something that will give me one night with nothing in it. No people, no weather. I don't mind what it tastes like."],
		{"ask": ["", "It's a common enough thing to ask for. It isn't a common way to ask."], "picks": [
			["What will be in it if I don't?", {"f": 4}, [["", "He looks at the label again, though he's already read it."], ["cass", "My brother, mostly. He never could be quiet.", "sorrow"]]],
			["I'll make you one. You'll have to come back for it.", {"f": 4}, [["cass", "Now that's a sales technique.", "fun"]]],
		]},
		["cass", "Cass. That's all of it you need. You're Lily, it's on your watering can.", "fun"],
		["", "He's over the wall again before you can ask about the rest. Where he was leaning there's a patch of frost on the stone, the shape of something square."],
	]},
	{"id": "cass_2", "stage": 2, "at": "garden", "hours": [20, 25.5], "title": "There was always a cart",
	"note": "No name on this one. It says: Your moonbells are out and nobody is looking at them. I could look at them. After dark. I'll bring my own wall.",
	"do": [
		["cass", "I slept. Four hours, like a dead thing. It was marvellous. I'd like to write to somebody about it."],
		["cass", "I'm told my handwriting's lovely, and that I've nothing to say. My brother was the other way about."],
		{"ask": ["", "He's brought a pear. He cuts it in half, and gives you the half without the bruise, and doesn't mention it."], "picks": [
			["Tell me about him.", {"f": 4}, []],
			["You talk about him as if he's just gone out.", {"f": 4}, [["cass", "He has. He's always just gone out. That's the trouble with it.", "sorrow"]]],
		]},
		["cass", "He wrote poems. They were dreadful. I say it with love. He'd fall for a girl, or a nun, or a particularly good horse, and out would come the poem."],
		["cass", "And there was always a cart in it. I never found out why. We never had a cart.", "fun"],
		["", "He puts his head back and says it to the sky, quite softly, in somebody else's voice."],
		["cass", "The Wall is tall, the night is long. I'd fetch you home in my good cart. And if the wheel should come off wrong, I'd carry you. I've got the heart.", "soft"],
		["", "One of the moonbells shuts. Another opens."],
		{"ask": ["cass", "You see? Dreadful."], "picks": [
			["It's a terrible poem. I'd have married him.", {"f": 5}, [["cass", "Everybody said that. Nobody ever did. He was nineteen, he was working up to it.", "soft"]]],
			["It's not dreadful at all.", {"f": 4}, [["", "He doesn't answer. He eats the bruised half of the pear with great attention."]]],
			["And what do you write, Cass?", {"f": 4, "love": 1}, [["cass", "Labels, lately. In my head. There's one that says, woman with a pear, handle with care.", "fun"], ["cass", "I'll stop talking now.", "surprised"]]],
		]},
		["cass", "You haven't asked what I do. Most people get to it by the second pear."],
		["cass", "I'd rather you didn't yet. I'm having such a nice time being nobody.", "soft"],
	]},
	{"id": "cass_3", "stage": 4, "at": "garden", "hours": [20, 25.5], "title": "The lantern",
	"note": "There is something I should have told you two pears ago. After dark, if you'll have me. You may not. C.",
	"do": [
		["", "He's standing in the middle of the garden, well away from the plants. There's a lantern on the grass at his feet. It doesn't flicker."],
		["cass", "I thought you should see it before I said anything clever."],
		["", "Iron and clear glass, four long panes. You know what it is. You've carried one of these home yourself, from a camp with three bedrolls."],
		["cass", "I was one of hers. Two years. I walked behind a woman with a lamp, because she'd lost her brother, and she thought she could mend it, and I thought that was the finest thing I'd ever heard.", "sorrow"],
		["cass", "And I wrote home about it. In my lovely handwriting. I said, you should see it out here. You should see the light.", "sorrow"],
		["cass", "So he came to see the light.", "sorrow"],
		["", "Wick. You brought back his journal. Day five was the last page."],
		["cass", "It's our surname. He was called Robin. He said Robin sounded like somebody who'd be good.", "sorrow"],
		{"ask": ["cass", "You can shout. I'd sort of hoped you would."], "picks": [
			["Get out of my garden.", {"f": 0, "flag": "cass_sent"}, [["", "He nods, as if you'd passed him the salt. He picks up the lantern and gets as far as the wall."], ["cass", "I'd like to say, for what it's worth, that nobody's ever given me a pear back. That's all."],
				["", "He sits down on the other side of the wall. You can hear him not leaving. After a while you talk to him through the stones, because somebody has to."], ["cass", "She told me about him herself. She walked two days to do it. She doesn't lie. It's the worst thing about her.", "sorrow"]]],
			["Did you take his spark?", {"f": 4}, [["cass", "No. I was forty miles off, being inspired. She told me herself. She walked two days to do it. She doesn't lie. It's the worst thing about her.", "sorrow"]]],
			["Tell me all of it. I'll put the kettle on.", {"f": 6}, [["cass", "You'll... right. Yes. Milk, please.", "surprised"], ["cass", "She told me herself. She walked two days to do it. She doesn't lie. It's the worst thing about her.", "sorrow"]]],
		]},
		["cass", "There's somebody in this one. I took one spark, in two years. An old man, by the Mirefen. He asked me to. He was glad to go. I've told myself that every night since, and every night it's less true."],
		["cass", "I walked off that same hour. I couldn't leave the lantern there, with him in it. And I don't know how to let him out. So I carry him about. We go and look at gardens.", "sorrow"],
		{"ask": ["cass", "So. That's who has been on your wall."], "picks": [
			["You came back and told me. That counts.", {"f": 5}, [["cass", "Does it? I'd stopped keeping score. It was getting embarrassing.", "soft"]]],
			["I don't know what I think yet. Come tomorrow anyway.", {"f": 5}, [["cass", "Tomorrow.", "surprised"], ["cass", "That's a very big word to say to a person over a wall.", "soft"]]],
			["Give me your hand. You're freezing.", {"f": 5, "love": 1}, [["", "It's like holding snow. It takes a long time to warm. Neither of you says you can stop now."]]],
		]},
	]},
	{"id": "cass_4", "stage": 5, "at": "shrine", "hours": [8, 19], "title": "The poem that was owed",
	"note": "I'm going to do something in broad daylight, and I'd like a witness. The Shrine. If I'm not there, look behind a tree. C.",
	"do": [
		["", "Cass is behind a tree. In daylight he looks like a page somebody has rubbed out."],
		["cass", "I found it in the lining of his coat. He'd finished it. He just hadn't given it to her. He'd put her name on the front, and then he'd put it on again, neater.", "sorrow"],
		["cass", "It's twenty steps. I counted them. I've counted them eleven times."],
		{"ask": ["cass", "What if she knows my face?"], "picks": [
			["Then she'll see Wick in it.", {"f": 5}, [["cass", "That's either the kindest thing anyone's ever said to me, or the most frightening.", "soft"]]],
			["I'll walk you. Twenty steps.", {"f": 5, "love": 1}, [["", "He takes your arm as if it were a banister."]]],
			["You could just throw it and run.", {"f": 4}, [["cass", "I did consider the wind direction.", "fun"]]],
		]},
		["", "Twenty steps."],
		["cass", "You don't know me. You knew my brother. He owed you this."],
		["", "Maren reads it. She reads it all the way down, and then she goes back to the top."],
		["maren", "There's a cart in it."],
		["cass", "There's always a cart.", "sorrow"],
		["maren", "It's terrible."],
		["cass", "Yes."],
		["maren", "I'm going to keep it for the rest of my life."],
		["", "She looks at his face for a while. She looks at the lantern under his coat, which he thought was hidden. She doesn't call anybody."],
		["maren", "Tell me something he did that was stupid."],
		["cass", "How long have you got?", "soft"],
		{"close": true},
		["", "They sit down on the edge of the fountain. It gets dark, and they're still at it. You bring them soup."],
	]},
	{"id": "cass_5", "stage": 7, "at": "shop", "hours": [16, 22], "title": "The front door",
	"do": [
		["", "There's a knock. A proper one, on the front door. You didn't know he knew where it was."],
		["cass", "I used the front door. I want that noted."],
		["", "He's got a clean collar on, and a pear in each hand. He looks extremely ill at ease."],
		{"if": "before:8", "then": [
			["cass", "First, the part that isn't nice. They're coming, hers. For the Shrine, when it goes dark. Not her idea of a massacre, but she's never been good at noticing who's standing behind her. I've told the Captain. He wrote it down, and then he looked at me for a good long time."],
			["cass", "Bolt your shutters. There. That's the part I came to say. Now there's the part I walked round the block four times about."],
		], "else": [
			["cass", "I had a reason for coming. I've been round the block four times with it, and it's got heavier."],
		]},
		{"if": "flirted", "then": [
			["cass", "You're going to have to be patient, I've only ever done this ironically.", "fun"],
			["cass", "I used to come over that wall because it was the one place no one was looking for me. And then it was the one place someone was. You leave a lamp on. I don't think you know you do it.", "soft"],
			["cass", "I'm not a good bargain, Lily. I'm hardly even a bargain. But I'd like to come in at the front from now on, and I'd like it to be you that I'm coming in to.", "soft"],
			{"ask": ["cass", "That's it. That's the whole of it. I didn't even put a joke at the end."], "picks": [
				["The door's open, Cass. It's been open for a while.", {"f": 6, "commit": true}, [{"kiss": "He laughs, once, as if it had been knocked out of him. He doesn't know what to do with the pears. In the end he kisses you with one in each hand, held out to the sides like a man on a rope."},
					["cass", "I'd like that noted as well.", "joy"]]],
				["You're my friend. I'd hate to lose the pears.", {"f": 2, "flag": "cass_friend"}, [["cass", "Ah. No. Quite right. I'd have advised you the same.", "sorrow"], ["cass", "Friend's a very good word, you know. I didn't have one of those either. Here, have the one without the bruise.", "soft"]]],
				["I need some time, Cass.", {"f": 1, "flag": "cass_later"}, [["cass", "Have all of mine. I'm awake most of it.", "soft"]]],
			]},
		], "else": [
			["cass", "I wanted to say thank you. I've been practising, and it keeps coming out as a remark. You let me sit on your wall. I'd got to a point where I wasn't sure I was going to keep sitting on anything.", "soft"],
			{"ask": ["cass", "So thank you. There. No remark."], "picks": [
				["Come in. I'm making supper.", {"f": 5}, [["cass", "Through the front?", "surprised"], ["cass", "I could get used to this. The hinges are lovely.", "joy"]]],
				["I'm glad you kept sitting, Cass.", {"f": 5}, [["cass", "So am I. It comes and goes. But so am I.", "soft"]]],
			]},
		]},
	]},
	{"id": "cass_6", "stage": 8, "at": "shop", "hours": [8, 21], "title": "Four panes",
	"do": [
		["", "Two people come in at once. One of them is Cass. The other is Warden Hask, who has him by the collar."],
		["hask", "Says he knows you. Found him on the Shrine steps with one of those lamps. I was all set to put him through a shaft and lose the key."],
		["cass", "In fairness, it does look bad.", "fun"],
		["hask", "He stood in front of Maren when they came. I'll say that. Had no weapon. Stood there with his arms out like a washing line. And then he goes and does the other thing."],
		["", "He puts it on your counter. A lantern. There's no glass in it. It isn't cold."],
		["cass", "The shard was dark. I thought, they're thirsty for light in there, and I've got one. So I broke the panes. That's all you have to do. Two years, and all you ever have to do is break it.", "soft"],
		["cass", "He went straight in. The old man. The shard gave a sort of blink. I don't say I lit it. I'm just saying he was first.", "soft"],
		["hask", "Town's not happy. They want him gone. I need somebody respectable to say he's all right. You're the most respectable person I could find who was awake."],
		{"ask": ["", "They both look at you. Only one of them is pretending not to mind what you say."], "picks": [
			["He's all right. He's with me.", {"f": 6}, [["hask", "Good enough. I'll put it in the ledger. In ink."], ["cass", "She said with me. You heard that. There were witnesses.", "joy"]]],
			["He's a nuisance, and he stays.", {"f": 6}, [["hask", "That's what I'd have said about me."], ["cass", "I'd like that on my gravestone. Not soon.", "fun"]]],
		]},
		["", "Hask goes. Cass looks at his own hands, back and front."],
		["cass", "They're warm. Look at that. I'd forgotten which way round it went.", "surprised"],
		{"if": "partner", "then": [
			["cass", "I love you, you know. I've been trying to find a light way to put it. There isn't one. It's just very heavy, and I'm very fond of carrying it.", "soft"],
			{"ask": ["", "He looks terrified. It suits him better than the jokes."], "picks": [
				["I love you too. Sit down before you fall down.", {"f": 6}, [{"kiss": "He doesn't sit down. He puts two warm hands on either side of your face, as though he'd only just been given them, and this was what they were for."}]],
				["I love you. Your hands are warm.", {"f": 6}, [["cass", "Keep them. I've got two.", "joy"]]],
			]},
		]},
		{"set": "cass_lantern_out"},
	]},
	{"id": "cass_7", "stage": 10, "until": 11, "at": "garden", "hours": [19, 25.5], "title": "It's got a cart in it",
	"note": "The wall, tonight. For old times' sake. I'll be the one on it. C.",
	"do": [
		["", "He's on the wall, just where you first saw him. He's got ink on his nose."],
		["cass", "You're going up to the Beacon. She'll be there. And he'll be there, in with the rest of them. My brother. You might be the last person who's ever in a room with him.", "sorrow"],
		["cass", "I thought about asking you to say something. And I couldn't think of a thing that he didn't know. That's not nothing, is it?", "soft"],
		["cass", "So I wrote you something instead. I've never written one before. I want you to brace yourself.", "fun"],
		["", "He doesn't look at the paper. He looks at you."],
		["cass", "I never owned a cart, it's true. The road is dark, the Wall is tall. But if you're late, I'll come for you, and bring a lamp, and mind the wall.", "soft"],
		["cass", "I rhymed wall with wall. He'd be so proud.", "joy"],
		{"give": "cart_poem"},
		{"ask": ["cass", "It's got a cart in it. Technically."], "picks": [
			["It's terrible. I'm going to keep it for the rest of my life.", {"f": 6}, [["", "He turns his face away and studies the moonbells hard for a minute."], ["cass", "Hay fever.", "soft"]]],
			["I'll tell him you found the cart.", {"f": 6}, [["cass", "Yes. Tell him that.", "sorrow"], ["cass", "Tell him it was in the last place I looked.", "soft"]]],
		]},
		{"if": "partner", "then": [
			{"close": true},
			["cass", "I'm not going to tell you to be careful. You wouldn't be, and then we'd both know I'd said it. Just come in by the front. That's all. I'll be listening for the door.", "soft"],
			["", "He stays. There isn't a joke in him till morning. It's the nicest he's ever been, and you tell him so, and he says not to spread it about."],
		]},
	]},
	{"id": "cass_8", "stage": 11, "at": "shop", "hours": [8, 21], "title": "Lovely handwriting",
	"do": [
		["", "Cass is behind your counter with a pen and forty little cards. He's been relabelling the shelves. It's beautiful work. The one on the cat's chair says, do not open."],
		{"if": "ending:dawn", "then": [
			["cass", "I walked up to see it. The Beacon. You can stand quite close. It's all of them, all together, going like a bonfire. And I said, Robin, you idiot, you wanted to see the light.", "soft"],
			["cass", "I got quite warm.", "soft"],
		]},
		{"if": "ending:warden", "then": [
			["cass", "Someone left a lantern on your wall, the night you came home. I don't know who. No note. It was his. I broke the glass, and he went twice round the moonbells, and off. He never could go straight anywhere.", "soft"],
			["cass", "And you gave yours up, so that all of that could stop. I haven't got a remark for that. I've looked.", "soft"],
		]},
		{"if": "ending:home", "then": [
			["cass", "So they're all in there now, everyone she ever carried, keeping it warm. My little brother is a hearth. He'll be unbearable about it.", "joy"],
			["cass", "I go and lean on the Wall sometimes. I read him the new ones. It rumbles. I think that's applause.", "soft"],
		]},
		["cass", "Maren had it framed, you know. The poem. It hangs in the Shrine, where everybody can see how bad it is.", "fun"],
		{"if": "partner", "then": [
			["cass", "I've done all your labels. I've done the shelves, and the drawers. I did the watering can. There's just the one left. I didn't like to put it up without asking.", "soft"],
			["", "It's for the front door. It has your name on it, and under that, a little smaller, in very lovely handwriting, his."],
			{"ask": ["cass", "It comes off with warm water. If you'd rather."], "picks": [
				["Put it up. Put it up straight.", {"f": 8, "flag": "cass_home"}, [["", "He puts it up straight. He stands back, and looks at it, and comes in at the front door, and goes out, and comes in at it again."], {"kiss": "The third time, you're standing in the doorway, so he has to stop and kiss you to get past. He doesn't seem to mind the delay."}]],
				["You've spelled it correctly. I want you to know how rare that is.", {"f": 8, "flag": "cass_home"}, [["cass", "Oh, that's not fair. That's mine.", "joy"], {"kiss": "He comes round the counter for you. He knocks over the ink. There'll be a mark on that floor for as long as there's a floor, and neither of you will ever let anybody clean it."}]],
			]},
		], "else": [
			["cass", "I've taken a room over the scribe's. With a door. I go in and out of it all day. The landlady thinks I'm simple.", "joy"],
			{"ask": ["cass", "I made you a card. It's nothing. It's for the wall outside."], "picks": [
				["What does it say?", {"f": 5}, [["", "It says: This seat is taken. And under that, smaller: Thank you."]]],
			]},
		]},
	]},
]

const CHAT := {
	"early": ["Good evening. I've been guarding your turnips. They were no trouble.",
		"There's a snail on your third step with a very determined face. I've been calling him Captain.",
		"I like it here. Everything in this garden is asleep and nothing's gone wrong."],
	"close": ["I counted your moonbells. There are forty-one. One of them's pretending to be a weed, and I've promised not to tell.",
		"I had a whole day yesterday when I didn't think of a single clever thing to say. It was like a holiday.",
		"Maren taught me to play dice. I've lost my hat, my other hat, and a pear.",
		"You hum when you water things. I don't think it's a tune. I think it's just what you sound like."],
	"love": ["Hello, you. I came in by the front. I may have done it twice.",
		"I've been trying to write something about your eyes. So far I've got, there are two of them. It's a strong start.",
		"I woke up this morning and I wasn't sorry. I lay there and checked. Nothing. I thought you'd like to know.",
		"I told Hask we're courting. He said, stars help her, and he bought me a drink."],
}
const NEWS := {
	3: "That eye. I was on the wall when it opened. I'd like to apologize to your cabbages, I landed on most of them.",
	8: "People cross the street when they see me. It's all right. I'd cross the street too, if I could find a way of not coming with me.",
	11: "I went out at noon. Just stood there. I'd no idea the sun was so forward.",
}
const GIFT := {
	"herb": "Moonbells. You went out in the dark and picked these. You do know I notice things like that. It's practically all I do.",
	"good": "For me? I haven't got anything clever. Thank you. No, wait. No, that's all there is. Thank you.",
	"fine": "How very odd. Nobody's cross with me and I'm being given things.",
	"again": "Two in one day? People will think I've died.",
}
const HOME := ["You're late. I've read the kettle's instructions twice, and it doesn't have any.", "Oh, thank goodness. I'd started being nice to the furniture."]
const BARK := ["Evening.", "I was never here.", "Nice night for a wall."]
const BARK_LOVE := ["Hello, trouble.", "Front door. Did you see? Front door."]
const ORDER := {
	"dreamless_sleep": "One night with nothing in it, please. I'll bring the pillow.",
	"quiet_walker": "I need something to help me go about unnoticed. I know. I know what it looks like. It's a surprise party.",
}
## Across the counter, as Explorers.PEOPLE has it.
const SHOP := {
	"hello": ["Good day. I'm told this is what the front door is for.",
		"Don't mind me. I'm being an ordinary customer. Tell me if I'm doing it wrong."],
	"back": ["The last one was cloudy. I said it was moody, and that we'd get along, and we did.",
		"That last one was so good I've had nothing to complain about for days. It's been dreadful."],
	"yes": "Take your time. I'll be here, reading your labels and disagreeing with them.",
	"wait": "I'm perfectly happy. Your chair's told me two secrets already.",
	"bye": "Quite right. I wouldn't sell me anything, either.",
	"up": "Robbery. In broad daylight, too. I'm impressed.",
	"down": "I left a steady job, you know. It turns out they stop paying you.",
	"hand": ["It's got a little cloud in it. No, leave it. We've a lot in common.", "Perfect. And not a single label spelled wrong. I did look.",
		"You could read by that. I may.", "I had something clever to say, and now I'm just holding this."],
}
const THANKS := "You're very good at this. I don't know if anyone's mentioned it. I'm mentioning it."
const HEARD := "I gather someone's coming in at your front door, these days. No, I'm glad. I am. I'll be out here, being glad, if anybody wants me."
const LATE := [
	["cass", "You've gone a funny colour. Is it the light, or is it me?"],
	["", "You tell him. For once in his life he doesn't interrupt."],
	["cass", "I had about nine remarks ready, for if you ever said that. I can't find a single one of them.", "surprised"],
	{"kiss": "So he kisses you instead. He's very careful about it, like somebody reading aloud in a language he only learned from books. He turns out to have a perfect accent."},
	["cass", "Well. I'm going to have to think of nine more.", "joy"],
]
const PART := [
	["cass", "Ah. No, go on. I've got a very good chair for this.", "sorrow"],
	["cass", "I'll tell you a secret. I always thought it'd be me that spoiled it. This is actually much better. I don't have to be cross with anyone.", "sorrow"],
	["cass", "I'll go out by the front. I think that's right, don't you? You gave me that. I'm keeping it.", "soft"],
]
const EVENINGS := [
	[["", "He reads to you from your own recipe book, in the voice of a man reading a scandalous novel."],
		["cass", "She took the lavender. She took it slowly. And then, reader, she added the frogspawn.", "fun"]],
	[["", "You play cards by candle. He cheats, badly, in your favour, and is shocked when you point it out."],
		["cass", "I've no idea how that queen got into your hand. She must like it there.", "soft"]],
	[["", "He falls asleep halfway through a joke. You sit and wait for the end of it. It's the first time you've seen his face with nobody guarding it."],
		["cass", "And the goose says...", "soft"]],
]
