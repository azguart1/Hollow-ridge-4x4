class_name BigWorld
extends World
## A big map from a folder (made by tools/bigmap.py). `World.drawing`: ground, water and trees only, for drawing roads. Otherwise it is played on: camp, places, trails, mud, rocks and jobs come in through big_play.gd.
## The ground is cut in tiles. Far tiles are coarser, and only the tiles near a truck are solid. Trees and grass come from
## a density map and are made in the background when the camera gets near, so 6 km costs about the same as 2 km.
## Everything about the folder is in map.json. Useful from outside: load_map(folder) -> bool, info, half, surface_at(pos).

const MAP := "res://maps/bigcountry_roads"      # what is played: maps/bigcountry with the roads cut in
const TILE := 64                 # cells along a tile's side that is solid, 128 m
const BIG := 128                 # cells along a drawn tile, 256 m
const LOD := [[1, 330.0], [2, 640.0], [4, 1250.0], [8, 2400.0], [16, 1e9]]      # every how many cells, up to how far
const WOOD := 128.0              # metres along a square of forest
const TREE := 5.6                # metres between trees where the woods are full
const NEAR := 210.0              # trees with all their branches
const MID := 640.0               # simple trees
const FAR := 1900.0              # one simple cone for a group of trees
const GRASS := 32.0
const GRASS_FAR := 85.0
# grip and drag on: grass, forest floor, rock, dirt, sand, snow, swamp, red rock, gravel
const GRIP := [0.86, 0.84, 0.98, 0.93, 0.70, 0.60, 0.60, 1.02, 0.88]
const DRAG := [0.035, 0.038, 0.010, 0.012, 0.075, 0.050, 0.070, 0.008, 0.022]
var folder := ""
var info: Dictionary
var n := 0                       # cells along a side
var wn := 0                      # the same for the water map, 4 m cells
var surf: PackedByteArray        # kind, trees, road for each cell
var levels: PackedFloat32Array   # water level, -999 where there is none
var flow: PackedByteArray
var water_mat: ShaderMaterial
var took := {}                   # what loading cost, in ms
var fine := 1.0                  # more than 1: finer ground further away, for looking from high up
var _woods_on := true
var worst := 0.0                 # the slowest our own code was in one frame, ms
var _tiles := []                 # drawn tiles: [node, middle, how coarse now]
var _meshes := []
var _solid := {}                 # tile -> its body
var _turn := 0
var _woods := {}                 # square -> {nodes}
var _how := {}                   # square -> 0 near, 1 middle, 2 far
var _grass_at := {}
var _done := []                  # made in the background, waiting to be shown
var _lock := Mutex.new()
var _tasks := {}
var _tree_solid := {}            # 32 m square -> body
var _rounds := {}                # size -> cylinder, shared
var _tree_meshes := []
var _grass_mesh: Mesh
var _grass_mat: ShaderMaterial
var _look := 0

static func exists(f: String) -> bool: return FileAccess.file_exists(f + "/map.json") and FileAccess.file_exists(f + "/height.bin")
var _read := {}                  # files that were unpacked ahead of time
func _bytes(f: String, size: int) -> PackedByteArray:
	if _read.has(f) and _read[f] is PackedByteArray: var b: PackedByteArray = _read[f]; _read.erase(f); return b
	return unpack(FileAccess.get_file_as_bytes(folder + "/" + f), size)
## zlib, or the same bytes as a lossless picture (tools/pack_map.py): less than half the size.
static func unpack(b: PackedByteArray, size: int) -> PackedByteArray:
	if b.slice(0, 4) != PackedByteArray([82, 73, 70, 70]): return b.decompress(size, FileAccess.COMPRESSION_DEFLATE)
	var i := Image.new()
	if i.load_webp_from_buffer(b) != OK: return PackedByteArray()
	if i.get_data_size() != size and i.get_format() == Image.FORMAT_RGB8 and i.get_width() * i.get_height() * 4 == size: i.convert(Image.FORMAT_RGBA8)      # nothing see-through in it: that part is left out
	return i.get_data()
func _picture(b: PackedByteArray, w: int, f: Image.Format, mips := false) -> ImageTexture:
	var i := Image.create_from_data(w, w, false, f, b)
	if mips: i.generate_mipmaps()
	return ImageTexture.create_from_image(i)

# ---------- asking about it
func height(x: float, z: float) -> float:
	var fx := clampf((x + half) / S, 0.0, n - 1.001); var fz := clampf((z + half) / S, 0.0, n - 1.001)
	var ix := int(fx); var iz := int(fz); fx -= ix; fz -= iz
	var i := iz * n + ix
	return lerpf(lerpf(h[i], h[i + 1], fx), lerpf(h[i + n], h[i + n + 1], fx), fz)
func _cell(x: float, z: float) -> int: return clampi(roundi((z + half) / S), 0, n - 1) * n + clampi(roundi((x + half) / S), 0, n - 1)
func surface_at(p: Vector3) -> int: return surf[_cell(p.x, p.z) * 3]
func ground_at(p: Vector3) -> Array:
	if p.y > height(p.x, p.z) + 0.2: return [1.05, 0.0]
	var i := _cell(p.x, p.z) * 3; var k := mini(surf[i], 8); var road := surf[i + 2] / 255.0
	return [lerpf(GRIP[k], 0.98, road), lerpf(DRAG[k], 0.008, road)]
const DUST := [Color(0.55, 0.47, 0.35), Color(0.45, 0.37, 0.28), Color(0.56, 0.53, 0.48), Color(0.62, 0.50, 0.36), Color(0.78, 0.67, 0.50), Color(0.80, 0.84, 0.88), Color(0.36, 0.30, 0.23), Color(0.66, 0.41, 0.29), Color(0.60, 0.56, 0.49)]
func dust_at(p: Vector3) -> Color: var i := _cell(p.x, p.z) * 3; var c: Color = DUST[mini(surf[i], 8)]; return Color((DUST[3] as Color).lerp(c, 0.55) if surf[i + 2] > 90 else c, 0.42)
func path_at(p: Vector3) -> float: return surf[_cell(p.x, p.z) * 3 + 2] / 255.0
func find_anchor(from: Vector3, dir: Vector3):
	var flat := Vector3(dir.x, 0, dir.z).normalized(); var best = null; var score := 0.0
	for cx in range(floori((from.x - 32.0) / 32.0), floori((from.x + 32.0) / 32.0) + 1):
		for cz in range(floori((from.z - 32.0) / 32.0), floori((from.z + 32.0) / 32.0) + 1):
			for t in trees_in(cx * 32.0, cz * 32.0, 32.0):
				var p := Vector3(t[0], t[1] + 0.9, t[2]); var d := p - from; var l := d.length()
				if l < 5.0 or l > 32.0: continue
				var a := d.normalized().dot(flat)
				if a > 0.72 and a * 2.0 - l / 40.0 > score: score = a * 2.0 - l / 40.0; best = p
	return best if best != null else super.find_anchor(from, dir)

# ---------- loading
func load_map(f: String) -> bool:
	folder = f; var d = JSON.parse_string(FileAccess.get_file_as_string(f + "/map.json"))
	if not d is Dictionary or not d.has("cells"): return false
	info = d; n = int(d.cells); wn = int(d.water_cells); half = (n - 1) * S * 0.5; return true
func build() -> void:
	big = true; bare = World.drawing; fog = 0.00022; var t0 := [Time.get_ticks_usec()]; var lap := func(what: String): took[what] = (Time.get_ticks_usec() - t0[0]) / 1000.0; t0[0] = Time.get_ticks_usec()
	var files := [["height.bin", n * n * 4], ["surface.bin", n * n * 3], ["look_a.bin", wn * wn * 4], ["look_b.bin", wn * wn * 4], ["level.bin", wn * wn * 4], ["flow.bin", wn * wn * 4], ["water.bin", wn * wn * 4]]
	var got := []; got.resize(files.size()); WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i): got[i] = _bytes(files[i][0], files[i][1]), files.size(), -1, true)); for i in files.size(): _read[files[i][0]] = got[i]
	var raw := _bytes("height.bin", n * n * 4); h = raw.to_float32_array(); surf = _bytes("surface.bin", n * n * 3); levels = _bytes("water.bin", wn * wn * 4).to_float32_array(); flow = _bytes("flow.bin", wn * wn * 4); lap.call("read")
	if h.size() != n * n or surf.size() != n * n * 3 or levels.size() != wn * wn or flow.size() != wn * wn * 4: push_error("The map in %s is damaged" % folder); return
	height_tex = _picture(raw, n, Image.FORMAT_RF); splat = Image.create_empty(N, N, false, Image.FORMAT_RGB8); paths = Image.create_empty(4, 4, false, Image.FORMAT_R8); lap.call("height picture")
	var s: Array = info.start; var y := height(s[0], s[1])
	data = {"camp": [s[0], y, s[1]], "trails": [], "landmarks": [], "crates": [], "creek": [], "fords": [], "water": -999.0}; water = -999.0
	if not bare: data = BigPlay.read(self, folder, info); _make_room(); lap.call("places")
	_ground(); lap.call("ground"); _wet(); lap.call("water"); _woods_start(); lap.call("trees")
	if not bare: _rocks(); _places(); _hide_far(); lap.call("camp and rocks")
## 6 km is far: a cabin on the other side of the map would still be drawn, piece by piece.
func _hide_far() -> void:
	for q in [[landmark_nodes, 1700.0], [crate_nodes, 320.0], [[camp_node], 1700.0]]:
		for n_ in q[0]: for g in n_.find_children("*", "GeometryInstance3D", true, false): if g.visibility_range_end == 0.0: g.visibility_range_end = q[1]
## No trees or grass where something stands, and packed dirt around the garage. Only here in memory, before anything is drawn from it.
func _make_room() -> void:
	for p in obstacles.places: data.landmarks.append({"name": p.name, "kind": "rocks", "pos": [p.pos[0], height(p.pos[0], p.pos[2]), p.pos[2]]})
	for l in data.landmarks: _clear(l.pos[0], l.pos[2], 9.0 if l.kind != "stones" else 13.0)
	for c in data.crates: _clear(c[0], c[2], 3.5)
	for c in obstacles.data.clear: _clear(c[0], c[1], c[2])
	_clear(data.camp[0], data.camp[2] - 1.0, 34.0); _clear(data.camp[0] - 2.0, data.camp[2] + 1.0, 26.0, true)
func _clear(x: float, z: float, r: float, yard := false) -> void:
	for iz in range(maxi(0, ceili((z - r + half) / S)), mini(n - 1, floori((z + r + half) / S)) + 1):
		for ix in range(maxi(0, ceili((x - r + half) / S)), mini(n - 1, floori((x + r + half) / S)) + 1):
			var o := Vector2(ix * S - half - x, iz * S - half - z); var d := o.length()
			if yard: d *= 1.12 + 0.1 * sin(o.angle() * 3.0 + 0.7) + 0.06 * sin(o.angle() * 7.0)      # worn by trucks, not drawn with a compass
			if d > r: continue
			var i := (iz * n + ix) * 3; surf[i + 1] = 0
			if yard: surf[i + 2] = maxi(surf[i + 2], int(255.0 * smoothstep(r, r - 7.0, d)))
func lake_at(x: float, z: float) -> float: return _level(x, z)
func woods(x: float, z: float) -> float: return surf[_cell(x, z) * 3 + 1] / 255.0 * 1.5
func roads() -> Array: return info.get("roads", [])
func region_at(p: Vector3) -> String:
	var best := 1e9; var out := ""
	for r in info.regions: var d := Vector2(r.at[0] - p.x, r.at[1] - p.z).length(); if d < best: best = d; out = r.name
	return out
func snowy(p: Vector3) -> bool: return surface_at(p) == 5
func look_at_ground(p: Vector3) -> Color: var i := _cell(p.x, p.z) * 3; return Color(maxf(surf[i + 2] / 255.0, 0.9 if surf[i] in [3, 4, 8] else 0.0), 0.0, 1.0 if surf[i] == 5 else 0.0)
func trees_at(p: Vector3, r: float) -> bool: return trees_in(p.x - r - 0.5, p.z - r - 0.5, r * 2.0 + 1.0).any(func(t): return Vector2(t[0] - p.x, t[2] - p.z).length() < r)
func ground_rids() -> Array: return _solid.values().filter(func(b): return b != null).map(func(b): return b.get_rid())
func loose_stones() -> PackedFloat32Array: return FileAccess.get_file_as_bytes(folder + "/rocks.bin").to_float32_array() if FileAccess.file_exists(folder + "/rocks.bin") else PackedFloat32Array()
## How deep the mud is, one byte for each cell, 255 is data.mud_full. The ground under it is already dug out by that much. Nothing when the map has none.
func mud_map() -> PackedByteArray:
	if bare or not FileAccess.file_exists(folder + "/mud.bin"): return PackedByteArray()
	var out := _bytes("mud.bin", n * n); return out if out.size() == n * n else PackedByteArray()
func _ground() -> void:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/ground_big.gdshader"); mats = [m]
	m.set_shader_parameter("heights", height_tex); m.set_shader_parameter("heights_smooth", height_tex); m.set_shader_parameter("cells", float(n))
	m.set_shader_parameter("look_a", _picture(_bytes("look_a.bin", wn * wn * 4), wn, Image.FORMAT_RGBA8, true)); m.set_shader_parameter("look_b", _picture(_bytes("look_b.bin", wn * wn * 4), wn, Image.FORMAT_RGBA8, true)); m.set_shader_parameter("surface", _picture(surf, n, Image.FORMAT_RGB8, true))
	for t in ["turf", "soil", "crag", "litter", "gravel", "snow", "mud", "noise"]: m.set_shader_parameter(t + "_t", load("res://tex/%s.png" % t))
	for l in LOD: _meshes.append(_sheet(BIG, l[0], [4.0, 9.0, 20.0, 45.0, 90.0][_meshes.size()]))
	for cz in n / BIG:
		for cx in n / BIG:
			var top := -1e9; var bot := 1e9
			for z in range(cz * BIG, mini(cz * BIG + BIG + 1, n), 8):
				for x in range(cx * BIG, mini(cx * BIG + BIG + 1, n), 8): var v := h[z * n + x]; top = maxf(top, v); bot = minf(bot, v)
			var i := MeshInstance3D.new(); i.mesh = _meshes[-1]; i.material_override = m; i.position = Vector3(cx * BIG * S - half, 0, cz * BIG * S - half); i.custom_aabb = AABB(Vector3(0, bot - 110, 0), Vector3(BIG * S, top - bot + 150, BIG * S)); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i)
			_tiles.append([i, i.position + Vector3(BIG * S * 0.5, (top + bot) * 0.5, BIG * S * 0.5), LOD.size() - 1])
## A flat sheet with a skirt around it that hides the gap to a coarser neighbour. The shader lifts it to the ground.
func _sheet(cells: int, step: int, skirt: float) -> ArrayMesh:
	var k := cells / step; var v := PackedVector3Array(); var ix := PackedInt32Array(); var nr := PackedVector3Array(); var w := k + 3
	for z in range(-1, k + 2):
		for x in range(-1, k + 2): v.append(Vector3(clampi(x, 0, k) * step * S, -skirt if x < 0 or z < 0 or x > k or z > k else 0.0, clampi(z, 0, k) * step * S)); nr.append(Vector3.UP)
	ix = World.weave(w)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); return m

func _wet() -> void:
	var r: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/wet.json"))
	weather = Weather.new(); weather.setup(self, r.rain); river = BigRiver.new(); add_child(river); river.setup(self, r.water); mud = Mud.new(); add_child(mud); mud.setup(self, r.mud); add_child(weather)
	water_mat = ShaderMaterial.new(); water_mat.shader = load("res://shaders/water_big.gdshader"); River.dress(water_mat); water_mat.set_shader_parameter("heights", height_tex); water_mat.set_shader_parameter("cells", float(n)); river.mats = [water_mat]
	water_mat.set_shader_parameter("level", _picture(_bytes("level.bin", wn * wn * 4), wn, Image.FORMAT_RF)); var ft := _picture(flow, wn, Image.FORMAT_RGBA8); water_mat.set_shader_parameter("flow", ft); mats[0].set_shader_parameter("flow", ft)
	var list: Array = info.get("water_tiles", []); var wetness := Image.create_from_data(wn, wn, false, Image.FORMAT_RGBA8, flow); wetness.generate_mipmaps(); _damp = wetness.get_data().slice(wetness.get_mipmap_offset(1), wetness.get_mipmap_offset(2)); _made.resize(list.size())
	WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(_water_sheet.bind(list), list.size(), -1, true)); _damp = PackedByteArray()
	for at in list.size():
		var t: Array = list[at]; var sheet := ArrayMesh.new()
		if _made[at].is_empty(): continue
		sheet.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _made[at]); var i := MeshInstance3D.new(); i.mesh = sheet; i.material_override = water_mat; var c := Vector3(t[0] * BIG * S - half, 0, t[1] * BIG * S - half); var lo := 1e9; var hi := -1e9
		for z in range(int(t[1]) * 64, mini(int(t[1]) * 64 + 64, wn), 2):
			for x in range(int(t[0]) * 64, mini(int(t[0]) * 64 + 64, wn), 2): var l := levels[z * wn + x]; if l > -900.0: lo = minf(lo, l); hi = maxf(hi, l)
		if hi < lo: lo = 0.0; hi = 500.0
		i.position = c; i.custom_aabb = AABB(Vector3(0, lo - 3, 0), Vector3(BIG * S, hi - lo + 6, BIG * S)); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i)
	_made = []

var _damp: PackedByteArray       # squares of 8 m: is there water in it
var _made := []
## The water of one tile, only where there is some. The shader throws away what is further than 3 m from it, so a whole sheet was two thirds for nothing.
func _water_sheet(at: int, list: Array) -> void:
	var m := wn / 2; var q := BIG / 4; var ox := int(list[at][0]) * q; var oz := int(list[at][1]) * q; var v := PackedVector3Array(); var nr := PackedVector3Array(); var ix := PackedInt32Array(); var side := 2.0 * S
	for z in q:
		var from := -1
		for x in q + 1:
			var yes := false
			if x < q:
				for dz in range(maxi(oz + z - 1, 0), mini(oz + z + 2, m)):
					for dx in range(maxi(ox + x - 1, 0), mini(ox + x + 2, m)): if _damp[(dz * m + dx) * 4 + 3] > 0: yes = true; break
					if yes: break
			if yes and from < 0: from = x
			if not yes and from >= 0:      # one strip: two rows of squares
				var b := v.size(); var w := (x - from) * 2 + 1
				for r in 3: for k in w: v.append(Vector3((from * 2 + k) * side, 0.0, (z * 2 + r) * side)); nr.append(Vector3.UP)
				for r in 2: for k in w - 1: var a := b + r * w + k; ix.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
				from = -1
	if ix.is_empty(): _made[at] = []; return
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_INDEX] = ix; _made[at] = arr

# ---------- what follows the camera and the trucks
func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null or _tiles.is_empty(): return
	var t0 := Time.get_ticks_usec(); follow(cam.global_position, 60); worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
func follow(p: Vector3, most: int) -> void:
	for k in mini(most, _tiles.size()):
		_turn = (_turn + 1) % _tiles.size(); var t: Array = _tiles[_turn]; var c: Vector3 = t[1]; var d := maxf(0.0, maxf(absf(p.x - c.x), absf(p.z - c.z)) - BIG * S * 0.5); var up := maxf(0.0, p.y - c.y - 150.0); d = sqrt(d * d + up * up) / fine; var l := 0
		while d > LOD[l][1] * (1.06 if l >= t[2] else 1.0): l += 1
		if l != t[2]: t[2] = l; t[0].mesh = _meshes[l]; t[0].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if l == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_look += 1
	var t := Time.get_ticks_usec()
	match _look % 4:
		0: _woods_want(p)
		1: _grass_want(p)
		2: _show_done()
		3: _woods_drop(p)
	_clock(["want trees", "want grass", "show", "drop"][_look % 4], t)
func _physics_process(_dt: float) -> void:
	if n == 0 or h.is_empty(): return
	var t0 := Time.get_ticks_usec(); solid_near(false); worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
var watch: Array = []           # nodes that need solid ground around them: the trucks
var stand: Array = []           # nodes that only need ground under them: big_play.gd
var _solid_turn := 0
var wild: Wild                  # null when nothing lies around
## Ground and tree trunks become solid around everything in `watch`. At most one new piece a step, unless `all`: then at once.
func solid_near(all: bool) -> void:
	var want := {}; var want_t := {}; var made := false; _solid_turn += 1
	if not all and _solid_turn % 4 != 0: return
	for w in watch:
		if not is_instance_valid(w): continue
		var p: Vector3 = w.global_position; var c := Vector2i(floori((p.x + half) / (TILE * S)), floori((p.z + half) / (TILE * S))); var v: Vector3 = w.linear_velocity if w is RigidBody3D else Vector3.ZERO; var ahead := p + v * 1.5; var c2 := Vector2i(floori((ahead.x + half) / (TILE * S)), floori((ahead.z + half) / (TILE * S)))
		for q in [c, c2]:
			for z in range(-1, 2):
				for x in range(-1, 2): want[q + Vector2i(x, z)] = true
		for q in [p, ahead]:
			var t := Vector2i(floori(q.x / 32.0), floori(q.z / 32.0))
			for z in range(-1, 2):
				for x in range(-1, 2): want_t[t + Vector2i(x, z)] = true
	for w in stand:
		if is_instance_valid(w): _under(w.global_position, want, want_t); if w.linear_velocity.length() > 1.0: _under(w.global_position + w.linear_velocity * 0.7, want, want_t)
	for k in want:
		if not _solid.has(k) and (all or not made): var t := Time.get_ticks_usec(); _solid[k] = _solid_tile(k); made = true; _clock("solid ground", t)
	for k in want_t:
		if not _tree_solid.has(k) and (all or not made): var t := Time.get_ticks_usec(); _tree_solid[k] = _solid_trees(k); made = true; _clock("solid trees", t)
	for k in _solid.keys():
		if not want.has(k) and (_solid_turn / 4) % 16 == 0:
			if _solid[k]: _solid[k].queue_free()
			_solid.erase(k)
	if _tree_solid.size() > 60:
		for k in _tree_solid.keys():
			if not want_t.has(k):
				if _tree_solid[k]: _tree_solid[k].queue_free()
				_tree_solid.erase(k)
				if _tree_solid.size() < 44: break
func _under(p: Vector3, want: Dictionary, want_t: Dictionary) -> void:
	for q in [Vector2(-7, -7), Vector2(7, -7), Vector2(-7, 7), Vector2(7, 7)]: want[Vector2i(floori((p.x + q.x + half) / (TILE * S)), floori((p.z + q.y + half) / (TILE * S)))] = true; want_t[Vector2i(floori((p.x + q.x) / 32.0), floori((p.z + q.y) / 32.0))] = true
## Solid ground and trees here, right now.
func hold(p: Vector3) -> void:
	if h.is_empty(): return
	var want := {}; var want_t := {}; _under(p, want, want_t)
	for k in want: if not _solid.has(k): _solid[k] = _solid_tile(k)
	for k in want_t: if not _tree_solid.has(k): _tree_solid[k] = _solid_trees(k)
func _solid_tile(k: Vector2i) -> StaticBody3D:
	if k.x < 0 or k.y < 0 or k.x * TILE >= n - 1 or k.y * TILE >= n - 1: return null
	var a := PackedFloat32Array()
	for z in TILE + 1:
		var row := mini(k.y * TILE + z, n - 1) * n + k.x * TILE; var piece := h.slice(row, row + mini(TILE + 1, n - k.x * TILE))
		while piece.size() < TILE + 1: piece.append(piece[-1])
		a.append_array(piece)
	var shape := HeightMapShape3D.new(); shape.map_width = TILE + 1; shape.map_depth = TILE + 1; shape.map_data = a
	var b := StaticBody3D.new(); b.collision_layer = 1; var cs := CollisionShape3D.new(); cs.shape = shape; cs.scale = Vector3(S, 1.0, S); b.add_child(cs); b.position = Vector3((k.x + 0.5) * TILE * S - half, 0, (k.y + 0.5) * TILE * S - half); add_child(b); return b
func _solid_trees(k: Vector2i) -> StaticBody3D:
	var all := trees_in(k.x * 32.0, k.y * 32.0, 32.0); var litter := wild.body(k) if wild else null      # rocks and logs that lie here
	if all.is_empty():
		if litter: add_child(litter)
		return litter
	var b := StaticBody3D.new(); b.collision_layer = 1; b.position = Vector3(k.x * 32.0, 0, k.y * 32.0)
	for t in all:
		var s := snappedf(t[3], 0.1); var w := plants.trunk(look_of(t))
		if not _rounds.has(Vector2(w, s)): var cy := CylinderShape3D.new(); cy.radius = w * s; cy.height = 4.0; _rounds[Vector2(w, s)] = cy
		solid(b, _rounds[Vector2(w, s)], Transform3D(Basis.IDENTITY, Vector3(t[0], t[1] + 1.6, t[2]) - b.position))
	if litter: litter.position = Vector3.ZERO; b.add_child(litter)
	add_child(b); return b

# ---------- trees and grass
static func _mix(a: int, b: int, c: int) -> int:
	var v := (a * 374761393 + b * 668265263 + c * 974634777) & 0x7fffffff; v = ((v ^ (v >> 13)) * 1274126177) & 0x7fffffff; return v ^ (v >> 16)
## The trees in a square, always the same ones: [x, y, z, size, kind]. Safe to ask from the background.
func trees_in(x0: float, z0: float, size: float) -> Array:
	var out := []; var i0 := ceili(x0 / TREE - 0.5); var i1 := ceili((x0 + size) / TREE - 0.5); var j0 := ceili(z0 / TREE - 0.5); var j1 := ceili((z0 + size) / TREE - 0.5)
	for j in range(j0, j1):
		for i in range(i0, i1):
			var r := _mix(i, j, 5); var x := (i + 0.5 + ((r & 255) / 255.0 - 0.5) * 0.8) * TREE; var z := (j + 0.5 + (((r >> 8) & 255) / 255.0 - 0.5) * 0.8) * TREE
			if absf(x) > half - 8.0 or absf(z) > half - 8.0: continue
			var d := surf[_cell(x, z) * 3 + 1]
			if d < 12 and plants.desert and _dry(x, z, r >> 16):      # nothing grew here before: only the chosen desert trees, far apart
				var t := [x, height(x, z) - 0.25, z, 0.7 + (_mix(j, i, 11) & 255) / 255.0 * 0.5, 1]
				if look_of(t) >= 0: out.append(t)
				continue
			if d < 12 or ((r >> 16) & 255) * 0.92 > d: continue
			var q := _mix(j, i, 11); var y := height(x, z); var kind := 1 if (q & 255) < clampf(150.0 - y * 0.55, 8.0, 120.0) else 0      # leaves low down, needles higher up
			out.append([x, y - 0.25, z, 0.75 + ((q >> 8) & 255) / 255.0 * 0.75, kind])
	return out
## Room for a lone tree on bare red rock or sand: no road close by, no cliff, no water.
func _dry(x: float, z: float, dice: int) -> bool:
	if (dice & 255) > 9 or not surf[_cell(x, z) * 3] in [4, 7]: return false
	for o in [Vector2(6, 0), Vector2(-6, 0), Vector2(0, 6), Vector2(0, -6)]: if surf[_cell(x + o.x, z + o.y) * 3 + 2] > 8 or absf(height(x + o.x * 0.4, z + o.y * 0.4) - height(x, z)) > 1.4: return false
	return _level(x, z) < height(x, z)
## Which design a tree is, or -1 for the old ones.
func look_of(t: Array) -> int: return -1 if plants.trees.is_empty() else Plants.pick(plants.trees, plant_spots(t[0], t[2]), (_mix(roundi(t[0] * 10.0), roundi(t[2] * 10.0), 37) & 1023) / 1024.0, t[4])
## The special spot first, then the region: what the ground is made of says more than how near its name is.
func plant_spots(x: float, z: float) -> Array:
	var out := []; var s := surf[_cell(x, z) * 3]
	if s == 5: out.append("snow")
	for o in [Vector2(9, 0), Vector2(-9, 0), Vector2(0, 9), Vector2(0, -9)]: if _level(x + o.x, z + o.y) > height(x + o.x, z + o.y) + 0.05: out.append("water"); break
	var only: Array = {4: ["Sand Hills"], 6: ["Blackwater Swamp"], 7: ["Red Rock Canyons", "Rattlesnake Mesa"]}.get(s, []); var not_: Array = [] if s in [4, 6, 7] else ["Sand Hills"]; var best := ""; var far := 1e18
	for r in info.regions:
		var d := Vector2(r.at[0] - x, r.at[1] - z).length_squared()
		if d < far and not r.name in not_ and (only.is_empty() or r.name in only): far = d; best = r.name
	out.append(best); return out
func plant_room(x: float, z: float) -> float:
	if absf(x) > half - 8.0 or absf(z) > half - 8.0: return 0.0
	var i := _cell(x, z) * 3; var y := height(x, z); var deep := _level(x, z) - y
	if surf[i + 2] > 30 or deep > 0.35 or absf(height(x + 1.5, z) - y) > 1.3 or absf(height(x, z + 1.5) - y) > 1.3: return 0.0
	return [0.4, 0.6, 0.12, 0.35, 0.2, 0.12, 0.7, 0.36, 0.12][mini(surf[i], 8)]
func _woods_start() -> void:
	tree_mat = ShaderMaterial.new(); tree_mat.shader = load("res://shaders/tree.gdshader"); tree_mat.set_shader_parameter("noise_t", load("res://tex/noise.png")); tree_mat.set_shader_parameter("snow_at", 440.0); _tree_meshes = [[_tree_mesh(0, 0), _tree_mesh(0, 1)], [_tree_mesh(1, 0), _tree_mesh(1, 1)]]
	for k in 2:
		var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); _cone(st, 0.6, 9.8, 2.5, 4, Color(0.13, 0.25, 0.13) if k == 0 else Color(0.36, 0.37, 0.14)); _tree_meshes[k].append(st.commit())
	plants.start()
	for t in plants.trees: _tree_meshes.append([Plants.mesh(t[0], 0), Plants.mesh(t[0], 1), Plants.mesh(t[0], 2)])
	_grass_mesh = Undergrowth.tuft(); _grass_mat = Undergrowth.tuft_mat()
var _queue := []                 # squares of forest still to be made, nearest first
var _asked := Vector3(1e9, 0, 0)      # where the camera was when the list was made
## Trees and grass can be hidden, for a clear look at the ground.
func show_woods(yes: bool) -> void:
	_woods_on = yes
	for k in _woods: for o in _woods[k].nodes: o.visible = yes
	for k in _grass_at: if _grass_at[k]: _grass_at[k].visible = yes
func _woods_want(p: Vector3) -> void:
	if not _woods_on or p.y > 1900.0: return
	if _tasks.size() >= _most: return
	if _list_task >= 0:
		if not WorkerThreadPool.is_task_completed(_list_task): return
		WorkerThreadPool.wait_for_task_completion(_list_task); _list_task = -1; _queue = _listed
	elif _asked.distance_to(p) > (24.0 if _queue.is_empty() else 70.0): _asked = p; _list_task = WorkerThreadPool.add_task(_list_woods.bind(p, _how.duplicate())); return
	while _tasks.size() < _most and not _queue.is_empty():
		var q: Array = _queue.pop_front()
		if not _tasks.has(q[1]): _tasks[q[1]] = WorkerThreadPool.add_task(_grow.bind(q[1], q[2]))
var _list_task := -1
var _most := 6                   # squares made at the same time in the background
var _listed := []
## In the background too: which squares of forest are missing, or are too coarse or too fine for how far away they are.
func _list_woods(p: Vector3, had: Dictionary) -> void:
	var near := NEAR if plants.trees.is_empty() else 140.0; var out := []; var cx := floori(p.x / WOOD); var cz := floori(p.z / WOOD); var r := ceili(FAR / WOOD); var lim := half / WOOD + 1.0
	for z in range(cz - r, cz + r + 1):
		if absf(z) > lim: continue
		var dz := maxf(absf((z + 0.5) * WOOD - p.z) - WOOD * 0.5, 0.0)
		for x in range(cx - r, cx + r + 1):
			if absf(x) > lim: continue
			var dx := maxf(absf((x + 0.5) * WOOD - p.x) - WOOD * 0.5, 0.0); var d := sqrt(dx * dx + dz * dz)
			if d >= FAR: continue
			var how := 0 if d < near else 1 if d < MID else 2; var k := Vector2i(x, z); var was: int = had.get(k, -1)
			if was == how or was >= 0 and was < how and d < [near, MID, FAR][was] * 1.15: continue
			out.append([d, k, how])
	out.sort_custom(func(a, b): return a[0] < b[0]); _listed = out
func _far(k: Vector2i, p: Vector3) -> float: return Vector2(maxf(absf((k.x + 0.5) * WOOD - p.x) - WOOD * 0.5, 0.0), maxf(absf((k.y + 0.5) * WOOD - p.z) - WOOD * 0.5, 0.0)).length()
func _put(b: PackedFloat32Array, x: float, y: float, z: float, turn: float, w: float, tall: float) -> void:
	var c := cos(turn) * w; var s := sin(turn) * w; b.append_array([c, 0.0, s, x, 0.0, tall, 0.0, y, -s, 0.0, c, z])
## In the background: work out where everything in this square stands.
func _grow(k: Vector2i, how: int) -> void:
	var bufs := [PackedFloat32Array(), PackedFloat32Array()]; for t in plants.trees: bufs.append(PackedFloat32Array())
	var ox := (k.x + 0.5) * WOOD; var oz := (k.y + 0.5) * WOOD; var i := 0
	for t in trees_in(k.x * WOOD, k.y * WOOD, WOOD):
		i += 1; var s: float = t[3]; var look := look_of(t); var b: int = t[4] if look < 0 else look + 2
		if how == 2:
			if i % 5 != 0: continue
			_put(bufs[b], t[0] - ox, t[1] - 0.4, t[2] - oz, t[0], s * 2.1, s * 1.12)
		else: _put(bufs[b], t[0] - ox, t[1], t[2] - oz, plants.turn(look, t[0] * 7.0), s, s * (0.9 + fmod(absf(t[2]), 0.3)))
	_lock.lock(); _done.append(["wood", k, how, bufs]); _lock.unlock()
func _grow_grass(k: Vector2i) -> void:
	var b := PackedFloat32Array(); var ox := (k.x + 0.5) * GRASS; var oz := (k.y + 0.5) * GRASS
	for q in 230:
		var r := _mix(k.x * 409 + q, k.y, 23); var x := k.x * GRASS + (r & 1023) / 1023.0 * GRASS; var z := k.y * GRASS + ((r >> 10) & 1023) / 1023.0 * GRASS
		if absf(x) > half - 8.0 or absf(z) > half - 8.0: continue
		var i := _cell(x, z); var s := surf[i * 3]; var many: float = [0.9, 0.5, 0.05, 0.25, 0.03, 0.0, 0.8, 0.01, 0.03][mini(s, 8)]
		if ((r >> 20) & 1023) / 1023.0 > many or surf[i * 3 + 2] > 60: continue
		var y := height(x, z)
		if _level(x, z) > y - 0.05 and s != 6: continue
		var w := 0.6 + (_mix(q, k.x, k.y) & 255) / 255.0 * 0.75; _put(b, x - ox, y - 0.03, z - oz, x * 5.0, w * 1.3, w)
	var low := plants.bushes_in(self, k.x * GRASS, k.y * GRASS, GRASS, Vector3(ox, 0, oz))
	_lock.lock(); _done.append(["grass", k, 0, [b, low]]); _lock.unlock()
func _grass_want(p: Vector3) -> bool:      # true: nothing is missing
	if not _woods_on or p.y > height(p.x, p.z) + 70.0: return true
	if _tasks.size() > _most + 2: return false
	var c := Vector2i(floori(p.x / GRASS), floori(p.z / GRASS)); var made := 0
	for r in 4:
		for z in range(-r, r + 1):
			for x in range(-r, r + 1):
				var k := c + Vector2i(x, z)
				if maxi(absi(x), absi(z)) != r or _grass_at.has(k): continue
				_grass_at[k] = null; _tasks[["g", k]] = WorkerThreadPool.add_task(_grow_grass.bind(k)); made += 1
				if made > 5: return false
	for k in _grass_at.keys():
		if maxi(absi(k.x - c.x), absi(k.y - c.y)) > 5 and not _tasks.has(["g", k]):
			if _grass_at[k]: _grass_at[k].queue_free()
			_grass_at.erase(k)
	return made == 0
func _many(mesh: Mesh, b: PackedFloat32Array, m: Material, at: Vector3, shadow: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = b.size() / 12; mm.buffer = b; var i := MultiMeshInstance3D.new(); i.multimesh = mm; i.material_override = m; i.position = at; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.visible = _woods_on; add_child(i); return i
func _show_done(most := 3) -> void:
	if most == 3 and not (plants.trees.is_empty() and plants.bushes.is_empty()): most = 1      # more kinds in every square, so one square a frame
	for q in most:
		_lock.lock(); var d = _done.pop_front(); _lock.unlock()
		if d == null: return
		if d[0] == "grass":
			_wait(["g", d[1]])
			if d[3][0].size() > 0: var g := _many(_grass_mesh, d[3][0], _grass_mat, Vector3((d[1].x + 0.5) * GRASS, 0, (d[1].y + 0.5) * GRASS), false); g.visibility_range_end = GRASS_FAR + GRASS; _grass_at[d[1]] = g
			if d[3][1].any(func(q): return not q.is_empty()):      # bushes hang on the grass of their square, so that they go when it goes
				var o := Vector3((d[1].x + 0.5) * GRASS, 0, (d[1].y + 0.5) * GRASS)
				if _grass_at.get(d[1]) == null: var e := Node3D.new(); e.position = o; e.visible = _woods_on; add_child(e); _grass_at[d[1]] = e
				plants.show(self, d[3][1], o, _grass_at[d[1]])
			continue
		_wait(d[1]); var nodes := []; if d[2] == 2 and d[3].all(func(q): return q.is_empty()) and not _woods.has(d[1]): _woods[d[1]] = {"nodes": nodes}; _how[d[1]] = 2; continue
		for kind in d[3].size():
			if d[3][kind].size() > 0: nodes.append(_many(_tree_meshes[kind][d[2]], d[3][kind], tree_mat, Vector3((d[1].x + 0.5) * WOOD, 0, (d[1].y + 0.5) * WOOD), d[2] == 0))
		if _woods.has(d[1]):
			for o in _woods[d[1]].nodes: o.queue_free()
		_woods[d[1]] = {"nodes": nodes}; _how[d[1]] = d[2]
func _wait(k) -> void:
	if _tasks.has(k): WorkerThreadPool.wait_for_task_completion(_tasks[k]); _tasks.erase(k)
var _dropped := Vector3(1e9, 0, 0)
func _woods_drop(p: Vector3) -> void:
	if _dropped.distance_to(p) < 60.0: return
	_dropped = p
	for k in _woods.keys():
		if _far(k, p) > FAR + 160.0:
			for o in _woods[k].nodes: o.queue_free()
			_woods.erase(k); _how.erase(k)
## Everything around this spot at once, for the start, for pictures and after a jump.
func settle(p: Vector3) -> void:
	solid_near(true)
	if _list_task >= 0: WorkerThreadPool.wait_for_task_completion(_list_task); _list_task = -1
	_asked = Vector3(1e9, 0, 0); _queue = []
	follow(p, _tiles.size()); _dropped = Vector3(1e9, 0, 0); _woods_drop(p); _most = 48      # nobody is watching: let every core work
	for r in 5000:
		_woods_want(p); var grown := _grass_want(p); _show_done(200)
		if _list_task < 0 and (_asked == p or not _woods_on or p.y > 1900.0) and _queue.is_empty() and grown and _tasks.is_empty() and _done.is_empty(): break
		if _list_task >= 0: WorkerThreadPool.wait_for_task_completion(_list_task); _list_task = -1; _queue = _listed
		elif not _tasks.is_empty() and _done.is_empty(): _wait(_tasks.keys()[0])
	_most = 6
func _exit_tree() -> void:
	if _list_task >= 0: WorkerThreadPool.wait_for_task_completion(_list_task); _list_task = -1
	for k in _tasks.keys(): _wait(k)

# ---------- water
func _level(x: float, z: float) -> float: return levels[clampi(roundi((z + half) / 4.0 - 0.25), 0, wn - 1) * wn + clampi(roundi((x + half) / 4.0 - 0.25), 0, wn - 1)]
class BigRiver extends River:
	## The water comes from the map's own water picture, not from one creek line.
	func setup(w: World, r: Dictionary) -> void: world = w; rules = r; _pools()
	func _find(x: float, z: float) -> void:
		var b: BigWorld = world; _dir = Vector3.ZERO; _lv = b._level(x, z)
		for p in pools.get(Vector2i(floori(x / CELL), floori(z / CELL)), []):      # tire pits, as on the normal map
			var dx: float = x - p[0].x; var dz: float = z - p[0].z
			if absf(dx * p[1].x + dz * p[1].y) < p[2] and absf(dx * p[1].y - dz * p[1].x) < p[3] and p[0].y > _lv: _lv = p[0].y; return
		if _lv < -900.0: _lv = -999.0; return
		var i := (clampi(roundi((z + b.half) / 4.0 - 0.25), 0, b.wn - 1) * b.wn + clampi(roundi((x + b.half) / 4.0 - 0.25), 0, b.wn - 1)) * 4; var v := b.flow[i + 2] / 80.0
		_dir = Vector3((b.flow[i] - 128) / 127.0, 0, (b.flow[i + 1] - 128) / 127.0) * v; _lv += raised * minf(v, 1.0)
var slowest := {}                # which part took the longest, ms: for the test
func _clock(what: String, t: int) -> void: slowest[what] = maxf(slowest.get(what, 0.0), (Time.get_ticks_usec() - t) / 1000.0)
var _pic: Texture2D
func map_picture() -> Texture2D:
	if _pic == null:      # the jpg goes into the game as it is, so it is read as a file, for our own map and for one from a folder
		var i := Image.new(); var f := folder + "/map.jpg"
		_pic = ImageTexture.create_from_image(i) if FileAccess.file_exists(f) and i.load_jpg_from_buffer(FileAccess.get_file_as_bytes(f)) == OK else PlaceholderTexture2D.new()
	return _pic
