#!/usr/bin/env python3
"""Records the three towns beyond the Wall (scripts/quests/towns/, town_lines.gd)
with the same recorder as Lily's customers (lily_shop.py; setup is written there).

    godot --headless --path . --script res://tools/voices/dump_towns.gd
    python tools/voices/town_cast.py --design oona hesk    # cast people anew
    python tools/voices/town_cast.py                       # record what's missing
"""
import os

import lily_shop

HERE = os.path.dirname(os.path.abspath(__file__))

CAST = {
    # Stillreed: everybody speaks close and low, because the water listens
    "oona": ("A woman of seventy-one with a low, dry, cracked alto and a soft Irish accent. Quiet, almost a murmur, but "
        "clear. Tender and tart at once, unhurried, a lifetime of not raising her voice. Natural close speech.",
        "Sit down. By the loom, where it's loud. I have woven for sixty years, and I'll tell you what I've learned. "
        "A basket is only a hole that you've been polite to."),
    "hesk": ("A man of sixty-four, a village sexton, with a soft, breathy, light baritone and an old-fashioned educated "
        "English accent. Over-polite, guilty, fussing, swallowing the ends of sentences. Quiet, close, natural speech.",
        "Oh, do come in. The belfry's quite empty, I'm afraid. I sweep it every morning, so I would know. Can I offer "
        "you a biscuit? They're soft ones. Please don't look at the floor."),
    "tilly": ("A young woman of twenty with a quick, low, husky half-whisper and a northern English accent. Funny, starved "
        "for company, words tumbling out, trying to be quiet. A grown woman's voice, not a child. Natural speech.",
        "Oh, thank goodness, a person. I'm going to go very fast, sorry. I put my ear to a reed all night and listen to "
        "the water, and I'm fairly sure it has a better social life than I do."),
    "ferrin": ("A man of thirty-eight, a ferryman. An easy, warm, medium-low baritone with a gentle Welsh accent. "
        "Careless, sunny, half dreaming, talks quietly over the water. Natural conversational speech.",
        "Boats don't mind where they're going. That's what I like about them. Was I humming? Everybody stops when I "
        "hum, and I never know that I'm doing it. It comes up through the wood."),
    "marl": ("A man of forty-six, a cook, with a deep, slow, mournful bass voice and a flat Lincolnshire accent. Gloomy, "
        "deadpan, loves food more than people. Very low-pitched, quiet and dry. Natural speech.",
        "Eel. Also eel. On feast days, a different eel. I once dreamed of a crust that crackled. I woke up in tears. "
        "Eat the soft end first, and then tell me that you're not sorry."),
    "nessa": ("A woman of thirty-three, a shoemaker, with a cool, crisp, low-pitched voice and a brisk Edinburgh accent. "
        "Exact, unimpressed, quick, not unkind. Speaks quietly. Natural close speech.",
        "Stand still. Left foot. You lean on it. Everyone who has run for their life does. Felt, then rush, then moss. "
        "That's three layers between you and trouble, and you'll thank me for it."),
    "dob": ("A man of fifty-seven with a dreamy, soft, slow tenor and a Norfolk country accent. Gentle, faraway, a bit "
        "breathy, talks to small things as if they could answer. A grown, older man. Quiet natural speech.",
        "This one sulks if I turn her to the wall. Don't you, dear. She does. They're alive, only just, as are most of "
        "us before breakfast. Whisper to it on the way home. It settles them."),
    "wyn": ("A woman of forty-nine, an innkeeper, with a warm, round, low-pitched motherly voice and a soft South Wales "
        "accent. Nosy, comforting, close, always half whispering. Natural conversational speech.",
        "There you are, love, and thin as a reed. Have you slept? You've not slept. Every bed here is hung on ropes, so "
        "it can't creak. Up you go, and if you snore I shall come and turn you over."),
    # Candlewake: dry, awake, very polite
    "ebrand": ("A woman of fifty-eight, captain of a night watch. A low, clipped, tired contralto with a dry upper-class "
        "English accent. Exact, controlled, kind only by accident, grief a long way down. Close, natural speech.",
        "Stand there. Name, no. We don't ask for names. I've slept four hours a night for thirty years. You get used to "
        "it. No, you don't. Your left strap is worn. See to it before you go out."),
    "osk": ("A man of sixty-nine, a candle maker, with a rough, wheezy, low voice and a strong Lancashire accent. Proud, "
        "stubborn, frightened under it, breath short from stairs. Old and warm. Natural speech.",
        "Three hundred years, and never out. Not in the flood, not in the great wind, not on my watch. Every day I climb "
        "her, and every day she's a little bit shorter than I remember. Mind the ninth step."),
    "mirren": ("A woman of thirty-four, a beekeeper, with a warm, full, low-pitched voice and a Highland Scottish accent. "
        "Blunt, steady, earthy, takes her time. Natural conversational speech, close and calm.",
        "Move slowly, and they'll only burn you a little. Bees won't live where people lie to each other. Go and sit by "
        "a fire. You have the look of someone who's been brave all day."),
    "jonah": ("A man of forty-one with a smooth, soft, gentle, medium-low voice and a refined English accent. Charming, "
        "courteous, eerily calm, with small pauses before he answers, as if listening to someone else. Quiet close speech.",
        "Good evening. Forgive the pause. I like to be sure that it's my turn. Everyone is very kind to me here. They "
        "stand just a little further off than they need to, and they never ask."),
    "petra": ("A woman of forty-seven, a big smith, with a strong, deep, low-pitched chest voice and a southern Italian "
        "accent. Hearty, generous, booming but never shrill, laughing in the chest. Natural speech.",
        "Look at the state of that blade. Did you fight a wall? Did the wall win? Come in, come in. The kiln is hot, the "
        "tea is hot, I am hot. Touch it. Drop it. It will not chip."),
    "lumen": ("A woman of twenty-nine, a nun, with a clear, calm, low-pitched, silvery voice and a light French accent. "
        "Serene and careful, very gentle, the calm held a little too tightly. Quiet, close, natural speech.",
        "Each flame is somebody. You may read the names, they like to be read. I have never seen a river. I made a list "
        "of small things, and I've been crossing them off, and I got to river."),
    "hcinder": ("A man of fifty-two, a tavern keeper, with a gravelly, quick, low baritone and a Cockney London accent. "
        "Jokes at the wrong moment, nervous under it, a bar-room chuckle. Natural conversational speech.",
        "Welcome to the Second Shift. The first shift's asleep, the lucky devils. The stew's been on since my "
        "grandmother. Same stew. She's not in it. Bed, bowl, or both?"),
    "pike": ("A young man of twenty-three, a watchman, with a slightly cracking, earnest, medium tenor voice and a "
        "Birmingham accent. Brave out loud, frightened underneath, sincere, a little breathless. Natural speech.",
        "Vigil Pike. I'm not nervous, this is just how I stand. You stay by a light, and if your light goes out, you get "
        "to the next one. If there isn't a next one, sing something."),
    # Nevertide: a ship's company
    "ysabeau": ("A woman of sixty-one, a sea captain, with a grand, rich, deep contralto and an aristocratic English "
        "accent. Weary, theatrical, amused, tender when caught out. Low-pitched, unhurried, natural close speech.",
        "Welcome aboard. Mind the sand. A hundred and ten years at anchor, and I have written every single day in the "
        "log. The word is mostly aground. You may stay until we sail, my darling."),
    "dacre": ("A man of forty-four, a ship's quartermaster, with a dry, precise, flat, low-pitched voice and a Dutch "
        "accent. Counts everything, never hurries, a deadpan kindness. Quiet natural speech.",
        "Seventeen steps from the door to the counter. You took twenty. Longer on the left. Interesting. In stock, forty "
        "items. In good stock, nine. I shall let you guess which nine."),
    "barnaby": ("An old ship's carpenter of seventy-eight with a hoarse, creaky, low, gravelly voice and a broad West "
        "Country accent. Quarrelsome, sentimental, always arguing, close to tears. Clearly a very old man. Natural speech.",
        "Fresh, I tell you. Look at it. Wet barnacles, and not a drop of water for four hundred miles. A ship dies if "
        "you stop mending her. So I haven't stopped. Hand me that. No, that."),
    "coralie": ("A woman of twenty-seven, a fisherwoman, with a bright but low-pitched, salty, husky voice and an "
        "Australian accent. Reckless, cheerful, grinning, quick. A grown woman. Natural conversational speech.",
        "Last night I caught a lantern, two eels, and somebody's hat. The hat was still warm. They say, don't lean out "
        "so far. I say, then you don't catch anything. Here, hold this rope."),
    "zuri": ("A woman of thirty-three, a sailmaker, with a silky, sharp, low-pitched voice and a Kenyan English accent. "
        "Vain about her work, elegant, teasing, unhurried. Natural close speech.",
        "Eleven stitches to the inch. On a sail. Go on, find me another sailmaker who bothers. Oh, darling, that hem of "
        "yours is a cry for help. Turn around. No, don't turn around."),
    "tobias": ("A man of fifty, a ship's cook and innkeeper, with a big, round, deep bass-baritone and a jolly Jamaican "
        "accent. Hearty, generous, laughing low in the chest, warm as an oven. Natural speech.",
        "Come in, come in, mind your head, the floor is the ceiling. You get used to it by the pudding. She turned over "
        "in the first week, so I hung the lamps from the keel and opened for business."),
    "ilario": ("A man of fifty-five, a navigator, with a pompous, plummy, theatrical baritone and an Italian accent. "
        "Grand and precise, secretly lost, savouring every word. Low-pitched, slow, natural speech.",
        "I have never been lost in my life. The land is in the wrong place. I have written to it. This chart is perfect, "
        "every rock, every bay. I have simply never found the country that it belongs to."),
    "nine": ("A young woman of about twenty-five with a quiet, plain, level, low-pitched voice and a soft neutral "
        "English accent. Literal, curious, unhurried, with a little wonder in it, never childish. Close natural speech.",
        "I'm Nine. I was the ninth thing they found that morning. The eighth was a boot. I'm not sad, my face is just "
        "resting. Do you know the smell just before rain? I miss it. I don't know where I had it."),
}

if __name__ == "__main__":
    lily_shop.CAST.update(CAST)
    lily_shop.LINES = os.path.join(HERE, "town_lines.tsv")
    lily_shop.MARKS = os.path.join(lily_shop.DIR, "town_marks.jsonl")
    lily_shop.main()
