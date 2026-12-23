class_name VehicleGlb
## A player's own 3D model. The file is checked first: its size, how many triangles and pictures, and that every number in it points inside the file.
## Then a clean copy with only shapes, colours and pictures in it goes to Godot's glTF reader. Extras, scripts, lamps, cameras, animation and links to other files never get that far.
## Under "parts" a truck.json says which pieces of the model are what, "fix" turns and scales it, "looks" says what each material is.

const MAX_FILE := 32 * 1024 * 1024
const MAX_TRIS := 200000
const MAX_NODES := 1500
const MAX_SIDE := 4096
const MAX_PIXELS := 40000000
const BIG := "the model file is too big. 32 MB is the most"
const ROLES := ["body", "wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr", "axle_f", "axle_r", "bumper_f", "bumper_r", "none"]
const ROLE_NAMES := {"body": "Body", "wheel_fl": "Wheel, front left", "wheel_fr": "Wheel, front right", "wheel_rl": "Wheel, back left", "wheel_rr": "Wheel, back right", "axle_f": "Front axle", "axle_r": "Back axle", "bumper_f": "Front bumper", "bumper_r": "Back bumper", "none": "Leave out"}
const LOOKS := ["own", "paint", "glass", "chrome", "steel", "dark", "rubber", "lamp", "tail", "amber", "red"]
const LOOK_NAMES := {"own": "As in the model", "paint": "Truck paint", "glass": "Glass", "chrome": "Chrome", "steel": "Steel", "dark": "Dark plastic", "rubber": "Rubber", "lamp": "Headlamp", "tail": "Tail lamp", "amber": "Turn signal", "red": "Red"}
static var how := {}            # model key -> {file, parts, fix, looks}: which truck.json belongs to a model name in spec.model
static var _open := {}          # file -> pieces, the last few models
static var _why := {}           # file -> what check() said, with the file's time, so it is only read again after a change

# ---------- truck.json
static func read(r: TruckLibrary.Reader, d: Dictionary, t: Dictionary, dir: String) -> void:
	if r.wrong != "" or dir.begins_with("res://"): return      # ours are imported and made to fit
	var h := {"file": t.model, "parts": {}, "looks": {}, "fix": {}}; var ps := r.group(d, "parts"); var n := 0
	for k in ps:
		if not k in ROLES: r.no("there is no part called \"%s\"" % str(k).left(24)); return
		for x in r.list(ps, k, MAX_NODES):
			if x is String and x.length() <= 80: h.parts[x] = k; n += 1
			else: r.no("\"parts\" must be names of pieces in the model"); return
	var ls := r.group(d, "looks")
	if n > MAX_NODES or ls.size() > 64: r.no("\"parts\" or \"looks\" is too long"); return
	for k in ls: if str(k).length() <= 80 and ls[k] is String and ls[k] in LOOKS: h.looks[k] = ls[k]
	var f := r.group(d, "fix"); h.fix = {"scale": r.num(f, "scale", 0.0001, 1000.0, 1.0), "turn": r.vec(f, "turn", -360.0, 360.0, Vector3.ZERO), "move": r.vec(f, "move", -50.0, 50.0, Vector3.ZERO)}
	t.model = "%s#%x" % [t.model, hash(str(h) + str(FileAccess.get_modified_time(t.model)))]; how[t.model] = h; t.own_model = true
	if how.size() > 300:      # every change in the editor makes one: forget those no truck uses
		var used := {}
		for k in Truck.TRUCKS: used[Truck.TRUCKS[k].get("model", "")] = true
		for k in how.keys(): if k != t.model and not used.has(k): how.erase(k)

# ---------- is this file safe and sound?
static func check(file: String) -> Dictionary:
	var key := "%s %d" % [file, FileAccess.get_modified_time(file)]
	if not _why.has(key):
		if _why.size() > 60: _why.clear()
		var o := _check(file); o.erase("bytes"); _why[key] = o
	return _why[key]
static func _no(s: String) -> Dictionary: return {"wrong": s}
static func _int(v, lo: int, hi: int) -> bool: return (v is float or v is int) and is_finite(v) and v == floor(v) and v >= lo and v <= hi
static func _nums(v, n: int) -> bool: return v is Array and v.size() == n and v.all(func(x): return (x is float or x is int) and is_finite(x) and absf(x) < 1e6)
static func _name(d: Dictionary, other: String, used: Dictionary) -> String:
	var s: String = d.name if d.get("name") is String else ""; s = s.replace("\n", " ").strip_edges().left(60); s = s if s != "" else other; var n := 2; var o := s
	while used.has(o): o = "%s (%d)" % [s, n]; n += 1
	used[o] = true; return o
static func _check(file: String) -> Dictionary:
	var f := FileAccess.open(file, FileAccess.READ); var bad := "this is not a .glb the game can read. Export it again as \"glTF Binary (.glb)\""
	if f == null: return _no("the model file is not there")
	if f.get_length() > MAX_FILE: return _no(BIG)
	var b := f.get_buffer(f.get_length())
	if b.size() < 28 or b.decode_u32(0) != 0x46546C67 or b.decode_u32(4) != 2: return _no(bad)
	var jn := b.decode_u32(12)
	if b.decode_u32(16) != 0x4E4F534A or jn > 6000000 or 20 + jn > b.size(): return _no(bad)
	var j = VehicleFiles.json(b.slice(20, 20 + jn).get_string_from_utf8()); var bin := PackedByteArray(); var at := 20 + jn
	if not j is Dictionary: return _no(bad)
	if at + 8 <= b.size() and b.decode_u32(at + 4) == 0x004E4942:
		var bn := b.decode_u32(at)
		if at + 8 + bn > b.size(): return _no(bad)
		bin = b.slice(at + 8, at + 8 + bn)
	for x in (j.extensionsRequired if j.get("extensionsRequired") is Array else []):
		if not str(x) in ["KHR_materials_unlit", "KHR_texture_transform", "KHR_materials_emissive_strength", "KHR_materials_specular", "KHR_materials_ior", "KHR_mesh_quantization"]: return _no("the model is packed in a way the game cannot read (%s). Export it again without compression" % str(x).left(40))
		if x == "KHR_mesh_quantization": return _no("the model is squeezed (quantized). Export it again without compression")
	var L := {}
	for k in ["buffers", "bufferViews", "accessors", "images", "samplers", "textures", "materials", "meshes", "nodes", "scenes"]:
		var a = j.get(k, [])
		if not a is Array or not a.all(func(x): return x is Dictionary): return _no(bad)
		L[k] = a
	if L.nodes.size() > MAX_NODES or L.meshes.size() > MAX_NODES: return _no("the model is in too many pieces (%d). %d is the most. Join some of them" % [maxi(L.nodes.size(), L.meshes.size()), MAX_NODES])
	if L.bufferViews.size() > 12000 or L.accessors.size() > 12000 or L.materials.size() > 64 or L.images.size() > 24 or L.textures.size() > 64: return _no("the model has too many materials or pictures. 64 and 24 are the most")
	if L.meshes.is_empty(): return _no("there are no shapes in this model")
	if L.buffers.size() != 1 or L.buffers[0].has("uri"): return _no("the model keeps its data in other files. Export it as one single .glb")
	if not _int(L.buffers[0].get("byteLength"), 1, bin.size()): return _no(bad)
	var out := {"asset": {"version": "2.0"}, "buffers": [{"byteLength": bin.size()}], "bufferViews": [], "accessors": [], "meshes": [], "nodes": [], "materials": [], "scene": 0}
	for v in L.bufferViews:
		if not _int(v.get("buffer", 0), 0, 0) or not _int(v.get("byteOffset", 0), 0, bin.size()) or not _int(v.get("byteLength"), 1, bin.size()) or int(v.get("byteOffset", 0)) + int(v.byteLength) > bin.size() or v.has("byteStride") and (not _int(v.byteStride, 4, 252) or int(v.byteStride) % 4 != 0): return _no(bad)
		var o := {"buffer": 0, "byteOffset": int(v.get("byteOffset", 0)), "byteLength": int(v.byteLength)}
		if v.has("byteStride"): o.byteStride = int(v.byteStride)
		out.bufferViews.append(o)
	var width := {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}; var bytes := {5121: 1, 5123: 2, 5125: 4, 5126: 4}
	for a in L.accessors:      # only the ones shapes use are looked at closely, further down
		out.accessors.append({"bufferView": int(a.bufferView), "byteOffset": int(a.get("byteOffset", 0)), "componentType": int(a.componentType), "count": int(a.count), "type": a.type, "normalized": a.get("normalized", false) == true} if not a.has("sparse") and _int(a.get("bufferView"), 0, L.bufferViews.size() - 1) and _int(a.get("byteOffset", 0), 0, bin.size()) and _int(a.get("componentType"), 0, 65535) and _int(a.get("count"), 1, 4000000) and a.get("type") is String and width.has(a.type) and bytes.has(int(a.componentType)) else {})
	var fits := func(i, types: Array, comps: Array, count := -1) -> bool:
		if not _int(i, 0, out.accessors.size() - 1) or out.accessors[int(i)].is_empty(): return false
		var a: Dictionary = out.accessors[int(i)]; var v: Dictionary = out.bufferViews[a.bufferView]; var one: int = width[a.type] * bytes[a.componentType]; var step: int = v.get("byteStride", one)
		return a.type in types and a.componentType in comps and (count < 0 or a.count == count) and step >= one and a.byteOffset + step * (a.count - 1) + one <= v.byteLength
	# materials: colours, how shiny, and at most three pictures each
	var pics := {}; var used_m := {}; var mat_names := []
	for m in L.materials:
		var o := {"name": "m%d" % out.materials.size(), "doubleSided": m.get("doubleSided", false) == true}; var p = m.get("pbrMetallicRoughness", {}); var q := {}
		mat_names.append(_name(m, "material %d" % (out.materials.size() + 1), used_m))
		if p is Dictionary:
			if _nums(p.get("baseColorFactor"), 4): q.baseColorFactor = p.baseColorFactor.map(func(x): return clampf(x, 0.0, 1.0))
			for k in ["metallicFactor", "roughnessFactor"]: if (p.get(k) is float or p.get(k) is int) and is_finite(p[k]): q[k] = clampf(p[k], 0.0, 1.0)
			for k in ["baseColorTexture", "metallicRoughnessTexture"]: if p.get(k) is Dictionary and _int(p[k].get("index"), 0, L.textures.size() - 1) and _int(p[k].get("texCoord", 0), 0, 0): q[k] = {"index": int(p[k].index)}; pics[int(p[k].index)] = true
		o.pbrMetallicRoughness = q
		if m.get("normalTexture") is Dictionary and _int(m.normalTexture.get("index"), 0, L.textures.size() - 1) and _int(m.normalTexture.get("texCoord", 0), 0, 0): o.normalTexture = {"index": int(m.normalTexture.index)}; pics[int(m.normalTexture.index)] = true
		if m.get("alphaMode") is String and m.alphaMode in ["MASK", "BLEND"]: o.alphaMode = m.alphaMode
		out.materials.append(o)
	var pixels := 0; out.images = []; out.textures = []; var size_of := {}
	for i in L.images.size():      # how big is each picture? Read from its first bytes, before anything unpacks it
		var im: Dictionary = L.images[i]
		if im.has("uri") or not _int(im.get("bufferView"), 0, out.bufferViews.size() - 1): return _no("a picture of the model is in another file, or in a form the game cannot read. Export it as one single .glb with PNG or JPG pictures")
		var v: Dictionary = out.bufferViews[int(im.bufferView)]; var s := picture_size(bin.slice(v.byteOffset, v.byteOffset + v.byteLength))
		if s == Vector2i.ZERO: return _no("a picture of the model is not a PNG or JPG")
		if s.x > MAX_SIDE or s.y > MAX_SIDE: return _no("a picture of the model is %d by %d. %d is the most on each side" % [s.x, s.y, MAX_SIDE])
		pixels += s.x * s.y; out.images.append({"bufferView": int(im.bufferView), "mimeType": "image/png" if bin[v.byteOffset] == 0x89 else "image/jpeg"})
	if pixels > MAX_PIXELS: return _no("the pictures of the model are too big together. Make some of them smaller, 1024 by 1024 is plenty")
	for tx in L.textures:
		if not _int(tx.get("source"), 0, out.images.size() - 1):
			if pics.has(out.textures.size()): return _no("a picture of the model is in a form the game cannot read. Use PNG or JPG")
			if out.images.is_empty(): out.textures.append({}); continue
		out.textures.append({"source": int(tx.get("source", 0))})
	# shapes
	var mesh_tris := []; var mesh_verts := []
	for m in L.meshes:
		var prims = m.get("primitives"); var o := {"name": "s%d" % out.meshes.size(), "primitives": []}; var n := 0; var vn := 0
		if not prims is Array or prims.size() > 64: return _no(bad)
		for p in prims:
			if not p is Dictionary or not p.get("attributes") is Dictionary: return _no(bad)
			if int(p.get("mode", 4)) != 4 if _int(p.get("mode", 4), 0, 6) else true: continue      # lines and points are left out
			if p.get("extensions") is Dictionary and p.extensions.has("KHR_draco_mesh_compression"): return _no("the model is packed with Draco. Export it again without compression")
			var at_: Dictionary = p.attributes; var q := {"attributes": {}, "mode": 4}
			if not fits.call(at_.get("POSITION"), ["VEC3"], [5126]): return _no("a shape in the model is broken")
			var count: int = out.accessors[int(at_.POSITION)].count; q.attributes.POSITION = int(at_.POSITION)
			if at_.has("NORMAL"): if fits.call(at_.NORMAL, ["VEC3"], [5126], count): q.attributes.NORMAL = int(at_.NORMAL)
			if at_.has("TEXCOORD_0"): if fits.call(at_.TEXCOORD_0, ["VEC2"], [5126, 5123, 5121], count): q.attributes.TEXCOORD_0 = int(at_.TEXCOORD_0)
			var pv: Dictionary = out.accessors[int(at_.POSITION)]
			if not _finite(bin, out.bufferViews[pv.bufferView], pv): return _no("a shape in the model has impossible sizes in it")
			if p.has("indices"):
				if not fits.call(p.indices, ["SCALAR"], [5121, 5123, 5125]): return _no("a shape in the model is broken")
				var a: Dictionary = out.accessors[int(p.indices)]
				if a.count % 3 != 0 or _most(bin, out.bufferViews[a.bufferView], a) >= count: return _no("a shape in the model is broken")
				q.indices = int(p.indices); n += a.count / 3
			elif count % 3 != 0: return _no("a shape in the model is broken")
			else: n += count / 3
			if p.has("material"):
				if not _int(p.material, 0, out.materials.size() - 1): return _no(bad)
				q.material = int(p.material)
			vn += count; o.primitives.append(q)
		if n > MAX_TRIS or vn > MAX_TRIS * 3: return _no(_many(n))
		mesh_tris.append(n); mesh_verts.append(vn); out.meshes.append(o)
	# pieces, and who hangs on whom
	var parent := {}; var tris := 0; var verts := 0; var used := {}; var names := []; var made := 0
	for i in L.nodes.size():
		var nd: Dictionary = L.nodes[i]; var o := {"name": "n%d" % i}; names.append(_name(nd, "piece %d" % (i + 1), used))
		if _nums(nd.get("matrix"), 16): o.matrix = nd.matrix
		else:
			for q in [["translation", 3], ["rotation", 4], ["scale", 3]]: if _nums(nd.get(q[0]), q[1]): o[q[0]] = nd[q[0]]
			if o.has("rotation") and Quaternion(o.rotation[0], o.rotation[1], o.rotation[2], o.rotation[3]).length() < 0.01: o.erase("rotation")
			elif o.has("rotation"): var rq := Quaternion(o.rotation[0], o.rotation[1], o.rotation[2], o.rotation[3]).normalized(); o.rotation = [rq.x, rq.y, rq.z, rq.w]
		if nd.has("mesh"):
			if not _int(nd.mesh, 0, out.meshes.size() - 1): return _no(bad)
			if not out.meshes[int(nd.mesh)].primitives.is_empty(): o.mesh = int(nd.mesh); tris += mesh_tris[o.mesh]; verts += mesh_verts[o.mesh]; made += 1
		var kids = nd.get("children", [])
		if not kids is Array: return _no(bad)
		for c in kids:
			if not _int(c, 0, L.nodes.size() - 1) or parent.has(int(c)) or int(c) == i: return _no("the pieces of the model hang together in a circle")
			parent[int(c)] = i
		if kids.size() > 0: o.children = kids.map(func(c): return int(c))
		out.nodes.append(o)
	for i in L.nodes.size():
		var n: int = i; var deep := 0
		while parent.has(n) and deep <= 64: n = parent[n]; deep += 1
		if deep > 64: return _no("the pieces of the model hang together in a circle, or too deep")
	if tris > MAX_TRIS or verts > MAX_TRIS * 3: return _no(_many(tris))
	if made == 0 or tris == 0: return _no("there are no shapes in this model")
	out.scenes = [{"nodes": range(L.nodes.size()).filter(func(i): return not parent.has(i))}]
	for i in out.meshes.size():      # a shape without surfaces is not allowed in a file; nothing points at these any more
		if out.meshes[i].primitives.is_empty(): out.meshes[i] = {"name": "s%d" % i, "primitives": [out.meshes.filter(func(x): return not x.primitives.is_empty())[0].primitives[0]]}
	for i in out.accessors.size(): if out.accessors[i].is_empty(): out.accessors[i] = {"bufferView": 0, "componentType": 5121, "count": 1, "type": "SCALAR"}
	for k in ["images", "textures", "materials"]: if out[k].is_empty(): out.erase(k)
	return {"wrong": "", "tris": tris, "names": names, "mats": mat_names, "pictures": L.images.size(), "bytes": _pack(out, bin)}
static func _many(n: int) -> String: return "the model has %d thousand triangles. %d thousand is the most. In Blender, the Decimate modifier brings it down" % [ceili(n / 1000.0), MAX_TRIS / 1000]
static func _pack(j: Dictionary, bin: PackedByteArray) -> PackedByteArray:
	var js := JSON.stringify(j).to_utf8_buffer()
	while js.size() % 4 != 0: js.append(32)
	while bin.size() % 4 != 0: bin.append(0)
	var o := PackedByteArray(); o.resize(20); o.encode_u32(0, 0x46546C67); o.encode_u32(4, 2); o.encode_u32(8, 28 + js.size() + bin.size()); o.encode_u32(12, js.size()); o.encode_u32(16, 0x4E4F534A); o.append_array(js)
	var h := PackedByteArray(); h.resize(8); h.encode_u32(0, bin.size()); h.encode_u32(4, 0x004E4942); o.append_array(h); o.append_array(bin); return o
static func _most(bin: PackedByteArray, v: Dictionary, a: Dictionary) -> int:      # the biggest number in a list of corners
	var at: int = v.byteOffset + a.byteOffset; var one: int = {5121: 1, 5123: 2, 5125: 4}[a.componentType]; var step: int = v.get("byteStride", one); var top := 0
	if step == one and one == 1: return Array(bin.slice(at, at + a.count)).max()
	for i in a.count: var p: int = at + i * step; top = maxi(top, bin.decode_u32(p) if one == 4 else bin.decode_u16(p) if one == 2 else bin.decode_u8(p))
	return top
static func _finite(bin: PackedByteArray, v: Dictionary, a: Dictionary) -> bool:
	var at: int = v.byteOffset + a.byteOffset; var step: int = v.get("byteStride", 12)
	for i in a.count:
		var p: int = at + i * step; var s := absf(bin.decode_float(p)) + absf(bin.decode_float(p + 4)) + absf(bin.decode_float(p + 8))
		if not s < 1e7: return false
	return true
static func picture_size(b: PackedByteArray) -> Vector2i:
	if b.size() > 33 and b.slice(0, 8) == PackedByteArray([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]) and b.slice(12, 16).get_string_from_ascii() == "IHDR": return Vector2i(b[16] << 24 | b[17] << 16 | b[18] << 8 | b[19], b[20] << 24 | b[21] << 16 | b[22] << 8 | b[23])
	if b.size() > 12 and b[0] == 0xFF and b[1] == 0xD8:
		var i := 2
		while i + 9 < b.size():
			if b[i] != 0xFF: i += 1; continue
			var k := b[i + 1]
			if k == 0xFF: i += 1; continue
			if k >= 0xC0 and k <= 0xCF and not k in [0xC4, 0xC8, 0xCC]: return Vector2i(b[i + 7] << 8 | b[i + 8], b[i + 5] << 8 | b[i + 6])
			i += 2 if k == 0x01 or k >= 0xD0 and k <= 0xD8 else 2 + (b[i + 2] << 8 | b[i + 3])
	return Vector2i.ZERO

# ---------- the shapes
## Every piece of a model: {name -> {pos: Transform3D, box: AABB, surfaces: [{arrays, mat}]}}, or empty when it cannot be used. `mats` has a material for each name.
static func pieces(file: String) -> Dictionary:
	var key := "%s %d" % [file, FileAccess.get_modified_time(file)]
	if _open.has(key): return _open[key]
	if _open.size() > 3: _open.clear()
	_open[key] = {}; var c := _check(file)
	if c.wrong != "": print("Truck model %s cannot be used: %s" % [file, c.wrong]); return {}
	var own := file.begins_with(VehicleFiles.DIR); var folder := file.get_base_dir().get_file()
	if own: VehicleFiles.state().trying = folder; VehicleFiles.keep()      # see VehicleFiles.state()
	var st := GLTFState.new(); var doc := GLTFDocument.new(); st.handle_binary_image_mode = GLTFState.HANDLE_BINARY_IMAGE_MODE_EMBED_AS_UNCOMPRESSED; var ok := doc.append_from_buffer(c.bytes, "", st) == OK; var s := doc.generate_scene(st) if ok else null; var out := {}; var mats := {}
	if own: VehicleFiles.state().trying = ""; VehicleFiles.keep()
	if s == null: print("Truck model %s cannot be read" % file); return {}
	for n in s.find_children("*", "MeshInstance3D", true, false) + ([s] if s is MeshInstance3D else []):
		var nm := String(n.name); var i := int(nm.trim_prefix("n"))
		if n.mesh == null or not nm.begins_with("n") or i >= c.names.size(): continue
		var pos := Transform3D(); var up: Node = n
		while up is Node3D: pos = up.transform * pos; up = up.get_parent()
		var p := {"pos": pos, "box": pos * n.mesh.get_aabb(), "surfaces": []}
		if not p.box.is_finite() or p.box.size.length() > 1e6: continue
		for k in n.mesh.get_surface_count():
			var m: Material = n.mesh.surface_get_material(k); var mn := String(m.resource_name) if m else ""; var nice: String = c.mats[int(mn.trim_prefix("m"))] if mn.begins_with("m") and int(mn.trim_prefix("m")) < c.mats.size() else "no material"
			if not mats.has(nice): mats[nice] = _plain(m)
			p.surfaces.append({"arrays": n.mesh.surface_get_arrays(k), "mat": nice})
		out[c.names[i]] = p
	s.free(); _open[key] = {"pieces": out, "mats": mats, "tris": c.tris} if out.size() > 0 else {}; return _open[key]
## A model's own material, made again as one of only four kinds, so the graphics card has seen it before (warmup.gd draws one of each, see samples).
static func _plain(m: Material) -> StandardMaterial3D:
	var o := StandardMaterial3D.new()
	if not m is BaseMaterial3D: o.albedo_color = Color(0.5, 0.5, 0.5); return o
	var tex := _small(m.albedo_texture); var bump := _small(m.normal_texture) if m.normal_enabled else null; var rough := _small(m.roughness_texture); var a: Color = m.albedo_color
	if m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and tex == null and a.a < 0.95: return TruckModel.mat(Color(0.03, 0.045, 0.06), 0.05, 0.35)      # see-through without a picture is a window
	return _kind(Color(a.r, a.g, a.b), m.roughness, m.metallic, tex, bump, rough, m.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED and tex != null)
static func _kind(c: Color, rough: float, metal: float, tex: Texture2D, bump: Texture2D, orm: Texture2D, holes: bool) -> StandardMaterial3D:
	var o := StandardMaterial3D.new(); o.albedo_color = c; o.roughness = rough; o.metallic = metal; o.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if holes: o.albedo_texture = tex; o.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; o.alpha_scissor_threshold = 0.5
	elif bump or orm:
		o.albedo_texture = tex if tex else _dot(Color.WHITE); o.normal_enabled = true; o.normal_texture = bump if bump else _dot(Color(0.5, 0.5, 1.0)); o.roughness_texture = orm if orm else _dot(Color.WHITE); o.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; o.metallic_texture = o.roughness_texture; o.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE
	elif tex: o.albedo_texture = tex
	return o
static func _dot(c: Color) -> Texture2D: var i := Image.create(4, 4, false, Image.FORMAT_RGB8); i.fill(c); i.generate_mipmaps(); return ImageTexture.create_from_image(i)
static func _small(t: Texture2D) -> Texture2D:
	if t == null: return null
	var i := t.get_image()
	if i == null or i.is_empty(): return null
	if i.is_compressed(): i.decompress()
	if maxi(i.get_width(), i.get_height()) > 2048: var k := 2048.0 / maxi(i.get_width(), i.get_height()); i.resize(maxi(int(i.get_width() * k), 1), maxi(int(i.get_height() * k), 1))
	if not i.has_mipmaps(): i.generate_mipmaps()
	return ImageTexture.create_from_image(i)
## One of each kind, for the loading screen.
static func samples() -> Node3D:
	var n := Node3D.new(); var w := _dot(Color.WHITE)
	for m in [_kind(Color.WHITE, 0.5, 0.0, null, null, null, false), _kind(Color.WHITE, 0.5, 0.0, w, null, null, false), _kind(Color.WHITE, 0.5, 0.0, w, _dot(Color(0.5, 0.5, 1.0)), w, false), _kind(Color.WHITE, 0.5, 0.0, w, null, null, true)]: TruckModel.box(n, Vector3.ONE, Vector3.ZERO, m)
	return n

static func fix_of(f: Dictionary) -> Transform3D: return Transform3D(Basis.from_euler((f.turn as Vector3) * PI / 180.0).scaled(Vector3.ONE * f.scale), f.move)
## The parts truck_glb.gd builds from. Pieces that are not in the list belong to the body, unless their name says otherwise.
static func parts(key: String) -> Dictionary:
	var h: Dictionary = how.get(key, {}); var o := pieces(h.file) if h.has("file") else {}
	if o.is_empty(): return {}
	var fix := fix_of(h.fix); var by := {}; var exact := h.parts.is_empty() as bool
	for n in o.pieces:
		var role: String = h.parts.get(n, n if exact else "none")
		if role != "none": by.get_or_add(role, []).append(n)
	var out := {}; var spare := ""
	for role: String in by:
		var move := fix
		if role.begins_with("wheel") or role.begins_with("axle"):
			var bx := box_of(o, by[role], fix); var mid := bx.get_center()
			if role.begins_with("wheel"):
				var r := maxf(maxf(bx.size.y, bx.size.z) * 0.5, 0.01); move = Transform3D(Basis.from_scale(Vector3.ONE * 0.47 / r), Vector3.ZERO) * Transform3D(Basis(), -mid) * fix
			else: move = Transform3D(Basis(), -mid if mid.length() > 0.05 else Vector3.ZERO) * fix
		out[role] = _merge(o, by[role], move, h.looks, role)
		if role.begins_with("wheel"): spare = role
	if spare != "":      # one wheel is enough: the others are the same one, turned around for the other side
		for r in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]:
			if out.has(r): continue
			var from: String = spare
			for q in ["wheel_fl", "wheel_rl", "wheel_fr", "wheel_rr"]: if by.has(q) and q.ends_with("l") == r.ends_with("l"): from = q
			var bx := box_of(o, by[from], fix); var rr := maxf(maxf(bx.size.y, bx.size.z) * 0.5, 0.01); var turn := Basis(Vector3.UP, PI) if from.ends_with("l") != r.ends_with("l") else Basis()
			out[r] = _merge(o, by[from], Transform3D(turn.scaled(Vector3.ONE * 0.47 / rr), Vector3.ZERO) * Transform3D(Basis(), -bx.get_center()) * fix, h.looks, r)
	return out
static func box_of(o: Dictionary, names: Array, fix: Transform3D) -> AABB:
	var b := AABB(); var first := true
	for n in names:
		if not o.pieces.has(n): continue
		var q: AABB = fix * o.pieces[n].box; b = q if first else b.merge(q); first = false
	return b
## Several pieces as one shape, with one surface for each material.
static func _merge(o: Dictionary, names: Array, move: Transform3D, looks: Dictionary, role: String) -> ArrayMesh:
	var by := {}; var out := ArrayMesh.new()
	for n in names:
		var p: Dictionary = o.pieces[n]; var x: Transform3D = move * p.pos; var nb := x.basis.inverse().transposed() if absf(x.basis.determinant()) > 1e-12 else Basis(); var flip := x.basis.determinant() < 0.0
		for s in p.surfaces:
			var look := look_of(s.mat, looks, role); var g: Dictionary = by.get_or_add(s.mat if look == "own" else "+" + look, {"v": PackedVector3Array(), "n": PackedVector3Array(), "u": PackedVector2Array(), "i": PackedInt32Array(), "mat": s.mat, "look": look})
			var v: PackedVector3Array = s.arrays[Mesh.ARRAY_VERTEX]; var ix = s.arrays[Mesh.ARRAY_INDEX]; var nr = s.arrays[Mesh.ARRAY_NORMAL]; var uv = s.arrays[Mesh.ARRAY_TEX_UV]; var from: int = g.v.size(); var idx := PackedInt32Array(ix) if ix != null and ix.size() > 0 else PackedInt32Array(range(v.size()))
			if flip: idx.reverse()
			if from > 0: for q in idx.size(): idx[q] += from
			g.v.append_array(x * v); g.i.append_array(idx)
			if nr != null and nr.size() == v.size(): g.n.append_array(Transform3D(nb, Vector3.ZERO) * (nr as PackedVector3Array))
			else: var z := PackedVector3Array(); z.resize(v.size()); z.fill(Vector3.UP); g.n.append_array(z)
			if uv != null and uv.size() == v.size(): g.u.append_array(uv)
			else: var z := PackedVector2Array(); z.resize(v.size()); g.u.append_array(z)
	for k in by:
		var g: Dictionary = by[k]; var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = g.v; a[Mesh.ARRAY_NORMAL] = g.n; a[Mesh.ARRAY_TEX_UV] = g.u; a[Mesh.ARRAY_INDEX] = g.i; var m: StandardMaterial3D
		if g.look == "own": m = o.mats[g.mat].duplicate(); m.resource_name = "own: " + str(g.mat); m.set_meta("own", "yes")
		else: m = StandardMaterial3D.new(); m.resource_name = g.look
		if g.look == "own" and m.normal_enabled: var st := SurfaceTool.new(); st.create_from_arrays(a); st.generate_tangents(); a = st.commit_to_arrays()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); out.surface_set_material(out.get_surface_count() - 1, m)
	return out

# ---------- guessing
static func look_of(mat: String, looks: Dictionary, role := "") -> String:
	if looks.has(mat): return looks[mat]
	var s := mat.to_lower()
	if s in LOOKS: return s
	var has := func(a: Array) -> bool: return a.any(func(w): return w in s)
	if has.call(["glass", "window", "windshield", "windscreen"]): return "glass"
	if has.call(["tire", "tyre", "rubber"]): return "rubber"
	if has.call(["chrome"]): return "chrome"
	if has.call(["taillight", "tail_light", "tail light", "brakelight", "brake_light", "tail lamp"]): return "tail"
	if has.call(["headlight", "head_light", "headlamp"]): return "lamp"
	if has.call(["paint", "carbody", "car_body", "bodywork"]) and not role.begins_with("wheel"): return "paint"
	return "own"
static func _words(s: String) -> Dictionary:
	var o := {}
	for w in s.to_lower().replace(".", " ").replace("-", " ").replace("_", " ").replace("(", " ").replace(")", " ").split(" ", false): o[w] = true
	return o
## Works out which pieces are wheels, axles and body, how big it should be and which way it faces. {parts, fix, base, track, radius, notes}
static func guess(file: String, turn_y := -1.0) -> Dictionary:
	var o := pieces(file)
	if o.is_empty(): return {}
	var names: Array = o.pieces.keys(); var notes := []; var P: Dictionary = o.pieces; var parts := {}; var fix := {"scale": 1.0, "turn": Vector3.ZERO, "move": Vector3.ZERO}
	if TruckLibrary.PARTS.slice(5).all(func(p): return p in names):      # made for this game, with our names
		for n in names: parts[n] = n if n in ROLES else "body"
		return {"parts": parts, "fix": fix, "base": 0.0, "track": 0.0, "radius": 0.47, "hub": 0.47, "notes": ["The pieces have the names this game uses, so everything is in place"]}
	var all := box_of(o, names, Transform3D()); var along_x: bool = all.size.x > all.size.z * 1.15
	if along_x: fix.turn.y = 90.0
	var t0 := fix_of(fix); all = box_of(o, names, t0); var long := all.size.z
	# round things near the ground, or things called wheel
	var round_ := []
	for n: String in names:
		var b: AABB = t0 * P[n].box; var w := n.to_lower(); var called := ["wheel", "tire", "tyre", "rim"].any(func(q): return q in w) and not ["steer", "well", "arch", "spare", "house", "trim"].any(func(q): return q in w); var d := maxf(b.size.y, b.size.z)
		var shape := b.size.y > 0.0 and absf(b.size.y / maxf(b.size.z, 0.0001) - 1.0) < 0.16 and b.size.x < d * 1.05 and b.size.x > d * 0.12 and d > long * 0.09 and d < long * 0.36 and b.position.y < all.position.y + d * 0.35
		if (called or shape) and d < long * 0.4 and b.get_center().y < all.position.y + all.size.y * 0.55: round_.append({"n": n, "c": b.get_center(), "d": d, "w": b.size.x})
	var hubs := []
	for q in round_:      # tire, rim and hub cap at one place are one wheel
		var home = null
		for h in hubs: if Vector2(h.c.x - q.c.x, h.c.z - q.c.z).length() < maxf(h.d, q.d) * 0.55: home = h
		if home == null: hubs.append({"c": q.c, "d": q.d, "n": [q.n], "w": q.w})
		else:
			home.n.append(q.n)
			if q.d > home.d: home.d = q.d; home.c = q.c; home.w = q.w
	hubs.sort_custom(func(a, b): return a.d > b.d)
	var mid := all.get_center(); var four := []
	for s in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
		var best = null
		for h in hubs: if signf(h.c.x - mid.x) == s[0] and signf(h.c.z - mid.z) == s[1] and (best == null or h.d > best.d * 1.05 or absf(h.c.z - mid.z) > absf(best.c.z - mid.z) and h.d > best.d * 0.9): best = h
		four.append(best)
	var found := four.filter(func(h): return h != null).size()
	# which end is the front? Names know best, else models look along +z
	var front := 0.0
	for n: String in names:
		var w := _words(n); var z: float = (t0 * P[n].box).get_center().z - mid.z
		if absf(z) < long * 0.12: continue
		if w.has("front") or w.has("fl") or w.has("fr") or w.has("headlight") or w.has("headlights") or w.has("hood") or w.has("bonnet") or w.has("grille"): front += signf(z)
		if w.has("rear") or w.has("back") or w.has("rl") or w.has("rr") or w.has("taillight") or w.has("tailgate") or w.has("trunk"): front -= signf(z)
	var around: bool = front > 0.0 or front == 0.0 and not along_x
	if front == 0.0: notes.append("The front is a guess. If it drives backward, press \"Turn around\"")
	if turn_y >= 0.0: around = fmod(turn_y - fix.turn.y + 360.0, 360.0) > 90.0
	if around: fix.turn.y += 180.0; four = [four[3], four[2], four[1], four[0]]
	# size: real trucks are 2.5 to 7.5 metres long
	var k := 1.0
	for q in [1.0, 0.01, 0.001, 0.0254, 0.3048, 0.1, 10.0, 100.0]: if long * q >= 2.8 and long * q <= 7.0: k = q; break
	if long * k < 2.0 or long * k > 9.0: k = 4.6 / maxf(long, 0.0001)
	fix.scale = k
	if k != 1.0: notes.append("The model was %s for a truck, so it was resized to %.1f m long" % ["too big" if k < 1.0 else "too small", long * k])
	var t1 := fix_of(fix); var roles := ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]
	for i in 4:
		if four[i] != null: for n in four[i].n: parts[n] = roles[i]
	var middle := box_of(o, names, t1).get_center().z
	for n: String in names:
		if parts.has(n): continue
		var w := _words(n); var front_: bool = (t1 * P[n].box).get_center().z < middle
		parts[n] = ("axle_f" if front_ else "axle_r") if (w.has("axle") or w.has("diff") or w.has("axel")) else ("bumper_f" if front_ else "bumper_r") if w.has("bumper") else "body"
	var r := 0.45; var base := 2.7; var track := 1.6; var hub := 0.45
	if found == 4:
		var c := []
		for i in 4: c.append(box_of(o, four[i].n, t1))
		r = 0.0; hub = 0.0
		for b: AABB in c: r += maxf(b.size.y, b.size.z) * 0.125; hub += b.get_center().y * 0.25
		base = (c[2].get_center().z + c[3].get_center().z - c[0].get_center().z - c[1].get_center().z) * 0.5; track = (c[1].get_center().x + c[3].get_center().x - c[0].get_center().x - c[2].get_center().x) * 0.5
		fix.move = -Vector3((c[0].get_center().x + c[1].get_center().x + c[2].get_center().x + c[3].get_center().x) * 0.25, hub - r, (c[0].get_center().z + c[1].get_center().z + c[2].get_center().z + c[3].get_center().z) * 0.25); hub = r
		notes.append("Found all four wheels")
	else:
		var b := box_of(o, names, t1); fix.move = -Vector3(b.get_center().x, b.position.y, b.get_center().z); base = b.size.z * 0.6; track = b.size.x * 0.82; r = clampf(b.size.z * 0.1, 0.3, 0.6); hub = r
		notes.append("Found %d of 4 wheels. Pick them in the list, or leave them out: then the game's own tires go on" % found if found > 0 else "No wheels found. Pick them in the list, or leave it: then the game's own tires go on")
	return {"parts": parts, "fix": fix, "base": clampf(base, 1.5, 6.0), "track": clampf(track, 1.0, 3.0), "radius": clampf(r, 0.25, 1.0), "hub": hub, "notes": notes}
## After a turn or a change of size: which wheel is where now.
static func sort_wheels(file: String, d: Dictionary) -> void:
	var o := pieces(file); var fix := _fix(d); var mid := AABB(); var first := true; var old: Dictionary = d.get("parts", {}); var now := {}
	for r in old:
		for n in old[r]:
			if not str(r).begins_with("wheel") or not o.pieces.has(n): continue
			var c: AABB = fix * o.pieces[n].box; mid = c if first else mid.merge(c); first = false
	for r: String in old:
		for n in old[r]:
			var role := r
			if o.pieces.has(n) and r != "none":
				var c: Vector3 = (fix * o.pieces[n].box).get_center() - mid.get_center(); var end := "f" if c.z < 0.0 else "r"
				if r.begins_with("wheel"): role = "wheel_" + end + ("l" if c.x < 0.0 else "r")
				elif r.begins_with("axle") or r.begins_with("bumper"): role = r.get_slice("_", 0) + "_" + end
			now.get_or_add(role, []).append(n)
	d.parts = now
static func _fix(d: Dictionary) -> Transform3D: var f: Dictionary = d.get("fix", {}); var t: Array = f.get("turn", [0, 0, 0]); var m: Array = f.get("move", [0, 0, 0]); return fix_of({"scale": f.get("scale", 1.0), "turn": Vector3(t[0], t[1], t[2]), "move": Vector3(m[0], m[1], m[2])})
## Puts the model in its place by its wheels, and reads the wheelbase, the track and the tire size from them. Returns false when there are no wheels to go by.
static func fit(file: String, d: Dictionary) -> bool:
	var o := pieces(file); var fix := _fix(d); var c := {}; var r := 0.0; var y := 0.0
	for k in ["wheel_fl", "wheel_fr", "wheel_rl", "wheel_rr"]:
		var l: Array = d.get("parts", {}).get(k, []).filter(func(n): return o.pieces.has(n))
		if l.size() > 0: var b := box_of(o, l, fix); c[k] = b.get_center(); r = maxf(r, maxf(b.size.y, b.size.z) * 0.5); y += b.get_center().y
	var mv: Array = d.fix.move; var fz = null; var rz = null
	for k in c: if k[6] == "f": fz = c[k].z if fz == null else (fz + c[k].z) * 0.5
	for k in c: if k[6] == "r": rz = c[k].z if rz == null else (rz + c[k].z) * 0.5
	if fz == null or rz == null or absf(rz - fz) < 0.3:      # nothing to go by: stand it on the ground, in the middle
		var b := box_of(o, o.pieces.keys(), fix); d.fix.move = [snappedf(mv[0] - b.get_center().x, 0.0001), snappedf(mv[1] - b.position.y, 0.0001), snappedf(mv[2] - b.get_center().z, 0.0001)]; d.drop = clampf(0.03 - float(d.radius), -2.0, 2.0); return false
	var x := 0.0; var half := 0.0
	for k in c: x += c[k].x / c.size()
	var lefts := c.keys().filter(func(k): return str(k).ends_with("l")); var rights := c.keys().filter(func(k): return str(k).ends_with("r"))
	if lefts.is_empty() or rights.is_empty(): x = box_of(o, o.pieces.keys(), fix).get_center().x      # wheels on one side only: go by the body
	for k in c: half += absf(c[k].x - x) / c.size()
	y /= c.size(); d.fix.move = [snappedf(mv[0] - x, 0.0001), snappedf(mv[1] - y + r, 0.0001), snappedf(mv[2] - (fz + rz) * 0.5, 0.0001)]
	d.base = snappedf(clampf(absf(rz - fz), 1.5, 6.0), 0.001); d.track = snappedf(clampf(half * 2.0, 1.0, 3.0), 0.001); d.radius = snappedf(clampf(r, 0.25, 1.0), 0.001); d.drop = snappedf(clampf(0.03 - r, -2.0, 2.0), 0.0001); return true
## Where everything sits on a model: solid boxes, ropes, lamps, loads. Worked out from the shape of its body. In the model's own measure.
static func places(file: String, d: Dictionary) -> Dictionary:
	var o := pieces(file)
	if o.is_empty(): return {}
	var fix := _fix(d); var body := []
	for r in ["body", "bumper_f", "bumper_r"]: body.append_array(d.get("parts", {}).get(r, []))
	if body.is_empty(): body = o.pieces.keys().filter(func(n): return not str(n).begins_with("wheel") and not str(n).begins_with("axle"))
	if body.is_empty(): body = o.pieces.keys()
	var b := box_of(o, body, fix); var mid := b.position.y + b.size.y * 0.56; var top := AABB(); var any := false
	for n in body:
		if not o.pieces.has(n): continue
		var x: Transform3D = fix * o.pieces[n].pos
		for s in o.pieces[n].surfaces:
			var v: PackedVector3Array = x * (s.arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			for i in range(0, v.size(), maxi(1, v.size() / 4000)):
				if v[i].y > mid + b.size.y * 0.06:
					if any: top = top.expand(v[i])
					else: top = AABB(v[i], Vector3.ZERO); any = true
	if not any or top.size.z < 0.3: top = AABB(Vector3(b.position.x * 0.8, mid, -0.5), Vector3(b.size.x * 0.8, b.size.y * 0.4, 1.2))
	var v3 := func(v: Vector3) -> Array: return [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
	var low := maxf(b.position.y + 0.02, 0.3); var fz := b.position.z; var rz := b.end.z; var c := b.get_center(); var w := b.size.x
	var out := {"hull": [{"size": v3.call(Vector3(maxf(w * 0.94, 0.4), maxf(mid - low, 0.2), maxf(b.size.z * 0.97, 0.5))), "at": v3.call(Vector3(0, (mid + low) * 0.5, c.z))}, {"size": v3.call(Vector3(maxf(top.size.x * 0.9, 0.4), maxf(b.end.y - mid, 0.15), maxf(top.size.z * 0.9, 0.3))), "at": v3.call(Vector3(0, (b.end.y + mid) * 0.5, top.get_center().z))}],
		"eye": v3.call(Vector3(0, lerpf(mid, b.end.y, 0.5), top.position.z + 0.1)), "cable": v3.call(Vector3(0, low + 0.2, fz - 0.05)), "hitch": {"front": v3.call(Vector3(0, low + 0.08, fz)), "rear": v3.call(Vector3(0, low + 0.08, rz))}, "headlamp": v3.call(Vector3(w * 0.36, lerpf(low, mid, 0.72), fz + 0.05)), "roof_light": v3.call(Vector3(0, b.end.y + 0.1, top.position.z + 0.3)),
		"cargo": {"roof": {"at": v3.call(Vector3(0, b.end.y + 0.02, top.get_center().z)), "size": [clampf(top.size.x * 0.8, 0.6, 2.0), clampf(top.size.z * 0.7, 0.6, 3.0)]}}, "spin": v3.call(Vector3(clampf(b.size.z * b.size.z / 12.0, 0.4, 5.5), clampf(b.size.z * b.size.z / 12.0 + 0.2, 0.4, 5.5), clampf(0.4 + w * w / 12.0, 0.3, 5.0)))}
	out.upgrades = extras(out); return out
## Simple shapes for the upgrades from the garage, so a winch or a light bar can be seen on any model.
static func extras(p: Dictionary) -> Dictionary:
	if not p.has("cable") or not p.has("roof_light") or not p.has("hull") or p.hull.size() < 2: return {}
	var c: Array = p.cable; var r: Array = p.roof_light; var h: Dictionary = p.hull[0]; var top: Dictionary = p.hull[1]; var x: float = h.size[0] * 0.5; var y: float = r[1] - 0.06; var fz: float = h.at[2] - h.size[2] * 0.5; var low: float = h.at[1] - h.size[1] * 0.5
	var box := func(size: Array, at: Array, m: String) -> Dictionary: return {"size": size, "at": at.map(func(v): return snappedf(v, 0.001)), "material": m}
	var rod := func(a: Array, b: Array, thick: float, m := "coat") -> Dictionary: return {"from": a.map(func(v): return snappedf(v, 0.001)), "to": b.map(func(v): return snappedf(v, 0.001)), "thick": thick, "material": m}
	var lamps := [box.call([1.0, 0.03, 0.05], [0, y, r[2]], "coat")]
	for i in 4: lamps.append(box.call([0.17, 0.15, 0.07], [(i - 1.5) * 0.26, y + 0.09, r[2]], "coat")); lamps.append(box.call([0.14, 0.12, 0.02], [(i - 1.5) * 0.26, y + 0.09, r[2] - 0.038], "lamp"))
	var bar := func(up: float) -> Array: return [rod.call([-0.42, low + 0.05, fz - 0.1], [-0.42, up, fz - 0.1], 0.03), rod.call([0.42, low + 0.05, fz - 0.1], [0.42, up, fz - 0.1], 0.03), rod.call([-0.42, up, fz - 0.1], [0.42, up, fz - 0.1], 0.03)]
	return {"winch": [{"rods": [rod.call([-0.16, c[1], c[2] + 0.06], [0.16, c[1], c[2] + 0.06], 0.06, "steel")], "boxes": [box.call([0.11, 0.14, 0.15], [-0.22, c[1], c[2] + 0.06], "coat"), box.call([0.11, 0.14, 0.15], [0.22, c[1], c[2] + 0.06], "coat")]}],
		"lights": [{"boxes": lamps}], "snorkel": [{"rods": [rod.call([x + 0.03, h.at[1] + h.size[1] * 0.3, fz + 1.0], [x + 0.03, h.at[1] + h.size[1] * 0.5, top.at[2] - top.size[2] * 0.5], 0.04), rod.call([x + 0.03, h.at[1] + h.size[1] * 0.5, top.at[2] - top.size[2] * 0.5], [x - 0.02, y + 0.05, top.at[2] - top.size[2] * 0.4], 0.04)], "boxes": [box.call([0.12, 0.14, 0.13], [x - 0.02, y + 0.12, top.at[2] - top.size[2] * 0.4], "coat")]}],
		"armor": [{"rods": bar.call(h.at[1] + h.size[1] * 0.3)}, {"boxes": [box.call([0.8, 0.025, 0.6], [0, low - 0.02, fz + 0.45], "polish")]}]}
