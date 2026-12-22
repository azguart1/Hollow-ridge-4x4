class_name Hud
extends Control
## Gauges, compass, tilt meter, damage and messages.
var main
var hint := ""
var _t := ""; var _s := ""; var _left := 0.0
const INK := Color(0.96, 0.93, 0.85)
const AMB := Color(1.0, 0.68, 0.25)

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
func toast(a: String, b := "", secs := 3.2) -> void:
	_t = a; _s = b; _left = secs
func _process(dt: float) -> void:
	_left -= dt; visible = main.state == "play" and not main.menu.is_open(); queue_redraw()
func txt(p: Vector2, s: String, size_: int, c := INK, al := HORIZONTAL_ALIGNMENT_CENTER, w := 900.0) -> void:
	var f := ThemeDB.fallback_font
	var o := Vector2(-w * 0.5, 0) if al == HORIZONTAL_ALIGNMENT_CENTER else Vector2(-w, 0) if al == HORIZONTAL_ALIGNMENT_RIGHT else Vector2.ZERO
	draw_string_outline(f, p + o, s, al, w, size_, 6, Color(0, 0, 0, 0.6)); draw_string(f, p + o, s, al, w, size_, c)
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
func _draw() -> void:
	var t: Truck = main.truck; var w := size.x; var h := size.y
	if t.wheels.is_empty(): return
	dial(Vector2(w - 118, h - 118), 98, absf(t.speed()) * 2.237, 80, 10, 999, "MPH"); dial(Vector2(w - 296, h - 92), 72, t.rpm, 5000, 1000, 4400, "RPM x1000", 1000)
	var g := "R" if t.reverse else str(t.gear + 1)
	txt(Vector2(w - 296, h - 178), "%s   gear %s" % [["2H", "4H", "4L"][t.mode], g], 22, AMB if t.mode == 2 else INK)
	if t.locked: txt(Vector2(w - 296, h - 206), "LOCKED", 18, AMB)
	# tilt meter
	var up := t.global_basis.inverse() * Vector3.UP; var roll := atan2(up.x, up.y); var pitch := asin(clampf(-t.global_basis.z.y, -1, 1))
	for i in 2:
		var c := Vector2(76 + i * 122, h - 76); var a: float = [-roll, -pitch][i]; var bad := absf(a) > 0.6
		draw_circle(c, 54, Color(0.04, 0.05, 0.05, 0.66)); draw_arc(c, 54, 0, TAU, 48, Color(0.9, 0.3, 0.15) if bad else Color(0.75, 0.72, 0.64, 0.9), 2.5, true)
		draw_set_transform(c, a, Vector2.ONE); var col := AMB
		if i == 0:
			draw_rect(Rect2(-17, -20, 34, 16), col); draw_rect(Rect2(-24, -6, 48, 14), col); draw_rect(Rect2(-24, 8, 10, 12), Color(0.7, 0.7, 0.7)); draw_rect(Rect2(14, 8, 10, 12), Color(0.7, 0.7, 0.7))
		else:
			draw_rect(Rect2(-32, -6, 64, 13), col); draw_rect(Rect2(-12, -18, 22, 13), col); draw_circle(Vector2(-20, 10), 8, Color(0.7, 0.7, 0.7)); draw_circle(Vector2(20, 10), 8, Color(0.7, 0.7, 0.7))
		draw_set_transform(Vector2.ZERO); txt(c + Vector2(0, 44), "%d°" % roundi(absf(rad_to_deg(a))), 16)
	# damage
	var dc := Color(0.45, 0.75, 0.4).lerp(Color(0.9, 0.2, 0.1), clampf(t.damage * 1.4, 0, 1)); draw_rect(Rect2(24, h - 158, 220, 12), Color(0, 0, 0, 0.55)); draw_rect(Rect2(24, h - 158, 220 * (1.0 - t.damage), 12), dc); txt(Vector2(24, h - 166), "Truck condition %d%%" % roundi((1 - t.damage) * 100), 17, INK, HORIZONTAL_ALIGNMENT_LEFT)
	# fuel and what is in the bed
	var fy := h - 196
	if main.upkeep.fuel_on():
		draw_rect(Rect2(24, fy, 220, 9), Color(0, 0, 0, 0.55)); draw_rect(Rect2(24, fy, 220 * t.fuel, 9), Color(0.9, 0.2, 0.1) if t.fuel < 0.2 else AMB); txt(Vector2(24, fy - 7), "Fuel %d%%" % ceili(t.fuel * 100), 17, INK, HORIZONTAL_ALIGNMENT_LEFT)
	txt(Vector2(252, h - 147), "Kits %d%s" % [int(main.save.kits), "   Cans %d" % int(main.save.cans) if main.upkeep.fuel_on() else ""], 17, INK, HORIZONTAL_ALIGNMENT_LEFT)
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
	var tg = main.target()
	if tg != null:
		var dv: Vector3 = tg - t.global_position; var a := wrapf(atan2(dv.x, -dv.z) - yaw, -PI, PI); var x := cx + clampf(a, -1.0, 1.0) * 250
		draw_circle(Vector2(x, 37), 8, Color(1, 0.42, 0.06)); txt(Vector2(cx, 84), "%s   %d m" % ["Checkpoint %d of %d" % [main.gate + 1, main.gates.size()] if main.trail >= 0 else "Marker", roundi(Vector2(dv.x, dv.z).length())], 21, Color(1, 0.7, 0.4))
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
	var line := hint; hint = ""
	var ns: int = main.near_start()
	var rope: String = main.net.crew.line(t) if main.net.on else ""
	var fix: String = main.upkeep.line()
	if main.upkeep.job != "" or t.dead() and rope == "": line = fix
	elif rope != "": line = rope
	elif t.flooded and main.net.crewed(): line = "Engine flooded. A friend can pull you out"
	elif t.flooded: line = "Engine flooded. Press %s to get towed out" % main.say("R", "D-pad down")
	elif t.winch_on: line = "Hold %s to winch, %s to let go" % [main.say("F", "X"), main.say("X", "B")]
	elif fix != "": line = fix
	elif main.net.line(ns) != "": line = main.net.line(ns)
	elif ns >= 0: line = "Press %s to start %s" % [main.say("E", "B"), main.world.data.trails[ns].name]
	elif line == "" and main.at_camp(): line = "Press %s for the garage" % main.say("Tab", "D-pad left")
	if line != "": txt(Vector2(cx, h - 60), line, 24)
	if _left > 0.0:
		var al := clampf(_left * 2.0, 0, 1); txt(Vector2(cx, h * 0.24), _t, 40, Color(INK, al)); txt(Vector2(cx, h * 0.24 + 34), _s, 22, Color(AMB, al))
