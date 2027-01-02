extends Node3D
## What stands in the mist before each gate beyond the Wall: the first thing one sees on stepping out, and
## something to walk towards. A different sight for each of the eight lands, sculpts of models/beyond grown
## to many times a man's height, set where the ground carries them and off every trail.
##
## plan() is asked before the trees are sown (it says where nothing may grow), raise() builds one gate's sight.

const Monuments := preload("res://scripts/beyond/beyond_monuments.gd")
const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const Trails := preload("res://scripts/beyond/beyond_trails.gd")
const Flags := preload("res://scripts/beyond/wind_flags.gd")
const PlantField := preload("res://scripts/plants/plant_field.gd")
const CrystalCluster := preload("res://scripts/beyond/crystal_cluster.gd")
const DIR := "res://models/beyond/%s.res"
const SEEN := 1500.0        # metres
const RAISED := 1700.0      # and from where they are built
const VISION := 235.0       # metres from its gate: what stands further off belongs to the first look alone. Trails and other lands lie there, so it is not solid, and it fades as one walks away

## Each piece: [sculpt, metres ahead of the gate, metres to the right, size, turn from facing the gate (degrees),
## leaning (degrees), sunk (share of its height), lifted off the ground (metres), true to stand exactly there (hanging in the air from 2 m up: measured from the gate)].
const SIGHTS := {
	# Two robed watchers with bowed heads, and a hand that did not make it out of the hill.
	"verdant": [["wonder_onlooker0", 70.0, -31.0, 20.2, 16.0, Vector2(2, -3), 0.05, 0.0],
		["wonder_onlooker2", 88.0, 24.0, 25.7, -14.0, Vector2(4, 4), 0.09, 0.0],
		["giant_hand", 128.0, -12.0, 14.9, 30.0, Vector2(-14, 9), 0.18, 0.0],
		["wonder_onlooker1", 25.0, -11.5, 1.7, -70.0, Vector2(9, -6), 0.06, 0.0],
		["wonder_onlooker3", 27.0, 12.0, 1.6, 75.0, Vector2(-4, 5), 0.05, 0.0],
		["wonder_onlooker3", 39.0, -11.5, 1.8, -80.0, Vector2(3, 9), 0.08, 0.0],
		["wonder_onlooker1", 43.0, 12.0, 1.6, 85.0, Vector2(20, -8), 0.12, 0.0]],
	# The skull of what the wood grew over, and those who still come to it.
	"deepwood": [["far_beast_skull", 88.0, 6.0, 7.3, -10.0, Vector2(8, 4), 0.27, 0.0],
		["wonder_onlooker1", 50.0, -18.0, 3.6, 150.0, Vector2(0, 2), 0.03, 0.0],
		["wonder_onlooker3", 60.0, -14.0, 3.1, 165.0, Vector2(0, -2), 0.03, 0.0],
		["wonder_onlooker2", 54.0, 20.0, 3.9, 200.0, Vector2(2, 0), 0.03, 0.0]],
	# Swords, one for each of a rank that never came back down.
	"frost": [["giant_sword", 58.0, -20.0, 10.8, 25.0, Vector2(7, -8), 0.12, 0.0],
		["giant_sword", 82.0, 18.0, 12.8, -20.0, Vector2(-5, 6), 0.10, 0.0],
		["giant_sword", 104.0, -8.0, 11.5, 60.0, Vector2(4, 13), 0.16, 0.0],
		["giant_sword", 126.0, 36.0, 16.9, 5.0, Vector2(-3, -5), 0.08, 0.0]],
	# Hands, reaching up out of the fen.
	"mire": [["giant_hand", 50.0, 19.0, 8.8, 20.0, Vector2(-10, 12), 0.10, 0.0],
		["giant_hand", 72.0, -20.0, 14.9, -35.0, Vector2(12, -8), 0.14, 0.0],
		["giant_hand", 98.0, 12.0, 20.2, 70.0, Vector2(-16, -6), 0.12, 0.0],
		["giant_hand", 80.0, 46.0, 9.5, -80.0, Vector2(22, 4), 0.10, 0.0]],
	# A chain nobody could have forged, running off under the sand, and the one who wore it.
	"sunscar": [["place_leviathan_skull", 74.0, -4.0, 20.4, 328.0, Vector2(2, -5), 0.03, 0.0],
		["wonder_link", 24.5, -14.0, 5.0, 84.0, Vector2(12, 40), 0.0, 0.7, true],
		["wonder_link", 27.7, -13.0, 5.0, 20.0, Vector2(74, 8), 0.0, 0.9, true],
		["wonder_link", 30.9, -12.0, 5.0, 100.0, Vector2(8, 52), 0.0, 1.0, true],
		["wonder_link", 34.0, -11.0, 5.0, 14.0, Vector2(66, -6), 0.0, 1.0, true],
		["wonder_link", 37.0, -10.1, 5.0, 82.0, Vector2(14, 36), 0.0, 0.8, true],
		["wonder_link", 40.0, -9.2, 5.0, 24.0, Vector2(80, 6), 0.0, 0.7, true]],
	# A line of people turned to cinder on their way to the gate. The last one is very large.
	"ashen": [["place_ash_kneel", 70.0, -7.0, 25.0, 0.0, Vector2(6, 0), 0.10, 0.0],
		["place_ash_trudge", 24.0, 6.6, 1.7, 8.0, Vector2(4, 0), 0.05, 0.0],
		["place_ash_child", 25.5, 8.2, 1.7, -6.0, Vector2.ZERO, 0.05, 0.0],
		["place_ash_carry", 30.0, 7.0, 1.7, 14.0, Vector2(3, 2), 0.05, 0.0],
		["place_ash_back", 35.0, 8.4, 1.7, 0.0, Vector2(0, 3), 0.05, 0.0],
		["place_ash_staff", 40.0, 6.8, 1.7, -9.0, Vector2(5, 0), 0.05, 0.0],
		["place_ash_ahead", 46.0, 8.6, 1.7, 5.0, Vector2(2, -2), 0.05, 0.0],
		["place_ash_shield", 53.0, 7.2, 1.7, 0.0, Vector2(4, 0), 0.05, 0.0],
		["place_ash_kneel", 61.0, 9.0, 1.7, 20.0, Vector2(0, 0), 0.05, 0.0],
		["giant_hand", 45.0, -15.0, 2.9, 25.0, Vector2(12, 8), 0.10, 0.0],
		["giant_head", 57.0, 21.0, 3.6, -35.0, Vector2(-38, 22), 0.02, 0.0],
		["arch", 40.0, 22.0, 3.4, 60.0, Vector2(0, 7), 0.03, 0.0]],
	# Broken ground that never fell, a stair of it, and one who climbed to the top and stayed.
	"shimmer": [["wonder_sky_stone", 34.0, 13.0, 0.9, 30.0, Vector2(4, -7), 0.0, 6.8, true],
		["wonder_sky_stone", 43.0, 6.0, 1.4, 110.0, Vector2(-3, 5), 0.0, 10.6, true],
		["wonder_sky_stone", 56.0, -5.0, 2.0, 200.0, Vector2(5, 3), 0.0, 15.2, true],
		["wonder_sky_stone", 74.0, -20.0, 2.8, 290.0, Vector2(-2, -4), 0.0, 20.5, true],
		["wonder_sky_stone", 98.0, 6.0, 6.4, 40.0, Vector2.ZERO, 0.0, 26.6, true],
		["wonder_onlooker2", 98.0, 6.0, 18.9, -4.0, Vector2(2, 0), 0.0, 27.6, true],
		["wonder_onlooker1", 75.0, -19.0, 2.6, 165.0, Vector2(6, 0), 0.0, 20.8, true],
		["wonder_sky_stone", 88.0, 56.0, 2.4, 70.0, Vector2(8, 5), 0.0, 18.2, true],
		["wonder_sky_stone", 112.0, -62.0, 3.6, 160.0, Vector2(-5, 7), 0.0, 31.9, true]],
	# Two giants who hold up a doorway with nothing behind it. Something has begun to come through.
	"stonehorn": [["place_horn_gate", 92.0, 4.0, 9.5, 0.0, Vector2(3, 2), 0.05, 0.0],
		["giant_hand", -8.5, -1.5, 13.0, 8.0, Vector2(24, 6), 0.12, 0.0, true, true],      # (metres from the door: something reaches out of the light)
		["giant_hammer", 58.0, 27.0, 8.8, 40.0, Vector2(0, 14), 0.10, 0.0]],
	# Two mourners over a head the leaves have all but covered.
	"everfall": [["giant_head", 74.0, 6.0, 9.0, -24.0, Vector2(-34, 16), 0.10, 0.0],
		["wonder_onlooker1", 92.0, -26.0, 15.0, 22.0, Vector2(5, -2), 0.06, 0.0],
		["wonder_onlooker3", 98.0, 30.0, 17.0, -20.0, Vector2(4, 3), 0.06, 0.0]],
	# A ship, whole, with no water for miles.
	"saltmirror": [["wonder_ship", 86.0, 10.0, 6.0, 65.0, Vector2(3, 11), 0.16, 0.0]],
	# Something lies on its back in the dark and reaches up.
	"nightfold": [["giant_hand", 66.0, -16.0, 13.0, 30.0, Vector2(-8, 10), 0.10, 0.0],
		["giant_head", 82.0, 14.0, 9.0, -30.0, Vector2(-58, 8), 0.12, 0.0]],
	# What the wreckers brought in: a bow standing out of the sand, and ribs of others.
	"shore": [["wonder_ship", 78.0, -10.0, 5.0, 40.0, Vector2(-14, 20), 0.12, 0.0],
		["rib", 52.0, 18.0, 8.0, 95.0, Vector2(0, 8), 0.05, 0.0],
		["rib", 60.0, 22.0, 9.0, 98.0, Vector2(0, -5), 0.05, 0.0],
		["rib", 69.0, 25.0, 7.5, 92.0, Vector2(4, 9), 0.05, 0.0]],
}

## Gates with a sight of their own. Before the first gate one enters: the Weeper, who pours light out of her hands
## into the river below the ledge (BeyondWorldGen.LIGHT_RIVER), and far behind her the ring it came through.
const OWN := {
	&"glasswind_steppe": [["wonder_weeper", 101.0, 48.0, 35.5, -38.0, Vector2.ZERO, 0.0, 0.0, true],
		["wonder_broken_ring", 392.0, 92.0, 122.0, -4.0, Vector2(-4, -9), 0.0, 66.0, true],
		["wonder_dead_city", 926.0, 212.0, 325.0, -6.0, Vector2.ZERO, 0.0, -17.0, true],
		["rim_buttress", 150.0, -58.0, 1.7, -72.0, Vector2(2, 3), 0.0, 32.0, true],
		["wonder_cloister", 94.0, -35.0, 12.5, 20.0, Vector2(1, -1), 0.0, 0.0, true],      # those who waited for her to look up
		["rim_buttress", 205.0, -34.0, 2.4, -66.0, Vector2(-2, 3), 0.0, 40.0, true],
		["place_mask1", 129.0, -29.5, 18.0, 14.0, Vector2(10, -7), 0.0, 41.0, true],      # a face, half grown out of the left-hand cliff
		["rim_sisters", 158.0, 172.0, 1.5, 60.0, Vector2(-4, 5), 0.0, 48.0, true],      # broken crags over the right-hand hill
		["rim_sisters", 124.0, -124.0, 1.45, 60.0, Vector2(0, -3), 0.0, 30.0, true],
		["rim_buttress", 212.0, 6.0, 0.95, -58.0, Vector2(0, -4), 0.0, 14.0, true],      # cliffs at both sides of the opening
		["rim_sisters", 214.0, 112.0, 0.85, 35.0, Vector2.ZERO, 0.0, 4.0, true],
		["rim_fang", 262.0, 8.0, 1.0, 200.0, Vector2(3, 5), 0.0, 24.0, true],
		["rim_fang", 300.0, 128.0, 0.9, 20.0, Vector2(0, -5), 0.0, 14.0, true],
		["wonder_sky_stone", 128.0, 106.0, 5.0, 160.0, Vector2(-5, 7), 0.0, 62.0, true],
		["wonder_split_oak", 52.0, -27.0, 3.0, 30.0, Vector2(4, 8), 0.02, 0.0, true],
		["wonder_split_oak", 93.0, 96.0, 4.2, 210.0, Vector2(-6, 9), 0.02, 0.0, true],
		["rim_buttress", 124.0, 128.0, 0.95, 48.0, Vector2(-3, 2), 0.0, 24.0, true],      # crags stand out of the right-hand hill
		["rim_colonnade", 96.0, 134.0, 0.6, 60.0, Vector2(2, -3), 0.0, 22.0, true],
		["arch", 82.0, 82.0, 5.6, -50.0, Vector2(4, 9), 0.05, 0.0, true],      # on the right-hand hill, where the lanterns lead
		["giant_sword", 128.0, 106.0, 5.5, 30.0, Vector2(9, 12), 0.0, 60.0, true],
		["wonder_onlooker0", 168.0, 104.0, 12.0, 24.0, Vector2(2, 3), 0.04, 0.0, true],      # they watch from the hill
		["wonder_onlooker3", 184.0, 124.0, 15.0, 30.0, Vector2(3, -3), 0.04, 0.0, true],
		["wonder_onlooker1", 196.0, 150.0, 11.0, 36.0, Vector2(0, 2), 0.04, 0.0, true],
		["wonder_onlooker3", 62.0, 24.0, 2.6, 150.0, Vector2(8, 0), 0.03, 0.0, true],      # and these came to drink
		["wonder_onlooker1", 61.0, 32.0, 3.1, -14.0, Vector2(0, 3), 0.03, 0.0, true],
		["wonder_onlooker0", 64.0, 41.0, 2.5, 200.0, Vector2(10, -2), 0.03, 0.0, true],
		["rim_colonnade", 142.0, 114.0, 1.35, 24.0, Vector2(0, 3), 0.0, 8.0, true],
		["wonder_fallen_feathers", 23.0, -3.6, 1.7, 24.0, Vector2.ZERO, 0.0, 0.10, true],      # off her wings, blown this far
		["wonder_fallen_feathers", 29.5, 5.2, 2.3, 118.0, Vector2(2, 4), 0.0, 0.12, true],
		["wonder_fallen_feathers", 40.0, 13.0, 2.0, 252.0, Vector2(0, -5), 0.0, 0.12, true],
		["wonder_fallen_feathers", 56.5, 9.3, 1.9, 200.0, Vector2(4, 0), 0.0, 0.10, true]],
	# A smith king of rusted iron, asleep on his seat. The furnace in his breast never went out, and what he melted runs
	# down the vale. The swords he made stand where they cooled. The door on the horizon is what he made them for.
	# One who lay down on the plain and was grown over. The hill breathes.
	&"verdant_gate": [["wonder_sleeper", 172.0, 7.0, 118.0, -4.0, Vector2.ZERO, 0.0, 8.0, true],
		["wonder_dead_city", 300.0, -78.0, 118.0, 25.0, Vector2.ZERO, 0.0, -2.0, true],      # the city he watched over
		["giant_hand", 92.0, 44.0, 9.0, 30.0, Vector2(-14, 9), 0.16, 0.0, true],
		["place_ash_shield", 61.0, 15.0, 2.4, 176.0, Vector2(0, 2), 0.03, 0.0, true],      # those who keep his fires
		["place_ash_staff", 65.0, 19.5, 2.2, 190.0, Vector2(2, 0), 0.03, 0.0, true],
		["place_ash_back", 70.0, -9.0, 2.5, 165.0, Vector2(0, -2), 0.03, 0.0, true],
		["wonder_abbey", 88.0, -37.0, 7.0, 4.0, Vector2(1, 1), 0.0, 0.0, true],      # monks prayed for him here, until the roof fell in
		["wonder_crag", 146.0, -27.0, 14.9, 200.0, Vector2(-3, 0), 0.0, -2.0, true],
		["wonder_keep", 118.0, -76.6, 17.0, 25.0, Vector2(-3, 1), 0.0, -3.7, true],
		["wonder_crag", 112.0, -104.4, 17.6, 40.0, Vector2(-3, -3), 0.0, -2.9, true],
		["wonder_crag", 150.0, -76.4, 20.2, 200.0, Vector2(-3, -1), 0.0, -3.3, true],
		["wonder_crag", 118.0, 85.7, 16.2, 110.0, Vector2(-3, 1), 0.0, -2.6, true],
		["wonder_crag", 160.0, 134.3, 23.0, 300.0, Vector2(-3, 1), 0.0, -3.7, true]],
	# A troll as tall as the oaks has smelled whoever came through.
	&"old_root_grove": [["wonder_moss_troll", 86.0, 5.0, 24.0, -28.0, Vector2.ZERO, 0.0, -6.2, true],
		["far_beast_skull", 172.0, -78.0, 9.0, 30.0, Vector2(8, 4), 0.20, 0.0, true],
		["place_ash_shield", 46.0, -14.0, 2.6, 12.0, Vector2(0, 2), 0.03, 0.0, true],
		["place_ash_staff", 54.0, -9.0, 2.3, -10.0, Vector2(0, -2), 0.03, 0.0, true],
		["place_ash_back", 48.0, 15.0, 2.8, -14.0, Vector2(2, 0), 0.13, 0.0, true],
		["wonder_split_oak", 66.0, -12.0, 4.6, 70.0, Vector2(62, 12), 0.03, 0.0, true],      # what it stepped on
		["wonder_split_oak", 73.0, 21.0, 5.4, 200.0, Vector2(-70, 8), 0.03, 0.0, true],
		["wonder_split_oak", 52.0, -24.0, 3.8, 320.0, Vector2(48, -20), 0.03, 0.0, true],
		["wonder_stone_tomb", 43.0, -20.0, 3.6, 30.0, Vector2(3, 2), 0.0, 0.0, true],      # a door in a hill; someone is in
		["wonder_keep", 112.0, -67.3, 15.0, 40.0, Vector2(-3, -3), 0.0, -3.3, true]],
	# A horse as tall as a tower, burnt black, still trying to climb out of the fire; the people of cinder walk the other way.
	&"ashen_verge": [["wonder_fire_horse", 116.0, 18.0, 47.5, 3.0, Vector2.ZERO, 0.0, -23.0, true],
		["wonder_dead_city", 304.0, -94.0, 95.0, 20.0, Vector2.ZERO, 0.0, 12.0, true],      # what they ran from: it still burns
		["arch", 60.0, -27.0, 6.4, 30.0, Vector2(5, 7), 0.05, 0.0, true],
		["place_ash_trudge", 24.0, -6.4, 1.7, 8.0, Vector2(4, 0), 0.05, 0.0],
		["place_ash_child", 25.5, -4.8, 1.7, -6.0, Vector2.ZERO, 0.05, 0.0],
		["place_ash_carry", 30.0, -6.0, 1.7, 14.0, Vector2(3, 2), 0.05, 0.0],
		["place_ash_back", 35.0, -4.6, 1.7, 0.0, Vector2(0, 3), 0.05, 0.0],
		["place_ash_staff", 40.0, -6.2, 1.7, -9.0, Vector2(5, 0), 0.05, 0.0],
		["place_ash_ahead", 46.0, -4.4, 1.7, 5.0, Vector2(2, -2), 0.05, 0.0],
		["place_ash_shield", 53.0, -5.8, 1.7, 0.0, Vector2(4, 0), 0.05, 0.0],
		["wonder_burnt_hold", 92.0, -50.0, 13.0, 30.0, Vector2(-2, 1), 0.0, 0.0, true],      # the last house that held out
		["wonder_crag", 140.0, -56.6, 17.6, 170.0, Vector2(-3, -3), 0.0, -2.9, true]],
	# What everyone took for an island. It is not asleep.
	&"mirefen_shallows": [["wonder_fen_toad", 138.0, -12.0, 66.0, 54.0, Vector2.ZERO, 0.0, -19.0, true],
		["giant_hand", 62.0, -52.0, 9.0, 40.0, Vector2(8, -12), 0.18, 0.0, true],
		["giant_hand", 210.0, 96.0, 30.0, -30.0, Vector2(-10, 8), 0.16, 0.0, true],
		["wonder_carved_cross", 31.0, 13.5, 2.9, -20.0, Vector2(7, -9), 0.0, 0.0, true],      # raised against what sleeps in the water; they sink
		["wonder_carved_cross", 52.0, 24.0, 4.2, -34.0, Vector2(-8, 12), 0.0, 0.0, true],
		["wonder_carved_cross", 70.0, 42.0, 5.0, 10.0, Vector2(5, -6), 0.0, 0.0, true],
		["wonder_carved_cross", 44.0, -21.0, 3.4, 35.0, Vector2(-5, 10), 0.0, 0.0, true],
		["wonder_onlooker3", 47.0, 9.0, 2.2, 160.0, Vector2(3, 2), 0.05, 0.0, true],
		["wonder_keep", 196.0, -104.0, 30.0, 140.0, Vector2(-3, 2), 0.0, -4.0, true],
		["wonder_crag", 138.0, -92.0, 13.0, 80.0, Vector2(-3, 3), 0.0, -2.9, true],
		["wonder_crag", 96.0, -84.0, 11.0, 250.0, Vector2(-3, -3), 0.0, -3.1, true],
		["arch", 115.0, -106.0, 9.0, 40.0, Vector2(4, 9), 0.06, 0.0, true]],      # on the crest of the hill, above the village
	# A lion the size of a mesa, the serpent still under its paw.
	&"sunscar_mesa": [["wonder_sand_lion", 134.0, 17.0, 50.0, -23.0, Vector2.ZERO, 0.0, 15.5, true],
		["place_ash_carry", 57.0, 15.0, 2.1, 190.0, Vector2(2, 0), 0.03, 0.0, true],      # small as ants before him
		["place_ash_trudge", 60.0, 19.0, 2.0, 170.0, Vector2(0, 3), 0.03, 0.0, true],
		["place_ash_staff", 55.0, 22.0, 2.0, 200.0, Vector2(3, 0), 0.03, 0.0, true],
		["arch", 172.0, 104.0, 21.0, 62.0, Vector2(2, 5), 0.06, 0.0, true],
		["wonder_rock_temple", 148.0, -66.0, 24.0, 24.0, Vector2.ZERO, 0.0, 0.0, true],      # where his priests went in
		["place_leviathan_skull", 66.0, 40.0, 4.6, 328.0, Vector2(9, -12), 0.34, 0.0, true],
		["wonder_link", 46.5, -24.0, 5.0, 84.0, Vector2(12, 40), 0.0, 0.7, true],
		["wonder_link", 49.7, -23.0, 5.0, 20.0, Vector2(74, 8), 0.0, 0.9, true],
		["wonder_link", 52.9, -22.0, 5.0, 100.0, Vector2(8, 52), 0.0, 1.0, true],
		["wonder_link", 56.0, -21.0, 5.0, 14.0, Vector2(66, -6), 0.0, 1.0, true],
		["wonder_crag", 128.0, -86.3, 17.6, 30.0, Vector2(-3, 3), 0.0, -2.9, true],
		["wonder_crag", 176.0, 158.0, 21.6, 190.0, Vector2(-3, -1), 0.0, -3.5, true],
		["wonder_keep", 140.0, 80.8, 14.0, 70.0, Vector2(-3, -3), 0.0, -3.1, true]],
	# A mammoth's bones, tall as a hill, stand in the gorge where it froze. Something still burns cold between its ribs, and the trail goes under it.
	&"frostpeak_ledge": [["wonder_frost_mammoth", 142.0, 6.0, 56.0, 38.0, Vector2(0, 0), 0.0, -50.0, true],
		["place_ash_staff", 25.0, -10.5, 1.9, 150.0, Vector2(8, 4), 0.06, 0.0, true],      # they came this far
		["place_ash_trudge", 31.0, 9.5, 2.0, 200.0, Vector2(4, -3), 0.06, 0.0, true],
		["place_ash_carry", 40.0, -14.0, 2.1, 170.0, Vector2(0, 7), 0.08, 0.0, true],
		["place_ash_back", 52.0, 13.0, 2.0, 185.0, Vector2(6, 0), 0.06, 0.0, true],
		["rim_buttress", 176.0, 104.0, 1.7, 60.0, Vector2(2, 3), 0.0, -34.0, true],
		["wonder_crag", 100.0, -56.0, 16.2, 30.0, Vector2(-3, -3), 0.0, -2.6, true],
		["wonder_crag", 78.0, -72.0, 17.6, 160.0, Vector2(-3, 1), 0.0, -2.9, true],
		["wonder_crag", 128.0, -65.2, 18.9, 240.0, Vector2(-3, 3), 0.0, -3.1, true],
		["wonder_crag", 92.0, 62.1, 13.5, 100.0, Vector2(-3, 0), 0.0, -2.2, true],
		["wonder_stone_tomb", 47.0, -19.0, 4.4, 24.0, Vector2(2, -2), 0.0, 0.0, true],      # the last warm place on the way
		["wonder_burnt_hold", 88.0, 84.0, 14.0, -40.0, Vector2(-3, 2), 0.0, 0.0, true]],
	&"stonehorn_rise": [["wonder_forge_king", 127.0, -38.0, 38.0, 14.0, Vector2.ZERO, 0.0, 0.0, true],
		["place_horn_gate", 640.0, 165.0, 56.0, -8.0, Vector2(2, 3), 0.0, -26.0, true],
		["wonder_great_door", 88.0, 37.0, 13.0, -24.0, Vector2(-2, 3), 0.0, 0.0, true],      # the door of his temple; the temple is gone
		["rim_buttress", 176.0, -108.0, 2.0, -70.0, Vector2(2, 3), 0.0, 20.0, true],
		["rim_buttress", 222.0, -62.0, 2.3, -64.0, Vector2(-2, 3), 0.0, 26.0, true],
		["rim_sisters", 170.0, 138.0, 1.6, 60.0, Vector2(-4, 5), 0.0, 30.0, true],
		["rim_sisters", 214.0, 176.0, 1.9, 30.0, Vector2(0, -3), 0.0, 34.0, true],
		["rim_colonnade", 128.0, 104.0, 1.2, 40.0, Vector2(2, -3), 0.0, 12.0, true],
		["rim_fang", 300.0, -20.0, 1.1, 200.0, Vector2(3, 5), 0.0, 10.0, true],
		["giant_sword", 150.0, 78.0, 13.0, 10.0, Vector2(-4, -8), 0.10, 0.0, true],
		["giant_sword", 138.0, 52.0, 7.5, 112.1, Vector2(2, 12), 0.10, 0.0, true],      # every smith he has buried
		["giant_sword", 160.0, 98.0, 9.5, 124.3, Vector2(7, -13), 0.10, 0.0, true],
		["giant_sword", 172.0, 62.0, 8.0, 151.3, Vector2(-2, 7), 0.10, 0.0, true],
		["giant_sword", 184.0, 84.0, 11.0, 9.3, Vector2(-4, -10), 0.10, 0.0, true],
		["giant_sword", 196.0, 46.0, 9.0, 66.9, Vector2(-2, -1), 0.10, 0.0, true],
		["giant_sword", 206.0, 112.0, 10.0, 97.9, Vector2(9, -6), 0.10, 0.0, true],
		["giant_sword", 222.0, 70.0, 12.0, 2.4, Vector2(-3, 0), 0.10, 0.0, true],
		["giant_sword", 238.0, 96.0, 13.0, 50.3, Vector2(3, -8), 0.10, 0.0, true],
		["giant_sword", 128.0, 92.0, 6.5, 137.1, Vector2(-7, -9), 0.10, 0.0, true],
		["giant_sword", 250.0, 52.0, 12.0, 111.2, Vector2(5, -9), 0.10, 0.0, true],
		["place_ash_carry", 66.0, -30.0, 3.0, 150.0, Vector2(3, 2), 0.04, 0.0, true],      # those who fed the fire
		["place_ash_back", 71.0, -21.5, 3.2, 165.0, Vector2(0, 3), 0.04, 0.0, true],
		["place_ash_trudge", 60.0, -33.0, 2.8, 140.0, Vector2(4, 0), 0.04, 0.0, true],
		["place_ash_kneel", 78.0, -17.0, 3.4, 175.0, Vector2.ZERO, 0.04, 0.0, true],
		["place_ash_kneel", 70.0, -50.0, 7.5, 150.0, Vector2(3, 0), 0.05, 0.0, true],      # three who would not serve him, left on the hill where they were put to their knees
		["place_ash_kneel", 90.0, -72.0, 9.5, 140.0, Vector2(6, 3), 0.05, 0.0, true],
		["place_ash_kneel", 112.0, 2.0, 9.0, 215.0, Vector2(4, -3), 0.05, 0.0, true],
		["wonder_crag", 94.0, -92.0, 14.0, 30.0, Vector2(-3, -1), 0.0, -2.9, true],
		["wonder_keep", 118.0, -92.0, 18.0, -20.0, Vector2(-3, -3), 0.0, -4.0, true],
		["wonder_crag", 116.0, 82.0, 11.0, 280.0, Vector2(-3, 3), 0.0, -2.4, true]],
}

## Ahead, right, half its width: where the molten metal runs from the smith king's seat.
const SLAG: Array[Vector3] = [Vector3(66, -17, 5.0), Vector3(56, -9, 3.4), Vector3(48, 3, 2.6), Vector3(49, 16, 3.0), Vector3(60, 27, 3.4), Vector3(78, 29, 3.0), Vector3(94, 24, 4.0), Vector3(108, 14, 6.0)]

## The light at the heart of a sight: sculpt -> [middle and half its size, in the sculpt's own metres, colour, strength, a veil?].
const GLOWS := {
	"verdant": {"wonder_onlooker0": [Vector3(0, 1.63, -0.05), Vector2(0.13, 0.13), Color(0.80, 1.0, 0.55), 1.3, false],
		"wonder_onlooker2": [Vector3(0, 1.63, -0.05), Vector2(0.13, 0.13), Color(0.80, 1.0, 0.55), 1.3, false]},
	"deepwood": {"far_beast_skull": [Vector3(0, 1.9, -0.3), Vector2(2.6, 2.6), Color(0.16, 0.85, 0.55), 1.7, false]},
	"sunscar": {"place_leviathan_skull": [Vector3(0, 1.0, 1.3), Vector2(3.0, 3.0), Color(1.0, 0.80, 0.52), 0.6, false]},
	"mire": {"giant_hand": [Vector3(0, 1.1, -0.55), Vector2(0.55, 0.55), Color(0.62, 1.0, 0.36), 0.9, false]},
	"frost": {"giant_sword": [Vector3(0, 1.75, 0.25), Vector2(1.5, 1.9), Color(0.26, 0.60, 1.0), 1.3, false]},
	"shimmer": {"wonder_sky_stone": [Vector3(0.4, -6.3, 0.3), Vector2(0.9, 3.0), Color(0.80, 0.62, 1.0), 0.55, true],
		"wonder_onlooker2": [Vector3(0, 1.25, 0.45), Vector2(2.3, 2.3), Color(1.0, 0.55, 0.92), 1.7, false],
		"wonder_weeper": [Vector3(-0.02, 1.80, 0.5), Vector2(1.05, 1.05), Color(1.0, 0.72, 0.90), 0.45, false],
		"wonder_broken_ring": [Vector3.ZERO, Vector2(0.95, 0.95), Color(1.0, 0.72, 0.42), 0.16, true],
		"wonder_dead_city": [Vector3(0, 0.42, 0.6), Vector2(1.5, 1.1), Color(1.0, 0.62, 0.34), 0.9, false]},
	"ashen": {"place_ash_kneel": [Vector3(0, 1.12, 0.5), Vector2(1.1, 1.1), Color(1.0, 0.80, 0.55), 0.55, false]},
	"nightfold": {"giant_head": [Vector3(0, 1.4, 0.4), Vector2(2.2, 2.2), Color(0.30, 0.55, 1.0), 1.1, false]},
	"stonehorn": {"place_horn_gate": [Vector3(0, 2.0, 0), Vector2(1.28, 2.25), Color(0.50, 0.72, 0.95), 0.17, true]},
}

## What lies heaped against the foot of a sight: [which, how wide and how high (of its size), how rough, what its stone is like].
const BANKS := {
	"frost": ["giant_sword", 0.85, 0.30, 0.14, [["base", Color(0.80, 0.87, 0.97)], ["band", Color(0.72, 0.81, 0.95)], ["dust", Color(0.86, 0.92, 1.0)], ["deep", Color(0.55, 0.66, 0.86)], ["dust_amount", 1.0], ["cracked", 0.0], ["weathered", 0.0], ["buried", 0.0]]],
	"ashen": ["place_ash_kneel", 0.85, 0.20, 0.55, [["dust_amount", 0.2], ["buried", 0.0]]],
}

## Trees grown out of all measure, framing the view from a gate: [metres ahead, to the right, size], and their kind and leaf.
const ELDERS := {
	"deepwood": [[11.0, -13.5, 2.9], [15.0, 14.5, 3.3], [29.0, -20.0, 3.7], [34.0, 22.0, 3.2], [47.0, -30.0, 3.5], [52.0, 31.0, 3.8], [24.0, -34.0, 3.4], [27.0, 37.0, 3.6], [68.0, -40.0, 3.9], [72.0, 49.0, 3.4], [96.0, 28.0, 3.9], [0.0, 24.0, 2.8]],
	"verdant": [[14.0, -18.5, 2.3], [34.0, 31.0, 2.9], [66.0, -34.0, 2.6], [78.0, 52.0, 3.1], [112.0, 74.0, 3.3], [96.0, -66.0, 3.0]],
	"mire": [[13.0, 17.5, 2.6], [21.0, -33.0, 3.2], [52.0, 34.0, 3.0]],
	"ashen": [[13.0, 17.0, 2.6], [30.0, -29.0, 3.0]],
	"stonehorn": [[16.0, -37.0, 2.6], [26.0, 25.0, 2.9], [58.0, 17.0, 2.4]],
	"everfall": [[14.0, -18.5, 2.6], [30.0, 30.0, 3.0], [58.0, -36.0, 2.7], [80.0, 46.0, 3.1], [112.0, -10.0, 2.9]],
}
const ELDER_KIND := {"deepwood": ["oak", Color(0.17, 0.27, 0.12)], "verdant": ["oak", Color(0.36, 0.44, 0.14)], "mire": ["mossy", Color(0.27, 0.33, 0.12)],
	"ashen": ["dead", Color(0.12, 0.10, 0.10)], "stonehorn": ["dead", Color(0.10, 0.085, 0.08)], "everfall": ["oak", Color(0.56, 0.23, 0.08)]}

## What stands along the old way, to its left and right: [sculpt, smallest and largest size, how many, sunk (metres)].
const MARKERS := {
	"verdant": ["wonder_grave", 0.9, 1.5, 16, 0.05], "deepwood": ["place_mask0", 0.5, 0.9, 12, 0.1],
	"mire": ["wonder_grave", 0.9, 1.5, 16, 0.25], "stonehorn": ["giant_sword", 0.45, 0.85, 12, 0.3],
	"shimmer": ["wonder_grave", 1.0, 1.6, 14, 0.05], "ashen": ["wonder_grave", 1.0, 1.7, 16, 0.15],
	"everfall": ["wonder_grave", 0.9, 1.5, 16, 0.08], "nightfold": ["wonder_grave", 1.0, 1.7, 16, 0.1],
	"saltmirror": ["rib", 1.2, 2.4, 10, 0.25], "shore": ["rib", 1.4, 2.8, 14, 0.3],
	"frost": ["giant_sword", 0.55, 0.95, 7, 0.3], "sunscar": ["rib", 1.3, 2.3, 18, 0.3],
}

var _solid := PackedVector3Array()


## Where the pieces of one gate stand: [sculpt, Transform3D in the world, its ring's radius on the ground].
static func plan(spawn: StringName, gen: BeyondWorldGen, clear: Array) -> Array:
	var out := []
	var at: Vector3 = gen.arrivals[spawn][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[spawn][1]))
	var region := ShaftGate.region_for_spawn(spawn)
	# A land's second gate has the same kind of sight the other way round, further off and in other sizes.
	var again := false
	for s: StringName in ShaftGate.SPAWN_REGION:
		if s == spawn:
			break
		again = again != (ShaftGate.SPAWN_REGION[s] == region)
	var i := 0
	again = again and not OWN.has(spawn)
	for p: Array in OWN.get(spawn, SIGHTS[region]):
		i += 1
		var size: float = float(p[3]) * ([0.85, 1.2, 1.0][i % 3] if again else 1.0)
		var round_: float = 3.2 if p[0] == "far_beast_skull" else 2.7 if p[0] == "place_horn_gate" or p[0] == "wonder_sky_stone" else 1.4 if p[0] == "place_leviathan_skull" else 1.75 if p[0] in ["giant_head", "arch"] else 0.72 if p[0] == "place_ash_kneel" else 0.6 if p[0] == "wonder_weeper" else 30.0 if String(p[0]).begins_with("rim_") else 1.05
		var wide := size * round_ + 0.6
		if p.size() > 9 and out.is_empty():
			continue
		var want: Vector3 = out[0][1].origin + face * Vector3(float(p[2]), 0, -float(p[1])) if p.size() > 9 else at + face * Vector3(-float(p[2]) if again else float(p[2]), 0, -float(p[1]) * (1.12 if again else 1.0))
		var spot := Vector3(want.x, at.y if absf(float(p[7])) > 2.0 else gen.height_at(want.x, want.z), want.z) if p.size() > 8 else _spot(gen, at, want, wide, clear, size, out[0][1].origin if not out.is_empty() else Vector3.INF)
		if p[0] in ["wonder_crag", "wonder_keep"]:      # as deep as the lowest ground at its edge, or its foundations show on the downhill side
			var low := spot.y
			for k in 8:
				low = minf(low, gen.height_at(spot.x + cos(k * TAU / 8.0) * size * 1.9, spot.z + sin(k * TAU / 8.0) * size * 1.9))
			spot.y = maxf(low + 0.25 * size, spot.y - 0.72 * size)
		elif FOOTED.has(p[0]):      # its walls go down 0.35 of its size under its floor
			var low := spot.y
			for k in 12:
				var q := face * Basis(Vector3.UP, PI + deg_to_rad(float(p[4]))) * (Vector3(cos(k * TAU / 12.0) * FOOTED[p[0]].x, 0, sin(k * TAU / 12.0) * FOOTED[p[0]].y) * size)
				low = minf(low, gen.height_at(spot.x + q.x, spot.z + q.z))
			spot.y = minf(spot.y, maxf(low + 0.28 * size, spot.y - 0.35 * size))
		for smaller in 3:      # no room between the trails: a smaller one still fits
			if spot.is_finite():
				break
			size *= 0.72
			wide = size * round_ + 0.6
			spot = _spot(gen, at, want, wide, clear, size, out[0][1].origin if not out.is_empty() else Vector3.INF)
		if not spot.is_finite():
			continue
		var turn := face * Basis(Vector3.UP, PI + deg_to_rad(-float(p[4]) - 6.0 if again else float(p[4]))) * Basis.from_euler(Vector3(deg_to_rad(p[5].x), 0, deg_to_rad(p[5].y)))
		out.append([p[0], Transform3D(turn.scaled_local(Vector3.ONE * size), spot + Vector3.UP * (float(p[7]) - float(p[6]) * size * 3.0)), wide])
	return out


## Does a trail run through this round? (Trails.near_trail alone only sees 6 m.)
static func _on_way(q: Vector3, wide: float) -> bool:
	for i in maxi(ceili(wide * wide / 14.0), 1):
		var r := wide * sqrt((i + 0.5) / maxf(ceilf(wide * wide / 14.0), 1.0))
		if Trails.near_trail(q.x + cos(i * 2.4) * r, q.z + sin(i * 2.4) * r, 4.0):
			return true
	return false


## The best ground near `want`: level, dry, off the trails and clear of what stands there.
static func _spot(gen: BeyondWorldGen, gate: Vector3, want: Vector3, wide: float, clear: Array, size: float, first := Vector3.INF) -> Vector3:
	var best := Vector3.INF
	var least := INF
	var fen := gate.y < 8.0 and gate.distance_to(gen.arrivals[&"mirefen_shallows"][0]) < 1.0      # there they rise out of the water
	for i in 110:
		var q := want + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * sqrt(i) * clampf(wide * 0.5, 1.0, 3.4)
		if Vector2(q.x - gate.x, q.z - gate.z).length() < 19.0 + wide:
			continue
		var low := INF
		var high := -INF
		for k in 9:
			var r := 0.0 if k == 8 else wide
			var h := gen.height_at(q.x + cos(k * TAU / 8.0) * r, q.z + sin(k * TAU / 8.0) * r)
			low = minf(low, h)
			high = maxf(high, h)
		if low < (-1.6 if fen else 0.6) or _on_way(q, wide + 2.0):
			continue
		var bad := (high - low) / wide * 22.0 + sqrt(i) * 1.2
		for c: Array in clear:
			var d := (c[0] as Vector2).distance_to(Vector2(q.x, q.z))
			var over := float(c[1]) + wide - d      # a landmark's wide round may be entered a little, a camp's hardly
			if over > 0.0 and (c[0] as Vector2).distance_to(Vector2(gate.x, gate.z)) > 6.0:
				bad += 60.0 * minf(over / (float(c[1]) * 0.45), 1.0)
		var soft := 0.0      # worse, but never a reason to leave it out
		if bad < least and size > 2.0:      # a hill between it and the gate would hide it
			var eye := gate.y + 2.0
			var steepest := -INF
			for k in range(1, 9):
				var f := k / 10.0
				steepest = maxf(steepest, (gen.height_at(lerpf(gate.x, q.x, f), lerpf(gate.z, q.z, f)) - eye) / f)
			soft = clampf((gate.y - low) / size - 0.25, 0.0, 1.5) * 40.0      # deep down in a hollow only its head would show
			if first.is_finite() and Vector2(q.x - gate.x, q.z - gate.z).length() < Vector2(first.x - gate.x, first.z - gate.z).length():      # nor before the first and greatest of them
				var to := Vector2(first.x - gate.x, first.z - gate.z).angle_to(Vector2(q.x - gate.x, q.z - gate.z))
				soft += clampf(0.34 - absf(to), 0.0, 0.2) * 200.0
			bad += clampf((steepest + eye - low) / size - 0.6, 0.0, 3.0) * 25.0
		if bad < 55.0 and bad + soft < least:
			least = bad + soft
			best = Vector3(q.x, lerpf(low, gen.height_at(q.x, q.z), 0.4), q.z)
	return best


## Every gate's pieces: {spawn: plan()}. Slow enough for a worker.
static func lay_out(gen: BeyondWorldGen, clear: Array) -> Dictionary:
	var all := {}
	var burned: Array[Vector3] = []
	for spawn: StringName in DEEDS:
		if float(DEEDS[spawn][3]) < 1.5:
			var d := _deed(spawn, gen)[0]
			burned.append(Vector3(d.x, d.y, d.z))
	_spoiled = burned
	for spawn: StringName in gen.arrivals:
		all[spawn] = plan(spawn, gen, clear)
	return all


## What the giant did to its land: [ahead, right of its gate, how far it reaches, what (terrain_pbr.gdshader `giant_deed`: 1 burned, 2 trodden, 3 its heart
## shines on it), and where it came from as a way in (ahead, right), one stride, a foot's length; or for 3 how high over the gate the heart hangs].
const DEEDS := {
	&"stonehorn_rise": [112.0, -28.0, 112.0, 1.0, Vector2(1, 0), 0.0, 0.0],
	&"old_root_grove": [74.0, 9.0, 84.0, 2.0, Vector2(-0.42, -0.91), 19.0, 10.0],
	&"frostpeak_ledge": [140.0, 6.0, 118.0, 3.0, Vector2.ZERO, 2.0, 0.0],
}
static var _spoiled: Array[Vector3] = []      # x, z, how far


static func _deed(spawn: StringName, gen: BeyondWorldGen) -> Array[Vector4]:
	var d: Array = DEEDS[spawn]
	var gate: Vector3 = gen.arrivals[spawn][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[spawn][1]))
	var at := gate + face * Vector3(d[1], 0, -float(d[0]))
	var on := face * Vector3((d[4] as Vector2).y, 0, -(d[4] as Vector2).x).normalized()
	return [Vector4(at.x, at.z, d[2], d[3]), Vector4(gate.y + float(d[5]), 0, 0, 0) if float(d[3]) > 2.5 else Vector4(on.x, on.z, d[5], d[6])]


## Flowers, bushes and tall grass hardly stand where the land burned.
static func spoils(x: float, z: float) -> float:
	for d in _spoiled:
		var far := Vector2(x - d.x, z - d.y).length() / d.z
		if far < 1.0:
			return smoothstep(1.0, 0.75, far) * 0.96
	return 0.0


## Where the solid pieces of the lands with a sight of their own meet the ground or hang low over it, for the trails to go round.
static func footing(gen: BeyondWorldGen) -> PackedVector2Array:
	var seen := {}
	for spawn: StringName in OWN:
		var gate: Vector3 = gen.arrivals[spawn][0]
		for p: Array in plan(spawn, gen, []):
			var t: Transform3D = p[1]
			if t.origin.distance_to(gate) > VISION:
				continue
			var f: PackedVector3Array = load("res://models/beyond/%s_shape.res" % p[0]).get_faces()
			for i in range(0, f.size(), 3):
				var a := t * f[i]
				var b := t * f[i + 1]
				var c := t * f[i + 2]
				# (the triangles of the great ones are as wide as a road: walk over each in steps of a metre and a half)
				var over := minf(a.y, minf(b.y, c.y)) - gen.height_at((a.x + b.x + c.x) / 3.0, (a.z + b.z + c.z) / 3.0)
				if over > 25.0:
					continue
				var n := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 1.5), 1, 60)
				for u in n + 1:
					for v in n + 1 - u:
						var q := a + (b - a) * (float(u) / n) + (c - a) * (float(v) / n)
						var cell := Vector2(floorf(q.x / 2.0) * 2.0 + 1.0, floorf(q.z / 2.0) * 2.0 + 1.0)
						if not seen.has(cell):
							var up := q.y - gen.height_at(q.x, q.z)
							if up > -1.0 and up < 4.5:
								seen[cell] = true
	return PackedVector2Array(seen.keys())


## How far up one looks on arriving (radians): out over the land. From the first gate's ledge also down into the vale.
const GIANTS: Array[String] = ["wonder_forge_king", "wonder_frost_mammoth", "wonder_moss_troll", "wonder_fire_horse", "wonder_sand_lion", "wonder_sleeper", "wonder_fen_toad"]

## How far to the traveller's right it stands on arriving (radians; below 0: to the left).
const ASIDE := {"wonder_sleeper": 0.15, "wonder_forge_king": -0.17, "wonder_moss_troll": 0.19, "wonder_fire_horse": 0.41, "wonder_sand_lion": 0.17, "wonder_fen_toad": 0.30, "wonder_frost_mammoth": 0.18}

static func first_look(spawn: StringName) -> float:
	return 0.065 if spawn == &"glasswind_steppe" else 0.12


## How far to turn (radians) on arriving at `from`, facing `yaw`, so that the greatest sight stands well in view: a little at most.
static func turn_to(pieces: Array, from: Vector3, yaw: float) -> float:
	var most := 5.0
	var off := 0.0
	for p: Array in pieces:
		var to: Vector3 = p[1].origin - from
		if float(p[2]) > most and Vector2(to.x, to.z).length() < 125.0:
			most = p[2]
			off = wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI)
	if not pieces.is_empty() and pieces[0][0] == "wonder_weeper":      # she stands to the right, the way out through the ring beside the traveller
		off -= 0.02
		return off * 0.75 + 0.28
	elif not pieces.is_empty() and pieces[0][0] in GIANTS:
		var to: Vector3 = pieces[0][1].origin - from
		off = wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI)
		return clampf(off + float(ASIDE.get(pieces[0][0], 0.2)), -0.60, 0.60)      # beside the traveller, never behind their back
	return clampf(off * 0.75, -0.42, 0.42)


## Bare ground under the pieces, in the form the trees and the grass want it.
static func clearings(all: Dictionary, gen: BeyondWorldGen) -> Array:
	var out := []
	for spawn in all:
		for p: Array in all[spawn]:
			if p[1].origin.y - gen.height_at(p[1].origin.x, p[1].origin.z) < 14.0 or p[0] == "wonder_sleeper":      # (his hill lies on the land)
				out.append([Vector2(p[1].origin.x, p[1].origin.z), float(p[2]) + 1.5, float(p[2]) * 0.5])
		var ends := way_ends(all[spawn], gen, spawn)
		if not ends.is_empty() and spawn != &"glasswind_steppe":      # the old way is worn bare
			var line := way_line(ends[0], ends[1], ends[2], hash(spawn) % 7)
			for i in line.size() - 1:
				for k in 3:
					out.append([line[i].lerp(line[i + 1], k / 3.0), 9.0 if spawn == &"sunscar_mesa" else 3.4, 6.5 if spawn == &"sunscar_mesa" else 2.1])
		if spawn == &"stonehorn_rise":      # nor beside the metal
			for i in SLAG.size() - 1:
				for k in 4:
					var l: Vector3 = SLAG[i].lerp(SLAG[i + 1], k / 4.0)
					var q: Vector3 = gen.arrivals[spawn][0] + Basis(Vector3.UP, float(gen.arrivals[spawn][1])) * Vector3(l.y, 0, -l.x)
					out.append([Vector2(q.x, q.z), l.z + 2.5, l.z + 0.8])
		if spawn == &"glasswind_steppe":      # nothing grows in the river
			for q: Vector3 in _river(gen, 4.0):
				out.append([Vector2(q.x, q.z), q.y + 1.0, q.y + 0.5])
			var at: Vector3 = gen.arrivals[spawn][0]      # and the ledge is bare rock, so that one looks down on it
			for d in range(14, 35, 3):
				var q := at + Basis(Vector3.UP, float(gen.arrivals[spawn][1])) * Vector3(gen.STAIR_TOP.y + (d - gen.STAIR_TOP.x) * 0.31, 0, -d)
				out.append([Vector2(q.x, q.z), 7.0, 3.3])
			var landing := at + Basis(Vector3.UP, float(gen.arrivals[spawn][1])) * Vector3(0.7, 0, -11.4)
			out.append([Vector2(landing.x, landing.z), 8.0, 5.2])
	return out


## Where no tree may stand, so that the sight is seen from the gate. Grass and flowers may.
static func openings(all: Dictionary, gen: BeyondWorldGen) -> Array:
	var out := []
	for spawn in all:
		var gate: Vector3 = gen.arrivals[spawn][0]
		if spawn == &"glasswind_steppe":      # no boulders beside the landing
			for side: Array in [[22.0, 17.0, 9.0], [30.0, 30.0, 12.0], [18.0, 8.0, 7.0]]:
				var q := gate + Basis(Vector3.UP, float(gen.arrivals[spawn][1])) * Vector3(side[1], 0, -float(side[0]))
				out.append([Vector2(q.x, q.z), side[2]])
		if spawn == &"stonehorn_rise":      # no lone trees along the ridge beside the king
			out.append([Vector2(-368, 282), 34.0])
			out.append([Vector2(-340, 300), 26.0])
		for p: Array in all[spawn]:
			var to: Vector3 = p[1].origin - gate
			var far := Vector2(to.x, to.z).length()
			if float(p[2]) < 3.0 or far > 250.0:
				continue
			for d in range(34, int(far), 9):
				out.append([Vector2(gate.x, gate.z) + Vector2(to.x, to.z) / far * d, minf(3.5 + float(p[2]) * d / far, 46.0)])
	return out


## The river of light in the world, every `step` metres: x, half its width (as y), z.
static func _river(gen: BeyondWorldGen, step: float) -> Array[Vector3]:
	var line := Curve3D.new()
	for i in gen.LIGHT_RIVER.size():
		var q: Vector3 = gen.LIGHT_RIVER[i]
		var bend: Vector3 = (gen.LIGHT_RIVER[mini(i + 1, gen.LIGHT_RIVER.size() - 1)] - gen.LIGHT_RIVER[maxi(i - 1, 0)]) / 6.0
		line.add_point(q, -bend, bend)
	var at: Vector3 = gen.arrivals[&"glasswind_steppe"][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[&"glasswind_steppe"][1]))
	var out: Array[Vector3] = []
	var d := 0.0
	while d < line.get_baked_length():
		var q := line.sample_baked(d, true)
		var w := at + face * Vector3(q.y, 0, -q.x)
		out.append(Vector3(w.x, q.z, w.z))
		d += step
	return out


static func _material(what: String, region: String) -> Material:
	if what in ["giant_sword", "wonder_link", "giant_hammer"]:
		if what == "wonder_link":      # sand has scoured it dull: no blue sky in it
			if not _stones.has("chain"):
				var dull: ShaderMaterial = Monuments.iron_material(Color(0.62, 0.42, 0.26)).duplicate()
				for k: Array in [["metal", 0.35], ["base", Color(0.24, 0.15, 0.10)], ["band", Color(0.38, 0.19, 0.09)], ["dust_amount", 0.8]]:
					dull.set_shader_parameter(k[0], k[1])
				_stones["chain"] = dull
			return _stones["chain"]
		if region != "frost":
			return Monuments.iron_material({"sunscar": Color(0.72, 0.60, 0.46)}.get(region, Color(0.34, 0.36, 0.26)))
		if not _stones.has("steel"):      # rimed steel: no rust in this cold
			var steel: ShaderMaterial = Monuments.iron_material().duplicate()
			steel.set_shader_parameter("base", Color(0.31, 0.34, 0.38))
			steel.set_shader_parameter("band", Color(0.27, 0.22, 0.20))
			steel.set_shader_parameter("metal", 0.7)
			steel.set_shader_parameter("dust", Color(0.84, 0.91, 0.98))
			steel.set_shader_parameter("dust_amount", 0.85)
			steel.set_shader_parameter("buried", 6.0)
			steel.set_shader_parameter("taper", 1.0)
			_stones["steel"] = steel
		return _stones["steel"]
	if region == "shimmer" and what == "place_leviathan_skull":      # old ivory
		if not _stones.has("ivory"):
			var ivory: ShaderMaterial = stone("shimmer").duplicate()
			for k: Array in [["base", Color(0.62, 0.55, 0.47)], ["band", Color(0.46, 0.38, 0.33)], ["dust", Color(0.40, 0.36, 0.34)], ["dust_amount", 0.4], ["deep", Color(0.05, 0.03, 0.05)], ["cracked", 0.4]]:
				ivory.set_shader_parameter(k[0], k[1])
			_stones["ivory"] = ivory
		return _stones["ivory"]
	if what == "place_leviathan_skull":
		if not _stones.has("horned"):
			var old: ShaderMaterial = Monuments.stone_material().duplicate()
			for k: Array in [["base", Color(0.52, 0.41, 0.29)], ["band", Color(0.40, 0.28, 0.18)], ["dust", Color(0.66, 0.42, 0.24)], ["deep", Color(0.05, 0.025, 0.02)], ["dust_amount", 0.6], ["buried", 5.0], ["weathered", 1.0]]:
				old.set_shader_parameter(k[0], k[1])
			_stones["horned"] = old
		return _stones["horned"]
	if what == "far_beast_skull":      # it has lain there long enough for the wood to start on it
		if not _stones.has("skull"):
			var bone: ShaderMaterial = stone("deepwood").duplicate()
			for k: Array in [["base", Color(0.34, 0.33, 0.25)], ["band", Color(0.24, 0.24, 0.17)], ["dust", Color(0.12, 0.18, 0.06)], ["dust_amount", 0.95]]:
				bone.set_shader_parameter(k[0], k[1])
			_stones["skull"] = bone
		return _stones["skull"]
	if what == "wonder_broken_stair":
		if not _stones.has("stair"):
			var worn: ShaderMaterial = stone("shimmer").duplicate()
			for k: Array in [["base", Color(0.52, 0.47, 0.45)], ["band", Color(0.42, 0.37, 0.37)], ["dust_amount", 0.15], ["buried", 0.0], ["cracked", 0.5]]:
				worn.set_shader_parameter(k[0], k[1])
			_stones["stair"] = worn
		return _stones["stair"]
	if what.begins_with("place_mask"):      # the face in the cliff keeps to the shadow
		if not _stones.has("mask " + region):
			var dim: ShaderMaterial = _material("rim_", region).duplicate()
			for k: Array in [["base", Color(0.25, 0.22, 0.26)], ["band", Color(0.15, 0.13, 0.17)], ["dust_amount", 0.1], ["deep", Color(0.002, 0.002, 0.004)], ["carved", 1.0], ["form", 1.0]]:
				dim.set_shader_parameter(k[0], k[1])
			_stones["mask " + region] = dim
		return _stones["mask " + region]
	if what == "clinker":      # what the fire spat out: black, blistered
		if not _stones.has("clinker"):
			var burnt: ShaderMaterial = stone("ashen").duplicate()
			for k: Array in [["base", Color(0.10, 0.085, 0.085)], ["band", Color(0.055, 0.045, 0.05)], ["dust", Color(0.22, 0.19, 0.19)], ["dust_amount", 0.35], ["deep", Color(0.01, 0.006, 0.006)], ["buried", 0.0]]:
				burnt.set_shader_parameter(k[0], k[1])
			_stones["clinker"] = burnt
		return _stones["clinker"]
	if what == "scree":      # what has come down from the cliffs, cracked and crusted over
		if not _stones.has("scree"):
			var fallen: ShaderMaterial = stone("shimmer").duplicate()
			for k: Array in [["base", Color(0.40, 0.38, 0.42)], ["band", Color(0.30, 0.28, 0.33)], ["dust", Color(0.27, 0.31, 0.29)], ["dust_amount", 0.5], ["bed_size", 2.5], ["buried", 0.5], ["deep", Color(0.11, 0.10, 0.14)], ["lichen", 0.15], ["weathered", 0.5]]:
				fallen.set_shader_parameter(k[0], k[1])
			_stones["scree"] = fallen
		return _stones["scree"]
	if region == "sunscar" and (what in ["wonder_pillar", "wonder_crag", "wonder_keep", "wonder_rock_temple"] or what.begins_with("wonder_onlooker") or what.begins_with("place_ash")):      # the lion's own warm stone
		if not _stones.has("court"):
			var court: ShaderMaterial = stone("sunscar").duplicate()
			for k: Array in [["carved", 1.0], ["eroded", 0.0], ["base", Color(0.70, 0.54, 0.38)], ["band", Color(0.46, 0.33, 0.23)], ["deep", Color(0.05, 0.016, 0.010)], ["dust", Color(0.68, 0.50, 0.33)], ["dust_amount", 0.5], ["bed_size", 3.0], ["buried", 1.4], ["rock", 0.45], ["rock_size", Vector2(4.0, 1.4)], ["cracked", 0.4], ["weathered", 0.6]]:
				court.set_shader_parameter(k[0], k[1])
			_stones["court"] = court
		return _stones["court"]
	if region == "frost" and (what.begins_with("wonder_onlooker") or what.begins_with("place_ash") or what.begins_with("rim_") or what in ["wonder_crag", "wonder_keep", "wonder_stone_tomb", "wonder_burnt_hold"]):      # frozen where they stood
		if not _stones.has("frozen"):
			var rime: ShaderMaterial = stone(region).duplicate()
			for k: Array in [["base", Color(0.40, 0.47, 0.55)], ["band", Color(0.30, 0.38, 0.47)], ["deep", Color(0.05, 0.09, 0.15)], ["dust", Color(0.80, 0.86, 0.94)], ["dust_amount", 1.0], ["lichen", 0.0], ["buried", 0.8], ["cracked", 0.3], ["weathered", 0.5], ["bed_size", 5.0], ["rock", 0.6], ["rock_size", Vector2(18.0, 4.0)]]:
				rime.set_shader_parameter(k[0], k[1])
			_stones["frozen"] = rime
		return _stones["frozen"]
	if what in ["wonder_sleeper", "wonder_moss_troll", "wonder_sand_lion"]:
		if not _stones.has(what):
			var skin: ShaderMaterial = stone(region).duplicate()
			var of: Array = {
				"wonder_sleeper": [["carved", 1.0], ["knoll", 1.0], ["metal", 0.60], ["sound", 1.0], ["form", 0.9], ["base", Color(0.36, 0.43, 0.53)], ["band", Color(0.17, 0.105, 0.070)], ["deep", Color(0.012, 0.02, 0.018)], ["dust", Color(0.15, 0.25, 0.05)], ["dust_amount", 1.0], ["bed_size", 8.0], ["lichen", 0.0], ["buried", 0.0], ["rock", 0.22], ["tint", 0.5], ["rock_size", Vector2(13.0, 3.6)], ["cracked", 0.0], ["weathered", 0.9], ["breath", 1.0]],
				"wonder_moss_troll": [["carved", 1.0], ["bark", 1.0], ["base", Color(0.155, 0.125, 0.095)], ["band", Color(0.085, 0.075, 0.062)], ["deep", Color(0.008, 0.012, 0.008)], ["dust", Color(0.10, 0.24, 0.045)], ["dust_amount", 1.0], ["bed_size", 6.0], ["lichen", 0.0], ["buried", 1.0], ["rock", 1.0], ["rock_size", Vector2(8.0, 2.4)], ["cracked", 0.7], ["weathered", 0.5]],
				"wonder_sand_lion": [["face_at", Vector4(-0.145, 0.845, -0.565, 0.21)], ["carved", 1.0], ["eroded", 0.30], ["sound", 0.45], ["tint", 0.55], ["base", Color(0.72, 0.66, 0.58)], ["band", Color(0.46, 0.36, 0.30)], ["deep", Color(0.045, 0.014, 0.010)], ["dust", Color(0.74, 0.52, 0.30)], ["dust_amount", 0.25], ["bed_size", 4.5], ["buried", 2.0], ["rock", 0.90], ["rock_size", Vector2(9.0, 2.6)], ["cracked", 0.35], ["weathered", 0.9]]}[what]
			for k: Array in of:
				skin.set_shader_parameter(k[0], k[1])
			_stones[what] = skin
		return _stones[what]
	if what == "wonder_fen_toad":
		if not _stones.has(what):
			var hide := ShaderMaterial.new()
			hide.shader = load("res://art/shaders/great_toad.gdshader")
			hide.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
			_stones[what] = hide
		return _stones[what]
	if what == "wonder_frost_mammoth":      # old bone under rime, snow lying on whatever looks up
		if not _stones.has("bone"):
			var bone: ShaderMaterial = stone("frost").duplicate()
			for k: Array in [["base", Color(0.61, 0.585, 0.535)], ["band", Color(0.43, 0.41, 0.41)], ["deep", Color(0.085, 0.15, 0.27)], ["dust", Color(0.90, 0.94, 1.0)], ["dust_amount", 0.9], ["bed_size", 9.0], ["rock", 0.5], ["rock_size", Vector2(26.0, 6.0)], ["cracked", 0.7], ["buried", 5.0], ["weathered", 0.7]]:
				bone.set_shader_parameter(k[0], k[1])
			_stones["bone"] = bone
		return _stones["bone"]
	if what == "wonder_forge_king":      # iron that rusted for an age, black where the heat still reaches it
		if not _stones.has("king"):
			var king: ShaderMaterial = Monuments.iron_material(Color(0.20, 0.16, 0.14)).duplicate()
			for k: Array in [["fevered", 1.0], ["dust", Color(0.10, 0.085, 0.085)], ["metal", 0.25], ["rock", 0.6], ["tint", 0.6], ["rock_size", Vector2(12.0, 3.2)], ["cracked", 0.35], ["molten", 1.0], ["base", Color(0.105, 0.10, 0.108)], ["band", Color(0.17, 0.075, 0.035)], ["deep", Color(0.02, 0.012, 0.012)], ["dust_amount", 0.25], ["buried", 1.5], ["bed_size", 6.0], ["weathered", 1.0]]:
				king.set_shader_parameter(k[0], k[1])
			_stones["king"] = king
		return _stones["king"]
	if region == "verdant" and what in ["wonder_crag", "wonder_keep"]:      # grey beds, green on every ledge
		if not _stones.has("ledges"):
			var grey: ShaderMaterial = stone(region).duplicate()
			for k: Array in [["base", Color(0.21, 0.215, 0.215)], ["band", Color(0.115, 0.12, 0.125)], ["deep", Color(0.025, 0.028, 0.022)], ["dust", Color(0.17, 0.25, 0.06)], ["dust_amount", 1.0], ["carved", 0.8], ["cracked", 0.0], ["bed_size", 2.4], ["eroded", 0.55], ["lichen", 0.12], ["tint", 0.5], ["form", 0.5], ["buried", 0.7], ["rock", 0.9], ["rock_size", Vector2(9.0, 2.6)], ["weathered", 0.7]]:
				grey.set_shader_parameter(k[0], k[1])
			_stones["ledges"] = grey
		return _stones["ledges"]
	if region == "stonehorn" and what == "place_horn_gate":      # dark as slate, so that what lies beyond it shines; its beds as thick as houses
		if not _stones.has("door"):
			var door: ShaderMaterial = stone("stonehorn").duplicate()
			for k: Array in [["base", Color(0.27, 0.27, 0.31)], ["band", Color(0.15, 0.145, 0.18)], ["deep", Color(0.02, 0.018, 0.03)], ["carved", 0.8], ["cracked", 1.0], ["rock", 0.5], ["dust", Color(0.30, 0.36, 0.24)], ["dust_amount", 0.22], ["bed_size", 14.0], ["cliff", 0.0], ["weathered", 0.7], ["buried", 6.0], ["lichen", 0.0], ["rock_size", Vector2(15.0, 5.0)]]:
				door.set_shader_parameter(k[0], k[1])
			_stones["door"] = door
		return _stones["door"]
	if what in ["wonder_abbey", "wonder_cloister", "wonder_great_door", "wonder_carved_cross", "wonder_stone_tomb", "wonder_burnt_hold"]:      # cut stone, black with rain in every groove
		if not _stones.has("cut " + region):
			var cut: ShaderMaterial = stone(region).duplicate()
			for k: Array in [["carved", 1.0], ["bed_size", 4.0], ["buried", 0.6], ["rock", 0.45], ["rock_size", Vector2(5.0, 1.6)], ["cracked", 0.4], ["dust_amount", 0.6], ["deep", Color(0.02, 0.018, 0.022)]]:
				cut.set_shader_parameter(k[0], k[1])
			if region == "stonehorn":
				for k: Array in [["base", Color(0.24, 0.225, 0.22)], ["band", Color(0.13, 0.12, 0.125)], ["dust_amount", 0.25]]:
					cut.set_shader_parameter(k[0], k[1])
			_stones["cut " + region] = cut
		return _stones["cut " + region]
	if region == "stonehorn" and what.begins_with("place_ash"):
		return stone("ashen")
	if region == "stonehorn" and (what.begins_with("rim_") or what in ["wonder_crag", "wonder_keep"]):      # dark slate beds
		if not _stones.has("slate"):
			var slate: ShaderMaterial = stone("stonehorn").duplicate()
			for k: Array in [["base", Color(0.33, 0.33, 0.34)], ["band", Color(0.17, 0.18, 0.21)], ["dust", Color(0.27, 0.30, 0.19)], ["dust_amount", 0.45], ["bed_size", 3.6], ["cracked", 0.8], ["buried", 0.0], ["cliff", 1.0], ["form", 0.75], ["weathered", 0.6]]:
				slate.set_shader_parameter(k[0], k[1])
			_stones["slate"] = slate
		return _stones["slate"]
	if what.begins_with("rim_"):      # the cliffs of the opening: the land's rock in great beds
		if not _stones.has("cliff"):
			var cliff: ShaderMaterial = stone("shimmer").duplicate()
			for k: Array in [["base", Color(0.43, 0.37, 0.42)], ["band", Color(0.24, 0.20, 0.27)], ["dust", Color(0.60, 0.54, 0.66)], ["dust_amount", 0.35], ["bed_size", 3.6], ["cracked", 0.8], ["buried", 0.0], ["cliff", 1.0], ["form", 0.75], ["weathered", 0.6]]:
				cliff.set_shader_parameter(k[0], k[1])
			_stones["cliff"] = cliff
		return _stones["cliff"]
	if what == "wonder_weeper":      # pale stone, darkened by rain in every fold: she shows from afar
		if not _stones.has("weeper"):
			var pale: ShaderMaterial = stone("shimmer").duplicate()
			for k: Array in [["base", Color(0.78, 0.74, 0.74)], ["band", Color(0.52, 0.49, 0.56)], ["deep", Color(0.02, 0.01, 0.04)], ["bed_size", 5.0], ["dust", Color(0.42, 0.40, 0.52)], ["dust_amount", 0.25], ["buried", 1.0], ["cracked", 0.25], ["rock", 0.42], ["rock_size", Vector2(30.0, 7.0)], ["tears", 1.0]]:
				pale.set_shader_parameter(k[0], k[1])
			_stones["weeper"] = pale
		return _stones["weeper"]
	if what == "wonder_sky_stone":      # torn out of the ground, its turf still on it
		if not _stones.has("isle"):
			var isle: ShaderMaterial = stone("shimmer").duplicate()
			for k: Array in [["base", Color(0.34, 0.29, 0.36)], ["band", Color(0.22, 0.18, 0.27)], ["dust", Color(0.72, 0.62, 0.86)], ["dust_amount", 1.0], ["buried", 0.0]]:
				isle.set_shader_parameter(k[0], k[1])
			_stones["isle"] = isle
		return _stones["isle"]
	if region == "ashen" and what in ["place_ash_kneel", "giant_hand", "giant_head", "wonder_fire_horse"]:      # they burned, and are not quite out
		if not _stones.has("burnt"):
			var burnt: ShaderMaterial = stone("ashen").duplicate()
			burnt.set_shader_parameter("embers", 1.0)
			_stones["burnt"] = burnt
		return _stones["burnt"]
	if region == "stonehorn" and what == "giant_hand":      # black against the light it comes out of
		return stone("ashen")
	return stone(region)


static var _stones := {}

## The land's own stone, with what the land lays on it.
static func stone(region: String) -> ShaderMaterial:
	if not _stones.has(region):
		var m: ShaderMaterial = Monuments.stone_material().duplicate()
		var c: Array = {"verdant": [Color(0.50, 0.49, 0.43), Color(0.40, 0.41, 0.34), Color(0.24, 0.31, 0.12), 0.75],
			"deepwood": [Color(0.36, 0.39, 0.34), Color(0.28, 0.31, 0.26), Color(0.15, 0.22, 0.09), 0.9],
			"mire": [Color(0.33, 0.35, 0.29), Color(0.25, 0.27, 0.20), Color(0.17, 0.21, 0.07), 0.9],
			"ashen": [Color(0.17, 0.16, 0.165), Color(0.12, 0.11, 0.115), Color(0.40, 0.38, 0.37), 0.5],
			"shimmer": [Color(0.42, 0.38, 0.41), Color(0.28, 0.25, 0.29), Color(0.42, 0.34, 0.50), 0.6],
			"everfall": [Color(0.44, 0.38, 0.31), Color(0.33, 0.27, 0.22), Color(0.36, 0.17, 0.05), 0.8],
			"saltmirror": [Color(0.56, 0.52, 0.50), Color(0.45, 0.40, 0.39), Color(0.74, 0.70, 0.69), 0.8],
			"nightfold": [Color(0.20, 0.22, 0.29), Color(0.14, 0.155, 0.21), Color(0.08, 0.15, 0.19), 0.7],
			"shore": [Color(0.24, 0.245, 0.255), Color(0.17, 0.175, 0.185), Color(0.17, 0.21, 0.16), 0.7],
			"stonehorn": [Color(0.47, 0.46, 0.44), Color(0.37, 0.36, 0.35), Color(0.33, 0.35, 0.18), 0.6]}.get(region, [Color(0.5, 0.48, 0.44), Color(0.4, 0.38, 0.35), Color(0.3, 0.3, 0.25), 0.4])
		m.set_shader_parameter("base", c[0])
		m.set_shader_parameter("band", c[1])
		m.set_shader_parameter("dust", c[2])
		m.set_shader_parameter("dust_amount", c[3])
		m.set_shader_parameter("lichen", 0.22 if region in ["verdant", "stonehorn", "deepwood"] else 0.0)
		if region == "shimmer":      # its shade is violet, never brown
			m.set_shader_parameter("deep", Color(0.075, 0.065, 0.10))
		m.set_shader_parameter("weathered", 1.0)
		_stones[region] = m
	return _stones[region]


## Builds them. This node stands at the world's origin.
func raise(pieces: Array, region: String, gen: BeyondWorldGen, spawn: StringName) -> void:
	_gate = gen.arrivals[spawn][0]
	if DEEDS.has(spawn):
		_did = _deed(spawn, gen)
	if spawn == &"mirefen_shallows":
		_still_water(pieces, gen.arrivals[spawn][0])
		_wake(pieces)
		_village(pieces, gen, spawn)
		_boards(pieces, gen, spawn)
	if spawn == &"ashen_verge":
		_burning(pieces)
		_host(gen, spawn)
	if spawn == &"sunscar_mesa":
		_colonnade(pieces, gen, spawn)
	if spawn == &"stonehorn_rise":
		_pour_metal(pieces, gen, spawn)
	if spawn == &"frostpeak_ledge":
		_cold_heart(pieces)
		_last_fires(gen, spawn)
		_pilgrims(pieces, gen, spawn)
	if spawn == &"old_root_grove":
		await _overgrow(pieces)
		if not is_inside_tree():
			return
	if spawn == &"verdant_gate":
		await _overgrow(pieces)
		if not is_inside_tree():
			return
		await _spring(pieces, gen)
		if not is_inside_tree():
			return
	if OWN.has(spawn) and spawn != &"glasswind_steppe":
		_gate_light(gen, spawn)
	_stage(spawn, pieces, gen)
	if OWN.has(spawn):
		_broken_ground(pieces, gen, region)
	_pools(spawn, pieces, gen)
	if OWN.has(spawn) and not pieces.is_empty():
		_inner_light(pieces[0][0], pieces[0][1])
	if spawn == &"glasswind_steppe":
		_pour_river(pieces, gen)
		await _druses(_river(gen, 1.5), gen)
		if not is_inside_tree():
			return
		await _opening(pieces, gen)
		if not is_inside_tree():
			return
	_lay_way(pieces, region, gen, spawn)
	await Pace.rest("gate sight: way")
	if _paved.size() > 1:
		await _litter(region, spawn, gen)
		if not is_inside_tree():
			return
	if ELDERS.has(region):
		await _grow_elders(pieces, region, gen, spawn)
		if not is_inside_tree():
			return
	if (UNDERGROWTH.has(region) or RUINS.has(region)) and OWN.has(spawn) and _paved.size() > 1:
		await _undergrowth(pieces, region, gen)
		if not is_inside_tree():
			return
	for p: Array in pieces:
		var path: String = DIR % p[0]
		var got := []
		await Pace.on_worker(func() -> void:
			var mesh: Mesh = load(path)
			var faces := (load(DIR % (p[0] + "_shape")) as ConcavePolygonShape3D).get_faces()
			got.append_array([mesh, (p[1] as Transform3D) * faces]), "gate sight: read", false, get_instance_id())
		if not is_inside_tree() or got.is_empty():
			return
		var mi := MeshInstance3D.new()
		mi.name = String(p[0]).to_pascal_case()
		mi.mesh = got[0]
		mi.material_override = _material(p[0], region)
		mi.transform = p[1]
		mi.visibility_range_end = SEEN if (p[1] as Transform3D).basis.x.length() > 6.0 else 650.0 if (p[1] as Transform3D).basis.x.length() > 1.6 else 260.0
		add_child(mi, true)
		var off := (p[1] as Transform3D).origin - (gen.arrivals[spawn][0] as Vector3)
		var vision := Vector2(off.x, off.z).length() > VISION
		if vision:
			_gate = gen.arrivals[spawn][0]
			_visions.append(mi)
		var glow: Array = GLOWS.get(region, {}).get(p[0], [])
		if not glow.is_empty() and mi.scale.x > (20.0 if p[0] == "wonder_broken_ring" else 1.3 if region == "shimmer" else 3.0):
			var light := MeshInstance3D.new()
			light.name = "Light"
			light.mesh = QuadMesh.new()
			(light.mesh as QuadMesh).size = glow[1] * 2.0
			var g := ShaderMaterial.new()
			g.shader = preload("res://art/shaders/sight_glow.gdshader")
			g.set_shader_parameter("colour", glow[2])
			g.set_shader_parameter("strength", glow[3])
			g.set_shader_parameter("veil", glow[4])
			light.material_override = g
			light.position = glow[0]
			g.set_shader_parameter("ring", p[0] == "wonder_broken_ring")
			if p[0] == "wonder_broken_ring":
				_moon = g
			elif p[0] == "wonder_weeper":
				_halo = g
			if p[0] == "wonder_sky_stone":      # its fall reaches the ground, and breaks there
				var foot: float = maxf(gen.height_at(mi.position.x, mi.position.z), gen.LIGHT_LEVEL if spawn == &"glasswind_steppe" else 0.0)
				var long := clampf((mi.position.y - foot) / mi.scale.y - 3.2, 1.5, 9.0)
				(light.mesh as QuadMesh).size.y = long
				var down := Basis(Vector3.UP, atan2(gen.arrivals[spawn][0].x - mi.position.x, gen.arrivals[spawn][0].z - mi.position.z)).scaled(Vector3.ONE * mi.scale.y)
				light.set_meta("hang", Transform3D(down, mi.position - Vector3.UP * mi.scale.y * (2.9 + long * 0.5)))      # straight down, however the stone leans
				if long < 9.0:
					_gleam(Vector3(mi.position.x, foot + 0.6, mi.position.z), mi.scale.x * 2.2, glow[2], 0.7)
			if p[0] == "wonder_weeper":
				g.set_shader_parameter("rays", 0.8)
			if p[0] == "wonder_sky_stone":      # thin and broad ones, breaking up on the way down
				g.shader = preload("res://art/shaders/light_fall.gdshader")
				g.set_shader_parameter("thin", 1.0)
				g.set_shader_parameter("seed", mi.position.x)
				(light.mesh as QuadMesh).size.x = lerpf(0.7, 2.3, fposmod(mi.position.x * 0.731, 1.0))
			if p[0] == "wonder_sky_stone":      # the falls of light face whoever arrives, never edge on
				light.transform = mi.transform.affine_inverse() * (light.get_meta("hang") as Transform3D)
			light.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			light.visibility_range_end = SEEN
			mi.add_child(light)
			if vision:
				_vision_lights.append([g, float(glow[3])])
		if not vision:
			_solid.append_array(got[1])
		if HEARTHS.has(p[0]) and HEARTHS[p[0]][2].has(region):
			var hearth: Array = HEARTHS[p[0]]
			_gleam((p[1] as Transform3D) * (hearth[0] as Vector3), mi.scale.x * float(hearth[1]), hearth[2][region], 0.55)
		if BANKS.has(region) and BANKS[region][0] == p[0]:
			_bank(p[1], region, gen)
		await Pace.rest("gate sight")
		if not is_inside_tree():
			return
	# Stood up in pieces, one a frame: Jolt builds a shape as its body comes into the world,
	# and the arrival's giants in one piece (over a million triangles) held the loading
	# screen still for 1.2 s on the PC, 1.7 s in the cloud, on every trip beyond.
	var all := _solid
	_solid = PackedVector3Array()
	for from in range(0, all.size(), SOLID_PIECE * 3):
		var shape := ConcavePolygonShape3D.new()
		shape.backface_collision = true
		shape.set_faces(all.slice(from, mini(from + SOLID_PIECE * 3, all.size())))
		var cs := CollisionShape3D.new()
		cs.shape = shape
		var body := StaticBody3D.new()
		body.name = "Solid"
		body.set_meta("surface", "stone")
		body.add_child(cs)
		add_child(body, true)
		await Pace.rest("gate sight: solid")
		if not is_inside_tree():
			return


const SOLID_PIECE := 30000   # triangles in one body: about 35 ms for Jolt on the PC, 45 in the cloud


## Ruins that reach into the ground: half their width and depth, in their size.
const FOOTED := {"wonder_rock_temple": Vector2(1.25, 0.8), "wonder_cloister": Vector2(1.4, 1.8), "wonder_great_door": Vector2(1.0, 0.3), "wonder_stone_tomb": Vector2(1.5, 1.5),
	"wonder_burnt_hold": Vector2(1.1, 1.1), "wonder_abbey": Vector2(2.9, 0.9), "wonder_carved_cross": Vector2(0.3, 0.3)}

## Somebody is still in there: [where the light is, how large (both in the ruin's size), its colour in each land].
const HEARTHS := {
	"wonder_rock_temple": [Vector3(-0.20, 0.22, -0.20), 0.42, {"sunscar": Color(1.0, 0.62, 0.26)}],
	"wonder_cloister": [Vector3(0.0, 0.75, 0.75), 1.1, {"shimmer": Color(1.0, 0.70, 0.40)}],
	"wonder_great_door": [Vector3(-0.03, 0.60, 0.30), 0.85, {"stonehorn": Color(1.0, 0.42, 0.13)}],
	"wonder_stone_tomb": [Vector3(0.44, 1.25, -0.10), 0.60, {"frost": Color(1.0, 0.66, 0.32), "deepwood": Color(0.45, 1.0, 0.55)}],
	"wonder_burnt_hold": [Vector3(0.0, 0.95, 0.0), 0.75, {"ashen": Color(1.0, 0.38, 0.10), "frost": Color(1.0, 0.66, 0.32)}],
	"wonder_abbey": [Vector3(0.0, 0.50, 0.55), 1.3, {"verdant": Color(1.0, 0.78, 0.45)}],
}


## A soft round light that always faces you.
func _gleam(at: Vector3, size: float, colour: Color, strength: float, mist := false) -> ShaderMaterial:
	var mi := MeshInstance3D.new()
	mi.name = "Gleam"
	mi.mesh = QuadMesh.new()
	(mi.mesh as QuadMesh).size = Vector2.ONE * size * 2.0
	var g := ShaderMaterial.new()
	g.shader = preload("res://art/shaders/sight_glow.gdshader")
	g.set_shader_parameter("colour", colour)
	g.set_shader_parameter("strength", strength)
	g.set_shader_parameter("mist", mist)
	mi.material_override = g
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = maxf(650.0, size * 14.0)
	add_child(mi, true)
	return g


## The air each giant stands before: [how far behind it, how high, half its width and height (all in the giant's size), colour, how thick, and where the air is still: its colour high up, how still].
const STAGE := {
	&"frostpeak_ledge": [0.66, 1.15, Vector2(4.3, 3.2), Color(0.055, 0.125, 0.265), 0.86],
	&"mirefen_shallows": [0.62, 0.30, Vector2(2.1, 0.85), Color(0.62, 0.73, 0.66), 0.88],
	&"stonehorn_rise": [0.55, 1.05, Vector2(4.2, 1.9), Color(0.17, 0.22, 0.34), 0.90, Color(0.085, 0.115, 0.205), 0.95],
	&"ashen_verge": [0.9, 0.95, Vector2(3.3, 1.7), Color(1.0, 0.42, 0.18), 0.82],
	&"sunscar_mesa": [0.60, 1.15, Vector2(5.4, 3.3), Color(1.0, 0.50, 0.24), 0.95, Color(0.035, 0.14, 0.34), 1.0, Vector4(0.165, -0.06, 0.16, 1.64)],      # a wall of blown sand
	&"old_root_grove": [0.95, 0.55, Vector2(2.3, 1.7), Color(0.90, 0.90, 0.60), 0.80],
	&"verdant_gate": [0.62, 1.00, Vector2(4.0, 1.9), Color(0.37, 0.37, 0.43), 0.74, Color(0.085, 0.125, 0.225), 1.0],      # a storm behind him, and the last sun on his iron
}


## The face takes the light and the rest stands a little back from it: [where (its own units), how wide].
const FACES := {"wonder_sleeper": Vector4(-0.24, 0.83, -0.07, 0.17), "wonder_forge_king": Vector4(-0.06, 1.68, -0.10, 0.42), "wonder_fire_horse": Vector4(-0.17, 1.30, -0.12, 0.36), "wonder_sand_lion": Vector4(-0.145, 0.845, -0.565, 0.32)}


## The light of that air round its edge.
const RIM := {&"glasswind_steppe": Color(0.05, 0.03, 0.06), &"frostpeak_ledge": Color(0.13, 0.30, 0.52), &"mirefen_shallows": Color(0.22, 0.36, 0.27), &"stonehorn_rise": Color(0.09, 0.13, 0.21), &"ashen_verge": Color(0.75, 0.22, 0.05),
	&"sunscar_mesa": Color(0.16, 0.10, 0.06), &"verdant_gate": Color(0.20, 0.16, 0.10), &"old_root_grove": Color(0.42, 0.36, 0.14)}


## The low light caught along the edge that is turned to it (linear).
const EDGE := {&"glasswind_steppe": Color(1.5, 0.85, 0.50), &"frostpeak_ledge": Color(0.30, 0.62, 1.0), &"stonehorn_rise": Color(0.62, 0.86, 1.45), &"ashen_verge": Color(2.4, 0.85, 0.22), &"sunscar_mesa": Color(2.8, 1.35, 0.48),
	&"verdant_gate": Color(0.95, 0.72, 0.42), &"old_root_grove": Color(0.75, 0.80, 0.34)}


## More such banks, over what would rival it: [beyond it, to its right as one sees it, height, half size (all in its own sizes), colour, how thick].
const VEILS := {
	&"ashen_verge": [[0.55, -3.3, 1.5, Vector2(1.5, 2.3), Color(0.090, 0.036, 0.038), 0.84], [0.60, 2.5, 1.7, Vector2(1.4, 2.5), Color(0.100, 0.046, 0.050), 0.80], [1.00, 2.4, 0.30, Vector2(1.7, 0.75), Color(0.62, 0.150, 0.045), 0.72], [0.98, 0.45, 1.15, Vector2(1.25, 0.75), Color(0.74, 0.215, 0.060), 0.62], [0.74, -1.55, 1.35, Vector2(1.15, 1.0), Color(0.30, 0.070, 0.030), 0.80]],      # pillars of black smoke, and between them fire for the rider to stand black against
	&"mirefen_shallows": [[-0.12, -1.35, 0.30, Vector2(2.0, 0.85), Color(0.50, 0.62, 0.53), 0.94], [-0.45, -1.7, 0.16, Vector2(1.5, 0.42), Color(0.30, 0.42, 0.35), 0.86], [0.02, -1.85, 0.80, Vector2(1.3, 0.34), Color(0.36, 0.50, 0.43), 0.72]],
	&"frostpeak_ledge": [[-0.30, -0.1, 0.10, Vector2(1.9, 0.26), Color(0.44, 0.58, 0.80), 0.66], [0.35, 0.45, 0.45, Vector2(1.6, 0.85), Color(0.16, 0.27, 0.50), 0.86], [0.0, -2.1, 0.85, Vector2(1.5, 1.4), Color(0.065, 0.105, 0.215), 0.86], [0.5, 2.3, 0.7, Vector2(1.5, 1.4), Color(0.040, 0.072, 0.165), 0.90]],
	&"old_root_grove": [[0.3, -2.2, 0.55, Vector2(1.4, 0.95), Color(0.27, 0.42, 0.36), 0.55], [-0.30, 0.0, 0.10, Vector2(2.2, 0.34), Color(0.55, 0.60, 0.42), 0.66], [-0.15, 1.9, 0.30, Vector2(1.1, 0.60), Color(0.60, 0.60, 0.34), 0.50]],
	&"sunscar_mesa": [[-0.55, 0.0, -0.04, Vector2(2.6, 0.46), Color(0.86, 0.46, 0.22), 0.44]],
	&"stonehorn_rise": [[0.10, -1.9, 0.22, Vector2(1.5, 0.45), Color(0.24, 0.27, 0.36), 0.70], [0.15, 1.9, 0.20, Vector2(1.6, 0.42), Color(0.26, 0.26, 0.34), 0.70]],
	&"glasswind_steppe": [[0.35, 2.3, 1.65, Vector2(2.3, 2.1), Color(0.215, 0.155, 0.34), 0.76]],
	&"verdant_gate": [[0.40, -2.15, 0.95, Vector2(1.35, 1.35), Color(0.115, 0.140, 0.220), 0.96], [0.60, -1.75, 0.85, Vector2(1.5, 1.25), Color(0.135, 0.165, 0.255), 0.95], [0.72, -0.62, 0.70, Vector2(1.25, 0.62), Color(0.20, 0.235, 0.335), 0.78], [-0.42, 0.10, 0.00, Vector2(1.7, 0.26), Color(0.62, 0.54, 0.46), 0.46]],      # cloud lies across the mountain at his feet
}


## Great clouds far behind the giants (tools/sculpt/clouds.py): [which, metres ahead of the gate, to its right, its foot above the gate, half its width, mirrored?,
## the light on it from the right, from the left, from above, in its shade, the haze at its foot, how far up that reaches, slow fire inside: how much, colour, where].
const CLOUDS := {
	&"verdant_gate": [["tower", 440.0, 130.0, -80.0, 590.0, false, Color(0.95, 0.52, 0.24), Color(0.02, 0.03, 0.07), Color(0.055, 0.065, 0.12), Color(0.012, 0.018, 0.042), Color(0.22, 0.25, 0.34), 0.45, 0.0, Color.BLACK, Vector2.ZERO],
		["bank", 400.0, -330.0, -40.0, 330.0, false, Color(0.62, 0.36, 0.20), Color(0.02, 0.03, 0.07), Color(0.06, 0.07, 0.125), Color(0.030, 0.042, 0.085), Color(0.20, 0.20, 0.27), 0.85, 0.0, Color.BLACK, Vector2.ZERO]],
	&"stonehorn_rise": [["tower", 430.0, 175.0, -30.0, 400.0, true, Color(0.10, 0.15, 0.26), Color(0.46, 0.60, 0.92), Color(0.13, 0.18, 0.32), Color(0.024, 0.034, 0.068), Color(0.13, 0.16, 0.25), 0.4, 0.40, Color(0.42, 0.48, 1.0), Vector2(0.52, 0.45)]],
	&"sunscar_mesa": [["wall", 163.0, -95.0, -26.0, 175.0, false, Color(1.05, 0.38, 0.13), Color(0.04, 0.015, 0.015), Color(0.20, 0.065, 0.035), Color(0.045, 0.015, 0.013), Color(0.50, 0.20, 0.08), 0.35, 0.0, Color.BLACK, Vector2.ZERO]],
	&"mirefen_shallows": [["tower", 470.0, 60.0, -60.0, 560.0, false, Color(1.25, 0.98, 0.36), Color(0.02, 0.04, 0.03), Color(0.15, 0.22, 0.13), Color(0.022, 0.045, 0.036), Color(0.26, 0.32, 0.17), 0.45, 0.0, Color.BLACK, Vector2.ZERO],
		["bank", 450.0, -330.0, -20.0, 460.0, true, Color(0.90, 0.72, 0.28), Color(0.03, 0.07, 0.05), Color(0.16, 0.25, 0.15), Color(0.040, 0.085, 0.066), Color(0.26, 0.32, 0.17), 0.5, 0.0, Color.BLACK, Vector2.ZERO]],
	&"ashen_verge": [["tower", 420.0, -100.0, -110.0, 520.0, false, Color(0.12, 0.040, 0.030), Color(0.05, 0.02, 0.02), Color(0.10, 0.045, 0.050), Color(0.018, 0.009, 0.012), Color(0.62, 0.14, 0.03), 0.45, 1.5, Color(1.0, 0.26, 0.05), Vector2(0.50, 0.66)]],
	&"old_root_grove": [["tower", 350.0, 20.0, -70.0, 440.0, true, Color(0.30, 0.32, 0.15), Color(0.62, 0.60, 0.28), Color(0.12, 0.17, 0.09), Color(0.026, 0.046, 0.034), Color(0.36, 0.38, 0.20), 0.5, 0.0, Color.BLACK, Vector2.ZERO]],
}


func _great_clouds(spawn: StringName, gen: BeyondWorldGen) -> void:
	var gate: Vector3 = gen.arrivals[spawn][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[spawn][1]))
	for c: Array in CLOUDS.get(spawn, []):
		var m := ShaderMaterial.new()
		m.shader = load("res://art/shaders/great_cloud.gdshader")
		m.set_shader_parameter("cloud", load("res://art/textures/clouds/great_%s.png" % c[0]))
		m.set_shader_parameter("turned", c[5])
		var k := 6
		for n: String in ["from_right", "from_left", "from_above", "shade", "foot"]:
			m.set_shader_parameter(n, Vector3(c[k].r, c[k].g, c[k].b))
			k += 1
		m.set_shader_parameter("foot_high", c[11])
		m.set_shader_parameter("glow", c[12])
		m.set_shader_parameter("glow_light", Vector3(c[13].r, c[13].g, c[13].b))
		m.set_shader_parameter("glow_at", c[14])
		m.set_shader_parameter("away", c[1])
		m.render_priority = -2 if float(c[1]) > 200.0 else 0      # behind the nearer banks of air
		var card := MeshInstance3D.new()
		card.name = "GreatCloud"
		var quad := QuadMesh.new()
		quad.size = Vector2(2.0, 1.0) * float(c[4])
		card.mesh = quad
		card.material_override = m
		card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		card.position = gate + face * Vector3(float(c[2]), float(c[3]) + 0.5 * float(c[4]), -float(c[1]))
		var to := (gate - card.position) * Vector3(1, 0, 1)
		card.basis = Basis(Vector3.UP, atan2(to.x, to.z))      # it faces the gate, and stays where it is
		add_child(card, true)
		_by_hour.append([m, 1.0, 0.10])


## Still water or bare ice before each gate, in which the giant stands a second time: [how much of the level ground, how bright, ice?, its depth, what it shows where the mirror finds nothing].
const POOLS := {
	&"verdant_gate": [0.46, 0.95, 0.0, Color(0.16, 0.17, 0.12), Color(0.62, 0.60, 0.62)],
	&"old_root_grove": [0.60, 1.05, 0.0, Color(0.13, 0.13, 0.07), Color(0.50, 0.50, 0.32)],
	&"frostpeak_ledge": [0.60, 0.72, 1.0, Color(0.05, 0.12, 0.24), Color(0.20, 0.36, 0.56)],
	&"stonehorn_rise": [0.48, 1.0, 0.0, Color(0.10, 0.10, 0.13), Color(0.24, 0.28, 0.42)],
	&"mirefen_shallows": [0.60, 0.95, 0.0, Color(0.06, 0.10, 0.07), Color(0.42, 0.46, 0.34)],
	&"ashen_verge": [0.50, 0.62, 1.0, Color(0.02, 0.015, 0.02), Color(0.42, 0.12, 0.06)],      # black glass
}


## It follows the very triangles of the land, a finger above them.
func _pools(spawn: StringName, pieces: Array, gen: BeyondWorldGen) -> void:
	if not POOLS.has(spawn) or pieces.is_empty():
		return
	var gate: Vector3 = gen.arrivals[spawn][0]
	var it: Transform3D = pieces[0][1]
	var to := Vector2(it.origin.x - gate.x, it.origin.z - gate.z).normalized()
	var ahead := Basis(Vector3.UP, float(gen.arrivals[spawn][1])) * Vector3.FORWARD
	var mid := Vector2(gate.x, gate.z) + to * 34.0
	var wide := 50.0
	var x0 := int((mid.x - wide + gen.HALF) / gen.SPACING)
	var z0 := int((mid.y - wide + gen.NORTH) / gen.SPACING)
	var n := int(2.0 * wide / gen.SPACING)
	var lip := 0.09 if spawn == &"mirefen_shallows" else 0.0      # (there the level ground is narrow, and breaks off before the traveller's feet)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n + 1:
		for i in n + 1:
			var x: float = (x0 + i) * gen.SPACING - gen.HALF
			var z: float = (z0 + j) * gen.SPACING - gen.NORTH
			var y := gen.drawn_height_at(x, z)
			var rise := Vector2(gen.drawn_height_at(x + 2.0, z) - gen.drawn_height_at(x - 2.0, z), gen.drawn_height_at(x, z + 2.0) - gen.drawn_height_at(x, z - 2.0)).length() / 4.0
			st.set_color(Color(1.0 - smoothstep(lip, lip + 0.20, rise), 1.0 - smoothstep(wide - 14.0, wide - 2.0, Vector2(x, z).distance_to(mid)), 0.0))
			st.add_vertex(Vector3(x, y + 0.025, z))
	for j in n:
		for i in n:
			var a := j * (n + 1) + i
			for k in [a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1]:
				st.add_index(k)
	var how: Array = POOLS[spawn]
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/gate_pool.gdshader")
	for k: Array in [["cover", how[0]], ["bright", how[1]], ["ice", how[2]], ["deep", how[3]], ["sky", how[4]], ["giant", Vector4(it.origin.x, it.origin.y, it.origin.z, it.basis.x.length())], ["first_step", Vector2(gate.x, gate.z) + Vector2(ahead.x, ahead.z) * (10.0 if lip > 0.0 else 12.3)], ["further_on", Vector2(gate.x, gate.z).lerp(Vector2(it.origin.x, it.origin.z), 0.31) + to * 5.0]]:
		m.set_shader_parameter(k[0], k[1])
	if STAGE.has(spawn):
		var air: Array = STAGE[spawn]
		var size := it.basis.x.length()
		m.set_shader_parameter("bank_at", it.origin + Vector3(to.x, 0, to.y) * size * float(air[0]) + Vector3.UP * size * float(air[1]))
		m.set_shader_parameter("bank_half", (air[2] as Vector2) * size)
		m.set_shader_parameter("bank_low", air[3])
		m.set_shader_parameter("bank_thick", air[4])
		if air.size() > 5:
			m.set_shader_parameter("bank_high", air[5])
			m.set_shader_parameter("bank_calm", air[6])
		if air.size() > 7:
			m.set_shader_parameter("disc", air[7])
	if spawn == &"stonehorn_rise":      # his beard, and the metal that runs from it
		m.set_shader_parameter("pour", Vector4(-0.05, 0.035, -0.45, 1.55))
	m.render_priority = -2
	var pool := MeshInstance3D.new()
	pool.name = "Pools"
	pool.mesh = st.commit()
	pool.material_override = m
	pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pool.visibility_range_end = 150.0
	add_child(pool)
	_by_hour.append([m, 1.0, 0.12])


## The one great light each giant stands in: [from where (its own axes, front -z), its shade, its bright side, and the air over its far parts: colour (linear) and how thick].
const LIGHT := {
	&"glasswind_steppe": [Vector3(2.1, 1.2, -1.5), Vector3(0.50, 0.44, 0.64), Vector3(2.05, 1.74, 1.42), Vector4(0.0, 0.0, 0.0, 0.0)],
	&"frostpeak_ledge": [Vector3(2.4, 1.9, 0.9), Vector3(0.050, 0.095, 0.25), Vector3(0.95, 1.06, 1.24), Vector4(0.035, 0.085, 0.210, 0.60)],
	&"mirefen_shallows": [Vector3(-2.4, 1.5, -0.6), Vector3(0.20, 0.26, 0.24), Vector3(1.42, 1.28, 0.98), Vector4(0.20, 0.23, 0.13, 0.30)],
	&"stonehorn_rise": [Vector3(2.4, 1.6, -0.9), Vector3(0.11, 0.14, 0.24), Vector3(0.92, 1.06, 1.38), Vector4(0.085, 0.125, 0.200, 0.24)],
	&"ashen_verge": [Vector3(-2.4, 1.5, -1.1), Vector3(0.11, 0.065, 0.06), Vector3(1.10, 0.74, 0.50), Vector4(0.42, 0.095, 0.018, 0.20)],
	&"sunscar_mesa": [Vector3(2.35, 1.25, -1.05), Vector3(0.13, 0.11, 0.17), Vector3(1.30, 0.98, 0.66), Vector4(0.34, 0.165, 0.065, 0.26)],
	&"old_root_grove": [Vector3(2.0, 1.9, 0.5), Vector3(0.20, 0.24, 0.24), Vector3(1.42, 1.30, 1.00), Vector4(0.24, 0.24, 0.095, 0.30)],
	&"verdant_gate": [Vector3(-2.4, 1.3, -0.5), Vector3(0.13, 0.18, 0.30), Vector3(1.40, 1.28, 1.06), Vector4(0.30, 0.22, 0.13, 0.24)],
}


func _stage(spawn: StringName, pieces: Array, gen: BeyondWorldGen) -> void:
	if pieces.is_empty():
		return
	var it: Transform3D = pieces[0][1]
	var size := it.basis.x.length()
	if RIM.has(spawn):
		var skin := _material(pieces[0][0], ShaftGate.region_for_spawn(spawn)) as ShaderMaterial
		if skin:
			var c: Color = RIM[spawn]
			skin.set_shader_parameter("rim_light", Vector3(c.r, c.g, c.b))
			var light: Array = LIGHT.get(spawn, LIGHT[&"verdant_gate"])
			skin.set_shader_parameter("key", (it.basis.orthonormalized() * (light[0] as Vector3)).normalized())
			var e: Color = EDGE.get(spawn, Color.BLACK)
			skin.set_shader_parameter("edge_light", Vector3(e.r, e.g, e.b))
			skin.set_shader_parameter("shade_tint", light[1])
			skin.set_shader_parameter("light_tint", light[2])
			skin.set_shader_parameter("haze", light[3])
			if spawn == &"sunscar_mesa":      # the dunes have climbed his breast
				_dune(it, gen)
			if FACES.has(pieces[0][0]):
				skin.set_shader_parameter("face_in_light", FACES[pieces[0][0]])
			_by_hour.append([skin, 1.0, 0.45])
	_great_clouds(spawn, gen)
	if STAGE.has(spawn):
		var how: Array = STAGE[spawn]
		var away := it.origin - (gen.arrivals[spawn][0] as Vector3)
		away.y = 0.0
		var air := _gleam(it.origin + away.normalized() * size * float(how[0]) + Vector3.UP * size * float(how[1]), size, how[3], 1.0)
		var sheet: MeshInstance3D = get_child(get_child_count() - 1)
		(sheet.mesh as QuadMesh).size = (how[2] as Vector2) * size * 2.0
		sheet.visibility_range_end = 900.0
		air.set_shader_parameter("smoke", how[4])
		if how.size() > 5:
			air.set_shader_parameter("above", how[5])
			air.set_shader_parameter("calm", how[6])
		if how.size() > 7:
			air.set_shader_parameter("disc", how[7])
		air.render_priority = -1
		_by_hour.append([air, 1.05 if spawn == &"verdant_gate" else 1.0, 0.10])
	for v: Array in VEILS.get(spawn, []):
		var on := it.origin - (gen.arrivals[spawn][0] as Vector3)
		on.y = 0.0
		on = on.normalized()
		var low := _gleam(it.origin + (on * float(v[0]) + on.cross(Vector3.UP) * float(v[1]) + Vector3.UP * float(v[2])) * size, size, v[4], 1.0)
		var sheet: MeshInstance3D = get_child(get_child_count() - 1)
		(sheet.mesh as QuadMesh).size = (v[3] as Vector2) * size * 2.0
		sheet.visibility_range_end = 900.0
		low.set_shader_parameter("smoke", v[5])
		low.render_priority = -1
		_by_hour.append([low, 0.85, 0.08])
	if spawn == &"ashen_verge":
		for p: Array in pieces:
			if p[0] == "wonder_dead_city":      # the fire that took the city is behind it still: its towers stand black before it
				var t: Transform3D = p[1]
				var away := (t.origin - (gen.arrivals[spawn][0] as Vector3)) * Vector3(1, 0, 1)
				var wide := t.basis.x.length()
				var fire := _gleam(t.origin + away.normalized() * wide * 0.5 + Vector3.UP * wide * 0.42, wide * 1.6, Color(1.0, 0.36, 0.10), 1.9)
				fire.render_priority = -1
				(get_child(get_child_count() - 1) as MeshInstance3D).visibility_range_end = 900.0
				_by_hour.append([fire, 0.95, 1.10])
		(load("res://art/materials/water_lake.tres") as ShaderMaterial).set_shader_parameter("burnt", Vector3(it.origin.x, it.origin.z, 520.0))
	if spawn == &"sunscar_mesa":
		for p: Array in pieces:
			if (p[0] as String).begins_with("wonder_onlooker"):
				_gleam((p[1] as Transform3D) * Vector3(0.32, 1.05, -0.35), 2.6, Color(1.0, 0.66, 0.26), 1.2)


## What lives in the other giants: [where (its own units, front -z), how wide, colour, strength, mist?], and lamps [where, reach, colour, by day].
const INNER := {
	"wonder_fen_toad": [[[Vector3(0.05, 0.10, -0.55), 0.55, Color(0.55, 0.90, 0.66), 0.12, true], [Vector3(0.1, 0.55, 1.9), 2.2, Color(0.95, 0.90, 0.68), 0.34, false]],
		[[Vector3(0.05, 0.12, -0.95), 1.0, Color(0.75, 1.0, 0.45), 1.2], [Vector3(1.0, 1.25, -2.1), 2.1, Color(1.0, 0.86, 0.60), 16.0]], Color(1.0, 0.84, 0.50), 34.0],
	"wonder_moss_troll": [[[Vector3(-0.568, 1.552, -0.100), 0.085, Color(0.72, 1.0, 0.30), 2.6, false], [Vector3(-0.492, 1.616, -0.290), 0.070, Color(0.72, 1.0, 0.30), 2.4, false], [Vector3(0.0, 0.35, 0.0), 1.4, Color(0.55, 0.75, 0.42), 0.09, true], [Vector3(-0.3, 1.2, 1.5), 1.6, Color(0.95, 0.92, 0.66), 0.22, false]],
		[[Vector3(-0.85, 1.35, -0.55), 1.1, Color(0.55, 0.95, 0.45), 3.5], [Vector3(0.1, 0.35, -0.7), 1.4, Color(0.30, 0.75, 0.55), 3.0]], Color(1.0, 0.80, 0.52), 24.0],
	"wonder_fire_horse": [[[Vector3(0.200, 1.150, -0.195), 0.028, Color(1.0, 0.66, 0.24), 3.4, false], [Vector3(-0.170, 1.309, -0.100), 0.038, Color(1.0, 0.62, 0.22), 3.0, false], [Vector3(0.364, 1.055, -0.17), 0.085, Color(1.0, 0.46, 0.14), 1.0, false], [Vector3(-0.35, 0.12, 0.15), 1.2, Color(1.0, 0.34, 0.08), 0.45, true]],
		[[Vector3(-0.3, 0.25, -0.7), 1.4, Color(1.0, 0.42, 0.12), 9.0], [Vector3(0.5, 0.45, -0.5), 1.3, Color(1.0, 0.42, 0.12), 7.0], [Vector3(-0.50, 1.55, -0.25), 0.9, Color(1.0, 0.5, 0.2), 5.0]], Color(1.0, 0.62, 0.34), 14.0],
	"wonder_sleeper": [[[Vector3(-0.268, 0.838, -0.060), 0.013, Color(0.55, 0.88, 1.0), 2.6, false], [Vector3(0.4, -0.35, -0.60), 0.7, Color(0.95, 0.92, 0.66), 0.14, true], [Vector3(-0.8, -0.35, -0.55), 0.7, Color(0.95, 0.92, 0.66), 0.14, true], [Vector3(-0.4, 0.5, 1.6), 2.0, Color(0.74, 0.84, 1.0), 0.40, false], [Vector3(0.7, 0.5, 1.7), 2.0, Color(0.74, 0.84, 1.0), 0.32, false]],
		[[Vector3(0.10, 0.45, -0.75), 1.1, Color(1.0, 0.84, 0.60), 2.5], [Vector3(-0.85, 0.75, -0.45), 0.8, Color(1.0, 0.86, 0.66), 9.0]], Color(1.0, 0.74, 0.46), 19.0],
	"wonder_sand_lion": [[[Vector3(-0.112, 0.893, -0.585), 0.036, Color(1.0, 0.52, 0.14), 6.0, false], [Vector3(-0.262, 0.887, -0.515), 0.036, Color(1.0, 0.52, 0.14), 6.0, false], [Vector3(0.0, 0.25, -1.0), 0.8, Color(1.0, 0.80, 0.60), 0.03, true]],
		[], Color(1.0, 0.80, 0.56), 15.0],
}

## The gate's own light falls past the traveller onto the ground before them, which mostly lies in the gate's shadow.
func _gate_light(gen: BeyondWorldGen, spawn: StringName) -> void:
	var out := Basis(Vector3.UP, float(gen.arrivals[spawn][1]))
	for l: Array in [[Vector3(-4.5, 5.0, -4.0), 21.0, 2.0], [Vector3(6.5, 4.5, -19.0), 17.0, 0.8]]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(0.80, 0.86, 1.0) if spawn == &"frostpeak_ledge" else Color(1.0, 0.86, 0.68)
		var at: Vector3 = _gate + out * (l[0] as Vector3)
		at.y = gen.height_at(at.x, at.z) + (l[0] as Vector3).y
		lamp.position = at
		lamp.omni_range = l[1]
		lamp.omni_attenuation = 0.9
		lamp.light_specular = 0.1
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 90.0
		lamp.distance_fade_length = 40.0
		add_child(lamp)
		var much := float(l[2]) * (2.2 if spawn == &"old_root_grove" else 1.7 if spawn == &"mirefen_shallows" else 1.0)      # (the crowns shut out the sky there)
		_by_hour.append([lamp, much, much * 0.8])


func _inner_light(what: String, it: Transform3D) -> void:
	if not INNER.has(what):
		return
	var size := it.basis.x.length()
	for g: Array in INNER[what][0]:
		_gleam(it * (g[0] as Vector3), size * float(g[1]), g[2], g[3], g[4])
	for l: Array in INNER[what][1]:
		var lamp := OmniLight3D.new()
		lamp.light_color = l[2]
		lamp.position = it * (l[0] as Vector3)
		lamp.omni_range = float(l[1]) * size
		lamp.omni_attenuation = 0.8
		lamp.light_specular = 0.08      # no white glare on the ice and the wet stones
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 300.0
		lamp.distance_fade_length = 80.0
		add_child(lamp)
		_by_hour.append([lamp, float(l[3]), float(l[3]) * 1.8])
	var low := SpotLight3D.new()      # the low sun rakes over the carving
	low.light_color = INNER[what][2]
	low.spot_range = size * 5.5
	low.spot_attenuation = 0.3
	low.spot_angle = 26.0
	low.spot_angle_attenuation = 1.4
	low.light_specular = 0.2
	low.distance_fade_enabled = true
	low.distance_fade_begin = 300.0
	add_child(low)
	if what == "wonder_sleeper":      # he kneels to one side
		low.look_at_from_position(it * Vector3(-1.9, 1.25, -1.7), it * Vector3(-0.35, 0.45, 0.0))
	else:
		low.look_at_from_position(it * Vector3(-2.4, 1.9, -2.2), it * Vector3(0, 0.8, 0))
	_by_hour.append([low, float(INNER[what][3]), 0.0])


## Those who came this far kept fires on the ice. The only warm light in this land.
func _last_fires(gen: BeyondWorldGen, spawn: StringName) -> void:
	var gate: Vector3 = gen.arrivals[spawn][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[spawn][1]))
	var fires: Array[Array] = []
	var logs: Array[Transform3D] = []
	for p: Vector2 in [Vector2(34.0, -9.0), Vector2(74.0, -15.0), Vector2(63.0, 15.0), Vector2(104.0, -24.0)]:
		var q := gate + face * Vector3(p.y, 0, -p.x)
		q.y = gen.drawn_height_at(q.x, q.z)
		if Trails.near_trail(q.x, q.z, 1.2):
			q += face * Vector3(signf(p.y) * 3.5, 0, 0)
			q.y = gen.drawn_height_at(q.x, q.z)
		for k in 3:
			fires.append([q + Vector3(cos(k * 2.1) * 0.28, 0.35, sin(k * 2.1) * 0.28), 1.9 - 0.35 * k, 0.9])
		for k in 7:      # a low heap, the fire above it
			logs.append(Transform3D(Basis(Vector3.UP, k * 0.9 + p.y) * Basis(Vector3.RIGHT, 1.42 + 0.10 * (k % 3)).scaled_local(Vector3(0.15, 1.5, 0.15)), q + Vector3.UP * (0.12 + 0.05 * k)))
		_gleam(q + Vector3.UP * 0.9, 5.0, Color(1.0, 0.52, 0.20), 0.42)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.56, 0.24)
		lamp.light_energy = 5.0
		lamp.omni_range = 13.0
		lamp.light_specular = 0.25
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 120.0
		lamp.distance_fade_length = 30.0
		lamp.position = q + Vector3.UP * 1.5
		add_child(lamp)
	_fires(fires, "LastFires", 4.0)
	var log_ := CylinderMesh.new()
	log_.top_radius = 0.7
	log_.bottom_radius = 1.0
	log_.height = 1.3
	log_.radial_segments = 8
	_lay(log_, logs, stone("ashen"), "LastLogs", 130.0)


## What still burns between the mammoth's ribs: a blue fire that gives no warmth. It lights the ice on every bone from within.
func _cold_heart(pieces: Array) -> void:
	if pieces.is_empty() or pieces[0][0] != "wonder_frost_mammoth":
		return
	const COLD := Color(0.36, 0.72, 1.0)
	var it: Transform3D = pieces[0][1]
	var size := it.basis.x.length()
	for q: Array in [[Vector3(0, 1.22, 0.05), 0.62, 1.9], [Vector3(0, 1.26, 0.05), 0.19, 3.2], [Vector3(-0.11, 1.70, -0.66), 0.045, 1.3], [Vector3(0.11, 1.70, -0.66), 0.045, 1.3], [Vector3(0, 0.10, 0.1), 0.9, 0.22]]:
		_gleam(it * (q[0] as Vector3), size * float(q[1]), COLD, q[2], (q[0] as Vector3).y < 0.5)
	_gleam(it * Vector3(0.1, 0.9, 1.5), size * 1.7, Color(0.40, 0.62, 1.0), 0.16)      # cold air behind the bones, so that every rib stands clear
	for l: Array in [[Vector3(0, 1.20, 0.05), 1.15, 75.0], [Vector3(0, 1.35, -0.45), 0.8, 26.0], [Vector3(0, 0.45, -0.1), 1.5, 62.0]]:
		var lamp := OmniLight3D.new()
		lamp.light_color = COLD
		lamp.position = it * (l[0] as Vector3)
		lamp.omni_range = float(l[1]) * size
		lamp.omni_attenuation = 0.8
		lamp.light_specular = 0.08      # no white glare on the ice and the wet stones
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 300.0
		lamp.distance_fade_length = 80.0
		add_child(lamp)
		_by_hour.append([lamp, float(l[2]), float(l[2]) * 2.0])
	var low := SpotLight3D.new()      # the low sun along its flank and tusks
	low.light_color = Color(0.86, 0.92, 1.0)
	low.spot_range = 260.0
	low.spot_attenuation = 0.3
	low.spot_angle = 24.0
	low.spot_angle_attenuation = 1.4
	low.light_specular = 0.3
	low.distance_fade_enabled = true
	low.distance_fade_begin = 300.0
	add_child(low)
	low.look_at_from_position(it * Vector3(2.2, 1.9, -1.9), it * Vector3(0, 1.2, -0.2))
	_by_hour.append([low, 22.0, 0.0])


## Lanterns climb to him, and between them an old stair, broken and grown over. Returns its stones.
func _climb(he: Transform3D) -> Array[Transform3D]:
	var lamps: Array[Transform3D] = []
	for q: Vector3 in [Vector3(0.973, -0.492, -0.868), Vector3(0.896, -0.439, -0.817), Vector3(0.699, -0.362, -0.765), Vector3(0.453, -0.299, -0.713), Vector3(0.270, -0.260, -0.662), Vector3(0.212, -0.221, -0.610),
			Vector3(0.242, -0.169, -0.558), Vector3(0.255, -0.119, -0.507), Vector3(0.160, -0.087, -0.455), Vector3(-0.051, -0.058, -0.403), Vector3(-0.294, -0.038, -0.352), Vector3(-0.460, -0.010, -0.300)]:
		lamps.append(Transform3D(Basis(Vector3.UP, q.x * 40.0).scaled_local(Vector3.ONE * 2.0), he * q))
		_gleam((lamps.back() as Transform3D) * Vector3(0.68, 2.36, 0), 5.0, Color(1.0, 0.62, 0.24), 0.6)
	var wrought := ShaderMaterial.new()
	wrought.shader = load("res://art/shaders/fen_hut.gdshader")
	_lay(load("res://models/beyond/fen_huts.res").get_meta("post")[0], lamps, wrought, "HisLamps", SEEN)
	var steps: Array[Transform3D] = []      # the old stair between them, broken and grown over
	for i in lamps.size() - 1:
		var a := lamps[i].origin
		var b := lamps[i + 1].origin
		var along := atan2(b.x - a.x, b.z - a.z)
		var n := maxi(int(a.distance_to(b) / 1.7), 1)
		for k in n:
			var f := fposmod((i * 7 + k) * 0.618, 1.0)
			if f < 0.14:
				continue
			steps.append(Transform3D(Basis.from_euler(Vector3(0.12 * (f - 0.5), along + 0.35 * (f - 0.5), 0.16 * (fposmod(f * 7.0, 1.0) - 0.5))).scaled_local(Vector3(3.2 + 1.0 * f, 1.3, 0.62)),
					a.lerp(b, float(k) / n) + Basis(Vector3.UP, along) * Vector3(-3.2, 0, 0) + Vector3.UP * 0.1))
	_lay(load(DIR % "wonder_curb"), steps, _material("wonder_grave", "verdant"), "HisStair", SEEN)
	return steps


## A spring rises in the hollow of the sleeper's waist and runs down over him, ledge by ledge.
func _spring(pieces: Array, gen: BeyondWorldGen) -> void:
	if pieces.is_empty() or pieces[0][0] != "wonder_sleeper":
		return
	var he: Transform3D = pieces[0][1]
	var size := he.basis.x.length()
	# The fires of his wake, all along the foot of his hill.
	var fires: Array[Array] = []
	var hearth: Array[Transform3D] = []
	var logs: Array[Transform3D] = []
	var gate: Vector3 = gen.arrivals[&"verdant_gate"][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[&"verdant_gate"][1]))
	for i in 14:
		var f := fposmod(i * 0.618, 1.0)
		var q := gate + face * Vector3(-52.0 + i * 8.6, 0, -(78.0 - 0.0045 * pow(i * 8.6 - 52.0, 2.0) + 7.0 * (f - 0.5)))
		q.y = gen.drawn_height_at(q.x, q.z)
		if Trails.near_trail(q.x, q.z, 1.5):
			continue
		for k in 3:
			fires.append([q + Vector3(cos(k * 2.1), 0, sin(k * 2.1)) * 0.5, 2.6 + 1.6 * f - 0.5 * k, 0.85 + 0.3 * f])
		_gleam(q + Vector3.UP * 1.4, 5.5, Color(1.0, 0.50, 0.18), 0.34)
		for k in 9:      # a ring of stones, and burnt logs across it
			var th := k * TAU / 9.0 + f
			hearth.append(Transform3D(Basis.from_euler(Vector3(th * 3.0, th * 5.0, th)).scaled_local(Vector3.ONE * (0.42 + 0.20 * fposmod(k * 0.618, 1.0))), q + Vector3(cos(th), 0.10, sin(th)) * 1.75))
		for k in 5:
			logs.append(Transform3D(Basis(Vector3.UP, k * 1.25 + f * 6.0) * Basis(Vector3.RIGHT, 1.12).scaled_local(Vector3(0.26, 2.3, 0.26)), q + Vector3.UP * 0.75))
	_fires(fires, "WakeFires", 5.0)
	_lay(load(DIR % "stone2"), hearth, stone("ashen"), "Hearths", 130.0)
	var log_ := CylinderMesh.new()
	log_.top_radius = 0.7
	log_.bottom_radius = 1.0
	log_.height = 1.3
	log_.radial_segments = 9
	_lay(log_, logs, stone("ashen"), "Logs", 130.0)
	# Oaks have grown up on him while he slept: beside them you see how large he is.
	var spots: Array[Vector3] = [Vector3(1.324, 0.124, 0.131), Vector3(-1.005, -0.366, -0.482), Vector3(1.148, 0.320, 0.157), Vector3(0.498, 0.363, 0.400), Vector3(1.338, 0.184, 0.350), Vector3(1.284, 0.228, 0.478), Vector3(0.377, 0.328, 0.448),
			Vector3(1.176, 0.212, 0.748), Vector3(1.135, 0.199, 0.862), Vector3(-0.937, 0.156, 0.744), Vector3(0.972, 0.338, 0.688), Vector3(-1.181, 0.079, 0.693), Vector3(1.067, -0.034, -0.376), Vector3(-0.233, 0.313, 0.544),
			Vector3(0.972, -0.263, -0.543), Vector3(0.972, 0.426, 0.371), Vector3(0.309, 0.281, 0.519), Vector3(1.176, 0.336, 0.359), Vector3(-0.978, 0.117, 0.821), Vector3(-1.276, -0.079, -0.039), Vector3(-0.422, 0.273, 0.477),
			Vector3(1.446, 0.053, 0.176), Vector3(-0.558, 0.260, 0.364), Vector3(0.146, 0.269, 0.427), Vector3(-1.289, -0.376, -0.347), Vector3(-1.316, 0.024, 0.409), Vector3(-1.235, -0.545, -0.448), Vector3(-1.357, -0.003, 0.279),
			Vector3(-0.964, 0.219, 0.424), Vector3(-1.032, 0.001, -0.184), Vector3(-1.452, -0.059, 0.673), Vector3(-1.099, 0.133, 0.610), Vector3(1.189, 0.018, -0.176), Vector3(1.257, 0.051, 0.040), Vector3(-1.181, 0.049, 0.780),
			Vector3(1.392, 0.029, 0.888), Vector3(-0.043, 0.298, 0.458), Vector3(-1.276, 0.043, 0.511), Vector3(0.851, 0.389, 0.476), Vector3(-1.181, 0.103, 0.577), Vector3(1.040, -0.178, -0.480), Vector3(0.810, 0.417, 0.304),
			Vector3(-0.030, 0.282, 0.364), Vector3(1.365, 0.149, 0.260), Vector3(-1.113, -0.362, -0.425), Vector3(-1.127, -0.086, -0.205), Vector3(0.742, 0.363, 0.519), Vector3(1.433, -0.258, -0.222), Vector3(-1.357, -0.280, -0.168),
			Vector3(0.959, 0.306, 0.775), Vector3(1.230, 0.224, 0.615), Vector3(0.999, 0.181, -0.109)]
	var wood := PlantField.new()
	wood.name = "OnHim"
	wood.ground = func(x: float, z: float) -> float:
		var near := INF
		var y := he.origin.y
		for q in spots:
			var w := he * q
			var d := Vector2(w.x - x, w.z - z).length_squared()
			if d < near:
				near = d
				y = w.y
		return y
	add_child(wood)
	var on: PackedVector3Array = (load(DIR % "wonder_sleeper") as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	await Pace.on_worker(func() -> void:      # each stands on what one sees of him there
		for i in spots.size():
			var best := 0.05
			var y := -9.0
			for j in range(i % 4, on.size(), 4):
				var p := on[j]
				var d := Vector2(p.x - spots[i].x, p.z - spots[i].z).length()
				if d < best:
					best = d
					y = p.y
			spots[i].y = y, "gate sight: where his oaks stand", false, get_instance_id())
	if not is_inside_tree():
		return
	for i in spots.size():
		if spots[i].y < -5.0:
			continue
		var tall := 0.40 + 0.75 * pow(fposmod(i * 0.618, 1.0), 1.6)
		if absf(spots[i].x) > 1.25:      # (there his hill falls away, and they stood on air)
			continue
		if absf(spots[i].x) > 0.90:      # a wood about his feet and his head, bare heath between
			tall = 0.75 + 0.75 * fposmod(i * 0.618, 1.0)
		elif spots[i].y < -0.05:
			continue
		wood.add("oak" if i % 3 else "pine", Transform3D(Basis(Vector3.UP, i * 2.4).scaled(Vector3.ONE * tall), he * spots[i] + Vector3.DOWN * 0.7), Color(0.36, 0.44, 0.14) if i % 3 else Color(0.20, 0.29, 0.15))
	await wood.finish()
	if not is_inside_tree():
		return
	# Broom, heath and fern in drifts all over his hill, each as tall as a traveller.
	var it: Transform3D = pieces[0][1]
	var grown: Array[Vector3] = []
	var turf: Array[Transform3D] = []
	var stones: Array[Mesh] = []
	var skin := (load(DIR % "wonder_sleeper") as Mesh).surface_get_arrays(0)      # (its shape to stand on lies up to two metres under what one sees)
	await Pace.on_worker(func() -> void:
		var hill := (load(DIR % "wonder_sleeper_shape") as ConcavePolygonShape3D).get_faces()
		var drift := FastNoiseLite.new()
		drift.frequency = 4.0
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var sum := PackedFloat64Array()      # as many to every square metre, wide faces or small
		var whole := 0.0
		for i in range(0, hill.size(), 3):
			whole += (hill[i + 1] - hill[i]).cross(hill[i + 2] - hill[i]).length()
			sum.append(whole)
		for k in 9000:
			var i := mini(sum.bsearch(rng.randf() * whole), sum.size() - 1) * 3
			var u := rng.randf()
			var w := rng.randf() * (1.0 - u)
			var spot := hill[i] + (hill[i + 1] - hill[i]) * u + (hill[i + 2] - hill[i]) * w
			var up := absf((hill[i + 1] - hill[i]).cross(hill[i + 2] - hill[i]).normalized().y)
			if up > 0.45 and grown.size() < 1500 and not (spot.y > 0.08 and absf(spot.x + 0.38) < 0.42 and absf(spot.z) < 0.26) and drift.get_noise_2d(spot.x, spot.z) > rng.randf_range(-0.25, 0.35):
				grown.append(spot)
		stones.append(BeyondRocks.boulder(5177, 1, null))
		var at: PackedVector3Array = skin[Mesh.ARRAY_VERTEX]
		var open_: PackedColorArray = skin[Mesh.ARRAY_COLOR]
		var turn: PackedInt32Array = skin[Mesh.ARRAY_INDEX]
		var mound := PackedInt32Array()      # the faces that are hill and not man, each as often as it is wide
		sum.clear()
		whole = 0.0
		for i in range(0, turn.size(), 3):
			if open_[turn[i]].r > 0.95 and open_[turn[i + 1]].r > 0.95 and open_[turn[i + 2]].r > 0.95 and at[turn[i]].z < 0.1:
				var flat := (at[turn[i + 1]] - at[turn[i]]).cross(at[turn[i + 2]] - at[turn[i]])
				if absf(flat.normalized().y) > 0.5:
					whole += flat.length()
					sum.append(whole)
					mound.append(i)
		for k in (20000 if not mound.is_empty() else 0):      # long grass on the slope before him
			var i := mound[mini(sum.bsearch(rng.randf() * whole), sum.size() - 1)]
			var u := rng.randf()
			var w := rng.randf() * (1.0 - u)
			var spot := at[turn[i]] + (at[turn[i + 1]] - at[turn[i]]) * u + (at[turn[i + 2]] - at[turn[i]]) * w
			var thick := drift.get_noise_2d(spot.x * 1.7 + 5.0, spot.z * 1.7)
			if thick < rng.randf_range(-0.65, 0.02):
				continue
			var q := it * spot
			var land := gen.drawn_height_at(q.x, q.z)
			if land > q.y:      # the vale's own ground has come up over his mound
				if spot.z < -0.72 or gen.normal_at(q.x, q.z).y < 0.5:
					continue
				q.y = land
			q.y -= 0.1
			var tall := rng.randf_range(1.5, 2.5) * (1.0 + 0.9 * thick)
			turf.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(tall * 1.6, tall, tall * 1.6)), q)), "gate sight: his meadow", false, get_instance_id())
	if not is_inside_tree():
		return
	var green := ShaderMaterial.new()
	green.shader = preload("res://art/shaders/glass_grass.gdshader")
	green.set_shader_parameter("foot", Color(0.46, 0.45, 0.22))      # (as light as the hill itself, or it lies on him like ticks of a brush)
	green.set_shader_parameter("tip", Color(0.82, 0.76, 0.42))
	var fallen: Array[Transform3D] = []
	var graves: Array[Transform3D] = []
	for i in range(0, turf.size(), 31):
		var f := fposmod(i * 0.618, 1.0)
		var b := Basis(Vector3.UP, i * 2.4)
		if i % 2:
			fallen.append(Transform3D((b * Basis(Vector3.RIGHT, f - 0.5)).scaled_local(Vector3.ONE * (0.8 + 3.4 * f * f)), turf[i].origin - Vector3.UP * (0.3 + 1.5 * f * f)))
		elif graves.size() < 90:      # those who came to watch over him lie at his side
			graves.append(Transform3D((it.basis.orthonormalized() * Basis.from_euler(Vector3(0.16 * (f - 0.5), 0.6 * (f - 0.5), 0.3 * (f - 0.5)))).scaled_local(Vector3.ONE * (1.5 + 1.3 * f)), turf[i].origin - Vector3.UP * 0.3))
	_lay(stones[0], fallen, _material("wonder_grave", "verdant"), "HisStones", SEEN)
	_lay(load(DIR % "wonder_grave"), graves, _material("wonder_grave", "verdant"), "HisGraves", SEEN)
	_lay(_tuft(6, 0.055), turf, green, "HisGrass", 330.0)
	for p: Array in pieces:      # the abbey stands on his hill, not in it
		if p[0] != "wonder_abbey":
			continue
		var it: Transform3D = p[1]
		var floor_ := INF
		for end: float in [-2.6, -1.2, 0.0, 1.2, 2.6]:
			var w := it * Vector3(end, 0, 0)
			var near := INF
			var y := w.y
			for t in turf:
				var d := Vector2(t.origin.x - w.x, t.origin.z - w.z).length_squared()
				if d < near:
					near = d
					y = t.origin.y
			floor_ = minf(floor_, maxf(y, gen.drawn_height_at(w.x, w.z)) if near < 60.0 else gen.drawn_height_at(w.x, w.z))
		it.origin.y = floor_ + 0.25 * it.basis.y.length()
		p[1] = it
	(get_child(get_child_count() - 1) as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# His company fell round him: their swords still stand where they drove them in, and their colours still fly.
	var swords: Array[Transform3D] = []
	var poles: Array[Transform3D] = []
	var colours := Flags.new()
	var wind := Vector3(0.86, 0.10, 0.30).rotated(Vector3.UP, float(gen.arrivals[&"verdant_gate"][1]))
	var lamps_ := _climb(he)
	var by_stair := func(at: Vector3, far: float) -> bool:
		for l: Transform3D in lamps_:
			if Vector2(l.origin.x - at.x, l.origin.z - at.z).length() < far:
				return true
		return false
	for i in range(13, turf.size(), 11):      # thickest along the stair that climbs to him, a few strayed
		var at := turf[i].origin
		var f := fposmod(i * 0.618, 1.0)
		if i % 9 > 0 and (not by_stair.call(at, 15.0) or by_stair.call(at, 3.4)):
			continue
		if swords.size() < 190:
			swords.append(Transform3D((Basis(Vector3.UP, i * 2.4) * Basis.from_euler(Vector3(0.5 * (f - 0.5), 0, 0.42 * (fposmod(f * 7.3, 1.0) - 0.5)))).scaled_local(Vector3.ONE * (1.7 + 1.1 * f)), at - Vector3.UP * 0.9))
	for i in range(0, lamps_.size(), 4):      # and all the way up it stand the blades of those who were more than men, now on this side, now on that
		var l := lamps_[i]
		var f := fposmod(i * 0.618, 1.0)
		var g := fposmod(i * 0.618 * 1.7 + 0.37, 1.0)
		var big := 4.4 + 6.6 * f * f
		if g > 0.84:      # (now and then one has fallen and is gone)
			continue
		var at := l.origin + l.basis.x.normalized() * ((3.4 + 3.6 * g) * (1.0 if i % 8 else -1.0)) + l.basis.z.normalized() * 2.4 * (g - 0.5)
		var near := 9.0e9      # (the hill falls away beside the stair: each stands in the ground where it is, or its point showed)
		for k in range(i % 3, turf.size(), 3):
			var q := turf[k].origin
			var far := (q.x - at.x) * (q.x - at.x) + (q.z - at.z) * (q.z - at.z)
			if far < near:
				near = far
				at.y = q.y
		swords.append(Transform3D((Basis(Vector3.UP, i * 0.9) * Basis.from_euler(Vector3(0.44 * (f - 0.5), 0, 0.70 * (fposmod(f * 7.3, 1.0) - 0.5)))).scaled_local(Vector3((0.82 + 0.5 * g) * big, big, big)), at - Vector3.UP * big * (0.46 + 0.24 * g)))
	for i in range(40, turf.size(), 37):
		var at := turf[i].origin
		if i % 6 > 0 and (not by_stair.call(at, 11.0) or by_stair.call(at, 4.0)):
			continue
		var near := false
		for o in poles:
			near = near or Vector2(o.origin.x - at.x, o.origin.z - at.z).length() < 13.0
		if near or poles.size() >= 24:
			continue
		var f := fposmod(i * 0.618, 1.0)
		var tall := 11.0 + 8.0 * f
		var lean := Basis.from_euler(Vector3(0.22 * (f - 0.5), 0, 0.30 * (fposmod(f * 5.7, 1.0) - 0.5)))
		poles.append(Transform3D(lean.scaled_local(Vector3(0.14, tall, 0.14)), at + lean.y * (tall * 0.5 - 0.6)))
		colours.streamer(at + lean.y * (tall - 2.0), wind, 6.5 + 3.0 * f, 2.3, Color(0.135, 0.009, 0.010) if poles.size() % 4 else Color(0.30, 0.22, 0.10), true)
	var ribs: Array[Transform3D] = []      # the hill's own rock breaks out of the turf, and the blades of giants stand by it
	for i in range(5, turf.size(), 17):
		var at := turf[i].origin
		var near := Vector2(at.x - (it * Vector3(-0.38, 0, 0)).x, at.z - (it * Vector3(-0.38, 0, 0)).z).length() < 48.0      # (not before his feet)
		for o in ribs:
			near = near or Vector2(o.origin.x - at.x, o.origin.z - at.z).length() < 27.0
		if near or Trails.near_trail(at.x, at.z, 11.0):
			continue
		var here := Basis(Vector3.UP, float(gen.arrivals[&"verdant_gate"][1])).inverse() * (at - (gen.arrivals[&"verdant_gate"][0] as Vector3))
		near = near or (absf(here.x) < 66.0 and absf(here.z + 78.0 - 0.0045 * here.x * here.x) < 19.0)      # the fires of his wake burn there (`_spring`)
		for l: Transform3D in lamps_:
			near = near or Vector2(l.origin.x - at.x, l.origin.z - at.z).length() < 13.0
		if near:
			continue
		var f := fposmod(i * 0.618, 1.0)
		var big := 4.5 + 5.0 * f
		ribs.append(Transform3D((Basis(Vector3.UP, i * 2.4) * Basis.from_euler(Vector3(0.24 * (f - 0.5), 0, 0.3 * (fposmod(f * 3.7, 1.0) - 0.5)))).scaled_local(Vector3(1.5, 0.85, 1.0) * big), at - Vector3.UP * big * 0.30))
		if ribs.size() % 3 == 1:
			swords.append(Transform3D((Basis(Vector3.UP, i * 1.7) * Basis.from_euler(Vector3(0.34 * (f - 0.5), 0, 0.5 * (fposmod(f * 7.3, 1.0) - 0.5)))).scaled_local(Vector3.ONE * (5.0 + 2.5 * f)), at + Vector3(big * 0.9, -2.2, 0)))
		if ribs.size() >= 15:
			break
	var bare: ShaderMaterial = _material("wonder_crag", "verdant").duplicate()
	bare.set_shader_parameter("buried", 0.0)      # (that is measured from the node, which lies far above or below a strewn rock)
	_lay(load(DIR % "wonder_crag"), ribs, bare, "HisRock", SEEN)
	var rock := StaticBody3D.new()
	rock.name = "HisRockBody"
	rock.set_meta("surface", "stone")
	var hull := (load(DIR % "wonder_crag_shape") as ConcavePolygonShape3D).get_faces()
	for t in ribs:
		var cs := CollisionShape3D.new()
		var shape := ConcavePolygonShape3D.new()
		shape.set_faces(Transform3D(t.basis, Vector3.ZERO) * hull)
		cs.shape = shape
		cs.position = t.origin
		rock.add_child(cs)
	var blade: AABB = (load(DIR % "giant_sword") as Mesh).get_aabb()
	for t in swords:
		var big := t.basis.y.length()
		if big < 4.0:
			continue
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(blade.size.x * 0.34, blade.size.y, blade.size.z) * big
		cs.shape = box
		cs.transform = Transform3D(t.basis.orthonormalized(), t * blade.get_center())
		rock.add_child(cs)
	add_child(rock)
	_lay(load(DIR % "giant_sword"), swords, _nail(), "Swords", 380.0)
	var pole := CylinderMesh.new()
	pole.top_radius = 0.7
	pole.bottom_radius = 1.0
	pole.height = 1.0
	pole.radial_segments = 7
	pole.rings = 0
	_lay(pole, poles, stone("ashen"), "Poles", SEEN)
	colours.commit(self, SEEN)
	# The sword he knelt down over, his hands still closed on its hilt.
	var sword: Array[Transform3D] = [it * Transform3D(Basis(Vector3.UP, -0.911).scaled(Vector3.ONE * 0.215), Vector3(-0.222, 0.018, -0.092))]
	_lay(load(DIR % "giant_sword"), sword, _nail(), "HisSword", SEEN)
	# One shaft of sun comes through the storm, onto him.
	_gleam(it * Vector3(-0.22, 0.62, 0.30), 60.0, Color(1.0, 0.80, 0.50), 0.26)
	((get_child(get_child_count() - 1) as MeshInstance3D).mesh as QuadMesh).size = Vector2(46.0, 190.0)
	var heath := PlantField.new()
	heath.name = "OnHisHill"
	heath.ground = func(_x: float, _z: float) -> float: return it.origin.y
	add_child(heath)
	for i in grown.size():
		var f := fposmod(i * 0.618, 1.0)
		var kind: String = ["shrub", "heather", "fern", "flower_shrub", "shrub"][int(fposmod(grown[i].x * 2.3 + grown[i].z * 3.1 + f * 0.9, 1.0) * 5.0)]
		heath.add(kind, Transform3D(Basis(Vector3.UP, i * 2.4).scaled(Vector3.ONE * (1.1 + 1.7 * f * f)), it * grown[i] + Vector3.DOWN * 0.3), {"shrub": Color(0.24, 0.34, 0.10), "fern": Color(0.30, 0.42, 0.13)}.get(kind, Color(0.27, 0.34, 0.14)))
	await heath.finish()


## Black iron, eaten by rust, green at the foot.
static func _nail() -> ShaderMaterial:
	if not _stones.has("nail"):
		var old: ShaderMaterial = Monuments.iron_material().duplicate()
		for k: Array in [["base", Color(0.23, 0.25, 0.29)], ["band", Color(0.125, 0.105, 0.095)], ["metal", 0.8], ["taper", 1.0], ["dust", Color(0.13, 0.19, 0.06)], ["dust_amount", 0.8], ["weathered", 1.0]]:
			old.set_shader_parameter(k[0], k[1])
		_stones["nail"] = old
	return _stones["nail"]


## Saplings have rooted on the troll's back and on the arm it feels its way with: it has not moved for a long time. Nor has the knight.
func _overgrow(pieces: Array) -> void:
	if pieces.is_empty() or not pieces[0][0] in ["wonder_moss_troll", "wonder_sleeper"]:
		return
	var it: Transform3D = pieces[0][1]
	var wood := PlantField.new()
	wood.name = "OnIt"
	var spots: Array[Vector3] = [Vector3(0.638, 1.923, -0.149), Vector3(0.548, 1.838, -0.139), Vector3(0.816, 1.835, -0.045), Vector3(0.758, 1.828, -0.160), Vector3(0.376, 1.798, -0.220), Vector3(1.293, 1.792, -0.019), Vector3(0.962, 1.799, -0.004), Vector3(0.169, 1.779, -0.116), Vector3(1.234, 1.783, -0.088), Vector3(0.195, 1.764, -0.027), Vector3(0.381, 1.764, -0.120), Vector3(0.161, 1.749, 0.092), Vector3(1.083, 1.765, 0.044), Vector3(0.316, 1.732, -0.023), Vector3(0.082, 1.733, -0.208), Vector3(0.054, 1.744, 0.224), Vector3(-0.289, 1.793, -0.042), Vector3(-0.331, 1.782, -0.100)]
	var knight: bool = pieces[0][0] == "wonder_sleeper"
	if knight:      # shoulders, back, elbow, knee, his skirts and heel
		spots = [Vector3(-0.432, 0.757, 0.031), Vector3(-0.351, 0.747, 0.078), Vector3(-0.295, 0.738, 0.141), Vector3(-0.261, 0.612, 0.072), Vector3(-0.511, 0.571, -0.158), Vector3(-0.519, 0.537, 0.037), Vector3(-0.226, 0.561, -0.125), Vector3(-0.397, 0.484, -0.022), Vector3(-0.176, 0.365, -0.101), Vector3(-0.388, 0.295, -0.014), Vector3(-0.673, 0.237, 0.165), Vector3(-0.496, 0.218, 0.051)]
	wood.ground = func(x: float, z: float) -> float:
		var near := INF
		var y := it.origin.y
		for q in spots:
			var w := it * q
			var d := Vector2(w.x - x, w.z - z).length_squared()
			if d < near:
				near = d
				y = w.y
		return y
	add_child(wood)
	for i in spots.size():
		var tall := 0.20 + 0.26 * pow(fposmod(i * 0.618, 1.0), 1.5)
		if knight:
			tall *= 2.8
		wood.add("pine" if i % 4 == 1 else "oak", Transform3D(Basis(Vector3.UP, i * 2.4).scaled(Vector3.ONE * tall), it * spots[i] + Vector3.DOWN * 0.5), Color(0.20, 0.29, 0.15) if i % 4 == 1 else Color(0.15, 0.21, 0.07) if knight else Color(0.27, 0.38, 0.12))
	await wood.finish()
	if not is_inside_tree():
		return
	# Boughs have grown out of its skull like antlers.
	var crown := PlantField.new()
	crown.name = "Antlers"
	add_child(crown)
	for t: Array in [[Vector3(-0.500, 1.91, 0.118), Vector3(-0.25, 1.0, 0.85), 1.05], [Vector3(-0.408, 1.89, -0.384), Vector3(-0.05, 1.0, -0.95), 1.15], [Vector3(-0.292, 1.81, -0.125), Vector3(0.55, 1.0, -0.15), 0.75],
			[Vector3(-0.486, 1.80, -0.144), Vector3(-0.65, 1.0, -0.20), 0.8], [Vector3(-0.283, 1.74, 0.015), Vector3(0.75, 1.0, 0.45), 0.6], [Vector3(-0.45, 1.86, 0.06), Vector3(-0.9, 0.8, 0.9), 0.7], [Vector3(-0.415, 1.82, -0.30), Vector3(-0.7, 0.8, -1.0), 0.75]]:
		var out := (it.basis.orthonormalized() * (t[1] as Vector3)).normalized()
		crown.add("mossy", Transform3D((Basis(Quaternion(Vector3.UP, out)) * Basis(Vector3.UP, float(t[2]) * 9.0)).scaled(Vector3.ONE * float(t[2])), it * (t[0] as Vector3) - out * 1.3), Color(0.25, 0.30, 0.12))
	await crown.finish()


## The toad's eyes [middle, which way out of the head, radius, in its own space: fitted to the scan's own]. They turn to whoever is there.
const TOAD_EYES: Array = [[Vector3(0.187, 0.781, -0.764), Vector3(0.56, -0.10, -0.79), 0.0415], [Vector3(-0.143, 0.793, -0.763), Vector3(-0.71, -0.03, -0.70), 0.0405]]
var _eyes: Array[Array] = []      # [MeshInstance3D, its material, where it looks now]
var _blink := 0.0


func _wake(pieces: Array) -> void:
	if pieces.is_empty() or pieces[0][0] != "wonder_fen_toad":
		return
	var it: Transform3D = pieces[0][1]
	for q: Array in TOAD_EYES:
		var ball := SphereMesh.new()
		ball.radius = q[2]
		ball.height = ball.radius * 2.0
		ball.radial_segments = 64
		ball.rings = 48
		var m := ShaderMaterial.new()
		m.shader = preload("res://art/shaders/great_toad_eye.gdshader")
		var eye := MeshInstance3D.new()
		eye.name = "Eye"
		eye.mesh = ball
		eye.material_override = m
		eye.transform = it * Transform3D(Basis.looking_at(q[1], Vector3.UP), q[0])
		eye.visibility_range_end = SEEN
		add_child(eye, true)
		_eyes.append([eye, m, Vector2.ZERO])


## It follows you with its eyes, slowly, and now and then it blinks; by night its pupils open.
func _stare(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or cam.global_position.distance_to((_eyes[0][0] as Node3D).global_position) > 420.0:
		return
	_blink = fposmod(_blink + delta, 9.5)
	var shut := smoothstep(0.0, 0.34, _blink) * (1.0 - smoothstep(0.55, 1.15, _blink))
	for e: Array in _eyes:
		var eye: MeshInstance3D = e[0]
		var to := (eye.global_basis.orthonormalized().inverse() * (cam.global_position - eye.global_position)).normalized()
		var want := Vector2(to.x, to.y)
		if to.z > 0.0:      # behind it: as far round as the eye goes
			want = want.normalized()
		want = want.limit_length(0.46)
		e[2] = (e[2] as Vector2).lerp(want, 1.0 - exp(-delta * 1.7))
		var m: ShaderMaterial = e[1]
		m.set_shader_parameter("look", e[2])
		m.set_shader_parameter("shut", lerpf(0.20, 1.0, shut))      # the lower lid always covers the foot of the ball
		m.set_shader_parameter("wide", lerpf(0.25, 1.0, WorldTime.night_amount(WorldTime.hour())))


## Where the fen folk's huts stand on the toad, in its own space (measured on the sculpt: where its back is broad and level).
const ON_THE_TOAD: Array[Vector3] = [Vector3(-0.170, 0.968, -0.170), Vector3(0.170, 0.968, -0.240), Vector3(0.000, 0.966, -0.340), Vector3(0.010, 0.990, -0.130), Vector3(0.210, 0.963, -0.050), Vector3(-0.200, 0.951, 0.020), Vector3(0.080, 0.956, 0.100), Vector3(-0.100, 0.912, 0.200), Vector3(0.200, 0.904, 0.200), Vector3(-0.120, 0.905, -0.420)]


## The marsh people took it for an island and built on it. They still live there: crooked huts on stilts, a light in
## every window, lanterns on poles along the path up its back.
func _village(pieces: Array, gen: BeyondWorldGen, spawn: StringName) -> void:
	if pieces.is_empty() or pieces[0][0] != "wonder_fen_toad":
		return
	var it: Transform3D = pieces[0][1]
	var built: Resource = load("res://models/beyond/fen_huts.res")      # tools/sculpt/fen_huts.py: [mesh, lamps, how bright, mouth of the chimney]
	var kinds := ["fisher", "eeler", "tower", "netmaker"]
	var stand := {"fisher": [], "eeler": [], "tower": [], "netmaker": [], "post": []}
	var gate: Vector3 = gen.arrivals[spawn][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[spawn][1]))
	var feet: Array[Vector3] = []
	for h: Vector3 in ON_THE_TOAD:
		feet.append(it * h)
	# Their kin live on the hill beside it, in sight of it: a stair of lit windows up to the crest [degrees from straight ahead, metres].
	for q: Vector2 in [Vector2(-47, 62), Vector2(-54, 74), Vector2(-45, 84), Vector2(-60, 92), Vector2(-50, 98), Vector2(-42, 108), Vector2(-56, 114), Vector2(-47, 122), Vector2(-39, 130), Vector2(-52, 138)]:
		var spot := gate + face * (Vector3(sin(deg_to_rad(q.x)), 0, -cos(deg_to_rad(q.x))) * q.y + Vector3(0, 0, -9))
		spot.y = gen.height_at(spot.x, spot.z)
		if spot.y > 0.3 and not Trails.near_trail(spot.x, spot.z, 5.0):
			feet.append(spot)
	for i in feet.size():
		var f := fposmod(i * 0.618, 1.0)
		var on_back := i < ON_THE_TOAD.size()
		var turn := atan2(gate.x - feet[i].x, gate.z - feet[i].z) + (f - 0.5) * (1.9 if on_back else 1.3)
		var size := lerpf(0.85, 1.10, fposmod(f * 5.3, 1.0)) * (1.75 if on_back else 1.15)
		var at := Transform3D(Basis(Vector3.UP, turn) * Basis(Vector3.BACK, (f - 0.5) * 0.10) * Basis(Vector3.RIGHT, (fposmod(f * 3.3, 1.0) - 0.5) * 0.08), feet[i] + Vector3.UP * (1.7 if on_back else 1.9) * size)
		at.basis = at.basis.scaled_local(Vector3(1, lerpf(0.94, 1.08, fposmod(f * 7.1, 1.0)), 1) * size)
		(stand[kinds[(i * 3 + i / 4) % 4]] as Array).append(at)
		if not on_back:      # one can walk up to these
			var room := BoxMesh.new()
			room.size = Vector3(3.6, 4.6, 3.4)
			for q in room.get_faces():
				_solid.append(at * (q + Vector3.UP * 0.4))
		if i % 2 == 0 or i == 1:      # a lantern by the path
			var next := i + 1 if i + 1 < feet.size() and i + 1 != ON_THE_TOAD.size() else i - 1
			var foot := feet[i].lerp(feet[next], 0.45)
			if not on_back:
				foot.y = gen.height_at(foot.x, foot.z)
			(stand.post as Array).append(Transform3D((Basis(Vector3.UP, f * TAU) * Basis(Vector3.BACK, 0.16 * (f - 0.5))).scaled_local(Vector3.ONE * (1.6 if on_back else 1.15)), foot))
	var hide := ShaderMaterial.new()
	hide.shader = load("res://art/shaders/fen_hut.gdshader")
	var thin: ShaderMaterial
	for key: String in stand:
		var of: Array = built.get_meta(key)
		var here: Array = stand[key]
		_lay(of[0], here, hide, "Huts_" + key, SEEN)
		for at: Transform3D in here:
			for k in (of[1] as PackedVector3Array).size():
				if key == "post" or k % 2 == 0:      # a little haze of light about a lantern, and about every other window
					_gleam(at * of[1][k], 4.2 if of[2][k] > 0.9 else 2.6, Color(1.0, 0.58, 0.24), 0.34 * float(of[2][k]))
			if of[3] != Vector3.INF:
				var smoke := TownFx.smoke(at * of[3])
				smoke.scale = Vector3(2.4, 1.25, 2.4)
				if thin == null:
					thin = (smoke.mesh.surface_get_material(0) as ShaderMaterial).duplicate()
					for k: Array in [["thick", 0.26], ["full", 0.10], ["color", Color(0.58, 0.60, 0.58)], ["by_night", Color(0.16, 0.19, 0.24)]]:
						thin.set_shader_parameter(k[0], k[1])
				smoke.material_override = thin
				add_child(smoke, true)
	# From roof to roof hang strings of little lanterns, and on the toad's back one goes from hut to hut over planks on ropes.
	var cords: Array[Transform3D] = []
	var lit: Array[Transform3D] = []
	var planks: Array[Transform3D] = []
	var pairs: Array[Vector2i] = []
	for i in feet.size() - 1:
		if i + 1 != ON_THE_TOAD.size():
			pairs.append(Vector2i(i, i + 1))
	var over_there: Array[Array] = []      # and two long ones cross from its back to the kin on the hill
	for i in ON_THE_TOAD.size():
		for k in range(ON_THE_TOAD.size(), feet.size()):
			over_there.append([feet[i].distance_to(feet[k]), Vector2i(i, k)])
	over_there.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	var long_: Array[Vector2i] = []
	for o: Array in over_there:
		if long_.size() < 2 and (long_.is_empty() or (long_[0].x != o[1].x and long_[0].y != o[1].y)):
			long_.append(o[1])
	for pair in pairs + long_:
		var i := pair.x
		var a_ := feet[pair.x]
		var b_ := feet[pair.y]
		var far_ := a_.distance_to(b_)
		var on_back := i < ON_THE_TOAD.size() and pair.y < ON_THE_TOAD.size()
		if far_ < 4.0 or (far_ > 48.0 and not pair in long_):
			continue
		var ropes: Array = [[8.2 if on_back else 7.0 if pair in long_ else 5.6, 0.10, 0.0]]
		if on_back:
			ropes.append_array([[3.1, 0.07, -0.7], [3.1, 0.07, 0.7], [4.2, 0.07, -0.8], [4.2, 0.07, 0.8]])
		var over := (b_ - a_).cross(Vector3.UP).normalized()
		for r: Array in ropes:
			var was := Vector3.INF
			var parts := int(far_ / 1.6) + 4
			for k in parts + 1:
				var f := float(k) / parts
				var q := a_.lerp(b_, f) + Vector3.UP * (float(r[0]) - far_ * float(r[1]) * 4.0 * f * (1.0 - f)) + over * float(r[2])
				if was != Vector3.INF:
					cords.append(Transform3D(Basis.looking_at(q - was, Vector3.UP).scaled_local(Vector3(0.07, 0.07, q.distance_to(was) + 0.04)), (q + was) * 0.5))
				was = q
				if r == ropes[0] and k % 2 == 1:
					lit.append(Transform3D(Basis.from_scale(Vector3(0.38, 0.50, 0.38) * (1.5 if i < ON_THE_TOAD.size() else 1.0)), q + Vector3.DOWN * 0.34))
		if not pair in long_:
			_gleam(a_.lerp(b_, 0.5) + Vector3.UP * (5.5 if on_back else 4.4), minf(far_ * 0.55, 20.0), Color(1.0, 0.60, 0.26), 0.20)
		if on_back:
			var many := int(far_ / 0.62)
			for k in many + 1:
				var f := float(k) / many
				if fposmod(k * 0.618 + i * 0.3, 1.0) < 0.10:
					continue      # a plank is missing here and there
				var q := a_.lerp(b_, f) + Vector3.UP * (3.06 - far_ * 0.07 * 4.0 * f * (1.0 - f))
				planks.append(Transform3D((Basis.looking_at((b_ - a_) * Vector3(1, 0, 1), Vector3.UP) * Basis(Vector3.BACK, 0.10 * sin(k * 2.3))).scaled_local(Vector3(1.55, 0.09, 0.42)), q))
	var block := BoxMesh.new()
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 8
	ball.rings = 4
	var wax := StandardMaterial3D.new()
	wax.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wax.albedo_color = Color(2.6, 1.35, 0.46)
	var old := ShaderMaterial.new()
	old.shader = load("res://art/shaders/old_board.gdshader")
	_lay(block, cords, old, "HutRopes", 260.0)
	_lay(block, planks, old, "HutBridges", 320.0)
	_lay(ball, lit, wax, "HutLights", 420.0)


## The marsh people's causeway: boards from the gate's step over the black bank and out into the shallows, a lantern beside it every few steps.
func _boards(pieces: Array, gen: BeyondWorldGen, spawn: StringName) -> void:
	var ends := way_ends(pieces, gen, spawn)
	if ends.is_empty():
		return
	var line := way_line(ends[0], ends[1], ends[2], hash(spawn) % 7)
	var gap: float = float(ends[2]) / 15.0
	var boards: Array[Transform3D] = []
	var poles: Array[Transform3D] = []
	var lit: Array[Transform3D] = []
	var cube := BoxMesh.new()
	var faces := cube.get_faces()
	var was := INF
	var k := 0
	var d := 11.0      # open water before it, in which the toad stands
	while d < 52.0:
		k += 1
		var at := line[int(d / gap)].lerp(line[int(d / gap) + 1], fposmod(d / gap, 1.0))
		var on := (line[int(d / gap) + 1] - line[int(d / gap)]).normalized()
		var side := Vector2(-on.y, on.x)
		var high := 0.16      # above the water
		for q: Vector2 in [Vector2.ZERO, side * 1.1, side * -1.1, on * 0.6, on * -0.6]:
			high = maxf(high, gen.drawn_height_at(at.x + q.x, at.y + q.y) + 0.10)
		was = high if was == INF else maxf(lerpf(was, high, 0.35), high)
		var f := fposmod(k * 0.618, 1.0)
		var turn := Basis(Vector3.UP, atan2(on.x, on.y))
		if f > 0.05:
			var b := Transform3D((turn * Basis.from_euler(Vector3(0.05 * sin(k * 1.9), 0.09 * sin(k * 2.7), 0.035 * sin(k * 3.3)))).scaled_local(Vector3(2.5 + 0.5 * f, 0.09, 0.40)),
					Vector3(at.x + side.x * 0.16 * sin(k * 5.1), was, at.y + side.y * 0.16 * sin(k * 5.1)))
			boards.append(b)
			_solid.append_array(b * faces)
		if k % 9 == 1:
			for s in 2:      # the piles it stands on; here and there a lantern hangs beside it
				var o := side * (1.0 if s else -1.0) * 1.42
				var tall := 0.25 + 0.45 * fposmod(f * 3.7 + s * 0.4, 1.0)
				var tilt := Basis.from_euler(Vector3(0.10 * sin(k + s * 2.0), 0, 0.12 * sin(k * 1.7 + s)))
				poles.append(Transform3D(tilt.scaled_local(Vector3(0.17, tall + 1.6, 0.17)), Vector3(at.x + o.x, was + (tall - 1.6) * 0.5, at.y + o.y)))
				if s == 1 and k > 12:      # all on the right: on the left one stood in front of whoever walks there
					lit.append(Transform3D(tilt * Basis(Vector3.UP, f * TAU), Vector3(at.x + o.x * 1.25, was - 0.1, at.y + o.y * 1.25)))
		d += 0.46
	var old := ShaderMaterial.new()
	old.shader = load("res://art/shaders/old_board.gdshader")
	var hide := ShaderMaterial.new()
	hide.shader = load("res://art/shaders/fen_hut.gdshader")
	var post: Array = load("res://models/beyond/fen_huts.res").get_meta("post")
	_lay(cube, boards, old, "Boards", 220.0)
	_lay(cube, poles, old, "BoardPoles", 220.0)
	_lay(post[0], lit, hide, "BoardLanterns", 300.0)
	for t in lit:
		_gleam(t * (post[1] as PackedVector3Array)[0], 2.4, Color(1.0, 0.60, 0.26), 0.26)


## The road that led to the lion: two rows of columns, half of them down, the sand halfway up those that stand.
func _colonnade(pieces: Array, gen: BeyondWorldGen, spawn: StringName) -> void:
	var ends := way_ends(pieces, gen, spawn)
	if ends.is_empty():
		return
	var line := way_line(ends[0], ends[1], ends[2], hash(spawn) % 7)
	var stand: Array[Transform3D] = []
	var lie: Array[Transform3D] = []
	var fires: Array[Array] = []
	var body := StaticBody3D.new()
	body.name = "ColumnBody"
	body.set_meta("surface", "stone")
	var run: float = ends[2]
	var i := 0
	var d := 15.0
	while d < run - 6.0:
		var t := d / run * (line.size() - 1)
		var a := line[int(t)]
		var b := line[mini(int(t) + 1, line.size() - 1)]
		var on := (line[line.size() - 1] - line[0]).normalized()
		for side: float in [-1.0, 1.0]:
			i += 1
			var f := fposmod(i * 0.618, 1.0)
			var q := a.lerp(b, fposmod(t, 1.0)) + Vector2(-on.y, on.x) * side * (9.5 + 1.2 * f) + on * (f - 0.5) * 3.0
			if Trails.near_trail(q.x, q.y, 3.5):
				continue
			var size := 2.9 + 1.1 * f
			var at := Vector3(q.x, gen.drawn_height_at(q.x, q.y), q.y)
			var cs := CollisionShape3D.new()
			if i % 3 == 1 and d > 20.0:
				lie.append(Transform3D((Basis(Vector3.UP, f * TAU) * Basis(Vector3.RIGHT, 0.06)).scaled_local(Vector3.ONE * size), at - Vector3.UP * size * 0.06))
				var box := BoxShape3D.new()
				box.size = Vector3(size * 2.3, size * 0.8, size * 0.5)
				cs.shape = box
				cs.transform = Transform3D(Basis(Vector3.UP, f * TAU), at)
			else:
				var deep := size * maxf(lerpf(0.05, 0.75, fposmod(f * 3.3, 1.0)), 0.85 if d < 26.0 else 0.0)      # (the nearest two are low, or they stand as tall as the lion)
				stand.append(Transform3D((Basis.from_euler(Vector3(0.13 * sin(i * 2.1), 0, 0.15 * sin(i * 1.3))) * Basis(Vector3.UP, f * TAU)).scaled_local(Vector3.ONE * size), at - Vector3.UP * deep))
				if i % 2 == 0 or d < 26.0:      # someone still tends the fires on them
					var top := (stand.back() as Transform3D) * Vector3(0, 1.80, 0)
					fires.append([top, size * 0.95, size * 0.30])
					fires.append([top + Vector3(0.3, 0, 0.3), size * 0.62, size * 0.26])
					_gleam(top + Vector3.UP * size * 0.3, size * 1.7, Color(1.0, 0.50, 0.18), 0.30)
				var post := CylinderShape3D.new()
				post.radius = size * 0.26
				post.height = size * 2.0
				cs.shape = post
				cs.position = at + Vector3.UP * (size - deep)
			body.add_child(cs)
		d += 9.5
	var small: Array[Transform3D] = []      # its young sit along the way up to it, worn down and sunk in the sand
	for n in 6:
		var off := 34.0 + 15.0 * (n / 2)
		var t := off / run * (line.size() - 1)
		var on := (line[line.size() - 1] - line[0]).normalized()
		var side := -1.0 if n % 2 else 1.0
		var q := line[int(t)].lerp(line[mini(int(t) + 1, line.size() - 1)], fposmod(t, 1.0)) + Vector2(-on.y, on.x) * side * 15.5
		if off > run or Trails.near_trail(q.x, q.y, 5.0):
			continue
		var size := 5.6 + 0.8 * sin(n * 2.7)
		var to := -on.rotated(-0.5 * side)
		small.append(Transform3D((Basis(Vector3.UP, atan2(-to.x, -to.y)) * Basis.from_euler(Vector3(0.10 * sin(n * 2.1), 0, 0.14 * sin(n * 1.7 + 1.0)))).scaled_local(Vector3.ONE * size), Vector3(q.x, gen.drawn_height_at(q.x, q.y) + size * (0.12 - 0.16 * fposmod(n * 0.618, 1.0)), q.y)))
		var block := CollisionShape3D.new()
		var whole := CylinderShape3D.new()
		whole.radius = size * 0.34
		whole.height = size * 2.4
		block.shape = whole
		block.position = small.back().origin
		body.add_child(block)
	for one in small:
		var cub := MeshInstance3D.new()
		cub.name = "YoungLion"
		cub.mesh = load(DIR % "wonder_sand_lion")
		cub.material_override = _material("wonder_crag", "sunscar")
		cub.transform = one
		cub.visibility_range_end = 400.0
		add_child(cub, true)
	add_child(body)
	_lay(load(DIR % "wonder_pillar"), stand, _material("wonder_pillar", "sunscar"), "Columns", 420.0)
	_lay(load(DIR % "wonder_pillar_fallen"), lie, _material("wonder_pillar", "sunscar"), "FallenColumns", 260.0)
	_fires(fires, "ColumnFires", 6.0)


## The horse's mane and its back still burn.
func _burning(pieces: Array) -> void:
	if pieces.is_empty() or pieces[0][0] != "wonder_fire_horse":
		return
	var it: Transform3D = pieces[0][1]
	var size := it.basis.x.length()
	var fires: Array[Array] = []
	# [where it burns, from root to end, least and greatest height of a flame]
	for line: Array in [[[Vector3(-0.011, 1.067, 0.017), Vector3(0.017, 1.135, -0.005), Vector3(0.043, 1.161, -0.046), Vector3(0.092, 1.199, -0.052), Vector3(0.144, 1.228, -0.088), Vector3(0.191, 1.256, -0.092)], 0.16, 0.30],
			[[Vector3(-0.56, 1.235, -0.02), Vector3(-0.68, 1.215, -0.06), Vector3(-0.80, 1.165, -0.10), Vector3(-0.92, 1.085, -0.14)], 0.12, 0.24],
			[[Vector3(-0.372, 0.558, 0.191), Vector3(-0.459, 0.466, 0.247), Vector3(-0.501, 0.353, 0.315), Vector3(-0.542, 0.236, 0.337)], 0.16, 0.30]]:
		var crest: Array = line[0]
		for i in crest.size() * 2:
			var f := fposmod(i * 0.618 + 0.2, 1.0)
			var foot: Vector3 = it * ((crest[i / 2] as Vector3).lerp(crest[mini(i / 2 + 1, crest.size() - 1)], 0.5 * (i % 2)) + Vector3(-0.005, -0.03, -0.02 * (i % 2)))
			var high := size * lerpf(line[1], line[2], f)
			fires.append([foot, high, high * lerpf(0.30, 0.44, fposmod(f * 3.7, 1.0)) * (line[3] if line.size() > 3 else 1.0)])
	# His sword is one tall fire, with the black blade standing in front of it.
	var behind := Vector3(it.origin.x - _gate.x, 0, it.origin.z - _gate.z).normalized() * size
	for f: Array in [[-0.703, 1.551, 0.94, 0.150, 0.05], [-0.714, 1.568, 0.63, 0.145, 0.07], [-0.680, 1.540, 0.29, 0.105, 0.03]]:
		fires.append([it * Vector3(f[0], f[1], 0.109) + behind * float(f[4]), size * float(f[2]), size * float(f[3])])
	_fires(fires, "Mane", size * 0.4)


## What grows knee-high to man-high beside the old way and about the giant's feet: [kind, how many, smallest, largest, colour].
const UNDERGROWTH := {
	"deepwood": [["fern", 210, 1.0, 2.6, Color(0.20, 0.34, 0.11)], ["shrub", 44, 1.0, 2.0, Color(0.15, 0.25, 0.09)], ["spruce", 12, 0.16, 0.42, Color(0.13, 0.24, 0.14)]],
	"verdant": [["heather", 60, 0.8, 1.6, Color(0.27, 0.34, 0.14)], ["flower_shrub", 50, 0.8, 1.7, Color(0.27, 0.36, 0.13)], ["fern", 60, 0.8, 1.7, Color(0.26, 0.40, 0.12)], ["shrub", 36, 0.9, 2.1, Color(0.22, 0.33, 0.10)], ["oak", 7, 0.5, 1.1, Color(0.30, 0.40, 0.13)]],
	"mire": [["fern", 90, 0.8, 1.9, Color(0.27, 0.33, 0.11)], ["shrub", 40, 0.8, 1.8, Color(0.18, 0.22, 0.09)], ["mossy", 7, 0.35, 0.8, Color(0.24, 0.29, 0.11)]],
	"sunscar": [["shrub", 46, 0.5, 1.2, Color(0.62, 0.50, 0.27)], ["dead", 5, 0.25, 0.5, Color(0.25, 0.18, 0.12)]],
	"stonehorn": [["heather", 46, 0.7, 1.3, Color(0.24, 0.29, 0.14)], ["shrub", 50, 0.7, 1.5, Color(0.25, 0.29, 0.13)], ["fern", 40, 0.8, 1.5, Color(0.24, 0.31, 0.12)], ["pine", 10, 0.25, 0.8, Color(0.13, 0.20, 0.13)]],
}


## Ranks of trees on the hills to both sides, for the eye to go back through: [what, from and to how far ahead, from and to how far right, how many, size from and to, colour].
const WOODS := {
	"deepwood": [["mossy", 100.0, 250.0, -170.0, -34.0, 46, 1.5, 2.7, Color(0.15, 0.22, 0.09)], ["spruce", 90.0, 220.0, -150.0, -30.0, 26, 0.8, 1.7, Color(0.10, 0.17, 0.10)], ["spruce", 90.0, 108.0, -62.0, -24.0, 9, 1.4, 2.6, Color(0.09, 0.14, 0.09)], ["spruce", 90.0, 108.0, 32.0, 70.0, 9, 1.4, 2.6, Color(0.09, 0.14, 0.09)],
		["mossy", 110.0, 250.0, 48.0, 150.0, 30, 1.5, 2.6, Color(0.15, 0.22, 0.09)]],
	"mire": [["dead", 78.0, 200.0, -150.0, -42.0, 16, 0.8, 1.7, Color(0.16, 0.14, 0.10)], ["mossy", 66.0, 150.0, -165.0, -62.0, 30, 1.0, 2.1, Color(0.17, 0.19, 0.08)],
		["dead", 120.0, 260.0, 50.0, 170.0, 30, 0.9, 1.9, Color(0.14, 0.12, 0.09)]],
}


func _undergrowth(pieces: Array, region: String, gen: BeyondWorldGen) -> void:
	var from := _paved[0]
	var on := (_paved[_paved.size() - 1] - from).normalized()
	var over := Vector2(-on.y, on.x)
	var foot := Vector2(pieces[0][1].origin.x, pieces[0][1].origin.z) if not pieces.is_empty() else from + on * 110.0
	var whole := maxf((foot - from).dot(on), 60.0)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(region) + 41
	var field := PlantField.new()
	field.name = "Undergrowth"
	field.ground = gen.height_at
	add_child(field)
	var beds: Array[Vector2] = []
	for k in 40:      # thick clumps with open ground between them, close at both hands first, wider further on
		var d := whole * 0.86 * pow((k + rng.randf()) / 40.0, 1.35)
		beds.append(from + on * d + over * (1.0 if k % 2 else -1.0) * (4.2 + rng.randf() * (4.0 + d * 0.40)))
	for what: Array in UNDERGROWTH.get(region, []):
		var tree: bool = what[0] in ["spruce", "oak", "mossy", "dead", "pine"]
		for k in int(what[1]):
			var bed := beds[rng.randi() % beds.size()]
			var q := bed + Vector2(rng.randfn(0.0, 1.0), rng.randfn(0.0, 1.0)) * (3.2 if tree else 1.7)
			var size := lerpf(what[2], what[3], pow(rng.randf(), 1.5))
			var clear := INF
			for w in _paved:
				clear = minf(clear, w.distance_squared_to(q))
			if tree and absf((q - from).dot(over)) < 9.0:
				continue      # none between the traveller and the giant
			if clear < pow(2.4 + size * (1.6 if tree else 0.8), 2.0) or Trails.near_trail(q.x, q.y, 1.6 + size) or Vector2(q.x - _gate.x, q.y - _gate.z).length() < 7.0:
				continue
			var y := gen.drawn_height_at(q.x, q.y)
			if y < 0.35 or gen.normal_at(q.x, q.y).y < 0.80 or (not tree and spoils(q.x, q.y) > 0.4):
				continue
			field.add(what[0], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * size), Vector3(q.x, y - 0.05 * size, q.y)), (what[4] as Color) * (0.85 + 0.3 * rng.randf()))
	var ahead := Basis(Vector3.UP, atan2(-on.x, -on.y))
	for what: Array in WOODS.get(region, []):
		for k in int(what[5]):
			var q := _gate + ahead * Vector3(rng.randf_range(what[3], what[4]), 0, -rng.randf_range(what[1], what[2]))
			if Trails.near_trail(q.x, q.z, 4.0) or (not pieces.is_empty() and Vector2(q.x - foot.x, q.z - foot.y).length() < 26.0 + pieces[0][1].basis.x.length() * 0.35):
				continue
			q.y = gen.drawn_height_at(q.x, q.z)
			if q.y < -1.2 or gen.normal_at(q.x, q.z).y < 0.62:
				continue
			field.add(what[0], Transform3D(Basis.from_euler(Vector3(0, rng.randf() * TAU, 0)).scaled(Vector3.ONE * rng.randf_range(what[6], what[7])), q + Vector3.DOWN * 0.3), (what[8] as Color) * (0.8 + 0.4 * rng.randf()))
	await field.finish()
	if is_inside_tree():
		_ruins(region, gen, from, on, over, whole)


## Who lived here built halls: [how far along the way to the giant, how far aside (m), how many columns to a row, how large].
const RUINS := {
	"verdant": [[0.30, -15.0, 5, 2.2], [0.46, 24.0, 6, 2.9], [0.62, -34.0, 6, 3.3], [0.66, 46.0, 5, 3.4]],
	"deepwood": [[0.34, 13.0, 4, 1.9], [0.56, -24.0, 5, 2.4]],
	"stonehorn": [[0.30, 16.0, 5, 2.2], [0.46, 30.0, 6, 2.8], [0.40, -30.0, 5, 2.6]],
	"mire": [[0.34, 26.0, 5, 2.4], [0.42, -30.0, 5, 2.8]],
	"ashen": [],
	"shimmer": [[0.24, -19.0, 5, 2.0], [0.44, -27.0, 6, 2.6]],
	"frost": [[0.26, 17.0, 4, 2.4], [0.44, -22.0, 5, 3.0]],
}


func _ruins(region: String, gen: BeyondWorldGen, from: Vector2, on: Vector2, over: Vector2, whole: float) -> void:
	var stand: Array[Transform3D] = []
	var lie: Array[Transform3D] = []
	var broken: Array[Transform3D] = []
	var body := StaticBody3D.new()
	body.name = "RuinBody"
	body.set_meta("surface", "stone")
	var i := 0
	for hall: Array in RUINS.get(region, []):
		var mid := from + on * whole * float(hall[0]) + over * float(hall[1])
		var size: float = hall[3]
		var along := on.rotated(0.5 * sin(float(hall[1])))      # no two stand alike to the way
		for row: float in [-1.0, 1.0]:
			for k in int(hall[2]):
				i += 1
				var f := fposmod(i * 0.618, 1.0)
				var q := mid + along * (k - float(hall[2]) * 0.5) * size * 1.75 + along.orthogonal() * row * size * 1.35 + Vector2(f - 0.5, fposmod(f * 7.0, 1.0) - 0.5) * 0.5
				if Trails.near_trail(q.x, q.y, 3.0) or spoils(q.x, q.y) > 0.6:
					continue
				var y := gen.drawn_height_at(q.x, q.y)
				if y < -1.0 or Vector2(q.x - _gate.x, q.y - _gate.z).length() < 12.0:
					continue
				var at := Vector3(q.x, y, q.y)
				var turn := Basis(Vector3.UP, f * TAU)
				for r in 3:      # what fell off it lies about its foot
					var g := fposmod(f * (5.0 + 3.1 * r), 1.0)
					var w := q + Vector2.from_angle(g * TAU) * size * (0.45 + 0.5 * f)
					broken.append(Transform3D(Basis.from_euler(Vector3(g * 5.0, g * 11.0, g * 3.0)).scaled_local(Vector3.ONE * size * (0.10 + 0.16 * g)), Vector3(w.x, gen.drawn_height_at(w.x, w.y), w.y)))
				if f > 0.80:
					continue      # of this one nothing is left but that
				var cs := CollisionShape3D.new()
				if f < 0.24:
					lie.append(Transform3D((turn * Basis(Vector3.RIGHT, 0.06)).scaled_local(Vector3.ONE * size), at - Vector3.UP * size * 0.06))
					var box := BoxShape3D.new()
					box.size = Vector3(size * 2.3, size * 0.8, size * 0.5)
					cs.shape = box
					cs.transform = Transform3D(turn, at)
				else:
					var deep := size * (0.10 + 1.15 * pow(fposmod(f * 3.3, 1.0), 1.6))
					stand.append(Transform3D((Basis.from_euler(Vector3(0.10 * sin(i * 2.1), 0, 0.12 * sin(i * 1.3))) * turn).scaled_local(Vector3.ONE * size), at - Vector3.UP * deep))
					var post := CylinderShape3D.new()
					post.radius = size * 0.26
					post.height = size * 2.0
					cs.shape = post
					cs.position = at + Vector3.UP * (size - deep)
				body.add_child(cs)
	if region == "ashen":      # slag has piled up along the shore of the burning lake
		var rng := RandomNumberGenerator.new()
		rng.seed = 77
		for k in 9000:
			if broken.size() > 170:
				break
			var q := from + on * rng.randf_range(4.0, 110.0) + over * rng.randf_range(-70.0, 70.0)
			var y := gen.drawn_height_at(q.x, q.y)
			var low := y
			for d: Vector2 in [Vector2(2, 0), Vector2(-2, 0), Vector2(0, 2), Vector2(0, -2)]:
				low = minf(low, gen.drawn_height_at(q.x + d.x, q.y + d.y))
			if y < -0.6 or y > 7.0 or low > 0.0 or (k % 3 > 0 and y < 0.5) or Trails.near_trail(q.x, q.y, 2.0) or Vector2(q.x - _gate.x, q.y - _gate.z).length() < 9.0:
				continue
			var big := 0.45 + 1.7 * pow(rng.randf(), 2.5)
			broken.append(Transform3D(Basis.from_euler(Vector3(rng.randf() * TAU, rng.randf() * TAU, rng.randf() * TAU)).scaled_local(Vector3(big, big * 0.7, big)), Vector3(q.x, y, q.y)))
	add_child(body)
	var look := _material("rim_clinker" if region == "ashen" else "wonder_keep" if region in ["stonehorn", "frost"] else "wonder_pillar", region)
	if region == "frost":      # no hall here: fangs of old ice
		for k in stand.size():
			stand[k] = stand[k].scaled_local(Vector3(0.58, 0.95, 0.58))
		var clear: ShaderMaterial = _material("wonder_crag", region).duplicate()      # old ice, blue in the depth, snow only on its ledges
		for k: Array in [["base", Color(0.34, 0.52, 0.66)], ["band", Color(0.16, 0.33, 0.50)], ["deep", Color(0.015, 0.06, 0.14)], ["carved", 0.9], ["dust_amount", 0.55], ["buried", 1.2], ["weathered", 0.0], ["cracked", 0.6], ["rock", 0.9], ["tint", 0.5], ["rock_size", Vector2(9.0, 2.6)], ["bed_size", 9.0], ["rim_light", Vector3(0.05, 0.16, 0.28)]]:
			clear.set_shader_parameter(k[0], k[1])
		_lay(load(DIR % "wonder_crag"), stand, clear, "IceFangs", 420.0)
	elif region == "stonehorn":      # blades he made and threw away
		for k in stand.size():
			stand[k] = Transform3D(stand[k].basis * Basis(Vector3.BACK, 0.5 * sin(k * 2.7)) * 0.95, stand[k].origin)
		_lay(load(DIR % "giant_sword"), stand, _nail(), "ThrownBlades", 420.0)
	else:
		_lay(load(DIR % "wonder_pillar"), stand, look, "HallColumns", 420.0)
	_lay(load(DIR % "wonder_pillar_fallen"), lie, look, "HallFallen", 260.0)
	_lay(load(DIR % "stone2"), broken, look, "HallRubble", 160.0)


## The host that stood against the rider. They stand on the left-hand slope as the fire left them, and a few still glow.
func _host(gen: BeyondWorldGen, spawn: StringName) -> void:
	var gate: Vector3 = gen.arrivals[spawn][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[spawn][1]))
	var kinds: Array[String] = ["place_ash_shield", "place_ash_staff", "place_ash_trudge", "place_ash_kneel"]
	var ranks: Array[Array] = [[], [], [], []]
	for i in 150:
		var f := fposmod(i * 0.618, 1.0)
		var g := fposmod(i * 0.381 + 0.3 * sin(i * 1.7), 1.0)
		var at: Vector3 = gate + face * Vector3(lerpf(-20.0, -66.0, f) - 14.0 * g, 0, -lerpf(50.0, 120.0, g))
		if Trails.near_trail(at.x, at.z, 3.0):
			continue
		at.y = gen.drawn_height_at(at.x, at.z) - 0.25
		var to := face * Vector3(36.0, 0, -110.0) + gate - at
		var turn := Basis(Vector3.UP, atan2(to.x, to.z) + 0.5 * sin(i * 2.3)) * Basis.from_euler(Vector3(0.10 * sin(i * 3.1), 0, 0.10 * sin(i * 4.7)))
		ranks[[0, 1, 0, 2, 1, 3][i % 6]].append(Transform3D(turn.scaled_local(Vector3.ONE * lerpf(2.6, 3.8, fposmod(f * 7.3, 1.0))), at))
	for k in kinds.size():
		_lay(load(DIR % kinds[k]), ranks[k], _material(kinds[k], "ashen"), "Host", 360.0)


## They walked toward the blue light in the bones, one behind the other, and froze on the way. Every third one's lantern has not gone out.
func _pilgrims(pieces: Array, gen: BeyondWorldGen, spawn: StringName) -> void:
	var ends := way_ends(pieces, gen, spawn)
	if ends.is_empty():
		return
	var line := way_line(ends[0], ends[1], ends[2], hash(spawn) % 7)
	var gap: float = float(ends[2]) / 15.0
	var kinds: Array[String] = ["place_ash_trudge", "place_ash_staff", "place_ash_carry", "place_ash_back"]
	var file: Array[Array] = [[], [], [], []]
	var lit: Array[Transform3D] = []
	var i := 0
	var d := 30.0
	while d < float(ends[2]) - 3.0:
		i += 1
		var f := fposmod(i * 0.618, 1.0)
		var k := mini(int(d / gap), 14)
		var at := line[k].lerp(line[k + 1], d / gap - k)
		var on := (line[k + 1] - line[k]).normalized()
		var side := Vector2(-on.y, on.x)
		at -= side * (4.6 + 0.9 * f)      # beside the way, so that it stays open
		d += 3.0 + 1.5 * f
		if Trails.near_trail(at.x, at.y, 1.2):
			at -= side * 2.0
		var foot := Vector3(at.x, gen.drawn_height_at(at.x, at.y) - 0.12, at.y)
		var turn := Basis(Vector3.UP, atan2(-on.x, -on.y) + 0.24 * sin(i * 2.3)) * Basis.from_euler(Vector3(0.10 + 0.06 * sin(i * 3.1), 0, 0.06 * sin(i * 4.7)))
		file[i % 4].append(Transform3D(turn.scaled_local(Vector3.ONE * (1.10 + 0.20 * f)), foot))
		if i % 3 == 0:
			lit.append(Transform3D(Basis(Vector3.UP, f * TAU).scaled_local(Vector3.ONE * 0.8), foot - Vector3(side.x, 0, side.y) * 1.1))
	for k in kinds.size():
		_lay(load(DIR % kinds[k]), file[k], _material(kinds[k], "frost"), "Pilgrims", 320.0)
	var wrought := ShaderMaterial.new()
	wrought.shader = load("res://art/shaders/fen_hut.gdshader")
	var post: Array = load("res://models/beyond/fen_huts.res").get_meta("post")
	_lay(post[0], lit, wrought, "PilgrimLamps", 320.0)
	for t in lit:
		_gleam(t * (post[1] as PackedVector3Array)[0], 2.6, Color(1.0, 0.62, 0.28), 0.34)


## The giants are heavy: where they stand the ground has burst, and slabs of it lean away from their feet.
## Giant: [from and to how far from its middle, in its sizes, how large the slabs are, how many].
const BURST := {"wonder_fen_toad": [0.55, 1.0, 0.060, 22], "wonder_sand_lion": [0.42, 0.85, 0.085, 20], "wonder_fire_horse": [0.16, 0.62, 0.085, 22], "wonder_frost_mammoth": [0.50, 0.95, 0.075, 18]}
func _broken_ground(pieces: Array, gen: BeyondWorldGen, region: String) -> void:
	if pieces.is_empty() or not BURST.has(pieces[0][0]):
		return
	var it: Transform3D = pieces[0][1]
	var how: Array = BURST[pieces[0][0]]
	var size := it.basis.x.length()
	var slabs: Array[Transform3D] = []
	var faces := (load(DIR % "wonder_crag_shape") as ConcavePolygonShape3D).get_faces()
	for i in int(how[3]):
		var f := fposmod(i * 0.618, 1.0)
		var g := fposmod(i * 0.755 + 0.2, 1.0)
		var turn := (i / 3) * 2.4 + (i % 3) * 0.24 + f * 0.3      # by threes, a large one and what broke off it
		var out := Vector3(sin(turn), 0, cos(turn))
		var at := it.origin + out * size * lerpf(how[0], how[1], g)
		if Trails.near_trail(at.x, at.z, 7.0):
			continue
		var big: float = size * float(how[2]) * ([1.0, 0.55, 0.34][i % 3]) * (0.75 + 0.5 * f)
		at.y = gen.drawn_height_at(at.x, at.z) - big * 0.34
		var tip := Basis(Vector3.UP.cross(out).normalized(), 0.30 + 0.45 * g)      # leaning outward, as it was pushed up
		slabs.append(Transform3D((tip * Basis(Vector3.UP, i * 2.4)).scaled_local(Vector3(1.35, 0.95, 0.80) * big), at))
		_solid.append_array(slabs.back() * faces)
	var bare: ShaderMaterial = _material("wonder_crag", region).duplicate()
	bare.set_shader_parameter("buried", 0.0)
	_lay(load(DIR % "wonder_crag"), slabs, bare, "BurstGround", SEEN)


## Flames in one draw: [foot, height, half width].
func _fires(at: Array[Array], what: String, margin: float) -> void:
	if at.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for f: Array in at:
		for c: Vector2 in [Vector2(-1, 0), Vector2(1, 0), Vector2(1, 1), Vector2(-1, 0), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_uv(Vector2(c.x * float(f[2]), c.y * float(f[1])))
			st.add_vertex(f[0])
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/flame.gdshader")
	m.set_shader_parameter("tint", Color(1.0, 0.36, 0.07))
	m.set_shader_parameter("energy", 1.5)
	m.set_shader_parameter("hangs", 1.0 if what == "Mane" else 0.0)
	m.set_shader_parameter("grand", 1.0 if what == "Mane" else 0.7 if what in ["ColumnFires", "StairFires"] else 0.25)
	var fire := MeshInstance3D.new()
	fire.name = what
	fire.mesh = st.commit()
	fire.material_override = m
	fire.extra_cull_margin = margin
	fire.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fire.visibility_range_end = SEEN
	add_child(fire)


## The furnace in the smith king's breast, and the metal that runs from his seat down the vale, going cold on its way.
func _pour_metal(pieces: Array, gen: BeyondWorldGen, spawn: StringName) -> void:
	if pieces.is_empty() or pieces[0][0] != "wonder_forge_king":
		return
	var king: Transform3D = pieces[0][1]
	var size := king.basis.x.length()
	const HOT := Color(1.0, 0.40, 0.09)
	for l: Array in [[Vector3(-0.08, 1.16, -0.62), 0.66, 8.0], [Vector3(0.30, 0.72, -0.62), 0.55, 2.2], [Vector3(-0.38, 0.70, -0.60), 0.55, 1.8]]:      # it lights his face, his breast and his arms
		var glow_ := OmniLight3D.new()
		glow_.light_color = Color(1.0, 0.56, 0.24)
		glow_.position = king * (l[0] as Vector3)
		glow_.omni_range = size * float(l[1])
		glow_.omni_attenuation = 0.9
		glow_.distance_fade_enabled = true
		glow_.distance_fade_begin = 300.0
		glow_.distance_fade_length = 80.0
		add_child(glow_)
		_by_hour.append([glow_, float(l[2]), float(l[2]) * 1.4])
	for p: Array in pieces:      # the old gate stands far back in the evening
		if p[0] == "place_horn_gate" and float(p[2]) > 20.0:
			var far_: Vector3 = p[1].origin
			_gleam(far_.lerp(king.origin, 0.25) + Vector3.UP * 60.0, 210.0, Color(0.72, 0.48, 0.52), 0.34, true)
	# One can walk up to his feet: the steps and the stair (statues.py TIERS) as plain blocks, whatever the baked shape lost.
	for t: Array in [[0.010, 0.88, 0.82], [-0.095, 1.06, 1.00], [-0.200, 1.26, 1.20], [-0.305, 1.37, 1.32], [-0.410, 1.47, 1.42], [-0.515, 1.57, 1.52], [-0.620, 1.67, 1.62]]:
		var back := 0.86 + 0.10 * ((0.010 - float(t[0])) / 0.105)
		var block := BoxMesh.new()
		block.size = Vector3(float(t[1]) * 2.0, 0.30, float(t[2]) + back)
		for q in block.get_faces():
			_solid.append(king * (q + Vector3(0, float(t[0]) - 0.15, -(float(t[2]) - back) * 0.5)))
	var stair_ := PrismMesh.new()      # (its slope rises toward him, 0.55 for every metre)
	stair_.left_to_right = 1.0
	stair_.size = Vector3(1.40, 0.77, 0.30)
	for q in stair_.get_faces():
		_solid.append(king * Vector3(0.48 + q.z, 0.014 - 0.385 + q.y, -1.50 + q.x))
	# His beard is molten (monument.gdshader `molten`): it runs on over his lap, down between his knees and over the steps.
	var pour := Curve3D.new()
	for q: Vector3 in [Vector3(-0.085, 1.04, 0.0), Vector3(-0.06, 0.95, 0.05), Vector3(-0.055, 0.90, 0.33), Vector3(-0.04, 0.80, 0.47), Vector3(-0.02, 0.60, 0.535), Vector3(0.0, 0.40, 0.575), Vector3(0.0, 0.18, 0.565),
			Vector3(0.02, 0.05, 0.60), Vector3(0.02, 0.022, 0.70), Vector3(0.03, 0.022, 0.83), Vector3(0.03, -0.085, 0.85), Vector3(0.03, -0.085, 1.01), Vector3(0.04, -0.19, 1.03), Vector3(0.04, -0.19, 1.21), Vector3(0.04, -0.295, 1.23), Vector3(0.04, -0.295, 1.33), Vector3(0.04, -0.40, 1.35), Vector3(0.04, -0.40, 1.43), Vector3(0.04, -0.505, 1.45), Vector3(0.05, -0.505, 1.53), Vector3(0.05, -0.61, 1.55), Vector3(0.05, -0.61, 1.63), Vector3(0.05, -0.95, 1.68)]:
		pour.add_point(Vector3(q.x, q.y, -q.z))
	var run := SurfaceTool.new()
	run.begin(Mesh.PRIMITIVE_TRIANGLES)
	var long := pour.get_baked_length()
	var steps := 140
	for i in steps + 1:
		var f := float(i) / steps
		var mid := Vector3.ZERO
		for k in 9:      # it bends over the edge of a step, never at a right angle
			mid += pour.sample_baked(clampf(f * long + (k - 4) * 0.018, 0.0, long)) / 9.0
		mid += Vector3(0, 0.010, -0.022) * minf(f * 4.0, 1.0)
		var on := (pour.sample_baked(minf(f * long + 0.02, long)) - pour.sample_baked(maxf(f * long - 0.02, 0.0))).normalized()
		var wide := lerpf(0.042, 0.125, f * f) * (1.0 + 0.10 * sin(i * 0.31) + 0.06 * sin(i * 0.83 + 1.0))
		wide *= 1.0 + 0.10 * (1.0 - absf(on.y)) * f
		for k in 7:
			var s := k / 3.0 - 1.0
			run.set_uv(Vector2(s * wide * size, f * long * size))
			run.set_color(Color(1.0 - absf(s), 0.62, 0))
			run.add_vertex(king * (mid + Vector3(s * wide, 0, 0) + Vector3.RIGHT.cross(on) * 0.009 * (1.0 - s * s)))
	for i in steps:
		for k in 6:
			var o := i * 7 + k
			for v: int in [o, o + 1, o + 7, o + 1, o + 8, o + 7]:
				run.add_index(v)
	run.generate_normals()
	var beard := MeshInstance3D.new()
	beard.name = "Pour"
	beard.mesh = run.commit()
	var hot := ShaderMaterial.new()
	hot.shader = preload("res://art/shaders/molten_river.gdshader")
	hot.set_shader_parameter("fall", 1.0)
	hot.set_shader_parameter("strength", 1.05)
	beard.material_override = hot
	beard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beard.visibility_range_end = SEEN
	add_child(beard)
	_gleam(king * Vector3(-0.06, 1.25, -0.14), size * 0.34, HOT, 0.22)
	var watch: Array[Array] = []      # fires on the posts of the stair, smaller and smaller up to his feet
	for i: int in [0, 2, 4, 6, 8]:
		for x: float in [0.298, 0.662]:
			var z := 0.83 + 0.155 * i
			watch.append([king * Vector3(x, 0.088 - (z - 0.80) * 0.55, -z - 0.074), size * 0.085, size * 0.026])
			_gleam(king * Vector3(x, 0.125 - (z - 0.80) * 0.55, -z - 0.08), size * 0.11, Color(1.0, 0.55, 0.20), 0.30)
	_fires(watch, "StairFires", size * 0.1)
	for q: Vector3 in [Vector3(0.02, 0.04, -0.66), Vector3(0.03, -0.07, -0.90), Vector3(0.04, -0.17, -1.10)]:      # it breaks and spatters where it lands
		_gleam(king * q, size * 0.13, HOT, 0.30)
	var rim := OmniLight3D.new()      # the evening sky on his left side, or he sinks into his own throne
	rim.light_color = Color(0.52, 0.60, 1.0)
	rim.position = king * Vector3(0.95, 1.9, -0.55)
	rim.omni_range = size * 1.7
	rim.omni_attenuation = 0.7
	rim.distance_fade_enabled = true
	rim.distance_fade_begin = 300.0
	add_child(rim)
	_by_hour.append([rim, 5.0, 5.0])
	_gleam(king * Vector3(0.0, 1.35, 1.5), size * 1.7, Color(1.0, 0.74, 0.60), 0.34)      # pale air behind his horns
	_gleam(king * Vector3(0.03, 1.76, -0.10), size * 0.20, Color(1.0, 0.45, 0.10), 0.42)      # the fire behind his visor
	for l: Array in [[Vector3(-0.05, 1.10, -0.55), 1.2, 4.0], [Vector3(0, 0.12, -1.15), 1.1, 4.0], [Vector3(-0.05, 1.50, -0.45), 0.7, 3.0]]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.48, 0.18)
		lamp.position = king * (l[0] as Vector3)
		lamp.omni_range = float(l[1]) * size
		lamp.omni_attenuation = 0.8
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 260.0
		lamp.distance_fade_length = 60.0
		add_child(lamp)
		_by_hour.append([lamp, float(l[2]), float(l[2]) * 2.2])
	var at: Vector3 = gen.arrivals[spawn][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[spawn][1]))
	var line := Curve3D.new()
	var foot := face.inverse() * (king * Vector3(0.05, -0.6, -1.66) - at)      # where it comes down off his rock
	line.add_point(Vector3(-foot.z, foot.x, 8.5))      # a pool where it lands
	for i in SLAG.size():
		var bend: Vector3 = (SLAG[mini(i + 1, SLAG.size() - 1)] - SLAG[maxi(i - 1, 0)]) / 6.0
		line.add_point(SLAG[i], -bend, bend)
	const LANES := 8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := int(line.get_baked_length() / 1.2)
	for i in rows + 1:
		var q := line.sample_baked(i * 1.2, true)
		var on := line.sample_baked(minf(i * 1.2 + 1.0, line.get_baked_length()), true) - line.sample_baked(maxf(i * 1.2 - 1.0, 0.0), true)
		var over := Vector2(-on.y, on.x).normalized()
		var wide := q.z * (1.0 + 0.22 * sin(i * 0.7) + 0.12 * sin(i * 1.9))
		for k in LANES + 1:
			var f := float(k) / LANES * 2.0 - 1.0
			var p := Vector2(q.x, q.y) + over * f * wide
			var w := at + face * Vector3(p.y, 0, -p.x)
			w.y = gen.drawn_height_at(w.x, w.z) + 0.45 * (1.0 - f * f) + 0.12
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(f * wide, i * 1.2))
			st.set_color(Color(1.0 - absf(f), pow(1.0 - float(i) / rows, 1.3), 0))
			st.add_vertex(w)
	for i in rows:
		for k in LANES:
			var o := i * (LANES + 1) + k
			for v: int in [o, o + LANES + 1, o + 1, o + 1, o + LANES + 1, o + LANES + 2]:
				st.add_index(v)
	st.generate_normals()
	var metal := MeshInstance3D.new()
	metal.name = "Slag"
	metal.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/molten_river.gdshader")
	m.render_priority = -1
	metal.material_override = m
	metal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	metal.visibility_range_end = 900.0
	add_child(metal)
	for i in SLAG.size() - 2:      # it lights its banks, and the air shakes over it
		var w := at + face * Vector3(SLAG[i].y, 0, -SLAG[i].x)
		w.y = gen.drawn_height_at(w.x, w.z)
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(1.0, 0.42, 0.12)
		lamp.position = w + Vector3.UP * 1.6
		lamp.omni_range = 9.0 + SLAG[i].z * 1.5
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 150.0
		add_child(lamp)
		_by_hour.append([lamp, 3.0 * (1.0 - i * 0.07), 5.0 * (1.0 - i * 0.07)])
		_gleam(w + Vector3.UP * 1.4, 7.0 + SLAG[i].z, Color(1.0, 0.45, 0.20), 0.14, true)
	var sparks := GPUParticles3D.new()      # sparks out of his breast, carried up past his face
	sparks.name = "Sparks"
	sparks.amount = 160
	sparks.lifetime = 7.0
	sparks.preprocess = 7.0
	sparks.visibility_aabb = AABB(Vector3(-40, -40, -40), Vector3(80, 110, 80))
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = size * 0.16
	pm.direction = Vector3.UP
	pm.spread = 24.0
	pm.gravity = Vector3(0.6, 0.9, 0.0)
	pm.initial_velocity_min = 2.0
	pm.initial_velocity_max = 6.0
	pm.turbulence_enabled = true
	pm.turbulence_noise_strength = 2.2
	pm.turbulence_noise_scale = 6.0
	pm.scale_min = 0.5
	pm.scale_max = 1.5
	var fade := Gradient.new()
	fade.colors = PackedColorArray([Color(1.0, 0.8, 0.4), Color(1.0, 0.35, 0.08), Color(0.25, 0.02, 0.0, 0.0)])
	fade.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	sparks.process_material = pm
	var dot := QuadMesh.new()
	dot.size = Vector2.ONE * 0.30
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	dm.vertex_color_use_as_albedo = true
	dm.disable_fog = true
	dot.material = dm
	sparks.draw_pass_1 = dot
	sparks.position = king * Vector3(-0.05, 1.25, -0.15)
	add_child(sparks)


## Light falls from the Weeper's hands, stands about her feet and runs away through the vale.
func _pour_river(pieces: Array, gen: BeyondWorldGen) -> void:
	const COLOUR := Color(0.72, 0.86, 1.0)
	var line := _river(gen, 1.5)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const LANES := 12
	var foot := line[0]
	if not pieces.is_empty() and pieces[0][0] == "wonder_weeper":
		foot = (pieces[0][1] as Transform3D) * Vector3(0, 0, -0.45)
	for p: Array in pieces:
		var t: Transform3D = p[1]
		if p[0] == "place_leviathan_skull":      # something still looks out of it
			_gleam(t * Vector3(0, 0.75, 0.2), t.basis.x.length() * 0.5, Color(0.62, 1.0, 0.24), 0.25)
			var rim := OmniLight3D.new()
			rim.light_color = Color(0.72, 0.86, 1.0)
			rim.light_energy = 0.4
			rim.omni_range = 26.0
			rim.distance_fade_enabled = true
			rim.distance_fade_begin = 200.0
			rim.position = t.origin + Vector3.UP * 11.0 - (t.basis.z.normalized()) * 9.0
			add_child(rim)
		if p[0] == "wonder_onlooker1" and t.origin.distance_to(line[0]) < 45.0 and t.basis.x.length() < 5.0:      # the one who looks back
			for s: float in [-1.0, 1.0]:
				_gleam(t * Vector3(s * 0.045, 1.66, -0.24), 0.42, Color(0.62, 1.0, 0.24), 2.2)
		if p[0] == "place_mask1" and t.basis.x.length() > 10.0:      # there is something behind the face
			var under := OmniLight3D.new()      # and the river's light climbs over its chin and brows
			under.light_color = Color(0.55, 0.85, 1.0)
			under.light_energy = 3.5
			under.omni_range = 46.0
			under.omni_attenuation = 0.8
			under.light_specular = 0.1
			under.distance_fade_enabled = true
			under.distance_fade_begin = 260.0
			under.position = t * Vector3(0.75, -1.25, -1.15)
			add_child(under)
			var rake := SpotLight3D.new()      # the low sun slides over its brow and mouth
			rake.light_color = Color(1.0, 0.66, 0.38)
			rake.spot_range = 90.0
			rake.spot_attenuation = 0.4
			rake.spot_angle = 24.0
			rake.spot_angle_attenuation = 1.6
			rake.light_specular = 0.1
			rake.distance_fade_enabled = true
			rake.distance_fade_begin = 260.0
			add_child(rake)
			rake.look_at_from_position(t * Vector3(2.4, 1.0, -0.95), t * Vector3(0, -0.1, -0.2))
			_by_hour.append([rake, 5.5, 1.5])
		if p[0] == "wonder_dead_city":      # it stands in mist
			for q: Array in [[-0.5, 0.10, 0.5, 0.30], [0.05, 0.06, 0.6, 0.36], [0.55, 0.10, 0.5, 0.30]]:
				_vision_lights.append([_gleam(t * Vector3(q[0], q[1], -0.7), t.basis.x.length() * float(q[2]), Color(1.0, 0.78, 0.70), q[3], true), float(q[3])])
		if p[0] == "arch" and t.origin.distance_to(line[0]) < 90.0:      # where the lanterns lead: a door with light behind it
			_gleam(t * Vector3(0, 0.75, 0.25), t.basis.x.length() * 1.1, Color(1.0, 0.62, 0.28), 0.9)
			var door := OmniLight3D.new()
			door.light_color = Color(1.0, 0.62, 0.30)
			door.light_energy = 7.0
			door.omni_range = 24.0
			door.distance_fade_enabled = true
			door.distance_fade_begin = 180.0
			door.position = t * Vector3(0, 0.7, -0.6)
			add_child(door)
	_lanterns(gen)
	for l: Array in [[126.0, 78.0, -52.0, 95.0], [104.0, 74.0, 104.0, 85.0]]:      # the lights in the sky touch the cliffs at night
		var sky := OmniLight3D.new()
		sky.light_color = Color(0.36, 0.74, 0.92)
		sky.omni_range = l[3]
		sky.omni_attenuation = 0.6
		sky.light_specular = 0.1
		sky.distance_fade_enabled = true
		sky.distance_fade_begin = 260.0
		sky.position = gen.arrivals[&"glasswind_steppe"][0] + Basis(Vector3.UP, float(gen.arrivals[&"glasswind_steppe"][1])) * Vector3(l[2], l[1], -float(l[0]))
		add_child(sky)
		_by_hour.append([sky, 0.0, 7.0])
	_shingle(line, gen)
	_silver_sea(gen)
	for i in line.size():
		var on := line[mini(i + 1, line.size() - 1)] - line[maxi(i - 1, 0)]
		var over := Vector3(-on.z, 0, on.x).normalized()
		for k in LANES + 1:
			var f := (float(k) / LANES * 2.0 - 1.0) * (line[i].y + 4.0)
			var q := Vector3(line[i].x, gen.LIGHT_LEVEL, line[i].z) + over * f
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(f, i * 1.5))
			st.set_color(Color(clampf(gen.LIGHT_LEVEL - gen.height_at(q.x, q.z), 0.0, 1.0), exp(-q.distance_to(foot) / 16.0), 0))
			st.add_vertex(q)
	for i in line.size() - 1:
		for k in LANES:
			var o := i * (LANES + 1) + k
			for at: int in [o, o + 1, o + LANES + 1, o + 1, o + LANES + 2, o + LANES + 1]:
				st.add_index(at)
	var water := MeshInstance3D.new()
	water.name = "River"
	water.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/light_river.gdshader")
	water.material_override = m
	if not pieces.is_empty() and pieces[0][0] == "wonder_weeper":      # it mirrors her
		var o: Vector3 = pieces[0][1].origin
		m.set_shader_parameter("she", Vector4(o.x, o.y, o.z, (pieces[0][1] as Transform3D).basis.x.length()))
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.visibility_range_end = 900.0
	add_child(water)
	if pieces.is_empty() or pieces[0][0] != "wonder_weeper":
		return
	var she: Transform3D = pieces[0][1]
	var size := she.basis.x.length()
	# There was another like her once. Its head lies in the reeds beside the way, looking up at whoever passes.
	var gate: Vector3 = gen.arrivals[&"glasswind_steppe"][0]
	var out := Basis(Vector3.UP, float(gen.arrivals[&"glasswind_steppe"][1]))
	var lies := gate + out * Vector3(17.0, 0, -53.0)
	lies.y = gen.drawn_height_at(lies.x, lies.z) - 0.6
	var looks := (out * Vector3(-10.0, 1.8, 10.0)).normalized()
	var fell := MeshInstance3D.new()
	fell.name = "FallenHead"
	fell.mesh = load(DIR % "wonder_weeper_fallen")
	var old: ShaderMaterial = stone("shimmer").duplicate()      # dry and chipped: it has lain here far longer than she has stood
	for v: Array in [["base", Color(0.56, 0.53, 0.54)], ["band", Color(0.40, 0.37, 0.41)], ["deep", Color(0.05, 0.04, 0.05)], ["bed_size", 1.2], ["rock_size", Vector2(5.0, 1.6)], ["lichen", 0.4], ["cracked", 1.0], ["weathered", 0.6], ["buried", 1.5], ["dust", Color(0.11, 0.14, 0.08)], ["dust_amount", 0.8]]:
		old.set_shader_parameter(v[0], v[1])
	fell.material_override = old
	fell.transform = Transform3D((Basis.looking_at(looks) * Basis(Vector3.BACK, 0.42) * Basis(Vector3.RIGHT, 0.62)).scaled_local(Vector3.ONE * 9.0), lies) * Transform3D(Basis.IDENTITY, Vector3(0, -1.73, 0.10))
	fell.visibility_range_end = 300.0
	add_child(fell)
	_solid.append_array(fell.transform * (load(DIR % "wonder_weeper_fallen_shape") as ConcavePolygonShape3D).get_faces())
	# The light: it runs out between the fingers she holds to her heart, down her robe, and falls from her other hand.
	# Each sheet: turn, breadth, seed, how low, how deep in front, from where (right, up), 1: thin strands.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	for sheet: Array in [[0.0, 0.62, 0.0, 0.02, -0.345, 0.055, 1.205, 0.0], [0.55, 0.46, 0.3, 0.02, -0.350, 0.080, 1.190, 0.0], [-0.5, 0.40, 0.6, 0.02, -0.340, 0.030, 1.195, 0.0], [0.0, 1.05, 0.45, 0.78, -0.350, 0.055, 1.225, 1.0],
			[-0.12, 0.34, 0.8, 0.02, -0.440, -0.410, 0.850, 0.0]]:
		for k in 13:
			var f := k / 12.0
			var mid := Vector3(sheet[5], lerpf(sheet[6], sheet[3], f * (0.55 + 0.45 * f)), float(sheet[4]) - 0.03 * f)
			for s: float in [-1.0, 1.0]:
				st.set_uv(Vector2(s * 0.5 + 0.5, f))
				st.set_uv2(Vector2(sheet[2], sheet[7]))
				st.add_vertex(she * (mid + Vector3(cos(sheet[0]), 0, sin(sheet[0])) * s * (0.066 + 0.115 * pow(f, 1.4)) * float(sheet[1])))
			if k > 0:
				for at: int in [n, n + 1, n + 2, n + 1, n + 3, n + 2]:
					st.add_index(at)
				n += 2
		n += 2
	var fall := MeshInstance3D.new()
	fall.name = "Fall"
	fall.mesh = st.commit()
	m = ShaderMaterial.new()
	m.shader = preload("res://art/shaders/light_fall.gdshader")
	m.set_shader_parameter("colour", COLOUR)
	fall.material_override = m
	fall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fall.visibility_range_end = 900.0
	add_child(fall)
	_gleam(she * Vector3(0.055, 1.215, -0.37), size * 0.16, COLOUR, 0.38)
	_gleam(she * Vector3(-0.41, 0.88, -0.46), size * 0.10, COLOUR, 0.5)
	var soft := OmniLight3D.new()      # the half of her face that the low sun leaves black
	soft.light_color = Color(1.0, 0.80, 0.66)
	soft.position = she * Vector3(0.36, 1.66, -0.72)
	soft.omni_range = she.basis.x.length() * 0.72
	soft.omni_attenuation = 0.7
	soft.light_specular = 0.1
	soft.distance_fade_enabled = true
	soft.distance_fade_begin = 300.0
	soft.distance_fade_length = 80.0
	add_child(soft)
	_by_hour.append([soft, 17.0, 5.0])
	for s: float in [-1.0, 1.0]:      # she weeps it, too
		_gleam(she * Vector3(0.0465 + s * 0.036, 1.676, -0.402), size * 0.030, COLOUR, 1.1)
		var tear := MeshInstance3D.new()
		tear.name = "Tear"
		tear.mesh = QuadMesh.new()
		(tear.mesh as QuadMesh).size = Vector2(0.013, 0.56 - 0.05 * s)
		var run := m.duplicate() as ShaderMaterial
		run.set_shader_parameter("thin", 1.0)
		run.set_shader_parameter("seed", 5.0 + s * 3.0)
		run.set_shader_parameter("strength", 1.4)
		tear.material_override = run
		tear.transform = she * Transform3D(Basis(Vector3.UP, PI), Vector3(0.0465 + s * 0.036, 1.414, -0.412))
		tear.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tear.visibility_range_end = 700.0
		add_child(tear, true)
	_gleam(she * Vector3(0.05, 0.05, -0.42), size * 0.30, COLOUR, 0.30)
	# Warm lamplight out of the gate behind you: the ledge has a lit side against the cold vale.
	var at: Vector3 = gen.arrivals[&"glasswind_steppe"][0]
	var warm := OmniLight3D.new()
	warm.position = at + Basis(Vector3.UP, float(gen.arrivals[&"glasswind_steppe"][1])) * Vector3(5.0, 5.0, -5.0)
	warm.omni_range = 34.0
	warm.omni_attenuation = 0.7
	warm.light_energy = 0.8
	warm.light_color = Color(1.0, 0.78, 0.58)
	warm.distance_fade_enabled = true
	warm.distance_fade_begin = 150.0
	warm.distance_fade_length = 40.0
	warm.light_specular = 0.0
	add_child(warm)
	_by_hour.append([warm, 0.18, 0.08])
	# Where it lands it goes up in mist, and lies on the water.
	for q: Array in [[0.0, 0.03, -0.70, 0.30, 0.36], [-0.24, 0.0, -0.60, 0.24, 0.22], [0.26, 0.0, -0.62, 0.24, 0.22], [0.0, 0.06, -0.62, 0.20, 0.28], [-0.5, 0.03, -0.5, 0.34, 0.16], [0.52, 0.03, -0.48, 0.34, 0.16]]:
		_gleam(she * Vector3(q[0], q[1], q[2]), size * float(q[3]), COLOUR, q[4], true)
	# What it lights: her from below, the ground about her, the edge of her veil from behind.
	for l: Array in [[Vector3(0, 0.16, -0.85), 1.0, 3.6, COLOUR], [Vector3(0.05, 1.22, -0.58), 0.55, 3.0, COLOUR], [Vector3(-0.38, 0.80, -0.75), 0.6, 2.0, COLOUR], [Vector3(0.1, 1.95, 0.62), 1.3, 8.0, Color(1.0, 0.72, 0.90)]]:
		var lamp := OmniLight3D.new()
		lamp.position = she * (l[0] as Vector3)
		lamp.omni_range = float(l[1]) * size
		lamp.omni_attenuation = 0.8
		lamp.light_energy = l[2]
		lamp.light_color = l[3]
		lamp.distance_fade_enabled = true
		lamp.distance_fade_begin = 260.0
		lamp.distance_fade_length = 60.0
		add_child(lamp)
		_by_hour.append([lamp, float(l[2]) * 1.5, float(l[2]) * 2.4])
	# The sun finds one side of her, over the ledge.
	var low := SpotLight3D.new()
	low.light_color = Color(1.0, 0.74, 0.46)
	low.spot_range = 190.0
	low.spot_attenuation = 0.3
	low.spot_angle = 17.0
	low.spot_angle_attenuation = 1.4
	low.light_specular = 0.2
	low.distance_fade_enabled = true
	low.distance_fade_begin = 260.0
	low.distance_fade_length = 60.0
	add_child(low)
	low.look_at_from_position(she * Vector3(-3.0, 2.15, -0.62), she * Vector3(0, 1.45, 0))
	_by_hour.append([low, 27.0, 0.0])
	# And by night the moon rakes over her feathers and folds from the side.
	var cold := SpotLight3D.new()
	cold.light_color = Color(0.58, 0.74, 1.0)
	cold.spot_range = 190.0
	cold.spot_attenuation = 0.3
	cold.spot_angle = 19.0
	cold.spot_angle_attenuation = 1.4
	cold.light_specular = 0.3
	cold.distance_fade_enabled = true
	cold.distance_fade_begin = 260.0
	cold.distance_fade_length = 60.0
	add_child(cold)
	cold.look_at_from_position(she * Vector3(-3.1, 2.7, -0.85), she * Vector3(0, 1.3, 0))
	_by_hour.append([cold, 0.0, 9.0])
	for k in 14:      # lamps at her feet, no larger than a spark: people have climbed about her
		var a := lerpf(-1.25, 1.25, k / 13.0)
		_gleam(she * Vector3(sin(a) * 0.50, 0.035 + 0.05 * float(k % 3), -cos(a) * 0.46), size * 0.012, Color(1.0, 0.66, 0.30), 2.2)
	# By night the great moon in the ring lays its own light along the vale.
	var glow := SpotLight3D.new()
	glow.light_color = Color(1.0, 0.66, 0.34)
	glow.spot_range = 560.0
	glow.spot_attenuation = 0.25
	glow.spot_angle = 26.0
	glow.light_specular = 0.6
	add_child(glow)
	glow.look_at_from_position(gate + out * Vector3(92.0, 105.0, -392.0), gate + out * Vector3(10.0, 12.0, -90.0))
	_by_hour.append([glow, 0.0, 6.0])
	# Low mist over the banks.
	for q: Array in [[-1.1, -1.0, 0.75, 0.10], [0.9, -1.3, 0.8, 0.10], [-2.0, -0.4, 0.9, 0.12], [1.5, -0.4, 0.7, 0.10], [-0.2, -1.6, 0.8, 0.08]]:
		_gleam(she * Vector3(q[0], 0.06, q[1]), size * float(q[2]), Color(0.62, 0.72, 0.95), q[3], true)
	# And between the cliffs at the left, one behind the other, so that each stands clear of the next.
	for q: Array in [[116.0, -45.0, 4.0, 62.0, 0.20], [140.0, -30.0, 6.0, 74.0, 0.22], [178.0, -42.0, 26.0, 110.0, 0.20]]:
		_gleam(gate + out * (Basis(Vector3.UP, -deg_to_rad(q[1])) * Vector3(0.0, q[2], -float(q[0]))), q[3], Color(0.74, 0.66, 0.92), q[4], true)
	# Pale air behind her, so that she stands clear of the cliffs.
	_gleam(she * Vector3(-0.5, 0.75, 2.2), size * 2.6, Color(0.80, 0.66, 0.92), 0.20)


## Stones, broken small on the ledge and washed smaller along the water, some of them sunk to their necks.
## Somebody set lanterns up the right-hand hill, all the way to the hall. Nobody is with them.
func _lanterns(gen: BeyondWorldGen) -> void:
	var at: Vector3 = gen.arrivals[&"glasswind_steppe"][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[&"glasswind_steppe"][1]))
	var way := Curve2D.new()
	for q: Vector2 in [Vector2(58, 50), Vector2(68, 66), Vector2(76, 78), Vector2(92, 84), Vector2(100, 98), Vector2(118, 104), Vector2(126, 120)]:
		way.add_point(q)
	var climb := Curve2D.new()      # past the hall and on, up the bare slope
	for q: Vector2 in [Vector2(60, 47), Vector2(64, 60), Vector2(58, 72), Vector2(62, 88), Vector2(55, 102), Vector2(63, 118), Vector2(58, 136), Vector2(72, 158)]:
		climb.add_point(q)
	var stands: Array[Vector3] = []      # ahead, right, how large its light
	for i in 15:
		var p := way.sample_baked(way.get_baked_length() * i / 14.0) + Vector2(sin(i * 5.0), cos(i * 3.0)) * 1.5
		stands.append(Vector3(p.x, p.y, 2.4))
	# And along the way out, over the stones in the river and on toward the city.
	stands.append_array([Vector3(33, 6.0, 2.0), Vector3(39, 10.5, 2.0), Vector3(47.5, 8.0, 2.2), Vector3(54, 12.6, 2.2), Vector3(61, 7.4, 2.4), Vector3(71.5, 11.6, 2.6), Vector3(80, 7.0, 2.8), Vector3(92, 13.5, 3.0),
		Vector3(108, 12.0, 3.4), Vector3(126, 21.0, 3.8), Vector3(146, 28.0, 4.2), Vector3(170, 38.0, 4.8), Vector3(198, 44.0, 5.4), Vector3(230, 52.0, 6.2), Vector3(268, 61.0, 7.0)])
	for i in 6:
		var p := climb.sample_baked(climb.get_baked_length() * (i + 1.5) / 7.5) + Vector2(3.5, 0)
		stands.append(Vector3(p.x, p.y, 3.4))
	var graves := MultiMesh.new()      # and those who never reached the door lie beside the way
	graves.transform_format = MultiMesh.TRANSFORM_3D
	graves.mesh = load(DIR % "wonder_grave")
	graves.instance_count = 26
	for i in 26:
		var p := climb.sample_baked(climb.get_baked_length() * (i / 26.0)) + Vector2(3.0 + 2.2 * sin(i * 4.0), 0.0) * (1.0 if i % 2 == 0 else -1.0)
		var q := at + face * Vector3(p.y, 0, -p.x)
		q.y = gen.drawn_height_at(q.x, q.z) - 0.1
		graves.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(gen.arrivals[&"glasswind_steppe"][1]) + sin(i * 7.0) * 0.5) * Basis(Vector3.BACK, sin(i * 3.0) * 0.18).scaled(Vector3.ONE * (1.5 + 0.9 * absf(sin(i * 5.0)))), q))
	var field := MultiMeshInstance3D.new()
	field.name = "Graves"
	field.multimesh = graves
	field.material_override = _material("wonder_onlooker0", "shimmer")
	field.visibility_range_end = 200.0
	add_child(field)
	# A procession climbs with the lanterns, bowed, one behind the other. It has been climbing for a very long time.
	for kind in 2:
		var bowed := MultiMesh.new()
		bowed.transform_format = MultiMesh.TRANSFORM_3D
		bowed.mesh = load(DIR % ["wonder_onlooker0", "wonder_onlooker3"][kind])
		bowed.instance_count = 7
		for i in 7:
			var along := climb.get_baked_length() * (i * 2 + kind + 0.7) / 14.5
			var p := climb.sample_baked(along)
			var on := climb.sample_baked(along + 2.0) - climb.sample_baked(along - 2.0)
			var q := at + face * Vector3(p.y, 0, -p.x)
			q.y = gen.drawn_height_at(q.x, q.z) - 0.15
			var ahead := face * Vector3(on.y, 0, -on.x)
			bowed.set_instance_transform(i, Transform3D(Basis.looking_at(ahead.normalized()).scaled_local(Vector3.ONE * (2.6 + i * 0.28 + 0.5 * sin(i * 3.0 + kind))), q))
		var walk := MultiMeshInstance3D.new()
		walk.name = "Procession%d" % kind
		walk.multimesh = bowed
		walk.material_override = _material("wonder_onlooker0", "shimmer")
		walk.visibility_range_end = 260.0
		add_child(walk)
	for i in stands.size():
		var p := Vector2(stands[i].x, stands[i].y)
		var q := at + face * Vector3(p.y, 0, -p.x)
		q.y = gen.drawn_height_at(q.x, q.z)
		var post := MeshInstance3D.new()
		post.name = "Lantern"
		post.mesh = load(DIR % "wonder_lantern")
		var tall := post.mesh.get_aabb()
		var s := 0.9 / maxf(tall.size.y, 0.1)
		post.transform = Transform3D(Basis(Vector3.UP, i * 2.0).scaled_local(Vector3.ONE * s), q - Vector3.UP * tall.position.y * s)
		post.material_override = _material("wonder_onlooker0", "shimmer")
		post.visibility_range_end = 120.0
		add_child(post, true)
		_gleam(q + Vector3.UP * 0.55, stands[i].z * 0.42, Color(1.0, 0.60, 0.24), 2.6)      # the flame
		_gleam(q + Vector3.UP * 0.6, stands[i].z, Color(1.0, 0.60, 0.28), 0.45)
		if p.x < 95.0:
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.62, 0.30)
			lamp.light_energy = 0.8
			lamp.omni_range = 5.0 + stands[i].z
			lamp.light_specular = 0.2
			lamp.distance_fade_enabled = true
			lamp.distance_fade_begin = 70.0
			lamp.position = q + Vector3.UP * 1.1
			add_child(lamp)


## A sea of long glass grass on the ledge, down its sides and up the slopes, open where one walks and where water lies.
func _silver_sea(gen: BeyondWorldGen) -> void:
	var at: Vector3 = gen.arrivals[&"glasswind_steppe"][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[&"glasswind_steppe"][1]))
	var lots := {}
	await Pace.on_worker(func() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var drift := FastNoiseLite.new()
		drift.seed = 5
		drift.frequency = 0.05
		for i in 40000:
			var far := i >= 18000
			var a := rng.randf_range(-4.0, 48.0) if not far else rng.randf_range(20.0, 150.0)
			var r := rng.randf_range(-30.0, 34.0) if not far else rng.randf_range(-95.0, 120.0)
			var thick := drift.get_noise_2d(a, r) + 0.34
			if far:      # in drifts, bare between them
				thick = drift.get_noise_2d(a * 1.6, r * 1.6) * 1.6 + 0.08
			if thick < rng.randf() * 0.35 or (far and a < 48.0 and r > -30.0 and r < 34.0):
				continue
			var way := Vector2(a - gen.STAIR_TOP.x, r - gen.STAIR_TOP.y).rotated(-gen.STAIR_TURN)      # along the stair, across it
			if absf(way.y) < (3.4 if way.x > 1.0 else 4.9) + drift.get_noise_2d(a * 6.0, r * 6.0) * 2.5 and way.x > -9.0 and way.x < 24.0:
				continue
			var path := Geometry2D.get_closest_point_to_segment(Vector2(a, r), Vector2(33.0, 8.0), Vector2(82.0, 10.0)).distance_to(Vector2(a, r))      # trodden, from the stair to the water
			if path < 1.5 + drift.get_noise_2d(a * 5.0, r * 5.0) * 1.6:
				continue
			var q := at + face * Vector3(r, 0, -a)
			if gen.river_edge(q.x, q.z) < 0.7 or gen.normal_at(q.x, q.z).y < 0.62:
				continue
			q.y = gen.drawn_height_at(q.x, q.z) - 0.06
			var lip := minf(minf(gen.drawn_height_at(q.x + 0.9, q.z), gen.drawn_height_at(q.x - 0.9, q.z)), minf(gen.drawn_height_at(q.x, q.z + 0.9), gen.drawn_height_at(q.x, q.z - 0.9)))
			if q.y < gen.LIGHT_LEVEL + 0.12 or (gen.river_edge(q.x, q.z) < 6.0 and lip < gen.LIGHT_LEVEL):      # none hangs over the water from the lip of the bank
				continue
			if Vector2(a - 62.5, r - 32.0).length() < 13.0 and a < 70.0:      # low where they stand and drink
				thick -= 0.55
			var tall := rng.randf_range(0.7, 1.4) * (0.75 + thick) * (1.7 if far and (a > 84.0 or absf(r - 9.0) > 30.0) else 1.15 if far else 1.0)
			if tall < 0.3:
				continue
			var wide: bool = far and (a > 84.0 or absf(r - 9.0) > 30.0)
			# In squares, so that what is behind you isn't worked out: 10 to 12 m near the stair, 45 m further off.
			var side := 45.0 if far else 12.0
			var key := Vector3i(int(wide), int(floor(a / side)), int(floor(r / side)) + (100 if far else 0))
			if not lots.has(key):
				lots[key] = []
			lots[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3(tall * 1.15, tall, tall * 1.15)), q)),
		"gate sight: grass", false, get_instance_id())
	if not is_inside_tree():
		return
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/glass_grass.gdshader")
	for key: Vector3i in lots:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = _tuft(6 if key.x == 1 else 15, 0.030 if key.x == 1 else 0.012)
		mm.instance_count = lots[key].size()
		for i in mm.instance_count:
			mm.set_instance_transform(i, lots[key][i])
			mm.set_instance_color(i, _hue(lots[key][i].origin, i))
		var sea := MultiMeshInstance3D.new()
		sea.name = "GlassGrass"
		sea.multimesh = mm
		sea.material_override = m
		sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sea.extra_cull_margin = 1.0      # it sways
		sea.visibility_range_end = 260.0
		add_child(sea, true)
		await get_tree().process_frame


## It stands in patches: silver, rose gone over to seed, blue-green in the damp.
static func _hue(q: Vector3, i: int) -> Color:
	var a := sin(q.x * 0.11 + sin(q.z * 0.07) * 2.0) * 0.5 + sin(q.z * 0.17 - q.x * 0.05) * 0.5
	var c := Color(0.70, 0.78, 0.84)
	c = c.lerp(Color(0.60, 0.30, 0.36), smoothstep(0.15, 0.7, a)).lerp(Color(0.24, 0.44, 0.44), smoothstep(-0.15, -0.7, a))
	return c * (0.70 + 0.45 * fmod(i * 0.618, 1.0))


static func _tuft(blades: int, wide: float) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = blades
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for b in blades:
		var turn := rng.randf() * TAU
		var out := Vector3(cos(turn), 0, sin(turn))
		var side := Vector3(-out.z, 0, out.x).rotated(Vector3.UP, rng.randf_range(-0.8, 0.8)) * wide * rng.randf_range(0.7, 1.3)
		var foot := out * rng.randf_range(0.02, 0.22)
		var tall := rng.randf_range(0.55, 1.0)
		var lean := rng.randf_range(0.08, 0.42)
		var p: Array[Vector3] = []
		var v: Array[float] = []
		for k in 3:
			var f := k * 0.42
			var mid := foot + Vector3.UP * tall * f * (1.0 - 0.15 * lean * f) + out * lean * f * f
			var w: float = [0.12, 1.0, 0.55][k]      # it springs from a thin foot below the ground
			if k == 0:
				mid -= Vector3.UP * 0.16
			p.append_array([mid - side * w, mid + side * w])
			v.append_array([f, f])
		p.append(foot + Vector3.UP * tall * (1.0 - 0.25 * lean) + out * lean)
		v.append(1.0)
		var chance := rng.randf()
		for i: int in ([0, 1, 2, 1, 3, 2, 2, 3, 4, 3, 5, 4, 4, 5, 6] if blades > 6 else [0, 1, 2, 1, 3, 2, 2, 3, 6]):
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0.5 if i == 6 else float(i % 2), v[i]))
			st.set_uv2(Vector2(chance, 0))
			st.set_color(Color.WHITE)
			st.add_vertex(p[i])
	return st.commit()


func _shingle(line: Array[Vector3], gen: BeyondWorldGen) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var at: Vector3 = gen.arrivals[&"glasswind_steppe"][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[&"glasswind_steppe"][1]))
	var lots: Array[Array] = [[], [], [], [], [], [], [], []]
	for i in 3400:
		var q: Vector3
		var size := 0.10 + 0.55 * pow(rng.randf(), 3.5)
		if i < 330:      # in drifts on the ledge and down its face, thickest at the sides of the way
			var d := rng.randf_range(8.0, 40.0)
			var heap := sin(d * 1.3) * 2.0
			q = at + face * Vector3(d * 0.22 + (heap + rng.randfn(0.0, 1.5)) + (4.0 if i % 2 == 0 else -4.0) * rng.randf_range(0.5, 1.6), 0, -d)
			size *= 1.0 + 0.9 * smoothstep(16.0, 24.0, d)
			size *= 0.7
			var off := absf((q - at).dot(face * Vector3(cos(0.26), 0, sin(0.26))))      # none in the middle of the view, nor on the way down
			if off < 6.0 and d < 21.0:      # the landing lies bare
				continue
			if off < 3.4 or d < 21.0:
				size = minf(size, 0.20 if off < 3.4 else 0.45)
		elif i >= 1000:      # pebbles: trodden out to the sides of the path, washed up along the shore, more here, fewer there
			size = 0.035 + 0.15 * pow(rng.randf(), 2.6)
			if i % 3 > 0:
				var d := rng.randf_range(33.0, 84.0)
				var beside := (0.7 + absf(rng.randfn(0.0, 0.9))) * (1.0 if rng.randf() < 0.5 else -1.0)
				if rng.randf() > 0.45 + 0.55 * sin(d * 1.9 + (2.0 if beside > 0.0 else 0.0)):
					continue
				if absf(beside) < 0.9:
					size = minf(size, 0.06)
				q = at + face * Vector3(lerpf(8.0, 10.0, (d - 33.0) / 49.0) + beside, 0, -d)
			else:
				var by := Vector2(rng.randf_range(38.0, 84.0), rng.randf_range(-10.0, 34.0))
				q = at + face * Vector3(by.y, 0, -by.x)
				var edge: float = gen.river_edge(q.x, q.z)
				if edge < -0.3 or edge > 1.7 * rng.randf():
					continue
		elif i >= 620:      # fallen from the crags, lying in runs down the two hills
			var run := rng.randi_range(0, 8)
			var down := rng.randf()
			var top: Vector2 = [Vector2(122, 112), Vector2(108, 122), Vector2(92, 118), Vector2(76, 104), Vector2(62, 92), Vector2(60, -62), Vector2(48, -52), Vector2(74, -56), Vector2(136, 92)][run]
			var foot: Vector2 = [Vector2(96, 78), Vector2(84, 88), Vector2(70, 72), Vector2(56, 66), Vector2(44, 58), Vector2(52, -26), Vector2(38, -24), Vector2(72, -26), Vector2(118, 74)][run]
			var p := top.lerp(foot, down) + Vector2(rng.randfn(0.0, 2.2 + 3.5 * down), rng.randfn(0.0, 2.2 + 3.5 * down))
			q = at + face * Vector3(p.y, 0, -p.x)
			size = 0.25 + 2.3 * pow(rng.randf(), 4.0) * (0.5 + down) * (1.0 if p.y > 0.0 else 0.45)
			if gen.river_edge(q.x, q.z) < 1.0 or Trails.near_trail(q.x, q.z, 2.0 + size):
				continue
		else:
			var k := rng.randi_range(1, line.size() - 2)
			var on := (line[k + 1] - line[k - 1]) * Vector3(1, 0, 1)
			q = line[k] + Vector3(-on.z, 0, on.x).normalized() * (line[k].y + rng.randfn(1.2, 1.1)) * (1.0 if rng.randf() < 0.5 else -1.0)
			size *= 1.8
			var by := face.inverse() * (q - at)
			if size > 0.5 and Vector2(-by.z - 47.0, by.x - 10.0).length() < 9.0:      # (nothing lumpish beside the way)
				continue
		q.y = gen.drawn_height_at(q.x, q.z) - size * 0.2
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)))
		lots[rng.randi() % 5 if size < 0.55 else 5 + rng.randi() % 3].append(Transform3D(b.scaled_local(Vector3.ONE * size * (1.0 if size < 0.55 else 1.15)), q))
	var steps: Array[Vector3] = [Vector3(38.6, 9.4, 1.0), Vector3(40.6, 10.0, 1.15), Vector3(42.7, 9.4, 1.0), Vector3(44.8, 10.1, 1.2), Vector3(46.8, 9.6, 1.0),
		Vector3(61.6, 9.8, 1.0), Vector3(63.7, 9.2, 1.2), Vector3(65.9, 9.9, 1.05), Vector3(68.0, 9.2, 1.2), Vector3(70.1, 9.8, 1.0)]      # flat stones where one crosses
	var slabs: Array[Vector3] = []
	for i in 15:      # and worn slabs in the grass, two abreast, from the crossing to the pool
		var d := 47.6 + i * 0.95 + 0.25 * sin(i * 5.0)
		slabs.append(Vector3(d, 8.7 + (d - 47.0) * 0.10 + (0.42 if i % 2 == 0 else -0.42) + 0.14 * sin(i * 2.3), 0.44 + 0.16 * absf(sin(i * 3.7))))
	for i in slabs.size():
		var q := at + face * Vector3(slabs[i].y, 0, -slabs[i].x)
		q.y = gen.drawn_height_at(q.x, q.z) - 0.06
		lots[5 + i % 3].append(Transform3D(Basis(Vector3.UP, i * 1.9).scaled_local(Vector3(slabs[i].z, 0.13, slabs[i].z) * 1.25), q))
	for i in steps.size():
		var q := at + face * Vector3(steps[i].y, 0, -steps[i].x)
		q.y = maxf(gen.LIGHT_LEVEL, gen.drawn_height_at(q.x, q.z)) - 0.10
		lots[i % 5].append(Transform3D(Basis(Vector3.UP, i * 1.9).scaled_local(Vector3(steps[i].z, 0.42, steps[i].z)), q))
	# Laid in squares and by size, each told how large its stones are: Godot takes a whole group to be as near as its
	# nearest corner and its stones to be as large as the mesh. All of them in one group, every pebble was drawn with
	# 1,280 triangles however far off, 2.8 ms of a frame on Noah's card.
	for k in 8:
		var mesh: Mesh = load(DIR % ("wonder_crag%d" % (k - 5))) if k > 4 else BeyondRocks.boulder(900 + k, k % BeyondRocks.Cut.size(), _material("scree", "shimmer"))
		var faces := PackedVector3Array()
		var groups := {}      # [size, square] -> stones
		for t: Transform3D in lots[k]:
			var b := t.basis
			if b.x.length() > b.y.length() * 1.5 or k > 4:      # the flat ones carry one over
				if faces.is_empty():
					faces = mesh.get_faces()
				_solid.append_array(t * faces)
			var size := b.x.length()
			var kind := 0 if size < 0.1 else 1 if size < 0.3 else 2
			var side := 18.0 if kind == 0 else 32.0 if kind == 1 else 45.0
			var by := face.inverse() * (t.origin - at)
			var key := Vector3i(kind, floori(by.x / side), floori(by.z / side))
			groups.get_or_add(key, []).append(t)
		for key: Vector3i in groups:
			var some: Array = groups[key]
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			mm.instance_count = some.size()
			var largest := 0.0
			for i in some.size():
				mm.set_instance_transform(i, some[i])
				largest = maxf(largest, (some[i] as Transform3D).basis.x.length())
			var mi := MultiMeshInstance3D.new()
			mi.name = "Shingle"
			if k > 4:
				mi.material_override = _material("scree", "shimmer")
			mi.multimesh = mm
			mi.lod_bias = largest
			if key.x == 0:      # the smallest pebbles, half sunk in the ground
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.visibility_range_end = 150.0 if key.x == 0 else 280.0
			add_child(mi, true)


## What belongs to the way out through the ring: the stair, the light that comes in, a skeleton, the lamps of the
## dead city, and what swims through the air.
func _opening(pieces: Array, gen: BeyondWorldGen) -> void:
	var at: Vector3 = gen.arrivals[&"glasswind_steppe"][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[&"glasswind_steppe"][1]))
	var here := func(ahead: float, up: float, right: float) -> Vector3: return at + face * Vector3(right, up, -ahead)
	var got: Array[Mesh] = []
	await Pace.on_worker(func() -> void:
		for n: String in ["wonder_broken_stair", "vertebra", "rib", "place_leviathan_skull"]:
			got.append(load(DIR % n))
		load(DIR % "wonder_ring_terrace"), "gate sight: opening", false, get_instance_id())
	if not is_inside_tree() or got.size() < 4:
		return
	var stair := MeshInstance3D.new()
	stair.name = "Stair"
	stair.mesh = got[0]
	stair.material_override = _material("wonder_broken_stair", "shimmer")
	stair.transform = Transform3D(face * Basis(Vector3.UP, -gen.STAIR_TURN), here.call(gen.STAIR_TOP.x - 0.9, 0.06, gen.STAIR_TOP.y - 0.28))
	stair.visibility_range_end = 400.0
	add_child(stair)
	var landing := MeshInstance3D.new()
	landing.name = "Landing"
	landing.mesh = load(DIR % "wonder_ring_terrace")
	var signs := ShaderMaterial.new()
	signs.shader = preload("res://art/shaders/sign_terrace.gdshader")
	signs.set_shader_parameter("rock_paint", Monuments.ROCK)
	signs.set_shader_parameter("rock_relief", Monuments.ROCK_RELIEF)
	if not pieces.is_empty() and pieces[0][0] == "wonder_weeper":
		var o: Vector3 = pieces[0][1].origin
		signs.set_shader_parameter("she", Vector4(o.x, o.y, o.z, (pieces[0][1] as Transform3D).basis.x.length()))
		var rain := ShaderMaterial.new()      # she stands a second time in the rain between the flags
		rain.shader = preload("res://art/shaders/sign_mirror.gdshader")
		rain.render_priority = -2
		rain.set_shader_parameter("giant", Vector4(o.x, o.y, o.z, 1.0))
		rain.set_shader_parameter("sky", Color(0.46, 0.34, 0.60))
		signs.next_pass = rain
		_by_hour.append([rain, 1.0, 0.10])
	landing.material_override = signs
	_signs = signs
	landing.transform = stair.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.03, 3.4))
	landing.visibility_range_end = 200.0
	add_child(landing)
	var ramp := [Vector3(-3.0, 0.0, 0.3), Vector3(3.0, 0.0, 0.3), Vector3(-3.0, -9.3, -18.3), Vector3(3.0, -9.3, -18.3)]      # one walks up it as on a slope
	for k: int in [0, 1, 2, 1, 3, 2]:
		_solid.append(stair.transform * (ramp[k] as Vector3))
	# Its backbone lies in the grass behind the skull.
	var spine := Curve3D.new()
	for q: Vector2 in [Vector2(89, 10), Vector2(101, 1), Vector2(117, -3), Vector2(134, 4), Vector2(148, 18), Vector2(158, 34)]:
		var w: Vector3 = here.call(q.x, 0.0, q.y)
		spine.add_point(Vector3(w.x, gen.drawn_height_at(w.x, w.z), w.z), Vector3.ZERO, Vector3.ZERO)
	var bones: Array[Array] = [[]]
	var d := 3.0
	var n := 0
	while d < spine.get_baked_length():
		var f := d / spine.get_baked_length()
		var p := spine.sample_baked(d)
		var on := (spine.sample_baked(minf(d + 1.0, spine.get_baked_length())) - spine.sample_baked(d - 1.0)).normalized()
		var size := lerpf(4.2, 0.9, f * f)
		p.y = gen.drawn_height_at(p.x, p.z) + size * 0.25
		bones[0].append(Transform3D(Basis.looking_at(on) * Basis(Vector3.BACK, sin(n * 1.7) * 0.16).scaled(Vector3.ONE * size), p))
		d += size * 1.25
		n += 1
	for k in 1:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = got[k + 1]
		mm.instance_count = bones[k].size()
		var hull := (load(DIR % (["vertebra", "rib"][k] + "_shape")) as ConcavePolygonShape3D).get_faces()
		for i in bones[k].size():
			mm.set_instance_transform(i, bones[k][i])
			_solid.append_array((bones[k][i] as Transform3D) * hull)
		var mi := MultiMeshInstance3D.new()
		mi.name = ["Spine", "Ribs"][k]
		mi.multimesh = mm
		mi.material_override = _material("place_leviathan_skull", "shimmer")
		mi.visibility_range_end = 650.0
		add_child(mi)
	await Pace.rest("gate sight: bones")
	if not is_inside_tree():
		return
	# Evening light, whatever the hour, comes in through the ring from over the lake.
	const GOLD := Color(1.0, 0.70, 0.40)
	var beam := SpotLight3D.new()
	beam.name = "Beam"
	beam.light_color = GOLD
	beam.light_energy = 36.0
	beam.spot_range = 460.0
	beam.spot_attenuation = 0.35
	beam.spot_angle = 11.5
	beam.spot_angle_attenuation = 0.6
	beam.shadow_enabled = true
	beam.light_specular = 0.2
	_by_hour.append([beam, 85.0, 10.0])
	beam.shadow_bias = 0.2
	beam.distance_fade_enabled = true
	beam.distance_fade_begin = 480.0
	beam.distance_fade_length = 60.0
	beam.look_at_from_position(here.call(372.0, 104.0, 88.0), here.call(86.0, -6.0, 30.0))
	add_child(beam)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var count := 0
	for s: Array in [[150.0, 96.0, 26.0, 16.0], [118.0, 110.0, 6.0, 11.0], [170.0, 128.0, 62.0, 13.0], [84.0, 84.0, 14.0, 7.0], [101.0, 124.0, 49.0, 15.0]]:      # shafts: [where each lands, how high it starts, right, how wide]
		var from: Vector3 = here.call(380.0, s[1], 92.0 + (float(s[2]) - 24.0) * 0.9)
		var to: Vector3 = here.call(s[0], -9.0, s[2])
		for k in 4:
			st.set_uv(Vector2(k % 2, k / 2))
			st.set_uv2(Vector2(s[3], s[0]))
			st.set_normal((to - from).normalized())
			st.add_vertex(from if k < 2 else to)
		for k: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(count + k)
		count += 4
	var shafts := MeshInstance3D.new()
	shafts.name = "Shafts"
	shafts.mesh = st.commit()
	var m := ShaderMaterial.new()
	m.shader = preload("res://art/shaders/light_shaft.gdshader")
	m.set_shader_parameter("colour", GOLD)
	shafts.material_override = m
	_shafts = m
	shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shafts.extra_cull_margin = 30.0
	shafts.visibility_range_end = 900.0
	add_child(shafts)
	# Somebody still lights the lamps in the city.
	for p: Array in pieces:
		if p[0] != "wonder_dead_city":
			continue
		var rng := RandomNumberGenerator.new()
		rng.seed = 11
		var lamps := MultiMesh.new()
		lamps.transform_format = MultiMesh.TRANSFORM_3D
		lamps.mesh = QuadMesh.new()
		lamps.instance_count = 110
		for i in 110:
			var tower: Array = [[-0.02, 0.02, 1.42, 0.118], [0.20, -0.05, 1.02, 0.085], [-0.24, 0.06, 0.90, 0.090], [0.41, 0.05, 0.66, 0.075], [-0.46, -0.04, 1.16, 0.068], [0.63, -0.02, 0.80, 0.058], [-0.66, 0.06, 0.42, 0.080]][rng.randi() % 7]      # as in the sculpt: x, z, height, radius
			var spot := Vector3(tower[0] + tower[3] * rng.randf_range(-0.55, 0.55), float(tower[2]) * (floorf(rng.randf_range(1.0, 6.0)) + 0.5) / 9.0, -float(tower[1]) - float(tower[3]) * 1.15)
			lamps.set_instance_transform(i, (p[1] as Transform3D) * Transform3D(Basis.from_scale(Vector3(1.0, 1.5, 1.0) * rng.randf_range(0.012, 0.022)), spot))
		var glow := ShaderMaterial.new()
		glow.shader = preload("res://art/shaders/sight_glow.gdshader")
		glow.set_shader_parameter("colour", Color(1.0, 0.74, 0.40))
		glow.set_shader_parameter("strength", 2.2)
		_windows = glow
		var li := MultiMeshInstance3D.new()
		li.name = "Lamps"
		li.multimesh = lamps
		li.material_override = glow
		li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		li.visibility_range_end = SEEN
		add_child(li)
	await _carved(pieces, gen.arrivals[&"glasswind_steppe"][0])
	if not is_inside_tree():
		return
	var middle: Vector3 = here.call(372.0, 84.0, 88.0)
	var solid: Array[Array] = []
	for p: Array in pieces:
		if (p[1] as Transform3D).origin.distance_to(middle) < 330.0:
			solid.append([p[1], (load(DIR % p[0]) as Mesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]])
	await Pace.on_worker(func() -> void: _course = open_air(middle, solid, gen))
	if not is_inside_tree():
		return
	_swim(middle, float(gen.arrivals[&"glasswind_steppe"][1]))


## The cliffs on the left were dwelt in once, floor above floor, and here and there somebody still has a lamp lit.
func _carved(pieces: Array, gate: Vector3) -> void:
	var cliffs: Array[Array] = []
	for p: Array in pieces:
		if p[0] == "rim_buttress" and cliffs.size() < 2:
			cliffs.append([p[1], (load(DIR % p[0]) as Mesh).surface_get_arrays(0)])
	var lit: Array[Transform3D] = []
	await Pace.on_worker(func() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 31
		for c: Array in cliffs:
			var t: Transform3D = c[0]
			var v: PackedVector3Array = c[1][Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = c[1][Mesh.ARRAY_NORMAL]
			var got := 0
			for tried in 9000:
				var i := rng.randi() % v.size()
				var at := t * v[i]
				if at.y < gate.y + 7.0 or at.y > gate.y + 88.0 or fposmod(at.y, 7.0) > 0.9:
					continue
				var out := (t.basis * n[i]).normalized()
				if absf(out.y) > 0.42 or out.dot(((gate - at) * Vector3(1, 0, 1)).normalized()) < 0.45:
					continue
				if sin(at.y * 0.11 + at.x * 0.045) + sin(at.z * 0.06 + at.y * 0.05) < -0.3:      # whole quarters have gone dark
					continue
				var near := false
				for o in lit:
					near = near or o.origin.distance_squared_to(at) < 14.0
				if near:
					continue
				out.y = 0.0
				out = out.normalized()
				lit.append(Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out).scaled_local(Vector3(0.75, 1.0, 1.0) * rng.randf_range(0.9, 1.7)), Vector3(at.x, roundf(at.y / 7.0) * 7.0, at.z) + out * 0.35))
				got += 1
				if got >= 80:
					break)
	if not is_inside_tree() or lit.is_empty():
		return
	var pane := SurfaceTool.new()      # a doorway with a round head
	pane.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rim: Array[Vector3] = [Vector3(-0.5, -1.1, 0), Vector3(-0.5, 0.5, 0), Vector3(-0.32, 0.86, 0), Vector3(0, 1.0, 0), Vector3(0.32, 0.86, 0), Vector3(0.5, 0.5, 0), Vector3(0.5, -1.1, 0)]
	for k in range(1, rim.size() - 1):
		for q in [rim[0], rim[k], rim[k + 1]]:
			pane.add_vertex(q)
	var warm := StandardMaterial3D.new()
	warm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	warm.albedo_color = Color(2.1, 1.15, 0.46)
	warm.vertex_color_use_as_albedo = true
	_lay(pane.commit(), lit, warm, "CliffWindows", SEEN)


## What the skeleton by the water was, another of its kind still is: nothing but bones, winding through the air round her.
const JOINTS := 62
const BONE := 1.36      # how much of a vertebra's size its body is long
const NECK := 0.13      # of its length; no ribs there
var _bones: Array[MultiMesh] = []
var _skull: MeshInstance3D
var _swims := Vector3.ZERO
var _way := 0.0
var _course := PackedVector2Array()      # its round: how far out and how high at each of ROUND bearings

const ROUND := 96
const OUT := 12      # lanes, 6 m apart, the innermost at 40 m
const UP := 17       # floors, 8 m apart, the lowest 24 m below the middle

## A round through the open air about `middle`: as near the old one as rock and hills allow, with room for its ribs on every side.
static func open_air(middle: Vector3, solid: Array[Array], gen: BeyondWorldGen) -> PackedVector2Array:
	var shut := PackedByteArray()
	shut.resize(ROUND * OUT * UP)
	for a in ROUND:
		for o in OUT:
			var top := -INF
			for q: Vector2 in [Vector2.ZERO, Vector2(13, 0), Vector2(-13, 0), Vector2(0, 13), Vector2(0, -13)]:
				var at := Vector2(middle.x, middle.z) + Vector2.from_angle(TAU * a / ROUND) * (40.0 + o * 6.0) + q
				top = maxf(top, gen.height_at(at.x, at.y))
			for u in UP:
				if middle.y - 24.0 + u * 8.0 < top + 13.0:
					shut[(a * OUT + o) * UP + u] = 1
	for p: Array in solid:
		var t: Transform3D = p[0]
		for v: Vector3 in p[1]:
			var at := t * v - middle
			var r := Vector2(at.x, at.z).length()
			if r < 24.0 or r > 122.0 or at.y < -40.0 or at.y > 120.0:
				continue
			var a0 := roundi(atan2(at.z, at.x) / TAU * ROUND)
			var o0 := roundi((r - 40.0) / 6.0)
			var u0 := roundi((at.y + 24.0) / 8.0)
			var wide := ceili(12.0 / (r * TAU / ROUND))
			if u0 >= 0 and u0 < UP and o0 >= 0 and o0 < OUT and shut[(posmod(a0, ROUND) * OUT + o0) * UP + u0] == 2:
				continue
			for a in range(a0 - wide, a0 + wide + 1):
				for o in range(maxi(o0 - 2, 0), mini(o0 + 3, OUT)):
					for u in range(maxi(u0 - 1, 0), mini(u0 + 2, UP)):
						var i := (posmod(a, ROUND) * OUT + o) * UP + u
						shut[i] = maxi(shut[i], 1)
			if u0 >= 0 and u0 < UP and o0 >= 0 and o0 < OUT:      # so that the next corner here need not be laid out again
				shut[(posmod(a0, ROUND) * OUT + o0) * UP + u0] = 2
	# The easiest way round, twice, so that the end meets the beginning.
	var cost := PackedFloat32Array()
	cost.resize(OUT * UP)
	var came := PackedInt32Array()
	came.resize(ROUND * 2 * OUT * UP)
	for k in ROUND * 2:
		var next := PackedFloat32Array()
		next.resize(OUT * UP)
		for o in OUT:
			for u in UP:
				var least := INF
				var from := 0
				for b in range(maxi(o - 1, 0), mini(o + 2, OUT)):
					for c in range(maxi(u - 1, 0), mini(u + 2, UP)):
						var w := cost[b * UP + c] + 0.5 * absi(b - o) + 0.9 * absi(c - u)
						if w < least:
							least = w
							from = b * UP + c
				var i := (k % ROUND * OUT + o) * UP + u
				next[o * UP + u] = least + absf(o - 6.0) * 0.25 + absf(u * 8.0 - 24.0 - 12.0 * sin(TAU * k / ROUND * 3.0)) * 0.05 + (60.0 if shut[i] else 0.0)
				came[(k * OUT + o) * UP + u] = from
		cost = next
	var at := 0
	for i in cost.size():
		if cost[i] < cost[at]:
			at = i
	var line := PackedVector2Array()
	line.resize(ROUND)
	for k in range(ROUND * 2 - 1, ROUND / 2 - 1, -1):
		if k < ROUND + ROUND / 2:
			line[k % ROUND] = Vector2(40.0 + (at / UP) * 6.0, (at % UP) * 8.0 - 24.0)
		at = came[k * OUT * UP + at]
	for again in 3:
		var soft := line.duplicate()
		for k in ROUND:
			soft[k] = (line[k - 2] + line[k - 1] * 2.0 + line[k] * 3.0 + line[(k + 1) % ROUND] * 2.0 + line[(k + 2) % ROUND]) / 9.0
		line = soft
	return line


func _swim(middle: Vector3, yaw: float) -> void:
	_swims = middle
	_way = -yaw + 4.0      # so that it is in sight when one arrives
	for k in 2:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = load(DIR % ["vertebra", "rib"][k])
		mm.instance_count = JOINTS * (k + 1)
		_bones.append(mm)
		var mi := MultiMeshInstance3D.new()
		mi.name = ["SwimmerSpine", "SwimmerRibs"][k]
		mi.multimesh = mm
		mi.material_override = _material("place_leviathan_skull", "shimmer")
		mi.position = middle
		mi.custom_aabb = AABB(Vector3(-125, -40, -125), Vector3(250, 160, 250))
		mi.visibility_range_end = 700.0
		add_child(mi)
	_skull = MeshInstance3D.new()
	_skull.name = "SwimmerSkull"
	_skull.mesh = load(DIR % "place_leviathan_skull")
	_skull.material_override = _material("place_leviathan_skull", "shimmer")
	_skull.visibility_range_end = 700.0
	add_child(_skull)
	for s: float in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		eye.mesh = QuadMesh.new()
		(eye.mesh as QuadMesh).size = Vector2.ONE * 0.9
		var g := ShaderMaterial.new()
		g.shader = preload("res://art/shaders/sight_glow.gdshader")
		g.set_shader_parameter("colour", Color(0.45, 0.95, 1.0))
		g.set_shader_parameter("strength", 1.6)
		eye.material_override = g
		eye.position = Vector3(s * 0.42, 1.1, -0.35)
		_skull.add_child(eye)
	_writhe()


func _swim_at(a: float) -> Vector3:
	var t := Time.get_ticks_msec() * 0.001
	var k := fposmod(a / TAU, 1.0) * ROUND
	var i := int(k)
	var q := _course[i % ROUND].cubic_interpolate(_course[(i + 1) % ROUND], _course[posmod(i - 1, ROUND)], _course[(i + 2) % ROUND], k - i)
	var r := q.x + 4.0 * sin(a * 7.0 - t * 0.5)
	return Vector3(cos(a) * r, q.y + 2.6 * sin(a * 9.0 - t * 0.8), sin(a) * r)


## Joint sits on joint: each step back along its way is as long as the two bones that meet there.
func _writhe() -> void:
	var a := _way
	var p := _swim_at(a)
	var before := _swim_at(a + 0.05)
	var ahead := Basis.looking_at(before - _swim_at(a - 0.05)).scaled(Vector3.ONE * 4.2)
	_skull.transform = Transform3D(ahead, _swims + p - ahead * Vector3(0, 1.2, 0.9))      # the neck goes in at the back of it
	var pace := before.distance_to(p) / 0.05      # metres to a radian, here
	var last := 2.2
	for i in JOINTS:
		var f := float(i) / JOINTS
		var size := lerpf(2.9, 0.55, pow(f, 1.6)) * lerpf(0.66, 1.0, smoothstep(0.0, 0.26, f))      # a slim neck, a broad back, a long thin tail
		var step := (size + last) * 0.5 * BONE
		last = size
		before = p
		var back := step / pace
		p = _swim_at(a - back)
		pace = lerpf(pace, maxf(before.distance_to(p) / back, 20.0), 0.7)
		a -= back
		var on := (before - _swim_at(a - back)).normalized()
		var face := Basis.looking_at(on)
		_bones[0].set_instance_transform(i, Transform3D(face.scaled(Vector3.ONE * size), p))
		var along := clampf((f - NECK) / (0.74 - NECK), 0.0, 1.0)
		var tall := 5.4 * pow(sin(along * PI), 0.6) if along > 0.0 and along < 1.0 else 0.001
		for k in 2:      # the ribs hang from it and close below
			var out := face.x * (1.0 if k == 0 else -1.0)
			var rib := Basis(on * (1.0 if k == 0 else -1.0), -face.y, -out)
			_bones[1].set_instance_transform(i * 2 + k, Transform3D(rib.scaled(Vector3.ONE * tall), p + out * tall * 0.62 + face.y * size * 0.2))


## Where one walks from the landing to the river (ahead, right): nothing sharp grows there.
static func _on_steps(p: Vector2) -> bool:
	var a := Vector2(14, 3)
	for b: Vector2 in [Vector2(40, 6), Vector2(50, 7.5), Vector2(61, 11)]:
		if Geometry2D.get_closest_point_to_segment(p, a, b).distance_to(p) < 3.4:
			return true
		a = b
	return false


## Crystals have grown where the light washes the banks, taller the nearer her feet.
func _druses(line: Array[Vector3], gen: BeyondWorldGen) -> void:
	var grown: Array[ArrayMesh] = []
	await Pace.on_worker(func() -> void:
		for k in 4:
			grown.append(CrystalCluster.build(9100 + k * 13, 9.0, 0.5)), "gate sight: crystals", false, get_instance_id())
	if not is_inside_tree() or grown.size() < 4:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var lots: Array[Array] = [[], [], [], []]
	var at: Vector3 = gen.arrivals[&"glasswind_steppe"][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[&"glasswind_steppe"][1]))
	for i in 90:      # small ones in clumps on the ledge, at both sides of the steps
		var clump := i % 9
		var d := 9.0 + clump * 2.6 + rng.randfn(0.0, 0.6)
		var aside := d * 0.27 + (1.0 if clump % 2 == 0 else -1.0) * (3.6 + 1.4 * sin(clump * 2.1)) + rng.randfn(0.0, 0.7)
		var q := at + face * Vector3(aside, 0, -d)
		if d < 18.5:      # none on the flagstones
			continue
		if _on_steps(Vector2(d, aside)):
			continue
		var small := 0.022 + 0.055 * pow(rng.randf(), 2.0)
		q.y = gen.drawn_height_at(q.x, q.z) - small * 0.6
		lots[rng.randi() % 3].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled_local(Vector3.ONE * small), q))
	for i in 58:
		var f := pow(rng.randf(), 1.2)
		var k := clampi(int(f * line.size()), 1, line.size() - 2)
		var on := (line[k + 1] - line[k - 1]) * Vector3(1, 0, 1)
		var size := lerpf(0.42, 0.13, sqrt(f)) * rng.randf_range(0.5, 1.4)
		var q := line[k] + Vector3(-on.z, 0, on.x).normalized() * (line[k].y + rng.randf_range(1.0, 3.2) + size * 3.0) * (1.0 if i % 2 == 0 else -1.0)
		var from := face.inverse() * (q - at)
		if _on_steps(Vector2(-from.z, from.x)) or gen.river_edge(q.x, q.z) < 0.5 or Trails.near_trail(q.x, q.z, 2.0 + size * 3.0):
			continue
		q.y = gen.drawn_height_at(q.x, q.z) - size * 0.6
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.15, 0.15), rng.randf() * TAU, rng.randf_range(-0.15, 0.15)))
		lots[rng.randi() % 4].append(Transform3D(b.scaled_local(Vector3.ONE * size), q))
	for k in 4:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = grown[k]
		mm.instance_count = lots[k].size()
		for i in lots[k].size():
			mm.set_instance_transform(i, lots[k][i])
			if (lots[k][i] as Transform3D).basis.x.length() > 0.25:
				var hull := (lots[k][i] as Transform3D) * grown[k].get_faces()
				_solid.append_array(hull)
		var mi := MultiMeshInstance3D.new()
		mi.name = "Druse%d" % k
		mi.multimesh = mm
		mi.material_override = CrystalCluster.material(["blue", "teal", "violet", "blue"][k])
		mi.visibility_range_end = 420.0
		add_child(mi)
		await Pace.rest("gate sight: crystals")


## The lake lies black and still about the hands. What lies on it are lights one can see: those in the hands, and the lit
## huts on the toad's back (1.6 tells the shader which).
func _still_water(pieces: Array, gate: Vector3) -> void:
	var lake: ShaderMaterial = load("res://art/materials/water_lake.tres")
	lake.set_shader_parameter("fen", Vector3(gate.x, gate.z, 210.0))
	var lights: Array[Vector4] = []
	var glow: Array = GLOWS.mire.giant_hand
	for p: Array in pieces.slice(0, 4):
		if p[0] != "giant_hand" and p[0] != "wonder_fen_toad":
			continue
		var at: Vector3 = (p[1] as Transform3D) * (Vector3(0.03, 1.03, -0.15) if p[0] == "wonder_fen_toad" else (glow[0] as Vector3))
		lights.append(Vector4(at.x, at.y, at.z, 1.6 if p[0] == "wonder_fen_toad" else 1.0))
	while lights.size() < 4:
		lights.append(Vector4(gate.x, 40.0, gate.z, 0.0))
	lake.set_shader_parameter("fen_lights", lights)


## Snow, or burnt rubble with fire still under it, blown and fallen against its foot.
func _bank(on: Transform3D, region: String, gen: BeyondWorldGen) -> void:
	const ROUND := 40
	const RINGS := 9
	var size := on.basis.x.length()
	var how: Array = BANKS[region]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seed_ := on.origin.x * 0.37
	for k in RINGS + 1:
		for i in ROUND + 1:
			var a := TAU * i / ROUND
			var f := float(k) / RINGS
			var lobe := 1.0 + 0.22 * sin(a * 2.0 + seed_) + 0.13 * sin(a * 5.0 + seed_ * 3.0)
			var q := Vector2(on.origin.x, on.origin.z) + Vector2.from_angle(a) * size * float(how[1]) * lobe * f
			var up := size * float(how[2]) * pow(1.0 - f, 1.3) * (1.0 + 0.35 * sin(a + seed_ * 2.0) + float(how[3]) * sin(a * 7.0 + f * 9.0 + seed_) * f * (1.0 - f) * 4.0) - 0.35 * f * f
			st.set_color(Color.WHITE)
			st.set_smooth_group(0)
			st.add_vertex(Vector3(q.x, gen.drawn_height_at(q.x, q.y) + up, q.y))
	for k in RINGS:
		for i in ROUND:
			var o := k * (ROUND + 1) + i
			for at: int in [o, o + ROUND + 1, o + 1, o + 1, o + ROUND + 1, o + ROUND + 2]:
				st.add_index(at)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Bank"
	mi.mesh = st.commit()
	if not _stones.has("bank " + region):
		var m: ShaderMaterial = (stone(region) if region == "frost" else _material(BANKS[region][0], region)).duplicate()
		for q: Array in how[4]:
			m.set_shader_parameter(q[0], q[1])
		_stones["bank " + region] = m
	mi.material_override = _stones["bank " + region]
	mi.visibility_range_end = 650.0
	add_child(mi, true)
	_solid.append_array(mi.mesh.get_faces())


## What is left of the paved way from the court to the greatest of them: broad old slabs, close at first,
## then in ones and twos, in the gate's own stone.
## Where the old way begins, what it makes for and how long it is; nothing where there is none.
static func way_ends(pieces: Array, gen: BeyondWorldGen, spawn: StringName) -> Array:
	var gate: Vector3 = gen.arrivals[spawn][0]
	var goal := Vector3.INF
	var most := 0.0
	for p: Array in pieces:
		var far := Vector2(p[1].origin.x - gate.x, p[1].origin.z - gate.z).length()
		if far > 38.0 and far < 120.0 and float(p[2]) > most:
			most = p[2]
			goal = p[1].origin
	if not pieces.is_empty() and pieces[0][0] in GIANTS:
		var there: Vector3 = pieces[0][1].origin - gate
		var far := Vector2(there.x, there.z).length()
		goal = gate + there * (minf(far, 118.0) / far)
		most = 14.0
	if not goal.is_finite():
		return []
	var from := Vector2(gate.x, gate.z) - Vector2(sin(gen.arrivals[spawn][1]), cos(gen.arrivals[spawn][1])) * (9.0 if spawn == &"glasswind_steppe" else 3.0)
	var to := Vector2(goal.x, goal.z)
	var run := from.distance_to(to) - minf(most, 14.0)
	return [from, to, run]


## The old way from the gate to the sight, a corner every few metres (never more than 16, as many as the shader takes).
static func way_line(from: Vector2, to: Vector2, run: float, salt: int) -> PackedVector2Array:
	var on := (to - from).normalized()
	var over := Vector2(-on.y, on.x)
	var line := PackedVector2Array()
	for i in 16:
		var d := run * i / 15.0
		line.append(from + on * d + over * sin(d * 0.075 + salt * 0.2) * 4.0 * smoothstep(0.0, 14.0, d) * (1.0 - smoothstep(run - 18.0, run, d)))
	return line


func _lay_way(pieces: Array, region: String, gen: BeyondWorldGen, spawn: StringName) -> void:
	var ends := way_ends(pieces, gen, spawn)
	if ends.is_empty():
		return
	var gate: Vector3 = gen.arrivals[spawn][0]
	var from: Vector2 = ends[0]
	var to: Vector2 = ends[1]
	var run: float = ends[2]
	var on := (to - from).normalized()
	var over := Vector2(-on.y, on.x)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spawn)
	var lots: Array[Array] = [[], [], []]
	var d := 0.0
	var straight := [on, over, run]
	var paved := Curve2D.new()      # before the first gate: from the foot of the stair, between the lanterns, down to the water
	if spawn == &"glasswind_steppe":
		var face := Basis(Vector3.UP, float(gen.arrivals[spawn][1]))
		for q: Vector2 in [Vector2(33, 7.8), Vector2(40, 8.6), Vector2(48, 10.4), Vector2(55, 10.2), Vector2(62, 9.6), Vector2(72, 9.0)]:
			var w := gate + face * Vector3(q.y, 0, -q.x)
			paved.add_point(Vector2(w.x, w.z))
		run = paved.get_baked_length()
	if spawn != &"glasswind_steppe":      # laid by the ground itself (terrain_pbr `way`)
		_paved = way_line(from, to, run, hash(spawn) % 7)
	while d < run and spawn == &"glasswind_steppe":
		d += rng.randf_range(1.0, 1.35) * (0.85 if paved.point_count > 0 else 1.0)
		var left := 1.0 - d / run      # how much of it time has left
		var kept := false
		if not kept and paved.point_count == 0 and sin(d * 0.21 + rng.seed % 7) < -0.35 - left * 0.6:
			continue
		var mid := from + on * d + over * (sin(d * 0.075) * 5.0 * smoothstep(0.0, 14.0, d) * (1.0 - smoothstep(run - 18.0, run, d)))
		if paved.point_count > 0:
			mid = paved.sample_baked(d)
			on = (paved.sample_baked(minf(d + 0.5, run)) - paved.sample_baked(maxf(d - 0.5, 0.0))).normalized()
			over = Vector2(-on.y, on.x)
			left = 0.55
		for lane in [-1.0, 0.0, 1.0]:
			if rng.randf() > (0.9 if kept else 0.42 + left * 0.55):
				continue
			var q: Vector2 = mid + over * (lane * 1.25 + rng.randf_range(-0.22, 0.22)) + on * rng.randf_range(-0.3, 0.3)
			var up := gen.normal_at(q.x, q.y).lerp(Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), 0.05).normalized()
			var side := up.cross(Vector3.FORWARD).normalized()
			var size := rng.randf_range(0.8, 1.35)
			var b := Basis(side, up, side.cross(up)) * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(size, 1.15, size * rng.randf_range(0.8, 1.1)))
			lots[rng.randi() % 3].append(Transform3D(b, Vector3(q.x, gen.drawn_height_at(q.x, q.y) - (0.05 if kept else 0.135), q.y)))      # the shader lifts every stone 11 cm
	_strew(MARKERS.get(region, []), from, straight[0], straight[1], straight[2], region, gen, rng)
	var st: Dictionary = ShaftGate.STYLES[region]
	var m: ShaderMaterial = WallwoodTrails._stone_material().duplicate()
	m.set_shader_parameter("stone", Color(0.15, 0.135, 0.13) if region == "ashen" else (st.stone as Color).darkened(0.62 if region == "frost" else 0.66 if spawn == &"glasswind_steppe" else 0.6))      # trodden, earth in every pore
	m.set_shader_parameter("joint", st.groove)
	m.set_shader_parameter("moss_color", st.get("moss_color", Color(0.33, 0.44, 0.2)))
	for k: String in ["moss", "cover_color", "cover"]:
		m.set_shader_parameter(k, st[k])
	m.set_shader_parameter("cover", float(st.cover) * (0.4 if region == "frost" else 0.25))      # swept by feet and wind: pale crusts shone like paper in the grass
	for k in 3:
		if lots[k].is_empty():
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = WallwoodTrails._stone_mesh(k)
		mm.instance_count = lots[k].size()
		for i in lots[k].size():
			mm.set_instance_transform(i, lots[k][i])
		var mi := MultiMeshInstance3D.new()
		mi.name = "Way%d" % k
		mi.multimesh = mm
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 170.0
		add_child(mi)


## What lies about on the first ground: spills of the land's own stone along both sides of the old way, a few boulders sunk to the
## waist, what has died there; in the fen the way itself is still half there, split logs lying crosswise, some gone, some tipped.
const LEFT_LYING := {
	"sunscar": [["vertebra", 0.32, 0.55, 7, 0.10], ["skull", 0.14, 0.24, 5, 0.05], ["rib_broken", 0.9, 1.6, 6, 0.05]],
	"frost": [["giant_sword", 0.10, 0.13, 5, 0.25]],
	"ashen": [["skull", 0.13, 0.22, 5, 0.05], ["vertebra", 0.2, 0.3, 4, 0.05]],
	"deepwood": [["skull", 0.13, 0.22, 4, 0.06]],
}

func _litter(region: String, spawn: StringName, gen: BeyondWorldGen) -> void:
	var way := Curve2D.new()
	for q in _paved:
		way.add_point(q)
	var long := way.get_baked_length()
	var gate: Vector3 = gen.arrivals[spawn][0]
	var biome := int(gen.biome_at(gate.x, gate.z))
	if not BeyondRocks.CUTS.has(biome):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(spawn) + 5
	var beside := func(d: float, side: float, off: float) -> Vector2:
		var on := (way.sample_baked(minf(d + 0.5, long)) - way.sample_baked(maxf(d - 0.5, 0.0))).normalized()
		return way.sample_baked(d) + Vector2(-on.y, on.x) * side * off
	var free := func(q: Vector2) -> bool:
		return not Trails.near_trail(q.x, q.y, 1.0)
	var lots := {}      # mesh key -> places
	for clump in 26:
		var d := 2.5 + 46.0 * pow(rng.randf(), 1.25)
		var side := 1.0 if clump % 2 else -1.0
		var off := rng.randf_range(2.1, 3.0) + 6.0 * pow(rng.randf(), 2.2)
		var patch := rng.randi()
		for k in rng.randi_range(4, 11):
			var q: Vector2 = beside.call(minf(d + rng.randfn(0.0, 0.8), long), side, off + rng.randfn(0.0, 0.55))
			if not free.call(q):
				continue
			var size := rng.randf_range(0.35, 0.8) if k > 1 else rng.randf_range(0.9, 1.9)
			var b := Basis(Quaternion(Vector3.UP, gen.normal_at(q.x, q.y))) * Basis(Vector3.UP, rng.randf() * TAU)
			lots.get_or_add(["pebble", BeyondRocks.pebble_for(biome, patch, rng.randi() % 5)], []).append(Transform3D(b.scaled_local(Vector3.ONE * size), Vector3(q.x, gen.drawn_height_at(q.x, q.y) - 0.02 * size, q.y)))
	# Grit, over the way itself and thick along its edges: small broken stones, each one real, so the nearest ground is never a smear.
	var drift := FastNoiseLite.new()
	drift.frequency = 0.35
	for k in 2600:
		var d := 5.0 + 26.0 * pow(rng.randf(), 1.2)
		var side := 1.0 if k % 2 else -1.0
		var q: Vector2 = beside.call(d, side, 7.5 * rng.randf())
		var heap := drift.get_noise_2d(q.x, q.y)
		if heap < rng.randf_range(-0.15, 0.45):
			continue
		var b := Basis(Quaternion(Vector3.UP, gen.normal_at(q.x, q.y))) * Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randfn(0.0, 0.3))
		var size := 0.10 + 0.36 * pow(rng.randf(), 3.0)
		lots.get_or_add(["grit", BeyondRocks.pebble_for(biome, k / 90, k % 3)], []).append(Transform3D(b.scaled_local(Vector3(size, size * 0.8, size)), Vector3(q.x, gen.drawn_height_at(q.x, q.y) + 0.01, q.y)))
	var body := StaticBody3D.new()
	body.name = "LitterBody"
	body.set_meta("surface", "stone")
	for k in 12:
		var along := lerpf(6.0, minf(60.0, long), (k + rng.randf()) / 12.0)
		var q: Vector2 = beside.call(along, 1.0 if k % 2 else -1.0, rng.randf_range(4.0, 10.0))
		if not free.call(q) or Trails.near_trail(q.x, q.y, 2.5):
			continue
		var size := rng.randf_range(0.45, 1.15 if along > 18.0 else 0.65)
		var b := Basis(Vector3.UP, rng.randf() * TAU) * Basis(Vector3.RIGHT, rng.randf_range(-0.2, 0.2))
		var at := Vector3(q.x, gen.drawn_height_at(q.x, q.y) - 0.15 * size, q.y)
		lots.get_or_add(["boulder", BeyondRocks.variant_for(biome, k)], []).append(Transform3D(b.scaled_local(Vector3.ONE * size), at))
		var cs := CollisionShape3D.new()
		var ball := SphereShape3D.new()
		ball.radius = 0.85 * size
		cs.shape = ball
		cs.position = at + Vector3.UP * 0.25 * size
		body.add_child(cs)
	add_child(body)
	var cuts := {}
	await Pace.on_worker(func() -> void:
		for key: Array in lots:
			var n: int = key[1]
			if key[0] != "boulder":
				cuts[key] = BeyondRocks.pebble(4100 + n * 7, n / BeyondRocks.PEBBLES, null, key[0] == "grit")
			else:
				cuts[key] = BeyondRocks.boulder(5100 + n * 11, n / BeyondRocks.PER_CUT, null), "gate sight: stones", false, get_instance_id())
	if not is_inside_tree():
		return
	for key: Array in lots:
		_lay(cuts[key], lots[key], _material("rim_", region) if region == "frost" else _material("clinker", region) if region == "ashen" else BeyondRocks.material("pebble_bare" if key[0] == "grit" else key[0]), "Litter", {"grit": 34.0, "pebble": 90.0}.get(key[0], 260.0))
	await Pace.rest("gate sight: stones")
	if not is_inside_tree():
		return
	for what: Array in LEFT_LYING.get(region, []):
		var spots: Array[Transform3D] = []
		for k in int(what[3]):
			var q: Vector2 = beside.call(rng.randf_range(5.0, minf(46.0, long)), 1.0 if rng.randf() > 0.5 else -1.0, rng.randf_range(2.6, 8.0))
			if free.call(q):
				var lean := Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_euler(Vector3(rng.randf_range(-0.35, 0.35), 0, rng.randf_range(-0.35, 0.35)))
				var size := rng.randf_range(what[1], what[2])
				spots.append(Transform3D(lean.scaled_local(Vector3.ONE * size), Vector3(q.x, gen.drawn_height_at(q.x, q.y) - float(what[4]) * size, q.y)))
		_lay(load(DIR % what[0]), spots, _material("place_leviathan_skull" if region == "sunscar" else what[0], region), "Lying", 160.0)
	if region == "mire":      # a wood drowned here: bare grey trunks stand in the water to both sides of it
		var drowned := PlantField.new()
		drowned.name = "Drowned"
		add_child(drowned)
		var face := Basis(Vector3.UP, float(gen.arrivals[spawn][1]))
		for t: Array in [[44.0, -38.0, 2.8], [58.0, -42.0, 2.2], [66.0, -52.0, 3.0], [38.0, 20.0, 1.7], [49.0, 27.0, 2.5], [57.0, 22.0, 1.3], [64.0, 38.0, 2.9], [84.0, 50.0, 3.2], [92.0, -66.0, 3.3], [108.0, 62.0, 2.7], [22.0, -29.0, 2.0]]:
			var at := gate + face * Vector3(t[1], 0, -float(t[0]))
			if Trails.near_trail(at.x, at.z, 3.0):
				continue
			at.y = gen.height_at(at.x, at.z) - 0.6
			var lean := Basis(Vector3.UP, at.x * 3.0) * Basis(Vector3.RIGHT, 0.10 + 0.14 * sin(at.z))
			drowned.add("dead", Transform3D(lean.scaled(Vector3.ONE * float(t[2])), at), Color(0.17, 0.17, 0.14))
		await drowned.finish()
		if not is_inside_tree():
			return


## The desert has blown up against the lion: a drift of the land's own sand, about its paws and along its flank.
func _dune(on: Transform3D, gen: BeyondWorldGen) -> void:
	const STEP := 2.5
	const AROUND := Vector2i(88, 78)
	var turn := on.basis.orthonormalized()
	var size := on.basis.x.length()
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for j in AROUND.y:
		for i in AROUND.x:
			var x := (i - AROUND.x * 0.5) * STEP
			var z := (j - AROUND.y * 0.5) * STEP + 0.15 * size
			var q := on.origin + turn * Vector3(x, 0, z)
			var e := Vector2(x / (0.50 * size), (z - 0.15 * size) / (0.62 * size)).length()
			# The sand stands to its wrists before it, and climbs its haunches behind (it looks along -x -z).
			var back := (x + z) * 0.707
			var bank := on.origin.y + size * (-0.255 + 0.15 * smoothstep(-0.15, 0.75, back / size)) + 0.9 * sin(x * 0.13 + z * 0.06) + 0.5 * sin(x * 0.19 - z * 0.13) - maxf(e - 0.85, 0.0) * size * lerpf(0.20, 0.42, smoothstep(0.85, 1.6, e))
			q.y = gen.drawn_height_at(q.x, q.z) - 0.5
			q.y = maxf(q.y, bank) + 1.4 * exp(-absf(q.y - bank) * 0.5) * smoothstep(-14.0, 0.0, bank - q.y)
			verts.append(q)
			var s := clampi(roundi((q.z + BeyondWorldGen.NORTH) / BeyondWorldGen.SPACING), 0, BeyondWorldGen.ROWS - 1) * BeyondWorldGen.SIZE + clampi(roundi((q.x + BeyondWorldGen.HALF) / BeyondWorldGen.SPACING), 0, BeyondWorldGen.SIZE - 1)
			var c := Color8(gen.ground[s * 3], gen.ground[s * 3 + 1], gen.ground[s * 3 + 2])
			var cover := minf(c.r, minf(c.g, c.b)) * 0.5
			c = c.srgb_to_linear()
			c.a = cover
			cols.append(c)
	for j in AROUND.y - 1:
		for i in AROUND.x - 1:
			var o := j * AROUND.x + i
			idx.append_array([o, o + 1, o + AROUND.x, o + 1, o + AROUND.x + 1, o + AROUND.x])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in verts.size():
		st.set_color(cols[k])
		st.add_vertex(verts[k])
	for k in idx:
		st.add_index(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Dune"
	mi.mesh = st.commit()
	mi.material_override = load("res://art/materials/terrain_beyond.tres")
	mi.visibility_range_end = 650.0
	add_child(mi, true)
	_solid.append_array(mi.mesh.get_faces())


func _lay(mesh: Mesh, at: Array, look: Material, what: String, seen: float) -> void:
	if at.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, at[i])
		mm.set_instance_color(i, Color.WHITE.darkened(0.3 * fposmod(i * 0.618, 1.0)))
	var mi := MultiMeshInstance3D.new()
	mi.name = what
	mi.multimesh = mm
	mi.material_override = look
	mi.visibility_range_end = seen
	add_child(mi, true)


func _grow_elders(pieces: Array, region: String, gen: BeyondWorldGen, spawn: StringName) -> void:
	var gate: Vector3 = gen.arrivals[spawn][0]
	var face := Basis(Vector3.UP, float(gen.arrivals[spawn][1]))
	var wood := PlantField.new()
	wood.name = "Elders"
	wood.ground = gen.height_at
	add_child(wood)
	var body := StaticBody3D.new()
	body.name = "Trunks"
	body.set_meta("surface", "wood")
	for t: Array in ELDERS[region]:
		var at: Vector3 = gate + face * Vector3(t[1], 0, -float(t[0]))
		for step in 4:      # a trail runs there: the next free ground outward
			if not Trails.near_trail(at.x, at.z, 3.5):
				break
			at += face * Vector3(signf(t[1]) * 2.5, 0, 0)
		if Trails.near_trail(at.x, at.z, 3.5) or pieces.any(func(p: Array) -> bool:
				return Vector2(p[1].origin.x - at.x, p[1].origin.z - at.z).length() < float(p[2]) + 1.5 * float(t[2])):
			continue
		at.y = gen.height_at(at.x, at.z) - 0.5
		var turn := Basis(Vector3.UP, at.x).scaled(Vector3.ONE * float(t[2]))
		wood.add(ELDER_KIND[region][0], Transform3D(turn, at), ELDER_KIND[region][1])
		var cs := CollisionShape3D.new()
		var trunk := CylinderShape3D.new()
		trunk.radius = 0.34 * float(t[2])
		trunk.height = 12.0
		cs.shape = trunk
		cs.position = at + Vector3.UP * 5.0
		body.add_child(cs)
	add_child(body)
	await wood.finish()


func _strew(what: Array, from: Vector2, on: Vector2, over: Vector2, run: float, region: String, gen: BeyondWorldGen, rng: RandomNumberGenerator) -> void:
	if what.is_empty():
		return
	var spots: Array[Transform3D] = []
	for i in int(what[3]):
		var side := 1.0 if i % 2 == 0 else -1.0
		var d := lerpf(13.0, run + 4.0, (i + rng.randf()) / float(what[3]))
		var q := from + on * d + over * side * ((8.0 if region == "sunscar" else 4.0) + 11.0 * pow(rng.randf(), 1.6) + sin(d * 0.075) * 5.0 * side * 0.6)
		if Trails.near_trail(q.x, q.y, 1.5):
			continue
		var l: Vector3 = Basis(Vector3.UP, float(gen.arrivals[&"glasswind_steppe"][1])).inverse() * (Vector3(q.x, 0, q.y) - (gen.arrivals[&"glasswind_steppe"][0] as Vector3) * Vector3(1, 0, 1))
		if (absf(l.x - 9.0) < 6.0 and -l.z > 0.0 and -l.z < 100.0) or (l.length() < 150.0 and gen.river_edge(q.x, q.y) < 1.0):      # none on the way over the stones, none in the water
			continue
		var in_ := -over * side      # ribs curve over the way; graves and swords face it any old how
		var yaw := atan2(-in_.x, -in_.y) + (rng.randf_range(-0.25, 0.25) if what[0] == "rib" else rng.randf_range(-1.2, 1.2))
		var b := Basis(Vector3.UP, yaw) * Basis.from_euler(Vector3(rng.randf_range(-0.16, 0.16), 0, rng.randf_range(-0.2, 0.2)))
		spots.append(Transform3D(b.scaled_local(Vector3.ONE * rng.randf_range(what[1], what[2])), Vector3(q.x, gen.drawn_height_at(q.x, q.y) - float(what[4]), q.y)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = load(DIR % what[0])
	mm.instance_count = spots.size()
	var body := StaticBody3D.new()
	body.name = "MarkerBody"
	body.set_meta("surface", "stone")
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		var cs := CollisionShape3D.new()
		var post := CylinderShape3D.new()
		var size := spots[i].basis.x.length()
		post.radius = 0.22 * size
		post.height = 1.4 * size
		cs.shape = post
		cs.position = spots[i].origin + Vector3.UP * 0.5 * size
		body.add_child(cs)
	add_child(body)
	var mi := MultiMeshInstance3D.new()
	mi.name = "Markers"
	mi.multimesh = mm
	mi.material_override = _material("place_leviathan_skull" if what[0] == "rib" else what[0], region)
	mi.visibility_range_end = 190.0
	add_child(mi)
	if region in ["ashen", "shimmer"] and gen.arrivals[&"glasswind_steppe"][0].distance_to(Vector3(from.x, gen.arrivals[&"glasswind_steppe"][0].y, from.y)) > 30.0:
		return
	# Something is always circling over it.
	var flock := MultiMesh.new()
	flock.transform_format = MultiMesh.TRANSFORM_3D
	flock.mesh = load(DIR % "wonder_crow_fly")
	flock.instance_count = 9
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf()
		var r := rng.randf_range(9.0, 24.0)
		var lean := Basis(Vector3.UP, -a + PI) * Basis(Vector3.BACK, 0.35)
		flock.set_instance_transform(i, Transform3D(lean.scaled_local(Vector3.ONE * rng.randf_range(1.7, 2.6)), Vector3(cos(a) * r, rng.randf_range(-3.0, 9.0), sin(a) * r)))
	_birds = MultiMeshInstance3D.new()
	_birds.name = "Birds"
	_birds.multimesh = flock
	var black := StandardMaterial3D.new()
	black.albedo_color = Color(0.03, 0.03, 0.04)
	black.cull_mode = BaseMaterial3D.CULL_DISABLED
	_birds.material_override = black
	_birds.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_birds.visibility_range_end = 420.0
	var over_it := from + on * (run + 6.0)
	_birds.position = Vector3(over_it.x, gen.height_at(over_it.x, over_it.y) + 34.0, over_it.y)
	add_child(_birds)


var _did: Array[Vector4] = []      # DEEDS of this gate's giant
static var _marked := Vector3.INF      # the gate whose giant the ground shows now
var _paved := PackedVector2Array()      # the paved way before this gate
var _by_hour: Array[Array] = []
var _visions: Array[MeshInstance3D] = []
var _gate := Vector3.ZERO
var _moon: ShaderMaterial
var _halo: ShaderMaterial
var _vision_lights: Array[Array] = []
var _shafts: ShaderMaterial
var _signs: ShaderMaterial
var _windows: ShaderMaterial
var _birds: MultiMeshInstance3D

func _process(delta: float) -> void:
	if _birds:
		_birds.rotate_y(delta * 0.22)
	if not _eyes.is_empty():
		_stare(delta)
	if _skull:      # once round in four minutes
		_way += delta * 0.026
		var eye := get_viewport().get_camera_3d()
		if eye and eye.global_position.distance_to(_swims) < 700.0:
			_writhe()
	# From far off only the hour changes them, and slowly: a few times a second is plenty for the twenty gates.
	var near := get_viewport().get_camera_3d()
	if near and (Engine.get_process_frames() + get_index()) % 16 != 0 \
			and Vector2(near.global_position.x - _gate.x, near.global_position.z - _gate.z).length() > VISION + 200.0:
		return
	if near and Vector2(near.global_position.x - _gate.x, near.global_position.z - _gate.z).length() < 420.0 and _marked != _gate:
		_marked = _gate
		RenderingServer.global_shader_parameter_set(&"giant_deed", _did[0] if _did else Vector4.ZERO)
		if _did:
			RenderingServer.global_shader_parameter_set(&"giant_step", _did[1])
	if not _paved.is_empty():
		var cam := get_viewport().get_camera_3d()
		if cam and Vector2(cam.global_position.x - _gate.x, cam.global_position.z - _gate.z).length() < 260.0:
			var land: ShaderMaterial = load("res://art/materials/terrain_beyond.tres")
			land.set_shader_parameter("old_way", _paved)
			land.set_shader_parameter("way_count", _paved.size())
	for l: Array in _by_hour:      # its lamps by day and by night
		var now := lerpf(l[1], l[2], WorldTime.night_amount(WorldTime.hour()))
		if l[0] is ShaderMaterial:
			(l[0] as ShaderMaterial).set_shader_parameter("hour", now)
		else:
			(l[0] as Light3D).light_energy = now
	if _signs:
		_signs.set_shader_parameter("strength", lerpf(0.40, 1.0, WorldTime.night_amount(WorldTime.hour())))
	if _shafts:
		_shafts.set_shader_parameter("strength", lerpf(0.30, 0.025, WorldTime.night_amount(WorldTime.hour())))
	var here := 1.0
	if not _visions.is_empty():
		var eye := get_viewport().get_camera_3d()
		if eye:
			here = 1.0 - smoothstep(VISION + 10.0, VISION + 125.0, Vector2(eye.global_position.x - _gate.x, eye.global_position.z - _gate.z).length())
		for v in _visions:
			v.visible = here > 0.0
			v.transparency = 1.0 - here
		for l: Array in _vision_lights:
			(l[0] as ShaderMaterial).set_shader_parameter("strength", float(l[1]) * here)
	if _windows:
		_windows.set_shader_parameter("strength", here * lerpf(1.0, 4.0, WorldTime.night_amount(WorldTime.hour())))
	if _moon:
		_moon.set_shader_parameter("hides", 0.9 * here * WorldTime.night_amount(WorldTime.hour()))
	if _halo:
		_halo.set_shader_parameter("strength", lerpf(0.9, 0.75, WorldTime.night_amount(WorldTime.hour())))
