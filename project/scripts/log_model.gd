class_name LogModel
## Builds one downed log: a mesh to look at and convex pieces to hit. The log lies along z, its top is y.
## d: {radius, length, taper, bend, look, moss, seed, stubs, ends: ["cut" | "broken" | "root", same], notch: [from, to, height left 0..1]}

const SIDES := 16
static var looks := {}          # name -> {tint, moss}, from data/obstacle_types.json
static var _mats := {}

static func mat(look: String) -> ShaderMaterial:
	if StoneModel.is_log(look): return StoneModel.mat(look)
	if not _mats.has(look):
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/log.gdshader"); m.set_shader_parameter("bark_t", load("res://tex/%s.png" % ("birch" if look == "birch" else "bark"))); m.set_shader_parameter("wood_t", load("res://tex/wood.png")); m.set_shader_parameter("moss_t", load("res://tex/stone.png"))
		var t: Array = looks.get(look, {}).get("tint", [1, 1, 1]); m.set_shader_parameter("tint", Vector3(t[0], t[1], t[2])); _mats[look] = m
	return _mats[look]

## Collects points and triangles for one mesh.
class Clay:
	var v := PackedVector3Array(); var n := PackedVector3Array(); var c := PackedColorArray(); var uv := PackedVector2Array(); var uv2 := PackedVector2Array(); var ix := PackedInt32Array()
	func face(i: int, j: int, k: int) -> void: var f := (v[k] - v[i]).cross(v[j] - v[i]); n[i] += f; n[j] += f; n[k] += f; ix.append(i); ix.append(j); ix.append(k)
	func dot(p: Vector3, a: Vector2, b: Vector2, col: Color) -> void: v.append(p); n.append(Vector3.ZERO); uv.append(a); uv2.append(b); c.append(col)
	func commit() -> ArrayMesh:
		for i in n.size(): n[i] = n[i].normalized()
		var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = v; a[Mesh.ARRAY_NORMAL] = n; a[Mesh.ARRAY_COLOR] = c; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_TEX_UV2] = uv2; a[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); return m

## `only` can be "mesh" or "pieces": the solid pieces are quick, the mesh takes a few milliseconds.
static func build(d: Dictionary, only := "") -> Dictionary:
	if StoneModel.is_log(d.get("look", "")): return StoneModel.log(d, only)      # a new log has its own shape
	var r := RandomNumberGenerator.new(); r.seed = int(d.get("seed", 1)); var R: float = d.radius; var L: float = d.length; var ends: Array = d.get("ends", ["cut", "cut"]); var notch: Array = d.get("notch", []); var taper: float = d.get("taper", 0.86); var bend: float = d.get("bend", 0.0); var moss: float = d.get("moss", 0.5)
	var ph := [r.randf() * TAU, r.randf() * TAU, r.randf() * TAU, r.randf() * TAU]; var zs := PackedFloat32Array(); var n := maxi(int(L / 0.24), 6)
	for k in n + 1: zs.append(-L * 0.5 + L * k / n)
	if notch.size() == 3:      # rings right at the notch, so its ends are clean axe cuts
		for z in [notch[0] - 0.09, notch[0], notch[1], notch[1] + 0.09]: zs.append(z)
		zs.sort()
	var thick := func(z: float) -> float:
		var t := z / L + 0.5; var q := lerpf(1.0, taper, t)
		if ends[0] == "root": q *= 1.0 + 0.55 * smoothstep(0.9, 0.0, z + L * 0.5)
		return R * q
	var mid := func(z: float) -> Vector3: return Vector3(sin(z / L * 3.0 + ph[0]) - sin(ph[0]), (sin(z / L * 2.6 + ph[1]) - sin(ph[1])) * 0.3, 0) * bend
	var cut := func(z: float) -> float:      # how high the wood may reach here, as a share of the radius
		if notch.size() != 3 or z < notch[0] - 0.05 or z > notch[1] + 0.05: return 9.0
		return notch[2] * 2.0 - 1.0
	var out := {"mesh": null, "pieces": []}
	if only != "pieces":
		var st := Clay.new(); var around := maxf(roundf(TAU * R / 0.75), 1.0); var row := SIDES + 1; var angle := []
		for s in SIDES + 1: var a := TAU * (s % SIDES) / SIDES; angle.append([a, cos(a), sin(a)])
		for z in zs:
			var q: float = thick.call(z); var c: Vector3 = mid.call(z); var top: float = cut.call(z); var mossy := moss * (0.75 + 0.5 * sin(z * 1.3 + ph[0]) * sin(z * 0.6 + ph[2])); var thin := 0.92 if ends[1] == "broken" and z == zs[-1] else 1.0
			for s in SIDES + 1:
				var a: float = angle[s][0]; var bump := (1.0 + 0.035 * sin(a * 3.0 + ph[2] + z * 0.7) + 0.02 * sin(a * 5.0 + ph[3] - z * 1.9) + 0.02 * sin(z * 3.1 + a * 2.0 + ph[1])) * thin; var p := Vector3(angle[s][1] * bump, angle[s][2] * bump, 0); var bare := 0.0
				if p.y > top: p.y = top + 0.03 * sin(z * 9.0 + p.x * 4.0); bare = 1.0
				var up := clampf(p.y, -1, 1); st.v.append(c + p * q + Vector3(0, 0, z)); st.n.append(Vector3.ZERO); st.uv.append(Vector2(float(s) / SIDES * around, z / 1.1)); st.uv2.append(Vector2(p.x * 0.5 + 0.5, z * 0.7))
				st.c.append(Color(bare, mossy * clampf(up * 0.9 + 0.35, 0.0, 1.0), lerpf(0.62, 1.0, clampf(up + 0.9, 0.0, 1.0))))
		for k in zs.size() - 1:
			for s in SIDES: var i := k * row + s; st.face(i, i + row, i + 1); st.face(i + 1, i + row, i + row + 1)
		for k in zs.size():      # the seam where the bark meets itself
			var i := k * row; var j := i + SIDES; st.n[i] += st.n[j]; st.n[j] = st.n[i]
		var first := []; var last := []; var tail := (zs.size() - 1) * row
		for s in row: first.append(st.v[s]); last.append(st.v[tail + s])
		for side in 2: _end(st, first if side == 0 else last, side, ends[side], R, r)
		for k in int(d.get("stubs", 0)): _stub(st, r, thick, mid, L, notch)
		if ends[0] == "root": _roots(st, r, R, -L * 0.5 + 0.04)
		out.mesh = st.commit()
	if only == "mesh": return out
	# solid pieces: a chain of ten sided drums. The flats keep a loose log from rolling off by itself
	var cuts := [-L * 0.5]; var step := L / maxf(1.0, roundf(L / (1.4 if bend > 0.0 else 9.0)))
	for k in range(1, roundi(L / step)): cuts.append(-L * 0.5 + step * k)
	if notch.size() == 3:
		cuts = cuts.filter(func(z): return z < notch[0] - 0.3 or z > notch[1] + 0.3); cuts.append_array([notch[0], notch[1]])
	cuts.append(L * 0.5); cuts.sort()
	for k in cuts.size() - 1:
		var p := PackedVector3Array(); var m: float = (cuts[k] + cuts[k + 1]) * 0.5; var top: float = cut.call(m)
		for z: float in [cuts[k], cuts[k + 1]]:
			var q: float = thick.call(z); var c: Vector3 = mid.call(z)
			for s in 10: var a := TAU * (s + 0.5) / 10; p.append(c + Vector3(cos(a), minf(sin(a), top), 0) * q * 1.02 + Vector3(0, 0, z))
		out.pieces.append(p)
	if ends[0] == "root":
		var p := PackedVector3Array()
		for z in [-L * 0.5 - R * 0.9, -L * 0.5 + 0.12]:
			for s in 9: var a := TAU * s / 9; p.append(Vector3(cos(a), sin(a), 0) * R * (2.9 if z < -L * 0.5 else 1.9) + Vector3(0, 0, z))
		out.pieces.append(p)
	return out

static func _end(st: Clay, ring: Array, side: int, kind: String, R: float, r: RandomNumberGenerator) -> void:
	var way := -1.0 if side == 0 else 1.0; var c := Vector3.ZERO; var tip := []
	for s in SIDES: c += ring[s] / SIDES; tip.append(r.randf_range(0.02, 0.55) * (1.0 if s % 2 else 0.35) if kind == "broken" else 0.0)
	for s in SIDES:
		var a: Vector3 = ring[s]; var b: Vector3 = ring[s + 1]; var ta: float = tip[s]; var tb: float = tip[(s + 1) % SIDES]; var a2 := a.lerp(c, 0.12) + Vector3(0, 0, way * ta); var b2 := b.lerp(c, 0.12) + Vector3(0, 0, way * tb); var tris := [[a, c, b]]
		if kind == "broken": tris = [[a, a2, b], [b, a2, b2], [a2, c - Vector3(0, 0, way * 0.12), b2]]
		for t in tris:
			var i := st.v.size()
			for k in 3: var v: Vector3 = t[k]; var o := (v - c) / (R * 2.1); st.dot(v, Vector2.ZERO, Vector2(o.x + 0.5, o.y + 0.5) if kind != "broken" else Vector2(o.x * 0.4 + 0.5, 0.3 + v.z * 0.5), Color(1, 0, 0.72 if kind == "broken" and k == 1 else 0.95))
			if side == 1: st.face(i, i + 1, i + 2)
			else: st.face(i, i + 2, i + 1)

## A tapered arm made of rings: broken branches and roots.
static func _arm(st: Clay, pts: Array, bare_tip: bool, shade := 0.85) -> void:
	var base := st.v.size()
	for k in pts.size():
		var p: Vector3 = pts[k][0]; var way: Vector3 = ((pts[mini(k + 1, pts.size() - 1)][0] as Vector3) - (pts[maxi(k - 1, 0)][0] as Vector3)).normalized(); var x := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized(); var y := x.cross(way)
		for s in 7: var a := TAU * s / 6; st.dot(p + (x * cos(a) + y * sin(a)) * pts[k][1], Vector2(s / 6.0, k * 0.4), Vector2.ZERO, Color(0, 0.1, shade, 1.0 if bare_tip else 0.0))
	for k in pts.size() - 1:
		for s in 6: var i := base + k * 7 + s; st.face(i, i + 1, i + 7); st.face(i + 1, i + 8, i + 7)
	var e: Vector3 = pts[-1][0]; var rim := base + (pts.size() - 1) * 7
	for s in 6:
		var i := st.v.size()
		for v: Vector3 in [st.v[rim + s], st.v[rim + s + 1], e]: st.dot(v, Vector2.ZERO, Vector2(0.5, 0.5) + Vector2(v.x - e.x, v.y - e.y) * 3.0, Color(1.0 if bare_tip else 0.0, 0, 0.9, 1.0 if bare_tip else 0.0))
		st.face(i, i + 1, i + 2)
static func _stub(st: Clay, r: RandomNumberGenerator, thick: Callable, mid: Callable, L: float, notch: Array) -> void:
	var z := r.randf_range(-L * 0.4, L * 0.42)
	if notch.size() == 3 and z > notch[0] - 0.3 and z < notch[1] + 0.3: return
	var a := r.randf_range(-0.5, PI + 0.5); var q: float = thick.call(z); var out := Vector3(cos(a), sin(a), r.randf_range(0.3, 0.9)).normalized(); var p: Vector3 = mid.call(z) + Vector3(cos(a), sin(a), 0) * q * 0.7 + Vector3(0, 0, z); var w := q * r.randf_range(0.16, 0.26); var len_ := q * r.randf_range(0.75, 1.5)
	_arm(st, [[p, w * 1.5], [p + out * len_ * 0.4, w], [p + out * len_, w * 0.8]], true)
## The torn out root plate: arms in all directions around a clump of soil.
static func _roots(st: Clay, r: RandomNumberGenerator, R: float, z: float) -> void:
	var n := r.randi_range(12, 16)
	for k in n:
		var a := TAU * k / n + r.randf_range(-0.2, 0.2); var out := Vector3(cos(a), sin(a), 0); var side := Vector3(-sin(a), cos(a), 0) * r.randf_range(-0.5, 0.5); var w := R * r.randf_range(0.22, 0.42); var far := R * r.randf_range(2.4, 4.0); var back := R * r.randf_range(-1.1, -0.2)
		_arm(st, [[out * R * 0.7 + Vector3(0, 0, z + R * 0.5), w * 1.5], [out * R * 1.6 + Vector3(0, 0, z), w * 1.2], [(out + side * 0.4) * far * 0.75 + Vector3(0, 0, z + back * 0.5), w * 0.7], [(out + side) * far + Vector3(0, 0, z + back), w * 0.22]], false, 0.8)
	var base := st.v.size()
	for i in 5:
		for s in 13: var a := TAU * (s % 12) / 12; var t := i / 4.0 * PI; var q := R * 2.5 * (0.86 + 0.14 * sin((s % 12) * 2.6 + i * 1.7)); var v := Vector3(cos(a) * sin(t) * q, sin(a) * sin(t) * q, z - R * 0.15 + cos(t) * R * 0.7); st.dot(v, Vector2(v.x + v.z, v.y) * 1.3, Vector2.ZERO, Color(0, 0.15, 0.6, 0.0))
	for i in 4:
		for s in 12: var j := base + i * 13 + s; st.face(j, j + 1, j + 13); st.face(j + 1, j + 14, j + 13)
