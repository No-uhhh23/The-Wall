extends Node3D
## What the four of them leave at Moss & Wildflower: the bench in the garden
## (it was always there), Bastian's blue flowers, Juno's coloured glass, Cass's
## card, Thessaly's lute, and the notes that come under the door. Sits in
## ApothecaryHome's own space: +Z is out of the front door.

const Romance := preload("res://scripts/romance/romance.gd")
const F := preload("res://scripts/outpost/town/town_furniture.gd")
const W := preload("res://scripts/outpost/town/town_wares.gd")
const Herbs := preload("res://scripts/plants/herbs.gd")

const BENCH := Vector2(-6.0, -4.62)    # against the garden wall, by the lavender
const BLUE := Color(0.32, 0.5, 1.0)
const GLASS := """
shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_opaque, specular_schlick_ggx;
uniform float lit = 0.55;
void fragment() {
	ALBEDO = COLOR.rgb * 0.8;
	ALPHA = 0.82;
	ROUGHNESS = 0.18;
	EMISSION = COLOR.rgb * COLOR.rgb * lit;
}
"""

var home: Node3D
var _grown := -1
var _has := {}


func _ready() -> void:
	name = "Keepsakes"
	home = get_parent()
	var tm := TownMesh.new()
	F.bench(tm, _on(BENCH.x, BENCH.y), 0.0, 1.5)
	tm.box(_on(BENCH.x, BENCH.y - 0.2) + Vector3(0, 0.82, 0.36), Vector3(1.5, 0.16, 0.05), "wood", Vector3(8, 0, 0), false)
	tm.box(_on(BENCH.x, BENCH.y - 0.2) + Vector3(0, 0.62, 0.38), Vector3(1.5, 0.1, 0.05), "wood", Vector3(8, 0, 0), false)
	for sx: float in [-0.66, 0.66]:
		tm.box(_on(BENCH.x + sx, BENCH.y) + Vector3(0, 0.6, 0.2), Vector3(0.07, 0.75, 0.06), "wood_dark", Vector3(8, 0, 0), false)
	tm.commit(self, "GardenBench")
	refresh()


func _on(x: float, z: float) -> Vector3:
	return home._on(x, z)


## In front of the bench: 0 = at its near end, going along it by `d` metres.
func beside_bench(d: float) -> Vector3:
	return home.to_global(_on(BENCH.x + 0.8 - d, BENCH.y - 0.62))


## Two places on the bench, the way it faces and what it is made of.
func on_bench() -> Dictionary:
	return {"them": home.to_global(_on(BENCH.x + 0.37, BENCH.y + 0.02)), "lily": home.to_global(_on(BENCH.x - 0.37, BENCH.y + 0.02)),
		"look": home.global_basis * Vector3(0, 0, -1), "wood": find_children("*", "StaticBody3D", true, false)}


## Puts out whatever has been earned since last time.
func refresh() -> void:
	var blooms := 0
	if Romance.flag("bastian_flower"):
		blooms = 32 if Romance.person("bastian").seen.has("bastian_8") else (3 if Romance.stage() >= 10 else 1)
	if blooms != _grown:
		_grown = blooms
		_plant(blooms)
	_once("glass", Romance.flag("juno_window"), _glass)
	_once("card", Romance.person("cass").seen.has("cass_8"), _card)
	_once("lute", Romance.flag("thess_home"), func() -> Node3D:
		var tm := TownMesh.new()
		W.lute(tm, _on(BENCH.x - 1.02, BENCH.y + 0.02), 165.0, 12.0)
		return tm.commit(self, "Lute"))
	_once("coat", Romance.flag("bastian_home"), _coat)


func _once(what: String, on: bool, build: Callable) -> void:
	if on and not _has.has(what):
		_has[what] = build.call()


## One small blue flower beside the bench, and in the end a bed of them.
func _plant(n: int) -> void:
	var old := get_node_or_null("Herbs")
	if old:
		remove_child(old)
		old.queue_free()
	if n == 0:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var h := Herbs.new()
	for i in n:
		var x := BENCH.x - 0.95 if i == 0 else BENCH.x + rng.randf_range(-1.15, 1.0)
		var z := BENCH.y - 0.12 if i == 0 else BENCH.y + (rng.randf_range(-0.12, 0.22) if i % 3 else rng.randf_range(-0.42, -0.26))
		var s := rng.randf_range(0.8, 1.15)
		h.add("flowers", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), _on(x, z)), BLUE.lerp(Color(0.5, 0.75, 1.0), rng.randf() * 0.5))
	h.commit(self)


## A round of coloured glass with Lily's flowers in it, hung in the front window.
func _glass() -> Node3D:
	const R := 0.46
	var root := Node3D.new()
	root.name = "JunosGlass"
	add_child(root)
	root.position = home.to_local(home.from_door(Vector3(2.55, 1.72, -0.42)))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tm := TownMesh.new()
	var ring := func(r0: float, r1: float, n: int, off: float, cols: Array) -> void:
		for i in n:
			var a0 := TAU * (i + off) / n
			var a1 := TAU * (i + 1 + off) / n
			var steps := 4
			for k in steps:
				var b0 := lerpf(a0, a1, float(k) / steps)
				var b1 := lerpf(a0, a1, float(k + 1) / steps)
				var p := [Vector3(cos(b0), sin(b0), 0) * r0, Vector3(cos(b0), sin(b0), 0) * r1, Vector3(cos(b1), sin(b1), 0) * r1, Vector3(cos(b1), sin(b1), 0) * r0]
				st.set_color(cols[i % cols.size()])
				st.set_normal(Vector3(0, 0, 1))
				for j: int in [0, 1, 2, 0, 2, 3]:
					st.add_vertex(p[j])
			tm.tube([Vector3(cos(a0), sin(a0), 0) * r0, Vector3(cos(a0), sin(a0), 0) * r1], [0.005, 0.005], "iron", 5)
		var round_ := []
		for i in 33:
			round_.append(Vector3(cos(TAU * i / 32.0), sin(TAU * i / 32.0), 0) * r1)
		tm.tube(round_, round_.map(func(_p: Vector3) -> float: return 0.007), "iron", 5)
	ring.call(0.0, 0.1, 6, 0.0, [Color(1.0, 0.78, 0.2), Color(1.0, 0.62, 0.15)])
	ring.call(0.1, 0.27, 8, 0.5, [Color(0.95, 0.35, 0.45), Color(0.72, 0.45, 0.95), Color(0.98, 0.55, 0.3), Color(0.45, 0.6, 1.0)])
	ring.call(0.27, 0.38, 12, 0.0, [Color(0.3, 0.7, 0.35), Color(0.5, 0.82, 0.4), Color(0.2, 0.55, 0.4)])
	ring.call(0.38, R, 16, 0.5, [Color(0.35, 0.65, 0.95), Color(0.55, 0.8, 1.0)])
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var sh := Shader.new()
	sh.code = GLASS
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visibility_range_end = 40.0
	root.add_child(mi)
	var rim := []
	for i in 33:
		rim.append(Vector3(cos(TAU * i / 32.0), sin(TAU * i / 32.0), 0) * R)
	tm.tube(rim, rim.map(func(_p: Vector3) -> float: return 0.016), "brass", 7)
	for sx: float in [-0.2, 0.2]:
		tm.tube([Vector3(sx, sqrt(R * R - sx * sx), 0), Vector3(sx * 0.5, R + 0.75, 0)], [0.004, 0.004], "iron", 4)
	tm.commit(root, "Leads", false)
	return root


## Cass's handwriting, by the front door.
func _card() -> Node3D:
	var together := Romance.flag("cass_home")
	var root := Node3D.new()
	root.name = "CassCard"
	add_child(root)
	root.position = home.to_local(home.from_door(Vector3(0.98, 1.5, 0.05)))
	var tm := TownMesh.new()
	tm.box(Vector3.ZERO, Vector3(0.34, 0.2, 0.012), "wood_dark", Vector3.ZERO, false)
	tm.box(Vector3(0, 0, 0.004), Vector3(0.31, 0.17, 0.012), "parchment", Vector3.ZERO, false)
	tm.commit(root, "Card", false)
	var l := Label3D.new()
	l.text = "Lily\nand Cassian Wick" if together else "This seat is taken.\nThank you."
	l.font_size = 40
	l.pixel_size = 0.0009
	l.outline_size = 0
	l.modulate = Color(0.16, 0.11, 0.22)
	l.shaded = true
	l.position = Vector3(0, 0, 0.012)
	l.visibility_range_end = 14.0
	root.add_child(l)
	return root


## A hook with two pegs by the back door, and a walker's coat on one of them.
func _coat() -> Node3D:
	var tm := TownMesh.new()
	var at := home.to_local(home.back_door) + Vector3(1.15, 1.62, 0.32)
	tm.box(at, Vector3(0.6, 0.1, 0.035), "wood_dark", Vector3.ZERO, false)
	for sx: float in [-0.17, 0.17]:
		tm.tube([at + Vector3(sx, 0, 0), at + Vector3(sx, 0.0, 0.08), at + Vector3(sx, 0.045, 0.1)], [0.012, 0.012, 0.014], "brass", 6)
	return tm.commit(self, "Hook", false)


## A folded note on the boards. The caller frees it once it is read.
func note(at: Vector3) -> Node3D:
	var root := Node3D.new()
	root.name = "Note"
	add_child(root)
	root.global_position = at + Vector3(0, 0.012, 0)
	root.rotation.y = 0.5
	var tm := TownMesh.new()
	tm.box(Vector3.ZERO, Vector3(0.24, 0.008, 0.16), "parchment", Vector3.ZERO, false)
	tm.box(Vector3(0.0, 0.012, -0.035), Vector3(0.24, 0.004, 0.09), "parchment", Vector3(9, 0, 0), false)
	tm.cyl(Vector3(0.0, 0.017, 0.012), 0.017, 0.006, "cloth_red", 10)
	tm.commit(root, "Paper", false)
	return root
