class_name JobArt
## How everything that belongs to objectives looks: cargo, pallets, sign posts, flags, rings and beacons. Drawn in code, like places.gd.

static func _m(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D: return TruckModel.mat(c, rough, metal)
static func _part(n: Node3D, m: Mesh, mat: Material, at := Vector3.ZERO, turn := Vector3.ZERO, size := Vector3.ONE) -> MeshInstance3D:
	var i := MeshInstance3D.new(); i.mesh = m; i.material_override = mat; i.position = at; i.rotation = turn; i.scale = size; n.add_child(i); return i
static func _glow(c: Color, a: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.albedo_color = Color(c, a); m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.disable_fog = true; return m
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
	var n := Node3D.new(); TruckModel.rod(n, Vector3(0, -0.4, 0), Vector3(0, tall, 0), 0.025, _m(Color(0.85, 0.85, 0.82), 0.5)); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var w := 0.95; var h := 0.55
	for k in 6:      # a little wave in the cloth
		var a := k / 6.0; var b := (k + 1) / 6.0; var za := sin(a * 6.0) * 0.07 * a; var zb := sin(b * 6.0) * 0.07 * b
		for v in [Vector3(a * w, -a * 0.1, za), Vector3(b * w, -b * 0.1, zb), Vector3(a * w, -h + a * 0.1, za), Vector3(b * w, -b * 0.1, zb), Vector3(b * w, -h + b * 0.1, zb), Vector3(a * w, -h + a * 0.1, za)]: st.set_normal(Vector3.BACK); st.add_vertex(v)
	var m := _m(c, 0.8); m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.emission_enabled = true; m.emission = c * 0.25; _part(n, st.commit(), m, Vector3(0, tall - 0.06, 0)); return n
static func post(name_: String) -> Node3D:
	var n := Node3D.new(); var wood := _m(Color(0.36, 0.25, 0.15), 0.95)
	for x in [-1.05, 1.05]: TruckModel.rod(n, Vector3(x, -0.7, 0), Vector3(x, 2.35, 0), 0.075, wood)
	TruckModel.box(n, Vector3(2.75, 0.62, 0.09), Vector3(0, 1.95, 0), wood); TruckModel.box(n, Vector3(3.0, 0.08, 0.34), Vector3(0, 2.4, 0), _m(Color(0.2, 0.24, 0.2), 0.9))
	for s in [1.0, -1.0]: var l := Label3D.new(); l.text = name_; l.font_size = 72; l.pixel_size = minf(0.0042, 1.85 / maxf(name_.length() * 38.0, 1.0)); l.outline_size = 10; l.modulate = Color(1, 0.9, 0.68); l.position = Vector3(0, 1.95, 0.09 * s); l.rotation.y = 0.0 if s > 0 else PI; n.add_child(l)
	for k in 3: var d := _part(n, _tube(0.29, 0.86, 14), _m([Color(0.16, 0.3, 0.48), Color(0.55, 0.2, 0.12), Color(0.3, 0.32, 0.3)][k], 0.5, 0.3), Vector3(1.7 + k * 0.62, 0.42, -0.35 + (k % 2) * 0.5)); d.set_meta("stands", 0.42)
	return n
static func pallet() -> Node3D:
	var n := Node3D.new(); var wood := _m(Color(0.55, 0.43, 0.28), 0.95)
	for k in 6: TruckModel.box(n, Vector3(1.7, 0.03, 0.2), Vector3(0, 0.1, -0.7 + k * 0.28), wood)
	for x in [-0.75, 0.0, 0.75]: TruckModel.box(n, Vector3(0.12, 0.1, 1.6), Vector3(x, 0.04, 0), wood)
	return n
## A wooden stand with a camera sign, pointing at the view.
static func camera_post(c: Color) -> Node3D:
	var n := Node3D.new(); var wood := _m(Color(0.36, 0.25, 0.15), 0.95); var p := Node3D.new(); p.position = Vector3(3.6, 0, 0); n.add_child(p); TruckModel.rod(p, Vector3(0, -0.6, 0), Vector3(0, 1.5, 0), 0.07, wood)
	TruckModel.box(p, Vector3(0.85, 0.62, 0.07), Vector3(0, 1.65, 0), wood)
	for s in [-1.0, 1.0]: TruckModel.box(p, Vector3(0.5, 0.3, 0.02), Vector3(0, 1.63, 0.045 * s), _m(c)); TruckModel.box(p, Vector3(0.16, 0.08, 0.02), Vector3(0.08, 1.82, 0.045 * s), _m(c)); _part(p, _tube(0.1, 0.03, 20), _m(Color(0.1, 0.1, 0.1), 0.3), Vector3(0, 1.63, 0.06 * s), Vector3(PI * 0.5, 0, 0))
	return n
## Coloured ribbon on a stake beside a trail board: something different today.
static func ribbon(c: Color) -> Node3D:
	var n := Node3D.new(); TruckModel.rod(n, Vector3(0, -0.4, 0), Vector3(0, 1.9, 0), 0.04, _m(Color(0.45, 0.33, 0.2), 0.95)); var f := flag(c, 1.9); f.scale = Vector3(0.8, 1, 0.8); n.add_child(f); return n
static func trunk(long: float, r: float) -> Node3D:
	var n := Node3D.new(); var bark := _m(Color(0.27, 0.19, 0.12), 1.0); _part(n, _tube(r, long, 12), bark, Vector3.ZERO, Vector3(0, 0, PI * 0.5))
	for s in [-1.0, 1.0]: _part(n, _tube(r * 0.93, 0.02, 12), _m(Color(0.72, 0.56, 0.36), 0.9), Vector3(s * long * 0.5, 0, 0), Vector3(0, 0, PI * 0.5))
	for k in 4: TruckModel.rod(n, Vector3(-1.5 + k * 0.95, 0, 0), Vector3(-1.4 + k * 0.95, sin(k * 2.3) * (r + 0.22), cos(k * 2.3) * (r + 0.22)), 0.035, bark)
	return n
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
	var n := Node3D.new(); var m := _m(Color(0.06, 0.06, 0.06), 0.5, 0.4)
	for z in [-0.42, 0.42]:
		TruckModel.rod(n, Vector3(-size.x * 0.5, 0.05, z * size.y), Vector3(size.x * 0.5, 0.05, z * size.y), 0.022, m)
		for x in [-1.0, 1.0]: TruckModel.rod(n, Vector3(x * size.x * 0.46, -0.05, z * size.y), Vector3(x * size.x * 0.46, 0.05, z * size.y), 0.02, m)
	return n
static func sacks() -> Node3D:
	var n := Node3D.new()
	for k in 6: var s := cargo({"look": "sack", "size": Vector3(0.62, 0.2, 0.42), "color": Color(0.66, 0.6, 0.47)}); s.position = Vector3((k % 2) * 0.66 - 0.33, (k / 4) * 0.19, ((k / 2) % 2) * 0.46 - 0.23); n.add_child(s)
	return n
## One piece of cargo, standing on its own middle.
static func cargo(c: Dictionary) -> Node3D:
	var n := Node3D.new(); var s: Vector3 = c.size; var mid := Vector3(0, s.y * 0.5, 0); var m := _m(c.color); var dark := _m(c.color.darkened(0.45)); var black := _m(Color(0.07, 0.07, 0.07), 0.6); var steel := _m(Color(0.55, 0.56, 0.56), 0.4, 0.6)
	match c.look:
		"logs":
			for k in 7: var row := k / 3; var a := _part(n, _tube(s.y * 0.17, s.z, 8), dark if k % 2 else m, Vector3((k % 3 - 1) * s.x * 0.31 + (row % 2) * s.x * 0.1, s.y * (0.18 + 0.31 * row), 0), Vector3(PI * 0.5, 0, 0)); a.scale.y = 1.0 - 0.06 * (k % 2)
			for z in [-0.25, 0.25]: TruckModel.box(n, Vector3(s.x * 1.02, 0.015, 0.03), Vector3(0, s.y * 0.97, s.z * z), black)
		"sack":
			var b := SphereMesh.new(); b.radius = 0.5; b.height = 1.0; b.radial_segments = 14; b.rings = 8; _part(n, b, m, mid, Vector3.ZERO, Vector3(s.x, s.y * 1.05, s.z)); TruckModel.box(n, Vector3(s.x * 0.72, s.y * 0.72, s.z * 0.82), mid, m); TruckModel.box(n, Vector3(s.x * 0.3, 0.012, s.z * 0.3), Vector3(0, s.y * 1.02, 0), dark)
		"glass":
			for x in [-0.5, 0.5]: TruckModel.box(n, Vector3(0.05, s.y, 0.06), Vector3(x * s.x, s.y * 0.5, -s.z * 0.46), _m(Color(0.6, 0.45, 0.28))); TruckModel.box(n, Vector3(0.05, s.y, 0.06), Vector3(x * s.x, s.y * 0.5, s.z * 0.46), _m(Color(0.6, 0.45, 0.28))); TruckModel.box(n, Vector3(0.05, 0.07, s.z), Vector3(x * s.x, s.y * 0.95, 0), _m(Color(0.6, 0.45, 0.28)))
			TruckModel.box(n, Vector3(s.x, 0.06, s.z), Vector3(0, 0.03, 0), _m(Color(0.6, 0.45, 0.28)))
			for k in 3: TruckModel.box(n, Vector3(0.015, s.y * 0.84, s.z * 0.88), Vector3((k - 1) * s.x * 0.24, s.y * 0.5, 0), _m(c.color, 0.08, 0.3))
		"generator":
			TruckModel.box(n, Vector3(s.x * 0.62, s.y * 0.55, s.z * 0.6), Vector3(-s.x * 0.1, s.y * 0.42, 0), m); TruckModel.box(n, Vector3(s.x * 0.24, s.y * 0.4, s.z * 0.5), Vector3(s.x * 0.32, s.y * 0.38, 0), steel); TruckModel.box(n, Vector3(s.x * 0.45, s.y * 0.12, s.z * 0.5), Vector3(-s.x * 0.08, s.y * 0.76, 0), black)
			for x in [-0.48, 0.48]:
				for z in [-0.46, 0.46]: TruckModel.rod(n, Vector3(x * s.x, 0, z * s.z), Vector3(x * s.x, s.y * 0.97, z * s.z), 0.022, black)
				TruckModel.rod(n, Vector3(x * s.x, s.y * 0.97, -0.46 * s.z), Vector3(x * s.x, s.y * 0.97, 0.46 * s.z), 0.022, black)
			for z in [-0.46, 0.46]:
				for y in [0.03, 0.97]: TruckModel.rod(n, Vector3(-0.48 * s.x, y * s.y, z * s.z), Vector3(0.48 * s.x, y * s.y, z * s.z), 0.022, black)
		"drum":
			_part(n, _tube(s.x * 0.5, s.y, 20), _m(c.color, 0.45, 0.3), mid)
			for y in [0.02, 0.35, 0.66, 0.98]: _part(n, _tube(s.x * 0.52, 0.025, 20), _m(c.color.lightened(0.1), 0.45, 0.3), Vector3(0, s.y * y, 0))
			_part(n, _tube(0.035, 0.02, 10), steel, Vector3(s.x * 0.28, s.y + 0.015, 0))
		"pipes":
			for k in 5: _part(n, _tube(s.y * 0.23, s.z, 12), _m(c.color, 0.35, 0.6), Vector3(((k % 3) - 1) * s.x * 0.33 if k < 3 else (k - 3.5) * s.x * 0.33, s.y * (0.24 if k < 3 else 0.66), 0), Vector3(PI * 0.5, 0, 0)); 
			for z in [-0.3, 0.3]: TruckModel.box(n, Vector3(s.x * 0.98, 0.02, 0.05), Vector3(0, s.y * 0.9, s.z * z), _m(Color(0.85, 0.35, 0.1)))
			TruckModel.box(n, Vector3(0.22, 0.22, 0.01), Vector3(0, s.y * 0.4, s.z * 0.5 + 0.02), _m(Color(0.9, 0.12, 0.08)))
		"canoe":      # upside down, the way you carry one
			var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rows := 12; var ribs := 8; var at := func(i: int, k: int) -> Vector3: var z := -1.0 + 2.0 * i / rows; var w := pow(maxf(1.0 - z * z, 0.0), 0.6); var a := PI * k / ribs; return Vector3(cos(a) * s.x * 0.5 * maxf(w, 0.03), sin(a) * s.y * (0.72 + 0.28 * w) * (0.35 + 0.65 * minf(w * 1.6, 1.0)) , z * s.z * 0.5)
			for i in rows:
				for k in ribs:
					var q := [at.call(i, k), at.call(i + 1, k), at.call(i + 1, k + 1), at.call(i, k + 1)]
					for t in [0, 2, 1, 0, 3, 2]: st.set_smooth_group(0); st.add_vertex(q[t])
			st.generate_normals(); var paint := _m(c.color, 0.35); paint.cull_mode = BaseMaterial3D.CULL_DISABLED; _part(n, st.commit(), paint)
			for z in [-0.2, 0.2]: TruckModel.box(n, Vector3(s.x * 0.95, 0.02, 0.06), Vector3(0, 0.03, s.z * z), _m(Color(0.6, 0.45, 0.28)))
		"timber":
			for y in 4:
				for x in 5: TruckModel.box(n, Vector3(s.x / 5.0 - 0.02, s.y / 4.0 - 0.02, s.z * (1.0 - 0.03 * ((x + y) % 3))), Vector3((x - 2) * s.x / 5.0, (y + 0.5) * s.y / 4.0, 0), _m(c.color.darkened(0.06 * ((x * 3 + y * 5) % 4)), 0.9))
			for z in [-0.32, 0.32]: TruckModel.box(n, Vector3(s.x + 0.03, 0.02, 0.06), Vector3(0, s.y + 0.01, s.z * z), _m(Color(0.85, 0.4, 0.1))); TruckModel.box(n, Vector3(0.02, s.y, 0.06), Vector3(s.x * 0.5 + 0.01, s.y * 0.5, s.z * z), _m(Color(0.85, 0.4, 0.1))); TruckModel.box(n, Vector3(0.02, s.y, 0.06), Vector3(-s.x * 0.5 - 0.01, s.y * 0.5, s.z * z), _m(Color(0.85, 0.4, 0.1)))
		"boiler":
			var iron := _m(c.color, 0.6, 0.5); var rust := _m(Color(0.42, 0.2, 0.1), 0.95); _part(n, _tube(s.x * 0.42, s.z * 0.92, 22), iron, Vector3(0, s.y * 0.52, 0), Vector3(PI * 0.5, 0, 0))
			for z in [-0.46, -0.16, 0.16, 0.46]: _part(n, _tube(s.x * 0.445, 0.06, 22), rust, Vector3(0, s.y * 0.52, s.z * z), Vector3(PI * 0.5, 0, 0))
			_part(n, _tube(0.14, s.y * 0.18, 14), rust, Vector3(0, s.y * 0.97, -s.z * 0.28)); _part(n, _tube(s.x * 0.2, 0.05, 16), rust, Vector3(0, s.y * 0.5, s.z * 0.47), Vector3(PI * 0.5, 0, 0))
			for z in [-0.3, 0.3]: TruckModel.box(n, Vector3(s.x * 0.8, 0.16, 0.18), Vector3(0, 0.08, s.z * z), _m(Color(0.4, 0.3, 0.19)))
		_:      # a wooden crate, also for looks this version does not know
			TruckModel.box(n, s * 0.94, mid, m)
			for y in [0.06, 0.5, 0.94]: TruckModel.box(n, Vector3(s.x, s.y * 0.12, s.z), Vector3(0, s.y * y, 0), dark if y != 0.5 else m)
			for x in [-0.47, 0.47]:
				for z in [-0.47, 0.47]: TruckModel.box(n, Vector3(0.05, s.y * 0.99, 0.05), Vector3(x * s.x, s.y * 0.5, z * s.z), dark)
	return n
