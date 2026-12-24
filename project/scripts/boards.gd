class_name Boards
## The wooden boards at trails, playgrounds and fords, and the posts that show how deep a ford is. Only the wood: whoever puts one up adds the words. The words lie 7 cm in front of the middle of a big board, so nothing here comes closer than that.

static var _kept := {}          # boards of one size share a mesh
static func _once(key: String, n: Node3D, draw: Callable) -> MeshInstance3D:
	if not _kept.has(key): var A := Craft.new(hash(key) % 1000); A.splash = 0.4; draw.call(A); _kept[key] = A.solid()
	var i := MeshInstance3D.new(); i.mesh = _kept[key]; n.add_child(i); return i
## A board on two posts with a little roof: `tall` metres of planks around `mid`, posts up to `top`.
static func big(n: Node3D, tall: float, mid: float, top: float) -> void:
	_once("big %.2f %.2f %.2f" % [tall, mid, top], n, func(A: Craft):
		for x in [-1.0, 1.0]:
			A.rod("beam", Vector3(x, -0.6, 0), Vector3(x, top, 0), 0.088, 9, 0.078, "end")
			for y in [mid - tall * 0.32, mid + tall * 0.32]: for s in [-1.0, 1.0]: A.lathe("iron", [Vector2(0.022, 0), Vector2(0.018, 0.01), Vector2(0, 0.012)], Vector3(x, y, s * 0.057), Vector3(0, 0, s), 7)
			for i in 3: A.rock("stone", Vector3(x + cos(i * 2.1) * 0.17, 0.02, sin(i * 2.1) * 0.17), Vector3(0.24, 0.18, 0.2))
		var k := maxi(2, roundi(tall / 0.3)); for i in k: A.plank("sign", Vector3(2.7 + 0.08 * A.rnd.randf(), tall / k - 0.008, 0.105), Vector3(A.rnd.randf_range(-0.015, 0.015), mid - tall * 0.5 + tall / k * (i + 0.5), 0), Vector3.ZERO, 0.12)
		for s in [-1.0, 1.0]: A.box("log", Vector3(2.72, 0.05, 0.13), Vector3(0, mid + s * (tall * 0.5 + 0.015), 0), Vector3.ZERO, 0.012)
		var y := maxf(top, mid + tall * 0.5 + 0.1)
		for s in [-1.0, 1.0]:      # the roof keeps the paint dry
			A.box("shingle", Vector3(3.0, 0.035, 0.27), Vector3(0, y + 0.045, s * 0.11), Vector3(s * 0.5, 0, 0), 0.008); A.box("shingle", Vector3(2.94, 0.03, 0.14), Vector3(0, y + 0.092, s * 0.065), Vector3(s * 0.5, 0, 0), 0.006)
			for x in [-1.42, 1.42]: A.box("beam", Vector3(0.05, 0.06, 0.26), Vector3(x, y + 0.02, s * 0.11), Vector3(s * 0.5, 0, 0), 0.0))
## A small board on one post: `size` of the plank, `at` its middle, the post `high`.
static func small(n: Node3D, size: Vector2, at: Vector3, high: float, thick := 0.06) -> MeshInstance3D:
	return _once("small %s %s %.2f" % [size, at, high], n, func(A: Craft):
		A.rod("beam", Vector3(0, -0.6, 0), Vector3(0, high, 0), thick * 1.05, 8, thick * 0.92, "end"); _plate(A, size, at); for i in 3: A.rock("stone", Vector3(cos(i * 2.1) * 0.11, 0.01, sin(i * 2.1) * 0.11), Vector3(0.17, 0.12, 0.14)))
static func _plate(A: Craft, size: Vector2, at: Vector3) -> void:
	A.plank("sign", Vector3(size.x, size.y * 0.5 - 0.004, 0.05), at + Vector3(0, size.y * 0.25, 0), Vector3.ZERO, 0.1); A.plank("sign", Vector3(size.x - 0.02, size.y * 0.5 - 0.004, 0.05), at - Vector3(0, size.y * 0.25, 0), Vector3.ZERO, 0.1)
	for s in [-1.0, 1.0]: A.box("log", Vector3(size.x + 0.02, 0.025, 0.066), at + Vector3(0, s * (size.y * 0.5 + 0.006), 0), Vector3.ZERO, 0.007); A.box("log", Vector3(0.025, size.y + 0.03, 0.066), at + Vector3(s * (size.x * 0.5 + 0.004), 0, 0), Vector3.ZERO, 0.007)
	for y in [-0.25, 0.25]: A.lathe("iron", [Vector2(0.014, 0), Vector2(0, 0.008)], at + Vector3(-at.x, size.y * y, 0.025), Vector3.BACK, 6)

# ---------- fords: many parts in one mesh. `all` is where they go, done() draws them
static func _of(all: Node3D) -> Craft:
	if not all.has_meta("craft"): var A := Craft.new(9); A.ground = -99.0; all.set_meta("craft", A)
	return all.get_meta("craft")
## A post in the water: green, yellow and red bands from the bed up at `y`. What is still dry tells how deep it is. `at` is where, `foot` how far down it stands.
static func depth_post(all: Node3D, at: Vector3, foot: float, y: float, deep: bool) -> void:
	var A := _of(all); var p := func(h: float) -> Vector3: return Vector3(at.x, y + h, at.z)
	A.rod("white", Vector3(at.x, foot, at.z), p.call(0.0), 0.06, 8)
	for b in [[0.0, 0.5, "green_band"], [0.5, 0.56, "white"], [0.56, 1.0, "yellow"], [1.0, 1.06, "white"], [1.06, 1.7, "red"], [1.7, 2.0, "white"]]: A.rod(b[2], p.call(b[0]), p.call(b[1]), 0.065, 8)
	for i in 7: A.box("black", Vector3(0.06 if i % 2 else 0.09, 0.014, 0.012), p.call(0.25 + i * 0.25) + Vector3(0, 0, 0.062), Vector3.ZERO, 0.0)
	var m := "red" if deep else "green_band"; A.box(m, Vector3(0.24, 0.24, 0.24), p.call(2.08), Vector3(0, 0.6, 0), 0.035); A.box("white", Vector3(0.246, 0.05, 0.246), p.call(2.08), Vector3(0, 0.6, 0), 0.0); A.lathe("coat", [Vector2(0.07, 0), Vector2(0.05, 0.05), Vector2(0, 0.06)], p.call(2.2), Vector3.UP, 8)
## The small board on the way in.
static func ford(all: Node3D, at: Transform3D) -> void:
	var A := _of(all); A.within(at, func(): A.rod("beam", Vector3(0, -0.5, 0), Vector3(0, 1.72, 0), 0.055, 8, 0.048, "end"); _plate(A, Vector2(1.25, 0.42), Vector3(0, 1.45, 0.03)))
static func done(all: Node3D, far: float) -> void: _of(all).put(all, far); all.remove_meta("craft")
