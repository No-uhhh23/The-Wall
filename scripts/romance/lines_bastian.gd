extends RefCounted
## Bastian Ashby, 34, the Long Walker. He walks out past the Wall to find the
## people the Shrine never brought back. Captain Dorran's son; they have not
## talked in a long while. Quiet, dry, very polite. Wipes his boots twice.
## Calls Lily "Miss Lily" until he doesn't. How scenes are written: see the
## top of romance.gd.

const SCENES := [
	{"id": "bastian_1", "stage": 0, "at": "shop", "hours": [9, 19], "title": "Six, and none for him",
	"do": [
		["", "Somebody is wiping his boots outside. He finishes, thinks about it, and wipes them again."],
		["bastian", "Good day, miss. Six mending draughts, if you can spare them. Or whatever you've got that works on somebody who can't swallow."],
		["", "He is very tall. He stands in the exact middle of the floor, the way people do who have broken things in shops."],
		{"ask": ["bastian", "I can pay. I can pay today, I mean. I've been told to say that first."], "picks": [
			["Six? What happened to you?", {"f": 3}, [["bastian", "Nothing's happened to me, miss. They're not for me. It hasn't happened yet, either, if I walk fast."]]],
			["You can sit down, you know.", {"f": 3}, [["bastian", "Thank you. If I sit I'll stay sat. I've seven miles to go."]]],
			["Are you always this polite, or is it the floor?", {"f": 3, "love": 1}, [["bastian", "It's a very clean floor.", "surprised"],
				["", "He looks at the floor for rather longer than it needs."]]],
		]},
		["bastian", "When somebody dies beyond, the Shrine brings them back. Everybody knows that. But some don't die. They break a leg. They go down a hole. They sit in the dark being brave, and nobody comes."],
		["bastian", "So I come. That's all it is. I'm Bastian."],
		["", "There's a small brass bell tied to his pack with a bit of red wool. A goat's bell."],
		["bastian", "That's so they can hear it's me. You'd be surprised what a person'll throw at you out there, after three days."],
		["", "You wrap six bottles in straw. He pays exactly, squares up the coins, and stops at the door."],
		["bastian", "I'll bring the bottles back, Miss Lily. I always bring things back.", "soft"],
	]},
	{"id": "bastian_2", "stage": 1, "at": "garden", "hours": [17, 22], "title": "Sitting down",
	"note": "Miss Lily. I have your six bottles, washed. I will leave them by the garden gate this evening, so as not to trouble you. Bastian.",
	"do": [
		["", "Six clean bottles stand in a row on the garden wall. Bastian is standing next to them in much the same way."],
		["bastian", "All six used. All six walked home. One of them carried the other for a bit, and then they swapped."],
		["bastian", "I heard you brought word of those three. Tamsa, and Callum, and the lad. Wick."],
		["bastian", "They'd asked me to walk them out. It was my morning to go. I'd come in late, and I sat down on the bed to take my boots off, and I woke at noon.", "sorrow"],
		{"ask": ["bastian", "I'd only sat down."], "picks": [
			["You were tired. That's not a crime.", {"f": 4}, [["bastian", "No. It's just a thing that happened, and there's three people in it.", "sorrow"]]],
			["You might have been the fourth.", {"f": 3}, [["bastian", "I might. I've turned that one over as well. It doesn't weigh any less on that side.", "sorrow"]]],
			["Is that why you never sit?", {"f": 5}, [["", "He opens his mouth to say no. He is an honest man, and it takes him some time."], ["bastian", "I hadn't noticed it was never.", "surprised"]]],
		]},
		{"ask": ["", "There's a bench by the lavender. It's a good bench."], "picks": [
			["Sit down, Bastian. I'll wake you.", {"f": 5}, [["bastian", "You'd wake me.", "soft"], ["bastian", "At a proper time?"], ["", "At a proper time, you tell him."]]],
			["Sit. Or I'll sit on you.", {"f": 5, "love": 1}, [["bastian", "I'd not want to put you to the trouble, miss.", "fun"]]],
		]},
		{"sit": true},
		["", "He sits down as if the bench belonged to somebody important. He says it's a nice evening. He is asleep before he gets to the end of it."],
		{"fade": "An hour goes by. The bees finish up. You pull your weeds quietly."},
		["bastian", "What time is it?", "surprised"],
		["", "It's one hour later, just as you said. Nobody has died."],
		["bastian", "Well.", "soft"],
		["bastian", "That's a very good bench.", "soft"],
	]},
	{"id": "bastian_3", "stage": 3, "at": "shop", "hours": [10, 19], "title": "Left flank",
	"do": [
		["", "The door bangs. It's Captain Dorran, with a list of every healer in town, and an expression like a shut gate."],
		["dorran", "The Wall has opened an eye, miss, and I'm told not to call it an emergency. I want bandages. How many have you got?"],
		["", "Behind him somebody wipes his boots. Then stops. Then wipes them again."],
		["bastian", "Sir."],
		["dorran", "Bastian."],
		["", "It goes on for some time. A bubble rises in the cauldron, and thinks better of it."],
		["dorran", "You're thin."],
		["bastian", "Yes, sir."],
		["dorran", "Bandages. By Friday, if you please, miss."],
		["", "The door closes very gently, for a door that he's holding."],
		["bastian", "That's more than we've said since the spring before last.", "soft"],
		{"ask": ["bastian", "He's my father. I should have mentioned it. People like to be told."], "picks": [
			["What happened?", {"f": 4}, []],
			["He looked frightened for you.", {"f": 4}, [["bastian", "He's not a man who gets... no. No, he did, didn't he.", "surprised"]]],
		]},
		["bastian", "I was his sergeant. There was a woman in the cells who'd taken a loaf and a horse. She'd brought the horse back. They were going to put her off the cliff road in the snow."],
		["bastian", "So I left a door open. She's about still. She'd steal the rings off you, but she's about.", "fun"],
		["bastian", "He said I'd made him choose between the law and his son. I said he could have chosen quicker. That was the last long talk we had.", "sorrow"],
		{"ask": ["bastian", "I'd do it again. I'd just like to have said it nicer."], "picks": [
			["Tell him that. In those words.", {"f": 5, "flag": "bastian_father"}, [["bastian", "I'd sooner go down a hole.", "fun"], ["bastian", "I'll think about it. I do some of my best thinking down holes.", "soft"]]],
			["You left a door open. I'd have left two.", {"f": 5}, [["bastian", "I believe you would.", "joy"]]],
			["For what it's worth, I like how you turned out.", {"f": 4, "love": 1}, [["", "He goes pink, slowly, from the collar up, like a tall sunrise."], ["bastian", "It's worth a fair bit, Miss Lily.", "soft"]]],
		]},
	]},
	{"id": "bastian_4", "stage": 5, "at": "garden", "hours": [8, 20], "title": "Nine miles, with the roots on",
	"note": "Miss Lily. I have found a thing and I do not know how to look after it. You will. I will be in your garden. Bastian.",
	"do": [
		["", "Bastian is kneeling in your garden with his hat in front of him. The hat is full of earth. In the earth, very upright, stands one small blue flower."],
		["bastian", "I was out in the Deepwood, by Old Root Grove. After you'd been. It's all gone quiet there, and there was this. Right where the big fellow fell."],
		["bastian", "I've walked by a lot of flowers. I don't pick them, it seems hard on the flower. But I thought, she'd know what this is. So I dug it up. With the roots on."],
		["", "Nine miles, with his hat held out in front of him like a bowl of soup."],
		{"ask": ["bastian", "I talked to it a bit. I don't know if you're meant to."], "picks": [
			["You're meant to. What did you tell it?", {"f": 5}, [["bastian", "Mostly that it wasn't far now.", "soft"]]],
			["I've never seen one before. You've found something new.", {"f": 4}, [["bastian", "Then it needs a name. You'd best do it. I named a mule once and I've never lived it down.", "fun"]]],
			["Nobody's ever carried me a flower nine miles.", {"f": 5, "love": 1}, [["bastian", "I'd have gone further, Miss Lily. That's just where it was.", "soft"]]],
		]},
		["", "You dig, and he holds it straight. His hands are enormous, and they don't shake at all."],
		["bastian", "I find people, mostly. I get them up, I get them home, and they go back to their own lives, which is right. I don't often get to see what happens after.", "soft"],
		["bastian", "I'd like to come and see how it gets on. If that's all right. I'd be coming to see the flower.", "soft"],
		{"ask": ["bastian", "Officially."], "picks": [
			["The flower will be glad of it.", {"f": 4, "love": 1}, [["bastian", "Then I'll wipe my boots for it.", "joy"]]],
			["Come any time. The bench is yours.", {"f": 4}, [["bastian", "I've never had a bench.", "soft"]]],
		]},
		{"set": "bastian_flower"},
	]},
	{"id": "bastian_5", "stage": 6, "at": "hearttree", "hours": [17, 22], "title": "Good boots",
	"note": "Miss Lily. I would like to ask you something, and I would like to do it standing somewhere decent. The Heart Tree, this evening, if you are free. If you are not, that is all right too. Bastian.",
	"do": [
		["", "Lanterns are lit in the Heart Tree. Bastian is under it. He has combed his hair, and somebody has polished his boots until they look nervous."],
		{"if": "bastian_father", "then": [
			["bastian", "I went to see my father. I said what you said to say. He was quiet a while. Then he asked if I was eating. So I think that went well.", "joy"],
		]},
		["bastian", "I want to say a thing about the Shrine, and then I want to say the other thing. If I start with the other thing I'll fall over it."],
		["bastian", "The Shrine brings back the dead. Nobody brings back the lost. I made that my work because I could stand it, and because I'd nothing here I minded leaving."],
		["bastian", "That's what made me good at it. You walk further when there's no one looking at the clock.", "soft"],
		{"if": "flirted", "then": [
			["bastian", "I was out on the Steppe on Tuesday, and I looked at the sun, and I thought, she'll be shutting the shop now. And I turned round. I'd never turned round before with daylight left.", "soft"],
			["bastian", "I'd like to court you, Lily. Properly. I've brought my good boots.", "soft"],
			{"ask": ["", "He has never left off the Miss before. He looks as though he heard it too."], "picks": [
				["I'd like that very much. Come here, good boots and all.", {"f": 6, "commit": true}, [{"kiss": "He asks if he may. He actually asks. Then he bends down a long way, very carefully, and kisses you as if you were something he meant to bring home whole."},
					["bastian", "I'll need to sit down, I think.", "joy"]]],
				["You're dear to me, Bastian. As a friend.", {"f": 2, "flag": "bastian_friend"}, [["bastian", "Then that's what I'll be. I'm not saying it to be brave. It's a good thing to be.", "soft"], ["bastian", "I'll still come and see the flower.", "soft"]]],
				["Ask me again in a while?", {"f": 1, "flag": "bastian_later"}, [["bastian", "I will. I'm slow over most things, but I do arrive.", "soft"]]],
			]},
		], "else": [
			["bastian", "And then you gave me a bench. I've somebody to be late for, now. I wanted to ask if that was all right with you.", "soft"],
			{"ask": ["bastian", "It's a lot to put on a bench."], "picks": [
				["It's all right with me. Don't be late.", {"f": 4}, [["bastian", "No, Miss Lily.", "joy"]]],
				["It's a strong bench.", {"f": 4}, [["bastian", "It is. I had a look underneath.", "fun"]]],
			]},
		]},
	]},
	{"id": "bastian_6", "stage": 8, "at": "shop", "hours": [9, 21], "title": "Sergeant",
	"do": [
		["", "Bastian ducks in under the lintel. There's a long cut over his eyebrow, neatly stitched by somebody who learned it in a barracks."],
		["bastian", "I'm all right. I'm saying that first, because of your face."],
		["bastian", "I was on the south stair when they came over the plaza. I'd nobody with me. And then somebody says in my ear, left flank, sergeant. Just like that. As if I'd been away for the weekend."],
		["bastian", "So I took the left flank. He took the right. He's sixty-one, and he fights like a door.", "joy"],
		{"ask": ["bastian", "He did the stitches himself. He held my chin."], "picks": [
			["Did he say anything?", {"f": 4}, [["bastian", "He said, hold still. And after a bit he said, your mother would have had my hide. That's about nine pages, for him.", "soft"]]],
			["They're very good stitches.", {"f": 3}, [["bastian", "He'll be glad to hear it. I'll tell him you said they were straight.", "fun"]]],
		]},
		["bastian", "The Shrine was dark for a while there, wasn't it. I kept thinking, if it doesn't come back on, there's only me. For everybody. I'm one man and a bell."],
		{"if": "partner", "then": [
			["bastian", "And then I thought about you. Not in a brave way. I thought, I've not told her I love her. I've told the flower.", "soft"],
			["bastian", "So I'm telling you. I love you, Lily. I'd have said it sooner, only I was waiting to do it justice, and I don't think I'm going to.", "soft"],
			{"ask": ["", "You have to go up on your toes to look at the stitches. That's your excuse."], "picks": [
				["You did it justice. I love you too.", {"f": 6}, [{"kiss": "He forgets the lintel is right behind him. It's a good kiss anyway, apart from the noise."}, ["bastian", "Worth it.", "joy"]]],
				["What did the flower say?", {"f": 6}, [["bastian", "It said to stop telling the flower.", "joy"]]],
			]},
		], "else": [
			["bastian", "And then I thought, no. There's her in the shop with the lamp lit. That's two of us. It's a good deal better than one.", "soft"],
		]},
	]},
	{"id": "bastian_7", "stage": 10, "until": 11, "at": "garden", "hours": [17, 24], "title": "The bell",
	"note": "Lily. I know where you are going and I know I can not talk you out of it. I will be on the bench. Bastian.",
	"do": [
		{"sit": true},
		["", "He's on the bench, all the way back, like somebody who knows whose bench it is. He's left you the good end. The blue flower has two buds."],
		["bastian", "I asked Odric straight out what that thing is. In the Wall. He told me. It takes the dead, and it carries them home. Every one. All this time.", "soft"],
		["bastian", "Three hundred years. Nobody told it well done. Nobody told it to sit down.", "sorrow"],
		["bastian", "All this time I thought I was the only one out there carrying people home.", "sorrow"],
		["", "He undoes the red wool. It takes him a while. It's been tied there for eleven years."],
		["bastian", "I'd come with you. You know I would. But it's not that sort of door. So take this. If you're lost, ring it, and I'll hear it. I don't care how far it is.", "soft"],
		{"give": "goat_bell"},
		{"ask": ["bastian", "And if you find it's tired, up there. The big fellow. Would you tell it from me?"], "picks": [
			["What should I tell it?", {"f": 5}, [["bastian", "That somebody will wake it. At a proper time.", "soft"]]],
			["I'll tell it. And then I'll come home.", {"f": 5}, [["bastian", "Then I'll sit here till you do. I'm good at it now. You taught me.", "soft"]]],
		]},
		{"if": "partner", "then": [
			{"close": true},
			["bastian", "I've been frightened a good few times. It was never for myself, much. I don't know how you people stand it, waiting at home.", "soft"],
			["", "You lean on him, and he holds very still, the way you do when a bird lands on you. After a time he remembers that he's allowed to lean back."],
		]},
	]},
	{"id": "bastian_8", "stage": 11, "at": "garden", "hours": [8, 20], "title": "The bed by the south wall",
	"note": "Lily. The flower has done something. Come and look. Bastian.",
	"do": [
		["", "There isn't one blue flower any more. There are thirty. They've gone all along the bed, and under the bench, and two are coming up in his hat."],
		{"if": "ending:dawn", "then": [
			["bastian", "It went right over me, you know. When it got up. I was out on the Steppe. I took my hat off. And it stopped, and it looked down, and I'd swear it nodded. One walker to another.", "soft"],
			["bastian", "There's people waking up all over, out there. Three hundred years a hound, some of them, and no idea which way home is. So there's nine of us that go out now. With bells. My father does the rota. It's a very severe rota.", "joy"],
		]},
		{"if": "ending:warden", "then": [
			["bastian", "You were gone two days. I sat here. I heard the bell once, the second night. Very faint. I don't think it was you that rang it. I think it was letting me know.", "soft"],
			["bastian", "You gave up a good deal so it could sleep. So I'll say to you what I'd have said to it. Sit down, Lily. You're home. I'll wake you.", "soft"],
		]},
		{"if": "ending:home", "then": [
			["bastian", "They come out warm now. The ones the Wall carries. I met a lad on the steps this morning, and he said it was like being carried in from a cart when you're small, and pretending to be asleep.", "soft"],
			["bastian", "It's not tired any more. I can tell. I put my hand on it, and it's just walking along, thinking its thoughts.", "joy"],
		]},
		{"if": "partner", "then": [
			["bastian", "I'll always go out, when somebody's lost. I'd be no good to you otherwise. But I'd like to go out from here. And come back to here. I'd like to hang my coat on something.", "soft"],
			["bastian", "I made a hook. It's not much. It's a good hook.", "soft"],
			{"ask": ["", "It is a good hook. It has two pegs."], "picks": [
				["Hang it up, Bastian.", {"f": 8, "flag": "bastian_home"}, [{"kiss": "He hangs up his coat. Then he takes a good long look at it hanging there, next to yours, and picks you clean up off the floor."}, ["bastian", "I'd wondered what the other one was for.", "joy"]]],
				["Wipe your boots first.", {"f": 8, "flag": "bastian_home"}, [["bastian", "Twice.", "joy"], {"kiss": "And he does, both of them, twice, and then he comes in and kisses you, and that's that."}]],
			]},
		], "else": [
			["bastian", "My father came to look at them. He stood there with his hands behind him. He said, are those regulation? And then he laughed. I didn't know he had one.", "joy"],
			{"ask": ["bastian", "What will you call them? You never did say."], "picks": [
				["Longwalkers.", {"f": 5}, [["bastian", "Oh.", "surprised"], ["bastian", "Well. That beats the mule.", "soft"]]],
				["Bootwipes.", {"f": 5}, [["bastian", "I'll not hear a word against it.", "joy"]]],
			]},
		]},
	]},
]

const CHAT := {
	"early": ["Good day, Miss Lily. I've wiped them.",
		"Found a lad down by the marsh yesterday. He'd been singing to keep his spirits up. He'd run out of songs, so he was singing his address.",
		"It's never the monsters. It's nearly always the ankle."],
	"close": ["The bench is holding up. I mention it because I check.",
		"A woman I brought in last winter sent me a cheese. I don't know what to do with a cheese that size. Would you like half a cheese?",
		"There's a place out on the Steppe where you can hear this town. Just the bells, when the wind's right. I stop there. It isn't on the way to anything.",
		"I slept six hours last night. I wanted to tell somebody."],
	"love": ["Hello, Lily. I came the long way round so I could see the light in your window from the bridge.",
		"I've put a second blanket on the bench. I'm not saying anything by it. It's a cold bench.",
		"My father asked after you. He said, is she well. And then he said, good. He's very taken with you.",
		"I was gone a day, and I missed you by the first milestone. I didn't know it could be that quick."],
}
const NEWS := {
	3: "I've walked under that eye for eleven years. I always thought it was a crack.",
	8: "If you're ever in the plaza after dark, Miss Lily, I'd take it kindly if you'd let me walk with you.",
	11: "Quiet out there this morning. The good sort. I walked four miles before I noticed I was humming.",
}
const GIFT := {
	"herb": "Lavender. I'll put it in my coat. Then I'll have the bench with me.",
	"good": "That's kind. That's really very kind. I'm going to use it, mind. I'm not going to put it on a shelf and look at it. Not for long.",
	"fine": "Thank you, Miss Lily. I'll look after it.",
	"again": "You've given me something today already. I'm still getting over that one.",
}
const HOME := ["There you are. I wasn't worried. I walked up and down a bit.", "You're home. I'd just got my coat on, in case."]
const BARK := ["Miss Lily.", "Mind that step, it's loose.", "Good day to you."]
const BARK_LOVE := ["Hello, love.", "There she is."]
const ORDER := {
	"mending_draught": "There's a man at the bottom of a ravine who'd like a mending draught. I said I'd fetch it.",
	"clearwater_antidote": "Somebody's eaten the red ones again. I've put up a sign. Have you anything for poison?",
	"owl_eye_drops": "I've two people lost in a cave, miss, and one lantern. If you had something for seeing in the dark, that'd be three lanterns.",
}
## Across the counter, as Explorers.PEOPLE has it.
const SHOP := {
	"hello": ["Hello, Miss Lily. I've wiped my boots. Twice.", "Hello, miss. Don't get up. I can see you're busy."],
	"back": ["That last one was a little cloudy, miss. It still got somebody home. I thought you'd like to know.",
		"The last bottle did just what you said it would. They walked in at the gate on their own feet."],
	"yes": "Thank you. I'll stand by the door, out of your way.",
	"wait": "No hurry on my account. It's warm in here. I'm not often warm.",
	"bye": "That's all right. You can't help with everything. I've had to learn that one as well.",
	"up": "Of course. It's worth more than that, if you ask me.",
	"down": "I'm sorry, miss. That's the lantern money, and I've only the one lantern.",
	"hand": ["It's a bit cloudy, but so's the weather. It'll do fine. Thank you.", "That's just right. Thank you, miss.",
		"That's beautiful work. I'll carry it in the inside pocket.",
		"I don't think I've ever held anything this good. I'm going to walk very carefully."],
}
const THANKS := "That'll do very nicely. I'll bring you the bottle back."
const HEARD := "I hear there's somebody walking you home of an evening. I'm glad. I mean that. You ought to be walked home."
const LATE := [
	["bastian", "Is something wrong? You've been stood there a while. Not that you can't."],
	["", "You tell him. He listens the way he does everything, all the way to the end."],
	["bastian", "I only had the one speech, and I've used it. So I'll just say yes. I'd like that. Yes.", "joy"],
	{"kiss": "He takes his hat off first. He takes his time about it. When he kisses you, his hat is still in his hand, and you can feel it against your back, being held very carefully."},
	["bastian", "I'll walk you home. It's forty yards. I'll walk slowly.", "soft"],
]
const PART := [
	["bastian", "Ah.", "sorrow"],
	["bastian", "No, I'd sooner be told. It's the ones who don't get told that you find out there years after, still waiting.", "sorrow"],
	["bastian", "You were good to me, Lily. You'll always be somebody I'd turn round for. I'll take the bench home, if that's... no. It's your bench. It's a good bench.", "soft"],
]
const EVENINGS := [
	[["", "He reads out the names from a small black book, everyone he ever walked home, and tells you one thing about each. One of them kept a duck. One of them was the duck."],
		["bastian", "I'd not told anybody about the duck.", "fun"]],
	[["", "You teach him to dance in the shop with the chairs pushed back. He counts out loud. He apologizes to the table twice."],
		["bastian", "One, two, three. One, two... sorry. One, two, you're laughing. Three.", "joy"]],
	[["", "Bastian falls asleep on the bench with his boots off. Actually off, standing side by side in the lavender like two well-behaved dogs."],
		["", "You wake him at a proper time."]],
]
