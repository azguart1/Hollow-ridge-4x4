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
	var q := at * World.HALF * 2 - Vector2.ONE * World.HALF; main.waypoint = Vector3(q.x, main.world.height(q.x, q.y), q.y); main.snd.click.play()
func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		var r := _r()
		if e.button_index == MOUSE_BUTTON_RIGHT or not r.has_point(e.position): main.waypoint = null; return
		mark((e.position - r.position) / r.size)
func t(p: Vector2, s: String, z := 17, c := Color(0.97, 0.94, 0.86)) -> void:
	draw_string_outline(ThemeDB.fallback_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, 6, Color(0, 0, 0, 0.75)); draw_string(ThemeDB.fallback_font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)
func _draw() -> void:
	var r := _r(); draw_texture_rect(tex, r, false); draw_rect(r, Color(0.8, 0.7, 0.5), false, 3)
	var d: Dictionary = main.world.data; var camp := to(Vector3(d.camp[0], 0, d.camp[2])); draw_rect(Rect2(camp - Vector2(7, 7), Vector2(14, 14)), Color(1, 0.75, 0.3)); t(camp + Vector2(12, 6), "Camp")
	for i in d.trails.size():
		var p := to(main.starts[i]); draw_circle(p, 8, Color(1, 0.42, 0.06)); draw_string(ThemeDB.fallback_font, p + Vector2(-4, 5), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.BLACK)
	for l in d.landmarks:
		if main.save.found.has(l.name): var p := to(Vector3(l.pos[0], 0, l.pos[2])); draw_circle(p, 5, Color(0.6, 0.95, 1)); t(p + Vector2(9, 5), l.name, 14)
	var g = main.target()
	if g != null: var p := to(g); draw_arc(p, 11, 0, TAU, 24, Color(1, 0.2, 0.1), 3); draw_circle(p, 4, Color(1, 0.2, 0.1))
	for id in main.net.ghosts:
		var o := to(main.net.ghosts[id].global_position); draw_circle(o, 8, Color.BLACK); draw_circle(o, 6, main.net.color(id)); t(o + Vector2(11, 5), main.net.who(id), 15, main.net.color(id))
	for o in [[main.net.haul.mine, "Trailer"], [main.net.haul.parked, "Parked truck"]]:      # ours, when we are not with them
		if o[0] and o[0].global_position.distance_to(main.truck.global_position) > 40.0: var p := to(o[0].global_position); draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), Color(0.95, 0.93, 0.85)); t(p + Vector2(9, 5), o[1], 14)
	var tp := to(main.truck.global_position); var f: Vector3 = -main.truck.global_basis.z; var a := atan2(f.x, -f.z); draw_set_transform(tp, a); draw_colored_polygon(PackedVector2Array([Vector2(0, -14), Vector2(9, 10), Vector2(0, 5), Vector2(-9, 10)]), Color.WHITE); draw_set_transform(Vector2.ZERO)
	if main.using_pad:
		var c := r.position + aim * r.size
		for w in [[7.0, Color(0, 0, 0, 0.8)], [3.0, Color.WHITE]]:
			for d2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]: draw_line(c + d2 * 7, c + d2 * 22, w[1], w[0])
	var x := r.end.x + 34; t(Vector2(x, 70), "Hollow Ridge", 34, Color(1, 0.86, 0.6)); var y := 120
	for i in d.trails.size():
		t(Vector2(x, y), "%d  %s" % [i + 1, d.trails[i].name], 20); t(Vector2(x + 22, y + 22), "★".repeat(int(d.trails[i].stars)) + ("   done" if main.save.trails.has(d.trails[i].name) else ""), 16, Color(1, 0.7, 0.35)); y += 58
	if main.using_pad: t(Vector2(x, y - 6), "Left stick: move", 18)
	t(Vector2(x, y + 20), main.say("Click", "A") + ": set a marker", 18); t(Vector2(x, y + 46), main.say("Right click", "X") + ": clear it", 18); t(Vector2(x, y + 72), main.say("M or Esc", "B") + ": close", 18); t(Vector2(x, y + 116), "12 places are hidden out", 18, Color(0.6, 0.95, 1)); t(Vector2(x, y + 140), "there. Go find them.", 18, Color(0.6, 0.95, 1))
