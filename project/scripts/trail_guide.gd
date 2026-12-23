class_name TrailGuide
extends Node
## Knows which trail we are on and which way it goes on, and says so under the compass. It stays with a trail until we really leave it, also where trails share the ground.
## What it follows, the first that applies: the trail run we are in, the trail picked on the map, the side trail of the objective we follow, the trail we are on.
## All of it is worked out on this PC. Useful from outside: cur (the trail, or -1), dir, hint(), follow(trail), chosen, on().

const ON := 5.0                 # this close to the middle is on the trail
const BIG_ON := 7.0
var main
var signs: TrailSigns
var cur := -1
var why := ""                   # "run", "map", "job" or "" for just being there
var chosen := -1                # picked on the map
var k := 0                      # the nearest point of the trail
var dir := 1                    # the way we go along it
var away := 0.0                 # metres from it
var note := ""                  # said once, quietly
var note_left := 0.0
var _off := 0.0
var _wrong := 0.0
var _rode := {}                 # trail -> [metres driven on it lately, seconds since]
var _last := Vector3.INF
var _tick := 0.0
var _gone := 0.0                # metres along the picked trail
var _look := 0.0

func on() -> bool: return bool(main.settings.get("guide", true))
func follow(u: int) -> void:
	chosen = u; _gone = 0.0
	if u < 0 and why == "map": cur = -1; why = ""
func _physics_process(dt: float) -> void:
	note_left -= dt; _tick += dt
	if _tick < 0.1 or main.state != "play": return
	var f: Node3D = main.net.haul.focus(); step(f.global_position, -f.global_basis.z, _tick); _tick = 0.0
func _say(s: String) -> void: note = s; note_left = 5.0
## One look at where we are. The tests call this too.
func step(p: Vector3, face: Vector3, dt: float) -> void:
	if not signs.known: return
	var moved := 0.0 if _last == Vector3.INF else TrailSigns.flat(p, _last); _last = p; if moved > 25.0: _rode.clear(); cur = -1 if why == "" else cur; moved = 0.0      # towed or put back
	var u := signs.near(p, BIG_ON)
	for v in u.keys(): if not signs.trails[v].big and u[v][1] > ON: u.erase(v)
	for v in u: var h := absf(face.normalized().dot(signs.way(v, signs.trails[v].run[u[v][0]]))); _rode[v] = [(_rode[v][0] if _rode.has(v) else 0.0) + moved * smoothstep(0.4, 0.8, h), 0.0]
	for v in _rode.keys():
		if u.has(v): continue
		_rode[v][1] += dt
		if _rode[v][1] > 3.0: _rode.erase(v)
	var want := -1; var because := ""
	if main.trail >= 0: want = main.trail; because = "run"
	elif chosen >= 0: want = chosen; because = "map"
	elif main.waypoint == null and main.jobs.tracked != 0:
		var j: Dictionary = main.jobs.job(main.jobs.tracked); var i: int = main.side.find(j.dest) if not j.is_empty() and main.jobs.of(j).def.logic == "side" else -1
		if i >= 0: want = signs.num(false, i); because = "job"
	if want >= 0:
		if cur != want: _take(want, p, face)
		why = because; _place(p, u, dt, face)
		if because == "run": dir = -1 if main.rev else 1
		elif because == "map":
			if away < BIG_ON: _gone += moved
			if away < BIG_ON and left() < 7.0 and _gone > minf(80.0, signs.length(cur) * 0.5): _say("The end of %s" % signs.trails[cur].name); chosen = -1; why = ""
		return
	if why != "": why = ""; _off = 0.0
	if cur >= 0:
		_place(p, u, dt, face)
		if u.has(cur): _off = 0.0
		else:
			_off += dt
			if away > 9.0 and _off > 0.6 or _off > 2.5: _say("You left %s" % signs.trails[cur].name); _rode.erase(cur); cur = -1; _off = 0.0
	if cur < 0:
		var best := 7.0; var at := -1
		for v in u: if _rode[v][0] > best: best = _rode[v][0]; at = v
		if at >= 0: _take(at, p, face)
func _take(v: int, p: Vector3, face: Vector3) -> void:
	cur = v; _off = 0.0; _wrong = 0.0; var m := signs.near(p, 12.0); k = m[v][0] if m.has(v) else _closest(v, p); away = TrailSigns.flat(p, signs.point(v, k)); dir = 1 if face.dot(signs.way(v, signs.trails[v].run[k])) >= 0.0 else -1
func _closest(v: int, p: Vector3) -> int:
	var P: PackedVector3Array = signs.trails[v].pts; var best := 0
	for i in range(0, P.size(), 3): if P[i].distance_squared_to(p) < P[best].distance_squared_to(p): best = i
	return best
## Where we are on it: first close to where we were, so two legs of a switchback are not mixed up.
func _place(p: Vector3, u: Dictionary, dt: float, face: Vector3) -> void:
	var P: PackedVector3Array = signs.trails[cur].pts; var best := -1; var d := 1e9
	for i in range(maxi(k - 9, 0), mini(k + 10, P.size())): var q := TrailSigns.flat(P[i], p); if q < d: d = q; best = i
	if d < 8.0: k = best; away = minf(d, minf(signs._off(cur, best, p), signs._off(cur, best - 1, p)))
	elif u.has(cur): k = u[cur][0]; away = u[cur][1]
	else:
		_look -= dt
		if _look <= 0.0: _look = 0.5; k = _closest(cur, p)
		away = TrailSigns.flat(P[k], p)
	var along := face.dot(signs.way(cur, signs.trails[cur].run[k])) * dir; _wrong = _wrong + dt if along < -0.35 else 0.0
	if _wrong > 1.0: dir = -dir; _wrong = 0.0
func s() -> float: return signs.trails[cur].run[k]
## Metres to go on the trail we are on.
func left() -> float: return signs.length(cur) - s() if dir > 0 else s()
## The spot the arrow points at: a little further along, or the trail itself when we are not on it.
func aim() -> Vector3:
	if away > 12.0: return signs.point(cur, k) if signs.trails[cur].big or away < 60.0 else _end(main.net.haul.focus().global_position)
	return signs.along(cur, clampf(s() + dir * clampf(7.0 + main.truck.linear_velocity.length() * 1.5, 9.0, 22.0), 0.0, signs.length(cur)))
func _end(p: Vector3) -> Vector3: var a := signs.point(cur, 0); var b := signs.point(cur, 99999); return a if a.distance_to(p) < b.distance_to(p) else b
## The next crossing on our way: {turn, in (metres), j}, or nothing.
## With ends, also the one where our own trail stops.
func next(ends := false) -> Dictionary:
	if cur < 0 or away > 12.0: return {}
	var R: PackedFloat32Array = signs.trails[cur].run; var best := {}; var most: float = signs.rules.hint
	for q in signs.stops[cur]:
		if (q.from if dir > 0 else q.to) < 0 or not ends and (q.to if dir > 0 else q.from) < 0: continue
		var to := (R[q.mid] - s()) * dir; var over := (R[q.b] - s()) if dir > 0 else (s() - R[q.a])
		if to < most and (over > 2.0 or ends and (q.to if dir > 0 else q.from) < 0) and to > -4.0 and (best.is_empty() or to < best.in): best = {"in": to, "j": q.j, "from": q.from if dir > 0 else q.to, "to": q.to if dir > 0 else q.from, "turn": signs.turn(q.j, q.from, q.to) if dir > 0 and q.to >= 0 else signs.turn(q.j, q.to, q.from) if dir < 0 and q.from >= 0 else 0.0}
	return best
func hint() -> String:
	if cur < 0 or away > 12.0: return ""
	var n := next()
	if not n.is_empty(): return "%s: %s" % [signs.trails[cur].name, TrailSigns.say_turn(n.turn)]
	var e: String = signs.trails[cur].ends[int(dir > 0)].get_slice(",", 0)
	if left() < 30.0 and not signs.trails[cur].big: return "Ends at " + e if e != "the end" else "Ends here"
	return ""

## Every way on from the crossing ahead, the trail we are on first: [{u, turn, ours}]
func ways_on(n: Dictionary) -> Array:
	var out := []; var C: Dictionary = signs.crossings[n.j]
	for w in C.ways.size():
		if w == n.from: continue
		for x in C.ways[w].who: out.append({"u": x[0], "turn": signs.turn(n.j, n.from, w), "ours": x[0] == cur and w == n.to})
	out.sort_custom(func(a, b): return a.ours if a.ours != b.ours else a.turn < b.turn); return out
## The card under the compass: the trail we are on, how far along we are, and at a fork where each way goes. Returns how much room it took.
const WIDE := 380.0
func draw(h: Hud, x: float, y: float, yaw: float) -> float:
	if not on(): return 0.0
	var f := ThemeDB.fallback_font; var p: Vector3 = main.net.haul.focus().global_position
	if cur < 0 or not signs.known or signs.picture() == null:
		if note_left > 0.0: h.txt(Vector2(x, y + 20), note, 17, Color(Hud.INK, clampf(note_left, 0.0, 1.0) * 0.85))
		return 0.0 if note_left <= 0.0 else 26.0
	var t: Dictionary = signs.trails[cur]; var far := away > 12.0; var n := next(true); var stop: bool = not n.is_empty() and n.to < 0; var L := signs.length(cur); var a := x - WIDE * 0.5; var list := [] if n.is_empty() else ways_on(n); var high := 66.0 + (0.0 if list.is_empty() else 30.0 + list.size() * 32.0)
	h.draw_rect(Rect2(a, y, WIDE, high), Color(0.04, 0.05, 0.05, 0.72)); h.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; signs.draw_tag(h, Vector2(a + 28, y + 32), 52.0, cur)
	var z := 25; while z > 14 and f.get_string_size(t.name, 0, -1, z).x > WIDE - 126.0: z -= 1
	h.draw_string(f, Vector2(a + 58, y + 27), t.name, HORIZONTAL_ALIGNMENT_LEFT, -1, z, Hud.INK); h.draw_colored_polygon(Transform2D(0.0, Vector2.ONE * 6.5, 0.0, Vector2(a + 65, y + 43)) * SideTrails.shape(t.stars), SideTrails.COLOR[t.stars].lightened(0.15))
	var to := left(); var more := "%d m away" % roundi(TrailSigns.flat(aim(), p)) if far else "%s, %d m to the end" % [SideTrails.GRADE[t.stars], roundi(to / 10.0) * 10] if to > 15.0 else "The end is right here"
	h.draw_string(f, Vector2(a + 78, y + 49), more, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(Hud.INK, 0.85))
	if not far:      # start, halfway, end
		var b := Rect2(a + 58, y + 56, WIDE - 120.0, 4); h.draw_rect(b, Color(1, 1, 1, 0.22)); h.draw_rect(Rect2(b.position, Vector2(b.size.x * clampf(1.0 - to / L, 0.0, 1.0), 4)), Hud.AMB)
		for q in [0.0, 0.5, 1.0]: h.draw_rect(Rect2(b.position.x + b.size.x * q - 1.5, b.position.y - 3, 3, 10), Hud.INK)
	var q := aim() - p; var way_ := wrapf(atan2(q.x, -q.z) - yaw, -PI, PI); var c := Vector2(a + WIDE - 32, y + 33); h.draw_circle(c, 24, Color(0.1, 0.12, 0.11, 0.9)); _arrow(h, c, n.turn if not n.is_empty() and not stop and n.in > 4.0 else way_, 18.0, Hud.INK if list.is_empty() else Hud.AMB)
	if not list.is_empty():
		var at := y + 66.0; h.draw_rect(Rect2(a, at, WIDE, 2), Color(Hud.AMB, 0.8)); h.draw_string(f, Vector2(a + 12, at + 22), ("Trail ends in %d m" if stop else "Fork in %d m") % (roundi(n.in / 5.0) * 5) if n.in > 7.0 else "Trail ends. From here:" if stop else "Fork", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Hud.AMB); at += 30.0
		for w in list:
			if w.ours: h.draw_rect(Rect2(a + 4, at, WIDE - 8, 30), Color(Hud.AMB, 0.2))
			_arrow(h, Vector2(a + 24, at + 15), w.turn, 12.0, Hud.AMB if w.ours else Hud.INK); signs.draw_tag(h, Vector2(a + 56, at + 15), 28.0, w.u); var o: Dictionary = signs.trails[w.u]; h.draw_colored_polygon(Transform2D(0.0, Vector2.ONE * 5.5, 0.0, Vector2(a + 82, at + 15)) * SideTrails.shape(o.stars), SideTrails.COLOR[o.stars].lightened(0.15))
			var say := TrailSigns.say_turn(w.turn); var room := WIDE - 108.0 - f.get_string_size(say, 0, -1, 15).x; z = 19; while z > 11 and f.get_string_size(o.name, 0, -1, z).x > room - 8.0: z -= 1
			h.draw_string(f, Vector2(a + 94, at + 22), o.name, HORIZONTAL_ALIGNMENT_LEFT, -1, z, Hud.INK); h.draw_string(f, Vector2(a + WIDE - 12.0 - f.get_string_size(say, 0, -1, 15).x, at + 21), say, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Hud.INK, 0.8)); at += 32.0
	if note_left > 0.0: h.txt(Vector2(x, y + high + 18), note, 17, Color(Hud.INK, clampf(note_left, 0.0, 1.0) * 0.85))
	if far: signs.draw_tag(h, Vector2(x + clampf(way_, -1.0, 1.0) * 250, 36), 26.0, cur)      # on the compass too
	return high + 6.0 + (18.0 if note_left > 0.0 else 0.0)
func _arrow(h: Hud, c: Vector2, turn: float, big: float, col: Color) -> void: h.draw_colored_polygon(Transform2D(turn, Vector2.ONE * big, 0.0, c) * TrailSigns.ARROW, col)
