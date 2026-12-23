class_name VehicleCard
extends Control
## The right side of the vehicle editor: four bars, the price, and what a careful friend would say about this truck.

const INK := Color(0.96, 0.93, 0.85)
const BAD := [Color(0.5, 0.85, 0.45), Color(1.0, 0.72, 0.25), Color(1.0, 0.4, 0.28)]
var s := {}
var o := {}
var was := {}
var tips: Array = []

func _init() -> void: mouse_filter = Control.MOUSE_FILTER_STOP
func show_truck(spec: Dictionary, nums: Dictionary, first: Dictionary) -> void: s = spec; o = nums; was = first; tips = VehicleNumbers.check(s, o) if not s.is_empty() else []; queue_redraw()
func _facts() -> Dictionary: return {"climb": "Hills up to %d°" % roundi(o.climb), "stability": "Falls over at %d°" % roundi(o.tip), "speed": "%d mph" % roundi(o.speed), "clearance": "%d in under it" % roundi(o.belly * 39.37)}
func _draw() -> void:
	if s.is_empty(): return
	var f := get_theme_default_font(); var st := StyleBoxFlat.new(); st.bg_color = Color(0.05, 0.07, 0.06, 0.86); st.set_corner_radius_all(8); draw_style_box(st, Rect2(Vector2.ZERO, size)); var y := 34.0; var w := size.x - 40.0; var facts := _facts()
	draw_string(f, Vector2(20, y), "What it can do", HORIZONTAL_ALIGNMENT_LEFT, w, 21, Color(1, 0.7, 0.35)); y += 16
	for k in VehicleNumbers.BARS:
		var v: float = o.bars[k]; y += 22; draw_string(f, Vector2(20, y), VehicleNumbers.BARS[k][0], HORIZONTAL_ALIGNMENT_LEFT, w, 18, INK); draw_string(f, Vector2(20, y), facts[k], HORIZONTAL_ALIGNMENT_RIGHT, w, 16, Color(INK, 0.8)); y += 9
		draw_rect(Rect2(20, y, w, 12), Color(0, 0, 0, 0.5)); draw_rect(Rect2(20, y, w * v, 12), Color(0.9, 0.4, 0.2).lerp(Color(0.45, 0.8, 0.4), clampf((v - 0.15) / 0.45, 0.0, 1.0)))
		if was.has("bars") and absf(was.bars[k] - v) > 0.008: draw_rect(Rect2(20 + w * was.bars[k] - 1.5, y - 3, 3, 18), INK)      # where it was at the start
		y += 12
		y += draw_wrapped(f, VehicleNumbers.BARS[k][1], y + 15, w, 14, Color(INK, 0.55)) + 4
	y += 24; draw_line(Vector2(20, y - 12), Vector2(20 + w, y - 12), Color(1, 1, 1, 0.12)); y += 12; draw_string(f, Vector2(20, y), "Price", HORIZONTAL_ALIGNMENT_LEFT, w, 18, INK); draw_string(f, Vector2(20, y), "$%d" % int(s.price), HORIZONTAL_ALIGNMENT_RIGHT, w, 20, Color(0.75, 0.9, 0.6)); y += 22; draw_string(f, Vector2(20, y), "Fair for what it does: about $%d" % int(o.worth), HORIZONTAL_ALIGNMENT_LEFT, w, 15, Color(INK, 0.7))
	y += 22; draw_line(Vector2(20, y), Vector2(20 + w, y), Color(1, 1, 1, 0.12)); y += 32; draw_string(f, Vector2(20, y), "Check", HORIZONTAL_ALIGNMENT_LEFT, w, 21, Color(1, 0.7, 0.35)); y += 8; var left := tips.size()
	for t in tips:
		if y > size.y - 70.0: draw_string(f, Vector2(20, y + 20), "and %d more" % left, HORIZONTAL_ALIGNMENT_LEFT, w, 15, Color(INK, 0.6)); break
		left -= 1; y += 22; draw_circle(Vector2(27, y - 6), 6, BAD[t[0]]); y += draw_wrapped(f, t[1], y, w - 22, 17, INK, 42) - 20
		if t[2] != "": y += 19; y += draw_wrapped(f, t[2], y, w - 22, 15, Color(INK, 0.68), 42) - 18
		y += 6
## Text over several lines. Returns how tall it was.
func draw_wrapped(f: Font, text: String, y: float, w: float, size_: int, c: Color, x := 20.0) -> float: draw_multiline_string(f, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_LEFT, w, size_, 4, c); return f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, w, size_, 4).y
