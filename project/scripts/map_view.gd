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
	tex = load("res://data/map.png") if not main.world.bare else main.world.map_picture()
	var p: Vector3 = main.truck.global_position; aim = Vector2(p.x + main.world.half, p.z + main.world.half) / (main.world.half * 2); texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
func _process(dt: float) -> void:
	if main.using_pad:
		var v := Vector2(main.axis(JOY_AXIS_LEFT_X, 0.15), main.axis(JOY_AXIS_LEFT_Y, 0.15))
		v += Vector2(float(main.held(JOY_BUTTON_DPAD_RIGHT)) - float(main.held(JOY_BUTTON_DPAD_LEFT)), float(main.held(JOY_BUTTON_DPAD_DOWN)) - float(main.held(JOY_BUTTON_DPAD_UP))) * 0.5
		aim = (aim + v * v.length() * dt * 0.3).clamp(Vector2.ZERO, Vector2.ONE)
	queue_redraw()
var jumping := false            # opened from the dev tools: a click takes us there
func mark(at: Vector2) -> void:
	if jumping: var g_: Vector2 = at * main.world.half * 2 - Vector2.ONE * main.world.half; DevTools.jump(main, Vector3(g_.x, main.world.height(g_.x, g_.y), g_.y), main.truck.global_rotation.y); main.snd.click.play(); main.menu.back(); return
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
	_trails()
	for i in d.trails.size(): main.signs.draw_tag(self, to(main.starts[i]), 30.0, i)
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
	var x := r.end.x + 34; t(Vector2(x, 62), "Hollow Ridge", 32, Color(1, 0.86, 0.6)); var y := 96
	for i in d.trails.size():
		var medal := int(main.save.trails.get(d.trails[i].name, {}).get("medal", 0)); main.signs.draw_tag(self, Vector2(x + 9, y - 6), 27.0, i)
		t(Vector2(x + 28, y), d.trails[i].name, 18); t(Vector2(x + 190, y), "★".repeat(int(d.trails[i].stars)), 15, Color(1, 0.7, 0.35)); t(Vector2(x + 262, y), _ways_left(i) if medal == 0 else "%s   %s" % [["", "Bronze", "Silver", "Gold"][medal], _ways_left(i)], 16, Color(0.75, 0.9, 0.6)); y += 27
	y += 22; t(Vector2(x, y), "Going on now", 23, Color(1, 0.86, 0.6)); y += 30; var J: Jobs = main.jobs; var over := _over()
	for j in J.open():
		var L: JobType = J.of(j); var mine: bool = j.id == J.tracked; var hot: bool = over == j.id; var c: Color = L.def.color
		if mine or hot: draw_rect(Rect2(x - 8, y - 20, r.position.x + size.x - x - 60, 46), Color(c, 0.2 if mine else 0.1))
		badge(Vector2(x + 9, y - 5), L, 10.0); t(Vector2(x + 28, y), L.title(j), 18, Color.WHITE if mine or hot else Color(0.97, 0.94, 0.86)); t(Vector2(x + 28, y + 19), "$%d   %d m   %s" % [J.quote(j), roundi(Jobs.flat(L.spot(j), main.truck.global_position)), L.about(j)], 14, Color(c.lerp(Color.WHITE, 0.35), 0.95)); y += 49
	if J.open().is_empty(): t(Vector2(x, y), "Quiet for now. Something will come up", 17, Color(0.8, 0.8, 0.75)); y += 30
	var foot := r.end.y - 72
	if main.using_pad: t(Vector2(x, foot - 24), "Left stick: move", 16)
	var kx := x      # what the small marks next to the tags mean
	for k in [1, 2, 3, 4]: draw_colored_polygon(Transform2D(0.0, Vector2.ONE * 7.0, 0.0, Vector2(kx + 7, foot + 67)) * SideTrails.shape(k), SideTrails.COLOR[k].lightened(0.15)); t(Vector2(kx + 20, foot + 72), SideTrails.GRADE[k], 15); kx += 92
	if jumping: t(Vector2(x, foot), "%s: teleport there" % main.say("Click", "A"), 20, Color(1, 0.7, 0.35)); t(Vector2(x, foot + 24), "%s: close" % main.say("M or Esc", "B"), 16); return
	t(Vector2(x, foot), "%s: follow an objective or a trail, or set a marker" % main.say("Click", "A"), 16); t(Vector2(x, foot + 24), "%s: clear    %s: close" % [main.say("Right click", "X"), main.say("M or Esc", "B")], 16); t(Vector2(x, foot + 48), "Places found: %d of %d     Side trails done: %d of %d" % [main.save.found.size(), d.landmarks.size(), main.side.count(), main.side.list.size()], 16, Color(0.6, 0.95, 1))
## A bare map: only the names of the places and what can be done here.
func _plain(r: Rect2) -> void:
	for g in main.world.info.regions: var p := to(Vector3(g.at[0], 0, g.at[1])); t(p - Vector2(ThemeDB.fallback_font.get_string_size(g.name, 0, -1, 17).x * 0.5, 0), g.name, 17)
	var tp := to(main.truck.global_position); var f: Vector3 = -main.truck.global_basis.z; draw_set_transform(tp, atan2(f.x, -f.z)); draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(9, 10), Vector2(0, 5), Vector2(-9, 10)]), Color.WHITE); draw_set_transform(Vector2.ZERO)
	if main.using_pad: draw_arc(r.position + aim * r.size, 12, 0, TAU, 24, Color.WHITE, 3)
	var x := r.end.x + 34; t(Vector2(x, 62), str(main.world.info.name), 32, Color(1, 0.86, 0.6)); t(Vector2(x, 96), "Only the ground so far. No trails or jobs yet.", 17)
	t(Vector2(x, r.end.y - 48), "%s: put the truck there" % main.say("Click", "A"), 16); t(Vector2(x, r.end.y - 24), "%s: close" % main.say("M or Esc", "B"), 16); t(Vector2(x, r.end.y), "F8: fly", 16)
## Every trail in the colour of its tag, with the tag on it. The small mark beside a tag says how hard, a tick that it has been driven.
var _lines := []
var _dash := []                 # and where two trails share the ground, the other one shows through in stripes: [trail, line]
var _spots := []                # [trail, place] for each tag
var _lines_for := Rect2()
func _lay(S: TrailSigns, r: Rect2) -> void:
	_lines_for = r; _lines = []; _spots = []; _dash = []; var taken := []
	for u in S.trails.size(): if S.trails[u].big: taken.append(to(main.starts[u]))
	for a in S.trails:
		var l := PackedVector2Array()
		for k in range(0, a.pts.size(), 1 if a.big else 2): l.append(to(a.pts[k]))
		l.append(to(a.pts[-1])); _lines.append(l)
	for q in S.shared:
		var under_ := {}
		for k in range(q[1], q[2] + 1): for v in S.near(S.point(q[0], k), 5.0): if v < q[0]: under_[v] = under_.get(v, 0) + 1
		if under_.is_empty(): continue
		var v: int = under_.keys().reduce(func(a, b): return a if under_[a] >= under_[b] else b); var n := 4 if S.trails[q[0]].big else 7
		for k in range(q[1], q[2] - n / 2, n):
			var l := PackedVector2Array(); for e in n / 2 + 1: l.append(to(S.point(q[0], k + e)))
			_dash.append([v, l])
	for u in S.trails.size():      # where there is most room for them
		var n: int = clampi(roundi(S.length(u) / 700.0), 1, 5); var l: PackedVector2Array = _lines[u]
		for q in n:
			var best := -1.0; var at := Vector2.ZERO
			for k in range(l.size() * q / n, l.size() * (q + 1) / n, 2):
				var d := 60.0
				for o in taken: d = minf(d, l[k].distance_to(o))
				var mid := 1.0 - absf((k - l.size() * q / n) / float(l.size() / n) - 0.5)
				if d + mid * 12.0 > best: best = d + mid * 12.0; at = l[k]
			taken.append(at); _spots.append([u, at])
func _trails() -> void:
	var S: TrailSigns = main.signs; var r := _r()
	if not S.known: return      # still being worked out
	if _lines_for != r or _lines.size() != S.trails.size(): _lay(S, r)
	var hot := trail_under(); var mine := S.guide.chosen if S.guide.chosen >= 0 else -1
	for pass_ in 2:
		for u in _lines.size():
			var c: Color = TrailSigns.COLORS[S.trails[u].color]; var big := 1.5 if S.trails[u].big else 0.0; var up := 1.6 if u == hot or u == mine else 0.0
			if pass_ == 0: draw_polyline(_lines[u], Color(1, 0.6, 0.15) if u == mine else Color.WHITE if u == hot else Color(1, 1, 1, 0.75) if S.trails[u].color > 3 else Color(0, 0, 0, 0.6), 5.0 + big + up * 2.4, true)
			else: draw_polyline(_lines[u], c, 2.8 + big + up, true)
	for q in _dash: draw_polyline(q[1], TrailSigns.COLORS[S.trails[q[0]].color], 4.4, true)
	for q in _spots:
		var t_: Dictionary = S.trails[q[0]]; var on: bool = q[0] == hot or q[0] == mine; var h := (27.0 if t_.big else 23.0) + (7.0 if on else 0.0); S.draw_tag(self, q[1], h, q[0])
		if not t_.big:
			draw_colored_polygon(Transform2D(0.0, Vector2.ONE * 6.6, 0.0, q[1] + Vector2(h * 0.4 + 5, -h * 0.25)) * SideTrails.shape(t_.stars), Color.BLACK); draw_colored_polygon(Transform2D(0.0, Vector2.ONE * 5.0, 0.0, q[1] + Vector2(h * 0.4 + 5, -h * 0.25)) * SideTrails.shape(t_.stars), SideTrails.COLOR[t_.stars].lightened(0.15))
			if main.side.done(t_.i) == 0: continue      # amber: one way done, green: both
			var e: Vector2 = q[1] + Vector2(h * 0.4 + 1, h * 0.28)
			for w in [[5.0, Color.BLACK], [2.4, Color(0.6, 1, 0.6) if main.side.both(t_.i) else Color(1, 0.75, 0.3)]]: draw_polyline(PackedVector2Array([e, e + Vector2(3.5, 3.5), e + Vector2(10, -4.5)]), w[1], w[0], true)
func _trail_card() -> void:
	var S: TrailSigns = main.signs; var hot := trail_under(); var r := _r()
	if hot < 0 or hot >= _lines.size(): return
	var a: Dictionary = S.trails[hot]; var q := r.position + aim * r.size if main.using_pad else get_local_mouse_position(); var p := q + Vector2(24, -34); p.x = p.x if p.x < r.end.x - 292 else q.x - 316; p.y = maxf(p.y, r.position.y + 26)
	var worth: String = _ways_left(a.i) if a.big else main.side.left(a.i)
	draw_rect(Rect2(p + Vector2(-8, -22), Vector2(294, 72)), Color(0.04, 0.05, 0.05, 0.88)); S.draw_tag(self, p + Vector2(20, 14), 52.0, hot); t(p + Vector2(50, 0), a.name, 19); t(p + Vector2(50, 21), "%s   %d m   %s" % [SideTrails.GRADE[a.stars], roundi(S.length(hot) / 10.0) * 10, worth], 14, Color(0.9, 0.9, 0.82)); t(p + Vector2(50, 40), "%s: %s" % [main.say("Click", "A"), "teleport here" if jumping else "stop following" if S.guide.chosen == hot else "follow it"], 14, Color(1, 0.78, 0.4))
## What each way of a big trail pays now, or the one that is still to do.
func _ways_left(i: int) -> String:
	var name_: String = main.world.data.trails[i].name; var on := Pay.trail(main.world, main.save, i, 3); var back := Pay.trail(main.world, main.save, i, 3, ["reverse"]); var a := Pay.medal_of(main.save, name_, false); var b := Pay.medal_of(main.save, name_, true)
	return "$%d + $%d" % [on, back] if (a > 0) == (b > 0) else "back $%d" % back if b == 0 else "start $%d" % on
## The trail under the mouse or the crosshair, or -1.
func trail_under() -> int:
	if _over() != 0: return -1
	var q := _r().position + aim * _r().size if main.using_pad else get_local_mouse_position(); var near := 7.0; var out := -1
	for o in _spots: if o[1].distance_to(q) < 12.0: return o[0]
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
