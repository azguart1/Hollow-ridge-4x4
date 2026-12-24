class_name Hud
extends Control
## Gauges, compass, tilt meter, damage and messages.
var main
var hint := ""
var _t := ""; var _s := ""; var _left := 0.0
var _tip := ""; var _tip2 := ""; var _tip_left := 0.0
var flash := 0.0                # a picture was just taken
const INK := Color(0.96, 0.93, 0.85)
const AMB := Color(1.0, 0.68, 0.25)

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
func toast(a: String, b := "", secs := 3.2) -> void:
	_t = a; _s = b; _left = secs
## The box beside the drive display that says what was just switched on.
func tip(a: String, b: String, secs := 6.0) -> void: _tip = a; _tip2 = b; _tip_left = secs
func _process(dt: float) -> void:
	_left -= dt; _tip_left -= dt; flash = maxf(0.0, flash - dt * 2.5)
	if _left <= 0.0 and main.jobs.news.size() > 0: var n: Array = main.jobs.news.pop_front(); toast(n[0], n[1], 6.0); main.snd.chime.play()
	visible = main.state in ["play", "test"] and not main.menu.is_open(); queue_redraw()
func txt(p: Vector2, s: String, size_: int, c := INK, al := HORIZONTAL_ALIGNMENT_CENTER, w := 900.0) -> void:
	var f := ThemeDB.fallback_font
	var o := Vector2(-w * 0.5, 0) if al == HORIZONTAL_ALIGNMENT_CENTER else Vector2(-w, 0) if al == HORIZONTAL_ALIGNMENT_RIGHT else Vector2.ZERO
	draw_string_outline(f, p + o, s, al, w, size_, 6, Color(0, 0, 0, 0.6)); draw_string(f, p + o, s, al, w, size_, c)
## The size of the line at the bottom: 24, smaller when it would run into the dials. Two controller names in one line are long.
const ROOM := 860.0
static func fit(s: String) -> int: var w := ThemeDB.fallback_font.get_string_size(s, 0, -1, 24).x; return 24 if w <= ROOM else maxi(14, int(24.0 * ROOM / w))
func _far(m: float) -> String: return "%d m" % roundi(m) if not main.world.big or m < 1000.0 else "%.1f km" % (m / 1000.0)
func dial(c: Vector2, r: float, v: float, top: float, step: float, red: float, label: String, div := 1.0) -> void:
	draw_circle(c, r, Color(0.04, 0.05, 0.05, 0.72)); draw_arc(c, r, 0, TAU, 64, Color(0.75, 0.72, 0.64, 0.9), 2.5, true)
	var a0 := deg_to_rad(140); var sp := deg_to_rad(260); var f := ThemeDB.fallback_font
	if red < top: draw_arc(c, r - 7, a0 + sp * red / top, a0 + sp, 24, Color(0.85, 0.2, 0.12), 5)
	var k := 0.0
	while k <= top + 0.01:
		var a := a0 + sp * k / top; var d := Vector2(cos(a), sin(a)); draw_line(c + d * (r - 4), c + d * (r - 14), INK, 2.0, true)
		var s := str(int(k / div)); draw_string(f, c + d * (r - 28) + Vector2(-f.get_string_size(s, 0, -1, 15).x * 0.5, 5), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, INK); k += step
	draw_string(f, c + Vector2(-60, r * 0.52), label, HORIZONTAL_ALIGNMENT_CENTER, 120, 14, Color(INK, 0.7))
	var an := a0 + sp * clampf(v / top, 0, 1.03); var e := Vector2(cos(an), sin(an)); draw_line(c - e * 10, c + e * (r - 18), Color(0.95, 0.3, 0.12), 4, true); draw_circle(c, 7, Color(0.15, 0.15, 0.15))
const ON := Color(0.37, 0.83, 0.37)
const DIM := Color(0.42, 0.47, 0.41)
## The truck from above. A green tire is being driven, a filled one is locked to its mate.
func _drive(t: Truck, at: Vector2) -> void:
	var f := ThemeDB.fallback_font; draw_rect(Rect2(at, Vector2(242, 146)), Color(0.05, 0.065, 0.055, 0.78)); draw_rect(Rect2(at, Vector2(242, 146)), Color(0.75, 0.72, 0.64, 0.5), false, 1.5)
	var c := at + Vector2(58, 73); var body := PackedVector2Array([Vector2(-17, -52), Vector2(0, -58), Vector2(17, -52), Vector2(19, 52), Vector2(0, 55), Vector2(-19, 52), Vector2(-17, -52)])
	for i in body.size(): body[i] += c
	var four: bool = t.mode > 0; var lock: bool = t.tied()
	draw_line(c + Vector2(0, -36), c + Vector2(0, 34), ON if four else DIM, 2.5, true); draw_line(c + Vector2(-26, -36), c + Vector2(26, -36), ON if four else DIM, 2.5, true); draw_line(c + Vector2(-26, 34), c + Vector2(26, 34), ON, 2.5, true)
	draw_polyline(body, Color(0.7, 0.72, 0.66), 2.0, true); draw_polyline(PackedVector2Array([c + Vector2(-14, -22), c + Vector2(14, -22), c + Vector2(12, -10), c + Vector2(-12, -10), c + Vector2(-14, -22)]), Color(0.7, 0.72, 0.66), 1.5, true); draw_rect(Rect2(c + Vector2(-13, 8), Vector2(26, 36)), Color(0.7, 0.72, 0.66), false, 1.5)
	for i in 4:
		var turns: bool = four or i > 1; var m := c + Vector2(-33 if i % 2 == 0 else 33, -36 if i < 2 else 34); var a: float = -t.steer_now if i < 2 else 0.0; draw_set_transform(m, a); var r := Rect2(-7, -15, 14, 30)
		if turns and lock: draw_rect(r, Color(0.17, 0.48, 0.2))
		draw_rect(r, ON if turns else DIM, false, 3.0); draw_set_transform(Vector2.ZERO)
	var x := at.x + 116
	for i in 3:
		var on: bool = t.mode == i; var r := Rect2(x + i * 40, at.y + 14, 36, 25); draw_rect(r, ON if on else DIM, false, 1.5); draw_string(f, r.position + Vector2(0, 18), ["2H", "4H", "4L"][i], HORIZONTAL_ALIGNMENT_CENTER, 36, 16, ON if on else DIM)
	draw_string(f, Vector2(x, at.y + 66), "Low range" if t.mode == 2 else "High range", HORIZONTAL_ALIGNMENT_LEFT, 120, 17, AMB if t.mode == 2 else INK)
	draw_string(f, Vector2(x, at.y + 90), "All 4 locked" if t.mode == 2 else "Lockers on" if lock else "Lockers off" if t.level("lockers") > 0 else "No lockers", HORIZONTAL_ALIGNMENT_LEFT, 120, 17, ON if lock else DIM)
	draw_string(f, Vector2(x, at.y + 114), "Gear %s%s" % ["R" if t.reverse else str(t.gear + 1), "  manual" if t.manual else ""], HORIZONTAL_ALIGNMENT_LEFT, 120, 17, INK)
	if t.crawl > 0.0: draw_string(f, Vector2(x, at.y + 136), "Hold %.1f mph" % (t.crawl * 2.237), HORIZONTAL_ALIGNMENT_LEFT, 124, 16, AMB)
	if _tip_left > 0.0:
		var k := minf(_tip_left * 2.0, 1.0); var q := at + Vector2(-352, 0); draw_rect(Rect2(q, Vector2(338, 140)), Color(0.05, 0.065, 0.055, 0.85 * k)); draw_rect(Rect2(q, Vector2(4, 140)), Color(AMB, k))
		draw_string(f, q + Vector2(18, 29), _tip, HORIZONTAL_ALIGNMENT_LEFT, 310, 21, Color(AMB, k)); draw_multiline_string(f, q + Vector2(18, 54), _tip2, HORIZONTAL_ALIGNMENT_LEFT, 308, 17, 4, Color(INK, k))
func _draw() -> void:
	var t: Truck = main.truck; var w := size.x; var h := size.y
	if t.wheels.is_empty(): return
	dial(Vector2(w - 118, h - 118), 98, absf(main.net.haul.show_speed()) * 2.237, 80, 10, 999, "MPH"); dial(Vector2(w - 296, h - 92), 72, t.rpm, 5000, 1000, 4400, "RPM x1000", 1000)
	_drive(t, Vector2(w - 262, h - 372))
	# tilt meter
	var fb: Basis = main.net.haul.focus().global_basis; var up := fb.inverse() * Vector3.UP; var roll := atan2(up.x, up.y); var pitch := asin(clampf(-fb.z.y, -1, 1))
	for i in 2:
		var c := Vector2(76 + i * 122, h - 88); var a: float = [-roll, -pitch][i]; var bad: bool = absf(a) > 0.6
		draw_circle(c, 54, Color(0.04, 0.05, 0.05, 0.66)); draw_arc(c, 54, 0, TAU, 48, Color(0.9, 0.3, 0.15) if bad else Color(0.75, 0.72, 0.64, 0.9), 2.5, true)
		for q in [-0.52, 0.0, 0.52]:      # marks at 0 and 30 degrees
			for s in [-1.0, 1.0]: var d: Vector2 = Vector2(cos(q), sin(q)) * s; draw_line(c + d * 53, c + d * (44 if q == 0.0 else 48), INK, 2.0, true)
		draw_set_transform(c, a, Vector2.ONE); var col := AMB
		if i == 0:
			draw_rect(Rect2(-17, -20, 34, 16), col); draw_rect(Rect2(-24, -6, 48, 14), col); draw_rect(Rect2(-24, 8, 10, 12), Color(0.7, 0.7, 0.7)); draw_rect(Rect2(14, 8, 10, 12), Color(0.7, 0.7, 0.7))
		else:
			draw_rect(Rect2(-32, -6, 64, 13), col); draw_rect(Rect2(-12, -18, 22, 13), col); draw_circle(Vector2(-20, 10), 8, Color(0.7, 0.7, 0.7)); draw_circle(Vector2(20, 10), 8, Color(0.7, 0.7, 0.7))
		draw_set_transform(Vector2.ZERO)
		txt(c + Vector2(0, 45), "%d°" % roundi(absf(rad_to_deg(a))), 16); txt(c + Vector2(0, 74), ["Roll", "Pitch"][i], 16, Color(INK, 0.85))
	# damage
	var dc := Color(0.45, 0.75, 0.4).lerp(Color(0.9, 0.2, 0.1), clampf(t.damage * 1.4, 0, 1)); draw_rect(Rect2(24, h - 170, 220, 12), Color(0, 0, 0, 0.55)); draw_rect(Rect2(24, h - 170, 220 * (1.0 - t.damage), 12), dc); txt(Vector2(24, h - 166), "Truck condition %d%%" % roundi((1 - t.damage) * 100), 17, INK, HORIZONTAL_ALIGNMENT_LEFT)
	# fuel and what is in the bed
	var fy := h - 208
	if main.upkeep.fuel_on():
		draw_rect(Rect2(24, fy, 220, 9), Color(0, 0, 0, 0.55)); draw_rect(Rect2(24, fy, 220 * t.fuel, 9), Color(0.9, 0.2, 0.1) if t.fuel < 0.2 else AMB); txt(Vector2(24, fy - 7), "Fuel %d%%" % ceili(t.fuel * 100), 17, INK, HORIZONTAL_ALIGNMENT_LEFT)
	txt(Vector2(252, h - 159), "Kits %d%s" % [int(main.save.kits), "   Cans %d" % int(main.save.cans) if main.upkeep.fuel_on() else ""], 17, INK, HORIZONTAL_ALIGNMENT_LEFT)
	if main.upkeep.job != "":
		draw_rect(Rect2(w * 0.5 - 130, h - 48, 260, 10), Color(0, 0, 0, 0.6)); draw_rect(Rect2(w * 0.5 - 130, h - 48, 260 * main.upkeep.done, 10), AMB)
	# compass
	var cam: Camera3D = main.cam; var fv := -cam.global_basis.z; var yaw := atan2(fv.x, -fv.z); var cx := w * 0.5
	draw_rect(Rect2(cx - 260, 18, 520, 38), Color(0.04, 0.05, 0.05, 0.6))
	for d in range(0, 360, 15):
		var a := wrapf(deg_to_rad(d) - yaw, -PI, PI)
		if absf(a) < 1.0:
			var x := cx + a * 250; draw_line(Vector2(x, 46), Vector2(x, 54 if d % 45 else 50), INK, 2)
			if d % 45 == 0: txt(Vector2(x, 42), ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][d / 45], 19, AMB if d == 0 else INK, HORIZONTAL_ALIGNMENT_CENTER, 60)
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 7, 58), Vector2(cx + 7, 58), Vector2(cx, 49)]), INK)
	var J: Jobs = main.jobs; var following: Dictionary = J.job(J.tracked) if main.trail < 0 and main.waypoint == null else {}
	# what is going on around here: small quiet marks
	for j in J.open():
		var at: Vector3 = J.of(j).spot(j); var far := Jobs.flat(at, t.global_position)
		if j.id == J.tracked or far > float(JobLibrary.BOARD.nearby): continue
		var a := wrapf(atan2(at.x - t.global_position.x, -(at.z - t.global_position.z)) - yaw, -PI, PI)
		if absf(a) < 1.0: var p := Vector2(cx + a * 250, 51); draw_colored_polygon(PackedVector2Array([p + Vector2(0, -5), p + Vector2(4.5, 0), p + Vector2(0, 5), p + Vector2(-4.5, 0)]), Color(J.of(j).def.color, 0.85))
	var tg = main.target()
	if tg != null:
		var dv: Vector3 = tg - t.global_position; var a := wrapf(atan2(dv.x, -dv.z) - yaw, -PI, PI); var x := cx + clampf(a, -1.0, 1.0) * 250
		var tint: Color = Color(1, 0.42, 0.06) if following.is_empty() else J.of(following).def.color; draw_circle(Vector2(x, 37), 8, tint)
		txt(Vector2(cx, 84), "%s   %s" % ["Checkpoint %d of %d" % [main.gate + 1, main.gates.size()] if main.trail >= 0 else "Marker" if following.is_empty() else J.of(following).goal(following), _far(Vector2(dv.x, dv.z).length())] + ("" if following.is_empty() else "   $%d" % J.quote(following)), 21, Color(1, 0.7, 0.4) if following.is_empty() else tint.lerp(INK, 0.35))
	var low: float = main.signs.guide.draw(self, cx, 64.0 if tg == null else 94.0, yaw)      # the trail we are on
	low = maxf(0.0, low + (64.0 if tg == null else 94.0) + 6.0 - 100.0) if low > 0.0 else 0.0
	if J.radio_left > 0.0:      # a radio call, one quiet line
		var al := clampf(minf(J.radio_left, 9.0 - J.radio_left) * 2.5, 0.0, 1.0); var said := "Radio:  " + J.radio; var wide := ThemeDB.fallback_font.get_string_size(said, 0, -1, 19).x
		draw_rect(Rect2(cx - wide * 0.5 - 14, 100 + low, wide + 28, 32), Color(0.04, 0.05, 0.05, 0.5 * al)); txt(Vector2(cx, 122 + low), said, 19, Color(0.86, 0.93, 0.86, al), HORIZONTAL_ALIGNMENT_CENTER, 1400.0)
	# friends: names on the left, dots on the compass
	if main.net.on:
		var y := 74.0
		for id in main.net.players:
			var col2: Color = main.net.color(id); var there: bool = main.net.racing() and main.net.run.here.has(id)
			var g2: Truck = main.net.ghosts.get(id); var away := "" if g2 == null else "   %d m" % roundi(g2.global_position.distance_to(t.global_position))
			txt(Vector2(26, y), main.net.players[id].name + away + ("   at checkpoint" if there else "") + main.net.trouble(g2 if g2 else t), 19, col2, HORIZONTAL_ALIGNMENT_LEFT); y += 26
			if g2 and g2.visible:
				var dv: Vector3 = g2.global_position - t.global_position; var a := wrapf(atan2(dv.x, -dv.z) - yaw, -PI, PI); draw_circle(Vector2(cx + clampf(a, -1.0, 1.0) * 250, 24), 5, col2)
	txt(Vector2(w - 26, 44), "$%d" % int(main.save.money), 30, Color(0.75, 0.9, 0.6), HORIZONTAL_ALIGNMENT_RIGHT); txt(Vector2(26, 40), "%d:%02d" % [int(main.hour), int(fmod(main.hour, 1.0) * 60)], 22, INK, HORIZONTAL_ALIGNMENT_LEFT)
	var sd: SideTrails = main.side      # the side trail we are on, and how much of it is behind us
	if sd.at >= 0 and not main.signs.guide.on(): txt(Vector2(w - 26, 74), "%s   %d%%" % [sd.list[sd.at].name, roundi(minf(sd.share(), 1.0) * 100)], 20, INK, HORIZONTAL_ALIGNMENT_RIGHT); draw_colored_polygon(Transform2D(0.0, Vector2.ONE * 7.0, 0.0, Vector2(w - 26 - ThemeDB.fallback_font.get_string_size("%s   %d%%" % [sd.list[sd.at].name, roundi(minf(sd.share(), 1.0) * 100)], 0, -1, 20).x - 16, 67)) * SideTrails.shape(int(sd.list[sd.at].stars)), SideTrails.COLOR[int(sd.list[sd.at].stars)].lightened(0.15))
	var line := hint; hint = ""
	var ns: int = main.near_start()
	var rope: String = main.net.crew.line(t) if main.net.crew.busy() else ""
	if rope == "": rope = main.obstacles.rope_line()      # a log on our winch or strap
	var fix: String = main.upkeep.line()
	if main.upkeep.job != "" or t.dead() and rope == "": line = fix
	elif rope != "": line = rope
	elif t.flooded and main.net.crewed(): line = "Engine flooded. A friend can pull you out"
	elif t.flooded: line = "Engine flooded. Press %s to get towed out" % main.say("R", "D-pad down")
	elif t.winch_on: line = "Hold %s to winch, %s to let go" % [main.say("F", "X"), main.say("X", "B")]
	elif fix != "": line = fix
	elif not J.at_hand().is_empty(): pass      # the objective we are standing at put its own line in the hint
	elif main.net.line(ns) != "": line = main.net.line(ns)
	elif ns >= 0: line = J.start_line(ns)
	elif line == "" and main.at_camp(): line = "Press %s for the garage" % main.say("Tab", "D-pad left")
	if main.state == "test": line = main.vehedit.line()
	if line != "": txt(Vector2(cx, h - 60), line, fit(line))
	if _left > 0.0:
		var al := clampf(_left * 2.0, 0, 1); txt(Vector2(cx, h * 0.24), _t, 40, Color(INK, al), HORIZONTAL_ALIGNMENT_CENTER, 1560.0); txt(Vector2(cx, h * 0.24 + 34), _s, 22, Color(AMB, al), HORIZONTAL_ALIGNMENT_CENTER, 1560.0)
	if flash > 0.0: draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, flash * 0.8))
