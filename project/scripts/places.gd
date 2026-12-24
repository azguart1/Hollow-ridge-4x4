class_name Places
## Cabins, towers and other things to find. make(kind) builds one; what it looks like is drawn with craft.gd, what stops a truck are the plain boxes of _solid.
## Far away only the big shapes are drawn: small things go into `D`, which disappears 170 metres away.

const NEAR := 170.0
static var _kept := {}          # crates look the same everywhere: one mesh for all of them

static func _solid(n: Node3D, size: Vector3, pos: Vector3, rot := Vector3.ZERO) -> void:
	var b := n.get_node_or_null("Solid")
	if b == null:
		b = StaticBody3D.new(); b.name = "Solid"; b.collision_layer = 1; n.add_child(b)
	var s := BoxShape3D.new(); s.size = size; var c := CollisionShape3D.new(); c.shape = s; c.position = pos; c.rotation = rot; b.add_child(c)

## A plain solid box: buildings of map packs use it.
static func _wall(n: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> void:
	TruckModel.box(n, size, pos, m, rot); _solid(n, size, pos, rot)
## How high the ground is at x, z of the place that is being built, from its own middle. Loose things lie on it, walls and posts go down to it.
static var _land := Callable()
static func _g(x: float, z: float) -> float: return _land.call(x, z) if _land.is_valid() else 0.0
static func _on(x: float, z: float, up := 0.0) -> Vector3: return Vector3(x, _g(x, z) + up, z)
## `land` gives that height; without it the ground is flat.
## `light` is for map packs, where there may be hundreds: without the small things, and with plainer roofs.
static var _light := false
static func make(kind: String, land := Callable(), light := false) -> Node3D:
	_land = land; _light = light
	var n := Node3D.new(); var A := Craft.new(7); var D := Craft.new(11); A.mate = D; D.mate = A; A.land = land; D.land = land
	match kind:
		"crate": return _crate(n)
		"cabin": _cabin(n, A, D)
		"tower": _tower(n, A, D)
		"flag": _summit(n, A, D)
		"mine": _mine(n, A, D)
		"plane": _plane(n, A, D)
		"mast": _mast(n, A, D)
		"wagon": _wagon(n, A, D)
		"stones": _stones(n, A, D)
		"bigtree": _bigtree(n, A, D)
		"dock": _dock(n, A, D)
		"tents": _tents(n, A, D)
		"mill": _mill(n, A, D)
		"garage": _garage(n, A, D)
	if A.tris() > 0: A.put(n)
	if D.tris() > 0 and not light: D.put(n, NEAR)
	return n

# ---------- pieces that several places use
## A window in a wall that looks along +z: glass that glows at night, a frame, bars and a sill.
static func _window(A: Craft, at: Vector3, w: float, h: float, yaw := 0.0, frame := "cream", bars := Vector2i(1, 1), glass := "window") -> void:
	A.within(Transform3D(Basis(Vector3.UP, yaw), at), func():
		A.box(glass, Vector3(w, h, 0.02), Vector3(0, 0, 0.005), Vector3.ZERO, 0.0)
		for s in [-1.0, 1.0]: A.box(frame, Vector3(0.09, h + 0.18, 0.09), Vector3(s * (w * 0.5 + 0.045), 0, 0.03)); A.box(frame, Vector3(w + 0.02, 0.09, 0.08), Vector3(0, s * (h * 0.5 + 0.045), 0.03))
		for i in bars.x: A.box(frame, Vector3(0.035, h, 0.04), Vector3(-w * 0.5 + w * (i + 1) / (bars.x + 1), 0, 0.02), Vector3.ZERO, 0.0)
		for i in bars.y: A.box(frame, Vector3(w, 0.035, 0.04), Vector3(0, -h * 0.5 + h * (i + 1) / (bars.y + 1), 0.02), Vector3.ZERO, 0.0)
		A.box(frame, Vector3(w + 0.3, 0.05, 0.17), Vector3(0, -h * 0.5 - 0.1, 0.07)))
## A door of boards with iron bands.
static func _door(A: Craft, at: Vector3, w: float, h: float, yaw := 0.0, boards := "plank", frame := "beam") -> void:
	A.within(Transform3D(Basis(Vector3.UP, yaw), at), func():
		var n := maxi(3, roundi(w / 0.2))
		for i in n: A.plank(boards, Vector3(w / n - 0.012, h, 0.05), Vector3(-w * 0.5 + w * (i + 0.5) / n, h * 0.5, 0.0), Vector3.ZERO, 0.3)
		for s in [-1.0, 1.0]: A.box(frame, Vector3(0.13, h + 0.06, 0.13), Vector3(s * (w * 0.5 + 0.065), h * 0.5, 0.015))
		A.box(frame, Vector3(w + 0.36, 0.15, 0.15), Vector3(0, h + 0.075, 0.015)); for y in [0.2, 0.8]: A.box("iron", Vector3(w * 0.72, 0.055, 0.015), Vector3(-w * 0.13, h * y, 0.032), Vector3.ZERO, 0.0)
		A.box("iron", Vector3(0.05, 0.16, 0.02), Vector3(w * 0.36, h * 0.48, 0.034), Vector3.ZERO, 0.004); A.tube("iron", [Vector3(w * 0.36, h * 0.52, 0.03), Vector3(w * 0.36, h * 0.51, 0.08), Vector3(w * 0.36, h * 0.44, 0.08), Vector3(w * 0.36, h * 0.43, 0.03)], 0.01, 5))
## A lantern hanging at `at`: it burns at night.
static func _lantern(A: Craft, at: Vector3) -> void:
	A.lathe("lamp", [Vector2(0.0, -0.11), Vector2(0.055, -0.1), Vector2(0.065, 0.0), Vector2(0.05, 0.09)], at - Vector3(0, 0.17, 0), Vector3.UP, 8); A.lathe("iron", [Vector2(0.0, -0.035), Vector2(0.085, -0.03), Vector2(0.075, 0.01), Vector2(0, 0.01)], at - Vector3(0, 0.29, 0), Vector3.UP, 8); A.lathe("iron", [Vector2(0.09, -0.02), Vector2(0.05, 0.04), Vector2(0.0, 0.06)], at - Vector3(0, 0.07, 0), Vector3.UP, 8)
	for k in 4: var a := TAU * k / 4.0 + 0.4; A.rod("iron", at + Vector3(cos(a) * 0.075, -0.28, sin(a) * 0.075), at + Vector3(cos(a) * 0.07, -0.08, sin(a) * 0.07), 0.006, 4)
	A.ring("iron", at + Vector3(0, -0.0, 0), Vector3.RIGHT, 0.035, 0.006, 8, 4)
static func _barrel(A: Craft, at: Vector3, r := 0.3, h := 0.85, m := "deck") -> void:
	A.lathe(m, [Vector2(0, 0.0), Vector2(r * 0.86, 0.0), Vector2(r * 0.97, h * 0.25), Vector2(r, h * 0.5), Vector2(r * 0.97, h * 0.75), Vector2(r * 0.86, h), Vector2(r * 0.8, h - 0.03), Vector2(0, h - 0.03)], at, Vector3.UP, 14)
	for q in [[0.1, 0.915], [0.3, 0.995], [0.7, 0.995], [0.9, 0.915]]: A.lathe("rust", [Vector2(r * q[1], -0.022), Vector2(r * q[1] + 0.012, -0.022), Vector2(r * q[1] + 0.012, 0.022), Vector2(r * q[1], 0.022)], at + Vector3(0, h * q[0], 0), Vector3.UP, 14)
static func _drum(A: Craft, at: Vector3, m := "blue") -> void:
	var p := [Vector2(0, 0.0), Vector2(0.27, 0.0), Vector2(0.29, 0.015), Vector2(0.27, 0.03)]
	for y in [0.29, 0.58]: p.append_array([Vector2(0.27, y - 0.025), Vector2(0.288, y), Vector2(0.27, y + 0.025)])
	p.append_array([Vector2(0.27, 0.83), Vector2(0.29, 0.845), Vector2(0.285, 0.865), Vector2(0.265, 0.865), Vector2(0.26, 0.845), Vector2(0, 0.845)]); A.lathe(m, p, at, Vector3.UP, 16); A.lathe("steel", [Vector2(0.03, 0), Vector2(0.03, 0.02), Vector2(0, 0.022)], at + Vector3(0.15, 0.845, 0.05), Vector3.UP, 8)
## Split firewood, stacked along x with the cut ends to +z.
static func _firewood(A: Craft, at: Vector3, w: float, rows: int, yaw := 0.0) -> void:
	A.within(Transform3D(Basis(Vector3.UP, yaw), at), func():
		var r := 0.075
		for y in rows: for i in int(w / (r * 2.05)) - y % 2: var q := r * A.rnd.randf_range(0.82, 1.04); A.trunk("bark", Vector3(-w * 0.5 + r + i * r * 2.05 + (y % 2) * r, r + y * r * 1.78, -0.2 + A.rnd.randf() * 0.04), Vector3(-w * 0.5 + r + i * r * 2.05 + (y % 2) * r, r + y * r * 1.78, 0.2 + A.rnd.randf() * 0.04), q, 6, 1.0))

# ---------- the places
static func _crate(n: Node3D) -> Node3D:
	if not _kept.has("crate"):
		var A := Craft.new(3)
		A.box("dark", Vector3(0.8, 0.6, 0.8), Vector3(0, 0.36, 0), Vector3.ZERO, 0.0)
		for s in [-1.0, 1.0]:
			for i in 4: var y := 0.125 + i * 0.158; A.plank("lid" if i == 3 else "plank", Vector3(0.88, 0.147, 0.03), Vector3(0, y, s * 0.42), Vector3.ZERO, 0.6); A.plank("lid" if i == 3 else "plank", Vector3(0.03, 0.147, 0.82), Vector3(s * 0.42, y, 0), Vector3.ZERO, 0.6)
			for t in [-1.0, 1.0]: A.box("beam", Vector3(0.09, 0.7, 0.045), Vector3(s * 0.4, 0.36, t * 0.45)); A.box("beam", Vector3(0.045, 0.7, 0.09), Vector3(s * 0.45, 0.36, t * 0.4)); A.box("iron", Vector3(0.1, 0.1, 0.1), Vector3(s * 0.432, 0.665, t * 0.432), Vector3.ZERO, 0.01)
			A.box("beam", Vector3(0.98, 0.09, 0.07), Vector3(0, 0.05, s * 0.4)); A.beam("beam", Vector3(-0.36, 0.1, s * 0.45), Vector3(0.36, 0.63, s * 0.45), 0.03, 0.08)
			A.box("lid", Vector3(0.12, 0.72, 0.012), Vector3(0, 0.36, s * 0.478), Vector3.ZERO, 0.0)
			A.tube("rope", [Vector3(s * 0.475, 0.46, -0.13), Vector3(s * 0.52, 0.4, -0.08), Vector3(s * 0.525, 0.38, 0.0), Vector3(s * 0.52, 0.4, 0.08), Vector3(s * 0.475, 0.46, 0.13)], 0.014, 5)
		for i in 5: A.plank("lid", Vector3(0.94, 0.03, 0.165), Vector3(0, 0.715, -0.352 + i * 0.176), Vector3.ZERO, 0.5)
		A.box("orange", Vector3(0.07, 0.012, 0.96), Vector3(0, 0.735, 0), Vector3.ZERO, 0.0); A.box("steel", Vector3(0.11, 0.03, 0.07), Vector3(0, 0.745, 0.2))
		A.rod("steel", Vector3(0.4, 0.45, 0.4), Vector3(0.4, 2.6, 0.4), 0.018, 6); for y in [0.52, 0.66]: A.box("iron", Vector3(0.06, 0.03, 0.06), Vector3(0.41, y, 0.41), Vector3.ZERO, 0.0)
		A.lathe("steel", [Vector2(0.0, -0.03), Vector2(0.035, 0.0), Vector2(0, 0.035)], Vector3(0.4, 2.62, 0.4), Vector3.UP, 8); A.sheet("flag", 6, 2, func(u: float, v: float) -> Vector3: return Vector3(0.41 + u * 0.62, 2.56 - v * 0.38 - u * 0.04 + u * v * 0.04, 0.4), 0.006)
		_kept.crate = A.solid()
	var i := MeshInstance3D.new(); i.mesh = _kept.crate; n.add_child(i); return n

static func _cabin(n: Node3D, A: Craft, D: Craft) -> void:
	# stone footing and log walls, each log a little different
	for s in [-1.0, 1.0]: A.box("stonedark", Vector3(6.4, 2.2, 0.36), Vector3(0, -0.98, s * 2.4), Vector3.ZERO, 0.03); A.box("stonedark", Vector3(0.36, 2.2, 5.0), Vector3(s * 3.0, -0.98, 0), Vector3.ZERO, 0.03)
	for i in 0 if _light else 26: var x := -3.3 + (i % 13) * 0.55; A.rough("stone" if i % 3 else "stonedark", Vector3(0.56, A.rnd.randf_range(0.26, 0.36), 0.2), Vector3(x, -0.06 - 0.32 * (i / 13), 2.56), Vector3.ZERO, Vector3i(2, 1, 1), 0.06)
	for i in 0 if _light else 30: var z := -2.5 + (i % 10) * 0.55; A.rough("stone" if i % 4 else "stonedark", Vector3(0.2, A.rnd.randf_range(0.28, 0.38), 0.56), Vector3(-3.16, -0.06 - 0.33 * (i / 10), z), Vector3.ZERO, Vector3i(1, 1, 2), 0.06)
	for k in 7:
		for s in [-1.0, 1.0]:
			var y := 0.24 + k * 0.36; var r := A.rnd.randf_range(0.178, 0.196); var e := A.rnd.randf_range(0.0, 0.1)
			A.trunk("log", Vector3(-3.42 - e, y, s * 2.4), Vector3(3.42 + e, y, s * 2.4), r, 10, 0.95); A.trunk("log", Vector3(s * 3.0, y + 0.18, -2.82 - e), Vector3(s * 3.0, y + 0.18, 2.82 + e), r, 10, 0.95)
	A.box("dark", Vector3(5.8, 2.6, 4.6), Vector3(0, 1.3, 0), Vector3.ZERO, 0.0)
	# gables of boards, roof beams, rows of shingles
	for s in [-1.0, 1.0]:
		for i in 13: var z := -2.4 + i * 0.4; var h := maxf(0.1, (2.55 - absf(z)) * 0.6); A.plank("grey", Vector3(0.06, h, 0.385), Vector3(s * 3.02, 2.72 + h * 0.5, z), Vector3.ZERO, 0.0)
		for z in [-2.75, 0.0, 2.75]: A.rod("logdark", Vector3(s * 2.9, 4.18 if z == 0.0 else 2.62, z), Vector3(s * 3.72, 4.18 if z == 0.0 else 2.62, z), 0.11, 8, -1.0, "end")
		var sl := 0.55; var up := Vector3(0, sin(sl), -s * cos(sl)); var out := Vector3(0, cos(sl), s * sin(sl)); var low := Vector3(0, 2.5, s * 2.98)
		A.box("greydark", Vector3(7.1, 0.07, 3.6), low + up * 1.76 + out * 0.02, Vector3(s * sl, 0, 0), 0.0)
		for row in 9:
			var c := low + up * (0.18 + row * 0.41) + out * 0.08; var x := -3.62; var w := 0.0
			while x < 3.58: w = minf(A.rnd.randf_range(0.26, 0.46) * (12.0 if _light else 1.0), 3.62 - x); A.box("shingle", Vector3(w - 0.015, 0.035, 0.5), c + Vector3(x + w * 0.5, 0, 0) + up * A.rnd.randf_range(-0.03, 0.03), Vector3(s * (sl - 0.075), 0, 0), 0.0); x += w
		for e in [-1.0, 1.0]: A.box("beam", Vector3(0.07, 0.2, 3.72), low + up * 1.78 + out * 0.0 + Vector3(e * 3.6, 0, 0), Vector3(s * sl, 0, 0))
		for i in 8: D.box("beam", Vector3(0.09, 0.12, 0.5), low + up * 0.22 - out * 0.05 + Vector3(-3.15 + i * 0.9, 0, 0), Vector3(s * sl, 0, 0))
	A.box("shingle", Vector3(7.26, 0.06, 0.26), Vector3(0, 4.49, 0.1), Vector3(0.6, 0, 0), 0.0); A.box("shingle", Vector3(7.26, 0.06, 0.26), Vector3(0, 4.49, -0.1), Vector3(-0.6, 0, 0), 0.0)
	# the chimney
	for k in range(-5, 15):
		var w := 0.98 - 0.018 * maxi(k, 0); var cut := A.rnd.randf_range(0.36, 0.64) * w
		for q in [[-w * 0.5 + cut * 0.5, cut], [cut * 0.5, w - cut]]:
			var deep := w * A.rnd.randf_range(0.97, 1.05); var flat := Vector3(q[1], 0.325, deep) if k % 2 else Vector3(deep, 0.325, q[1]); var off := Vector3(q[0], 0, 0) if k % 2 else Vector3(0, 0, q[0])
			A.rough("stone" if A.rnd.randf() < 0.75 else "stonedark", flat, Vector3(-3.62, 0.06 + k * 0.315, 0) + off, Vector3.ZERO, Vector3i(1, 1, 1), 0.04)
	A.box("stonedark", Vector3(0.98, 0.12, 0.98), Vector3(-3.62, 4.72, 0), Vector3.ZERO, 0.03); A.box("black", Vector3(0.5, 0.05, 0.5), Vector3(-3.62, 4.78, 0), Vector3.ZERO, 0.0); D.lathe("iron", [Vector2(0.17, 0), Vector2(0.17, 0.26), Vector2(0.26, 0.3), Vector2(0, 0.4)], Vector3(-3.62, 4.78, 0), Vector3.UP, 10)
	_solid(n, Vector3(6.4, 3, 5), Vector3(0, 1.5, 0)); _solid(n, Vector3(0.9, 4.6, 0.9), Vector3(-3.6, 2.2, 0))
	# door, windows, a step
	var dx := -1.75; var wx := 1.35      # the ground climbs to the right, so the door is on the left
	A.box("beam", Vector3(1.36, 2.2, 0.16), Vector3(dx, 1.12, 2.52), Vector3.ZERO, 0.01); _door(A, Vector3(dx, 0.14, 2.62), 1.0, 1.9); A.rough("stone", Vector3(1.35, 0.5, 0.42), Vector3(dx, -0.15, 2.82), Vector3.ZERO, Vector3i(3, 1, 2), 0.04)
	if not _light: A.rough("stone", Vector3(1.6, 0.3, 0.5), _on(dx, 3.2, 0.0), Vector3.ZERO, Vector3i(3, 1, 2), 0.06)
	A.box("beam", Vector3(1.3, 1.1, 0.16), Vector3(wx, 1.75, 2.52), Vector3.ZERO, 0.01); _window(A, Vector3(wx, 1.75, 2.61), 0.9, 0.72, 0.0, "beam"); A.box("beam", Vector3(0.16, 1.1, 1.3), Vector3(3.13, 1.5, 0.3), Vector3.ZERO, 0.01); _window(A, Vector3(3.22, 1.5, 0.3), 0.9, 0.72, PI * 0.5, "beam")
	for s in [-1.0, 1.0]: for i in 2: D.plank("green", Vector3(0.17, 0.86, 0.035), Vector3(wx + s * (0.67 + i * 0.18), 1.75, 2.68), Vector3.ZERO, 0.3)
	# the trapper's things: antlers, snowshoes, traps on nails, firewood, a rain barrel, axe in a stump
	for s in [-1.0, 1.0]: D.tube("cream", [Vector3(0.6, 2.36, 2.66), Vector3(0.6 + s * 0.16, 2.44, 2.72), Vector3(0.6 + s * 0.34, 2.6, 2.74), Vector3(0.6 + s * 0.36, 2.8, 2.7)], 0.02, 5); D.tube("cream", [Vector3(0.6 + s * 0.2, 2.47, 2.72), Vector3(0.6 + s * 0.2, 2.68, 2.76)], 0.014, 4); D.tube("cream", [Vector3(0.6 + s * 0.33, 2.59, 2.74), Vector3(0.6 + s * 0.48, 2.7, 2.78)], 0.013, 4)
	D.rough("cream", Vector3(0.13, 0.18, 0.1), Vector3(0.6, 2.33, 2.68), Vector3.ZERO, Vector3i(1, 2, 1), 0.05, -0.3)
	for k in 2:
		var c := Vector3(2.0 + k * 0.42, 1.52, 2.66); var rim := []; for i in 14: var a := TAU * i / 14.0; rim.append(c + Vector3(cos(a) * 0.15, sin(a) * 0.4 + (0.0 if sin(a) > 0 else -0.08 * absf(sin(a))), 0))
		D.tube("log", rim, 0.014, 5, true); for y in [-0.24, -0.12, 0.0, 0.12, 0.24]: D.rod("rope", c + Vector3(-0.13, y, 0), c + Vector3(0.13, y, 0), 0.006, 4)
	for k in 3: D.ring("rust", Vector3(-0.45, 1.75 - 0.25 * (k % 2), 2.62) + Vector3(k * 0.2, 0, 0), Vector3.BACK, 0.085, 0.012, 10, 4); D.rod("rust", Vector3(-0.45 + k * 0.2, 1.84 - 0.25 * (k % 2), 2.61), Vector3(-0.45 + k * 0.2, 2.02, 2.6), 0.006, 4)
	_firewood(D, _on(1.15, 2.84, 0.06), 1.35, 4); _barrel(D, _on(-3.0, 2.95, -0.04), 0.3, 0.82)
	var st := _on(-0.55, 3.1); D.trunk("bark", st - Vector3(0, 0.2, 0), st + Vector3(0, 0.42, 0), 0.2, 9, 0.95); D.rod("fresh", st + Vector3(-0.03, 0.46, 0), st + Vector3(-0.4, 0.92, 0.05), 0.017, 6); D.box("steel", Vector3(0.19, 0.11, 0.03), st + Vector3(-0.02, 0.46, 0), Vector3(0, 0, 0.9), 0.006)
	_lantern(D, Vector3(-0.93, 2.02, 2.76)); D.rod("iron", Vector3(-0.93, 2.06, 2.56), Vector3(-0.93, 2.06, 2.78), 0.01, 5); Craft.light(n, Vector3(-0.93, 1.9, 3.3), 9.0, 2.0)
static func _tower(n: Node3D, A: Craft, D: Craft) -> void:
	for x in [-2.0, 2.0]:
		for z in [-2.0, 2.0]:
			A.rod("beam", Vector3(x * 1.4, -1, z * 1.4), Vector3(x, 11, z), 0.19, 9, 0.15); _solid(n, Vector3(0.5, 6, 0.5), Vector3(x * 1.3, 2, z * 1.3)); var f := _g(x * 1.38, z * 1.38); A.rough("concrete", Vector3(0.6, 1.0, 0.6) if _light else Vector3(0.85, 1.0, 0.85), Vector3(x * 1.385, f - 0.1, z * 1.385), Vector3(0, 0.3, 0), Vector3i(2, 1, 2), 0.03, 0.25)
			D.box("rust", Vector3(0.46, 0.16, 0.46), Vector3(x * 1.37, f + 0.42, z * 1.37))
	for k in 3:
		for s in [-1.0, 1.0]:
			var a := 2.7 - k * 0.22; var y := 1.0 + k * 3.3
			for m in [-1.0, 1.0]: A.beam("log", Vector3(-a * m, y, s * a), Vector3(a * 0.93 * m, y + 3.2, s * a * 0.93), 0.13, 0.07); A.beam("log", Vector3(s * a, y, -a * m), Vector3(s * a * 0.93, y + 3.2, a * 0.93 * m), 0.07, 0.13)
			A.beam("beam", Vector3(-a, y, s * a), Vector3(a, y, s * a), 0.15, 0.1); A.beam("beam", Vector3(s * a, y, -a), Vector3(s * a, y, a), 0.1, 0.15)
			D.box("rust", Vector3(0.22, 0.22, 0.05), Vector3(0, y + 1.6, s * (a * 0.965 + 0.06)), Vector3(0, 0, 0.78), 0.0); D.box("rust", Vector3(0.05, 0.22, 0.22), Vector3(s * (a * 0.965 + 0.06), y + 1.6, 0), Vector3(0.78, 0, 0), 0.0)
	# the ladder, up to a hatch in the walkway
	for s in [-0.24, 0.24]: A.beam("log", Vector3(1.1 + s, 0.0, 3.35), Vector3(1.1 + s, 11.9, 2.52), 0.07, 0.09)
	for i in 34: var y := 0.35 + i * 0.33; D.rod("log", Vector3(0.86, y, 3.35 - y * 0.0698), Vector3(1.34, y, 3.35 - y * 0.0698), 0.026, 5)
	# walkway and railing
	for s in [-1.0, 1.0]: for i in 2: A.beam("beam", Vector3(-2.75, 10.82, s * (0.9 + i * 1.1)), Vector3(2.75, 10.82, s * (0.9 + i * 1.1)), 0.24, 0.14)
	for i in 22: A.plank("deck", Vector3(0.24, 0.07, 5.6), Vector3(-2.67 + i * 0.254, 11.0, 0), Vector3.ZERO, 0.8)
	for s in [-1.0, 1.0]:
		for i in 5: var q := -2.7 + i * 1.35; A.box("beam", Vector3(0.1, 1.1, 0.1), Vector3(q, 11.55, s * 2.7), Vector3.ZERO, 0.0); if i in [1, 2, 3]: A.box("beam", Vector3(0.1, 1.1, 0.1), Vector3(s * 2.7, 11.55, q), Vector3.ZERO, 0.0)
		for y in [11.55, 12.08]: A.box("log", Vector3(5.6, 0.1, 0.06), Vector3(0, y, s * 2.74)); A.box("log", Vector3(0.06, 0.1, 5.6), Vector3(s * 2.74, y, 0))
	# the room: boards below, windows all around, a roof like a hat
	A.box("dark", Vector3(3.8, 0.9, 3.8), Vector3(0, 11.55, 0), Vector3.ZERO, 0.0)
	for r in 4:
		A.within(Transform3D(Basis(Vector3.UP, r * PI * 0.5), Vector3.ZERO), func():
			for i in 6: A.plank("green", Vector3(4.06, 0.175, 0.05), Vector3(0, 11.14 + i * 0.168, 2.0), Vector3(-0.12, 0, 0), 0.0)
			A.box("cream", Vector3(4.12, 0.08, 0.2), Vector3(0, 12.12, 2.04)); A.box("window", Vector3(3.86, 0.98, 0.02), Vector3(0, 12.62, 1.93), Vector3.ZERO, 0.0)
			for i in 5: A.box("cream", Vector3(0.11 if i in [0, 4] else 0.075, 1.0, 0.1), Vector3(-1.94 + i * 0.97, 12.62, 1.97), Vector3.ZERO, 0.0)
			A.box("cream", Vector3(3.9, 0.045, 0.06), Vector3(0, 12.66, 1.95), Vector3.ZERO, 0.0); A.box("cream", Vector3(4.12, 0.14, 0.14), Vector3(0, 13.14, 1.98))
			for i in 7: var w := 5.3 - i * 0.74; A.box("roofgreen", Vector3(w, 0.05, 0.5), Vector3(0, 13.28 + i * 0.135, 2.42 - i * 0.37), Vector3(0.28, 0, 0), 0.0)
			for i in 6: D.box("beam", Vector3(0.09, 0.13, 0.75), Vector3(-2.1 + i * 0.84, 13.2, 2.32), Vector3(0.3, 0, 0), 0.0))
	A.box("roofgreen", Vector3(0.5, 0.12, 0.5), Vector3(0, 14.24, 0)); A.rod("steel", Vector3(0, 14.2, 0), Vector3(0, 15.6, 0), 0.025, 6, 0.008); A.lathe("rust", [Vector2(0, -0.06), Vector2(0.06, 0), Vector2(0, 0.06)], Vector3(0, 15.0, 0), Vector3.UP, 8)
	# somebody keeps watch here: a chair, field glasses, a bucket on a rope, a coat of wool to dry
	D.within(Transform3D(Basis(Vector3.UP, 0.5), Vector3(-1.3, 11.04, 2.38)), func():
		for s in [-1.0, 1.0]: D.box("log", Vector3(0.05, 0.46, 0.05), Vector3(s * 0.2, 0.23, 0.18), Vector3.ZERO, 0.0); D.box("log", Vector3(0.05, 0.95, 0.05), Vector3(s * 0.2, 0.47, -0.18), Vector3(-0.1, 0, 0), 0.0)
		D.box("log", Vector3(0.46, 0.04, 0.42), Vector3(0, 0.46, 0)); for y in [0.66, 0.84]: D.box("log", Vector3(0.44, 0.09, 0.025), Vector3(0, y, -0.2)))
	D.rod("beam", Vector3(2.3, 11.9, -2.0), Vector3(3.5, 12.5, -2.0), 0.06, 6); D.rod("rope", Vector3(3.42, 12.44, -2.0), Vector3(3.42, 7.4, -2.0), 0.014, 4); D.lathe("zinc", [Vector2(0.0, 0), Vector2(0.13, 0), Vector2(0.18, 0.3), Vector2(0.16, 0.3), Vector2(0.12, 0.05), Vector2(0, 0.05)], Vector3(3.42, 7.05, -2.0), Vector3.UP, 10); D.ring("iron", Vector3(3.42, 7.33, -2.0), Vector3.BACK, 0.17, 0.008, 12, 4)
	D.box("wool", Vector3(0.9, 0.5, 0.025), Vector3(1.3, 11.86, -2.76), Vector3(0.04, 0, 0), 0.0); _lantern(D, Vector3(-2.7, 12.95, 2.7)); D.rod("iron", Vector3(-2.7, 12.05, 2.7), Vector3(-2.7, 12.98, 2.7), 0.012, 5)
	for i in 4: D.rock("stone", _on(-2.2 + i * 1.5, -2.9 + (i % 2) * 0.5, 0.08), Vector3(0.5, 0.34, 0.45) * D.rnd.randf_range(0.7, 1.2))

static func _summit(n: Node3D, A: Craft, D: Craft) -> void:
	var c := _on(3, 0)      # a pile of stones around a pole
	for ring_ in 4:
		var k: int = [9, 7, 5, 3][ring_]; var r: float = [0.85, 0.58, 0.36, 0.14][ring_]
		for i in k: var a := TAU * i / k + ring_ * 0.4; A.rock("stone" if (i + ring_) % 3 else "stonedark", Vector3(3 + cos(a) * r, (_g(3 + cos(a) * r, sin(a) * r) + 0.12) if ring_ == 0 else c.y + 0.16 + ring_ * 0.32, sin(a) * r), Vector3(0.68, 0.46, 0.6) * (1.0 - ring_ * 0.1))
	A.rock("stone", c + Vector3(0.05, 1.3, 0), Vector3(0.62, 0.28, 0.5)); A.rod("steel", c, c + Vector3(0, 6, 0), 0.055, 8, 0.04); A.lathe("yellow", [Vector2(0, -0.08), Vector2(0.08, 0), Vector2(0, 0.08)], c + Vector3(0, 6.06, 0), Vector3.UP, 10)
	A.sheet("flag", 10, 4, func(u: float, v: float) -> Vector3: return c + Vector3(0.05 + u * 1.65, 5.88 - v * (0.95 - u * 0.12) - u * 0.05, 0.0), 0.012)
	D.rod("rope", c + Vector3(0.07, 1.6, 0), c + Vector3(0.07, 5.9, 0), 0.008, 4); D.box("iron", Vector3(0.1, 0.05, 0.04), c + Vector3(0.05, 1.65, 0))
	for k in 3: var a := TAU * k / 3.0 + 0.5; D.rod("steel", c + Vector3(cos(a) * 0.05, 4.4, sin(a) * 0.05), _on(3 + cos(a) * 1.25, sin(a) * 1.25, 0.1), 0.007, 4); D.box("iron", Vector3(0.05, 0.4, 0.05), _on(3 + cos(a) * 1.25, sin(a) * 1.25, 0.06), Vector3(0.3, a, 0), 0.0)
	# left by those who came before: a tin box for names, worn boots, a rope and an ice axe
	D.box("zinc", Vector3(0.34, 0.2, 0.22), c + Vector3(0.62, 0.62, 0.62), Vector3(0.1, 0.5, 0.05), 0.012); D.box("red", Vector3(0.36, 0.05, 0.24), c + Vector3(0.63, 0.74, 0.62), Vector3(0.1, 0.5, 0.05), 0.01)
	for s in [0.0, 1.0]: D.within(Transform3D(Basis(Vector3.UP, 0.7 + s * 0.35), _on(2.2 + s * 0.25, 1.15, 0.0)), func(): D.box("logdark", Vector3(0.1, 0.09, 0.28), Vector3(0, 0.045, 0.05), Vector3.ZERO, 0.03); D.rod("logdark", Vector3(0, 0.05, -0.04), Vector3(0, 0.26, -0.05), 0.055, 8); D.box("black", Vector3(0.11, 0.025, 0.3), Vector3(0, 0.0, 0.05), Vector3.ZERO, 0.0))
	D.rod("fresh", c + Vector3(-0.95, 0.06, 0.35), c + Vector3(-0.7, 0.95, 0.12), 0.017, 6); D.beam("steel", c + Vector3(-0.9, 0.98, 0.2), c + Vector3(-0.5, 0.9, 0.06), 0.03, 0.02)
	for k in 3: D.ring("orange", c + Vector3(0.5, 0.86 + k * 0.03, -0.35), Vector3(0.1 * k, 1, 0.1), 0.19 - k * 0.012, 0.018, 14, 5)
	for k in 9: var a := k * 0.72 + 0.3; var q := D.rnd.randf_range(1.2, 2.0); D.rock("stone", _on(3 + cos(a) * q, sin(a) * q, 0.05), Vector3(0.4, 0.26, 0.34) * D.rnd.randf_range(0.6, 1.2))

static func _mine(n: Node3D, A: Craft, D: Craft) -> void:
	for x in [-1.8, 1.8]: A.box("beam", Vector3(0.42, 3.3, 0.42), Vector3(x, 1.5, 0), Vector3(0, 0, signf(x) * 0.015), 0.03); _solid(n, Vector3(0.4, 3.2, 0.4), Vector3(x, 1.5, 0)); A.beam("log", Vector3(x * 0.96, 2.15, 0.02), Vector3(x * 0.5, 3.0, 0.02), 0.18, 0.18)
	A.box("beam", Vector3(4.7, 0.46, 0.5), Vector3(0, 3.2, 0), Vector3(0, 0, 0.012), 0.03); _solid(n, Vector3(4.6, 0.45, 0.5), Vector3(0, 3.2, 0)); for x in [-1.8, 0.0, 1.8]: A.trunk("logdark", Vector3(x, 3.52, 0.42), Vector3(x, 3.5, -1.2), 0.14)
	for i in 8: A.plank("grey", Vector3(0.56, 0.06, 1.1), Vector3(-2.0 + i * 0.57, 3.67, -0.1), Vector3(0.12, 0, 0), 1.0)
	# the way in goes back into the dark: frames, boards behind them and rails
	for k in 4:
		var z := -0.9 - k * 1.05
		for s in [-1.0, 1.0]: A.box("logdark", Vector3(0.24, 3.0, 0.24), Vector3(s * 1.62, 1.5, z)); A.box("dark", Vector3(0.05, 3.2, 1.1), Vector3(s * 1.83, 1.5, z + 0.5), Vector3.ZERO, 0.0); for y in 5: A.box("greydark", Vector3(0.05, 0.42, 1.06), Vector3(s * 1.76, 0.35 + y * 0.6, z + 0.5), Vector3(A.rnd.randf_range(-0.03, 0.03), 0, 0), 0.0)
		A.box("logdark", Vector3(3.5, 0.24, 0.24), Vector3(0, 3.0, z)); A.box("dark", Vector3(3.7, 0.05, 1.1), Vector3(0, 3.2, z + 0.5), Vector3.ZERO, 0.0); for x in 5: A.box("greydark", Vector3(0.5, 0.05, 1.06), Vector3(-1.4 + x * 0.7, 3.14, z + 0.5), Vector3.ZERO, 0.0)
	A.box("black", Vector3(3.8, 3.4, 0.05), Vector3(0, 1.6, -4.6), Vector3.ZERO, 0.0); A.box("dark", Vector3(3.6, 0.06, 4.6), Vector3(0, 0.02, -2.5), Vector3.ZERO, 0.0); _solid(n, Vector3(8, 4.6, 5), Vector3(0, 1.8, -3.2), Vector3(0.1, 0.1, 0.05))
	# the hill over it, of big broken stones
	A.within(Transform3D(Basis.from_euler(Vector3(0.1, 0.1, 0.05)), Vector3(0, 1.8, -3.2)), func():
		for s in [-1.0, 1.0]: A.rough("stonedark", Vector3(2.1, 5.2, 5.1), Vector3(s * 2.98, -0.3, 0.0), Vector3(0, s * 0.03, 0), Vector3i(2, 4, 4), 0.07, 0.12); A.rough("stone", Vector3(1.5, 2.6, 1.7), Vector3(s * 3.35, -1.2, 1.75), Vector3(0.05, s * 0.3, s * -0.05), Vector3i(2, 2, 2), 0.09, 0.15); A.rough("stone", Vector3(1.3, 1.5, 1.4), Vector3(s * 3.0, 0.95, 2.05), Vector3(0.1, s * 0.5, 0), Vector3i(2, 2, 2), 0.1)
		A.rough("stonedark", Vector3(6.9, 1.4, 4.9), Vector3(0, 2.15, -0.05), Vector3.ZERO, Vector3i(5, 1, 4), 0.09, 0.14); A.rough("stone", Vector3(2.9, 1.1, 2.0), Vector3(-1.3, 2.7, 1.0), Vector3(0, 0.3, 0.06), Vector3i(3, 2, 2), 0.1, 0.2); A.rough("stone", Vector3(2.4, 0.9, 1.9), Vector3(1.8, 2.7, 0.5), Vector3(0, -0.4, -0.04), Vector3i(3, 2, 2), 0.1, 0.2); A.rough("stonedark", Vector3(7.6, 4.8, 0.8), Vector3(0, 0, -2.2), Vector3.ZERO, Vector3i(5, 4, 1), 0.12)
		for i in 7: A.rock("stone", Vector3(-3.2 + i * 1.1, 2.5 + (i % 3) * 0.15, -1.2 + (i % 2) * 1.6), Vector3(1.4, 0.9, 1.2) * A.rnd.randf_range(0.7, 1.1)))
	for i in 9: var s := -1.0 if i % 2 == 0 else 1.0; D.rock("stone" if i % 3 else "ore", _on(s * D.rnd.randf_range(2.3, 4.1), 0.2 + D.rnd.randf() * 1.3, 0.1), Vector3(0.6, 0.45, 0.55) * D.rnd.randf_range(0.5, 1.1))
	# rails, sleepers and the cart
	var rail := func(x: float, z: float) -> Vector3: return Vector3(x, maxf(_g(0, z), _g(x * 2.0, z)) + 0.1 if z > 0.0 else 0.13, z)      # it follows the ground
	for x in [-0.5, 0.5]: for k in 12: var a: Vector3 = rail.call(x, -4.0 + k * 1.05); var b: Vector3 = rail.call(x, -2.95 + k * 1.05); A.beam("rust", a, b, 0.045, 0.09, 0.0); A.beam("rust", a - Vector3(0, 0.04, 0), b - Vector3(0, 0.04, 0), 0.1, 0.02, 0.0)
	for k in 12: D.plank("greydark", Vector3(1.7, 0.1, 0.24), rail.call(0.0, -3.9 + k * 1.1) - Vector3(0, 0.08, 0), Vector3(0, D.rnd.randf_range(-0.05, 0.05), 0), 1.0)
	A.within(Transform3D(Basis(), Vector3(0, 0.8, 5.5)), func():
		A.box("rust", Vector3(0.96, 0.05, 1.56), Vector3(0, -0.36, 0)); for s in [-1.0, 1.0]: A.box("rust", Vector3(0.045, 0.72, 1.7), Vector3(s * 0.52, 0.03, 0), Vector3(0, 0, s * -0.08)); A.box("rust", Vector3(1.06, 0.72, 0.045), Vector3(0, 0.03, s * 0.82), Vector3(s * 0.05, 0, 0)); A.box("iron", Vector3(0.08, 0.07, 1.78), Vector3(s * 0.55, 0.38, 0)); A.box("iron", Vector3(1.18, 0.07, 0.08), Vector3(0, 0.38, s * 0.85))
		for s in [-1.0, 1.0]: for z in [-0.4, 0.0, 0.4]: D.box("iron", Vector3(0.05, 0.7, 0.06), Vector3(s * 0.555, 0.02, z), Vector3(0, 0, s * -0.08), 0.0)
		A.box("dark", Vector3(0.7, 0.13, 1.5), Vector3(0, -0.44, 0), Vector3.ZERO, 0.0); for z in [-0.52, 0.52]: for s in [-1.0, 1.0]: A.lathe("iron", [Vector2(0, -0.05), Vector2(0.2, -0.05), Vector2(0.2, -0.03), Vector2(0.165, -0.02), Vector2(0.165, 0.04), Vector2(0.05, 0.06), Vector2(0, 0.06)], Vector3(s * 0.52, rail.call(0.5, 5.5 + z).y + 0.21 - 0.8, z), Vector3(s, 0, 0), 14)
		for i in 11: A.rock("ore" if i % 3 == 0 else "stonedark", Vector3(A.rnd.randf_range(-0.33, 0.33), 0.34 + A.rnd.randf() * 0.1, -0.62 + i * 0.124), Vector3(0.42, 0.34, 0.38) * A.rnd.randf_range(0.7, 1.1))); _solid(n, Vector3(1.1, 0.8, 1.7), Vector3(0, 0.8, 5.5))
	# tools at the door and a lantern on the beam
	D.rod("fresh", Vector3(2.12, 0.0, 0.42), Vector3(2.02, 1.05, 0.24), 0.02, 6); D.tube("iron", [Vector3(1.76, 0.92, 0.3), Vector3(2.02, 1.06, 0.24), Vector3(2.3, 0.96, 0.22)], 0.02, 5); D.rod("fresh", Vector3(-2.2, 0.0, 0.5), Vector3(-2.08, 1.2, 0.25), 0.02, 6); D.box("zinc", Vector3(0.24, 0.32, 0.02), Vector3(-2.215, 0.1, 0.53), Vector3(-0.2, 0, 0.1), 0.006)
	_lantern(D, Vector3(-0.9, 2.94, 0.3)); D.rod("iron", Vector3(-0.9, 2.94, 0.3), Vector3(-0.9, 3.0, 0.2), 0.008, 4); Craft.light(n, Vector3(-0.9, 2.5, 0.8), 9.0, 2.0); _barrel(D, _on(-2.75, 0.62, -0.03), 0.27, 0.72)

static func _plane(n: Node3D, A: Craft, D: Craft) -> void:
	_solid(n, Vector3(1.3, 1.4, 6.5), Vector3(0, 0.8, 0), Vector3(0.12, 0, 0.2))
	# the body: nose at -z, half sunk in the ground, tail up
	A.within(Transform3D(Basis.from_euler(Vector3(0.12, 0, 0.2)), Vector3(0, 0.8, 0)), func():
		A.loft("cream", [[-2.0, 0, 0.0, 0.62, 0.66], [-1.2, 0, 0.05, 0.66, 0.72], [0.4, 0, 0.05, 0.65, 0.72], [1.4, 0, 0.02, 0.52, 0.56], [2.6, 0, 0.06, 0.3, 0.36], [3.35, 0, 0.12, 0.13, 0.2]], 16, 0.6); A.loft("red", [[-3.12, 0, -0.06, 0.36, 0.38], [-3.0, 0, -0.06, 0.47, 0.5], [-2.3, 0, -0.03, 0.57, 0.6], [-1.99, 0, -0.01, 0.632, 0.67]], 16, 0.45)
		A.loft("red", [[-1.96, 0, -0.18, 0.635, 0.13], [0.4, 0, -0.18, 0.668, 0.13], [1.4, 0, -0.12, 0.537, 0.11], [2.6, 0, 0.0, 0.312, 0.08], [3.3, 0, 0.08, 0.142, 0.06]], 16, 0.9)
		# cabin windows, door, exhaust, cooling slots
		A.loft("glass", [[-2.02, 0, 0.46, 0.4, 0.12], [-1.62, 0, 0.44, 0.555, 0.36], [-1.1, 0, 0.42, 0.6, 0.42], [-0.6, 0, 0.42, 0.58, 0.38]], 16, 0.55); for x in [-0.42, 0.0, 0.42]: A.tube("cream", [Vector3(x * 0.8, 0.585, -2.0), Vector3(x, 0.805 - absf(x) * 0.09, -1.62), Vector3(x * 1.08, 0.85 - absf(x) * 0.09, -1.1)], 0.018, 5)
		for s in [-1.0, 1.0]: for q in [[-0.95, 0.72], [-0.12, 0.62], [0.62, 0.5]]: A.box("glass", Vector3(0.03, 0.36, q[1]), Vector3(s * 0.642, 0.32, q[0]), Vector3(0, 0, s * 0.16), 0.0); A.box("steel", Vector3(0.012, 0.42, q[1] + 0.07), Vector3(s * 0.636, 0.32, q[0]), Vector3(0, 0, s * 0.16), 0.0)
		for s in [-1.0, 1.0]: D.tube("dark", [Vector3(s * 0.67, 0.5, -0.52), Vector3(s * 0.69, 0.1, -0.54), Vector3(s * 0.64, -0.42, -0.5), Vector3(s * 0.64, -0.42, 0.24), Vector3(s * 0.69, 0.1, 0.24), Vector3(s * 0.67, 0.5, 0.22)], 0.008, 4); D.box("steel", Vector3(0.03, 0.03, 0.12), Vector3(s * 0.7, 0.0, 0.1), Vector3.ZERO, 0.0); D.tube("rust", [Vector3(s * 0.3, -0.45, -2.6), Vector3(s * 0.42, -0.62, -2.4), Vector3(s * 0.42, -0.66, -2.0)], 0.04, 6)
		for i in 5: D.box("dark", Vector3(0.6, 0.03, 0.02), Vector3(0, 0.12 - i * 0.075, -3.125), Vector3.ZERO, 0.0)
		# propeller with bent blades
		A.lathe("steel", [Vector2(0.13, 0), Vector2(0.11, 0.12), Vector2(0.0, 0.26)], Vector3(0, -0.02, -3.12), Vector3.FORWARD, 12); A.tube("steel", [Vector3(0, 0, -3.2), Vector3(0.35, 0.45, -3.2), Vector3(0.62, 0.8, -3.06), Vector3(0.75, 0.98, -2.8)], 0.045, 5); A.tube("steel", [Vector3(0, 0, -3.2), Vector3(-0.3, -0.4, -3.22), Vector3(-0.42, -0.56, -3.1)], 0.045, 5)
		# tail wing and fin, their front edges rounded
		A.within(Transform3D(Basis(Vector3.RIGHT, 0.0), Vector3(0, 0.22, 3.05)), func(): _wing(A, "red", 3.4, 0.8, 0.09); A.slab("red", PackedVector2Array([Vector2(-0.45, 0.0), Vector2(0.1, 1.15), Vector2(0.48, 1.2), Vector2(0.52, 0.0)]), [Vector2(0, 0.045)], 0.02); A.slab("cream", PackedVector2Array([Vector2(-0.1, 0.55), Vector2(0.05, 0.86), Vector2(0.505, 0.86), Vector2(0.512, 0.55)]), [Vector2(0, 0.049)], 0.004)))
	# the big wing on top: whole on one side, broken with its ribs showing on the other
	A.within(Transform3D(Basis.from_euler(Vector3(0, 0.1, -0.2)), Vector3(1.0, 1.5, -0.8)), func():
		A.within(Transform3D(Basis(), Vector3(-2.2, 0, 0)), func(): _wing(A, "red", 5.6, 1.5, 0.17)); A.within(Transform3D(Basis(), Vector3(-3.4, 0, 0)), func(): A.box("cream", Vector3(0.7, 0.185, 1.42), Vector3(0, 0, 0.02), Vector3.ZERO, 0.0))
		A.within(Transform3D(Basis(), Vector3(1.6, 0, 0)), func(): _wing(A, "red", 2.0, 1.5, 0.17))
		for i in 5: A.within(Transform3D(Basis(Vector3.BACK, -0.05 * i), Vector3(2.8 + i * 0.46, -0.012 * i * i, 0)), func(): A.box("fresh", Vector3(0.03, 0.14, 1.36), Vector3.ZERO, Vector3.ZERO, 0.0))
		for z in [-0.45, 0.32]: A.tube("fresh", [Vector3(2.5, 0, z), Vector3(3.6, -0.05, z), Vector3(4.9, -0.24, z)], 0.035, 5)
		A.sheet("canvas", 5, 4, func(u: float, v: float) -> Vector3: return Vector3(2.55 + u * 1.7 - v * v * 0.7 * u, 0.09 - 0.12 * u - 0.05 * sin(v * 9.0) * u, -0.6 + v * 1.05), 0.01); D.sheet("canvas", 3, 4, func(u: float, v: float) -> Vector3: return Vector3(3.9 + u * 0.5, -0.14 - v * 0.7, -0.2 + u * 0.3 + sin(v * 5.0) * 0.06), 0.01))
	for s in [-1.0, 1.0]: A.beam("steel", Vector3(s * 0.62 + (0.16 if s > 0 else -0.05), 0.6, -0.9), Vector3(s * 2.3 + 0.3, 1.5 - (s * 2.3 - 0.7) * 0.2, -0.85), 0.11, 0.035)
	# a wheel that came off, a crate of cargo, a seat thrown clear, grass has grown back over the scar
	D.within(Transform3D(Basis.from_euler(Vector3(0.12, 0.3, 1.45)), _on(-1.75, -2.35, 0.1)), func(): D.ring("rubber", Vector3.ZERO, Vector3.RIGHT, 0.24, 0.085, 18, 8); D.lathe("steel", [Vector2(0, -0.08), Vector2(0.17, -0.07), Vector2(0.17, 0.07), Vector2(0, 0.08)], Vector3.ZERO, Vector3.RIGHT, 12))
	D.within(Transform3D(Basis.from_euler(Vector3(0.1, 0.4, -0.1)), _on(1.9, 1.7, 0.17)), func(): D.box("log", Vector3(0.62, 0.42, 0.46), Vector3.ZERO, Vector3.ZERO, 0.01); for x in [-0.24, 0.24]: D.box("beam", Vector3(0.07, 0.45, 0.49), Vector3(x, 0, 0), Vector3.ZERO, 0.0))
	D.within(Transform3D(Basis.from_euler(Vector3(-0.5, 2.2, 0.1)), _on(-1.9, 0.9, 0.18)), func(): D.box("logdark", Vector3(0.46, 0.1, 0.44), Vector3.ZERO, Vector3.ZERO, 0.04); D.box("logdark", Vector3(0.44, 0.55, 0.09), Vector3(0, 0.3, -0.22), Vector3(-0.15, 0, 0), 0.04); D.box("orange", Vector3(0.05, 0.02, 0.45), Vector3(0.1, 0.06, 0), Vector3.ZERO, 0.0))
	for i in 6: D.rock("soil", _on(-0.7 + (i % 3) * 0.7, -3.6 - (i / 3) * 0.5, -0.02), Vector3(0.7, 0.3, 0.55) * D.rnd.randf_range(0.7, 1.2))
## A wing along x with a round front edge at -z and a thin back edge.
static func _wing(A: Craft, m: String, span: float, deep: float, thick: float) -> void:
	var p := PackedVector2Array([Vector2(-deep * 0.5, 0.0), Vector2(-deep * 0.46, thick * 0.36), Vector2(-deep * 0.3, thick * 0.56), Vector2(0.0, thick * 0.46), Vector2(deep * 0.5, thick * 0.06), Vector2(deep * 0.5, -thick * 0.06), Vector2(0.0, -thick * 0.36), Vector2(-deep * 0.34, -thick * 0.4), Vector2(-deep * 0.46, -thick * 0.26)])
	A.slab(m, p, [Vector2(0, span * 0.5)], minf(0.03, thick * 0.05)); A.box("dark", Vector3(span * 0.96, 0.008, 0.012), Vector3(0, thick * 0.27, deep * 0.22), Vector3(0.12, 0, 0), 0.0)

static func _mast(n: Node3D, A: Craft, D: Craft) -> void:
	var p := func(a: int, y: float) -> Vector3: return Vector3(cos(a * 2.094) * 0.7, y, sin(a * 2.094) * 0.7)
	for a in 3: A.rough("concrete", Vector3(0.55, 0.7, 0.55), p.call(a, -0.03), Vector3.ZERO, Vector3i(1, 1, 1), 0.03, 0.1)
	for k in 12:
		var m := "red" if (k / 2) % 2 == 0 else "white"; var y := k * 1.8
		for a in 3:
			A.rod(m, p.call(a, y - (0.4 if k == 0 else 0.0)), p.call(a, y + 1.8), 0.05, 6); A.rod(m, p.call(a, y), p.call(a + 1, y + 1.8), 0.028, 5); A.rod(m, p.call(a, y + 1.8), p.call(a + 1, y + 1.8), 0.026, 5); D.rod(m, p.call(a + 1, y), p.call(a, y + 1.8), 0.02, 4)
			if k % 2 == 1: D.box("steel", Vector3(0.17, 0.05, 0.17), p.call(a, y + 1.8), Vector3.ZERO, 0.0)
	for i in 60: D.rod("steel", Vector3(-0.5, 0.5 + i * 0.35, -0.13), Vector3(-0.5, 0.5 + i * 0.35, 0.13), 0.012, 4)
	A.rod("white", Vector3(0, 21.4, 0), Vector3(0, 24.4, 0), 0.045, 6, 0.02); A.lathe("beacon", [Vector2(0.0, 0.0), Vector2(0.17, 0.0), Vector2(0.17, 0.2), Vector2(0.09, 0.32), Vector2(0, 0.34)], Vector3(0.3, 21.62, 0.1), Vector3.UP, 10); for a in 3: A.lathe("beacon", [Vector2(0, -0.12), Vector2(0.1, -0.08), Vector2(0.1, 0.08), Vector2(0, 0.12)], p.call(a, 10.9) * Vector3(1.18, 1, 1.18), Vector3.UP, 8)
	# dishes and drums that look over the valley
	for q in [[18.6, 0.6, 0.62], [15.6, 2.7, 0.5], [13.4, -1.3, 0.42]]:
		var way := Vector3(sin(q[1]), -0.05, cos(q[1])).normalized(); var at: Vector3 = Vector3(0, q[0], 0) + way * 0.85; A.lathe("cream", [Vector2(q[2], 0.24), Vector2(q[2] * 0.96, 0.27), Vector2(q[2] * 0.7, 0.12), Vector2(q[2] * 0.35, 0.03), Vector2(0, 0.0), Vector2(0, -0.04), Vector2(q[2] * 0.4, -0.02), Vector2(q[2] * 0.75, 0.08), Vector2(q[2], 0.24)], at, way, 18); A.rod("steel", at, at + way * 0.42, 0.014, 5); A.lathe("coat", [Vector2(0, 0), Vector2(0.05, 0.0), Vector2(0.05, 0.09), Vector2(0, 0.09)], at + way * 0.4, way, 8); A.rod("steel", at, Vector3(0, q[0], 0) + way * 0.3, 0.04, 6)
	for q in [[16.9, 1.7], [12.2, 0.2]]: A.rod("white", Vector3(sin(q[1]) * 0.95, q[0], cos(q[1]) * 0.95), Vector3(sin(q[1]) * 0.95, q[0] + 1.7, cos(q[1]) * 0.95), 0.05, 6); A.rod("steel", Vector3(0, q[0] + 0.3, 0), Vector3(sin(q[1]) * 0.95, q[0] + 0.3, cos(q[1]) * 0.95), 0.025, 5)
	# the hut with the radio in it
	_solid(n, Vector3(2.4, 2.2, 2), Vector3(3.5, 1.0, 0)); _solid(n, Vector3(1.4, 8, 1.4), Vector3(0, 4, 0))
	A.box("concrete", Vector3(2.7, 0.8, 2.3), Vector3(3.5, -0.25, 0), Vector3.ZERO, 0.03); A.box("dark", Vector3(2.3, 2.0, 1.9), Vector3(3.5, 1.0, 0), Vector3.ZERO, 0.0)
	for s in [-1.0, 1.0]: A.waves("zinc", Vector3(3.5 - s * 1.18, 0.12, s * 0.98), Vector3(s * 2.36, 0, 0), Vector3(0, 1.96, 0), 0.16, 0.016); A.waves("zinc", Vector3(3.5 + s * 1.18, 0.12, s * 0.98), Vector3(0, 0, -s * 1.96), Vector3(0, 1.96, 0), 0.16, 0.016)
	for x in [-1.0, 1.0]: for z in [-1.0, 1.0]: A.box("coat", Vector3(0.09, 2.0, 0.09), Vector3(3.5 + x * 1.18, 1.1, z * 0.98), Vector3.ZERO, 0.0)
	A.box("roofgreen", Vector3(2.75, 0.1, 2.4), Vector3(3.5, 2.14, 0), Vector3(0.05, 0, 0), 0.02); A.box("green", Vector3(0.84, 1.75, 0.06), Vector3(3.9, 1.02, 1.02)); A.box("coat", Vector3(0.94, 0.07, 0.09), Vector3(3.9, 1.93, 1.02)); D.box("steel", Vector3(0.05, 0.14, 0.05), Vector3(3.58, 1.0, 1.07)); D.box("yellow", Vector3(0.24, 0.22, 0.01), Vector3(3.9, 1.5, 1.055), Vector3.ZERO, 0.0); for i in 5: D.box("coat", Vector3(0.44, 0.03, 0.05), Vector3(2.85, 1.5 + i * 0.065, 1.01), Vector3(0.5, 0, 0), 0.0)
	D.box("steel", Vector3(0.36, 0.5, 0.16), Vector3(2.8, 0.95, 1.04)); D.tube("coat", [Vector3(2.8, 1.2, 1.06), Vector3(2.8, 2.05, 1.06), Vector3(2.6, 2.3, 0.6)], 0.018, 5); for z in [-0.12, 0.0, 0.12]: D.tube("black", [Vector3(2.35, 1.95, z), Vector3(1.4, 2.35, z), Vector3(0.55, 2.35, z * 0.6), Vector3(0.4, 3.2, z * 0.5)], 0.018, 5)
	_lantern(D, Vector3(4.55, 1.98, 1.2)); Craft.light(n, Vector3(4.5, 1.8, 1.7), 7.0, 1.5)
	for y in 3: D.box("zinc", Vector3(0.55, 0.18, 0.03), Vector3(3.5, 2.3, 0) + Vector3(-0.6 + y * 0.6, 0.05, 0.3), Vector3(-0.8, 0, 0), 0.0)      # sun panels

static func _wagon(n: Node3D, A: Craft, D: Craft) -> void:
	_solid(n, Vector3(1.6, 0.6, 3.4), Vector3(0, 1.0, 0), Vector3(0, 0, 0.12))
	A.within(Transform3D(Basis(Vector3.BACK, 0.12), Vector3(0, 1.0, 0)), func():
		for i in 6: A.plank("grey", Vector3(0.255, 0.05, 3.4), Vector3(-0.66 + i * 0.264, -0.26, 0), Vector3.ZERO, 1.0)
		for s in [-1.0, 1.0]:
			for i in 3: A.plank("grey", Vector3(0.045, 0.19, 3.5), Vector3(s * (0.77 + i * 0.012), -0.16 + i * 0.2, 0), Vector3.ZERO, 1.0); A.plank("grey", Vector3(1.56, 0.19, 0.045), Vector3(0, -0.16 + i * 0.2, s * 1.69), Vector3.ZERO, 1.0)
			for z in [-1.4, -0.45, 0.5, 1.45]: A.box("greydark", Vector3(0.05, 0.74, 0.09), Vector3(s * 0.83, 0.02, z)); D.box("rust", Vector3(0.012, 0.05, 0.12), Vector3(s * 0.86, 0.22, z), Vector3.ZERO, 0.0)
		A.box("greydark", Vector3(0.12, 0.12, 3.0), Vector3(0, -0.38, 0)); A.box("greydark", Vector3(1.0, 0.1, 0.24), Vector3(0, -0.28, -1.2), Vector3.ZERO, 0.0)
		# hoops, and what the wind left of the cloth
		for k in 4:
			var z := -1.4 + k * 0.95; var p := []; for i in 9: var a := PI * i / 8.0; p.append(Vector3(cos(a) * (0.82 - 0.06 * sin(a)), 0.3 + pow(sin(a), 0.75) * 1.24, z))
			if k == 3: p = p.slice(0, 6)
			A.tube("log", p, 0.026, 6)
		A.tube("log", [Vector3(0, 1.57, -1.62), Vector3(0.02, 1.57, 0.4), Vector3(0.05, 1.53, 0.75)], 0.022, 5)
		var cloth := func(z0: float, z1: float, a0: float, a1: float, sag: float) -> void: A.sheet("canvas", 8, 6, func(u: float, v: float) -> Vector3: var a := PI * lerpf(a0, a1, u); var q := sin(v * PI) * sag; return Vector3(cos(a) * (0.86 - 0.06 * sin(a) - q), 0.31 + pow(maxf(sin(a), 0.0), 0.75) * (1.27 - q) - (0.03 * sin(v * 17.0 + u * 5.0)), lerpf(z0, z1, v) + 0.06 * sin(u * 11.0) * (1.0 if v > 0.9 else 0.0)), 0.012)
		cloth.call(-1.52, -0.45, 0.0, 1.0, 0.07); cloth.call(-0.45, 0.5, 0.2, 1.0, 0.09); cloth.call(0.5, 1.2, 0.62, 1.0, 0.05); D.sheet("canvas", 3, 5, func(u: float, v: float) -> Vector3: return Vector3(0.63 + 0.12 * v + sin(v * 6.0) * 0.05, 1.05 - v * 0.75, -0.4 + u * 0.55 + 0.1 * v), 0.012)
		# inside: a chest, sacks, a barrel
		D.box("deck", Vector3(0.62, 0.36, 0.42), Vector3(-0.3, 0.0, 1.15), Vector3(0, 0.1, 0), 0.015); D.lathe("deck", [Vector2(0, -0.31), Vector2(0.21, -0.31), Vector2(0.21, 0.31), Vector2(0, 0.31)], Vector3(-0.3, 0.17, 1.15), Vector3(1, 0, -0.1), 12); for x in [-0.18, 0.18]: D.box("rust", Vector3(0.05, 0.4, 0.45), Vector3(-0.3 + x, 0.01, 1.15), Vector3(0, 0.1, 0), 0.0)
		for i in 3: D.box("sack", Vector3(0.4, 0.2, 0.56), Vector3(0.35, -0.12 + (i / 2) * 0.17, 0.2 + (i % 2) * 0.6), Vector3(0, 0.2 * i, 0), 0.08)
		_barrel(D, Vector3(0.38, -0.23, -0.9), 0.26, 0.7))
	# it stands across a steep slope: the back end dug itself into the hill, the front stands on its wheels with stones piled under it
	var ax := _g(0, -1.2) + 0.6; A.rod("greydark", Vector3(-1.05, ax, -1.2), Vector3(1.05, ax, -1.2), 0.06, 7); for x in [-0.45, 0.45]: A.beam("greydark", Vector3(x, ax - 0.05, -1.2), Vector3(x * 0.9, 0.78, -1.2), 0.14, 0.12)
	for s in [-1.0, 1.0]: A.spokes("greydark", Vector3(s * 0.98, ax, -1.2), Vector3(1, 0.1, 0), 0.6, 10, [] if s < 0.0 else [3, 4])
	for i in 9: var x := -0.6 + (i % 3) * 0.55; var z := -0.75 + (i % 2) * 0.3; A.rough("stone" if i % 3 else "stonedark", Vector3(0.6, 0.36, 0.48), _on(x, z, 0.1 + (i / 3) * 0.3), Vector3(0, i * 0.7, 0), Vector3i(2, 1, 2), 0.1)
	A.spokes("greydark", _on(1.12, 0.75, 0.52), Vector3(1, 0.32, 0), 0.6, 10, [6])
	if not _light: var up := Vector3(_g(-1.9, 0.6) - _g(-1.3, 0.6), 0.6, _g(-1.6, 0.3) - _g(-1.6, 0.9)).normalized(); A.spokes("greydark", _on(-1.65, 0.6, 0.08), up, 0.6, 10, [1, 6, 7])
	# the pole for the oxen runs down the hill, a yoke, a lost pot and a flour barrel
	if not _light: A.rod("greydark", Vector3(0, ax, -1.4), _on(0.35, -4.2, 0.1), 0.055, 7, 0.04, "end")
	D.tube("log", [_on(-0.5, -4.0, 0.08), _on(-0.2, -4.05, 0.2), _on(0.2, -4.1, 0.14), _on(0.6, -4.15, 0.22), _on(0.95, -4.2, 0.1)], 0.055, 6); for x in [-0.15, 0.68]: D.ring("rust", _on(x, -4.1, 0.08), Vector3(0.3, 1, 0.4), 0.14, 0.012, 10, 4)
	D.within(Transform3D(Basis(Vector3.RIGHT, 1.45) * Basis(Vector3.UP, 0.3), _on(1.95, -0.6, 0.22)), func(): _barrel(D, Vector3(0, -0.35, 0), 0.26, 0.7)); D.lathe("iron", [Vector2(0, 0), Vector2(0.13, 0.02), Vector2(0.17, 0.12), Vector2(0.15, 0.2), Vector2(0.17, 0.22), Vector2(0.13, 0.2), Vector2(0.12, 0.05), Vector2(0, 0.04)], _on(1.6, -1.7, 0.0), Vector3(0.3, 1, -0.3), 10)

static func _stones(n: Node3D, A: Craft, D: Craft) -> void:
	for k in 9:
		var at := Vector3(cos(TAU * k / 9) * 8, 1.3, sin(TAU * k / 9) * 8); var rot := Vector3(0.06 * sin(k), -TAU * k / 9 + PI * 0.5, 0.05); var high := 3.4 + sin(k * 3.0); _solid(n, Vector3(1.2, high, 0.7), at, rot)
		A.rough("stone" if k % 3 else "stonedark", Vector3(1.32, high + 0.5, 0.8), at - Vector3(0, 0.2, 0), rot, Vector3i(3, 6, 2), 0.075, 0.2 + 0.12 * absf(sin(k * 1.7)))
		# old marks on the side that looks inward: a spiral, rays or a row of cups
		var t := Transform3D(Basis.from_euler(rot), at); var in_ := -signf((t.basis.z).dot(at)); if k % 3 == 2: continue
		D.within(t * Transform3D(Basis(), Vector3(0, 0.1, in_ * 0.43)), func():
			var p := []
			if k % 3 == 0:
				for i in 26: var a := i * 0.5; p.append(Vector3(cos(a), sin(a), 0) * (0.03 + i * 0.0095))
				D.tube("stonedark", p, 0.017, 4)
			else: D.ring("stonedark", Vector3.ZERO, Vector3.BACK, 0.13, 0.017, 14, 4); for i in 8: var a := TAU * i / 8.0; D.rod("stonedark", Vector3(cos(a), sin(a), 0) * 0.18, Vector3(cos(a), sin(a), 0) * 0.29, 0.015, 4))
		for i in 3: var a := D.rnd.randf() * TAU; D.rock("stone", _on(at.x + cos(a) * 0.95, at.z + sin(a) * 0.95, 0.02), Vector3(0.44, 0.26, 0.36) * D.rnd.randf_range(0.6, 1.2))
	# flat stones in the middle, level with the grass, and a cold little fire
	for i in 7: var a := TAU * i / 7.0; var wide := A.rnd.randf_range(0.75, 1.15); A.rough("stonedark" if i % 2 else "stone", Vector3(wide, 0.16, A.rnd.randf_range(0.8, 1.05)), _on(cos(a) * 1.13, sin(a) * 1.13), Vector3(0, -a + A.rnd.randf_range(-0.4, 0.4), 0), Vector3i(3, 1, 3), 0.06)
	A.rough("stone", Vector3(1.15, 0.12, 1.15), Vector3(0, 0.0, 0), Vector3(0, 0.4, 0), Vector3i(3, 1, 3), 0.03); D.ring("stonedark", Vector3(0, 0.075, 0), Vector3.UP, 0.38, 0.02, 20, 4); D.ring("stonedark", Vector3(0, 0.075, 0), Vector3.UP, 0.2, 0.02, 14, 4)

static func _bigtree(n: Node3D, A: Craft, D: Craft) -> void:
	_solid(n, Vector3(2.4, 8, 2.4), Vector3(0, 3, 0))
	# trunk: wide roots, furrows, and it gets thin toward the top
	var o := A._buf("bark"); var from := o.v.size(); var seg := 16; var rows := [[-1.0, 2.5], [0.0, 1.95], [0.7, 1.55], [1.8, 1.36], [4.0, 1.24], [7.0, 1.08], [11.0, 0.85], [17.0, 0.55], [24.0, 0.28], [30.0, 0.06]]; var p := []
	for q in rows:
		var ring_ := []
		for k in seg: var a := TAU * k / seg; var root := maxf(0.0, 1.0 - (q[0] + 1.0) / 2.6) * 0.42 * sin(a * 5.0 + 0.6); var r: float = q[1] * (1.0 + root + 0.05 * sin(a * 7.0 + q[0] * 0.5)); ring_.append(Vector3(cos(a) * r, q[0], sin(a) * r))
		p.append(ring_)
	for i in rows.size() - 1:
		for k in seg: var j := (k + 1) % seg; var n0: Vector3 = (p[i][k] * Vector3(1, 0, 1)).normalized(); var n1: Vector3 = (p[i][j] * Vector3(1, 0, 1)).normalized(); A.quad(o, p[i][k], p[i][j], p[i + 1][j], p[i + 1][k], n0, n1, n1, n0)
	A.grain = 1; A._done(o, from); A.grain = -1
	for k in 9:      # dead stubs low down
		var a := k * 2.4; var y := 3.4 + k * 0.62; var d := Vector3(cos(a), 0.12, sin(a)); A.rod("bark", d * 0.9 + Vector3(0, y, 0), d * A.rnd.randf_range(1.7, 2.7) + Vector3(0, y, 0), 0.11, 6, 0.04)
	# branches in the style of the woods around it, but many more of them
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = 5
	for k in 11:
		var y := 8.2 + k * 2.05; var R := lerpf(7.6, 1.3, pow(k / 10.0, 0.85)); var s := 17 - k; var turn := r.randf() * TAU; var off := Vector3(r.randf_range(-0.3, 0.3), 0, r.randf_range(-0.3, 0.3)); var g := Color(0.13, 0.27, 0.14).lerp(Color(0.16, 0.31, 0.16), k / 10.0)
		for i in s:
			var a := turn + TAU * i / s; var w := TAU / s; var l := R * r.randf_range(0.82, 1.08); var drop := l * 0.2; var top := off + Vector3(cos(a) * 0.3, y + 1.9 + r.randf() * 0.4, sin(a) * 0.3); var tip := off + Vector3(cos(a) * l, y - drop, sin(a) * l)
			for sd in [-1.0, 1.0]:
				var e := off + Vector3(cos(a + sd * w * 0.62) * l * 0.76, y - drop * 0.15 + 0.35, sin(a + sd * w * 0.62) * l * 0.76); var nn := Vector3(cos(a + sd * 0.35), 0.75, sin(a + sd * 0.35)).normalized(); var c := g.lightened(0.05 * r.randf())
				for v in ([top, e, tip] if sd > 0.0 else [top, tip, e]): st.set_color(c.lightened(0.13) if v == top else c.darkened(0.12) if v == e else c.lightened(0.03)); st.set_normal(nn); st.add_vertex(v)
				var in_ := off + Vector3(cos(a) * l * 0.4, y - 0.1, sin(a) * l * 0.4)      # and their shaded underside
				for v in ([in_, tip, e] if sd > 0.0 else [in_, e, tip]): st.set_color(g.darkened(0.45)); st.set_normal(Vector3(nn.x, -0.4, nn.z).normalized()); st.add_vertex(v)
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/tree.gdshader"); m.set_shader_parameter("sway", 0.002); var i_ := MeshInstance3D.new(); i_.mesh = st.commit(); i_.material_override = m; n.add_child(i_)
	# a hollow at its foot, a swing, hearts and tallies cut by visitors, cones, and somebody's bird house
	D.within(Transform3D(Basis(), Vector3(0.0, 0.0, 1.62)), func():
		var q := PackedVector2Array([Vector2(-0.42, -0.1), Vector2(-0.36, 0.7), Vector2(-0.16, 1.25), Vector2(0.06, 1.42), Vector2(0.24, 1.15), Vector2(0.38, 0.6), Vector2(0.44, -0.1)])
		D.within(Transform3D(Basis.from_euler(Vector3(0, PI * 0.5, 0)) * Basis(Vector3.BACK, 0.17), Vector3(0, 0, 0.08)), func(): D.slab("black", q, [Vector2(0, 0.05)], 0.02)); D.tube("bark", [Vector3(-0.46, -0.1, 0.12), Vector3(-0.4, 0.72, 0.0), Vector3(-0.18, 1.3, -0.12), Vector3(0.06, 1.48, -0.14), Vector3(0.27, 1.2, -0.1), Vector3(0.42, 0.62, 0.02), Vector3(0.48, -0.1, 0.12)], 0.085, 6))
	A.rod("bark", Vector3(0.6, 7.6, 0.7), Vector3(3.6, 7.9, 2.5), 0.24, 7, 0.12); for s in [-0.3, 0.3]: D.rod("rope", Vector3(2.7 + s * 0.85, 7.75, 1.95 + s * 0.5), Vector3(2.7 + s * 0.85, 0.62, 1.95 + s * 0.5), 0.02, 5)
	D.box("log", Vector3(0.78, 0.05, 0.26), Vector3(2.7, 0.6, 1.95), Vector3(0, -0.53, 0)); D.box("log", Vector3(0.3, 0.36, 0.26), Vector3(-1.02, 3.3, 0.98), Vector3(0, -0.8, 0)); D.box("roofgreen", Vector3(0.4, 0.04, 0.24), Vector3(-1.08, 3.52, 0.98), Vector3(0.0, -0.8, 0.5), 0.0); D.lathe("black", [Vector2(0.05, 0), Vector2(0, 0.006)], Vector3(-1.115, 3.34, 1.07), Vector3(-0.72, 0, 0.7), 8)
	for i in 5: D.box("fresh", Vector3(0.018, 0.2, 0.02), Vector3(1.23, 1.6, -0.52 + i * 0.07), Vector3(0.0 if i < 4 else 0.9, 0, 0), 0.0)
	for i in 14: var a := i * 1.9; D.lathe("logdark", [Vector2(0, -0.1), Vector2(0.05, -0.05), Vector2(0.055, 0.0), Vector2(0, 0.12)], _on(cos(a) * (2.6 + 0.2 * i), sin(a) * (2.6 + 0.2 * i), 0.03), Vector3(cos(a * 3.0), 0.15, sin(a * 3.0)), 6)

static func _dock(n: Node3D, A: Craft, D: Craft) -> void:
	_solid(n, Vector3(2.4, 0.2, 13), Vector3(0, 0.05, -6.2))
	for k in 47: A.plank("grey" if k % 4 else "greydark", Vector3(2.42 + 0.1 * A.rnd.randf(), 0.06, 0.262), Vector3(A.rnd.randf_range(-0.03, 0.03), 0.115, 0.3 - k * 0.282), Vector3.ZERO, 1.6)
	for x in [-0.95, 0.95]: A.box("beam", Vector3(0.14, 0.2, 13.0), Vector3(x, -0.02, -6.2)); for k in 24: D.box("rust", Vector3(0.03, 0.012, 0.03), Vector3(x, 0.148, 0.02 - k * 0.564), Vector3.ZERO, 0.0)
	for k in 4:
		var z := -1.0 - k * 3.4; A.box("beam", Vector3(2.5, 0.18, 0.18), Vector3(0, -0.16, z))
		for x in [-1.16, 1.16]:
			A.rod("greydark", Vector3(x, -3, z), Vector3(x, 0.8, z), 0.125, 9, 0.115, "end"); D.lathe("dark", [Vector2(0.13, 0), Vector2(0.137, 0.1), Vector2(0.133, 0.45), Vector2(0.125, 0.5)], Vector3(x, -0.95, z), Vector3.UP, 9)
			if k in [1, 3]: for y in 3: D.ring("rope", Vector3(x, 0.4 + y * 0.045, z), Vector3(0.06, 1, 0), 0.135, 0.024, 12, 5)
	for z in [-2.7, -6.1, -9.5]: D.beam("beam", Vector3(-1.1, -0.2, z - 1.6), Vector3(-1.1, -1.8, z + 1.6), 0.08, 0.05)
	# the rowing boat, tied to a post
	A.within(Transform3D(Basis(Vector3.UP, 0.05), Vector3(2.4, -0.43, -9)), func():
		A.box("log", Vector3(0.78, 0.03, 2.3), Vector3(0, -0.055, 0.25), Vector3.ZERO, 0.0)
		var hull := func(k: float, out: float) -> Callable: return func(u: float, v: float) -> Vector3: var z := (u * 2.0 - 1.0); var w := maxf(0.02, pow(maxf(0.0, 1.0 - pow(maxf(0.0, -z), 2.4)), 0.7) * (1.0 - 0.18 * maxf(0.0, z))) * 0.55 + out; var a := lerpf(-1.0, 1.0, v); return Vector3(signf(a) * w * minf(1.0, pow(absf(a) * 1.5, 0.6)) * (0.72 + 0.28 * absf(a)), -0.2 + k + pow(absf(a), 2.2) * (0.42 + 0.14 * maxf(0.0, -z)), z * 1.55)
		A.sheet("red", 12, 10, hull.call(0.0, 0.0), 0.03)
		for s in [0.0, 1.0]: A.tube("cream", range(13).map(func(i): return hull.call(0.01, 0.01).call(i / 12.0, s)), 0.026, 5)
		A.box("cream", Vector3(0.82, 0.38, 0.04), Vector3(0, 0.03, 1.54)); for z in [-0.75, 0.1, 0.95]: A.box("log", Vector3(0.92 if z > -0.5 else 0.8, 0.035, 0.24), Vector3(0, 0.1, z))
		for i in 7: D.box("fresh", Vector3(0.74, 0.02, 0.03), Vector3(0, -0.032, -0.8 + i * 0.35), Vector3.ZERO, 0.0)
		for s in [-1.0, 1.0]: D.rod("fresh", Vector3(s * 0.12, 0.16, 1.2), Vector3(s * 0.3, 0.2, -1.0), 0.02, 6); D.box("fresh", Vector3(0.12, 0.02, 0.42), Vector3(s * 0.31, 0.2, -1.2), Vector3(0, s * -0.08, 0)); D.ring("iron", Vector3(s * 0.56, 0.3, 0.1), Vector3.BACK, 0.035, 0.008, 8, 4)
		D.tube("rope", [Vector3(0, 0.36, -1.5), Vector3(-0.5, 0.12, -1.75), Vector3(-1.0, 0.5, -2.0), Vector3(-1.2, 0.93, -2.18)], 0.016, 5))
	# a fishing rod, tackle, a bucket, tires for the boat, a stool, a lamp at the end
	D.tube("fresh", [Vector3(-0.8, 0.16, -10.9), Vector3(-0.85, 0.7, -11.9), Vector3(-0.9, 1.15, -12.9), Vector3(-0.92, 1.4, -14.0)], 0.012, 5); D.rod("cream_plain", Vector3(-0.92, 1.4, -14.0), Vector3(-0.94, -0.6, -14.5), 0.003, 3); D.box("green", Vector3(0.42, 0.18, 0.24), Vector3(-0.72, 0.235, -10.4), Vector3(0, 0.3, 0)); D.box("steel", Vector3(0.12, 0.03, 0.03), Vector3(-0.72, 0.34, -10.4), Vector3(0, 0.3, 0), 0.0)
	D.lathe("zinc", [Vector2(0.0, 0), Vector2(0.12, 0), Vector2(0.16, 0.28), Vector2(0.145, 0.28), Vector2(0.11, 0.05), Vector2(0, 0.05)], Vector3(0.7, 0.145, -10.7), Vector3.UP, 10); D.ring("iron", Vector3(0.7, 0.42, -10.7), Vector3(0.3, 0.3, 1), 0.15, 0.007, 12, 4); for z in [-7.9, -10.1]: D.ring("rubber", Vector3(1.33, -0.12, z), Vector3.RIGHT, 0.24, 0.085, 16, 7)
	D.box("log", Vector3(0.42, 0.05, 0.36), Vector3(-0.3, 0.56, -10.2)); for x in [-0.16, 0.16]: for z in [-0.13, 0.13]: D.rod("log", Vector3(-0.3 + x * 1.2, 0.14, -10.2 + z * 1.2), Vector3(-0.3 + x, 0.55, -10.2 + z), 0.02, 5)
	A.box("greydark", Vector3(0.12, 1.75, 0.12), Vector3(-1.16, 1.5, -11.2)); A.box("greydark", Vector3(0.5, 0.09, 0.09), Vector3(-0.98, 2.3, -11.2)); _lantern(A, Vector3(-0.8, 2.24, -11.2)); Craft.light(n, Vector3(-0.8, 1.9, -11.2), 9.0, 2.0)

static func _tents(n: Node3D, A: Craft, D: Craft) -> void:
	for q in [[Vector3(-3, 0, 0), "canvas", 0.0], [Vector3(3, 0, 1.5), "tarp", 0.0]]:
		A.within(Transform3D(Basis(), _on(q[0].x, q[0].z)), func():
			for s in [-1.0, 1.0]:
				A.sheet(q[1], 6, 8, func(u: float, v: float) -> Vector3: var sag := sin(u * PI) * 0.09 * (0.4 + sin(v * PI)); return Vector3(s * (0.04 + u * 1.62) - s * sag * 0.6, 1.97 - u * 2.12 - sag * 0.8 + 0.03 * sin(v * 12.0) * u, -1.62 + v * 3.24), 0.014)
				for z in [-1.6, 0.0, 1.6]: D.rod("rope", Vector3(s * 1.5, 0.06, z), Vector3(s * 2.0, 0.02, z * 1.12), 0.01, 4); D.rod("log", Vector3(s * 1.98, -0.1, z * 1.12), Vector3(s * 2.06, 0.16, z * 1.13), 0.017, 5)
				A.rod("log", Vector3(0, -0.1, s * 1.6), Vector3(0, 2.12, s * 1.6), 0.035, 6); D.rod("rope", Vector3(0, 2.02, s * 1.6), Vector3(0, 0.02, s * 2.6), 0.01, 4)
			A.rod("log", Vector3(0, 1.98, -1.7), Vector3(0, 1.98, 1.7), 0.032, 6)
			A.sheet(q[1], 6, 3, func(u: float, v: float) -> Vector3: var w := (1.0 - v) * 1.46; return Vector3((u * 2.0 - 1.0) * w, 0.03 + v * 1.9, -1.56 + 0.03 * sin(u * 9.0)), 0.012)
			for s in [-1.0, 1.0]: A.sheet(q[1], 3, 5, func(u: float, v: float) -> Vector3: var w := (1.0 - v) * 1.46; var open := (1.0 - v) * 0.62; return Vector3(s * (w - u * (w - open) * (0.75 if s > 0 else 0.35)), 0.03 + v * 1.9, 1.56 + u * 0.35 * (1.0 - v) + 0.04 * sin(v * 9.0) * u), 0.012)
			A.box("dark", Vector3(2.7, 0.03, 3.1), Vector3(0, 0.02, 0), Vector3.ZERO, 0.0); D.box("wool" if q[1] == "canvas" else "blue", Vector3(0.72, 0.13, 1.9), Vector3(-0.55, 0.11, 0.0), Vector3(0, 0.04, 0), 0.05); D.box("canvas", Vector3(0.5, 0.13, 0.3), Vector3(-0.58, 0.19, -0.85), Vector3(0, 0.1, 0), 0.05); D.box("logdark", Vector3(0.4, 0.5, 0.26), Vector3(0.62, 0.27, -0.6), Vector3(0.1, 0.4, 0), 0.07))
	D.move = Transform3D(); var fy := _g(0, 4); A.move = Transform3D(Basis(), Vector3(0, fy, 0)); D.move = A.move
	# fire: stones, crossed logs, embers, a pot over it
	for k in 9: var a := TAU * k / 9.0; A.rock("stonedark" if k % 2 else "stone", Vector3(cos(a) * 0.72, 0.07, 4 + sin(a) * 0.72), Vector3(0.36, 0.28, 0.32) * A.rnd.randf_range(0.85, 1.15))
	A.lathe("black", [Vector2(0.62, 0.0), Vector2(0.4, 0.03), Vector2(0, 0.05)], Vector3(0, 0.02, 4), Vector3.UP, 12); for k in 5: var a := TAU * k / 5.0 + 0.3; A.rod("logdark", Vector3(cos(a) * 0.5, 0.06, 4 + sin(a) * 0.5), Vector3(cos(a + 0.4) * 0.05, 0.36, 4 + sin(a + 0.4) * 0.05), 0.055, 6, 0.045)
	for k in 6: A.rock("ember", Vector3(cos(k * 1.3) * 0.2, 0.09, 4 + sin(k * 1.3) * 0.2), Vector3(0.18, 0.13, 0.16))
	for k in 5: var a := k * 1.257; A.lathe("ember", [Vector2(0.0, 0), Vector2(0.075, 0.08), Vector2(0.06, 0.2), Vector2(0.0, 0.34 + 0.1 * (k % 3))], Vector3(cos(a) * 0.12, 0.14, 4 + sin(a) * 0.12), Vector3(cos(a) * -0.15, 1, sin(a) * -0.15), 5)
	for k in 3: var a := TAU * k / 3.0 + 0.9; D.rod("log", Vector3(cos(a) * 0.95, 0.0, 4 + sin(a) * 0.95), Vector3(cos(a) * -0.07, 1.65, 4 + sin(a) * -0.07), 0.028, 6)
	D.rod("iron", Vector3(0, 1.55, 4), Vector3(0, 1.05, 4), 0.008, 4); D.lathe("iron", [Vector2(0, 0), Vector2(0.14, 0.02), Vector2(0.17, 0.14), Vector2(0.15, 0.22), Vector2(0.17, 0.24), Vector2(0, 0.25)], Vector3(0, 0.72, 4), Vector3.UP, 12); D.ring("iron", Vector3(0, 0.98, 4), Vector3.BACK, 0.14, 0.007, 12, 4)
	A.move = Transform3D(); D.move = A.move
	var f := OmniLight3D.new(); f.position = Vector3(0, 0.7, 4); f.light_color = Color(1, 0.55, 0.2); f.light_energy = 3.0; f.omni_range = 9; n.add_child(f)
	# logs to sit on, firewood, a cool box, a line with washing, field glasses on a pack
	for q in [[_on(-1.75, 4.5, 0.16), _on(-1.45, 3.0, 0.16)], [_on(0.9, 5.6, 0.16), _on(-0.8, 5.75, 0.16)]]: A.trunk("bark", q[0], q[1], 0.2, 9)
	_firewood(D, _on(1.9, 3.9, 0.02), 0.95, 3, -0.7); D.box("green", Vector3(0.62, 0.34, 0.4), _on(-1.1, 1.95, 0.17), Vector3(0, 0.25, 0), 0.02); D.box("cream", Vector3(0.65, 0.08, 0.43), _on(-1.1, 1.95, 0.38), Vector3(0, 0.25, 0), 0.02); D.box("steel", Vector3(0.12, 0.05, 0.02), _on(-1.05, 1.95, 0.32) + Vector3(0, 0, 0.21), Vector3(0, 0.25, 0), 0.0)
	D.rod("rope", Vector3(-3, 2.08, -1.6), Vector3(3, 2.08, -0.1), 0.008, 4); for q in [[0.3, "wool"], [0.44, "blue"], [0.6, "canvas"]]: var c := Vector3(-3, 2.05, -1.6).lerp(Vector3(3, 2.05, -0.1), q[0]); D.sheet(q[1], 3, 3, func(u: float, v: float) -> Vector3: return c + Vector3((u - 0.5) * 0.6, -v * 0.72, (u - 0.5) * 0.15 + 0.05 * sin(u * 6.0) * v), 0.01)
	D.lathe("steel", [Vector2(0, 0), Vector2(0.05, 0.0), Vector2(0.055, 0.1), Vector2(0.045, 0.1), Vector2(0, 0.02)], _on(-1.62, 3.9, 0.36), Vector3.UP, 8); _lantern(A, _on(-3, 0, 1.92) + Vector3(0, 0, 1.72))

static func _mill(n: Node3D, A: Craft, D: Craft) -> void:
	for k in 4:
		var h := 4 - k * 0.7; var at := Vector3(-4 + k * 2.7, 1.8 - k * 0.3, -2.5); _solid(n, Vector3(0.35, h, 0.35), at, Vector3(0, 0, 0.05 * k)); A.box("greydark", Vector3(0.35, h + 1.6, 0.35), at - Vector3(0, 0.8, 0), Vector3(0, 0, 0.05 * k), 0.02); D.beam("greydark", at + Vector3(0.1, h * 0.42, 0), at + Vector3(0.75, h * 0.42 - 0.75, 0.0), 0.12, 0.1)
		A.box("greydark", Vector3(0.34, 1.9 - k * 0.25, 0.34), _on(at.x + 0.2, 2.3 - k * 0.2, 0.55 - k * 0.1), Vector3(0.1 * k, 0, 0.12), 0.02)
	for k in 5: A.plank("grey", Vector3(2.6, 0.24, 0.05), Vector3(-2.6, 0.5 + k * 0.27, -2.72), Vector3(0, 0, 0.02 * k), 3.0)
	for k in 3: A.plank("grey", Vector3(2.3, 0.24, 0.05), Vector3(0.0, 0.35 + k * 0.27, -2.74), Vector3(0, 0, -0.06 * k), 3.0)
	# the roof that came down: rafters, purlins and sheets of iron, some of them gone
	A.within(Transform3D(Basis.from_euler(Vector3(0.12, 0, -0.33)), Vector3(0.5, 2.0, 0)), func():
		for i in 9: A.box("greydark", Vector3(0.1, 0.18, 5.1), Vector3(-4.35 + i * 1.09, -0.12, 0), Vector3(0, A.rnd.randf_range(-0.02, 0.02), 0), 0.0)
		for z in [-2.3, -1.15, 0.0, 1.15, 2.3]: A.box("grey", Vector3(9.0, 0.06, 0.13), Vector3(0, 0.0, z), Vector3.ZERO, 0.0)
		for x in 9: for z in 2: if not [x, z] in [[2, 1], [5, 0], [6, 0], [8, 1]]: A.within(Transform3D(Basis.from_euler(Vector3(A.rnd.randf_range(-0.03, 0.03), A.rnd.randf_range(-0.03, 0.03), A.rnd.randf_range(-0.03, 0.02))), Vector3(-4.0 + x, 0.05 + 0.012 * (x % 2), -1.3 + z * 2.5)), func(): A.waves("rust" if (x * 3 + z) % 4 == 0 else "zinc", Vector3(-0.54, 0, 1.33), Vector3(1.08, 0, 0), Vector3(0, 0, -2.66), 0.108, 0.018)))
	D.within(Transform3D(Basis.from_euler(Vector3(0.1, 0.5, 0.06)), _on(-2.0, 5.4, 0.2)), func(): D.waves("rust", Vector3(-0.54, 0, 1.2), Vector3(1.08, 0, 0), Vector3(0, 0, -2.4), 0.108, 0.018))
	# the saw on its bench, with a half cut log
	var c := Vector3(-3, 1.0, 3.5); var tooth := []; for i in 72: var a := TAU * i / 72.0; tooth.append(Vector2(0.9 if i % 2 == 0 else 0.82, a))
	var o := A._buf("rust"); var from := o.v.size()
	for s in [-1.0, 1.0]: for i in 72: var u: Vector2 = tooth[i]; var v: Vector2 = tooth[(i + 1) % 72]; A.tri(o, c + Vector3(0, 0, s * 0.02), c + Vector3(cos(u.y) * u.x, sin(u.y) * u.x, s * 0.012), c + Vector3(cos(v.y) * v.x, sin(v.y) * v.x, s * 0.012), Vector3(0, 0, s), Vector3(0, 0, s), Vector3(0, 0, s))
	A._done(o, from); for s in [-1.0, 1.0]: A.lathe("iron", [Vector2(0.17, 0.0), Vector2(0.15, 0.05), Vector2(0.06, 0.05), Vector2(0.05, 0.16), Vector2(0, 0.16)], c + Vector3(0, 0, s * 0.015), Vector3(0, 0, s), 14)
	for z in [3.05, 3.95]: A.box("beam", Vector3(3.7, 0.2, 0.2), Vector3(-3.1, 0.72, z)); D.box("rust", Vector3(3.6, 0.035, 0.05), Vector3(-3.1, 0.84, z), Vector3.ZERO, 0.0); for x in [-4.7, -3.1, -1.5]: A.beam("beam", _on(x, z, -0.15), Vector3(x, 0.68, z), 0.2, 0.2)
	A.rod("iron", Vector3(-3, 1.0, 2.6), Vector3(-3, 1.0, 4.4), 0.045, 8); A.lathe("iron", [Vector2(0.34, -0.09), Vector2(0.34, 0.09), Vector2(0.29, 0.09), Vector2(0.29, -0.09), Vector2(0.34, -0.09)], Vector3(-3, 1.0, 4.45), Vector3.BACK, 18); for k in 3: A.box("iron", Vector3(0.6, 0.06, 0.05), Vector3(-3, 1.0, 4.45), Vector3(0, 0, k * PI / 3.0), 0.0)
	A.trunk("bark", Vector3(-6.4, 1.02, 3.5), Vector3(-3.95, 1.02, 3.5), 0.27, 10)
	# the pile of logs nobody came for, sawdust, boards and a peavey
	for k in 7: var y := 0.24 + (k / 4) * 0.5; var z := 2.6 + (k % 4) * 0.62 + (k / 4) * 0.3; A.trunk("bark", _on(3 + A.rnd.randf_range(-0.2, 0.2), z, y), _on(7.8 + A.rnd.randf_range(-0.25, 0.25), z, y), A.rnd.randf_range(0.25, 0.29), 10, 0.88)
	A.lathe("fresh", [Vector2(1.15, -0.05), Vector2(0.7, 0.24), Vector2(0.28, 0.44), Vector2(0, 0.5)], _on(-1.35, 4.0), Vector3(0.05, 1, 0), 11); for k in 6: D.plank("grey", Vector3(2.6, 0.05, 0.24), _on(0.0 + (k % 2) * 0.1, 5.6 + (k % 2) * 0.27, 0.06 + (k / 2) * 0.055), Vector3(0, 0.12 * (k % 3) - 0.1, 0), 3.0)
	var pv := _on(3.4, 5.3); D.rod("fresh", pv, pv + Vector3(-0.2, 1.4, -0.42), 0.025, 6, 0.018); D.tube("rust", [pv + Vector3(-0.03, 0.14, -0.06), pv + Vector3(0.12, 0.18, 0.04), pv + Vector3(0.1, 0.02, 0.1)], 0.014, 5)

static func _garage(n: Node3D, A: Craft, D: Craft) -> void:
	_solid(n, Vector3(12, 4.4, 0.3), Vector3(0, 2.1, -16)); _solid(n, Vector3(0.3, 4.4, 8), Vector3(-6, 2.1, -12)); _solid(n, Vector3(0.3, 4.4, 8), Vector3(6, 2.1, -12))
	# walls of waved iron on a wooden frame, a stone foot
	A.waves("green", Vector3(6.12, 0.35, -16.12), Vector3(-12.24, 0, 0), Vector3(0, 3.95, 0), 0.24, 0.04); A.box("grey", Vector3(11.9, 4.2, 0.06), Vector3(0, 2.2, -16.05), Vector3.ZERO, 0.0)
	for s in [-1.0, 1.0]:
		A.waves("green", Vector3(s * 6.12, 0.35, -12.0 - s * -4.1), Vector3(0, 0, -s * 8.2), Vector3(0, 3.95, 0), 0.24, 0.04); A.box("grey", Vector3(0.06, 4.2, 8.0), Vector3(s * 6.05, 2.2, -12), Vector3.ZERO, 0.0); A.box("concrete", Vector3(0.38, 0.45, 8.3), Vector3(s * 6.02, 0.12, -12), Vector3.ZERO, 0.03)
		for z in [-15.8, -13.2, -10.6]: A.box("beam", Vector3(0.18, 4.3, 0.2), Vector3(s * 5.88, 2.2, z)); D.beam("beam", Vector3(s * 5.8, 3.3, z), Vector3(s * 4.9, 4.2, z), 0.12, 0.12)
		A.box("beam", Vector3(0.36, 4.35, 0.36), Vector3(s * 5.98, 2.15, -7.95), Vector3.ZERO, 0.02); A.box("cream", Vector3(0.1, 4.0, 0.42), Vector3(s * 6.17, 2.2, -7.95)); for i in 6: D.box("yellow" if i % 2 == 0 else "black", Vector3(0.375, 0.2, 0.375), Vector3(s * 5.98, 0.3 + i * 0.2, -7.95), Vector3.ZERO, 0.0)
		for z in [-14.4, -9.9]: _window(A, Vector3(s * 6.17, 2.35, z), 1.5, 0.95, s * PI * 0.5, "cream", Vector2i(2, 1)); A.box("window", Vector3(0.02, 0.95, 1.5), Vector3(s * 5.98, 2.35, z), Vector3.ZERO, 0.0); A.box("cream", Vector3(0.05, 0.06, 1.6), Vector3(s * 5.96, 2.35, z), Vector3.ZERO, 0.0)
	A.box("green", Vector3(12.2, 0.52, 0.08), Vector3(0, 4.5, -16.08), Vector3.ZERO, 0.0); A.box("grey", Vector3(11.9, 0.5, 0.05), Vector3(0, 4.5, -16.02), Vector3.ZERO, 0.0)      # and up to the roof
	for s in [-1.0, 1.0]: A.box("green", Vector3(0.08, 0.5, 8.2), Vector3(s * 6.1, 4.27, -12.0), Vector3(0.06, 0, 0), 0.0)
	A.box("concrete", Vector3(12.3, 0.45, 0.38), Vector3(0, 0.12, -16.02), Vector3.ZERO, 0.03)
	# floor: slabs with seams, an oil stain, two yellow lines to park between
	for x in 3: for z in 2: A.box("concrete", Vector3(3.84, 0.06, 3.77), Vector3(-3.87 + x * 3.87, 0.02, -13.9 + z * 3.8), Vector3.ZERO, 0.0)
	for x in [-1.75, 1.75]: D.box("yellow", Vector3(0.09, 0.006, 5.2), Vector3(x, 0.053, -11.2), Vector3.ZERO, 0.0)
	D.lathe("dark", [Vector2(0.5, 0), Vector2(0, 0.003)], Vector3(0.25, 0.051, -11.6), Vector3.UP, 12); D.lathe("dark", [Vector2(0.22, 0), Vector2(0, 0.003)], Vector3(-0.5, 0.051, -10.9), Vector3.UP, 9)
	# roof on rafters, with two panes to let light in; a gutter; the front beam and its sign board
	A.within(Transform3D(Basis(Vector3.RIGHT, 0.06), Vector3(0, 4.5, -11.8)), func():
		for q in [[-6.5, 3.6], [-2.9, 1.2], [-1.7, 3.4], [1.7, 1.2], [2.9, 3.6]]:
			if q[1] < 2.0: A.box("pane", Vector3(q[1], 0.03, 4.0), Vector3(q[0] + q[1] * 0.5, 0.1, 0.4), Vector3.ZERO, 0.0); A.waves("roofgreen", Vector3(q[0], 0.11, 4.75), Vector3(q[1], 0, 0), Vector3(0, 0, -2.35), 0.2, 0.024); A.waves("roofgreen", Vector3(q[0], 0.11, -1.6), Vector3(q[1], 0, 0), Vector3(0, 0, -3.1), 0.2, 0.024)
			else: A.waves("roofgreen", Vector3(q[0], 0.11, 4.75), Vector3(q[1], 0, 0), Vector3(0, 0, -9.45), 0.2, 0.024)
		for z in [-4.5, -2.7, -0.9, 0.9, 2.7, 4.5]: A.box("beam", Vector3(12.8, 0.13, 0.1), Vector3(0, 0.02, z), Vector3.ZERO, 0.0)
		for x in [-4.4, -1.5, 1.5, 4.4]: A.box("beam", Vector3(0.16, 0.26, 9.2), Vector3(x, -0.16, 0))
		for s in [-1.0, 1.0]: A.box("cream", Vector3(0.07, 0.28, 9.5), Vector3(s * 6.52, 0.03, 0))
		A.box("cream", Vector3(13.05, 0.26, 0.07), Vector3(0, 0.02, 4.76)))
	A.box("green", Vector3(12, 0.7, 0.2), Vector3(0, 4.05, -7.9)); A.box("beam", Vector3(12.3, 0.16, 0.34), Vector3(0, 3.72, -7.9))
	var q := Vector3(0, 4.95, -7.25); if not _light: A.box("sign", Vector3(8.2, 0.92, 0.09), q, Vector3.ZERO, 0.02)      # the name stands on the edge of the roof, where you see it from the trail
	for s in ([] if _light else [-1.0, 1.0]): A.box("cream", Vector3(8.36, 0.08, 0.13), q + Vector3(0, s * 0.48, 0)); A.box("cream", Vector3(0.08, 1.02, 0.13), q + Vector3(s * 4.14, 0, 0)); for x in [1.2, 3.4]: A.box("coat", Vector3(0.09, 1.1, 0.09), q + Vector3(s * x, -0.1, -0.1), Vector3.ZERO, 0.0); A.beam("coat", q + Vector3(s * x, 0.3, -0.12), q + Vector3(s * x, -0.5, -1.0), 0.05, 0.05)
	var s_ := Label3D.new(); s_.text = "HOLLOW RIDGE GARAGE"; s_.font_size = 150; s_.pixel_size = 0.0043; s_.position = q + Vector3(0, 0, 0.06); s_.outline_size = 20; s_.modulate = Color(1, 0.85, 0.55); n.add_child(s_)
	for x in [-2.7, 0.0, 2.7]: D.tube("coat", [q + Vector3(x, 0.5, -0.02), q + Vector3(x, 0.72, 0.1), q + Vector3(x, 0.78, 0.36), q + Vector3(x, 0.68, 0.5)], 0.02, 6); D.lathe("coat", [Vector2(0.05, 0.1), Vector2(0.09, 0.05), Vector2(0.17, -0.06), Vector2(0.15, -0.06), Vector2(0.0, 0.04)], q + Vector3(x, 0.62, 0.52), Vector3(0, 1, 0.35), 12); D.lathe("lamp", [Vector2(0, -0.03), Vector2(0.07, 0.0), Vector2(0, 0.05)], q + Vector3(x, 0.6, 0.515), Vector3(0, 1, 0.35), 8)
	# lamps inside
	for x in [-3.0, 3.0]:
		var l := OmniLight3D.new(); l.position = Vector3(x, 3.8, -11); l.omni_range = 11; l.light_energy = 1.6; l.light_color = Color(1, 0.85, 0.6); n.add_child(l)
		D.rod("black", Vector3(x, 4.45, -11), Vector3(x, 4.1, -11), 0.012, 4); D.lathe("coat", [Vector2(0.04, 0.16), Vector2(0.1, 0.12), Vector2(0.26, -0.03), Vector2(0.24, -0.03), Vector2(0.0, 0.08)], Vector3(x, 3.98, -11), Vector3.UP, 14); D.lathe("ember", [Vector2(0, -0.06), Vector2(0.06, 0.0), Vector2(0, 0.06)], Vector3(x, 3.98, -11), Vector3.UP, 8)
	# workbench with drawers, a vice, tools on the wall
	D.box("red", Vector3(4, 0.78, 0.74), Vector3(-3.4, 0.45, -15.2), Vector3.ZERO, 0.015); D.box("log", Vector3(4.15, 0.08, 0.86), Vector3(-3.4, 0.9, -15.18)); for x in 5: for y in 3: D.box("red", Vector3(0.74, 0.2, 0.02), Vector3(-4.97 + x * 0.785, 0.22 + y * 0.23, -14.82), Vector3.ZERO, 0.006); D.box("steel", Vector3(0.3, 0.025, 0.03), Vector3(-4.97 + x * 0.785, 0.27 + y * 0.23, -14.8), Vector3.ZERO, 0.0)
	D.box("iron", Vector3(0.2, 0.16, 0.3), Vector3(-1.75, 1.02, -14.95)); D.box("iron", Vector3(0.24, 0.1, 0.07), Vector3(-1.75, 1.12, -14.76)); D.rod("steel", Vector3(-1.9, 1.05, -14.68), Vector3(-1.6, 1.05, -14.68), 0.01, 5); D.box("fresh", Vector3(3.6, 1.1, 0.03), Vector3(-3.4, 1.75, -15.95), Vector3.ZERO, 0.0)
	for i in 8: D.box("steel", Vector3(0.035, 0.24 + 0.05 * (i % 4), 0.02), Vector3(-5.0 + i * 0.2, 1.85, -15.92), Vector3.ZERO, 0.0); D.box("red" if i % 2 else "coat", Vector3(0.045, 0.1, 0.03), Vector3(-3.1 + i * 0.16, 2.0, -15.92), Vector3.ZERO, 0.0); D.box("steel", Vector3(0.014, 0.16, 0.014), Vector3(-3.1 + i * 0.16, 1.88, -15.92), Vector3.ZERO, 0.0)
	D.ring("rubber", Vector3(-2.15, 1.55, -15.9), Vector3.BACK, 0.16, 0.02, 14, 5); D.box("coat", Vector3(0.36, 0.22, 0.2), Vector3(-4.6, 1.05, -15.3)); D.lathe("orange", [Vector2(0, 0), Vector2(0.07, 0), Vector2(0.07, 0.24), Vector2(0.03, 0.29), Vector2(0, 0.29)], Vector3(-4.05, 0.94, -15.4), Vector3.UP, 10); D.lathe("blue", [Vector2(0, 0), Vector2(0.06, 0), Vector2(0.06, 0.2), Vector2(0.025, 0.25), Vector2(0, 0.25)], Vector3(-3.85, 0.94, -15.35), Vector3.UP, 10)
	# shelves with boxes and cans, tires in a pile, drums, a jack on wheels, a board with a map
	for x in [-0.76, 0.76]: for z in [-0.26, 0.26]: D.box("steel", Vector3(0.05, 1.9, 0.05), Vector3(4.4 + x, 0.95, -15.4 + z), Vector3.ZERO, 0.0)
	for y in 4: D.box("steel", Vector3(1.56, 0.035, 0.58), Vector3(4.4, 0.15 + y * 0.56, -15.4), Vector3.ZERO, 0.0); for i in 4: D.box(["log", "coat", "yellow", "blue", "fresh"][(i * 2 + y * 3) % 5], Vector3(0.28, 0.2 + 0.06 * ((i + y) % 3), 0.36), Vector3(3.86 + i * 0.36, 0.28 + y * 0.56 + 0.03 * ((i + y) % 3), -15.4), Vector3(0, 0.08 * ((i + y) % 3 - 1), 0), 0.01)
	for i in 4: D.ring("rubber", Vector3(5.25, 0.17 + i * 0.235, -13.9), Vector3(0.02 * (i % 2), 1, 0), 0.3, 0.12, 20, 8)
	_drum(D, Vector3(5.35, 0.05, -12.75), "blue"); _drum(D, Vector3(5.4, 0.05, -12.1), "orange"); D.ring("rubber", Vector3(-5.68, 0.5, -13.0), Vector3(1, 0.22, 0), 0.32, 0.12, 20, 8); D.ring("rubber", Vector3(-5.62, 0.5, -12.3), Vector3(1, 0.25, 0.1), 0.32, 0.12, 20, 8)
	D.box("red", Vector3(0.3, 0.13, 0.75), Vector3(-3.9, 0.17, -13.3), Vector3(0, 0.5, 0), 0.02); D.rod("red", Vector3(-3.72, 0.2, -12.98), Vector3(-3.42, 0.95, -12.45), 0.018, 6); for s in [-1.0, 1.0]: D.lathe("iron", [Vector2(0.06, -0.02), Vector2(0.06, 0.02), Vector2(0, 0.02)], Vector3(-3.9 + s * 0.15, 0.1, -13.0), Vector3(1, 0, 0.5), 8)
	D.box("fresh", Vector3(1.5, 1.0, 0.04), Vector3(2.1, 2.0, -15.94), Vector3.ZERO, 0.0); D.box("cream", Vector3(0.8, 0.7, 0.01), Vector3(1.9, 2.02, -15.91), Vector3(0, 0, 0.02), 0.0); D.box("green", Vector3(0.4, 0.3, 0.012), Vector3(1.8, 2.1, -15.905), Vector3(0, 0, 0.02), 0.0); D.box("yellow", Vector3(0.3, 0.3, 0.012), Vector3(2.6, 2.15, -15.91), Vector3(0, 0, -0.05), 0.0)
	# outside, tight against the walls: firewood, a water butt under the gutter, skis for the winter
	_firewood(D, Vector3(-6.44, 0.0, -12.2), 2.2, 6, -PI * 0.5); D.box("roofgreen", Vector3(0.62, 0.04, 2.5), Vector3(-6.44, 1.02, -12.2), Vector3(0, 0, 0.2), 0.0); _barrel(D, Vector3(-6.5, 0, -8.6), 0.3, 0.85); D.rod("zinc", Vector3(-6.45, 0.9, -8.5), Vector3(-6.45, 4.2, -7.1), 0.045, 6); D.rod("zinc", Vector3(-6.5, 4.24, -6.99), Vector3(6.5, 4.24, -6.99), 0.055, 6)
	_pump(n, Vector3(8.6, 0, -6.5))
## The fuel pump beside the garage.
static func _pump(n: Node3D, at: Vector3) -> void:
	var pump := Node3D.new(); pump.name = "Pump"; pump.position = at; n.add_child(pump); _solid(pump, Vector3(1.6, 0.5, 1.0), Vector3(0, -0.1, 0)); _solid(pump, Vector3(0.8, 1.5, 0.5), Vector3(0, 0.9, 0)); var P := Craft.new(5); P.splash = 0.3
	P.box("concrete", Vector3(1.6, 0.5, 1.0), Vector3(0, -0.1, 0), Vector3.ZERO, 0.05); for i in 9: P.box("yellow" if i % 2 == 0 else "black", Vector3(0.178, 0.1, 0.012), Vector3(-0.71 + i * 0.178, 0.09, 0.5), Vector3.ZERO, 0.0)
	P.box("coat", Vector3(0.84, 0.1, 0.54), Vector3(0, 0.2, 0)); P.box("red", Vector3(0.8, 0.82, 0.5), Vector3(0, 0.65, 0), Vector3.ZERO, 0.03); P.box("cream", Vector3(0.78, 0.5, 0.48), Vector3(0, 1.31, 0), Vector3.ZERO, 0.03); P.box("red", Vector3(0.84, 0.14, 0.54), Vector3(0, 1.63, 0), Vector3.ZERO, 0.05); for x in [-0.36, 0.36]: P.box("steel", Vector3(0.035, 1.32, 0.02), Vector3(x, 0.9, 0.25), Vector3.ZERO, 0.005)
	for s in [-1.0, 1.0]:
		P.box("coat", Vector3(0.56, 0.3, 0.02), Vector3(0, 1.36, s * 0.245), Vector3.ZERO, 0.006); P.box("lamp", Vector3(0.48, 0.09, 0.012), Vector3(0, 1.43, s * 0.257), Vector3.ZERO, 0.0); P.box("cream_plain", Vector3(0.48, 0.09, 0.012), Vector3(0, 1.3, s * 0.257), Vector3.ZERO, 0.0); for i in 4: P.box("black", Vector3(0.05, 0.065, 0.006), Vector3(-0.17 + i * 0.11, 1.3, s * 0.264), Vector3.ZERO, 0.0)
		P.box("steel", Vector3(0.5, 0.4, 0.015), Vector3(0, 0.62, s * 0.252), Vector3.ZERO, 0.004); for i in 4: P.box("coat", Vector3(0.36, 0.022, 0.01), Vector3(0, 0.52 + i * 0.06, s * 0.262), Vector3.ZERO, 0.0)
	# hose and nozzle on the side, a round lamp on top
	P.box("steel", Vector3(0.05, 0.3, 0.2), Vector3(0.42, 1.12, 0.0)); P.box("red", Vector3(0.06, 0.22, 0.09), Vector3(0.48, 1.12, 0.02), Vector3(0.2, 0, 0)); P.rod("steel", Vector3(0.48, 1.0, 0.03), Vector3(0.48, 0.86, -0.06), 0.017, 6); P.tube("rubber", [Vector3(0.48, 1.22, 0.0), Vector3(0.6, 1.24, 0.04), Vector3(0.68, 0.95, 0.1), Vector3(0.68, 0.5, 0.14), Vector3(0.6, 0.28, 0.12), Vector3(0.5, 0.34, 0.1), Vector3(0.44, 0.62, 0.06), Vector3(0.41, 0.8, 0.0)], 0.026, 6)
	P.box("steel", Vector3(0.2, 0.05, 0.16), Vector3(0, 1.72, 0)); P.lathe("lamp", [Vector2(0, -0.07), Vector2(0.17, -0.06), Vector2(0.19, 0.0), Vector2(0.17, 0.06), Vector2(0, 0.07)], Vector3(0, 1.9, 0), Vector3.BACK, 18); P.lathe("red", [Vector2(0.19, -0.05), Vector2(0.215, -0.03), Vector2(0.215, 0.03), Vector2(0.19, 0.05)], Vector3(0, 1.9, 0), Vector3.BACK, 18)
	for x in [-0.68, 0.68]: P.rod("yellow", Vector3(x, 0.1, 0.36), Vector3(x, 0.85, 0.36), 0.05, 8); P.lathe("yellow", [Vector2(0.05, 0), Vector2(0.03, 0.03), Vector2(0, 0.04)], Vector3(x, 0.85, 0.36), Vector3.UP, 8)
	P.put(pump); Craft.light(pump, Vector3(0, 2.0, 0.7), 8.0, 1.8)
	var ps := Label3D.new(); ps.text = "FUEL"; ps.font_size = 72; ps.pixel_size = 0.004; ps.position = Vector3(0, 2.3, 0); ps.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y; ps.outline_size = 12; ps.modulate = Color(1, 0.85, 0.55); pump.add_child(ps)
