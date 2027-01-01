extends Node3D
## A forest. Far trees are drawn in big cells; the ones near the camera are
## picked out again every few metres into their detailed versions.
##
##   var f := PlantField.new(); f.toon = false; add_child(f)
##   f.add("oak", Transform3D(...), Color(...))     # foot of the plant, leaf colour (sRGB)
##   f.finish()
##
## Collision is the caller's business. PlantMotion bends and shakes everything.

const Pace := preload("res://scripts/ui/loading/load_pace.gd")
const PlantMesh := preload("res://scripts/plants/plant_mesh.gd")
const PlantMotion := preload("res://scripts/plants/plant_motion.gd")
const NEAR_CELL := 32.0
const REPICK := 5.0          # metres the camera moves before near plants are picked again

var toon := false
var cell := 256.0
var tree_range := 1500.0
var low_range := 400.0
var count := 0
## Its trees drop leaves on the outpost's ground (LitterMap).
var litter := false
## func(x, z) -> height, in this field's own space. With it, the roots of the
## trees near the camera follow the slope they stand on.
var ground := Callable()

var _xf: Array[Transform3D] = []
var _col := PackedColorArray()
var _sp: Array[String] = []
var _var := PackedByteArray()
var _grid := {}              # Vector2i -> PackedInt32Array
var _lie := {}               # tree -> Color: rise per metre toward +x, -x, +z, -z
var _near := {}              # "species/variant/level" -> MultiMeshInstance3D
var _last := Vector3.INF
var _drawn := 0              # so many of them stand in the far cells


func add(species: String, xf: Transform3D, color: Color) -> void:
	var i := _xf.size()
	_xf.append(xf)
	_col.append(color.srgb_to_linear())
	_sp.append(species)
	_var.append(absi(hash(Vector2i(int(xf.origin.x * 10.0), int(xf.origin.z * 10.0)))) % PlantMesh.VARIANTS)
	var c := Vector2i(floori(xf.origin.x / NEAR_CELL), floori(xf.origin.z / NEAR_CELL))
	if not _grid.has(c):
		_grid[c] = PackedInt32Array()
	_grid[c].append(i)
	count += 1


## Draws the plants added since the last time. A big field may be put up bit by
## bit, a whole cell or more at a time.
func finish() -> void:
	var first := _drawn
	_drawn = _xf.size()
	PlantMotion.ensure_globals()
	var cells := {}
	var kinds := {}
	for i in range(first, _drawn):
		kinds[[_sp[i], _var[i] % 2]] = true
		var o := _xf[i].origin
		var k := [floori(o.x / cell), floori(o.z / cell), _sp[i]]
		if not cells.has(k):
			cells[k] = PackedInt32Array()
		cells[k].append(i)
	await Pace.rest("plants: sort into cells")
	if litter:
		await _drop_leaves(first)
	for k: Array in cells:
		await Pace.rest("plants: far cell %s" % k[2])
		await PlantMesh.whole_ready(k[2], toon)
		var ids: PackedInt32Array = cells[k]
		var low := PlantMesh.is_low(k[2])
		var mmi := _instance(PlantMesh.whole(k[2], toon), ids.size())
		mmi.name = "Far_%d_%d_%s" % k
		# The node sits at the cell's middle, so the distance check is about the cell.
		for n in ids.size():
			mmi.multimesh.set_instance_transform(n, _xf[ids[n]])
			mmi.multimesh.set_instance_color(n, PlantMesh.whole_color(_col[ids[n]], _var[ids[n]] % 2))
		mmi.visibility_range_end = low_range + cell * 0.7 if low else tree_range
		mmi.visibility_range_end_margin = 60.0
		if not low:
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if low:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
	PlantMesh.prepare(kinds.keys(), toon)


func _drop_leaves(first: int) -> void:
	for i in range(first, _drawn):
		if i & 255 == 255:
			await Pace.rest("plants: leaves on the ground")
		if not PlantMesh.is_low(_sp[i]) and not _sp[i].begins_with("heart"):
			LitterMap.tree(_xf[i].origin, clampf(float(PlantMesh.SPECIES[_sp[i]].h) * 0.24 * _xf[i].basis.y.length(), 1.5, 5.0))
	LitterMap.commit()


func _enter_tree() -> void:
	PlantMotion.fields.append(self)
	PlantMotion.ensure(self)


func _exit_tree() -> void:
	PlantMotion.fields.erase(self)


func _instance(mesh: Mesh, n: int, lie := false) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = lie
	mm.mesh = mesh
	mm.instance_count = n
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	return mmi


## The land was raised after planting (Rise.lift moves the far cells): the near plants, and the trunks one hits, go up too.
func settle() -> void:
	for i in _xf.size():
		_xf[i].origin.y += ground.call(_xf[i].origin.x, _xf[i].origin.z)
	_last = Vector3.INF


## Called every frame by PlantMotion with the camera's place.
func follow(eye: Vector3) -> void:
	eye = to_local(eye)
	if eye.distance_squared_to(_last) < REPICK * REPICK or not is_visible_in_tree():
		return
	_last = eye
	var far := PlantMesh.LODS.y + REPICK
	var near := PlantMesh.LODS.x + REPICK
	var want := {}
	var c0 := Vector2i(floori((eye.x - far) / NEAR_CELL), floori((eye.z - far) / NEAR_CELL))
	var c1 := Vector2i(floori((eye.x + far) / NEAR_CELL), floori((eye.z + far) / NEAR_CELL))
	for cz in range(c0.y, c1.y + 1):
		for cx in range(c0.x, c1.x + 1):
			var ids: PackedInt32Array = _grid.get(Vector2i(cx, cz), PackedInt32Array())
			for i in ids:
				var d := _xf[i].origin.distance_to(eye)
				if d > far:
					continue
				var sp := _sp[i]
				var v := _var[i] % 2
				if d < near:
					_want(want, "%s/%d/0" % [sp, v], i)
				# the middle mesh starts fading in a little before the near one ends
				if d > PlantMesh.LODS.x * 0.6 - REPICK:
					_want(want, "%s/%d/1" % [sp, v], i)
	for key in _near:
		if not want.has(key):
			(_near[key] as MultiMeshInstance3D).multimesh.visible_instance_count = 0
			(_near[key] as MultiMeshInstance3D).visible = false      # (empty, it was still looked through in every frame)
	for key: String in want:
		var ids: PackedInt32Array = want[key]
		if not _near.has(key):
			var p := key.split("/")
			var mmi := _instance(PlantMesh.lod(p[0], int(p[1]), int(p[2]), toon), 0, ground.is_valid() and not PlantMesh.is_low(p[0]))
			mmi.name = "Near_" + key.replace("/", "_")
			if PlantMesh.is_low(p[0]) and p[2] == "1":
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
			_near[key] = mmi
		var mm: MultiMesh = _near[key].multimesh
		if mm.instance_count < ids.size():
			mm.instance_count = ids.size() + 16
		for n in ids.size():
			mm.set_instance_transform(n, _xf[ids[n]])
			mm.set_instance_color(n, _col[ids[n]])
			if mm.use_custom_data:
				mm.set_instance_custom_data(n, _slope(ids[n]))
		mm.visible_instance_count = ids.size()
		(_near[key] as MultiMeshInstance3D).visible = true


func _slope(i: int) -> Color:
	if not _lie.has(i):
		var o := _xf[i].origin
		var d := float(PlantMesh.SPECIES[_sp[i]].r) * 4.0 * _xf[i].basis.y.length()
		var y: float = ground.call(o.x, o.z)
		var rise := PackedFloat32Array()
		for way: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			# where the ground curves away under a root, go by the lower part
			var near: float = (ground.call(o.x + way.x * d, o.z + way.y * d) - y) / d
			var far: float = (ground.call(o.x + way.x * d * 2.0, o.z + way.y * d * 2.0) - y) / (d * 2.0)
			rise.append(minf(near, far))
		_lie[i] = Color(rise[0], rise[1], rise[2], rise[3])
	return _lie[i]


func _want(want: Dictionary, key: String, i: int) -> void:
	if not want.has(key):
		want[key] = PackedInt32Array()
	want[key].append(i)


## Trunks whose bark is within `reach` of p (flat distance), for PlantMotion.
func trunks_near(p: Vector3, reach: float) -> Array:
	p = to_local(p)
	var out := []
	var far := reach + 1.0
	for cz in range(floori((p.z - far) / NEAR_CELL), floori((p.z + far) / NEAR_CELL) + 1):
		for cx in range(floori((p.x - far) / NEAR_CELL), floori((p.x + far) / NEAR_CELL) + 1):
			for i in (_grid.get(Vector2i(cx, cz), PackedInt32Array()) as PackedInt32Array):
				var sp := _sp[i]
				if PlantMesh.is_low(sp):
					continue
				var o := _xf[i].origin
				var size := _xf[i].basis.y.length()
				if p.y < o.y - 2.0 or p.y > o.y + 12.0 * size:
					continue
				var d := Vector2(o.x - p.x, o.z - p.z).length()
				if d < reach + float(PlantMesh.SPECIES[sp].r) * size:
					out.append({"pos": to_global(o), "size": size, "ref": i, "crown": PlantMesh.crown_height(sp) * size,
						"color": _col[i], "leafy": PlantMesh.SPECIES[sp].layer != PlantMesh.TWIGS})
	return out


## Trees are not felled (yet): a hit only shakes them.
func chop(_t: Dictionary, _dir: Vector3, _power: float) -> bool:
	return false
