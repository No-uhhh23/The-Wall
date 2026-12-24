extends SceneTree
const P := preload("res://scripts/ui/loading/load_pace.gd")
func _initialize(): go.call_deferred()
func go():
	await process_frame
	var st := SurfaceTool.new()
	var sm := SphereMesh.new(); sm.radial_segments = 256; sm.rings = 256
	st.create_from(sm, 0)
	var ms := []
	for i in 40: ms.append(st.commit())
	P.active = true
	if "--quitfirst" in OS.get_cmdline_user_args():
		_q()
	_b(ms)
var started := 0
func _b(ms):
	for r in 400:
		await process_frame          # what Pace.rest() does between two jobs
		started += 1
		await P.on_worker(func(): 
			for m in ms: ResourceSaver.save(m, "user://zz_race.res"), "x", true)
func _q():
	while started < 3: await process_frame
	while P.busy(): await process_frame
	print("QQ asked, busy %s" % P.busy())
	LoadingScreen.quit_safely(self)
func _finalize(): print("QQ closed, jobs still out %s" % P.busy())
