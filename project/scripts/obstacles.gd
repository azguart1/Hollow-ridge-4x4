class_name Obstacles
extends Node3D
## Rocks and downed logs: builds them from data/obstacles.json, tells trucks what they grip, moves loose logs, and keeps loose logs the same on every PC.
## Rocks and fixed logs never move, so they are never sent. Types and numbers are in data/obstacle_types.json; tools/obstacles.py places everything.
##
## For objectives:   log_across(trail, point, rng) -> id     put a loose log across a trail (rng may be null)
##                   log_clear(id) -> bool                   is it out of the way now?
##                   signal log_cleared(id)                  the moment that happens
##                   remove_log(id), log_at(id) -> Vector3, places (the rock playgrounds), gardens (rock gardens on the trails)

signal log_cleared(id: int)
const CELL := 8.0               # rocks are looked up in squares this big
const CLEAR := 2.3              # a log is out of the way when no part of it is closer than this to the middle of the trail
const RATE := 0.1               # seconds between messages about a moving log
const MOST_EXTRA := 8           # logs one player may add
const CABLE := 26.0             # how far a winch reaches for a log
const STRAP := 9.0              # and a strap
const PULL := 30000.0
var main
var types := {}
var data := {}
var places: Array = []          # {name, pos, about}
var gardens: Array = []         # {trail, from, to, stars}
var logs := {}                  # id -> DownedLog
var round_ := 0                 # which set of log places is out. The host picks it
var rope := {}                  # the winch or strap that is on a log: {log, at, len, reel, pull, start}
var _cells := {}
var _parts := {}
var _block := []; var _block_of := -1      # and those that lie on a trail
var _awake := []; var _awake_of := -1      # the loose logs that somebody is moving
var _near := []                 # loose logs close to one of our trucks
var _look := 0.0
var _tick := 0.0
var _audit := 0.0
var _next := 1
var _known := {}                # host: friends who were told where every log is
var _was_on := false
var _run := ""
var _trail := -1
var _skip := 0                  # a log that was just let go: the next hook picks something else
var _skip_until := 0
var _fx: ObstacleFx
var tires: SoftTires              # the squishy ones in the pits

# ---------- building
func read() -> void:
	name = "Obstacles"; process_mode = Node.PROCESS_MODE_PAUSABLE
	var t = JSON.parse_string(FileAccess.get_file_as_string("res://data/obstacle_types.json")); types = t if t is Dictionary else {"kinds": {}, "logs": {}, "looks": {}}
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/obstacles.json")); data = d if d is Dictionary else {}
	for k in ["rocks", "fixed", "spots", "places", "clear", "gardens"]: data.get_or_add(k, [])
	data.clear.append(VehicleYard.CLEAR)      # the builder's field, where the vehicle editor tests trucks
	places = data.places; gardens = data.gardens; LogModel.looks = types.looks
## Another map: a bare one has none of these, one to play on brings its own.
func forget(folder := "", half := World.HALF) -> void:
	if folder != "": data = BigPlay.obstacles(folder, types, half); places = data.places; gardens = data.gardens; return
	data = {"rocks": [], "fixed": [], "spots": [], "places": [], "clear": [], "gardens": [], "tires": [], "loose": []}; places = []; gardens = []
## Trees, grass and loose stones are left out where a playground is. `step` numbers make one of them.
func thin(a: PackedFloat32Array, step: int) -> PackedFloat32Array:
	if data.clear.is_empty(): return a
	var out := PackedFloat32Array(); var from := 0
	for i in range(0, a.size(), step):
		var gone := false
		for c in data.clear:
			if absf(a[i] - c[0]) < c[2] and absf(a[i + 2] - c[1]) < c[2] and Vector2(a[i] - c[0], a[i + 2] - c[1]).length() < c[2]: gone = true; break
		if gone: out.append_array(a.slice(from, i)); from = i + step
	out.append_array(a.slice(from)); return out
func build() -> void:
	RockModel.mat().set_shader_parameter("high", 0.0 if World.map_folder == "" else 9000.0)
	_rocks(); _fixed(); _signs(); tires = SoftTires.new(); tires.o = self; add_child(tires); tires.build()
	_fx = ObstacleFx.new(); _fx.o = self; add_child(_fx)
	scatter_logs(new_seed())
func _solid_body(kind: String, at := Vector3.ZERO) -> StaticBody3D:
	var b := StaticBody3D.new(); b.collision_layer = 1; b.set_meta("kind", kind); var pm := PhysicsMaterial.new(); pm.friction = types.kinds[kind].friction; b.physics_material_override = pm; b.position = at; return b      # add_child comes after its shapes: much quicker
## Remember that something is here, so trucks close by use the finer feelers.
func mark(p: Vector3, r: float) -> void:
	for x in range(floori((p.x - r) / CELL), floori((p.x + r) / CELL) + 1):
		for z in range(floori((p.z - r) / CELL), floori((p.z + r) / CELL) + 1): _cells[Vector2i(x, z)] = true
## The loose stones of worldgen.py: [x, y, z, size] each.
var _stones := []
func stones(a: PackedFloat32Array) -> void:
	a = thin(a, 4); var r := RandomNumberGenerator.new(); r.seed = 9
	for i in range(0, a.size(), 4):
		var q := Basis(Vector3.UP, a[i] * 3.0).get_rotation_quaternion(); var s := snappedf(a[i + 3], 0.05); _stones.append([r.randi() % 6, a[i], a[i + 1], a[i + 2], q.x, q.y, q.z, q.w, s, s, s, true])      # the last one says: a loose stone
func _rocks() -> void:
	var old := RockModel.all().size(); var cells := rock_cells
	for r in data.rocks + _stones:
		if int(r[0]) >= old and int(r[0]) >= RockModel.count(): continue
		var c := Vector2i(floori(r[1] / 64.0), floori(r[3] / 64.0))
		if not cells.has(c): cells[c] = []
		cells[c].append(r)
	_stones = []
	for c in cells: rock_cell(c)
var rock_cells := {}; var rock_nodes := {}      # 64 m square -> its rocks, and what is drawn there
## The rocks of one square. Map packs (editor/map_layer.gd) call it again when the ground under them moved. A rock that is gone lies far outside the map.
func rock_cell(c: Vector2i) -> void:
	var cells := rock_cells; var was := get_child_count()
	for n in rock_nodes.get(c, []): n.free(); was -= 1
	var org := Vector3(c.x * 64.0 + 32.0, 0, c.y * 64.0 + 32.0); var b := _solid_body("rock", org); var tf := {}
	for r in cells[c]:
		if r[1] > 5000.0: continue
		var k := int(r[0]); var size := Vector3(r[8], r[9], r[10]); var at := Transform3D(Basis(Quaternion(r[4], r[5], r[6], r[7]).normalized()), Vector3(r[1], r[2], r[3]) - org)
		for s in RockModel.solids(RockModel.shape(k)): World.solid(b, s, at * Transform3D(Basis.from_scale(size), Vector3.ZERO))
		mark(at.origin + org, maxf(size.x, size.z) * 1.2 + 2.6)
		if not tf.has(k): tf[k] = []
		tf[k].append(at * Transform3D(Basis.from_scale(size), Vector3.ZERO))
	add_child(b)
	for k in tf: var s := RockModel.shape(k); _draw_many(s.mesh, tf[k], org, RockModel.skin(s), 0.0, 95.0); _draw_many(s.far, tf[k], org, RockModel.skin(s), 95.0, 480.0)
	rock_nodes[c] = get_children().slice(was)
func _draw_many(mesh: Mesh, tf: Array, org: Vector3, m: Material, from: float, to: float) -> void:
	var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = mesh; mm.instance_count = tf.size()
	for i in tf.size(): mm.set_instance_transform(i, tf[i])
	var n := MultiMeshInstance3D.new(); n.multimesh = mm; n.material_override = m; n.position = org; n.visibility_range_begin = from; n.visibility_range_end = to; add_child(n)
## Logs that never move: across trails to climb over, and piles.
func _fixed() -> void:
	var list: Array = data.fixed; var made := []; made.resize(list.size())      # the sums on every core, the rest one by one
	if made.size() > 0: WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i): made[i] = LogModel.build(list[i], "pieces").pieces, made.size(), -1, true))
	for i in list.size(): fixed_nodes.append(add_fixed(list[i], made[i]))
var fixed_nodes := []           # for map packs: they move with the ground
## Their looks are made a little later, when the camera comes close enough to see them: all at once would slow the start.
var _bare := []
var _soon := []                 # those of them that are close enough, nearest first: [how far, what is in _bare]
var _soon_at := Vector3(1e9, 0, 0); var _soon_of := 0; var _soon_age := 0.0
func _dress(dt: float) -> void:
	var from: Vector3 = main.cam.global_position; _soon_age += dt
	if _soon_at.distance_to(from) > 12.0 or _soon_of != _bare.size() or _soon_age > 1.0:      # looking through all 1900 for every picture cost more than anything else in the game
		_soon = []; _soon_at = from; _soon_of = _bare.size(); _soon_age = 0.0
		for b in _bare:
			var d := (b[0] as Node3D).global_position.distance_to(from)
			if d < 455.0: _soon.append([d, b])
		_soon.sort_custom(func(a, b): return a[0] < b[0])
	for k in 41:      # close by up to 40 at once, further away one for each picture
		if _soon.is_empty() or not is_instance_valid(_soon[0][1][0]): return
		var d: float = _soon[0][1][0].global_position.distance_to(from)
		if d > 440.0: return
		_wear()
		if d > 90.0: return
func _wear() -> void: var b: Array = _soon.pop_front()[1]; b[0].mesh = LogModel.build(b[1], "mesh").mesh; _bare.erase(b); _soon_of = _bare.size()
func add_fixed(d: Dictionary, pieces: Array = LogModel.build(d, "pieces").pieces) -> StaticBody3D:
	var b := _solid_body("log"); b.transform = Transform3D(Basis(Quaternion(d.rot[0], d.rot[1], d.rot[2], d.rot[3]).normalized()), Vector3(d.pos[0], d.pos[1], d.pos[2]))
	for p in pieces: var s := ConvexPolygonShape3D.new(); s.points = p; World.solid(b, s)
	var i := MeshInstance3D.new(); _bare.append([i, d]); _soon_of = -1; i.material_override = LogModel.mat(d.get("look", "pine")); i.visibility_range_end = 420.0; b.add_child(i); add_child(b); mark(b.position, d.length * 0.5 + 2.6); return b
## A board at each playground.
func _signs() -> void:
	for p in places:
		_soil(Vector3(p.pos[0], 0, p.pos[2]), p.radius + 2.0)
		if not p.has("sign"): continue
		var n := Node3D.new(); n.position = Vector3(p.sign[0], main.world.height(p.sign[0], p.sign[1]), p.sign[1]); n.rotation.y = p.sign[2]; add_child(n)
		Boards.big(n, 0.8, 1.85, 2.3)
		for s in [1.0, -1.0]: var l := Label3D.new(); l.text = str(p.name).to_upper(); l.font_size = 72; l.pixel_size = 0.0042; l.outline_size = 10; l.modulate = Color(1, 0.9, 0.68); l.position = Vector3(0, 1.85, 0.07 * s); l.rotation.y = 0.0 if s > 0 else PI; n.add_child(l)
## Bare ground under a playground: a sheet that uses the same 2 m squares as the terrain, so it lies flat on it.
func _soil(c: Vector3, r: float) -> void:
	var w: World = main.world; var n := ceili(r * 2.4 / World.S); var x0 := floori((c.x + w.half) / World.S) - n / 2; var z0 := floori((c.z + w.half) / World.S) - n / 2; var v := PackedVector3Array(); var nr := PackedVector3Array(); var ix := PackedInt32Array()
	for z in n + 1:
		for x in n + 1:
			var px := (x0 + x) * World.S - w.half; var pz := (z0 + z) * World.S - w.half; v.append(Vector3(px, w.height(px, pz) + 0.035, pz)); nr.append(w.normal(px, pz))
			if x < n and z < n: var a := z * (n + 1) + x; ix.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var k := ShaderMaterial.new(); k.shader = load("res://shaders/bare.gdshader"); k.set_shader_parameter("dirt_t", load("res://tex/dirt.png")); k.set_shader_parameter("stone_t", load("res://tex/stone.png")); k.set_shader_parameter("middle", Vector2(c.x, c.z)); k.set_shader_parameter("radius", r)
	var i := MeshInstance3D.new(); i.mesh = m; i.material_override = k; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.visibility_range_end = 400.0; add_child(i)
## The mesh and solid shapes of a loose log. Three looks of each type, built once.
func log_parts(type: String, look: int) -> Dictionary:
	var key := "%s %d" % [type, look]
	if not _parts.has(key):
		var s: Dictionary = types.logs[type]; var d := {"radius": s.radius, "length": s.length, "look": s.looks, "moss": types.looks[s.looks].moss, "stubs": s.stubs, "seed": key.hash(), "taper": 0.9, "ends": [["cut", "broken"], ["broken", "cut"], ["cut", "cut"]][look]}
		var made := LogModel.build(d); var shapes := []
		for p in made.pieces: var c := ConvexPolygonShape3D.new(); c.points = p; shapes.append(c)
		_parts[key] = {"mesh": made.mesh, "shapes": shapes}
	return _parts[key]

# ---------- what trucks ask
## Is this truck close to a rock or log, so its wheels need the finer feelers?
func rough(t: Truck) -> bool:
	var p := t.global_position
	if _cells.has(Vector2i(floori(p.x / CELL), floori(p.z / CELL))): return true
	for l: DownedLog in _near:
		if l.global_position.distance_squared_to(p) < 64.0: return true
	return false
## [grip, drag] on a rock or log. A spinning tire holds less than one that turns slowly.
func grip(w: Truck.Wheel, wet: bool, low := false, tires := 0) -> Array: return grip_on(w.kind, w, wet, low, tires)
func grip_on(kind: String, w: Truck.Wheel, wet: bool, low := false, tires := 0) -> Array:
	var k: Dictionary = types.kinds.get(kind, {})
	if k.is_empty(): return [1.05, 0.0]
	wet = wet or w.soft != null and main.world.mud.thick(w.hit.x, w.hit.z) > 0.15
	var g := lerpf(k.grip, k.slide, clampf((w.slip - 1.0) / 3.0, 0.0, 1.0)); if low: g = (k.grip + k.get("low", 0.0) * tires) * lerpf(1.0, 0.95, clampf((w.slip - 1.0) / 3.0, 0.0, 1.0))      # low range, aired down and slow: the tread wraps around the stone. Better tires do it more
	return [minf(g, k.wet * (1.15 if low else 1.0)) if wet else g, 0.01]

# ---------- loose logs: where they lie
## Tests get the same logs every time, or the set named with --seed=N.
func new_seed() -> int:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="): return int(a.get_slice("=", 1))
	return randi() % 100000 if OS.get_cmdline_user_args().is_empty() else round_ + 1
func me() -> int: return main.net.me() if main.net else 1
func boss() -> bool: return main.net == null or not main.net.on or main.net.hosting
func _all_trucks() -> Array: return ([main.truck, main.net.haul.parked] + main.net.ghosts.values()).filter(func(t): return t != null) if main.net else [main.truck]
func _add(id: int, type: String, at: Transform3D) -> DownedLog:
	var l := DownedLog.make(self, type, id); add_child(l); l.home = at; l.rest(at); logs[id] = l; return l
## A fresh set: the same number always gives the same logs. `keep_near` leaves alone what a truck is standing next to.
func scatter_logs(seed_: int, keep_near := false) -> void:
	round_ = seed_; var r := RandomNumberGenerator.new(); r.seed = seed_ * 7919 + 13; var spots: Array = data.spots; var trucks := _all_trucks() if keep_near else []
	for i in spots.size():
		var s: Dictionary = spots[i]; var id := i + 1; var there := r.randf() < float(s.get("chance", 0.6)); var type: String = s.types[r.randi() % s.types.size()]; var spin := r.randf_range(-1, 1) * float(s.get("spin", 0.25)); var slide := r.randf_range(-1, 1) * float(s.get("slide", 1.0))
		var l: DownedLog = logs.get(id)
		if l and trucks.any(func(t): return t.global_position.distance_to(l.global_position) < 14.0): continue
		var p := Vector3(s.pos[0], 0, s.pos[1]) + Vector3(sin(s.yaw), 0, cos(s.yaw)) * slide
		if there and trucks.any(func(t): return Vector2(t.global_position.x - p.x, t.global_position.z - p.z).length() < 14.0): there = false
		if l: drop(id)
		if there and types.logs.has(type): l = _add(id, type, lying(type, p, s.yaw + spin)); l.trail = int(s.get("trail", -1)); l.clear = l.trail < 0 or _is_clear(l)
	# the loose tires of the pits go back to where they were
	var pile: Array = data.get("loose", [])
	for i in pile.size():
		var d: Array = pile[i]; var id := LOOSE + i; var l: DownedLog = logs.get(id)
		if l and trucks.any(func(t): return t.global_position.distance_to(l.global_position) < 14.0): continue
		if l: drop(id)
		if types.logs.has(str(d[0])): _add(id, str(d[0]), Transform3D(Basis(Quaternion(d[4], d[5], d[6], d[7]).normalized()), Vector3(d[1], d[2], d[3])))      # map packs have loose logs too
		elif DownedLog.known(self, DownedLog.TIRE + str(d[0])): _add(id, DownedLog.TIRE + str(d[0]), Transform3D(Basis(Quaternion(d[4], d[5], d[6], d[7]).normalized()) * Basis(Vector3.UP, -PI * 0.5), Vector3(d[1], d[2], d[3])))
const LOOSE := 1001             # the first number of the loose tires
func drop(id: int) -> void:
	var l: DownedLog = logs.get(id)
	if l == null: return
	if rope.get("log") == l: let_go()
	DownedLog.changes += 1; _near.erase(l); logs.erase(id); l.queue_free(); l.collision_layer = 0; l.name = "gone"
## How a log lies on the ground here: both ends down, on top of any rocks.
func lying(type: String, p: Vector3, yaw: float) -> Transform3D:
	var half: float = types.logs[type].length * 0.5; var r: float = types.logs[type].radius; var d := Vector3(sin(yaw), 0, cos(yaw)); var best := []; var hs := []
	for k in 9: var q := p + d * half * (k / 4.0 - 1.0); hs.append(main.world.height(q.x, q.z))
	for a in 9:      # the line through two points of the ground that no other point pokes out of, taken where the middle rests between them
		for b in range(a + 1, 9):
			if a > 4 or b < 4: continue
			var m: float = (hs[b] - hs[a]) / (b - a); var y0: float = hs[a] - m * a; var over := 0.0
			for k in 9: over = maxf(over, hs[k] - y0 - m * k)
			if best.is_empty() or over < best[0]: best = [over, y0, y0 + m * 8]
	var up: float = best[0] + r * 0.93; var a := Vector3(p.x, best[1] + up, p.z) - d * half; var b := Vector3(p.x, best[2] + up, p.z) + d * half; var z := (b - a).normalized(); var x := Vector3.UP.cross(z).normalized()
	return Transform3D(Basis(x, z.cross(x), z) * Basis(Vector3.BACK, float(int(absf(p.x * 13.0)) % 10) * TAU / 10.0), (a + b) * 0.5)
func log_at(id: int) -> Vector3: return logs[id].global_position if logs.has(id) else Vector3.ZERO

# ---------- for objectives
## Put a loose log across a trail and return its number, or -1. Friends get it too. Up to MOST_EXTRA for each player.
func log_across(trail: int, point: int, rng: RandomNumberGenerator = null, type := "") -> int:
	if trail < 0 or trail >= main.world.data.trails.size() or logs.values().filter(func(l): return l.extra and l.by == me()).size() >= MOST_EXTRA: return -1
	var p: Vector3 = main.pt(trail, point); var d: Vector3 = main.pt(trail, point + 1) - main.pt(trail, point - 1); var kinds: Array = types.logs.keys()
	if not types.logs.has(type): type = kinds[rng.randi() % kinds.size() if rng else 1 % kinds.size()]
	var id := (me() & 0xffff) << 12 | (_next & 0xfff); _next += 1
	while logs.has(id): id += 1
	var at := lying(type, p, atan2(d.z, -d.x) + (rng.randf_range(-0.2, 0.2) if rng else 0.0)); at.origin.y += 0.02; var l := _add(id, type, at); l.extra = true; l.by = me(); l.trail = trail; l.clear = _is_clear(l)
	if main.net.on: _new.rpc(id, type, trail, PackedFloat32Array(l.pose()))
	return id
func log_clear(id: int) -> bool: return not logs.has(id) or _is_clear(logs[id])
func remove_log(id: int) -> void:
	if not logs.has(id) or not logs[id].extra: return
	drop(id)
	if main.net.on: _gone.rpc(id)
func _is_clear(l: DownedLog) -> bool:
	if l.trail < 0: return true
	var pts: Array = main.world.data.trails[l.trail].pts; var e := l.ends(); var a := Vector2(e[0].x, e[0].z); var b := Vector2(e[1].x, e[1].z); var c := (a + b) * 0.5
	for i in pts.size() - 1:
		if absf(pts[i][0] - c.x) > 12.0 or absf(pts[i][2] - c.y) > 12.0: continue
		var s := Geometry2D.get_closest_points_between_segments(a, b, Vector2(pts[i][0], pts[i][2]), Vector2(pts[i + 1][0], pts[i + 1][2]))
		if s[0].distance_to(s[1]) < CLEAR: return false
	return true

# ---------- every step
func _physics_process(dt: float) -> void:
	_sessions(dt); _look -= dt
	if _look <= 0.0:
		_look = 0.2; _near.clear(); var all := _all_trucks()
		for l: DownedLog in logs.values():
			for t in all:
				if l.global_position.distance_squared_to(t.global_position) < 400.0: _near.append(l); break
	for t: Truck in [main.truck, main.net.haul.parked]:
		if t and not t.freeze: _touches(t)
	if not rope.is_empty() and not main.truck.winch_on: let_go()
	var moving := []
	if _awake_of != DownedLog.changes: _awake_of = DownedLog.changes; _awake = logs.values().filter(func(l): return l.ours or l.owner_id != 0)
	for l: DownedLog in _awake:
		if l.ours: _settle(l, dt); moving.append(l)
		elif l.owner_id != 0: _slide(l, dt)
	_tick += dt
	if _tick >= RATE:
		_tick = 0.0; moving = moving.filter(func(l): return l.ours)
		if main.net.on and moving.size() > 0: _send(moving)
## Wheels on a log, or a bumper about to meet one, set it free.
func _touches(t: Truck) -> void:
	var v := t.linear_velocity.length()
	for w in t.wheels:
		if is_instance_valid(w.on) and w.on is DownedLog and w.grounded and w.load > 200.0:
			w.on.away = 0.0
			if not w.on.ours and (v > 0.12 or absf(w.spin * t.radius) > 0.3): _claim_it(w.on)
	if v < 0.25: return
	for l: DownedLog in _near:
		if l.ours and l.away < 0.2: continue
		for s in [l.nearest(t.global_position), l.nearest(t.global_transform * Vector3(0, 0, -2.2)), l.nearest(t.global_transform * Vector3(0, 0, 2.2))]:
			var p: Vector3 = t.global_transform.affine_inverse() * s; var room := l.radius + 0.12 + v * 0.05
			for b in Crew.boxes(t):
				var o: Vector3 = (p - b[0]).abs() - b[1]
				if maxf(o.x, maxf(o.y, o.z)) < room: l.away = 0.0; if not l.ours: _claim_it(l)
## Our logs: heavy air so they never fly, floating in water, and lying still again when nothing moves them.
func _settle(l: DownedLog, dt: float) -> void:
	l.away += dt; var v := l.linear_velocity.length(); var spin := l.angular_velocity.length()
	l.linear_damp = 0.3 if l.away < 1.0 else 1.5; l.angular_damp = 2.5 if l.away < 1.0 else 6.0
	if v > 9.0: l.linear_velocity *= 9.0 / v
	if spin > 14.0: l.angular_velocity *= 14.0 / spin
	if v > 0.3 or l.away > 4.0:
		for e in l.ends():
			var deep := clampf(main.world.water_depth(e) / l.radius + 0.5, 0.0, 1.0) if main.world.water_depth(e) > 0.0 else 0.0
			if deep > 0.0: l.apply_force(Vector3.UP * l.mass * 9.81 * 0.8 * deep - l.speed_at(e) * l.mass * 0.7, e - l.global_position)
	if v < 0.05 and spin < 0.09 and rope.get("log") != l: l.still += dt
	else: l.still = 0.0
	if l.global_position.y < -30.0: l.rest(l.home); _say_rest(l); return
	if l.still > DownedLog.CALM or l.away > 12.0 and v < 0.4: l.serial += 1; l.rest(l.global_transform.orthonormalized()); _say_rest(l)
func _process(dt: float) -> void:
	if not _bare.is_empty(): _dress(dt)
	if _block_of != DownedLog.changes: _block_of = DownedLog.changes; _block = logs.values().filter(func(l): return l.trail >= 0)
	for l: DownedLog in _block:
		if l.trail < 0 or not (l in _near or l.ours or l.owner_id != 0 or l.clear_for > 0.0 and not l.clear): continue
		if not _is_clear(l): l.clear = false; l.clear_for = 0.0
		elif not l.clear:      # half a second, so a log that swings past does not count
			l.clear_for += dt
			if l.clear_for > 0.5: l.clear = true; log_cleared.emit(l.id)

# ---------- winch and strap
func roped() -> bool: return not rope.is_empty()
func strapped() -> bool: return roped() and not rope.reel
## Hook the log we are pointing at with the winch, or one right next to us with a strap. True if one was hooked.
func hook(t: Truck) -> bool:
	var has := t.level("winch") > 0; var best: DownedLog = null; var score := 1e9; var with_winch := false; var from := t.global_transform * (t.spec.cable as Vector3); var fwd := -t.global_basis.z
	for l: DownedLog in logs.values():
		if l.id == _skip and Time.get_ticks_msec() < _skip_until or l.owner_id != 0 and not l.ours: continue
		var p := l.nearest(from); var d := p - from; var n := d.length()
		if n > CABLE + 4.0: continue
		var ahead := d.normalized().dot(fwd); var reach := n
		for h in [t.spec.hitch.front, t.spec.hitch.rear]: reach = minf(reach, l.nearest(t.global_transform * h).distance_to(t.global_transform * h))
		var can := has and n < CABLE and (ahead > 0.86 or ahead > 0.6 and n < 6.0)
		if not can and reach > STRAP: continue
		var s := n + (1.0 - ahead) * 25.0 if can else 40.0 + reach
		if s < score: score = s; best = l; with_winch = can
	if best == null: return false
	var spots: Array = [t.spec.cable] if with_winch else [t.spec.hitch.front, t.spec.hitch.rear]; var far := 1e9; var at := Vector3.ZERO
	for s: Vector3 in spots:
		for z in [-1.0, 1.0]:
			var a := Vector3(0, 0, z * (best.half - 0.35)); var n := (t.global_transform * s).distance_to(best.global_transform * a)
			if n < far: far = n; at = a; t.hook_from = s
	rope = {"log": best, "at": at, "len": far + (0.05 if with_winch else 0.5), "reel": with_winch, "pull": 0.0, "start": best.global_position}
	t.hook = 0; t.winch_on = true; t.roped = true; t.winch_point = best.global_transform * at; return true
func let_go() -> void:
	if rope.is_empty(): return
	if is_instance_valid(rope.log) and rope.log.global_position.distance_to(rope.start) < 0.7: _skip = rope.log.id; _skip_until = Time.get_ticks_msec() + 6000
	rope = {}; main.truck.roped = false; main.truck.winch_on = false
func rope_line() -> String:
	if rope.is_empty(): return ""
	var off: String = main.say("X", "B")
	var it: String = "tire" if rope.log.spec.has("tire") else "log"; return ("Winch on a %s. " % it + "Hold %s to reel it in, or drive to drag it. %s to let go" % [main.say("F", "X"), off]) if rope.reel else ("Strap on a %s. " % it + "Drive to drag it, %s to let go" % off)
## Called by our truck each step instead of its own winch, while the rope is on a log.
func pull(t: Truck, dt: float) -> void:
	if rope.is_empty() or t != main.truck or not is_instance_valid(rope.log): t.roped = false; t.winch_on = false; return      # we changed trucks, or the log is gone
	var l: DownedLog = rope.log; var a := t.global_transform * t.hook_from; var b: Vector3 = l.global_transform * rope.at; var d := b - a; var n := d.length(); var u := d / maxf(n, 0.01); t.winch_point = b
	if n > rope.len + 6.0 or n > 40.0: let_go(); main.hud.toast("The rope came off", ""); return
	if rope.reel and t.winching and n > 2.2: rope.len = maxf(minf(rope.len, n + 0.1) - 1.25 * dt, 2.0)
	if n - rope.len > 1.1: rope.len = n - 1.1      # slips rather than snaps
	var stretch: float = n - rope.len; var want := 0.0
	if stretch > 0.0:
		if not l.ours: _claim_it(l)
		if not l.ours: return      # a friend has it
		var m := t.mass * l.mass / (t.mass + l.mass); want = clampf(m * (34.0 * stretch + 7.0 * (l.speed_at(b) - Crew.speed_at(t, a)).dot(u)) + l.mass * 9.81 * 1.6 * minf(stretch, 0.8), 0.0, PULL)
	rope.pull = lerpf(rope.pull, want, 1.0 - exp(-dt * 22.0))
	if rope.pull < 1.0 or not l.ours: return
	l.away = 0.0; t.apply_force(u * rope.pull, a - t.global_position); l.apply_force((-u + Vector3.UP * 0.25) * rope.pull, b - l.global_position)      # the bit of lift keeps its nose from digging in

# ---------- playing together
## Take over a log so our PC moves it. Whoever claims last wins; at the same moment, the lowest player number does.
func _claim_it(l: DownedLog) -> void:
	if l.ours: return
	if l.owner_id != 0:      # a friend is moving it: only take over when they have left it
		var g: Truck = main.net.ghosts.get(l.owner_id)
		if g and (g.global_position.distance_to(l.global_position) < 8.0 or g.winch_on and g.hook == 0): return
	l.serial += 1; l.wake(me())
	if main.net.on: _claim.rpc(l.id, l.serial)
func _is_near(who: int, p: Vector3, far: float) -> bool:
	var g: Truck = main.net.ghosts.get(who); return g != null and (not g.visible or g.global_position.distance_to(p) < far)
@rpc("any_peer", "call_remote", "reliable")
func _claim(id: int, serial: int) -> void:
	var who := multiplayer.get_remote_sender_id(); var l: DownedLog = logs.get(id)
	if not main.net.on or l == null or not main.net.players.has(who) or not _is_near(who, l.global_position, 70.0) and who != 1: return
	if serial < l.serial or serial > l.serial + 1000 or serial == l.serial and l.owner_id != 0 and l.owner_id < who: return
	l.serial = serial
	if rope.get("log") == l: let_go(); main.hud.toast("%s has that log" % main.net.who(who), "")
	l.follow(who)
## Where a log is now: [place 3, turned 4]. Checked, because it came from another PC.
static func good_pose(f: PackedFloat32Array, i := 0, half := World.HALF) -> bool:
	for k in 7:
		if not is_finite(f[i + k]): return false
	return absf(f[i]) < half and absf(f[i + 2]) < half and f[i + 1] > -60.0 and f[i + 1] < 900.0 and absf(Quaternion(f[i + 3], f[i + 4], f[i + 5], f[i + 6]).length() - 1.0) < 0.1
static func to_pose(f: PackedFloat32Array, i := 0) -> Transform3D: return Transform3D(Basis(Quaternion(f[i + 3], f[i + 4], f[i + 5], f[i + 6]).normalized()), Vector3(f[i], f[i + 1], f[i + 2]))
func _say_rest(l: DownedLog) -> void:
	if main.net.on: _rest.rpc(l.id, l.serial, PackedFloat32Array(l.pose()))
@rpc("any_peer", "call_remote", "reliable")
func _rest(id: int, serial: int, f: PackedFloat32Array) -> void:
	var who := multiplayer.get_remote_sender_id(); var l: DownedLog = logs.get(id)
	if not main.net.on or l == null or f.size() != 7 or not good_pose(f, 0, main.world.half) or serial < l.serial or serial > l.serial + 1000: return
	if who != l.owner_id and who != 1 or l.ours and serial == l.serial: return
	l.serial = serial; l.rest(to_pose(f))
func _send(list: Array) -> void:
	var f := PackedFloat32Array(); var ids := PackedInt32Array()
	for l: DownedLog in list.slice(0, 8):
		ids.append(l.id); f.append_array(l.pose()); var v := l.linear_velocity; var a := l.angular_velocity; f.append_array([v.x, v.y, v.z, a.x, a.y, a.z])
	_move.rpc(Time.get_ticks_msec(), ids, f)
@rpc("any_peer", "call_remote", "unreliable", 1)
func _move(ms: int, ids: PackedInt32Array, f: PackedFloat32Array) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not main.net.on or ids.is_empty() or ids.size() > 8 or f.size() != ids.size() * 13: return
	for i in ids.size():
		var l: DownedLog = logs.get(ids[i]); var j := i * 13
		if l == null or l.owner_id != who or l.ours or not good_pose(f, j, main.world.half) or l.feed.get("ms", -1) >= ms: continue
		var v := Vector3(f[j + 7], f[j + 8], f[j + 9]); var a := Vector3(f[j + 10], f[j + 11], f[j + 12])
		if v.is_finite() and a.is_finite(): l.feed = {"ms": ms, "at": to_pose(f, j), "vel": v.limit_length(12.0), "turn": a.limit_length(16.0)}
## A log that a friend moves: drawn where it should be right now, like friends' trucks in net.gd.
func _slide(l: DownedLog, dt: float) -> void:
	var who := l.owner_id
	if not main.net.on or not main.net.players.has(who):      # they left: the host lets it come to rest
		if boss(): l.serial += 1; l.wake(me()); if main.net.on: _claim.rpc(l.id, l.serial)
		return
	if l.feed.is_empty() or not main.net.lag.has(who): return
	var age := clampf((Time.get_ticks_usec() / 1000.0 - main.net.lag[who] - l.feed.ms + main.net.trip.get(who, 40.0)) / 1000.0, 0.0, 0.3); var v: Vector3 = l.feed.vel; var a: Vector3 = l.feed.turn; var pos: Vector3 = l.feed.at.origin + v * age; var rot: Quaternion = l.feed.at.basis.get_rotation_quaternion(); var now := l.global_basis.get_rotation_quaternion()
	if a.length() > 0.01: rot = Quaternion(a.normalized(), a.length() * age) * rot; now = Quaternion(a.normalized(), a.length() * dt) * now
	var here := l.global_position + v * dt; var k := 1.0 - exp(-dt * 11.0)
	if here.distance_to(pos) > 3.0: k = 1.0
	l.global_transform = Transform3D(Basis(now.slerp(rot, k).normalized()), here.lerp(pos, k)); l.told = v; l.turn = a
## Every log at once: for friends who just joined, and for a fresh set.
func _layout() -> Array:
	var out := []
	for l: DownedLog in logs.values():
		if l.id >= LOOSE and l.id < LOOSE + data.get("loose", []).size() and l.owner_id == 0 and l.global_position.distance_to(l.home.origin) < 0.02: continue      # a loose tire that never moved: they have it already
		out.append([l.id, l.type, l.trail, l.serial, l.owner_id, l.by if l.extra else 0, PackedFloat32Array(l.pose())])
	return out
@rpc("authority", "call_remote", "reliable")
func _all(seed_: int, list: Array) -> void:
	if not main.net.on or list.size() > 400: return
	round_ = seed_; var good := {}
	for x in list:
		if not (x is Array) or x.size() != 7 or not (x[0] is int and x[1] is String and x[2] is int and x[3] is int and x[4] is int and x[5] is int and x[6] is PackedFloat32Array): return
		if not DownedLog.known(self, x[1]) or x[6].size() != 7 or not good_pose(x[6], 0, main.world.half) or x[2] < -1 or x[2] >= main.world.data.trails.size(): return
		good[x[0]] = x
	scatter_logs(seed_)
	for id in logs.keys(): if id < LOOSE or good.has(id): drop(id)
	for id in good:
		var x: Array = good[id]; var l := _add(id, x[1], to_pose(x[6])); l.trail = x[2]; l.serial = x[3]; l.extra = x[5] != 0; l.by = x[5]; l.clear = _is_clear(l)
		if x[4] != 0 and x[4] != me(): l.follow(x[4])
	main.net.report.reach("logs", ": %d" % logs.size())
@rpc("any_peer", "call_remote", "reliable")
func _new(id: int, type: String, trail: int, f: PackedFloat32Array) -> void:
	var who := multiplayer.get_remote_sender_id()
	if not main.net.on or not main.net.players.has(who) or logs.has(id) or not DownedLog.known(self, type) or f.size() != 7 or not good_pose(f, 0, main.world.half) or trail < 0 or trail >= main.world.data.trails.size() or id >> 12 != who & 0xffff: return
	if logs.values().filter(func(l): return l.extra and l.by == who).size() >= MOST_EXTRA: return
	var l := _add(id, type, to_pose(f)); l.extra = true; l.by = who; l.trail = trail; l.clear = _is_clear(l)
@rpc("any_peer", "call_remote", "reliable")
func _gone(id: int) -> void:
	var l: DownedLog = logs.get(id); var who := multiplayer.get_remote_sender_id()
	if l and l.extra and (l.by == who or who == 1): drop(id)
## New sets, friends joining and leaving. The host decides; on our own, we are the host.
func _sessions(dt: float) -> void:
	var net: Net = main.net
	if net.on != _was_on:
		_was_on = net.on; _known.clear(); _run = ""
		for l: DownedLog in logs.values():
			if not l.ours and l.owner_id != 0 and not net.on: l.rest(l.global_transform)
			elif l.ours and net.on and not net.hosting: l.rest(l.global_transform)
		if net.on and net.hosting: fresh_set()
	if not net.on:
		if main.trail >= 0 and _trail < 0: scatter_logs(new_seed(), true)      # each run finds other logs
		_trail = main.trail; return
	_trail = main.trail
	if not net.hosting: return
	if net.run.state == "gather" and _run != "gather": fresh_set()
	_run = net.run.state
	for id in net.ghosts:
		if not _known.has(id): _known[id] = true; _all.rpc_id(id, round_, _layout())
	for id in _known.keys():
		if not net.players.has(id): _known.erase(id)
	_audit += dt      # say again where one log lies, in turn, so a mix up never lasts
	if _audit > 1.0 and logs.size() > 0 and _known.size() > 0:
		_audit = 0.0; var ids := logs.keys(); var l: DownedLog = logs[ids[(Time.get_ticks_msec() / 1000) % ids.size()]]
		if l.owner_id == 0: _say_rest(l)
func fresh_set() -> void:
	scatter_logs(new_seed(), true)
	if main.net.on and _known.size() > 0: _all.rpc(round_, _layout())
