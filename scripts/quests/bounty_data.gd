extends RefCounted
## Bounties on named rogue explorers. Each entry becomes a quest (see
## quest(key)): find them beyond the Wall, deal with them, report to the clerk.
##
## A rogue:
##   name, epithet, cls, sex, kit (item ids; the first weapon is what they
##   fight with), style (NpcCombatBrain.STYLES), tough (health multiplier),
##   crime, look (poster line), site {spawn, off}, place
##   route    [offsets] they walk a loop instead of sitting in a lair
##   help     [{name, cls, sex, kit, tough}] hired hands
##   yields   health share at which they give up (0 = never: to the death)
##   ambush   attacks on sight, no talk
##   duel     true: will settle it in a ring, by the law
##   coward   hides behind the help and folds at once when they're down
##   quiet    come quietly if you've already brought in this many rogues
##   bribe    gold they offer (grows with level), fake: it's counterfeit
##   taunts / low / gloat   things they shout
##   meet     lines when you walk up; beg: lines when beaten
##   caught / spared / bribed / killed   the clerk's answer when you report
##   irons    what they say afterwards, in the stocks
##   returns  what they shout when, spared, they come back to save you once

const CLERK := "Finch"

const ROGUES := {
	"sable": {
		"name": "Sable Wynn", "epithet": "the Gentle Knife", "cls": "shadow", "sex": "female",
		"kit": ["rondel_dagger", "traveler_chest", "traveler_legs", "traveler_head"], "style": "skirmisher", "tough": 1.1,
		"crime": "Robs sleeping crossers. Tucks their blankets back in and leaves a note of apology.",
		"look": "Soft boots, soft voice, good handwriting.",
		"place": "Stonehorn Rise", "site": {"spawn": &"stonehorn_rise", "off": Vector2(115, -85)}, "level": 1,
		"was": {"place": "Deepwood Hollow", "site": {"spawn": &"deepwood_hollow", "off": Vector2(-130, 70)}},      # for whoever took it before Dec 26
		"yields": 0.3, "quiet": 1, "bribe": 45, "rewards": {"gold": 70, "xp": 150},
		"taunts": ["Oh, I'm so sorry about this!", "Nothing personal, you've a lovely face.", "Do mind the roots."],
		"low": ["Ow! That was my good arm.", "You're rather good, aren't you?"], "gloat": ["I'll leave your boots by the fire, dear."],
		"meet": [["Sable Wynn", "You're awake. They're usually asleep. This is terribly awkward."], ["Sable Wynn", "Is it about the notes? I do try to be specific."]],
		"beg": [["Sable Wynn", "All right, all right. I've a little brother in the salt mines at Corrin. They sell the prisoners back, did you know? By weight."], ["Sable Wynn", "I was two purses short. Isn't that silly. Two purses."]],
		"caught": [["Finch", "The Gentle Knife, in custody, and she's already darned the jailer's socks. Full bounty, plus the live bonus."]],
		"spared": [["Finch", "'Trail went cold.' I see. And you've a hand-sewn button on your coat you didn't have yesterday. I'll write 'cold'."]],
		"bribed": [["Finch", "No body, no prisoner, and you're jingling. I only write down what I can prove."]],
		"killed": [["Finch", "...Right. Dead or alive, it says. I had a note from her once. She'd spelled my name right. Here's your money."]],
		"irons": "They let me sew! And the soup's hot. I've robbed worse inns than this.", "returns": "I said I'd pay you back! Duck!"},
	"cask": {
		"name": "Brother Cask", "epithet": "Collector of the Wall Tax", "cls": "metal", "sex": "male",
		"kit": ["iron_maul", "outrider_chest", "outrider_legs"], "style": "brute", "tough": 1.35,
		"crime": "Stands by the road in a bucket helm and charges crossers a tax for 'use of the Wall'. There is no such tax. There is no such order.",
		"look": "Very large. Holy symbol is a barrel lid.",
		"place": "Southmarch Fields", "site": {"spawn": &"southmarch_fields", "off": Vector2(120, -70)}, "level": 11,
		"help": [{"name": "Deacon Tap", "cls": "metal", "sex": "male", "kit": ["knotted_cudgel", "traveler_chest"], "tough": 0.6},
			{"name": "Sister Spigot", "cls": "dragon", "sex": "female", "kit": ["woodsmans_hatchet", "traveler_chest"], "tough": 0.6}],
		"yields": 0.25, "bribe": 70, "rewards": {"gold": 95, "xp": 200},
		"taunts": ["Tithe! TITHE!", "That's an extra ten for bleeding on the road!", "The Wall provides! You pay!"],
		"low": ["This is going on your bill!", "Deacon! Do something holy!"], "gloat": ["Receipt?"],
		"meet": [["Brother Cask", "Halt, pilgrim! Wall tax. Fifteen gold, or twenty if you argue, and you've an arguing look."], ["Brother Cask", "The money goes to the Wall. I put it there myself. In a hole. That I dug. Under my bed."]],
		"beg": [["Brother Cask", "Peace! Peace, pilgrim! There's no tax. There's no Order. I used to be a cooper."], ["Brother Cask", "Nobody listens to a cooper. You put a bucket on your head and a whole road goes quiet."]],
		"caught": [["Finch", "Brother Cask! We've had nineteen letters about him. One was from his mother. Full bounty, and the live bonus."]],
		"spared": [["Finch", "Mended his ways, has he? There's a barrel of beer outside with your name on it. No note. Curious."]],
		"bribed": [["Finch", "He paid YOU a tax? I'll allow that that's funny. I won't allow a bounty."]],
		"killed": [["Finch", "Nineteen letters. I'll have to write to the mother. Here."]],
		"irons": "I've told them there's a chair tax. They're thinking about it.", "returns": "TITHE, you ugly beast! Leave my pilgrim alone!"},
	"widow": {
		"name": "Ysolde Marrowmere", "epithet": "the Fen Widow", "cls": "water", "sex": "female",
		"kit": ["gnarled_oak_staff", "outrider_chest", "outrider_head"], "style": "marksman", "tough": 1.15, "ambush": true,
		"crime": "Walks the Sunken Fen at night with a lantern and lets lost crossers follow her into deep water. Sells their packs in the morning.",
		"look": "Grey veil. Carries a light. Do not follow the light.",
		"place": "Sunken Fen", "site": {"spawn": &"sunken_fen", "off": Vector2(-110, -90)}, "level": 10,
		"route": [Vector2(0, 0), Vector2(45, 20), Vector2(20, 50)],
		"yields": 0.2, "bribe": 120, "fake": true, "rewards": {"gold": 130, "xp": 270},
		"taunts": ["This way, love. It's only a little further.", "They all thank me, going under.", "The water's warm. I promise."],
		"low": ["My husband waited for me down there. I sent him company.", "You hold your breath very well."], "gloat": ["There now. There now. Float."],
		"meet": [],
		"beg": [["Ysolde Marrowmere", "There's a purse under the third stilt. Heavy. Let me go and drown with the rest of it."], ["Ysolde Marrowmere", "Nobody came when he went under. I held the lantern for two days. Nobody came to the light. So now they come."]],
		"caught": [["Finch", "She asked the jailer to leave a lamp burning. I told him to. I don't know why. Full bounty, and the live bonus."]],
		"spared": [["Finch", "You let the FEN WIDOW walk? ...No. No, I'm not angry. I'm going to go and stand somewhere else for a bit."]],
		"bribed": [["Finch", "Let's see her gold, then. ...Lead. Painted lead. Oh, that's almost worth losing her for."]],
		"killed": [["Finch", "Then the light's out. Eleven families will sleep tonight. Take it. Take all of it."]],
		"irons": "They gave me a lamp. Will you tell whoever it was? Tell them it's a good lamp.", "returns": "Follow my light, crosser. This once, you may trust it."},
	"halloran": {
		"name": "Halloran Pike", "epithet": "the Warden Who Walked", "cls": "life", "sex": "male",
		"kit": ["wardens_halberd", "wallwarden_chest", "wallwarden_legs", "outrider_head"], "style": "duelist", "tough": 1.3, "duel": true,
		"crime": "Abandoned the Ninth Gate. Nine Wardens died behind him. Wanted by Warden Hask, personally.",
		"look": "Still wears the armour. Still polishes it.",
		"place": "Highcrag Pass", "site": {"spawn": &"highcrag_pass", "off": Vector2(110, 100)}, "level": 5,
		"yields": 0.25, "quiet": 3, "rewards": {"gold": 150, "xp": 330},
		"taunts": ["Guard up. Higher. Higher!", "You drop your shoulder. Fix that.", "I taught better than you to fight."],
		"low": ["Good. Again.", "There. That one was right."], "gloat": ["Get up, recruit. Go home."],
		"meet": [["Halloran Pike", "Hask sent you. No, don't tell me, you've the lodge's mud on your boots."], ["Halloran Pike", "I'll not run twice. If you want me, take me by the Accord: a ring, a duel, and whoever yields, yields."]],
		"beg": [["Halloran Pike", "Yield. I yield. That was clean work."], ["Halloran Pike", "One thing. The Ninth Gate: there was an order to withdraw. I passed it on. Nobody heard me over the fire. I've the paper here. It has Hask's name on it."]],
		"caught": [["Finch", "He walked in ahead of you and saluted the door. Hask has been sitting with him for an hour. They aren't talking. Full bounty, and the live bonus."]],
		"spared": [["Finch", "You're giving me a burnt bit of paper instead of a prisoner. It's... oh. It's Hask's handwriting. I'll see he gets it. Quietly."]],
		"bribed": [], "killed": [["Finch", "Hask signed for the halberd himself. He didn't look at me. Here's your gold."]],
		"fx": {"caught": {"sway": {"hask": 8, "dorran": 6}}, "spared": {"sway": {"hask": 5, "dorran": -3}, "flag": "ninth_gate_order"}, "killed": {"sway": {"hask": -6}}},
		"irons": "Hask brings me tea. He gets it wrong. It's the best tea I've had in years.", "returns": "Shield wall! On me! That means YOU, recruit!"},
	"twins": {
		"name": "Ember Vail", "epithet": "of the Vail Twins", "cls": "dragon", "sex": "female",
		"kit": ["bearded_axe", "outrider_chest", "outrider_legs"], "style": "brawler", "tough": 1.0,
		"crime": "With her brother Ash: burned four waystations to see which one burned prettiest. Argued about it. Burned a fifth to settle it.",
		"look": "Two of them. Singed. Bickering.",
		"place": "Ashen Verge", "site": {"spawn": &"ashen_verge", "off": Vector2(100, 110)}, "level": 8,
		"help": [{"name": "Ash Vail", "cls": "dragon", "sex": "male", "kit": ["light_crossbow", "outrider_chest"], "tough": 1.0, "kin": true}],
		"yields": 0.3, "bribe": 110, "rewards": {"gold": 165, "xp": 350},
		"taunts": ["Ash! I told you someone would come!", "Ooh, do you burn blue or orange?", "Ash, you're standing on my matches!"],
		"low": ["Ash? ASH!", "That's not funny any more!"], "gloat": ["Orange. Told you."],
		"meet": [["Ash Vail", "You've got soot on your nose."], ["Ember Vail", "That's a bounty hunter, stupid, not a mirror."], ["Ash Vail", "Are we wanted? Together, or do we get one each?"]],
		"beg": [["Ember Vail", "Stop! Stop. Take me, all right? He only lights what I tell him to."], ["Ash Vail", "That's a lie. The third one was my idea. It was the best one."], ["Ember Vail", "Shut UP, Ash, I'm saving your life."]],
		"caught": [["Finch", "We had to put them in the same cell. They screamed until we did. Now they're arguing about who snores. Full bounty, and the live bonus."]],
		"spared": [["Finch", "The Vails, at large. I've moved my desk nearer the well."]],
		"bribed": [["Finch", "This gold is warm. Why is it WARM?"]],
		"killed": [["Finch", "Both? ...They'd have hated it if it was only one. Here."]],
		"irons": "Ash snores. ASH SNORES. Tell EVERYONE.", "returns": "Ash, look, it's our friend! Ash, LIGHT SOMETHING!"},
	"percival": {
		"name": "Lord Percival Quince", "epithet": "Hunter of Great Beasts", "cls": "dragon", "sex": "male",
		"kit": ["duelists_rapier", "wallwarden_chest", "wallwarden_legs", "wallwarden_head"], "style": "duelist", "tough": 0.6, "coward": true,
		"crime": "Hires guides by the dozen, walks them into lairs as bait, and comes home with the trophy. Forty-one guides. Thirty-nine letters of condolence, all identical.",
		"look": "Cloak costs more than you do. Never at the front.",
		"place": "Sunscar Mesa", "site": {"spawn": &"sunscar_mesa", "off": Vector2(-120, 90)}, "level": 7,
		"help": [{"name": "Gorse", "cls": "metal", "sex": "male", "kit": ["boar_spear", "outrider_chest"], "tough": 0.8},
			{"name": "Pettibone", "cls": "life", "sex": "female", "kit": ["yew_longbow", "outrider_chest"], "tough": 0.7}],
		"buyout": 40, "yields": 0.85, "bribe": 260, "fake": true, "rewards": {"gold": 190, "xp": 420},
		"taunts": ["Do you know what this cloak COST?", "Gorse! Stand in front of me! More in front!", "I shall write a very cutting letter!"],
		"low": ["I'm bleeding! Pettibone, it's MY blood!", "This is most irregular!"], "gloat": ["Mount the head. No, the other way. My good side."],
		"meet": [["Lord Percival Quince", "Ah! New staff. Splendid. You'll be at the front, with the interesting end of the beast."], ["Lord Percival Quince", "What do you mean, 'bounty'? On ME? For GUIDES?"]],
		"beg": [["Lord Percival Quince", "Not the face! I've a portrait on Thursday! Name your price! I've a chest of gold, two estates and a title going spare!"]],
		"caught": [["Finch", "Lord Quince is asking for the cell with the view. I've put him in with the Vail file. The paper one. He's reading the ending. Full bounty, live bonus, and I'll be honest, a tip."]],
		"spared": [["Finch", "You let him GO? There's a line of widows out there. You can tell them. I'll hold the door."]],
		"bribed": [["Finch", "His gold? Bite it. Go on. ...Brass. He had his own face put on it. Of course he did."]],
		"killed": [["Finch", "Thirty-nine letters I've got to write now, saying it's done. I'm going to enjoy every one."]],
		"irons": "My solicitor will hear about the straw.", "returns": "I say! Over here, beast! I have hired a much BRAVER person!"},
	"maud": {
		"name": "Grey Maud", "epithet": "Who Never Missed", "cls": "life", "sex": "female",
		"kit": ["steppe_recurve", "wallwarden_chest", "outrider_legs", "wallwarden_head"], "style": "marksman", "tough": 1.6, "ambush": true,
		"crime": "Hunts bounty hunters. Thirty-one of them. She sends the clerk their names, in order, in a neat hand.",
		"look": "Nobody who got a look came back to describe it.",
		"place": "Cinder Hollow", "site": {"spawn": &"cinder_hollow", "off": Vector2(-130, -80)}, "level": 6, "needs_fates": 4,
		"route": [Vector2(0, 0), Vector2(-40, 25)],
		"yields": 0.0, "rewards": {"gold": 320, "xp": 700, "items": [&"hunters_tooth_necklace"]},
		"taunts": ["There you are. I kept a line for you.", "You walk loud for number thirty-two.", "I like to know their names. I know yours."],
		"low": ["Oh, well done.", "Forty years. Took you long enough."], "gloat": ["Thirty-two."],
		"meet": [],
		"beg": [], "caught": [], "spared": [], "bribed": [],
		"killed": [["Finch", "She's... gone? She used to write to me. Every one, the date, the name. She never got one wrong."],
			["Finch", "There was a letter from her this morning. It only says: 'If this reaches you, they were better. Pay them double. M.' ...So I am."]],
		"irons": "", "returns": ""},
	# The surprise: after three bounties somebody puts one on YOU.
	"corin": {
		"name": "Corin Vale", "epithet": "Bounty Hunter", "cls": "water", "sex": "male",
		"kit": ["cavalry_saber", "outrider_chest", "outrider_legs", "outrider_head"], "style": "duelist", "tough": 1.2, "duel": true, "you": true,
		"crime": "Wanted: {you}. For 'bothering decent criminals'. The reward is paid by a person or persons with a lot of grudges and one good pen.",
		"look": "That's... that's you. They've got your nose wrong.",
		"place": "Amber Meadow", "site": {"spawn": &"amber_meadow", "off": Vector2(90, 100)}, "level": 5, "needs_fates": 3,
		"yields": 0.3, "quiet": 5, "bribe": 0, "buyoff": 60, "rewards": {"gold": 140, "xp": 300},
		"taunts": ["You're shorter than your poster!", "Hold still, it's worth less if you're dented!", "Nothing personal. I've got rent."],
		"low": ["They said you were good. They didn't pay me for GOOD.", "Can we talk about my fee?"], "gloat": ["Smile for the poster."],
		"meet": [["Corin Vale", "Hold it there. Turn left. Other left. Yes, that's the nose. They said it was hard to draw."], ["Corin Vale", "I've a warrant for you, signed by 'Several Concerned Outlaws'. It's the most honest signature I've seen all year."]],
		"beg": [["Corin Vale", "I yield! They only paid me half up front anyway. Here, have the poster. Have the half. Frame it."]],
		"caught": [["Finch", "You arrested the man who came to arrest you. I don't have a form for that. I've drawn one."]],
		"spared": [["Finch", "He came by, bought the old poster of you off me, and asked for it signed. I said I'd ask."]],
		"bribed": [], "killed": [["Finch", "That's the end of that, then. I've taken your poster down. I kept the frame."]],
		"irons": "Do I get one phone... one pigeon? I get one pigeon, don't I?", "returns": "Nobody collects on that nose but ME!"},
}


static func proof_id(key: String) -> StringName:
	return StringName("proof_" + key)


static func quest_id(key: String) -> StringName:
	return StringName("bq_" + key)


static func key_of(quest: StringName) -> String:
	var s := String(quest)
	return s.substr(3) if s.begins_with("bq_") else ""


## The bounty as a quest, in quest_data.gd's shape. `before`: taken when they still camped somewhere else (their "was").
static func quest(key: String, before := false) -> Dictionary:
	var r: Dictionary = ROGUES.get(key, {})
	if r.is_empty():
		return {}
	if before:
		r = r.merged(r.was, true)
	var full := "%s, %s" % [r.name, r.epithet]
	var shaft := "Start at the arch at %s. %s" % [r.place, "They walk a loop out there; the marker follows their trail." if r.has("route") else "The camp smoke shows from the arch."]
	var you: bool = r.get("you", false)
	return {
		"title": "Wanted: You" if you else "Wanted: " + r.name, "giver": "finch", "place": r.place, "category": "bounty", "rogue": key,
		"summary": "%s\n\n%s\n\nDead or alive. Alive pays a quarter more. What happens out there is between you and them; the clerk only asks for proof." % [r.crime, r.look],
		"need": {"level": r.level, "fates": r.get("needs_fates", 0)}, "rewards": r.rewards,
		"steps": [
			{"id": "fate", "kind": "rogue", "rogue": key, "site": r.site,
				"text": "Find Corin Vale in %s before he finds you" % r.place if you else "Track down %s near %s" % [full, r.place], "hint": shaft},
			{"id": "report", "kind": "talk", "npc": "finch", "text": "Report to the bounty clerk at the notice board",
				"hint": "Finch, the clerk, stands by the notice board in the plaza."},
		],
	}
