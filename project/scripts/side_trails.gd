class_name SideTrails
extends Node3D
## The narrow trails through the hills. They can be driven either way, whenever you like: there is no start button and no clock.
## The trails come from data/world.json ("paths", made by tools/sidegen.py), the numbers from data/side.json.
## Each PC keeps track of its own driving. Useful from outside: list, at (the one we are on, or -1), share(), done(i).

const COLOR := [Color.WHITE, Color(0.3, 0.8, 0.35), Color(0.25, 0.55, 1.0), Color(1.0, 0.6, 0.1), Color(0.9, 0.16, 0.12)]
const GRADE := ["", "Easy", "Medium", "Hard", "Extreme"]
const STEP := 5                 # every fifth point has to be driven, 10 m apart
signal driven(i: int)
var main
var list: Array = []
var pay := {"first": [100, 250, 600, 1100], "speed": [3.4, 3.0, 2.6, 2.3]}
var near := 5.0
var at := -1
var runs := {}                  # trail -> {seen: the points we have been over, away: seconds since we were on it}
var _cells := {}                # 16 m squares -> trails that pass through
var _tick := 0.0

func start() -> void:
	for f in ["res://data/side.json"] + ([World.map_folder + "/side.json"] if World.map_folder != "" else []):      # a map's own numbers go on top of ours
		var d = JSON.parse_string(FileAccess.get_file_as_string(f)) if FileAccess.file_exists(f) else null
		if not d is Dictionary: continue
		near = float(d.get("near", near)); var p = d.get("pay", {})
		if not p is Dictionary: continue
		for k in p: if not (pay.get(k) is Array and not (p[k] is Array and p[k].size() == pay[k].size())): pay[k] = p[k]      # one number where we have four, one for each star: ours stays
	list = main.world.data.get("paths", []).duplicate()      # a list of its own: map packs add to it
	for i in list.size(): _enter(i)
func _enter(i: int) -> void:
	for k in list[i].pts.size():
		var c := _cell(list[i].pts[k][0], list[i].pts[k][2])
		if not _cells.has(c): _cells[c] = {}
		if not _cells[c].has(i): _cells[c][i] = []
		_cells[c][i].append(k)
	_sign(i, false); _sign(i, true)
## Trails from map packs (editor/map_layer.gd) come after the first n, the map's own. This puts `more` in the place of those that were there.
var _extra := []
func swap_extra(n: int, more: Array) -> void:
	for s in _extra: s.free()
	list.resize(n); runs.clear(); _ways.clear(); at = -1; var was := get_child_count()
	for c in _cells: for i in _cells[c].keys(): if i >= n: _cells[c].erase(i)
	for a in more: list.append(a); _enter(list.size() - 1)
	_extra = get_children().slice(was)
static func _cell(x: float, z: float) -> Vector2i: return Vector2i(floori(x / 16.0), floori(z / 16.0))
func point(i: int, k: int) -> Vector3: var a: Array = list[i].pts[clampi(k, 0, list[i].pts.size() - 1)]; return Vector3(a[0], a[1], a[2])
func length(i: int) -> float: return (list[i].pts.size() - 1) * 2.0
func find(name_: String) -> int:
	for i in list.size(): if list[i].name == name_: return i
	return -1
func done(i: int) -> int: return int(main.save.sides.get(list[i].name, 0))
## How often we drove it one way: 1 is from its first point to its last, -1 is back. Before 0.19 nobody wrote down which way, so an old ride counts as the harder one.
func times(i: int, dir: int) -> int:
	var w = main.save.ways.get(list[i].name)
	if w is Dictionary: return int(w.get("on" if dir > 0 else "back", 0))
	return done(i) if dir == (1 if ways(i)[0] >= ways(i)[1] else -1) else 0
func both(i: int) -> bool: return times(i, 1) > 0 and times(i, -1) > 0
func count() -> int: return range(list.size()).filter(both).size()
var _ways := {}
func ways(i: int) -> Array:
	var a: Dictionary = list[i]; if not _ways.has(a.name): _ways[a.name] = Pay.ways(a.pts, int(a.stars))
	return _ways[a.name]
func part(i: int, dir: int) -> float: return ways(i)[int(dir < 0)]
## In a word, for the player: uphill, downhill or just this way.
func way_name(i: int, dir: int) -> String: var c := Pay.climb(list[i].pts); var up := (c.x - c.y) * dir; return "uphill" if up > 8.0 else "downhill" if up < -8.0 else "this way"
## What is still to be earned for the first time, for the map.
func left(i: int) -> String:
	if both(i): return "Done both ways"
	return "$%d + $%d" % [worth(i, 1), worth(i, -1)] if times(i, 1) + times(i, -1) == 0 else "One way done, $%d left" % worth(i, 1 if times(i, 1) == 0 else -1)
## The side trails under this spot, each with its nearest point: {trail: point}.
func under(p: Vector3) -> Dictionary:
	var best := {}; var out := {}; var c := _cell(p.x, p.z)
	for dx in [-1, 0, 1]:
		for dz in [-1, 0, 1]:
			var here: Dictionary = _cells.get(c + Vector2i(dx, dz), {})
			for i in here:
				for k in here[i]:
					var a: Array = list[i].pts[k]; var d := Vector2(a[0] - p.x, a[2] - p.z).length()
					if d < best.get(i, near) and absf(a[1] - p.y) < 6.0: best[i] = d; out[i] = k
	return out
func share(i := at) -> float: return 0.0 if i < 0 or not runs.has(i) else float(runs[i].seen.size()) / _need(i)
func _need(i: int) -> int: return (list[i].pts.size() - 1) / STEP + 1

func _physics_process(dt: float) -> void:
	_tick += dt
	if _tick < 0.1 or main.state != "play": return
	var gone := _tick; _tick = 0.0
	if main.trail >= 0: at = -1; runs.clear(); return      # a trail with checkpoints counts for itself
	var t: Truck = main.truck; var u := under(t.global_position)
	for i in runs.keys():
		if u.has(i): runs[i].away = 0.0
		else:
			runs[i].away += gone
			if runs[i].away > 25.0: runs.erase(i)      # left it for good
	if t.global_basis.y.y > 0.3:
		for i in u:
			if not runs.has(i): runs[i] = {"seen": {}, "away": 0.0, "from": u[i]}
			runs[i].seen[mini(roundi(float(u[i]) / STEP), _need(i) - 1)] = true
	# the one we are really on: where trails meet, the one we have been on longest
	var now := -1
	for i in u: if runs.has(i) and runs[i].seen.size() >= 3 and (now < 0 or i == at or at != now and runs[i].seen.size() > runs[now].seen.size()): now = i
	if now >= 0 and now != at: at = now; hello(at)
	elif at >= 0 and (not runs.has(at) or runs[at].away > 6.0): at = -1
	for i in u:
		if not runs.has(i): continue
		var seen: Dictionary = runs[i].seen; var n := _need(i)
		if seen.size() >= ceili(n * 0.93) and (seen.has(0) or seen.has(1)) and (seen.has(n - 1) or seen.has(n - 2)) and (u[i] < 6 or u[i] > list[i].pts.size() - 7): finish(i, 1 if u[i] > 6 else -1); return
func hello(i: int) -> void:
	if runs[i].has("told"): return
	runs[i].told = true
	var a: Dictionary = list[i]; var small := "%s   %d m   up to %d°" % [GRADE[int(a.stars)], roundi(length(i) / 10.0) * 10, int(a.steep)]
	var dir := 1 if under(main.truck.global_position).get(i, 0) >= int(runs[i].from) else -1; var way := way_name(i, dir)
	if times(i, dir) == 0: small += "   First time %s pays $%d" % [way, worth(i, dir)]
	elif times(i, -dir) == 0: small += "   Done %s. The other way still pays $%d" % [way, worth(i, -dir)]
	main.hud.toast(a.name, small, 4.0); main.snd.click.play()
func par(i: int) -> float: return length(i) / float(pay.speed[clampi(int(list[i].stars), 1, 4) - 1]) * Pay.D.par.slack / 60.0
func first(i: int, dir := 1) -> int: return int(Pay.by_stars(pay.first, int(list[i].stars)) * part(i, dir)) if times(i, dir) == 0 else 0
func worth(i: int, dir := 1) -> int: return Pay.sum(par(i) * part(i, dir), int(list[i].stars), main.jobs.sky_conds(), 2, Pay.freshness(main.save, "side", Pay.dest(list[i].name, dir < 0)), first(i, dir))
func finish(i: int, dir := 1) -> void:
	at = -1; runs.erase(i)
	var a: Dictionary = list[i]; var called := false
	for j in main.jobs.open(): if main.jobs.of(j).def.logic == "side" and j.dest == a.name: called = true; main.jobs.tell(j.id, "rode")
	var fresh := times(i, dir) == 0; var got := first(i, dir) if called else worth(i, dir)      # an objective pays for the driving itself
	main.save.ways[a.name] = {"on": times(i, 1) + int(dir > 0), "back": times(i, -1) + int(dir < 0)}
	main.save.sides[a.name] = done(i) + 1
	if got > 0: Pay.book(main.save, randi() & 0x3fffffff | 1, "side", Pay.dest(a.name, dir < 0), got)
	main.snd.fanfare.play(); main.hud.toast("%s: %s" % [a.name, "done both ways" if both(i) else "one way done"], "+$%d%s   %s" % [got, "   First time" if fresh else "", "%d of %d side trails finished" % [count(), list.size()] if both(i) else "Now drive it back the other way. It pays $%d" % worth(i, -dir)], 6.0); main.jobs.paid_up(); driven.emit(i)

# ---------- how hard: a colour and a shape, the way ski runs do it. The signs themselves are in trail_signs.gd
static func shape(stars: int) -> PackedVector2Array:
	match stars:
		1:
			var c := PackedVector2Array()
			for a in 16: c.append(Vector2(cos(a * TAU / 16), sin(a * TAU / 16)) * 0.95)
			return c
		2: return PackedVector2Array([Vector2(-0.85, -0.85), Vector2(0.85, -0.85), Vector2(0.85, 0.85), Vector2(-0.85, 0.85)])
		3: return PackedVector2Array([Vector2(0, -1.15), Vector2(0.95, 0), Vector2(0, 1.15), Vector2(-0.95, 0)])
		_: return PackedVector2Array([Vector2(-0.45, -1.15), Vector2(0, -0.45), Vector2(0.45, -1.15), Vector2(1.15, 0), Vector2(0.45, 1.15), Vector2(0, 0.45), Vector2(-0.45, 1.15), Vector2(-1.15, 0)])
func _sign(i: int, far_end: bool) -> void:
	var n: int = list[i].pts.size(); var e := n - 1 if far_end else 0; var s := -1 if far_end else 1; var stars := int(list[i].stars); var k := e + 5 * s
	var p := point(i, k); var way := (point(i, k + 2 * s) - point(i, k - 2 * s)); way.y = 0.0; way = way.normalized(); var side := way.cross(Vector3.UP)
	var q := p + side * 2.9; q.y = main.world.height(q.x, q.z); var o := Node3D.new(); o.position = q; o.rotation.y = atan2(-way.x, -way.z); o.scale = Vector3.ONE * 1.3; add_child(o)
	Boards.small(o, Vector2(1.5, 0.36), Vector3(0.12, 1.5, 0.05), 1.75)
	var m := MeshInstance3D.new(); m.mesh = badge(stars); m.position = Vector3(-0.42, 1.5, 0.09); m.material_override = TruckModel.mat(COLOR[stars], 0.6); o.add_child(m)
	var l := Label3D.new(); l.text = list[i].name; l.font_size = 64; l.pixel_size = minf(0.0034, 0.98 / maxf(l.text.length() * 34.0, 1.0)); l.outline_size = 8; l.modulate = Color(1, 0.93, 0.75); l.position = Vector3(0.24, 1.5, 0.09); o.add_child(l)
	for x in o.get_children(): if x is GeometryInstance3D: x.visibility_range_end = 150.0
static func badge(stars: int) -> ArrayMesh:
	var s := shape(stars); var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES); st.set_normal(Vector3.BACK); var ix := Geometry2D.triangulate_polygon(s)
	for t in range(0, ix.size(), 3):
		for q in [ix[t], ix[t + 1], ix[t + 2]]: st.set_normal(Vector3.BACK); st.add_vertex(Vector3(s[q].x, -s[q].y, 0) * 0.13)
	return st.commit()
