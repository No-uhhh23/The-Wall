# The 200 of Dec 24: the critic's scores
Four builders with 50 things each: **town**, **opening** (prologue, climb, story), **places** and **mobs** of the new land.
8 is the least that passes, 10 is the aim (Noah). Only the critic writes in this file. Judged against Zelda (Breath of the Wild, Tears of the Kingdom) and Elden Ring.

## What a score means
| Score | Looks | Words |
|---|---|---|
| 10 | You stop, take a picture and send it to a friend | You repeat the line to somebody |
| 9 | One of the best things in this game, nothing to fix | Only this person could say it, and it pulls you on |
| 8 | Would stand in Zelda or Elden Ring without being noticed as weaker, near and at walking distance, from any side a player can reach | Clear at first reading, has a voice, gives you a reason to go on |
| 7 | Good, with one fault a player who stops will see | Fine, but anyone in any game could say it, or it says what was said before |
| 6 | Better than before, still reads as a game asset | Informs, no character |
| 5 or less | Tacky | Unclear, or wrong against canon |

A thing with one clear fault from QUALITY_BAR.md (floats, tiles, flat colour, bare shape, neon) can't get 8, however good the rest is.
"Different" is not "better": a recolour, a scale or a sprinkle of props on a weak shape stays at 6 or below.

## How to hand in a batch (10 to 13 things)
Put in `/mnt/project-files/critic/dec24/<town|opening|places|mobs>/batch<N>/`:
1. `sheet_*.jpg`: before and after of each thing side by side, **same camera, same hour**, the thing's number on it; one near and one from walking distance.
   What moves needs a strip of 5 or 6 frames as well (mobs: walk, attack, death). Colour, gloss, haze and glow only in Vulkan.
2. `batch.md`: one line a thing: number, name, where it stands (x, z or the file), what was wrong. **No reasons, no praise, no own score.** Words: old and new text whole, in the order the player hears it.
3. The commit or branch, pushed, so that the critic can take own pictures. For places, the `look.gd` line that shows it.

Then message the critic's thread with the path, nothing else. Some things in every batch are photographed again by the critic from sides that were not sent in.

## Rules of judging
- Each thing gets one score, the weakest of its near and far view. At 8 or 9 the one change that would lift it further is named, if it is worth it.
- Below 8: the one to three faults that cost most. Not a full list. Hand in again only what was sent back.
- After three rounds below 8 it is written down here as not reached, with the reason. It is not let through.
- The list counts too. Struck off and to be replaced: the same thing twice, a thing split in pieces to fill the count, a thing that was not bad.

## The critic's own look before the work (main 415249d, before reading anyone's list)
**Climb** (Vulkan, noon)
- 5 The cliff's top edge is a ruler line right across the picture; the cliff reads as a wall somebody cut off.
- 5 The falls beside the climb are one flat blue ribbon with straight edges: no spray, no breaking up, no wet rock.
- 5 The ledges underfoot: the same smooth brown earth wedge at every stop, leaves painted on, a clean cut edge, six grass tufts. No sign that anyone has rested here.
- 5 The rock right beside the player on every ledge is blurry and stretched, with green smears for moss.
- 4 Party bunting in pastel colours at the foot of the Warden, the place that should feel oldest and gravest.
- 6 Striped rock seen from afar: the same wavy bands everywhere; the shelves look stuck on.
- 6 Land below: red rock and white snow meet in hard patches.
- 7 Rope bridges and posts: good, sturdy; every one has the same posts, lashings and pale boards.
- 7 Warden colossus: strong idea and outline; soft like clay near by.

**Words**
- 4 Prologue: four sentences on black. Nothing to see, no person, no reason of the player's own ("looking for something").
- 5 The night: three cards, and "something howls" is what every game has there.
- 6 The tour: five stops of rules read out. The duel rule is told in the short version, at the shrine and at the ring. Nothing happens on the way.
- 6 Morning: "Today I need gold" is a chore where the hook should be; the shard that leaned toward you comes only after the first payment.
- 7 Climb thoughts, greeting, inn: dry wit that works, but the player, Odric and Ilsabet share the same wit.
- 7 The way to the first door is explained four times in nearly the same words (Odric twice, Hask twice).
- 8 Maren's first meeting and the journal at the camp: a voice each, a question you want answered.

## The lists, checked before the work
- **opening**: 50 accepted. Hints about the Wall may not give away Odric's confession; new spoken lines need voices.
- **mobs**: 48 accepted, 35 and 39 struck (already promised in 2, 9, 10, 14 and 16), to be replaced.
- **places**: 50 accepted, the empty stretches included. 37: no ordinary whale on a mountaintop without a sea.
- **town**: 48 accepted, 14 struck (part of 13) and 37 (part of 36), to be replaced. The pairs 8/9, 25/26, 30/31, 44/45 count as two only if they come out as two different places.

## Scores
| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 1 | mobs | 0 | 1 | Hoarback Mammoth | 7 | Outline, colour and fur edge are right. Head: a blank dome, the eye lost in a black smear. Trunk: a short stiff carrot that never moves in the walk. Death: tips over with four straight legs like a toy |
| 1 | places | 1 | 1 | Windhallow, outline | 8 | Told apart from every older castle at a glance. Lift: walls and tower drums are still the old plan under the new hats |
| 1 | places | 1 | 2 | Great tower | 7 | Harp and collar of chains are the best idea here; the tower itself is still the plain tube, the harp a flat toy green standing on it like a cake figure |
| 1 | places | 1 | 3 | Tower roofs | 8 | Bent by the wind, one stripped to its ribs. Lift: a few torn slates and loose battens at the edges |
| 1 | places | 1 | 4 | Stone | 7 | Bands, rust and lichen are right. The dark bands stop with a ruler cut in the middle of the wall; the towers keep one big even brick pattern |
| 1 | places | 1 | 5 | The way up | 6 | Slabs like cut soap, thick, blank and hovering on the grass; the wind wall is a pile of beams with gaps. Rope, posts and cart are good |
| 1 | places | 1 | 6 | Gate giants | 6 | Splendid from afar. Close: a monkey skull for a face, balloon arms without hands, the chain ends on a smeared plinth |
| 1 | places | 1 | 7 | Gate arch | 7 | The same arch with grey splinters stuck round it; they read as shards, not as feathers in the wind |
| 1 | places | 1 | 8 | Flags | 7 | They fly. Stiff grey sheets without a sign, a frayed end or a fold |
| 1 | places | 1 | 9 | Wall over the brink | 6 | Breach, big windows and rust are good. The stair beside it is open slats one looks straight through; rubble is scattered white cubes |
| 2 | mobs | 1 | 1 | Hoarback Mammoth | 8 | Trunk, ears and fall are right now. Lift: a lit eye socket, it still drowns in shade |
| 1 | mobs | 1 | 2 | Drift Lynx | 7 | The head is a real character. The body is still the wolf's: level back, haunches no higher than the shoulders; close by the fur is shingled leaves |
| 1 | mobs | 1 | 3 | Whiteout Owl | 7 | In flight an 8. Sitting it lies flat like a pigeon, small head, a needle for a tail |
| 1 | mobs | 1 | 4 | Hush Elk | 7 | Antlers and moss are wonderful. The moss on its back reads as a hole; the face is a brown bulb without eye or nostril |
| 1 | mobs | 1 | 5 | Wreckback | 7 | Best idea of the batch. Boiled-lobster red and gloss; both attacks are the same film; the bow reads as a black board |
| 1 | mobs | 1 | 6 | False Lamp | 6 | Sleeves are open boxes, the back a flat board, the promised net cloak is missing: a robot in a hat |
| 1 | mobs | 1 | 7 | Storm Skua | 7 | Reads as an eagle with a necklace. Wants a stout body, short tail and a white wing flash one sees from afar |
| 1 | mobs | 1 | 8 | Veilneck | 8 | A creature people will remember. Lift: thinner shins and clear joints, the hind legs are trousers |
| 1 | mobs | 1 | 9 | Sunjar Scarab | 6 | A pumpkin on spider legs: legs outweigh the body, the head is lost; the first attack shows no movement |
| 1 | mobs | 1 | 10 | Veil Cobra | 6 | The hood is two loose flaps with air between them, the white rag hides the face, spines float off the tail |
| 1 | mobs | 1 | 11 | Thunderquill | 8 | Outline, face and quills are right. Lift: quills must stand up and shake before the volley |
| 1 | mobs | 1 | 12 | Obsidian Rhinoceros | 6 | An inflated toy: smooth balloon skin, folds like rubber rings, the horn dull red plastic and not glass |
| 1 | mobs | 1 | 13 | Vent Crawler | 7 | Dying into a small dead volcano is brilliant. Same legs as the scarab, no head to look at, the first attack shows no movement |

The opening's words. The critic read them and checked that every spoken line of 27 to 50 has a recording, with the gate's name filled in (154 lines looked up; the only 4 without one are Maren's later lines about sleepers, which hold a changing name and lie outside these items); it can't hear, so how they sound is for Noah's ear.

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 1 | opening | 3 | 26 | The shadow play | 9 | Best opening the game could have at this cost. Lift: the hands in the last picture have beads for fingers |
| 1 | opening | 3 | 27 | Who you are, the candle | 9 | 'Anybody else would have moved the candle.' Nothing to fix |
| 1 | opening | 3 | 28 | Odric tells it | 8 | Recorded, and meeting the voice later is a real payoff. Not heard by the critic |
| 1 | opening | 3 | 29 | The titles | 6 | Over a daylight picture the shade behind the words is a stack of visible ovals. At the gate the title lies on the sign that says the same words |
| 1 | opening | 3 | 30 | What others left on the climb | 9 | Boots, chain, birdcage, and a mark you must live up to |
| 1 | opening | 3 | 31 | Keys where they are needed | 8 | Clear and short |
| 1 | opening | 3 | 32 | After a fall | 9 | 'I think I understand the boots now.' pays off the bend below |
| 1 | opening | 3 | 33 | Odric's greeting | 9 | He has watched you, and it shows |
| 1 | opening | 3 | 34 | He notices your class | 9 | Funny for each class, and it comes back days later |
| 1 | opening | 3 | 35 | Why you came | 9 | 'Tell people you came for the gold.' is the hook the first hour lacked. Lift: the player's thoughts and Odric still share a rhythm |
| 1 | opening | 4 | 38 | The Duel Ring | 9 | The rule is now a story, and still clear |
| 1 | opening | 4 | 39 | The Exchange | 9 | 'People come back for those.' 'Both boots.' |
| 1 | opening | 4 | 41 | The walks between | 9 | Short, stops on arrival |
| 1 | opening | 4 | 42 | The short version | 9 | Three rules, three breaths |
| 1 | opening | 4 | 44 | The dream | 8 | A hint, not an answer. Lift: a sound that breathes with the picture |
| 1 | opening | 4 | 45 | The morning | 9 | The key without dust is a better reason than ten gold |
| 1 | opening | 4 | 46 | The first quest | 9 | Reads like your own notes |
| 1 | opening | 4 | 48 | Coming home | 9 | 'Most of the marks have no line.' |
| 1 | opening | 4 | 49 | The first sale | 9 | Quillon could be nobody else |
| 1 | opening | 4 | 50 | Maren and Hask | 8 | Old strength kept. Lift: 'You mention Maren.' is the only thought that says you; all others say I |

36, 37, 40, 43 and 47: the words are 9; the score waits for their pictures.

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 1 | town | 1 | 1 | Arrival green | 8 | A dead tree hung with the boots of everyone who made it: the right first sight. Lift: the lawn left and right of the steps is still empty |
| 1 | town | 1 | 2 | Climb gate | 8 | A real gatehouse with candles in its niches. Lift: a sign of who mends it |
| 1 | town | 1 | 3 | Lookout square | 7 | Compass and seats are right; from the town side it is still a wide empty disc of potato cobbles. Two huge fires in full daylight |
| 1 | town | 1 | 4 | Lookout pots | 7 | Good stone troughs at the Lookout; the shiny red and green jars still stand along the wall on both sides |
| 1 | town | 1 | 5 | Lookout parapet | 8 | Stepped, mended, sat on. Lift: names or marks cut by people who waited there |
| 1 | town | 1 | 6 | Hurdles | 6 | The hurdle is still there; what changed is three glazed jars |
| 1 | town | 1 | 7 | Where the stream leaves town | 6 | Dragon spout, arches and reeds are lovely. The bald boulder with the green wig, the fault on the list, is untouched and in the middle of the picture |
| 1 | town | 1 | 8 | Cliff walk west | 8 | Bees, sheepfold, shrine: three stops with a use. Lift: a keeper at the hives |
| 1 | town | 1 | 9 | Cliff walk east | 8 | Wind chimes, washing, nets: another walk than the west. Lift: sound under the chimes |
| 1 | town | 1 | 10 | Edges of dirt lanes | 6 | Ruts and puddles are right where they are. Most of the edge is still the soft smear, with pale green chips strewn on it like torn paper |
| 1 | town | 2 | 11 | Moonwell basin | 7 | The broken crescent is a great idea. Its tip has a black hole, its stone is white plastic with neon lines, and it stands in a pile of blocks that hides how it is held |
| 1 | town | 2 | 12 | Moonwell mushrooms | 7 | Good uneven shapes in one dead plaster white; at night, the hour they are for, they do nothing |
| 1 | town | 2 | 13 | Duel ring floor | 7 | Sand is right. The black and white tiles read as an anchor on a chessboard, not as two places to stand |
| 1 | town | 2 | 15 | Stone bridges | 8 | Old, patched, overgrown. Lift: one bridge with its own story |
| 1 | town | 2 | 16 | Wooden bridge | 8 | The carved arch makes it a place. Lift: planks of uneven width, one replaced |
| 1 | town | 2 | 17 | Stream banks | 8 | Holds up at two spots not sent in. Lift: the bare mud slope near (96, -80) |
| 1 | town | 2 | 18 | North road | 7 | Tally stones, lanterns and boots left behind are the best of the town. From further back one sees blue sky through the crack in the Wall, right between them |
| 1 | town | 2 | 19 | Lane crossings | 8 | Two different crossings. Lift: a near picture showing which way is which |
| 1 | town | 2 | 20 | Field round the ruins | 8 | The stair now leads to a garden. Lift: the slope on the other side (-6, -42) is still bare |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 2 | places | 1 | 2 | Great tower | 9 | The tower now opens like a hand to carry the harp, and the bronze is real. Best view of the new land |
| 2 | places | 1 | 4 | Stone | 8 | Bands broken by newer blocks, rust, lichen. Lift: a leeward and a windward side that differ |
| 2 | places | 1 | 5 | The way up | 8 | Sunk, mossy, broken slabs and a true dry stone wall. Lift: ruts of the carts that came this way |
| 2 | places | 1 | 6 | Gate giants | 8 | A tired old face, hands that hold the chain. Lift: the plinth's lowest course hovers a hand above the slope |
| 2 | places | 1 | 7 | Gate arch | 9 | Two folded wings one walks between |
| 2 | places | 1 | 8 | Flags | 7 | The anchor and the torn ends are right. In three frames some seconds apart they hardly move, in the windiest place there is |
| 2 | places | 1 | 9 | Wall over the brink | 8 | The stair is closed, the fallen drum tells what happened. Lift: wind-bent grass at the foot |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 2 | mobs | 2 | 2 | Drift Lynx | 8 | High haunches now, reads as a lynx at once. Next: a longer stalking crouch |
| 2 | mobs | 2 | 3 | Whiteout Owl | 7 | Sits like an owl now, but the dying bird ends half sunk in the ground |
| 2 | mobs | 2 | 4 | Hush Elk | 8 | Eye, nostril and real moss, best outline of the set. Next: longer neck fur in motion |
| 2 | mobs | 2 | 5 | Wreckback | 8 | Gloss gone, sweep and raised claws are two attacks. Next: more ship to see from the front |
| 2 | mobs | 2 | 6 | False Lamp | 9 | Drowned faces in a net cloak, the scariest thing there. Next: faces that light with the lamp |
| 2 | mobs | 2 | 7 | Storm Skua | 7 | Stout, white wing flash, right bird. The dying bird ends half sunk in the ground |
| 2 | mobs | 2 | 9 | Sunjar Scarab | 8 | Real head and shield, slimmer legs, opening wing cases. Next: glow spilling on the ground |
| 2 | mobs | 2 | 10 | Veil Cobra | 7 | Hood closed and face free, but strike and spit are the same movement (both use anim strike) |
| 2 | mobs | 2 | 12 | Obsidian Rhino | 8 | Cracked hide and a true black glass horn. Next: cracks with depth, some are flat black triangles |
| 2 | mobs | 2 | 13 | Vent Crawler | 8 | Own legs, a head, attacks that move. Next: square blocks for feet look like toy bricks |
| 1 | mobs | 2 | 14 | Lakemaw | 8 | Swamp on its back, great mouth, death roll. Next: a clear death, it barely falls over |
| 1 | mobs | 2 | 15 | Moon Otter | 7 | A plain otter: broom whiskers, stiff straight back, nothing of the moon by day or at 22 h |
| 1 | mobs | 2 | 16 | Cloud Ray | 7 | Lovely star-dark underside and trailing edge, but the dead ray ends as half a fin sunk in the ground |
| 1 | mobs | 2 | 17 | Ysolde Gale | 7 | The bird glaive is superb. Face is a blank doll mask, arms are tubes, no bigger presence than her guard |
| 1 | mobs | 2 | 18 | Gale Guard | 8 | Spiral shield with broken arrows, clear outline. Next: the bare round shoulder looks unfinished |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 1 | opening | 4 | 36 | The market, one boot | 8 | Words are a 9 and the boot stands where you walk past it. Next: light on the boot, it is a black shape in the shade |
| 1 | opening | 4 | 37 | The Shrine | 8 | The crystal leaning toward you is clear and uneasy, the words match. Next: a gleam inside it that turns with you |
| 1 | opening | 4 | 40 | The Wall stone | 7 | Words are a 9, but the stone is dark blue and smooth, so it isn't a piece of the grey ribbed Wall behind it |
| 1 | opening | 4 | 43 | The wall of keys | 7 | Words are a 9, but the board looks smashed, keys hang over gaps on bare plaster, no dust, and a second row of keys hangs below |
| 1 | opening | 4 | 47 | The lost packs | 7 | Words are a 9, but on the test floor the pack reads as a rock with a tiny lamp, and it isn't shown in its place |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 3 | mobs | 3 | 3 | Whiteout Owl | 8 | The dead bird lies on the ground now. Next: a softer landing, it still flips over on its head first |
| 3 | mobs | 3 | 7 | Storm Skua | 8 | Lies on the ground with its wing flash showing. Next: a second trick of its own, it steals |
| 3 | mobs | 3 | 10 | Veil Cobra | 8 | The spit rears up and throws the head back, told apart at once. Next: hood spreading wider before it |
| 2 | mobs | 3 | 15 | Moon Otter | 7 | Arched back, floats on its back, a moon in its mouth: right idea. But the moon has a football's pattern, and its halo ends in a hard ring |
| 2 | mobs | 3 | 16 | Cloud Ray | 8 | The whole ray lies on the ground. Next: starlight in the belly fading out as it dies |
| 2 | mobs | 3 | 17 | Ysolde Gale | 8 | Twice her guards' height, winged helm, skirt and cloak, a lord at last. Next: a face behind the visor worth looking at |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 1 | opening | 1 | 1 | Rock face | 7 | Real sandstone from straight on, but smeared into long streaks where the wall turns, right beside the player at the camp, the cairn and under the fallen tree |
| 1 | opening | 1 | 2 | Moss | 7 | Good colour, but the patches have hard torn edges like flaking paint |
| 1 | opening | 1 | 3 | The cliff's top line | 7 | Good from near, but from far out it is still a ruler line with small bumps |
| 1 | opening | 1 | 4 | Boulders | 8 | Gone as potatoes, now ledges of the same stone. Next: a few fallen blocks lying where they would land |
| 1 | opening | 1 | 5 | Pines | 8 | A windswept pine that grips the rock. Next: a few dead ones |
| 1 | opening | 1 | 6 | Bushes | 7 | Low flowers are nice up close, but from the bridge the shelf is a cut-out square lawn |
| 1 | opening | 1 | 7 | Grass and flowers | 8 | Tufts along the wall foot, blue flowers. Next: bend them with the gusts |
| 1 | opening | 1 | 8 | Waterfall | 7 | Frayed and falling now, but one side is a dead straight edge from ledge to ledge |
| 1 | opening | 1 | 9 | The spring's mouth | 7 | The hollow is better, but the water begins as a flat square end in the air and the arch casts stepped blocks |
| 1 | opening | 1 | 10 | The road | 8 | Trodden earth, quiet. Next: ruts and wet spots by the falls |
| 1 | opening | 1 | 11 | Ledge undersides | 6 | Roots hang down, but it is still flat planes with knife edges, right over the player's head at the fallen tree |
| 1 | opening | 1 | 12 | Hairpin landings | 8 | The landing grows out of the cliff now. Next: broken edge stones |
| 1 | opening | 1 | 13 | Pillar tops | 8 | Layered stone columns, a real step to fear. Next: scuffs where people land |
| 1 | opening | 2 | 14 | Timber | 8 | Grey, split and mossy, near and far. Next: a new plank among the old |
| 1 | opening | 2 | 15 | Ropes and lashings | 8 | Twisted rope, worn. Next: a frayed end where one gave way |
| 1 | opening | 2 | 16 | The fallen tree | 7 | The idea is right, but the bark is stretched into streaks and the moss stops in straight bands |
| 1 | opening | 2 | 17 | The bottom camp | 7 | First thing in the game: the sailcloth is smeared stone, the log a smooth tube, the fire tiny, the ground around it empty |
| 1 | opening | 2 | 18 | The grave cairn | 8 | A sword in a heap of stones says it all. Next: something small left by a friend |
| 1 | opening | 2 | 19 | Prayer cloths | 8 | Printed signs, faded, uneven. Next: a few torn ones |
| 1 | opening | 2 | 20 | Wayside lanterns | 8 | Stone shrines, each bend with its own thing. Next: offerings that hint at who passed |
| 1 | opening | 2 | 21 | The Warden's face | 8 | A tired old face, a real colossus. Next: eyes in deeper shade seen from the camp |
| 1 | opening | 2 | 22 | The Warden's sign and fires | 8 | No name board, iron baskets at its foot. Next: smoke stains above them |
| 1 | opening | 2 | 23 | The waymark | 8 | A cut stone with signs instead of words. Next: worn edge where hands touch it |
| 1 | opening | 2 | 24 | The wind | 8 | Leaves and thin dust show the gust. Next: grass and cloths leaning with it |
| 1 | opening | 2 | 25 | Birds and clouds | 7 | Clouds are fine, but the birds passing close are flat black cut-outs |
| 2 | opening | 3 | 29 | Title cards | 7 | In the town it is good. Over the climb the shade is still a dark smudge in the sky, and it comes before the words |
| 2 | opening | 4 | 36 | The market, one boot | 9 | Candle, tag, red cloth and one boot: you ask before Odric tells you |
| 2 | opening | 4 | 40 | The Wall stone | 8 | Ribbed like the Wall behind it, worn pale where hands go. Next: a sharper broken top |
| 2 | opening | 4 | 43 | The wall of keys | 8 | Sound old board, webs from key to key, one clean key by itself. Next: move that key clear of the bottles |
| 2 | opening | 4 | 47 | The lost packs | 8 | A real pack with bedroll, lamp and rope, thin smoke from afar. Next: each of the three clearly somebody else's |
| 3 | places | 1 | 8 | Flags and banners | 9 | Alive in the wind now, torn and heavy |
| 1 | places | 2 | 10 | The lower court | 8 | Compass floor and the great chain. Next: signs of the last day here |
| 1 | places | 2 | 11 | The carved panels | 8 | A hand on the horn, gulls over waves, a hand on the chain. Next: light on them, they sit in the dark |
| 1 | places | 2 | 12 | The windows | 8 | Compass, gull and waves in lead. Next: move the stone bar off the round pictures |
| 1 | places | 2 | 13 | The great hall | 9 | An upturned ship for a roof, figureheads along the walls. Next: a table that shows a last meal |
| 1 | places | 2 | 14 | The throne | 9 | A seat in the crook of a ship's anchor, remembered at once |
| 1 | places | 2 | 15 | The hoop lamps | 8 | Ship's wheels with lanterns. Next: one hanging crooked |
| 1 | places | 2 | 16 | The chapel | 7 | The hanging ships are a 9, but the figure at the altar is blotched like camouflage and has no readable face |
| 1 | places | 2 | 17 | The crypt | 7 | The captain's boats are a 9, but the sword still stands on the white cake stand, and stiff ribbons float past it |
| 1 | places | 2 | 18 | Stair beasts and fire bowls | 8 | Its own maned beasts blown by the wind. Next: finer bowls, they are plain green wedges |
| 1 | places | 2 | 19 | The lookout tower | 8 | A great bell to ring over the brink. Next: something seen only from there |
| 1 | places | 2 | 20 | The brink | 7 | The broken quay is the right idea, but it is shown only on the green test ground, not over the real brink |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 3 | mobs | 4 | 15 | Moon Otter | 9 | A small real moon in its jaws, grey seas and a dark side, soft glow at night. You would follow it. Next: let the moon light the water as it floats |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 2 | places | 2 | 16 | The chapel | 8 | A painted figurehead with closed eyes, readable from the pews, under the hanging ships. (Critic's own pictures.) Next: carve the arms, they end in stumps |
| 2 | places | 2 | 17 | The crypt | 7 | A prow standing up through the floor beats any plinth, but from the entrance it hides the legendary sword completely. (Critic's own picture) |
| 2 | places | 2 | 20 | The brink | 9 | A broken quay on arches over the real drop, with the great chain hanging off its end |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 2 | opening | 1 | 1 | Rock face | 8 | The streaks beside the player are gone, grain and cracks at every distance. Next: the fold under the fallen tree still smears |
| 2 | opening | 1 | 2 | Moss | 8 | Broken up by stone and tufts now. Next: darker and wetter near the falls |
| 2 | opening | 1 | 3 | The cliff's top line | 8 | From the climb the crags break the sky well. Next: from far out the stones still sit in a row on a level line |
| 2 | opening | 1 | 6 | The shelf | 8 | Ragged green with heather and flat stones. Next: one bush leaning over the edge |
| 2 | opening | 1 | 8 | Waterfall | 7 | Wavy and white in most views, but from the ledge beside it on the second leg the side by the wall is still one straight line from top to ground |
| 2 | opening | 1 | 9 | The spring's mouth | 7 | Water pours over stones now, but the hollow behind it is still a black rectangle under a stepped arch |
| 2 | opening | 1 | 11 | Ledge undersides | 8 | Layered broken rock overhead, from the worst of the climb to one of the best. Next: drips |
| 2 | opening | 2 | 16 | The fallen tree | 8 | Bark and patchy moss, branches, frightening to cross. Next: the bands at the far end |
| 2 | opening | 2 | 17 | The bottom camp | 8 | Patched cloth, a fire that lights the ground, bowls, socks on a line: somebody lives here. Next: break up the bare ground on the way to it |
| 2 | opening | 2 | 25 | Birds and clouds | 8 | Brown buzzards with bodies and spread fingers. Next: let one land |
| 3 | opening | 3 | 29 | Title cards | 8 | No smudge, words readable over sky and rock. Next: hold the subtitle a little brighter |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 2 | town | 1 | 3 | Lookout square | 8 | A stone compass with benches round it, a place to stop. Next: the needle pointing at something you can see |
| 2 | town | 1 | 4 | Foot of the cliff wall | 8 | The glazed jars are gone, worn millstones and herbs instead. Next: a cat or a coat, somebody's spot |
| 2 | town | 1 | 6 | Gaps in the wall | 8 | Old millstones wedged into the gaps, a mend a miller would make. Next: a prop holding one up |
| 2 | town | 1 | 7 | Where the stream leaves town | 8 | Arched grate with a stone horse, reeds, lilies. Next: the dark slab on the north bank still looks like a lid |
| 2 | town | 1 | 10 | Shoulders of the lanes | 7 | Ruts and a few puddles now, but along most of the lane the soft smear from brown to green is as it was |
| 2 | town | 2 | 11 | Moonwell basin | 9 | Rough old stones and a silver crescent rising out of the water, best at night. (Critic's own pictures) |
| 2 | town | 2 | 12 | Moonwell mushrooms | 8 | Ragged ink caps and shelves on the stones, no more umbrellas. Next: they are dead black at night, a faint light would suit them |
| 2 | town | 2 | 13 | Duel ring floor | 8 | Trodden sand, a pale stone with worn footprints at each end. Next: old scratches between them |
| 2 | town | 2 | 18 | North road to the cave | 9 | Tall stones with a row of marks for each who left, boots at the foot, lamps across the road. You feel where you are going |
| 1 | town | 3 | 14 | The crowned head | 9 | A drowned king with his hand coming up beside him, read at once |
| 1 | town | 3 | 21 | Stone hand | 8 | An open palm with a nest in it. Next: the arm goes into the lawn too cleanly |
| 1 | town | 3 | 22 | Giant's legs | 8 | Sandals, broken shins, the rest lying behind. Next: somebody's washing or a ladder against it |
| 1 | town | 3 | 23 | Fallen head | 8 | A face you can read from the road, with a path to it. Next: a reason for the path |
| 1 | town | 3 | 24 | Empty throne | 8 | Somebody has laid a quilt over a giant's chair. Next: the back is a rough lump beside the sharp steps |
| 1 | town | 3 | 25 | Stone circle, east | 7 | Shown only from far off, where it is as before but with a floor. My own picture hit a fir. It needs a view from inside |
| 1 | town | 3 | 26 | Stone circle, west | 8 | Gates of stone with holes you look through. Next: line a hole up with something |
| 1 | town | 3 | 27 | Ruined halls | 8 | Three different halls now, the owl library is the best. Next: more height in the third |
| 1 | town | 3 | 28 | Ruined houses | 8 | A tree in flower grows where the family sat. Next: the second house is still a low line from the road |
| 1 | town | 3 | 37 | Columns on the north road | 8 | Broken stumps turned into fire bowls and figures. Next: soot |
| 1 | town | 4 | 29 | Watchtowers | 9 | Four towers, four builders, told apart from across the town |
| 1 | town | 4 | 30 | Wanderers' camp, east | 9 | Painted wagons round a fire, a carpet, washing. You want to be asked to sit down |
| 1 | town | 4 | 31 | Wanderers' camp, west | 8 | Round huts, hides and drying fish, another people altogether. Next: more height, it lies flat from the path |
| 1 | town | 4 | 32 | Training yard | 8 | Two giant swords as a gate, a beam over mud. Next: the mud is a shiny brown sheet |
| 1 | town | 4 | 33 | Stable yard | 7 | Good round pen and trough, but the dung heap in front is a smooth brown tent with straws laid on it |
| 1 | town | 4 | 34 | Bathhouse surroundings | 9 | A steaming pool among stones, a boiler with stacked wood: now you know how the water gets hot |
| 1 | town | 4 | 35 | Plots for sale | 9 | A blue door standing alone in a field, a hearth without a house: each plot already asks you to finish it |
| 1 | town | 4 | 36 | Mushroom house | 8 | Shaggy brown cap with lamps under the brim. Next: the snail on top is one smooth curl |
| 1 | town | 4 | 38 | Armory | 8 | One strong tower, one low with a ballista, no toy fort. Next: iron, it is all pale stone |
| 1 | town | 4 | 39 | Map tower | 8 | Battered foot, bands, a hanging bay window. Next: more shade between the bands from the road |
| 1 | town | 4 | 40 | Windmill | 8 | A cap like an upturned boat with a winding pole. Next: flour on the steps |
| 1 | town | 4 | 41 | Stargazer's house | 8 | Ribbed glass dome and a telescope. Next: a light in it at night |
| 1 | town | 4 | 42 | Stash House | 8 | Spikes, a chain round the whole house and a padlock as big as a child. Next: a heavier door |
| 1 | town | 4 | 43 | Bunkhouse backs | 8 | A wash shed, and a long table with lamps. Next: tread the tall grass down around them |
| 1 | town | 4 | 44 | Front gardens, west | 7 | Birdhouse, rainbow and dragon fences are lovely, but the stepping stones at the doors are flat peach-coloured discs |
| 1 | town | 4 | 45 | Front gardens, east | 9 | A boat stood up as a seat, quilts airing, a fence of gears: each says who lives there |
| 1 | town | 5 | 46 | Churchyard | 7 | Yew, gate and boots on a grave are a 9, but the graves are smooth green plastic humps |
| 1 | town | 5 | 47 | Cathedral high altar | 9 | A bronze tree holding the light, small figures bowing under the table |
| 1 | town | 5 | 48 | Stairwell rails | 8 | Rings for the baker, books for the scribe, gears for the clockmaker. Next: the musician's barely differs |
| 1 | town | 5 | 49 | Map tower, upper floors | 8 | A map table as big as the room, stars on the floor. Next: ink and a half-drawn coast |
| 1 | town | 5 | 50 | Windmill, upper floors | 8 | Shaft, gears, meal tub and full sacks. Next: a millstone you can see |
| 3 | places | 2 | 17 | The crypt | 8 | The blade is the first thing you see, standing in a boat among broken paving. Next: the tip barely touches the plank, drive it in |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 3 | opening | 1 | 8 | Waterfall | 8 | Both sides fray now, from the ledge too. Next: spray where it hits the rock |
| 3 | opening | 1 | 9 | The spring's mouth | 8 | A round hollow of broken stone, wet rock inside, only the hole is dark. Next: moss at the lip |
| 1 | mobs | 5 | 19 | Mammoth's tusk ring | 8 | A grave of tusks tied with rope, bone chimes between them, seen from far over the snow. Next: a better skull, it is a smooth cone |
| 1 | mobs | 5 | 20 | Lynx den | 8 | Icicles like teeth over bones and somebody's boots. Next: claw marks in the ice |
| 1 | mobs | 5 | 21 | Owl roost | 8 | White feathers hang from a dead tree and two eyes look out of the hollow. Next: let them blink |
| 1 | mobs | 5 | 22 | Skua ledges | 7 | Nests with stolen goods are right, but the columns are shiny blocks set down on the slope, not rock growing out of it |
| 1 | mobs | 5 | 23 | False beacon | 8 | A leaning mast with a warm lamp over a dark lake, a lie you can see for miles. Next: the wreck it caused, nearer |
| 1 | mobs | 5 | 24 | Tide heap | 7 | The broken boat is good, but the shells are curled red and blue scraps like torn paper |
| 1 | mobs | 5 | 25 | Scarab mounds | 7 | Towers with holes are good, but the amber balls with their bands are basketballs, by day above all |
| 1 | mobs | 5 | 26 | Cobra's nest | 7 | The shed skin is the right idea, but standing up with its round hood it reads as a drum on a post |
| 1 | mobs | 5 | 27 | Thunderquill wallow | 7 | The ring of quills is striking, but it sits on the grass as a brown plate with a clean rim |
| 1 | mobs | 5 | 28 | Horn stone | 8 | A black stone gored open, still glowing in the scratches, black glass at its foot. Next: tracks leading to it |
| 1 | mobs | 5 | 29 | Crawler cone | 8 | A small vent with shed legs round it, you hear them already. Next: sulphur on the ground round it |
| 1 | mobs | 5 | 30 | Mud slide | 6 | A cut-out of brown mud laid over pebbles, its edges and underside visible, and no slide can be read in it |
| 1 | mobs | 5 | 31 | Otter holt | 7 | Shells sorted by colour with one moon among them is charming, but it is a round of green lawn on a stony beach |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 1 | places | 3 | 21 | Desert tables | 8 | Thin hard layers with shade between them, three different shapes. Next: fallen slabs at the foot |
| 1 | places | 3 | 22 | The four sisters | 7 | Still turned beehives with the same wavy stripe round each; beside the new tables and fin they look like the old set |
| 1 | places | 3 | 23 | Desert fin and window | 9 | Real eaten sandstone, two windows with the lake behind, good from below too |
| 1 | places | 3 | 24 | Ice towers | 7 | Broken blocks at last, but from near the white lines curl over the ice like scribbles, not like cracks |
| 1 | places | 3 | 25 | Ice wall | 8 | A wall of split blocks with snow on top. Next: deeper blue in the gaps |
| 1 | places | 3 | 26 | Ice arch | 8 | Built of leaning blocks, you hurry under it. Next: icicles on the inside |
| 1 | places | 3 | 27 | Tundra crag | 7 | Smooth cones with even zebra bands, next to mountains that are properly worn |
| 1 | places | 3 | 28 | Basalt columns | 7 | Taller and more broken, but you still can't pick out one single column |
| 1 | places | 3 | 29 | Headland gate | 8 | A hanging fringe of columns over an arch, lake behind. Next: rubble under it |
| 1 | places | 3 | 30 | The fang | 8 | A clean curved tooth in the moonlight. Next: a crack or a chip, it is very smooth near by |
| 1 | places | 3 | 31 | Lava dyke | 8 | Black crags with glowing seams, you see it was fire. Next: seams that follow the rock's own cracks |
| 1 | places | 3 | 32 | Black glass | 7 | Bigger and simpler, but fat smooth cones with a dull skin. Nothing about them says glass (critic's own picture) |
| 1 | places | 4 | 33 | The Inn Under the Dune | 8 | Sand in the courtyard and one table still laid. Next: from behind it is a pale box with a corner hanging clear of the sand |
| 1 | places | 4 | 34 | The Dry Fleet | 9 | Boats in the dunes, nets still up, a light on in one. Best from inside a hull (critic's own picture) |
| 1 | places | 4 | 35 | The Walker's Well | 7 | The great wheel is a landmark, but its round of paving sticks out over the slope of the dune with shade under it |
| 1 | places | 4 | 36 | The Breathing Ice | 8 | Hide huts, an arch over the hole, fish on lines. Next: breath rising from the hole |
| 1 | places | 4 | 37 | The Hall of One Beast | 8 | You walk in through the jaws, a long fire and a seat of bone. Next: the hide outside is flat orange, give it seams and patches |
| 1 | places | 4 | 38 | The Long Arm | 8 | A fire and a wooden arm that nobody answers. Next: the other tower, far off and dark |
| 1 | places | 4 | 39 | Every One Come Home | 9 | A hill of lanterns in the dark, seen from far, silent close by |
| 1 | places | 4 | 40 | The Landing Nobody Mentions | 8 | Cloth painted as rocks to hide a boat, a clever joke you find out by walking round. Next: one cloth slipped |
| 1 | places | 4 | 41 | Where the Hermit Got It Wrong | 9 | A house upside down with a garden on its ceiling. You laugh, then you climb up |
| 1 | places | 5 | 42 | The Cloud Fishers | 7 | The houses, kites and hung cloud are lovely, but they stand far from the brink on a bare dark field, so the idea is not told |
| 1 | places | 5 | 43 | The Bridge That Stopped | 8 | Goes out over the cloud and ends in scaffolding between two waiting figures. Next: the view back from its end |
| 1 | places | 5 | 44 | The House of Every Bell | 8 | A gable full of bells and beehive cells. Next: one bell gone from its arch, and where it lies |
| 1 | places | 5 | 45 | The Lee | 9 | A village behind a wall of old ship planks, roofs tied down with stones. You feel the wind without seeing it |
| 1 | places | 5 | 46 | The Chapel in the Water | 9 | Leaning into the lake with its lamps still lit under the surface |
| 1 | places | 5 | 47 | Windfall Farm | 8 | Fallen trees that go on bearing, bandaged and propped. Next: the back of the house stands over a raw pit |
| 1 | places | 5 | 48 | Ring for the Ferry | 7 | Jetty and hut are lost in the black and white patches of the shore, and the bell cannot be found in any picture |
| 1 | places | 5 | 49 | The Quiet Under the Ash | 8 | A lane dug down to one red door. Next: ash on the roofs, they look swept |
| 1 | places | 5 | 50 | The Giant's Toll | 8 | An open stone hand beside a barrier made of a tree. Next: carve the tally marks, they are flat black strokes |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 3 | town | 6 | 10 | Shoulders of the lanes | 8 | Ragged edges, tufts growing in, ruts with water. Next: the lane by the map tower is still the plainest |
| 2 | town | 6 | 25 | Stone circle, east | 9 | The stones are hooded people leaning toward the middle. You notice only once you stand among them |
| 2 | town | 6 | 33 | Stable yard | 8 | A real dirty yard with a crumbling heap. Next: hoof marks in the round pen |
| 2 | town | 6 | 44 | Front gardens, west | 8 | Worn stones sunk into the ground before each door. Next: more in flower |
| 2 | town | 6 | 46 | Churchyard | 9 | Grass has taken the graves back; a boat, a door and a pair of boots stand for the people |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 1 | mobs | 6 | 40 | Big animals' charge | 8 | The mammoth hooks with its tusks, rears up and cracks the ground, each told well ahead. Next: the elk and rhino shown the same way |
| 1 | mobs | 6 | 41 | Small hunters' bite | 8 | The lynx creeps flat before it springs, the owl falls out of the night above you. Next: the owl's shadow growing under you as warning |
| 1 | mobs | 6 | 42 | The land's own light | 9 | The lamp goes out, and comes on again behind your back. The best trick of all the creatures |
| 1 | mobs | 6 | 43 | Fire creatures | 8 | Bombs thrown high with rings where they land, you have to move. Next: smoke before the throw |
| 1 | mobs | 6 | 44 | Quills | 7 | It turns its back and shoots, right, but the quills are a few faint white hairs and nothing warns you before they fly |
| 1 | mobs | 6 | 45 | Ways to fall | 9 | The ray comes apart into cloud, the crawler blows up once more and goes cold, the lamp fades out in its owner's hand |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 2 | mobs | 7 | 22 | Skua ledges | 9 | Six-sided columns broken into steps, a stolen crown and arrows in the nests, rock that grew there |
| 2 | mobs | 7 | 24 | Tide heap | 8 | Crab claws and shells one can name, washed against the wreck. Next: some still wet and shining |
| 2 | mobs | 7 | 25 | Scarab mounds | 8 | Sand-crusted lumps with fire inside, quiet by day and lovely at night. Next: one half rolled away with a track behind it |
| 2 | mobs | 7 | 26 | Cobra's nest | 8 | Torn skins draped over the rocks round a clutch of eggs. Next: from near the scales are holes like chicken wire, close most of them |
| 2 | mobs | 7 | 27 | Thunderquill wallow | 8 | Sunk into the grass, mud trodden out at the sides. Next: water standing in it |
| 2 | mobs | 7 | 30 | Mud slide | 7 | Reads as a slide now, but the mud lies on the pebbles with a hard torn edge like brown paper, and no stone comes through it |
| 2 | mobs | 7 | 31 | Otter holt | 8 | Roots, wet earth and shells sorted by colour on the stones. Next: a wet path from the water |
| 2 | mobs | 7 | 44 | Quills | 8 | The crest rises and rattles first, then a fan of striped quills, and the misses stay standing. Next: let you pick one up |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 2 | places | 6 | 22 | The four sisters | 8 | Hard beds, joints and rubble, one family with the tables now. Next: one that has fallen |
| 2 | places | 6 | 24 | Ice towers | 8 | Straight fractures that cross and end. Next: fewer lines, a few deep ones |
| 2 | places | 6 | 27 | Tundra crag | 8 | Gullied like the ranges behind it, bands gone. Next: snow caught in its gullies |
| 2 | places | 6 | 28 | Basalt columns | 9 | True pillars of every height with broken ones at the foot, a place to climb about in |
| 2 | places | 6 | 32 | Black glass | 8 | Blades with flat faces, glowing thin edges and glints. Next: splinters on the ground |
| 2 | places | 6 | 35 | The Walker's Well | 7 | No shade under the paving any more, but the sand against it is a smooth pale blob with a clear edge on the dune |
| 2 | places | 6 | 33 | The Inn Under the Dune | 7 | Was an 8. The corner is closed, but the new drifts are smooth pale domes laid on the sand |
| 2 | places | 6 | 42 | The Cloud Fishers | 9 | On the brink itself, nets full of cloud over the drop. The idea is told in one look |
| 2 | places | 6 | 48 | Ring for the Ferry | 8 | A great bell under a red roof, the first thing you see, you want to ring it. Next: the crates are new and clean |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 3 | places | 7 | 33 | The Inn Under the Dune | 8 | The wall stands in the dune, drifts in the same sand and ripples. Next: sand heaped over one corner of the roof |
| 3 | places | 7 | 35 | The Walker's Well | 8 | The dune rises to the stones by itself, the wheel stands clear against the sky. Next: footprints up to it |

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 3 | mobs | 8 | 30 | Mud slide | 8 | The mud thins out into wet stones and pebbles come through it, a long groove from the top. Next: a tail print in it |
| 1 | mobs | 8 | 32 | Who lives where | 8 | Every land and lake sends its own creatures, day and night differ, no more scorpions at Moon Lake. (Judged from the table and the passing test.) Next: the volcano and the East Cape hardly change at night |
| 1 | mobs | 8 | 33 | Families | 9 | Two grown mammoths with the calves between them, walking on together |
| 1 | mobs | 8 | 34 | Shy ones | 8 | The veilnecks look up, turn and run as a herd with their young. Next: one keeps watch |
| 1 | mobs | 8 | 35 | Raider camp | 8 | They sit round a fire under a cloth, see you, get up and shoot. Next: a sound from the camp before you see it |
| 1 | mobs | 8 | 36 | Herds at the water | 7 | The herd walks along the shore, but in six pictures nobody clearly drinks. A lake still changes nothing you can see |
| 1 | mobs | 8 | 37 | Night | 7 | Lamps moving over a dark moor are right, but all four go in one huddle, so you see a group of creatures and not lights on a shore |
| 1 | mobs | 8 | 38 | Skuas | 9 | They sit on their nests, watch you come and go up all at once |
| 1 | mobs | 8 | 39 | Castle guards | 8 | Bowmen look out over the battlements, the guard faces the gate. Next: one leaning, one walking |
| 1 | mobs | 8 | 49 | Leavings | 9 | 24 things with a story each, such as the tooth with a boot buckle behind it. Next: the drowned plank is hard to read |
| 1 | mobs | 8 | 50 | Warbands | 8 | Bands march under their own banners from home to home. Next: the pole hides the middle of each emblem from one side |

## Not scored: the voices, 46 to 48

The critic can't hear, so these three have no score and are for Noah's ear. What was measured: nothing clips (loudest peaks 0.46 to 0.69), the levels lie close together, mammoth and elk differ clearly from the old bear sound and from each other, the owl calls low, the otter high, the ray long and low. tests/mob_sounds_test.gd passes. Files: /mnt/project-files/critic/dec24/mobs/batch8/voices/.

| Round | Builder | Batch | Nr | Thing | Score | What is missing, or what would lift it |
|---|---|---|---|---|---|---|
| 2 | mobs | 9 | 36 | Herds at the water | 8 | Heads down at the edge, a young one keeps watch on the bank. Next: rings on the water where they drink |
| 2 | mobs | 9 | 37 | Night | 9 | Four harbour lights in a row across the water. You walk up to one and the others close in behind you |
