class_name LostCamp
extends SmallWonder
## Where Wick, Tamsa and Callum slept last ("The Dimming Shard"): a fire long cold, three beds left in
## three ways, a pack turned out, a shelter come down when its pole broke, and boots that ran off one way.
## StoryBeyond puts it up as soon as the quest is on. The journal lies open on the fallen canvas.

const Wayside := preload("res://scripts/intro/climb_wayside.gd")
const CANVAS_SHADER := preload("res://scenes/intro/materials/climb_canvas.gdshader")

## The way each bed lies from the fire. What picks through them stands at the outer ends.
const BEDS: Array[float] = [0.6, 2.2, 5.3]
const SHELTER := Vector3(-3.4, 0, -1.2)
const SHELTER_TURN := 0.5
const JOURNAL_AT := Vector3(-2.777, 0, -0.059)        # 1.3 m out of the shelter
const MODELS := ["bedroll", "pack", "kettle", "seat_log", "seat_log_shape", "boot_low", "dish", "goblet", "bottle", "loaf", "lantern"]
const SEEN := 170.0
const CLOTH := Vector2(2.8, 3.1)

const RED := {"base": Color(0.31, 0.075, 0.055), "deep": Color(0.10, 0.025, 0.02), "high": Color(0.47, 0.20, 0.14), "spot": Color(0.24, 0.13, 0.09)}
const BLUE := {"base": Color(0.115, 0.165, 0.225), "deep": Color(0.035, 0.05, 0.075), "high": Color(0.25, 0.31, 0.37), "spot": Color(0.17, 0.16, 0.14)}
const GREEN := {"base": Color(0.175, 0.195, 0.105), "deep": Color(0.055, 0.06, 0.035), "high": Color(0.33, 0.34, 0.21), "spot": Color(0.21, 0.16, 0.09)}
const LEATHER := {"base": Color(0.20, 0.105, 0.055), "deep": Color(0.06, 0.03, 0.018), "high": Color(0.42, 0.26, 0.15), "baked": 0.0}


## Reads its sculpts on a thread and builds in slices. Await it only in tests.
func raise() -> void:
	id = "lost_camp"
	rng.seed = 417
	Pace.build_in_play()
	var wait := MODELS.map(func(n: String) -> String: return DIR % n)
	for path: String in wait:
		ResourceLoader.load_threaded_request(path)
	while wait.any(func(path: String) -> bool: return ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS):
		await get_tree().process_frame
	set_meta("models", wait.map(func(path: String) -> Resource: return ResourceLoader.load_threaded_get(path)))
	await build()
	built = true
	Pace.built_in_play()


func build() -> void:
	var soil := earth()
	soil = soil.lerp(Color(0.5, 0.46, 0.42) * soil.get_luminance() * 2.0, 0.7).darkened(0.68)
	_worn(Vector3(0.75, 0, 0.2), 6.6, 6.8, soil, 0.4, 0)
	_worn(Vector3.ZERO, 2.7, 2.4, Color(0.035, 0.030, 0.028), 0.7, 1)
	await breathe()
	await _fire()
	await breathe()
	await _shelter()
	await breathe()
	await _beds()
	await breathe()
	await _belongings()
	await boulders([[-1.0, -4.3, 0.62], [4.1, 0.1, 0.48], [-5.0, 1.9, 0.55]])
	# Up from beside the fire and away, long steps, never a look back.
	var steps := PackedVector3Array()
	for i in 19:
		steps.append(Vector3(0.35 + 0.05 * i + 0.5 * sin(i * 0.22), 0, 1.5 + 0.98 * i))
	boots_walk(steps, earth().lerp(Color(1.0, 0.98, 1.08) * earth().get_luminance(), 0.85))


## The ground as it is drawn, two flat triangles to a square: cloth lying on it shows every hand's
## breadth that height_at(), which rounds the square, is out.
func g(x: float, z: float) -> float:
	return super(x, z) if not gen is BeyondWorldGen or not is_inside_tree() else (gen as BeyondWorldGen).drawn_height_at(global_position.x + x, global_position.z + z) - global_position.y


## Bare ground that stays under what lies on it.
func _worn(at: Vector3, across: float, along: float, soil: Color, yaw: float, over: int) -> void:
	bare(at, across, along, soil, yaw)
	var mat := (get_child(get_child_count() - 1) as MeshInstance3D).material_override as ShaderMaterial
	mat.set_shader_parameter("nearer", 0.03)
	mat.render_priority = over


## Flat on the ground there, turned, a little above it.
func lay(x: float, z: float, yaw := 0.0, up := 0.0) -> Transform3D:
	var n := Vector3(g(x - 0.25, z) - g(x + 0.25, z), 0.5, g(x, z - 0.25) - g(x, z + 0.25)).normalized()
	var fwd := Vector3(sin(yaw), 0, cos(yaw))
	var side := n.cross(fwd).normalized() if absf(n.dot(fwd)) < 0.99 else Vector3.RIGHT
	return Transform3D(Basis(side, n, side.cross(n)), on(x, z) + n * up)


func _wool(key: String, col: Dictionary) -> ShaderMaterial:
	return ware("camp_" + key, Wayside.WOOL.merged(col, true).merged({"baked": 0.0}, true))


func _fire() -> void:
	var sooty := look("fire_stone", "wonder_ware", {"base": Color(0.21, 0.20, 0.195), "deep": Color(0.045, 0.04, 0.038), "high": Color(0.37, 0.36, 0.34), "spot": Color(0.055, 0.05, 0.047), "spots": 0.75, "grain": Vector3.ONE * 3.0, "grain_amount": 0.7, "gloss": 0.05, "baked": 0.0})
	var stone := await cut_rock(3, BeyondRocks.CUTS[int(BeyondWorldGen.KIN[biome])][0], sooty)
	var ring: Array = []
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf_range(-0.12, 0.12)
		var r := 0.60 if i != 4 else 0.92                 # one kicked out of its place
		var s := rng.randf_range(0.13, 0.19)
		ring.append(lay(cos(a) * r, sin(a) * r, rng.randf() * TAU, 0.02).scaled_local(Vector3(s * 0.9, s * 1.25, s)))
	many(stone, sooty, ring, SEEN)
	var ash := CylinderMesh.new()
	ash.top_radius = 0.28
	ash.bottom_radius = 0.52
	ash.height = 0.08
	var bed := MeshInstance3D.new()
	bed.mesh = ash
	bed.material_override = Wonder.look("cold_ash", "wonder_ware", {"base": Color(0.30, 0.29, 0.28), "deep": Color(0.05, 0.045, 0.042), "high": Color(0.52, 0.51, 0.49), "spot": Color(0.045, 0.04, 0.038), "spots": 0.95, "grain": Vector3.ONE * 20.0, "grain_amount": 0.9, "gloss": 0.0, "baked": 0.0})
	bed.transform = lay(0, 0, 0, 0.03)
	bed.visibility_range_end = 60.0
	add_child(bed)
	var y := g(0, 0)
	for i in 6:                                            # burnt down to stumps, one rolled out
		var a := TAU * i / 6.0 + 0.3
		var out := 0.46 if i != 2 else 0.85
		var in_ := 0.10 if i != 2 else 0.45
		var way := Vector3(cos(a), 0, sin(a))
		tm.tube([on(way.x * out, way.z * out, 0.07), way * lerpf(out, in_, 0.5) + Vector3(0, y + 0.10, 0), way * in_ + Vector3(0, y + (0.13 if i != 2 else 0.05), 0)], [0.044, 0.042, 0.018], "log", 8)
	commit("Wood", null, 90.0).material_override = look("camp_wood", "wonder_ware", {"base": Color(0.115, 0.085, 0.065), "deep": Color(0.022, 0.018, 0.017), "high": Color(0.27, 0.215, 0.165), "spot": Color(0.055, 0.05, 0.048), "spots": 0.6, "grain": Vector3.ONE * 13.0, "grain_amount": 0.8, "gloss": 0.14, "baked": 0.0})
	sculpt("kettle", ware("iron", IRON), lay(-0.98, 0.62, 2.0, 0.115) * Transform3D(Basis(Vector3.BACK, 1.45), Vector3.ZERO), null, 90.0)      # knocked over
	sculpt("seat_log", ware("bark", BARK.merged({"grain": Vector3(15.0, 15.0, 2.0)}, true)), lay(-0.35, -1.75, 1.42, -0.02), null, SEEN)
	await solid("seat_log", lay(-0.35, -1.75, 1.42, -0.02))


## A sheet over a rope between two poles. One of them snapped, and it came down.
func _shelter() -> void:
	var turn := Basis(Vector3.UP, SHELTER_TURN)
	var at := func(x: float, z: float, up := 0.0) -> Vector3:
		var p := SHELTER + turn * Vector3(x, 0, z)
		return on(p.x, p.z, up)
	var stood: Vector3 = at.call(-1.4, -0.4, 1.62)
	var broke: Vector3 = at.call(1.42, -0.32, 0.56)
	tm.tube([at.call(-1.46, -0.44, -0.15), at.call(-1.43, -0.42, 0.8), stood + Vector3(0.01, 0.10, 0)], [0.040, 0.036, 0.030], "log", 9)
	tm.tube([at.call(1.36, -0.36, -0.15), at.call(1.40, -0.34, 0.35), broke, broke + turn * Vector3(0.05, 0.07, 0.01)], [0.042, 0.040, 0.036, 0.003], "log", 9)
	for k in 3:                                            # the splinters of the break
		tm.tube([broke + turn * Vector3(-0.02 + 0.02 * k, -0.05, 0.018 * (k - 1)), broke + turn * Vector3(-0.045 + 0.045 * k, 0.10 + 0.04 * (k % 2), 0.03 * (k - 1))], [0.012, 0.001], "log", 5)
	tm.tube([at.call(1.62, -0.10, 0.035), at.call(1.90, 0.42, 0.045), at.call(2.12, 0.86, 0.03)], [0.012, 0.036, 0.031], "log", 9)      # and the rest of it
	commit("Poles", null, SEEN).material_override = ware("poles", POLE.merged({"baked": 0.0}, true))
	for k in 4:
		tm.tube([stood + Vector3(0, -0.015 * k, 0) + Vector3(0.04, 0, 0), stood + Vector3(-0.02, -0.015 * k, 0.036), stood + Vector3(-0.02, -0.015 * k, -0.036), stood + Vector3(0.04, -0.015 * k, 0)], [0.008, 0.008, 0.008, 0.008], "log", 5)
	tm.tube([stood, at.call(-1.75, -1.0, 0.7), at.call(-2.0, -1.5, 0.0)], [0.009, 0.009, 0.009], "log", 5)                     # still pegged
	tm.tube([at.call(1.5, -0.4, 0.02), at.call(1.75, -0.95, 0.02), at.call(1.52, -1.35, 0.02), at.call(1.9, -1.7, 0.02)], [0.009, 0.009, 0.009, 0.009], "log", 5)     # torn loose
	commit("Ropes", null, 60.0, false).material_override = look("camp_rope", "wonder_ware", {"base": Color(0.40, 0.32, 0.20), "deep": Color(0.13, 0.10, 0.06), "high": Color(0.60, 0.51, 0.35), "grain": Vector3.ONE * 90.0, "baked": 0.0, "gloss": 0.05})
	await breathe()
	# From the rope it hangs to the ground, and from there on it lies. The journal is on the part that lies.
	var cols := 30
	var rows := 34
	var pts := PackedVector3Array()
	for b in rows + 1:
		if b % 6 == 0:
			await breathe()
		for a in cols + 1:
			var u := float(a) / cols
			var s := CLOTH.y * b / rows
			var x := lerpf(-1.4, 1.42, u)
			var high := lerpf(1.60, 0.54, u) - 0.16 * sin(PI * u)
			var foot := 0.34 + 0.13 * sin(u * 7.0 + 0.6) + 0.22 * u
			var slant := Vector2(high, foot + 0.36).length()
			var ripple := 0.5 + 0.5 * sin(x * 7.3 + s * 1.9 + 1.3 * sin(s * 2.1 + x))
			var p: Vector3
			if s < slant:
				var k := s / slant
				p = (at.call(x, -0.36, high) as Vector3).lerp(at.call(x, foot, 0.03), k)
				p -= Vector3(0, 0.17 * sin(PI * k) * (0.6 + 0.4 * sin(u * 11.0)), 0)
				p += turn * Vector3(0, 0, 0.05 * sin(u * 17.0 + k * 3.0) * k)
				p.y = maxf(p.y, g(p.x, p.z) + 0.03)
			else:
				var z := foot + (s - slant) * 0.94
				var calm := smoothstep(0.22, 0.60, Vector2(x, z - 1.3).length())        # smoothed under the journal
				var fold := 0.075 * ripple * ripple * lerpf(0.10, 1.0, calm) * smoothstep(CLOTH.y, CLOTH.y - 0.35, s)
				p = at.call(x + 0.10 * sin(z * 2.2) * calm, z, 0.032 + fold)
			pts.append(p)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pts.size():
		st.set_uv(Vector2(float(i % (cols + 1)) / cols, float(i / (cols + 1)) / rows) * CLOTH)
		st.add_vertex(pts[i])
	for b in rows:
		for a in cols:
			var i := b * (cols + 1) + a
			for k: int in [i, i + 1, i + cols + 1, i + 1, i + cols + 2, i + cols + 1]:
				st.add_index(k)
	st.generate_normals()
	await breathe()
	var sheet := MeshInstance3D.new()
	sheet.name = "Canvas"
	sheet.mesh = st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = CANVAS_SHADER
	mat.set_shader_parameter("size", CLOTH)
	mat.set_shader_parameter("noise_tex", BeyondTerrainTex.noise_texture())
	sheet.material_override = mat
	sheet.visibility_range_end = 260.0
	add_child(sheet)


## Three who slept round one fire. One got up and folded nothing, one was in no hurry, one did not want to go.
func _beds() -> void:
	var wools := [["red", RED], ["blue", BLUE], ["green", GREEN]]
	for i in 3:
		var a := BEDS[i]
		var out := Vector3(cos(a), 0, sin(a))
		var mat := _wool(wools[i][0], wools[i][1])
		var mid := out * 2.35
		_blanket(mid, atan2(out.x, out.z), i, mat)
		var head := out * 3.12 if i != 2 else out * 3.3 + out.cross(Vector3.UP) * 0.45
		sculpt("bedroll", mat, lay(head.x, head.z, a * -1.0 + PI * 0.5 + (0.1 if i != 2 else 0.9), 0.0) * Transform3D(Basis(), Vector3(0, -0.475, 0)), null, SEEN)
		await breathe()


## `how`: 0 thrown back at the head, 1 as it was slept in, 2 dragged away by the foot, twisted.
func _blanket(mid: Vector3, yaw: float, how: int, mat: Material) -> void:
	var cols := 14
	var rows := 26
	var turn := Basis(Vector3.UP, yaw)
	var size := Vector2(0.86, 1.75)
	var pts := PackedVector3Array()
	for b in rows + 1:
		for a in cols + 1:
			var x := (float(a) / cols - 0.5) * size.x
			var z := (float(b) / rows - 0.5) * size.y                     # outwards, to the head
			var up := 0.055 * sqrt(maxf(1.0 - pow(absf(x) / (size.x * 0.5), 6.0), 0.0))      # stuffed with something, once
			up *= smoothstep(-size.y * 0.5, -size.y * 0.5 + 0.08, z) * (1.0 if how == 0 else smoothstep(size.y * 0.5, size.y * 0.5 - 0.08, z))
			up += 0.020 * sin(z * 9.0 + x * 4.0 + how) * sin(x * 8.0 + how * 2.0) * smoothstep(0.5, 0.36, absf(x)) + 0.018
			if how == 0 and z > 0.22:
				up += 0.05 * smoothstep(0.22, 0.30, z) + 0.05 * sin((z - 0.22) * 6.0)
				z = 0.44 - z + 0.10 * x                                      # back over itself
				x = x * 0.96 + 0.05
			elif how == 1:
				up += 0.05 * exp(-pow((x + 0.05) / 0.16, 2.0)) * smoothstep(-0.7, -0.2, z) * smoothstep(0.75, 0.3, z)      # nobody under it, but it has not noticed
			elif how == 2:
				var pull := smoothstep(0.3, -0.85, z)
				x = x * lerpf(1.0, 0.38, pull) + 0.42 * pull * pull
				z -= 0.30 * pull
				up += 0.07 * pull * (0.5 + 0.5 * sin(x * 40.0 + z * 5.0))
			var p := mid + turn * Vector3(x, 0, z)
			pts.append(on(p.x, p.z, maxf(up, 0.012)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p in pts:
		st.add_vertex(p)
	for b in rows:
		for a in cols:
			var i := b * (cols + 1) + a
			for t: Array in [[i, i + 1, i + cols + 1], [i + 1, i + cols + 2, i + cols + 1]]:
				if Plane(pts[t[0]], pts[t[1]], pts[t[2]]).normal.y < 0.0:      # its other side is up
					t.reverse()
				for k: int in t:
					st.add_index(k)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Blanket%d" % how
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.visibility_range_end = SEEN
	add_child(mi)


## Turned out by somebody looking for one thing, or by something that smelled the bread.
func _belongings() -> void:
	var tin := Wonder.look("climb_tin", "wonder_ware", Wayside.TIN)
	sculpt("pack", look("lost_canvas", "wonder_ware", Wayside.CANVAS.merged({"base": Color(0.46, 0.35, 0.20), "deep": Color(0.13, 0.09, 0.05), "high": Color(0.68, 0.56, 0.37)}, true)),
			lay(2.55, -0.35, 2.3, 0.15) * Transform3D(Basis(Vector3.RIGHT, 1.42).scaled(Vector3.ONE * 1.35), Vector3.ZERO), null, SEEN)
	await breathe()
	sculpt("dish", tin, lay(1.62, 0.05, 2.1, 0.0).scaled_local(Vector3.ONE * 0.85), null, 60.0)
	sculpt("goblet", tin, lay(1.95, -0.62, 0.4, 0.04) * Transform3D(Basis(Vector3.BACK, 1.5), Vector3.ZERO), null, 60.0)
	sculpt("bottle", look("climb_pewter", "wonder_ware", Wayside.PEWTER), lay(1.72, -0.36, 0.7, 0.045) * Transform3D(Basis(Vector3.BACK, 1.55).scaled(Vector3.ONE * 1.15), Vector3.ZERO), null, 60.0)
	sculpt("loaf", look("stale_loaf", "wonder_ware", {"base": Color(0.34, 0.20, 0.09), "deep": Color(0.12, 0.06, 0.03), "high": Color(0.55, 0.38, 0.20), "spot": Color(0.20, 0.23, 0.16), "spots": 0.8, "grain": Vector3.ONE * 40.0, "gloss": 0.05}), lay(1.30, -0.62, 1.1), null, 60.0)
	sculpt("boot_low", look("climb_hide", "wonder_ware", Wayside.HIDE), lay(0.95, 4.35, 0.5, 0.065) * Transform3D(Basis(Vector3.BACK, 1.5), Vector3.ZERO), null, 60.0)      # and did not stop for it


# --- what you came for ----------------------------------------------------------------------

## Wick's journal, open where he stopped, on the lantern that would not light. Set it on the canvas.
static func journal() -> Node3D:
	var root := Node3D.new()
	var book := Node3D.new()
	book.transform = Transform3D(Basis(Vector3.UP, SHELTER_TURN + 0.35) * Basis(Vector3.RIGHT, 0.05), Vector3(0, 0.050, 0)).scaled_local(Vector3.ONE * 1.3)
	root.add_child(book)
	var bind := TownMesh.new()
	for side: float in [-1.0, 1.0]:
		bind.box(Vector3(side * 0.098, 0.006, 0), Vector3(0.186, 0.009, 0.262), "leather_dark", Vector3(0, 0, side * 2.0), false)
	bind.box(Vector3(0, 0.004, 0), Vector3(0.026, 0.008, 0.262), "leather_dark", Vector3.ZERO, false)
	bind.box(Vector3(0.02, 0.041, 0.17), Vector3(0.012, 0.002, 0.13), "leather_dark", Vector3(14, 8, 0), false)
	SecretMats.commit(bind, book, "Cover", true).material_override = look("journal_hide", "wonder_ware", Wayside.HIDE.merged(LEATHER, true))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var leaf := func(side: float, u: float, v: float) -> Vector3:
		return Vector3(side * u * 0.176, 0.012 + 0.034 * sqrt(u) * (1.0 - u * 0.62) * 1.6 - 0.010 * smoothstep(0.10, 0.0, u), (v - 0.5) * 0.238)
	for side: float in [-1.0, 1.0]:
		for a in 10:
			for q: Vector2 in [Vector2(a, 0), Vector2(a + 1, 0), Vector2(a, 1), Vector2(a + 1, 0), Vector2(a + 1, 1), Vector2(a, 1)]:
				var u := q.x / 10.0
				st.set_uv(Vector2(u if side > 0.0 else 1.0 - u, q.y))
				st.set_normal(Vector3(-side * (0.5 - u) * 0.8, 1.0, 0).normalized())
				st.add_vertex(leaf.call(side, u, q.y))
		for a in 10:                                         # the edges of all the pages under it
			for end: float in [0.0, 1.0]:
				var p: Vector3 = leaf.call(side, a / 10.0, end)
				var o: Vector3 = leaf.call(side, (a + 1) / 10.0, end)
				for w: Vector3 in [p, o, Vector3(p.x, 0.010, p.z), o, Vector3(o.x, 0.010, o.z), Vector3(p.x, 0.010, p.z)]:
					st.set_uv(Vector2(0.06, 0.5))
					st.set_normal(Vector3(0, 0, end * 2.0 - 1.0))
					st.add_vertex(w)
	var pages := MeshInstance3D.new()
	pages.name = "Pages"
	pages.mesh = st.commit()
	pages.material_override = look("journal_page", "wonder_page", {})
	book.add_child(pages)
	var lantern := MeshInstance3D.new()                    # no light in it, by day or night
	lantern.name = "UnlitLantern"
	lantern.mesh = load(DIR % "lantern")
	lantern.material_override = look("small_iron", "wonder_ware", IRON)
	lantern.transform = Transform3D(Basis(Vector3.UP, 0.8) * Basis(Vector3.RIGHT, 0.07), Vector3(-0.36, 0.03, -0.16)).scaled_local(Vector3.ONE * 1.2)
	root.add_child(lantern)
	_shine(root, Color(1.0, 0.70, 0.32), Vector3(0.0, 0.20, 0.0), 0.85, 0.7, 2.4)
	return root


## The dead king's signet: a disc of old gold with a crown standing on it, and your own colour in the stone.
static func sigil(col: Color) -> Node3D:
	var root := Node3D.new()
	var disc := Node3D.new()
	disc.transform = Transform3D(Basis(Vector3.RIGHT, 1.15), Vector3(0, 0.98, 0)).scaled_local(Vector3.ONE * 1.25)
	root.add_child(disc)
	var t := TownMesh.new()
	t.lathe(Vector3(0, -0.016, 0), [Vector2(0, 0), Vector2(0.105, 0.0), Vector2(0.128, 0.008), Vector2(0.132, 0.018), Vector2(0.126, 0.030), Vector2(0.112, 0.033), Vector2(0.106, 0.022), Vector2(0.050, 0.020), Vector2(0.044, 0.034), Vector2(0.034, 0.036), Vector2(0, 0.034)], 40, "brass")
	for i in 7:
		var a := TAU * i / 7.0
		var way := Vector3(cos(a), 0, sin(a))
		t.tube([way * 0.055 + Vector3(0, 0.010, 0), way * 0.080 + Vector3(0, 0.014, 0), way * 0.100 + Vector3(0, 0.012, 0)], [0.012, 0.008, 0.002], "brass", 6)
	SecretMats.commit(t, disc, "Gold", true).material_override = look("sigil_gold", "wonder_ware", {"base": Color(0.55, 0.38, 0.13), "deep": Color(0.17, 0.09, 0.03), "high": Color(0.95, 0.76, 0.38), "spot": Color(0.30, 0.17, 0.08), "spots": 0.4, "grain": Vector3.ONE * 60.0, "grain_amount": 0.4, "gloss": 0.7, "metal": 0.6, "baked": 0.0})
	var gem := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.033
	ball.height = 0.034
	ball.radial_segments = 20
	ball.rings = 8
	gem.mesh = ball
	gem.position.y = 0.020
	gem.material_override = ArtStyle.glow(col, 1.6)
	disc.add_child(gem)
	_shine(root, col, Vector3(0, 1.02, 0), 1.3, 1.6, 5.0)
	root.ready.connect(func() -> void: _turn(disc), CONNECT_ONE_SHOT)
	return root


static func _turn(disc: Node3D) -> void:
	var from := disc.transform
	var tw := disc.create_tween().set_loops()
	tw.tween_method(func(a: float) -> void: disc.transform = Transform3D(Basis(Vector3.UP, a), Vector3(0, 0.02 * sin(a * 2.0), 0)) * from, 0.0, TAU, 7.0)


static func _shine(root: Node3D, col: Color, at: Vector3, across: float, energy: float, reach: float) -> void:
	var halo := glint(across, col)
	halo.position = at
	root.add_child(halo)
	var l := OmniLight3D.new()
	l.position = at + Vector3(0, 0.25, 0)
	l.light_color = col
	l.light_energy = energy
	l.omni_range = reach
	l.distance_fade_enabled = true
	l.distance_fade_begin = 40.0
	root.add_child(l)
