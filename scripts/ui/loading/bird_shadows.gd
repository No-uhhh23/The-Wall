extends MultiMeshInstance2D
const PaceJobs := preload("res://scripts/ui/loading/load_pace.gd")   # jobs that say themselves when done
## Birds for the loading vignettes, seen as shadows against the sky.
## Every bird is a small jointed body in 3D (shoulder, wrist, spread wing-tip
## feathers, neck, tail), flattened to a silhouette, so it reads right from any
## side and at any moment of the wingbeat.
## Cheap: the wingbeat is worked out once, on a worker thread, into a small
## texture of joint positions. After that the graphics card poses, turns and
## soft-edges the birds, all in one draw. Each frame: begin(), add() each, flush().
## Kept free of class_name on purpose: preload it.

## Lengths are in half wingspans. `spine` = (along the body, radius), nose to tail;
## `chord` = wing depth at the shoulder, wrist and hand.
const CRANE := {
	"spine": [Vector2(0.86, 0.006), Vector2(0.75, 0.017), Vector2(0.70, 0.032), Vector2(0.65, 0.026), Vector2(0.48, 0.020),
			Vector2(0.32, 0.030), Vector2(0.17, 0.082), Vector2(0.0, 0.098), Vector2(-0.16, 0.074), Vector2(-0.30, 0.034),
			Vector2(-0.44, 0.013), Vector2(-0.72, 0.010), Vector2(-0.80, 0.004)],
	"chord": Vector3(0.31, 0.33, 0.27), "tail": Vector3(0.20, 0.40, 0.09), "fingers": 5, "finger": 0.23, "rest": 0.06,
}
const VULTURE := {
	"spine": [Vector2(0.40, 0.006), Vector2(0.35, 0.028), Vector2(0.29, 0.040), Vector2(0.22, 0.050), Vector2(0.12, 0.092),
			Vector2(-0.02, 0.104), Vector2(-0.18, 0.074), Vector2(-0.32, 0.030)],
	"chord": Vector3(0.37, 0.42, 0.35), "tail": Vector3(0.20, 0.50, 0.14), "fingers": 6, "finger": 0.25, "rest": 0.20,
}

const STATIONS := 8       # along each wing, up to where the finger feathers start
const HAND := 0.76        # that point, along the span
const BEATS := 32         # poses in one wingbeat; row BEATS is the glide
const MOST := 96          # birds at once

enum { NEAR, FAR, ROUND, CHEST }   # how the shader treats a point

const CODE := """
shader_type canvas_item;
render_mode unshaded;
// Points of one bird by number; each belongs to a closed ring (a strip there and back).
uniform sampler2D poses : filter_nearest, repeat_disable;
uniform float tilt = 0.45;   // how far up we look (radians)
uniform float edge = 1.1;    // soft rim, pixels
uniform vec3 ink = vec3(0.1);
uniform vec3 sky = vec3(0.7);

vec2 flat_(vec3 v) {
	return vec2(v.x, v.z * sin(tilt) - v.y * cos(tilt));
}
vec4 joint(int id, float beat, float power) {
	float row = fract(beat / TAU) * 32.0;
	int r = int(row) % 32;
	vec4 a = texelFetch(poses, ivec2(id, r), 0);
	vec4 b = texelFetch(poses, ivec2(id, (r + 1) % 32), 0);
	return mix(texelFetch(poses, ivec2(id, 32), 0), mix(a, b, fract(row)), power);
}
vec2 place(vec4 j, int kind, vec2 f, vec2 s, vec2 u, float far, float span) {
	if (kind == 2) {   // round: just as thick from any side
		vec2 n = length(f) > 0.01 ? normalize(vec2(-f.y, f.x)) : vec2(1.0, 0.0);
		return f * j.z + n * j.x * span;
	}
	if (kind == 3) {
		return f * j.z + j.xy * span;
	}
	return s * j.x * (kind == 1 ? far : -far) + u * j.y + f * j.z;
}
void vertex() {
	int id = int(VERTEX.x + 0.5);
	int what = int(VERTEX.y + 0.5);
	int kind = what % 4;
	int start = int(UV.x + 0.5);
	int n = int(UV.y + 0.5);
	float beat = INSTANCE_CUSTOM.x;
	float power = INSTANCE_CUSTOM.y;
	float yaw = INSTANCE_CUSTOM.z;
	float pitch = INSTANCE_CUSTOM.w;
	float bank = COLOR.r;
	float haze = COLOR.g;
	float span = COLOR.b;
	float alpha = COLOR.a;
	vec3 fwd = vec3(cos(yaw) * cos(pitch), sin(pitch), sin(yaw) * cos(pitch));
	vec3 side = vec3(-sin(yaw), 0.0, cos(yaw));
	vec3 up = cross(side, fwd);
	up *= up.y < 0.0 ? -1.0 : 1.0;
	vec3 lean = side * cos(bank) - up * sin(bank);
	up = up * cos(bank) + side * sin(bank);
	float far = lean.z > 0.0 ? 1.0 : -1.0;
	vec2 f = flat_(fwd) * span;
	vec2 s = flat_(lean) * span;
	vec2 u = flat_(up) * span;
	int i = id - start;
	vec4 j = joint(id, beat, power);
	vec2 p = place(j, kind, f, s, u, far, span);
	if (what >= 4) {
		vec2 before = place(joint(start + (i + n - 1) % n, beat, power), kind, f, s, u, far, span);
		vec2 after = place(joint(start + (i + 1) % n, beat, power), kind, f, s, u, far, span);
		vec2 over = place(joint(start + n - 1 - i, beat, power), kind, f, s, u, far, span);
		vec2 d = after - before;
		d = length(d) > 0.0001 ? normalize(d) : vec2(1.0, 0.0);
		vec2 o = vec2(d.y, -d.x);
		p += o * (dot(o, p - over) < 0.0 ? -edge : edge);
		alpha = 0.0;
	}
	VERTEX = p;
	COLOR = vec4(mix(ink, sky, clamp(haze + j.w + (kind == 1 ? 0.10 : 0.0), 0.0, 1.0)), alpha);
}
void fragment() {
}
"""

static var _made := {}    # kind -> [mesh, poses], kept for the next loading screen
static var _shader: Shader

var tilt := 0.45

var _n := 0
var _ready_to_draw := false
var _job := -1
# while working out poses
var _bytes := PackedByteArray()
var _pts := PackedColorArray()
var _rings: Array = []    # [first point, how many, spine or chest or wing]


func _init(kind: Dictionary, look_up := 0.45) -> void:
	tilt = look_up
	if _shader == null:   # one shader for every flock: compiled once (and warmed on the title)
		_shader = Shader.new()
		_shader.code = CODE
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("tilt", tilt)
	material = m
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.visible_instance_count = 0
	# the mesh holds point numbers, not places: its own bounds mean nothing
	RenderingServer.canvas_item_set_custom_rect(get_canvas_item(), true, Rect2(-1e5, -1e5, 2e5, 2e5))
	_make(kind)


func _make(kind: Dictionary) -> void:
	if not _made.has(kind):
		_job = PaceJobs.add_task(_work_out.bind(kind))
		while not PaceJobs.task_done(_job):
			await (Engine.get_main_loop() as SceneTree).process_frame
		PaceJobs.task_wait(_job)
		_job = -1
		var w := _pts.size()
		var img := Image.create_from_data(w, BEATS + 1, false, Image.FORMAT_RGBAF, _bytes)
		_made[kind] = [_mesh(), ImageTexture.create_from_image(img)]
	multimesh.mesh = _made[kind][0]
	multimesh.instance_count = MOST       # after the mesh: birds without one are an error every frame they change
	(material as ShaderMaterial).set_shader_parameter("poses", _made[kind][1])
	_ready_to_draw = true


func _notification(what: int) -> void:
	# never let the worker outlive the birds it is working for
	if what == NOTIFICATION_PREDELETE and _job != -1:
		PaceJobs.task_wait(_job)


func begin(ink: Color, sky: Color) -> void:
	_n = 0
	(material as ShaderMaterial).set_shader_parameter("ink", Vector3(ink.r, ink.g, ink.b))
	(material as ShaderMaterial).set_shader_parameter("sky", Vector3(sky.r, sky.g, sky.b))


func flush() -> void:
	multimesh.visible_instance_count = _n if _ready_to_draw else 0


## Where a point (x right, y up, z away from us) lands on screen.
func flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z * sin(tilt) - v.y * cos(tilt))


## One bird. `span`: half wingspan in pixels. `yaw`: heading, 0 = to the right,
## PI/2 = away from us. `bank` > 0 leans toward its left-hand circle.
## `beat`: wingbeat phase, `power`: 0 gliding .. 1 full strokes.
## `haze`: 0 = all ink, 1 = lost in the sky.
func add(at: Vector2, span: float, yaw: float, pitch: float, bank: float,
		beat: float, power: float, haze := 0.0, alpha := 1.0) -> void:
	if _n >= MOST or not _ready_to_draw:
		return
	# the body rides up on the downstroke and sinks on the upstroke
	at.y += cos(beat) * 0.05 * power * span
	multimesh.set_instance_transform_2d(_n, Transform2D(0.0, at))
	multimesh.set_instance_custom_data(_n, Color(fposmod(beat, TAU), power, wrapf(yaw, -PI, PI), pitch))
	multimesh.set_instance_color(_n, Color(bank, haze, span, alpha))
	_n += 1


# --- working out the poses (worker thread, once per kind) -------------------

func _work_out(kind: Dictionary) -> void:
	_bytes.clear()
	for r in BEATS + 1:
		_pts = PackedColorArray()
		_rings.clear()
		_wing(kind, r * TAU / BEATS, 1.0 if r < BEATS else 0.0)
		_tail(kind.tail)
		_spine(kind.spine)
		_bytes.append_array(_pts.to_byte_array())


## Far wing, tail, body, near wing: that order is the overlap.
func _mesh() -> ArrayMesh:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var order: Array = []
	for pass_kind in [FAR, -1, NEAR]:
		for r in _rings:
			if pass_kind == -1 and (r[2] != NEAR or r[3]):
				order.append([r[0], r[1], r[2]])
			elif pass_kind != -1 and r[2] == NEAR and not r[3]:
				order.append([r[0], r[1], pass_kind])
	for r in order:
		var base := v.size()
		var m: int = r[1]
		for rim in 2:
			for i in m:
				v.append(Vector2(r[0] + i, r[2] + rim * 4))
				uv.append(Vector2(r[0], m))
		for i in m / 2 - 1:
			var j := m - 1 - i
			idx.append_array([base + i, base + i + 1, base + j, base + i + 1, base + j - 1, base + j])
		for i in m:
			var i2 := (i + 1) % m
			idx.append_array([base + i, base + i2, base + m + i, base + i2, base + m + i2, base + m + i])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return mesh


func _wing(kind: Dictionary, beat: float, power: float) -> void:
	# the shoulder leads, the hand follows late: it trails low on the way up
	# (wrist folded, tip swept back) and bends up on the way down
	var shoulder: float = kind.rest * (1.0 - 0.5 * power) + power * (0.08 + 0.62 * sin(beat))
	var hand := power * 0.62 * sin(beat - 0.95) - 0.06
	var fold := power * maxf(cos(beat), 0.0)
	var twist := power * cos(beat) * -0.16
	var chord: Vector3 = kind.chord
	var ds := HAND / STATIONS
	var l := 0.03
	var h := 0.03
	var f := 0.13
	var lead := PackedVector3Array()
	var trail := PackedVector3Array()
	var ang := shoulder
	var sweep := 0.0
	var c := chord.x
	for i in STATIONS + 1:
		var s := float(i) / STATIONS
		var outer := smoothstep(0.35, 0.75, s)
		ang = shoulder + hand * outer
		sweep = lerpf(0.20 + 0.35 * fold, -0.16 - 0.75 * fold, outer)
		if i > 0:
			l += ds * cos(ang) * cos(sweep)
			h += ds * sin(ang) * cos(sweep)
			f += ds * sin(sweep)
		c = lerpf(chord.x, chord.y, smoothstep(0.0, 0.5, s)) if s < 0.5 else lerpf(chord.y, chord.z, smoothstep(0.5, 1.0, s))
		var ragged := 0.016 * (1.0 if i % 2 == 0 else -1.0)   # feather ends, not a ruled line
		lead.append(Vector3(l, h, f))
		trail.append(Vector3(l, h + twist * c, f - c - ragged))
	_ribbon(lead, trail, 0.0, 0.30)
	# the spread primaries
	var n: int = kind.fingers
	for k in n:
		var q := float(k) / (n - 1)
		var a := sweep + lerpf(0.10, -0.80, q) * (1.0 - 0.35 * fold)
		var ln: float = kind.finger * (0.55 + 0.70 * sin(PI * (0.17 + q * 0.62))) * (1.0 - 0.42 * q)
		var bf := f - c * lerpf(0.06, 0.88, q)
		var bh := h + twist * c * q
		var w := c / n * 0.80
		# the feathers bow upward under the bird's weight
		var curl := ang + 0.20 * (1.0 - fold)
		var d := Vector3(cos(a) * cos(ang), cos(a) * sin(ang), sin(a))
		var e := Vector3(cos(a) * cos(curl + 0.15), cos(a) * sin(curl + 0.15), sin(a))
		var p0 := Vector3(l, bh, bf) - d * 0.09
		var p1 := p0 + d * (0.09 + ln * 0.55)
		var p2 := p1 + e * ln * 0.45
		var across := Vector3(-sin(a), 0.0, cos(a)) * w
		var fa := PackedVector3Array()
		var fb := PackedVector3Array()
		for j in 3:
			var m: Vector3 = [p0, p1, p2][j]
			var o: Vector3 = across * [1.0, 0.80, 0.26][j]
			fa.append(Vector3(m.x + o.x, m.y, m.z + o.z))
			fb.append(Vector3(m.x - o.x, m.y, m.z - o.z))
		_ribbon(fa, fb, 0.0, 0.15)


## A fan of tail feathers. t = (where it starts, where it ends, half its width), backwards.
func _tail(t: Vector3) -> void:
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	for i in 5:
		var x := lerpf(-1.0, 1.0, i / 4.0)
		a.append(Vector3(x * t.z * 0.35, 0.0, -t.x))
		b.append(Vector3(x * t.z, 0.0, -t.y + 0.05 * x * x))
	_ribbon(a, b, 0.0, 0.25, NEAR, true)


## Head, neck, body (and a crane's trailing legs).
func _spine(line: Array) -> void:
	var a := PackedVector3Array()
	var b := PackedVector3Array()
	var widest := Vector2.ZERO
	for v: Vector2 in line:
		a.append(Vector3(v.y, 0.0, v.x))
		b.append(Vector3(-v.y, 0.0, v.x))
		if v.y > widest.y:
			widest = v
	_ribbon(a, b, 0.0, 0.0, ROUND)
	# seen end on, that strip closes up: the chest is still round
	a = PackedVector3Array()
	b = PackedVector3Array()
	for i in 6:
		var g := PI * (i + 0.5) / 6.0
		a.append(Vector3(cos(g) * widest.y, sin(g) * widest.y, widest.x))
		b.append(Vector3(cos(g) * widest.y, -sin(g) * widest.y, widest.x))
	_ribbon(a, b, 0.0, 0.0, CHEST)


## A strip between two lines of points, kept as a ring: along `a`, back along `b`.
## Points are (out along the wing, up, forward); ta, tb = how much sky seeps through.
func _ribbon(a: PackedVector3Array, b: PackedVector3Array, ta: float, tb: float, what := NEAR, single := false) -> void:
	_rings.append([_pts.size(), a.size() * 2, what, single])
	for p in a:
		_pts.append(Color(p.x, p.y, p.z, ta))
	for i in range(b.size() - 1, -1, -1):
		_pts.append(Color(b[i].x, b[i].y, b[i].z, tb))
