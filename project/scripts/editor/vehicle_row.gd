class_name VehicleRow
extends Control
## One line of the vehicle editor: a slider, a list of choices or a row of colours. Up and down go to the next line, left and right change this one, X or Delete puts it back.
## It works the same with a mouse, the keyboard and a controller.

signal moved(value: float)
signal reset
signal picked                  # it got the focus
const INK := Color(0.96, 0.93, 0.85)
const AMB := Color(1.0, 0.68, 0.25)
var title := ""
var help := ""
var path := ""
var kind := "num"              # num, choice or colour
var lo := 0.0
var hi := 1.0
var step := 0.1
var value := 0.0
var names: Array = []          # for choices
var colours: Array = []        # for colours
var say := Callable()          # value -> text
var changed := false           # not what it was at the start
var side := 0.0                # width of the text on the left
var _drag := false
var _hold := 0.0
var _was := 0

func _init() -> void: custom_minimum_size = Vector2(0, 40); focus_mode = Control.FOCUS_ALL; mouse_filter = Control.MOUSE_FILTER_PASS
func _ready() -> void:
	focus_entered.connect(func(): picked.emit(); _hold = -1.0; queue_redraw())
	focus_exited.connect(queue_redraw); mouse_entered.connect(queue_redraw); mouse_exited.connect(queue_redraw)
func show_value(v: float, is_changed: bool) -> void:
	if v != value or changed != is_changed: value = v; changed = is_changed; queue_redraw()
func _bar() -> Rect2: var x := size.x * 0.4; return Rect2(x, 0, size.x - x - (150 if kind == "num" else 44), size.y)
func nudge(way: int, big := false) -> void:
	if kind == "num": _go(clampf(snappedf(value + way * step * (5.0 if big else 1.0), step), lo, hi))
	else: var n := names.size() if kind == "choice" else colours.size(); _go(float(posmod(int(value) + way, maxi(n, 1))))
func _go(v: float) -> void:
	if absf(v - value) > step * 0.01 or kind != "num" and v != value: value = v; queue_redraw(); moved.emit(v)
func _gui_input(e: InputEvent) -> void:
	if e.is_action("ui_left") or e.is_action("ui_right"): accept_event()      # _process moves it, so holding works on everything
	elif e is InputEventKey and e.pressed and not e.echo and e.keycode in [KEY_DELETE, KEY_BACKSPACE, KEY_X]: accept_event(); reset.emit()
	elif e.is_action_pressed("ui_accept") and kind != "num": accept_event(); nudge(1)
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			grab_focus()
			if changed and e.position.x > size.x - 38: reset.emit(); return
			var b := _bar()
			if kind == "num" and e.position.x > b.position.x - 12: _drag = true; _slide(e.position.x)
			elif kind == "choice" and e.position.x > b.position.x - 6: nudge(-1 if e.position.x < b.get_center().x else 1)
			elif kind == "colour" and e.position.x > b.position.x: _go(clampf(floorf((e.position.x - b.position.x) / b.size.x * colours.size()), 0, colours.size() - 1))
		else: _drag = false
		accept_event()
	elif e is InputEventMouseMotion and _drag: _slide(e.position.x); accept_event()
func _slide(x: float) -> void: var b := _bar(); _go(clampf(snappedf(lerpf(lo, hi, clampf((x - b.position.x) / b.size.x, 0.0, 1.0)), step), lo, hi))
func _process(dt: float) -> void:
	if not has_focus(): _was = 0; return
	var way := int(Input.is_action_pressed("ui_right")) - int(Input.is_action_pressed("ui_left"))
	if way != _was:
		_was = way; _hold = 0.0
		if way != 0: nudge(way)
	elif way != 0:
		_hold += dt
		if _hold > 0.38: _hold -= 0.05 if kind == "num" else 0.22; nudge(way, false)
func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED: _drag = false
func text_of() -> String:
	if kind == "choice": return str(names[clampi(int(value), 0, names.size() - 1)]) if names.size() > 0 else ""
	return say.call(value) if say.is_valid() else "%.2f" % value
func _draw() -> void:
	var f := get_theme_default_font(); var on := has_focus(); var mid := size.y * 0.5; var b := _bar(); var over := get_global_rect().has_point(get_global_mouse_position()) and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE
	var st := StyleBoxFlat.new(); st.bg_color = Color(0.55, 0.33, 0.1, 0.92) if on else Color(0.16, 0.2, 0.17, 0.95) if over else Color(0.11, 0.14, 0.12, 0.9); st.set_corner_radius_all(5); draw_style_box(st, Rect2(Vector2.ZERO, size))
	draw_string(f, Vector2(12, mid + 6), title, HORIZONTAL_ALIGNMENT_LEFT, b.position.x - 22, 17, INK)
	match kind:
		"num":
			var k := clampf((value - lo) / maxf(hi - lo, 0.0001), 0.0, 1.0); draw_rect(Rect2(b.position.x, mid - 3, b.size.x, 6), Color(0, 0, 0, 0.5)); draw_rect(Rect2(b.position.x, mid - 3, b.size.x * k, 6), AMB if on else Color(0.8, 0.52, 0.2)); draw_circle(Vector2(b.position.x + b.size.x * k, mid), 9, INK if on else Color(0.86, 0.8, 0.68))
			draw_string(f, Vector2(b.end.x + 14, mid + 6), text_of(), HORIZONTAL_ALIGNMENT_LEFT, 104, 16, INK)
		"choice":
			var a := Color(INK, 0.95 if on or over else 0.45); draw_colored_polygon(PackedVector2Array([Vector2(b.position.x + 2, mid), Vector2(b.position.x + 11, mid - 7), Vector2(b.position.x + 11, mid + 7)]), a); draw_colored_polygon(PackedVector2Array([Vector2(b.end.x - 2, mid), Vector2(b.end.x - 11, mid - 7), Vector2(b.end.x - 11, mid + 7)]), a)
			draw_string(f, Vector2(b.position.x + 16, mid + 6), text_of(), HORIZONTAL_ALIGNMENT_CENTER, b.size.x - 32, 17, INK)
		"colour":
			var w := b.size.x / maxi(colours.size(), 1)
			for i in colours.size():
				var r := Rect2(b.position.x + i * w + 1, 9, w - 2, size.y - 18)
				if i == int(value): r = r.grow(3); draw_rect(r.grow(2), INK)
				draw_rect(r, colours[i])
	if changed:      # a bent arrow: put it back
		var c := Vector2(size.x - 21, mid); draw_arc(c, 7, -2.4, 2.4, 14, Color(INK, 0.9 if on or over else 0.5), 2.0, true); draw_colored_polygon(PackedVector2Array([c + Vector2(-10, -1), c + Vector2(-1, -4), c + Vector2(-7, -10)]), Color(INK, 0.9 if on or over else 0.5))
