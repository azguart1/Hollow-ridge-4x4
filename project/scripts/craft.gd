class_name Craft
extends VehicleSculpt
## Builds cabins, boards, trailers and small things: planks, logs, stone, iron, cloth. Everything ends up in one mesh with one material (shaders/craft.gdshader), so a whole place is one thing to draw.
## The first argument of every shape is a name from LOOK: what it is made of, its colour and how worn it is. `move` is added to all that comes next. Shapes from vehicle_sculpt.gd (box, tube, lathe, slab) work too.

const K_PAINT := 0; const K_WOOD := 1; const K_BARK := 2; const K_STONE := 3; const K_IRON := 4; const K_CLOTH := 5; const K_LAMP := 6; const K_GLASS := 7; const K_END := 8; const K_PLAIN := 9; const K_FLAG := 10
## name: [made of, colour, how worn 0 to 1]. For lamps the last number is how bright they are by day.
static var LOOK := {
	"log": [K_WOOD, Color(0.56, 0.42, 0.28), 0.45], "logdark": [K_WOOD, Color(0.42, 0.31, 0.21), 0.45], "beam": [K_WOOD, Color(0.4, 0.3, 0.21), 0.5], "plank": [K_WOOD, Color(0.6, 0.47, 0.33), 0.4], "grey": [K_WOOD, Color(0.56, 0.52, 0.46), 0.75], "greydark": [K_WOOD, Color(0.41, 0.38, 0.34), 0.8], "fresh": [K_WOOD, Color(0.76, 0.6, 0.4), 0.1], "deck": [K_WOOD, Color(0.5, 0.39, 0.28), 0.5], "sign": [K_WOOD, Color(0.34, 0.235, 0.15), 0.3], "signdark": [K_WOOD, Color(0.24, 0.165, 0.105), 0.15], "shingle": [K_WOOD, Color(0.36, 0.33, 0.28), 0.95],
	"bark": [K_BARK, Color(0.42, 0.33, 0.25), 0.5], "end": [K_END, Color(0.72, 0.62, 0.5), 0.0],
	"stone": [K_STONE, Color(0.55, 0.53, 0.49), 0.55], "stonedark": [K_STONE, Color(0.41, 0.4, 0.38), 0.6], "ore": [K_STONE, Color(0.36, 0.5, 0.43), 0.1], "concrete": [K_STONE, Color(0.66, 0.65, 0.62), 0.2], "soil": [K_STONE, Color(0.36, 0.27, 0.19), 0.2],
	"steel": [K_IRON, Color(0.62, 0.63, 0.64), 0.25], "zinc": [K_IRON, Color(0.66, 0.68, 0.68), 0.55], "iron": [K_IRON, Color(0.2, 0.2, 0.21), 0.55], "rust": [K_IRON, Color(0.4, 0.27, 0.2), 0.95],
	"green_band": [K_PAINT, Color(0.24, 0.55, 0.3), 0.4], "red": [K_PAINT, Color(0.62, 0.15, 0.1), 0.5], "green": [K_PAINT, Color(0.2, 0.33, 0.25), 0.45], "roofgreen": [K_PAINT, Color(0.23, 0.31, 0.26), 0.55], "cream": [K_PAINT, Color(0.84, 0.79, 0.66), 0.45], "white": [K_PAINT, Color(0.86, 0.85, 0.81), 0.45], "yellow": [K_PAINT, Color(0.86, 0.62, 0.14), 0.45], "blue": [K_PAINT, Color(0.2, 0.34, 0.5), 0.5], "orange": [K_PAINT, Color(0.86, 0.42, 0.12), 0.4], "coat": [K_PAINT, Color(0.13, 0.135, 0.14), 0.4],
	"canvas": [K_CLOTH, Color(0.8, 0.73, 0.57), 0.6], "tarp": [K_CLOTH, Color(0.45, 0.55, 0.42), 0.5], "rope": [K_CLOTH, Color(0.72, 0.62, 0.42), 0.3], "wool": [K_CLOTH, Color(0.55, 0.17, 0.13), 0.4], "sack": [K_CLOTH, Color(0.7, 0.62, 0.46), 0.4], "flag": [K_FLAG, Color(0.78, 0.2, 0.12), 0.3],
	"black": [K_PLAIN, Color(0.05, 0.05, 0.052), 0.0], "rubber": [K_PLAIN, Color(0.12, 0.12, 0.123), 0.0], "dark": [K_PLAIN, Color(0.075, 0.07, 0.065), 0.0], "cream_plain": [K_PLAIN, Color(0.93, 0.87, 0.7), 0.0],
	"lid": [K_PAINT, Color(0.93, 0.6, 0.16), 0.55], "pane": [K_PLAIN, Color(0.68, 0.78, 0.8), 0.0], "glass": [K_GLASS, Color(0.2, 0.25, 0.29), 0.0], "window": [K_LAMP, Color(0.95, 0.6, 0.27), 0.0], "lamp": [K_LAMP, Color(1.0, 0.9, 0.7), 0.35], "amber": [K_LAMP, Color(1.0, 0.45, 0.08), 0.4], "beacon": [K_LAMP, Color(1.0, 0.13, 0.07), 0.25], "ember": [K_LAMP, Color(1.0, 0.42, 0.06), 0.9]}
static var _mat: ShaderMaterial
static var _dark := 0.0          # how much night it is
static var _lit := []           # lamps that only burn at night: [weak reference]

static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new(); _mat.shader = load("res://shaders/craft.gdshader")
		for t in ["bark", "stone", "wood"]: _mat.set_shader_parameter(t + "_t", load("res://tex/%s.png" % t))
	return _mat
## Called when the light changes: windows and lamps come on in the evening.
static func night(x: float) -> void:
	x = clampf(x * 1.6 - 0.5, 0.0, 1.0)
	if absf(x - _dark) < 0.01 and x > 0.0 and x < 1.0 or x == _dark: return
	_dark = x; mat().set_shader_parameter("glow", x); _lit = _lit.filter(func(w): return w.get_ref() != null)
	for w in _lit: w.get_ref().visible = x > 0.3
## A lamp that lights things around it, only at night.
static func light(n: Node3D, at: Vector3, far := 9.0, power := 2.2, c := Color(1, 0.78, 0.48)) -> OmniLight3D:
	var l := OmniLight3D.new(); l.position = at; l.omni_range = far; l.light_energy = power; l.light_color = c; l.visible = _dark > 0.3; n.add_child(l); _lit.append(weakref(l)); return l

var buf := Buf.new()
var col := PackedColorArray(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array()
var rnd := RandomNumberGenerator.new()
var land := Callable()      # how high the ground is at x, z. Without it everything stands on `ground`
var ground := 0.0               # below this plus `splash` metres things are dirty. A trailer sets it far down
var splash := 0.55
var vary := 0.1                 # how much pieces of one kind differ
var grain := -1                 # which way the grain runs: 0 x, 1 y, 2 z, -1 along the longest side
static var sharp := false       # for things a map pack may hold hundreds of: boxes without rounded edges, a quarter of the triangles
var _now := "plank"
func _init(seed_ := 1) -> void: rnd.seed = seed_
func _buf(m: String) -> Buf: _now = m; return buf
func _done(o: Buf, from: int) -> void:
	var L: Array = LOOK.get(_now, LOOK.plank); var end := o.v.size(); if end == from: return
	var g := grain
	if g < 0:
		var lo := o.v[from]; var hi := lo
		for i in range(from, end): lo = lo.min(o.v[i]); hi = hi.max(o.v[i])
		g = (hi - lo).max_axis_index()
	var a := (g + 1) % 3; var b := (g + 2) % 3; var off := Vector2(rnd.randf() * 7.0, rnd.randf() * 7.0) if L[0] != K_END and L[0] != K_FLAG else Vector2.ZERO; var shade := 1.0 + rnd.randf_range(-vary, vary); var c: Color = L[1]
	if not L[0] in [K_LAMP, K_FLAG]: c = Color(c.r * shade, c.g * shade, c.b * (shade * 0.7 + 0.3))
	var nb := move.basis.orthonormalized(); var plain := move == Transform3D(); var foot := ground; var what := Vector2(L[0], L[2])
	if land.is_valid(): var m := move * ((o.v[from] + o.v[(from + end) / 2]) * 0.5); foot = land.call(m.x, m.z)
	for i in range(from, end, 3):
		var f := (o.v[i + 2] - o.v[i]).cross(o.v[i + 1] - o.v[i]).abs(); var q := b if f[a] >= f[b] else a; var g2 := g
		if f[g] > f[a] and f[g] > f[b]: q = a; g2 = b      # looking at the end of it
		for k in range(i, i + 3):
			uv.append(Vector2(o.v[k][q], o.v[k][g2]) + off); uv2.append(what)
			if not plain: o.v[k] = move * o.v[k]; o.n[k] = nb * o.n[k]
			c.a = clampf((o.v[k].y - foot) / splash, 0.0, 1.0); col.append(c)
var mate: Craft = null         # a second one that moves along: big shapes in one, small things in the other
func within(t: Transform3D, f: Callable) -> void:
	var was := move; move = move * t
	if mate: mate.move = move
	f.call(); move = was
	if mate: mate.move = was

## A box. bev 0 is the cheap one with sharp edges.
func box(m: String, size: Vector3, at: Vector3, rot := Vector3.ZERO, bev := 0.012) -> void:
	var was := move; move = move * Transform3D(Basis.from_euler(rot), at)
	if bev > 0.0 and not sharp: super.box(m, size, Vector3.ZERO, Vector3.ZERO, bev)
	else:
		var o := _buf(m); var from := o.v.size(); var h := size * 0.5
		for ax in 3:
			for s in [-1.0, 1.0]:
				var n := Vector3.ZERO; n[ax] = s; var c := []
				for k in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]: var p := Vector3.ZERO; p[ax] = s * h[ax]; p[(ax + 1) % 3] = k[0] * h[(ax + 1) % 3]; p[(ax + 2) % 3] = k[1] * h[(ax + 2) % 3]; c.append(p)
				quad(o, c[0], c[1], c[2], c[3], n, n, n, n)
		_done(o, from)
	move = was
## Hand cut: never quite straight, never quite as long as the next one.
func plank(m: String, size: Vector3, at: Vector3, rot := Vector3.ZERO, loose := 1.0) -> void:
	var l := size.max_axis_index(); var s := size; s[l] *= 1.0 - rnd.randf() * 0.025 * loose; var r := rot; r[(l + 1) % 3] += rnd.randf_range(-0.012, 0.012) * loose; r[(l + 2) % 3] += rnd.randf_range(-0.008, 0.008) * loose
	box(m, s, at, r, minf(0.008, s[s.min_axis_index()] * 0.3))
static func toward(a: Vector3, b: Vector3) -> Transform3D:      # y runs from a to b, seen from its middle
	var y := (b - a).normalized(); var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized(); return Transform3D(Basis(x, y, x.cross(y)), (a + b) * 0.5)
## A squared timber from a to b, w wide and t thick.
func beam(m: String, a: Vector3, b: Vector3, w: float, t: float, bev := 0.01) -> void: within(toward(a, b), func(): box(m, Vector3(w, a.distance_to(b), t), Vector3.ZERO, Vector3.ZERO, bev))
## Something round from a to b. `ends` is what its cut ends are made of.
func rod(m: String, a: Vector3, b: Vector3, r: float, seg := 8, r2 := -1.0, ends := "") -> void:
	var h := a.distance_to(b) * 0.5; if r2 < 0.0: r2 = r
	within(toward(a, b), func():
		if ends == "": lathe(m, [Vector2(0, -h), Vector2(r, -h), Vector2(r2, h), Vector2(0, h)], Vector3.ZERO, Vector3.UP, seg); return
		lathe(m, [Vector2(r, -h), Vector2(r2, h)], Vector3.ZERO, Vector3.UP, seg)
		for s in [-1.0, 1.0]: _disc(ends, Vector3(0, s * h, 0), s, r if s < 0.0 else r2, seg))
func _disc(m: String, at: Vector3, s: float, r: float, seg: int) -> void:
	var o := _buf(m); var from := o.v.size(); var n := Vector3(0, s, 0)
	for k in seg: var a := TAU * k / seg; var b := TAU * (k + 1) / seg; tri(o, at, at + Vector3(cos(a), 0, sin(a)) * r, at + Vector3(cos(b), 0, sin(b)) * r, n, n, n)
	_done(o, from)
	if LOOK[m][0] == K_END: for k in range(from, o.v.size(), 3): var a := TAU * (k - from) / 3.0 / seg; var b := a + TAU / seg; uv[k] = Vector2(0.5, 0.5); uv[k + 1] = Vector2(cos(a), sin(a)) * 0.43 + uv[k]; uv[k + 2] = Vector2(cos(b), sin(b)) * 0.43 + uv[k]
## A log with a cut face at both ends.
func trunk(m: String, a: Vector3, b: Vector3, r: float, seg := 9, thin := 0.92) -> void: rod(m, a, b, r, seg, r * thin, "end")
## A stone nobody cut.
func rock(m: String, at: Vector3, size: Vector3, turn := -1.0) -> void:
	var o := _buf(m); var from := o.v.size(); var p := []; var rows := 4; var seg := 7
	for i in rows + 1:
		var a := PI * i / rows; var ring := []
		for k in seg: var t := TAU * (k + 0.5 * (i % 2)) / seg; var q := rnd.randf_range(0.82, 1.1) if i > 0 and i < rows else 1.0; ring.append(Vector3(sin(a) * cos(t) * q, cos(a) * (0.9 if i == 0 else 1.0), sin(a) * sin(t) * q) * size * 0.5)
		p.append(ring)
	for i in rows:
		for k in seg:
			var j := (k + 1) % seg; var c := [p[i][k], p[i][j], p[i + 1][j], p[i + 1][k]]
			for t in ([[0, 1, 2], [0, 2, 3]] if i > 0 and i < rows - 1 else [[0, 2, 3]] if i == 0 else [[0, 1, 2]]):
				var n: Vector3 = (c[t[1]] - c[t[0]]).cross(c[t[2]] - c[t[0]]).normalized(); if n.dot(c[t[0]] + c[t[1]] + c[t[2]]) < 0.0: n = -n
				tri(o, c[t[0]], c[t[1]], c[t[2]], n, n, n)
	var was := move; move = move * Transform3D(Basis(Vector3.UP, rnd.randf() * TAU if turn < 0.0 else turn), at); _done(o, from); move = was
## A sheet that bends: at(u, v) gives the place for u and v from 0 to 1. Seen from both sides.
func sheet(m: String, nu: int, nv: int, at: Callable, thick := 0.015) -> void:
	var o := _buf(m); var from := o.v.size(); var p := []; var nn := []
	for i in nu + 1:
		var row := []; for j in nv + 1: row.append(at.call(i / float(nu), j / float(nv)))
		p.append(row)
	for i in nu + 1:
		var row := []
		for j in nv + 1: row.append((p[mini(i + 1, nu)][j] - p[maxi(i - 1, 0)][j]).cross(p[i][mini(j + 1, nv)] - p[i][maxi(j - 1, 0)]).normalized())
		nn.append(row)
	for i in nu:
		for j in nv:
			for s in [0.5, -0.5]:
				var q := []; var w := []
				for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]: var n: Vector3 = nn[c[0]][c[1]] * (1.0 if s > 0.0 else -1.0); q.append(p[c[0]][c[1]] + n * thick * 0.5); w.append(n)
				quad(o, q[0], q[1], q[2], q[3], w[0], w[1], w[2], w[3])
	var keep := grain; _done(o, from); grain = keep
	if LOOK[m][0] == K_FLAG:      # the wind needs to know how far from the pole
		var k := from
		for i in nu: for j in nv: for s in 2: for t in 6: uv[k] = Vector2(absf(o.v[k].x - (move * (p[0][0] as Vector3)).x), o.v[k].y); k += 1
## Waved iron or straight boards on a slope: from a (low corner) along `wide` and up `high`.
func waves(m: String, a: Vector3, wide: Vector3, high: Vector3, step := 0.13, deep := 0.018) -> void:
	var n := maxi(2, roundi(wide.length() / step)) * 2; var up := wide.cross(high).normalized() * deep; grain = high.abs().max_axis_index(); sheet(m, n, 1, func(u: float, v: float) -> Vector3: return a + wide * u + high * v + up * (1.0 if roundi(u * n) % 2 == 0 else -1.0), 0.008); grain = -1
func ring(m: String, at: Vector3, axis: Vector3, r: float, thick: float, seg := 20, side := 6) -> void:
	var x := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized(); var y := axis.normalized().cross(x); var p := []; for k in seg: var t := TAU * k / seg; p.append(at + (x * cos(t) + y * sin(t)) * r)
	tube(m, p, thick, side, true)

func tris() -> int: return buf.v.size() / 3
## All of it as one thing to draw. `far` metres away it disappears, 0 is never.
func put(n: Node3D, far := 0.0, shadow := true) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = solid(); if far > 0.0: i.visibility_range_end = far
	if not shadow: i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.add_child(i); return i
func solid() -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = buf.v; a[Mesh.ARRAY_NORMAL] = buf.n; a[Mesh.ARRAY_COLOR] = col; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; var out := ArrayMesh.new(); out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(0, mat()); return out
## A skin over rings along z: [[z, middle x, middle y, half width, half height], ...]. square 0 is round, 1 is nearly a box.
func loft(m: String, rings: Array, seg := 14, square := 0.45, caps := true) -> void:
	var o := _buf(m); var from := o.v.size(); var p := []; var e := lerpf(1.0, 0.35, square)
	for r in rings:
		var row := []
		for k in seg: var a := TAU * (k + 0.5) / seg; var c := cos(a); var s := sin(a); row.append(Vector3(r[1] + signf(c) * pow(absf(c), e) * r[3], r[2] + signf(s) * pow(absf(s), e) * r[4], r[0]))
		p.append(row)
	var N := func(i: int, k: int) -> Vector3: var a: Vector3 = p[mini(i + 1, p.size() - 1)][k] - p[maxi(i - 1, 0)][k]; var b: Vector3 = p[i][(k + 1) % seg] - p[i][(k + seg - 1) % seg]; var n := b.cross(a).normalized(); var out: Vector3 = p[i][k] - Vector3(rings[i][1], rings[i][2], p[i][k].z); return n if n.dot(out) >= 0.0 else -n
	for i in p.size() - 1:
		for k in seg: var j := (k + 1) % seg; quad(o, p[i][k], p[i][j], p[i + 1][j], p[i + 1][k], N.call(i, k), N.call(i, j), N.call(i + 1, j), N.call(i + 1, k))
	if caps:
		for q in [[0, -1.0], [p.size() - 1, 1.0]]:
			var r: Array = rings[q[0]]; var n := Vector3(0, 0, q[1])
			for k in seg: tri(o, Vector3(r[1], r[2], r[0]), p[q[0]][k], p[q[0]][(k + 1) % seg], n, n, n)
	grain = 2; _done(o, from); grain = -1
## A block of stone with uneven faces. thin is how much narrower its top is.
func rough(m: String, size: Vector3, at: Vector3, rot := Vector3.ZERO, cuts := Vector3i(2, 4, 1), bumpy := 0.06, thin := 0.0) -> void:
	var o := _buf(m); var from := o.v.size(); var seen := {}; var h := size * 0.5
	var pt := func(q: Vector3i) -> Vector3:
		if not seen.has(q):
			var u := Vector3(q) / Vector3(cuts) * 2.0 - Vector3.ONE; var corner := absf(u.x) + absf(u.y) + absf(u.z); var in_ := 0.93 if corner > 2.4 else 1.0; var w := 1.0 - thin * (u.y * 0.5 + 0.5)
			seen[q] = u * h * Vector3(w * in_, in_, w * in_) + Vector3(rnd.randf_range(-1, 1), rnd.randf_range(-1, 1), rnd.randf_range(-1, 1)) * bumpy * minf(size.x, minf(size.y, size.z)) * 2.0
		return seen[q]
	for ax in 3:
		var u := (ax + 1) % 3; var w := (ax + 2) % 3
		for s in 2:
			for i in cuts[u]:
				for j in cuts[w]:
					var c := []
					for k in [[0, 0], [1, 0], [1, 1], [0, 1]]: var q := Vector3i.ZERO; q[ax] = s * cuts[ax]; q[u] = i + k[0]; q[w] = j + k[1]; c.append(pt.call(q))
					for t in ([[0, 1, 2], [0, 2, 3]] if (i + j) % 2 == 0 else [[0, 1, 3], [1, 2, 3]]):
						var n: Vector3 = (c[t[1]] - c[t[0]]).cross(c[t[2]] - c[t[0]]).normalized(); if n[ax] * (s * 2 - 1) < 0.0: n = -n
						tri(o, c[t[0]], c[t[1]], c[t[2]], n, n, n)
	var was := move; move = move * Transform3D(Basis.from_euler(rot), at); _done(o, from); move = was
## A wheel with spokes, standing on edge: `axis` is its axle.
func spokes(m: String, at: Vector3, axis: Vector3, r: float, n := 10, gone := []) -> void:
	within(Transform3D(toward(Vector3.ZERO, axis).basis, at), func():
		var q := 14 if sharp else 24; ring(m, Vector3.ZERO, Vector3.UP, r, 0.045, q, 5); ring("rust", Vector3.ZERO, Vector3.UP, r + 0.04, 0.018, q, 4); rod(m, Vector3(0, -0.11, 0), Vector3(0, 0.11, 0), 0.085, 10); rod("rust", Vector3(0, -0.125, 0), Vector3(0, 0.125, 0), 0.035, 8)
		for k in n: if not k in gone: var a := TAU * k / n; rod(m, Vector3(cos(a), 0, sin(a)) * 0.05, Vector3(cos(a), 0, sin(a)) * r, 0.022, 5))
