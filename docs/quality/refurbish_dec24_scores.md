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
