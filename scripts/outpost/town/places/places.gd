extends RefCounted
## Places of the town that people made and use, each designed for its one spot: the climbers' tree
## at the head of the climb, the Lookout, what stands along the cliff walk...
## One script per place in this folder, with
##   static func draw(tm: TownMesh, h: Callable)     in the world's own frame; h.call(x, z) is the ground.
##                                                    Runs on a worker: no nodes in here, they go into finish()
##   static func finish(root: Node3D, h: Callable)   (if it needs lights, signs or anything that moves)
## They roll dice of their own, so nothing else in town moves when one of them changes.
## No class_name on purpose: preload it.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const SEE := 210.0
const FINE := 75.0      # as far as the little things show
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
	"fallen_stone": [preload("res://scripts/outpost/town/places/fallen_stone.gd"), [], [[3.4, -177.6, 1.6, 0.95]], [[Vector2(3.4, -177.6), 1.75]]],
	"market_yard": [preload("res://scripts/outpost/town/places/market_yard.gd"), [[Vector2(-1.5, -48.5), 5.5]],
		[[0.6, -40.0, 2.0, 0.9], [1.6, -36.8, 1.8, 0.85], [-0.6, -43.6, 2.0, 0.95], [-3.6, -43.6, 1.9, 0.9], [-5.8, -42.9, 1.5, 0.8], [12.3, -38.6, 1.8, 0.85], [11.4, -42.4, 1.9, 0.9], [11.2, -44.6, 1.9, 0.85], [8.2, -46.4, 2.2, 0.9],
			[7.6, -51.6, 2.2, 0.8], [-2.0, -46.8, 3.0, 0.95], [-4.0, -49.2, 3.0, 0.85], [-2.4, -51.8, 2.9, 0.9], [-5.6, -46.4, 2.0, 0.7]],
		[[Vector2(-2.0, -48.0), 3.6]]],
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
	"old_rooms": [preload("res://scripts/outpost/town/places/old_rooms.gd"), [[Vector2(74, 0), 8.5], [Vector2(-87, -67), 8.0], [Vector2(-170, -104), 8.5],
		[Vector2(44, -32), 5.5], [Vector2(154, -8), 5.5], [Vector2(-98, -124), 5.5], [Vector2(138, -168), 5.5], [Vector2(202, -24), 5.5]],
		[[76.7, 6.2, 1.8, 0.75], [77.8, 8.6, 1.3, 0.65], [-86.1, -60.4, 1.6, 0.75], [-85.7, -58, 1.2, 0.6], [-166.7, -98.4, 1.6, 0.75], [-165.4, -96.1, 1.2, 0.6], [42.6, -27.9, 1.5, 0.75], [41.9, -25.6, 1.1, 0.6], [156.3, -4.7, 1.5, 0.75], [157.6, -2.8, 1.1, 0.6]],
		[[Vector2(74, 0), 4.2], [Vector2(-87, -67), 4.4], [Vector2(-170, -104), 4.6], [Vector2(44, -32), 3.2], [Vector2(154, -8), 3.2], [Vector2(-98, -124), 3.2], [Vector2(138, -168), 3.2], [Vector2(202, -24), 3.2]]],
	"old_giants": [preload("res://scripts/outpost/town/places/old_giants.gd"), [[Vector2(78, -83), 7.5], [Vector2(-70, -168), 8.5], [Vector2(-66, -150), 5.0], [Vector2(42, -164), 7.0], [Vector2(-234, 2), 8.0]],
		[[-71.8, 2.6, 2.6, 0.8], [-68.8, 6.0, 1.8, 0.75], [75.5, -79.6, 2.6, 0.8], [73.6, -76.6, 1.7, 0.7], [71.8, -74.0, 1.2, 0.6], [-69, -163.6, 3.0, 0.65], [40.9, -160.6, 2.3, 0.75], [40, -157.6, 1.4, 0.65], [39.2, -154.8, 1.1, 0.5], [-228.4, 1.4, 2.2, 0.75], [-225.6, 1.1, 1.3, 0.65]],
		[]],
	"watchtowers": [preload("res://scripts/outpost/town/places/watchtowers.gd"), [[Vector2(-244, 18), 6.0], [Vector2(244, 18), 6.5], [Vector2(-233, -178), 7.0], [Vector2(233, -178), 6.5]],
		[[-240.4, 17.5, 1.9, 0.75], [-237.6, 17.1, 1.4, 0.65], [240.6, 17.5, 1.7, 0.75], [238, 17.1, 1.3, 0.65], [-230.4, -176, 1.9, 0.75], [-228, -174.2, 1.4, 0.65], [230.2, -176.4, 1.9, 0.75], [228, -174.4, 1.6, 0.7]], []],
	"camps": [preload("res://scripts/outpost/town/places/camps.gd"), [[Vector2(205, -100), 12.5], [Vector2(-205, -100), 12.5]],
		[[201.5, -99.4, 1.8, 0.8], [205.2, -96.2, 2.0, 0.8], [208.6, -101.6, 1.8, 0.75], [202.4, -106.4, 1.6, 0.75], [205.6, -91.2, 1.7, 0.75], [-204.8, -96.2, 2.0, 0.8], [-201.6, -102.2, 1.8, 0.8], [-209.4, -101, 1.8, 0.75], [-198.8, -97.8, 1.7, 0.7], [-206, -91, 1.7, 0.75]], []],
	"gardens": [preload("res://scripts/outpost/town/places/gardens.gd"), [[Vector2(145.9, -37.7), 2.6], [Vector2(148.6, -41.4), 2.3], [Vector2(154.5, -39.9), 2.3], [Vector2(179.6, -60.7), 2.6], [Vector2(179.9, -56.1), 2.3], [Vector2(176.0, -54.2), 2.3], [Vector2(214.0, -46.5), 2.6], [Vector2(212.6, -51.3), 2.3], [Vector2(207.4, -51.7), 2.3], [Vector2(143.8, -97.9), 2.6], [Vector2(140.2, -94.3), 2.3], [Vector2(142.7, -89.3), 2.3], [Vector2(120.1, -108.0), 2.6], [Vector2(124.7, -108.2), 2.3], [Vector2(126.9, -103.5), 2.3], [Vector2(141.4, -136.3), 2.6], [Vector2(141.7, -140.9), 2.3], [Vector2(146.3, -142.5), 2.3], [Vector2(191.7, -138.4), 2.6], [Vector2(191.3, -143.0), 2.3], [Vector2(187.4, -144.2), 2.3], [Vector2(-146.7, -39.3), 2.6], [Vector2(-149.3, -43.4), 2.3], [Vector2(-154.6, -42.3), 2.3], [Vector2(-170.4, -57.4), 2.6], [Vector2(-173.4, -53.8), 2.3], [Vector2(-178.6, -55.6), 2.3], [Vector2(-205.9, -46.0), 2.6], [Vector2(-208.2, -50.3), 2.3], [Vector2(-213.6, -49.5), 2.3], [Vector2(-230.4, -58.8), 2.6], [Vector2(-227.6, -54.8), 2.3], [Vector2(-221.6, -56.3), 2.3], [Vector2(-149.2, -86.5), 2.6], [Vector2(-144.2, -85.8), 2.3], [Vector2(-141.3, -91.4), 2.3], [Vector2(-122.5, -99.6), 2.6], [Vector2(-126.2, -102.4), 2.3], [Vector2(-124.7, -108.0), 2.3], [Vector2(-140.3, -137.1), 2.6], [Vector2(-139.9, -141.8), 2.3], [Vector2(-145.3, -144.4), 2.3], [Vector2(-182.9, -138.9), 2.6], [Vector2(-185.3, -142.7), 2.3], [Vector2(-189.4, -142.0), 2.3], [Vector2(-123.8, 20.4), 2.6], [Vector2(-121.8, 24.5), 2.3], [Vector2(-116.8, 24.1), 2.3], [Vector2(166.7, 18.4), 2.6], [Vector2(165.9, 23.3), 2.3], [Vector2(161.0, 24.2), 2.3]],
		[[152.8, -40.2, 0.8, 0.75], [152.8, -41.4, 1.0, 0.8], [176.7, -54.7, 0.8, 0.75], [177.5, -53.8, 1.0, 0.8], [208.5, -51.4, 0.8, 0.75], [209.0, -52.6, 1.0, 0.8], [141.8, -91.5, 0.8, 0.75], [140.8, -90.8, 1.0, 0.8], [126.0, -105.0, 0.8, 0.75], [127.1, -105.6, 1.0, 0.8], [145.7, -142.1, 0.8, 0.75], [144.8, -143.0, 1.0, 0.8], [189.2, -143.5, 0.8, 0.75], [189.2, -144.7, 1.0, 0.8], [-153.0, -42.4, 0.8, 0.75], [-153.1, -43.6, 1.0, 0.8], [-176.4, -55.0, 0.8, 0.75], [-176.9, -53.9, 1.0, 0.8], [-211.0, -49.7, 0.8, 0.75], [-211.5, -50.8, 1.0, 0.8], [-223.0, -56.2, 0.8, 0.75], [-223.3, -54.9, 1.0, 0.8], [-142.4, -89.6, 0.8, 0.75], [-141.4, -88.9, 1.0, 0.8], [-125.2, -105.3, 0.8, 0.75], [-126.3, -105.9, 1.0, 0.8], [-143.6, -143.4, 0.8, 0.75], [-142.9, -144.4, 1.0, 0.8], [-188.2, -142.0, 0.8, 0.75], [-188.3, -143.2, 1.0, 0.8], [-118.3, 24.0, 0.8, 0.75], [-118.4, 25.2, 1.0, 0.8], [161.9, 23.8, 0.8, 0.75], [162.6, 24.9, 1.0, 0.8]], []],
	"churchyard": [preload("res://scripts/outpost/town/places/churchyard.gd"), [[Vector2(-119.5, -168), 13.8]],
		[[-115.4, -156.1, 1.4, 0.8], [-115.5, -157.9, 1.3, 0.85], [-115.8, -160.1, 1.2, 0.8], [-116.9, -162.3, 1.0, 0.75], [-118.3, -164.5, 1.1, 0.75], [-119.9, -166.5, 1.7, 0.85], [-122.5, -167.7, 1.0, 0.55], [-117.9, -169.3, 1.0, 0.55], [-118.5, -171.8, 0.9, 0.5], [-121.3, -163.0, 0.8, 0.5], [-114.1, -164.6, 0.8, 0.5], [-114.5, -176.5, 1.6, 0.9]], [[Vector2(-125.1, -161.0), 1.15], [Vector2(-122.3, -161.0), 1.15], [Vector2(-112.0, -162.9), 1.15], [Vector2(-125.9, -164.6), 1.15], [Vector2(-112.3, -166.5), 1.15], [Vector2(-126.2, -168.4), 1.15], [Vector2(-114.2, -170.1), 1.15], [Vector2(-127.2, -172.0), 1.15], [Vector2(-124.1, -174.0), 1.15], [Vector2(-120.2, -175.0), 1.15], [Vector2(-116.9, -174.7), 1.15], [Vector2(-113.5, -174.4), 1.15], [Vector2(-116.3, -166.9), 1.15], [Vector2(-123.3, -165.2), 1.15], [Vector2(-115.3, -177.0), 1.15]]],
	"yards": [preload("res://scripts/outpost/town/places/yards.gd"), [[Vector2(-120.0, -16.0), 14.5], [Vector2(118.0, -165.3), 9], [Vector2(105.5, -159.4), 5], [Vector2(112.0, -149.2), 8], [Vector2(107.8, 10.8), 4.5], [Vector2(97.4, 9.6), 5], [Vector2(108.9, 17.9), 4], [Vector2(100.4, 24.8), 5], [Vector2(91.2, 18.2), 2.5]],
		[[-119.0, -5.4, 1.8, 0.85], [-118.6, -8.5, 1.7, 0.8], [-117.4, -11.5, 1.8, 0.85], [-114.8, -17.2, 5.2, 1.0], [-130.0, -9.1, 1.3, 0.95], [-127.1, -9.1, 1.3, 0.95], [-124.2, -9.1, 1.3, 0.95], [-130.0, -12.0, 0.8, 0.7], [-130.0, -14.5, 0.8, 0.7], [-130.0, -17.0, 0.8, 0.7], [-130.0, -19.5, 0.8, 0.7], [-127.1, -12.0, 0.8, 0.7], [-127.1, -14.5, 0.8, 0.7], [-127.1, -17.0, 0.8, 0.7], [-127.1, -19.5, 0.8, 0.7], [-124.2, -12.0, 0.8, 0.7], [-124.2, -14.5, 0.8, 0.7], [-124.2, -17.0, 0.8, 0.7], [-130.0, -22.4, 1.3, 0.85], [-127.1, -20.2, 1.3, 0.85], [-124.2, -17.6, 1.3, 0.85], [-118.8, -24.6, 1.9, 0.8], [106.5, -151.7, 1.9, 0.85], [109.4, -150.7, 1.9, 0.85], [112.2, -149.8, 1.9, 0.85], [115.0, -148.8, 1.9, 0.85], [117.9, -147.8, 1.9, 0.85], [120.2, -147.0, 1.9, 0.85], [105.0, -155.3, 1.8, 0.9], [105.3, -157.9, 1.8, 0.9], [106.8, -160.5, 1.6, 0.9], [110.2, -162.3, 1.4, 0.85], [113.1, -161.5, 1.4, 0.85], [116.2, -160.6, 1.7, 0.9], [122.8, -152.8, 1.8, 0.7], [106.0, -162.5, 1.8, 0.9], [123.1, -163.5, 1.3, 0.85], [121.9, -162.2, 1.3, 0.85], [119.6, -161.6, 1.3, 0.85], [116.9, -162.1, 1.3, 0.85], [114.5, -163.4, 1.3, 0.85], [113.1, -165.2, 1.3, 0.85], [112.9, -167.1, 1.3, 0.85], [114.2, -168.4, 1.3, 0.85], [116.5, -169.0, 1.3, 0.85], [119.2, -168.5, 1.3, 0.85], [121.6, -167.2, 1.3, 0.85], [123.0, -165.4, 1.3, 0.85], [100.4, 24.8, 2.6, 0.8], [97.2, 23.7, 1.4, 0.7], [103.7, 22.7, 1.6, 0.75], [109.1, 21.0, 1.2, 0.7], [110.2, 17.1, 1.1, 0.7], [109.3, 13.4, 1.4, 0.8], [97.7, 8.7, 2.4, 0.9], [95.4, 10.3, 1.6, 0.85], [101.1, 8.3, 1.9, 0.85], [104.6, 9.5, 1.5, 0.75]],
		[[Vector2(-114.8, -17.2), 5.0]]],
}
## Paving laid beyond the streets, to the doors of the market: [x, z, radius]
const PAVED := [[1.9, -40.4, 1.3], [2.6, -37.6, 1.2], [0.7, -43.2, 1.3], [10.9, -39.0, 1.2], [11.7, -36.4, 1.1], [9.9, -42.0, 1.3], [8.9, -44.4, 1.4],
	[7.0, -46.4, 1.5], [6.3, -48.8, 1.4], [5.4, -51.4, 1.3], [-0.4, -45.8, 1.6], [-1.6, -47.6, 2.0], [-3.2, -49.0, 1.7], [-1.3, -50.6, 2.3], [1.2, -48.4, 2.0]]
## Paving taken up again, for a floor of its own: [x, z, radius]
const UNPAVED := [[0.0, 35.0, 3.0], [68.0, -178.0, 8.0], [-58.0, -112.0, 13.4]]


static func clears(p: Vector2, r: float) -> bool:
	for k: String in LIST:
		for c: Array in LIST[k][1]:
			if p.distance_to(c[0]) < c[1] + r:
				return true
	return false


## No street lamp here: the thorn and the wheel at the two crossings carry lights of their own.
static func at_signpost(p: Vector2) -> bool:
	const Crossings := preload("res://scripts/outpost/town/places/crossings.gd")
	return p.distance_to(Crossings.WEST) < 2.0 or p.distance_to(Crossings.EAST) < 2.0


static func bare(p: Vector2) -> bool:
	if preload("res://scripts/outpost/town/places/churchyard.gd").on_grave(p):
		return true
	for k: String in LIST:
		for c: Array in LIST[k][3]:
			if p.distance_to(c[0]) < c[1]:
				return true
	return false


static func paint(ground: TownGround) -> void:
	for k: String in LIST:
		for w: Array in LIST[k][2]:
			ground.stamp_paint(w[0], w[1], w[2], 0, w[3])
	for p: Array in PAVED:
		ground.stamp_paint(p[0], p[1], p[2], 1)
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
		await Pace.on_worker(func() -> void: script.draw(tm, town._gy), "place: " + k)
		await tm.commit_in_squares_paced(root, k, CELL, SEE, FINE)
		if script.has_method("finish"):
			script.finish(root, town._gy)
		await Pace.rest("place: " + k)
