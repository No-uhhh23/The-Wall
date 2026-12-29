extends Node
## What the story costs. The Sleeper in the Wall carries the fallen home, and
## it is running out of strength: people you know come back breathing and do
## not wake. They lie at the Shrine of Accord, gone from their usual places,
## until the ending (which decides who wakes).
##
##   * after chapter 4 and chapter 6 one more regular falls into the sleep,
##   * on the night of the raid (chapter 8) the shard's light drains while
##     Lanternbound stand in the plaza; if it goes out, someone you are fond
##     of is lost to the sleep too,
##   * once you know who pays for waking at the Shrine (chapter 9), each time
##     you die beyond the Wall someone else pays for it,
##   * the mountain shakes, more often as the story goes on.
##
## One of these sits in both play scenes (StoryOutpost / StoryBeyond add it).
## State is in Journey.flags: sleepers [keys], sleep_debt, falls, sleep_beats.
## Nobody in your party or in an open side quest is ever taken.
## Preload it: const LongSleep := preload("res://scripts/story/long_sleep.gd")

const Foley := preload("res://scripts/polish/foley.gd")
const Wardrobe := preload("res://scripts/characters/wardrobe.gd")
## Who the story takes first, if they can be spared, and after which chapter.
const BEATS := [[&"mq4_lantern_mirefen", ["pell", "wren", "madge"]], [&"mq6_ash_and_oath", ["tam", "jory", "dorran"]]]
const MOST := 6
const MAREN := "Maren"

## What people say of each of them, standing at the Shrine.
const VIGIL := {
	"pell": "Pell Brightwater. The Ledge has been quiet for days. Nobody had the heart to tell him he sang flat, and now nobody would mind.",
	"tam": "Tam Fennick. First season. His pack is under the bench, buckled twice so nobody can take it again.",
	"wren": "Wren Ashdown. Ink on her fingers still. Somebody has put her last map in her hands, the right way up.",
	"madge": "Margery Coyle. Three people have left coins beside her. She would have counted them by now.",
	"jory": "Old Jory Thistle. He never trusted a bed he hadn't made himself. There is dog hair on the blanket.",
	"dorran": "Captain Dorran Ashby. Asleep at attention. Somebody polished his badge this morning.",
	"ardan": "Ardan Vey. Forty crossings. He told everyone the forty-first would be the easy one.",
	"kes": "Kestrel Marrow. Both hands in plain sight, for once. It looks wrong.",
	"ottoline": "Sister Ottoline. She sat up with the others, every night. Now they take turns sitting up with her.",
	"mordecai": "Mordecai Thrale. He sold relics for thirty years. Somebody has put one back.",
	"grenn": "Grenn Halvard. He takes up most of the bench. Nobody has asked him to move. Nobody ever did.",
	"seraphine": "Seraphine Duval. Her sword is laid beside her, edge out, the way she would have insisted.",
}

var hosts: OutpostHosts       # outpost only
var beyond := false
var shard := -1.0             # the light on the night of the raid, 100..0; below 0 = no raid
var _lying: Dictionary = {}   # key -> Node3D
var _kept: Dictionary = {}    # key -> their own body, hidden while they sleep
var _tremor_t := 60.0
var _bar: Control
var _player: Node3D


# --- state ----------------------------------------------------------------------

static func sleepers() -> Array:
	var l: Variant = Journey.flags.get("sleepers", [])
	return l if l is Array else []


static func asleep(key: String) -> bool:
	return key in sleepers()


static func falls() -> int:
	return int(Journey.flags.get("falls", 0))


static func can_take(key: String) -> bool:
	return not asleep(key) and not People.in_party(key) and not SideQuests.involves(key)


## The regular you care for most, of those who can be spared.
static func dearest() -> String:
	var best := ""
	var best_a := -1000
	for key: String in PeopleRoster.REGULARS:
		if can_take(key) and People.affinity(key) > best_a:
			best = key
			best_a = People.affinity(key)
	return best


static func take(key: String) -> bool:
	if key == "" or asleep(key) or sleepers().size() >= MOST:
		return false
	var l := sleepers().duplicate()
	l.append(key)
	Journey.flags["sleepers"] = l
	Journey.save()
	return true


## The ending wakes them. At dawn the Beacon burns what was nearest to going
## out: the one who has slept longest stays asleep.
static func wake_all(ending: String) -> Array:
	var woke := sleepers().duplicate()
	var left: Array = []
	if ending == "dawn" and not woke.is_empty():
		left = [woke.pop_front()]
	Journey.flags["sleepers"] = left
	Journey.flags["sleep_debt"] = 0
	return woke


static func names(keys: Array) -> String:
	var out := PackedStringArray()
	for k: String in keys:
		out.append(PeopleRoster.short(k))
	if out.size() < 2:
		return "".join(out)
	return ", ".join(out.slice(0, -1)) + " and " + out[-1]


# --- in the scenes ---------------------------------------------------------------

func _ready() -> void:
	Combat.events.killed.connect(_on_killed)
	_tremor_t = randf_range(50.0, 120.0)


func _exit_tree() -> void:
	if Combat.events.killed.is_connected(_on_killed):
		Combat.events.killed.disconnect(_on_killed)


func _on_killed(victim: Node, _killer: Node) -> void:
	if not Combat.is_local_player(victim):
		return
	Journey.flags["falls"] = falls() + 1
	if shard >= 0.0:
		shard = maxf(shard - 20.0, 0.0)
	if beyond and Journey.flags.get("sleep_known", false) and not MainQuest.act_three_done():
		Journey.flags["sleep_debt"] = int(Journey.flags.get("sleep_debt", 0)) + 1


## Called by StoryOutpost when the outpost has loaded: who did not wake while
## you were gone? Returns the new sleepers.
func homecoming() -> Array:
	var fresh: Array = []
	if not MainQuest.act_three_done():
		var done: Array = Journey.flags.get("sleep_beats", [])
		for beat: Array in BEATS:
			var q: Dictionary = Journey.quests.get(String(beat[0]), {})
			if q.get("state", "") != "done" or String(beat[0]) in done:
				continue
			done = done + [String(beat[0])]
			for key: String in beat[1]:
				if can_take(key) and take(key):
					fresh.append(key)
					break
		Journey.flags["sleep_beats"] = done
		if int(Journey.flags.get("sleep_debt", 0)) > 0:
			Journey.flags["sleep_debt"] = 0    # one death or five, one person
			var who := dearest()
			if take(who):
				fresh.append(who)
	for key in sleepers():
		lay_out(key)
	_dim_shrine()
	return fresh


## Puts a sleeper on a bier by the Shrine and takes them off the streets.
func lay_out(key: String) -> void:
	if beyond or _lying.has(key) or hosts == null:
		return
	var folk: Node = hosts.get_parent().get_node_or_null("PeopleOutpost")
	if folk:
		var npcs: Dictionary = folk.get("npcs")
		var body: Variant = npcs.get(key)
		if is_instance_valid(body):
			folk.call("_set_present", body, false)   # kept, not freed: prompts still point at it
			_kept[key] = body
		npcs.erase(key)
	var n := _lying.size()
	var root := Node3D.new()
	root.name = "Sleeper_" + key
	add_child(root)
	_lying[key] = root
	# In two rows on the south side of the fountain, feet toward the crystal.
	var c: Vector3 = hosts.spot("TourShrine") + Vector3(0, 0, -8.5)
	var a := PI * 0.5 + (float(n % 3) - 1.0) * 0.42 + (0.21 if n >= 3 else 0.0)
	var at := c + Vector3(cos(a), 0, sin(a)) * (11.6 if n < 3 else 14.6)
	var q := PhysicsRayQueryParameters3D.create(at + Vector3(0, 6, 0), at - Vector3(0, 6, 0), 1)
	var hit := hosts.get_parent().get_viewport().world_3d.direct_space_state.intersect_ray(q)
	root.global_position = hit.position if not hit.is_empty() else at
	root.rotation.y = atan2(cos(a), sin(a))
	var tm := TownMesh.new()
	tm.box(Vector3(0, 0.28, 0), Vector3(0.95, 0.56, 2.2), "stone_big")
	tm.box(Vector3(0, 0.6, 0), Vector3(0.86, 0.08, 2.1), "cloth_bed", Vector3.ZERO, false)
	for s: Array in [[-0.62, -0.9, 0.26], [0.64, -0.5, 0.18], [-0.66, 0.7, 0.2], [0.6, 0.95, 0.3]]:
		tm.cyl(Vector3(s[0], 0.0, s[1]), 0.05, s[2], "parchment", 7)
		tm.blob(Vector3(s[0], float(s[2]) + 0.05, s[1]), Vector3(0.03, 0.06, 0.03), "candle", 6, 4)
	tm.commit(root, "Bier")
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.72, 0.4)
	light.light_energy = 0.9
	light.omni_range = 3.5
	light.position = Vector3(0, 1.1, 0)
	root.add_child(light)
	var i := PeopleRoster.info(key)
	var b: Adventurer = load("res://scenes/characters/npc.tscn").instantiate()
	b.display_name = i.name
	b.class_id = i.cls
	b.sex = i.sex
	root.add_child(b)
	b.remove_from_group("damageable")
	b.position = Vector3(0, 0.78, 0.95)
	b.rotation = Vector3(-PI * 0.5, 0, 0)
	Wardrobe.regular(b, key)
	var col := b.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if col:
		col.disabled = true
	b.process_mode = Node.PROCESS_MODE_DISABLED
	hosts.add_interaction(func() -> Vector3: return root.global_position if is_instance_valid(root) else Vector3(0, -999, 0), 2.6,
		func() -> String: return "Sit with %s" % PeopleRoster.short(key),
		func() -> void: await hosts.dialogue.say([["", VIGIL.get(key, "%s, breathing, and not waking." % i.name)]]),
		func() -> bool: return is_instance_valid(root) and asleep(key) and not hosts.intro_active)


## Everyone who woke gets off the bier and goes back to their day.
func rise() -> void:
	var folk: Node = hosts.get_parent().get_node_or_null("PeopleOutpost") if hosts else null
	for key: String in _lying.keys():
		if asleep(key):
			continue
		if is_instance_valid(_lying[key]):
			(_lying[key] as Node3D).visible = false
		_lying.erase(key)
		if folk and is_instance_valid(_kept.get(key)):
			(folk.get("npcs") as Dictionary)[key] = _kept[key]
			folk.call("_set_present", _kept[key], true)
		elif folk:
			folk.call("_spawn", key)
	_dim_shrine()


## The crystal shrinks and its light fails with every sleeper.
func _dim_shrine() -> void:
	if hosts == null:
		return
	var crystal := hosts.get_parent().find_child("ShrineCrystal", true, false) as Node3D
	if crystal:
		crystal.scale = Vector3.ONE * maxf(1.0 - sleepers().size() * 0.09, 0.45)


func bell(times: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	for i in times:
		var p := AudioStreamPlayer.new()
		p.bus = Foley.bus()
		p.stream = Foley.stream("bell")
		p.volume_db = -7.0
		add_child(p)
		p.play()
		p.finished.connect(p.queue_free)
		await get_tree().create_timer(2.4, false).timeout
		if not is_inside_tree():
			return


# --- the night of the raid ----------------------------------------------------------

func start_raid() -> void:
	shard = 100.0
	_build_bar()


## `raiders` still standing pull at the shard. Returns false once it is out.
func drain(raiders: int, delta: float) -> bool:
	if shard < 0.0:
		return true
	shard = maxf(shard - raiders * 0.32 * delta, 0.0)
	if _bar:
		_bar.queue_redraw()
	return shard > 0.0


## The raid is over. Returns who was lost ("" if the light held).
func end_raid() -> String:
	var out := shard == 0.0
	shard = -1.0
	if _bar:
		_bar.get_parent().queue_free()
		_bar = null
	Journey.flags["shrine_held"] = not out
	if not out:
		return ""
	var who := dearest()
	if not take(who):
		return ""
	lay_out(who)
	_dim_shrine()
	return who


func _build_bar() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 6
	layer.add_to_group(DeathCard.ASIDE)
	add_child(layer)
	_bar = Control.new()
	_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bar.position = Vector2(-180, 142)   # under the notices
	_bar.size = Vector2(360, 44)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_bar)
	_bar.draw.connect(func() -> void:
		if _bar == null:
			return   # the night ended this very frame
		var k := clampf(shard / 100.0, 0.0, 1.0)
		var col := Color(0.55, 0.88, 1.0).lerp(Color(0.95, 0.3, 0.25), smoothstep(0.45, 0.1, k))
		_bar.draw_string(UiTheme.font("heading_bold"), Vector2(0, 14), "THE SHARD'S LIGHT", HORIZONTAL_ALIGNMENT_CENTER, 360, 15, Color(0.97, 0.94, 0.86))
		_bar.draw_rect(Rect2(0, 22, 360, 9), Color(0.05, 0.04, 0.08, 0.85))
		_bar.draw_rect(Rect2(1, 23, 358.0 * k, 7), col))


# --- the mountain stirs ----------------------------------------------------------------

func _process(delta: float) -> void:
	if not MainQuest.act_one_done() or MainQuest.act_three_done():
		return
	_tremor_t -= delta
	if _tremor_t > 0.0:
		return
	var late := MainQuest.act_two_done()
	_tremor_t = randf_range(80.0, 170.0) if late else randf_range(170.0, 330.0)
	tremor(0.9 if late else 0.5)


func tremor(power: float) -> void:
	if not is_instance_valid(_player):
		for p in get_tree().get_nodes_in_group("players"):
			if Combat.is_local_player(p):
				_player = p
	if DisplayServer.get_name() != "headless":
		var s := AudioStreamPlayer.new()
		s.bus = Foley.bus()
		s.stream = Foley.stream("thunder_0")
		s.pitch_scale = 0.5
		s.volume_db = linear_to_db(power) - 4.0
		add_child(s)
		s.play()
		s.finished.connect(s.queue_free)
	if not GameSettings.get_value("camera_shake") or not is_instance_valid(_player):
		return
	var cam := _player.get_node_or_null("CameraPivot/SpringArm3D/Camera3D") as Camera3D
	var t := 0.0
	while t < 2.6 and is_instance_valid(cam) and is_inside_tree():
		var k := sin(PI * t / 2.6) * power
		cam.h_offset = sin(t * 47.0) * 0.035 * k
		cam.v_offset = sin(t * 39.0 + 1.0) * 0.045 * k
		await get_tree().process_frame
		t += get_process_delta_time()
	if is_instance_valid(cam):
		cam.h_offset = 0.0
		cam.v_offset = 0.0
