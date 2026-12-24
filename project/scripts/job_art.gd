class_name JobArt
## How everything that belongs to objectives looks: cargo, pallets, sign posts, flags, rings and beacons. Drawn in code, like places.gd.

static func _m(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D: return TruckModel.mat(c, rough, metal)
static func _part(n: Node3D, m: Mesh, mat: Material, at := Vector3.ZERO, turn := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = m; i.material_override = mat; i.position = at; i.rotation = turn; i.scale = size; n.add_child(i); return i
static func _glow(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(c, a); m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_fog = true; return m
static var _kept := {}          # things that come again and again share one mesh
static func _once(key: String, n: Node3D, draw: Callable, dirt := 0.3) -> MeshInstance3D:
	if Craft.sharp: key += " sharp"
	if not _kept.has(key): var A := Craft.new(absi(hash(key)) % 999); A.splash = dirt; draw.call(A); _kept[key] = A.solid()
	var i := MeshInstance3D.new(); i.mesh = _kept[key]; n.add_child(i); return i
## A look in somebody's own colour: what it is made of, the colour, how worn.
static func _look(what: int, c: Color, worn := 0.35) -> String:
	var k := "%d %s %.2f" % [what, c.to_html(false), worn]; if not Craft.LOOK.has(k): Craft.LOOK[k] = [what, c, worn]
	return k
static func _tube(r: float, tall: float, sides := 24) -> CylinderMesh:
	var c := CylinderMesh.new(); c.top_radius = r; c.bottom_radius = r; c.height = tall; c.radial_segments = sides; return c

## A thin shaft of light over the place you follow.
static func beacon() -> Node3D:
	var n := Node3D.new(); var c := _tube(0.35, 70.0, 12); c.cap_top = false; c.cap_bottom = false; var i := _part(n, c, _glow(Color.WHITE, 0.2), Vector3(0, 35, 0)); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.visible = false; return n
## A ring on the ground: stop here. It follows every bump, so it never cuts through a slope.
static func ring(world: World, at: Vector3, c: Color, r := 3.5) -> Node3D:
	var n := Node3D.new(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var p := func(k: int, q: float) -> Vector3: var a := TAU * k / 48.0; var v := Vector3(cos(a) * q, 0, sin(a) * q); v.y = world.height(at.x + v.x, at.z + v.z) - at.y + 0.1; return v
	for k in 48:
		for v in [p.call(k, r - 0.13), p.call(k + 1, r - 0.13), p.call(k, r + 0.13), p.call(k, r + 0.13), p.call(k + 1, r - 0.13), p.call(k + 1, r + 0.13)]: st.set_normal(Vector3.UP); st.add_vertex(v)
	var i := _part(n, st.commit(), _glow(c, 0.6)); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; return n
static func flag(c: Color, tall: float) -> Node3D:
	var n := Node3D.new(); var cloth := _look(Craft.K_FLAG, c); _once("flag %s %.2f" % [cloth, tall], n, func(A: Craft):
		A.rod("steel", Vector3(0, -0.4, 0), Vector3(0, tall, 0), 0.025, 7, 0.018); A.lathe("yellow", [Vector2(0, -0.035), Vector2(0.036, 0), Vector2(0, 0.035)], Vector3(0, tall + 0.02, 0), Vector3.UP, 8)
		A.sheet(cloth, 8, 3, func(u: float, v: float) -> Vector3: return Vector3(0.02 + u * 0.95, tall - 0.06 - v * (0.55 - u * 0.12) - u * 0.06, 0), 0.008); for y in [0.09, 0.56]: A.ring("rope", Vector3(0, tall - y, 0), Vector3.UP, 0.03, 0.008, 8, 4)); return n
static func post(name_: String) -> Node3D:
	var n := Node3D.new(); _once("post", n, func(A: Craft):
		for x in [-1.05, 1.05]: A.rod("beam", Vector3(x, -0.7, 0), Vector3(x, 2.35, 0), 0.082, 9, 0.074); A.beam("log", Vector3(x, 1.45, 0), Vector3(x * 0.68, 1.68, 0), 0.05, 0.05); for i in 3: A.rock("stone", Vector3(x + cos(i * 2.1) * 0.16, 0.02, sin(i * 2.1) * 0.16), Vector3(0.24, 0.17, 0.2))
		for i in 2: A.plank("sign", Vector3(2.75, 0.3, 0.1), Vector3(0, 1.8 + i * 0.308, 0), Vector3.ZERO, 0.1)
		for s in [-1.0, 1.0]: A.box("log", Vector3(2.78, 0.045, 0.13), Vector3(0, 1.95 + s * 0.325, 0)); A.box("log", Vector3(0.05, 0.66, 0.125), Vector3(s * 1.375, 1.95, 0)); A.box("shingle", Vector3(3.05, 0.035, 0.27), Vector3(0, 2.43, s * 0.11), Vector3(s * 0.5, 0, 0), 0.008); A.box("shingle", Vector3(3.0, 0.03, 0.14), Vector3(0, 2.478, s * 0.065), Vector3(s * 0.5, 0, 0), 0.006)
		_lamp_arm(A))      # a lantern on the end of the roof
	for s in [1.0, -1.0]: var l := Label3D.new(); l.text = name_; l.font_size = 72; l.pixel_size = minf(0.0042, 1.85 / maxf(name_.length() * 38.0, 1.0)); l.outline_size = 10; l.modulate = Color(1, 0.9, 0.68); l.position = Vector3(0, 1.95, 0.09 * s); l.rotation.y = 0.0 if s > 0 else PI; n.add_child(l)
	for k in 3: var d := _once("drum %d" % k, n, func(A: Craft): Places._drum(A, Vector3(0, -0.42, 0), ["blue", "red", "green"][k])); d.position = Vector3(1.7 + k * 0.62, 0.42, -0.35 + (k % 2) * 0.5); d.set_meta("stands", 0.42)
	return n
static func _lamp_arm(A: Craft) -> void: A.rod("iron", Vector3(-1.4, 2.42, 0), Vector3(-1.66, 2.42, 0), 0.012, 5); Places._lantern(A, Vector3(-1.63, 2.38, 0))
static func pallet() -> Node3D:
	var n := Node3D.new(); _once("pallet", n, func(A: Craft):
		for k in 7: A.plank("fresh" if k % 3 else "plank", Vector3(1.7, 0.024, 0.165), Vector3(0, 0.103, -0.7 + k * 0.2333), Vector3.ZERO, 0.8)
		for x in [-0.75, 0.0, 0.75]: for z in [-0.7, 0.0, 0.7]: A.box("plank", Vector3(0.13, 0.075, 0.16), Vector3(x, 0.05, z), Vector3.ZERO, 0.008)
		for x in [-0.75, 0.0, 0.75]: A.plank("plank", Vector3(0.13, 0.02, 1.56), Vector3(x, 0.006, 0), Vector3.ZERO, 0.5); A.box("plank", Vector3(0.13, 0.02, 1.56), Vector3(x, 0.082, 0), Vector3.ZERO, 0.0), 0.12)
	return n
## A wooden stand with a camera sign, pointing at the view.
static func camera_post(c: Color) -> Node3D:
	var n := Node3D.new(); var p := Node3D.new(); p.position = Vector3(3.6, 0, 0); n.add_child(p); var paint := _look(Craft.K_PAINT, c, 0.2)
	_once("camera %s" % paint, p, func(A: Craft):
		A.rod("beam", Vector3(0, -0.6, 0), Vector3(0, 1.36, 0), 0.075, 9, 0.068); A.box("beam", Vector3(0.1, 0.12, 0.1), Vector3(0, 2.0, 0), Vector3.ZERO, 0.0); A.box("sign", Vector3(0.87, 0.64, 0.07), Vector3(0, 1.65, 0), Vector3.ZERO, 0.014); for i in 3: A.rock("stone", Vector3(cos(i * 2.1) * 0.14, 0.02, sin(i * 2.1) * 0.14), Vector3(0.2, 0.15, 0.17))
		for s in [-1.0, 1.0]:
			A.box("log", Vector3(0.9, 0.04, 0.1), Vector3(0, 1.65 + s * 0.325, 0)); A.box("log", Vector3(0.04, 0.66, 0.1), Vector3(s * 0.44, 1.65, 0)); A.box("shingle", Vector3(1.05, 0.03, 0.22), Vector3(0, 2.05, s * 0.09), Vector3(s * 0.5, 0, 0), 0.007)
			A.box(paint, Vector3(0.5, 0.3, 0.03), Vector3(0, 1.62, 0.045 * s), Vector3.ZERO, 0.012); A.box(paint, Vector3(0.17, 0.08, 0.03), Vector3(0.08, 1.8, 0.045 * s), Vector3.ZERO, 0.01); A.box("cream_plain", Vector3(0.06, 0.04, 0.034), Vector3(-0.17, 1.72, 0.045 * s), Vector3.ZERO, 0.0)
			A.lathe("cream_plain", [Vector2(0.115, 0), Vector2(0.105, 0.02), Vector2(0.09, 0.02)], Vector3(0, 1.61, 0.058 * s), Vector3(0, 0, s), 20); A.lathe("glass", [Vector2(0.092, 0.0), Vector2(0.06, 0.018), Vector2(0, 0.024)], Vector3(0, 1.61, 0.06 * s), Vector3(0, 0, s), 18))
	return n
## Coloured ribbon on a stake beside a trail board: something different today.
static func ribbon(c: Color) -> Node3D:
	var n := Node3D.new(); _once("stake", n, func(A: Craft): A.rod("log", Vector3(0, -0.4, 0), Vector3(0, 1.94, 0), 0.043, 7, 0.036, "end"); A.ring("rope", Vector3(0, 1.82, 0), Vector3.UP, 0.045, 0.012, 8, 4)); var f := flag(c, 1.9); f.scale = Vector3(0.8, 1, 0.8); n.add_child(f); return n
static func trunk(long: float, r: float) -> Node3D:
	var n := Node3D.new(); var i := MeshInstance3D.new(); i.mesh = LogModel.build({"radius": r, "length": long, "taper": 0.95, "bend": 0.0, "moss": 0.35, "seed": 12, "stubs": 5}, "mesh").mesh; i.material_override = LogModel.mat("pine"); i.rotation.y = PI * 0.5; n.add_child(i); return n
## A patch of churned mud that a truck has dug itself into. It lies on the ground and stands up around the wheels.
static func mud(world: World, at: Vector3, yaw: float) -> Node3D:
	var n := Node3D.new(); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var turn := Basis(Vector3.UP, yaw); var rings := 9; var sides := 28
	var p := func(i: int, k: int) -> Vector3:
		var f := float(i) / rings; var a := TAU * (k % sides) / sides; var edge := 1.0 + 0.13 * sin(a * 3.0 + at.x) + 0.08 * sin(a * 7.0 + at.z); var q := turn * Vector3(cos(a) * 2.3 * edge * f, 0, sin(a) * 3.3 * edge * f)
		var lump := 0.05 * sin(q.x * 4.1 + at.z) * sin(q.z * 3.3 + at.x) + 0.03 * sin(q.x * 9.0) * cos(q.z * 8.0); return Vector3(q.x, world.height(at.x + q.x, at.z + q.z) - at.y + (0.24 + lump) * smoothstep(1.0, 0.72, f) - 0.05 * smoothstep(0.9, 1.0, f), q.z)
	for i in rings:
		for k in sides:
			for c in [[i, k], [i + 1, k + 1], [i + 1, k], [i, k], [i, k + 1], [i + 1, k + 1]]: st.set_smooth_group(0); st.add_vertex(p.call(c[0], c[1]))
	st.index(); st.generate_normals(); var m := _m(Color(0.2, 0.13, 0.075), 0.9); m.metallic_specular = 0.15; m.cull_mode = BaseMaterial3D.CULL_DISABLED; _part(n, st.commit(), m); n.position = at; return n

# ---------- where a load goes
## The bed from truck.json, or {} for a truck without one.
static func bed(t: Truck) -> Dictionary: return t.spec.get("cargo", {}).get("bed", {})
## The roof from truck.json. Without it: the top of the highest box of the truck's hull.
static func roof(t: Truck) -> Dictionary:
	var c: Dictionary = t.spec.get("cargo", {})
	if c.has("roof"): return c.roof
	var best := {"at": Vector3(0, -9, 0), "size": Vector2(1.2, 1.4)}
	for b in Crew.boxes(t):
		if b[0].y + b[1].y > best.at.y: best = {"at": Vector3(b[0].x, b[0].y + b[1].y, b[0].z), "size": Vector2(b[1].x * 1.7, b[1].z * 1.7)}
	return best
static func rack(size: Vector2) -> Node3D:
	var n := Node3D.new(); _once("rack %s" % size, n, func(A: Craft):
		for z in [-0.42, 0.42]: A.box("coat", Vector3(size.x, 0.045, 0.05), Vector3(0, 0.05, z * size.y), Vector3.ZERO, 0.012); for x in [-1.0, 1.0]: A.box("coat", Vector3(0.06, 0.09, 0.09), Vector3(x * size.x * 0.46, 0.0, z * size.y), Vector3.ZERO, 0.014); A.box("rubber", Vector3(0.08, 0.02, 0.11), Vector3(x * size.x * 0.46, -0.045, z * size.y), Vector3.ZERO, 0.006); A.box("orange", Vector3(0.045, 0.05, 0.055), Vector3(x * size.x * 0.496, 0.05, z * size.y), Vector3.ZERO, 0.01)); return n
static func sacks() -> Node3D:
	var n := Node3D.new()
	for k in 6: var s := cargo({"look": "sack", "size": Vector3(0.62, 0.2, 0.42), "color": Color(0.66, 0.6, 0.47)}); s.position = Vector3((k % 2) * 0.66 - 0.33, (k / 4) * 0.172, ((k / 2) % 2) * 0.46 - 0.23); n.add_child(s)
	return n
## One piece of cargo, standing on its own middle.
static func cargo(c: Dictionary) -> Node3D:
	var n := Node3D.new(); _once("cargo %s %s %s" % [c.look, c.size, c.color], n, func(A: Craft): _cargo(A, c), 0.001); return n
static func _cargo(A: Craft, c: Dictionary) -> void:
	var s: Vector3 = c.size; var wood := _look(Craft.K_WOOD, c.color, 0.2); var dark := _look(Craft.K_WOOD, (c.color as Color).darkened(0.35), 0.3); var paint := _look(Craft.K_PAINT, c.color, 0.4); var iron := _look(Craft.K_IRON, c.color, 0.5)
	match c.look:
		"logs":
			if s.z > 2.0:      # saw logs
				for k in 7: var row := k / 3; A.trunk("bark", Vector3((k % 3 - 1) * s.x * 0.31 + (row % 2) * s.x * 0.1, s.y * (0.18 + 0.31 * row), -s.z * 0.5 + 0.05 * (k % 3)), Vector3((k % 3 - 1) * s.x * 0.31 + (row % 2) * s.x * 0.1, s.y * (0.18 + 0.31 * row), s.z * 0.5 - 0.04 * (k % 2)), s.y * 0.172, 10, 0.94)
			else:      # split firewood
				for k in 11: var row := k / 4; var x := (k % 4 - 1.5) * s.x * 0.235 + (row % 2) * s.x * 0.1; A.rod("bark" if k % 3 else wood, Vector3(x, s.y * (0.17 + 0.31 * row), -s.z * 0.5), Vector3(x, s.y * (0.17 + 0.31 * row), s.z * 0.5), minf(s.y * 0.17, s.x * 0.122), 6, -1.0, "end")
			for z in [-0.25, 0.25]: A.tube("rope" if s.z < 2.0 else "steel", [Vector3(-s.x * 0.49, s.y * 0.06, s.z * z), Vector3(-s.x * 0.5, s.y * 0.35, s.z * z), Vector3(-s.x * 0.36, s.y * 0.94, s.z * z), Vector3(s.x * 0.2, s.y * 0.985, s.z * z), Vector3(s.x * 0.44, s.y * 0.72, s.z * z), Vector3(s.x * 0.5, s.y * 0.3, s.z * z), Vector3(s.x * 0.46, s.y * 0.04, s.z * z)], 0.012 if s.z < 2.0 else 0.018, 5, true)
		"sack":
			var cloth := _look(Craft.K_CLOTH, c.color, 0.5); A.loft(cloth, [[-s.z * 0.5, 0, s.y * 0.5, s.x * 0.3, s.y * 0.12], [-s.z * 0.44, 0, s.y * 0.5, s.x * 0.42, s.y * 0.34], [-s.z * 0.2, 0, s.y * 0.5, s.x * 0.5, s.y * 0.5], [s.z * 0.15, 0, s.y * 0.49, s.x * 0.49, s.y * 0.49], [s.z * 0.42, 0, s.y * 0.5, s.x * 0.43, s.y * 0.36], [s.z * 0.5, 0, s.y * 0.52, s.x * 0.32, s.y * 0.1]], 14, 0.45)
			for q in [-0.485, 0.485]: A.box("rope", Vector3(s.x * 0.62, 0.012, 0.012), Vector3(0, s.y * 0.52, s.z * q), Vector3.ZERO, 0.0)
			A.box("red", Vector3(s.x * 0.5, 0.006, 0.04), Vector3(0, s.y * 0.992, -s.z * 0.02), Vector3.ZERO, 0.0); A.box("red", Vector3(s.x * 0.3, 0.006, 0.025), Vector3(0, s.y * 0.992, s.z * 0.06), Vector3.ZERO, 0.0)
		"glass":
			for x in [-0.5, 0.5]: for z in [-0.46, 0.46]: A.box("fresh", Vector3(0.05, s.y, 0.06), Vector3(x * s.x, s.y * 0.5, z * s.z), Vector3.ZERO, 0.006)
			for x in [-0.5, 0.5]: A.box("fresh", Vector3(0.045, 0.07, s.z), Vector3(x * s.x, s.y * 0.95, 0), Vector3.ZERO, 0.006); A.beam("fresh", Vector3(x * s.x * 1.1, 0.06, -s.z * 0.44), Vector3(x * s.x * 1.1, s.y * 0.92, s.z * 0.44), 0.02, 0.05)
			A.box("fresh", Vector3(s.x, 0.06, s.z), Vector3(0, 0.03, 0), Vector3.ZERO, 0.006); var g := _look(Craft.K_GLASS, (c.color as Color).darkened(0.4))
			for k in 3: A.box(g, Vector3(0.014, s.y * 0.84, s.z * 0.88), Vector3((k - 1) * s.x * 0.24, s.y * 0.5, 0), Vector3.ZERO, 0.004); for z in [-0.42, 0.42]: A.box("canvas", Vector3(0.03, s.y * 0.2, 0.05), Vector3((k - 1) * s.x * 0.24, s.y * 0.86, z * s.z), Vector3.ZERO, 0.0)
			A.box("red", Vector3(0.012, 0.16, 0.16), Vector3(s.x * 0.5 + 0.03, s.y * 0.5, 0), Vector3(PI * 0.25, 0, 0), 0.0)
		"generator":
			A.box(paint, Vector3(s.x * 0.62, s.y * 0.5, s.z * 0.6), Vector3(-s.x * 0.1, s.y * 0.4, 0), Vector3.ZERO, 0.03); A.box("steel", Vector3(s.x * 0.24, s.y * 0.4, s.z * 0.5), Vector3(s.x * 0.32, s.y * 0.36, 0), Vector3.ZERO, 0.02); A.box("coat", Vector3(s.x * 0.5, s.y * 0.17, s.z * 0.56), Vector3(-s.x * 0.08, s.y * 0.76, 0), Vector3.ZERO, 0.04); A.lathe("red", [Vector2(0.035, 0), Vector2(0.035, 0.02), Vector2(0, 0.025)], Vector3(-s.x * 0.2, s.y * 0.845, 0), Vector3.UP, 10)
			for i in 5: A.box("coat", Vector3(s.x * 0.26, 0.012, s.z * 0.52), Vector3(s.x * 0.32, s.y * (0.24 + i * 0.07), 0), Vector3.ZERO, 0.0); A.box("coat", Vector3(s.x * 0.3, 0.014, 0.01), Vector3(-s.x * 0.18, s.y * (0.26 + i * 0.05), s.z * 0.302), Vector3.ZERO, 0.0)
			A.box("steel", Vector3(s.x * 0.2, s.y * 0.26, 0.015), Vector3(s.x * 0.08, s.y * 0.42, s.z * 0.303), Vector3.ZERO, 0.004); for i in 2: A.lathe("black", [Vector2(0.028, 0), Vector2(0.026, 0.01), Vector2(0, 0.008)], Vector3(s.x * (0.04 + i * 0.09), s.y * 0.45, s.z * 0.312), Vector3.BACK, 10)
			for z in [-0.46, 0.46]: A.tube("coat", [Vector3(-s.x * 0.48, 0.02, z * s.z), Vector3(-s.x * 0.48, s.y * 0.9, z * s.z), Vector3(-s.x * 0.42, s.y * 0.97, z * s.z), Vector3(s.x * 0.42, s.y * 0.97, z * s.z), Vector3(s.x * 0.48, s.y * 0.9, z * s.z), Vector3(s.x * 0.48, 0.02, z * s.z)], 0.021, 7, true)
			for x in [-0.44, 0.44]: for y in [0.03, 0.97]: A.rod("coat", Vector3(x * s.x, y * s.y, -0.46 * s.z), Vector3(x * s.x, y * s.y, 0.46 * s.z), 0.019, 6)
			A.tube("rust", [Vector3(s.x * 0.36, s.y * 0.56, -s.z * 0.1), Vector3(s.x * 0.36, s.y * 0.68, -s.z * 0.1), Vector3(s.x * 0.36, s.y * 0.7, -s.z * 0.32)], 0.024, 6)
		"drum":
			var r := s.x * 0.5; var p := [Vector2(0, 0.0), Vector2(r, 0.0), Vector2(r * 1.05, 0.012), Vector2(r, 0.03)]
			for y in [0.34, 0.67]: p.append_array([Vector2(r, s.y * y - 0.022), Vector2(r * 1.05, s.y * y), Vector2(r, s.y * y + 0.022)])
			p.append_array([Vector2(r, s.y - 0.02), Vector2(r * 1.05, s.y - 0.008), Vector2(r * 1.02, s.y), Vector2(r * 0.96, s.y), Vector2(r * 0.94, s.y - 0.02), Vector2(0, s.y - 0.02)]); A.lathe(paint, p, Vector3.ZERO, Vector3.UP, 20); A.lathe("steel", [Vector2(0.034, 0), Vector2(0.03, 0.022), Vector2(0, 0.022)], Vector3(r * 0.6, s.y - 0.02, 0), Vector3.UP, 10); A.lathe("steel", [Vector2(0.02, 0), Vector2(0.018, 0.018), Vector2(0, 0.018)], Vector3(-r * 0.62, s.y - 0.02, 0), Vector3.UP, 8); A.lathe("cream", [Vector2(r * 1.004, -s.y * 0.1), Vector2(r * 1.004, s.y * 0.1)], Vector3(0, s.y * 0.505, 0), Vector3.UP, 20)
		"pipes":
			for k in 5: var at := Vector3(((k % 3) - 1) * s.x * 0.33 if k < 3 else (k - 3.5) * s.x * 0.33, s.y * (0.24 if k < 3 else 0.66), 0); var r := s.y * 0.23; var h := s.z * 0.5 - 0.02 * (k % 3); A.lathe(iron, [Vector2(r * 0.84, -h + 0.25), Vector2(r * 0.84, -h), Vector2(r, -h), Vector2(r, h), Vector2(r * 0.84, h), Vector2(r * 0.84, h - 0.25)], at, Vector3.BACK, 14); for e in [-1.0, 1.0]: A.lathe("black", [Vector2(r * 0.84, 0), Vector2(0, 0.001)], at + Vector3(0, 0, e * (h - 0.24)), Vector3(0, 0, e), 14)
			for z in [-0.3, 0.3]: A.tube("orange", [Vector3(-s.x * 0.49, s.y * 0.05, s.z * z), Vector3(-s.x * 0.5, s.y * 0.3, s.z * z), Vector3(-s.x * 0.3, s.y * 0.88, s.z * z), Vector3(s.x * 0.3, s.y * 0.88, s.z * z), Vector3(s.x * 0.5, s.y * 0.3, s.z * z), Vector3(s.x * 0.49, s.y * 0.05, s.z * z)], 0.013, 5, true); A.box("log", Vector3(s.x * 1.02, 0.045, 0.09), Vector3(0, s.y * 0.02, s.z * z), Vector3.ZERO, 0.0)
			A.box("red", Vector3(0.24, 0.24, 0.012), Vector3(0, s.y * 0.4, s.z * 0.5 + 0.02), Vector3(0, 0, 0.1), 0.0)
		"canoe":      # upside down, the way you carry one
			var at := func(u: float, v: float) -> Vector3: var z := u * 2.0 - 1.0; var w := pow(maxf(1.0 - z * z, 0.0), 0.6); var a := PI * v; return Vector3(cos(a) * s.x * 0.5 * maxf(w, 0.03), sin(a) * s.y * (0.72 + 0.28 * w) * (0.35 + 0.65 * minf(w * 1.6, 1.0)), z * s.z * 0.5)
			A.sheet(paint, 14, 10, at, 0.022); for v in [0.0, 1.0]: A.tube("log", range(15).map(func(i): return at.call(i / 14.0, v) * Vector3(1.02, 1, 1) + Vector3(0, 0.012, 0)), 0.018, 5)
			for z in [-0.2, 0.2]: A.box("log", Vector3(s.x * 0.94, 0.024, 0.07), Vector3(0, 0.03, s.z * z))
			A.tube("cream", range(9).map(func(i): return at.call(0.2 + i * 0.075, 0.12) * Vector3(1.03, 1, 1)), 0.012, 4); A.tube("cream", range(9).map(func(i): return at.call(0.2 + i * 0.075, 0.88) * Vector3(1.03, 1, 1)), 0.012, 4)
		"timber":
			for y in 4: for x in 5: A.plank(wood if (x * 3 + y * 5) % 4 else "fresh", Vector3(s.x / 5.0 - 0.02, s.y / 4.0 - 0.02, s.z * (1.0 - 0.03 * ((x + y) % 3))), Vector3((x - 2) * s.x / 5.0, (y + 0.5) * s.y / 4.0, 0), Vector3.ZERO, 0.0)
			for z in [-0.32, 0.32]:
				A.box("orange", Vector3(s.x + 0.03, 0.018, 0.06), Vector3(0, s.y + 0.006, s.z * z), Vector3.ZERO, 0.0); for x in [-1.0, 1.0]: A.box("orange", Vector3(0.018, s.y, 0.06), Vector3(x * (s.x * 0.5 + 0.008), s.y * 0.5, s.z * z), Vector3.ZERO, 0.0); A.box("coat", Vector3(0.05, 0.05, 0.05), Vector3(x * (s.x * 0.5 + 0.0), s.y, s.z * z), Vector3.ZERO, 0.0)
				A.box("steel", Vector3(0.1, 0.03, 0.09), Vector3(0.25, s.y + 0.02, s.z * z), Vector3.ZERO, 0.006)
			for x in 5: A.box(["red", "blue", "red", "yellow", "red"][x], Vector3(0.1, 0.05, 0.006), Vector3((x - 2) * s.x / 5.0, s.y * 0.62, s.z * 0.5 + 0.002), Vector3.ZERO, 0.0)
		"boiler":
			var r := minf(s.x * 0.42, s.y * 0.45); var h := s.z * 0.46; var m := Vector3(0, s.y * 0.52, 0); A.lathe(iron, [Vector2(0, -h), Vector2(r * 0.7, -h), Vector2(r * 0.95, -h * 0.97), Vector2(r, -h * 0.93), Vector2(r, h * 0.93), Vector2(r * 0.95, h * 0.97), Vector2(r * 0.7, h), Vector2(0, h)], m, Vector3.BACK, 24)
			for z in [-0.44, -0.16, 0.16, 0.44]: A.lathe("rust", [Vector2(r, -0.035), Vector2(r * 1.05, -0.03), Vector2(r * 1.05, 0.03), Vector2(r, 0.035)], m + Vector3(0, 0, s.z * z), Vector3.BACK, 24); for i in 16: var a := TAU * i / 16.0; A.lathe("rust", [Vector2(0.018, 0), Vector2(0.012, 0.012), Vector2(0, 0.014)], m + Vector3(cos(a) * r * 1.05, sin(a) * r * 1.05, s.z * z), Vector3(cos(a), sin(a), 0), 5)
			A.lathe("rust", [Vector2(0.15, -0.1), Vector2(0.14, s.y * 0.08), Vector2(0.18, s.y * 0.09), Vector2(0.18, s.y * 0.11), Vector2(0, s.y * 0.115)], Vector3(0, s.y * 0.9, -s.z * 0.28), Vector3.UP, 14); A.tube("steel", [Vector3(0.1, s.y * 0.94, s.z * 0.18), Vector3(0.1, s.y * 0.985, s.z * 0.18), Vector3(0.24, s.y * 0.985, s.z * 0.18)], 0.03, 7)
			A.lathe("iron", [Vector2(s.x * 0.23, 0), Vector2(s.x * 0.22, 0.05), Vector2(0, 0.06)], m + Vector3(0, -0.02, h), Vector3.BACK, 18); A.box("iron", Vector3(0.06, 0.16, 0.05), m + Vector3(s.x * 0.15, -0.02, h + 0.06), Vector3.ZERO, 0.01); A.box("iron", Vector3(s.x * 0.5, 0.05, 0.03), m + Vector3(0, 0.02, h + 0.055), Vector3.ZERO, 0.006); A.lathe("cream_plain", [Vector2(0.09, 0), Vector2(0.085, 0.03), Vector2(0, 0.03)], m + Vector3(0, s.y * 0.28, h - 0.01), Vector3.BACK, 14); A.lathe("rust", [Vector2(0.105, 0), Vector2(0.105, 0.035), Vector2(0.088, 0.035)], m + Vector3(0, s.y * 0.28, h - 0.01), Vector3.BACK, 14); A.box("black", Vector3(0.012, 0.07, 0.006), m + Vector3(0.015, s.y * 0.28 + 0.02, h + 0.022), Vector3(0, 0, -0.6), 0.0)
			for z in [-0.3, 0.3]: A.box("beam", Vector3(s.x * 0.84, 0.17, 0.2), Vector3(0, 0.085, s.z * z), Vector3.ZERO, 0.015); for x in [-1.0, 1.0]: A.box("beam", Vector3(0.2, 0.16, 0.18), Vector3(x * s.x * 0.32, 0.22, s.z * z), Vector3(0, 0, x * 0.5), 0.012)
			if s.z > 3.0:      # the mill engine: a cylinder, a crank and a flywheel on top of the frame
				var x := s.x * 0.44; A.lathe("coat", [Vector2(s.y * 0.36, -0.06), Vector2(s.y * 0.38, -0.05), Vector2(s.y * 0.38, 0.05), Vector2(s.y * 0.36, 0.06), Vector2(s.y * 0.31, 0.04), Vector2(s.y * 0.31, -0.04), Vector2(s.y * 0.36, -0.06)], Vector3(x, s.y * 0.52, 0.3), Vector3.RIGHT, 26); for i in 3: A.box("coat", Vector3(0.05, s.y * 0.66, 0.08), Vector3(x, s.y * 0.52, 0.3), Vector3(i * PI / 3.0, 0, 0), 0.01)
				A.rod("steel", Vector3(-x, s.y * 0.52, 0.3), Vector3(x + 0.05, s.y * 0.52, 0.3), 0.05, 10); A.rod("green", Vector3(-x * 1.0, s.y * 0.52, -1.2), Vector3(-x * 1.0, s.y * 0.52, -0.55), 0.17, 14); A.rod("steel", Vector3(-x, s.y * 0.52, -0.55), Vector3(-x, s.y * 0.58, 0.3), 0.03, 7)
		_:      # a wooden crate, also for looks this version does not know
			A.box("dark", s * 0.9, Vector3(0, s.y * 0.5, 0), Vector3.ZERO, 0.0); var k := maxi(2, roundi(s.y / 0.14))
			for q in [-1.0, 1.0]:
				for i in k: var y := s.y * (0.06 + 0.88 * (i + 0.5) / k); A.plank(wood, Vector3(s.x * 0.97, s.y * 0.88 / k - 0.008, 0.02), Vector3(0, y, q * s.z * 0.465), Vector3.ZERO, 0.0); A.plank(wood, Vector3(0.02, s.y * 0.88 / k - 0.008, s.z * 0.94), Vector3(q * s.x * 0.465, y, 0), Vector3.ZERO, 0.0)
				for z in [-1.0, 1.0]: A.box(dark, Vector3(0.05, s.y * 0.99, 0.05), Vector3(q * s.x * 0.47, s.y * 0.5, z * s.z * 0.47), Vector3.ZERO, 0.008); A.box(dark, Vector3(s.x, s.y * 0.11, 0.03), Vector3(0, s.y * (0.06 if q < 0.0 else 0.94), z * s.z * 0.485), Vector3.ZERO, 0.006)
			for i in 4: A.plank(wood, Vector3(s.x * 0.98, 0.02, s.z * 0.24 - 0.008), Vector3(0, s.y * 0.985, s.z * (i - 1.5) * 0.243), Vector3.ZERO, 0.0)
			A.box("rope", Vector3(s.x * 1.004, 0.014, 0.05), Vector3(0, s.y + 0.0, 0), Vector3.ZERO, 0.0); for q in [-1.0, 1.0]: A.box("rope", Vector3(0.014, s.y, 0.05), Vector3(q * s.x * 0.497, s.y * 0.5, 0), Vector3.ZERO, 0.0)
