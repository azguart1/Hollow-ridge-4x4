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
func next() -> Dictionary:
	if cur < 0 or away > 12.0: return {}
	var R: PackedFloat32Array = signs.trails[cur].run; var best := {}; var most: float = signs.rules.hint
	for q in signs.stops[cur]:
		if q.from < 0 or q.to < 0: continue
		var to := (R[q.mid] - s()) * dir; var over := (R[q.b] - s()) if dir > 0 else (s() - R[q.a])
		if to < most and over > 2.0 and to > -4.0 and (best.is_empty() or to < best.in): best = {"in": to, "j": q.j, "turn": signs.turn(q.j, q.from if dir > 0 else q.to, q.to if dir > 0 else q.from)}
	return best
func hint() -> String:
	if cur < 0 or away > 12.0: return ""
	var n := next()
	if not n.is_empty(): return "%s: %s" % [signs.trails[cur].name, TrailSigns.say_turn(n.turn)]
	var e: String = signs.trails[cur].ends[int(dir > 0)].get_slice(",", 0)
	if left() < 30.0 and not signs.trails[cur].big: return "Ends at " + e if e != "the end" else "Ends here"
	return ""

## The strip under the compass. Returns how much room it took.
func draw(h: Hud, x: float, y: float, yaw: float) -> float:
	if not on(): return 0.0
	var f := ThemeDB.fallback_font; var p: Vector3 = main.net.haul.focus().global_position
	if note_left > 0.0: h.txt(Vector2(x, y + (62 if cur >= 0 else 20)), note, 17, Color(Hud.INK, clampf(note_left, 0.0, 1.0) * 0.85))
	if cur < 0 or not signs.known or signs.picture() == null: return 0.0 if note_left <= 0.0 else 26.0
	var t: Dictionary = signs.trails[cur]; var said := hint(); var far := away > 12.0; var more := "%d m away" % roundi(TrailSigns.flat(aim(), p)) if far else said
	if more == "" and not t.big and main.side.at == t.i: more = "%d%% done" % roundi(minf(main.side.share(), 1.0) * 100)
	if more == "": more = SideTrails.GRADE[t.stars]
	var n := next()      # before a crossing the arrow is the one on the board
	if not n.is_empty(): more = TrailSigns.say_turn(n.turn).capitalize().replace(" On", " on").replace(" Left", " left").replace(" Right", " right") + (" in %d m" % (roundi(n.in / 5.0) * 5) if n.in > 9.0 else " here")
	var hot := said != "" and not far; var w1 := f.get_string_size(t.name, 0, -1, 21).x; var w := maxf(w1, f.get_string_size(more, 0, -1, 17).x + 20.0) + 114.0; var a := x - w * 0.5; h.draw_rect(Rect2(a, y, w, 46), Color(0.04, 0.05, 0.05, 0.62))
	h.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS; signs.draw_tag(h, Vector2(a + 22, y + 23), 42.0, cur)
	h.draw_string(f, Vector2(a + 46, y + 20), t.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Hud.INK); h.draw_colored_polygon(Transform2D(0.0, Vector2.ONE * 6.5, 0.0, Vector2(a + 53, y + 34)) * SideTrails.shape(t.stars), SideTrails.COLOR[t.stars].lightened(0.15)); h.draw_string(f, Vector2(a + 66, y + 40), more, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Hud.AMB if hot else Color(Hud.INK, 0.8))
	var q := aim() - p; var c := Vector2(a + w - 27, y + 23); h.draw_circle(c, 20, Color(0.1, 0.12, 0.11, 0.9)); h.draw_colored_polygon(Transform2D(n.turn if not n.is_empty() and n.in > 4.0 else wrapf(atan2(q.x, -q.z) - yaw, -PI, PI), Vector2.ONE * 15.0, 0.0, c) * TrailSigns.ARROW, Hud.AMB if hot else Hud.INK)
	if far: signs.draw_tag(h, Vector2(x + clampf(wrapf(atan2(q.x, -q.z) - yaw, -PI, PI), -1.0, 1.0) * 250, 36), 26.0, cur)      # on the compass too
	return 52.0 + (18.0 if note_left > 0.0 else 0.0)
