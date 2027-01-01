extends SceneTree
## What clothes need to know when somebody rides (scripts/characters/anim/ride_cloth.gd), measured once:
##   models/mounts/backs.res  every mount's back, saddle on: how far out it is all round, from the withers to the tail
##   models/people/cuts.res   how every skirt, coat and cape is cut: how wide it hangs at each height, all round
## Run again after re-sculpting a mount, a saddle or clothes:
##     godot --headless --path . --script res://tools/bake_riding.gd [-- backs|cuts]
## Both are Resources with their numbers in the metadata.

const Cloth := preload("res://scripts/characters/anim/ride_cloth.gd")
const LEG_TOPS := ["fl0", "fr0", "hl0", "hr0"]


func _initialize() -> void:
	var only := OS.get_cmdline_user_args()
	if only.is_empty() or "backs" in only:
		_backs()
	if only.is_empty() or "cuts" in only:
		_cuts()
	OS.kill(OS.get_process_id())   # quit() can hang for minutes in the cloud


# ------------------------------------------------------------------ backs

func _backs() -> void:
	var ids: Array = []
	var out := {}
	var strip := Image.create(Cloth.ANGLES, Cloth.SLICES * MountCatalog.MOUNTS.size(), false, Image.FORMAT_RH)
	for m: Dictionary in MountCatalog.MOUNTS:
		var look: Dictionary = m.look
		var size := float(look.size)
		var tris := PackedVector3Array()
		var home := Vector3.ZERO
		var seat := Vector3.ZERO
		if look.kind == "beast":
			var hide: ArrayMesh = load("res://models/mobs/%s.res" % String(look.beast))
			home = _home(hide)
			_take(hide, "hide", tris)
			var tack: ArrayMesh = load("res://models/mounts/tack_%s.res" % String(look.beast))
			seat = tack.get_meta("seat")
			for i in tack.get_surface_count():
				if tack.surface_get_name(i) in ["cloth", "leather"]:
					_add(tack.surface_get_arrays(i), tris, [])
		else:
			var mesh: ArrayMesh = load(String(look.model))
			home = _home(mesh)
			_take(mesh, "", tris)
			seat = Vector3(0, 0.92 + 0.44, 0) if look.kind == "ray" else Vector3(mesh.get_meta("shape").seat[0], mesh.get_meta("shape").seat[1], mesh.get_meta("shape").seat[2])
			if look.kind == "ray":
				home = Vector3(0, 0.92, 0)      # MountRay.HOVER: its mesh is measured from there
				for i in tris.size():
					tris[i] += home
		var at := (seat - home) * size         # the saddle's top, from the body's own pivot, metres
		var mid := at.y - Cloth.DEEP
		var rad := PackedFloat32Array()
		rad.resize(Cloth.ANGLES * Cloth.SLICES)
		for i in range(0, tris.size(), 3):
			var a := (tris[i] - home) * size
			var b := (tris[i + 1] - home) * size
			var c := (tris[i + 2] - home) * size
			var n := clampi(ceili(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.015), 1, 24)
			for u in n + 1:
				for v in n + 1 - u:
					var p := a + (b - a) * (float(u) / n) + (c - a) * (float(v) / n)
					var row := (p.z - at.z + Cloth.AHEAD) / Cloth.LONG * (Cloth.SLICES - 1)
					var r := roundi(row)
					if r < 0 or r >= Cloth.SLICES:
						continue
					var k := posmod(roundi(atan2(p.x, p.y - mid) / TAU * Cloth.ANGLES), Cloth.ANGLES)
					var d := Vector2(p.x, p.y - mid).length()
					var w := r * Cloth.ANGLES + k
					rad[w] = maxf(rad[w], d)
		rad = _behind(_mend(rad))
		var drape := _drape(rad)
		var layer := ids.size()
		for r in Cloth.SLICES:
			for k in Cloth.ANGLES:
				strip.set_pixel(k, layer * Cloth.SLICES + r, Color(drape[r * Cloth.ANGLES + k], 0, 0))
		ids.append(m.id)
		var irons := _irons(load("res://models/mounts/tack_%s.res" % String(look.beast)) if look.kind == "beast" else load(String(look.model)) if look.has("model") else null, home, size)
		out[m.id] = {"stirrup": irons, "layer": layer, "mid": mid, "seat": at, "rad": rad, "drape": drape}
		print("%-10s stirrup %s" % [m.id, irons])
		print("%-10s saddle %.2f above its pivot; back there %.2f, half width behind %.2f" % [m.id, at.y, rad[int(Cloth.AHEAD / Cloth.LONG * (Cloth.SLICES - 1)) * Cloth.ANGLES],
			rad[int((Cloth.AHEAD + 0.6) / Cloth.LONG * (Cloth.SLICES - 1)) * Cloth.ANGLES + Cloth.ANGLES / 4]])
	var res := Resource.new()
	res.set_meta("backs", out)
	res.set_meta("strip", strip)
	ResourceSaver.save(res, Cloth.BACKS, ResourceSaver.FLAG_COMPRESS)


## The tread of the right stirrup from the body's own pivot, metres: a loose ring of metal low on the side. ZERO = none.
func _irons(mesh: ArrayMesh, home: Vector3, size: float) -> Vector3:
	if mesh == null:
		return Vector3.ZERO
	var best := Vector3.ZERO
	for n in mesh.get_surface_count():
		var arr := mesh.surface_get_arrays(n)
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var up := PackedInt32Array()
		up.resize(v.size())
		for i in v.size():
			up[i] = i
		var top := func(i: int) -> int:
			while up[i] != i:
				up[i] = up[up[i]]
				i = up[i]
			return i
		for k in range(0, idx.size(), 3):
			var a: int = top.call(idx[k])
			for q in [1, 2]:
				up[top.call(idx[k + q])] = a
		var boxes := {}
		for i in v.size():
			var p := (v[i] - home) * size
			var t: int = top.call(i)
			boxes[t] = (boxes[t] as AABB).expand(p) if boxes.has(t) else AABB(p, Vector3.ZERO)
		for b: AABB in boxes.values():
			if b.size.z > 0.12 and b.size.z < 0.19 and b.size.y > 0.12 and b.size.y < 0.19 and b.size.x < 0.05 and b.get_center().x > 0.2:
				if best == Vector3.ZERO or b.position.y < best.y:
					best = Vector3(b.get_center().x, b.position.y + 0.02, b.get_center().z)
	return best


func _home(mesh: ArrayMesh) -> Vector3:
	for e: Array in mesh.get_meta("pivots", []):
		if e[0] == "body":
			return Vector3(e[2][0], e[2][1], e[2][2])
	return Vector3.ZERO


## The triangles that move with the trunk: not wings, lower legs, tail and head.
func _take(mesh: ArrayMesh, named: String, tris: PackedVector3Array) -> void:
	var names: Array = []
	for e: Array in mesh.get_meta("pivots", []):
		names.append(e[0])
	if names.size() > 0 and names[0] == "root" and not mesh.get_meta("shape", {}).get("root_bone", false):
		names.remove_at(0)
	if names.is_empty() and mesh.has_meta("bones"):      # a town creature
		for e: Variant in mesh.get_meta("bones"):
			names.append(e[0] if e is Array else e)
	var keep: Array = []
	for i in names.size():
		if names[i] == "body" or names[i] in LEG_TOPS or names[i] in ["wl0", "wr0"]:
			keep.append(i)
	if keep.is_empty():
		push_error("no trunk in %s: %s" % [mesh.resource_path, names])
	for i in mesh.get_surface_count():
		var called := mesh.surface_get_name(i)
		if called != "hair" and (named == "" or called == named):
			_add(mesh.surface_get_arrays(i), tris, keep)


func _add(arr: Array, tris: PackedVector3Array, keep: Array) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var bones: Variant = arr[Mesh.ARRAY_BONES]
	var weights: Variant = arr[Mesh.ARRAY_WEIGHTS]
	var per: int = bones.size() / v.size() if bones else 0
	for k in range(0, idx.size(), 3):
		if keep.size() > 0:
			var own := 0.0
			for j in per:
				if bones[idx[k] * per + j] in keep:
					own += weights[idx[k] * per + j]
			if own < 0.6:
				continue
		for q in 3:
			tris.append(v[idx[k + q]])


## Fills what nothing was measured in from beside it, takes out lone spikes (stirrups, buckles), smooths a little.
func _mend(rad: PackedFloat32Array) -> PackedFloat32Array:
	var A := Cloth.ANGLES
	for r in Cloth.SLICES:
		var some := 0
		for k in A:
			some += int(rad[r * A + k] > 0.0)
		if some < A / 4:                # before the chest or behind the rump: nothing there
			for k in A:
				rad[r * A + k] = 0.0
			continue
		var was := rad.slice(r * A, r * A + A)
		for k in A:
			if was[k] > 0.0:
				continue
			var l := 1
			while was[posmod(k - l, A)] <= 0.0:
				l += 1
			var m := 1
			while was[(k + m) % A] <= 0.0:
				m += 1
			rad[r * A + k] = lerpf(was[posmod(k - l, A)], was[(k + m) % A], float(l) / (l + m))
	var out := rad.duplicate()
	for r in Cloth.SLICES:
		for k in A:
			if rad[r * A + k] <= 0.0:
				continue
			var n: Array = []
			for dr in [-1, 0, 1]:
				for da in [-1, 0, 1]:
					var x := rad[clampi(r + dr, 0, Cloth.SLICES - 1) * A + posmod(k + da, A)]
					if x > 0.0:
						n.append(x)
			n.sort()
			if absi(k - A / 2) < A * 0.2:        # underneath: stirrups and buckles don't count
				out[r * A + k] = n[n.size() / 2]
			else:                                # above: no edge of the saddle may come through
				out[r * A + k] = maxf(rad[r * A + k], n[-1])
	return out


## The shape cloth takes over it: it bridges small steps (a bedroll, a buckle, shaggy wool) instead of following each.
func _drape(rad: PackedFloat32Array) -> PackedFloat32Array:
	const A := Cloth.ANGLES
	var out := rad.duplicate()
	for turn in 3:
		var was := out.duplicate()
		for r in Cloth.SLICES:
			for k in A:
				var here := was[r * A + k]
				if here <= 0.0:
					continue
				var sum := 0.0
				var most := 0.0
				for n: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
					var x := was[clampi(r + n.x, 0, Cloth.SLICES - 1) * A + posmod(k + n.y, A)]
					x = x if x > 0.0 else here
					sum += x
					most = maxf(most, x)
				out[r * A + k] = maxf(most, here) if turn == 0 else here * 0.4 + sum * 0.15
	return out


## Where the rider sits there is no room for cloth: from their seat to the top of the cantle it lies level, so what
## hangs behind them goes over the cantle and not down before it.
func _behind(rad: PackedFloat32Array) -> PackedFloat32Array:
	var A := Cloth.ANGLES
	var step := Cloth.LONG / (Cloth.SLICES - 1)
	var from := roundi((Cloth.AHEAD + 0.06) / step)
	var to := roundi((Cloth.AHEAD + 0.42) / step)
	# Round the seat itself nothing stands higher than the seat: tufts of a mane and horns do not belong to it.
	for r in range(roundi((Cloth.AHEAD - 0.10) / step), from + 1):
		for k in A:
			var up := cos(TAU * k / A)
			if up > 0.5:
				rad[r * A + k] = minf(rad[r * A + k], (Cloth.DEEP + 0.025) / up)
	for k in A:
		if absi(k - A / 2) < A * 0.27:       # only the upper side, some eighty degrees each way
			continue
		# Real rocks close behind the saddle are a wall (RideCloth._stop): the gap before them stays open.
		var wall := 0.0
		for r in range(roundi((Cloth.AHEAD + 0.4) / step), roundi((Cloth.AHEAD + 1.0) / step)):
			wall = maxf(wall, rad[r * A + k])
		var rocks := wall > rad[roundi((Cloth.AHEAD + 0.24) / step) * A + k] + 0.2
		var top := from
		for r in range(from, roundi((Cloth.AHEAD + 0.29) / step) if rocks else to):
			if rad[r * A + k] > rad[top * A + k]:
				top = r
		for r in range(from, top):
			rad[r * A + k] = maxf(rad[r * A + k], lerpf(rad[from * A + k], rad[top * A + k], smoothstep(0.0, 0.35, float(r - from) / maxf(top - from, 1))))
		# Packs, rocks and horns behind it: cloth goes up over them and down again, it doesn't stop at their foot.
		var most := rad[top * A + k] + 0.24
		for r in range(top, Cloth.SLICES):
			rad[r * A + k] = minf(rad[r * A + k], most)
		for r in range(Cloth.SLICES - 2, top, -1):
			rad[r * A + k] = maxf(rad[r * A + k], rad[(r + 1) * A + k] - step * (4.0 if rocks else 0.9))
		for r in range(top + 1, Cloth.SLICES):
			if rad[r * A + k] > 0.0:
				rad[r * A + k] = maxf(rad[r * A + k], rad[(r - 1) * A + k] - step * 1.6)
	return rad


# ------------------------------------------------------------------ cuts

func _cuts() -> void:
	var out := {}
	for f in DirAccess.get_files_at("res://models/people"):
		if not f.contains("_chest_") or not f.ends_with(".res"):
			continue
		var mesh := load("res://models/people/" + f) as ArrayMesh
		if mesh == null:
			continue
		var sex := "female" if f.contains("female") else "male"
		var d: Dictionary = CharacterLook.DIMS[sex]
		var got := _cut(mesh, d)
		if not got.is_empty():
			out["res://models/people/" + f] = got
	for id: String in CloakBuilder.SHEETS:
		for sex: String in ["male", "female"]:
			var p := CloakBuilder._cut(id, sex)
			var net := PackedVector3Array()
			var mesh := CharacterMeshes.cloak_sheet(p.merged({"cols": Cloth.CAPE_WIDE - 1, "rows": Cloth.CAPE_LONG - 1, "fold_amp": 0.0}))
			for v: Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				net.append(v)
			out["sheet/%s/%s" % [id, sex]] = {"cape": net, "sheet": true, "long": float(p.length)}
	var res := Resource.new()
	res.set_meta("cuts", out)
	ResourceSaver.save(res, Cloth.CUTS, ResourceSaver.FLAG_COMPRESS)
	print(out.size(), " garments")


func _cut(mesh: ArrayMesh, d: Dictionary) -> Dictionary:
	var out := {}
	var arr := mesh.surface_get_arrays(0)
	if arr[Mesh.ARRAY_CUSTOM1] == null or arr[Mesh.ARRAY_TEX_UV2] == null:
		return out
	var hip: float = _hip_height(d)
	var P: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var skirt: Array[Vector3] = []
	var cape: Array[Vector3] = []
	for i in P.size():
		var kind := int((arr[Mesh.ARRAY_TEX_UV2][i].y + 0.5) / 16.0)
		if arr[Mesh.ARRAY_CUSTOM1][i * 4] > 0:
			if kind == 1:
				skirt.append(P[i] - Vector3(0, hip, 0))
			elif kind == 2:
				cape.append(P[i])
	if skirt.size() > 0:
		var long := 0.0
		for p in skirt:
			long = maxf(long, -p.y)
		if long > 0.10:
			var wide := PackedFloat32Array()
			wide.resize(Cloth.ROUND * Cloth.ROWS)
			for p in skirt:
				var c := posmod(roundi(atan2(p.x, p.z) / TAU * Cloth.ROUND), Cloth.ROUND)
				var r := clampi(roundi(-p.y / long * (Cloth.ROWS - 1)), 0, Cloth.ROWS - 1)
				wide[r * Cloth.ROUND + c] = maxf(wide[r * Cloth.ROUND + c], Vector2(p.x, p.z).length())
			var open := Cloth.ROWS          # from this row down it is cut open in front
			while open > 1 and wide[(open - 1) * Cloth.ROUND + Cloth.ROUND / 2] <= 0.0:
				open -= 1
			out["open"] = open
			var whole := 0
			for c in Cloth.ROUND:
				whole += int(wide[(Cloth.ROWS - 2) * Cloth.ROUND + c] > 0.0)
			for r in Cloth.ROWS:
				for c in Cloth.ROUND:
					var k := r * Cloth.ROUND + c
					if wide[k] <= 0.0:      # cut away there: as wide as the ring above, a little flared
						wide[k] = wide[k - Cloth.ROUND] * 1.06 if r > 0 else 0.15
			out["skirt"] = wide
			out["long"] = long
			print("%s skirt %.2f m, hem %.2f side %.2f back, %d of %d columns, open from row %d" % [mesh.resource_path.get_file(), long, wide[(Cloth.ROWS - 1) * Cloth.ROUND + Cloth.ROUND / 4], wide[(Cloth.ROWS - 1) * Cloth.ROUND], whole, Cloth.ROUND, open])
	if cape.size() > 0:
		var top := -9.0
		var low := 9.0
		for p in cape:
			top = maxf(top, p.y)
			low = minf(low, p.y)
		if top - low > 0.45:
			var from := 9.0
			var to := -9.0
			for p in cape:
				if p.y < top - 0.12:
					from = minf(from, atan2(p.x, p.z))
					to = maxf(to, atan2(p.x, p.z))
			var W := Cloth.CAPE_WIDE
			var far := PackedFloat32Array()
			far.resize(W * Cloth.CAPE_LONG)
			for p in cape:
				var c := clampi(roundi((atan2(p.x, p.z) - from) / (to - from) * (W - 1)), 0, W - 1)
				var r := clampi(roundi((top - p.y) / (top - low) * (Cloth.CAPE_LONG - 1)), 0, Cloth.CAPE_LONG - 1)
				far[r * W + c] = maxf(far[r * W + c], Vector2(p.x, p.z).length())
			var net := PackedVector3Array()
			for r in Cloth.CAPE_LONG:
				for c in W:
					if far[r * W + c] <= 0.0:
						var best := 99
						for r2 in Cloth.CAPE_LONG:
							for c2 in W:
								if far[r2 * W + c2] > 0.0 and absi(r - r2) * 2 + absi(c - c2) < best:
									best = absi(r - r2) * 2 + absi(c - c2)
									far[r * W + c] = far[r2 * W + c2] * 1.0
					var a := lerpf(from, to, c / (W - 1.0))
					net.append(Vector3(sin(a) * far[r * W + c], lerpf(top, low, r / (Cloth.CAPE_LONG - 1.0)), cos(a) * far[r * W + c]))
			out["cape"] = net
			out["cape_long"] = top - low
			out["cape_top"] = top
			out["cape_from"] = from
			out["cape_to"] = to
			print("%s cape %.2f m, %.2f to %.2f round" % [mesh.resource_path.get_file(), top - low, from, to])
	return out


## The height of the hip joints as the clothes are cut.
func _hip_height(d: Dictionary) -> float:
	return float(d.hip_y) + float(d.get("thigh_y", 0.0))
