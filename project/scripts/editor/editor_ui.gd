class_name EditorUi
extends Control
## The screen of the map editor: tools on the left, what the tool can do on the right, buttons on top, keys at the bottom, marks in the world, and the pages behind the Menu button.
## Every setting is a row, so a controller can step through them with the D-pad.

const INK := Color(0.96, 0.93, 0.85)
const AMB := Color(1.0, 0.7, 0.35)
const TITLE := Color(1, 0.86, 0.6)
const SOFT := Color(0.75, 0.85, 0.65)
const DARK := Color(0.05, 0.065, 0.055, 0.9)
var ed: MapEditor
var main
var page := ""
var row := 0
var rows: Array = []            # {name, kind: pick | slide | text | do, get, set, list, from, to, step, unit, node, value}
var _left: PanelContainer
var _right: PanelContainer
var _top: PanelContainer
var _low: PanelContainer
var _card: PanelContainer
var _legend: PanelContainer
var _keys: Label
var _title: Label
var _state: Label
var _meter: Meter
var _tools := {}
var _btns := {}
var _toast: Label
var _toast_left := 0.0
var _holder: Control
var _drive_note: Label
var _step := -1                 # of the guide, -1 when it is off
var _guide_from := {}
var _found: Array = []
var _check_in := 0.0
var _marks: Marks

class Meter extends Control:      # a small bar: how full the pack is
	var v := 0.0
	func _draw() -> void: draw_rect(Rect2(0, 4, size.x, 12), Color(0, 0, 0, 0.55)); draw_rect(Rect2(0, 4, size.x * clampf(v, 0.0, 1.0), 12), Color(0.45, 0.75, 0.4) if v < 0.7 else Color(1, 0.68, 0.25) if v < 1.0 else Color(0.9, 0.2, 0.1))
class Icon extends Control:      # a little picture of each tool
	var id := ""
	func _draw() -> void:
		var c := Color(0.96, 0.93, 0.85); var o := Vector2(17, 17)
		match id:
			"pick": draw_colored_polygon(PackedVector2Array([o + Vector2(-7, -11), o + Vector2(9, 2), o + Vector2(2, 3), o + Vector2(6, 11), o + Vector2(2, 12), o + Vector2(-2, 5), o + Vector2(-7, 9)]), c)
			"rock": draw_colored_polygon(PackedVector2Array([o + Vector2(-12, 9), o + Vector2(-10, -2), o + Vector2(-3, -9), o + Vector2(6, -7), o + Vector2(12, 2), o + Vector2(11, 9)]), Color(0.66, 0.65, 0.6)); draw_polyline(PackedVector2Array([o + Vector2(-3, -9), o + Vector2(0, 1), o + Vector2(-5, 9)]), Color(0.4, 0.4, 0.37), 1.5, true)
			"log": draw_line(o + Vector2(-9, 5), o + Vector2(9, -5), Color(0.62, 0.42, 0.25), 9.0, true); draw_circle(o + Vector2(9, -5), 4.6, Color(0.88, 0.7, 0.46)); draw_arc(o + Vector2(9, -5), 2.2, 0, TAU, 12, Color(0.6, 0.42, 0.25), 1.2, true)
			"tire": draw_arc(o, 8.5, 0, TAU, 28, Color(0.23, 0.24, 0.23), 7.0, true); draw_arc(o, 12, 0, TAU, 28, c, 1.3, true); draw_arc(o, 4.6, 0, TAU, 20, c, 1.3, true)
			"sign": draw_line(o + Vector2(0, -2), o + Vector2(0, 12), Color(0.62, 0.42, 0.25), 3.0); draw_rect(Rect2(o + Vector2(-12, -10), Vector2(24, 12)), Color(0.62, 0.42, 0.25)); draw_line(o + Vector2(-8, -6), o + Vector2(8, -6), c, 1.6); draw_line(o + Vector2(-8, -2), o + Vector2(4, -2), c, 1.6)
			"tree": draw_line(o + Vector2(0, 6), o + Vector2(0, 13), Color(0.62, 0.42, 0.25), 3.0); for k in 3: draw_colored_polygon(PackedVector2Array([o + Vector2(-9 + k * 2, 8 - k * 6), o + Vector2(0, -2 - k * 5.5), o + Vector2(9 - k * 2, 8 - k * 6)]), Color(0.4, 0.6, 0.36))
			"build": draw_rect(Rect2(o + Vector2(-9, -1), Vector2(18, 12)), Color(0.62, 0.42, 0.25)); draw_colored_polygon(PackedVector2Array([o + Vector2(-13, 0), o + Vector2(0, -11), o + Vector2(13, 0)]), c); draw_rect(Rect2(o + Vector2(-2, 4), Vector2(5, 7)), Color(0.15, 0.12, 0.1))
			"stamp": for p in [[-7, 5, 4.5], [1, -5, 5.0], [8, 6, 4.0], [-9, -6, 3.0], [1, 7, 2.6]]: draw_circle(o + Vector2(p[0], p[1]), p[2], Color(0.66, 0.65, 0.6))
			"ground": draw_colored_polygon(PackedVector2Array([o + Vector2(-14, 9), o + Vector2(-5, -6), o + Vector2(0, 0), o + Vector2(5, -10), o + Vector2(14, 9)]), Color(0.48, 0.62, 0.36))
			"mud": draw_circle(o + Vector2(-3, 2), 8.0, Color(0.42, 0.28, 0.16)); draw_circle(o + Vector2(6, 4), 5.5, Color(0.42, 0.28, 0.16)); draw_circle(o + Vector2(8, -7), 2.4, Color(0.42, 0.28, 0.16)); draw_circle(o + Vector2(-9, -8), 1.8, Color(0.42, 0.28, 0.16))
			"water": draw_colored_polygon(PackedVector2Array([o + Vector2(0, -12), o + Vector2(7, 0), o + Vector2(8, 5), o + Vector2(4, 10), o + Vector2(0, 11), o + Vector2(-4, 10), o + Vector2(-8, 5), o + Vector2(-7, 0)]), Color(0.36, 0.62, 0.85))
			"trail": draw_polyline(PackedVector2Array([o + Vector2(-11, 10), o + Vector2(-6, 2), o + Vector2(3, 3), o + Vector2(6, -4), o + Vector2(11, -10)]), Color(0.85, 0.68, 0.42), 5.0, true); for p in [Vector2(-11, 10), Vector2(3, 3), Vector2(11, -10)]: draw_circle(o + p, 3.0, c)

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; theme = main.menu.theme; process_mode = PROCESS_MODE_ALWAYS
	_marks = Marks.new(); _marks.ui = self; _marks.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _marks.mouse_filter = MOUSE_FILTER_IGNORE; add_child(_marks)
	_top = _panel(); _top.set_anchors_and_offsets_preset(PRESET_TOP_WIDE); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); _top.add_child(h)
	_btns.menu = _btn(h, "Menu", menu); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", -2); v.custom_minimum_size.x = 300; h.add_child(v); _title = _label(v, "", 21, TITLE); _title.clip_text = true; _title.custom_minimum_size.x = 300; _state = _label(v, "", 16, SOFT)
	_btns.undo = _btn(h, "Undo", func(): ed.step(true)); _btns.redo = _btn(h, "Redo", func(): ed.step(false)); _btns.grid = _btn(h, "Grid off", func(): ed.snap = (ed.snap + 1) % MapEditor.SNAPS.size(); fresh()); _btns.trees = _btn(h, "Hide trees", func(): ed.trees()); _btns.depth = _btn(h, "Mud depth", func(): ed.depth())
	var gap := Control.new(); gap.size_flags_horizontal = SIZE_EXPAND_FILL; gap.mouse_filter = MOUSE_FILTER_IGNORE; h.add_child(gap)
	var room := VBoxContainer.new(); room.add_theme_constant_override("separation", 0); h.add_child(room); _btns.room = _label(room, "Room used", 16, SOFT); _meter = Meter.new(); _meter.custom_minimum_size = Vector2(150, 20); room.add_child(_meter)
	_btns.check = _btn(h, "Check", check); _btns.save = _btn(h, "Save", func(): ed.save()); _btns.drive = _btn(h, "Test drive", func(): ed.drive()); _btns.drive.add_theme_stylebox_override("normal", _box(Color(0.2, 0.42, 0.2))); _btns.help = _btn(h, "Help", func(): guide(0))
	_left = _panel(); _left.position = Vector2(14, 84); var l := VBoxContainer.new(); l.add_theme_constant_override("separation", 5); _left.add_child(l)
	for i in MapEditor.TOOLS.size():
		var t: String = MapEditor.TOOLS[i]; var b := _btn(l, "        " + MapEditor.NAMES[t], func(): ed.use(t)); b.custom_minimum_size = Vector2(166, 41); for q in ["normal", "hover", "pressed"]: b.add_theme_stylebox_override(q, _slim(theme.get_stylebox(q, "Button"))); _tools[t] = b; var ic := Icon.new(); ic.id = t; ic.position = Vector2(12, 3); ic.mouse_filter = MOUSE_FILTER_IGNORE; b.add_child(ic)
		var n := Label.new(); n.text = OS.get_keycode_string(MapEditor.KEYS[t]); n.add_theme_font_size_override("font_size", 15); n.modulate = Color(1, 1, 1, 0.45); n.position = Vector2(146, 9); b.add_child(n)
	_right = _panel(); _right.anchor_left = 1.0; _right.anchor_right = 1.0; _right.offset_left = -364; _right.offset_right = -14; _right.offset_top = 84
	_low = _panel(); _low.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); _low.offset_top = -48; _keys = _label(_low, "", 18); _keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _keys.clip_text = true
	_card = _panel(); _card.visible = false; _card.anchor_left = 0.5; _card.anchor_right = 0.5; _card.offset_left = -400; _card.offset_right = 340; _card.offset_top = 88
	_legend = _panel(); _legend.position = Vector2(14, 658); var g := VBoxContainer.new(); g.add_theme_constant_override("separation", 3); _legend.add_child(g); _label(g, "How deep the mud is", 19, TITLE)
	for i in MudDepth.COLORS.size():
		var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 10); g.add_child(line); var sw := ColorRect.new(); sw.color = MudDepth.COLORS[i]; sw.custom_minimum_size = Vector2(38, 22); sw.size_flags_vertical = SIZE_SHRINK_CENTER; line.add_child(sw)
		var n := _label(line, MudDepth.span(i), 17); n.custom_minimum_size.x = 104; _label(line, MudDepth.WORDS[i], 17)
	_label(g, "For a plain truck, dry. Rain makes mud %d%% deeper." % roundi(float(main.world.mud.rules.rain_deeper) * 100.0), 15, SOFT)
	_toast = _label(self, "", 24, TITLE); _toast.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE); _toast.offset_top = -100; _toast.offset_bottom = -58; _toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; _toast.add_theme_constant_override("outline_size", 8); _toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8)); _toast.mouse_filter = MOUSE_FILTER_IGNORE
	if not main.settings.get("map_guide", false): guide(0)
	fresh()
func _box(c: Color, pad := 11) -> StyleBoxFlat: var b := StyleBoxFlat.new(); b.bg_color = c; b.set_corner_radius_all(5); b.set_content_margin_all(pad); return b
func _slim(b: StyleBox) -> StyleBox: var s := b.duplicate() as StyleBox; s.content_margin_top = 3; s.content_margin_bottom = 3; return s      # twelve tools have to fit
func _panel() -> PanelContainer: var p := PanelContainer.new(); p.add_theme_stylebox_override("panel", _box(DARK, 9)); p.mouse_filter = MOUSE_FILTER_STOP; add_child(p); return p
func _label(p: Node, s: String, sz := 20, c := INK) -> Label: var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", c); p.add_child(l); return l
## Buttons of the editor never keep the focus: the keyboard belongs to the camera.
func _btn(p: Node, s: String, f: Callable, on := true, focus := false) -> Button:
	var b := Button.new(); b.text = s; b.disabled = not on; b.focus_mode = FOCUS_ALL if focus else FOCUS_NONE; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.pressed.connect(func(): main.snd.click.play(); f.call()); p.add_child(b); return b
func say(k: String, p: String) -> String: return main.say(k, p)

# ---------- asked by the editor
func typing() -> bool: var f := get_viewport().gui_get_focus_owner(); return f is LineEdit
func busy() -> bool: return page != "" or typing()
func let_go() -> void: if typing(): get_viewport().gui_get_focus_owner().release_focus()
func over_panel() -> bool:
	if main.using_pad: return false
	var q := get_global_mouse_position()
	for p in [_left, _right, _top, _low, _card, _legend]: if p.visible and p.get_global_rect().has_point(q): return true
	return false
func note(s: String, quiet := false) -> void: _toast.text = s; _toast_left = 2.0 if quiet else 4.0
func testing(yes: bool) -> void:
	if _drive_note: _drive_note.queue_free(); _drive_note = null
	if yes: _drive_note = _label(get_parent(), "Test drive.  %s: back to editing" % say("Esc", "Start"), 24, TITLE); _drive_note.position = Vector2(26, 62); _drive_note.add_theme_constant_override("outline_size", 8); _drive_note.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	else: _guide_look()
func _exit_tree() -> void: if _drive_note: _drive_note.queue_free()
## Numbers, names and buttons that change while you work.
func fresh() -> void:
	if _title == null: return
	_title.text = ed.info.name; _state.text = ("Not saved yet" if ed.dirty() else "Saved") + ("" if ed.layer.theirs.is_empty() else "    + %d other %s in blue" % [ed.layer.theirs.size(), "pack" if ed.layer.theirs.size() == 1 else "packs"]); _state.add_theme_color_override("font_color", AMB if ed.dirty() else SOFT)
	_btns.undo.disabled = ed.undo.is_empty(); _btns.redo.disabled = ed.redo.is_empty(); _btns.grid.text = "Grid off" if ed.snap == 0 else "Grid %s m" % str(MapEditor.SNAPS[ed.snap]).trim_suffix(".0")
	_btns.trees.text = "Show trees" if ed.layer.no_trees else "Hide trees"
	_btns.depth.add_theme_stylebox_override("normal", _box(Color(0.55, 0.33, 0.1)) if ed.depth_on() else theme.get_stylebox("normal", "Button")); _legend.visible = ed.depth_on() and page == ""
	for t in _tools: _tools[t].add_theme_stylebox_override("normal", _slim(_box(Color(0.55, 0.33, 0.1)) if t == ed.tool else theme.get_stylebox("normal", "Button")))
	var f: Array = ed.full(); _meter.v = f[0]; _meter.queue_redraw(); _btns.room.text = "Room used %d%%" % ceili(f[0] * 100.0); _check_in = 0.6
	for r in rows: _show_row(r)
	_guide_look()
func _process(dt: float) -> void:
	_toast_left -= dt; _toast.modulate.a = clampf(_toast_left * 2.0, 0.0, 1.0); _marks.queue_redraw()
	if ed.testing or ed.closed: return
	_mark_row()
	_keys.text = _hint(); _check_in -= dt
	if _check_in <= 0.0 and _check_in > -1.0 and not ed.hold and not ed.layer.busy(): _check_in = -9.0; _found = MapCheck.look(ed); _btns.check.text = "Check: " + MapCheck.note(_found); _btns.check.add_theme_color_override("font_color", Color(1, 0.55, 0.4) if _found.any(func(a): return a.bad) else INK)
	if _step >= 0 and page == "" and _done(_step): next_step()
var _marked := []
## On a controller, the row that the D-pad works on lights up.
func _mark_row() -> void:
	var now := [rows, row if main.using_pad else -1]
	if _marked.size() == 2 and is_same(_marked[0], now[0]) and _marked[1] == now[1]: return
	_marked = now
	for i in rows.size():
		var n: Control = rows[i].node; var here: bool = i == now[1]
		if n is Label: n.add_theme_color_override("font_color", AMB if here else rows[i].get("color", SOFT))
		else: n.add_theme_stylebox_override("normal", _box(Color(0.4, 0.24, 0.08)) if here else theme.get_stylebox("normal", "Button"))
func _hint() -> String:
	var look := "Right mouse: look     W A S D: fly     Space / C: up, down     Shift: fast"
	if main.using_pad:
		var act: String = {"pick": "%s: choose, hold to drag" % say("", "A"), "trail": "%s: next point" % say("", "A")}.get(ed.tool, "%s: %s" % [say("", "A"), "hold to paint" if ed.tool in MapEditor.BRUSHES or ed.sowing() else "hold to delete" if ed.wiping() else "put down"])
		return "%s     LB / RB: tool     D-pad: settings, %s: press     Triggers: down, up     %s: undo     %s: %s     Start: menu" % [act, say("", "X"), say("", "Y"), say("", "Back"), "delete"]
	match ed.tool:
		"pick": return "Drag a ring: turn     Arrow: up, down     Ctrl: in steps     Q E, Z X, N M: turn     R / F: up, down     K: drop     Ctrl+D: copy     Shift+click: more" if ed.sel.size() > 0 else "Click a thing, yours or the map's: choose it     Delete: away     U: show deleted     Shift+click: more     " + look.left(38)
		"ground", "mud", "water": return "Hold left mouse: paint     Wheel: size     B: mud depth     " + look
		"trail": return "Click: next point     Drag a point: move it     Delete: last point away     Enter: done     " + look.left(38)
		"stamp": return ("Hold left mouse: delete what is red     Wheel: size     " if ed.opt.stamp == "erase" else "Click: stamp     Wheel: size     ") + look
	if ed.sowing() or ed.wiping(): return "Hold left mouse: %s     Wheel: size     " % ("plant" if ed.sowing() else "delete what is red") + look
	return "Click: put down     %sQ E, Z X, N M: turn     R / F: up, down     " % ("Wheel: size     " if ed.tool in ["rock", "log", "tree", "build"] else "") + "Right mouse: look     W A S D: fly     Space / C: up, down"

# ---------- the panel on the right
func _pick_row(n: String, k: String, list: Array) -> void: rows.append({"name": n, "kind": "pick", "get": func(): return ed.opt[k], "set": func(v): ed.opt[k] = v; build(), "list": list})
func _slide_row(n: String, k: String, from: float, to: float, step: float, unit := " m", times := 1.0) -> void: rows.append({"name": n, "kind": "slide", "get": func(): return float(ed.opt[k]), "set": func(v): ed.opt[k] = v, "from": from, "to": to, "step": step, "unit": unit, "times": times})
func _do_row(n: String, f: Callable) -> void: rows.append({"name": n, "kind": "do", "set": f})
static func _nice(s: String) -> String: return s.replace("_", " ").capitalize()
func build() -> void:
	if _right == null: return
	let_go(); rows = []; var T: Dictionary = main.obstacles.types; var o := ed.opt; var tires: Array = T.tires.keys().map(func(k): return [k, _nice(k)])
	match ed.tool:
		"pick": _rows_for_chosen()
		"rock": _pick_row("Shape", "shape", [["any", "Any"]] + MapPacks.shapes().keys().map(func(k): return [k, _nice(k)])); _slide_row("Size", "size", 0.15, 4.0, 0.05); _slide_row("Height", "tall", 0.3, 2.0, 0.05, "%", 100.0); _pose_rows()
		"log":
			_pick_row("Kind", "fixed", [[true, "Fixed, never moves"], [false, "Loose, can be pushed"]])
			if o.fixed: _pick_row("Wood", "look", (T.looks.keys() + StoneModel.on("logs")).map(func(k): return [k, _nice(k)])); _slide_row("Length", "length", 1.0, 12.0, 0.25); _slide_row("Thickness", "thick", 0.08, 0.6, 0.02); _pick_row("Roots", "root", [[false, "No"], [true, "Yes"]])
			else: _pick_row("Log", "log", T.logs.keys().map(func(k): return [k, "%s, %.1f m" % [_nice(k), T.logs[k].length]]))
			_pose_rows()
		"tire": _pick_row("Kind", "soft", [[true, "Soft, stays put"], [false, "Loose, can be pushed"]]); _pick_row("Tire", "tire", tires); _pick_row("Lies", "flat", [[true, "Flat"], [false, "Standing"]]); _pose_rows()
		"sign":
			rows.append({"name": "Kind", "kind": "pick", "get": func(): return o.planked, "set": func(v): o.planked = v; build(), "list": [[true, "Trail sign"], [false, "Big board"]]})
			if o.planked: _plank_rows(func(): return o.planks, func(f: Callable, _key): f.call(o.planks))
			else: rows.append({"name": "Text", "kind": "text", "get": func(): return o.text, "set": func(v): o.text = v, "list": MapEditor.SIGNS, "most": 60})
			_pose_rows()
		"tree":
			_pick_row("How", "plant", [["one", "One at a time"], ["paint", "Paint a patch"], ["erase", "Delete trees"]])
			if o.plant != "erase": _pick_row("Kind", "tree", [["pine", "Pine"], ["birch", "Birch"], ["both", "Both"]])
			if o.plant != "one": _slide_row("Brush size", "tree_brush", 2.0, 25.0, 0.5)
			if o.plant == "paint": _slide_row("Space between", "gap", 2.0, 10.0, 0.5); _slide_row("How many", "full", 0.05, 1.0, 0.05, "%", 100.0)
			if o.plant == "erase": _pick_row("Takes", "tree_all", [[false, "Only trees I put down"], [true, "All trees"]])
			else: _slide_row("Tree size", "tree_size", 0.4, 2.0, 0.05, "%", 100.0)
			if o.plant == "one": _pose_rows()
		"build":
			rows.append({"name": "Group", "kind": "pick", "get": func(): return o.group, "set": func(v): o.group = v; o.prop = MapProps.of_group(v)[0]; build(), "list": MapProps.GROUPS})
			_pick_row("What", "prop", MapProps.of_group(o.group).map(func(k): return [k, MapProps.named(k)])); _slide_row("Size", "prop_size", MapProps.SMALL, MapProps.BIG, 0.05, "%", 100.0)
			if ed.on_rail(): _pick_row("Next to another", "join", [[true, "Joins its end"], [false, "Stands alone"]])
			_pose_rows()
		"stamp":
			_pick_row("Stamp", "stamp", [["rocks", "Rock garden"], ["boulders", "Boulders"], ["tires", "Pile of soft tires"], ["loose", "Pile of loose tires"], ["clear", "Clearing without trees"], ["erase", "Delete brush"]]); 
			if o.stamp == "erase":
				_slide_row("Size", "rub_size", 1.0, 30.0, 0.5)
				for q in [["rocks", "Rocks"], ["stones", "Loose stones"], ["logs", "Logs"], ["tires", "Tires"], ["trees", "Trees"], ["signs", "Signs, ford markers"], ["mine", "What I built"]]: rows.append({"name": q[1], "kind": "tick", "get": func(): return o.rub[q[0]], "set": func(v): o.rub[q[0]] = v})
			else: _slide_row("Size", "stamp_size", 1.5, 15.0, 0.5)
			if not o.stamp in ["clear", "erase"]: _slide_row("How many", "many", 0.0, 1.0, 0.05, "%", 100.0)
			if o.stamp in ["tires", "loose"]: _pick_row("Tire", "tire", tires)
			elif not o.stamp in ["clear", "erase"]: _slide_row("Rock height", "high", 0.05, 0.8, 0.01); _pick_row("Turned", "stamp_wild", [[false, "A little"], [true, "Any way up, sunk in"]])
		"ground": _pick_row("Brush", "ground", [["up", "Raise"], ["down", "Lower"], ["smooth", "Smooth"], ["flat", "Flatten"], ["back", "Put back as it was"]]); _slide_row("Size", "ground_size", 3.0, 40.0, 1.0); _slide_row("Strength", "power", 0.0, 1.0, 0.05, "%", 100.0)
		"mud":
			_pick_row("Brush", "mud", [[true, "Add mud"], [false, "Take mud away"]])
			if o.mud: _pick_row("Kind", "mud_kind", Mud.PLACES.keys().map(func(k): return [k, Mud.PLACES[k]]))
			_slide_row("Size", "mud_size", 2.5, 20.0, 0.5); _slide_row("How deep", "mud_deep", 0.05, 0.6, 0.05, " cm", 100.0); rows.append({"name": "Depth colours", "kind": "pick", "get": func(): return ed.depth_on(), "set": func(v): if v != ed.depth_on(): ed.depth(), "list": [[true, "Shown"], [false, "Off"]]})
		"water": _pick_row("Brush", "water", [[true, "Dig a pond"], [false, "Take water away"]]); _slide_row("Size", "water_size", 4.0, 25.0, 0.5); _slide_row("How deep", "water_deep", 0.2, 2.0, 0.1)
		"trail": _rows_for_trail()
	row = clampi(row, 0, maxi(rows.size() - 1, 0))
	for c in _right.get_children(): _right.remove_child(c); c.queue_free()
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 7); _right.add_child(v); var head := MapEditor.NAMES[ed.tool] as String; var about: String = MapEditor.ABOUT[ed.tool]
	if ed.tool == "pick" and ed.sel.size() > 0: head = "%d chosen" % ed.sel.size() if ed.sel.size() > 1 else "Chosen: %s" % {"rock": "rock", "log": "fixed log", "loose": "loose thing", "tire": "soft tire", "sign": "sign", "tree": "tree", "prop": MapProps.named(ed.thing(ed.sel[0]).get("t")).to_lower(), "board": "ford markers"}[ed.thing(ed.sel[0]).k] if not ed.loan.has(ed.sel[0]) else "On the map: " + MapOwn.words(ed.loan[ed.sel[0]].e.id); about = "Drag it to move it. Rings turn it, the arrow lifts it or pushes it in." if ed.sel.size() > 1 or not ed.thing(ed.sel[0]).has("planks") else ""
	if ed.tool == "trail" and ed.trail != 0: head = ed.layer.trails[ed.trail].name; about = "Click to make it longer. Drag a white point to move it. Click on the line to add a point."
	if ed.tool == "tree" and ed.opt.plant != "one": about = "Hold the button and wipe. Trees keep off trails, water and camp." if ed.sowing() else "Hold the button and wipe over the trees that have to go."
	if main.using_pad: about = about.replace("Click", "Press " + say("", "A")).replace("click", "press " + say("", "A")).replace("the button", say("", "A"))
	_label(v, head, 26, TITLE); var a := _label(v, about, 18, INK); a.visible = about != ""; a.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; a.custom_minimum_size.x = 330
	for r in rows: _make_row(v, r)
	if ed.tool == "stamp" and ed.opt.stamp == "erase": about = "Hold the button and wipe over what has to go. The map itself is not harmed: this pack leaves them out."; a.text = about
	elif ed.tool == "stamp": var n := _label(v, "One undo takes the whole stamp back.", 16, SOFT); n.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; n.custom_minimum_size.x = 330
	_right.size = Vector2(350, 0); _right.offset_left = -364; _right.offset_right = -14
## With Ctrl held a slider goes in steps.
func _to(v: float, step: float) -> float: return snappedf(v, step) if Input.is_key_pressed(KEY_CTRL) else v
## The planks of a trail sign. `planks` gives them, `change` runs something on them.
func _plank_rows(planks: Callable, change: Callable) -> void:
	var o := ed.opt; var n: int = planks.call().size(); o.plank = clampi(o.plank, 0, n - 1); var i: int = o.plank; var it := func() -> Dictionary: var l: Array = planks.call(); return l[mini(i, l.size() - 1)]
	if n > 1: rows.append({"name": "Plank", "kind": "pick", "get": func(): return int(o.plank), "set": func(v): o.plank = v; _build_soon(), "list": range(n).map(func(k): return [k, "%d of %d, %s" % [k + 1, n, "top" if k == 0 else "bottom" if k == n - 1 else "middle"]])})
	rows.append({"name": "Text (type anything)", "kind": "text", "get": func(): return it.call().text, "set": func(v): change.call(func(l): l[i].text = MapPacks.text(v, PlankSign.LETTERS), "text"), "list": MapEditor.SIGNS, "most": PlankSign.LETTERS})
	rows.append({"name": "Arrow", "kind": "pick", "get": func(): return it.call().arrow, "set": func(v): change.call(func(l): l[i].arrow = v, ""), "list": PlankSign.ARROWS})
	var tags := [["", "None"]]; for t in main.signs.trails: tags.append([str(t.name), "%s  %s" % [t.num, t.name]])
	var now: String = it.call().tag; if now != "" and not tags.any(func(t): return t[0] == now): tags.append([now, now + " (not here)"])
	rows.append({"name": "Trail tag", "kind": "pick", "get": func(): return it.call().tag, "set": func(v): change.call(func(l): var was: String = l[i].text; l[i].tag = v; if v != "" and (was in ["", "Trail name"] or tags.any(func(t): return t[0] == was)): l[i].text = v, "tag"), "list": tags})
	if n < PlankSign.MOST: _do_row("Add a plank", func(): change.call(func(l): l.append(PlankSign.fresh("Trail name", "left" if l[-1].arrow == "right" else "right")), ""); o.plank = n; _build_soon())
	if n > 1: _do_row("Remove plank", func(): change.call(func(l): l.remove_at(i), ""); _build_soon())
func _build_soon() -> void: build.call_deferred()
## How the next thing will stand: for every tool that puts things down.
func _pose_rows() -> void:
	var t: String = ed.tool; var loose: bool = t == "log" and not ed.opt.fixed or t == "tire" and not ed.opt.soft
	if not ed.on_rail(): rows.append({"name": "Turned", "kind": "pick", "get": func(): return int(ed.opt.wild), "set": func(v): ed.opt.wild = v; build(), "list": [[0, "Exactly as set here"], [1, "A little"], [2, "Random, each another way"]] if t == "rock" else [[1, "As set here"], [2, "Random, each another way"]]})
	if ed.opt.wild == 0 and t != "rock": ed.opt.wild = 1
	if ed.opt.wild == 2 and not ed.on_rail(): return
	if not loose: rows.append({"name": "In the ground", "kind": "slide", "get": func(): return float(ed.opt.under[t]) * 100.0, "set": func(v): ed.opt.under[t] = _to(v, 10.0) * 0.01, "show": func(): var u := roundi(float(ed.opt.under[t]) * 100.0); return "%d%% in the ground" % u if u > 0 else "on the ground" if u == 0 else "raised", "from": -100.0, "to": 100.0 * (MapPose.MOST_SIGN if t in ["sign", "tree"] else MapPose.MOST), "step": 1.0 if t != "tree" else 0.5, "pad": 5.0, "unit": "", "times": 1.0})
	for q in [["Turn, Y", "turn", 1], ["Tip, X", "tip", 0], ["Roll, Z", "roll", 2]]: rows.append({"name": q[0], "color": MapPose.COLORS[q[2]], "kind": "slide", "get": func(): return float(ed.opt[q[1]]), "set": func(v): ed.opt[q[1]] = _to(v, 15.0), "from": 0.0 if q[2] == 1 else -180.0, "to": 359.0 if q[2] == 1 else 180.0, "step": 1.0, "pad": 15.0, "unit": "°", "times": 1.0})
func fresh_rows() -> void: for r in rows: _show_row(r)
func _rows_for_chosen() -> void:
	if ed.sel.is_empty():
		_do_row("Delete brush", func(): ed.opt.stamp = "erase"; ed.use("stamp")); _do_row("Hide deleted" if ed.ghosts else "Show deleted", func(): ed.show_ghosts(not ed.ghosts))
		if ed.ghosts and ed.layer.gone.size() > 0: _do_row("Bring back all (%d)" % ed.layer.gone.size(), func(): ed.bring_back(ed.layer.gone.keys()))
		return
	if ed.sel.all(func(k): return ed.thing(k).k == "board"): _do_row("Delete", func(): ed.remove()); return
	var one: Dictionary = ed.thing(ed.sel[0]) if ed.sel.size() == 1 else {}
	var planks_ := []
	if one.has("planks"): _plank_rows(func(): return ed.thing(ed.sel[0]).planks if ed.sel.size() == 1 and ed.thing(ed.sel[0]).has("planks") else [PlankSign.fresh()], func(f: Callable, key: String): if ed.sel.size() == 1 and ed.thing(ed.sel[0]).has("planks"): ed._each("change the sign", func(t): f.call(t.planks), key))
	if one.has("planks"): planks_ = rows.filter(func(r): return r.kind == "do"); rows = rows.filter(func(r): return r.kind != "do")
	elif one.get("k") == "sign": rows.append({"name": "Text", "kind": "text", "get": func(): return ed.thing(ed.sel[0]).text if ed.sel.size() == 1 else "", "set": func(v): var s := MapPacks.text(v, 60); if ed.sel.size() == 1: ed._each("change the text", func(o): o.text = s, "text"), "list": MapEditor.SIGNS, "most": 60})
	var first := func() -> Dictionary: return ed.thing(ed.sel[0]) if ed.sel.size() > 0 and (ed.loan.has(ed.sel[0]) or ed.layer.things.has(ed.sel[0])) else {}
	rows.append({"name": "In the ground", "kind": "slide", "get": func(): var o: Dictionary = first.call(); return ed.pose.share(o) * 100.0 if not o.is_empty() else 0.0, "set": func(v): ed._each("raise or lower", func(o): ed.pose.put_share(o, _to(v, 10.0) * 0.01), "share"), "show": func(): var o: Dictionary = first.call(); return ed.pose.words(o) if not o.is_empty() else "", "from": -100.0, "to": 100.0 * MapPose.MOST, "step": 1.0, "unit": "", "times": 1.0})
	for i in [1, 0, 2]: rows.append({"name": ["Tip, X", "Turn, Y", "Roll, Z"][i], "color": MapPose.COLORS[i], "kind": "slide", "get": func(): return ed.pose.angles(ed.sel[0])[i] if ed.sel.size() > 0 and (ed.loan.has(ed.sel[0]) or ed.layer.things.has(ed.sel[0])) else 0.0, "set": func(v): ed.pose.put_angle(i, _to(v, 15.0)), "from": -180.0, "to": 180.0, "step": 1.0, "pad": 15.0, "unit": "°", "times": 1.0})
	if ed.sel.any(func(k): return ed.thing(k).k in ["rock", "log", "tree", "prop"]): rows.append({"name": "Size", "kind": "nudge", "set": func(d): ed.grow(1.1 if d > 0 else 1.0 / 1.1)})
	_do_row("Level", func(): ed.level()); _do_row("Drop to ground", func(): ed.drop())
	if not one.has("planks"): _do_row("Random", func(): ed.random_turn()); _do_row("Put it back", func(): ed.pose.put_back())      # a sign needs the room
	else: for r in planks_: rows.append(r)
	_do_row("Copy", func(): ed.copy()); _do_row("Delete", func(): ed.remove())
func _rows_for_trail() -> void:
	if ed.trail == 0: _pick_row("Difficulty", "stars", [[1, "1  Easy"], [2, "2  Medium"], [3, "3  Hard"], [4, "4  Extreme"]]); _slide_row("Width", "width", 2.4, 8.0, 0.2); return
	var get_ := func(k: String): return func(): return ed.layer.trails[ed.trail][k] if ed.layer.trails.has(ed.trail) else 0
	rows.append({"name": "Name", "kind": "text", "get": get_.call("name"), "set": func(v): var s := MapPacks.text(v, 24); if s != "" and ed.trail != 0: ed.set_trail("name", s, "name"), "list": MapEditor.TRAIL_NAMES, "most": 24})
	rows.append({"name": "Difficulty", "kind": "pick", "get": func(): return int(get_.call("stars").call()), "set": func(v): ed.set_trail("stars", float(v)), "list": [[1, "1  Easy"], [2, "2  Medium"], [3, "3  Hard"], [4, "4  Extreme"]]})
	rows.append({"name": "Width", "kind": "slide", "get": func(): return float(get_.call("width").call()), "set": func(v): if ed.trail != 0: ed.set_trail("width", snappedf(v, 0.1), "width"), "from": 2.4, "to": 8.0, "step": 0.2, "unit": " m", "times": 1.0})
	_do_row("Level the ground under it", func(): ed.brush.level_trail(ed.trail); note("The ground under the trail is level now")); _do_row("Done", func(): ed.cancel()); _do_row("Delete last point", func(): ed.remove()); _do_row("Delete this trail", func(): var k := ed.trail; ed.trail = 0; ed.change_trail("delete the trail", k, null); build())
func _make_row(p: Node, r: Dictionary) -> void:
	if r.kind == "do":      # two beside each other for what is chosen, so all of it fits
		if ed.tool == "pick":
			if p.get_child_count() == 0 or not p.get_child(-1) is GridContainer: var two := GridContainer.new(); two.columns = 2; p.add_child(two)
			p = p.get_child(-1)
		r.node = _btn(p, r.name, func(): r.set.call()); r.node.add_theme_font_size_override("font_size", 18); r.node.size_flags_horizontal = SIZE_EXPAND_FILL; return
	if r.kind == "tick": r.node = _btn(p, "", func(): r.set.call(not r.get.call()); _show_row(r)); r.node.add_theme_font_size_override("font_size", 17); r.value = r.node; var q := _box(Color(0.13, 0.16, 0.14), 5); q.content_margin_left = 12; r.node.add_theme_stylebox_override("normal", q); _show_row(r); return
	var g := VBoxContainer.new(); g.add_theme_constant_override("separation", 1); p.add_child(g); var h := HBoxContainer.new(); g.add_child(h); r.node = _label(h, r.name, 18, SOFT); r.node.size_flags_horizontal = SIZE_EXPAND_FILL
	match r.kind:
		"slide":
			r.value = _label(h, "", 18); var s := HSlider.new(); s.min_value = r.from; s.max_value = r.to; s.step = r.step; s.focus_mode = FOCUS_NONE; s.custom_minimum_size = Vector2(330, 24); s.set_value_no_signal(r.get.call()); g.add_child(s); r.slider = s; s.value_changed.connect(func(x): r.set.call(x); _show_row(r)); s.drag_started.connect(func(): ed.slid(true)); s.drag_ended.connect(func(_c): ed.slid(false))
		"pick":
			var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 4); g.add_child(line); _small(line, "‹", func(): _turn(r, -1)); r.value = _small(line, "", func(): _turn(r, 1)); r.value.size_flags_horizontal = SIZE_EXPAND_FILL; r.value.alignment = HORIZONTAL_ALIGNMENT_CENTER; r.value.clip_text = true; _small(line, "›", func(): _turn(r, 1))
		"nudge":
			var line := HBoxContainer.new(); line.add_theme_constant_override("separation", 4); h.add_child(line)
			for d in [-1, 1]: var b := _small(line, "−" if d < 0 else "+", func(): r.set.call(d)); b.custom_minimum_size.x = 62; b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		"text":
			var e := LineEdit.new(); e.text = str(r.get.call()); e.max_length = r.most; e.custom_minimum_size = Vector2(330, 40); e.focus_mode = FOCUS_CLICK; g.add_child(e); r.value = e; e.text_changed.connect(func(s): r.set.call(s)); e.text_submitted.connect(func(_s): e.release_focus())
	_show_row(r)
func _small(p: Node, s: String, f: Callable) -> Button:
	var b := _btn(p, s, f); b.add_theme_font_size_override("font_size", 19); var q := _box(Color(0.16, 0.2, 0.17), 5); q.content_margin_left = 13; q.content_margin_right = 13; b.add_theme_stylebox_override("normal", q); var w := q.duplicate(); w.bg_color = Color(0.55, 0.33, 0.1); b.add_theme_stylebox_override("hover", w); return b
func _show_row(r: Dictionary) -> void:
	match r.kind:
		"slide":
			if not is_instance_valid(r.get("value")): return
			var v: float = r.get.call(); r.slider.set_value_no_signal(v)
			if r.has("show"): r.value.text = r.show.call(); return
			var x: float = v * r.times; r.value.text = ("%d" % roundi(x) if r.step * r.times >= 1.0 else "%.2f" % x if r.step < 0.05 else "%.1f" % x if absf(r.step - 0.05) > 0.001 else "%.2f" % x) + r.unit
		"tick": if is_instance_valid(r.value): r.value.text = ("✔   " if r.get.call() else "      ") + r.name; r.value.add_theme_color_override("font_color", AMB if r.get.call() else SOFT)
		"pick": var now = r.get.call(); for q in r.list: if typeof(q[0]) == typeof(now) and q[0] == now: r.value.text = q[1]
		"text": if is_instance_valid(r.get("value")) and not r.value.has_focus() and r.value.text != str(r.get.call()): r.value.text = str(r.get.call())
func _turn(r: Dictionary, by: int) -> void:
	var now = r.get.call(); var i := 0
	for k in r.list.size(): var q = r.list[k][0] if r.kind == "pick" else r.list[k]; if typeof(q) == typeof(now) and q == now: i = k
	var to = r.list[posmod(i + by, r.list.size())]; r.set.call(to[0] if r.kind == "pick" else to); if r.kind == "text" and is_instance_valid(r.value): r.value.text = to
	fresh()
## The D-pad: up and down pick a row, left and right change it.
func dpad(b: JoyButton) -> void:
	if rows.is_empty(): return
	if b == JOY_BUTTON_DPAD_UP or b == JOY_BUTTON_DPAD_DOWN: row = posmod(row + (1 if b == JOY_BUTTON_DPAD_DOWN else -1), rows.size()); return
	var by := 1 if b == JOY_BUTTON_DPAD_RIGHT else -1; var r: Dictionary = rows[row]
	match r.kind:
		"slide": r.set.call(clampf(snappedf(float(r.get.call()) + r.get("pad", r.step * (2 if (r.to - r.from) / r.step > 40.0 else 1)) * by, r.step), r.from, r.to)); _show_row(r)
		"pick", "text": _turn(r, by)
		"tick": r.set.call(by > 0); _show_row(r)
		"nudge": r.set.call(by)
func press_row() -> void:
	if rows.is_empty(): return
	var r: Dictionary = rows[row]
	if r.kind == "do": main.snd.click.play(); r.set.call()
	elif r.kind in ["pick", "text"]: _turn(r, 1)
	elif r.kind == "tick": r.set.call(not r.get.call()); _show_row(r)
	elif r.kind == "nudge": r.set.call(1)

# ---------- pages
func _open(p: String, title: String) -> VBoxContainer:
	shut(); page = p; for q in [_left, _right, _top, _low, _card, _legend]: q.visible = false
	ed.hold = false; ed.looking = false; _holder = Control.new(); _holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(_holder); var c := ColorRect.new(); c.color = Color(0.03, 0.045, 0.04, 0.86); c.set_anchors_and_offsets_preset(PRESET_FULL_RECT); _holder.add_child(c)
	var v := VBoxContainer.new(); v.position = Vector2(150, 90); v.custom_minimum_size.x = 640; v.add_theme_constant_override("separation", 9); _holder.add_child(v); _label(v, title, 44, TITLE); return v
func shut() -> void:
	page = ""; for q in [_left, _right, _top, _low]: q.visible = true
	_card.visible = _step >= 0; _legend.visible = ed.depth_on()
	if _holder: _holder.queue_free(); _holder = null
	if is_inside_tree(): let_go()
func _wide(p: Node, s: String, sz := 20, c := INK) -> Label: var l := _label(p, s, sz, c); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 820; return l
func menu() -> void:
	var v := _open("menu", ed.info.name); _wide(v, "Not saved yet" if ed.dirty() else "Everything is saved", 20, AMB if ed.dirty() else SOFT)
	_btn(v, "Keep editing", shut, true, true).grab_focus(); _btn(v, "Save", func(): ed.save(); menu(), true, true); _btn(v, "Test drive", func(): shut(); ed.drive(), true, true); _btn(v, "Test with: %s" % ("a built truck" if ed.opt.built else "your own truck as it is"), func(): ed.opt.built = not ed.opt.built; menu(), true, true)
	_btn(v, "Check for mistakes", check, true, true); _btn(v, "Name and about", names, true, true); _btn(v, "Grid: %s" % ("off" if ed.snap == 0 else "%s m" % MapEditor.SNAPS[ed.snap]), func(): ed.snap = (ed.snap + 1) % MapEditor.SNAPS.size(); fresh(); menu(), true, true); _btn(v, "Mud depth colours: %s" % ("on" if ed.depth_on() else "off"), func(): ed.depth(); menu(), true, true); _btn(v, "Show trees" if ed.layer.no_trees else "Hide trees", func(): ed.trees(); menu(), true, true); _btn(v, "Show other packs", other_packs, true, true); _btn(v, "Show the five steps again", func(): shut(); guide(0), true, true); _btn(v, "Keys and buttons", keys, true, true); _btn(v, "Leave the editor", leave, true, true)
## See what others built while you build. Their things are blue and stay out of this pack.
func other_packs() -> void:
	var v := _open("others", "Show other packs"); _wide(v, "See the work of others in blue while you build. You cannot change it, and it is not saved in your pack. Lines on the ground show where they changed it.", 20); var list := MapPacks.list().filter(func(p): return p.wrong == "" and p.id != ed.info.id); var first: Button = null
	for p in list.slice(0, 9):
		var on: bool = ed.others.has(p.id); var b := _btn(v, "%s   %s%s" % ["✔" if on else "    ", p.name, "   (switched on for playing)" if p.on else ""], func():
			ed.show_others(ed.others.filter(func(i): return i != p.id) if on else ed.others + [p.id]); other_packs(), on or ed.others.size() < MapPacks.MOST_ON, true)
		if on: b.add_theme_color_override("font_color", Color(0.55, 0.8, 1.0))
		if first == null: first = b
	if list.is_empty(): _wide(v, "There are no other packs yet. Import the one your friend made on the Map editor page.", 20, SOFT)
	_btn(v, "Back", shut, true, true).grab_focus()
func leave() -> void:
	if not ed.dirty(): ed.leave(); return
	var v := _open("leave", "Save before you go?"); _wide(v, "What you did since the last save would be lost.", 22); _btn(v, "Save and leave", func(): if ed.save() == "": ed.leave(), true, true).grab_focus(); _btn(v, "Leave without saving", func(): ed._auto_wait(); MapPacks.erase(ed.info.id, MapPacks.AUTO); ed.leave(), true, true); _btn(v, "Keep editing", shut, true, true)
func names() -> void:
	var v := _open("names", "Name and about")
	for r in [["name", "Name of the pack", 32], ["author", "Made by", 24], ["about", "What is in it", 200]]:
		_label(v, r[1], 20, AMB); var e := LineEdit.new(); e.text = ed.info[r[0]]; e.max_length = r[2]; e.custom_minimum_size = Vector2(760, 46); v.add_child(e)
		e.text_changed.connect(func(s): var t := MapPacks.text(s, r[2]); if t != "" or r[0] != "name": ed.info[r[0]] = t; ed.saved_at = -1; fresh())
	_btn(v, "Done", func(): shut(); fresh(), true, true).grab_focus()
func check() -> void:
	_found = MapCheck.look(ed); var v := _open("check", "Check: " + MapCheck.note(_found)); _btn(v, "Back", shut, true, true).grab_focus()
	if _found.is_empty(): _wide(v, "Nothing wrong. This pack is ready to share.", 22, SOFT)
	for a in _found.slice(0, 9):
		var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 14); v.add_child(h); var b := _btn(h, "Show me", func(): shut(); ed.look_from(a.at + Vector3(0, 9, 13), a.at), a.at != null, true); b.custom_minimum_size.x = 120; b.modulate.a = 1.0 if a.at != null else 0.0
		var l := _wide(h, a.text, 20, Color(1, 0.6, 0.45) if a.bad else INK); l.custom_minimum_size.x = 640; l.size_flags_vertical = SIZE_SHRINK_CENTER
	if _found.size() > 9: _label(v, "and %d more" % (_found.size() - 9), 18, SOFT)
	var r := VBoxContainer.new(); r.position = Vector2(1060, 170); r.add_theme_constant_override("separation", 6); _holder.add_child(r); _label(r, "Room in the pack", 26, AMB); var g := GridContainer.new(); g.columns = 2; g.add_theme_constant_override("h_separation", 30); g.add_theme_constant_override("v_separation", 6); r.add_child(g)
	for k in MapPacks.LIMITS: _label(g, MapPacks.WORDS[k].left(1).to_upper() + MapPacks.WORDS[k].substr(1), 19); var f: float = float(ed.used(k)) / MapPacks.LIMITS[k]; _label(g, "%d of %d" % [ed.used(k), MapPacks.LIMITS[k]] if not k in ["water", "mud", "ground"] else "%d%%" % ceili(f * 100.0), 19, SOFT if f < 0.85 else Color(1, 0.6, 0.45))
func keys() -> void:
	var v := _open("keys", "Keys and buttons"); var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 44); g.add_theme_constant_override("v_separation", 5); v.add_child(g)
	for r in [["", "Keyboard and mouse", "Controller"], ["Look around", "Hold right mouse", "Right stick"], ["Fly", "W A S D", "Left stick"], ["Up / down", "Space / C", "Right / left trigger"], ["Fast", "Hold Shift", "Right stick click"], ["Use the tool", "Left mouse", "A"], ["Pick a tool", "1 to 0, V, Y", "LB / RB"], ["Settings of the tool", "Panel on the right", "D-pad, X presses"], ["Size", "Mouse wheel", "D-pad"], ["Turn Y / tip X / roll Z", "Q E / Z X / N M, or the rings", "D-pad, or A on a ring"], ["Out of / into the ground", "R / F, or the arrow", "D-pad, or A on the arrow"], ["Level / drop / random", "L / K / J", "D-pad, X"], ["In steps: 15°, 10 cm", "Hold Ctrl", "D-pad"], ["Undo / redo", "Ctrl+Z / Ctrl+Y", "Y / left stick click"], ["Copy / delete", "Ctrl+D / Delete", "D-pad / Back"], ["Show what was deleted", "U", "D-pad, Move tool"], ["Choose several", "Shift+click, Ctrl+A", ""], ["Grid / hide trees", "G / T", "Menu"], ["Mud depth colours", "B", "Menu, or Mud tool"], ["Show other packs", "O", "Menu"], ["Test drive", "P", "Menu"], ["Save", "Ctrl+S", "Menu"], ["Menu, or let go", "Esc", "Start / B"]]:
		for i in 3: _label(g, r[i], 19, AMB if r[0] == "" else INK)
	_btn(v, "Back", shut, true, true).grab_focus()

# ---------- five steps for the first time
func guiding() -> bool: return _step >= 0
func guide(i: int) -> void: _step = i; _guide_from = {"flown": ed.flown, "things": ed._next, "undo": ed._steps, "drove": false, "saved": ed.saved_at}; ed.drove = false; _guide_look()
func _done(i: int) -> bool:
	match i:
		0: return ed.flown > _guide_from.flown + 25.0
		1: return ed._next > _guide_from.things and ed.undo.size() > 0
		2: return ed._steps > _guide_from.undo and ed.undo.size() > 0 and ed.undo[-1].ch.has("ground")
		3: return ed.drove and not ed.testing
		4: return not ed.dirty() and ed.saved_at != 0
	return false
func next_step() -> void:
	if _step < 0: return
	if _step == 4: _step = -1; main.settings.map_guide = true; main.keep_settings(); _guide_look(); note("That is all. Have fun building"); return
	guide(_step + 1); main.snd.chime.play()
func _guide_look() -> void:
	if _card == null: return
	_card.visible = _step >= 0 and page == ""
	if _step < 0: return
	for c in _card.get_children(): _card.remove_child(c); c.queue_free()
	var t: Array = [["Look around", "Hold the right mouse button and move the mouse to look. Fly with W A S D. Space goes up, C goes down.", "Look with the right stick, fly with the left stick. The triggers go up and down."],
		["Put something down", "Choose Rock on the left, or press 2. Then click on the ground.", "Press RB until Rock lights up on the left. Then press %s: the cross in the middle shows where it goes." % say("", "A")],
		["Shape the ground", "Choose Ground, or press 7. Hold the left button on the grass and a hill grows. The wheel changes the size.", "Press RB until Ground lights up. Hold %s and a hill grows." % say("", "A")],
		["Try it", "Press P. Your truck lands where you look. Drive over what you made, then press Esc to come back.", "Press Start, then Test drive. Your truck lands where you look. Press Start again to come back."],
		["Save it", "Press Ctrl+S. If something goes wrong, Ctrl+Z takes it back, as often as you like.", "Press Start, then Save. If something goes wrong, %s takes it back, as often as you like." % say("", "Y")]][_step]
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 6); _card.add_child(v); _label(v, "Step %d of 5:  %s" % [_step + 1, t[0]], 28, TITLE); var l := _label(v, t[2] if main.using_pad else t[1], 23); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 700
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); v.add_child(h); _btn(h, "Next  (%s)" % say("Tab", "Left stick click"), next_step); _btn(h, "Close the steps", func(): _step = -1; main.settings.map_guide = true; main.keep_settings(); _guide_look()); _card.size = Vector2(740, 0)

# ---------- marks in the world, drawn on the screen so nothing new has to be prepared by the graphics card
class Marks extends Control:
	var ui: EditorUi
	func at(p: Vector3) -> Vector2: return ui.main.cam.unproject_position(p)
	func line(pts: PackedVector3Array, c: Color, w := 2.0, close := false) -> void:
		var run := PackedVector2Array(); var cam: Camera3D = ui.main.cam; var n := pts.size()
		for i in n + int(close):
			var p := pts[i % n]
			if cam.is_position_behind(p):
				if run.size() > 1: draw_polyline(run, c, w, true)
				run = PackedVector2Array(); continue
			run.append(at(p))
		if run.size() > 1: draw_polyline(run, c, w, true)
	func ring(c: Vector3, r: float, col: Color, w := 2.5) -> void:
		var L := ui.ed.layer; var pts := PackedVector3Array()
		for k in 48: var a := TAU * k / 48; var x := c.x + cos(a) * r; var z := c.z + sin(a) * r; pts.append(Vector3(x, L.top(x, z) + 0.12, z))
		line(pts, Color(0, 0, 0, 0.45), w + 2.5, true); line(pts, col, w, true)
	func cage(o: Dictionary, col: Color, w := 2.0) -> void:
		var b := ui.ed.box(o); var t := ui.ed.layer.place_of(o); var q := []
		for i in 8: q.append(t * (b[1] + b[0] * Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1)))
		for e in [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]: line(PackedVector3Array([q[e[0]], q[e[1]]]), col, w)
	func _draw() -> void:
		var ed := ui.ed
		if ed.testing or ed.closed or ui.page != "" or ui.main.cam == null: return
		var L := ed.layer; var amb := Color(1, 0.68, 0.25)
		if ed.snap > 0 and ed.aim.ok and not ed.tool in MapEditor.BRUSHES:      # the grid close to the pointer
			var s: float = MapEditor.SNAPS[ed.snap]; var p: Vector3 = ed.aim.pos; var x0 := snappedf(p.x, s); var z0 := snappedf(p.z, s)
			for i in range(-6, 7):
				var a := PackedVector3Array(); var b := PackedVector3Array()
				for k in range(-6, 7): a.append(Vector3(x0 + k * s, L.top(x0 + k * s, z0 + i * s) + 0.05, z0 + i * s)); b.append(Vector3(x0 + i * s, L.top(x0 + i * s, z0 + k * s) + 0.05, z0 + k * s))
				line(a, Color(1, 1, 1, 0.22), 1.0); line(b, Color(1, 1, 1, 0.22), 1.0)
		_theirs()
		if ed.tool == "pick":
			if ed.aim.thing != 0 and L.things.has(ed.aim.thing) and not ed.sel.has(ed.aim.thing): cage(L.things[ed.aim.thing], Color(1, 1, 1, 0.65), 1.5)
			if ed.aim.has("own") and not ed.loan.values().any(func(l): return l.e.key == ed.aim.own.key):      # a thing of the map, with its name
				var o := L.own.thing(ed.aim.own); cage(o, Color(0.75, 1.0, 0.75, 0.9), 2.0); var q := ed.pointer() + Vector2(20, -12); var s := MapOwn.words(ed.aim.own.id); draw_string_outline(ThemeDB.fallback_font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 7, Color(0, 0, 0, 0.85)); draw_string(ThemeDB.fallback_font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.8, 1.0, 0.8))
			for k in ed.sel.slice(0, 80): if ed.loan.has(k): cage(ed.loan[k].o, amb, 2.5)
			for k in ed.sel.slice(0, 80): if L.things.has(k): cage(L.things[k], amb, 1.5)
			if ed.sel.size() > 0 and not ed.sel.any(func(k): return ed.thing(k).k == "board"): _handles()
		if ed.tool in MapEditor.BRUSHES and ed.aim.ok:
			var r: float = ed.opt[ed.tool + "_size"]; var col: Color = {"ground": Color(0.6, 0.95, 0.5), "mud": Color(0.85, 0.6, 0.35), "water": Color(0.5, 0.8, 1.0)}[ed.tool]
			if ed.tool == "ground" and ed.opt.ground in ["down", "back"] or ed.tool != "ground" and not ed.opt[ed.tool]: col = Color(1, 0.6, 0.45)
			ring(ed.aim.pos, r, col); ring(ed.aim.pos, r * 0.45, Color(col, 0.5), 1.5)
		if ed.tool == "stamp" and ed.aim.ok and ed.opt.stamp != "erase": ring(ed.aim.pos, ed.opt.stamp_size, amb)
		elif ed.sowing() and ed.aim.ok: ring(ed.aim.pos, ed.opt.tree_brush, Color(0.6, 0.95, 0.5))
		elif ed.wiping() and ed.aim.ok: ring(ed.aim.pos, ed.rub_r(), Color(1, 0.3, 0.22), 3.0); _marked(ed.aim.ground if ed.aim.has("ground") else ed.aim.pos)
		if ed.tool == "trail":
			for k in L.trails:
				var t: Dictionary = L.trails[k]; var mine: bool = k == ed.trail; var col: Color = SideTrails.COLOR[int(t.stars)].lightened(0.15)
				if L.lines.has(k): var pts := PackedVector3Array(); for p in L.lines[k].pts: pts.append(Vector3(p[0], p[1] + 0.25, p[2])); line(pts, Color(0, 0, 0, 0.5), 6.0 if mine else 4.0); line(pts, col, 3.5 if mine else 2.0)
				for i in t.pts.size():
					var a: Array = ed.draft if mine and i == ed.spot and ed.draft.size() == 2 else t.pts[i]; var w := Vector3(a[0], L.top(a[0], a[1]) + 0.25, a[1])
					if ui.main.cam.is_position_behind(w): continue
					var q := at(w)
					if mine: draw_circle(q, 10 if i == ed.spot else 8, Color.BLACK); draw_circle(q, 8 if i == ed.spot else 6, amb if i == ed.spot else Color.WHITE)
					if i == 0 or i == t.pts.size() - 1: var s: String = "%s: start" % t.name if i == 0 else "end"; draw_string_outline(ThemeDB.fallback_font, q + Vector2(14, 6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0, 0, 0, 0.8)); draw_string(ThemeDB.fallback_font, q + Vector2(14, 6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col)
			var from = null
			if ed.trail == 0 and ed.draft.size() == 2: from = ed.draft
			elif ed.trail != 0 and ed._drag.is_empty(): from = L.trails[ed.trail].pts[-1]
			if from != null and ed.aim.ok:
				var a := Vector2(from[0], from[1]); var b := Vector2(ed.aim.pos.x, ed.aim.pos.z); var pts := PackedVector3Array(); var far := a.distance_to(b)
				if far < 300.0:
					for i in 25: var p := a.lerp(b, i / 24.0); pts.append(Vector3(p.x, L.top(p.x, p.y) + 0.25, p.y))
					var deg := roundi(rad_to_deg(atan(absf(pts[24].y - pts[0].y) / maxf(far, 0.1)))); line(pts, Color(1, 1, 1, 0.7), 2.0)
					if not ui.main.cam.is_position_behind(pts[24]): var s := "%d m   %d°" % [roundi(far), deg]; draw_string_outline(ThemeDB.fallback_font, at(pts[24]) + Vector2(18, -10), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, 6, Color(0, 0, 0, 0.8)); draw_string(ThemeDB.fallback_font, at(pts[24]) + Vector2(18, -10), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(1, 0.55, 0.4) if deg > 40 else Color.WHITE)
			if ed.trail == 0 and ed.draft.size() == 2: var w := Vector3(ed.draft[0], L.top(ed.draft[0], ed.draft[1]) + 0.25, ed.draft[1]); if not ui.main.cam.is_position_behind(w): draw_circle(at(w), 8, Color.BLACK); draw_circle(at(w), 6, amb)
			if ed.aim.ok: ring(ed.aim.pos, float(ed.opt.width) * 0.5 if ed.trail == 0 else float(L.trails[ed.trail].width) * 0.5, Color.WHITE, 1.5)
		if ed.aim.has("pos") and ed.aim.ok and not ed.looking: _depth(ed.aim.ground if ed.aim.has("ground") else ed.aim.pos)
		if ui.main.using_pad: var c := size * 0.5; for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]: draw_line(c + d * 6, c + d * 18, Color(0, 0, 0, 0.6), 5.0); draw_line(c + d * 6, c + d * 18, Color.WHITE, 2.0)
	## What the delete brush would take, in red.
	func _marked(p: Vector3) -> void:
		var ed := ui.ed; var r := ed.rub_r(); var kinds := ed.rub_kinds(); var n := 0
		if ed.tool == "tree":
			for k in ed.layer.things: var o: Dictionary = ed.layer.things[k]; if n < 60 and o.k == "tree" and Vector2(o.at[0] - p.x, o.at[2] - p.z).length() < r: n += 1; cage(o, Color(1, 0.35, 0.28), 2.0)
		for x in range(floori((p.x - r) / 64.0), floori((p.x + r) / 64.0) + 1): for z in range(floori((p.z - r) / 64.0), floori((p.z + r) / 64.0) + 1):
			for e in ed.layer.own.here(Vector2i(x, z)):
				if n > 60 or not e.id[0] in kinds or Vector2(e.id[2] - p.x, e.id[3] - p.z).length() > r or not ed.layer.own.there(e): continue
				n += 1; cage(ed.layer.own.thing(e), Color(1, 0.35, 0.28), 2.0)
	## Three rings to turn what is chosen and an arrow to lift it or push it into the ground.
	func _handles() -> void:
		var P := ui.ed.pose; var c := P.middle(); var cam: Camera3D = ui.main.cam; var f := ThemeDB.fallback_font; var g: Dictionary = ui.ed._drag
		if cam.is_position_behind(c): return
		var r := P.radius(c); var held: int = g.get("part", -1); var eye := ui.ed.eye
		for i in 3:
			if held >= 0 and held != i: continue
			var p := P.ring(i, c, r); var hot: bool = held == i or held < 0 and P.over == i; var col: Color = P.COLORS[i]; var far := (c - eye).length()
			for k in 48:      # the half behind the thing is thin
				var a := p[k]; var b := p[(k + 1) % 48]; var back: bool = (a - eye).length() > far + r * 0.12
				if cam.is_position_behind(a) or cam.is_position_behind(b): continue
				if not back: draw_line(at(a), at(b), Color(0, 0, 0, 0.5), 8.0 if hot else 6.0, true)
				draw_line(at(a), at(b), Color(col.lightened(0.35) if hot else col, 0.45 if back and not hot else 1.0), 5.0 if hot else 1.5 if back else 3.0, true)
			var l := p[[6, 30, 42][i]]; if not cam.is_position_behind(l): var s := at(l); draw_circle(s, 11, Color(0, 0, 0, 0.75)); draw_string(f, s + Vector2(-6, 6), P.NAMES[i], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, col.lightened(0.2))
		if held < 0 or held == 3:
			var e: Array = P.arrow(c, r); var hot: bool = held == 3 or P.over == 3
			if not cam.is_position_behind(e[0]) and not cam.is_position_behind(e[1]):
				var a := at(e[0]); var b := at(e[1]); var way := (b - a).normalized(); var sd := Vector2(-way.y, way.x); var col: Color = Color.WHITE if hot else P.ARROW; var w := 6.0 if hot else 4.0; a = at(c + Vector3.UP * r * 1.08)
				draw_line(a, b, Color(0, 0, 0, 0.6), w + 4.0, true); draw_line(a, b, col, w, true)
				for q in [[b, way], [a, -way]]: draw_colored_polygon(PackedVector2Array([q[0] + q[1] * 17, q[0] + sd * 10, q[0] - sd * 10]), Color(0, 0, 0, 0.6)); draw_colored_polygon(PackedVector2Array([q[0] + q[1] * 13, q[0] + sd * 7, q[0] - sd * 7]), col)
		if held >= 0 and ui.ed.sel.size() > 0:
			var s := "%s  %d°" % [P.NAMES[held], roundi(rad_to_deg(g.get("show", 0.0)))] if held < 3 else P.words(ui.ed.thing(ui.ed.sel[0])); var q := ui.ed.pointer() + Vector2(24, -18); draw_string_outline(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, 9, Color(0, 0, 0, 0.85)); draw_string(f, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, P.COLORS[held] if held < 3 else P.ARROW)
	## Lines around the ground others changed, and their trails with names.
	func _theirs() -> void:
		var L := ui.ed.layer
		if L.theirs.is_empty(): return
		var blue := Color(0.45, 0.78, 1.0); var cam: Camera3D = ui.main.cam; var eye := Vector2(ui.ed.eye.x, ui.ed.eye.z); var way := ui.ed.way(); var c := Vector2i(floori(eye.x / 64.0), floori(eye.y / 64.0)); var n := 0
		for dx in range(-3, 4): for dz in range(-3, 4): for e in L.their_edges.get(c + Vector2i(dx, dz), []):
			if n > 900 or eye.distance_squared_to(e[0]) > 32400.0: continue
			var a := Vector3(e[0].x, L.top(e[0].x, e[0].y) + 0.15, e[0].y)
			if (a - ui.ed.eye).dot(way) < 1.0: continue
			var b := Vector3(e[1].x, L.top(e[1].x, e[1].y) + 0.15, e[1].y)
			if cam.is_position_behind(b): continue
			n += 1; draw_line(at(a), at(b), blue, 2.0, true)
		for k in L.their_trails:
			if not L.lines.has(k): continue
			var p := PackedVector3Array()
			for q in L.lines[k].pts: p.append(Vector3(q[0], q[1] + 0.25, q[2]))
			line(p, Color(0, 0, 0, 0.45), 4.0); line(p, blue, 2.0); var m := p[p.size() / 2]
			if m.distance_to(ui.ed.eye) < 220.0 and not cam.is_position_behind(m): var s: String = L.lines[k].name; draw_string_outline(ThemeDB.fallback_font, at(m) + Vector2(12, 6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0, 0, 0, 0.8)); draw_string(ThemeDB.fallback_font, at(m) + Vector2(12, 6), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, blue)
	## A card beside the pointer: how deep it is here, what that means, and a plain truck's tire standing in it, seen from the side.
	func _depth(p: Vector3) -> void:
		var ed := ui.ed; var i := ed.depth_info(p); var always: bool = ed.tool in ["mud", "water"] or ed.depth_on()
		if not always and i.mud < 0.005 and i.water < 0.01: return
		var lines := []; var f := ThemeDB.fallback_font; var rules: Dictionary = ui.main.world.river.rules
		if i.water >= 0.01: lines.append(["Water %s  (%s)" % [MudDepth.cm(i.water), MudDepth.inches(i.water)], 24, Color(0.6, 0.85, 1.0)]); lines.append([MudDepth.water_word(i.water, rules), 17, INK])
		if i.mud >= 0.005 or i.water < 0.01: lines.append(["Mud %s  (%s)" % [MudDepth.cm(i.mud), MudDepth.inches(i.mud)] if i.mud >= 0.005 else "No mud here", 24, TITLE])
		if ed.tool == "mud":
			if ed.brush.on: lines.append(["was %s, now %s" % [MudDepth.cm(i.was), MudDepth.cm(i.mud)], 19, AMB])
			elif roundi(i.after * 100.0) != roundi(i.mud * 100.0): lines.append(["the brush makes it %s" % MudDepth.cm(i.after), 19, AMB])
		if i.mud >= 0.005: lines.append([MudDepth.word(i.mud) if i.kind == "mud" else Mud.PLACES[i.kind], 17, INK]); lines.append(["a parked tire sinks %s" % MudDepth.cm(i.sink), 16, SOFT])
		var tall := 20.0; var wide := 0.0
		for l in lines: tall += l[1] * 1.32; wide = maxf(wide, f.get_string_size(l[0], 0, -1, l[1]).x)
		var pic: bool = i.mud >= 0.005 or i.water >= 0.01; var box := Vector2(wide + 26 + (112 if pic else 0), maxf(tall, 118.0 if pic else 0.0)); var at_ := ui.ed.pointer() + Vector2(34, 26)
		if at_.x + box.x > size.x - 372: at_.x = ui.ed.pointer().x - box.x - 34
		at_.y = minf(at_.y, size.y - box.y - 60); draw_rect(Rect2(at_, box), Color(DARK, 0.88)); draw_rect(Rect2(at_, Vector2(4, box.y)), MudDepth.COLORS[MudDepth.step_of(i.mud)] if i.mud >= 0.005 else Color(0.5, 0.8, 1.0) if i.water >= 0.01 else Color(0.5, 0.5, 0.45))
		var y := at_.y + 8
		for l in lines: y += l[1] * 1.32; draw_string(f, Vector2(at_.x + (124 if pic else 16), y - l[1] * 0.3), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, l[1], l[2])
		if not pic: return
		var k := 68.0; var a := at_ + Vector2(12, 10); var w := 100.0; var h := 98.0; var floor_ := a.y + h - 10; var r: float = i.radius * k; var c := Vector2(a.x + w * 0.5, floor_ - (i.mud - i.sink) * k - r)      # 68 dots to a metre
		draw_rect(Rect2(a, Vector2(w, h)), Color(0.42, 0.5, 0.52)); draw_circle(c, r, Color(0.1, 0.1, 0.1)); draw_arc(c, r, 0, TAU, 40, Color(0.32, 0.32, 0.31), 2.0, true); draw_circle(c, r * 0.52, Color(0.72, 0.72, 0.7)); draw_circle(c, r * 0.16, Color(0.2, 0.2, 0.2))
		var mud := minf(i.mud * k, h - 10); draw_rect(Rect2(a.x, floor_ - mud, w, mud), Color(0.4, 0.25, 0.12, 0.78)); draw_line(Vector2(a.x, floor_ - mud), Vector2(a.x + w, floor_ - mud), MudDepth.COLORS[MudDepth.step_of(i.mud)] if i.mud >= 0.005 else Color(0.4, 0.3, 0.2), 2.5)
		if i.water >= 0.01: var top_ := maxf(floor_ - mud - i.water * k, a.y); draw_rect(Rect2(a.x, top_, w, floor_ - mud - top_), Color(0.25, 0.55, 0.85, 0.5)); draw_line(Vector2(a.x, top_), Vector2(a.x + w, top_), Color(0.7, 0.9, 1.0), 2.0)
		draw_rect(Rect2(a.x, floor_, w, 10), Color(0.3, 0.27, 0.22))
