extends RefCounted
## Thessaly Rook, 31, first voice of the Players' Stand. Poised, teasing, a
## little grand, and frightened of exactly one thing. Calls Lily "Wildflower".
## The tune she can't shake is the binding song. How scenes are written: see
## the top of romance.gd.

const SCENES := [
	{"id": "thess_1", "stage": 0, "at": "shop", "hours": [9, 17], "title": "A voice like a gate",
	"do": [
		["", "A woman comes in the way other people come on stage. She puts a hand to her throat, lifts one finger, and waits until you're listening."],
		["thess", "I have a show in three hours, and a voice like a gate."],
		["thess", "You're allowed to laugh. Everybody else has been so sympathetic, I could spit.", "fun"],
		{"ask": ["thess", "Thessaly Rook. I sing. I sing to people who are eating, but I sing."], "picks": [
			["Say ah.", {"f": 3}, [["", "She says it. It lasts about nine seconds, and it has a story in it."], ["thess", "That was me being restrained.", "fun"]]],
			["What have you been doing to it?", {"f": 3}, [["thess", "Being adored in the open air. It's terribly damp."]]],
			["I'd have come to the show for the gate.", {"f": 3, "love": 1}, [["thess", "Oh, now, that's good. Did you have that ready, or do you just walk about like this?", "surprised"]]],
		]},
		["", "You mix honey and sage in hot water, and something for the swelling. She drinks it like a dare."],
		["thess", "That's vile. That's exquisitely vile. Oh. Oh, wait.", "surprised"],
		["", "She hums one low note. The jars along the wall hum with her, every one, right up to the top shelf."],
		["thess", "Well, hello, stranger.", "joy"],
		["thess", "Moss and Wildflower. I heard the glass girl's already taken Moss. So you're Wildflower. Come and hear me, Wildflower. I'll be the one everybody's looking at.", "fun"],
	]},
	{"id": "thess_2", "stage": 2, "at": "stand", "hours": [18, 23.5], "title": "Eleven notes",
	"note": "Wildflower. Come to the Stand tonight, after the last song. I need an ear that isn't in love with me. Failing that, I'll take yours. T.",
	"do": [
		["", "The benches are empty, and somebody has blown out half the lamps. Without a crowd she stands differently. Like a person."],
		["thess", "You came. Good. Sit there. Don't clap, whatever happens."],
		["thess", "Everybody who climbs up here hears something on the way. Did you know that? Most people say it's the wind. Mine was eleven notes."],
		{"sfx": "tune"},
		["", "She sings them. They're not sad and they're not happy. They sound like someone calling a name from a long way down a hill."],
		["thess", "Seven years. I've sung in front of queens, or anyway a duchess. And when I stop, when it's quiet, that's what's there. Eleven notes, and then a hole, where the rest of it ought to be.", "soft"],
		{"ask": ["thess", "So. Am I a genius, or am I ill?"], "picks": [
			["I know that. I've heard that. In the stone, up at the Beacon.", {"f": 5}, [["thess", "Don't be kind to me, Wildflower. Not about this.", "surprised"], ["", "You aren't being kind, and you tell her so. She doesn't say anything for a whole lamp."]]],
			["Sing it again.", {"f": 4}, [["", "She does. Somewhere under the boards, so low you feel it in your teeth, something holds the last note after she's let it go."], ["thess", "Did you... no. No, that was the wind. Wasn't it?", "surprised"]]],
			["You're frightened of it.", {"f": 4}, [["thess", "I'm frightened of being nobody in particular. That's quite a different thing. But yes, a bit.", "soft"]]],
		]},
		["thess", "I came up here because I thought that if I got close enough, I'd hear how it ends."],
		{"ask": ["thess", "You've a very restful face, you know. It's extremely hard to lie to."], "picks": [
			["Then don't.", {"f": 3, "love": 1}, [["thess", "Oh, you're dangerous. You come in here, smelling of rosemary, and you're dangerous.", "soft"]]],
			["You weren't lying.", {"f": 3}, [["thess", "No. It's a very odd feeling. I don't think I'll make a habit of it.", "fun"]]],
		]},
	]},
	{"id": "thess_3", "stage": 3, "at": "shop", "hours": [9, 18], "title": "The worst review of my life",
	"do": [
		["", "Thessaly comes in without any entrance at all. She shuts the door behind her and leans on it."],
		["thess", "I sang it. Last night, at the end. I'd had two glasses of wine and a very good crowd, and I thought, why not. Eleven notes. What harm can it do?", "sorrow"],
		["thess", "And the Wall opened its eye and looked at me.", "surprised"],
		["", "She isn't acting. You've seen her act, and it's much bigger than this."],
		["thess", "I've been stared at by experts. I have never been looked at like that. As if it had been waiting for me to get to the chorus."],
		{"ask": ["thess", "Tell me it was you. Tell me it was something you did, with your Wardens and your keys."], "picks": [
			["It might have been me. I took an oath up there.", {"f": 4}, [["thess", "Thank you. I don't believe you, but you said it beautifully.", "soft"]]],
			["I think it was both of us.", {"f": 5}, [["thess", "Both of us.", "surprised"], ["thess", "That's the first thing anyone's said all day that made it better.", "soft"]]],
			["What did it look like, to you?", {"f": 5}, [["thess", "Lonely. That's what I can't get past. It was the size of a cathedral, and it was lonely.", "sorrow"]]],
		]},
		["thess", "I won't sing it again. I've told the band. They're so relieved, they've bought me a hat."],
		["", "She stays the whole morning. She sits on the end of your counter and hands you things, mostly the wrong ones."],
		{"ask": ["thess", "I'm not in your way, am I?"], "picks": [
			["You're entirely in my way. Stay there.", {"f": 4, "love": 1}, [["thess", "Nobody's ever told me to stay in the way before. They generally build a stage.", "joy"]]],
			["You're in the way. It's nice.", {"f": 4}, [["thess", "I'll take nice. From you, that's an ovation.", "fun"]]],
		]},
	]},
	{"id": "thess_4", "stage": 5, "at": "odric", "hours": [9, 20], "title": "Hanne's line",
	"note": "Wildflower. I'm going to sing it to the old man with the lantern voice. Odric. He'll either know it or he'll be polite. Outside the inn. Come and stand near me. T.",
	"do": [
		["", "Odric is outside the Last Hearth, with his face to the light. Thessaly stands in front of him like a girl who hasn't learned her lesson."],
		["thess", "I'm told you're the person to ask about old songs."],
		["odric", "I'm the person to ask about old anything. Go on, then."],
		{"sfx": "tune"},
		["", "She sings it. Eleven notes, very quietly, for him and nobody else."],
		["", "His face doesn't change. His hand closes on the edge of his coat until the knuckles go white."],
		["odric", "That was Hanne's line."],
		["odric", "She stood on my left. There were forty-one of us, and she was the only one who could hold that second part against the wind. I haven't heard it since the night we sang it."],
		["thess", "Sang what?", "surprised"],
		["odric", "It's the binding. It's what we put it to sleep with. You've been walking about with half a lullaby in your head, my dear. I'm surprised you get any rest."],
		{"ask": ["thess", "Half? There's another half?"], "picks": [
			["Where's the rest of it, Odric?", {"f": 5}, []],
			["Thessaly. Breathe.", {"f": 5}, [["", "She breathes. She's got hold of your sleeve. She doesn't seem to know it."]]],
		]},
		["odric", "There was meant to be. One half to send it off, and one half to wake it kindly, when the time came. We only ever sang the one. Hanne had the other. She used to hum it over the washing. She said it wanted work."],
		["odric", "And then she died, and I was the only one left who could have written it down. And I can't carry a tune. I always say I sang it with them. I moved my mouth. I was only ever there to hold the lamp."],
		["thess", "It isn't broken.", "soft"],
		["thess", "I've thought all my life I'd got something broken in me. And it just isn't finished.", "soft"],
		{"ask": ["", "She's crying, with her chin up, the way you would if there might be a balcony."], "picks": [
			["Then finish it.", {"f": 6}, [["thess", "Just like that. She says it just like that. Do you hear her, Odric?", "joy"], ["odric", "I hear her. I'd do as she says. The Wall does."]]],
			["Hold her hand.", {"f": 6, "love": 1, "act": true}, [["", "She looks down at your two hands, and up at you, and for once she has nothing prepared."]]],
		]},
	]},
	{"id": "thess_5", "stage": 7, "at": "lookout", "hours": [18.5, 24], "title": "No audience",
	"note": "The Lookout, Wildflower, after the show. I've sent everybody home. I told them it was a sore throat, and they believed me, the angels. T.",
	"do": [
		["", "There's a moon. The whole valley is laid out under it, silver and very far down, and Thessaly has her shoes off."],
		["thess", "I've got nine bars of the second half. They're good. They're so good that I keep checking behind me to see who wrote them.", "joy"],
		["thess", "I'll tell you something horrid about singers. We love you all, truly. But it's the way you love a fire. It's lovely, and it's warm, and it hasn't the faintest idea who you are."],
		{"if": "flirted", "then": [
			["thess", "And then there's you. I look for you. Did you know that? I come out, and I bow, and I do the whole room, left to right, and what I'm doing is looking for a girl with leaves in her hair.", "soft"],
			["thess", "When you're there I sing better. And when you're not, I sing louder. I don't think anybody's spotted the difference except me.", "soft"],
			["thess", "I've sung about this four thousand times, and I find I don't know any of the words. So. No audience. Nobody's looking. It's only me asking.", "soft"],
			{"ask": ["thess", "Would you have me, Wildflower? With my shoes off?"], "picks": [
				["Shoes off, or on, or any way you come.", {"f": 6, "commit": true}, [{"kiss": "She doesn't make a moment of it. She just comes the two steps across the cold stone, and kisses you, and her heart's going like a drum with nobody minding the tempo."},
					["thess", "Don't clap.", "soft"]]],
				["I'd rather be your friend than your fire.", {"f": 2, "flag": "thess_friend"}, [["thess", "Oh, that's a line. That's a horribly good line, I'm going to have to use it.", "sorrow"], ["thess", "Give me your shawl and sit with me. I'd rather have you on the bench than in the balcony.", "soft"]]],
				["Ask me again, after the next song.", {"f": 1, "flag": "thess_later"}, [["thess", "An encore. She wants an encore. All right.", "fun"]]],
			]},
		], "else": [
			["thess", "And then there's you. You heard the gate. You've seen me with my shoes off. And you still come and sit in the third row and look as if you're thinking about soup.", "joy"],
			{"ask": ["thess", "I've never had a friend who wasn't in the band. What do we do?"], "picks": [
				["This, mostly.", {"f": 5}, [["thess", "What, just sit here?", "surprised"], ["thess", "Well. It's very good.", "soft"]]],
				["I was thinking about soup.", {"f": 5}, [["thess", "I knew it. What sort?", "joy"]]],
			]},
		]},
	]},
	{"id": "thess_6", "stage": 8, "at": "shop", "hours": [9, 21], "title": "Not a word",
	"do": [
		["", "Thessaly comes in, takes your slate off its hook, and writes on it. She turns it round. It says: GATE AGAIN."],
		["", "You heard about it from four different people before breakfast. When the Shrine went dark she stood on the edge of the fountain and sang, so that people running in the dark would know which way to run."],
		["", "She sang for two hours. There were lanterns all round her, and she didn't stop."],
		{"ask": ["", "She writes: WELL? WAS I GOOD?"], "picks": [
			["I heard you from the Shrine steps. I knew which way was home.", {"f": 6}, [["", "She rubs the slate clean with her sleeve. She doesn't write anything on it for a while."]]],
			["The baker says you were flat.", {"f": 5}, [["", "Her mouth opens in perfect silent outrage. She writes, very fast: THE BAKER IS A TURNIP."]]],
		]},
		["", "Honey and sage. Marsh root. You tell her three days, not a word. She holds up two fingers. You hold up three. It goes on for some time."],
		{"if": "partner", "then": [
			["", "She writes something, looks at it, rubs it out. She writes it again, smaller, and holds the slate against her chest with the words to the inside."],
			{"ask": ["", "She turns it round. It says: I LOVE YOU. TYPICAL. NOW, WHEN I CAN'T SAY IT."], "picks": [
				["Take the chalk and write it back.", {"f": 6, "act": true}, [["", "You write ME TOO under it. There isn't much room left on the slate. She puts a full stop after it with great care."], {"kiss": "Then she kisses you, and it doesn't need any words at all, which must be a new experience for her."}]],
				["I love you. Now hush.", {"f": 6}, [["", "She laughs, without any sound. It's the loveliest thing you've ever not heard."]]],
			]},
			["", "She keeps the slate. She hangs it over her bed at the Stand and won't let anybody clean it."],
		], "else": [
			["", "Before she goes she writes one more thing, and props the slate up on the counter where you'll see it. It says: THIRD ROW. SAVED FOR YOU. ALWAYS."],
		]},
	]},
	{"id": "thess_7", "stage": 10, "until": 11, "at": "stand", "hours": [18, 24], "title": "The second half",
	"note": "It's finished. I haven't sung it to anybody. Come before you go, Wildflower. Please. T.",
	"do": [
		["", "She's lit every lamp on the Stand, for one person. There's a cushion in the third row."],
		["thess", "It took seven years and one apothecary. I'll say that for it, it wasn't rushed.", "soft"],
		["thess", "The first half's a hand on your forehead. Go to sleep, it says, we'll come back for you. And they didn't. So I couldn't just write, wake up. You can't be brisk with somebody you've left for two hundred years.", "sorrow"],
		["thess", "So it says sorry first. And then it says good morning."],
		{"sfx": "song"},
		["", "She sings it. There are no tricks in it at all. It's so plain that a child could learn it. The boards under your feet grow warm."],
		["", "When she stops, there isn't any hole after it. It just ends, the way a day does."],
		["thess", "I'm not going to come with you, because I'd be marvellous, and I'd get us both killed.", "fun"],
		["thess", "But it ought to hear it. So you'll have to. Hum it at the Beacon. Badly, if you must. I don't think it minds. I think it'd just like to be asked."],
		{"give": "tuning_fork"},
		["", "It's a small steel fork, worn bright. You strike it on your knee, and there's the first note, waiting."],
		{"ask": ["thess", "Go on, then. Let me hear what I've got to work with."], "picks": [
			["Hum it, as well as you can.", {"f": 6, "act": true}, [["thess", "That was... Wildflower, that was dreadful. That was the bravest thing I've ever heard. Do it exactly like that.", "joy"]]],
			["Ask her to hum it with me.", {"f": 6, "act": true}, [["", "She takes the high part and leaves you the easy one. It's a long time before either of you wants to stop."]]],
		]},
		{"if": "partner", "then": [
			{"close": true},
			["thess", "Come back and tell me what it did. I don't care about the Beacon. I don't care if there's a mountain on fire. I want you, in the third row, thinking about soup.", "soft"],
			["", "The lamps go out one by one, and neither of you gets up to see to them."],
		]},
	]},
	{"id": "thess_8", "stage": 11, "at": "stand", "hours": [17, 23.5], "title": "Third row",
	"note": "Tonight, Wildflower. The whole thing, both halves, in front of everybody. Your seat has your name on it. I sewed it myself, so it says LILLY. T.",
	"do": [
		["", "The whole town's here. They're on the benches and the steps and the roofs. In the third row there's one empty seat with a cushion on it."],
		{"if": "ending:dawn", "then": [
			["", "She sings the first half, and then she sings the second. And away off over the roofs, so deep that the glasses shake, the Wall comes in on the chorus."],
			["thess", "I have finally found a bass who can keep time. He's nine hundred feet tall, and he's never late.", "joy"],
		]},
		{"if": "ending:warden", "then": [
			["", "She sings only the first half, slowly, the old way, Hanne's way. Nobody makes a sound. Up on the Wall, the shut eye doesn't stir."],
			["thess", "I've put the other half away. In a drawer, with a ribbon round it. Someone will want it one day. And this time, Wildflower, there'll be somebody who can carry the tune.", "soft"],
		]},
		{"if": "ending:home", "then": [
			["", "She sings the first half, and the second, and then a bit in the middle that you've never heard, where the two of them go round each other like people dancing in a kitchen."],
			["thess", "It wasn't asleep, and it wasn't leaving, so neither half would do. I had to write it a stay song. There weren't any. I looked.", "joy"],
		]},
		["", "They stand up for her, all of them, for a long time. She bows to the left, and she bows to the right. She's looking for the third row."],
		{"if": "partner", "then": [
			["thess", "I had an offer, you know. Down the mountain. A theatre with a roof. Gold on the ceiling, and four hundred seats.", "soft"],
			["thess", "I told them I've got one seat, and it's got a cushion on it, and I'm fully booked.", "soft"],
			{"ask": ["thess", "Would there be room for a singer, at Moss and Wildflower? She's not quiet. She's told she's decorative."], "picks": [
				["Bring the cushion.", {"f": 8, "flag": "thess_home"}, [{"kiss": "She kisses you right there in the third row, in front of the baker, and the band, and the whole of the town. This time you don't mind if they clap."}]],
				["The jars have been asking for you.", {"f": 8, "flag": "thess_home"}, [["thess", "Have they? What do they say?", "joy"], ["", "You tell her: hello, stranger."], {"kiss": "She kisses you right there in the third row, in front of the baker, and the band, and the whole of the town. This time you don't mind if they clap."}]],
			]},
		], "else": [
			{"ask": ["thess", "Well, Wildflower? You had the best seat in the house. Was I good?"], "picks": [
				["You were flat.", {"f": 5}, [["thess", "You are a turnip, and I adore you.", "joy"]]],
				["You finished it.", {"f": 5}, [["thess", "I did, didn't I?", "soft"], ["thess", "It's so quiet in here now. In my head. I might have to take up knitting.", "joy"]]],
			]},
		]},
	]},
]

const CHAT := {
	"early": ["I slept till noon, and I regret nothing. How long have you been up? No, don't tell me.",
		"The drummer has a cold. He's asked me to sing over it. I've asked him to blow his nose on the beat.",
		"Somebody threw a rose last night. It still had the pot on."],
	"close": ["I tried to cook. I'll say no more about it. If you hear a rumour about smoke, it was me.",
		"You always sit in the third row. I've started sending the good notes there.",
		"A little girl told me I sing like a big bird. I've been praised by critics, and I've never been so proud.",
		"I walked past your window, and you were talking to a turnip. I thought, there goes the only sane person in this town."],
	"love": ["Come here and let me look at you. There. Now I can face the public.",
		"I wrote you a verse. It rhymes Lily with silly. I'm so sorry. It's what happens to people.",
		"I told the band I'm in love. They asked if it would affect the tempo.",
		"I hum when I'm happy, and I've got a hoarse throat, so you can work it out for yourself."],
}
const NEWS := {
	3: "Do you think it's still looking? No, don't check. I'll just stand up straight, to be on the safe side.",
	8: "The town's gone quiet, have you noticed? People are whispering. I'm going to have to be twice as loud to make up for it.",
	11: "I woke up and there was no tune in my head. None at all. I lay there, listening to nothing. Bliss.",
}
const GIFT := {
	"herb": "Violets. Did you know you can eat them? I shan't. I'll wear them tonight, and everyone will wonder who they're from.",
	"good": "Oh, you wicked girl. That's lovely. I'm going to be insufferable about it at supper.",
	"fine": "You thought of me. That's the part I'm keeping.",
	"again": "Again? Wildflower, leave something for the encore.",
}
const HOME := ["You're back, and you're in one piece! I had a ballad half written about you. I'll have to change the ending.", "There she is! I've been so calm. Ask anybody. No, don't ask the band."]
const BARK := ["Wildflower!", "Mind the trailing hem, darling.", "La, la, la. Oh, hello!"]
const BARK_LOVE := ["There's my third row.", "Hello, gorgeous."]
const ORDER := {
	"mending_draught": "It's the gate again, Wildflower. I've a matinee. Have you something to mend it?",
	"dreamless_sleep": "I've had that tune going round for three nights. I'd like one night off. Just the one. I'll go back to it, I promise.",
}
## Across the counter, as Explorers.PEOPLE has it.
const SHOP := {
	"hello": ["Wildflower! No, don't stop. I love to watch somebody else work.",
		"Hello, Wildflower. I'm not here. If the tailor asks, I'm not here."],
	"back": ["The last one was a little murky, Wildflower. So was my second act. We don't speak of either.",
		"The last one was a triumph. I hit a note on Thursday that made a man drop his pie."],
	"yes": "Wonderful. I'll hum. You won't even notice me. Everybody notices me.",
	"wait": "Oh, I'm used to waiting. I've stood behind more curtains than a draught.",
	"bye": "No? Then I'll whisper the whole show and call it art.",
	"up": "Oh, go on. What's money? It's only the rent.",
	"down": "Wildflower. I'm a singer. This is all the money there has ever been.",
	"hand": ["It's a little cloudy. Well, so am I before noon.", "Lovely. That's the one.",
		"Look at that. It catches the light better than I do, and I've had lessons.",
		"Hush. Listen. There's a note in it. You've brewed a perfect A, Wildflower."],
}
const THANKS := "Vile. Exquisite. Thank you, Wildflower. I'll leave your name at the door."
const HEARD := "So somebody else has got the third row. Good. No, truly, good. I'm going to go and sing something very sad, very well, and then I'll be fine."
const LATE := [
	["thess", "You've got something to say. I know that breath. That's the breath you take before a high note."],
	["", "You tell her. You don't do it well. You start in the middle."],
	["thess", "No, don't fix it. Don't you dare fix it. That's the best thing anyone's ever said to me, and it didn't even scan.", "surprised"],
	{"kiss": "She kisses you before you can get to the second verse. There's a cart going by, and a man selling fish, and neither of you hears a thing."},
	["thess", "Now, that's how you end a song.", "joy"],
]
const PART := [
	["thess", "Ah. That's the last chorus, isn't it? I thought I heard it coming.", "sorrow"],
	["thess", "Don't look like that. It was a lovely song. They aren't any worse for having an end. I ought to know.", "sorrow"],
	["thess", "Keep the seat. I mean it. I'll sing to somebody else, but nobody else gets the cushion.", "soft"],
]
const EVENINGS := [
	[["", "She takes her hair down, and you brush it. It takes most of an hour. She tells you terrible stories about tenors."],
		["thess", "He held that note so long, they had to change the scenery round him.", "fun"]],
	[["", "She teaches you the easy part, and you sing it into the cauldron together, for the echo."],
		["thess", "You're getting better. Oh, that's a shame. I liked it awful.", "soft"]],
	[["", "She lies on the counter and looks at the ceiling, and sings whatever you point at. There's a ballad about a ladle now. It has nine verses."],
		["thess", "Oh, ladle, my ladle, so deep and so true.", "fun"]],
]
