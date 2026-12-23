class_name TrailSigns
extends Node3D
## Every trail has its own tag: a colour, a shape and a number. Here the tags are handed out, and the posts and arrow boards that carry them are put up along the trails.
## Big trails: a shield, 1 to 6. Side trails: a plate with a shape, from 10. Trails that meet or run close together never share a colour. Green, blue, orange and red stay with "how hard".
## Everything is worked out from the trails in world.json when the game starts, a little each frame, the same on every PC. Numbers are under "marks" in data/side.json.
## Useful from outside: trails, num(u), near(p, r), crossings, stops, posts, boards, picture(), draw_tag(), ready_ (all of it stands). trails[u]: u is the big trails first, then the side trails.

const NAMES := ["white", "yellow", "aqua", "pink", "violet", "black"]
const COLORS := [Color(0.97, 0.96, 0.92), Color(1.0, 0.89, 0.1), Color(0.2, 0.88, 0.84), Color(1.0, 0.36, 0.66), Color(0.46, 0.22, 0.78), Color(0.07, 0.07, 0.08)]
const LIGHT := [0, 1, 2, 3]     # these carry a dark shape, the others a white one
const SHAPES := ["triangle", "cross", "bars", "hourglass", "moon", "bolt", "shield"]
const SHIELD := 6
const BIG := [2, 1, 3, 0, 4, 5]        # the colours of the big trails, in order
const CELL := 8.0
const TAG := Vector2(0.6, 0.75)
const PLANK := Vector2(2.7, 0.53)
const LABEL := Vector2(1.7, 0.4)
var main
var rules := {}
var trails: Array = []          # {name, stars, big, i, pts, run (metres to each point), num, color, shape, ends: [what is at the start, at the end]}
var crossings: Array = []       # where trails meet: {at, r, ways: [{at, out, who: [[trail, +1 or -1, point]]}]}
var stops: Array = []           # for each trail, the crossings along it: {a, b, mid (points), j, from, to (ways, or -1)}
var shared: Array = []          # long ground that two trails share: [the later trail, first point, last point]
var posts: Array = []           # {pos, yaw, tags: [trail], names: [[trail, front text, back text]], s: {trail: metres}}
var boards: Array = []          # {pos, yaw, j, way, planks: [{u, dir, turn, to}]}
var known := false              # who meets whom and which tag is whose has been worked out: the map and the guide can start
var ready_ := false
var took := {}                  # milliseconds, for the tests
var guide: TrailGuide
var _grid := {}                 # 8 m squares -> [trail, point] pairs in a row
var _holes := {}                # 32 m squares -> where logs and pits are: [x, z, metres]
var _stand := {}                # 16 m squares -> the posts and boards there
var _skip: Array[RID] = []
var _until := 0
var _mat: ShaderMaterial
var _atlas: ImageTexture
var _high := 1.0
var _round := 0                 # goes up when it all starts over

func start() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/side.json")); rules = {"every": 29.0, "bend": 0.22, "side": [2.75, 3.1, 3.6, 4.2, 5.0], "main": [4.0, 4.6, 5.3, 6.2], "keep": 2.4, "keep_main": 3.2, "meet": 4.2, "see": 95.0, "see_boards": 120.0, "hint": 34.0, "fixed": {}}
	if d is Dictionary: rules.merge(d.get("marks", {}), true)
	_mat = ShaderMaterial.new(); _mat.shader = load("res://shaders/sign.gdshader"); guide = TrailGuide.new(); guide.main = main; guide.signs = self; guide.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(guide); rebuild()
## Start over, for example after the trails changed.
func rebuild() -> void:
	_round += 1; known = false; ready_ = false; guide.cur = -1; guide.chosen = -1; trails = []; crossings = []; stops = []; shared = []; posts = []; boards = []; _grid = {}; _holes = {}; _stand = {}
	for c in get_children(): if c is MeshInstance3D: c.queue_free()
	var W: Dictionary = main.world.data; var M: int = W.trails.size()
	for u in M + W.get("paths", []).size():
		var a: Dictionary = W.trails[u] if u < M else W.paths[u - M]
		trails.append({"name": str(a.name), "stars": int(a.stars), "big": u < M, "i": u if u < M else u - M, "pts": a.pts, "num": str(u + 1 if u < M else u - M + maxi(10, M + 1)), "color": 0, "shape": SHIELD, "ends": ["", ""]})
	_build(_round)
func num(big: bool, i: int) -> int: return i if big else i + main.world.data.trails.size()
func find(name_: String) -> int:
	for u in trails.size(): if trails[u].name == name_: return u
	return -1
func length(u: int) -> float: return trails[u].run[-1]
func point(u: int, k: int) -> Vector3: var p: PackedVector3Array = trails[u].pts; return p[clampi(k, 0, p.size() - 1)]
## The place s metres along a trail, and the way it runs there.
func along(u: int, s: float) -> Vector3:
	var r: PackedFloat32Array = trails[u].run; var k := clampi(r.bsearch(s), 1, r.size() - 1); return (trails[u].pts[k - 1] as Vector3).lerp(trails[u].pts[k], clampf((s - r[k - 1]) / maxf(r[k] - r[k - 1], 0.01), 0.0, 1.0))
func way(u: int, s: float) -> Vector3: var d := along(u, s + 3.0) - along(u, s - 3.0); d.y = 0.0; return d.normalized() if d.length() > 0.01 else Vector3.FORWARD

## Finding room for 1800 signs takes half a minute, so what comes out is kept in data/signs.bin: `-- --signs=bake` writes it. When the map is not the one it was made for, it is all worked out again while the game runs.
const KEPT := "res://data/signs.bin"
func stamp() -> int:
	var W: Dictionary = main.world.data; var D: Dictionary = main.obstacles.data; return hash([2, W.trails, W.get("paths"), W.landmarks, W.creek, W.get("pools"), W.camp, W.get("yard"), D.rocks, D.fixed, D.spots, D.get("tires"), D.get("loose"), main.world.trees, main.world.h, rules])
func bake() -> void: var f := FileAccess.open(KEPT, FileAccess.WRITE); f.store_var({"stamp": _stamp, "crossings": crossings, "shared": shared, "stops": stops, "posts": posts, "boards": boards, "tags": trails.map(func(t): return [t.color, t.shape, t.ends])})
var _stamp := 0
var kept := false               # it came from the file
func _build(mine: int) -> void:
	var t0 := Time.get_ticks_usec(); _stamp = stamp(); var d = FileAccess.open(KEPT, FileAccess.READ).get_var() if FileAccess.file_exists(KEPT) and OS.get_cmdline_user_args().find("--signs=bake") < 0 else null; kept = d is Dictionary and d.get("stamp") == _stamp; took.read = (Time.get_ticks_usec() - t0) / 1000.0
	var job := WorkerThreadPool.add_task(_think)      # sums only, away from the picture
	while not WorkerThreadPool.is_task_completed(job): await get_tree().process_frame
	WorkerThreadPool.wait_for_task_completion(job); took.think = (Time.get_ticks_usec() - t0) / 1000.0
	if mine != _round: return
	if kept: crossings = d.crossings; shared = d.shared; stops = d.stops; posts = d.posts; boards = d.boards; for u in trails.size(): trails[u].color = d.tags[u][0]; trails[u].shape = d.tags[u][1]; trails[u].ends = d.tags[u][2]
	known = true; _paint()
	for k in 3: await get_tree().physics_frame      # so that rocks and trees can be felt
	t0 = Time.get_ticks_usec(); _until = t0 + 5000
	if not kept:
		_look_around(); await _put_boards(mine)
		if mine != _round: return
		await _put_posts(mine)
	if mine != _round: return
	took.place = (Time.get_ticks_usec() - t0) / 1000.0; t0 = Time.get_ticks_usec(); await _show(mine); took.show = (Time.get_ticks_usec() - t0) / 1000.0
	if mine == _round: ready_ = true; built.emit()
signal built
## Lets the game draw a frame when we have been busy long enough.
func _breath() -> void:
	if Time.get_ticks_usec() < _until or main.bot.active: return
	await get_tree().process_frame; _until = Time.get_ticks_usec() + (3000 if main.state == "play" else 9000)

# ---------- sums: where trails meet, and who gets which tag
func _think() -> void:
	for u in trails.size():
		var p := PackedVector3Array(); var r := PackedFloat32Array(); var s := 0.0
		for a in trails[u].pts:
			var q := Vector3(a[0], a[1], a[2]); if p.size() > 0: s += Vector2(q.x - p[-1].x, q.z - p[-1].z).length()
			p.append(q); r.append(s)
		trails[u].pts = p; trails[u].run = r
		for k in p.size():
			var c := Vector2i(floori(p[k].x / CELL), floori(p[k].z / CELL)); if not _grid.has(c): _grid[c] = PackedInt32Array()
			_grid[c].append(u); _grid[c].append(k)
	if not kept: _meet(); _tags(); _ends()
static func flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()
## How far a spot is from piece k of a trail (from point k to the next).
func _off(u: int, k: int, p: Vector3) -> float:
	var P: PackedVector3Array = trails[u].pts; if k < 0 or k >= P.size() - 1: return 1e9
	var a := P[k]; var bx := P[k + 1].x - a.x; var bz := P[k + 1].z - a.z; var t := clampf(((p.x - a.x) * bx + (p.z - a.z) * bz) / maxf(bx * bx + bz * bz, 0.001), 0.0, 1.0); var dx := p.x - a.x - bx * t; var dz := p.z - a.z - bz * t; return sqrt(dx * dx + dz * dz)
## The trails within r metres of a spot: {trail: [nearest point, metres]}. With high, only those within so many metres up or down.
func near(p: Vector3, r: float, high := 6.0) -> Dictionary:
	var out := {}; var n := ceili((r + 2.0) / CELL); var cx := floori(p.x / CELL); var cz := floori(p.z / CELL); var most := (r + 2.1) * (r + 2.1)
	for x in range(cx - n, cx + n + 1):
		for z in range(cz - n, cz + n + 1):
			var here = _grid.get(Vector2i(x, z)); if here == null: continue
			for q in range(0, here.size(), 2):
				var u: int = here[q]; var k: int = here[q + 1]; var a: Vector3 = trails[u].pts[k]; var dx := a.x - p.x; var dz := a.z - p.z
				if dx * dx + dz * dz > most or absf(a.y - p.y) > high: continue
				var d := minf(_off(u, k - 1, p), _off(u, k, p)); if d < r and (not out.has(u) or d < out[u][1]): out[u] = [k, d]
	return out
## Metres to the closest middle of a side trail and of a big trail.
func room(p: Vector3) -> Vector2:
	var out := Vector2(99, 99); var m := near(p, 5.0, 99.0)
	for u in m:
		if trails[u].big: out.y = minf(out.y, m[u][1])
		else: out.x = minf(out.x, m[u][1])
	return out

func _meet() -> void:
	var nodes := []      # [place, metres around it, {trail: point}]
	for u in trails.size():
		var P: PackedVector3Array = trails[u].pts; var R: PackedFloat32Array = trails[u].run; var run := {}      # who runs with us right now: trail -> [first point, last point, their first, their last]
		for k in P.size() + 4:
			var m := near(P[k], rules.meet) if k < P.size() else {}
			for v in m:
				if v == u: continue
				if run.has(v): run[v][1] = k; run[v][3] = m[v][0]
				else: run[v] = [k, k, m[v][0], m[v][0]]
			for v in run.keys():
				if k - run[v][1] < 3: continue
				var a: int = run[v][0]; var b: int = run[v][1]; var l := R[b] - R[a]
				if l < 26.0: var c := (a + b) / 2; nodes.append([P[c], l * 0.5 + 7.0, {u: c, v: near(P[c], 9.0).get(v, [run[v][2]])[0]}])
				else:
					if v < u: shared.append([u, a, b])
					nodes.append([P[a], 9.0, {u: a, v: run[v][2]}]); nodes.append([P[b], 9.0, {u: b, v: run[v][3]}])
				run.erase(v)
		for e in [0, P.size() - 1]:      # an end that stops just short of another trail
			var m := near(P[e], 13.0); m.erase(u)
			for v in m: if m[v][1] >= rules.meet: nodes.append([(P[e] + point(v, m[v][0])) * 0.5, m[v][1] * 0.5 + 7.0, {u: e, v: m[v][0]}])
		# a trail that crosses itself
		var last := -99
		for k in P.size():
			var c := Vector2i(floori(P[k].x / CELL), floori(P[k].z / CELL))
			for x in [-1, 0, 1]:
				for z in [-1, 0, 1]:
					var here = _grid.get(c + Vector2i(x, z)); if here == null: continue
					for q in range(0, here.size(), 2):
						if here[q] != u: continue
						var o: int = here[q + 1]
						if R[o] - R[k] > 45.0 and flat(P[k], P[o]) < 2.4 and k - last > 12: last = k; nodes.append([P[k], 8.0, {u: k}])
	# nodes close together are one crossing
	var i := 0
	while i < nodes.size():
		var joined := false
		for j in range(i + 1, nodes.size()):
			var d := flat(nodes[i][0], nodes[j][0]); if d > 0.62 * (nodes[i][1] + nodes[j][1]) or absf(nodes[i][0].y - nodes[j][0].y) > 8.0: continue
			var r := maxf(nodes[i][1], nodes[j][1]); var wide := maxf((d + nodes[i][1] + nodes[j][1]) * 0.5, r)
			if wide > 24.0: continue
			var f: float = clampf((wide - nodes[i][1]) / maxf(d, 0.01), 0.0, 1.0); nodes[i][0] = (nodes[i][0] as Vector3).lerp(nodes[j][0], f); nodes[i][1] = wide; nodes[i][2].merge(nodes[j][2]); nodes.remove_at(j); joined = true; break
		if not joined: i += 1
	stops = trails.map(func(_t): return [])
	for n in nodes: _crossing(n[0], n[1], n[2])
	for u in stops.size(): stops[u].sort_custom(func(a, b): return a.a < b.a)
## Which ways lead out of a crossing.
func _crossing(c: Vector3, r: float, who: Dictionary) -> void:
	var m := near(c, r); var ways := []; var stops_ := []; var j := crossings.size()
	for u in m:
		if not who.has(u) and m[u][1] > r * 0.6: continue
		var P: PackedVector3Array = trails[u].pts; var k := 0; var inside := []; var n := ceili(r / CELL) + 1; var seen := {}
		for x in range(-n, n + 1):
			for z in range(-n, n + 1):
				var here = _grid.get(Vector2i(floori(c.x / CELL) + x, floori(c.z / CELL) + z)); if here == null: continue
				for q in range(0, here.size(), 2): if here[q] == u and flat(P[here[q + 1]], c) < r and absf(P[here[q + 1]].y - c.y) < 8.0: seen[here[q + 1]] = true
		inside = seen.keys(); inside.sort()
		while k < inside.size():
			var a: int = inside[k]; var b := a
			while k + 1 < inside.size() and inside[k + 1] - b < 4: k += 1; b = inside[k]
			k += 1; var mid := a; for q in range(a, b + 1): if flat(P[q], c) < flat(P[mid], c): mid = q
			if flat(P[mid], c) > r * 0.6 and inside.size() > b - a + 1: continue      # another leg of a switchback, not part of this
			var st := {"a": a, "b": b, "mid": mid, "j": j, "from": -1, "to": -1, "u": u}
			for dir in [-1, 1]:
				var e := clampi((b if dir > 0 else a) + dir, 0, P.size() - 1); if absf(trails[u].run[e] - trails[u].run[0 if dir < 0 else P.size() - 1]) < 8.0: continue
				var out := P[clampi(e + dir * 2, 0, P.size() - 1)] - P[e - dir]; out.y = 0.0; out = out.normalized(); var at := -1
				for w in ways.size(): if flat(ways[w].at, P[e]) < 4.6 and ways[w].out.dot(out) > 0.72: at = w
				if at < 0: at = ways.size(); ways.append({"at": P[e], "out": out, "who": []})
				ways[at].who.append([u, dir, e]); st["to" if dir > 0 else "from"] = at
			stops_.append(st)
	var names := {}; for w in ways: names[w.who.map(func(x): return x[0])] = true
	if ways.size() < 2 or ways.size() == 2 and names.size() < 2: return
	crossings.append({"at": c, "r": r, "ways": ways}); for s in stops_: stops[s.u].append(s)
## How far you turn when you come in from one way and leave by another: 0 is straight on, plus is right, in radians.
func turn(j: int, from: int, to: int) -> float:
	var C: Dictionary = crossings[j]; var a: Dictionary = C.ways[from]; var b: Dictionary = C.ways[to]; var in_: Vector3 = ((C.at - a.at) * Vector3(1, 0, 1)).normalized() - a.out; var on: Vector3 = ((b.at - C.at) * Vector3(1, 0, 1)).normalized() + b.out
	return Vector2(in_.x, in_.z).angle_to(Vector2(on.x, on.z))
static func say_turn(a: float) -> String:
	var d := absf(rad_to_deg(a)); var side := "right" if a > 0.0 else "left"
	return "straight on" if d < 20.0 else "keep " + side if d < 50.0 else side if d < 125.0 else "sharp " + side

## A colour and a shape for everyone. Trails that meet get different colours and, where it can be done, different shapes.
func _tags() -> void:
	var by := {}; var close: Array = trails.map(func(_t): return {})      # trail -> {other trail: how much they should differ}
	for u in trails.size():
		for k in range(0, trails[u].pts.size(), 4):
			var c := Vector2i(floori(trails[u].pts[k].x / 32.0), floori(trails[u].pts[k].z / 32.0))
			if not by.has(c): by[c] = {}
			by[c][u] = true
	for c in by:
		for x in [0, 1]:
			for z in [-1, 0, 1]:
				for u in by[c]: for v in by.get(c + Vector2i(x, z), {}): if u != v: close[u][v] = 1; close[v][u] = 1
	for C in crossings:
		var all := {}; for w in C.ways: for x in w.who: all[x[0]] = true
		for u in all: for v in all: if u != v: close[u][v] = 9
	var order := range(trails.size()).filter(func(u): return not trails[u].big); order.sort_custom(func(a, b): return close[a].size() > close[b].size() if close[a].size() != close[b].size() else a < b)
	var given := {}; for u in trails.size(): if trails[u].big: trails[u].color = BIG[u % BIG.size()]; given[u] = true
	for u in order:
		var f = rules.fixed.get(trails[u].name); if f is Array and f.size() > 1 and NAMES.has(f[0]) and SHAPES.has(f[1]): trails[u].color = NAMES.find(f[0]); trails[u].shape = SHAPES.find(f[1]); given[u] = true
	for pass_ in 4:
		for u in order:
			if pass_ == 0 and given.has(u) or rules.fixed.has(trails[u].name): continue
			var best := 1e9; given.erase(u); var used := {}; for v in given: var q: int = trails[v].color * 8 + trails[v].shape; used[q] = used.get(q, 0) + 1; used[-1 - trails[v].color] = used.get(-1 - trails[v].color, 0) + 1
			var at := [0, 0]
			for c in COLORS.size():
				for s in SHIELD:
					var bad: float = used.get(c * 8 + s, 0) * 3.0 + used.get(-1 - c, 0) * 0.2
					for v in close[u]: if given.has(v): var hard: bool = close[u][v] == 9; bad += (1000.0 if hard else 14.0) * float(trails[v].color == c) + (60.0 if hard else 5.0) * float(trails[v].shape == s)
					if bad < best: best = bad; at = [c, s]
			trails[u].color = at[0]; trails[u].shape = at[1]; given[u] = true
## What is at each end of a trail, for the small print.
func _ends() -> void:
	for u in trails.size():
		if trails[u].big: trails[u].ends = ["the start", "the finish"]; continue
		var P: PackedVector3Array = trails[u].pts; var E := []
		for e in [P[0], P[-1]]:
			var said := ""; var m := near(e, 14.0); m.erase(u); var best := 99.0
			for v in m: var d: float = m[v][1] - (20.0 if trails[v].big else 0.0); if d < best: best = d; said = trails[v].name
			for l in main.world.data.landmarks: if Vector2(l.pos[0] - e.x, l.pos[2] - e.z).length() < 45.0: said = l.name
			E.append(said if said != "" else "the end")
		if E[0] == E[1]:      # both ends at the same trail: say which side of it
			var d := P[-1] - P[0]; var s := ["west", "east"] if absf(d.x) > absf(d.z) else ["north", "south"]; var up := (d.x if absf(d.x) > absf(d.z) else d.z) > 0.0; E = [E[0] + (", " + s[0] if up else ", " + s[1]), E[1] + (", " + s[1] if up else ", " + s[0])]
		trails[u].ends = E

# ---------- finding room for them
## The bare ground: checks for things in the way leave it out.
func _ground() -> Array[RID]:
	if not _skip.is_empty(): return _skip
	for b in main.world.get_children(): if b is StaticBody3D and b.get_child_count() > 0 and b.get_child(0) is CollisionShape3D and b.get_child(0).shape is HeightMapShape3D: _skip.append(b.get_rid())
	return _skip
func _look_around() -> void:
	_ground()
	for s in main.obstacles.data.get("spots", []): _hole(s.pos[0], s.pos[1], 2.5)      # loose logs lie there
	for a in main.world.data.get("paths", []):
		for z in a.get("pits", []): var q: Array = a.pts[clampi(int(z[1] / 2.0), 0, a.pts.size() - 1)]; _hole(q[0], q[2], z[2] * 0.5 + 1.5)
	var Y = main.world.data.get("yard"); if Y is Dictionary and Y.has("pos"): _hole(Y.pos[0], Y.pos[2], 21.0)
	for p in main.starts: _hole(p.x, p.z, 7.0)
	_hole(main.world.data.camp[0], main.world.data.camp[2] - 6.0, 15.0)
func _hole(x: float, z: float, r: float) -> void:
	for a in range(floori((x - r) / 32.0), floori((x + r) / 32.0) + 1):
		for b in range(floori((z - r) / 32.0), floori((z + r) / 32.0) + 1): _holes.get_or_add(Vector2i(a, b), []).append([x, z, r])
## Posts or boards ("tags" or "planks") within r metres.
func _beside(q: Vector3, r: float, what: String) -> bool: return _around(q).any(func(b): return b.has(what) and flat(b.pos, q) < r)
func _around(q: Vector3) -> Array:
	var out := []; var c := Vector2i(floori(q.x / 16.0), floori(q.z / 16.0))
	for x in [-1, 0, 1]: for z in [-1, 0, 1]: out.append_array(_stand.get(c + Vector2i(x, z), []))
	return out
func _keep(into: Array, a: Dictionary) -> void: into.append(a); _stand.get_or_add(Vector2i(floori(a.pos.x / 16.0), floori(a.pos.z / 16.0)), []).append(a)
var _tube := CylinderShape3D.new()
## Nothing solid within r metres, no water, no pit, and far enough from the middle of every trail.
func _free(q: Vector3, r: float) -> bool:
	for h in _holes.get(Vector2i(floori(q.x / 32.0), floori(q.z / 32.0)), []): if absf(q.x - h[0]) < h[2] and absf(q.z - h[1]) < h[2] and Vector2(q.x - h[0], q.z - h[1]).length() < h[2]: return false
	var c := room(q); if c.x < rules.keep or c.y < rules.keep_main: return false
	return main.world.water_depth(q) < 0.02 and _nothing(q, r)
func _nothing(q: Vector3, r: float) -> bool:
	_tube.radius = r; _tube.height = 2.6; var s := PhysicsShapeQueryParameters3D.new(); s.shape = _tube; s.transform.origin = q + Vector3.UP * 1.35; s.collision_mask = 1; s.exclude = _skip
	for h in get_world_3d().direct_space_state.intersect_shape(s, 6): if not h.collider is RigidBody3D: return false      # loose logs lie somewhere else next time
	return true
## Is a sign at b hidden from a driver at a?
func _hidden(a: Vector3, b: Vector3) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, 1); return not get_world_3d().direct_space_state.intersect_ray(q).is_empty()
func _on(p: Vector3) -> Vector3: return Vector3(p.x, main.world.height(p.x, p.z), p.z)

## A board on every way into a crossing, facing whoever comes in, with an arrow for each way on.
func _put_boards(mine: int) -> void:
	for j in crossings.size():
		var C: Dictionary = crossings[j]
		for w in C.ways.size():
			var W: Dictionary = C.ways[w]; var planks := []; var own: Array = W.who.map(func(x): return x[0])
			for v in C.ways.size():
				if v != w: for x in C.ways[v].who: planks.append({"u": x[0], "dir": x[1], "turn": turn(j, w, v), "to": v})
			planks.sort_custom(func(a, b): var i := own.has(a.u); var k := own.has(b.u); return i if i != k else a.turn < b.turn)      # the trail you are on comes first
			var who: Array = W.who[0]; var s0: float = trails[who[0]].run[who[2]]; var best := 1e9; var at := Vector3.ZERO; var h := planks.size() * PLANK.y; var yaw := 0.0
			for far in [0.0, 2.0, 4.0, 6.0, -2.0, 8.0, 10.0, 13.0, 16.0, 20.0]:
				var s: float = clampf(s0 + who[1] * far, 0.0, length(who[0])); var p := along(who[0], s); var go: Vector3 = -way(who[0], s) * who[1]; var right := go.cross(Vector3.UP)
				for side in [1.0, -1.0]:
					for off in [3.7, 4.3, 5.0, 6.0, 7.2]:
						var bad: float = absf(far) * 0.35 + off + (0.0 if side > 0.0 else 0.8); if bad >= best: continue
						if mine != _round: return
						await _breath(); var q := _on(p + right * side * off); bad += absf(q.y - p.y) * 1.6; if bad >= best or absf(q.y - p.y) > 3.0: continue
						if _beside(q, 3.0, "planks"): continue
						var n := (((p - go * 11.0 - q) * Vector3(1, 0, 1)).normalized() - go * 1.2).normalized(); var x := Vector3.UP.cross(n) * PLANK.x * 0.5      # turned a little toward the trail
						if not (_free(q, 0.4) and _free(_on(q + x), 0.25) and _free(_on(q - x), 0.25)): continue
						if not _nothing(q, 1.5): bad += 1.0
						if _hidden(p - go * 13.0 + Vector3.UP * 2.4, Vector3(q.x, maxf(q.y, p.y) + 1.6, q.z)): bad += 5.0
						if bad < best: best = bad; at = Vector3(q.x, p.y, q.z); yaw = atan2(n.x, n.z)
			if best > 1e8: continue
			var b := Vector3(at.x, main.world.height(at.x, at.z), at.z)
			_keep(boards, {"pos": b, "yaw": yaw, "low": maxf(b.y, at.y) + 0.85, "high": h, "j": j, "way": w, "planks": planks})

## Posts all along: one a little after each crossing, with the name on it, and then one after the other, left and right in turn.
func _put_posts(mine: int) -> void:
	for u in trails.size():
		var L := length(u); var need := []      # [metres along, way it is entered or 0]
		for s in stops[u]:
			var a: float = trails[u].run[s.a]; var b: float = trails[u].run[s.b]
			if s.from >= 0: need.append([maxf(a - 9.0, 2.0), -1])
			if s.to >= 0: need.append([minf(b + 9.0, L - 2.0), 1])
		need.append([minf(11.0, L * 0.3), 1]); need.append([maxf(L - 11.0, L * 0.7), -1]); need.sort_custom(func(x, y): return x[0] < y[0]); var k := 1
		while k < need.size():      # two close together are one
			if need[k][0] - need[k - 1][0] < 13.0: need[k - 1][0] = (need[k - 1][0] + need[k][0]) * 0.5; need.remove_at(k)
			else: k += 1
		var side := 1.0; var at := -1e9; k = 0
		while k < need.size() or at < L - 32.0:
			var to: float = need[k][0] if k < need.size() else L; var s := at; var cost := 0.0
			if at < -1e8: s = to
			while s < to and cost < float(rules.every): s += 1.0; cost += 1.0 + rad_to_deg(way(u, s).angle_to(way(u, s - 1.0))) * float(rules.bend)
			var named := s > to - 9.0 and k < need.size()
			if named: s = to; k += 1
			var got: float = await _put_post(u, s, side, named, at, mine); if mine != _round: return
			at = got if got > at + 0.5 else maxf(s, at + 1.0); side = -side
			if s >= L - 1.0 and k >= need.size(): break
## Returns how far along it ended up.
func _put_post(u: int, s: float, side: float, named: bool, last: float, mine: int) -> float:
	var L := length(u); var p := along(u, s); var d := way(u, s)
	for q in _around(p):      # trails that share the ground share the post
		if not q.has("tags") or flat(q.pos, p) > 10.0 or q.tags.size() > 2 or q.tags.has(u): continue
		var n: Dictionary = near(q.pos, 5.6); if not n.has(u): continue
		var e: float = trails[u].run[n[u][0]]
		if e - last < 5.0 or absf(e - s) > 9.0 or e - last > 38.0 and last > -1e8 or absf(way(u, e).dot(Vector3(sin(q.yaw), 0, cos(q.yaw)))) < 0.8: continue
		q.tags.append(u); q.s[u] = e
		if named: _name(q, u, e)
		return e
	var best := 1e9; var at := {}; var offs: Array = rules.main if trails[u].big else rules.side
	for ds in [0.0, 2.0, -2.0, 4.0, -4.0, 6.0, -6.0, 8.0, -8.0]:
		var t: float = s + ds; if t < 0.5 or t > L - 0.5 or last > -1e8 and (t - last > 40.0 or t - last < 6.0): continue
		p = along(u, t); d = way(u, t); var right := d.cross(Vector3.UP); var inner := stops[u].any(func(x): return trails[u].run[x.a] < t and trails[u].run[x.b] > t) as bool
		for sd in [side, -side]:
			for off in offs:
				var bad: float = absf(ds) * 0.35 + off * 1.3 + (0.0 if sd == side else 1.3) + (6.0 if inner else 0.0); if bad >= best: continue
				if mine != _round: return last
				await _breath(); var q := _on(p + right * sd * off); bad += absf(q.y - p.y) * 1.4; if bad >= best or absf(q.y - p.y) > 3.5 or not _free(q, 0.35): continue
				if not _nothing(q, 1.3): bad += 1.5
				if _beside(q, 2.2, "planks") or _beside(q, 1.6, "tags"): bad += 8.0
				elif _beside(q, 6.0, "planks"): bad += 2.5      # not in front of a board
				if _hidden(p - d * 16.0 + Vector3.UP * 2.6, q + Vector3.UP * 1.5) or _hidden(p + d * 16.0 + Vector3.UP * 2.6, q + Vector3.UP * 1.5): bad += 2.0
				if bad < best: best = bad; at = {"pos": q, "low": maxf(q.y, p.y - 0.3), "yaw": atan2(-d.x, -d.z) - sd * 0.2, "tags": [u], "names": [], "s": {u: t}}
	if at.is_empty(): return last
	if named: _name(at, u, at.s[u])
	_keep(posts, at); return at.s[u]
## The name goes under the tag. Each side says where you end up going that way.
func _name(q: Dictionary, u: int, s: float) -> void: q.names.append([u, way(u, s).dot(Vector3(sin(q.yaw), 0, cos(q.yaw))) < 0.0])

# ---------- the picture everything is printed from
const WIDE := 2048.0
const TAG_PX := Vector2(128, 160)
const PLANK_PX := Vector2(512, 100)
func _spot(u: int) -> Rect2: return Rect2(Vector2(u % 16, u / 16) * TAG_PX, TAG_PX)
func _strip(u: int, dir: int) -> Rect2: var i := u * 2 + int(dir > 0); return Rect2(Vector2((i % 4) * PLANK_PX.x, (trails.size() - 1) / 16 * TAG_PX.y + TAG_PX.y + (i / 4) * PLANK_PX.y), PLANK_PX)
func _extra() -> Rect2: return Rect2(Vector2(0, _high - 104.0), Vector2(100, 100))      # the arrow. Next to it plain board
func _uv(r: Rect2, in_ := 1.0) -> Rect2: r = r.grow(-in_); return Rect2(r.position / Vector2(WIDE, _high), r.size / Vector2(WIDE, _high))
func picture() -> Texture2D: return _atlas
func _paint() -> void:
	_high = (trails.size() - 1) / 16 * TAG_PX.y + TAG_PX.y + ceilf(trails.size() / 2.0) * PLANK_PX.y + 108.0
	if DisplayServer.get_name() == "headless": return
	var v := SubViewport.new(); v.size = Vector2i(int(WIDE), int(_high)); v.transparent_bg = true; v.disable_3d = true; v.render_target_update_mode = SubViewport.UPDATE_ONCE; var b := Brush.new(); b.signs = self; v.add_child(b); add_child(v)
	await RenderingServer.frame_post_draw; await RenderingServer.frame_post_draw
	var i := v.get_texture().get_image(); v.queue_free(); i.convert(Image.FORMAT_RGBA8); i.generate_mipmaps(); _atlas = ImageTexture.create_from_image(i); _mat.set_shader_parameter("atlas", _atlas)
class Brush extends Control:
	var signs: TrailSigns
	func _ready() -> void: size = Vector2(WIDE, signs._high)
	func poly(at: Vector2, big: Vector2, p: PackedVector2Array, c: Color) -> void: var q := Transform2D(0.0, big, 0.0, at) * p; draw_colored_polygon(q, c); q.append(q[0]); draw_polyline(q, c, 1.6, true)
	func word(at: Vector2, s: String, most: float, z: int, c: Color, fat := 0) -> float:      # as big as fits
		var f := ThemeDB.fallback_font; while z > 12 and f.get_string_size(s, 0, -1, z).x > most: z -= 1
		if fat > 0: draw_string_outline(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, fat, c)
		draw_string(f, at, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c); return f.get_string_size(s, 0, -1, z).x
	func _draw() -> void:
		var f := ThemeDB.fallback_font
		for u in signs.trails.size():
			var t: Dictionary = signs.trails[u]; var r := signs._spot(u); var m := r.get_center(); var c: Color = COLORS[t.color]; var ink := Color(0.05, 0.05, 0.06) if t.color in LIGHT else Color.WHITE; var plate: PackedVector2Array = TrailSigns.SHIELD_EDGE if t.big else TrailSigns._round_box()
			for k in [[Vector2(63, 79), Color(0.03, 0.03, 0.03)], [Vector2(59, 75), Color.WHITE], [Vector2(51, 67), ink if t.color == 0 else c], [Vector2(48, 64), c]]: poly(m, k[0], plate, k[1])
			var z := 104 if t.big else 72; var wide := f.get_string_size(t.num, 0, -1, z).x; var low := m + Vector2(-wide * 0.5, 30 if t.big else 57); draw_string_outline(f, low, t.num, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 6, ink); draw_string(f, low, t.num, HORIZONTAL_ALIGNMENT_LEFT, -1, z, ink)
			if not t.big: for p in TrailSigns.glyph(t.shape): poly(m + Vector2(0, -34), Vector2.ONE * 25.0, p, ink)
			for dir in [-1, 1]:
				var b := signs._strip(u, dir); draw_rect(b, Color(0.93, 0.87, 0.7)); draw_rect(b.grow(-5), Color(0.17, 0.115, 0.07)); var at := b.position
				tag(at + Vector2(130, 50), 0.52, t, plate, c, ink)
				word(at + Vector2(172, 53), t.name, 326.0, 50, Color(1, 0.96, 0.84), 2); poly(at + Vector2(185, 77), Vector2.ONE * 10.5, SideTrails.shape(t.stars), SideTrails.COLOR[t.stars].lightened(0.12)); word(at + Vector2(206, 87), "to " + t.ends[int(dir > 0)], 292.0, 29, Color(0.93, 0.87, 0.7))
		var e := signs._extra(); poly(e.get_center(), Vector2(47, 47), TrailSigns.ARROW, Color(1, 0.96, 0.84))
	func tag(m: Vector2, k: float, t: Dictionary, plate: PackedVector2Array, c: Color, ink: Color) -> void:
		var f := ThemeDB.fallback_font; poly(m, Vector2(61, 77) * k, plate, Color.WHITE); poly(m, Vector2(50, 66) * k, plate, c); var z := int((104 if t.big else 72) * k); var wide := f.get_string_size(t.num, 0, -1, z).x; var low := m + Vector2(-wide * 0.5, (30 if t.big else 57) * k); draw_string_outline(f, low, t.num, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 3, ink); draw_string(f, low, t.num, HORIZONTAL_ALIGNMENT_LEFT, -1, z, ink)
		if not t.big: for p in TrailSigns.glyph(t.shape): poly(m + Vector2(0, -34 * k), Vector2.ONE * 25.0 * k, p, ink)
static var ARROW := PackedVector2Array([Vector2(0, -1), Vector2(0.8, -0.1), Vector2(0.3, -0.1), Vector2(0.3, 1), Vector2(-0.3, 1), Vector2(-0.3, -0.1), Vector2(-0.8, -0.1)])
static var SHIELD_EDGE := PackedVector2Array([Vector2(-0.98, -0.82), Vector2(-0.5, -0.86), Vector2(0, -1), Vector2(0.5, -0.86), Vector2(0.98, -0.82), Vector2(1, -0.1), Vector2(0.86, 0.36), Vector2(0.52, 0.74), Vector2(0, 1), Vector2(-0.52, 0.74), Vector2(-0.86, 0.36), Vector2(-1, -0.1)])
static func _round_box() -> PackedVector2Array:
	var p := PackedVector2Array()
	for c in [[1, 1, 0], [-1, 1, 1], [-1, -1, 2], [1, -1, 3]]: for k in 5: var a: float = (c[2] + k / 4.0) * PI * 0.5; p.append(Vector2(c[0] * 0.78 + cos(a) * 0.22, c[1] * 0.82 + sin(a) * 0.18))
	return p
## The shapes, each as one or more pieces.
static func glyph(s: int) -> Array:
	match SHAPES[s]:
		"triangle": return [PackedVector2Array([Vector2(0, -0.95), Vector2(1.08, 0.85), Vector2(-1.08, 0.85)])]
		"cross": return [PackedVector2Array([Vector2(-0.3, -1), Vector2(0.3, -1), Vector2(0.3, -0.3), Vector2(1, -0.3), Vector2(1, 0.3), Vector2(0.3, 0.3), Vector2(0.3, 1), Vector2(-0.3, 1), Vector2(-0.3, 0.3), Vector2(-1, 0.3), Vector2(-1, -0.3), Vector2(-0.3, -0.3)])]
		"bars": return [PackedVector2Array([Vector2(-1.15, -0.85), Vector2(1.15, -0.85), Vector2(1.15, -0.2), Vector2(-1.15, -0.2)]), PackedVector2Array([Vector2(-1.15, 0.2), Vector2(1.15, 0.2), Vector2(1.15, 0.85), Vector2(-1.15, 0.85)])]
		"hourglass": return [PackedVector2Array([Vector2(-0.95, -0.95), Vector2(0.95, -0.95), Vector2(0.14, 0), Vector2(0.95, 0.95), Vector2(-0.95, 0.95), Vector2(-0.14, 0)])]
		"moon":
			var p := PackedVector2Array(); for k in 15: var a := deg_to_rad(50.0 + 260.0 * k / 14.0); p.append(Vector2(cos(a), sin(a)))
			for k in 11: var a := deg_to_rad(292.0 - 224.0 * k / 10.0); p.append(Vector2(0.42 + cos(a) * 0.8, sin(a) * 0.8))
			return [p]
		"bolt": return [PackedVector2Array([Vector2(0.45, -1.05), Vector2(-0.8, 0.15), Vector2(-0.08, 0.15), Vector2(-0.45, 1.05), Vector2(0.8, -0.2), Vector2(0.08, -0.2)])]
	return []
## The tag of a trail on the screen, for the dashboard, the map and the Logbook.
func draw_tag(on: CanvasItem, m: Vector2, high: float, u: int, a := 1.0) -> void:
	if _atlas == null or u < 0 or u >= trails.size(): return
	var s := Vector2(high * 0.8, high); on.draw_texture_rect_region(_atlas, Rect2(m - s * 0.5, s), _spot(u), Color(1, 1, 1, a))
## The same as something to put on a page.
func icon(u: int, high := 30.0) -> Control: var i := Icon.new(); i.signs = self; i.u = u; i.custom_minimum_size = Vector2(high * 0.86, high); i.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; return i
class Icon extends Control:
	var signs: TrailSigns
	var u := 0
	func _draw() -> void: signs.draw_tag(self, size * 0.5, custom_minimum_size.y, u)

# ---------- wood and paint: all signs in one 64 m square are one thing to draw
var _v := PackedVector3Array(); var _n := PackedVector3Array(); var _c := PackedColorArray(); var _t := PackedVector2Array(); var _t2 := PackedVector2Array(); var _i := PackedInt32Array()
const WOOD := Color(0.36, 0.25, 0.15, 0.0)
func _quad(at: Vector3, right: Vector3, up: Vector3, n: Vector3, uv: Rect2, col: Color, off := Vector2.ZERO, big := Vector2.ZERO) -> void:
	var b := _v.size()
	for k in [[-1, 1, 0, 0], [1, 1, 1, 0], [1, -1, 1, 1], [-1, -1, 0, 1]]: _v.append(at + right * k[0] + up * k[1]); _n.append(n); _c.append(col); _t.append(uv.position + uv.size * Vector2(k[2], k[3])); _t2.append(off + Vector2(k[0], k[1]) * big)
	_i.append_array([b, b + 1, b + 2, b, b + 2, b + 3])
func _stick(from: Vector3, to: float, x: Vector3, z: Vector3, r: float) -> void:
	var h := (to - from.y) * 0.5; var m := Vector3(from.x, from.y + h, from.z)
	for q in [[x, z], [-x, -z], [z, -x], [-z, x]]: _quad(m + q[1] * r, q[0] * r, Vector3.UP * h, q[1], Rect2(), WOOD)
	_quad(Vector3(from.x, to, from.z), x * r, -z * r, Vector3.UP, Rect2(), WOOD)
func _show(mine: int) -> void:
	var cells := {}
	for kind in 2:
		for a in [posts, boards][kind]:
			var c := Vector2i(floori(a.pos.x / 64.0), floori(a.pos.z / 64.0))
			if not cells.has(c): cells[c] = [[], []]
			cells[c][kind].append(a)
	for c in cells:
		var o := Vector3(c.x * 64.0 + 32.0, 0, c.y * 64.0 + 32.0)
		for kind in 2:
			if cells[c][kind].is_empty(): continue
			_v.clear(); _n.clear(); _c.clear(); _t.clear(); _t2.clear(); _i.clear()
			for a in cells[c][kind]:
				if kind == 0: _post(a, o)
				else: _board(a, o)
			_mesh(o, float([rules.see, rules.see_boards][kind]) + 45.0); await _breath(); if mine != _round: return
	_v.clear(); _n.clear(); _c.clear(); _t.clear(); _t2.clear(); _i.clear()      # the tags on the big boards at the start of each trail
	for u in main.starts.size():
		var k: int = 7 + (u % 3) * 3 if u in [0, 1] else 7; var p := point(u, k); var d := (point(u, k + 2) - point(u, k - 2)).normalized(); var q := _on(p + d.cross(Vector3.UP).normalized() * 5.2); var z := Vector3(d.x, 0, d.z).normalized()
		_stick(q + Vector3.UP * 2.3, q.y + 3.1, z.cross(Vector3.UP), z, 0.06)
		for s in [1.0, -1.0]: _plate(u, q + Vector3.UP * 3.15 + z * s * 0.075, z * s, 1.35)
	if _v.size() > 0: _mesh(Vector3.ZERO, 0.0)
func _mesh(o: Vector3, far: float) -> void:
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = _v; arr[Mesh.ARRAY_NORMAL] = _n; arr[Mesh.ARRAY_COLOR] = _c; arr[Mesh.ARRAY_TEX_UV] = _t; arr[Mesh.ARRAY_TEX_UV2] = _t2; arr[Mesh.ARRAY_INDEX] = _i
	var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr); var i := MeshInstance3D.new(); i.mesh = m; i.material_override = _mat; i.position = o; i.visibility_range_end = far; add_child(i)
func _plate(u: int, at: Vector3, n: Vector3, big := 1.0, off := Vector2.ZERO) -> void: _quad(at, Vector3.UP.cross(n) * TAG.x * 0.5 * big, Vector3.UP * TAG.y * 0.5 * big, n, _uv(_spot(u)), Color(1, 1, 1, 0.8), off, TAG * 0.5 * big)
func _post(a: Dictionary, o: Vector3) -> void:
	var z := Vector3(sin(a.yaw), 0, cos(a.yaw)); var x := Vector3.UP.cross(z); var y: float = a.low + 1.1; var top: float = y + a.names.size() * (LABEL.y + 0.04) + a.tags.size() * (TAG.y + 0.05); _stick(a.pos - o - Vector3.UP * 0.6, top - 0.1, x, z, 0.055)
	for nm in a.names:
		for s in [1.0, -1.0]:      # the part of the printed plank behind its arrow
			var r := _strip(nm[0], 1 if nm[1] == (s > 0.0) else -1); r = Rect2(r.position + Vector2(168, 4), r.size - Vector2(174, 8)); _quad(Vector3(a.pos.x - o.x, y + LABEL.y * 0.5, a.pos.z - o.z) + z * s * 0.065, x * s * LABEL.x * 0.5, Vector3.UP * LABEL.y * 0.5, z * s, _uv(r, 0.0), Color(1, 1, 1, 0.7), Vector2.ZERO, LABEL * 0.5)
		y += LABEL.y + 0.04
	for t in a.tags:
		for s in [1.0, -1.0]: _plate(t, Vector3(a.pos.x - o.x, y + TAG.y * 0.5, a.pos.z - o.z) + z * s * 0.07, z * s, 1.0, Vector2(0, y + TAG.y * 0.5 - a.low - 1.1))
		y += TAG.y + 0.05
func _board(a: Dictionary, o: Vector3) -> void:
	var z := Vector3(sin(a.yaw), 0, cos(a.yaw)); var x := Vector3.UP.cross(z); var p := Vector3(a.pos.x - o.x, 0, a.pos.z - o.z); var n: int = a.planks.size()
	for s in [-1.0, 1.0]: var f := _on(a.pos + x * s * PLANK.x * 0.37); _stick(Vector3(f.x - o.x, f.y - 0.6, f.z - o.z), a.low + a.high + 0.1, x, z, 0.06)
	for k in n:
		var up: float = a.high - (k + 0.5) * PLANK.y; var off := Vector2(0, up); var at: Vector3 = p + Vector3.UP * (a.low + up); var q: Dictionary = a.planks[k]
		_quad(at + z * 0.09, x * PLANK.x * 0.5, Vector3.UP * (PLANK.y * 0.5 - 0.012), z, _uv(_strip(q.u, q.dir)), Color(1, 1, 1, 0.7), off, PLANK * 0.5)
		_quad(at + z * 0.065, -x * PLANK.x * 0.5, Vector3.UP * (PLANK.y * 0.5 - 0.012), -z, Rect2(), Color(0.3, 0.21, 0.13, 0.0), off, PLANK * 0.5)
		var ax := (x * cos(q.turn) - Vector3.UP * sin(q.turn)) * 0.19; var ay := (x * sin(q.turn) + Vector3.UP * cos(q.turn)) * 0.19; var b := _v.size(); _quad(at + z * 0.11 - x * (PLANK.x * 0.5 - 0.25), ax, ay, z, _uv(_extra()), Color(1, 1, 1, 0.7))
		for m in 4: var w: Vector3 = _v[b + m] - at; _t2[b + m] = Vector2(w.dot(x), w.y + up)
