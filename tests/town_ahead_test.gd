# The town is built ahead by a second copy of the game while the title is up (scripts/ui/loading/town_ahead.gd).
# Needs an empty user folder, about 4 min in the cloud:
#   XDG_DATA_HOME=$(mktemp -d) godot --headless --path . --script tests/town_ahead_test.gd
extends SceneTree
const Strewn := preload("res://scripts/outpost/town/strewn.gd")
var fails := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("ok    " if ok else "FAIL  ") + what)
	fails += int(not ok)


func _run() -> void:
	_strewn()
	if await TownBuilder.is_kept([OutpostBuilder.FISSURE_X]):
		print("RESULT town_ahead_test: the town is there already, use an empty user folder")
		OS.kill(OS.get_process_id())
		return
	change_scene_to_file("res://scenes/ui/title_menu.tscn")
	var t0 := Time.get_ticks_msec()
	while not TownAhead.running() and Time.get_ticks_msec() - t0 < 90000:
		await process_frame
	check(TownAhead.running(), "the title sends the copy off")
	# stopped halfway: nothing that counts is left behind
	await create_timer(30.0).timeout
	TownAhead.stop()
	await create_timer(1.0).timeout
	check(not TownAhead.running(), "stop() ends it")
	check(not await TownBuilder.is_kept([OutpostBuilder.FISSURE_X]), "half a town doesn't count")
	# and once more, to its end
	TownAhead._begun = false
	TownAhead.begin(self)
	while not TownAhead.running():
		await process_frame
	while TownAhead.running():
		await process_frame
	check(await TownBuilder.is_kept([OutpostBuilder.FISSURE_X]), "the copy leaves a whole town")
	check(TownAhead.VistaFront.is_kept(), "and the land under the cliff")
	SaveGame.new_game("metal", "male", "T")
	var j := root.get_node("Journey")
	j.reset_for_new_game()
	j.finish_intro()
	PlayerData.ensure_started()
	t0 = Time.get_ticks_msec()
	LoadingScreen.go(self, "res://scenes/main.tscn", {})
	while current_scene == null or current_scene.name != "Main" or root.get_node("Loading")._curtain != null:
		await process_frame
	print("      loading took %.1f s" % ((Time.get_ticks_msec() - t0) / 1000.0))
	var town := current_scene.find_child("Town", true, false) as TownBuilder
	check(town.cache_status == "cached", "the loading takes it (%s)" % town.cache_status)
	var kept := 0
	for m: MultiMeshInstance3D in town.find_children("*", "MultiMeshInstance3D", true, false):
		kept += int(m.multimesh != null and m.multimesh.has_meta(Strewn.KEPT))
	check(kept == 0, "grass, stones and flowers got their places back (%d did not)" % kept)
	var meadow := root.find_child("Meadow", true, false)
	check(meadow != null and meadow.get_child_count() > 100, "the stored town has its meadow")
	print("RESULT town_ahead_test: %d failures" % fails)
	OS.kill(OS.get_process_id())


## The list kept beside a MultiMesh is what the renderer would have kept.
func _strewn() -> void:
	Strewn._blind = true      # as in the copy
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = BoxMesh.new()
	mm.instance_count = 2
	var t := Transform3D(Basis(Vector3(1, 2, 3).normalized(), 0.7).scaled(Vector3(1, 2, 3)), Vector3(4, 5, 6))
	Strewn.at(mm, 1, t)
	Strewn.at(mm, 0, Transform3D())
	Strewn.tint(mm, 1, Color(0.1, 0.2, 0.3, 0.4))
	Strewn.data(mm, 1, Color(0.5, 0.6, 0.7, 0.8))
	var want := AABB(Vector3.ONE * -0.5, Vector3.ONE).merge(t * AABB(Vector3.ONE * -0.5, Vector3.ONE))
	check(Strewn.box(mm).is_equal_approx(want), "strewn: the space they take up")
	var r: PackedFloat32Array = mm.get_meta(Strewn.KEPT)[0]
	check(r.size() == 40 and is_equal_approx(r[23], 4.0) and is_equal_approx(r[27], 5.0) and is_equal_approx(r[21], t.basis.y.x) \
		and is_equal_approx(r[32], 0.1) and is_equal_approx(r[39], 0.8), "strewn: rows as the renderer keeps them")
	var bare := MultiMesh.new()
	bare.transform_format = MultiMesh.TRANSFORM_3D
	bare.instance_count = 1
	check(Strewn.whole(mm) and not Strewn.whole(bare), "strewn: one that would lose its pieces is noticed")
	Strewn._blind = false
