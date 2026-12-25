class_name World
extends Node3D
## Loads the map and answers questions about it: height, ground type, water, anchors.

const N := 1024
const S := 2.0
const HALF := (N - 1) * S * 0.5
static var map_folder := ""      # a big map from tools/bigmap.py; empty is the normal map in data/
static var drawing := true        # a big map is opened for drawing roads and looking around. false: for playing, see big_play.gd
var half := HALF                 # metres from the middle to the edge
var fog := 0.0007                # how thick the air is on a clear day
var bare := false                # a map with only ground, water and trees: no trails, jobs or rocks
var flat := false                # the proving ground: this map with everything taken away and level ground, see rock_yard.gd
var splat_tex: Texture2D; var paths_tex: Texture2D      # the same pictures as splat and paths, for the shaders
var big := false                 # not the map in data/, but one from a folder: big_world.gd
var h: PackedFloat32Array
var splat: Image
var paths: Image                 # how close the middle of a side trail is: 1 in the middle, 0 from 4 m away. 1 m to a pixel
var data: Dictionary
var water := 12.0
var height_tex: ImageTexture
var mats := []                  # the ground's two materials, near and far
var mud: Mud
var river: River
var weather: Weather
var trees: PackedFloat32Array
var tree_cells := {}
var tree_mat: ShaderMaterial
var plants := Plants.new()      # the tree and bush designs that are switched on, if any
var landmark_nodes: Array = []
var crate_nodes: Array = []
var obstacles: Obstacles        # rocks and logs: it clears trees where its playgrounds are
# map packs (editor/map_layer.gd) change the map while the game runs, so they need to reach these parts
var ground_body: StaticBody3D; var ground_solid: CollisionShape3D; var ground_tiles := []      # tile z * 16 + x -> [near, far]
var tree_nodes := {}; var grass: PackedFloat32Array; var grass_cells := {}; var grass_nodes := {}      # square of the map -> what is drawn there
var camp_node: Node3D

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
	c.r = maxf(c.r, smoothstep(0.5, 0.62, path_at(p)) * 0.9)      # a side trail is packed dirt too
	var mu := lerpf(0.86, 0.98, c.r); var drag := lerpf(0.035, 0.008, c.r)
	mu = lerpf(mu, 0.6, clampf(c.b * (1.0 - c.r * 0.5), 0.0, 1.0)); drag = lerpf(drag, 0.05, c.b)
	var m := minf(1.0, c.g * 5.0); mu = lerpf(mu, 0.58, m); drag = lerpf(drag, 0.05, m)      # mud: the rest of it is in mud.gd
	return [mu, drag]

## The colour of what the wheels throw up when it is dry.
func dust_at(p: Vector3) -> Color: return Color(0.80, 0.84, 0.88, 0.40) if p.y > 240.0 else Color(0.60, 0.50, 0.37, 0.42)
func path_at(p: Vector3) -> float: return paths.get_pixel(clampi(int((p.x + HALF + 1.0) * 1.0), 0, 2047), clampi(int((p.z + HALF + 1.0) * 1.0), 0, 2047)).r
## What the ground looks like here: red is a worn road, green is mud, blue is snow.
func look_at_ground(p: Vector3) -> Color: return splat.get_pixel(clampi(roundi((p.x + HALF) / S), 0, N - 1), clampi(roundi((p.z + HALF) / S), 0, N - 1))
func snowy(p: Vector3) -> bool: return p.y > 240.0
## Trees with their trunk closer than this. Here they are solid, so the physics finds them; a big map only makes them solid close to a truck.
func trees_at(_p: Vector3, _r: float) -> bool: return false
# only a big map has these
func lake_at(_x: float, _z: float) -> float: return -999.0
func woods(_x: float, _z: float) -> float: return 0.0
func roads() -> Array: return []
func mud_map() -> PackedByteArray: return PackedByteArray()
## Something is about to stand here: make sure there is ground under it.
func hold(_p: Vector3) -> void: pass
func loose_stones() -> PackedFloat32Array: return PackedFloat32Array() if flat else FileAccess.get_file_as_bytes("res://data/rocks.bin").to_float32_array()
## The ground itself, so a search for things in the way can leave it out.
func ground_rids() -> Array: return [ground_body.get_rid()] if ground_body else []
func water_level(p: Vector3) -> float: return river.level_at(p)
func water_depth(p: Vector3) -> float: return river.depth_at(p)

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

## Plain numbers, as the map tools write them, or the same bytes packed as a lossless picture (tools/pack_map.py).
static func heights_of(b: PackedByteArray) -> PackedFloat32Array: return (b if b.size() == N * N * 4 else BigWorld.unpack(b, N * N * 4)).to_float32_array()
const LEVEL := 15.84             # how high the level ground lies
## The proving ground: level for 420 m around, hills behind that so the world does not just end.
func _flat_ground() -> void:
	var low := Image.create(128, 128, false, Image.FORMAT_RF); var nz := FastNoiseLite.new(); nz.seed = 7; nz.frequency = 0.045; var mid := Vector2(21, -54)
	for z in 128:
		for x in 128: var p := Vector2(x + 0.5, z + 0.5) * 16.0 - Vector2.ONE * HALF; var r := p.distance_to(mid); low.set_pixel(x, z, Color(LEVEL + smoothstep(430.0, 960.0, r) * (95.0 + 75.0 * nz.get_noise_2d(x, z)) if r > 430.0 else LEVEL, 0, 0))
	low.resize(N, N, Image.INTERPOLATE_BILINEAR); h = low.get_data().to_float32_array()
	splat = Image.create(N, N, false, Image.FORMAT_RGB8); paths = Image.create(2048, 2048, false, Image.FORMAT_R8); splat_tex = ImageTexture.create_from_image(splat); paths_tex = ImageTexture.create_from_image(paths)
	data = {"water": -60.0, "camp": [30.0, LEVEL, -150.0], "trails": [], "paths": [], "landmarks": [], "crates": [], "creek": [], "fords": [], "mud": [], "mud_full": 0.64, "mud_blocks": [], "pools": []}
func _there() -> void:
	h = heights_of(FileAccess.get_file_as_bytes("res://data/height.bin"))
	splat_tex = load("res://data/splat.png"); paths_tex = load("res://data/paths.png"); splat = splat_tex.get_image()
	if splat.is_compressed(): splat.decompress()
	paths = paths_tex.get_image()
	if paths.is_compressed(): paths.decompress()
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
func build() -> void:
	if flat: _flat_ground()
	else: _there()
	water = data.water
	height_tex = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_RF, h.to_byte_array()))
	for p in obstacles.places: data.landmarks.append({"name": p.name, "kind": "rocks", "pos": p.pos})
	_ground(); _wet(); _trees(); _rocks(); _grass(); _places()

func _ground() -> void:
	var ht := height_tex; mats = []
	for sink in [0.0, 1.2]:
		var m := ShaderMaterial.new(); m.shader = load("res://shaders/ground.gdshader")
		m.set_shader_parameter("heights", ht); m.set_shader_parameter("heights_smooth", ht); m.set_shader_parameter("splat", splat_tex); m.set_shader_parameter("paths", paths_tex); m.set_shader_parameter("sink", sink)
		for t in ["turf", "soil", "crag", "litter", "snow", "mud", "noise"]: m.set_shader_parameter(t + "_t", load("res://tex/%s.png" % t))
		mats.append(m)
	var hi := _patch(64, 1); var lo := _patch(64, 4)
	for cz in 16:
		for cx in 16:
			var top := -1e9; var bot := 1e9
			for z in range(cz * 64, mini(cz * 64 + 65, N), 4):
				for x in range(cx * 64, mini(cx * 64 + 65, N), 4):
					top = maxf(top, h[z * N + x]); bot = minf(bot, h[z * N + x])
			ground_tiles.append([])      # map packs
			for k in 2:
				var i := MeshInstance3D.new(); ground_tiles[-1].append(i); i.mesh = [hi, lo][k]; i.material_override = mats[k]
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
	ground_body = body; ground_solid = cs      # map packs

## The triangles of a flat sheet of w by w points, in strips 14 wide: the card then works each point out once and not twice.
static func weave(w: int) -> PackedInt32Array:
	var ix := PackedInt32Array()
	for from in range(0, w - 1, 14):
		for z in w - 1:
			for x in range(from, mini(from + 14, w - 1)): var a := z * w + x; ix.append_array([a, a + 1, a + w, a + 1, a + w + 1, a + w])
	return ix
func _patch(cells: int, step: int) -> ArrayMesh:
	var n := cells / step
	var v := PackedVector3Array(); var ix := PackedInt32Array(); var nr := PackedVector3Array()
	for z in range(-1, n + 2):
		for x in range(-1, n + 2):
			var edge := x < 0 or z < 0 or x > n or z > n
			v.append(Vector3(clampi(x, 0, n) * step * S, -9.0 if edge else 0.0, clampi(z, 0, n) * step * S)); nr.append(Vector3.UP)
	var w := n + 3
	ix = weave(w)
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_INDEX] = ix
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

## Mud, water and rain live in their own files. Their numbers are in data/wet.json.
func _wet() -> void:
	var r: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/wet.json"))
	weather = Weather.new(); weather.setup(self, r.rain); river = River.new(); add_child(river); river.setup(self, r.water); mud = Mud.new(); add_child(mud); mud.setup(self, r.mud); add_child(weather)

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
			_cone(st, -0.3, 7.5, 0.24, 6, Color(0.28, 0.2, 0.13, 0.0))
			for t in [[1.5, 4.6, 2.3], [2.9, 6.2, 1.95], [4.4, 7.7, 1.55], [6.0, 9.2, 1.1], [7.6, 10.6, 0.65]]: _cone(st, t[0], t[1], t[2], 9, g, 0.24)
		else:
			_cone(st, 1.0, 6.6, 2.2, 5, g); _cone(st, 4.4, 10.6, 1.45, 5, g)
	else:
		var y := Color(0.5, 0.48, 0.16)
		_cone(st, -0.3, 6.5, 0.17, 5, Color(0.72, 0.7, 0.64, 0.0))
		for b in ([[0, 5.6, 0, 1.7], [0.7, 4.4, 0.4, 1.25], [-0.7, 4.8, -0.5, 1.2], [0.1, 7.0, -0.2, 1.15]] if lod == 0 else [[0, 5.5, 0, 1.9]]):
			var sm := SphereMesh.new(); sm.radius = b[3]; sm.height = b[3] * 2.1; sm.radial_segments = 8 if lod == 0 else 5; sm.rings = 4 if lod == 0 else 2
			var ar := sm.get_mesh_arrays(); var vs: PackedVector3Array = ar[Mesh.ARRAY_VERTEX]; var ns: PackedVector3Array = ar[Mesh.ARRAY_NORMAL]
			for ii in ar[Mesh.ARRAY_INDEX]:
				var q := vs[ii] * (0.88 + 0.24 * absf(sin(vs[ii].x * 5.0 + vs[ii].y * 7.0 + vs[ii].z * 3.0)))
				st.set_color(y.darkened(0.25 - 0.2 * ns[ii].y)); st.set_normal(ns[ii]); st.add_vertex(q + Vector3(b[0], b[1], b[2]))
	return st.commit()

func _trees() -> void:
	trees = obstacles.thin(FileAccess.get_file_as_bytes("res://data/trees.bin").to_float32_array(), 5)
	if flat:      # only on the hills around it
		var out := PackedFloat32Array()
		for i in range(0, trees.size(), 5): if Vector2(trees[i] - 21.0, trees[i + 2] + 54.0).length() > 440.0: out.append_array([trees[i], height(trees[i], trees[i + 2]) - 0.1, trees[i + 2], trees[i + 3], trees[i + 4]])
		trees = out
	for i in range(0, trees.size(), 5):
		var c := Vector2i(floori(trees[i] / 128.0), floori(trees[i + 2] / 128.0))
		if not tree_cells.has(c): tree_cells[c] = []
		tree_cells[c].append(i)
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/tree.gdshader"); tree_mat = m; m.set_shader_parameter("noise_t", load("res://tex/noise.png"))
	_tree_looks = [[_tree_mesh(0, 0), _tree_mesh(0, 1)], [_tree_mesh(1, 0), _tree_mesh(1, 1)]]; plants.start()
	for t in plants.trees: _tree_looks.append([Plants.mesh(t[0], 0), Plants.mesh(t[0], 1)])
	for c in tree_cells: tree_cell(c)
var _tree_looks := []
## Give a body one more solid shape without making a node for it. There are 70000 of them on the map, and a node each cost seconds and memory.
static func solid(b: CollisionObject3D, s: Shape3D, at := Transform3D.IDENTITY) -> void: var o := b.create_shape_owner(b); b.shape_owner_set_transform(o, at); b.shape_owner_add_shape(o, s)
## The trees of one 128 m square. Map packs call it again when trees moved or went. A tree that is gone lies far outside the map.
func tree_cell(c: Vector2i) -> void:
	var near := 230.0 if plants.trees.is_empty() else 160.0; var meshes := _tree_looks; var m := tree_mat; var was := get_child_count()
	for n in tree_nodes.get(c, []): n.free(); was -= 1
	var body := StaticBody3D.new(); body.collision_layer = 1
	var org := Vector3(c.x * 128.0 + 64.0, 0, c.y * 128.0 + 64.0); var looks := []
	for kind in meshes.size():
		var tf: Array[Transform3D] = []
		for i in tree_cells[c]:
			var look := tree_look(i)
			if (int(trees[i + 4]) if look < 0 else look + 2) != kind or trees[i] > 5000.0: continue
			var s := trees[i + 3]
			tf.append(Transform3D(Basis(Vector3.UP, plants.turn(look, trees[i] * 7.0)).scaled(Vector3(s, s * (0.9 + fmod(absf(trees[i + 2]), 0.3)), s)), Vector3(trees[i], trees[i + 1], trees[i + 2]) - org))
			var cy := CylinderShape3D.new(); cy.radius = plants.trunk(look) * s; cy.height = 4.0
			solid(body, cy, Transform3D(Basis.IDENTITY, Vector3(trees[i], trees[i + 1] + 1.6, trees[i + 2])))
		looks.append(tf)
	add_child(body)      # with all its shapes at once: one by one takes far longer
	for kind in meshes.size():
		if looks[kind].is_empty(): continue
		for lod in 2:
			_scatter(meshes[kind][lod], looks[kind], org, m, 0.0 if lod == 0 else near, near if lod == 0 else 2600.0, lod == 0)
	tree_nodes[c] = get_children().slice(was)
## Which design a tree is, or -1 for the old ones. It depends only on where the tree stands.
func tree_look(i: int) -> int:
	if plants.trees.is_empty() or trees[i] > 5000.0 or trees[i + 4] > 1.0: return -1
	return Plants.pick(plants.trees, plant_spots(trees[i], trees[i + 2]), (BigWorld._mix(roundi(trees[i] * 10.0), roundi(trees[i + 2] * 10.0), 37) & 1023) / 1024.0, int(trees[i + 4]))
## Where this is, for the list of plants: the special spot first.
func plant_spots(x: float, z: float) -> Array:
	var out := []
	if splat.get_pixel(clampi(roundi((x + HALF) / S), 0, N - 1), clampi(roundi((z + HALF) / S), 0, N - 1)).b > 0.5: out.append("snow")
	for o in [Vector3(9, 0, 0), Vector3(-9, 0, 0), Vector3(0, 0, 9), Vector3(0, 0, -9)]:
		var p := Vector3(x + o.x, 0, z + o.z); p.y = height(p.x, p.z)
		if river.depth_at(p) - river.raised > 0.05: out.append("water"); break
	out.append("first map"); return out
## How much room there is for bushes, 0 to 1: none on trails, in mud, in deep water and on cliffs.
func plant_room(x: float, z: float) -> float:
	if absf(x) > HALF - 8.0 or absf(z) > HALF - 8.0: return 0.0
	var p := Vector3(x, height(x, z), z); var c := splat.get_pixel(clampi(roundi((x + HALF) / S), 0, N - 1), clampi(roundi((z + HALF) / S), 0, N - 1))
	if c.r > 0.25 or c.g > 0.05 or path_at(p) > 0.02 or normal(x, z).y < 0.78 or river.depth_at(p) > 0.05: return 0.0
	return 0.45

func _scatter(mesh: Mesh, tf: Array[Transform3D], org: Vector3, m: Material, from: float, to: float, shadow: bool) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = tf.size()
	for i in tf.size(): mm.set_instance_transform(i, tf[i])
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.position = org
	n.visibility_range_begin = from; n.visibility_range_end = to
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)

## Loose stones all over the map, drawn and made solid by obstacles.gd together with the rock gardens.
func _rocks() -> void: obstacles.stones(loose_stones())

func _grass() -> void:
	var g := obstacles.thin(FileAccess.get_file_as_bytes("res://data/grass.bin").to_float32_array(), 4)
	if flat: for i in range(0, g.size(), 4): g[i + 1] = height(g[i], g[i + 2])
	grass = g; _grass_look = [Undergrowth.tuft(), Undergrowth.tuft_mat()]
	for i in range(0, g.size(), 4):
		var c := Vector2i(floori(g[i] / 64.0), floori(g[i + 2] / 64.0))
		if not grass_cells.has(c): grass_cells[c] = PackedInt32Array()
		grass_cells[c].append(i)
	for c in grass_cells: grass_cell(c)
var _grass_look := []
## The grass of one 64 m square, also for map packs.
func grass_cell(c: Vector2i) -> void:
	var g := grass; var t: Array[Transform3D] = []; var was := get_child_count()
	for n in grass_nodes.get(c, []): n.free(); was -= 1
	for i in grass_cells[c]:
		if g[i] > 5000.0: continue
		var s := g[i + 3]
		t.append(Transform3D(Basis(Vector3.UP, g[i] * 5.0).scaled(Vector3(s * 1.3, s, s * 1.3)), Vector3(g[i], g[i + 1], g[i + 2]) - Vector3(c.x * 64.0 + 32.0, 0, c.y * 64.0 + 32.0)))
	if t.size() > 0: _scatter(_grass_look[0], t, Vector3(c.x * 64.0 + 32.0, 0, c.y * 64.0 + 32.0), _grass_look[1], 0.0, 120.0, false)
	var org := Vector3(c.x * 64.0 + 32.0, 0, c.y * 64.0 + 32.0); plants.show(self, plants.bushes_in(self, c.x * 64.0, c.y * 64.0, 64.0, org), org, self); grass_nodes[c] = get_children().slice(was)

func _places() -> void:
	for l in data.landmarks:
		var at := Transform3D(Basis(Vector3.UP, l.get("rot", fmod(absf(l.pos[0]) * 0.37, TAU))), Vector3(l.pos[0], height(l.pos[0], l.pos[2]) if l.kind != "dock" else l.pos[1], l.pos[2]))
		var n := Places.make(l.kind, func(x: float, z: float) -> float: var p := at * Vector3(x, 0, z); return height(p.x, p.z) - at.origin.y); n.transform = at; add_child(n); landmark_nodes.append(n)
	for c in data.crates:
		var n := Places.make("crate"); n.position = Vector3(c[0], c[1], c[2]); n.basis = Basis(Quaternion(Vector3.UP, normal(c[0], c[2]))) * Basis(Vector3.UP, c[0]); add_child(n); crate_nodes.append(n)
	var camp := Places.make("garage"); camp.position = Vector3(data.camp[0], data.camp[1], data.camp[2]); add_child(camp); camp_node = camp
