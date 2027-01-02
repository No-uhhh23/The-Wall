extends SceneTree
## Lips that fit the words (VrmFace, PeopleVoice, tools/voices/mouths.py):
##   godot --headless --path . --script res://tests/mouth_test.gd
##   xvfb-run godot --rendering-driver opengl3 --path . --script res://tests/mouth_test.gd -- --shots=<dir>
## With --shots only pictures: a sheet of every mouth shape, and one of a line being said, every 0.08 s (--few: some of them).

const VrmFace := preload("res://scripts/characters/vrm_face.gd")
const BANK := "res://audio/voices/"

var _fail := 0
var _voice: PeopleVoice
var _world: Node3D
var _shots := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shots="):
			_shots = a.trim_prefix("--shots=")
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  ") + what)
	if not ok:
		_fail += 1


func _person(who: String, sex: String, at: Vector3, group := "") -> Adventurer:
	var a: Adventurer = load("res://scenes/characters/adventurer.tscn").instantiate()
	a.display_name = who
	a.sex = sex
	a.class_id = "metal"
	if group != "":
		a.add_to_group(group)
	_world.add_child(a)
	a.global_position = at
	return a


func _run() -> void:
	_voice = root.get_node("People").voice
	_voice.mode = "spoken"
	_voice.volume = 0.9
	while not _voice._lists.done:
		await process_frame
	_every_clip()
	_shapes()
	_world = Node3D.new()
	root.add_child(_world)
	var floor_ := StaticBody3D.new()
	floor_.add_child(CollisionShape3D.new())
	(floor_.get_child(0) as CollisionShape3D).shape = WorldBoundaryShape3D.new()
	_world.add_child(floor_)
	var cam := Camera3D.new()
	_world.add_child(cam)
	cam.position = Vector3(0, 1.6, 3)
	cam.current = true
	var me := _person("You", "female", Vector3(0, 0.1, 5))
	var box := DialogueBox.new()
	box.player = me
	root.add_child(box)
	_voice.watch(box)
	# one of each way somebody can stand in the world
	var maud := _person("Maud Ferrow", "female", Vector3(-1, 0.1, 0), "merchants")
	var odric := _person(String(PeopleRoster.STORY["odric"].name), "male", Vector3(0, 0.1, 0), "story_npcs")
	var nobody := _person("Nobody Inparticular", "male", Vector3(1, 0.1, 0))
	for i in 30:
		await process_frame
	if _shots != "":      # pictures only
		RenderingServer.render_loop_enabled = false
		await _sheets(odric, maud)
		OS.kill(OS.get_process_id())
	await _says(odric, box, _a_line("odric"))
	await _says(maud, box, "Nobody ever recorded these words, so the lips go by the letters.", false)
	PeopleHud.bubble(nobody, "Mind your step, stranger. The boards are wet.")
	_check(await _opens(nobody, 1.5) > 0.3, "somebody calling out words without a recording moves their lips")
	await _last_of_many(odric)
	print("MOUTHS %s" % ("PASSED" if _fail == 0 else "%d FAILED" % _fail))
	OS.kill(OS.get_process_id())


## Every packed clip has its sounds, and they end with the clip.
func _every_clip() -> void:
	var none := 0
	var clips := 0
	var quiet := []
	for v: String in _voice._lists.packs:
		for h: String in _voice._lists.packs[v]:
			clips += 1
			var b := _voice._sounds("%s%s/%s.ogg" % [BANK, v, h])
			if b.is_empty():
				none += 1
				if not quiet.has(v):
					quiet.append(v)
	_check(none == 0, "all %d recordings have their sounds written down (%d don't: %s). Run tools/voices/mouths.py" % [clips, none, quiet.slice(0, 8)])


func _shapes() -> void:
	var track := [PackedFloat32Array([0.1, 0.3, 0.5, 0.8]), PackedByteArray([10 | 7 << 5, 1 | 7 << 5, 18 | 7 << 5, 0])]
	_check(VrmFace.at(track, 0.15)[0] > 0.8, "an open A")
	var m := VrmFace.at(track, 0.31)
	_check(m[0] + m[1] + m[2] + m[3] + m[4] < 0.02, "lips meet for an M")
	_check(VrmFace.at(track, 0.55)[2] > 0.8, "round for an OO")
	_check(VrmFace.at(track, 0.9)[2] < 0.01 and VrmFace.at(track, 9.0)[2] < 0.01, "shut when it is over")


## The longest thing they have on record in one clip or more, found through the written lines.
func _a_line(voice: String) -> String:
	var f := FileAccess.open("res://tools/voices/lines.tsv", FileAccess.READ)
	while not f.eof_reached():
		var p := f.get_line().split("\t")
		if p.size() > 2 and p[0] == voice and p[2].length() > 60 and _voice._has_clip(PeopleVoice.bank_path(voice, p[2])):
			return p[2]
	return ""


## The widest their mouth gets within `sec`.
func _opens(a: Adventurer, sec: float) -> float:
	var most := 0.0
	var until := Time.get_ticks_msec() + int(sec * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame
		most = maxf(most, _open(a))
	return most


func _open(a: Adventurer) -> float:
	var f = VrmFace.of(a)
	var sum := 0.0
	for k in VrmFace.VOWELS:
		sum += f.mesh.get_blend_shape_value(f._at[k])
	return sum


func _says(a: Adventurer, box: DialogueBox, line: String, recorded := true) -> void:
	box.say([[a.display_name, line]])
	await create_timer(0.3).timeout
	var p := a.get_node_or_null("TalkVoice") as AudioStreamPlayer3D
	if recorded:
		_check(p != null and p.playing, "%s speaks from where they stand" % a.display_name)
	var most := 0.0
	var least := 9.0
	var off := 0.0
	var until := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < until:
		await process_frame
		var o := _open(a)
		most = maxf(most, o)
		least = minf(least, o)
		if recorded and p and p.playing:
			var t := p.get_playback_position() + AudioServer.get_time_since_last_mix()
			var near := 9.0
			for d in [-0.06, -0.03, 0.0, 0.03, 0.06, 0.09]:
				var s := 0.0
				for w in VrmFace.at(p.get_meta(VrmFace.MOUTH), t + d):
					s += w
				near = minf(near, absf(s - o))
			off = maxf(off, near)
	_check(most > 0.35 and least < 0.25, "%s: lips open and close while they talk (%.2f to %.2f)" % [a.display_name, least, most])
	if recorded:
		_check(off < 0.35, "and keep time with the voice (%.2f off at most)" % off)
	box._finish_typing()
	box._advanced.emit()
	await create_timer(0.4).timeout
	_check(_open(a) < 0.02, "%s: shut once the line is passed" % a.display_name)


## A line of several clips: the place in the playlist counts on through all of them.
func _last_of_many(a: Adventurer) -> void:
	var pack: Dictionary = _voice._pack("odric")
	var paths := []
	for h: String in pack:
		if pack[h].y < 9000:
			paths.append("%sodric/%s.ogg" % [BANK, h])
		if paths.size() == 3:
			break
	_voice.say_at(a.display_name, "", a)
	var p := a.get_node("BarkVoice") as AudioStreamPlayer3D
	_voice._play_clips(p, paths, "")
	var whole := 0.0
	var at := 0.0
	await create_timer(0.3).timeout
	for path: String in paths:
		whole += (_voice._shelf[path] as AudioStream).get_length()
	while p.playing:
		at = maxf(at, p.get_playback_position())
		await process_frame
	_check(absf(at - whole) < 0.25, "three clips in a row: the place counts on (%.2f of %.2f s)" % [at, whole])
	var times: PackedFloat32Array = p.get_meta(VrmFace.MOUTH)[0]
	_check(times[-1] > whole - 1.0 and times[-1] < whole + 0.1, "and the lips have keys to the end (%.2f)" % times[-1])


func _sheets(man: Adventurer, woman: Adventurer) -> void:
	DirAccess.make_dir_recursive_absolute(_shots)
	var env := WorldEnvironment.new()
	env.environment = ArtStyle.environment("outpost_day")
	_world.add_child(env)
	_world.add_child(load("res://art/lighting/sun_rig.tscn").instantiate())
	for a: Adventurer in ([woman, man] if not OS.get_cmdline_user_args().has("--few") else [man]):
		var sv := SubViewport.new()
		sv.size = Vector2i(220, 220)
		sv.positional_shadow_atlas_size = 0
		sv.world_3d = root.world_3d
		sv.msaa_3d = Viewport.MSAA_4X
		sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(sv)
		var cam := Camera3D.new()
		cam.fov = 20
		sv.add_child(cam)
		cam.current = true
		var f = VrmFace.of(a)
		var vb: Node = a.look.get_node("VrmBody")
		vb.face = null      # held still for the picture
		for k: String in f._at:
			f.mesh.set_blend_shape_value(f._at[k], 0.0)
		var line := _a_line("ardan")
		var path := PeopleVoice.bank_path("ardan", line)
		_voice._shelf[path] = _voice._shelf.get(path, AudioStreamOggVorbis.load_from_buffer(_bytes(path)))
		var track := _voice._track([path], "")
		print("SHEET ", line)
		for sheet_no in 2:
			var n := VrmFace.SHAPES.size() if sheet_no == 0 else 24
			var sheet := Image.create(220 * 8, 220 * 3, false, Image.FORMAT_RGB8)
			if OS.get_cmdline_user_args().has("--few"):
				n = 16 if sheet_no == 0 else 0
			for i in n:
				var s := VrmFace._shape(i | 7 << 5, 0.0) if sheet_no == 0 else VrmFace.at(track, i * 0.08)
				for j in 5:
					f.mesh.set_blend_shape_value(f._at[VrmFace.VOWELS[j]], s[j])
					f._now[VrmFace.VOWELS[j]] = s[j]
				f._chin()
				var head: Vector3 = vb.skel.global_transform * vb.skel.get_bone_global_pose(vb._head_i).origin + Vector3(0, 0.05, 0)
				var fwd := -a.look.global_basis.z
				cam.look_at_from_position(head + fwd * 0.75 + a.look.global_basis.x * 0.12, head)
				await process_frame      # the head bone's new place
				RenderingServer.force_draw(false)
				RenderingServer.force_draw(false)
				var im := sv.get_texture().get_image()
				im.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(im, Rect2i(0, 0, 220, 220), Vector2i(i % 8 * 220, i / 8 * 220))
			sheet.save_jpg("%s/%s_%s.jpg" % [_shots, a.sex, ["shapes", "line"][sheet_no]], 0.9)
		sv.queue_free()


func _bytes(path: String) -> PackedByteArray:
	var voice := path.get_base_dir().get_file()
	var at: Vector2i = _voice._pack(voice)[path.get_file().get_basename()]
	var f := FileAccess.open("%s%s.vpack" % [BANK, voice], FileAccess.READ)
	f.seek(at.x)
	return f.get_buffer(at.y)
