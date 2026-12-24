class_name RockModel
## Rock shapes, read from data/rock_shapes.json (made by tools/obstacles.py), as meshes to draw and solid shapes to hit.

static var _all := []            # one entry per shape: {id, mesh, far, hull, solid}
static var _mat: ShaderMaterial

static func all() -> Array:
	if _all.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/rock_shapes.json"))
		if d is Dictionary:
			for s in d.shapes: _all.append({"id": s.id, "mesh": _mesh(s, d.tris, 642), "far": _mesh(s, d.far, 162), "hull": points(s.hull), "solid": _solid(points(s.hull))})
	return _all
## By number: the old shapes first, then the new rocks of stone_model.gd. `solids` are the pieces to hit, `mat` is its look.
static func shape(i: int) -> Dictionary: var n := all().size(); return _all[i] if i < n else StoneModel.rocks()[i - n]
static func count() -> int: return all().size() + StoneModel.rocks().size()
static func solids(s: Dictionary) -> Array: return s.get("solids", [s.solid])
static func skin(s: Dictionary) -> ShaderMaterial: return StoneModel.mat(s.look) if s.has("look") else mat()
static func points(a: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(0, a.size(), 3): out.append(Vector3(a[i], a[i + 1], a[i + 2]) * 0.001)
	return out
static func _mesh(s: Dictionary, tris: Array, most: int) -> ArrayMesh:
	var v := points(s.verts.slice(0, most * 3)); var n := PackedVector3Array(); n.resize(v.size()); var c := PackedColorArray(); c.resize(v.size()); var ix := PackedInt32Array(); ix.resize(tris.size())
	for i in range(0, tris.size(), 3):
		var a := int(tris[i]); var b := int(tris[i + 1]); var e := int(tris[i + 2]); var f := (v[e] - v[a]).cross(v[b] - v[a])
		if f.dot(v[a]) < 0.0: f = -f; ix[i] = a; ix[i + 1] = e; ix[i + 2] = b
		else: ix[i] = a; ix[i + 1] = b; ix[i + 2] = e
		n[a] += f; n[b] += f; n[e] += f
	# x: scuffed edge
	for i in v.size(): n[i] = n[i].normalized(); c[i] = Color(s.edge[i] / 99.0, 0, 0)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = n; arr[Mesh.ARRAY_COLOR] = c; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m
static func mat() -> ShaderMaterial:
	if _mat == null: _mat = ShaderMaterial.new(); _mat.shader = load("res://shaders/stone.gdshader"); _mat.set_shader_parameter("stone_t", load("res://tex/stone.png")); _mat.set_shader_parameter("noise_t", load("res://tex/noise.png"))
	return _mat
## One solid shape is shared by all rocks of its kind, each at its own size: building thousands of them takes seconds.
static func _solid(p: PackedVector3Array) -> ConvexPolygonShape3D: var c := ConvexPolygonShape3D.new(); c.points = p; return c
