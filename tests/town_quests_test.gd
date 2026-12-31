extends SceneTree
## The three towns' questlines, played from finding the town to the last reward
## in the real land beyond: people are spoken to, reeds are played, lamps lit,
## the tide swum, the duel fought. One town and one ending a run:
##   godot --headless --fixed-fps 60 --path . --script res://tests/town_quests_test.gd -- town=stillreed end=0
##   end=0..2    which of the last quest's choices to make
##   save=<cfg>  go on from this save file instead of a new character
##   rough       get everything wrong once first: be heard, let the dark take you,
##               be caught by a shark, lose the duel
##   shots=<dir> a picture of every place a step sends you to (needs a renderer, not --headless)
##   paper       no world: every quest down every branch, every name checked,
##               every spoken line has its recording (a few seconds)
## While a town isn't built, stand-ins wait where its people would be.

const Tales := preload("res://scripts/quests/towns/town_tales.gd")
const LAST := {"stillreed": &"tq_still_4", "candlewake": &"tq_candle_4", "nevertide": &"tq_tide_4"}
const SETS := {"stillreed": "hushweave", "candlewake": "wakeglass", "nevertide": "reefbound"}
const GIFTS := {"stillreed": [&"merrows_rope", &"kept_glow"], "candlewake": [&"the_snuffer", &"candle_end"], "nevertide": [&"the_kedge", &"tide_glass"]}

var bad := 0
var SQ: Node
var end := 0
var wronged := {}        # steps where the first try was wrong on purpose
var seen := {}           # kinds of step played
var finished := false
var rough := false
var spoilt := {}         # steps already got wrong once
var shots := ""
var _held := 0
var looked := {}         # steps whose places were looked at
var highest := 0.0       # how far up the tide has carried you by swimming


func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
	print(("PASS  " if c else "FAIL  ") + what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await process_frame
	SQ = root.get_node("SideQuests")
	var o := {"town": "stillreed", "end": "0", "save": "", "shots": ""}
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=")
		if kv.size() == 2:
			o[kv[0]] = kv[1]
	if "paper" in OS.get_cmdline_user_args():
		_paper()
	else:
		end = int(o.end)
		shots = o.shots
		RenderingServer.render_loop_enabled = shots == ""
		rough = "rough" in OS.get_cmdline_user_args()
		await _play(o.town, o.save)
	ok(finished or "look" in OS.get_cmdline_user_args(), "played to the end")
	print("town_quests_test: %d failed" % bad)
	OS.kill(OS.get_process_id())


# ------------------------------------------------------------------- on paper

func _paper() -> void:
	finished = true
	SaveGame.new_game("metal", "male", "Test")
	SaveGame.intro_done = true
	PlayerData.ensure_started()
	var wrong: Array = []
	for id: StringName in Tales.all_quests():
		var d: Dictionary = SQ.def(id)
		if not Tales.has_person(d.giver):
			wrong.append("%s giver %s" % [id, d.giver])
		for it in d.rewards.get("items", []):
			if PlayerData.item(it).get("description", "") == "Unknown item.":
				wrong.append("%s reward %s" % [id, it])
			elif not ResourceLoader.exists(PlayerData.item(it).icon):
				wrong.append("%s icon of %s" % [id, it])
		for st: Dictionary in d.steps:
			for k in [st.get("npc", ""), st.get("with", "")] + st.get("people", []).map(func(x): return x.npc):
				if k != "" and Tales.town_of(k) != d.town:
					wrong.append("%s.%s person %s" % [id, st.id, k])
			if st.has("site") and not TownSpots.SPOTS[st.site.town].has(st.site.spot):
				wrong.append("%s.%s spot %s" % [id, st.id, st.site.spot])
			if st.get("fx", {}).has("mount") and MountCatalog.get_mount(st.fx.mount).is_empty():
				wrong.append("%s.%s mount" % [id, st.id])
			for m in st.get("mobs", []):
				if not MobCatalog.has(m):
					wrong.append("%s.%s mob %s" % [id, st.id, m])
	ok(wrong.is_empty(), "every name in the stories exists %s" % [wrong])
	var runs := 0
	var stuck: Array = []
	for id: StringName in Tales.all_quests():
		for branch in 4:
			root.get_node("Journey").flags["side"] = {"q": {}, "no": {}, "fates": {}, "back": []}
			SQ.accept(id)
			for guard in 30:
				if not SQ.is_active(id):
					break
				var st: Dictionary = SQ.step(id)
				for i in SQ.goal(st):
					SQ.progress(id, i if st.kind not in ["kill", "tones"] else -1)
				var opts: Array = st.get("options", [])
				SQ.complete_step(id, opts[branch % opts.size()] if not opts.is_empty() else {})
			runs += 1
			if SQ.state(id).get("state", "") != "done":
				stuck.append("%s/%d" % [id, branch])
	ok(stuck.is_empty(), "%d playthroughs on paper finish %s" % [runs, stuck])
	var left: Array = PlayerData.bag.filter(func(e): return String(e.id).begins_with("tq_")).map(func(e): return e.id)
	ok(left.is_empty(), "no quest things left in the bag %s" % [left])
	var mute: Array = []
	var all := Tales.spoken()
	var speech: Node = root.get_node("People").voice
	for l: Array in all:
		if not speech._has_clip(speech.bank_path(l[0], speech.spoken_text(l[1]))):
			mute.append(l)
	ok(mute.is_empty(), "%d of %d spoken lines are recorded %s" % [all.size() - mute.size(), all.size(), mute.slice(0, 4)])


# ----------------------------------------------------------------- in the world

func _play(town: String, from: String) -> void:
	if from != "":
		DirAccess.make_dir_recursive_absolute(SaveGame.path(1).get_base_dir())
		DirAccess.copy_absolute(from, ProjectSettings.globalize_path(SaveGame.path(1)))
		ok(SaveGame.load_game(1), "the old save opens (%s)" % SaveGame.char_name)
		ok(not SaveGame.extra.has("towns_found"), "and has never heard of the towns")
	else:
		SaveGame.new_game("metal", "female", "Test")
		SaveGame.intro_done = true
	PlayerData.ensure_started()
	PlayerData.level = maxi(PlayerData.level, 12)
	var had: Array = PlayerData.bag.map(func(e): return e.id)
	BeyondTravel.pending_spawn = &"deepwood_hollow"
	var b: Node = load("res://scenes/beyond/beyond.tscn").instantiate()
	root.add_child(b)
	var since := Time.get_ticks_msec()
	while not b.get("ready_to_play") and Time.get_ticks_msec() - since < 90000:
		await physics_frame
	for i in 60:
		await physics_frame
	var s: Node = b.get_node("SideQuestScene")
	var p: Node3D = b.player
	p.get_node("PlayerController").set_physics_process(false)
	for m in b.find_children("*", "MobSpawner", true, false):
		m.process_mode = Node.PROCESS_MODE_DISABLED
	ok(Tales.TALES[town].QUESTS.keys().all(func(id): return not SQ.can_offer(id)), "nobody asks anything before the town is found")

	# Walking in.
	p.global_position = BeyondTowns.spot(town, "gate").origin + Vector3(0, 1.0, 0)
	for i in 240:
		await physics_frame
	var stand_ins := 0
	for key: String in BeyondTowns.TOWNS[town].people:
		if BeyondTowns.person(town, key) == null:
			_stand_in(b, town, key)
			stand_ins += 1
	if not BeyondTowns.is_found(town):
		print("      (not found by walking in: this town isn't built here, %d stand-ins)" % stand_ins)
		BeyondTowns.mark_found(town)
	await physics_frame
	for i in 300:                                             # the ground comes in on its own threads
		if _floor_under(p, BeyondTowns.spot(town, "gate").origin):
			break
		await physics_frame
	var gate := BeyondTowns.spot(town, "gate").origin
	if absf(b.gen.height_at(gate.x, gate.z) - gate.y) < 20.0:
		ok(_floor_under(p, gate), "there is ground to stand on")
	else:
		print("      (the land here isn't shaped for the town yet: %.0f m where it wants %.0f)" % [b.gen.height_at(gate.x, gate.z), gate.y])
	if "look" in OS.get_cmdline_user_args():
		return

	for id: StringName in Tales.TALES[town].QUESTS:
		var d: Dictionary = SQ.def(id)
		if not await _accept(s, p, d.giver, id):
			ok(false, "%s: %s offers it" % [d.title, d.giver])
			return
		var trail := ""
		var fine := true
		for guard in 20:
			var st: Dictionary = SQ.step(id)
			if st.is_empty():
				break
			seen[st.kind] = true
			var t0 := Time.get_ticks_msec()
			fine = await _step(s, p, id, st)
			trail += " %s(%s %.0fs)" % [st.id, st.kind, (Time.get_ticks_msec() - t0) / 1000.0]
			if not fine:
				break
		ok(fine and SQ.state(id).get("state", "") == "done", "%s:%s" % [d.title, trail])
		if not fine:
			return
	for i in 60:
		await physics_frame

	var got: Array = PlayerData.bag.map(func(e): return e.id)
	for q in ["head", "chest", "hands", "legs", "feet"]:
		ok(StringName("%s_%s" % [SETS[town], q]) in got, "%s %s is in the bag" % [SETS[town], q])
	for g in GIFTS[town]:
		ok(g in got, "%s is in the bag" % PlayerData.item(g).name)
	ok(had.all(func(x): return x in got), "and nothing you had is gone")
	ok(got.all(func(x): return not String(x).begins_with("tq_")), "no quest things left over")
	var want: String = SQ.def(LAST[town]).steps.filter(func(st): return st.id == "choose")[0].options[end].pick
	ok(Tales.ending(town) == want, "the story ended as chosen (%s)" % want)
	print("      the town is now '%s'" % BeyondTowns.state(town))
	if town == "nevertide":
		ok(MountCatalog.owns("tideray") and MountCatalog.active_id() == "tideray", "the tide ray is yours")
	if town == "candlewake":
		ok(SaveGame.extra.get("town_home", "") == "candlewake" or want == "out", "the bricked up house is yours (%s)" % SaveGame.extra.get("town_home", ""))
		if SaveGame.extra.get("town_home", "") != "":
			var u: Dictionary = s.towns.home_use()
			ok(not u.is_empty(), "and its door knows you")
	ok("town_" + town in str(SaveGame.extra), "the title is yours")
	ok(s.towns._put_by.is_empty() and p.look.visible and p.is_ancestor_of(root.get_viewport().get_camera_3d()), "you see with your own eyes again, with everything back on the screen")
	var talkers := 0
	for key: String in BeyondTowns.TOWNS[town].people:
		if Tales.after(key) != "":
			talkers += 1
	ok(talkers >= 4, "%d people have a word about how it went" % talkers)
	ok(s.towns._held.is_empty() and p.gravity_scale == 1.0 and not s._busy, "everybody has gone home, and you weigh what you did")
	SaveGame.save()
	SaveGame.extra = {}
	ok(SaveGame.load_game() and BeyondTowns.is_found(town) and SaveGame.extra.has("town_states") == (BeyondTowns.state(town) != BeyondTowns.TOWNS[town].states[0]) or SaveGame.extra.has("town_states"), "it is all still so after saving and loading")
	finished = true
	if rough:
		var kinds := {"hush": 1, "dark": 1, "tide": 1, "duel": 1}
		ok(seen.keys().filter(func(k): return kinds.has(k)).all(func(k): return spoilt.has("done_" + k)), "got wrong once first, and picked up again: %s" % [spoilt.keys()])
		if seen.has("tide"):
			ok(highest > 6.0, "holding jump swims you up through the tide (%.1f m)" % highest)
	print("      kinds of step played: %s" % [seen.keys()])


func _stand_in(b: Node, town: String, key: String) -> void:
	var a: Node3D = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.display_name = BeyondTowns.person_name(town, key)
	a.set("sex", BeyondTowns.TOWNS[town].people[key][1])
	b.add_child(a)
	a.set_meta("town_id", town)
	a.set_meta("person", key)
	a.add_to_group("town_people")
	a.global_position = BeyondTowns.spot(town, key).origin + Vector3(0, 0.6, 0)


## Speaks to whoever, whatever they have to say.
func _accept(s: Node, p: Node3D, who: String, id: StringName) -> bool:
	for i in 60 * 30:
		if SQ.is_active(id) and not s._busy:
			return true
		_mind_the_box(s, {})
		if i % 20 == 0:
			_go_to(p, s.towns.where(who))
			_press(s)
		await physics_frame
	print("   no offer: ", who, " uses ", s.towns.uses.keys(), " can ", SQ.can_offer(id), " busy ", s._busy)
	return false


func _go_to(p: Node3D, at: Vector3, off := Vector3(1.2, 0.3, 0.4)) -> void:
	p.global_position = at + off
	p.velocity = Vector3.ZERO
	var cam := root.get_camera_3d()      # E is for what you look at
	if cam and Vector2(off.x, off.z).length() > 0.05:
		cam.look_at_from_position(at + off * Vector3(3, 0, 3) + Vector3(0, 2.0, 0), at + Vector3(0, 0.8, 0))


func _press(s: Node) -> void:
	if s._busy or s.dialogue.is_open:
		return
	s._prompts()
	if not s._near.is_empty():
		s._run(s._near.run)


## Goes on, or answers: the ending asked for, the answer that wins somebody
## round (wrongly first), or the first there is.
func _mind_the_box(s: Node, st: Dictionary) -> void:
	var box: Node = s.dialogue
	if not box.is_open:
		return
	if not box._waiting_choice:
		box._advanced.emit()
		return
	var asked: String = box._text.text.replace("[i]", "").replace("[/i]", "")
	var pick := 0
	if st.get("kind", "") == "riddle":
		for a in st.asks:
			if a[0] == asked:
				pick = a[2]
	elif st.get("id", "") == "choose":
		pick = end
		if shots != "" and _held < 500:                          # as the player sees it, once other messages have gone
			_held += 1
			return
		if shots != "":
			for i in 3:
				RenderingServer.force_draw(false)
			root.get_texture().get_image().save_jpg(shots + "/choose.jpg")
	elif st.get("kind", "") == "round":
		for x in st.people:
			if x.get("ask", "") == asked and x.options.any(func(y): return y.has("ok")):
				for k in x.options.size():
					if x.options[k].get("ok", false) == wronged.has(asked):
						pick = k
				wronged[asked] = true
	elif st.has("options") and st.get("ask", "") == asked:
		pick = end % st.options.size()
	box._picked.emit(mini(pick, box._choices.get_child_count() - 1))


func _step(s: Node, p: Node3D, id: StringName, st: Dictionary) -> bool:
	var hp := Combat.health_of(p)
	var t := 0
	while t < 60 * 150:
		t += 1
		if Combat.duel_of(p).is_empty():
			hp.health = maxf(hp.health, hp.max_health * 0.9)
		if SQ.step(id).get("id", "") != st.id and not s._busy and not s.dialogue.is_open:
			return true
		if s.dialogue.is_open:
			_mind_the_box(s, st)
		elif t % 15 == 0 and not s._busy:
			_act(s, p, id, st)
		await physics_frame
	var l: Dictionary = s._live.get(id, {})
	print("   stuck: %s %s, live %s busy %s found %s n %s night %s uses %s" % [id, st.id, not l.is_empty(), s._busy, SQ.state(id).found, SQ.state(id).n, WorldTime.is_night(),
		l.get("uses", []).map(func(u): return [u.text, s._open(u), u.r, p.global_position.distance_to(u.who.global_position if u.has("who") else u.at)])])
	return false


## One thing a player would do next.
func _act(s: Node, p: Node3D, id: StringName, st: Dictionary) -> void:
	if st.kind == "talk":
		_go_to(p, s.towns.where(st.npc))
		_press(s)
		return
	if st.kind == "round":
		for i in st.people.size():
			if not i in SQ.state(id).found:
				if s.towns._no.has(st.people[i].npc):          # walk off, come back
					s.towns._no.erase(st.people[i].npc)
				_go_to(p, s.towns.where(st.people[i].npc))
				_press(s)
				return
		return
	var l: Dictionary = s._live.get(id, {})
	if l.is_empty():
		_go_to(p, s.site_at(id, st), Vector3(2, 1.0, 2))
		return
	if not looked.has(st.id):
		looked[st.id] = true
		_look_at_places(p, st, l)
	if rough and not spoilt.get(st.id, false) and _spoil(s, p, st, l):
		return
	var foe := Combat.duel_of(p)
	if not foe.is_empty():
		var a := BeyondTowns.person(Tales.town_of(st.npc), st.npc)
		p.global_position = a.global_position + Vector3(1.4, 0.2, 0)
		Combat.deal_damage(p, a, Combat.health_of(a).max_health * 0.3)
		return
	for m in s._alive(l):
		if m.is_in_group("damageable"):
			_go_to(p, m.global_position, Vector3(2, 0.4, 0))
			m.take_damage(99999.0, p)
			return
	if st.kind == "tones" and l.heard:
		var want: Array = s.towns._phrase(id, st)
		var i: int = want[l.played.size()]
		if not wronged.has(st.id):
			wronged[st.id] = true
			i = (i + 1) % 4
		_go_to(p, l.reeds[i].global_position, Vector3(0, 0.2, 0.3))
		s._prompts()
		if s._near.get("text", "") == "Sound this one":
			s._run(s._near.run)
		return
	for u in l.uses:
		if s._open(u):
			_go_to(p, u.who.global_position if u.has("who") else u.at, Vector3(0.7, 0.3, 0.3))
			_press(s)
			return
	_go_to(p, s.site_at(id, st), Vector3(1, 1.0, 1))


## Gets a step wrong the way a player would. True while that is still going on.
func _spoil(s: Node, p: Adventurer, st: Dictionary, l: Dictionary) -> bool:
	var tag: String = "done_" + st.kind
	match st.kind:
		"hush":
			if not l.has("ran"):
				l["ran"] = 0
			elif _far(p, l.at) > 20.0:                          # put back on the causeway
				spoilt[tag] = true
				spoilt[st.id] = true
				return true
			_go_to(p, l.at)
			l.ran += 1
			p.velocity = Vector3(9, 0, 0)                      # stamping about
			l.loud = 2.0
			if l.ran > 40:
				return false
		"dark":
			var out: Vector3 = BeyondTowns.frame(st.site.town).origin if st.has("ring") else l.at
			var r := 70.0 if st.has("ring") else float(st.get("spread", 6.0)) + 3.0
			if not s.towns._dark_enough(st):
				return false                                   # wait for the night first
			if not l.has("strayed"):
				l["strayed"] = true
				if not st.has("ring"):
					_look_where_dark_leaves(s, p, st, l)
				p.global_position = s.ground(out + Vector3(r, 0, 0)) + Vector3(0, 0.3, 0)
			var gone: float = l.deep
			if gone > 0.8:
				l["was"] = gone
			elif l.get("was", 0.0) > 0.8 and not s._busy:      # taken, told about it, and let go again
				ok(_far(p, l.at) < 3.2, "the dark leaves you where %s starts (%.1f m)" % [st.id, _far(p, l.at)])
				_look_where_dark_leaves(s, p, st, l)
				spoilt[tag] = true
		"tide":
			if not WorldTime.is_night():
				return false
			if not l.has("dived"):
				l["dived"] = p.global_position.y
				_go_to(p, s.ground(l.at), Vector3(0, 0.3, 0))
			Input.action_press("jump")
			highest = maxf(highest, p.global_position.y - l.at.y)
			l["ticks"] = int(l.get("ticks", 0)) + 1
			if l.ticks == 30:
				Input.action_release("jump")
				l.sharks[0].global_position = p.global_position + Vector3(1.0, 0, 0)
				l.sharks[0]._after = 3.0
				spoilt[tag] = true
			if l.ticks < 30:
				return true
		"duel":
			if not Combat.duel_of(p).is_empty():
				var a := BeyondTowns.person(Tales.town_of(st.npc), st.npc)
				Combat.health_of(p).health = 5.0
				Combat.health_of(p).invulnerable = false
				Combat.deal_damage(a, p, 60.0)
				if Combat.duel_of(p).is_empty():
					spoilt[tag] = true
			else:
				return false
		_:
			spoilt[st.id] = true
			return false
	if spoilt.has(tag):
		spoilt[st.id] = true
	return true


## After every lamp or candle: beside the last one lit, in its light, and free to walk off.
func _look_where_dark_leaves(s: Node, p: Adventurer, st: Dictionary, l: Dictionary) -> void:
	var was: Array = l.get("lit", [])
	var stood := p.global_position
	var bad: Array = []
	for k in l.spots.size() + 1:
		l["lit"] = l.spots.slice(0, k)
		var by: Vector3 = l.spots[k - 1] if k > 0 else l.at
		p.global_position = by + Vector3(0.4, 0.3, 0)
		var to: Vector3 = s.towns._back_to(st, l)
		p.global_position = to + Vector3(0, 0.6, 0)
		var ways := 0
		for i in 8:
			ways += int(not p.test_move(p.global_transform, Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 8.0) * 2.0))
		if _far(p, by) > 3.0 or ways < (6 if st.has("ring") else 2):
			bad.append("after %d: %.1f m off, %d ways" % [k, _far(p, by), ways])
	l["lit"] = was
	p.global_position = stood
	ok(bad.is_empty(), "%s: led back beside the last light, with room to walk off %s" % [st.id, bad])


## Is there room to stand at each thing a step puts down, and does it stand free?
func _look_at_places(p: Node3D, st: Dictionary, l: Dictionary) -> void:
	var space := p.get_world_3d().direct_space_state
	var body := CapsuleShape3D.new()
	body.radius = 0.3
	body.height = 1.6
	var thing := SphereShape3D.new()
	thing.radius = 0.12
	var bad_ones: Array = []
	var folk: Array = root.find_children("*", "CharacterBody3D", true, false).map(func(c): return c.get_rid())    # they walk on
	for u in l.uses:
		if u.has("who") or st.kind == "tide":
			continue
		var at: Vector3 = u.at
		var free := 0
		for i in 12:
			var d := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12.0) * minf(float(u.r) * 0.7, 1.7)
			var ray := PhysicsRayQueryParameters3D.create(at + d + Vector3(0, 1.4, 0), at + d - Vector3(0, 1.2, 0), 1)
			var hit := space.intersect_ray(ray)
			if hit.is_empty() or absf(hit.position.y - at.y) > 1.1:
				continue
			var q := PhysicsShapeQueryParameters3D.new()
			q.shape = body
			q.collision_mask = 1
			q.exclude = folk
			q.transform.origin = hit.position + Vector3(0, 0.95, 0)
			if space.intersect_shape(q, 1).is_empty() and space.intersect_ray(PhysicsRayQueryParameters3D.create(hit.position + Vector3(0, 1.2, 0), at + Vector3(0, 0.6, 0), 1, folk)).is_empty():
				free += 1
		var t := PhysicsShapeQueryParameters3D.new()
		t.shape = thing
		t.collision_mask = 1
		t.exclude = folk
		t.transform.origin = at + Vector3(0, 0.45, 0)
		if free < 3 or not space.intersect_shape(t, 1).is_empty():
			var near := PhysicsShapeQueryParameters3D.new()
			near.shape = SphereShape3D.new()
			near.shape.radius = 1.5
			near.collision_mask = 1
			near.transform.origin = at + Vector3(0, 1.0, 0)
			bad_ones.append("%s at %s, %d free sides, near %s" % [u.text, at, free, space.intersect_shape(near, 6).map(func(h): return h.collider.get_path())])
		if shots != "" and not shots.ends_with("choose"):   # (shots=<dir>/choose: only the last choice)
			_picture(p, "%s_%d" % [st.id, l.uses.find(u)], at)
	ok(bad_ones.is_empty(), "%s: its things stand free %s" % [st.id, bad_ones])


func _picture(p: Node3D, file: String, at: Vector3) -> void:
	var cam := Camera3D.new()
	p.get_parent().add_child(cam)
	cam.fov = 60
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var space := p.get_world_3d().direct_space_state
	var best := at + Vector3(0, 2.2, 5)
	var far := 0.0
	for i in 16:                                               # where there is a clear view from
		var d := (Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 16.0) + Vector3(0, 0.32, 0)).normalized()
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3(0, 0.8, 0), at + Vector3(0, 0.8, 0) + d * 6.5, 1, [p.get_rid()]))
		var n: float = 6.5 if hit.is_empty() else at.distance_to(hit.position) - 0.6
		if n > far + 0.3:
			far = n
			best = at + Vector3(0, 0.8, 0) + d * n
	cam.look_at_from_position(best, at + Vector3(0, 0.6, 0))
	cam.force_update_transform()
	cam.make_current()
	var ui: Array = root.find_children("*", "CanvasLayer", true, false).filter(func(c): return c.visible)
	for c in ui:
		c.visible = false
	for i in 3:
		RenderingServer.force_draw(false)
	root.get_texture().get_image().save_jpg("%s/%s.jpg" % [shots, file])
	for c in ui:
		c.visible = true
	cam.queue_free()


func _floor_under(p: Node3D, at: Vector3) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(at + Vector3(0, 8, 0), at - Vector3(0, 8, 0), 1)
	return not p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _far(p: Node3D, at: Vector3) -> float:
	return Vector2(p.global_position.x - at.x, p.global_position.z - at.z).length()
