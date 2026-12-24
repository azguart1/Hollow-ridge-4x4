class_name Ground
extends RefCounted
## Knows where a truck can stand and drive: a 4 m grid over the map, worked out once in the background at start. A big map gets a 12 m grid, so it costs the same.
## Objectives ask it for places. The last word on a place is always the real physics, so anything other code puts in the world counts too.

const N := 512                  # cells along one side
var size := 4.0                 # metres along a cell
var half := N * 2.0
var edge := 955.0               # no objectives further from the middle than this
const STEEP := 0.5              # rise over run a plain truck manages without a trail
var world: World
var ready := false
var slope := PackedFloat32Array()
var open := PackedByteArray()   # 0 no, 1 a truck fits, 2 and it can be driven to from camp
var trail := PackedFloat32Array()      # rough metres to the nearest trail, or road on a big map
var pace := PackedFloat32Array()       # a big map: metres a second for the pay, more on a good road
var _task := -1
var _wet := {}
var _star: AStarGrid2D

func start(w: World) -> void:
	world = w
	if w.big: half = w.half + 1.0; size = half * 2.0 / N; edge = w.half - 68.0
	for c in w.data.creek:      # water is asked here and not in the background: it may only be asked from one place at a time
		for dx in range(-3, 4):
			for dz in range(-3, 4):
				var i := cell(c[0] + dx * size, c[2] + dz * size); var m := middle(i)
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
func cell(x: float, z: float) -> int: return clampi(floori((z + half) / size), 0, N - 1) * N + clampi(floori((x + half) / size), 0, N - 1)
func middle(c: int) -> Vector2: return Vector2((c % N + 0.5) * size - half, (c / N + 0.5) * size - half)

func _build() -> void:
	var t := N * N; slope.resize(t); open.resize(t); trail.resize(t); trail.fill(9999.0); var off := 2.0 if not world.big else 5.0
	for i in t:
		if _stop: return
		var m := middle(i); var a := world.height(m.x - off, m.y); var b := world.height(m.x + off, m.y); var c := world.height(m.x, m.y - off); var d := world.height(m.x, m.y + off)
		var s := sqrt((a - b) * (a - b) + (c - d) * (c - d)) * 0.5 / off; slope[i] = s
		var y := (a + b + c + d) * 0.25
		var dry := true
		if y < world.water + 0.4: dry = world.water - y < 0.35
		if world.big: dry = world.lake_at(m.x, m.y) - y < 0.35
		if _wet.has(i): dry = false
		open[i] = 1 if s < STEEP and dry and absf(m.x) < edge + 30 and absf(m.y) < edge + 30 else 0
	for k in range(0, world.trees.size(), 5): _block(world.trees[k], world.trees[k + 2], 1.7)
	var r := world.loose_stones()
	for k in range(0, r.size(), 4):
		if r[k + 3] > 0.6: _block(r[k], r[k + 2], r[k + 3] + 1.2)
	for l in world.data.landmarks: _block(l.pos[0], l.pos[2], 7.0)
	_block(world.data.camp[0], world.data.camp[2] - 12.0, 9.5); _block(world.data.camp[0] + 8.6, world.data.camp[2] - 6.5, 2.5)      # the garage and the pump
	var line := PackedInt32Array()
	for tr in world.data.trails:      # trails can always be driven, whatever the grid thinks of them
		for p in tr.pts:
			var i := cell(p[0], p[2])
			if open[i] == 0: open[i] = 1
			if trail[i] > 0.0: trail[i] = 0.0; line.append(i)
	if world.big: _roads(line)
	_spread(line, func(_i): return true, trail)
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
## A big map: its roads can be driven too, and faster than anything else.
func _roads(line: PackedInt32Array) -> void:
	pace.resize(N * N); pace.fill(float(Pay.D.par.speed))
	for r in world.roads():
		var fast: float = Pay.D.par.road.get(r.kind, Pay.D.par.speed); var was := -1
		for k in r.pts.size() * 4 - 3:
			var a: Array = r.pts[k / 4]; var b: Array = r.pts[mini(k / 4 + 1, r.pts.size() - 1)]; var t: float = (k % 4) * 0.25; var i := cell(lerpf(a[0], b[0], t), lerpf(a[2], b[2], t))
			if i == was: continue
			for q in [i] if was < 0 or absi(i % N - was % N) + absi(i / N - was / N) < 2 else [i, i / N * N + was % N]:      # never only corner to corner
				open[q] = 1; pace[q] = maxf(pace[q], fast)
				if trail[q] > 0.0: trail[q] = 0.0; line.append(q)
			was = i
func _block(x: float, z: float, r: float) -> void:
	var n := ceili(r / size); var at := Vector2(x, z)
	for dx in range(-n, n + 1):
		for dz in range(-n, n + 1):
			var i := cell(x + dx * size, z + dz * size)
			if middle(i).distance_to(at) < r: open[i] = 0
func _paths() -> void:
	_star = AStarGrid2D.new(); _star.region = Rect2i(0, 0, N, N); _star.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; _star.update()
	for i in N * N:
		if _stop: return
		var c := Vector2i(i % N, i / N)
		if open[i] != 2: _star.set_point_solid(c)
		elif world.big: _star.set_point_weight_scale(c, 1.0 if pace[i] > Pay.D.par.speed else 2.0 + slope[i] * slope[i] * 14.0 + world.woods(middle(i).x, middle(i).y))      # on a road when there is one
		else: _star.set_point_weight_scale(c, 1.0 + slope[i] * slope[i] * 14.0 + (0.0 if trail[i] < 3.0 else 0.35))
func _spread(todo: PackedInt32Array, may: Callable, into: PackedFloat32Array) -> void:
	var at := 0
	while at < todo.size():
		var i := todo[at]; at += 1; var x := i % N; var z := i / N; var d := into[i] + size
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
	if world.water_depth(p) > 0.05 or world.trees_at(p, r + 0.6): return false
	var s := CylinderShape3D.new(); s.radius = r; s.height = 2.4 + r * 0.8; var q := PhysicsShapeQueryParameters3D.new(); q.shape = s; q.transform.origin = p + Vector3.UP * 1.4; q.collision_mask = 1 | 2 | 8; q.exclude = world.ground_rids()
	return world.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
## A good place for an objective between lo and hi metres from `from`, or null.
## want: steep, room, trail_min, trail_max, away = [[place, metres], ...], like = a check of your own
func pick(rng: RandomNumberGenerator, from: Vector3, lo: float, hi: float, want := {}, tries := 120):
	for k in tries:
		var a := rng.randf() * TAU; var d := sqrt(lerpf(lo * lo, hi * hi, rng.randf())); var x := from.x + cos(a) * d; var z := from.z + sin(a) * d
		if absf(x) > edge or absf(z) > edge: continue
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
	if world.big: _hard = _star; return      # nothing asks for it there
	_hard = AStarGrid2D.new(); _hard.region = Rect2i(0, 0, N, N); _hard.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; _hard.update(); var tree := {}
	for k in range(0, world.trees.size(), 5): tree[cell(world.trees[k], world.trees[k + 2])] = true
	for i in N * N:
		if _stop: return
		var c := Vector2i(i % N, i / N)
		if open[i] != 2 and (slope[i] > 0.78 or tree.has(i) or world.height(middle(i).x, middle(i).y) < world.water + 0.4): _hard.set_point_solid(c)
		else: _hard.set_point_weight_scale(c, 1.0 + slope[i] * slope[i] * 20.0 + (0.0 if open[i] == 2 else 0.8))
## How long a way takes at a calm pace, in seconds. The pay goes by this, so a fast road pays less for each metre than a climb through the woods.
func secs(way: PackedVector3Array) -> float:
	if pace.is_empty(): return length(way) / float(Pay.D.par.speed)
	var s := 0.0
	for i in range(1, way.size()): s += way[i].distance_to(way[i - 1]) / pace[cell(way[i].x, way[i].z)]
	return s
static func length(way: PackedVector3Array) -> float:
	var s := 0.0
	for i in range(1, way.size()): s += way[i].distance_to(way[i - 1])
	return s
