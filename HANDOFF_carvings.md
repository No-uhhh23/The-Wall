# Handoff: sculpted carvings, hanging moss, crystals (paused Dec 19)

Branch claude/carvings-*, work in progress, paused on Noah's request (usage). Rendered in the
cloud only, not checked in the game on Noah's PC. Nothing here is verified as finished.

## Done (in this branch)
- scenes/wall/materials/ancient_stone.gdshader (all 16 shaft gates, their dais rings and
  medallions): carvings now have real depth. Parallax occlusion march of carve() within ~16 m
  (8-22 steps), bevel normals at carve_depth (0.13 m at relief 1), darker AO in recesses,
  much less painted groove colour, lichen muted and kept off the cuts. First render
  (before 0.075 m depth) looked more carved; the 0.13 m version is NOT rendered yet.
- scripts/plants/plant_mesh.gd `_hang`: hanging moss strands are two crossed, narrower cards
  instead of one flat card (not rendered yet; PC session also works on plants: check merge).
- New scripts/beyond/crystal_cluster.gd (CrystalCluster): randomized druses built with
  Masonry.crystal (5-7 uneven sides, off-centre tips, satellites, foot shards, fallen
  double-ended crystal) using art/shaders/crystal.gdshader with palettes. Used by:
  beyond_scatter (9 field variants, collision 9 m), beyond_sites and beyond_isles `_crystal`,
  secret_builder crystal dressing, shaft_gate shimmer/frost crystals. BeyondMats resolves
  "crystal_<palette>"; shaft_gate uses "g_crystal_violet"/"g_crystal_ice".
  tests/crystal_shots.gd renders them (rendered once, not yet looked at).

## Still to do
- Look at renders: tests/crystal_shots.gd, tests/shaft_gate_shots.gd (-- --only=verdant_close,
  frost_close,shimmer_close), tune carve_depth / POM if it swims or costs too much.
- Painted rings on the shimmer dais/forecourt (g_medal style 4) and "smudged ground patches"
  in Noah's second screenshot: check after the shader change; ground patches not looked at.
- Orange "rock shards" in Noah's first screenshot: not identified yet.
- Run headless tests that touch these: tests/secrets_test.gd, tests/beyond_castles_test.gd.
- Gotcha: wall_shots.gd / shaft_gate_shots.gd can hang after quit; kill once PNGs are saved.
