class_name Undergrowth
extends Node3D
## Grass and pebbles around the camera, on both maps. Three draw calls, and no work for the processor: plants.gdshader puts each plant in its place
## from the same pictures the ground is painted with. Nothing here is solid.
##                kind, how many, square, reach
const RINGS := [[0, 5200, 34.0, 16.5], [0, 7000, 88.0, 43.0], [5, 2200, 52.0, 25.0]]
var world: World
var mats: Array[ShaderMaterial] = []
var _seen := {}

func start(w: World) -> void:
	world = w; name = "Undergrowth"; var r := RandomNumberGenerator.new(); r.seed = 77; var bald := _bald()
	for q in RINGS:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/plants.gdshader"); m.set_shader_parameter("noise_t", load("res://tex/noise.png")); m.set_shader_parameter("heights", w.height_tex); m.set_shader_parameter("bald", bald); m.set_shader_parameter("kind", q[0]); m.set_shader_parameter("square", q[2]); m.set_shader_parameter("reach", q[3]); mats.append(m)
		if w is BigWorld: m.set_shader_parameter("big", 1.0); m.set_shader_parameter("cells", float(w.n)); for k in ["surface", "flow"]: m.set_shader_parameter(k, w.mats[0].get_shader_parameter(k))
		var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = shape(q[0]); mm.instance_count = q[1]
		var side := ceili(sqrt(float(q[1])))      # spread evenly, then shaken
		for i in int(q[1]): mm.set_instance_transform(i, Transform3D(Basis(), Vector3((i % side + r.randf()) / side * q[2], 0, (i / side + r.randf()) / side * q[2]))); mm.set_instance_color(i, Color.WHITE); mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
		var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.custom_aabb = AABB(Vector3(-4000, -500, -4000), Vector3(8000, 3000, 8000)); add_child(n)
func _process(_dt: float) -> void:
	var main = world.obstacles.main; visible = not world.mud.depth_view and (not world is BigWorld or world._woods_on)
	if not visible: return
	var t: Truck = main.truck
	for m in mats: m.set_shader_parameter("truck", t.global_position); m.set_shader_parameter("truck_way", -t.global_basis.z)
	if world is BigWorld: return
	for k in ["splat", "paths"]:      # map packs swap these pictures
		var p = world.mats[0].get_shader_parameter(k)
		if _seen.get(k) != p: _seen[k] = p; for m in mats: m.set_shader_parameter(k, p)
## Where nothing should grow: the camp, playgrounds, places and the bed of the creek.
func _bald() -> ImageTexture:
	var side := roundi(world.half * 0.5) if world is BigWorld else World.N; var i := Image.create_empty(side, side, false, Image.FORMAT_R8); var one := world.half * 2.0 / side; var o: Obstacles = world.obstacles
	var disc := func(x: float, z: float, r: float) -> void:
		var a := Vector2(x + world.half, z + world.half) / one; var q := r / one
		for y in range(maxi(0, floori(a.y - q)), mini(side - 1, ceili(a.y + q)) + 1):
			var half := q * q - (y - a.y) * (y - a.y)
			if half >= 0.0: half = sqrt(half); var x0 := maxi(0, roundi(a.x - half)); i.fill_rect(Rect2i(x0, y, maxi(1, mini(side - 1, roundi(a.x + half)) - x0 + 1), 1), Color.WHITE)
	for c in o.data.clear: disc.call(c[0], c[1], c[2] + 1.0)
	for l in world.data.landmarks: disc.call(l.pos[0], l.pos[2], 3.0 if l.kind in ["bigtree", "flag", "mast"] else 6.0)
	if not world.bare: disc.call(world.data.camp[0], world.data.camp[2] - 6.0, 17.0)
	for c in world.data.creek: disc.call(c[0], c[2], (c[3] if c.size() > 3 else 5.0) + 0.5)
	return ImageTexture.create_from_image(i)

# ---------- shapes: colour as it is, alpha 0 is a blossom
static func shape(kind: int) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = 5 + kind
	match kind:
		0: for k in 12: _blade(st, r, r.randf_range(0.0, 0.34), r.randf_range(0.16, 0.36), 0.026, 0.13, Color(0.034, 0.045, 0.012), Color(0.098, 0.115, 0.032))
		1:
			for k in 7:
				var a := TAU * k / 7.0 + r.randf() * 0.5; var d := Vector3(cos(a), 0, sin(a)); var s := Vector3(-d.z, 0, d.x); var long := r.randf_range(0.42, 0.62); var pts := [Vector3(0, 0.02, 0), d * long * 0.5 + Vector3(0, 0.30, 0), d * long + Vector3(0, 0.20, 0)]; var c0 := Color(0.040, 0.066, 0.020); var c1 := Color(0.060, 0.098, 0.022); var n := (d * 0.5 + Vector3.UP).normalized()
				for t in [[pts[0], pts[1] - s * 0.10, pts[1] + s * 0.10, c0, c1], [pts[2], pts[1] + s * 0.10, pts[1] - s * 0.10, c1 * 1.15, c1]]: _tri(st, t[0], t[1], t[2], n, t[3], t[4], t[4])
		2:
			for k in 5: _blade(st, r, r.randf_range(0.0, 0.16), r.randf_range(0.16, 0.28), 0.022, 0.08, Color(0.040, 0.058, 0.020), Color(0.085, 0.108, 0.030))
			for k in 4:
				var a := r.randf() * TAU; var p := Vector3(cos(a) * 0.14, r.randf_range(0.22, 0.38), sin(a) * 0.14); var q := 0.036; var c := Color(0.4, 0.3, 0.1, 0.0)
				for w in 2: var u := Vector3(q, 0, 0).rotated(Vector3.UP, w * PI / 2 + a); var v := Vector3(0, 0, q).rotated(Vector3.UP, a + w * PI / 2); _tri(st, p - u, p + v + Vector3(0, 0.02, 0), p + u, Vector3.UP, c, c, c); _tri(st, p - u, p + u, p - v + Vector3(0, 0.02, 0), Vector3.UP, c, c, c)
		3:
			for k in 26: _blade(st, r, r.randf_range(0.0, 0.2), r.randf_range(0.30, 0.62), 0.04, 0.42, Color(0.060, 0.046, 0.030), Color(0.150, 0.142, 0.078))
		4:
			for k in 9: _blade(st, r, r.randf_range(0.0, 0.3), r.randf_range(0.7, 1.35), 0.026, 0.12, Color(0.052, 0.062, 0.022), Color(0.140, 0.135, 0.045))
		_:
			var stone := ball(0); var v := PackedVector3Array(); for p in stone[0]: v.append(Vector3(p.x * 0.085, p.y * 0.048 + 0.012, p.z * 0.07) * r.randf_range(0.8, 1.2))
			for i in range(0, stone[1].size(), 3):
				var a := v[stone[1][i]]; var b := v[stone[1][i + 1]]; var c := v[stone[1][i + 2]]
				if a.y + b.y + c.y < 0.0: continue
				var n := (a + b + c).normalized(); var col := Color(0.190, 0.160, 0.122) * (0.8 + 0.35 * n.y); _tri(st, a, b, c, n, col, col, col)
	return st.commit()
## A tuft that has its own place on the map (world.gd, big_world.gd), and its material.
static func tuft() -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var r := RandomNumberGenerator.new(); r.seed = 4
	for k in 16: _blade(st, r, r.randf_range(0.0, 0.42), r.randf_range(0.26, 0.56), 0.036, 0.2, Color(0.034, 0.045, 0.012), Color(0.108, 0.122, 0.034))
	return st.commit()
static func tuft_mat() -> ShaderMaterial: var m := ShaderMaterial.new(); m.shader = load("res://shaders/leaf.gdshader"); m.set_shader_parameter("sway", 1.4); m.set_shader_parameter("noise_t", load("res://tex/noise.png")); return m
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, n: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	for q in [[a, ca], [b, cb], [c, cc]]: st.set_color((q[1] as Color).linear_to_srgb()); st.set_normal(n); st.add_vertex(q[0])
static func _blade(st: SurfaceTool, r: RandomNumberGenerator, out: float, tall: float, wide: float, lean: float, low: Color, tip: Color) -> void:
	var a := r.randf() * TAU; var o := Vector3(cos(a), 0, sin(a)) * out; var b := r.randf() * TAU; var s := Vector3(cos(b), 0, sin(b)) * wide; var l := r.randf() * TAU; var t := o * 1.25 + Vector3(cos(l) * lean, tall, sin(l) * lean); _tri(st, o - s, t, o + s, Vector3(o.x, 0.4, o.z).normalized(), low, tip, low)
## A ball of 20 triangles, or of 80.
static var _balls := {}
static func ball(fine: int) -> Array:
	if _balls.has(fine): return _balls[fine]
	var g := (1.0 + sqrt(5.0)) * 0.5; var v: Array = [Vector3(-1, g, 0), Vector3(1, g, 0), Vector3(-1, -g, 0), Vector3(1, -g, 0), Vector3(0, -1, g), Vector3(0, 1, g), Vector3(0, -1, -g), Vector3(0, 1, -g), Vector3(g, 0, -1), Vector3(g, 0, 1), Vector3(-g, 0, -1), Vector3(-g, 0, 1)].map(func(p): return p.normalized())
	var f := [0, 11, 5, 0, 5, 1, 0, 1, 7, 0, 7, 10, 0, 10, 11, 1, 5, 9, 5, 11, 4, 11, 10, 2, 10, 7, 6, 7, 1, 8, 3, 9, 4, 3, 4, 2, 3, 2, 6, 3, 6, 8, 3, 8, 9, 4, 9, 5, 2, 4, 11, 6, 2, 10, 8, 6, 7, 9, 8, 1]
	for k in fine:
		var g2 := []; var mids := {}
		for i in range(0, f.size(), 3):
			var m := []
			for e in 3:
				var a: int = f[i + e]; var b: int = f[i + (e + 1) % 3]; var key := Vector2i(mini(a, b), maxi(a, b))
				if not mids.has(key): mids[key] = v.size(); v.append(((v[a] + v[b]) * 0.5).normalized())
				m.append(mids[key])
			g2.append_array([f[i], m[0], m[2], f[i + 1], m[1], m[0], f[i + 2], m[2], m[1], m[0], m[1], m[2]])
		f = g2
	f.reverse(); _balls[fine] = [v, f]; return _balls[fine]
