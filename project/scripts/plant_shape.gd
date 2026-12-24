class_name PlantShape
extends RefCounted
## Tools to build one tree or bush out of few triangles: trunks, puffs of leaves, skirts of needles, blades. Colours are written the way they look on a screen.
## `lod` 1 makes the same plant cheap, for far away: thinner trunks with three sides, simpler puffs, and what is marked small is left out.

var lod := 0
var r := RandomNumberGenerator.new()
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _a := 0.9                    # for tree.gdshader: 1 is a leaf that may turn yellow in autumn, 0.9 a leaf that keeps the colour of its design, 0 is wood

func _init(seed_ := 1, lod_ := 0) -> void: r.seed = seed_ * 7919 + 13; lod = lod_
static func hue(h: String) -> Color:      # a little greyer and never quite black, so that it sits with the ground and the trucks
	var c := Color(h).srgb_to_linear(); var l := c.get_luminance(); c = c.lerp(Color(l, l, l), 0.2); return Color(c.r * 0.93 + 0.022, c.g * 0.93 + 0.022, c.b * 0.93 + 0.022)
static func at(turn: float, far: float, y: float) -> Vector3: return Vector3(cos(turn) * far, y, sin(turn) * far)
func tris() -> int: return _v.size() / 3
func near(a: float, b: float) -> float: return r.randf_range(a, b)
func about(c: Color, by := 0.1) -> Color: var k := 1.0 + r.randf_range(-by, by); return Color(c.r * k, c.g * k, c.b * k)

## One triangle, turned so that its front looks the way of its normals.
func tri(a: Vector3, b: Vector3, d: Vector3, na: Vector3, nb: Vector3, nd: Vector3, ca: Color, cb: Color, cd: Color) -> void:
	if (d - a).cross(b - a).dot(na + nb + nd) < 0.0: var t := b; b = d; d = t; t = nb; nb = nd; nd = t; var q := cb; cb = cd; cd = q
	_v.append_array([a, b, d]); _n.append_array([na.normalized(), nb.normalized(), nd.normalized()]); _c.append_array([Color(ca, _a), Color(cb, _a), Color(cd, _a)])
func flat(a: Vector3, b: Vector3, d: Vector3, out: Vector3, ca: Color, cb: Color, cd: Color) -> void:
	var k := (d - a).cross(b - a).normalized(); if k.dot(out) < 0.0: k = -k
	tri(a, b, d, k, k, k, ca, cb, cd)

## A trunk or limb through points (x, y, z, thickness). A thickness of 0 is a sharp end. `ribs` pushes every second corner in, for cactus and swamp feet.
func trunk(pts: Array, low: Color, high: Color, sides := 6, ribs := 0.0, cap := false) -> void:
	_a = 0.0; _trunk(pts, low, high, sides, ribs, cap); _a = 0.9
func _trunk(pts: Array, low: Color, high: Color, sides: int, ribs: float, cap: bool) -> void:
	if lod == 1:
		sides = 3
		if ribs > 0.0: sides = 4
		ribs = 0.0
		if pts[0].w < 0.32:      # a branch becomes one long spike
			var e: Vector4 = pts[-1]; if e.w < 0.12: e.w = 0.0
			pts = [pts[0], e]
		elif pts.size() > 3: pts = [pts[0], pts[pts.size() / 2], pts[-1]]
	var rings := []; var ax := Vector3.RIGHT
	for i in pts.size():
		var p := Vector3(pts[i].x, pts[i].y, pts[i].z); var a: Vector4 = pts[maxi(i - 1, 0)]; var b: Vector4 = pts[mini(i + 1, pts.size() - 1)]
		var d := Vector3(b.x - a.x, b.y - a.y, b.z - a.z).normalized(); ax = (ax - d * ax.dot(d)).normalized() if absf(ax.dot(d)) < 0.98 else d.cross(Vector3.FORWARD).normalized(); var az := d.cross(ax); var ring := []
		for k in sides: var t := TAU * k / sides; ring.append(p + (ax * cos(t) + az * sin(t)) * pts[i].w * (1.0 - (ribs if k % 2 else 0.0)))
		rings.append([p, ring, low.lerp(high, float(i) / (pts.size() - 1)), pts[i].w])
	for i in rings.size() - 1:
		var A: Array = rings[i]; var B: Array = rings[i + 1]
		for k in sides:
			var q := (k + 1) % sides; var ca: Color = A[2]; var cb: Color = B[2]; var na: Vector3 = A[1][k] - A[0]; var nb: Vector3 = A[1][q] - A[0]; var s := 0.8 if ribs > 0.0 and k % 2 else 1.0
			if ribs == 0.0 and k % 2 and lod == 0: s = 0.88      # bark is never one even colour
			ca = Color(ca.r * s, ca.g * s, ca.b * s); cb = Color(cb.r * s, cb.g * s, cb.b * s)
			if B[3] <= 0.001: tri(A[1][k], A[1][q], B[0], na, nb, na + nb, ca, ca, cb); continue
			tri(A[1][k], A[1][q], B[1][q], na, nb, nb, ca, ca, cb); tri(A[1][k], B[1][q], B[1][k], na, nb, na, ca, cb, cb)
	if cap: lid(rings[-1][1], rings[-1][0], high.lightened(0.25))
func lid(ring: Array, mid: Vector3, c: Color) -> void:
	for k in ring.size(): var a: Vector3 = ring[k]; var b: Vector3 = ring[(k + 1) % ring.size()]; tri(mid, a, b, Vector3.UP, Vector3.UP, Vector3.UP, c, c.darkened(0.15), c.darkened(0.15))
func limb(a: Vector3, b: Vector3, ra: float, rb: float, c: Color, sides := 4, small := false) -> void:
	if small and lod == 1: return
	trunk([Vector4(a.x, a.y, a.z, ra), Vector4(b.x, b.y, b.z, rb)], c, c, sides)

## A clump of leaves: a rough ball, light on top and dark below, with a flatter belly. seg * 4 triangles.
func puff(p: Vector3, s: Vector3, c: Color, seg := 7, small := false) -> void:
	if lod == 1:
		if small: return
		seg = 4
	var top := c.lightened(0.2); var low := c.darkened(0.34); var turn := near(0, TAU); var rows := [[0.52, 0.76, 0.9], [-0.18, 1.0, -0.15]] if lod == 0 else [[0.05, 1.0, 0.0]]; var ring := []
	for i in rows.size():
		var o := []
		for k in seg:
			var a := turn + TAU * (k + 0.5 * i) / seg; var w := near(0.86, 1.1); var y: float = rows[i][0] + near(-0.1, 0.1)
			if lod == 0: w *= 1.14 if k % 2 == i else 0.84; y -= 0.2 if k % 2 == i else -0.1      # every second corner sticks out and droops, like a spray of leaves
			o.append(Vector3(cos(a) * rows[i][1] * w, y, sin(a) * rows[i][1] * w))
		ring.append(o)
	var up := Vector3(near(-0.2, 0.2), near(0.92, 1.08), near(-0.2, 0.2)); var down := Vector3(near(-0.15, 0.15), -0.62, near(-0.15, 0.15))
	for k in seg:
		var q := (k + 1) % seg; _leaf(p, s, up, ring[0][k], ring[0][q], top, low); _leaf(p, s, down, ring[-1][k], ring[-1][q], top, low)
		if ring.size() == 2: _leaf(p, s, ring[0][k], ring[0][q], ring[1][k], top, low); _leaf(p, s, ring[0][q], ring[1][k], ring[1][q], top, low)
func _leaf(p: Vector3, s: Vector3, a: Vector3, b: Vector3, d: Vector3, top: Color, low: Color) -> void:
	var f := (b - a).cross(d - a).normalized(); if f.dot(a + b + d) < 0.0: f = -f
	var j := r.randf_range(0.9, 1.1); var o := []
	for q in [a, b, d]: var c := low.lerp(top, smoothstep(-0.6, 0.95, q.y)); o.append(Color(c.r * j, c.g * j, c.b * j))
	tri(p + a * s, p + b * s, p + d * s, f.lerp(a.normalized(), 0.45) / s, f.lerp(b.normalized(), 0.45) / s, f.lerp(d.normalized(), 0.45) / s, o[0], o[1], o[2])

## A clump where every leaf shows: a dark core with n leaves of two triangles on it. `rise` turns them up, 0 leaves them pointing out.
func shag(p: Vector3, s: Vector3, n: int, long: float, wide: float, rise: float, low: Color, high: Color) -> void:
	if lod == 1: n = int(n * 0.3); long *= 1.5; wide *= 1.7
	var was := lod; lod = 1; puff(p, s * 0.8, low.darkened(0.05)); lod = was
	for k in n:
		var y := lerpf(-0.3, 0.98, (k + 0.5) / n); var t := k * 2.39996 + near(-0.25, 0.25); var q := at(t, sqrt(maxf(0.0, 1.0 - y * y)), y); var a := p + q * s * near(0.76, 0.92)
		var d := (q * 0.45 + Vector3.UP * (rise - 0.35) + at(near(0, TAU), 0.42, 0)).normalized(); var e := a + d * long * near(0.8, 1.2); var side := d.cross(q + Vector3(0.01, 0.2, 0.02)).normalized() * wide * 0.5; var m := a.lerp(e, 0.45) + q * wide * 0.12; var u := q + Vector3.UP * 0.5; var c := about(low.lerp(high, smoothstep(-0.5, 0.9, y)), 0.14)
		tri(a, m + side, m - side, u, u + side, u - side, c.darkened(0.25), c, c); tri(m + side, m - side, e, u + side, u - side, u, c, c, c.lightened(0.18))

## A skirt of needles around a trunk: a cone with a ragged rim that hangs down. n * 2 triangles.
func skirt(mid: Vector3, top: float, rim: float, far: float, n: int, inside: Color, tips: Color, hang := 0.35, jag := 0.3) -> void:
	if lod == 1: n = 5; jag = 0.12; hang *= 0.5; top += (top - rim) * 0.7      # few skirts have to close the gaps
	var turn := near(0, TAU); var apex := Vector3(mid.x, top, mid.z); var out := []; var dent := []
	for k in n:
		var w := far * near(0.86, 1.12); out.append(mid + at(turn + TAU * k / n, w, rim - hang * near(0.6, 1.3))); dent.append(mid + at(turn + TAU * (k + 0.5) / n, far * (1.0 - jag), rim + far * jag * 0.35))
	for k in n:
		var q := (k + 1) % n; var tip := about(tips, 0.1); var mixd := inside.lerp(tips, 0.45)
		for e in [[out[k], dent[k]], [out[q], dent[k]]]:
			var na: Vector3 = (e[0] - mid) * Vector3(1, 0, 1); var nb: Vector3 = (e[1] - mid) * Vector3(1, 0, 1)
			tri(apex, e[0], e[1], (na + nb).normalized() + Vector3.UP * 0.6, na.normalized() + Vector3.UP * 0.75, nb.normalized() + Vector3.UP * 0.35, inside, tip, mixd)

## One flat bough with a ridge along the middle, 4 triangles.
func bough(a: Vector3, turn: float, far: float, wide: float, fall: float, inside: Color, tips: Color, small := false) -> void:
	if small and lod == 1: return
	var d := at(turn, 1.0, 0); var side := Vector3(-d.z, 0, d.x); var tip := a + d * far + Vector3.UP * -fall; var m := a.lerp(tip, 0.52) + Vector3.UP * wide * 0.28; var L := a.lerp(tip, 0.6) + side * wide * 0.5 - Vector3.UP * wide * 0.12; var R := a.lerp(tip, 0.6) - side * wide * 0.5 - Vector3.UP * wide * 0.12
	var u := Vector3.UP + d * 0.35; var c := about(tips, 0.12); var half := inside.lerp(c, 0.55)
	if lod == 1: tri(a, L, tip, u + side * 0.4, u + side * 0.4, u, inside, half, c); tri(a, R, tip, u - side * 0.4, u - side * 0.4, u, inside, half, c); return
	tri(a, L, m, u, u + side * 0.7, u, inside, half, half); tri(a, m, R, u, u, u - side * 0.7, inside, half, half); tri(L, tip, m, u + side * 0.7, u + d, u, half, c, half); tri(m, tip, R, u, u + d, u - side * 0.7, half, c, half)

## A long leaf that rises and bends over: ferns, cedar boughs, yucca, moss. `lift` how steep it starts, `bend` how much it falls. Up to `n` pieces of two triangles.
func frond(a: Vector3, turn: float, far: float, wide: float, lift: float, bend: float, inside: Color, tips: Color, n := 3, small := false, comb := 0.0) -> void:
	if lod == 1:
		if small: return
		n = mini(n, 2); wide *= 1.2
	var d := at(turn, 1.0, 0); var side := Vector3(-d.z, 0, d.x); var c := about(tips, 0.12); var last := []
	for i in n + 1:
		var t := float(i) / n; var p := a + d * far * t + Vector3.UP * (lift * t - bend * t * t); var w := wide * (0.35 + 1.5 * t * (1.0 - t) * 1.7) * 0.5 * (1.0 - (comb if i % 2 == 0 and i > 0 and lod == 0 else 0.0)) if i < n else 0.0; var now := [p + side * w, p - side * w, inside.lerp(c, t)]; var u := (Vector3.UP + d * (t * 1.6 - 0.3)).normalized()
		if i > 0:
			if i == n: tri(last[0], last[1], p, u + side * 0.3, u - side * 0.3, u, last[2], last[2], c)
			else: tri(last[0], last[1], now[0], u + side * 0.3, u - side * 0.3, u + side * 0.3, last[2], last[2], now[2]); tri(last[1], now[0], now[1], u - side * 0.3, u + side * 0.3, u - side * 0.3, last[2], now[2], now[2])
		last = now

## One stiff blade, 1 triangle.
func spike(a: Vector3, b: Vector3, wide: float, low: Color, high: Color, up := 0.7) -> void:
	var d := b - a; var s := d.cross(Vector3(near(-1, 1), near(-0.3, 0.3), near(-1, 1))).normalized() * wide * 0.5; var u := (d * Vector3(1, 0, 1)).normalized() + Vector3.UP * up
	tri(a - s, a + s, b, u, u, u, low, low, high)
## A ball of stiff blades.
func burst(p: Vector3, far: float, n: int, wide: float, low: Color, high: Color, down := -0.35) -> void:
	if lod == 1: n = int(n * 0.28); wide *= 2.6
	for k in n:
		var y := lerpf(down, 1.0, (k + 0.5) / n); var q := at(k * 2.39996 + near(-0.2, 0.2), sqrt(maxf(0.0, 1.0 - y * y)), y); spike(p, p + q * far * near(0.85, 1.12), wide, low, about(high, 0.14))
## Grass: blades that lean out and bend over, 1 or 3 triangles each.
func blades(p: Vector3, n: int, around: float, tall: float, lean: float, wide: float, low: Color, high: Color, bent := true) -> void:
	if lod == 1: n = int(n * 0.35); bent = false; wide *= 2.0
	for k in n:
		var t := k * 2.39996 + near(-0.3, 0.3); var f := sqrt((k + 0.5) / n); var a := p + at(t, around * f, 0); var h := tall * near(0.7, 1.1) * (1.0 - 0.22 * f); var c := about(high, 0.15); var o := at(t + near(-0.4, 0.4), 1.0, 0)
		if not bent: spike(a, a + o * lean * f * h + Vector3.UP * h, wide, low, c, 1.6); continue
		var m := a + o * lean * f * h * 0.3 + Vector3.UP * h * 0.68; var e := a + o * lean * f * h * 1.0 + Vector3.UP * h * (1.0 - 0.3 * lean * f); var s := Vector3(-o.z, 0, o.x) * wide * 0.5; var u := o * 0.5 + Vector3.UP * 1.3; var cm := low.lerp(c, 0.65)
		tri(a - s, a + s, m + s, u, u, u, low, low, cm); tri(a - s, m + s, m - s, u, u, u, low, cm, cm); tri(m - s, m + s, e, u, u, u, cm, cm, c)
## Moss or willow twigs that hang straight down, 3 triangles.
func hang(a: Vector3, turn: float, long: float, wide: float, high: Color, low: Color, out := 0.0, small := false) -> void:
	if small and lod == 1: return
	if lod == 1: var f := at(turn + PI * 0.5, wide * 0.8, 0); tri(a - f, a + f, a + at(turn, out, -long), at(turn, 1.0, 0.25), at(turn, 1.0, 0.25), at(turn, 1.0, 0.25), high, high, low); return
	var side := at(turn + PI * 0.5, wide * 0.5, 0); var o := at(turn, 1.0, 0.25); var c := about(high, 0.1); var b := a + at(turn, out, -long * 0.6); var e := a + at(turn, out * 1.1, -long) + side * near(-0.8, 0.8)
	tri(a - side * 0.7, a + side * 0.7, b + side, o, o, o, c, c, c.lerp(low, 0.5)); tri(a - side * 0.7, b + side, b - side, o, o, o, c, c.lerp(low, 0.5), c.lerp(low, 0.5)); tri(b - side, b + side, e, o, o, o, c.lerp(low, 0.5), c.lerp(low, 0.5), low)
## A small roof, for mushrooms and flat flower heads: n triangles, and its underside.
func hat(p: Vector3, far: float, tall: float, n: int, mid: Color, rim: Color, tilt := Vector3.ZERO) -> void:
	if lod == 1: n = 4
	for k in n:
		var a := at(TAU * k / n, far, 0); var b := at(TAU * (k + 1) / n, far, 0); a.y = a.dot(tilt); b.y = b.dot(tilt); tri(p + Vector3.UP * tall, p + a, p + b, Vector3.UP, a.normalized() + Vector3.UP * 0.5, b.normalized() + Vector3.UP * 0.5, mid, rim, rim)
## A flower seen from any side: two crossed kites, 4 triangles, or 1.
func bloom(p: Vector3, big: float, c: Color, full := false) -> void:
	if lod == 1 and r.randf() < 0.5: return
	var u := Vector3.UP * big
	if full and lod == 0:
		for q in [Vector3(big, 0, 0), Vector3(0, 0, big)]: tri(p - q, p + q, p + u, Vector3.UP, Vector3.UP, Vector3.UP, c, c, c.lightened(0.2)); tri(p - q, p + q, p - u, Vector3.UP, Vector3.UP, Vector3.UP, c, c, c.darkened(0.2))
	else: var t := at(near(0, TAU), big, 0); var s := Vector3(-t.z, 0, t.x); tri(p - t, p + t * 0.6 + s, p + t * 0.6 - s + u * 0.9, Vector3.UP, Vector3.UP, Vector3.UP, c, c.lightened(0.15), c)

func mesh() -> ArrayMesh:
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = _v; a[Mesh.ARRAY_NORMAL] = _n; a[Mesh.ARRAY_COLOR] = _c; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m
