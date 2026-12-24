class_name RoadEditor
extends CanvasLayer
## Draw roads on the big map in 3D: fly around in it (road_fly.gd), or see it from above. Tools on the left, what you are working on at the bottom.
## It never changes the ground. The drawing itself, its rules and its file are in road_plan.gd.
## Drawing keeps itself in user://roads_autosave.json after every change.

const AUTO := "user://roads_autosave.json"
const LIVE := "user://roads_live.json"      # when each thing in it was last changed: trail_sync.gd
const SEEN := "user://roads_main.txt"      # which set of main roads is in there already
const TOOLS := [["edit", "Pick and move", "1"], [], ["highway", "Highway", "2"], ["dirt", "Dirt road", "3"], ["trail", "Trail", "4"], ["climb", "Hill climb", "5"], [], ["cross", "Bridge / ford", "6"], ["place", "Place", "7"], ["note", "Note", "8"], [], ["erase", "Eraser", "9"], ["drive", "Drive here", "G"]]
const HINT := {"edit": "Click a road, then drag its white points. Click it again to add a point", "cross": "Click where the road crosses the water", "place": "Click where the place should be", "note": "Click where the note should be", "erase": "Click what should go away", "drive": "Click where the truck should stand"}
const FLY_HINT := "W A S D fly.  Hold the right button to look around.  Space up, C down, Shift fast.  Click on the ground to draw a trail, Enter when done"
const DRAW_HINT := "Click point by point, then Enter. Or hold the button and draw in one go"
const INK := Color(0.96, 0.93, 0.85)
const FULL := 7500.0             # camera distance that shows the whole map
var main
var world: BigWorld
var plan: RoadPlan
var on := false
var tool := "edit"
var cur = null                   # the line being drawn
var sel = null                   # what is picked: a line, crossing, place or note
var point := -1                  # the picked point of the picked line
var undo_: Array = []
var redo_: Array = []
var live: TrailNet               # drawing together with friends
var growing := {}                # player -> the trail a friend is driving in right now. Not in the drawing yet
var _theirs := []                # what friends changed since: [how deep Undo was, how deep Redo was, key, thing]
var show_lines := true
var show_steep := false
var show_easy := false
var show_trees := false
# the camera looks at `focus` from `dist` metres away
var focus := Vector3(-700, 150, -260)
var dist := FULL
var yaw := 0.0
var pitch := 89.9
var mouse := Vector2(800, 450)
var over = null                  # what the pointer is on
var snap_at = null
var sheet: Sheet                 # takes the mouse and draws names and marks
var _drag := {}
var _nodes := {}                 # line id -> [node, seen through hills]
var _facts := {}                 # line id -> facts
var _mats := []
var _middle: ShaderMaterial      # flying: the roads that are cut in already are to be seen themselves, with only a thin line in the middle
var _tools := {}
var _top := {}
var _card: PanelContainer
var _big: Label
var _small: Label
var _warn: Label
var _row: HBoxContainer
var _side: Sheet.Side
var _hint: Label
var _ask: Control
var _file: FileDialog
var _cover: ColorRect
var _saved := {}                 # how the normal view was, to put it back
var _said := 0.0
var fly := RoadFly.new()        # flying around in it. Off: the map from above
var _near := {}                 # line id -> is any of it close to us while flying
var _only_map := []             # buttons that are only for the map from above

# ---------- opening and closing
func begin(m) -> void:
	main = m; world = main.world; plan = RoadPlan.new(world); layer = 5; process_mode = Node.PROCESS_MODE_ALWAYS; visible = false
	var sh: Shader = load("res://shaders/road_line.gdshader")
	for k in 4:      # plain, picked, and the same two faintly through hills
		var mt := ShaderMaterial.new(); mt.shader = sh if k < 2 else load("res://shaders/road_line_hidden.gdshader"); mt.set_shader_parameter("hot", float(k % 2)); mt.set_shader_parameter("see", 1.0 if k < 2 else 0.3); mt.render_priority = 2 if k < 2 else 1; _mats.append(mt)
	_middle = _mats[0].duplicate(); _middle.set_shader_parameter("see", 0.8)
	fly.start(self); _build()
	_main_roads.call_deferred()
	if FileAccess.file_exists(AUTO) and not plan.take(FileAccess.get_file_as_string(AUTO)): DirAccess.copy_absolute(AUTO, AUTO + ".broken")
	var back := TrailPen.bring_back(plan)      # the trail that was being driven when the game stopped
	live = main.net.trails; live.begin(self); _all_lines(); _looks()
	if back: keep(); TrailPen.forget_bit()
## The main roads that are cut into the map are lines too, so they can be moved. They come in once for each new set; after that they are like any other line.
func _main_roads() -> void:
	var p := world.folder + "/main_roads.json"; var sum := FileAccess.get_md5(p)
	if sum == "" or FileAccess.get_file_as_string(SEEN) == sum: return
	var other := RoadPlan.new(world)
	if not other.take(FileAccess.get_file_as_string(p)): return
	plan.lines = other.lines + plan.lines.filter(func(l): return not str(l.id).begins_with("main"))
	for q in other.places: if not plan.places.any(func(o): return o.name == q.name): plan.places.append(q)
	_facts.clear(); live.sync.scan(0.0); keep(); var f := FileAccess.open(SEEN, FileAccess.WRITE)
	if f: f.store_string(sum); f.close()
	if on: _all_lines(); sheet.queue_redraw()
func can_open() -> bool: return not main.net.on or not main.net.in_run() and not main.net.haul.riding() and main.net.haul.seat == null
func open() -> void:
	if on or not can_open(): return
	if main.pen: main.pen.finish()
	on = true; visible = true; _cover.visible = true; main.state = "roads"; get_tree().paused = false
	if main.menu.is_open(): main.menu.page = ""; main.menu.holder.queue_free(); main.menu.holder = null
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; var c: Camera3D = main.cam; _saved = {"near": c.near, "far": c.far, "fov": c.fov, "watch": world.watch}
	main.truck.throttle = 0.0; main.truck.handbrake = true
	if fly.on and not fly.placed: fly.begin_at(); pick("trail")
	_view(); world.follow(c.global_position, 9999)
	for l in plan.lines + growing.values(): _mesh(l)
	_card_now(); sheet.queue_redraw()
	if not _ready_once: await _rehearse()
	for k in 6: await get_tree().process_frame
	_cover.visible = false; say(FLY_HINT if fly.on and fly.moved < 300.0 else HINT.edit if tool == "edit" else _hint_of(tool), 14.0 if fly.on else 6.0)
## Flying: the world as it is while driving, by day. The map from above: flat light, no trees, height lines, as on paper.
func _view() -> void:
	var c: Camera3D = main.cam; var hour_: float = main.hour; main.hour = 10.5 if fly.on else 10.0; main._daylight(); main.hour = hour_; main.env.fog_enabled = fly.on; main.sun.shadow_enabled = fly.on; show_lines = not fly.on; show_trees = fly.on
	if fly.on: c.fov = 68.0; world.fine = 1.4
	else: main.sun.light_energy = 1.05; main.env.ambient_light_energy = 1.05; main.sun.rotation = Vector3(-0.85, -2.35, 0); c.fov = 50.0; world.fine = 3.0; world.tree_mat.set_shader_parameter("target", Vector3(0, -9999, 0))      # light from the north west
	fly.looking = false; fly.hold = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for b in _only_map: b.visible = not fly.on
	_near.clear(); _looks(); _hot(); _place_camera()
	for l in plan.lines + growing.values(): _mesh(l)
## From flying to the map from above and back. Down again goes to `g`, or to the middle of the picture.
func set_fly(yes: bool, g = null) -> void:
	if fly.on == yes or not _drag.is_empty(): _looks(); return
	if yes: fly.on = true; fly.down_to(g if g != null else focus); say(FLY_HINT, 10.0)
	else: fly.on = false; pitch = 89.9; yaw = 0.0; dist = 2600.0; focus.y = world.height(focus.x, focus.z); say("The map from above. F flies down to where the pointer is")
	_view()
## Once, behind the cover: draw everything the editor can show, so the graphics card prepares it now and not while drawing.
var _ready_once := false
func _rehearse() -> void:
	_ready_once = true; var was_fly := fly.on; fly.on = false; _view(); var view := [focus, dist, pitch, yaw]; var l := {"id": "rehearsal", "kind": "dirt", "name": "", "points": [[-900.0, -300.0], [-850.0, -250.0], [-800.0, -300.0]]}; focus = Vector3(-850, world.height(-850, -290), -290); dist = 220.0; pitch = 35.0; _place_camera(); world.show_woods(true); world.settle(main.cam.global_position)
	for hot in [true, false]:
		cur = l if hot else null; _mesh(l)
		for s in [1.0, 0.0]:
			world.mats[0].set_shader_parameter("steepness", s)
			for k in 4: await get_tree().process_frame
	cur = null; _drop_node("rehearsal"); focus = view[0]; dist = view[1]; pitch = view[2]; yaw = view[3]; fly.on = was_fly; _view(); world.follow(main.cam.global_position, 9999); _card_now()
func close() -> void:
	if not on: return
	finish(); on = false; visible = false; sel = null; var c: Camera3D = main.cam; c.near = _saved.near; c.far = _saved.far; c.fov = _saved.fov; main.env.fog_enabled = true; main.sun.shadow_enabled = true; world.fine = 1.0; fly.looking = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; _looks()
	for l in plan.lines + growing.values(): _mesh(l)
func _looks() -> void:
	var g: ShaderMaterial = world.mats[0]; g.set_shader_parameter("lines", 1.0 if on and show_lines else 0.0); g.set_shader_parameter("clear", 1.0 if on and not fly.on else 0.0); g.set_shader_parameter("steepness", 1.0 if on and show_steep else 0.0); world.show_woods(not on or show_trees)
	for m in _mats: m.set_shader_parameter("thin", 1.0 if on else 0.16); m.set_shader_parameter("least", 3.0 if on else 1.5)
	_middle.set_shader_parameter("thin", 0.05); _middle.set_shader_parameter("least", 1.3)
	for k in _top: if _top[k][1] != "": _top[k][0].set_pressed_no_signal(get(_top[k][1]))
	if _top.has("fly"): _top.fly[0].set_pressed_no_signal(fly.on); _top.map[0].set_pressed_no_signal(not fly.on)
var sent := ""; var sent_to := ""      # the last text and address we made
func to_menu() -> void:
	close()
	if main.net.on: main.play(); main.menu.show_pause()      # friends go on, so back to our truck
	else: main.menu.show_title()
## Put the truck at this spot and drive. Tab comes back here, to the same view.
func drive(p: Vector3) -> void:
	close(); main.look.jump(p.x, p.z); main.play(); main.hud.toast("Driving", "Tab goes back to the drawing screen. %s draws a trail by driving it" % main.say("P", "D-pad left"), 6.0)

# ---------- the panels
func _style(c: Color, edge := Color(0.24, 0.29, 0.2)) -> StyleBoxFlat:
	var b := StyleBoxFlat.new(); b.bg_color = c; b.border_color = edge; b.set_border_width_all(2); b.set_corner_radius_all(9); b.set_content_margin_all(9); b.content_margin_left = 15; b.content_margin_right = 15; return b
func _btn(p: Node, s: String, f: Callable, green := false) -> Button:
	var b := Button.new(); b.text = s; b.focus_mode = Control.FOCUS_NONE; b.custom_minimum_size.y = 46; b.pressed.connect(func(): main.snd.click.play(); f.call())
	if green: b.add_theme_stylebox_override("normal", _style(Color(0.2, 0.52, 0.25))); b.add_theme_stylebox_override("hover", _style(Color(0.27, 0.64, 0.32)))
	p.add_child(b); return b
func _build() -> void:
	var th := Theme.new(); th.default_font_size = 20
	for q in [["normal", Color(0.15, 0.185, 0.13)], ["hover", Color(0.24, 0.29, 0.2)], ["pressed", Color(0.93, 0.6, 0.18)], ["hover_pressed", Color(0.97, 0.67, 0.26)], ["disabled", Color(0.12, 0.14, 0.11)]]: th.set_stylebox(q[0], "Button", _style(q[1])); th.set_stylebox(q[0], "OptionButton", _style(q[1]))
	for t in ["Button", "OptionButton"]: th.set_color("font_color", t, INK); th.set_color("font_hover_color", t, Color.WHITE); th.set_color("font_pressed_color", t, Color(0.1, 0.07, 0.02)); th.set_color("font_hover_pressed_color", t, Color(0.1, 0.07, 0.02)); th.set_color("font_disabled_color", t, Color(0.45, 0.47, 0.4))
	th.set_color("font_color", "Label", INK); th.set_stylebox("panel", "PanelContainer", _style(Color(0.085, 0.105, 0.075, 0.95))); th.set_stylebox("normal", "LineEdit", _style(Color(0.04, 0.055, 0.035))); th.set_stylebox("focus", "LineEdit", _style(Color(0.04, 0.055, 0.035), Color(0.93, 0.6, 0.18)))
	sheet = Sheet.new(); sheet.ed = self; sheet.theme = th; sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(sheet)
	var bar := PanelContainer.new(); bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE); sheet.add_child(bar); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 7); bar.add_child(h)
	_top.undo = [_btn(h, "Undo", undo), ""]; _top.redo = [_btn(h, "Redo", redo), ""]; _only_map = [_btn(h, "Whole map", whole), _btn(h, "Top view", top_view)]
	for q in [["fly", "Fly", true], ["map", "Map from above", false]]:
		var fb := _btn(h, q[1], set_fly.bind(q[2])); fb.toggle_mode = true; _top[q[0]] = [fb, ""]; h.move_child(fb, 2 + int(not q[2]))
	for q in [["lines", "Height lines", "show_lines"], ["steep", "Steepness", "show_steep"], ["easy", "Easy ways", "show_easy"], ["trees", "Trees", "show_trees"]]:
		var b := _btn(h, q[1], func(): pass); b.toggle_mode = true; b.toggled.connect(func(v): set(q[2], v); _looks(); sheet.queue_redraw(); if q[0] == "steep" and v: say("Green is gentle, yellow is steep, red is very steep")); _top[q[0]] = [b, q[2]]
	var gap := Control.new(); gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL; h.add_child(gap)
	_btn(h, "Open", _open_file); _btn(h, "Share", share); _btn(h, "Save for Claude", save_for_claude, true); _btn(h, "Menu", to_menu)
	var left := PanelContainer.new(); left.position = Vector2(0, 74); sheet.add_child(left); var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 5); left.add_child(v)
	for t in TOOLS:
		if t.is_empty(): var s := HSeparator.new(); v.add_child(s); continue
		var b := _btn(v, "%s   %s" % [t[2], t[1]], pick.bind(t[0])); b.toggle_mode = true; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.custom_minimum_size = Vector2(196, 45); _tools[t[0]] = b
	_card = PanelContainer.new(); _card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); _card.position = Vector2(232, 690); _card.grow_vertical = Control.GROW_DIRECTION_BEGIN; sheet.add_child(_card); var cv := VBoxContainer.new(); cv.custom_minimum_size.x = 700; _card.add_child(cv)
	var ch := HBoxContainer.new(); ch.add_theme_constant_override("separation", 26); cv.add_child(ch); _big = Label.new(); _big.add_theme_font_size_override("font_size", 25); ch.add_child(_big); _small = Label.new(); _small.add_theme_font_size_override("font_size", 21); ch.add_child(_small)
	_warn = Label.new(); _warn.add_theme_color_override("font_color", Color(0.56, 0.86, 1)); _warn.add_theme_font_size_override("font_size", 18); cv.add_child(_warn); _side = Sheet.Side.new(); _side.custom_minimum_size.y = 66; cv.add_child(_side); _row = HBoxContainer.new(); _row.add_theme_constant_override("separation", 9); cv.add_child(_row)
	_hint = Label.new(); _hint.add_theme_font_size_override("font_size", 22); _hint.add_theme_stylebox_override("normal", _style(Color(0.085, 0.105, 0.075, 0.92))); _hint.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP); _hint.position.y = 84; _hint.grow_horizontal = Control.GROW_DIRECTION_BOTH; _hint.mouse_filter = Control.MOUSE_FILTER_IGNORE; sheet.add_child(_hint)
	_file = FileDialog.new(); _file.access = FileDialog.ACCESS_FILESYSTEM; _file.use_native_dialog = true; _file.filters = PackedStringArray(["*.json ; Road drawing"]); _file.size = Vector2i(1000, 640); add_child(_file); _file.file_selected.connect(_file_picked)
	_cover = ColorRect.new(); _cover.color = Color(0.09, 0.12, 0.1); _cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); add_child(_cover); var l := Label.new(); l.text = "Opening the big map"; l.theme = th; l.add_theme_font_size_override("font_size", 30); l.set_anchors_and_offsets_preset(Control.PRESET_CENTER); l.grow_horizontal = Control.GROW_DIRECTION_BOTH; _cover.add_child(l)
	pick("edit"); _buttons_now()
func say(s: String, secs := 6.0) -> void: _hint.text = s; _hint.visible = true; _said = secs; _hint.reset_size(); _hint.position = Vector2((sheet.size.x - _hint.size.x) * 0.5 + 100.0, 84.0)
func _hint_of(t: String) -> String: return HINT.get(t, DRAW_HINT)
func pick(t: String) -> void:
	finish(); tool = t; point = -1; snap_at = null
	if t != "edit": _choose(null)
	for k in _tools: _tools[k].set_pressed_no_signal(k == t)
	say(_hint_of(t)); _card_now()
func _buttons_now() -> void: _top.undo[0].disabled = undo_.is_empty() and cur == null; _top.redo[0].disabled = redo_.is_empty()

## The card at the bottom: what is being drawn or picked, its length, slope and side view, and what can be done with it.
var _card_for = null
var _shown_kind := ""
func _is_line(o) -> bool: return o is Dictionary and o.has("points")
func _card_now() -> void:
	if _card == null: return
	var l = cur if cur != null else sel; _card.visible = l != null; _buttons_now(); sheet.queue_redraw()
	if l == null: _card_for = null; return
	var line := _is_line(l); _side.visible = line
	if line:
		var k: Dictionary = RoadPlan.KIND[l.kind]; var f: Dictionary = _facts_of(l); _big.text = "%s: %s%s" % [l.name if l.get("name", "") != "" else k.long, RoadPlan.metres(f.long), "   by " + l.by if l.get("by", "") != "" else ""]
		_small.text = "Click the next point" if l.points.size() < 2 else "Steepest %d° (%d%%)   climbs %d m" % [roundi(rad_to_deg(atan(f.top))), roundi(f.top * 100.0), roundi(f.up)] + ("   %s too steep" % RoadPlan.metres(f.red) if f.red > 8.0 else ""); _small.add_theme_color_override("font_color", RoadPlan.tint(f.top, k) if l.points.size() > 1 else INK); _side.f = f; _side.k = k; _side.queue_redraw()
		var w: Array = f.water.filter(func(q): return not plan.crossings.any(func(c): return Vector2(c.x, c.z).distance_to(q.at) < q.long * 0.5 + 30.0)); _warn.visible = not w.is_empty()
		if _warn.visible: _warn.text = "Crosses water: " + ", ".join(w.slice(0, 3).map(func(q): return "%.1f m deep, %s" % [q.deep, "fine to drive through" if q.deep <= 0.6 else "needs a bridge"]))
	elif plan.crossings.has(l): _big.text = "Bridge" if l.kind == "bridge" else "Ford (drive through)"; _small.text = "Water here: %.1f m deep" % world.water_depth(Vector3(l.x, world.height(l.x, l.z), l.z)); _warn.visible = false
	else: _big.text = l.text if l.has("text") else l.name if l.name != "" else l.type; _small.text = "Note" if l.has("text") else l.type; _warn.visible = false
	if not line: _small.add_theme_color_override("font_color", INK)
	var want := "%s %s %s" % [cur != null, point >= 0, l.get("kind", "")]
	if is_same(_card_for, l) and _shown_kind == want: return
	_card_for = l; _shown_kind = want
	for c in _row.get_children(): _row.remove_child(c); c.queue_free()
	if cur != null: _btn(_row, "Finish line", finish, true); _btn(_row, "Take back last point", back_point); _btn(_row, "Cancel", cancel)
	elif line:
		if point >= 0: _btn(_row, "Delete this point", drop_point)
		var e := LineEdit.new(); e.text = l.name; e.placeholder_text = "Name (if you like)"; e.max_length = 60; e.custom_minimum_size.x = 230; _row.add_child(e); var set_name_ := func(): if e.text.strip_edges() != l.name: push(); l.name = e.text.strip_edges(); keep(); _card_now()
		e.text_submitted.connect(func(_t): e.release_focus()); e.focus_exited.connect(set_name_)
		var o := OptionButton.new(); o.focus_mode = Control.FOCUS_NONE; o.custom_minimum_size.y = 46
		for k in RoadPlan.KIND: o.add_item(RoadPlan.KIND[k].long); if k == l.kind: o.select(o.item_count - 1)
		_row.add_child(o); o.item_selected.connect(func(i): push(); l.kind = RoadPlan.KIND.keys()[i]; _changed(l); keep(); _card_now())
		_btn(_row, "Delete road", gone.bind(l)); _btn(_row, "Close", _choose.bind(null))
	else:
		if plan.crossings.has(l): _btn(_row, "Make it a ford" if l.kind == "bridge" else "Make it a bridge", func(): push(); l.kind = "ford" if l.kind == "bridge" else "bridge"; keep(); _card_now())
		else: _btn(_row, "Change", func(): ask("note" if l.has("text") else "place", Vector2(l.x, l.z), l))
		_btn(_row, "Delete", gone.bind(l)); _btn(_row, "Close", _choose.bind(null))
	_card.reset_size(); _card.position.y = sheet.size.y - _card.size.y - 14.0
func _choose(o) -> void:
	var was = sel; sel = o; point = -1
	for q in [was, o]: if _is_line(q): _mesh(q)
	_card_now()

# ---------- changing the drawing
func push() -> void:
	_undo_to(plan.state())
func _undo_to(s: String) -> void:
	redo_.clear(); _settle(); undo_.append(s)
	if undo_.size() > 200:
		undo_.pop_front()
		for q in _theirs: q[0] -= 1
func keep() -> void:
	live.mine(); save(); _buttons_now(); sheet.queue_redraw()
func save() -> void:
	live.unsaved = 0.0
	if not RoadPlan.write(AUTO, plan.text(_facts_of)): say("The drawing could not be kept by itself. Use Share, then Save a copy")
	RoadPlan.write(LIVE, live.sync.text())
func _back_to(s: String) -> void: sel = null; cur = null; point = -1; over = null; plan.put(s); _facts.clear(); _all_lines(); keep(); _card_now()
func undo() -> void:
	if cur != null: back_point(); return
	if undo_.is_empty(): return
	var s := _took(undo_, 0); redo_.append(plan.state()); _back_to(s)
func redo() -> void:
	if redo_.is_empty() or cur != null: return
	var s := _took(redo_, 1); undo_.append(plan.state()); _back_to(s)
# What Undo goes back to was written down before friends changed things. Those changes go into it first, so Undo is only about our own.
func _settle() -> void:
	for q in _theirs: q[0] = mini(q[0], undo_.size()); q[1] = mini(q[1], redo_.size())
	_theirs = _theirs.filter(func(q): return q[0] > 0 or q[1] > 0)
func _took(from: Array, which: int) -> String:
	_settle(); var d := from.size(); var s: String = from.pop_back(); var add := _theirs.filter(func(q): return q[which] >= d); _settle()
	if add.is_empty(): return s
	var a: Array = JSON.parse_string(s)
	for q in add: TrailSync.into(a, q[2], q[3])
	return JSON.stringify(a)
## A friend changed this in our drawing, or took it out (null). It is in the plan already.
func friend_changed(key: String, o) -> void:
	_settle()
	if undo_.size() + redo_.size() > 0: _theirs = _theirs.filter(func(q): return q[0] != undo_.size() or q[1] != redo_.size() or q[2] != key); _theirs.append([undo_.size(), redo_.size(), key, null if o == null else o.duplicate(true)])
	if key[0] == "l":
		if o == null: _drop_node(key.substr(2))
		else: _changed(o)
	over = null
	if sel != null and str(sel.get("id", "")) == key.substr(2):
		if o == null: sel = null; point = -1
		elif _is_line(o): point = -1 if point >= o.points.size() else point
		_card_now()
	if on: sheet.queue_redraw()
func finish() -> void:
	if cur == null: return
	var l: Dictionary = cur; cur = null; snap_at = null; _drop_node(l.id)
	if l.points.size() > 1: push(); plan.lines.append(l); _choose(l); keep(); say("%s added: %s" % [RoadPlan.KIND[l.kind].long, RoadPlan.metres(_facts_of(l).long)])
	_card_now()
func cancel() -> void: if cur != null: _drop_node(cur.id); cur = null; snap_at = null; _card_now()
func back_point() -> void:
	if cur == null: return
	cur.points.pop_back()
	if cur.points.is_empty(): cancel()
	else: _changed(cur); _card_now()
func drop_point() -> void:
	if not _is_line(sel) or point < 0: return
	if sel.points.size() < 3: say("A road needs two points. Use Delete road"); return
	push(); sel.points.remove_at(point); point = -1; _changed(sel); keep(); _card_now()
func gone(o) -> void:
	push()
	for a in [plan.lines, plan.crossings, plan.places, plan.notes]:
		for i in a.size(): if is_same(a[i], o): a.remove_at(i); break
	if _is_line(o): _drop_node(o.id)
	sel = null; point = -1; over = null; keep(); _card_now(); say("Gone. Undo brings it back")

# ---------- how lines look
func _facts_of(l: Dictionary) -> Dictionary:
	if not _facts.has(l.id): _facts[l.id] = plan.facts(l)
	return _facts[l.id]
func _changed(l: Dictionary) -> void: _facts.erase(l.id); _near.erase(l.id); _mesh(l)
func _drop_node(id: String) -> void:
	_facts.erase(id)
	if _nodes.has(id):
		for n in _nodes[id]: n.queue_free()
		_nodes.erase(id)
func _all_lines() -> void:
	for id in _nodes.keys(): _drop_node(id)
	for l in plan.lines + growing.values(): _mesh(l)
func _mesh(l: Dictionary) -> void:
	var f := _facts_of(l); var hot: bool = on and (is_same(l, cur) or is_same(l, sel)); var k: Dictionary = RoadPlan.KIND[l.kind]; var c: PackedVector2Array = f.c; var n := c.size()
	if not _nodes.has(l.id):
		_nodes[l.id] = []
		for q in 2: var i := MeshInstance3D.new(); i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; world.add_child(i); _nodes[l.id].append(i)
	if n < 2:
		for i in _nodes[l.id]: i.mesh = null
		return
	var v := PackedVector3Array(); var nr := PackedVector3Array(); var uv := PackedVector2Array(); var col := PackedColorArray(); var ix := PackedInt32Array()
	for i in n:
		var d := (c[mini(i + 1, n - 1)] - c[maxi(i - 1, 0)]).normalized(); var s := Vector3(-d.y, 0, d.x); var g: float = maxf(f.g[mini(i, n - 2)], f.g[maxi(i - 1, 0)]); var q := RoadPlan.tint(g, k) if hot else Color(1, 0.25, 0.18) if g > k.ok else k.c as Color; var p := Vector3(c[i].x, maxf(f.raw[i], world.water_level(Vector3(c[i].x, 0, c[i].y))), c[i].y)
		for e in [-1.0, 1.0]:
			if on and fly.on: p.y = maxf(maxf(f.raw[i], world.water_level(Vector3(c[i].x, 0, c[i].y))) - 1.4, world.height(clampf(c[i].x + s.x * e * k.w * 0.5, -world.half, world.half), clampf(c[i].y + s.z * e * k.w * 0.5, -world.half, world.half)) + 0.05)      # both sides lie on the ground
			v.append(p); nr.append(s); uv.append(Vector2(e, k.w * 0.5)); col.append(q)
		if i > 0: var a := i * 2; ix.append_array([a - 2, a - 1, a, a - 1, a + 1, a])
	var arr := []; arr.resize(Mesh.ARRAY_MAX); arr[Mesh.ARRAY_VERTEX] = v; arr[Mesh.ARRAY_NORMAL] = nr; arr[Mesh.ARRAY_TEX_UV] = uv; arr[Mesh.ARRAY_COLOR] = col; arr[Mesh.ARRAY_INDEX] = ix; var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	for q in 2: var i: MeshInstance3D = _nodes[l.id][q]; i.mesh = m; i.visible = on or not str(l.id).begins_with("main"); i.material_override = _middle if q == 0 and on and fly.on and not hot and str(l.id).begins_with("main") else _mats[q * 2 + int(hot)]; i.extra_cull_margin = 60.0
func _hot() -> void: for m in _mats + [_middle]: m.set_shader_parameter("px", 2.0 * tan(deg_to_rad(main.cam.fov) * 0.5) / maxf(sheet.get_viewport_rect().size.y, 1.0))

# ---------- the camera
func _place_camera() -> void:
	if fly.on: fly.place(); return
	var c: Camera3D = main.cam; var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, -deg_to_rad(pitch)); var p := focus + b.z * dist; p.y = maxf(p.y, world.height(clampf(p.x, -world.half, world.half), clampf(p.z, -world.half, world.half)) + 4.0); c.global_transform = Transform3D(b, p); c.near = clampf(dist * 0.01, 0.4, 25.0); c.far = dist * 2.0 + 9000.0; sheet.queue_redraw()
## The whole map, a bit aside, so the panels cover nothing.
func whole() -> void: focus = Vector3(-700, 150, -260); dist = FULL; yaw = 0.0; pitch = 89.9; _place_camera()
func top_view() -> void: yaw = 0.0; pitch = 89.9; _place_camera()
func _shift(d: Vector3) -> void:
	if fly.on: fly.go(d); return
	focus += d; focus.x = clampf(focus.x, -world.half, world.half); focus.z = clampf(focus.z, -world.half, world.half); _place_camera()
func zoom(at: Vector2, f: float) -> void:
	if fly.on: fly.wheel(at, 1.0 if f < 1.0 else -1.0); return
	var was := dist; dist = clampf(dist * f, 30.0, FULL * 1.1); f = dist / was; var p = ground(at)
	if p == null: p = focus
	_shift((p - focus) * (1.0 - f))
## Metres in one pixel, at this place.
func per_pixel(p: Vector3) -> float: return maxf(0.01, main.cam.global_position.distance_to(p) * 2.0 * tan(deg_to_rad(main.cam.fov) * 0.5) / maxf(sheet.size.y, 1.0))
## The ground under the pointer, or null for the sky.
func ground(at: Vector2):
	var c: Camera3D = main.cam; var a := c.project_ray_origin(at); var d := c.project_ray_normal(at); var t := 0.0; var was := 0.0
	if a.y > 1100.0:
		if d.y >= -0.001: return null
		t = (a.y - 1000.0) / -d.y; was = t
	for i in 500:
		var p := a + d * t; var up := p.y - (world.height(p.x, p.z) if absf(p.x) < world.half and absf(p.z) < world.half else -50.0)
		if up <= 0.0:
			var lo := was; var hi := t
			for q in 14:
				var m := (lo + hi) * 0.5; var e := a + d * m
				if e.y > world.height(e.x, e.z): lo = m
				else: hi = m
			var g := a + d * hi
			if absf(g.x) > world.half or absf(g.z) > world.half: return null
			return Vector3(g.x, world.height(g.x, g.z), g.z)
		was = t; t += clampf(up * 0.45, 1.5, 200.0)
		if t > 16000.0: return null
	return null
func on_screen(x: float, z: float) -> Vector2:
	var p := Vector3(x, world.height(x, z), z); return main.cam.unproject_position(p) if not main.cam.is_position_behind(p) else Vector2(-9999, -9999)
func _typing() -> bool: var f := get_viewport().gui_get_focus_owner(); return f is LineEdit
func _process(dt: float) -> void:
	if not on: return
	if main.net.on: main.hour = fmod(main.hour + dt / 75.0, 24.0)      # the day goes on for everybody
	_said -= dt
	if _said < 0.0 and _hint.visible: _hint.visible = false
	if _typing() or _ask != null or _file.visible: return
	if fly.on:
		if not _cover.visible: fly.step(dt)
		return
	var v := Vector2(float(main.key(KEY_D) or main.key(KEY_RIGHT)) - float(main.key(KEY_A) or main.key(KEY_LEFT)), float(main.key(KEY_S) or main.key(KEY_DOWN)) - float(main.key(KEY_W) or main.key(KEY_UP)))
	if v != Vector2.ZERO and not Input.is_key_pressed(KEY_CTRL): _shift(Vector3(v.x, 0, v.y).rotated(Vector3.UP, yaw) * dist * dt * 0.75)
	if pitch < 80.0 or dist < 1500.0:      # stay with the ground while moving over hills
		var y := lerpf(focus.y, world.height(focus.x, focus.z), 1.0 - exp(-dt * 4.0))
		if absf(y - focus.y) > 0.02 and _drag.is_empty() and v != Vector2.ZERO: focus.y = y; _place_camera()

# ---------- mouse and keys
func hit(at: Vector2):
	for n in plan.notes: var p := on_screen(n.x, n.z); if absf(at.y - p.y) < 19.0 and at.x > p.x - 6.0 and at.x < p.x + n.text.length() * 10.0 + 24.0: return n
	for a in [plan.places, plan.crossings]:
		for o in a: if (on_screen(o.x, o.z) - Vector2(0, 15)).distance_to(at) < 23.0: return o
	var g = ground(at)
	if g == null: return null
	var q := Vector2(g.x, g.z); var m := per_pixel(g); var best = null; var d := 15.0 * m
	for l in plan.lines:
		if not _close(l): continue
		var c: PackedVector2Array = _facts_of(l).c; var w := maxf(d, 0.0)
		for i in c.size() - 1: var e := q.distance_to(RoadPlan.near(q, c[i], c[i + 1])); if e < w: w = e; d = e; best = l
	return best
## Close to a road that is there already: join it exactly.
func snap(p: Vector3, skip = null) -> Variant:
	var q := Vector2(p.x, p.z); var d := 13.0 * per_pixel(p); var best = null
	for l in plan.lines:
		if not _close(l): continue
		if is_same(l, skip): continue
		for e in [l.points[0], l.points[-1]]: var w := q.distance_to(Vector2(e[0], e[1])); if w < d: d = w * 0.6; best = Vector2(e[0], e[1])
		var c: PackedVector2Array = _facts_of(l).c
		for i in c.size() - 1: var n := RoadPlan.near(q, c[i], c[i + 1]); var w := q.distance_to(n); if w < d: d = w; best = n
	return best
## While flying: does any of this line lie close by, and does this spot.
func _by(x: float, z: float, far := RoadFly.REACH) -> bool: return Vector2(x - fly.eye.x, z - fly.eye.z).length_squared() < far * far
func _close(l: Dictionary) -> bool:
	if not fly.on: return true
	if not _near.has(l.id): _near[l.id] = Array(l.points).any(func(p): return _by(p[0], p[1], RoadFly.REACH + 250.0))
	return _near[l.id]
func _handle(at: Vector2) -> Array:      # the white point under the pointer: [line, number]
	var best := []; var d := 17.0
	for l in ([sel] if _is_line(sel) else []) + (plan.lines.filter(_close) if dist < 700.0 else []):
		for i in l.points.size():
			if fly.on and not is_same(l, sel) and not _by(l.points[i][0], l.points[i][1], RoadFly.DOTS): continue
			var w := on_screen(l.points[i][0], l.points[i][1]).distance_to(at); if w < d: d = w - 0.01; best = [l, i]
	return best
func press(at: Vector2) -> void:
	if _typing(): get_viewport().gui_release_focus()
	var g = ground(at)
	if g == null: return
	if RoadPlan.KIND.has(tool): _drag = {"k": "draw", "at": at, "pts": PackedVector2Array([Vector2(g.x, g.z)]), "free": false}; return
	if tool == "edit":
		var h := _handle(at)
		if not h.is_empty():
			if not is_same(sel, h[0]): _choose(h[0])
			point = h[1]; _drag = {"k": "point", "at": at, "was": plan.state(), "moved": false}; _card_now(); return
		var o = hit(at)
		if o != null and not _is_line(o): _choose(o); _drag = {"k": "thing", "at": at, "was": plan.state(), "moved": false}; return
		if _is_line(o) and is_same(o, sel):      # a new point, and it can be dragged at once
			var q := Vector2(g.x, g.z); var c: PackedVector2Array = _facts_of(o).c; var best := 1e9; var j := 0; var k := 0; var way := 0
			for i in c.size() - 1: var w := q.distance_to(RoadPlan.near(q, c[i], c[i + 1])); if w < best: best = w; k = i
			for i in o.points.size() - 1:      # which piece between two points that is
				way += maxi(1, ceili(Vector2(o.points[i][0], o.points[i][1]).distance_to(Vector2(o.points[i + 1][0], o.points[i + 1][1])) / 6.0)); j = i
				if k < way: break
			var was := plan.state(); o.points.insert(j + 1, [plan.inside(g.x), plan.inside(g.z)]); point = j + 1; _changed(o); _drag = {"k": "point", "at": at, "was": was, "moved": true}; _card_now(); return
		_choose(o); return
	_drag = {"k": "tap", "at": at}
func move(at: Vector2) -> void:
	mouse = at; var g = ground(at); sheet.queue_redraw()
	if _drag.is_empty():
		var s = snap(g) if g != null and RoadPlan.KIND.has(tool) else null; snap_at = s
		var o = hit(at) if tool in ["edit", "erase"] else null; over = o; return
	if g == null: return
	var p := Vector2(g.x, g.z)
	match _drag.k:
		"draw":
			if not _drag.free and at.distance_to(_drag.at) > 9.0:
				_drag.free = true; _drag.own = cur == null; var s = snap(Vector3(_drag.pts[0].x, g.y, _drag.pts[0].y)); if s != null: _drag.pts[0] = s
				if cur == null: _choose(null); cur = {"id": RoadPlan.fresh_id(), "kind": tool, "name": "", "points": []}
				_drag.base = cur.points.duplicate()
			if _drag.free and _drag.pts[-1].distance_to(p) > 2.5 * per_pixel(g): _drag.pts.append(p); snap_at = snap(g); cur.points = _drag.base + plan.tidy(_drag.pts, per_pixel(g)); _changed(cur); _card_now()
		"point":
			if not _drag.moved and at.distance_to(_drag.at) < 4.0: return
			_drag.moved = true; var last: bool = point == 0 or point == sel.points.size() - 1; var s = snap(g, sel) if last else null; snap_at = s; if s != null: p = s
			sel.points[point] = [plan.inside(p.x), plan.inside(p.y)]; _changed(sel); _card_now()
		"thing":
			if not _drag.moved and at.distance_to(_drag.at) < 4.0: return
			_drag.moved = true; sel.x = plan.inside(p.x); sel.z = plan.inside(p.y); _card_now()
func release(at: Vector2) -> void:
	var d := _drag; _drag = {}; var g = ground(at)
	if d.is_empty(): return
	match d.k:
		"draw":
			if not d.free:
				if g == null: return
				var s = snap(g); var p: Vector2 = s if s != null else Vector2(g.x, g.z)
				if cur != null and cur.points.size() > 1 and on_screen(cur.points[-1][0], cur.points[-1][1]).distance_to(at) < 9.0: finish(); return      # a second click on the last point
				if cur == null: _choose(null); cur = {"id": RoadPlan.fresh_id(), "kind": tool, "name": "", "points": []}
				cur.points.append([plan.inside(p.x), plan.inside(p.y)]); _changed(cur); _card_now(); return
			var pts: Array = plan.tidy(d.pts, per_pixel(g) if g != null else 2.0)
			if snap_at != null and pts.size() > 1: pts[-1] = [plan.inside(snap_at.x), plan.inside(snap_at.y)]
			cur.points = d.base + pts; _changed(cur); snap_at = null
			if d.own: finish()
			else: _card_now()
		"point", "thing":
			snap_at = null
			if d.moved: _undo_to(d.was); keep()
			_card_now()
		"tap":
			if tool == "erase": var o = hit(at); if o != null: gone(o); return
			if g == null: return
			if tool == "drive": drive(g); return
			if tool == "cross":
				var s = snap(g); var p: Vector2 = s if s != null else Vector2(g.x, g.z); var deep := world.water_depth(Vector3(p.x, world.height(p.x, p.y), p.y)); push(); var o := {"kind": "bridge" if deep > 0.6 else "ford", "x": plan.inside(p.x), "z": plan.inside(p.y)}; plan.crossings.append(o); _choose(o); keep(); return
			if tool in ["place", "note"]: ask(tool, Vector2(g.x, g.z))
func mouse_event(e: InputEvent) -> void:
	if e is InputEventMouseButton:
		match e.button_index:
			MOUSE_BUTTON_LEFT:
				if e.pressed: press(e.position)
				else: release(e.position)
			MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE: sheet.hold = e.button_index if e.pressed else 0; sheet.grab = ground(e.position) if e.pressed else null; fly.looking = fly.on and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT
			MOUSE_BUTTON_WHEEL_UP: if e.pressed: zoom(e.position, 0.86)
			MOUSE_BUTTON_WHEEL_DOWN: if e.pressed: zoom(e.position, 1.16)
	elif e is InputEventMouseMotion:
		if fly.on and fly.looking: fly.turn(e.relative)
		elif sheet.hold == MOUSE_BUTTON_RIGHT and not fly.on: yaw -= e.relative.x * 0.005; pitch = clampf(pitch + e.relative.y * 0.22, 14.0, 89.9); _place_camera()
		elif sheet.hold == MOUSE_BUTTON_MIDDLE:      # the ground sticks to the pointer
			if sheet.grab != null: var y: float = sheet.grab.y; var o: Vector3 = main.cam.project_ray_origin(e.position); var d: Vector3 = main.cam.project_ray_normal(e.position); if d.y < -0.05: var s: Vector3 = sheet.grab - (o + d * ((y - o.y) / d.y)); s.y = 0.0; _shift(s.limit_length(dist))
		else: move(e.position)
func _input(e: InputEvent) -> void:
	if not on:
		if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_TAB and main.state == "play" and not main.menu.is_open() and (world.bare or not main.at_camp()) and can_open(): get_viewport().set_input_as_handled(); open()
		return
	if e is InputEventJoypadButton and not _cover.visible and _ask == null and not _file.visible:
		get_viewport().set_input_as_handled()
		if fly.on: fly.pad(e)
		elif e.pressed: set_fly(true)
		return
	if not (e is InputEventKey and e.pressed): return
	if _cover.visible: get_viewport().set_input_as_handled(); return      # still opening
	var k: int = e.physical_keycode
	if _ask != null:
		if k == KEY_ESCAPE: _ask_done(false); get_viewport().set_input_as_handled()
		return
	if _typing():
		if k == KEY_ESCAPE: get_viewport().gui_release_focus()
		return
	if _file.visible: return
	var c: bool = e.ctrl_pressed or e.meta_pressed; get_viewport().set_input_as_handled()
	if c and k == KEY_Z: redo() if e.shift_pressed else undo(); return
	if c and k == KEY_Y: redo(); return
	if e.echo: return
	if c and k == KEY_S: save_for_claude(); return
	for t in TOOLS: if not t.is_empty() and t[0] != "drive" and k == KEY_0 + int(t[2]): pick(t[0]); return
	match k:
		KEY_ENTER, KEY_KP_ENTER: finish()
		KEY_ESCAPE:
			if cur != null: cancel()
			elif sel != null: _choose(null)
			else: to_menu()
		KEY_DELETE, KEY_BACKSPACE:
			if cur != null: back_point()
			elif point >= 0: drop_point()
			elif sel != null: gone(sel)
		KEY_F: set_fly(not fly.on, ground(mouse))
		KEY_T:
			if fly.on: show_trees = not show_trees; _looks(); say("Trees are shown" if show_trees else "Trees are hidden while you draw. They are still there")
			else: top_view()
		KEY_HOME: set_fly(false); whole()
		KEY_H: show_lines = not show_lines; _looks()
		KEY_G, KEY_TAB: var g = ground(mouse); if g != null: drive(g)
		KEY_F11: main._unhandled_input(e)

# ---------- places and notes
var _asking := {}
func ask(kind: String, at: Vector2, old = null) -> void:
	_asking = {"kind": kind, "at": at, "old": old, "type": old.type if old != null and old.has("type") else "Town"}; _ask = ColorRect.new(); _ask.color = Color(0, 0, 0, 0.6); _ask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); sheet.add_child(_ask)
	var mid := CenterContainer.new(); mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _ask.add_child(mid); var p := PanelContainer.new(); mid.add_child(p); var v := VBoxContainer.new(); v.custom_minimum_size.x = 640; v.add_theme_constant_override("separation", 14); p.add_child(v); var l := Label.new(); l.text = "What is here?" if kind == "place" else "Write a note"; l.add_theme_font_size_override("font_size", 30); v.add_child(l)
	if kind == "place":
		var g := GridContainer.new(); g.columns = 5; v.add_child(g); var group := ButtonGroup.new()
		for t in RoadPlan.PLACES: var b := _btn(g, t, func(): _asking.type = t); b.toggle_mode = true; b.button_group = group; b.custom_minimum_size.x = 120; b.set_pressed_no_signal(t == _asking.type)
	var e := LineEdit.new(); e.max_length = 60; e.placeholder_text = "Name (if you like)" if kind == "place" else "Like: put a rock garden here"; e.text = "" if old == null else old.get("name", old.get("text", "")); e.custom_minimum_size.y = 52; v.add_child(e); _asking.box = e; e.text_submitted.connect(func(_t): _ask_done(true))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); v.add_child(h); _btn(h, "Put it here" if old == null else "OK", _ask_done.bind(true), true); _btn(h, "Cancel", _ask_done.bind(false)); e.grab_focus()
func _ask_done(yes: bool) -> void:
	if _ask == null: return
	if _asking.kind == "share": _ask.queue_free(); _ask = null; return
	var s: String = _asking.box.text.strip_edges(); var place: bool = _asking.kind == "place"
	if yes and not place and s == "": _asking.box.grab_focus(); return
	_ask.queue_free(); _ask = null
	if not yes: return
	push(); var o = _asking.old; var all: Array = plan.places if place else plan.notes
	if o != null and not all.any(func(q): return is_same(q, o)): all.append(o)      # a friend took it out while we were writing
	if o == null: o = {"x": plan.inside(_asking.at.x), "z": plan.inside(_asking.at.y)}; all.append(o)
	if place: o.type = _asking.type; o.name = s
	else: o.text = s
	_card_for = null; _choose(o); keep()

# ---------- sending trails to each other
func share() -> void:
	finish(); _choose(null); _asking = {"kind": "share"}; _ask = ColorRect.new(); _ask.color = Color(0, 0, 0, 0.6); _ask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); sheet.add_child(_ask)
	var mid := CenterContainer.new(); mid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _ask.add_child(mid); var p := PanelContainer.new(); mid.add_child(p); var v := VBoxContainer.new(); v.custom_minimum_size.x = 760; v.add_theme_constant_override("separation", 12); p.add_child(v)
	var says := func(s: String, size_ := 20): var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", size_); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; v.add_child(l); return l
	var n := SharePlan.count(plan); says.call("Share trails", 30); says.call("You have %d trail%s. The main roads everyone has already are left out." % [n, "" if n == 1 else "s"])
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); v.add_child(h); var l_ := Label.new(); l_.text = "Your name"; h.add_child(l_); var e := LineEdit.new(); e.max_length = 16; e.text = main.settings.name; e.custom_minimum_size = Vector2(300, 46); h.add_child(e); _asking.box = e; e.text_submitted.connect(func(_t): e.release_focus())
	_btn(v, "Send on GitHub (needs a free account)", func(): _send(true), true); _btn(v, "Copy as text, to paste in Discord or a message", func(): _send(false)); _btn(v, "Add a friend's trails (copy his whole message first)", add_from_clipboard); _btn(v, "Save a copy as a file", func(): _ask_done(false); _save_copy())
	_asking.note = says.call(""); _asking.note.add_theme_color_override("font_color", Color(1, 0.8, 0.45)); _btn(v, "Close", _ask_done.bind(false))
func _my_name() -> String: var s: String = _asking.box.text.strip_edges(); return s if s != "" else "Driver"
func _send(github: bool) -> void:
	if plan.empty() or SharePlan.count(plan) + plan.notes.size() + plan.crossings.size() == 0 and SharePlan.unpack(SharePlan.pack(plan, SharePlan.me(), "")).drawing.contains('"lines":[]'): _asking.note.text = "There is nothing to send yet. Draw a trail first."; return
	main.settings.name = _my_name(); main.keep_settings(); var code := SharePlan.pack(plan, SharePlan.me(), _my_name()); sent = code; DisplayServer.clipboard_set(code); var n := SharePlan.count(plan)
	if github and code.length() > SharePlan.PAGE_MOST: _asking.note.text = "That is too much for one report on GitHub. Press Save a copy as a file, and send your friend the file."; return
	if not github: _asking.note.text = "Copied. Go to Discord or your message, press Ctrl+V and send it."; return
	var u := SharePlan.link(code, _my_name(), n); sent_to = u; _asking.note.text = "Your browser is opening. Sign in if it asks, then press the green button." if SharePlan.fits(code, _my_name(), n) else "Your browser is opening. Click in the big text box, press Ctrl+V, then press the green button."
	if DisplayServer.get_name() != "headless": OS.shell_open(u)
func add_from_clipboard() -> void: add_text(DisplayServer.clipboard_get())
func add_text(s: String) -> void:
	var d := SharePlan.unpack(s)
	if d.is_empty(): _asking.note.text = "No whole trail message is copied. Copy all of it, from %s to %s, and try again." % [SharePlan.HEAD.trim_suffix(":"), SharePlan.TAIL.trim_prefix(":")]; return
	if d.map != world.info.id: _asking.note.text = "Those trails are for another map."; return
	var was := plan.state(); var n := SharePlan.add(plan, d, SharePlan.me())
	if plan.state() == was: _asking.note.text = "You have all of it already."; return
	_undo_to(was); sel = null; point = -1; over = null; _facts.clear(); _all_lines(); keep(); _card_now()
	_ask_done(false); say("From %s: %d new, %d changed, %d taken out. Undo brings your old drawing back" % [d.by if d.by != "" else "a friend", n.new, n.changed, n.gone], 10.0)

# ---------- files
func folder_for_claude() -> String: return OS.get_executable_path().get_base_dir() if OS.has_feature("template") else ProjectSettings.globalize_path("user://")
var last_saved := ""
## Writes the drawing next to the game, and says where. The one that was there before is kept beside it.
func save_for_claude() -> void:
	finish(); var s := plan.text(); last_saved = ""
	for d in [folder_for_claude(), OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), ProjectSettings.globalize_path("user://")]:
		var p: String = d.path_join(RoadPlan.FILE)
		if d == "" or not DirAccess.dir_exists_absolute(d): continue
		if FileAccess.file_exists(p) and FileAccess.get_file_as_string(p) != s: DirAccess.copy_absolute(p, d.path_join("hollow_ridge_roads_before.json"))
		if RoadPlan.write(p, s): last_saved = p; break
	if last_saved == "": say("It could not be saved here. Use Share, then Save a copy and pick a folder", 12.0); return
	say("Saved: %s" % last_saved.replace("/", "\\" if OS.has_feature("windows") else "/"), 14.0)
	if OS.has_feature("windows") and OS.has_feature("template") and DisplayServer.get_name() != "headless": OS.shell_show_in_file_manager(last_saved)
func _open_file() -> void:
	if main.net.on: say("You are drawing with friends. Leave the game first to open another drawing"); return
	finish(); _file.file_mode = FileDialog.FILE_MODE_OPEN_FILE; _file.title = "Open a road drawing"; _file.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS); _file.popup_centered()
func _save_copy() -> void: finish(); _file.file_mode = FileDialog.FILE_MODE_SAVE_FILE; _file.title = "Save a copy"; _file.current_dir = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS); _file.current_file = RoadPlan.FILE; _file.popup_centered()
func _file_picked(p: String) -> void:
	if _file.file_mode == FileDialog.FILE_MODE_OPEN_FILE: open_drawing(p)
	else: say("Saved: " + p if RoadPlan.write(p if p.ends_with(".json") else p + ".json", plan.text()) else "It could not be saved there. Pick another folder", 10.0)
func open_drawing(p: String) -> bool:
	cancel(); var was := plan.state(); var f := FileAccess.open(p, FileAccess.READ); var s := f.get_as_text() if f and f.get_length() < SharePlan.MOST * 4 else ""; var try_ := RoadPlan.new(world)
	if try_.take(s) and SharePlan.too_much(try_.lines, [try_.crossings, try_.places, try_.notes]): say("There is too much in that file", 8.0); return false
	if not plan.take(s): say("That file is not a road drawing", 8.0); return false
	_undo_to(was); sel = null; point = -1; over = null; _facts.clear(); _all_lines(); keep(); _card_now(); say("Opened: %d roads, %d places. Undo brings the old drawing back" % [plan.lines.size(), plan.places.size()], 8.0); return true

## Takes the mouse, and draws names, marks and points over the 3D view.
class Sheet extends Control:
	var ed: RoadEditor
	var hold := 0
	var grab = null
	var _used: Array[Rect2] = []
	func _gui_input(e: InputEvent) -> void: if ed.on: ed.mouse_event(e)
	func _notification(w: int) -> void: if w == NOTIFICATION_RESIZED and ed != null and ed.on: ed._hot()
	func word(p: Vector2, s: String, z: int, c: Color, must := false) -> void:
		var f := ThemeDB.fallback_font; var w := f.get_string_size(s, 0, -1, z).x; var r := Rect2(p.x - w * 0.5 - 4, p.y - z * 0.8, w + 8, z * 1.15)
		if not must:
			if not Rect2(Vector2.ZERO, size).intersects(r): return
			for u in _used: if u.intersects(r): return
		_used.append(r); draw_string_outline(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, maxi(6, z / 3), Color(0.05, 0.045, 0.02, 0.88)); draw_string(f, p - Vector2(w * 0.5, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, z, c)
	func dot(p: Vector2, r: float, c: Color) -> void: draw_circle(p, r + 2.0, Color(0.05, 0.06, 0.03)); draw_circle(p, r, c)
	func pin(o: Dictionary, s: String, c: Color) -> void:
		var p := ed.on_screen(o.x, o.z); var hot: bool = is_same(o, ed.sel) or is_same(o, ed.over); draw_colored_polygon(PackedVector2Array([p, p + Vector2(-10, -16), p + Vector2(10, -16)]), Color.WHITE if hot else Color(0.05, 0.06, 0.03)); dot(p - Vector2(0, 21), 11.0, Color.WHITE if hot else c); draw_circle(p - Vector2(0, 21), 7.0, c); draw_circle(p - Vector2(0, 21), 3.0, Color(0.05, 0.06, 0.03)); word(p - Vector2(0, 40), s, 20, Color.WHITE, true)
	func _draw() -> void:
		if not ed.on or ed.world == null: return
		_used.clear(); var info: Dictionary = ed.world.info; var close: bool = ed.dist < 3200.0 and not ed.fly.on
		if ed.show_easy:
			for e in info.easy:
				var l := PackedVector2Array()
				for p in e.pts: var q := ed.on_screen(p[0], p[1]); if q.x > -9000.0: l.append(q)
				for i in l.size() - 1: if i % 2 == 0: draw_line(l[i], l[i + 1], Color(0, 0, 0, 0.6), 6.0); draw_line(l[i], l[i + 1], Color(0.6, 1, 0.68), 3.5)
		for f in info.fords: if not ed.fly.on or ed._by(f.at[0], f.at[1]): dot(ed.on_screen(f.at[0], f.at[1]), 6.0 if close else 4.0, Color(0.5, 0.88, 1))
		for c in info.climbs: if not ed.fly.on or ed._by(c.top[0], c.top[1], 1800.0): var a := ed.on_screen(c.foot[0], c.foot[1]); var b := ed.on_screen(c.top[0], c.top[1]); if a.x > -9000.0 and b.x > -9000.0: draw_line(a, b, Color(1, 0.43, 0.24), 5.0 if close else 3.5)
		for p in ed.plan.places: pin(p, p.name if p.name != "" else p.type, RoadPlan.PLACES[p.type])
		for c in ed.plan.crossings: pin(c, "Bridge" if c.kind == "bridge" else "Ford", Color(0.5, 0.88, 1))
		for r in info.regions: word(ed.on_screen(r.at[0], r.at[1]), r.name, 27, Color(1, 0.97, 0.89))
		word(ed.on_screen(info.town[0], info.town[1]), "Town site (flat)", 21, Color(1, 0.89, 0.63)); var s: Array = info.airstrip; var u := ed.on_screen(s[0][0], s[0][1]); var v := ed.on_screen(s[1][0], s[1][1])
		if u.x > -9000.0 and v.x > -9000.0: draw_line(u, v, Color(1, 0.94, 0.75, 0.75), 3.0); word((u + v) * 0.5 + Vector2(0, 7), "Airstrip (flat)", 21, Color(1, 0.89, 0.63))
		for l in info.lakes: word(ed.on_screen(l.label[0], l.label[1]), l.name, 23, Color(0.8, 0.92, 1))
		for l in ed.plan.lines: if l.name != "" and ed._close(l): var c: PackedVector2Array = ed._facts_of(l).c; var m := c[c.size() / 2]; word(ed.on_screen(m.x, m.y) - Vector2(0, 14), l.name, 20, Color.WHITE)
		for c in info.climbs: if not ed.fly.on or ed._by(c.top[0], c.top[1], 1800.0): word(ed.on_screen(c.top[0], c.top[1]) - Vector2(0, 12), "%s %d°" % [c.name, c.deg] if close else "%d°" % c.deg, 19, Color(1, 0.83, 0.72))
		if close: for f in info.fords: word(ed.on_screen(f.at[0], f.at[1]) - Vector2(0, 13), "Ford", 17, Color(0.7, 0.93, 1))
		var f := ThemeDB.fallback_font
		for n in ed.plan.notes:
			var p := ed.on_screen(n.x, n.z); var w := f.get_string_size(n.text, 0, -1, 19).x + 20.0; var r := Rect2(p - Vector2(0, 17), Vector2(w, 34)); draw_rect(r, Color(1, 0.94, 0.68)); draw_rect(r, Color.WHITE if is_same(n, ed.sel) or is_same(n, ed.over) else Color(0.1, 0.08, 0.02), false, 3.0); draw_string(f, p + Vector2(10, 7), n.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.13, 0.1, 0.03))
		if ed.tool == "edit":
			for l in ed.plan.lines:
				var mine := is_same(l, ed.sel)
				if not mine and (ed.dist > 700.0 or not ed._close(l)): continue
				for i in l.points.size(): if not ed.fly.on or mine or ed._by(l.points[i][0], l.points[i][1], RoadFly.DOTS): dot(ed.on_screen(l.points[i][0], l.points[i][1]), 9.0 if mine else 5.0, Color(1, 0.7, 0.28) if mine and i == ed.point else Color.WHITE)
		if ed.cur != null: for p in ed.cur.points: dot(ed.on_screen(p[0], p[1]), 6.0, Color.WHITE)
		if ed.cur != null and ed.cur.points.size() > 0 and ed._drag.is_empty():      # from the last point to the pointer, along the ground, in the colour of its slope
			var to = ed.ground(ed.mouse); var last: Array = ed.cur.points[-1]
			if to != null:
				var a := Vector2(last[0], last[1]); var b: Vector2 = ed.snap_at if ed.snap_at != null else Vector2(to.x, to.z); var n := clampi(ceili(a.distance_to(b) / 5.0), 2, 60); var was := Vector2(-9999, 0); var hw := 0.0; var top_ := 0.0; var piece := a.distance_to(b) / n
				for i in n + 1:
					var q := a.lerp(b, float(i) / n); var hq := ed.world.height(q.x, q.y); var sp := ed.on_screen(q.x, q.y); var g := absf(hq - hw) / maxf(piece, 0.1) if i > 0 else 0.0; top_ = maxf(top_, g)
					if was.x > -9000.0 and sp.x > -9000.0: draw_line(was, sp, Color(0, 0, 0, 0.6), 7.0); draw_line(was, sp, RoadPlan.tint(g, RoadPlan.KIND[ed.cur.kind]), 3.5)
					was = sp; hw = hq
				word(ed.mouse + Vector2(0, 40), "%s, up to %d°" % [RoadPlan.metres(a.distance_to(b)), roundi(rad_to_deg(atan(top_)))], 19, Color.WHITE, true)
		if ed.fly.on and ed.main.using_pad: draw_arc(size * 0.5, 9.0, 0, TAU, 24, Color.WHITE, 2.5, true); draw_circle(size * 0.5, 2.5, Color.WHITE)
		if ed.snap_at != null: draw_arc(ed.on_screen(ed.snap_at.x, ed.snap_at.y), 15.0, 0, TAU, 28, Color.WHITE, 3.0, true)
		# what is under the pointer, the scale and which way is north
		var g = ed.ground(ed.mouse); var foot := Vector2(size.x - 24.0, size.y - 22.0)
		if g != null:
			var deep := ed.world.water_depth(g); var hs := "%d m high   ground slope %d°" % [roundi(g.y), roundi(rad_to_deg(acos(clampf(ed.world.normal(g.x, g.z).y, -1.0, 1.0))))] + ("   water %.1f m" % deep if deep > 0.05 else ""); var w := f.get_string_size(hs, 0, -1, 20).x; draw_string_outline(f, foot - Vector2(w, 0), hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, 7, Color(0, 0, 0, 0.85)); draw_string(f, foot - Vector2(w, 0), hs, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ed.INK)
		var m := ed.per_pixel(ed.focus); var nice := 5.0
		for q in [10.0, 20.0, 50.0, 100.0, 200.0, 500.0, 1000.0]: if nice / m < 90.0: nice = q
		var e := foot - Vector2(0, 40); draw_line(e - Vector2(nice / m, 0), e, Color.BLACK, 7.0); draw_line(e - Vector2(nice / m, 0), e, Color.WHITE, 3.0); word(e - Vector2(nice / m * 0.5, 9), RoadPlan.metres(nice), 18, Color.WHITE, true)
		var c := Vector2(size.x - 52.0, 142.0); var up := Vector2(0, -1).rotated(ed.yaw); var sd := up.orthogonal(); draw_circle(c, 34.0, Color(0.085, 0.105, 0.075, 0.85)); draw_colored_polygon(PackedVector2Array([c + up * 24.0, c - up * 8.0 + sd * 10.0, c - up * 8.0 - sd * 10.0]), Color(1, 0.6, 0.2)); draw_string(f, c - up * 19.0 + Vector2(-6, 7), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, ed.INK)
	## The line seen from the side.
	class Side extends Control:
		var f := {}
		var k := {}
		func _draw() -> void:
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.045, 0.06, 0.04))
			if f.is_empty() or f.g.is_empty() or f.long < 1.0: return
			var lo := 1e9; var hi := -1e9; var y: PackedFloat32Array = f.y
			for v in y: lo = minf(lo, v); hi = maxf(hi, v)
			var hh := maxf(hi, lo + 20.0); var step := maxi(1, y.size() / 350); var i := 0
			while i < y.size() - 1:
				var j := mini(i + step, y.size() - 1); var g := 0.0
				for q in range(i, j): g = maxf(g, f.g[q])
				var a := Vector2(f.s[i] / f.long * size.x, size.y - 5.0 - (y[i] - lo) / (hh - lo) * (size.y - 28.0)); var b := Vector2(f.s[j] / f.long * size.x, size.y - 5.0 - (y[j] - lo) / (hh - lo) * (size.y - 28.0))
				if b.x - a.x > 0.05: draw_colored_polygon(PackedVector2Array([Vector2(a.x, size.y), a, b, Vector2(b.x, size.y)]), RoadPlan.tint(g, k))
				i = j
			draw_string(ThemeDB.fallback_font, Vector2(9, 18), "Side view: %d m to %d m high" % [roundi(lo), roundi(hi)], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color(0.96, 0.93, 0.85))
