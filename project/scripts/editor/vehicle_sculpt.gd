class_name VehicleSculpt
## Draws solid shapes with rounded edges and gathers them, so a whole truck body is one mesh with one surface for each material.
## Side views are lists of Vector2(z, y): z runs to the back, y up. Used by vehicle_kit.gd.

class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
var parts := {}                 # material name -> Buf
var move := Transform3D()       # added to everything that is drawn next

func _buf(m: String) -> Buf:
	if not parts.has(m): parts[m] = Buf.new()
	return parts[m]
func tri(o: Buf, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	if (c - a).cross(b - a).dot(na + nb + nc) < 0.0: var t := b; b = c; c = t; t = nb; nb = nc; nc = t      # the side with the normals is the outside
	o.v.append(a); o.v.append(b); o.v.append(c); o.n.append(na); o.n.append(nb); o.n.append(nc)
func quad(o: Buf, a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3) -> void: tri(o, a, b, c, na, nb, nc); tri(o, a, c, d, na, nc, nd)
## Everything drawn since `from` counts moves along with `move`. Shapes call this at their end.
func _done(o: Buf, from: int) -> void:
	if move == Transform3D(): return
	var nb := move.basis.orthonormalized()
	for i in range(from, o.v.size()): o.v[i] = move * o.v[i]; o.n[i] = nb * o.n[i]

## How wide the body is at a height, from a list of Vector2(height, half width), and which way its side looks there.
static func width(wide: Array, y: float) -> float:
	if wide.size() == 1 or y <= wide[0].x: return wide[0].y
	for i in range(1, wide.size()):
		if y <= wide[i].x: return lerpf(wide[i - 1].y, wide[i].y, (y - wide[i - 1].x) / maxf(wide[i].x - wide[i - 1].x, 0.0001))
	return wide[-1].y
static func _slope(wide: Array, y: float) -> Vector3:
	if wide.size() == 1: return Vector3.RIGHT
	var s := (width(wide, y + 0.03) - width(wide, y - 0.03)) / 0.06
	if y <= wide[0].x + 0.03: s = (width(wide, wide[0].x + 0.05) - wide[0].y) / 0.05
	elif y >= wide[-1].x - 0.03: s = (wide[-1].y - width(wide, wide[-1].x - 0.05)) / 0.05
	return Vector3(1.0, -s, 0.0).normalized()

## A side view pushed out to both sides. `thick` above 0 makes it two plates of that thickness instead of one solid piece.
func slab(m: String, side: PackedVector2Array, wide: Array, bev := 0.03, thick := 0.0) -> void:
	var o := _buf(m); var from := o.v.size(); var p := PackedVector2Array()
	for i in side.size(): if side[i].distance_to(side[(i + 1) % side.size()]) > 0.002: p.append(side[i])
	if p.size() < 3: return
	if _area(p) < 0.0: p.reverse()
	if wide.size() > 2:      # more points where the side bends
		var q := PackedVector2Array()
		for i in p.size():
			var a := p[i]; var b := p[(i + 1) % p.size()]; q.append(a); var cut := []
			for w: Vector2 in wide:
				var t := (w.x - a.y) / (b.y - a.y) if absf(b.y - a.y) > 0.001 else -1.0
				if t > 0.02 and t < 0.98: cut.append(t)
			cut.sort()
			for t in cut: q.append(a.lerp(b, t))
		p = q
	var n := p.size(); var out := PackedVector2Array(); out.resize(n)      # which way each edge looks
	for i in n: var e := p[(i + 1) % n] - p[i]; out[i] = Vector2(e.y, -e.x).normalized()
	var inn := PackedVector2Array(); inn.resize(n); var na := PackedVector2Array(); na.resize(n); var nb := PackedVector2Array(); nb.resize(n)
	for i in n:
		var a := out[(i + n - 1) % n]; var b := out[i]; var d := a.dot(b); inn[i] = p[i] - (a + b) / maxf(1.0 + d, 0.35) * bev
		var soft := (a + b).normalized() if d > 0.72 else Vector2.ZERO; na[i] = a if soft == Vector2.ZERO else soft; nb[i] = b if soft == Vector2.ZERO else soft
	var caps := []; var tris := Geometry2D.triangulate_polygon(inn)
	if wide.size() > 2:
		tris = PackedInt32Array()
		for i in wide.size() + 1:
			var lo: float = wide[i - 1].x if i > 0 else -9.0; var hi: float = wide[i].x if i < wide.size() else 9.0
			for c in Geometry2D.intersect_polygons(inn, PackedVector2Array([Vector2(-20, lo), Vector2(20, lo), Vector2(20, hi), Vector2(-20, hi)])): caps.append(c)
	else: caps = [inn]
	for s in [-1.0, 1.0]:
		var at := func(q: Vector2, less: float) -> Vector3: return Vector3(s * (width(wide, q.y) - less), q.y, q.x)
		var way := func(y: float) -> Vector3: var w := _slope(wide, y); return Vector3(w.x * s, w.y, 0)
		for c in caps:
			var t := tris if tris.size() > 0 else Geometry2D.triangulate_polygon(c)
			for k in range(0, t.size(), 3):
				var a: Vector2 = c[t[k]]; var b: Vector2 = c[t[k + 1]]; var d: Vector2 = c[t[k + 2]]; tri(o, at.call(a, 0.0), at.call(b, 0.0), at.call(d, 0.0), way.call(a.y), way.call(b.y), way.call(d.y))
				if thick > 0.0: tri(o, at.call(a, thick), at.call(b, thick), at.call(d, thick), Vector3(-s, 0, 0), Vector3(-s, 0, 0), Vector3(-s, 0, 0))
		for i in n:
			var j := (i + 1) % n; var e0 := Vector3(0, nb[i].y, nb[i].x); var e1 := Vector3(0, na[j].y, na[j].x); var a: Vector3 = at.call(p[i], bev); var b: Vector3 = at.call(p[j], bev)
			quad(o, a, b, at.call(inn[j], 0.0), at.call(inn[i], 0.0), e0, e1, way.call(inn[j].y), way.call(inn[i].y))
			if thick > 0.0: quad(o, a, b, at.call(inn[j], thick), at.call(inn[i], thick), e0, e1, e1, e0)
			elif s > 0.0: quad(o, a, b, Vector3(-b.x, b.y, b.z), Vector3(-a.x, a.y, a.z), e0, e1, e1, e0)
	_done(o, from)
static func _area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size(): a += p[i].cross(p[(i + 1) % p.size()])
	return a

## A box with rounded edges.
func box(m: String, size: Vector3, at: Vector3, rot := Vector3.ZERO, bev := 0.012) -> void:
	var o := _buf(m); var from := o.v.size(); var h := size * 0.5; var b := minf(bev, minf(h.x, minf(h.y, h.z)) * 0.8); var B := Basis.from_euler(rot)
	var pt := func(sg: Vector3, ax: int) -> Vector3: var q := h - Vector3.ONE * b; q[ax] = h[ax]; return at + B * (q * sg)
	for ax in 3:
		var u := (ax + 1) % 3; var w := (ax + 2) % 3
		for s in [-1.0, 1.0]:
			var nn := Vector3.ZERO; nn[ax] = s; nn = B * nn; var c := []
			for k in [[-1.0, -1.0], [1.0, -1.0], [1.0, 1.0], [-1.0, 1.0]]: var g := Vector3.ZERO; g[ax] = s; g[u] = k[0]; g[w] = k[1]; c.append(pt.call(g, ax))
			quad(o, c[0], c[1], c[2], c[3], nn, nn, nn, nn)
			for r in [-1.0, 1.0]:      # the edge between this face and the next one round
				var n2 := Vector3.ZERO; n2[u] = r; n2 = B * n2; var g0 := Vector3.ZERO; g0[ax] = s; g0[u] = r; g0[w] = -1.0; var g1 := g0; g1[w] = 1.0
				quad(o, pt.call(g0, ax), pt.call(g1, ax), pt.call(g1, u), pt.call(g0, u), nn, nn, n2, n2)
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]: var g := Vector3(sx, sy, sz); tri(o, pt.call(g, 0), pt.call(g, 1), pt.call(g, 2), B * Vector3(sx, 0, 0), B * Vector3(0, sy, 0), B * Vector3(0, 0, sz))
	_done(o, from)

## A bent pipe through these points.
func tube(m: String, pts: Array, r: float, seg := 8, closed := false) -> void:
	var o := _buf(m); var from := o.v.size(); var n := pts.size(); var rings := []; var side := Vector3.ZERO
	for i in n:
		var a: Vector3 = (pts[i] - pts[(i + n - 1) % n]).normalized() if i > 0 or closed else (pts[1] - pts[0]).normalized(); var b: Vector3 = (pts[(i + 1) % n] - pts[i]).normalized() if i < n - 1 or closed else a
		var d := (a + b).normalized(); var grow := 1.0 / maxf(d.dot(b), 0.5)
		if side == Vector3.ZERO: side = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT)
		side = (side - d * side.dot(d)).normalized(); var up := side.cross(d); var ring := []; var bend := (b - a); bend = bend.normalized() if bend.length() > 0.01 else Vector3.ZERO
		for k in seg: var t := TAU * k / seg; var q := side * cos(t) + up * sin(t); ring.append([pts[i] + (q + bend * q.dot(bend) * (grow - 1.0)) * r, q])
		rings.append(ring)
	for i in (n if closed else n - 1):
		var a: Array = rings[i]; var b: Array = rings[(i + 1) % n]
		for k in seg: var j := (k + 1) % seg; quad(o, a[k][0], a[j][0], b[j][0], b[k][0], a[k][1], a[j][1], b[j][1], b[k][1])
	if not closed:
		for e in [[0, pts[0] - pts[1]], [n - 1, pts[n - 1] - pts[n - 2]]]:
			var nn: Vector3 = e[1].normalized(); var c: Array = rings[e[0]]
			for k in range(1, seg - 1): tri(o, c[0][0], c[k][0], c[k + 1][0], nn, nn, nn)
	_done(o, from)

## Something round, turned on a lathe: a list of Vector2(radius, along the axis).
func lathe(m: String, prof: Array, at: Vector3, axis: Vector3, seg := 20) -> void:
	var o := _buf(m); var from := o.v.size(); var z := axis.normalized(); var x := z.cross(Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT).normalized(); var y := z.cross(x); var fl := []
	for i in prof.size() - 1: var e: Vector2 = prof[i + 1] - prof[i]; fl.append(Vector2(e.y, -e.x).normalized())
	for i in prof.size() - 1:
		var a: Vector2 = prof[i]; var b: Vector2 = prof[i + 1]
		if a.distance_to(b) < 0.0005: continue
		var n0: Vector2 = fl[i]; var n1: Vector2 = fl[i]
		if i > 0 and fl[i - 1].dot(fl[i]) > 0.7: n0 = (fl[i - 1] + fl[i]).normalized()
		if i < fl.size() - 1 and fl[i + 1].dot(fl[i]) > 0.7: n1 = (fl[i + 1] + fl[i]).normalized()
		for k in seg:
			var t0 := TAU * k / seg; var t1 := TAU * (k + 1) / seg; var d0 := x * cos(t0) + y * sin(t0); var d1 := x * cos(t1) + y * sin(t1)
			var p := [at + d0 * a.x + z * a.y, at + d1 * a.x + z * a.y, at + d1 * b.x + z * b.y, at + d0 * b.x + z * b.y]; var q := [d0 * n0.x + z * n0.y, d1 * n0.x + z * n0.y, d1 * n1.x + z * n1.y, d0 * n1.x + z * n1.y]
			if a.x > 0.0005: tri(o, p[0], p[1], p[2], q[0], q[1], q[2])
			if b.x > 0.0005: tri(o, p[0], p[2], p[3], q[0], q[2], q[3])
	_done(o, from)

## An arch over a wheel, with a cross-section that sticks out to the side: a real fender flare. `s` is the side, x where it starts.
func flare(m: String, z: float, y: float, r: float, x: float, s: float, out: float, thick: float, a0 := 0.0, a1 := PI, squash := 0.9) -> void:
	var o := _buf(m); var from := o.v.size(); var sect := [Vector2(-0.02, 0.0), Vector2(out * 0.82, 0.0), Vector2(out, thick * 0.35), Vector2(out * 0.9, thick * 0.8), Vector2(out * 0.55, thick), Vector2(-0.02, thick * 1.25)]; var steps := 14; var old := []
	for k in steps + 1:
		var a := lerpf(a0, a1, float(k) / steps); var d := Vector3(0, sin(a), cos(a)); var ring := []
		for q: Vector2 in sect: ring.append(Vector3(s * (x + q.x), y + d.y * (r + q.y) * squash, z + d.z * (r + q.y)))
		if k > 0:
			for i in sect.size():
				var j := (i + 1) % sect.size(); var e: Vector2 = sect[j] - sect[i]; var nn := Vector2(e.y, -e.x).normalized(); var n0 := Vector3(s * nn.x, d.y * nn.y, d.z * nn.y); quad(o, old[i], old[j], ring[j], ring[i], n0, n0, n0, n0)
		if k == 0 or k == steps:
			var e := Vector3(0, cos(a), -sin(a)) * (-1.0 if k == 0 else 1.0)
			for i in range(1, sect.size() - 1): tri(o, ring[0], ring[i], ring[i + 1], e, e, e)
		old = ring
	_done(o, from)

## Everything so far as one mesh. `mats` gives a material for each name.
func mesh(mats: Dictionary, other: Material) -> ArrayMesh:
	var out := ArrayMesh.new()
	for m in parts:
		var o: Buf = parts[m]
		if o.v.is_empty(): continue
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = o.v; a[Mesh.ARRAY_NORMAL] = o.n; out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(out.get_surface_count() - 1, mats.get(m, other)); out.surface_set_name(out.get_surface_count() - 1, m)
	return out
func node(mats: Dictionary, nm := "") -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = mesh(mats, mats.get("dark"))
	if nm != "": i.name = nm
	return i
