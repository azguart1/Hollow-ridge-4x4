class_name Wild
extends Node3D
## Rocks and logs that lie around in the land of a big map, by biome: data/wild.json. Where each one lies follows from the place alone, so it is the same on every PC and needs no file.
## Never on roads, trails, places or cliffs, nor in deep water. A new trail clears its own way. What is drawn is near the camera, what is solid near the trucks (big_world.gd asks for it together with the trees).

const LIST := "res://data/wild.json"
const STEP := 64.0 / 6.0               # one try on every square of this size
const CELL := 64.0
const NEAR := 85.0
const FAR := 330.0
const LOG_FAR := 190.0
const WEIGHT := [0.0, 0.35, 1.8, 4.0]      # few, some, lots
var world: BigWorld
var _biome := {}                 # region or special spot -> its biome
var _can := {}                   # biome -> [[rock number or log name, weight, size], ...] for rocks and logs
var _cells := {}                 # square -> what lies there: [is a log, which, Transform3D, reach]
var _logs := {}                  # log name -> {mesh, solid}
var _draw := {}                  # what is drawn: name -> MultiMeshInstance3D
var _at := Vector3(1e9, 0, 0)
var _left := []
static var _list := {}
static func list() -> Dictionary:
	if _list.is_empty(): _list = JSON.parse_string(FileAccess.get_file_as_string(LIST))
	return _list
static func on() -> bool: return bool(list().on) or TestDriver.option("wild_on") != ""

func start(w: BigWorld) -> void:
	world = w; name = "Wild"; var L := list(); var old := RockModel.all().size(); var ids := StoneModel.rocks().map(func(s): return s.id); StoneModel.data()
	for b in L.biomes:
		for r in L.biomes[b].at: _biome[r] = b
		_can[b] = {"rocks": [], "logs": []}
		for id in L.rocks: if L.rocks[id].has(b) and id in ids: var s: Dictionary = StoneModel.rocks()[ids.find(id)]; _can[b].rocks.append([old + ids.find(id), WEIGHT[int(L.rocks[id][b])], float(s.size)])
		for id in L.logs: if L.logs[id].has(b) and StoneModel._logs.has(id): _can[b].logs.append([id, WEIGHT[int(L.logs[id][b])], float(StoneModel._logs[id].r)]); _logs[id] = null
	for id in _logs:
		var s: Dictionary = StoneModel._logs[id]; var d := {"look": id, "radius": s.r, "length": s.l}; var made := LogModel.build(d); _logs[id] = {"mesh": made.mesh, "solid": made.pieces.map(func(p): return RockModel._solid(p)), "long": s.l}
func _process(_dt: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam: look_from(cam.global_position, 700)
## Works out new squares for a moment, and draws again when the camera has moved on.
func look_from(p: Vector3, most := 700) -> void:
	if p.distance_to(_at) > 20.0: _at = p; _want()
	if _left.is_empty(): return
	var t := Time.get_ticks_usec()
	while _left.size() > 0 and Time.get_ticks_usec() - t < most: cell(_left.pop_front())
	if _left.is_empty() or _draw.is_empty(): _show()
func _want() -> void:
	var c := Vector2i(floori(_at.x / CELL), floori(_at.z / CELL)); var r := ceili(FAR / CELL); _left = []
	for z in range(-r, r + 1): for x in range(-r, r + 1): var k := c + Vector2i(x, z); if not _cells.has(k): _left.append(k)
	_left.sort_custom(func(a, b): return (a - c).length_squared() < (b - c).length_squared())
	if _cells.size() > 700: for k in _cells.keys(): if (k - c).length_squared() > 90: _cells.erase(k)
	if _left.is_empty(): _show()
## What lies on one square of 64 m.
func cell(k: Vector2i) -> Array:
	if _cells.has(k): return _cells[k]
	var out := []; var n := roundi(CELL / STEP); _cells[k] = out
	for j in range(k.y * n, k.y * n + n): for i in range(k.x * n, k.x * n + n):
		var one := _spot(i, j)
		if not one.is_empty(): out.append(one)
	return out
func _spot(i: int, j: int) -> Array:
	var q := BigWorld._mix(i, j, 131); var x := (i + 0.12 + (q & 255) / 255.0 * 0.76) * STEP; var z := (j + 0.12 + ((q >> 8) & 255) / 255.0 * 0.76) * STEP; var e := world.half - 12.0
	if absf(x) > e or absf(z) > e: return []
	var b := ""; var dice := (BigWorld._mix(j, i, 137) & 4095) / 4096.0
	if dice > 0.5: return []      # fuller than any biome
	for s in world.plant_spots(x, z): if _biome.has(s): b = _biome[s]; break
	if b == "": return []
	var B: Dictionary = list().biomes[b]; var is_log := dice >= float(B.rocks)
	if dice >= float(B.rocks) + float(B.logs): return []
	var can: Array = _can[b].logs if is_log else _can[b].rocks; var sum := 0.0
	for c in can: sum += c[1]
	if sum <= 0.0: return []
	var d := (BigWorld._mix(i, j, 139) & 4095) / 4096.0 * sum; var it: Array = can[-1]
	for c in can: d -= c[1]; if d < 0.0: it = c; break
	var r2 := BigWorld._mix(i, j, 149); var s := 0.8 + pow((r2 & 255) / 255.0, 3.0) * (0.35 if is_log else 1.5);      # most are as big as in the list, some are far bigger
	var y := world.height(x, z); var reach: float = _logs[it[0]].long * 0.5 if is_log else it[2] * s
	if not _free(x, z, y, reach): return []
	var up := world.normal(x, z); var turn := ((r2 >> 8) & 1023) / 1024.0 * TAU
	if is_log:      # it lies on the ground at both ends
		var w := Vector3(sin(turn), 0, cos(turn)); var h0 := world.height(x - w.x * reach * 0.8, z - w.z * reach * 0.8); var h1 := world.height(x + w.x * reach * 0.8, z + w.z * reach * 0.8); var way := (w * reach * 1.6 + Vector3(0, h1 - h0, 0)).normalized(); var side := Vector3.UP.cross(way).normalized()
		return [true, it[0], Transform3D(Basis(side, way.cross(side), way), Vector3(x, minf(y, (h0 + h1) * 0.5) + it[2] * 0.82, z)), reach]
	up = up.lerp(Vector3.UP, 0.45).normalized(); return [false, it[0], Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, turn).scaled(Vector3.ONE * it[2] * s), Vector3(x, y - 0.06, z)), reach]
func _free(x: float, z: float, y: float, reach: float) -> bool:
	if world._level(x, z) - y > 0.5: return false
	for k in 8:
		var a := k * TAU / 8.0; var c := cos(a); var s := sin(a)
		if world.surf[world._cell(x + c * (reach + 4.5), z + s * (reach + 4.5)) * 3 + 2] > 6: return false      # a road, or a yard
		if k % 2 == 0 and absf(world.height(x + c * reach, z + s * reach) - y) > reach * 0.62: return false
	for l in world.data.landmarks: if Vector2(l.pos[0] - x, l.pos[2] - z).length_squared() < 400.0: return false
	return true

# ---------- drawing
func _show() -> void:
	var near := {}; var far := {}; var logs := {}; var c := Vector2i(floori(_at.x / CELL), floori(_at.z / CELL)); var r := ceili(FAR / CELL)
	for z in range(-r, r + 1): for x in range(-r, r + 1):
		for o in _cells.get(c + Vector2i(x, z), []):
			var d: float = o[2].origin.distance_to(_at)
			if o[0]:
				if d < LOG_FAR: logs.get_or_add(o[1], []).append(o[2])
			elif d < NEAR + 12.0: near.get_or_add(o[1], []).append(o[2])
			elif d < FAR: far.get_or_add(o[1], []).append(o[2])
	var used := {}
	for k in near: var s := RockModel.shape(k); _put("n%d" % k, s.mesh, RockModel.skin(s), near[k], true, used)
	for k in far: var s := RockModel.shape(k); _put("f%d" % k, s.far, RockModel.skin(s), far[k], false, used)
	for k in logs: _put("l" + k, _logs[k].mesh, LogModel.mat(k), logs[k], true, used)
	for k in _draw: _draw[k].visible = used.has(k)
func _put(key: String, mesh: Mesh, m: Material, tf: Array, shadow: bool, used: Dictionary) -> void:
	used[key] = true; var n: MultiMeshInstance3D = _draw.get(key); var org := _at.snapped(Vector3.ONE * 16.0)
	if n == null:
		n = MultiMeshInstance3D.new(); n.multimesh = MultiMesh.new(); n.multimesh.transform_format = MultiMesh.TRANSFORM_3D; n.multimesh.mesh = mesh; n.material_override = m; add_child(n); _draw[key] = n
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.position = org; n.multimesh.instance_count = tf.size()
	for i in tf.size(): n.multimesh.set_instance_transform(i, Transform3D(tf[i].basis, tf[i].origin - org))
## The solid ones on a square of 32 m, around its corner like the trees, or null.
func body(k: Vector2i) -> StaticBody3D:
	var org := Vector3(k.x * 32.0, 0, k.y * 32.0); var b: StaticBody3D = null; var all: Array = cell(Vector2i(floori(k.x / 2.0), floori(k.y / 2.0)))
	for o in all:
		var p: Vector3 = o[2].origin
		if floori(p.x / 32.0) != k.x or floori(p.z / 32.0) != k.y: continue
		if b == null: b = world.obstacles._solid_body("rock", org)
		var at := Transform3D(o[2].basis, p - org)
		for s in (_logs[o[1]].solid if o[0] else RockModel.solids(RockModel.shape(o[1]))): World.solid(b, s, at)
		world.obstacles.mark(p, o[3] * 1.2 + 2.6)
	return b
