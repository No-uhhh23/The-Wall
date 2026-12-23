extends SmallWonder
## Someone who sat down to rest, and is resting. There is a page on their knee.

const PAGES := [
	"\"Day nine. The road is longer going back. I have counted my steps twice and there are fewer of them.\"",
	"\"If you find this, the well is not a well.\"",
	"\"I am only going to close my eyes until the singing stops.\"",
	"\"Tell Marta that I did see it. Tell her that it was as big as she said. Do not tell her the rest.\"",
	"\"The lights are kind. I want that written down. They have only ever been kind.\"",
	"\"I have been walking beside somebody since noon. I do not think that I should look.\"",
	"\"Rule one: do not answer it. Rule two: do not answer it, even when it is your mother.\"",
	"\"My feet hurt. The view is very fine. I think I will stay for the view.\""]
var _read := false
var _tilt: Node3D


func build() -> void:
	var face := Basis(Vector3.UP, mine([0.25, -0.35, 0.05, 0.5]))
	await boulders([[0.05, 0.98, 1.05], [1.35, 1.25, 0.45]])
	var wool: Color = mine([Color(0.155, 0.165, 0.12), Color(0.20, 0.10, 0.075), Color(0.10, 0.115, 0.16), Color(0.19, 0.165, 0.12)])
	_tilt = sculpt("sitter", look("small_sitter%d" % (turn_of % 4), "wonder_sitter", {"wool": wool, "moss": earth().lerp(Color(0.16, 0.20, 0.06), 0.5)}), Transform3D(face, on(0, 0, 0.0)), null, 150.0)
	sculpt("pack", look("pack_canvas", "wonder_ware", {"base": Color(0.27, 0.215, 0.135), "deep": Color(0.075, 0.055, 0.035), "high": Color(0.46, 0.39, 0.27), "spot": Color(0.19, 0.17, 0.115), "spots": 0.5, "grain": Vector3.ONE * 70.0, "grain_amount": 0.35, "gloss": 0.12}), Transform3D(Basis(Vector3.UP, 0.8) * Basis(Vector3.RIGHT, -0.18), on(-0.72, 0.18)), null, 90.0)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:                                             # the page, curled by weather
		for q: Vector2 in [Vector2(i, 0), Vector2(i + 1, 0), Vector2(i + 1, 1), Vector2(i, 0), Vector2(i + 1, 1), Vector2(i, 1)]:
			var u := q.x / 5.0
			st.set_uv(Vector2(u, q.y))
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3((u - 0.5) * 0.15, 0.028 * pow(absf(u - 0.5) * 2.0, 2.0), (q.y - 0.5) * 0.20))
	var page := MeshInstance3D.new()
	page.mesh = st.commit()
	page.material_override = look("small_page", "wonder_page")
	page.transform = Transform3D(face, on(0, 0)) * Transform3D(Basis(Vector3.RIGHT, 0.45) * Basis(Vector3.UP, 0.2), Vector3(0.075, 0.275, -0.36))
	page.visibility_range_end = 40.0
	add_child(page)
	use_spot(on(0, -0.35, 0.5), 1.9, func() -> String: return "Read the page" if not _read else "", func() -> void:
		_read = true
		sound("page", on(0, -0.3, 0.4), -6.0, 1.0, 12.0)
		say(mine(PAGES), 8.0))
	find(mine(["purse", "bottles", "quiver", "boots"]), on(0.75, -0.25), 0.7)


func rest() -> void:
	_read = false
