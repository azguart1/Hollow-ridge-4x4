class_name MapView
extends Control
var main
var tex: Texture2D
func _r() -> Rect2:
	var s := minf(size.y - 60, size.x - 460); return Rect2(40, 30, s, s)
func to(p: Vector3) -> Vector2:
	var r := _r(); return r.position + Vector2(p.x + main.world.half, p.z + main.world.half) / (main.world.half * 2) * r.size
var aim := Vector2(0.5, 0.5)     # the controller's crosshair, 0 to 1 across the map
func _ready() -> void:
	if main.world.flat: var i := Image.create(8, 8, false, Image.FORMAT_RGB8); i.fill(Color(0.3, 0.38, 0.2)); tex = ImageTexture.create_from_image(i)
	else: tex = load("res://data/map.png") if not main.world.big else main.world.map_picture()
	var p: Vector3 = main.truck.global_position; aim = Vector2(p.x + main.world.half, p.z + main.world.half) / (main.world.half * 2); texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
func _process(dt: float) -> void:
	if main.using_pad:
		var v := Vector2(main.axis(JOY_AXIS_LEFT_X, 0.15), main.axis(JOY_AXIS_LEFT_Y, 0.15))
		v += Vector2(float(main.held(JOY_BUTTON_DPAD_RIGHT)) - float(main.held(JOY_BUTTON_DPAD_LEFT)), float(main.held(JOY_BUTTON_DPAD_DOWN)) - float(main.held(JOY_BUTTON_DPAD_UP))) * 0.5
		aim = (aim + v * v.length() * dt * 0.3).clamp(Vector2.ZERO, Vector2.ONE)
	queue_redraw()
var jumping := false            # opened from the dev tools: a click takes us there
func mark(at: Vector2) -> void:
	if jumping: var g_: Vector2 = at * main.world.half * 2 - Vector2.ONE * main.world.half; DevTools.jump(main, Vector3(g_.x, main.world.height(g_.x, g_.y), g_.y), main.truck.global_rotation.y); main.snd.click.play(); main.menu.shut(); return
	var best := {}; var near := 19.0      # on or next to an objective: follow that one
	for j in main.jobs.open(): var d := (to(main.jobs.of(j).spot(j)) - (_r().position + at * _r().size)).length(); if d < near: near = d; best = j
	if not best.is_empty(): main.waypoint = null; main.signs.guide.follow(-1); main.jobs.track(0 if main.jobs.tracked == best.id else best.id); main.snd.click.play(); return
	if main.world.bare: var b_: Vector2 = at * main.world.half * 2 - Vector2.ONE * main.world.half; main.look.jump(b_.x, b_.y); main.menu.back(); return      # just looking around: go there
	main.jobs.track(0); var g: TrailGuide = main.signs.guide; var u := trail_under()      # on a trail: that one leads the way
	if u >= 0: main.waypoint = null; g.follow(-1 if g.chosen == u else u); main.snd.click.play(); return
	g.follow(-1); var q: Vector2 = at * main.world.half * 2 - Vector2.ONE * main.world.half; main.waypoint = Vector3(q.x, main.world.height(q.x, q.y), q.y); main.snd.click.play()
func clear() -> void: main.waypoint = null; main.jobs.track(0); main.signs.guide.follow(-1)
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		var r := _r()
		if e.button_index != MOUSE_BUTTON_LEFT and jumping: return
		if e.button_index == MOUSE_BUTTON_RIGHT or not r.has_point(e.position): clear(); return
		mark((e.position - r.position) / r.size)
func t(p: Vector2, s: String, z := 17, c := Color(0.97, 0.94, 0.86)) -> void:
	draw_string_outline(ThemeDB.fallback_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 6, Color(0, 0, 0, 0.75)); draw_string(ThemeDB.fallback_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)
func _draw() -> void:
	var r := _r(); draw_texture_rect(tex, r, false); draw_rect(r, Color(0.8, 0.7, 0.5), false, 3)
	var d: Dictionary = main.world.data; var camp := to(Vector3(d.camp[0], 0, d.camp[2])); draw_rect(Rect2(camp - Vector2(7, 7), Vector2(14, 14)), Color(1, 0.75, 0.3))
	if main.world.bare: t(camp + Vector2(12, 6), "Camp"); _plain(r); return
	if main.world.big: _roads()
	_trails()
	for i in d.trails.size(): number(to(main.starts[i]), i)
	for l in d.landmarks:
		if main.save.found.has(l.name): var p := to(Vector3(l.pos[0], 0, l.pos[2])); draw_circle(p, 5, Color(0.6, 0.95, 1)); t(p + Vector2(9, 5), l.name, 14)
	t(camp + Vector2(-20, -13), "Camp"); _trail_card(); _jobs()
	var g = main.target() if main.trail >= 0 or main.waypoint != null else null      # objectives have their own marks
	if g != null: var p := to(g); draw_arc(p, 11, 0, TAU, 24, Color(1, 0.2, 0.1), 3); draw_circle(p, 4, Color(1, 0.2, 0.1))
	for id in main.net.ghosts:
		var o := to(main.net.ghosts[id].global_position); draw_circle(o, 8, Color.BLACK); draw_circle(o, 6, main.net.color(id)); t(o + Vector2(11, 5), main.net.who(id), 15, main.net.color(id))
	for o in [[main.net.haul.mine, "Trailer"], [main.net.haul.parked, "Parked truck"]]:      # ours, when we are not with them
		if o[0] and o[0].global_position.distance_to(main.truck.global_position) > 40.0: var p := to(o[0].global_position); draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color(0.95, 0.93, 0.85)); t(p + Vector2(9, 5), o[1], 14)
	var tp := to(main.net.haul.focus().global_position); var f: Vector3 = -main.net.haul.focus().global_basis.z; var a := atan2(f.x, -f.z); draw_set_transform(tp, a); draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(9, 10), Vector2(0, 5), Vector2(-9, 10)]), Color.WHITE); draw_set_transform(Vector2.ZERO)
	if main.using_pad:
		var c := r.position + aim * r.size
		for w in [[7.0, Color(0, 0, 0, 0.8)], [3.0, Color.WHITE]]:
			for d2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]: draw_line(c + d2 * 7, c + d2 * 22, w[1], w[0])
	var x := r.end.x + 34; t(Vector2(x, 62), "Proving ground" if main.world.flat else "Hollow Ridge" if not main.world.big else "Big map", 32, Color(1, 0.86, 0.6)); var y := 96
	for i in d.trails.size():
		var medal := int(main.save.trails.get(d.trails[i].name, {}).get("medal", 0)); number(Vector2(x + 9, y - 6), i)
		t(Vector2(x + 28, y), d.trails[i].name, 18); t(Vector2(x + 190, y), "★".repeat(int(d.trails[i].stars)), 15, Color(1, 0.7, 0.35)); t(Vector2(x + 262, y), _ways_left(i) if medal == 0 else "%s   %s" % [["", "Bronze", "Silver", "Gold"][medal], _ways_left(i)], 16, Color(0.75, 0.9, 0.6)); y += 27
	y += 22; t(Vector2(x, y), "Going on now", 23, Color(1, 0.86, 0.6)); y += 30; var J: Jobs = main.jobs; var over := _over()
	for j in J.open():
		var L: JobType = J.of(j); var mine: bool = j.id == J.tracked; var hot: bool = over == j.id; var c: Color = L.def.color
		if mine or hot: draw_rect(Rect2(x - 8, y - 20, r.position.x + size.x - x - 60, 46), Color(c, 0.2 if mine else 0.1))
		badge(Vector2(x + 9, y - 5), L, 10.0); t(Vector2(x + 28, y), L.title(j), 18, Color.WHITE if mine or hot else Color(0.97, 0.94, 0.86)); t(Vector2(x + 28, y + 19), "$%d   %s   %s" % [J.quote(j), _far(Jobs.flat(L.spot(j), main.truck.global_position)), L.about(j)], 14, Color(c.lerp(Color.WHITE, 0.35), 0.95)); y += 49
	if J.open().is_empty(): t(Vector2(x, y), "Quiet for now. Something will come up", 17, Color(0.8, 0.8, 0.75)); y += 30
	var foot := r.end.y - 72
	if main.using_pad: t(Vector2(x, foot - 24), "Left stick: move", 16)
	var kx := x      # what the colours mean
	for k in 3 if d.trails.size() + main.side.list.size() > 0 else 0: draw_line(Vector2(kx, foot + 67), Vector2(kx + 22, foot + 67), PLAIN[[1, 2, 3][k]], 5.0); t(Vector2(kx + 29, foot + 72), ["Easy", "Medium", "Hard"][k], 15); kx += 105
	if jumping: t(Vector2(x, foot), "%s: teleport there" % main.say("Click", "A"), 20, Color(1, 0.7, 0.35)); t(Vector2(x, foot + 24), "%s: close" % main.say("M or Esc", "B"), 16); return
	t(Vector2(x, foot), ("%s: follow an objective or a trail, or set a marker" if main.side.list.size() + d.trails.size() > 0 else "%s: follow an objective, or set a marker") % main.say("Click", "A"), 16); t(Vector2(x, foot + 24), "%s: clear    %s: close" % [main.say("Right click", "X"), main.say("M or Esc", "B")], 16); t(Vector2(x, foot + 48), "Places found: %d of %d" % [main.save.found.size(), d.landmarks.size()] + ("     Side trails done: %d of %d" % [main.side.count(), main.side.list.size()] if main.side.list.size() > 0 else ""), 16, Color(0.6, 0.95, 1))
func _far(m: float) -> String: return "%d m" % roundi(m) if not main.world.big or m < 1000.0 else "%.1f km" % (m / 1000.0)
## The roads of a big map, one plain color, and the names of its regions, quietly.
const ROADS := ["highway", "dirt"]
var _road_lines := []
var _road_for := Rect2()
func _roads() -> void:
	if _road_for != _r():
		_road_for = _r(); _road_lines = []
		for r in main.world.roads():
			if not r.kind in ROADS: continue      # a finished trail is a road too, and is drawn with the trails
			var l := PackedVector2Array()
			for k in range(0, r.pts.size(), 4): l.append(to(Vector3(r.pts[k][0], 0, r.pts[k][2])))
			l.append(to(Vector3(r.pts[-1][0], 0, r.pts[-1][2]))); _road_lines.append([l, 1.0 if r.kind == "highway" else 0.0])
	for l in _road_lines: draw_polyline(l[0], Color(0.1, 0.08, 0.05, 0.6), 4.0 + l[1], true)
	for l in _road_lines: draw_polyline(l[0], Color(0.93, 0.87, 0.72), 2.0 + l[1], true)
	for g in main.world.info.regions: var p := to(Vector3(g.at[0], 0, g.at[1])); t(p - Vector2(ThemeDB.fallback_font.get_string_size(g.name, 0, -1, 14).x * 0.5, 0), g.name, 14, Color(0.97, 0.94, 0.86, 0.6))
## A bare map: only the names of the places and what can be done here.
func _plain(r: Rect2) -> void:
	for g in main.world.info.regions: var p := to(Vector3(g.at[0], 0, g.at[1])); t(p - Vector2(ThemeDB.fallback_font.get_string_size(g.name, 0, -1, 17).x * 0.5, 0), g.name, 17)
	var tp := to(main.truck.global_position); var f: Vector3 = -main.truck.global_basis.z; draw_set_transform(tp, atan2(f.x, -f.z)); draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(9, 10), Vector2(0, 5), Vector2(-9, 10)]), Color.WHITE); draw_set_transform(Vector2.ZERO)
	if main.using_pad: draw_arc(r.position + aim * r.size, 12, 0, TAU, 24, Color.WHITE, 3)
	var x := r.end.x + 34; t(Vector2(x, 62), str(main.world.info.name), 32, Color(1, 0.86, 0.6)); t(Vector2(x, 96), "The roads are in. Trails and jobs come later.", 17)
	t(Vector2(x, r.end.y - 48), "%s: put the truck there" % main.say("Click", "A"), 16); t(Vector2(x, r.end.y - 24), "%s: close" % main.say("M or Esc", "B"), 16); t(Vector2(x, r.end.y), "F8: fly", 16)
## The trails, plain: the colour only says how hard, a light edge that it has been driven. The big ones are the roads of the picture, with a number.
const PLAIN := [Color.WHITE, Color(0.36, 0.82, 0.4), Color(1.0, 0.63, 0.18), Color(0.92, 0.2, 0.15), Color(0.92, 0.2, 0.15)]
var _lines := []
var _lines_for := Rect2()
func number(p: Vector2, i: int) -> void: draw_circle(p, 9, Color(1, 0.42, 0.06)); draw_string(ThemeDB.fallback_font, p + Vector2(-4, 5), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.BLACK)
func lay() -> void:
	_lines_for = _r(); _lines = []
	for a in main.signs.trails:
		var l := PackedVector2Array()
		for k in range(0, a.pts.size(), 2): l.append(to(a.pts[k]))
		l.append(to(a.pts[-1])); _lines.append(l)
func _trails() -> void:
	var S: TrailSigns = main.signs; var r := _r()
	if not S.known: return      # still being worked out
	if _lines_for != r or _lines.size() != S.trails.size(): lay()
	var hot := trail_under(); var mine: int = S.guide.chosen
	for pass_ in 2:
		for u in _lines.size():
			var a: Dictionary = S.trails[u]; var on: bool = u == hot or u == mine
			if a.big and not on: continue      # its road is on the picture
			if pass_ == 0: draw_polyline(_lines[u], Color.WHITE if on else Color(1, 0.95, 0.75, 0.95) if main.side.done(a.i) > 0 else Color(0, 0, 0, 0.45), 7.5 if on else 5.2, true)
			else: draw_polyline(_lines[u], PLAIN[a.stars], 4.2 if on else 3.0, true)
func _trail_card() -> void:
	var S: TrailSigns = main.signs; var hot := trail_under(); var r := _r()
	if hot < 0 or hot >= _lines.size(): return
	var a: Dictionary = S.trails[hot]; var q := r.position + aim * r.size if main.using_pad else get_local_mouse_position(); var p := q + Vector2(24, -34); p.x = p.x if p.x < r.end.x - 292 else q.x - 316; p.y = maxf(p.y, r.position.y + 26)
	var worth: String = _ways_left(a.i) if a.big else main.side.left(a.i)
	draw_rect(Rect2(p + Vector2(-8, -22), Vector2(294, 72)), Color(0.04, 0.05, 0.05, 0.88)); draw_line(p + Vector2(4, -10), p + Vector2(4, 40), PLAIN[a.stars], 6.0); t(p + Vector2(18, 0), a.name, 19); t(p + Vector2(18, 21), "%s   %d m   %s" % [SideTrails.GRADE[a.stars], roundi(S.length(hot) / 10.0) * 10, worth], 14, Color(0.9, 0.9, 0.82)); t(p + Vector2(18, 40), "%s: %s" % [main.say("Click", "A"), "teleport here" if jumping else "stop following" if S.guide.chosen == hot else "follow it"], 14, Color(1, 0.78, 0.4))
## What each way of a big trail pays now, or the one that is still to do.
func _ways_left(i: int) -> String:
	var name_: String = main.world.data.trails[i].name; var on := Pay.trail(main.world, main.save, i, 3); var back := Pay.trail(main.world, main.save, i, 3, ["reverse"]); var a := Pay.medal_of(main.save, name_, false); var b := Pay.medal_of(main.save, name_, true)
	return "$%d + $%d" % [on, back] if (a > 0) == (b > 0) else "back $%d" % back if b == 0 else "start $%d" % on
## The trail under the mouse or the crosshair, or -1.
func trail_under() -> int:
	if _over() != 0: return -1
	var q := _r().position + aim * _r().size if main.using_pad else get_local_mouse_position(); var near := 7.0; var out := -1
	for u in _lines.size(): if main.signs.trails[u].big and to(main.starts[main.signs.trails[u].i]).distance_to(q) < 12.0: return u
	for i in _lines.size():
		for k in range(1, _lines[i].size()): var e := Geometry2D.get_closest_point_to_segment(q, _lines[i][k - 1], _lines[i][k]).distance_to(q); if e < near: near = e; out = i
	return out
## A round mark with the letter of its kind.
func badge(p: Vector2, L: JobType, big: float) -> void:
	draw_circle(p, big + 2.0, Color(0, 0, 0, 0.8)); draw_circle(p, big, L.def.color); var z := int(big * 1.45); var w := ThemeDB.fallback_font.get_string_size(L.def.mark, 0, -1, z).x; draw_string(ThemeDB.fallback_font, p + Vector2(-w * 0.5, z * 0.36), L.def.mark, HORIZONTAL_ALIGNMENT_LEFT, -1, z, Color.BLACK)
## The objective under the mouse or the crosshair, or 0.
func _over() -> int:
	var at := _r().position + aim * _r().size if main.using_pad else get_local_mouse_position(); var near := 19.0; var id := 0
	for j in main.jobs.open(): var d := (to(main.jobs.of(j).spot(j)) - at).length(); if d < near: near = d; id = j.id
	return id
func _jobs() -> void:
	var J: Jobs = main.jobs; var scale_: float = _r().size.x / (main.world.half * 2.0)
	for j in J.open():
		var L: JobType = J.of(j); var p := to(L.spot(j)); var c: Color = L.def.color; var big := 10.0 if j.id == J.tracked else 8.5
		if L.circle(j) > 0.0: var q: float = maxf(L.circle(j) * scale_, 15.0); draw_circle(p, q, Color(c, 0.16)); draw_arc(p, q, 0, TAU, 40, Color(c, 0.9), 2.0, true)
		if j.id == J.tracked:
			draw_arc(p, big + 6.0, 0, TAU, 32, Color.WHITE, 2.5, true)
			if L.def.logic == "supply" and Jobs.flat(L.spot(j), Jobs.vec(j.to)) > 20.0: var e := to(Jobs.vec(j.to)); draw_dashed_line(p, e, Color(c, 0.8), 2.0, 7.0); draw_arc(e, 7, 0, TAU, 24, c, 2.5, true)
		badge(p, L, big)
