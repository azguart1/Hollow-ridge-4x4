class_name Ground
extends RefCounted
## Knows where a truck can stand and drive: a 4 m grid over the map, worked out once in the background at start.
## Objectives ask it for places. The last word on a place is always the real physics, so anything other code puts in the world counts too.

const CELL := 4.0
const N := 512                  # cells along one side
const HALF := N * CELL * 0.5
const STEEP := 0.5              # rise over run a plain truck manages without a trail
const EDGE := 955.0
var world: World
var ready := false
var slope := PackedFloat32Array()
var open := PackedByteArray()   # 0 no, 1 a truck fits, 2 and it can be driven to from camp
var trail := PackedFloat32Array()      # rough metres to the nearest trail
var _task := -1
var _wet := {}
var _ground_rid := RID()
var _star: AStarGrid2D

func start(w: World) -> void:
	world = w
	for b in w.get_children():      # the terrain itself, so checks for obstacles can leave it out
		if b is StaticBody3D and b.get_child_count() > 0 and b.get_child(0) is CollisionShape3D and b.get_child(0).shape is HeightMapShape3D: _ground_rid = b.get_rid()
	for c in w.data.creek:      # water is asked here and not in the background: it may only be asked from one place at a time
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				var i := cell(c[0] + dx * CELL, c[2] + dz * CELL); var m := middle(i)
				if not _wet.has(i) and w.water_depth(on(m.x, m.y)) > 0.35: _wet[i] = true
	_task = WorkerThreadPool.add_task(_build)
func finish() -> void:      # wait for the background work; safe to call twice
	if _task >= 0: WorkerThreadPool.wait_for_task_completion(_task); _task = -1
## Stop halfway: a map pack (editor/map_layer.gd) is about to change the ground, and will start it again.
var _stop := false
func cancel() -> void: _stop = true; finish(); _stop = false; ready = false; _wet.clear()
func check() -> bool:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task): finish()
	return ready
static func cell(x: float, z: float) -> int: return clampi(floori((z + HALF) / CELL), 0, N - 1) * N + clampi(floori((x + HALF) / CELL), 0, N - 1)
static func middle(c: int) -> Vector2: return Vector2((c % N + 0.5) * CELL - HALF, (c / N + 0.5) * CELL - HALF)

func _build() -> void:
	var t := N * N; slope.resize(t); open.resize(t); trail.resize(t); trail.fill(9999.0)
	for i in t:
		if _stop: return
		var m := middle(i); var a := world.height(m.x - 2, m.y); var b := world.height(m.x + 2, m.y); var c := world.height(m.x, m.y - 2); var d := world.height(m.x, m.y + 2)
		var s := sqrt((a - b) * (a - b) + (c - d) * (c - d)) * 0.25; slope[i] = s
		var y := (a + b + c + d) * 0.25
		var dry := true
		if y < world.water + 0.4: dry = world.water - y < 0.35
		if _wet.has(i): dry = false
		open[i] = 1 if s < STEEP and dry and absf(m.x) < EDGE + 30 and absf(m.y) < EDGE + 30 else 0
	for k in range(0, world.trees.size(), 5): _block(world.trees[k], world.trees[k + 2], 1.7)
	var r := FileAccess.get_file_as_bytes("res://data/rocks.bin").to_float32_array()
	for k in range(0, r.size(), 4):
		if r[k + 3] > 0.6: _block(r[k], r[k + 2], r[k + 3] + 1.2)
	for l in world.data.landmarks: _block(l.pos[0], l.pos[2], 7.0)
	_block(world.data.camp[0], world.data.camp[2] - 12.0, 9.5); _block(world.data.camp[0] + 8.6, world.data.camp[2] - 6.5, 2.5)      # the garage and the pump
	var edge := PackedInt32Array()
	for tr in world.data.trails:      # trails can always be driven, whatever the grid thinks of them
		for p in tr.pts:
			var i := cell(p[0], p[2])
			if open[i] == 0: open[i] = 1
			if trail[i] > 0.0: trail[i] = 0.0; edge.append(i)
	_spread(edge, func(_i): return true, trail)
	# everything that connects to camp
	var home := cell(world.data.camp[0], world.data.camp[2] + 1.0); open[home] = 2; var todo := PackedInt32Array([home]); var at := 0
	while at < todo.size():
		var i := todo[at]; at += 1; var x := i % N; var z := i / N
		for q in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nx: int = x + q[0]; var nz: int = z + q[1]
			if nx < 0 or nz < 0 or nx >= N or nz >= N: continue
			var j := nz * N + nx
			if open[j] == 1: open[j] = 2; todo.append(j)
	if not _stop: _paths()
	if not _stop: _climbs()
	ready = not _stop
func _block(x: float, z: float, r: float) -> void:
	var n := ceili(r / CELL); var at := Vector2(x, z)
	for dx in range(-n, n + 1):
		for dz in range(-n, n + 1):
			var i := cell(x + dx * CELL, z + dz * CELL)
			if middle(i).distance_to(at) < r: open[i] = 0
func _paths() -> void:
	_star = AStarGrid2D.new(); _star.region = Rect2i(0, 0, N, N); _star.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; _star.update()
	for i in N * N:
		if _stop: return
		var c := Vector2i(i % N, i / N)
		if open[i] != 2: _star.set_point_solid(c)
		else: _star.set_point_weight_scale(c, 1.0 + slope[i] * slope[i] * 14.0 + (0.0 if trail[i] < 3.0 else 0.35))
func _spread(todo: PackedInt32Array, may: Callable, into: PackedFloat32Array) -> void:
	var at := 0
	while at < todo.size():
		var i := todo[at]; at += 1; var x := i % N; var z := i / N; var d := into[i] + CELL
		for q in [[1, 0], [-1, 0], [0, 1], [0, -1]]:
			var nx: int = x + q[0]; var nz: int = z + q[1]
			if nx < 0 or nz < 0 or nx >= N or nz >= N: continue
			var j := nz * N + nx
			if into[j] > d and may.call(j): into[j] = d; todo.append(j)

# ---------- questions
func reach(p: Vector3) -> bool: return open[cell(p.x, p.z)] == 2
func steep(p: Vector3) -> float: return slope[cell(p.x, p.z)]
func off_trail(p: Vector3) -> float: return trail[cell(p.x, p.z)]
func on(x: float, z: float) -> Vector3: return Vector3(x, world.height(x, z), z)
## Nothing solid within r metres, and the ground is about flat enough to stand on.
func clear(p: Vector3, r: float) -> bool:
	for a in 8:      # no edge of a drop inside the circle either
		var q := on(p.x + cos(a * TAU / 8) * r, p.z + sin(a * TAU / 8) * r)
		if absf(q.y - p.y) > r * 0.6: return false
	if world.water_depth(p) > 0.05: return false
	var s := CylinderShape3D.new(); s.radius = r; s.height = 2.4 + r * 0.8; var q := PhysicsShapeQueryParameters3D.new(); q.shape = s; q.transform.origin = p + Vector3.UP * 1.4; q.collision_mask = 1 | 2 | 8; q.exclude = [_ground_rid]
	return world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
## A good place for an objective between lo and hi metres from `from`, or null.
## want: steep, room, trail_min, trail_max, away = [[place, metres], ...], like = a check of your own
func pick(rng: RandomNumberGenerator, from: Vector3, lo: float, hi: float, want := {}, tries := 120):
	for k in tries:
		var a := rng.randf() * TAU; var d := sqrt(lerpf(lo * lo, hi * hi, rng.randf())); var x := from.x + cos(a) * d; var z := from.z + sin(a) * d
		if absf(x) > EDGE or absf(z) > EDGE: continue
		var c := cell(x, z)
		if open[c] != 2 or slope[c] > want.get("steep", 0.25) or trail[c] < want.get("trail_min", 0.0) or trail[c] > want.get("trail_max", 9999.0): continue
		var m := middle(c); var p := on(m.x, m.y); var good := true
		for w in want.get("away", []): good = good and p.distance_to(w[0]) >= w[1]
		if good and want.has("like"): good = want.like.call(p)
		if good and clear(p, want.get("room", 4.0)): return p
	return null
## A drivable way from a to b as points 4 m apart: how far a trip really is, and what the test drivers follow. Prefers trails and gentle ground.
func route(a: Vector3, b: Vector3, star := _star) -> PackedVector3Array:
	var ca := cell(a.x, a.z); var cb := cell(b.x, b.z); var out := PackedVector3Array()
	for k in [ca, cb]: star.set_point_solid(Vector2i(k % N, k / N), false)
	for c in star.get_id_path(Vector2i(ca % N, ca / N), Vector2i(cb % N, cb / N)): var m := middle(c.y * N + c.x); out.append(on(m.x, m.y))
	return out
## The same, but willing to climb: for hill spots that are hard to reach on purpose.
var _hard: AStarGrid2D
func climb(a: Vector3, b: Vector3) -> PackedVector3Array: return route(a, b, _hard)
func _climbs() -> void:
	_hard = AStarGrid2D.new(); _hard.region = Rect2i(0, 0, N, N); _hard.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; _hard.update(); var tree := {}
	for k in range(0, world.trees.size(), 5): tree[cell(world.trees[k], world.trees[k + 2])] = true
	for i in N * N:
		if _stop: return
		var c := Vector2i(i % N, i / N)
		if open[i] != 2 and (slope[i] > 0.78 or tree.has(i) or world.height(middle(i).x, middle(i).y) < world.water + 0.4): _hard.set_point_solid(c)
		else: _hard.set_point_weight_scale(c, 1.0 + slope[i] * slope[i] * 20.0 + (0.0 if open[i] == 2 else 0.8))
static func length(way: PackedVector3Array) -> float:
	var s := 0.0
	for i in range(1, way.size()): s += way[i].distance_to(way[i - 1])
	return s
