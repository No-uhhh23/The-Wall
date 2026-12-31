# Quality bar

What "good" means in The Wall, taken from Noah's own feedback. Everyone who builds or checks something reads
this first. The critic (thread "Critique every build for quality") judges against it.
Which asset is in which state: [docs/quality/](quality/README.md).

**The one test:** would Noah, walking past at normal speed and then stopping to look, take a screenshot to
complain? They play at 4K, third person, camera about 2.75 m behind the character, and they do stop and look.

## Looks

1. **Shapes are modelled, not assembled.** No bare boxes, cones, spheres, cylinders or "elongated spheres". Real
   outlines are uneven, curved, tapered, chipped, bent. ("This is not minecraft", "hotdogs with eyeballs",
   "plants, not shapes".) A box is only fine where a person would really have made one, and then its edges are worn.
2. **Sculpted, not painted on.** Stones, carvings, planks and roof tiles have depth you see from the side. A flat
   face with a picture of cobbles on it fails.
3. **Surfaces have material.** No single flat colour. Grain, wear, dirt low down, moss where it is damp, lighter
   worn edges. It must still read as the thing it is: stone, not playdough.
4. **Nothing repeats where you can see it.** No tiling, mirrored or stretched texture. No row of the same mesh in
   the same size and turn. Neighbours differ in shape, size, turn and colour.
5. **Scatter is clumped.** Plants, stones and litter come in groups and gaps, big ones with small ones around them.
   Never an even spread, never a ruler line, never a hard edge where one ground meets another. Things thin out.
6. **It stands in the world.** Nothing floats, nothing sinks to its waist, nothing cuts through a neighbour: roofs,
   posts, windows in towers, weapons through legs, paths cut into dirt. Check it on a slope, too.
7. **It is worn, and it belongs.** Wood is rustic and hand-worked, never even floorboards. Buildings show what they
   are for. Props are what you would really find in that place, at a size a person could use.
8. **Light behaves.** No washed-out glow, no neon, no streaks or darts, no flicker (two faces in the same plane), no
   dark blotches, no person lit differently from the ground they stand on. Glow is rare and has a source.
9. **Weather and effects are natural.** Dust is dust, rain is rain. No glowing lines, no bright quads, no hard
   edges where an effect meets the ground.
10. **It holds up far away.** Far scenery is sharp, not smeared or blocky, and nothing pops in close by.
11. **No writing where a symbol will do.** No floating words except people's names, small. Signs are one worn slab
    with carved letters. Cave gates carry the name of their land engraved in the rock (Noah, Dec 31); far-side gates symbols only.

## People and creatures

12. **You can see the face.** No helm, hood, fringe, awning or shadow over it in town.
13. **Heads are the right size**, whole and round, and one skin colour. Men are bigger than women, with heads to match.
14. **Bodies are anatomy.** A creature has a chest, haunches, joints and weight. Clothes hang, cover and move; no
    skin through cloth, no doubled legs, no cleavage, no boxy fronts.
15. **Motion is human.** Weight, easing and turning before walking. No sliding, snapping, jumping up, leaning back
    or stiff poses. A trail or ripple follows the path really taken.
16. **Everyone is someone.** Different age, hair, build and clothes. Lily's look is hers alone.
17. **Weapons stay away in the outpost**, except in duels.

## Sound

18. **Quiet and real.** Recorded or recorded-sounding, never harsh, abrupt or loud. Different takes so it does not
    repeat. Speech is English words, spoken naturally, from where the speaker stands.

## Play

19. **There is always a way through and a way out.** No closed bowls. Doors, counters, paths and stairs stay clear.
20. **The first hour is survivable.** Dangerous places look dangerous before they kill you.
21. **It reads as wonder, mystery or terror.** A new place beyond the Wall needs one thing you would tell a friend
    about, and something to find for whoever looks closer. Empty is a fault; so is clutter.
22. **Places differ.** Two towns, castles or camps must be told apart from their outline alone.

## Speed

23. **The loading animation never freezes.** No main-thread job over about 50 ms while the curtain is down. Slice with
    `Pace.rest()` or work on a thread (HANDOFF.md, "Loading screens"). Check: `tests/load_stall_test.gd`.
    Loading must not get longer than it was: say both numbers.
24. **Everything has a cost limit.** `tests/budget_check.gd` counts it and names what is over (its top comment has the
    command). "Far" is what is still drawn from 200 m away: small things must be gone, big ones must be simple.

    | One asset | Triangles | Draws | Lights | Scripts every frame | Far triangles | Far draws |
    |---|---|---|---|---|---|---|
    | person in clothes | 125k | 22 | 0 | 12 | 0 | 0 |
    | monster | 40k | 36 | 1 | 4 | 10k | 24 |
    | boss | 90k | 60 | 3 | 8 | 90k | 60 |
    | house, inside included | 300k | 100 | 6 | 2 | 60k | 25 |
    | prop, stall, sign | 60k | 16 | 2 | 2 | 10k | 6 |
    | gate court beyond | 300k | 60 | 5 | 2 | 60k | 20 |
    | small place beyond | 200k | 80 | 5 | 2 | 40k | 25 |
    | hidden place | 250k | 60 | 5 | 3 | 40k | 15 |
    | landmark | 350k | 120 | 12 | 3 | 150k | 60 |
    | castle | 320k | 145 | 24 | 3 | 150k | 80 |
    | wonder | 300k | 40 | 3 | 2 | 150k | 30 |
    | whole town beyond | 3M | 350 | 32 | 12 | 600k | 120 |
    | find, stash, note | 25k | 12 | 1 | 1 | 0 | 0 |

    | One frame, shadows included | Triangles | Draws | Lights on screen | Scripts every frame |
    |---|---|---|---|---|
    | outpost | 19M | 5,000 | 16 | 400 |
    | beyond the Wall | 6M | 3,000 | 16 | 300 |

    - No light in the open world has a shadow, and every light has distance fade.
    - A script further than 40 m from the player rests or runs a few times a second. No searching the whole tree in
      `_process`.
    - Longest single frame while playing: 33 ms. Building, loading or filling something in takes many small slices.
      Checks: `tests/town_hitch.gd`, `tests/perf_probe.gd`.
    - Repeated things are one MultiMesh with a detail level for far away, share materials and fade out with
      distance. Small things cast no shadow.
    - Limits come from the town of Dec 20, which ran inside 60 frames a second on Noah's graphics card. Counting is
      not timing: a costly shader or a screen full of glass passes this check and can still be slow.
    - Saving must not show. Give a before and an after picture from the same spot, at a player's eye height.
    - On purpose over a limit: say why in `ALLOWED` at the top of the check.
25. **Repository stays small.** No unused assets. Say so if you add more than 5 MB.

## Getting a verdict

Before merging anything a player sees or hears, message the critic thread with:

- the branch, and one line on what changed
- pictures under `/mnt/project-files/<your topic>/`, taken **in its place in the real game**, not only in a gallery:
  near (2 to 4 m, the height of a player's eyes), far (30 m or more), by day and by night; for motion a filmstrip
- a before picture, and draws and triangles before and after

`tests/look.gd` takes such pictures of any spot in one run (its top comment has the command). In cloud pictures
(opengl3) window flowers and ivy come out black; on Noah's PC they are coloured, so that is not a fault.

The answer is **good**, or a short numbered list of things to fix. Fix those, not everything. After two rounds the
work goes in if it is clearly better than before, and what is left is written in the checklist.
Work that nobody can see (tests, tools, notes, a crash fix) needs no verdict. An urgent fix may go in first and be
looked at afterwards. No answer within 20 minutes: merge if it meets the bar, and leave the state at `review`.

Never run anything on Noah's PC. Look before you delete.
