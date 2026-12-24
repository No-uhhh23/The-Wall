# Asset checklist

One line for every asset in the game. The bar it has to meet: [QUALITY_BAR.md](../QUALITY_BAR.md).

| File | Checked by |
|---|---|
| [outpost.md](outpost.md) | Check every asset in the outpost |
| [beyond.md](beyond.md) | Update every outdated structure beyond |
| [characters_items.md](characters_items.md) | Check every character, creature and item |
| [far_views_town.md](far_views_town.md) | Improve far views from town |
| [new.md](new.md) | whoever builds it |
| [far_views_north.md](far_views_north.md) | Improve far views in the north |
| [screens_sound_speed.md](screens_sound_speed.md) | open |

It is split by checker so that two threads rarely edit the same file.

**State**, set by the checker:
- `todo` nobody has looked yet
- `fixing` looked at in its place, not good enough, being improved
- `review` pictures are with the critic
- `ok` looked at in its place, meets the bar, nothing changed
- `done` improved and merged

Put what you saw in the note in a few words, with the PR number. Do not write `ok` for something you have not seen in
a picture.

**Critic** is the critic's column alone: `good`, `fix: ...`, or `in, left: ...` for something that went in with a fault
still open. Lines the checker calls `ok` are sampled, not all looked at again.
