extends SceneTree
## Pictures of the wonders. Two ways:
##   on a small test lawn, in seconds (the default), or
##   --land: where they really stand in the land beyond (about a minute to load).
## --views=near,far takes only those; --cost prints what each adds to a frame.
##   LOAD_PACE=0 xvfb-run -a godot --rendering-driver opengl3 --audio-driver Dummy --path . \
##     --script res://tests/wonder_shots.gd -- --only=sky_chain,onlookers --out=/tmp/w [--land --no-mobs --no-mount --no-loot] [--hours=12,23]
## A view is [name, eye, target, seconds to run first, where the player stands].

const VIEWS := {
	"sky_chain": [["near", Vector3(-5, 2.2, -11), Vector3(0.6, 4.5, 0), 0.5], ["foot", Vector3(-2.2, 1.9, -5.4), Vector3(0.2, 1.3, 0), 0.5], ["up", Vector3(-4, 1.8, -9), Vector3(6, 30, 6), 0.5], ["far", Vector3(-60, 6, -210), Vector3(20, 95, 0), 0.5]],
	"breathing_hill": [["shut", Vector3(-9, 2.2, -33), Vector3(0, 3.2, -10), 0.5, Vector3(0, 0, -80)], ["slit", Vector3(-3.5, 2.3, -26), Vector3(0, 3.2, -14), 5.0, Vector3(-3, 0, -28)], ["open", Vector3(2.5, 2.2, -23), Vector3(0, 3.2, -14), 6.0, Vector3(2, 0, -24)], ["side", Vector3(-38, 7, -26), Vector3(0, 3, 0), 0.5, Vector3(0, 0, -80)]],
	"onlookers": [["ring", Vector3(-3, 3.4, -25), Vector3(0, 0.6, 0), 0.2, Vector3(0, 0, -60)], ["face1", Vector3(0.7, 1.7, -3.0), Vector3(0, 1.25, 0), 0.2, Vector3(0, 0, -60)], ["face4", Vector3(-1.0, 1.6, -2.6), Vector3(0, 1.25, 0), 0.2, Vector3(0, 0, -60)], ["came", Vector3(-6, 3.0, -6), Vector3(0, 0.9, 0), 7.0, Vector3(0, 0, 0)]],
	"long_table": [["wide", Vector3(-7.5, 3.0, -9.5), Vector3(0, 0.6, 0.6), 0.5], ["seat", Vector3(8.6, 1.75, -1.3), Vector3(0, 0.75, 0.2), 0.5], ["plates", Vector3(-3.6, 1.45, -1.35), Vector3(-2.6, 0.8, 0), 0.5], ["fare", Vector3(4.3, 1.5, 1.2), Vector3(3.6, 0.8, 0), 0.5]],
	"standing_rain": [["far", Vector3(-12, 1.8, -62), Vector3(0, 6.0, 0), 0.5], ["edge", Vector3(-3, 1.8, -21), Vector3(0, 5.0, 0), 0.5], ["inside", Vector3(-3.4, 1.7, -4.6), Vector3(0, 1.0, 0), 0.5], ["cup", Vector3(-0.9, 1.15, -1.2), Vector3(0, 0.55, 0), 0.5]],
	"dry_ship": [["side", Vector3(19, 3.2, -9), Vector3(0, 2.0, 0), 0.5], ["hole", Vector3(7.2, 1.8, -3.0), Vector3(0.5, 1.2, 1.0), 0.5], ["hold", Vector3(1.4, 1.65, -1.2), Vector3(0.5, 1.2, 8.0), 0.5], ["prow", Vector3(-7, 2.0, -20), Vector3(0, 3.0, -6), 6.0, Vector3(0, 0, -80)], ["sail", Vector3(-9.5, 2.4, 6.5), Vector3(-8.0, 0.4, -2.0), 0.5]],
	"moth_tree": [["far", Vector3(-9, 2.0, -26), Vector3(0, 5.5, 0), 0.5, Vector3(0, 0, -60)], ["leaf", Vector3(-3.0, 1.8, -7.0), Vector3(1.0, 6.0, 0), 0.2, Vector3(0, 0, -60)], ["rise", Vector3(-4, 1.7, -10), Vector3(0, 7.0, 0), 1.9, Vector3(0, 0, -8)], ["bare", Vector3(-4, 1.7, -10), Vector3(0, 6.0, 0), 6.0, Vector3(0, 0, -8)]],
	"held_lightning": [["far", Vector3(-40, 4, -190), Vector3(0, 70, 0), 0.5], ["near", Vector3(-6, 1.8, -12), Vector3(0, 5.5, 0), 0.5], ["foot", Vector3(-2.6, 1.7, -3.6), Vector3(0, 1.4, 0), 0.5]],
	"empty_boots": [["line", Vector3(-3.2, 2.0, 11.5), Vector3(0, -0.2, -3), 0.5], ["pair", Vector3(1.2, 1.2, 3.0), Vector3(0.2, 0.1, 0.2), 0.5], ["water", Vector3(-1.6, 1.8, 1.0), Vector3(0, -0.4, -9.0), 6.0]],
	"star_pool": [["pool", Vector3(-4.5, 2.4, -10.5), Vector3(0, 0, 0), 0.5], ["look", Vector3(0, 1.75, -5.6), Vector3(0, 0, -1.0), 0.5], ["pass", Vector3(1.0, 1.75, -5.6), Vector3(0, 0, -1.0), 17.0]],
	"walked_ahead": [["trail", Vector3(1.5, 1.8, -22), Vector3(0, 0.2, -12), 4.0], ["sole", Vector3(0, 1, 0), Vector3(0, 0, 1), 5.0], ["print", Vector3(0.6, 1.2, -14.5), Vector3(0, 0.0, -12.5), 5.0], ["pack", Vector3(-1.0, 1.35, -2.3), Vector3(0.25, 0.25, 0), 0.5]],
	"swing": [["far", Vector3(-4, 2, -31), Vector3(2.5, 3.6, 0), 5.35, Vector3(0, 0, -40)], ["side", Vector3(2.5, 1.7, -9.6), Vector3(4.6, 2.4, -3), 2.2, Vector3(0, 0, -40)], ["seat", Vector3(4.2, 1.7, -7.0), Vector3(5.0, 0.8, -3.7), 0.5]],
	"unfalling": [["edge", Vector3(-3, 1.8, -15), Vector3(0, 5.5, 0), 0.5], ["inside", Vector3(1.5, 1.7, -6.5), Vector3(-1.0, 4.5, 1), 0.5], ["top", Vector3(-4.8, 12.6, -4.4), Vector3(-0.6, 10.6, 0), 0.5]],
	"company": [["pool", Vector3(-4, 1.9, -15), Vector3(0, 0, 0), 0.5], ["down", Vector3(0, 1.7, -5.5), Vector3(0, 0, -2.2), 0.1], ["close", Vector3(0, 1.7, -1.0), Vector3(0.2, 0, 0.55), 7.0]],
	"house_shadow": [["whole", Vector3(-9, 9, -13), Vector3(0, 0, 3), 0.5], ["step", Vector3(-1.2, 1.75, -10.5), Vector3(0, 0, -1), 0.5], ["door", Vector3(-0.8, 1.75, -9.0), Vector3(0, 0, -3), 5.0]],
	"last_daylight": [["far", Vector3(-14, 1.9, -46), Vector3(2, 12, 2), 0.5], ["near", Vector3(-3, 1.8, -11), Vector3(0.5, 1.8, 0), 0.5], ["chair", Vector3(-1.3, 1.5, -2.6), Vector3(0.3, 0.6, 0.4), 0.5]],
	"dark_eyes": [["camp", Vector3(1.6, 1.7, -4.8), Vector3(-0.5, 0.6, 2), 0.5], ["creep", Vector3(0.6, 1.6, -1.5), Vector3(-1.2, 1.0, 6), 9.0], ["fire", Vector3(1.6, 1.7, -4.8), Vector3(-0.5, 0.6, 2), 3.0]],
	"audience": [["rows", Vector3(-4.6, 2.3, 10.5), Vector3(0.6, 0.4, -4), 0.5], ["show", Vector3(-0.4, 1.7, 7.6), Vector3(0, 6, -60), 12.0], ["side", Vector3(6.0, 1.7, 0.2), Vector3(0, 0.5, 3.2), 0.5]],
	"same_letter": [["tide", Vector3(-6.5, 1.8, 4.5), Vector3(2.0, 0, 0), 0.5], ["bottle", Vector3(0, 0.9, 0), Vector3(0, 0, 1), 0.2]],
	"grass_hunter": [["ring", Vector3(-6, 5.0, -25), Vector3(0, 0.6, 0), 3.0], ["chase", Vector3(-17.5, 3.4, 9), Vector3(-2, 1.0, 3), 1.75, Vector3(-15.5, 0, 4)], ["eye", Vector3(0, 3.0, -15.0), Vector3(1.0, 1.0, 0), 1.6, Vector3(0, 0, -14.0)], ["stone", Vector3(0.6, 3.0, -7.4), Vector3(0, 1.0, 1.0), 3.0, Vector3(5, 0, 6)]],
	"leap": [["near", Vector3(-6, 2.2, -10.5), Vector3(1.0, 1.6, 0), 1.0, Vector3(0, 0, -30)], ["blast", Vector3(-6, 2.2, -12.5), Vector3(1.0, 5.0, 0), 2.45, Vector3(0, 0, 0)], ["up", Vector3(-9, 1.8, -12), Vector3(3, 17, 2), 1.0, Vector3(0, 0, -30)], ["isle", Vector3(1.0, 29.6, -1.0), Vector3(5.2, 27.3, 4.2), 0.5, Vector3(0, 0, -30)]],
	"barrow": [["front", Vector3(-3.5, 1.9, -18), Vector3(0.3, 1.8, -5), 0.5], ["whole", Vector3(-17, 6, -14), Vector3(0, 1.0, 0), 0.5], ["passage", Vector3(0, 1.65, -8.6), Vector3(0.8, 1.2, -3.5), 0.5], ["bend", Vector3(0.75, 1.65, -2.7), Vector3(-0.5, 1.1, 1.8), 0.5], ["end", Vector3(-0.45, 1.65, 1.6), Vector3(-0.2, 0.8, 5.6), 0.5], ["it", Vector3(0.75, 1.65, -3.4), Vector3(-0.3, 1.2, 0.8), 2.9]],
	"old_moss": [["side", Vector3(23, 2.0, -6), Vector3(15, 1.9, 0.5), 0.4], ["front", Vector3(18.6, 1.7, 8.0), Vector3(15.4, 2.1, 2.4), 0.4], ["back", Vector3(17.5, 7.5, -4.5), Vector3(14.8, 3.2, 1), 0.4]],
	"ninepins": [["lane", Vector3(-1.8, 2.3, -13.0), Vector3(0.2, 0.9, 1.0), 0.5], ["pins", Vector3(-3.6, 1.7, -0.6), Vector3(0.2, 1.1, 5.6), 0.5], ["ball", Vector3(1.8, 1.6, -11.2), Vector3(0, 0.6, -9), 0.5]],
	"scarecrow#0": [["back", Vector3(-2.0, 1.7, -6.0), Vector3(0, 1.1, 0), 0.1], ["close", Vector3(-0.6, 1.6, -2.1), Vector3(0, 1.35, 0), 0.4]],
	"crows#0": [["ring", Vector3(-3.0, 1.9, -7.0), Vector3(0, 0.2, 0), 1.0], ["one", Vector3(-0.2, 1.0, -3.7), Vector3(0, 0.15, -2.0), 1.0, Vector3(0, 0, -7)], ["up", Vector3(-4.0, 1.7, -8.5), Vector3(0, 3.0, 0), 1.5, Vector3(0, 0, -4)]],
	"still_warm#0": [["camp", Vector3(1.6, 1.7, -3.9), Vector3(-0.1, 0.45, 0.2), 1.0], ["gone", Vector3(1.4, 2.6, -4.2), Vector3(-1.4, 0.2, 3.0), 0.5], ["cup", Vector3(-1.7, 1.2, -1.6), Vector3(-0.3, 0.35, 0.1), 1.0]],
	"own_grave#0": [["near", Vector3(-1.5, 1.8, -3.3), Vector3(0, 0.3, 0.3), 0.2], ["board", Vector3(0.0, 1.35, -0.7), Vector3(-0.3, 0.45, 1.0), 0.2]],
	"dry_well#0": [["near", Vector3(-1.7, 1.7, -3.3), Vector3(0, 0.3, 0), 0.2], ["down", Vector3(0, 1.75, -1.25), Vector3(0, -0.6, 0.15), 0.2]],
	"chimes#0": [["tree", Vector3(-1.0, 1.7, -5.8), Vector3(1.0, 2.0, 0), 0.5], ["hung", Vector3(1.1, 1.8, -1.7), Vector3(1.4, 2.0, 0), 0.5]],
	"restack#0": [["up", Vector3(-1.2, 1.4, -2.4), Vector3(0, 0.5, 0), 0.2], ["down", Vector3(-1.2, 1.4, -2.4), Vector3(0, 0.4, 0), 1.7]],
	"caged_bird#0": [["near", Vector3(-0.6, 1.7, -3.2), Vector3(0.4, 1.4, 0), 0.5], ["bird", Vector3(0.3, 1.55, -1.1), Vector3(0.71, 1.45, 0), 0.5]],
	"knocking_trunk#0": [["shut", Vector3(-1.0, 1.6, -2.8), Vector3(0, 0.3, 0), 0.5], ["open", Vector3(0.7, 1.7, -1.7), Vector3(0, 0.35, 0), 1.0]],
	"kite#0": [["up", Vector3(-6.0, 1.7, -9.0), Vector3(6, 14, 3), 0.2], ["kite", Vector3(0, 1.7, -4.0), Vector3(12, 42, 8), 0.2], ["reeled", Vector3(0.2, 1.7, -2.8), Vector3(0.4, 1.4, 0.2), 6.0]],
	"whisper_stones#0": [["ring", Vector3(-3.0, 1.8, -7.0), Vector3(0, 0.9, 0), 0.5]],
	"sat_down#0": [["near", Vector3(-0.9, 1.6, -3.4), Vector3(0, 0.5, 0), 0.2], ["page", Vector3(-0.25, 1.15, -1.35), Vector3(0, 0.55, 0), 0.2], ["side", Vector3(1.9, 1.3, -1.2), Vector3(0, 0.35, 0), 0.2], ["knee", Vector3(0.1, 0.95, -1.05), Vector3(0.12, 0.27, -0.25), 0.2]],
	"seed_clocks#0": [["field", Vector3(-2.0, 1.7, -8.0), Vector3(0, 0.6, 0), 0.5], ["burst", Vector3(-1.2, 1.4, -2.6), Vector3(0, 0.9, 0), 0.9, Vector3(0, 0, -0.5)], ["clock", Vector3(0, 1.1, -3.5), Vector3(0, 0.7, -2.0), 0.2, Vector3(0, 0, -9)]],
	"watching_flowers#0": [["near", Vector3(-1.5, 1.7, -6.0), Vector3(0, 1.3, 0), 4.0], ["heart", Vector3(0, 1.6, -3.9), Vector3(0, 1.4, -2.0), 3.0]],
	"leading_light#0": [["post", Vector3(-1.3, 1.7, -3.4), Vector3(0.2, 1.5, 0), 0.2], ["leads", Vector3(-1.5, 1.7, -3.4), Vector3(0, 1.0, 6), 2.5, Vector3(0, 0, 2)]],
	"music_box#0": [["near", Vector3(-0.9, 1.6, -2.2), Vector3(0, 0.5, 0), 0.2], ["box", Vector3(-0.25, 1.05, -0.65), Vector3(0, 0.62, 0), 0.2]],
	"procession": [["line", Vector3(0, 1.8, 0), Vector3(0, 0, -30), 6.0], ["close", Vector3(0, 1.8, 0), Vector3(0, 0, -30), 0.5], ["by", Vector3(0, 1.7, 0), Vector3(0, 0, -30), 0.2]],
	"night_drifter": [["pass", Vector3(0, 1.8, 0), Vector3(60, 95, 140), 0.5], ["under", Vector3(0, 1.8, 0), Vector3(20, 60, 40), 0.5]],
	"long_walker": [["far", Vector3(0, 1.8, 0), Vector3(0, 20, 300), 9.0], ["zoom", Vector3(0, 1.8, 0), Vector3(0, 20, 300), 0.5], ["seen", Vector3(0, 1.8, 0), Vector3(0, 20, 300), 4.0]],
}


class Lawn extends RefCounted:
	var b := 0
	func height_at(x: float, z: float) -> float: return 20.0 + sin(x * 0.05) * 0.5 + cos(z * 0.043) * 0.6
	func biome_at(_x: float, _z: float) -> int: return b
	func normal_at(_x: float, _z: float) -> Vector3: return Vector3.UP


var args := {"out": "/tmp/wonders", "hours": "12", "biome": "0"}
var scene: Node
var cam := Camera3D.new()
var you := Node3D.new()
var wonders: Wonders


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(args.out)
	if args.has("called"):
		PlayerChoice.char_name = args.called      # for the board on the grave
	root.size = Vector2i(1280, 720)
	RenderingServer.render_loop_enabled = false
	OS.low_processor_usage_mode_sleep_usec = 0
	cam.far = 6000.0
	cam.fov = 62.0
	var hours: Array = Array((args.hours as String).split(",")).map(func(s: String) -> float: return float(s))
	WorldTime.set_time(2, hours[0])
	WorldTime.frozen = true
	if args.has("land"):
		scene = load(BeyondTravel.BEYOND_SCENE).instantiate()
		root.add_child(scene)
		current_scene = scene
		await scene.world_ready
		wonders = scene.wonders
		if not scene.north_ready and Array((args.get("only", "") as String).split(",")).any(func(id: String) -> bool: return (wonders.spots.has(id) and wonders.spots[id].xz.y < -2000.0) or (wonders.small.has(id) and wonders.small[id].xz.y < -2000.0)):
			await scene.north_built
		scene.player.visible = false
		scene.player.process_mode = Node.PROCESS_MODE_DISABLED
		wonders.player = you
		scene.terrain.viewer = you
	else:
		_lawn()
	scene.add_child(cam)
	scene.add_child(you)
	cam.current = true
	wonders.set_process(false)
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	var ids: Array = Array((args.only as String).split(",")) if args.has("only") else VIEWS.keys()
	for id: String in ids:
		if args.has("land") and not wonders.spots.has(id) and not wonders.small.has(id) and not WonderCatalog.get_def(id).get("roam", false):
			print("NO PLACE for ", id)
			continue
		var t0 := Time.get_ticks_msec()
		you.global_position = Vector3(0, scene.gen.height_at(0, 0), 0)
		if wonders.spots.has(id) or args.has("land"):       # roamers are watched from the open vale
			var s: Dictionary = wonders.small[id] if wonders.small.has(id) else wonders.spots[id if wonders.spots.has(id) else "long_table"]
			you.global_position = Vector3(s.xz.x, scene.gen.height_at(s.xz.x, s.xz.y), s.xz.y)
		cam.global_position = you.global_position + Vector3(0, 2, 0)
		if not args.has("land") and not WonderCatalog.get_def(id).get("roam", false):
			(wonders.small if id.contains("#") else wonders.spots)[id] = {"xz": Vector2.ZERO, "yaw": 0.0}
		var w: Wonder = await wonders._make(id)
		print("BUILT ", id, " in ", Time.get_ticks_msec() - t0, " ms")
		for h: float in hours:
			if w.def.get("roam", false):
				h = 23.0              # they only come at night
			WorldTime.set_time(2, h)
			for v: Array in VIEWS[id if VIEWS.has(id) else id.get_slice("#", 0) + "#0"]:
				if args.has("views") and not v[0] in (args.views as String).split(","):
					continue
				await _view(w, v, h)
		if not args.has("land"):
			w.free()
	OS.kill(OS.get_process_id())


func _view(w: Wonder, v: Array, h: float) -> void:
	var base := w.global_transform
	if w.def.get("roam", false):
		base = Transform3D(Basis(), you.global_position)
		if v[0] in ["pass", "far"]:
			w.call("appear", 150.0 if v[0] == "pass" else 260.0)
		if v[0] == "line":
			for e: Dictionary in scene.trails.edges if args.has("land") else [{}]:     # the first stop it can be seen from
				if w.call("appear"):
					break
				var stop: Vector2 = e.pts[e.pts.size() / 2]
				you.global_position = Vector3(stop.x, scene.gen.height_at(stop.x, stop.y), stop.y)
			base = Transform3D(Basis(), you.global_position)
		if v[0] == "pass" or v[0] == "under":
			w.global_position = base * (v[2] as Vector3)
			w.set("_t", 30.0)
		if v[0] == "seen":
			w.set("_noticed", 0.01)
	if (v[0] as String).begins_with("face"):       # in front of one of the statues
		base = (w.get("_all")[int((v[0] as String).trim_prefix("face"))].node as Node3D).global_transform
	var eye := base * (v[1] as Vector3)
	var ground: float = scene.gen.height_at(eye.x, eye.z)
	eye.y = maxf(ground + (v[1] as Vector3).y * (1.0 if (v[1] as Vector3).y < 9.0 else 0.0), ground + 1.0)
	if not w.def.get("roam", false):
		you.global_position = base * (v[4] as Vector3) if v.size() > 4 else eye
		you.global_position.y = scene.gen.height_at(you.global_position.x, you.global_position.z)
	cam.global_position = eye
	cam.look_at(base * (v[2] as Vector3))
	cam.fov = 62.0
	if v[0] == "sole":                               # straight down at one of them
		var way: PackedVector3Array = w.get("_path")
		var n: int = way.size() / 2
		var a := w.global_transform * way[n]
		a.y = scene.gen.height_at(a.x, a.z)
		you.global_position = a
		cam.global_position = a + (w.global_basis * (way[n - 1] - way[n])).normalized() * 0.35 + Vector3(0, 0.75, 0)
		cam.look_at(a + (w.global_basis * (way[n + 1] - way[n])).normalized() * 0.25)
	if v[0] == "print":                              # over the shoulder of whoever follows them
		var path: PackedVector3Array = w.get("_path")
		for i in 3:
			var p := w.global_transform * path[path.size() / 2 + [-3, -3, 1][i]]
			p.y = scene.gen.height_at(p.x, p.z) + [0.0, 1.5, 0.0][i]
			if i == 0:
				you.global_position = p
			elif i == 1:
				cam.global_position = p
			else:
				cam.look_at(p)
	if w.id == "dark_eyes" and v[0] == "fire":
		w.call("_strike")
	if w.id == "barrow" and v[0] == "it":
		w.set("_woken", false)
		w.call("wake_it")
	if w.id == "grass_hunter" and v[0] == "chase":      # coming straight at you
		w.set("_sulk", 0.0)
		w.set("_at", Vector2(9, 1))
		w.set("_way", Vector2(-1, 0))
	if v[0] == "isle":
		cam.global_position = base * (v[1] as Vector3) + Vector3(0, w.g(0, 0), 0)
		cam.look_at(base * (v[2] as Vector3) + Vector3(0, w.g(0, 0), 0))
	if w.id == "house_shadow" and v[0] == "door":
		w.set("_open", 2.4)
	if w.id.begins_with("restack") and v[0] == "down":
		w.call("_push")
	if w.id.begins_with("knocking_trunk") and v[0] == "open":
		w.set("_open", 0.001)
	if v[0] == "reeled":
		w.set("_reel", -1.0)
	if w.id == "audience" and v[0] == "show":
		w.set("_show", 0.0)
	if v[0] == "bottle":
		var spots := w.find_children("*", "", true, false).filter(func(n: Node) -> bool: return n is SecretSpot)
		cam.global_position = (spots[0] as Node3D).global_position + Vector3(0.35, 0.55, 0.45)
		cam.look_at((spots[0] as Node3D).global_position - Vector3(0, 0.2, 0))
	if v[0] in ["came", "creep", "close"] and not w.def.get("roam", false):   # nobody is looking
		cam.look_at(cam.global_position + Vector3.UP, Vector3.BACK)
	var steps := int(float(v[3]) * 30.0) + 2
	for i in steps:
		w.tick(1.0 / 30.0, Vector2(you.global_position.x - w.global_position.x, you.global_position.z - w.global_position.z).length())
	if w.def.get("roam", false):
		cam.look_at((w.get("_lan")[5].node as Node3D).global_position if w.id == "procession" else w.global_position + Vector3(0, 22 if w.id == "long_walker" else 0, 0))
		if w.id == "procession" and v[0] == "close":
			cam.fov = 26.0
		if v[0] == "by":                             # standing beside the way as they come
			var mid: Vector3 = (w.get("_lan")[2].node as Node3D).global_position
			var ahead := (mid - (w.get("_lan")[4].node as Node3D).global_position).normalized()
			you.global_position = mid + ahead * 6.0 + ahead.cross(Vector3.UP) * 6.5
			you.global_position.y = scene.gen.height_at(you.global_position.x, you.global_position.z)
			cam.global_position = you.global_position + Vector3(0, 1.7, 0)
			for i in 20:
				w.tick(1.0 / 30.0, 6.0)
			cam.look_at((w.get("_lan")[3].node as Node3D).global_position)
		if v[0] in ["zoom", "seen"]:
			cam.fov = 11.0
	if v[0] in ["came", "creep", "close"] and not w.def.get("roam", false):
		cam.look_at(base * (v[2] as Vector3))
	if args.has("land"):
		await scene.terrain.refresh_now(eye)
		var gc: Node = scene.get_node_or_null("GroundCover")
		if gc:
			scene.player.global_position = you.global_position if not w.def.get("roam", false) else eye
			await gc.refresh_now()
	for i in 4:
		await process_frame
	for c in root.find_children("*", "CanvasLayer", true, false):
		(c as CanvasLayer).visible = false
	RenderingServer.force_draw(false)
	var with := _cost()
	if args.has("cost"):
		w.visible = false
		RenderingServer.force_draw(false)
		var bare := _cost()
		w.visible = true
		print("COST ", w.id, " ", v[0], ": ", with.x - bare.x, " draws, ", (with.y - bare.y) / 1000, "k triangles")
	RenderingServer.force_draw(false)
	var path := "%s/%s_%s_%02d.jpg" % [args.out, w.id.replace("#", ""), v[0], int(h)]
	root.get_texture().get_image().save_jpg(path, 0.88)
	print("SAVED ", path, "  draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))


func _cost() -> Vector2i:
	return Vector2i(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))


## Just enough of a world for a wonder to stand in.
func _lawn() -> void:
	var gen := Lawn.new()
	gen.b = int(args.biome)
	var s := GDScript.new()
	s.source_code = "extends Node3D\nvar gen\nvar player\nvar ready_to_play := true\nvar wonders\n"
	s.reload()
	scene = s.new()
	scene.gen = gen
	root.add_child(scene)
	current_scene = scene
	PlayerData.register_items(WonderCatalog.ITEMS)
	wonders = Wonders.new()
	wonders.gen = gen
	wonders.beyond = scene
	wonders.player = you
	scene.add_child(wonders)
	var we := WorldEnvironment.new()
	we.environment = load("res://art/lighting/env_beyond_day.tres")
	scene.add_child(we)
	var sun: Node3D = load("res://art/lighting/sun_rig.tscn").instantiate()
	scene.add_child(sun)
	DayNight.attach(scene)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 101:
		for i in 101:
			var x := (i - 50) * 8.0
			var z := (j - 50) * 8.0
			st.set_uv(Vector2(x, z) * 0.1)
			st.add_vertex(Vector3(x, gen.height_at(x, z), z))
	for j in 100:
		for i in 100:
			var a := j * 101 + i
			for q: int in [a, a + 1, a + 101, a + 1, a + 102, a + 101]:
				st.add_index(q)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = SecretMats.get_mat("mound_vale")
	scene.add_child(mi)
