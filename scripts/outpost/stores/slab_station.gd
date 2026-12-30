extends "res://scripts/outpost/stores/store_station.gd"
## Work on something that leans towards you on a table: Vell's slate, the strap in the clamp at
## Needle & Hem. `_slate` lies on its face; what is drawn there is flat bands of colour.

const TILT := -53.0             # how it leans (room.py, table)

var _slate: Node3D              # on the face of it, x across, y up it, z out


func _lay_slab() -> void:
	_slate = Node3D.new()
	_slate.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(TILT)), rooms.spots.slab[0])
	rooms.add_child(_slate)


func _sheet(c: Color, light: bool, off: float) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.vertex_color_use_as_albedo = true
	m.albedo_color = c
	m.disable_fog = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = int(off * 1000.0)
	if light:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var mi := MeshInstance3D.new()
	mi.material_override = m
	mi.position.z = off
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_slate.add_child(mi)
	return mi


## A flat band along pts, `side` shifts it across itself.
func _ribbon(st: SurfaceTool, pts: PackedVector2Array, half: float, c: Color, side := 0.0, tail := Color(0, 0, 0, 0)) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		if a.distance_squared_to(b) < 1e-10:
			continue
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		var ca := c if tail.a == 0.0 else tail.lerp(c, float(i) / pts.size())
		for q: Array in [[a, -1], [a, 1], [b, 1], [a, -1], [b, 1], [b, -1]]:
			st.set_color(ca)
			var p: Vector2 = q[0] + n * (half * q[1] + side)
			st.add_vertex(Vector3(p.x, p.y, 0))
