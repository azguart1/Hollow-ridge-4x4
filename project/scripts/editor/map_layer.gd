class_name MapLayer
extends Node3D
## What map packs add to the map, live. The game loads packs through it, and the map editor changes one through it: the same code, so what you build is what you play.
## Before the first change it keeps a copy of everything it may touch. clear() puts all of that back, to the last bit.
## The height of the ground is always: the map's own, plus dq centimetres, minus how thick new mud is (mud lies in a hollow, so its top is level with the ground around it).

const N := World.N
const S := World.S
const HALF := World.HALF
const CHUNK := 64               # solid ground in the editor comes in squares of this many cells, so a brush only rebuilds what it touches
const GONE := 900000.0          # where trees and stones go that a trail pushed out
var main
var world: World
var obs: Obstacles
var side: SideTrails
var river: River
var mud: Mud
var awake := false
var loaded: Array = []          # [id, hash] of the packs that are in the map now
var h0: PackedFloat32Array      # the map's own ground, and its own mud in b0
var b0: PackedByteArray
var hs: PackedFloat32Array      # height / 2: what the solid shape wants
var dq: PackedInt32Array
var dm: PackedInt32Array
var water := {}                 # 2 m square -> how high the water stands there
var mud_kinds := {}             # point of the ground -> what kind of mud it is (Mud.NAMES), where a pack asks for one
var their_kinds := {}
var things := {}                # number -> thing, as in things.json
var bare: Array = []            # circles without trees: [x, z, radius]
var gone := {}                  # things of the map that are taken away: name -> [kind, type, x, z]. See map_own.gd
var their_gone := {}
var own: MapOwn
var trails := {}                # number -> trail
var lines := {}                 # number of a trail -> the entry side_trails.gd got for it
var tiled := false
var _tiles := {}
var _nodes := {}                # number -> what was made for it
var _rocks := {}                # 32 m square -> {number: true}
var _rock_nodes := {}
var _rocks_due := {}
var _loose_due := false
var _still := {}                # the same for trees and buildings
var _still_nodes := {}
var _still_due := {}
var dragging := false           # something is being moved right now: the grass waits until it is let go
var _grass_due := {}            # 64 m squares where a thing came, went or turned
var _loose: Array = []          # numbers of loose things, in the order of their ids
var _zones := {}                # 32 m squares of ground that were ever changed, so putting it all back need not go over the whole map
var _mud_zones := {}            # and the ones where mud was
var _due := {}                  # 64 m squares where the ground or a trail changed
var _todo: Array = []           # slow work, a bit each frame while editing
var _mine := {}                 # 64 m square -> {number of a thing: true}
var _line_squares := {}         # 64 m squares our trails go through
var _lane := {}                 # 8 m square -> trail points near it: [x, z, half as wide as the trail]
var _water_nodes: Array = []
var _paths_tex: ImageTexture
var _splat_tex: ImageTexture
# copies of how it was
var _paths0: Image; var _trees0: PackedFloat32Array; var _grass0: PackedFloat32Array; var _rocks0 := {}; var _fixed0 := []; var _tires0 := []; var _loose0 := []; var _stand0 := []; var _pts0 := []; var _pools0 := {}; var _cells0 := {}; var _side_n := 0; var _homes := {}

func setup(m) -> void:
	main = m; world = m.world; obs = m.obstacles; side = m.side; river = world.river; mud = world.mud; name = "MapLayer"; process_mode = Node.PROCESS_MODE_ALWAYS
## Make the map show exactly the packs that are switched on. Quick when nothing changed.
func play() -> void:
	var packs := MapPacks.playing(); var want := packs.map(func(p): return [p.id, MapPacks.hash_of(p)])
	if want == loaded: return
	clear(); add_packs(packs); loaded = want; _tell()
## Packs on top of each other: ground and mud add up, a later pack wins where two have water.
func add_packs(packs: Array) -> void:
	if packs.is_empty(): return
	wake(); var n := 1; var full := {}
	for p in packs:
		sum_up(p, dq, dm)
		for k in p.mud: _mud_zones[k] = true
		mud_kinds.merge(p.get("mud_kinds", {}), true)
		for k in p.ground.keys() + p.mud.keys(): touch(Rect2i(k * 16, Vector2i(16, 16)))
		for k in p.water: if water.size() < MapPacks.LIMITS.water * 2: water[k] = p.water[k]; touch(Rect2i(k, Vector2i(2, 2)))
	limit(dq, dm, packs)
	for p in packs: set_bare(bare + p.clear)
	var away := {}
	for p in packs: for g in p.gone: away[MapOwn.key(g)] = g
	set_gone(away)
	_all_ground(); fill_water()
	for p in packs:
		for t in p.trails: if trails.size() < MapPacks.LIMITS.trail * 2: put_trail(n, t); n += 1
	draw_trails()
	for p in packs:
		for o in p.things:
			full[o.k] = full.get(o.k, 0) + 1      # many packs together may have twice what one may have
			if full[o.k] <= MapPacks.LIMITS[o.k] * 2: put(n, o); n += 1
	finish()
## Ground and mud of a pack on top of what is in these lists. limit() comes when all packs are in, so the order never matters.
static func sum_up(p: Dictionary, ground: PackedInt32Array, wet: PackedInt32Array) -> void:
	for part in [[p.ground, ground], [p.mud, wet]]:
		var into: PackedInt32Array = part[1]
		for k in part[0]:
			var v: PackedInt32Array = part[0][k]; var at: int = k.y * 16 * N + k.x * 16
			for q in 256: if v[q] != 0: into[at + (q / 16) * N + q % 16] += v[q]
static func limit(ground: PackedInt32Array, wet: PackedInt32Array, packs: Array) -> void:
	for p in packs:
		for part in [[p.ground, ground, MapPacks.HIGH], [p.mud, wet, 255]]:
			var into: PackedInt32Array = part[1]; var most: int = part[2]
			for k in part[0]:
				var at: int = k.y * 16 * N + k.x * 16
				for q in 256: var i := at + (q / 16) * N + q % 16; into[i] = clampi(into[i], -most, most)

# ---------- packs of others, to look at while editing
# They can be seen and driven on, but they are kept apart from everything that is ours, so we can never change or save them.
var theirs: Array = []          # the packs
var their_things := {}          # numbers below zero, so they never meet ours
var their_trails := {}
var their_water := {}
var their_bare: Array = []
var their_edges := {}           # 64 m square -> lines around the ground they changed: [from, to]
var oq := PackedInt32Array()    # their ground, or empty
var h00: PackedFloat32Array     # the map's own ground and mud. While others are shown, h0 and b0 have theirs in it: to us it is just the ground
var b00: PackedByteArray
static var _tint: StandardMaterial3D
static func tint() -> StandardMaterial3D:
	if _tint == null: _tint = StandardMaterial3D.new(); _tint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; _tint.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; _tint.albedo_color = Color(0.25, 0.6, 1.0, 0.45)
	return _tint
static var _red: StandardMaterial3D
static func red() -> StandardMaterial3D:
	if _red == null: _red = tint().duplicate(); _red.albedo_color = Color(1.0, 0.18, 0.12, 0.5)
	return _red
static func paint_theirs(n: Node) -> void:
	for c in n.get_children(): if c is MeshInstance3D: c.material_overlay = tint()
func show_theirs(packs: Array, show_ := true) -> void:
	if packs.is_empty() and theirs.is_empty(): return
	_hush()
	for k in their_things.keys(): put(k, null)
	for k in their_trails.keys(): put_trail(k, null)
	for k in their_water: touch(Rect2i(k, Vector2i(2, 2)))
	set_bare(bare, []); their_water = {}; their_edges = {}
	for p in theirs + packs:
		for k in p.ground.keys() + p.mud.keys(): touch(Rect2i(k * 16, Vector2i(16, 16))); _mud_zones[k] = true
	their_kinds = {}
	for p in packs: their_kinds.merge(p.get("mud_kinds", {}), true)
	theirs = packs; h0 = h00.duplicate(); b0 = b00.duplicate(); oq = PackedInt32Array(); var circles := []
	if packs.size() > 0:
		oq.resize(N * N); var om := PackedInt32Array(); om.resize(N * N); var s := mud.step; var f := mud.full / 255.0; var zones := {}
		for p in packs:
			sum_up(p, oq, om); circles += p.clear
			for k in p.ground.keys() + p.mud.keys(): zones[k] = true
			for k in p.water: their_water[k] = p.water[k]; touch(Rect2i(k, Vector2i(2, 2)))
		limit(oq, om, packs)
		for k in zones:
			for q in 256:
				var i: int = (k.y * 16 + q / 16) * N + k.x * 16 + q % 16
				if oq[i] == 0 and om[i] == 0: continue
				var own := b00[i * s + 1]; var m := clampi(own + om[i], 0, 255); h0[i] = h00[i] + oq[i] * 0.01 - (m - own) * f; b0[i * s + 1] = m
		_find_edges(zones, om)
	set_bare(bare, circles); var away := {}
	for p in packs: for g in p.gone: away[MapOwn.key(g)] = g
	set_gone(gone, away)
	if not show_: return      # clear() does the rest
	_all_ground(); fill_water(); var n := -1
	for p in packs: for t in p.trails: put_trail(n, t); n -= 1
	draw_trails()
	for p in packs: for o in p.things: put(n, o); n -= 1
	finish()
## Did somebody else change something here?
func theirs_at(x: float, z: float) -> bool:
	if theirs.is_empty(): return false
	var i := clampi(roundi((z + HALF) / S), 0, N - 1) * N + clampi(roundi((x + HALF) / S), 0, N - 1); return oq[i] != 0 or b0[i * mud.step + 1] != b00[i * mud.step + 1] or their_water.has(Vector2i(int((x + HALF) / S), int((z + HALF) / S)))
func _find_edges(zones: Dictionary, om: PackedInt32Array) -> void:
	for k in zones:
		for q in 256:
			var x: int = k.x * 16 + q % 16; var z: int = k.y * 16 + q / 16; var i := z * N + x
			if oq[i] == 0 and om[i] == 0 or x < 1 or z < 1 or x > N - 2 or z > N - 2: continue
			for d in [[-1, 0], [1, 0], [0, -1], [0, 1]]:
				var j: int = i + d[0] + d[1] * N
				if oq[j] != 0 or om[j] != 0: continue
				var c := Vector2(x + d[0] * 0.5, z + d[1] * 0.5); var along := Vector2(d[1], d[0]) * 0.5; var a := (c - along) * S - Vector2.ONE * HALF; their_edges.get_or_add(_c64(a.x, a.y), []).append([a, (c + along) * S - Vector2.ONE * HALF])
func _thing(k: int) -> Dictionary: return things[k] if k > 0 else their_things[k]
func water_at(k: Vector2i): return water.get(k, their_water.get(k))
## Everything back to how the map came.
func clear() -> void:
	loaded = []
	if not awake: return
	_hush(); show_depth(false); show_theirs([], false)
	for k in things.keys(): put(k, null)
	for k in trails.keys(): put_trail(k, null)
	set_bare([], []); set_gone({}, {})
	for k in water: touch(Rect2i(k, Vector2i(2, 2)))
	for k in _zones: touch(Rect2i(k * 16, Vector2i(16, 16)))
	dq.fill(0); dm.fill(0); water.clear(); mud_kinds.clear(); _all_ground(); _zones.clear(); _mud_zones.clear(); fill_water(); draw_trails(); finish(); tile(false); river.pools = _pools0; obs._cells = _cells0; world.paths = _paths0
	for m in world.mats: m.set_shader_parameter("splat", load("res://data/splat.png")); m.set_shader_parameter("paths", load("res://data/paths.png"))
	mud.splat_tex = load("res://data/splat.png")
	for m in mud.mats: m.set_shader_parameter("splat", mud.splat_tex)
	mud.set_places({}); awake = false
## Objectives read the height of the ground in the background. Nothing may change while they do.
func _hush() -> void:
	var j: Jobs = main.jobs; j.ground.cancel()
	if j._legs_task >= 0: WorkerThreadPool.wait_for_task_completion(j._legs_task); j._legs_task = -1; j._restore()
## Keep copies of all that may change.
func wake() -> void:
	if awake: return
	awake = true; _hush(); h0 = world.h.duplicate(); b0 = mud.bytes.duplicate(); h00 = h0; b00 = b0; dq.resize(N * N); dq.fill(0); dm.resize(N * N); dm.fill(0); _paths0 = world.paths; _trees0 = world.trees.duplicate(); _grass0 = world.grass.duplicate(); hs = (world.ground_solid.shape as HeightMapShape3D).map_data
	_rocks0.clear(); for c in obs.rock_cells: var a := []; for r in obs.rock_cells[c]: a.append(r[1]); a.append(r[2]); _rocks0[c] = a
	_fixed0 = obs.fixed_nodes.map(func(b): return [b, b.position.y]); _tires0 = obs.tires.tires.map(func(t): return [t, t.at.origin.y]); _loose0 = obs.data.loose.map(func(d): return d[2]); _homes.clear()
	_side_n = side.list.size(); _pts0 = []
	for t in world.data.trails + side.list: _pts0.append([t, t.pts.map(func(p): return p[1])])
	_pools0 = river.pools; river.pools = _pools0.duplicate(true); _cells0 = obs._cells; obs._cells = _cells0.duplicate(); _stand0 = []
	for from in [world, obs, side, river, main]:      # boards, signs, huts and crates: plain things that stand on the ground
		for c in from.get_children(): if c.get_class() == "Node3D" and c.get_script() == null and c != main.gate_node and c != main.next_node: _stand0.append([c, c.position.y])
	_index(); own = MapOwn.new(); own.L = self; own.start(); _splat_tex = ImageTexture.create_from_image(world.splat); _paths_tex = ImageTexture.create_from_image(world.paths); mud.splat_tex = _splat_tex
	for m in world.mats: m.set_shader_parameter("splat", _splat_tex); m.set_shader_parameter("paths", _paths_tex)
	for m in mud.mats: m.set_shader_parameter("splat", _splat_tex)
## After packs came or went: objectives look at the ground again, and nobody is left under a hill.
func _tell() -> void:
	var j: Jobs = main.jobs; _hush(); j._legs.clear()      # the places for cargo are looked for again, so they are the same for everybody with these packs
	for id in j.stops: if j.stops[id].get("post"): j.stops[id].post.queue_free()
	j.stops.clear(); j.ground.start(world)
	obs.scatter_logs(obs.round_, true)
	for t in [main.truck, main.net.haul.parked, main.net.haul.mine]:
		if t == null: continue
		var p: Vector3 = t.global_position; var low := p.y - top(p.x, p.z)
		if low > 0.2 and low < 3.0: continue
		if t is Truck: t.place(Vector3(p.x, top(p.x, p.z) + 1.3, p.z), t.global_rotation.y, world.normal(p.x, p.z))
		elif t.tow == null: t.put_on_ground(p.x, p.z, t.global_rotation.y)

# ---------- the ground
## How far something that stood on the map's own ground has to go up here.
func lift(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / S, 0.0, N - 1.001); var fz := clampf((z + HALF) / S, 0.0, N - 1.001); var ix := int(fx); var iz := int(fz); fx -= ix; fz -= iz; var i := iz * N + ix
	if not stroke.is_empty(): return lerpf(lerpf(_up(i), _up(i + 1), fx), lerpf(_up(i + N), _up(i + N + 1), fx), fz)
	var own := lerpf(lerpf(dq[i], dq[i + 1], fx), lerpf(dq[i + N], dq[i + N + 1], fx), fz) * 0.01
	return own if oq.is_empty() else own + lerpf(lerpf(oq[i], oq[i + 1], fx), lerpf(oq[i + N], oq[i + N + 1], fx), fz) * 0.01
var stroke := {}                # a brush stroke that is going on: point -> metres
func _up(i: int) -> float: return (stroke[i] if stroke.has(i) else dq[i] * 0.01) + (0.0 if oq.is_empty() else oq[i] * 0.01)
## The top of what you see: the ground, or the mud on it.
func top(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / S, 0.0, N - 1.001); var fz := clampf((z + HALF) / S, 0.0, N - 1.001); var ix := int(fx); var iz := int(fz); fx -= ix; fz -= iz; var i := iz * N + ix; var b := mud.bytes; var s := mud.step
	return world.height(x, z) + lerpf(lerpf(b[i * s + 1], b[(i + 1) * s + 1], fx), lerpf(b[(i + N) * s + 1], b[(i + N + 1) * s + 1], fx), fz) / 255.0 * mud.full
func touch(r: Rect2i) -> void:      # in points of the ground
	for x in range(maxi(r.position.x, 0) / 16, mini(r.end.x, N - 1) / 16 + 1): for z in range(maxi(r.position.y, 0) / 16, mini(r.end.y, N - 1) / 16 + 1): _zones[Vector2i(x, z)] = true
	for x in range(floori(((r.position.x - 1) * S - HALF) / 64.0), floori(((r.end.x + 1) * S - HALF) / 64.0) + 1):
		for z in range(floori(((r.position.y - 1) * S - HALF) / 64.0), floori(((r.end.y + 1) * S - HALF) / 64.0) + 1): _due[Vector2i(x, z)] = true
## Work out the height again in this square and show it. `live` holds heights in metres of a brush stroke that is not finished.
func reshape(r: Rect2i, live := {}) -> void: _heights(r, live); _fit_boxes(); _show_heights()
func _all_ground() -> void:
	for k in _zones: _heights(Rect2i(k * 16, Vector2i(16, 16)))
	_fit_boxes(); _show_heights()
	for k in _mud_zones: wet_ground(Rect2i(k * 16, Vector2i(16, 16)), false)
	for k in mud.blocks: mud.fit_block(k)
	_show_mud()
func _show_heights() -> void: world.height_tex.update(Image.create_from_data(N, N, false, Image.FORMAT_RF, world.h.to_byte_array())); if not tiled: (world.ground_solid.shape as HeightMapShape3D).map_data = hs
func _heights(r: Rect2i, live := {}) -> void:
	r = r.intersection(Rect2i(0, 0, N, N))
	if r.size.x <= 0 or r.size.y <= 0: return
	var h := world.h; var step := mud.step; var f := mud.full / 255.0; world.h = PackedFloat32Array()
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var i := z * N + x; var q := dq[i]; var m := dm[i]; var v := h0[i]
			if m != 0: var o := b0[i * step + 1]; m = clampi(o + m, 0, 255) - o
			if live.has(i): v += live[i] - m * f
			elif q != 0 or m != 0: v += q * 0.01 - m * f
			h[i] = v; hs[i] = h[i] / S
	world.h = h
	if tiled:
		for tx in range(maxi(r.position.x - 1, 0) / CHUNK, mini((r.end.x) / CHUNK, 15) + 1):
			for tz in range(maxi(r.position.y - 1, 0) / CHUNK, mini((r.end.y) / CHUNK, 15) + 1): _tile(Vector2i(tx, tz))
	for cx in range(maxi(r.position.x - 1, 0) / 64, mini(r.end.x / 64, 15) + 1):
		for cz in range(maxi(r.position.y - 1, 0) / 64, mini(r.end.y / 64, 15) + 1): _boxes[Vector2i(cx, cz)] = true
var _boxes := {}
func _fit_boxes() -> void:      # the box each piece of ground is drawn in
	var h := world.h
	for k in _boxes:
		var hi := -1e9; var lo := 1e9
		for z in range(k.y * 64, mini(k.y * 64 + 65, N), 4):
			for x in range(k.x * 64, mini(k.x * 64 + 65, N), 4): hi = maxf(hi, h[z * N + x]); lo = minf(lo, h[z * N + x])
		for i in world.ground_tiles[k.y * 16 + k.x]: i.custom_aabb = AABB(Vector3(0, lo - 15, 0), Vector3(128, hi - lo + 30, 128))
	_boxes.clear()
## Mud: new squares where there is some now, none where it went, and what the wheels feel. `r` in points of the ground.
func _show_mud() -> void: world.splat = Image.create_from_data(N, N, false, world.splat.get_format(), mud.bytes); _splat_tex.update(world.splat); show_kinds()
func show_kinds() -> void: mud.set_places(their_kinds.merged(mud_kinds, true) if not their_kinds.is_empty() else mud_kinds)
func wet_ground(r: Rect2i, show_ := true) -> void:
	r = r.intersection(Rect2i(0, 0, N, N)); var b := mud.bytes; mud.bytes = PackedByteArray(); var s := mud.step
	for z in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x): var i := z * N + x; b[i * s + 1] = clampi(b0[i * s + 1] + dm[i], 0, 255)
	mud.bytes = b
	if show_:
		_show_mud()
		for x in range(r.position.x / 16, (r.end.x - 1) / 16 + 1): for z in range(r.position.y / 16, (r.end.y - 1) / 16 + 1): _mud_zones[Vector2i(x, z)] = true
	for bx in range(maxi(r.position.x - 9, 0) / 8, mini((r.end.x + 1) / 8, 127) + 1):
		for bz in range(maxi(r.position.y - 9, 0) / 8, mini((r.end.y + 1) / 8, 127) + 1):
			var k := Vector2i(bx, bz); var any := false; var ours := false
			for z in range(maxi(bz * 8 - 1, 0), mini(bz * 8 + 10, N)):
				for x in range(maxi(bx * 8 - 1, 0), mini(bx * 8 + 10, N)): var i := z * N + x; if dm[i] != 0 or not oq.is_empty() and b0[i * s + 1] != b00[i * s + 1]: ours = true; if b[i * s + 1] > 0: any = true
			if _own_mud.is_empty(): for q in world.data.get("mud_blocks", []): _own_mud[Vector2i(q[0], q[1])] = true
			var want := any and ours or _own_mud.has(k)
			if want and not mud.blocks.has(k): mud.add_block(k)
			elif not want and mud.blocks.has(k): mud.drop_block(k)
			elif want: mud.fit_block(k)
var _own_mud := {}
## Solid ground in small squares (editing) or in one piece (playing).
func tile(yes: bool) -> void:
	if yes == tiled: return
	tiled = yes
	if yes:
		for x in 16: for z in 16: _tile(Vector2i(x, z))
	else:
		(world.ground_solid.shape as HeightMapShape3D).map_data = hs
		for k in _tiles: _tiles[k].free()
		_tiles.clear()
	world.ground_solid.disabled = yes
func _tile(k: Vector2i) -> void:
	const W := CHUNK + 2; var x := mini(k.x * CHUNK, N - W); var z := mini(k.y * CHUNK, N - W); var a := PackedFloat32Array(); var c: CollisionShape3D = _tiles.get(k)
	for i in W: a.append_array(hs.slice((z + i) * N + x, (z + i) * N + x + W))
	var s := HeightMapShape3D.new(); s.map_width = W; s.map_depth = W; s.map_data = a
	if c == null: c = CollisionShape3D.new(); c.scale = Vector3.ONE * S; c.position = Vector3((x + (W - 1) * 0.5) * S - HALF, 0, (z + (W - 1) * 0.5) * S - HALF); c.shape = s; world.ground_body.add_child(c); _tiles[k] = c
	else: c.shape = s

# ---------- water
func fill_water() -> void:
	for n in _water_nodes: n.free()
	_water_nodes.clear(); river.pools = _pools0.duplicate(true); var by := {}
	for r in MapPacks.rects(water if their_water.is_empty() else their_water.merged(water, true)):
		var a := Vector2(r[0] * S - HALF, r[1] * S - HALF); var b := a + Vector2(r[2], r[3]) * S; var c := (a + b) * 0.5; var p := [Vector3(c.x, r[4], c.y), Vector2(0, 1), (b.y - a.y) * 0.5 + 0.01, (b.x - a.x) * 0.5 + 0.01]
		for cx in range(floori(a.x / River.CELL), floori(b.x / River.CELL) + 1):
			for cz in range(floori(a.y / River.CELL), floori(b.y / River.CELL) + 1): river.pools.get_or_add(Vector2i(cx, cz), []).append(p)
		by.get_or_add(Vector2i(floori(c.x / 64.0), floori(c.y / 64.0)), []).append([a, b, r[4]])
	for k in by:
		var v := PackedVector3Array(); var nr := PackedVector3Array(); var ix := PackedInt32Array(); var org := Vector3(k.x * 64.0 + 32.0, 0, k.y * 64.0 + 32.0)
		for q in by[k]: var n := v.size(); v.append_array([Vector3(q[0].x, q[2], q[0].y) - org, Vector3(q[1].x, q[2], q[0].y) - org, Vector3(q[0].x, q[2], q[1].y) - org, Vector3(q[1].x, q[2], q[1].y) - org]); nr.append_array([Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP]); ix.append_array([n, n + 1, n + 2, n + 1, n + 3, n + 2])
		var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var i := MeshInstance3D.new(); i.mesh = m; i.material_override = river.murk; i.position = org; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.visibility_range_end = 320.0; add_child(i); _water_nodes.append(i)

# ---------- trails
func put_trail(k: int, t) -> void:
	var mine := trails if k > 0 else their_trails
	for was in [mine.get(k), t]:
		if was == null: continue
		for p in MapPacks.curve(was.pts): _due[Vector2i(floori(p.x / 64.0), floori(p.y / 64.0))] = true
	if t == null: mine.erase(k)
	else: mine[k] = t
## Hand all trails to side_trails.gd and paint them on the ground.
func draw_trails() -> void:
	var more := []; var used := {}; lines.clear(); _lane.clear(); _line_squares.clear(); var img := _paths0.duplicate() as Image; var fmt := img.get_format(); var b := img.get_data(); var st := b.size() / (2048 * 2048)
	for i in _side_n: used[side.list[i].name] = true
	for k in trails.keys() + their_trails.keys():
		var t: Dictionary = trails[k] if k > 0 else their_trails[k]; var c := MapPacks.curve(t.pts); var pts := []; var nm: String = t.name; var n := 2; var wide: float = t.width / 3.2
		while used.has(nm): nm = "%s %d" % [t.name, n]; n += 1      # the save remembers trails by name, so no two may be the same
		used[nm] = true
		for p in c:
			pts.append([p.x, world.height(p.x, p.y), p.y]); _line_squares[_c64(p.x, p.y)] = true
			for cx in range(floori((p.x - 5.0) / 8.0), floori((p.x + 5.0) / 8.0) + 1): for cz in range(floori((p.y - 5.0) / 8.0), floori((p.y + 5.0) / 8.0) + 1): _lane.get_or_add(Vector2i(cx, cz), []).append([p.x, p.y, t.width * 0.5])
		for i in c.size() - 1:
			var a := c[i]; var e := c[i + 1]; var far := 4.0 * wide
			for x in range(maxi(int(minf(a.x, e.x) - far + HALF + 1.0), 0), mini(int(maxf(a.x, e.x) + far + HALF + 1.0), 2047) + 1):
				for z in range(maxi(int(minf(a.y, e.y) - far + HALF + 1.0), 0), mini(int(maxf(a.y, e.y) + far + HALF + 1.0), 2047) + 1):
					var at := Vector2(x + 0.5 - HALF - 1.0, z + 0.5 - HALF - 1.0); var v := int((1.0 - Geometry2D.get_closest_point_to_segment(at, a, e).distance_to(at) / far) * 255.0); var j := (z * 2048 + x) * st
					if v > b[j]: b[j] = v
		var steep := 0.0; var run := mini(6, pts.size() - 1)
		for i in pts.size() - run: steep = maxf(steep, absf(pts[i + run][1] - pts[i][1]) / (2.0 * run))
		var d := {"name": nm, "stars": int(t.stars), "kind": "loop", "to": [], "steep": roundi(rad_to_deg(atan(steep))), "mud": [], "pits": [], "pts": pts}; lines[k] = d
		if pts.size() > 12: more.append(d)      # shorter ones are only paint: there is no room for two signs
	side.swap_extra(_side_n, more); img = Image.create_from_data(2048, 2048, false, fmt, b); world.paths = img; _paths_tex.update(img)
## Circles where the trees and loose stones are taken away.
func set_bare(now: Array, others := their_bare) -> void:
	var was := bare + their_bare; var will := now + others
	for c in was + will:
		if was.has(c) and will.has(c): continue
		for x in range(floori((c[0] - c[2]) / 64.0), floori((c[0] + c[2]) / 64.0) + 1): for z in range(floori((c[1] - c[2]) / 64.0), floori((c[1] + c[2]) / 64.0) + 1): _due[Vector2i(x, z)] = true
	bare = now; their_bare = others
## Things of the map that are gone: ours, and those of others we look at. Gone in any pack is gone.
func set_gone(now: Dictionary, others := their_gone) -> void:
	if now == gone and others == their_gone: return
	gone = now; their_gone = others; own.apply(now if others.is_empty() else others.merged(now, true))
func is_bare(x: float, z: float) -> bool:
	for c in bare: if Vector2(c[0] - x, c[1] - z).length() < c[2]: return true
	for c in their_bare: if Vector2(c[0] - x, c[1] - z).length() < c[2]: return true
	return false
func drowned(x: float, z: float) -> bool: var k := Vector2i(int((x + HALF) / S), int((z + HALF) / S)); var y = water_at(k); return y != null and top(x, z) < y
func in_lane(x: float, z: float, room: float) -> bool:
	for p in _lane.get(Vector2i(floori(x / 8.0), floori(z / 8.0)), []): if Vector2(p[0] - x, p[1] - z).length() < p[2] + room: return true
	return false

# ---------- things
func place_of(o: Dictionary) -> Transform3D:
	var y := top(o.at[0], o.at[2]) + float(o.at[1]); var b := Basis(Quaternion(o.q[0], o.q[1], o.q[2], o.q[3]).normalized()); return Transform3D(b, Vector3(o.at[0], y, o.at[2]))
static func _r32(o: Dictionary) -> Vector2i: return Vector2i(floori(o.at[0] / 32.0), floori(o.at[2] / 32.0))
static func log_of(o: Dictionary) -> Dictionary:
	var L: float = o.s[1]; return {"radius": o.s[0], "length": L, "look": o.t, "moss": LogModel.looks.get(o.t, {}).get("moss", 0.4), "seed": int(o.seed), "stubs": int(L / 2.5), "taper": 0.88, "bend": 0.04 * L if L > 4.0 else 0.0, "ends": ["root", "broken"] if o.root else [["cut", "cut"], ["cut", "broken"], ["broken", "cut"]][int(o.seed) % 3]}.merged(o.get("x", {}), true)
## Add, change or (with null) take away one thing. finish() shows rocks and loose things.
func put(k: int, o) -> void:
	var all := things if k > 0 else their_things; var was = all.get(k)
	if o == null: all.erase(k)
	else: all[k] = o
	if was != null: _mine[_c64(was.at[0], was.at[2])].erase(k)
	if o != null: _mine.get_or_add(_c64(o.at[0], o.at[2]), {})[k] = true
	for d in [was, o]:
		if d == null: continue
		var wide := 14.0 if d.k == "log" else maxf(6.0, MapEditor.size_of(d)[0].length()) if d.k == "prop" else 6.0
		if not d.k in ["sign", "tree"]: for a in [-wide, wide]: for b in [-wide, wide]: _grass_due[_c64(d.at[0] + a * 0.5, d.at[2] + b * 0.5)] = true
		if d.k == "rock":
			var c := _r32(d); _rocks_due[c] = true
			if d == o: _rocks.get_or_add(c, {})[k] = true
			elif _rocks.has(c) and (o == null or _r32(o) != c or o.k != "rock"): _rocks[c].erase(k)
		elif d.k == "loose": _loose_due = true
		elif d.k in ["tree", "prop"]:
			var c := _r32(d); _still_due[c] = true
			if d.k == "tree": _trees_due = true
			if d == o: _still.get_or_add(c, {})[k] = true
			elif _still.has(c) and (o == null or _r32(o) != c or not o.k in ["tree", "prop"]): _still[c].erase(k)
	if was != null and _nodes.has(k):
		if o != null and was.k == o.k and was.get("t") == o.get("t") and was.get("s") == o.get("s") and was.get("root") == o.get("root") and was.get("seed") == o.get("seed") and was.get("text") == o.get("text") and was.get("planks") == o.get("planks") and was.get("x") == o.get("x"): _move(k, o); return
		_drop(k, was)
	if o != null: _make(k, o)
func _drop(k: int, was: Dictionary) -> void:
	var n = _nodes[k]; _nodes.erase(k)
	if was.k == "tire": obs.tires.remove(n); return
	if was.k == "log": obs._bare = obs._bare.filter(func(b): return b[0].get_parent() != n)
	n.free()
func _move(k: int, o: Dictionary) -> void:
	var at := place_of(o)
	if o.k == "tire": obs.tires.shift(_nodes[k], at)
	else: _nodes[k].transform = at
	if o.k == "log": obs.mark(at.origin, o.s[1] * 0.5 + 2.6)
func _make(k: int, o: Dictionary) -> void:
	var at := place_of(o)
	match o.k:
		"log":
			var d := log_of(o); var q := at.basis.get_rotation_quaternion(); d.pos = [at.origin.x, at.origin.y, at.origin.z]; d.rot = [q.x, q.y, q.z, q.w]; _nodes[k] = obs.add_fixed(d)
		"tire": _nodes[k] = obs.tires.add(o.t, at)
		"sign": var n := sign_of(o, main.signs); n.transform = at; add_child(n); _nodes[k] = n
	if k > 0 or not _nodes.has(k): return
	if o.k == "tire": _nodes[k].node.material_overlay = tint()
	else: paint_theirs(_nodes[k])
## One tree to look at. The map's own are as much taller or shorter, so a moved one looks the same.
static func _tree_size(o: Dictionary) -> Transform3D: var s: float = o.s[0]; return Transform3D(Basis.from_scale(Vector3(s, s * (0.9 + fmod(absf(o.at[2]), 0.3)), s)), Vector3.ZERO)
func tree(o: Dictionary) -> Node3D:
	var n := Node3D.new(); var kind := MapOwn.TREES.find(o.t); var size := _tree_size(o)
	for lod in 2: var i := MeshInstance3D.new(); i.mesh = world._tree_looks[kind][lod]; i.material_override = world.tree_mat; i.transform = size; i.visibility_range_begin = 0.0 if lod == 0 else 230.0; i.visibility_range_end = 230.0 if lod == 0 else 2600.0; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; n.add_child(i)
	return n
## All trees and buildings in a 32 m square: each kind is drawn in one go, like the map's own trees. Trees have the same shapes and the same trunk as those, but they may lean.
func _still_square(c: Vector2i) -> void:
	for n in _still_nodes.get(c, []): n.free()
	_still_nodes.erase(c)
	if _still.get(c, {}).is_empty(): _still.erase(c); return
	var org := Vector3(c.x * 32.0 + 16.0, 0, c.y * 32.0 + 16.0); var tf := {}; var was := get_child_count(); var b := StaticBody3D.new(); b.collision_layer = 1; b.position = org; add_child(b)
	for k in _still[c]:
		var o: Dictionary = _thing(k); var at := place_of(o); at.origin -= org; var s: float = o.s[0]; var g := [o.k, o.t, k < 0]
		if not tf.has(g): tf[g] = []
		if o.k == "tree": tf[g].append(at * _tree_size(o)); var cy := CylinderShape3D.new(); cy.radius = 0.24 * s; cy.height = 4.0; var cs := CollisionShape3D.new(); cs.shape = cy; cs.transform = at * Transform3D(Basis(), Vector3(0, 1.6, 0)); b.add_child(cs)
		else:
			at = at * Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO); tf[g].append(at)
			for q in MapProps.baked(o.t).solids: var cs := CollisionShape3D.new(); cs.shape = q[0]; cs.transform = at * q[1]; b.add_child(cs)
	for g in tf:
		var is_tree: bool = g[0] == "tree"; var looks: Array = world._tree_looks[MapOwn.TREES.find(g[1])] if is_tree else [MapProps.baked(g[1]).mesh]
		for lod in looks.size():
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = looks[lod]; mm.instance_count = tf[g].size()
			for q in tf[g].size(): mm.set_instance_transform(q, tf[g][q])
			var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = world.tree_mat if is_tree else null; n.material_overlay = tint() if g[2] else null; n.position = org; n.visibility_range_begin = 230.0 if lod == 1 else 0.0; n.visibility_range_end = MapProps.KINDS[g[1]].far if not is_tree else 230.0 if lod == 0 else 2600.0; n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if lod == 0 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if is_tree: n.set_meta("tree", true); n.visible = not no_trees
			add_child(n)
	_still_nodes[c] = get_children().slice(was)
## Trees of packs also go on the end of the map's list, as a kind that is not drawn there: so winches find them and objectives keep away from them.
var _trees_due := false
func _list_trees() -> void:
	_trees_due = false; var n0 := _trees0.size(); var T := world.trees
	for i in range(n0, T.size(), 5): var c := Vector2i(floori(T[i] / 128.0), floori(T[i + 2] / 128.0)); if world.tree_cells.has(c): world.tree_cells[c].erase(i)
	T.resize(n0)
	var ks := things.keys() + their_things.keys(); ks.sort()
	for k in ks:
		var o := _thing(k)
		if o.k != "tree": continue
		var c := Vector2i(floori(o.at[0] / 128.0), floori(o.at[2] / 128.0)); if not world.tree_cells.has(c): world.tree_cells[c] = []
		world.tree_cells[c].append(T.size()); T.append_array([o.at[0], place_of(o).origin.y, o.at[2], o.s[0], 9.0])
	world.trees = T
static func sign_of(o: Dictionary, signs: TrailSigns) -> Node3D: return PlankSign.build(o, signs) if o.has("planks") else sign_board(o.text)
## A wooden board on two posts, like the ones at the playgrounds.
static func sign_board(text: String) -> Node3D:
	var n := Node3D.new(); Boards.big(n, 0.95, 1.8, 2.3)
	for s in [1.0, -1.0]: var l := Label3D.new(); l.text = text; l.font_size = 72 if text.length() < 34 else 52; l.pixel_size = 0.0042; l.outline_size = 10; l.modulate = Color(1, 0.9, 0.68); l.width = 2.55 / l.pixel_size; l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.line_spacing = -12.0; l.position = Vector3(0, 1.8, 0.07 * s); l.rotation.y = 0.0 if s > 0 else PI; n.add_child(l)
	for x in n.get_children(): if x is GeometryInstance3D: x.visibility_range_end = 220.0
	return n
func _rock_square(c: Vector2i) -> void:
	for n in _rock_nodes.get(c, []): n.free()
	_rock_nodes.erase(c); var org := Vector3(c.x * 32.0 + 16.0, 0, c.y * 32.0 + 16.0); var tf := {}
	if _rocks.get(c, {}).is_empty(): _rocks.erase(c); return
	var b := obs._solid_body("rock", org); var was := get_child_count()
	for k in _rocks[c]:
		var o: Dictionary = _thing(k); var i: int = MapPacks.shapes()[o.t]; var at := place_of(o); var size := Transform3D(Basis.from_scale(Vector3(o.s[0], o.s[1], o.s[2])), Vector3.ZERO); obs.mark(at.origin, maxf(o.s[0], o.s[2]) * 1.2 + 2.6)
		at.origin -= org
		for s in RockModel.solids(RockModel.shape(i)): var cs := CollisionShape3D.new(); cs.shape = s; cs.transform = at * size; b.add_child(cs)
		var g := [i, k < 0]
		if not tf.has(g): tf[g] = []
		tf[g].append(at * size)
	add_child(b)
	for g in tf:
		var s := RockModel.shape(g[0])
		for far in [false, true]:
			var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = s.far if far else s.mesh; mm.instance_count = tf[g].size()
			for q in tf[g].size(): mm.set_instance_transform(q, tf[g][q])
			var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = RockModel.skin(s); n.material_overlay = tint() if g[1] else null; n.position = org; n.visibility_range_begin = 95.0 if far else 0.0; n.visibility_range_end = 480.0 if far else 95.0; add_child(n)
	_rock_nodes[c] = get_children().slice(was)
## Loose logs and tires go on the end of the map's own list, so obstacles.gd puts them back and tells friends about them like all others.
func _loose_square() -> void:
	_loose_due = false; _loose = things.keys().filter(func(k): return things[k].k == "loose"); _loose.sort(); _loose += their_things.keys().filter(func(k): return their_things[k].k == "loose"); var list: Array = obs.data.loose; var n0 := _loose0.size(); var had := list.size() - n0; list.resize(n0)
	for i in maxi(_loose.size(), had):
		var id := Obstacles.LOOSE + n0 + i; var l: DownedLog = obs.logs.get(id)
		if i >= _loose.size(): obs.drop(id); continue
		var o: Dictionary = _thing(_loose[i]); var at := place_of(o); var q := at.basis.get_rotation_quaternion(); list.append([o.t, at.origin.x, at.origin.y, at.origin.z, q.x, q.y, q.z, q.w])
		var is_log: bool = obs.types.logs.has(o.t); var type: String = o.t if is_log else DownedLog.TIRE + str(o.t); var home := at if is_log else Transform3D(at.basis * Basis(Vector3.UP, -PI * 0.5), at.origin)
		if l and l.type == type and l.has_meta("theirs") == (_loose[i] < 0):
			if l.home != home or l.global_position.distance_to(home.origin) > 0.01: l.home = home; l.rest(home)
			continue
		if l: obs.drop(id)
		l = obs._add(id, type, home)
		if _loose[i] < 0: l.set_meta("theirs", true); paint_theirs(l)

# ---------- everything that stands on changed ground
func finish() -> void:
	settle(); work(1e9)
	if _trees_due and not dragging: _list_trees()
## Show all changes to things. What stands on ground that moved is done a bit each frame.
func settle() -> void:
	if not _due.is_empty(): _refit()
	if not dragging:
		for c in _grass_due: _later(_refit_grass, c)
		_grass_due.clear()
	for c in _rocks_due: _rock_square(c)
	_rocks_due.clear()
	if _loose_due: _loose_square()
	for c in _still_due: _still_square(c)
	_still_due.clear()
	if _trees_due and not dragging: _list_trees()
func work(ms: float) -> void:
	var t := Time.get_ticks_usec()
	while _todo.size() > 0 and Time.get_ticks_usec() - t < ms * 1000.0: var c = _todo.pop_front(); _queued.erase(c[2]); c[0].call(c[1])
func busy() -> bool: return _todo.size() > 0
func _process(_dt: float) -> void:
	if not awake: return
	work(4.0)
	if _trees_due and not dragging and _todo.is_empty(): _list_trees()
var _queued := {}
func _later(f: Callable, c: Vector2i) -> void:
	var k := [f.get_method(), c]
	if not _queued.has(k): _queued[k] = true; _todo.append([f, c, k])
static func _c64(x: float, z: float) -> Vector2i: return Vector2i(floori(x / 64.0), floori(z / 64.0))
## Which things of the map stand in which 64 m square, so a brush stroke only looks at what is under it.
var _in := {}                   # square -> {trees, fixed, tires, loose, stand, pts: numbers in the lists of copies}
func _note(what: String, x: float, z: float, i: Variant) -> void: _in.get_or_add(_c64(x, z), {}).get_or_add(what, []).append(i)
func _index() -> void:
	_in.clear()
	for i in range(0, _trees0.size(), 5): _note("trees", _trees0[i], _trees0[i + 2], i)
	for i in _fixed0.size(): _note("fixed", _fixed0[i][0].position.x, _fixed0[i][0].position.z, i)
	for i in _tires0.size(): var p: Vector3 = _tires0[i][0].at.origin; _note("tires", p.x, p.z, i)
	for i in _loose0.size(): _note("loose", obs.data.loose[i][1], obs.data.loose[i][3], i)
	for i in _stand0.size(): _note("stand", _stand0[i][0].position.x, _stand0[i][0].position.z, i)
	for t in _pts0.size(): for i in _pts0[t][1].size(): var p: Array = _pts0[t][0].pts[i]; _note("pts", p[0], p[2], [t, i])
func _refit() -> void:
	var due := _due; _due = {}
	for c in due: _later(_refit_square, c)
	for c in due: if _line_squares.has(c): _later(_refit_lines, Vector2i.ZERO); break
func _refit_lines(_c: Vector2i) -> void: draw_trails()
## Everything in one square goes to where the ground is now.
func _refit_square(c: Vector2i) -> void:
	var here: Dictionary = _in.get(c, {}); var T := world.trees; var any := false
	for i in here.get("trees", []):
		var x := _trees0[i]; var z := _trees0[i + 2]; var y := _trees0[i + 1] + lift(x, z); var nx := GONE if in_lane(x, z, 0.35) or is_bare(x, z) or drowned(x, z) or own.hid.tree.has(i) else x
		if T[i] != nx or T[i + 1] != y: T[i] = nx; T[i + 1] = y; any = true
	if any: world.trees = T; _later(_tree_square, Vector2i(floori(c.x / 2.0), floori(c.y / 2.0)))
	_later(_refit_grass, c)
	if _rocks0.has(c):
		any = false; var was: Array = _rocks0[c]; var list: Array = obs.rock_cells[c]; var hid: Dictionary = own.hid.rocks.get(c, {})
		for i in list.size():
			var r: Array = list[i]; var x: float = was[i * 2]; var y: float = was[i * 2 + 1] + lift(x, r[3])
			if r.size() > 11 and (in_lane(x, r[3], r[8] * 0.6) or is_bare(x, r[3])): x = GONE      # only loose stones make way for a trail. What the map put there on purpose stays
			if hid.has(i): x = GONE
			if r[2] != y or r[1] > 5000.0 != (x > 5000.0): r[2] = y; r[1] = was[i * 2] if x < 5000.0 else GONE; any = true
		if any: _later(obs.rock_cell, c)
	for i in here.get("fixed", []): var f: Array = _fixed0[i]; f[0].position.y = f[1] + lift(f[0].position.x, f[0].position.z)
	for i in here.get("tires", []):
		var f: Array = _tires0[i]; var p: Vector3 = f[0].at.origin; var y: float = f[1] + lift(p.x, p.z)
		if y != p.y: obs.tires.shift(f[0], Transform3D(f[0].at.basis, Vector3(p.x, y, p.z)))
	for i in here.get("loose", []): var d: Array = obs.data.loose[i]; d[2] = _loose0[i] + lift(d[1], d[3])
	for l: DownedLog in obs.logs.values():
		var o := l.home.origin
		if _c64(o.x, o.z) != c or l.extra or l.id >= Obstacles.LOOSE + _loose0.size(): continue
		if not _homes.has(l): _homes[l] = o.y
		var y: float = _homes[l] + lift(o.x, o.z)
		if y != o.y: l.home.origin.y = y; l.rest(l.home)
	for i in here.get("stand", []): var f: Array = _stand0[i]; if is_instance_valid(f[0]): f[0].position.y = f[1] + lift(f[0].position.x, f[0].position.z)
	for q in here.get("pts", []): var e: Array = _pts0[q[0]]; var p: Array = e[0].pts[q[1]]; p[1] = e[1][q[1]] + lift(p[0], p[2])
	for n in obs.get_children():      # the bare soil of a playground is a sheet that lies on the ground
		if n is MeshInstance3D and n.material_override is ShaderMaterial and n.material_override.shader.resource_path.ends_with("bare.gdshader"):
			var m: Vector2 = n.material_override.get_shader_parameter("middle"); var r: float = n.material_override.get_shader_parameter("radius")
			if Rect2(Vector2(c) * 64.0, Vector2(64, 64)).grow(r + 3.0).has_point(m): n.free(); obs._soil(Vector3(m.x, 0, m.y), r)
	for k in _mine.get(c, {}):
		var o: Dictionary = _thing(k)
		if o.k == "rock": _later(_rock_square, _r32(o))
		elif o.k in ["tree", "prop"]: _later(_still_square, _r32(o)); _trees_due = true
		elif o.k == "loose": _later(_refit_loose, Vector2i.ZERO)
		else: _move(k, o)
## Grass follows the ground, and there is none on trails, in mud, in ponds and where a rock, a log or a tire covers the ground, however it is turned.
func _refit_grass(c: Vector2i) -> void:
	var G := world.grass; var any := false; var over := {}      # 2 m square -> what may cover the ground there
	for dx in [-1, 0, 1]: for dz in [-1, 0, 1]: for k in _mine.get(c + Vector2i(dx, dz), {}):
		var o := _thing(k)
		if o.k in ["sign", "loose", "tree"]: continue      # loose ones move: the grass stays under them
		var b: Array = MapEditor.size_of(o); var r: float = b[0].length(); var at := place_of(o); var e := [at.affine_inverse(), b[0], b[1], o.k == "rock"]
		for x in range(floori((at.origin.x - r) / 2.0), floori((at.origin.x + r) / 2.0) + 1): for z in range(floori((at.origin.z - r) / 2.0), floori((at.origin.z + r) / 2.0) + 1): over.get_or_add(Vector2i(x, z), []).append(e)
	for i in world.grass_cells.get(c, []):
		var x := _grass0[i]; var z := _grass0[i + 2]; var p := (roundi((z + HALF) / S)) * N + roundi((x + HALF) / S); var y := _grass0[i + 1] + lift(x, z); var nx := GONE if dm[p] > 15 or in_lane(x, z, -0.1) or drowned(x, z) or _covered(over.get(Vector2i(floori(x / 2.0), floori(z / 2.0)), []), x, z) else x
		if G[i] != nx or G[i + 1] != y: G[i] = nx; G[i + 1] = y; any = true
	if any: world.grass = G; _later(_grass_square, c)
func _covered(list: Array, x: float, z: float) -> bool:
	if list.is_empty(): return false
	var y := top(x, z)
	for up in [0.03, 0.25]:      # at its foot, and where its tip would stick through
		for e in list: var l: Vector3 = ((e[0] * Vector3(x, y + up, z)) - e[2]) / e[1]; if l.length() < 1.05 if e[3] else maxf(absf(l.x), maxf(absf(l.y), absf(l.z))) < 1.0: return true
	return false
func _refit_loose(_c: Vector2i) -> void: _loose_square()
## The editor can hide all trees to see the ground. They stay solid.
var no_trees := false
func hide_trees(yes: bool) -> void:
	no_trees = yes; for c in world.tree_nodes: _show_trees(c)
	for c in _still_nodes: for n in _still_nodes[c]: if n.has_meta("tree"): n.visible = not no_trees
func _show_trees(c: Vector2i) -> void: for n in world.tree_nodes.get(c, []): if n is MultiMeshInstance3D: n.visible = not no_trees
func _tree_square(c: Vector2i) -> void: world.tree_cell(c); if no_trees: _show_trees(c)
## Colours for how deep the mud is. Grass goes, trees turn thin and grey. Only numbers in materials change, so it is there at once.
func show_depth(yes: bool) -> void:
	if yes == mud.depth_view: return
	mud.depth_view = yes
	for m in world.mats + mud.mats: MudDepth.paint(m, yes)
	world.tree_mat.set_shader_parameter("ghost", float(yes)); river.murk.set_shader_parameter("depth_view", float(yes))
	for c in world.grass_nodes: _show_grass(c)
func _show_grass(c: Vector2i) -> void: for n in world.grass_nodes[c]: n.visible = not mud.depth_view
func _grass_square(c: Vector2i) -> void: world.grass_cell(c); if mud.depth_view: _show_grass(c)
## The pack as it is in the map now, ready to be written. `info` gives id, name, author and about.
func pack(info: Dictionary) -> Dictionary:
	var p := info.duplicate(); var ks := things.keys(); ks.sort(); p.things = ks.map(func(k): return things[k].duplicate(true)); ks = trails.keys(); ks.sort(); p.trails = ks.map(func(k): return trails[k].duplicate(true)); p.clear = bare.duplicate(true); ks = gone.keys(); ks.sort(); p.gone = ks.map(func(k): return gone[k].duplicate()); p.water = water.duplicate(); p.mud_kinds = mud_kinds.duplicate(); p.ground = {}; p.mud = {}
	for q in [[dq, p.ground], [dm, p.mud]]:
		var a: PackedInt32Array = q[0]; var bytes := a.to_byte_array(); var none := PackedByteArray(); none.resize(N * 4)
		for z in N:
			if bytes.slice(z * N * 4, (z + 1) * N * 4) == none: continue
			for x in N:
				if a[z * N + x] == 0: continue
				var k := Vector2i(x / 16, z / 16)
				if not q[1].has(k): var t := PackedInt32Array(); t.resize(256); q[1][k] = t
				q[1][k][(z % 16) * 16 + x % 16] = a[z * N + x]
	return p
