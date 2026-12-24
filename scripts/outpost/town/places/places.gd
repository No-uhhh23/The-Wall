extends RefCounted
## Places of the town that people made and use, each designed for its one spot: the climbers' tree
## at the head of the climb, the Lookout, what stands along the cliff walk...
## One script per place in this folder, with
##   static func draw(tm: TownMesh, h: Callable)     in the world's own frame; h.call(x, z) is the ground
##   static func finish(root: Node3D, h: Callable)   (if it needs lights, signs or anything that moves)
## They roll dice of their own, so nothing else in town moves when one of them changes.
## No class_name on purpose: preload it.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const SEE := 210.0
const CELL := 48.0

## name -> [script, [[centre, radius], ...] kept clear of trees and bushes,
##          [[x, z, radius, strength], ...] worn to bare earth, [[centre, radius], ...] without grass]
const LIST := {
	"climbers_tree": [preload("res://scripts/outpost/town/places/climbers_tree.gd"), [[Vector2(-70, 18), 11.0], [Vector2(-70, 34), 6.0]],
		[[-70, 26.5, 1.3, 0.9], [-70.4, 25, 1.2, 0.85], [-70.2, 23, 1.2, 0.8], [-69.6, 21, 1.6, 0.8], [-70, 18.4, 2.6, 0.75], [-73.4, 18.6, 1.3, 0.7], [-66.8, 19.4, 1.5, 0.75], [-70, 36, 2.6, 0.9]],
		[]],
	"lookout": [preload("res://scripts/outpost/town/places/lookout.gd"), [], [], []],
	"walk_west": [preload("res://scripts/outpost/town/places/walk_west.gd"), [[Vector2(-113, 34), 5.0], [Vector2(-160, 34), 6.5], [Vector2(-222, 34), 4.0]],
		[[-113.8, 32.6, 0.9, 0.7], [-113.8, 30.8, 0.8, 0.7], [-160, 33.9, 3.4, 0.62], [-160, 30.4, 1.0, 0.8], [-222.8, 31.8, 1.2, 0.7]],
		[]],
	"walk_east": [preload("res://scripts/outpost/town/places/walk_east.gd"), [[Vector2(58, 34), 6.0], [Vector2(97, 34), 7.0], [Vector2(204, 35), 8.5]],
		[[58, 32.6, 1.5, 0.65], [55.5, 33.6, 1.1, 0.5], [60.5, 33.6, 1.1, 0.5], [97, 33.0, 1.6, 0.6], [100, 33.4, 1.2, 0.5], [94, 33.2, 1.2, 0.5], [204, 34.2, 1.5, 0.55], [208.5, 34.2, 1.6, 0.7], [207.5, 31.2, 0.9, 0.6]],
		[]],
	"lantern_road": [preload("res://scripts/outpost/town/places/lantern_road.gd"), [[Vector2(-1, -186), 9.0], [Vector2(-3, -176), 7.0], [Vector2(-4, -164), 7.0]],
		[[-5.6, -184.6, 1.7, 0.8], [3.8, -184.6, 1.7, 0.8], [-1, -188.6, 3.2, 0.7], [-6.6, -186.6, 1.3, 0.6], [4.8, -186.6, 1.3, 0.6]], []],
	"moonwell": [preload("res://scripts/outpost/town/places/moonwell.gd"), [[Vector2(68, -178), 9.0]],
		[[68, -178, 8.2, 0.62], [62.6, -172.6, 1.6, 0.75], [73.6, -173.2, 1.2, 0.6]], []],
	"duel_ring": [preload("res://scripts/outpost/town/places/duel_ring.gd"), [], [[-58, -112, 11.6, 1.0]], [[Vector2(-58, -112), 13.2]]],
	"crossings": [preload("res://scripts/outpost/town/places/crossings.gd"), [[Vector2(-77.6, -42.4), 3.2], [Vector2(74.6, -38.2), 3.6]],
		[[-77.6, -42.4, 2.0, 0.7], [-75.4, -44.4, 1.6, 0.65], [74.6, -38.2, 2.5, 0.75], [73.4, -41.2, 1.5, 0.7]], []],
	"stair_garden": [preload("res://scripts/outpost/town/places/stair_garden.gd"), [[Vector2(-18, -22.6), 9.5]],
		[[-18, -22.6, 3.1, 0.7], [-18, -28.4, 1.2, 0.6], [-18, -15.6, 1.3, 0.75], [-18.6, -13.4, 1.0, 0.7], [-19.8, -11.4, 1.0, 0.7], [-21.4, -9.6, 1.0, 0.7], [-23.2, -8.0, 1.0, 0.7], [-25.0, -6.4, 1.0, 0.7],
			[-14.9, -19.5, 2.3, 0.95], [-21.1, -19.5, 2.3, 0.95], [-14.9, -25.7, 2.3, 0.95], [-21.1, -25.7, 2.3, 0.95]], [[Vector2(-18, -22.6), 6.9]]],
	"rings": [preload("res://scripts/outpost/town/places/rings.gd"), [[Vector2(230, -132), 7.5], [Vector2(-240, -128), 8.5]],
		[[230, -132, 4.2, 0.6], [224.6, -133, 1.6, 0.6], [-240, -128, 3.2, 0.55], [-237.2, -129.6, 1.6, 0.6]], [[Vector2(230, -132), 2.6]]],
	"old_rooms": [preload("res://scripts/outpost/town/places/old_rooms.gd"), [[Vector2(74, 0), 8.5], [Vector2(-92, -84), 8.0], [Vector2(170, -108), 8.5], [Vector2(-170, -104), 8.5], [Vector2(-134, -168), 8.5], [Vector2(202, -168), 8.0],
		[Vector2(44, -32), 5.5], [Vector2(154, -8), 5.5], [Vector2(-98, -124), 5.5], [Vector2(138, -168), 5.5], [Vector2(202, -24), 5.5]],
		[[76.7, 6.2, 1.8, 0.75], [77.8, 8.6, 1.3, 0.65], [-91.1, -77.4, 1.6, 0.75], [-90.7, -75, 1.2, 0.6], [168.4, -101.7, 1.6, 0.75], [167.8, -99.2, 1.2, 0.6], [42.6, -27.9, 1.5, 0.75], [41.9, -25.6, 1.1, 0.6], [156.3, -4.7, 1.5, 0.75], [157.6, -2.8, 1.1, 0.6]],
		[[Vector2(74, 0), 4.2], [Vector2(-92, -84), 4.4], [Vector2(170, -108), 4.6], [Vector2(-170, -104), 4.6], [Vector2(-134, -168), 4.2], [Vector2(202, -168), 4.4], [Vector2(44, -32), 3.2], [Vector2(154, -8), 3.2], [Vector2(-98, -124), 3.2], [Vector2(138, -168), 3.2], [Vector2(202, -24), 3.2]]],
	"old_giants": [preload("res://scripts/outpost/town/places/old_giants.gd"), [[Vector2(78, -83), 7.5], [Vector2(-70, -168), 8.5], [Vector2(-66, -150), 5.0], [Vector2(42, -164), 7.0], [Vector2(-234, 2), 8.0]],
		[[-71.8, 2.6, 2.6, 0.8], [-68.8, 6.0, 1.8, 0.75], [75.5, -79.6, 2.6, 0.8], [73.6, -76.6, 1.7, 0.7], [71.8, -74.0, 1.2, 0.6], [-69, -163.6, 3.0, 0.65], [40.9, -160.6, 2.3, 0.75], [40, -157.6, 1.4, 0.65], [39.2, -154.8, 1.1, 0.5], [-228.4, 1.4, 2.2, 0.75], [-225.6, 1.1, 1.3, 0.65]],
		[]],
}
## Paving taken up again, for a floor of its own: [x, z, radius]
const UNPAVED := [[0.0, 35.0, 3.0], [68.0, -178.0, 8.0], [-58.0, -112.0, 13.4]]


static func clears(p: Vector2, r: float) -> bool:
	for k: String in LIST:
		for c: Array in LIST[k][1]:
			if p.distance_to(c[0]) < c[1] + r:
				return true
	return false


static func bare(p: Vector2) -> bool:
	for k: String in LIST:
		for c: Array in LIST[k][3]:
			if p.distance_to(c[0]) < c[1]:
				return true
	return false


static func paint(ground: TownGround) -> void:
	for k: String in LIST:
		for w: Array in LIST[k][2]:
			ground.stamp_paint(w[0], w[1], w[2], 0, w[3])
	for u: Array in UNPAVED:
		for j in range(floori(u[1] - u[2]), ceili(u[1] + u[2]) + 1):
			for i in range(floori(u[0] - u[2]), ceili(u[0] + u[2]) + 1):
				if Vector2(i - u[0], j - u[1]).length() <= u[2] - 0.4:
					var k := ((j - int(TownGround.Z0)) * TownGround.SX + i - int(TownGround.X0)) * 4
					ground.paint[k] = 200
					ground.paint[k + 1] = 0
					ground.paint[k + 2] = 0


static func build(town: Node3D, only := PackedStringArray()) -> void:
	var root := Node3D.new()
	root.name = "Places"
	town.add_child(root)
	if only.is_empty() or "verges" in only:
		await preload("res://scripts/outpost/town/places/verges.gd").lay(root, town)
	if only.is_empty() or "banks" in only:
		await preload("res://scripts/outpost/town/places/banks.gd").lay(root, town)
	for k: String in LIST:
		if not only.is_empty() and not k in only:
			continue
		var tm := TownMesh.new()
		tm.plants = town._plants
		var script: GDScript = LIST[k][0]
		script.draw(tm, town._gy)
		await Pace.rest("place: " + k)
		tm.commit_in_squares(root, k, CELL, SEE)
		if script.has_method("finish"):
			script.finish(root, town._gy)
		await Pace.rest("place: " + k)
