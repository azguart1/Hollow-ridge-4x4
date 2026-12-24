class_name TrailSigns
extends Node3D
## Every trail has its own tag: a colour, a shape and a number. Here the tags are handed out.
## Big trails: a shield, 1 to 6. Side trails: a plate with a shape, from 10. Trails that meet or run close together never share a colour. Green, blue, orange and red stay with "how hard".
## Nothing of this stands on the ground: the owner found it too much. The tags show on the map, in the Logbook and on the card on the screen (trail_guide.gd), and players can put them on signs of their own in the map editor (plank_sign.gd).
## Everything is worked out from the trails in world.json when the game starts, a little each frame, the same on every PC. Numbers are under "marks" in data/side.json.
## Useful from outside: trails, num(u), near(p, r), crossings, stops, picture(), plate(u), draw_tag(), ready_ (all of it stands). trails[u]: u is the big trails first, then the side trails.

const NAMES := ["white", "yellow", "aqua", "pink", "violet", "black"]
const COLORS := [Color(0.97, 0.96, 0.92), Color(1.0, 0.89, 0.1), Color(0.2, 0.88, 0.84), Color(1.0, 0.36, 0.66), Color(0.46, 0.22, 0.78), Color(0.07, 0.07, 0.08)]
const LIGHT := [0, 1, 2, 3]     # these carry a dark shape, the others a white one
const SHAPES := ["triangle", "cross", "bars", "hourglass", "moon", "bolt", "shield"]
const SHIELD := 6
const BIG := [2, 1, 3, 0, 4, 5]        # the colours of the big trails, in order
const CELL := 8.0
const TAG := Vector2(0.6, 0.75)
var main
var rules := {}
var trails: Array = []          # {name, stars, big, i, pts, run (metres to each point), num, color, shape, ends: [what is at the start, at the end]}
var crossings: Array = []       # where trails meet: {at, r, ways: [{at, out, who: [[trail, +1 or -1, point]]}]}
var stops: Array = []           # for each trail, the crossings along it: {a, b, mid (points), j, from, to (ways, or -1)}
var shared: Array = []          # long ground that two trails share: [the later trail, first point, last point]
var known := false              # who meets whom and which tag is whose has been worked out: the map and the guide can start
var ready_ := false
var took := {}                  # milliseconds, for the tests
var guide: TrailGuide
var _grid := {}                 # 8 m squares -> [trail, point] pairs in a row
var _mat: ShaderMaterial
var _atlas: ImageTexture
var _high := 1.0
var _round := 0                 # goes up when it all starts over

func start() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://data/side.json")); if World.map_folder != "" and FileAccess.file_exists(World.map_folder + "/side.json"): d = JSON.parse_string(FileAccess.get_file_as_string(World.map_folder + "/side.json"))
	rules = {"meet": 4.2, "hint": 34.0, "fixed": {}}
	if d is Dictionary: rules.merge(d.get("marks", {}), true)
	_mat = ShaderMaterial.new(); _mat.shader = load("res://shaders/sign.gdshader"); guide = TrailGuide.new(); guide.main = main; guide.signs = self; guide.process_mode = Node.PROCESS_MODE_PAUSABLE; add_child(guide); rebuild()
## Start over, for example after the trails changed.
func rebuild() -> void:
	_round += 1; known = false; ready_ = false; guide.cur = -1; guide.chosen = -1; trails = []; crossings = []; stops = []; shared = []; _grid = {}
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

## Who meets whom is kept in data/signs.bin: `-- --signs=bake` writes it. When the trails are not the ones it was made for, it is worked out again in the background.
static func kept_at() -> String: return "res://data/signs.bin" if World.map_folder == "" else World.map_folder + "/signs.bin"
func stamp() -> int:
	var W: Dictionary = main.world.data; return hash([4, W.trails, W.get("paths"), W.landmarks, rules])
func bake() -> void: var f := FileAccess.open(kept_at(), FileAccess.WRITE); f.store_var({"stamp": _stamp, "crossings": crossings, "shared": shared, "stops": stops, "tags": trails.map(func(t): return [t.color, t.shape, t.ends])})
var _stamp := 0
var kept := false               # it came from the file
func _build(mine: int) -> void:
	var t0 := Time.get_ticks_usec(); _stamp = stamp(); var d = FileAccess.open(kept_at(), FileAccess.READ).get_var() if FileAccess.file_exists(kept_at()) and OS.get_cmdline_user_args().find("--signs=bake") < 0 else null; kept = d is Dictionary and d.get("stamp") == _stamp; took.read = (Time.get_ticks_usec() - t0) / 1000.0
	var job := WorkerThreadPool.add_task(_think); _jobs.append(job)      # sums only, away from the picture
	while not WorkerThreadPool.is_task_completed(job):
		await get_tree().process_frame
		if not job in _jobs: return      # already on another map
	WorkerThreadPool.wait_for_task_completion(job); _jobs.erase(job); took.think = (Time.get_ticks_usec() - t0) / 1000.0
	if mine != _round: return
	if kept: crossings = d.crossings; shared = d.shared; stops = d.stops; for u in trails.size(): trails[u].color = d.tags[u][0]; trails[u].shape = d.tags[u][1]; trails[u].ends = d.tags[u][2]
	known = true; _paint()
	if mine == _round: ready_ = true; built.emit()
signal built
var _jobs := []
func _exit_tree() -> void:      # going to another map while the sums still run: without waiting the game crashed
	for j in _jobs: WorkerThreadPool.wait_for_task_completion(j)
	_jobs.clear()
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

# ---------- the picture everything is printed from
const WIDE := 2048.0
const TAG_PX := Vector2(128, 160)
func _spot(u: int) -> Rect2: return Rect2(Vector2(u % 16, u / 16) * TAG_PX, TAG_PX)
func _uv(r: Rect2, in_ := 1.0) -> Rect2: r = r.grow(-in_); return Rect2(r.position / Vector2(WIDE, _high), r.size / Vector2(WIDE, _high))
func picture() -> Texture2D: return _atlas
func _paint() -> void:
	_high = (trails.size() - 1) / 16 * TAG_PX.y + TAG_PX.y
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

# ---------- a tag to put on a sign in the world
func plate(u: int) -> MeshInstance3D:
	var s := SurfaceTool.new(); var r := _uv(_spot(u)); s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in [[-1, 1, 0, 0], [1, 1, 1, 0], [1, -1, 1, 1], [-1, 1, 0, 0], [1, -1, 1, 1], [-1, -1, 0, 1]]: s.set_normal(Vector3.BACK); s.set_color(Color(1, 1, 1, 0.02)); s.set_uv(r.position + r.size * Vector2(k[2], k[3])); s.set_uv2(Vector2.ZERO); s.add_vertex(Vector3(k[0] * TAG.x, k[1] * TAG.y, 0) * 0.29)
	var i := MeshInstance3D.new(); i.mesh = s.commit(); i.material_override = _mat; return i
