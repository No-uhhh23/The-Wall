# The Duel Ring, sculpted

Everything Noah sees in the ring is made here in Python and only shown by the game (`scripts/outpost/town/duel_arena.gd`).

- `dragon.py`: the dragon itself (head, scales, the whole post with its stone).
- `ring.py <dir> [pixels]`: the floor: the seal with its two dragons, the floors of the fighters, vow stone, scars, runes, steps. 2.5 min at 4096. `--again` only writes the files out again.
- `stand.py <dir>`: the stands and the serpent kerb, one sheet for both. 20 s.
- `post.py <dir> [pixels] [triangles]`: thins the post and bakes the fine one onto it (Blender). 50 s.
- `banner.py <dir>`: what is woven into the banners.
- `pack.gd`: the meshes into `models/duel/*.res`. The `.webp` and `seal_flow.png` go into `art/textures/duel/`.
- `look.py`: a quick clay picture of a mesh.

Needs `pip install bpy numba scipy scikit-image opencv-python-headless pillow`. Pictures in the game: `tests/duel_ring_shots.gd`.
