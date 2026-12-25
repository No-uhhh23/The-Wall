class_name SmallWonder
extends Wonder
## One of the small things along the quiet stretches (scripts/wonders/small/): a minute's
## worth of something odd, sad, kind or wrong. The same kind turns up a few times in the
## land, never twice alike: `turn_of` tells one from the next (0, 1, 2 ...). No banner, no
## pin on the map. There is always something small to take (find()), back the next day.

const PINE := {"base": Color(0.40, 0.33, 0.245), "deep": Color(0.10, 0.075, 0.055), "high": Color(0.60, 0.53, 0.42), "spot": Color(0.23, 0.225, 0.14), "spots": 0.5, "grain": Vector3(13.0, 1.6, 13.0), "grain_amount": 0.8, "gloss": 0.14}
const POLE := {"base": Color(0.36, 0.30, 0.23), "deep": Color(0.09, 0.07, 0.05), "high": Color(0.56, 0.49, 0.39), "spot": Color(0.21, 0.21, 0.13), "spots": 0.5, "grain": Vector3(16.0, 2.0, 16.0), "grain_amount": 0.8, "gloss": 0.12, "baked": 0.0}
const IRON := {"base": Color(0.085, 0.080, 0.078), "deep": Color(0.018, 0.016, 0.016), "high": Color(0.22, 0.205, 0.19), "spot": Color(0.19, 0.095, 0.05), "spots": 0.45, "grain": Vector3.ONE * 26.0, "grain_amount": 0.5, "gloss": 0.42, "metal": 0.5}

## Bark of dead wood, for sculpts.
const BARK := {"base": Color(0.27, 0.225, 0.175), "deep": Color(0.055, 0.042, 0.033), "high": Color(0.47, 0.41, 0.33), "spot": Color(0.17, 0.18, 0.09), "spots": 0.55, "grain": Vector3(15.0, 2.0, 15.0), "grain_amount": 0.7, "gloss": 0.1}

var turn_of := 0


func ware(key: String, params: Dictionary) -> ShaderMaterial:
	return look("small_" + key, "wonder_ware", params)


## Something small to take, the same all day, gone once taken until the next.
func find(kind: String, at: Vector3, yaw := 0.0, hidden := false) -> void:
	if "--no-loot" in OS.get_cmdline_user_args():
		return
	set_meta("finds_made", true)
	var f := PlaceFind.new()
	f.kind = kind
	f.theme = LootTables.theme_of_region(biome)
	f.hidden = hidden
	f.name = "Find_" + kind
	f.position = at
	f.rotation.y = yaw
	add_child(f)


## Ground worn, melted or dug bare round something: `soil` showing through, gone at the edges.
func bare(at: Vector3, across: float, along: float, soil: Color, yaw := 0.0) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var turn := Basis(Vector3.UP, yaw)
	for i in 10:
		for k in 10:
			for q: Vector2 in [Vector2(i, k), Vector2(i + 1, k), Vector2(i + 1, k + 1), Vector2(i, k), Vector2(i + 1, k + 1), Vector2(i, k + 1)]:
				var uv := q / 10.0
				var p := at + turn * Vector3((uv.x - 0.5) * across, 0, (uv.y - 0.5) * along)
				st.set_uv(uv)
				st.set_normal(Vector3.UP)
				st.add_vertex(on(p.x, p.z, 0.035))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = look("bare_%s" % soil.to_html(), "wonder_scuff", {"soil": soil, "nearer": 0.07})
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 110.0
	add_child(mi)


## Boot prints along a way. The last two stand side by side. `in_dust`: another colour than the region's earth.
func boots_walk(path: PackedVector3Array, in_dust := Color.TRANSPARENT) -> void:
	var at: Array = []
	for i in path.size():
		var way := path[mini(i + 1, path.size() - 1)] - path[maxi(i - 1, 0)]
		way.y = 0.0
		way = way.normalized()
		var p := path[i] if i < path.size() - 1 else path[i - 1]
		var q := p + way.cross(Vector3.UP) * (0.11 if i % 2 else -0.11)
		var up := Vector3(g(q.x - 0.2, q.z) - g(q.x + 0.2, q.z), 0.4, g(q.x, q.z - 0.2) - g(q.x, q.z + 0.2)).normalized()
		var x := way.cross(up).normalized()
		at.append(Transform3D(Basis(x, up, x.cross(up)), on(q.x, q.z, 0.02)))
	var patch := PlaneMesh.new()
	patch.size = Vector2(0.30, 0.40)
	var dust := earth() if in_dust.a == 0.0 else in_dust
	var snow := in_dust.a == 0.0 and dust.v > 0.6 and dust.s < 0.2
	many(patch, look("boot_print%d%s" % [biome, "" if in_dust.a == 0.0 else in_dust.to_html()], "wonder_print", {"boot": 1.0} if snow else {"boot": 1.0, "ground": dust.darkened(0.12), "pressed": dust.darkened(0.6)}), at, 60.0)
	(get_child(get_child_count() - 1) as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func today(key: String) -> bool:
	return int(memory().get(key, -1)) == WorldTime.day()


func done_today(key: String) -> void:
	memory()[key] = WorldTime.day()


## One of these, a different one at each of its places.
func mine(all: Array) -> Variant:
	return all[turn_of % all.size()]


## Where the ground is, a little above or below it.
func on(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, g(x, z) + up, z)


func far_enough(p: Vector3, x: float, z: float) -> float:
	return Vector2(p.x - x, p.z - z).length()
