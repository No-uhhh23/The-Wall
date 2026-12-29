class_name PeopleLines
extends RefCounted
## Everything the regulars say. Edit the words here; PeopleMind picks and
## combines them from each person's mood, their opinion of you, what they
## remember you doing, and who else is around.
##
## Speaker tokens in scenes: "@" = the person whose scene it is, "@a" / "@b"
## = the two sides of a quarrel. {you} = the player's class name for them.

## Greetings by how they feel about you: foe, wary, neutral, friendly, friend.
const GREET := {
	"ardan": {
		"foe": ["Walk on. I've nothing for you but the edge of this.", "You again. Keep your hands where I can see them."],
		"wary": ["Hm. You.", "Say it quick. I've a blade to oil."],
		"neutral": ["Another fresh face. They come up that cliff by the dozen. Hm.", "Ardan Vey. Forty crossings. You'll want to make it forty-one before you talk to me like a veteran."],
		"friendly": ["There's the one who doesn't flinch. Good.", "Back in one piece. Hm. That's a habit worth keeping."],
		"friend": ["Sit, if you like. The ale's bad and the company's worse, but the wall's quiet tonight.", "I'd cross with you blind. Don't make me regret saying it."],
	},
	"kes": {
		"foe": ["Oh, it's you. I'd say lovely to see you but I only lie for money.", "Careful, darling. Accidents happen in crowds."],
		"wary": ["Mm. Patting your pockets already? Smart.", "I'm busy being innocent. Come back later."],
		"neutral": ["Kes. Just Kes. The rest of the name's on a warrant somewhere.", "New in town? Keep your purse in front. Not that I'd know why."],
		"friendly": ["My favourite mark! I mean friend. I mean friend.", "There you are. I saved you a seat and only stole a little of your ale."],
		"friend": ["You know what I like about you? You've never once asked me to give anything back.", "If anyone in this town picks your pocket, it'll be me, and I'll put it back. Probably."],
	},
	"ottoline": {
		"foe": ["I pray for you. I'm told it's what we do for the lost.", "The Cathedral's door is open to everyone. Mine isn't."],
		"wary": ["I've heard what you've been doing out there. I'm still deciding what to make of it.", "Peace be on you. Try to keep it."],
		"neutral": ["Sister Ottoline. If you come back bleeding, you come to me first, not the bottle.", "Welcome, Kindled. Mind your step. The cobbles are older than the prayers."],
		"friendly": ["You look well. Truly. It's rare enough up here that I notice.", "Ah, my favourite patient. Meaning you've stopped needing me."],
		"friend": ["I lit a candle for you this morning. Don't make me light the other kind.", "Come. Sit. Tell me something good that happened beyond the Wall. I collect them."],
	},
	"dorran": {
		"foe": ["I've a ledger of names. Yours is in it.", "Move along, citizen. Slowly."],
		"wary": ["Captain Ashby. Retired. Watching.", "Keep to the law of the outpost and we'll get along."],
		"neutral": ["Ashby. I kept the peace in three cities. This one's smaller and louder.", "No blades out inside the walls. No exceptions. That's not a threat, it's a courtesy."],
		"friendly": ["Good to see an honest face. Fewer of those than you'd think.", "You keep your word. I've noticed. I notice everything."],
		"friend": ["If you ever need someone at your back, you've got a captain. Retired or not.", "At ease. You've earned it."],
	},
	"mordecai": {
		"foe": ["Ah. The disappointment. Do browse elsewhere.", "Whatever you're selling, I'm not buying. Whatever you're asking, the answer is the same."],
		"wary": ["Mm. You're the one who keeps getting in the way of profit.", "Mordecai Thrale. I'd shake your hand but I like my rings."],
		"neutral": ["Relics, curios, very old things with very new prices. Mordecai Thrale, at your service.", "The dead don't need their crowns. I simply find them a second owner."],
		"friendly": ["A sensible person. Do you know how rare that is?", "For you, the special price. It's the same price, but I'll say it warmly."],
		"friend": ["You've a good eye and a quiet tongue. I'd trust you with the catalogue. Not the key. The catalogue.", "My friend. Come, I've found something that's still humming."],
	},
	"pell": {
		"foe": ["I don't... I don't want trouble with you. I don't want anything with you.", "Go on, then. I'm not singing for you."],
		"wary": ["Oh. Hello. You've got a look about you lately. Not a good look.", "Pell. Pell Brightwater. I'm keeping my distance, nothing personal. It's personal."],
		"neutral": ["Pell Brightwater, at your service! Mostly the drinking part of the service.", "You look like someone who could use a song. No? Nobody ever does."],
		"friendly": ["There's my favourite! Round's on me. Well. Round's on my tab, which is on Madge.", "You made it back! I wrote a verse about you. It doesn't rhyme yet."],
		"friend": ["You know, you're the only one up here who laughs at my jokes on purpose.", "Whatever's out there, we'll drink to it after. That's a promise and a threat."],
	},
	"wren": {
		"foe": ["P-please don't... I'll just, I'll go this way.", "I don't want to talk to you."],
		"wary": ["Oh. Um. Hello. I was just leaving. Forever. Or for now.", "I'm sorry, I'm busy. With. Things."],
		"neutral": ["Oh! Sorry, I was counting. Wren Ashdown. I'm mapping the beyond. Badly, so far.", "Did you come in by the Steppe shaft? Was the river where I drew it? No one ever tells me."],
		"friendly": ["You came back! I updated your route on my map. With a little star.", "I have so many questions. Only six of them are about monsters."],
		"friend": ["I named a hill after you. Don't tell Ilse, it's not official.", "When I'm with you I forget to be frightened. Mostly. Some."],
	},
	"grenn": {
		"foe": ["Look who it is. Meat with legs.", "Go on, walk past. I'll see you on the other side of the Wall, where there's no law."],
		"wary": ["What're you staring at?", "Grenn Halvard. You've heard of me. Everyone has."],
		"neutral": ["Fresh blood. Means fresh packs soon. Lucky me.", "They call me the Butcher. I don't mind. It's honest work."],
		"friendly": ["Ha! There's the one with some spine. Drink with me.", "You're less useless than the rest of this flock."],
		"friend": ["You and me, we're the only ones up here who know how the world really works.", "Anyone gives you trouble, you point. I'll do the rest."],
	},
	"seraphine": {
		"foe": ["You. I would duel you, but you'd find a way to cheat.", "Out of my light."],
		"wary": ["Seraphine Duval. You may have heard the name. You may also forget it.", "Yes? Be brief. Brevity is a form of elegance."],
		"neutral": ["Seraphine Duval, of the Duval blades. Do try not to stare at the scar, it's very old and very interesting.", "A sword is a sentence. Most people up here mumble."],
		"friendly": ["You fight with some grace. Some. I'm being generous.", "Ah, someone worth a conversation."],
		"friend": ["You've earned the right to call me Sera. Use it sparingly.", "If anyone questions your honour, I'll answer for you. With steel."],
	},
	"tam": {
		"foe": ["I used to look up to you. Not any more.", "Leave me alone."],
		"wary": ["Oh. You. I heard some things. Are they true?", "Hi. I'm... I'm not supposed to talk to you, Sister says."],
		"neutral": ["Hi! Tam Fennick! This is my first season! Is it yours? Have you seen a dragon?", "Is it true there are floating islands? Sister Ottoline says not to believe everything Pell says."],
		"friendly": ["It's you! Did you fight anything? What did it look like? Was it huge?", "I'm practising my spear every day. Watch! No, don't watch. Later."],
		"friend": ["When I'm grown I want to be exactly like you. Maybe taller.", "I'd follow you anywhere. Even the Mirefen. Even the bit with the leeches."],
	},
	"madge": {
		"foe": ["Shop's shut, love. For you, permanently.", "Your coin's no good here, and believe me, that hurts me to say."],
		"wary": ["Hmm. Margery Coyle. You can look. Touching costs extra.", "Prices went up. Just now. Just for you."],
		"neutral": ["Madge Coyle. Buy low, sell up here. That's the whole philosophy.", "Need anything? I've got everything, and what I don't have, I've got a cousin."],
		"friendly": ["My best customer! Well. My most entertaining one.", "For you, a discount. Small one. Don't tell Pell, he'll want it too."],
		"friend": ["You ever need a loan, you come to Madge. Mates' rates. Practically criminal.", "I'd stake my whole stall on you. Not the cart. The stall."],
	},
	"jory": {
		"foe": ["Get out of my sight before I mistake you for something with fur.", "Not a word. Not one."],
		"wary": ["Jory. Don't need to know yours.", "Hrm. Another one who'll be dead by spring."],
		"neutral": ["Trails change every season out there. Them that remember last year's trail don't come back.", "Old Jory Thistle. Trapper. Don't touch the snares, don't touch the dog. Oh. No dog. Not any more."],
		"friendly": ["Hrm. You're still alive. Better than most.", "You've got sense. Rare. Like a white stag. Like a quiet bard."],
		"friend": ["You're all right. Don't let it go to your head.", "If I'd a dog again, I'd let you walk it. That's the highest thing I can say."],
	},
}

## Generic greetings for the story cast (their own story talks still win).
const GREET_ANY := {
	"foe": ["I've nothing to say to you.", "Go away."],
	"wary": ["Hm. You.", "Yes?"],
	"neutral": ["Hello, Kindled.", "Mind how you go."],
	"friendly": ["Good to see you.", "Ah, you're back."],
	"friend": ["My friend. Sit a while.", "Always glad to see you."],
}

## What they say when you ask how things are: by mood (low, mid, high).
const MOOD := {
	"low": [
		"Bad day. The Wall's been grinding all night, and so have my teeth.",
		"Lost a friend's trail out past the Steppe. Don't ask.",
		"Prices are up, luck is down, and the ale's gone sour. So, normal.",
	],
	"mid": [
		"Same as ever. Wind, stone, and fools coming up the cliff.",
		"Quiet. I don't trust quiet.",
		"Can't complain. Well. I can. I'm choosing not to.",
	],
	"high": [
		"Good! Came back with a full pack and all my fingers.",
		"The sun hit the Wall just right this morning. You'd almost call it pretty.",
		"Never better. Something's going right, which means something's about to go wrong.",
	],
}

## Bits of personality they add on top: by trait, start or end of a line.
const QUIRK := {
	"ardan": {"end": [" Hm.", ""]},
	"kes": {"start": ["Darling, ", "Ooh, ", ""]},
	"ottoline": {"end": [" Bless you.", ""]},
	"dorran": {"start": ["Citizen, ", ""]},
	"mordecai": {"start": ["Mm. ", ""]},
	"pell": {"end": [" Ha!", " Hic.", ""]},
	"wren": {"start": ["Um, ", "Oh! ", ""]},
	"grenn": {"end": [" Heh.", ""]},
	"seraphine": {"start": ["Naturally, ", ""]},
	"tam": {"end": [" It's brilliant!", ""]},
	"madge": {"end": [", love.", ""]},
	"jory": {"start": ["Hrm. ", ""]},
}

## They remember. Lines about the last thing you did that they cared about.
## Two moods each: pleased (it made them like you more) and cross (less).
const MEMORY := {
	"brave": {"pleased": "Heard you stood your ground out there. Good.", "cross": "Heard you went charging in like a fool. Bravery's cheap. Coming back costs."},
	"coward": {"pleased": "You ran. Smart. The dead don't get to be proud.", "cross": "They say you ran. Left them to it."},
	"mercy": {"pleased": "You showed mercy. People talk about that.", "cross": "Mercy, out there? It gets you stabbed in the back."},
	"ruthless": {"pleased": "Heard you left someone face down beyond the Wall. That's how it's done.", "cross": "I heard what you did to that adventurer. Out there or not, that was murder."},
	"generous": {"pleased": "You're generous. People remember that.", "cross": "Giving it all away? You'll be poor and loved. Mostly poor."},
	"stingy": {"pleased": "Kept it all for yourself. Sensible.", "cross": "Kept the whole haul, did you? I'll remember that."},
	"honor_duel": {"pleased": "That duel was clean. I respect clean.", "cross": "You won that duel. Don't expect me to clap."},
	"robbed": {"pleased": "Took their pack and never looked back. Ha.", "cross": "You picked a dead adventurer's pack clean. They had people up here, you know."},
	"robbed_friend": {"pleased": "", "cross": "You robbed one of us. One of OURS."},
	"law": {"pleased": "You keep the outpost law. Good.", "cross": "You crawl to the wardens a lot, don't you?"},
	"rule_bent": {"pleased": "You know when a rule's just a suggestion. I like that.", "cross": "You think the rules don't apply to you."},
	"faith": {"pleased": "I heard you stood with the Shrine.", "cross": "Running errands for the Shrine now?"},
	"coin": {"pleased": "You know the value of a thing. Good.", "cross": "Everything's a price to you, isn't it?"},
	"grave_robbing": {"pleased": "You've a knack for finding old things.", "cross": "Digging in tombs. The dead remember, you know."},
	"abandoned": {"pleased": "", "cross": "You left me out there. I'll not forget it."},
	"saved": {"pleased": "You pulled me out of that. I owe you.", "cross": ""},
	"sided_against": {"pleased": "", "cross": "You took their side. Fine. Now you know where I stand."},
	"sided_with": {"pleased": "You stood with me. In front of everyone. I won't forget it.", "cross": ""},
	"gift": {"pleased": "Still got that thing you gave me. Keep meaning to say thanks.", "cross": "That gift. Was it a joke?"},
	"fought_together": {"pleased": "Good crossing, that last one. We should do it again.", "cross": ""},
	"strength": {"pleased": "You're getting strong. I like strong.", "cross": ""},
	"clever": {"pleased": "That was clever, what you did.", "cross": "Too clever by half, you are."},
	"preachy": {"pleased": "", "cross": "You lecture people now?"},
	"fun": {"pleased": "That was a good night, wasn't it?", "cross": "Waste of a night, that."},
	"flattery": {"pleased": "You said kind things. I remember kind things.", "cross": ""},
	"reckless": {"pleased": "", "cross": "Dying out there and walking home like it's nothing. It's not nothing."},
	"sent_home": {"pleased": "Twice on my knees in one trip. Next time I stay standing, you'll see.", "cross": ""},
	"betrayed": {"pleased": "", "cross": "We're done. You know why."},
}

## What they think of someone else, by their bond: hate, dislike, meh, like, love.
const OPINION := {
	"hate": ["{other}? Don't say that name to me.", "If {other} fell off the cliff I'd go and look. To make sure."],
	"dislike": ["{other}. Hm. Not my sort.", "I keep my distance from {other}. Wise people do."],
	"meh": ["{other}? We nod. That's about it.", "Never had much to do with {other}."],
	"like": ["{other}'s all right. Better than most up here.", "{other}? Good sort. Bit odd. Good sort."],
	"love": ["{other}? I'd walk into the Mirefen for {other}. Twice.", "{other}'s the best of us. Don't tell them I said so."],
}

## Joining you, or not.
const INVITE := {
	"yes": [
		"Aye. I'll be at the Wall gate. Don't keep me waiting.",
		"Thought you'd never ask. Let me grab my things.",
		"Together, then. Whatever's out there, it's having a bad day.",
	],
	"not_enough": [
		"Cross with you? I barely know you.",
		"Earn it first. Then ask again.",
		"Ha. No.",
	],
	"rival": "Not with {other} along. Pick, {you}. It's them or me.",
	"full": "You've two at your back already. Three's a crowd and four's a funeral.",
	"night": "At night? No. Ask me at sunrise.",
	"away": "I'm heading out on my own run today. Next time.",
	"leave": [
		"Fair enough. I'll be around.",
		"Right. Shout when you need a blade.",
	],
}

## Out beyond the Wall.
const RAID := {
	"start": ["Stay close. Watch the treeline.", "Right. Let's earn our supper.", "I'll take the left. Don't die on the right."],
	"kill": ["Down it goes!", "That's one.", "Next!", "Ha! Did you see that?"],
	"hurt": ["I'm hit! Cover me!", "Bleeding here!", "That one bites!"],
	"down": ["I'm down! Help me up!", "My legs won't hold me. Over here!", "I can't stand. Give me a hand!"],
	"up": ["I thought that was it. Thank you.", "On my feet. I owe you one.", "Good hands, those. Let's finish this."],
	"alone": ["I'm up. Slowly.", "Still in one piece. Just about."],
	"out": "That's twice. I'm done for today. See this through, then I'm going home.",
	"goes_home": ["I'll walk back while I still can. See you at the outpost.", "No more for me today. Come home in one piece."],
	"you_hurt": ["You're hurt! Fall back to me!", "Drink something, you look grey!", "On your left, I've got you!"],
	"pack_safe": "I've got your pack. Wake up at the outpost and come find me, I'll hand it back.",
	"pack_stolen": "Sorry, {you}. A pack's a pack. Nothing personal.",
	"turn": ["That's enough. I've had enough of you.", "You think I'd keep walking with you after that?"],
	"ambush": ["No law out here, {you}. No law at all.", "Remember me? I remember you.", "This is for what you did."],
	"cavalry": ["Hold on! I'm coming!", "Heard the noise from the ridge. Thought it'd be you.", "Get behind me!"],
	"home": ["Good run. Drinks are on you.", "We made it. Mostly in one piece.", "Home. Feel that? That's the Wall, not caring. Lovely."],
}

## A share of the haul, asked on the way home.
const SHARE_ASK := "Good haul out there. {gold} gold's worth, by my count. We split it fair, yes?"
const SHARE_OPTIONS := ["Split it fairly ({half} gold to you)", "Here, take a bit more ({more} gold)", "It's mine. I carried it."]
const SHARE_REPLY := {
	"fair": "Fair's fair. Pleasure doing business.",
	"more": "Now that's a friend. I'll not forget it.",
	"keep": "...Right. I see how it is.",
}

## Waking to find a foe has been at your things.
const THEFT := [
	"Someone was in your things while you slept. A smell of {thief}'s pipe smoke, and {what} gone.",
	"The lock on your chest is scratched bright. {what} is missing. Down the hall, {thief} is whistling.",
	"{What} is gone. On the floor, one of {thief}'s calling cards. They wanted you to know.",
]
const THEFT_HINT := "By outpost law you may challenge {thief} to a duel ({duel_challenge}) to win it back."

const TIER_UP := {
	"friendly": "{name} has warmed to you.",
	"friend": "{name} now counts you a friend. Ask them to cross the Wall with you.",
	"sworn": "{name} would die for you. They'll come running if you're in trouble beyond the Wall.",
}
const TIER_DOWN := {
	"wary": "{name} has started keeping an eye on you.",
	"foe": "{name} now counts you an enemy. Watch your back beyond the Wall, and your things in town.",
	"nemesis": "{name} has sworn to ruin you.",
}

## Making up with a foe costs something.
const MAKE_PEACE_ASK := "You want to make peace? Words are cheap. {gold} gold isn't."
const MAKE_PEACE_YES := "...Fine. It's a start. Don't think it's forgotten."
const MAKE_PEACE_NO := "Then we've nothing more to say."

## Barks when you walk past, by how they feel about you.
const BARK := {
	"foe": ["*spits*", "Watch it.", "Keep walking.", "Coward.", "Thief."],
	"wary": ["Hm.", "...", "Mind yourself."],
	"neutral": ["Morning.", "Wind's up.", "Fine day for it.", "Mm."],
	"friendly": ["Hey!", "Good to see you!", "Back again?", "Ho there!"],
	"friend": ["There's my favourite!", "Oi! Drinks later?", "Looking strong!", "Safe crossing, friend."],
}
## Rivals sniping when they pass each other.
const SNIPE := [
	"{other}. Still breathing, I see.",
	"Smells like {other} in here.",
	"Keep walking, {other}.",
	"Oh look. {other}.",
]


# ---------------------------------------------------------------- scenes
## Personal scenes, two per regular. need: talks (times you've chatted),
## min (affinity at least), after (scene done), rivals (these two still at odds),
## before (side quest that settles the matter, not finished yet).
## options: text, reply (lines), fx (affinity changes by key; "@" = them),
## tags (reputation: everyone reacts by their traits), gold (+/-), item, flag.

const SCENES := {
	"ardan_1": {"who": "ardan", "need": {"talks": 1, "rivals": ["ardan", "grenn"]},
		"title": "Ask about the sword on Grenn's hip",
		"lines": [["@", "You saw it. Everyone sees it. Silver guard, wolf on the pommel."], ["@", "My brother Corwen's. Grenn says he found it. He found it on Corwen, before Corwen was cold."]],
		"ask": "I'm not asking you to do anything. I'm asking what you'd do.",
		"options": [
			{"text": "Challenge him. Win it back by the law of the outpost.", "reply": [["@", "Aye. That's what I'd say too, if I were younger and stupider. Hm. Maybe I'm not old enough yet."]], "fx": {"@": 12, "grenn": -6}, "tags": ["honor_duel"]},
			{"text": "Let it go. Your brother's gone either way.", "reply": [["@", "...Easy words. You've never buried anyone up here."]], "fx": {"@": -8, "grenn": 4}, "tags": []},
			{"text": "I'll get it back for you.", "reply": [["@", "You'd do that? ...Hm. If you do, I'm in your debt. And I pay my debts."]], "fx": {"@": 15, "grenn": -10}, "flag": "ardan_sword_promise"},
		]},
	"ardan_2": {"who": "ardan", "need": {"min": 35, "after": "ardan_1"},
		"title": "Ardan wants to go back for Corwen",
		"lines": [["@", "The Ashmaw's den. The Ashen Reach. That's where Corwen fell."], ["@", "I've never gone back. Forty crossings, and I've walked round that ridge every time."]],
		"ask": "Will you come with me? Not for loot. To bury him.",
		"options": [
			{"text": "I'll walk with you. Whatever's in that den.", "reply": [["@", "Then I'll take the front. It's my brother. You take my back."], ["@", "Thank you. I don't say that much. Hm."]], "fx": {"@": 20, "dorran": 5, "tam": 5}, "tags": ["brave"], "flag": "ardan_den_oath"},
			{"text": "The dead can wait. The living need gold.", "reply": [["@", "Forget I asked."]], "fx": {"@": -18}, "tags": ["coin"]},
		]},
	"kes_1": {"who": "kes", "need": {"talks": 1},
		"title": "Kes has a 'business opportunity'",
		"lines": [["@", "Little job. Madge keeps a cash box under her stall. Under the loose board. Under the other loose board."], ["@", "You keep her talking, I do the rest. Half each. Nobody gets hurt. Madge doesn't even count properly."]],
		"ask": "In, or out?",
		"options": [
			{"text": "I'm in. Talk to Madge, then split the take.", "reply": [["@", "Knew I liked you."], ["", "Kes is gone and back in the time it takes Madge to explain her cousin's prices. A purse lands in your pocket."]], "fx": {"@": 15, "madge": -15, "pell": -5, "dorran": -8}, "tags": ["rule_bent"], "gold": 35},
			{"text": "No. And leave Madge alone.", "reply": [["@", "Ugh. Fine. Good. Whatever. You're very boring."]], "fx": {"@": -6, "madge": 6}, "tags": ["law"]},
			{"text": "I'll tell Captain Ashby.", "reply": [["@", "Oh, you wouldn't. ...You would. Right. Noted. Noted forever."]], "fx": {"@": -20, "dorran": 12, "mordecai": -5}, "tags": ["law"]},
		]},
	"kes_2": {"who": "kes", "need": {"min": 35, "after": "kes_1"},
		"title": "Kes's warrant",
		"lines": [["@", "So. Ashby still has that warrant. Signed by a duke who's been dead six years."], ["@", "If it went missing, nobody would ever know I was anyone. I could be Kes. Just Kes. For good."]],
		"ask": "His coat hangs by the Warden Lodge door. Will you lift it for me?",
		"options": [
			{"text": "Consider it gone.", "reply": [["", "Dorran's coat is heavy with buttons and duty. The warrant is in the inside pocket, folded very carefully."], ["@", "You... actually did it. Nobody's ever done anything for me without wanting something. Do you want something? You can have something."]], "fx": {"@": 25, "dorran": -25, "ardan": -6}, "tags": ["rule_bent"], "flag": "kes_free"},
			{"text": "Talk to him instead. People change.", "reply": [["@", "People change. Wardens don't. ...But fine. I'll try. If he arrests me, I'm haunting you."]], "fx": {"@": 5, "dorran": 6}, "tags": ["mercy"], "flag": "kes_talk_dorran"},
			{"text": "No. You did what you did.", "reply": [["@", "Right. Course. Silly me."]], "fx": {"@": -15, "dorran": 6}, "tags": ["law"]},
		]},
	"ottoline_1": {"who": "ottoline", "need": {"talks": 1},
		"title": "Sister Ottoline needs moonmoss",
		"lines": [["@", "The Cathedral's out of moonmoss. Without it, the next poor soul who comes back half-dead stays that way."], ["@", "Mordecai has a sack. He wants twenty gold for it. Twenty. For moss."]],
		"ask": "Would you buy it from him? I'll pay you back when I can. Which is... eventually.",
		"options": [
			{"text": "Here's twenty gold. Don't worry about paying it back.", "need_gold": 20, "reply": [["@", "Bless you. Truly. Someone will live because of this, and they'll never know your name."]], "fx": {"@": 16, "tam": 5, "mordecai": 4}, "tags": ["generous", "mercy"], "gold": -20},
			{"text": "I'll talk him into giving it free.", "reply": [["@", "Ha. Good luck. He'd charge the sun for daylight."], ["", "Mordecai listens, sighs, and hands over the sack. 'Tell her it's a donation. Tell her loudly.'"]], "fx": {"@": 10, "mordecai": -4}, "tags": ["clever"]},
			{"text": "Moss isn't my problem.", "reply": [["@", "No. I suppose it isn't. Not yet."]], "fx": {"@": -10}, "tags": ["stingy"]},
		]},
	"ottoline_2": {"who": "ottoline", "need": {"min": 35, "after": "ottoline_1"},
		"title": "Ottoline asks about Mordecai's relics",
		"lines": [["@", "Mordecai's newest piece. A crown, from the barrow in the Deepwood. There's still a name scratched inside it."], ["@", "Those people were buried with what they loved. He sells it to whoever pays most."]],
		"ask": "I mean to stand outside his door and tell every buyer where it came from. Will you stand with me?",
		"options": [
			{"text": "I'll stand with you.", "reply": [["@", "Then we'll stand. Rain or not."], ["", "Two buyers walk away. Mordecai watches from his window, very still."]], "fx": {"@": 20, "mordecai": -20, "kes": -6, "quillon": -6, "maren": 6}, "tags": ["faith"], "flag": "ottoline_vigil"},
			{"text": "The dead don't need crowns.", "reply": [["@", "Spoken like him. I'll pray for both of you."]], "fx": {"@": -15, "mordecai": 12}, "tags": ["grave_robbing"]},
		]},
	"dorran_1": {"who": "dorran", "need": {"talks": 1},
		"title": "Captain Ashby asks a favour",
		"lines": [["@", "Something's going missing from the Stash House. Small things. A ring here, a purse there."], ["@", "I have suspicions. I always have suspicions. I need evidence."]],
		"ask": "Keep your eyes open for me?",
		"options": [
			{"text": "Of course, Captain.", "reply": [["@", "Good. Report anything. Anything."]], "fx": {"@": 10, "kes": -5}, "tags": ["law"]},
			{"text": "You mean Kes. Just say Kes.", "reply": [["@", "I said what I said. ...Yes. I mean Kes."]], "fx": {"@": 6, "kes": -10}, "tags": ["law"]},
			{"text": "I'm not your informer.", "reply": [["@", "No. You're not. Noted."]], "fx": {"@": -8, "kes": 6}, "tags": ["rule_bent"]},
		]},
	"dorran_2": {"who": "dorran", "need": {"min": 35, "after": "dorran_1"},
		"title": "Dorran is offered a post",
		"lines": [["@", "Warden Hask wants me to command the Wall gate. Real authority. Real rules."], ["@", "First order, he says: search every pack that comes back through the shafts. For the outpost's safety."]],
		"ask": "Should I take it?",
		"options": [
			{"text": "Take it. Somebody honest should hold that gate.", "reply": [["@", "Then I will. And I'll be fair. You have my word."]], "fx": {"@": 15, "hask": 8, "kes": -12, "grenn": -10, "mordecai": -8}, "tags": ["law"], "flag": "dorran_gate"},
			{"text": "Searching every pack? That's not safety, that's a toll.", "reply": [["@", "...Hm. You may be right. I'll tell Hask no searches, or no captain."]], "fx": {"@": 8, "kes": 8, "grenn": 4}, "tags": ["rule_bent"]},
		]},
	"mordecai_1": {"who": "mordecai", "need": {"talks": 1},
		"title": "Mordecai wants a barrow mapped",
		"lines": [["@", "There's a barrow in the Deepwood. Sealed. Untouched. Exquisitely unprofitable while it stays that way."], ["@", "Wren Ashdown has it on one of her maps. She won't sell it to me. She might give it to you."]],
		"ask": "Charm the map out of her. I'll pay you well.",
		"options": [
			{"text": "Fine. Thirty gold.", "reply": [["@", "Thirty it is. Pleasure."], ["", "Wren hands you the map, trusting. Mordecai counts out the coins without looking."]], "fx": {"@": 14, "wren": -14, "ottoline": -8}, "tags": ["grave_robbing", "coin"], "gold": 30},
			{"text": "No. Leave the dead alone.", "reply": [["@", "Ah, a moralist. How expensive for you."]], "fx": {"@": -8, "ottoline": 6, "wren": 4}, "tags": ["faith"]},
		]},
	"mordecai_2": {"who": "mordecai", "need": {"min": 35, "after": "mordecai_1"},
		"title": "Mordecai's ledger",
		"lines": [["@", "I keep a ledger. Who sold me what, and where they found it."], ["@", "Some of the names in it would surprise you. Some of them pray very loudly in the Cathedral."]],
		"ask": "A copy could be yours. Leverage is the only currency that never loses value. Interested?",
		"options": [
			{"text": "I'll take it. Knowledge is power.", "reply": [["@", "Now you understand this town."]], "fx": {"@": 15, "ottoline": -6}, "tags": ["clever"], "flag": "has_ledger"},
			{"text": "Burn it, Mordecai.", "reply": [["@", "Burn it? You'd ruin me with a kindness. ...I'll think about it."]], "fx": {"@": -6, "ottoline": 4}, "tags": ["mercy"]},
		]},
	"pell_1": {"who": "pell", "need": {"talks": 1},
		"title": "Pell owes Madge money",
		"lines": [["@", "Small problem. Madge says I owe her forty gold. I say thirty. The ledger says forty. The ledger's biased."], ["@", "She's not angry. She's never angry. She's just... looking at me."]],
		"ask": "Could you lend me a little? Just till my luck turns. It turns. It always turns.",
		"options": [
			{"text": "Here, twenty gold. Pay Madge.", "need_gold": 20, "reply": [["@", "You're a saint. A real one. Not like the Sister. I mean she's a real one too. Ha!"]], "fx": {"@": 16, "madge": 6}, "tags": ["generous"], "gold": -20},
			{"text": "Stop drinking and you'll stop owing.", "reply": [["@", "...That's fair. That's horribly fair."]], "fx": {"@": -6, "jory": 5, "ottoline": 4}, "tags": ["preachy"]},
			{"text": "Let's drink to your luck instead.", "reply": [["", "It's a long night. Pell sings. You sing. Somebody throws a boot. It is, by any measure, a good night."]], "fx": {"@": 12, "madge": -4, "jory": -6}, "tags": ["fun"], "gold": -5},
		]},
	"pell_2": {"who": "pell", "need": {"min": 35, "after": "pell_1", "rivals": ["jory", "pell"]},
		"title": "Pell wants to make it right with Jory",
		"lines": [["@", "Jory's dog. Bramble. I think about her a lot, you know. More than he'd believe."], ["@", "I found a pup on the Steppe. Grey, one ear up. Looks a lot like her."]],
		"ask": "Would you give it to him? He won't take anything from me.",
		"options": [
			{"text": "I'll take it to him. And I'll tell him it's from you.", "reply": [["@", "He'll throw it at your head. The pup, not... well, maybe both."], ["", "Jory looks at the pup for a long time. He doesn't throw anything."]], "fx": {"@": 15, "jory": 12}, "tags": ["mercy"], "flag": "jory_pup"},
			{"text": "Some wounds don't close. Leave it.", "reply": [["@", "Yeah. Yeah. You're probably right."]], "fx": {"@": -6}, "tags": []},
		]},
	"wren_1": {"who": "wren", "need": {"talks": 1},
		"title": "Wren's map of the beyond",
		"lines": [["@", "I'm drawing the first honest map of the land beyond. Not the tavern version. The real one."], ["@", "But every crossing, the trails move. Things grow. Things... walk."]],
		"ask": "If I give you blank pages, would you sketch what you see out there?",
		"options": [
			{"text": "Happy to. You'll have the best map in the outpost.", "reply": [["@", "Oh! Oh, thank you. Here, I numbered the pages. Please don't get blood on page four."]], "fx": {"@": 15, "jory": 5, "ilse": 5}, "tags": ["clever"]},
			{"text": "What's it worth to you?", "reply": [["@", "Oh. Um. I have twelve gold? And a nice pencil?"]], "fx": {"@": -6, "madge": 4}, "tags": ["coin"], "gold": 12},
		]},
	"wren_2": {"who": "wren", "need": {"min": 35, "after": "wren_1"},
		"title": "Wren wants to cross the Wall",
		"lines": [["@", "I've been beyond once. For about a minute. Everything else I draw is from other people's stories."], ["@", "Jory says I'll die in a day. He's probably right. But I want to see one thing with my own eyes. The Frozen Falls."]],
		"ask": "Would you take me? I'll stay behind you. Very, very behind you.",
		"options": [
			{"text": "Stay close. I'll keep you safe.", "reply": [["@", "Really? Oh. Oh no. I have to pack. I've never packed for a monster."]], "fx": {"@": 20, "jory": -4}, "tags": ["brave"], "flag": "wren_brave"},
			{"text": "Jory's right. It's not for you.", "reply": [["@", "...No. I know. Thank you for being honest."]], "fx": {"@": -8, "jory": 8}, "tags": []},
		]},
	"grenn_1": {"who": "grenn", "need": {"talks": 1},
		"title": "Grenn is recruiting",
		"lines": [["@", "Here's how it works out there. Packs walk around on legs. Some legs belong to monsters. Some to people."], ["@", "I take the packs. Doesn't matter whose legs."]],
		"ask": "Run with me and you eat well. Or keep pretending there's rules past the Wall. Choose.",
		"options": [
			{"text": "I'll run with you.", "reply": [["@", "Ha! Knew it. You've got the look."]], "fx": {"@": 18, "ardan": -10, "wren": -8, "dorran": -8, "seraphine": 5}, "tags": ["ruthless"]},
			{"text": "I don't rob people.", "reply": [["@", "Then you'll be robbed. Your choice."]], "fx": {"@": -8, "ardan": 4}, "tags": ["mercy"]},
			{"text": "Touch anyone I know and I'll put you down.", "reply": [["@", "...Big words. I'll remember them. Will you?"]], "fx": {"@": -18, "ardan": 10, "wren": 8, "tam": 6}, "tags": ["brave"]},
		]},
	"grenn_2": {"who": "grenn", "need": {"min": 35, "after": "grenn_1", "rivals": ["ardan", "grenn"]},
		"title": "Grenn has a job for a friend",
		"lines": [["@", "Vey's getting old. Slow. He goes out alone every third day. Up in the Ashen Reach."], ["@", "One day he won't come back, and somebody'll find a nice greatsword. Why not us?"]],
		"ask": "You lead him to the ridge. I'll do the rest. Half the take.",
		"options": [
			{"text": "Deal.", "reply": [["@", "Ha! Now you're one of mine."]], "fx": {"@": 25, "ardan": -40, "dorran": -15, "tam": -15}, "tags": ["ruthless"], "flag": "betrayed_ardan"},
			{"text": "No. And I'm warning Ardan.", "reply": [["@", "Then you're on his side of the grave."]], "fx": {"@": -30, "ardan": 18, "dorran": 6}, "tags": ["honor_duel"]},
		]},
	"seraphine_1": {"who": "seraphine", "need": {"talks": 1},
		"title": "Seraphine wants a sparring partner",
		"lines": [["@", "Nobody in this town can hold a blade properly. Grenn swings it like a shovel. Ardan swings it like a grudge."], ["@", "You, though. Your footwork is... acceptable."]],
		"ask": "Spar with me. In the ring. Properly.",
		"options": [
			{"text": "Gladly. Let's see your famous blade.", "reply": [["@", "At last. Meet me at the duel ring. Challenge me there."]], "fx": {"@": 10}, "tags": ["honor_duel"], "flag": "sera_spar"},
			{"text": "Your footwork's 'acceptable' too.", "reply": [["@", "...Ha! Oh, I like you. I shouldn't. I do."]], "fx": {"@": 12}, "tags": ["flattery"]},
			{"text": "I don't fight for show.", "reply": [["@", "Then you'll never be good. Only alive."]], "fx": {"@": -6, "jory": 4}, "tags": []},
		]},
	"seraphine_2": {"who": "seraphine", "need": {"min": 35, "after": "seraphine_1", "before": &"sq_tin_sword"},
		"title": "The Duval blade",
		"lines": [["@", "My grandmother always told us how she lost the real Duval blade. Her last duel, beyond the Wall, at Sunscar Bastion."], ["@", "I let people think Madge cheated me because the truth is worse. I knew it was tin the moment I lifted it. I paid anyway. I wanted it to be hers."]],
		"ask": "Help me find the real one? And don't tell Madge I said she might be... less wrong than I claimed.",
		"options": [
			{"text": "Your secret's safe. We'll find it.", "reply": [["@", "Thank you. I've never said that out loud before. Any of it."]], "fx": {"@": 20}, "tags": ["honor_duel"], "flag": "sera_blade_hunt"},
			{"text": "You owe Madge an apology.", "reply": [["@", "...Yes. I know. Don't push me."]], "fx": {"@": 4, "madge": 12}, "tags": ["law"], "flag": "sera_apology"},
		]},
	"tam_1": {"who": "tam", "need": {"talks": 1},
		"title": "Tam wants advice",
		"lines": [["@", "Can I ask you something? Everyone says something different."], ["@", "Ardan says be brave. Jory says be careful. Kes says be quick. Grenn says be first."]],
		"ask": "What do you say?",
		"options": [
			{"text": "Be brave, but come home.", "reply": [["@", "Brave but come home. I'm writing that on my spear."]], "fx": {"@": 12, "ardan": 4, "ottoline": 4}, "tags": ["brave"]},
			{"text": "Be first. Take what you can.", "reply": [["@", "Like Grenn? ...Okay. I mean. If you say so."]], "fx": {"@": 4, "grenn": 6, "ottoline": -10, "ardan": -6}, "tags": ["ruthless"]},
			{"text": "Be kind. It's rarer than brave.", "reply": [["@", "Sister says that too! You're the second person. That makes it true."]], "fx": {"@": 10, "ottoline": 8}, "tags": ["mercy"]},
		]},
	"tam_2": {"who": "tam", "need": {"min": 35, "after": "tam_1"},
		"title": "Tam's first crossing",
		"lines": [["@", "Sister Ottoline says I'm not ready. But I'm never going to be ready if nobody lets me go."]],
		"ask": "Take me with you? Please? I'll carry everything. I'm very good at carrying.",
		"options": [
			{"text": "You're with me. Stay close.", "reply": [["@", "YES! I mean. Yes. Calmly. I accept calmly."]], "fx": {"@": 20, "ottoline": -8}, "tags": ["brave"], "flag": "tam_crossing"},
			{"text": "Ottoline's right. Next season.", "reply": [["@", "...Okay. Next season. You promise?"]], "fx": {"@": -4, "ottoline": 10}, "tags": ["law"]},
		]},
	"madge_1": {"who": "madge", "need": {"talks": 1},
		"title": "Madge needs a courier",
		"lines": [["@", "Got a crate of salve that's worth triple at the Bastion camps. Problem is, the Bastion's beyond the Wall, and I'm here, being charming."], ["@", "Carry it out, sell it on, bring me back my cut. Your cut's whatever you haggle above it."]],
		"ask": "Interested?",
		"options": [
			{"text": "Done. I'll carry it.", "reply": [["@", "Lovely. Don't drop it, don't drink it, don't die with it."]], "fx": {"@": 12}, "tags": ["coin"], "gold": 25},
			{"text": "I'm not your pack mule.", "reply": [["@", "Suit yourself, love. The mule gets paid, though."]], "fx": {"@": -5}, "tags": []},
		]},
	"madge_2": {"who": "madge", "need": {"min": 35, "after": "madge_1", "before": &"sq_tin_sword"},
		"title": "Madge and the Duval sword",
		"lines": [["@", "That sword I sold Duval. I'll be honest with you, since you've been honest with me."], ["@", "I didn't know it was tin. I found out after. I've been too proud to say so."]],
		"ask": "Should I give her the money back? It'll hurt. Business-wise. Soul-wise it'll be lovely.",
		"options": [
			{"text": "Give it back. It's the right thing.", "reply": [["@", "Ugh. Fine. You're a terrible influence. Thank you."]], "fx": {"@": 10, "seraphine": 15}, "tags": ["mercy"], "flag": "madge_refund"},
			{"text": "Keep it. She can't prove anything.", "reply": [["@", "That's what I was hoping you'd say. ...Is it bad that I'm disappointed?"]], "fx": {"@": 6, "seraphine": -12}, "tags": ["coin"]},
		]},
	"jory_1": {"who": "jory", "need": {"talks": 1},
		"title": "Jory's snares are being robbed",
		"lines": [["@", "Something's robbing my snares on the Wallwood edge. Not a fox. Foxes don't untie knots."]],
		"ask": "You're up early sometimes. Watch the trail for me.",
		"options": [
			{"text": "I'll keep watch.", "reply": [["@", "Hrm. Good."], ["", "At dawn you see Kes slip out of the Wallwood with two rabbits and a very innocent face."]], "fx": {"@": 10}, "tags": ["law"], "flag": "saw_kes_snares"},
			{"text": "It's probably a clever fox.", "reply": [["@", "Then I'll catch a clever fox. And skin it slowly."]], "fx": {"@": -4}, "tags": []},
		]},
	"jory_2": {"who": "jory", "need": {"min": 35, "after": "jory_1"},
		"title": "Jory teaches the old trails",
		"lines": [["@", "I don't teach. Never have. Teaching means people you care about walk into the wild thinking they know it."], ["@", "But you've lasted. So."]],
		"ask": "I'll show you the deer paths through the Deepwood. You don't show them to anyone. Ever. Swear it.",
		"options": [
			{"text": "I swear.", "reply": [["@", "Hrm. Then come before dawn. Wear quiet boots."]], "fx": {"@": 20, "wren": 4}, "tags": ["quiet"], "flag": "jory_trails"},
			{"text": "Wren should have them for her map.", "reply": [["@", "...She would, wouldn't she. Hrm. Maybe. Not yet."]], "fx": {"@": -6, "wren": 10}, "tags": ["clever"]},
		]},
}

## Quarrels between rivals: you can take a side, try to make peace, or walk away.
const DISPUTES := {
	"ardan_grenn": {"a": "ardan", "b": "grenn",
		"title": "Step into Ardan and Grenn's quarrel",
		"lines": [["@a", "Take it off. Now. It's not yours to wear."], ["@b", "Finders keepers, Vey. Want it? Come and take it. Oh wait, the law says no."], ["@a", "You. You've seen him. Tell him."]],
		"options": [
			{"text": "Side with Ardan: that sword belongs to his family.", "side": "a"},
			{"text": "Side with Grenn: what's found beyond is kept.", "side": "b"},
			{"text": "Settle it in the duel ring. Properly.", "side": "peace"},
		]},
	"ottoline_mordecai": {"a": "ottoline", "b": "mordecai",
		"title": "Step into Ottoline and Mordecai's argument",
		"lines": [["@a", "That crown was on a dead woman's head, Mordecai."], ["@b", "And now it'll be on a live one's. Resurrection, Sister. You should approve."], ["@a", "Tell him. Please."]],
		"options": [
			{"text": "Side with Ottoline: the dead deserve their rest.", "side": "a"},
			{"text": "Side with Mordecai: the dead don't need gold.", "side": "b"},
			{"text": "Give a share to the Cathedral and call it even.", "side": "peace"},
		]},
	"dorran_kes": {"a": "dorran", "b": "kes",
		"title": "Step in between Captain Ashby and Kes",
		"lines": [["@a", "Turn out your pockets, Marrow."], ["@b", "Make me, Captain. Oh wait. You're retired."], ["@a", "You. You're a witness. Did you see her at the Stash House?"]],
		"options": [
			{"text": "Side with Dorran: yes, I saw her.", "side": "a"},
			{"text": "Side with Kes: I saw nothing.", "side": "b"},
			{"text": "Leave her be, Captain. She's done nothing today.", "side": "peace"},
		]},
	"seraphine_madge": {"a": "seraphine", "b": "madge",
		"title": "Step into Seraphine and Madge's row",
		"lines": [["@a", "Tin, Coyle. Painted tin."], ["@b", "It was steel when it left my stall, love. Ask the troll what it was after."], ["@a", "You. Judge it."]],
		"options": [
			{"text": "Side with Seraphine: Madge should refund her.", "side": "a"},
			{"text": "Side with Madge: a sale is a sale.", "side": "b"},
			{"text": "Split the cost. Both of you were wronged by somebody.", "side": "peace"},
		]},
	"wren_grenn": {"a": "wren", "b": "grenn",
		"title": "Stand between Wren and Grenn",
		"lines": [["@b", "Drawing my trails again, map girl?"], ["@a", "They're not your trails. They're... they're everyone's."], ["@b", "Say that again. Go on."]],
		"options": [
			{"text": "Side with Wren: back off, Grenn.", "side": "a"},
			{"text": "Side with Grenn: she should mind her own business.", "side": "b"},
			{"text": "Wren, leave his routes off the map. Grenn, leave her be.", "side": "peace"},
		]},
	"jory_pell": {"a": "jory", "b": "pell",
		"title": "Step into Jory and Pell's argument",
		"lines": [["@b", "Jory, I've said sorry a hundred times."], ["@a", "And Bramble's still dead a hundred times."], ["@b", "Tell him I didn't mean it!"]],
		"options": [
			{"text": "Side with Jory: sorry doesn't bring her back.", "side": "a"},
			{"text": "Side with Pell: it was an accident.", "side": "b"},
			{"text": "Buy them both a drink and make them talk about her.", "side": "peace"},
		]},
	"kes_tam": {"a": "tam", "b": "kes",
		"title": "Step into Tam and Kes's squabble",
		"lines": [["@a", "Give it back! The ring was in my pack!"], ["@b", "Your pack was in the grass, sweet. The grass gave it to me."], ["@a", "Tell her!"]],
		"options": [
			{"text": "Side with Tam: give the boy his ring.", "side": "a"},
			{"text": "Side with Kes: he should guard his pack.", "side": "b"},
			{"text": "I'll buy the ring off you, Kes, and give it to Tam.", "side": "peace", "gold": -15},
		]},
}

## How sides react to a ruling. a/b = the side you chose / the other side.
const DISPUTE_REPLY := {
	"won": ["Ha. See? Even they can see it.", "Thank you. Truly.", "Finally, someone with sense."],
	"lost": ["Figures. Remember this, both of you.", "Oh, I'll remember this.", "Cowards and fools, the lot of you."],
	"peace_ok": ["...Fine. For now.", "Hm. Maybe. We'll see."],
	"peace_bad": ["Don't play peacemaker with me.", "Stay out of it next time."],
}
