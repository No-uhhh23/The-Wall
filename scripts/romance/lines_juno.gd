extends RefCounted
## Juno Calder, 28, glassblower. Quick, warm, loud, and careful only with glass.
## Calls Lily "Moss", because it is on the sign. How scenes are written:
## see the top of romance.gd.

const SCENES := [
	{"id": "juno_1", "stage": 0, "at": "shop", "hours": [9, 18], "title": "Forty bottles",
	"do": [
		["", "The door opens by itself. Then a crate comes in, with a pair of boots under it."],
		["juno", "Don't move. Don't breathe. If you breathe, forty bottles breathe with you.", "fun"],
		["", "She lowers it onto the counter an inch at a time, and lets go one finger at a time."],
		["juno", "There. Nobody died. Juno Calder, I blow the glass in this town. And you're the new apothecary who's been selling good medicine in jam jars.", "joy"],
		{"ask": ["juno", "Jam jars. I had to sit down when I heard."], "picks": [
			["They were clean jam jars.", {"f": 3}, [["juno", "She argues! Oh, good. The last one only ever sighed at me.", "joy"]]],
			["Are all forty for me?", {"f": 2}, [["juno", "First forty are free. After that you're a customer, and I get rude.", "fun"]]],
			["You carried that up the hill on your own? Show me those arms.", {"f": 3, "love": 1}, [
				["juno", "Oh. Oh, so it's going to be like that.", "surprised"], ["juno", "Careful. My hands are empty now.", "fun"]]],
		]},
		["juno", "Moss and Wildflower. That's what it says outside, so I'm calling you Moss. You don't get a say. It's on the sign.", "joy"],
		["", "She digs in her apron and brings out one more bottle, small and perfectly clear. It is cold enough to sting your fingers."],
		["juno", "That one's a present. New glass. Quillon sells it to me by the sheet, and I don't ask. Never fogs, never sweats. Put something you like in it.", "joy"],
		{"give": "cold_bottle"},
		["juno", "I'm at the back of the Emberforge most days. Come and watch. Everybody likes the part where it looks like I'm about to get hurt.", "fun"],
	]},
	{"id": "juno_2", "stage": 1, "at": "forge", "hours": [9, 19], "title": "One breath",
	"note": "Moss! I have a spare hour and a hot furnace. Come to the Emberforge. Wear something you don't like.",
	"do": [
		["", "The back of the forge is all orange light. Juno has a rod as long as she is, with a small sun on the end of it."],
		["juno", "Moss! Stand there. No, there. Unless you're fond of being on fire.", "fun"],
		["juno", "Right. You're making a bottle today. Mouth to the pipe, and give it one breath. Slow, like there's someone asleep in it."],
		{"ask": ["juno", "Go on. One breath."], "picks": [
			["Breathe slow and even.", {"f": 3, "act": true}, [["", "The sun swells, and turns, and becomes something you could nearly drink from."],
				["juno", "Look at that! Look at it! You've done this before. No? Then I hate you a little.", "joy"]]],
			["Breathe as hard as I can.", {"f": 3, "act": true}, [["", "The sun becomes a balloon, and then a pancake."],
				["juno", "That's... a plate! You've made a plate. People need plates.", "joy"]]],
			["Only if you hold the other end with me.", {"f": 4, "love": 1}, [["", "She comes round behind you and puts her hands over yours, and turns the rod, and neither of you says anything for a whole bottle."],
				["juno", "Well. That's the straightest one I've made all week.", "soft"]]],
		]},
		["", "It leans a little, whatever it is. She puts it in her own window, in front of all the good ones."],
		["", "Her sleeves are pushed up. The scars go from her wrists to past her elbows, old and shiny, like candle wax."],
		{"ask": ["juno", "You can ask. Everybody wants to, and nobody does."], "picks": [
			["What happened?", {"f": 3}, [["juno", "I was nineteen, and I was stupid, and I was right."]]],
			["Do they hurt?", {"f": 3}, [["juno", "When it snows. And when people are careful with me."]]],
			["I make a good salve. I'll bring you some.", {"f": 4}, [["juno", "Nobody's ever gone straight to the salve before.", "soft"]]],
		]},
		["juno", "My mother had a glasshouse, down in the valley. It burned. I went back in. Not for the money. Not for the cat, the cat was outside, laughing at us.", "soft"],
		["juno", "I went in for this. My mother's blowpipe, and her mother's. It's the only thing I own that's older than I am, and I'd go back in for it tomorrow.", "soft"],
		["juno", "Right! Enough. Out, before I get fond of you. I've windows to do.", "fun"],
	]},
	{"id": "juno_3", "stage": 2, "at": "shop", "hours": [9, 18], "title": "Forty panes",
	"do": [
		["", "Juno unrolls a drawing across your counter and pins it flat with your own jars."],
		["juno", "Forty panes, Moss. Forty! Curved, all the same, in the clear stuff that never fogs. Paid in advance. I've never been paid in advance for anything, I didn't know what to do with my face.", "joy"],
		["", "They're lamp panes. Long and narrow, four to a lantern. You have held one like it, and it was as cold as snow."],
		["juno", "She was ever so polite. Grey cloak. She called me Miss Calder. I've not told anyone up here I'm a Miss Calder."],
		{"ask": ["juno", "It's good work. So why do I feel like I've left something on the stove?"], "picks": [
			["I've held a lantern like that. Three people died beside it.", {"f": 4, "flag": "juno_warned"}, [["", "Juno takes her hand off the drawing."],
				["juno", "Three.", "surprised"], ["juno", "Then I'll tell her the furnace is cracked. It won't be a lie. I'll go and crack it."]]],
			["I don't like it. I can't tell you why.", {"f": 3, "flag": "juno_warned"}, [["juno", "No. Me neither. That's two of us who can't say why, and that's nearly a reason."]]],
			["Do the work, but ask her name.", {"f": 1}, [["juno", "I did ask. She said, it wouldn't help you. Nicely. She said it really nicely."]]],
		]},
		["juno", "You've gone quiet. You know when you go quiet, the whole shop goes quiet with you?", "soft"],
		["juno", "I'll come and see you tomorrow, whatever I do about it. I like it in here. It smells as if somebody thought about it.", "soft"],
	]},
	{"id": "juno_4", "stage": 4, "at": "forge", "hours": [16, 23], "title": "What was in the glass",
	"note": "Moss. Can you come. Not the shop, the forge. I don't want to bring it near your flowers.",
	"do": [
		["", "The furnace is out. You have never seen it out."],
		["juno", "Mind your feet. There's glass all over the floor. I broke it. I broke all of it.", "sorrow"],
		["juno", "I dropped a pane, that's all. It was only an accident. And when it broke, something came out.", "sorrow"],
		["juno", "It was a little light, like a moth. It went round the room and it laughed. It was somebody's laugh. Then it went up through the roof and off toward the Shrine.", "sorrow"],
		["", "Cold glass. The lanterns catch a spark, and a little of it sticks to the pane, the way breath does."],
		["juno", "There are people in it. Bits of people. And I've been buying it by the sheet, and not asking, and blowing it into perfume bottles.", "sorrow"],
		{"ask": ["juno", "I've sold two hundred of them. What do I do?"], "picks": [
			["We get them back. Every one.", {"f": 5}, [["juno", "We. Say that again. Not the rest of it. Just that word.", "soft"]]],
			["You didn't know.", {"f": 3}, [["juno", "I told you I don't ask. The first day, I said it, I was pleased with myself. That's not the same as not knowing.", "sorrow"]]],
			["Come here.", {"f": 5, "love": 1}, [["", "She comes here. She's shaking, and she smells of smoke, and she holds on the way you'd hold a rail."],
				["juno", "Don't let go yet. In a minute. Not yet.", "soft"]]],
		]},
		["juno", "Yours too. The one I gave you. Have you got it?", "sorrow"],
		["", "You put the little clear bottle in her hand. She looks at it for a long time."],
		["juno", "On three. I can't do it by myself. This one's yours."],
		["", "One. Two."],
		{"take": "cold_bottle", "sfx": "glass"},
		["", "It hardly makes a noise. The light that comes out is no bigger than a seed. It goes round your head once, politely, and out through the keyhole."],
		["juno", "One hundred and ninety-nine.", "soft"],
	]},
	{"id": "juno_5", "stage": 6, "at": "lookout", "hours": [16.5, 20.5], "title": "The last bottle",
	"note": "It's done, Moss. All of them. I'm at the Lookout till the sun goes. I don't want to be on my own with it.",
	"do": [
		["", "Juno is at the parapet, at the edge of the world, with an empty crate beside her."],
		["juno", "That's all of them. Two hundred. I did the last one this morning, and it sang. It was a terrible singer, whoever it was.", "soft"],
		["", "Her belt looks wrong. It takes you a moment. The long pipe is gone."],
		["juno", "The man who had the last one didn't want gold. He collects things. He'd seen me use it."],
		{"ask": ["juno", "It was only a pipe, Moss."], "picks": [
			["You went back into a fire for that pipe.", {"f": 5}, [["juno", "I know. I did it again, that's all. It was just a slower fire.", "soft"]]],
			["Your mother would have done the same.", {"f": 4}, [["juno", "My mother would have hit him with it. And then she'd have done the same.", "joy"]]],
			["Give me your hand.", {"f": 4, "love": 1}, [["", "She gives it to you, and turns yours over, and looks at it the way she looks at glass before she decides."]]],
		]},
		{"if": "flirted", "then": [
			["juno", "I've got a question. I've been practising it on the furnace, and it came out better to the furnace.", "fun"],
			["juno", "When I'm working I'm not allowed to think about anything else. That's the rule, or you lose a finger. And lately I think about you. I've still got ten. It's not going to last.", "soft"],
			{"ask": ["juno", "So. Is it only me?"], "picks": [
				["It isn't only you.", {"f": 6, "commit": true}, [{"kiss": "She laughs, out loud, and then she stops laughing, and she kisses you with the whole sky going gold behind her. She tastes of smoke and peppermint."},
					["juno", "I'm going to be unbearable. You know that? I'm going to tell everyone. I'm going to tell the bottles.", "joy"]]],
				["You're the best friend I've got up here. Let me keep that.", {"f": 2, "flag": "juno_friend"}, [["juno", "All right. That hurts a bit. It's allowed to.", "sorrow"],
					["juno", "Best friend's good, though. I've not had one of those since the fire. Budge up.", "soft"]]],
				["Give me a little time.", {"f": 1, "flag": "juno_later"}, [["juno", "Take it. I'm good at waiting for things to cool.", "soft"]]],
			]},
		], "else": [
			["juno", "I've not had a friend since I was nineteen. Not a proper one, who turns up when the furnace is out.", "soft"],
			{"ask": ["juno", "So I've decided it's you. Any objections?"], "picks": [
				["None at all.", {"f": 3}, [["juno", "Good. Then budge up, you're in the best bit of the sunset.", "joy"]]],
				["What does it involve?", {"f": 3}, [["juno", "Mostly carrying crates.", "fun"]]],
			]},
		]},
	]},
	{"id": "juno_6", "stage": 8, "at": "shop", "hours": [8, 20], "title": "A man with a bottle in his hat",
	"do": [
		["", "Juno comes in backward, pushing the door with her shoulder. Her left hand is wrapped in what used to be a sleeve."],
		["juno", "Before you say anything, the other fellow looks worse. He looks like a man with a bottle in his hat.", "fun"],
		["juno", "They came round the back of the forge, the night the Shrine went out. I had sixty good bottles and a strong arm. I've got no bottles now."],
		["", "You sit her down and unwrap it. It's deep, but it's clean. She watches you work and says nothing, which is how you know it hurts."],
		{"ask": ["juno", "You've gone quiet again."], "picks": [
			["Hold still.", {"f": 3}, [["juno", "I'm holding. I'm extremely still. I'm a vase.", "fun"]]],
			["You could have been killed.", {"f": 4}, [["juno", "So could you. I looked up and the whole plaza was black, and I knew you'd be in the middle of it, because you always are.", "soft"]]],
		]},
		{"if": "partner", "then": [
			["juno", "I stood there in the dark, and do you know what I thought? I thought, I never told her about the window.", "soft"],
			["juno", "It's for the front of the shop. Coloured glass, all your flowers, with the names wrong. It was going to be a surprise. And then I thought, what if there's nobody left to surprise.", "sorrow"],
			["juno", "So I'm telling you now. I love you. And you're getting a window.", "soft"],
			{"ask": ["juno", "Say something. I'm still being a vase."], "picks": [
				["I love you too. Which names are wrong?", {"f": 6}, [["juno", "All of them. I can't spell.", "joy"]]],
				["I love you. Stay for supper. I'll make soup.", {"f": 6}, [["juno", "I'll stay. I'll even eat the soup.", "joy"]]],
			]},
		], "else": [
			["juno", "I'd like to make you a window, for the front. Coloured glass, all your flowers. No charge. I want something of mine in this street that nobody had to be brave about.", "soft"],
		]},
		{"set": "juno_window"},
	]},
	{"id": "juno_7", "stage": 10, "until": 11, "at": "garden", "hours": [18.5, 24], "title": "Ordinary glass",
	"note": "I'm coming to your garden tonight, Moss. Don't tidy. I've made you something, and I want to see your face.",
	"do": [
		["", "There's one lamp lit in the garden. Juno is standing beside it with something held in both hands, the way you'd hold a bird."],
		["juno", "Maren says you're going back up there. To the Beacon. She says you might not come home the same. She said it in that voice.", "sorrow"],
		["juno", "So I made you a bottle. My own sand, my own breath. There's not one thing in it that I didn't ask about.", "soft"],
		["", "It's small, and a little crooked. Your breath leaves a cloud on it."],
		["juno", "It fogs. It's supposed to! That's what glass is for. It shows you somebody's there.", "soft"],
		{"give": "fogged_bottle"},
		["juno", "When you get up there, breathe on it. Then it's got both of us in it.", "soft"],
		{"ask": ["juno", "That's all. I had a speech. That was going to be the end of the speech."], "picks": [
			["Say the beginning.", {"f": 5}, [{"if": "partner", "then": [["juno", "The beginning was, I love you, you idiot. It needed work.", "joy"]],
				"else": [["juno", "The beginning was, listen, Moss, you're an idiot. It needed work.", "joy"]]}]],
			["I'll come back, Juno.", {"f": 4}, [["juno", "You'd better. I'm not taking that window out again. It was murder.", "fun"]]],
			["You breathe on it too, first.", {"f": 5}, [["", "She leans in, and breathes, and for a moment there are two clouds on the glass, one over the other."],
				["juno", "There. Now stop it, or I'll cry on your lavender.", "soft"]]],
		]},
		{"if": "partner", "then": [{"close": true}, ["", "She stays until the lamp burns out, and a good while after."]]},
	]},
	{"id": "juno_8", "stage": 11, "at": "shop", "hours": [8, 20], "title": "Shoulder",
	"do": [
		["", "The sun is coming through the coloured glass. The whole shop is standing in it, and so is Juno."],
		{"if": "ending:dawn", "then": [
			["juno", "So the Wall gets up, and has a stretch, and my furnace slides into the yard. Everything I've made since leans to the left. I've decided it's a style. I'm calling it Shoulder.", "fun"],
			["juno", "You can see the Beacon from my ladder now. All those little lights out of all those lanterns, burning away up there together. When the wind's right I can hear one of them singing. It's still terrible.", "soft"],
		]},
		{"if": "ending:warden", "then": [
			["juno", "You gave it yours. Your light. Don't tell me you're fine. I look at light for a living.", "sorrow"],
			["", "She holds the crooked little bottle up to your mouth. You breathe. It fogs."],
			["juno", "There. See? Somebody's there.", "soft"],
		]},
		{"if": "ending:home", "then": [
			["juno", "I put my hand on the Wall this morning, and it was warm. Like a kiln the day after, when you know it's all come out right.", "soft"],
			["juno", "Three hundred years that thing was cold, and nobody thought to ask if it wanted a fire. I'd have asked. I ask about everything now.", "joy"],
		]},
		["juno", "And look what turned up. Mother's pipe. The fellow with the collection brought it round himself. He said he couldn't sleep, for hearing it hum.", "joy"],
		{"if": "partner", "then": [
			["juno", "There's a corner at the end of your garden, behind the lavender. It's exactly the right size for a furnace. I've measured it. I measured it in spring.", "soft"],
			{"ask": ["juno", "I'm asking, Moss. I ask about things now."], "picks": [
				["Bring the furnace.", {"f": 8, "flag": "juno_home"}, [{"kiss": "She kisses you in the blue part of the window, and then, because it's there, in the gold part."},
					["juno", "I've already bought the bricks.", "joy"]]],
				["Bring the furnace. And the bottle that leans.", {"f": 8, "flag": "juno_home"}, [["juno", "It's been packed since Tuesday.", "joy"],
					{"kiss": "She kisses you in the blue part of the window, and then, because it's there, in the gold part."}]],
			]},
		], "else": [
			{"ask": ["juno", "First thing off it is yours. What do you want?"], "picks": [
				["A bottle that leans.", {"f": 5}, [["juno", "Moss, that's all I know how to make.", "joy"]]],
				["Surprise me.", {"f": 5}, [["juno", "Oh, you'll be sorry. You'll be so sorry. Give me a week.", "fun"]]],
			]},
		]},
	]},
]

## Things to say when nothing in particular is going on.
const CHAT := {
	"early": ["I had a bottle crack today for no reason at all. I've decided it was shy.",
		"People think it's the heat that's hard. It's the waiting. You can't rush glass, it sulks.",
		"The smith says I hum when I work. The smith is wrong, and also I do."],
	"close": ["I made a jug this morning with a proper spout. I've been pouring water out of it for an hour. Nobody can stop me.",
		"You know what I like about you, Moss? You look at a thing before you say what's wrong with it.",
		"I walked past your shop last night and the light was on. I didn't come in. I just liked that it was on.",
		"Somebody asked me what the best glass I ever made was. I said it was a plate."],
	"love": ["Good morning, love of my life. Your chimney's crooked. I like it, don't touch it.",
		"I burned my thumb thinking about you. Worth it. Have you got anything for a thumb?",
		"I told the baker about us. She said, who? I said, me and Moss! She said, I know, dear, you told me on Monday.",
		"I keep making things in pairs. I didn't plan to. I looked at the shelf, and there they all were, two by two."],
}
## Said once each, when the story has got that far.
const NEWS := {
	3: "Did you see it? The eye? I was on a ladder. I'm not proud of the noise I made.",
	8: "The whole street smells of smoke. The bad kind. I know the difference better than most.",
	11: "It's strange, isn't it. Everything's different, and the bread still comes out at six.",
}
const GIFT := {
	"herb": "Poppies! They look like something I'd make on a good day. I'm going to put them in the leaning one.",
	"good": "For me? Oh, look at it. Look at the colour. I'm going to hold it up to every window in town.",
	"fine": "You didn't have to do that. Do it again, though.",
	"again": "Moss, you'll spoil me. One a day, like medicine.",
}
const HOME := ["You're back! Turn round. Arms. Legs. Good, that's all of you.", "There she is! I saw you from the forge and I ran. I've still got the tongs."]
const BARK := ["Morning, Moss!", "Mind the crate!", "Hot! No, it's fine. It's hot, though."]
const BARK_LOVE := ["There's my girl!", "Oi, gorgeous! Yes, you, with the basket!"]
## Coming in as a customer, by what they want.
const ORDER := {
	"mending_draught": "I've burned my wrist on a jug. The jug's fine, thanks for asking.",
	"hearthfire_tonic": "The furnace went out in the night and so did my feet. Have you got anything warm, in a bottle? I brought the bottle.",
}
## Across the counter, as Explorers.PEOPLE has it.
const SHOP := {
	"hello": ["Only me, Moss. I'm a customer today. I wiped my feet and everything.",
		"Don't get up. I'm not here to sell you anything. I know. I'm as shocked as you are."],
	"back": ["That last one was a bit cloudy, Moss. I drank it anyway. I've had worse out of my own kettle.",
		"That last one worked so well I told the whole forge. Sorry. You'll be busy."],
	"yes": "Grand. I'll stand here and judge your windows.",
	"wait": "Don't rush for me. I'm looking at your bottles. Some of them are mine, and they're looking very well.",
	"bye": "No? Fair enough. I'll go and shout at it. That sometimes works.",
	"up": "Go on, then. I know what things cost to make.",
	"down": "I can't, Moss. I've just paid for sand. You'd be amazed what they want for sand.",
	"hand": ["It's gone a bit foggy. No, give it here. I like a bottle with weather in it.", "That's the stuff. Good colour, too.",
		"Moss. I can see my own thumb through that. It's clearer than my glass, and I'm a bit cross about it.",
		"I can't drink that. I want to put it in a window and charge people to walk past."],
}
const THANKS := "Look at that colour. You could put that in a window. See you tomorrow, Moss."
## If you are with somebody else, once.
const HEARD := "So you've got somebody. I heard. I'm happy for you, Moss, I am. Give me a week and I'll be happy about it out loud."
## Saying it later, when the evening at the Lookout went another way.
const LATE := [
	["juno", "You've got a face on like a hot kiln. What is it?"],
	["", "You tell her. It takes three goes."],
	["juno", "Say the last bit again. No, I heard it. I just want it twice.", "surprised"],
	{"kiss": "She puts down what she's holding, which is glass, without looking where, and kisses you. Something smashes. She doesn't turn round."},
	["juno", "That was a very good jug, and I don't care.", "joy"],
]
const PART := [
	["juno", "Oh. It's that sort of talk.", "sorrow"],
	["juno", "No, don't say sorry. It was good glass, Moss. It just cooled. That happens, and nobody did it wrong.", "soft"],
	["juno", "I'll still do your bottles. I might send a boy with them, for a bit.", "soft"],
]
## An hour together at the end of the day (one is picked, at most one a day).
const EVENINGS := [
	[["", "She shows you how to tell the heat by the colour. Cherry, then orange, then a yellow you can feel in your teeth."],
		["juno", "And that one there, that's the colour I go when you walk in.", "fun"]],
	[["", "You sort beads by lamplight, blue from green. Juno is no help at all. She keeps finding ones that match your eyes."],
		["juno", "This one. No, this one. No, hold still, I need to check again.", "soft"]],
	[["", "She falls asleep in the middle of a sentence about sand, with her feet in your lap and soot on her nose."],
		["", "You finish the sentence for her. You know how it ends by now."]],
]
