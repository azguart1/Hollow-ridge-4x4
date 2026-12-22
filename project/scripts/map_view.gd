class_name MapView
extends Control
var main
var tex: Texture2D = load("res://data/map.png")
func _r() -> Rect2:
	var s := minf(size.y - 60, size.x - 460); return Rect2(40, 30, s, s)
func to(p: Vector3) -> Vector2:
	var r := _r(); return r.position + Vector2(p.x + World.HALF, p.z + World.HALF) / (World.HALF * 2) * r.size
var aim := Vector2(0.5, 0.5)     # the controller's crosshair, 0 to 1 across the map
func _ready() -> void:
	var p: Vector3 = main.truck.global_position; aim = Vector2(p.x + World.HALF, p.z + World.HALF) / (World.HALF * 2)
func _process(dt: float) -> void:
	if main.using_pad:
		var v := Vector2(main.axis(JOY_AXIS_LEFT_X, 0.15), main.axis(JOY_AXIS_LEFT_Y, 0.15))
		v += Vector2(float(main.held(JOY_BUTTON_DPAD_RIGHT)) - float(main.held(JOY_BUTTON_DPAD_LEFT)), float(main.held(JOY_BUTTON_DPAD_DOWN)) - float(main.held(JOY_BUTTON_DPAD_UP))) * 0.5
		aim = (aim + v * v.length() * dt * 0.3).clamp(Vector2.ZERO, Vector2.ONE)
	queue_redraw()
func mark(at: Vector2) -> void:
	var best := {}; var near := 19.0      # on or next to an objective: follow that one
	for j in main.jobs.open(): var d := (to(main.jobs.of(j).spot(j)) - (_r().position + at * _r().size)).length(); if d < near: near = d; best = j
	if not best.is_empty(): main.waypoint = null; main.jobs.track(0 if main.jobs.tracked == best.id else best.id); main.snd.click.play(); return
	main.jobs.track(0)
	var q := at * World.HALF * 2 - Vector2.ONE * World.HALF; main.waypoint = Vector3(q.x, main.world.height(q.x, q.y), q.y); main.snd.click.play()
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		var r := _r()
		if e.button_index == MOUSE_BUTTON_RIGHT or not r.has_point(e.position): main.waypoint = null; main.jobs.track(0); return
		mark((e.position - r.position) / r.size)
func t(p: Vector2, s: String, z := 17, c := Color(0.97, 0.94, 0.86)) -> void:
	draw_string_outline(ThemeDB.fallback_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 6, Color(0, 0, 0, 0.75)); draw_string(ThemeDB.fallback_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)
func _draw() -> void:
	var r := _r(); draw_texture_rect(tex, r, false); draw_rect(r, Color(0.8, 0.7, 0.5), false, 3)
	var d: Dictionary = main.world.data; var camp := to(Vector3(d.camp[0], 0, d.camp[2])); draw_rect(Rect2(camp - Vector2(7, 7), Vector2(14, 14)), Color(1, 0.75, 0.3)); t(camp + Vector2(12, 6), "Camp")
	_sides()
	for i in d.trails.size():
		var p := to(main.starts[i]); draw_circle(p, 8, Color(1, 0.42, 0.06)); draw_string(ThemeDB.fallback_font, p + Vector2(-4, 5), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.BLACK)
	for l in d.landmarks:
		if main.save.found.has(l.name): var p := to(Vector3(l.pos[0], 0, l.pos[2])); draw_circle(p, 5, Color(0.6, 0.95, 1)); t(p + Vector2(9, 5), l.name, 14)
	_jobs()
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
		var medal := int(main.save.trails.get(d.trails[i].name, {}).get("medal", 0)); draw_circle(Vector2(x + 9, y - 6), 9, Color(1, 0.42, 0.06)); draw_string(ThemeDB.fallback_font, Vector2(x + 5, y - 1), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.BLACK)
		t(Vector2(x + 28, y), d.trails[i].name, 18); t(Vector2(x + 190, y), "★".repeat(int(d.trails[i].stars)), 15, Color(1, 0.7, 0.35)); t(Vector2(x + 262, y), ["$%d" % Pay.trail(main.world, main.save, i, 3), "Bronze", "Silver", "Gold"][medal] if medal == 0 else "%s   $%d" % [["", "Bronze", "Silver", "Gold"][medal], Pay.trail(main.world, main.save, i, 3)], 16, Color(0.75, 0.9, 0.6)); y += 27
	y += 22; t(Vector2(x, y), "Going on now", 23, Color(1, 0.86, 0.6)); y += 30; var J: Jobs = main.jobs; var over := _over()
	for j in J.open():
		var L: JobType = J.of(j); var mine: bool = j.id == J.tracked; var hot: bool = over == j.id; var c: Color = L.def.color
		if mine or hot: draw_rect(Rect2(x - 8, y - 20, r.position.x + size.x - x - 60, 46), Color(c, 0.2 if mine else 0.1))
		badge(Vector2(x + 9, y - 5), L, 10.0); t(Vector2(x + 28, y), L.title(j), 18, Color.WHITE if mine or hot else Color(0.97, 0.94, 0.86)); t(Vector2(x + 28, y + 19), "$%d   %d m   %s" % [J.quote(j), roundi(Jobs.flat(L.spot(j), main.truck.global_position)), L.about(j)], 14, Color(c.lerp(Color.WHITE, 0.35), 0.95)); y += 49
	if J.open().is_empty(): t(Vector2(x, y), "Quiet for now. Something will come up", 17, Color(0.8, 0.8, 0.75)); y += 30
	var foot := r.end.y - 48
	if main.using_pad: t(Vector2(x, foot - 24), "Left stick: move", 16)
	t(Vector2(x, foot), "%s: follow an objective, or set a marker" % main.say("Click", "A"), 16); t(Vector2(x, foot + 24), "%s: clear    %s: close" % [main.say("Right click", "X"), main.say("M or Esc", "B")], 16); t(Vector2(x, foot + 48), "Places found: %d of %d     Side trails driven: %d of %d" % [main.save.found.size(), d.landmarks.size(), main.side.count(), main.side.list.size()], 16, Color(0.6, 0.95, 1))
## Side trails: the colour says how hard. A dark edge means it still has to be driven, a light one that it is done.
var _lines := []
var _lines_for := Rect2()
func _sides() -> void:
	var S: SideTrails = main.side; var r := _r()
	if _lines_for != r:
		_lines_for = r; _lines = []
		for a in S.list:
			var l := PackedVector2Array()
			for k in range(0, a.pts.size(), 2): l.append(to(Vector3(a.pts[k][0], 0, a.pts[k][2])))
			l.append(to(Vector3(a.pts[-1][0], 0, a.pts[-1][2]))); _lines.append(l)
	var hot := side_under()
	for i in _lines.size(): draw_polyline(_lines[i], Color(1, 0.95, 0.75, 0.95) if S.done(i) > 0 or i == hot else Color(0, 0, 0, 0.45), 7.0 if i == hot else 5.2, true)
	for i in _lines.size(): draw_polyline(_lines[i], SideTrails.COLOR[int(S.list[i].stars)].lightened(0.1), 4.0 if i == hot else 3.0, true)
	if hot >= 0:
		var a: Dictionary = S.list[hot]; var n := S.done(hot); var p: Vector2 = _lines[hot][_lines[hot].size() / 2] + Vector2(14, -10); p.x = minf(p.x, r.end.x - 230)
		draw_rect(Rect2(p + Vector2(-8, -20), Vector2(236, 48)), Color(0.04, 0.05, 0.05, 0.82)); t(p, a.name, 18); t(p + Vector2(0, 20), "%s   %d m   %d°   %s" % [SideTrails.GRADE[int(a.stars)], roundi(S.length(hot)), int(a.steep), "Done" if n > 0 else "$%d" % S.worth(hot)], 14, Color(0.9, 0.9, 0.82))
## The side trail under the mouse or the crosshair, or -1.
func side_under() -> int:
	if _over() != 0: return -1
	var q := _r().position + aim * _r().size if main.using_pad else get_local_mouse_position(); var near := 7.0; var out := -1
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
	var J: Jobs = main.jobs; var scale_ := _r().size.x / (World.HALF * 2.0)
	for j in J.open():
		var L: JobType = J.of(j); var p := to(L.spot(j)); var c: Color = L.def.color; var big := 10.0 if j.id == J.tracked else 8.5
		if L.circle(j) > 0.0: var q: float = maxf(L.circle(j) * scale_, 15.0); draw_circle(p, q, Color(c, 0.16)); draw_arc(p, q, 0, TAU, 40, Color(c, 0.9), 2.0, true)
		if j.id == J.tracked:
			draw_arc(p, big + 6.0, 0, TAU, 32, Color.WHITE, 2.5, true)
			if L.def.logic == "supply" and Jobs.flat(L.spot(j), Jobs.vec(j.to)) > 20.0: var e := to(Jobs.vec(j.to)); draw_dashed_line(p, e, Color(c, 0.8), 2.0, 7.0); draw_arc(e, 7, 0, TAU, 24, c, 2.5, true)
		badge(p, L, big)
