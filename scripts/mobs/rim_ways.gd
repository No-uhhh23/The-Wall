extends RefCounted
## Unmarked ways in the round land, from one creature's home to the next: no
## trail is drawn there, only the warbands (mob_squads.gd) know them. The same
## shape as BeyondTrails, so that a band can walk either: edges [{a, b, pts,
## cum, len, open}], links [node -> edges], point_at(), heading_at().
##
## rim_ways.json holds them: {"nodes": [[x, z]], "ways": [{"n": [a, b], "p": [x, z, x, z ...]}]}

const FILE := "res://scripts/beyond/rim/rim_ways.json"
const END := 16.0               # they stop this short of a doorstep

var edges: Array = []
var links: Array = []


func _init() -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	for n in d.nodes:
		links.append([])
	for w: Dictionary in d.ways:
		var pts := PackedVector2Array()
		var cum := PackedFloat32Array([0.0])
		for k in range(0, (w.p as Array).size(), 2):
			pts.append(Vector2(w.p[k], w.p[k + 1]))
			if k > 0:
				cum.append(cum[-1] + pts[-1].distance_to(pts[-2]))
		var a := int(w.n[0])
		var b := int(w.n[1])
		links[a].append(edges.size())
		links[b].append(edges.size())
		edges.append({"a": a, "b": b, "pts": pts, "cum": cum, "len": cum[-1], "open": Vector2(END, cum[-1] - END)})


func point_at(edge: int, s: float) -> Vector2:
	var e: Dictionary = edges[edge]
	var k := clampi((e.cum as PackedFloat32Array).bsearch(s), 1, e.cum.size() - 1)
	return (e.pts[k - 1] as Vector2).lerp(e.pts[k], clampf((s - e.cum[k - 1]) / maxf(e.cum[k] - e.cum[k - 1], 0.001), 0.0, 1.0))


func heading_at(edge: int, s: float) -> Vector2:
	return (point_at(edge, s + 2.0) - point_at(edge, s - 2.0)).normalized()
