class_name TownLines
extends RefCounted
## What the people of the three towns say when nothing bigger is going on:
## "day" and "night" small talk for everybody, "shop" greetings for keepers.
## Plain text, one breath each. The quests thread records them; the key of a
## recording is <town>_<person>_<kind>_<index>.

const LINES := {
	"stillreed": {
		"oona": {
			"day": ["Good. You walk softly. Someone taught you, or something did.", "I have woven for sixty years. A basket is only a hole you have been polite to.", "Sit. Use your hands to talk, if your voice is a big one."],
			"night": ["When the water goes pale, look at your work, not at the water.", "It is only turning over. We all turn over in the night."],
		},
		"hesk": {
			"day": ["The belfry? Empty. Quite empty. I sweep it every morning, so I would know.", "Forgive me, did my step disturb you? Forgive me.", "People ask what a bell keeper keeps, with no bell. The quiet, mostly."],
			"night": ["I count to the hour it used to ring. Then I count past it. Then I can sleep.", "You heard nothing. That is the best thing a person can hear."],
		},
		"tilly": {
			"day": ["Oh, thank goodness, a person. Do you know how long it is since anyone told me a joke?", "I put my ear to a reed all night and listen to the water. It has a better social life than I do.", "Tell me something. Anything. Quietly. But anything."],
			"night": ["Shh. It is right under us. No, do not look down. Well, now you have looked down.", "Tonight it is slow. Slow is good. Quick is when I wake people."],
		},
		"ferrin": {
			"day": ["Boats do not mind where they are going. That is what I like about them.", "Was I humming? Everyone stops when I hum. I never know that I am doing it.", "The reeds part for you if you ask from the side."],
			"night": ["I pole with moss on the pole after dark. No splash, no trouble.", "Funny. I always know which way it is lying, down there."],
		},
		"marl": {
			"day": ["Smoked over nothing, because we have no smoke. Cured, then. In salt and sorrow.", "I once dreamed of a crust that crackled. I woke up in tears. You could have heard it break.", "Eat the soft end first. Then the other soft end."],
			"night": ["Late supper? Good. Chew with your mouth shut and nobody dies.", "The eels go still when it passes. So does the soup."],
			"shop": ["Eel. Also eel. On feast days, a different eel.", "Come in. Everything is cold, soft and very, very good."],
		},
		"nessa": {
			"day": ["Those boots. I heard you from the shore. Everyone did.", "Felt, then rush, then moss. Three layers between you and trouble.", "Stand still. Left foot. You lean on it. Everyone who has run for their life does."],
			"night": ["Closed boots, open eyes. Off you go.", "If it knocks, it is not a customer."],
			"shop": ["Boots off, please, if you mean to look round. Yes, really.", "I sell quiet. It comes in most sizes."],
		},
		"dob": {
			"day": ["This one sulks if I turn her to the wall. Do you not, dear. She does.", "The glow is alive. Only just. As are most of us before breakfast.", "Never shake a jar. How would you like it?"],
			"night": ["Look at them all awake. They like the dark. Somebody should.", "They dim when it comes near. I have never told them to."],
			"shop": ["Light for sale, or light to borrow. Borrowed is dearer.", "Whisper to it on the way home. It settles them."],
		},
		"wyn": {
			"day": ["There you are, and thin as a reed. Have you slept? You have not slept.", "Who are your people? Do they know where you are? They should.", "Every bed here is hung, so it cannot creak. Clever, is it not?"],
			"night": ["Up you go. If you snore I shall come and turn you on your side. I mean it kindly.", "The rocking is only the ropes, love. Mostly the ropes."],
			"shop": ["A soft bed and no bell in the morning. You will not find that elsewhere."],
		},
	},
	"candlewake": {
		"edda": {
			"day": ["Name. Business. Good. Greet the flame on your way past.", "Four hours a night for thirty years. You get used to it. No, you do not.", "Your left boot strap is worn. See to it before you go out there. That was an order."],
			"night": ["Stay inside the lamps. It is not a rule. It is only what happens.", "Count the eyes if you like. I stopped at forty."],
		},
		"osk": {
			"day": ["Three hundred years, never out. Not in the flood, not in the great wind, not on my watch.", "Every day I climb her, and every day she is a little shorter than I remember.", "Young folk think wax is wax. Wax is time, my friend. You can see it run."],
			"night": ["Hear that? The low sound? That is her breathing. I would know if it changed.", "I do not sleep. I only close my eyes to check that it is dark in there."],
			"shop": ["Candles by the hour, by the night, or by the year. Nobody has ever asked for less.", "Hold it upright. Hold it proudly. It is older than you."],
		},
		"mirren": {
			"day": ["Move slowly and they will only burn you a little.", "Bees will not live where people lie to each other. That is why the hives are at this end of town.", "Ember-bees drink the warm out of the ground. The honey tastes of campfires."],
			"night": ["They glow brighter when something is close. Useful. Horrible, and useful.", "Go and sit by a fire. You have the look of someone who has been brave all day."],
			"shop": ["Wax, honey, and stings if you haggle."],
		},
		"jonah": {
			"day": ["Hm? Oh. Hello. Yes. I was only thinking.", "Everyone is very kind to me here. They stand just a little further off than they need to.", "It is not cold in there, you know. People always ask that. It is not anything in there."],
			"night": ["They are not looking at you. They are looking at me. It is quite all right.", "Would you mind walking on my other side? Closer to the lamp. Thank you."],
		},
		"petra": {
			"day": ["Ha! Look at the state of that blade. Did you fight a wall? Did the wall win?", "The kiln is hot, the tea is hot, I am hot. Come in!", "I glaze every plate myself. Black, so the dark thinks it is one of its own."],
			"night": ["Work at night, sleep at noon, and never let the fire hear you say you are tired.", "Loud is good! Loud is how you know that I am still here!"],
			"shop": ["Come and look! Touch it! Drop it! It will not chip!", "Good steel for good people. For the other sort, the same steel, dearer."],
		},
		"lumen": {
			"day": ["Each flame is somebody. You may read the names. They like to be read.", "I have lit two hundred and eleven. I know them all by their flicker.", "You are looking for the one without a candle. Everyone does, in the end."],
			"night": ["Please do not close the door. They have been in the dark enough.", "Some nights I hear the names said back to me."],
		},
		"hob": {
			"day": ["Welcome to the Second Shift. The first shift is asleep, the lucky devils.", "What do you call someone who sits with their back to the window? Late. The late somebody. Sorry. Sorry.", "We never shut. We bricked up the last place that did."],
			"night": ["Busy night! Well. Nobody is missing. That is what I call a busy night.", "The stew has been on since my grandmother. Same stew. She is not in it."],
			"shop": ["Bed, bowl or both? The beds have a candle at each corner. Do not count them aloud."],
		},
		"pike": {
			"day": ["Nothing to fear at all, traveller! I have never been afraid! Not once! Today!", "I keep the gate. The gate keeps nothing out, but I keep the gate.", "Captain Brand says I shout. I shout so that it knows I am confident."],
			"night": ["Steady! Steady. I was saying that to you. Of course to you.", "If I ask what time it is every few minutes, that is a drill."],
		},
	},
	"nevertide": {
		"ysabeau": {
			"day": ["Welcome aboard. Mind the sand. It is only the sea's side of the argument.", "One hundred and ten years at anchor. I have written every day in the log. The word is mostly 'aground'.", "You may stay until we sail."],
			"night": ["Feet off the sand by the second bell. We do not leave so much as a boot down there.", "There she comes. No wind, no moon, and still she comes."],
		},
		"dacre": {
			"day": ["Eleven hundred and four planks in this hull. There were eleven hundred and three yesterday.", "Seventeen steps from the door to the counter. You took twenty. Longer on the left. Interesting.", "Everything is counted. It is the only way to know what the tide has moved."],
			"night": ["All souls aboard. I count twice. Then once more, for the one who should not be there.", "One, two, three. Good. Three what? Never you mind."],
			"shop": ["In stock, forty items. In good stock, nine. I shall let you guess.", "Exact change is a kindness."],
		},
		"barnaby": {
			"day": ["Fresh, I tell you! Look at it! Wet barnacles, and not a drop for four hundred miles!", "A ship dies if you stop mending her. So I have not stopped. Hand me that. No, that.", "I built that keel to swim, not to be a front porch."],
			"night": ["Listen to her timbers. She thinks she is afloat, poor old girl.", "I put my hand over the side once, at high tide. It came back cold and smelling of fish."],
		},
		"coralie": {
			"day": ["Last night I caught a lantern, two eels and somebody's hat. The hat was still warm!", "They say do not lean out so far. I say they do not catch anything.", "You have good arms. Ever hauled a net full of nothing? It is heavier than you think."],
			"night": ["Quick, quick, hold this rope! No, do not look what is on it, just hold it!", "The big one went past again. She had a rider, I would swear to it."],
			"shop": ["Fresh from a sea that is not there! No, I do not know what it is either!"],
		},
		"zuri": {
			"day": ["Eleven stitches to the inch. On a sail. Go on, find me another sailmaker who bothers.", "That hem of yours is a cry for help.", "When the wind comes back these will be the only sails on this coast that hold it. You will see."],
			"night": ["The canvas fills at night. No wind at all, and it fills. I simply reef it and say nothing.", "Do not sit on that. That is a topsail, not a sofa."],
			"shop": ["Sailcloth. It has kept out a hundred years of sun. It can manage you."],
		},
		"tobias": {
			"day": ["Come in, come in, mind your head, the floor is the ceiling! You get used to it by the pudding!", "She turned over in the first week, so I hung the lamps from the keel and opened for business!", "Salt beef, salt bread, salt tea! We have been expecting to sail, you see!"],
			"night": ["Everyone up on the benches, there is a good crew! Tide is in the doorway!", "A song! Loud! They like a song, down there. They go round and round the hull to it."],
			"shop": ["Bed or board? Up here the boards are the beds!"],
		},
		"ilario": {
			"day": ["We are precisely here. It is 'here' that has moved.", "This chart is perfect. Every rock, every bay. I have simply never found the country that it belongs to.", "I am not lost, my dear friend. I am early."],
			"night": ["The stars over the tide are not our stars. I have begun to give them names.", "At high water my compass points down. I find that rude."],
			"shop": ["Maps! Accurate, beautiful, and I admit it, of somewhere else."],
		},
		"nine": {
			"day": ["They found me on the ninth. So I am Nine. If it had been later I would be a bigger number.", "I am not sad. My face is just resting.", "Do you also sometimes remember breathing in, and it being water? No? All right."],
			"night": ["They are saying hello. You do not have to say it back.", "It is not the tide that comes in. We go out. I thought that you knew."],
		},
	},
}

## Under breath, by anybody in the street, now and then.
const PASSING := {
	"stillreed": ["Softly.", "Mind the third plank.", "Good weaving weather."],
	"candlewake": ["Keep it lit.", "Greet the flame.", "Morning. Or whichever it is.", "Mind the wax."],
	"nevertide": ["When we sail.", "Fair winds.", "Boots off the sand by dark."],
}


static func of(town: String, person: String, kind: String) -> Array:
	return LINES.get(town, {}).get(person, {}).get(kind, [])
