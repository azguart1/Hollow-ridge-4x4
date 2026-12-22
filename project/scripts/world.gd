class_name World
extends Node3D
## Loads the map and answers questions about it: height, ground type, water, anchors.

const N := 1024
const S := 2.0
const HALF := (N - 1) * S * 0.5
var h: PackedFloat32Array
var splat: Image
var data: Dictionary
var water := 12.0
var creek: PackedVector3Array = []
var trees: PackedFloat32Array
var tree_cells := {}
var landmark_nodes: Array = []
var crate_nodes: Array = []

func height(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / S, 0.0, N - 1.001); var fz := clampf((z + HALF) / S, 0.0, N - 1.001)
	var ix := int(fx); var iz := int(fz); fx -= ix; fz -= iz
	var i := iz * N + ix
	return lerpf(lerpf(h[i], h[i + 1], fx), lerpf(h[i + N], h[i + N + 1], fx), fz)

func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - 1.5, z) - height(x + 1.5, z), 3.0, height(x, z - 1.5) - height(x, z + 1.5)).normalized()

## [grip, drag]
func ground_at(p: Vector3) -> Array:
	if p.y > height(p.x, p.z) + 0.2:
		return [1.05, 0.0]
	var c := splat.get_pixel(clampi(roundi((p.x + HALF) / S), 0, N - 1), clampi(roundi((p.z + HALF) / S), 0, N - 1))
	var mu := lerpf(0.86, 0.98, c.r); var drag := lerpf(0.035, 0.008, c.r)
	mu = lerpf(mu, 0.6, clampf(c.b * (1.0 - c.r * 0.5), 0.0, 1.0)); drag = lerpf(drag, 0.05, c.b)
	mu = lerpf(mu, 0.58, c.g); drag = lerpf(drag, 0.13, c.g)
	return [mu, drag]

func water_level(p: Vector3) -> float:
	var best := 36.0; var lv := -999.0
	if height(p.x, p.z) < water:
		return water
	for c in creek:
		var d := Vector2(c.x - p.x, c.z - p.z).length_squared()
		if d < best:
			best = d; lv = c.y
	return lv

func water_depth(p: Vector3) -> float:
	return maxf(0.0, water_level(p) - p.y)

func find_anchor(from: Vector3, dir: Vector3):
	var flat := Vector3(dir.x, 0, dir.z).normalized()
	var best = null; var score := 0.0
	var c := Vector2i(floori(from.x / 128.0), floori(from.z / 128.0))
	for cx in [c.x - 1, c.x, c.x + 1]:
		for cz in [c.y - 1, c.y, c.y + 1]:
			for i in tree_cells.get(Vector2i(cx, cz), []):
				var p := Vector3(trees[i], trees[i + 1] + 0.9, trees[i + 2])
				var d := p - from; var l := d.length()
				if l < 5.0 or l > 32.0: continue
				var a := d.normalized().dot(flat)
				if a > 0.72 and a * 2.0 - l / 40.0 > score:
					score = a * 2.0 - l / 40.0; best = p
	if best != null:
		return best
	for up in [0.0, 0.12, 0.25, 0.4, 0.6, -0.1]:
		var q := PhysicsRayQueryParameters3D.create(from + Vector3.UP * 0.6, from + Vector3.UP * 0.6 + (dir + Vector3.UP * up).normalized() * 30.0, 1)
		var r := get_world_3d().direct_space_state.intersect_ray(q)
		if r and from.distance_to(r.position) > 5.0:
			return r.position
	return null

func build() -> void:
	h = FileAccess.get_file_as_bytes("res://data/height.bin").to_float32_array()
	splat = (load("res://data/splat.png") as Texture2D).get_image()
	if splat.is_compressed(): splat.decompress()
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	water = data.water
	for c in data.creek: creek.append(Vector3(c[0], c[1], c[2]))
	_ground(); _water(); _trees(); _rocks(); _grass(); _places()

func _ground() -> void:
	var img := Image.create_from_data(N, N, false, Image.FORMAT_RF, h.to_byte_array())
	var ht := ImageTexture.create_from_image(img)
	var mats := []
	for sink in [0.0, 1.2]:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/ground.gdshader")
		m.set_shader_parameter("heights", ht); m.set_shader_parameter("heights_smooth", ht); m.set_shader_parameter("splat", load("res://data/splat.png")); m.set_shader_parameter("sink", sink)
		for t in ["grass", "dirt", "rock", "snow", "mud"]: m.set_shader_parameter(t + "_t", load("res://tex/%s.png" % t))
		mats.append(m)
	var hi := _patch(64, 1); var lo := _patch(64, 4)
	for cz in 16:
		for cx in 16:
			var top := -1e9; var bot := 1e9
			for z in range(cz * 64, mini(cz * 64 + 65, N), 4):
				for x in range(cx * 64, mini(cx * 64 + 65, N), 4):
					top = maxf(top, h[z * N + x]); bot = minf(bot, h[z * N + x])
			for k in 2:
				var i := MeshInstance3D.new(); i.mesh = [hi, lo][k]; i.material_override = mats[k]
				i.position = Vector3(cx * 128.0 - HALF, 0, cz * 128.0 - HALF)
				i.custom_aabb = AABB(Vector3(0, bot - 15, 0), Vector3(128, top - bot + 30, 128))
				if k == 0: i.visibility_range_end = 430.0
				else:
					i.visibility_range_begin = 430.0; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				add_child(i)
	var shape := HeightMapShape3D.new(); shape.map_width = N; shape.map_depth = N
	var half := PackedFloat32Array(); half.resize(h.size())
	for i in h.size(): half[i] = h[i] / S
	shape.map_data = half
	var body := StaticBody3D.new(); body.collision_layer = 1; var cs := CollisionShape3D.new(); cs.shape = shape; cs.scale = Vector3.ONE * S; body.add_child(cs); add_child(body)

func _patch(cells: int, step: int) -> ArrayMesh:
	var n := cells / step
	var v := PackedVector3Array(); var ix := PackedInt32Array(); var nr := PackedVector3Array()
	for z in range(-1, n + 2):
		for x in range(-1, n + 2):
			var edge := x < 0 or z < 0 or x > n or z > n
			v.append(Vector3(clampi(x, 0, n) * step * S, -9.0 if edge else 0.0, clampi(z, 0, n) * step * S)); nr.append(Vector3.UP)
	var w := n + 3
	for z in w - 1:
		for x in w - 1:
			var a := z * w + x
			ix.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _water() -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/water.gdshader")
	var p := PlaneMesh.new(); p.size = Vector2(900, 700); p.material = m
	var i := MeshInstance3D.new(); i.mesh = p; i.position = Vector3(40, water, 95); add_child(i)
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for k in creek.size():
		var a := creek[maxi(k - 1, 0)]; var b := creek[mini(k + 1, creek.size() - 1)]
		var sd := (b - a).cross(Vector3.UP).normalized() * 6.5
		for s in [-1.0, 1.0]:
			st.set_normal(Vector3.UP); st.add_vertex(creek[k] + sd * s)
	var m2 := m.duplicate(); m2.set_shader_parameter("flow", 1.0); st.set_material(m2)
	var c := MeshInstance3D.new(); c.mesh = st.commit(); add_child(c)

func _cone(st: SurfaceTool, y0: float, y1: float, r: float, seg: int, col: Color, jag := 0.0) -> void:
	for k in seg:
		var a := TAU * k / seg; var b := TAU * (k + 1) / seg; var m := (a + b) * 0.5
		var p0 := Vector3(cos(a) * r, y0, sin(a) * r); var p1 := Vector3(cos(b) * r, y0, sin(b) * r); var pm := Vector3(cos(m) * r * (1.0 - jag), y0 + r * jag * 0.7, sin(m) * r * (1.0 - jag)); var t := Vector3(0, y1, 0)
		var nn := Vector3(cos(m), 0.55, sin(m)).normalized()
		for tri in [[p0, t, pm], [pm, t, p1]]:
			for v in tri:
				st.set_color(col.lightened(0.16) if v.y > y0 + 0.5 else col.darkened(0.12)); st.set_normal(nn); st.add_vertex(v)

func _tree_mesh(kind: int, lod: int) -> ArrayMesh:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := Color(0.13, 0.25, 0.13)
	if kind == 0:
		if lod == 0:
			_cone(st, -0.3, 7.5, 0.24, 6, Color(0.28, 0.2, 0.13))
			for t in [[1.5, 4.6, 2.3], [2.9, 6.2, 1.95], [4.4, 7.7, 1.55], [6.0, 9.2, 1.1], [7.6, 10.6, 0.65]]: _cone(st, t[0], t[1], t[2], 9, g, 0.24)
		else:
			_cone(st, 1.0, 6.6, 2.2, 5, g); _cone(st, 4.4, 10.6, 1.45, 5, g)
	else:
		var y := Color(0.5, 0.48, 0.16)
		_cone(st, -0.3, 6.5, 0.17, 5, Color(0.72, 0.7, 0.64))
		for b in ([[0, 5.6, 0, 1.7], [0.7, 4.4, 0.4, 1.25], [-0.7, 4.8, -0.5, 1.2], [0.1, 7.0, -0.2, 1.15]] if lod == 0 else [[0, 5.5, 0, 1.9]]):
			var sm := SphereMesh.new(); sm.radius = b[3]; sm.height = b[3] * 2.1; sm.radial_segments = 8 if lod == 0 else 5; sm.rings = 4 if lod == 0 else 2
			var ar := sm.get_mesh_arrays(); var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]
			for ii in ar[Mesh.ARRAY_INDEX]:
				var q := vs[ii] * (0.88 + 0.24 * absf(sin(vs[ii].x * 5.0 + vs[ii].y * 7.0 + vs[ii].z * 3.0)))
				st.set_color(y.darkened(0.25 - 0.2 * ns[ii].y)); st.set_normal(ns[ii]); st.add_vertex(q + Vector3(b[0], b[1], b[2]))
	return st.commit()

func _trees() -> void:
	trees = FileAccess.get_file_as_bytes("res://data/trees.bin").to_float32_array()
	for i in range(0, trees.size(), 5):
		var c := Vector2i(floori(trees[i] / 128.0), floori(trees[i + 2] / 128.0))
		if not tree_cells.has(c): tree_cells[c] = []
		tree_cells[c].append(i)
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/leaf.gdshader")
	var meshes := [[_tree_mesh(0, 0), _tree_mesh(0, 1)], [_tree_mesh(1, 0), _tree_mesh(1, 1)]]
	for c in tree_cells:
		var body := StaticBody3D.new(); body.collision_layer = 1; add_child(body)
		var org := Vector3(c.x * 128.0 + 64.0, 0, c.y * 128.0 + 64.0)
		for kind in 2:
			var tf: Array[Transform3D] = []
			for i in tree_cells[c]:
				if int(trees[i + 4]) != kind: continue
				var s := trees[i + 3]
				tf.append(Transform3D(Basis(Vector3.UP, trees[i] * 7.0).scaled(Vector3(s, s * (0.9 + fmod(absf(trees[i + 2]), 0.3)), s)), Vector3(trees[i], trees[i + 1], trees[i + 2]) - org))
				var cy := CylinderShape3D.new(); cy.radius = 0.24 * s; cy.height = 4.0
				var cs := CollisionShape3D.new(); cs.shape = cy; cs.position = Vector3(trees[i], trees[i + 1] + 1.6, trees[i + 2]); body.add_child(cs)
			if tf.is_empty(): continue
			for lod in 2:
				_scatter(meshes[kind][lod], tf, org, m, 0.0 if lod == 0 else 230.0, 230.0 if lod == 0 else 2600.0, lod == 0)

func _scatter(mesh: Mesh, tf: Array[Transform3D], org: Vector3, m: Material, from: float, to: float, shadow: bool) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = tf.size()
	for i in tf.size(): mm.set_instance_transform(i, tf[i])
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.position = org
	n.visibility_range_begin = from; n.visibility_range_end = to
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

func _rock_mesh(seed_: int) -> Array:
	var r := RandomNumberGenerator.new(); r.seed = seed_
	var sm := SphereMesh.new(); sm.radius = 1.0; sm.height = 2.0; sm.radial_segments = 9; sm.rings = 5
	var ar := sm.get_mesh_arrays(); var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]
	var cuts := []
	for k in 9: cuts.append([Vector3(r.randf_range(-1, 1), r.randf_range(-0.6, 1), r.randf_range(-1, 1)).normalized(), r.randf_range(0.55, 0.85)])
	for i in vs.size():
		var p := vs[i] * Vector3(1.0, 0.8, 0.92)
		for c in cuts:
			var d: float = p.dot(c[0]) - c[1]
			if d > 0.0: p -= c[0] * d
		vs[i] = p
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var idx: PackedInt32Array = ar[Mesh.ARRAY_INDEX]
	for i in range(0, idx.size(), 3):
		var a := vs[idx[i]]; var b := vs[idx[i + 1]]; var c := vs[idx[i + 2]]
		var n := (c - a).cross(b - a)
		if n.length() < 1e-5: continue
		n = n.normalized()
		for v in [a, b, c]:
			var sh := r.randf_range(0.92, 1.05); var moss := clampf(n.y - 0.75, 0.0, 0.25) * 1.6
			st.set_color(Color(0.47 * sh, 0.45 * sh, 0.41 * sh).lerp(Color(0.36, 0.4, 0.24), moss)); st.set_normal(n); st.add_vertex(v)
	return [st.commit(), vs]

func _rocks() -> void:
	var r := FileAccess.get_file_as_bytes("res://data/rocks.bin").to_float32_array()
	var kinds := [_rock_mesh(3), _rock_mesh(8), _rock_mesh(15)]
	var m := StandardMaterial3D.new(); m.vertex_color_use_as_albedo = true; m.roughness = 0.95
	var shapes := {}; var cells := {}
	for i in range(0, r.size(), 4):
		var c := Vector2i(floori(r[i] / 128.0), floori(r[i + 2] / 128.0))
		if not cells.has(c): cells[c] = []
		cells[c].append(i)
	for c in cells:
		var body := StaticBody3D.new(); body.collision_layer = 1; add_child(body)
		var org := Vector3(c.x * 128.0 + 64.0, 0, c.y * 128.0 + 64.0)
		var tf := [[], [], []]
		for i in cells[c]:
			var k: int = (int(i) / 4) % 3
			var s: float = snappedf(r[i + 3], 0.05)
			var b := Basis(Vector3.UP, r[i] * 3.0)
			var key := [k, s]
			if not shapes.has(key):
				var pts := PackedVector3Array(); var seen := {}
				for v in kinds[k][1]:
					var q: Vector3 = (v * s).snapped(Vector3.ONE * 0.01)
					if not seen.has(q): seen[q] = true; pts.append(q)
				var cp := ConvexPolygonShape3D.new(); cp.points = pts; shapes[key] = cp
			var cs := CollisionShape3D.new(); cs.shape = shapes[key]; cs.transform = Transform3D(b, Vector3(r[i], r[i + 1], r[i + 2])); body.add_child(cs)
			tf[k].append(Transform3D(b.scaled(Vector3.ONE * s), Vector3(r[i], r[i + 1], r[i + 2]) - org))
		for k in 3:
			if not tf[k].is_empty():
				var t: Array[Transform3D] = []; t.assign(tf[k]); _scatter(kinds[k][0], t, org, m, 0.0, 700.0, true)

func _grass() -> void:
	var g := FileAccess.get_file_as_bytes("res://data/grass.bin").to_float32_array()
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); var rr := RandomNumberGenerator.new(); rr.seed = 4
	for k in 11:
		var a := rr.randf() * TAU; var o := Vector3(rr.randf_range(-0.4, 0.4), 0, rr.randf_range(-0.4, 0.4)); var sd := Vector3(cos(a), 0, sin(a)) * 0.05; var tip := o + Vector3(rr.randf_range(-0.2, 0.2), rr.randf_range(0.3, 0.62), rr.randf_range(-0.2, 0.2))
		for v in [o - sd, tip, o + sd]:
			st.set_normal(Vector3(0, 1, 0)); st.set_color(Color(0.3, 0.36, 0.16) if v.y < 0.1 else Color(0.55, 0.56, 0.27)); st.add_vertex(v)
	var mesh := st.commit(); var m := ShaderMaterial.new(); m.shader = load("res://shaders/leaf.gdshader"); m.set_shader_parameter("sway", 1.4)
	var cells := {}
	for i in range(0, g.size(), 4):
		var c := Vector2i(floori(g[i] / 64.0), floori(g[i + 2] / 64.0))
		if not cells.has(c):
			var t: Array[Transform3D] = []; cells[c] = t
		var s := g[i + 3]
		cells[c].append(Transform3D(Basis(Vector3.UP, g[i] * 5.0).scaled(Vector3(s * 1.3, s, s * 1.3)), Vector3(g[i], g[i + 1], g[i + 2]) - Vector3(c.x * 64.0 + 32.0, 0, c.y * 64.0 + 32.0)))
	for c in cells: _scatter(mesh, cells[c], Vector3(c.x * 64.0 + 32.0, 0, c.y * 64.0 + 32.0), m, 0.0, 120.0, false)

func _places() -> void:
	for l in data.landmarks:
		var n := Places.make(l.kind); n.position = Vector3(l.pos[0], height(l.pos[0], l.pos[2]) if l.kind != "dock" else l.pos[1], l.pos[2]); n.rotation.y = l.get("rot", fmod(absf(l.pos[0]) * 0.37, TAU)); add_child(n); landmark_nodes.append(n)
	for c in data.crates:
		var n := Places.make("crate"); n.position = Vector3(c[0], c[1], c[2]); add_child(n); crate_nodes.append(n)
	var camp := Places.make("garage"); camp.position = Vector3(data.camp[0], data.camp[1], data.camp[2]); add_child(camp)
