# The bar for music beyond the Wall

Set Dec 23 2026 by the critic, on Noah's ask: adventure and whimsy, "but it is dangerous out there. When things are
heating up we really need to have some bangers that are action packed and reflect the heat of the moment when your
entire inventory is on the line." Separate playlists. "Don't stop until you have masterpieces."

The ten outpost songs are finished and loved. Nobody changes them. They show the taste: a tune you can hum, a small
band with recorded players, clear air between the instruments.

A track passes when it would be missed if it were taken out. "Nothing wrong with it" is a fail.

## What is wrong with what plays there today (measured Dec 23)

| | the ten loved songs | today's two fights | today's boss, all layers |
|---|---|---|---|
| bite, 1 to 2.5 kHz (share of the sound) | -9 to -13 dB | -16 and -19 dB | -13 dB |
| edge, 2.5 to 6 kHz | -17 to -23 dB | -26 and -27 dB | -22 dB |
| swing (loud parts against quiet parts) | 2.0 to 3.8 LU | 1.7 and 2.5 LU | 0.9 LU |

- The fights are dull and dark: everything lives under 400 Hz, so the drums are felt as mud and the tune is buried.
- They are flat. The boss has 0.9 LU between its quietest and loudest moments: a wall, not a build.
- `combat_green` waits 8 bars, 14 seconds, for its tune. Many fights are over by then. No note of its tune crosses a barline.
- One taiko bar plays 24 times in 32. The ostinato has 6 different bars. Nothing ever leaves its home mode.
- Both loops are under 55 seconds, and every fight starts them again from the first bar.
- The change into battle is a crossfade between unrelated tempos, off the beat, with no hit to announce it.

## Rules for every track

1. **A hook that survives being whistled.** Two to four bars with a shape of its own: one clear high point, one leap or
   rhythm that nobody else in the game has. Written down as rhythm alone it must still be recognisable.
2. **The hook grows.** Statement, answer, a contrasting middle, and a return that is changed: other harmony, other
   instrument, a counter-tune, an extension. A literal repeat of a full section earns its place or goes.
3. **One family.** The Wall motif (5 1' 7 5 6) belongs to the place. At least half the new tracks carry it, disguised:
   turned over, in the bass, stretched, in the minor. Someone should notice in hour ten, not minute one.
4. **Harmony that goes somewhere.** At least eight different bars of harmony, a bass line that is a second tune and not
   a row of roots, and at least one chord from outside the mode that changes how the tune feels.
5. **Parts with jobs.** Never more than: tune, answer, engine, bass, colour. At any moment one is in front. Something
   enters or leaves at least every eight bars, and at least once the band drops to two or three players.
6. **Recorded players lead.** Synthesised choir, duduk, pipes and deep drums may support. They never carry the hook.
   Fast repeated notes need several takes, moving accents and small timing, or they sound like a machine gun.
7. **Playable.** Notes stay in the real range, wind and brass get places to breathe, runs lie under the hand.
8. **No accidental rubs.** Held semitones and close low notes are listed by the tool. Each is either meant or fixed.
9. **The end wants the beginning.** The last bar leans into the first (a dominant, a pickup, a fill). No click, no hole:
   tails wrap round. Do not end every loop on a long tonic chord.
10. **Unlike its neighbours.** Different metre, tempo, lead instrument and mode from the track before and after it.

## Adventure (the open land)

- Two to three minutes, 80 to 120 bpm or a slow piece that flows as if faster. It walks; it does not stroll.
- A wide tune with real leaps, and one arrival the whole track has been climbing to, two thirds of the way in or later.
- Danger in the corner of the eye: a shadowed chord, a low pulse, an answer that comes back wrong. If it could play in
  the outpost, it fails. This is the first question asked of every track here.
- It breathes. Stretches with no tune at all, and silence between plays, are part of the piece.

## Whimsical

- The joke is in the writing, not in a glockenspiel: a bar with a beat missing, a cadence that lands next door, a bassoon
  that comes in early, a phrase of five bars.
- Light on its feet: short notes, holes, plucked and blown. Never sweet for more than eight bars together.
- One moment goes quietly wrong: the fairy ring notices you.

## Battle

- **First two seconds:** a hit and a pickup that say it has started. The groove is whole by bar 2.
- **The hook arrives within 8 seconds.** The opening riff should be a hook in itself.
- **The riff is the engine.** It has holes and off-beat accents; it is not sixteenths up and down a chord. At least a
  fifth of the tune's notes start off the beat, and some are held over the barline.
- **Drums play music.** At least four different one-bar patterns, fills that differ, ghost notes, a backbeat to move to.
  An odd metre must have a pattern the body can learn in two bars.
- **A real build.** Riff, tune, turn, breakdown, climax. A bar or two where the floor drops away before the biggest
  entry. A lift in key, register or drum speed for the last chorus. Swing at least 4 LU.
- **Stakes, not only speed.** One phrase must ache: a long line over the running engine that says what you stand to lose.
- 130 to 175 bpm felt. Ninety seconds before anything returns unchanged; two minutes or more is better.
- **It fights in the open.** Bite -9 to -14 dB and edge -16 to -22 dB, against today's -19 and -27. Low end tight.
- Several fights in the pool, unlike each other, and never the same one twice running. One for the commonest brawl, one
  for being outnumbered or hurt, one each for the hard places, and bosses of their own.
- **Bosses:** every stage is a new event (new tune, key or metre), not the same bars with more on top.

## The change into battle, and out of it

1. Hunted before hit: a pulse at the battle's own tempo and key, so the fight breaks out of it.
2. A blow lands: a hit within 0.3 s, and the battle takes over on the next beat, never more than 0.7 s later. No plain crossfade.
3. The battle comes in at one of several entrances, chosen in turn, so bar 1 is not heard forty times an hour.
4. Heat follows the fight (numbers, health, stage) and only steps up or down on a barline.
5. When it is over the music finishes its phrase, lands, and leaves some seconds of nothing before the land returns.
6. A second fight soon after picks the battle up again; it does not begin over. No flapping at the edge of a fight.
7. No hitch: everything is loaded before it is needed.

## After an hour

An hour out there may be forty fights and thirty minutes of walking. Count, per track, how often a player hears its
first bar and its loudest bar in that hour. Over about 12 for either is too many: more tracks, more entrances, or more silence.

## Numbers (`python tools/music/critic.py`)

| | adventure, whimsy | battle | boss, all layers together |
|---|---|---|---|
| loudness | -19 to -22 LUFS | -15 to -17 | -14 to -16 |
| true peak | under -1.5 dB | under -1.5 | under -1.0 (today it touches 0.0) |
| peak over loudness | 13 dB or more | 11 or more | 11 or more |
| swing | 4 LU or more | 4 or more | 4 or more |
| bass in both ears alike (`lowmono`) | over 0.6 | over 0.85 | over 0.85 |
| lost in mono (`mono`) | better than -2 | better than -1.5 | better than -1.5 |
| click at the seam | under 1.5 | under 1.5 | under 1.5 |

The numbers are guard rails. Meeting them is not a pass, and breaking one for a musical reason is allowed if it is argued.
Speech and blows sit at 1 to 4 kHz: fights need bite there, so the game ducks music under speech rather than the score being dull.

## Verdicts

Each track is marked out of ten on **hook, growth, harmony, band and drums, sound, fit** (does it belong beyond the Wall, at
that moment). It passes at 8 or more on every line, and 9 on the hook for a battle or boss. Below that it goes back
with bars and notes named. No averages: one weak line is a fail.

Every verdict says what it rests on:
- **Read** from the score: notes, rhythm, harmony, form, ranges. Firm.
- **Measured** from the render: loudness, colour, build, seams, attacks. Firm.
- **Judged**: whether the hook sticks, whether it moves you, whether a sample sounds real. The critic cannot hear.
  These are an educated guess until Noah has listened, and are listed for Noah as such.

To ask for a verdict, send: the track names, the branch, the rendered files, and one line on what each is for.
Verdicts go in `/mnt/project-files/music-beyond/VERDICTS.md`.

## Where this comes from

- Breath of the Wild's field battle: mostly 7/4, a key change on a run into the tune at 0:32, percussion in front; the same
  article finds it bland for want of low weight. https://www.zeldadungeon.net/?p=143188
- Its open land: short cells and silences long enough that you stop waiting for music.
  https://gamedeveloper.com/audio/breaking-the-loop-a-look-at-the-cinematic-music-of-breath-of-the-wild
- Repeating figures that stay alive by keeping the rhythm and changing the notes, or by stepping back.
  https://pillowmath.github.io/musings/ostinato-repetition.html
- Bosses in tiers of key, tempo and players, with the villain's own theme.
  https://www.gamedeveloper.com/audio/getting-making-game-music-that-fits---classic-genre-series---boss-music
- What people remember of boss themes: odd metres, key changes, sad tunes over fierce rhythm, a sung line rising out of
  drums. https://www.lacedrecords.com/blogs/blog/epic-video-game-boss-battle-themes
- Switch points on beats and bars, bridging pieces, hits that hide the join (Sekiro), a cooldown against flapping, exits
  too far apart (Skyrim). https://etheses.whiterose.ac.uk/27365/ (chapter 3)
- A whole game mix near -24 LUFS with peaks under -1 dBTP. https://audiokinetic.com/en/mastering-a-game-with-wwise-part1

The numbers for hook timing, swing, note counts and the hour are the critic's own judgement, set against the measurements above.
