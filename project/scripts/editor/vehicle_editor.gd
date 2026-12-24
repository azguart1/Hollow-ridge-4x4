class_name VehicleEditor
extends Node
## The vehicle editor: the list of the player's trucks, making a new one, changing it while it stands on a turning table, and trying it on the builder's field.
## It only ever changes one truck.json (`d`). After each change that goes through the same checks as every truck folder, and the truck on the table is built from the result.
## What the pages show is in vehicle_pages.gd, the lines in vehicle_row.gd, the bars and advice in vehicle_card.gd, files in vehicle_files.gd.

const DRAFT := VehicleFiles.DRAFT
const INK := Color(0.96, 0.93, 0.85)
const AMB := Color(1, 0.7, 0.35)
const SOFT := Color(0.75, 0.85, 0.65)
var main
var menu: Menu
var mode := ""                  # "" closed, list, new, edit, ask, test
var d := {}                     # the truck.json being changed
var start := {}                 # what it was when it was made: "reset this" goes back to it
var saved := ""                 # as last saved, to know if there is something to lose
var is_new := false
var spec := {}
var nums := {}
var first_nums := {}
var undo_: Array = []
var redo_: Array = []
var page := ""
var rows: Array = []
var note := ""                  # one line about what just happened
var truck: Truck                # the one on the table
var yard: VehicleYard
var cam: Camera3D
var yaw := 3.75
var pitch := 0.2
var dist := 10.4
var pages := VehiclePages.new()
var card: VehicleCard
var test_truck: Truck
var lane := 0
var sound := ""                 # idle, medium or pull while you listen
var _own_truck: Truck
var _from := "title"
var _keep := {}
var _rigs: Array = []
var _stale := false
var _last := ""                 # the value changed last, so one drag is one step to undo
var _last_time := 0
var _focus := ""
var _help: Label
var _help_title: Label
var _note: Label
var _undo_btn: Button
var _redo_btn: Button
var _time := 0.0
var _raise := 0.0
var _drag := false
var _engine: EngineSound
var _sound_time := 0.0
var _marks: Node3D
var _ball: Node3D
var _jacks: Node3D              # hold it up while the springs show how far they go
var _spin := false
var _show_id := ""
var _dialog: FileDialog
var _alone := true              # opened while nobody else was playing with us, so the world outside may stand still

# ---------- coming in and going out
func _init() -> void: process_mode = Node.PROCESS_MODE_ALWAYS; name = "VehicleEditor"; pages.ed = self
func enter() -> void:
	if mode != "" or main.net.joining > 0.0: return
	menu = main.menu; _alone = not main.net.on; _from = main.state; var w: World = main.world; _keep = {"hour": main.hour, "rain": [w.weather._want, w.weather.falling, w.weather.wetness], "cam": main.cam.current}
	if _alone:      # with friends the game goes on around us, so nothing out there is touched
		for t in [main.truck, main.net.haul.mine, main.net.haul.parked]: if t: _rigs.append([t, t.process_mode, t.linear_velocity, t.angular_velocity, t.visible]); t.process_mode = Node.PROCESS_MODE_DISABLED; t.visible = false
		main.hour = 10.4; w.weather.rain(0.0, true); main._daylight(); w.weather.dim(main.sun, main.sky, main.env)
	yard = VehicleYard.new(); yard.main = main; add_child(yard); yard.build(_alone)
	cam = Camera3D.new(); cam.fov = 38; cam.near = 0.1; cam.far = 3200; add_child(cam); cam.make_current()
	_marks = Node3D.new(); add_child(_marks)
	get_window().files_dropped.connect(_dropped); show_list()
func leave(quiet := false) -> void:
	if mode == "": return
	_drop_unsaved(); mode = ""; listen(""); get_window().files_dropped.disconnect(_dropped); Truck.TRUCKS.erase(DRAFT)
	for n in [truck, yard, cam, _marks, _dialog, _jacks, _engine.hub if _engine else null]: if is_instance_valid(n): n.queue_free()
	truck = null; yard = null; _ball = null; _engine = null; _dialog = null; _jacks = null; _raise = 0.0; main.cam.make_current()
	for r in _rigs: if is_instance_valid(r[0]): r[0].process_mode = r[1]; r[0].linear_velocity = r[2]; r[0].angular_velocity = r[3]; r[0].visible = r[4]
	_rigs.clear(); var w: World = main.world
	if _alone: main.hour = _keep.hour; w.weather._want = _keep.rain[0]; w.weather.falling = _keep.rain[1]; w.weather.wetness = _keep.rain[2]; w.weather._show(); main._daylight(); w.weather.dim(main.sun, main.sky, main.env)
	VehicleFiles.settle(main)      # the truck being driven may have been changed or deleted
	if quiet: pass
	elif _from == "title": menu.show_title()
	else: PausePage.tools(menu)
## Esc, B and the Back buttons.
func back() -> void:
	match mode:
		"list": leave()
		"new": show_list()
		"ask": show_edit()
		"edit":
			if dirty(): ask("Save \"%s\" before you go?" % d.name, [["Save", func(): if save(): show_list()], ["Do not save", show_list], ["Keep working on it", show_edit]])
			else: show_list()
func dirty() -> bool: return is_new or VehicleFiles.neat(d) != saved
func pad(b: JoyButton) -> void:
	if mode != "edit": return
	match b:
		JOY_BUTTON_LEFT_SHOULDER: _turn_page(-1)
		JOY_BUTTON_RIGHT_SHOULDER: _turn_page(1)
		JOY_BUTTON_X: var r := _row(); if r: reset(r.path)
		JOY_BUTTON_Y: undo()
		JOY_BUTTON_BACK: redo()
		JOY_BUTTON_START: test()
func _unhandled_input(e: InputEvent) -> void:
	if mode == "test" or mode == "": return
	if e is InputEventMouseButton:
		if e.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]: _drag = e.pressed
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_UP: dist = maxf(dist * 0.92, 3.2)
		elif e.pressed and e.button_index == MOUSE_BUTTON_WHEEL_DOWN: dist = minf(dist * 1.09, 16.0)
	elif e is InputEventMouseMotion and _drag: yaw -= e.relative.x * 0.006; pitch = clampf(pitch + e.relative.y * 0.005, -0.12, 1.3); _spin = false
	elif e is InputEventKey and e.pressed and mode == "edit":
		if e.is_command_or_control_pressed():
			match e.keycode:
				KEY_Z:
					if e.shift_pressed: redo()
					else: undo()
				KEY_Y: redo()
				KEY_S: save()
		elif e.keycode == KEY_F5: test()
		elif e.keycode == KEY_PAGEUP: _turn_page(-1)
		elif e.keycode == KEY_PAGEDOWN: _turn_page(1)

# ---------- pages around the editor
func _fresh_page(m: String) -> int:
	mode = m; var was := menu._open("vehicles"); menu.holder.mouse_filter = Control.MOUSE_FILTER_IGNORE; get_tree().paused = not main.net.on; rows = []; card = null; listen(""); return was
func _panel(r: Rect2, a := 0.86) -> Panel:
	var p := Panel.new(); var s := StyleBoxFlat.new(); s.bg_color = Color(0.05, 0.07, 0.06, a); s.set_corner_radius_all(8); p.add_theme_stylebox_override("panel", s); p.position = r.position; p.size = r.size; menu.holder.add_child(p); return p
func _btn(p: Node, s: String, f: Callable, on := true, size_ := 17, wide := 0.0) -> Button:
	var b := menu._btn(p, s, f, on); b.add_theme_font_size_override("font_size", size_); b.custom_minimum_size.x = wide; return b
func _text(p: Node, s: String, sz: int, c := INK, wide := 0.0) -> Label:
	var l := menu._label(p, s, sz, c)
	if wide > 0.0: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = wide
	return l
func _scroll(r: Rect2) -> VBoxContainer:
	var s := ScrollContainer.new(); s.position = r.position; s.size = r.size; s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; s.follow_focus = true; menu.holder.add_child(s)
	var v := VBoxContainer.new(); v.size_flags_horizontal = Control.SIZE_EXPAND_FILL; v.custom_minimum_size.x = r.size.x - 14; v.add_theme_constant_override("separation", 6); s.add_child(v); return v
## Every truck this player made or got.
func show_list(say := "") -> void:
	_drop_unsaved(); _focus = ""; _spin = true; undo_.clear(); redo_.clear(); var was := _fresh_page("list"); _panel(Rect2(24, 20, 700, 860)); var v := menu._col(48, 34, 650); _text(v, "Vehicle editor", 38, Color(1, 0.86, 0.6)); _text(v, "Build your own trucks and drive them. They show up in the garage.", 18, SOFT)
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 8); v.add_child(h); var first := _btn(h, "New truck", show_new); _btn(h, "Get from a .zip", _pick_zip); _btn(h, "From a folder", _pick_folder); _btn(h, "Open the folder", _open_folder)
	var waiting := VehicleFiles.waiting()
	if waiting.size() > 0: _btn(v, "Take in %d new from the import folder" % waiting.size(), _take_waiting)
	if say != "": _text(v, say, 18, AMB, 640)
	var all := VehicleFiles.all(); var l := _scroll(Rect2(48, 236 + (46 if waiting.size() > 0 else 0) + (34 if say != "" else 0), 652, 560 - (46 if waiting.size() > 0 else 0) - (34 if say != "" else 0)))
	if all.is_empty(): _text(l, "Nothing here yet. Press \"New truck\" and pick one to start from: you only move sliders, no drawing needed.", 19, INK, 620)
	for t in all: _list_row(l, t)
	var foot := menu._col(48, 822, 650); _btn(foot, "Back", back); first.grab_focus(); menu._refocus(was)
	if _show_id == "" or not Truck.TRUCKS.has(_show_id): _show_id = all[0].id if all.size() > 0 and Truck.TRUCKS.has(all[0].id) else "ridgeback"
	_present(_show_id)
## It was never saved: the model that was copied for it goes too.
func _drop_unsaved() -> void:
	if is_new and not d.is_empty() and not FileAccess.file_exists(VehicleFiles.DIR.path_join(str(d.id)) + "/truck.json"): VehicleFiles.remove(str(d.id))
	is_new = false; d = {}
func _list_row(l: Node, t: Dictionary) -> void:
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); l.add_child(h)
	if t.wrong != "":
		var x := _text(h, "%s cannot be used: %s" % [t.folder, t.wrong], 16, Color(1, 0.6, 0.45), 460); x.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		var b := _btn(h, "%s\n%s   $%d%s" % [t.name, "Workshop" if t.got else "Your own", t.spec.price, "" if t.on else "   switched off"], open.bind(t.folder), true, 16, 300); b.clip_text = true; b.size_flags_horizontal = Control.SIZE_EXPAND_FILL; b.focus_entered.connect(_peek.bind(t)); b.mouse_entered.connect(_peek.bind(t))
		_btn(h, "On" if t.on else "Off", func(): VehicleFiles.set_on(t.id, not t.on); show_list("%s is %s" % [t.name, "in the garage again" if not t.on else "switched off. It stays here, but not in the garage"]), true, 15, 52)
		_btn(h, "Copy", func(): var w := VehicleFiles.twin(t.folder); show_list("Copied" if w == "" else "It could not be copied: " + w), true, 15)
		_btn(h, "Pack", func(): var r := VehicleFiles.export_zip(t.folder); show_list("Packed to give away: %s" % ProjectSettings.globalize_path(r[0]) if r[1] == "" else "It could not be packed: " + r[1]), true, 15)
	var x := Button.new(); x.text = "Delete"; x.add_theme_font_size_override("font_size", 15); x.custom_minimum_size.x = 78; h.add_child(x); x.focus_exited.connect(func(): x.text = "Delete")
	x.pressed.connect(func():
		main.snd.click.play()
		if x.text == "Delete": x.text = "Sure?"
		else: VehicleFiles.remove(t.folder); show_list("%s is gone" % t.name))
func _peek(t: Dictionary) -> void:
	if mode == "list" and t.wrong == "" and _show_id != t.id: _show_id = t.id; _show_spec(t.spec)
func _open_folder() -> void: DirAccess.make_dir_recursive_absolute(VehicleFiles.DIR); DirAccess.make_dir_recursive_absolute(VehicleFiles.IN); DirAccess.make_dir_recursive_absolute(VehicleFiles.OUT); OS.shell_open(ProjectSettings.globalize_path("user://")); show_list("Your trucks are in \"trucks\". Put .zip or .glb files in \"trucks_import\". Packed ones are in \"trucks_export\".")
func _take_waiting() -> void:
	var good := 0; var bad := []
	for f in VehicleFiles.waiting():
		var w := VehicleFiles.import_zip(VehicleFiles.IN.path_join(f)) if f.ends_with(".zip") else VehicleFiles.import_folder(VehicleFiles.IN.path_join(f)); VehicleFiles.seen(f)
		if w == "": good += 1
		else: bad.append("%s: %s" % [f, w])
	show_list("%d taken in. %s" % [good, "   ".join(bad)])
func _file_dialog(title: String, dir: bool, filter: String, done: Callable) -> void:
	if is_instance_valid(_dialog): _dialog.queue_free()
	_dialog = FileDialog.new(); _dialog.access = FileDialog.ACCESS_FILESYSTEM; _dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR if dir else FileDialog.FILE_MODE_OPEN_FILE; _dialog.title = title; _dialog.use_native_dialog = true; _dialog.size = Vector2i(1000, 650); _dialog.process_mode = Node.PROCESS_MODE_ALWAYS
	if filter != "": _dialog.add_filter(filter)
	(_dialog.dir_selected if dir else _dialog.file_selected).connect(done); add_child(_dialog); _dialog.popup_centered()
func _pick_zip() -> void: _file_dialog("Pick a truck in a .zip", false, "*.zip;Packed truck", _took.bind(false))
func _pick_folder() -> void: _file_dialog("Pick the folder of a truck", true, "", _took.bind(true))
func _took(f: String, dir: bool) -> void: var w := VehicleFiles.import_folder(f) if dir else VehicleFiles.import_zip(f); show_list("It is in your list now" if w == "" else "%s could not be used: %s" % [f.get_file(), w])
## Somebody dropped files on the window.
func _dropped(files: PackedStringArray) -> void:
	if files.is_empty() or mode in ["", "test"]: return
	var f := files[0]
	if f.to_lower().ends_with(".glb"):
		if mode == "edit": use_model(f)
		else: new_from_model(f)
	elif mode in ["list", "new"]: _took(f, DirAccess.dir_exists_absolute(f))

# ---------- a new truck
func show_new() -> void:
	_spin = true; _fresh_page("new"); _panel(Rect2(24, 20, 640, 860)); var v := menu._col(48, 34, 590); _text(v, "Start from...", 38, Color(1, 0.86, 0.6)); _text(v, "Pick what comes closest. Everything about it can be changed.", 18, SOFT); var l := _scroll(Rect2(48, 138, 592, 668)); var first: Button
	_text(l, "A kit truck, built from parts", 21, AMB)
	for i in VehiclePresets.ALL.size():
		var p: Dictionary = VehiclePresets.ALL[i]; var b := _btn(l, "%s\n%s" % [p.name, p.about], func(): is_new = true; begin(VehiclePresets.make(i)), true, 16); b.focus_entered.connect(_peek_json.bind(p, "p%d" % i)); b.mouse_entered.connect(_peek_json.bind(p, "p%d" % i)); if first == null: first = b
	_text(l, "\nYour own 3D model", 21, AMB); _btn(l, "Pick a .glb file\nA model of a truck from Blender or another program", func(): _file_dialog("Pick a 3D model", false, "*.glb;3D model", new_from_model), true, 16)
	for f in VehicleFiles.loose_models(): _btn(l, "%s\nFrom the import folder" % f, new_from_model.bind(VehicleFiles.IN.path_join(f)), true, 16)
	_text(l, "\nA copy of one of our trucks", 21, AMB)
	for id in VehicleFiles.game.keys().filter(func(q): return not Secrets.hidden(main.save, q)): var t: Dictionary = VehicleFiles.game[id]; var b := _btn(l, "%s\n%s" % [t.name, t.about], func(): is_new = true; begin(VehicleFiles.copy_of(id)), true, 16); b.focus_entered.connect(_present.bind(id)); b.mouse_entered.connect(_present.bind(id))
	var foot := menu._col(48, 822, 590); _btn(foot, "Back", back); first.grab_focus()
func _peek_json(p: Dictionary, key: String) -> void:
	if _show_id == key: return
	_show_id = key; var x := p.duplicate(true); x.id = "x"; var r := TruckLibrary.Reader.new(); var s := r.take(x, VehicleFiles.DIR)
	if r.wrong == "": _show_spec(s)
func new_from_model(file: String) -> void:
	_drop_unsaved(); var nm := file.get_file().get_basename().replace("_", " ").replace("-", " ").strip_edges().left(28); var id := VehicleFiles.free_id(nm); var w := VehicleFiles.bring_model(id, file)
	if w != "": VehicleFiles.remove(id); show_list("%s could not be used: %s" % [file.get_file(), w]); return
	var j := {"id": id, "name": nm if nm.length() > 1 else "My model", "about": "Made by me.", "price": 6000, "paint": 0, "sound": "v8", "mass": 1800, "torque": 360, "base": 2.7, "track": 1.6, "radius": 0.45, "drop": 0.0, "weight_height": 0.0, "model": "model.glb"}
	j = _guessed(j); is_new = true; begin(j, note)
func _guessed(j: Dictionary) -> Dictionary:
	var file: String = VehicleFiles.DIR.path_join(j.id) + "/model.glb"; var g := VehicleGlb.guess(file)
	if g.is_empty(): return j
	var by := {}
	for n in g.parts: by.get_or_add(g.parts[n], []).append(n)
	j.parts = by; j.fix = {"scale": snappedf(g.fix.scale, 0.00001), "turn": [0, g.fix.turn.y, 0], "move": [0, 0, 0]}; j.radius = g.radius; j.erase("looks"); j.erase("kit")
	if g.base > 0.0: VehicleGlb.fit(file, j)      # by its wheels
	else: j.drop = -0.36
	_places_again(j); var b := VehicleGlb.box_of(VehicleGlb.pieces(file), g.parts.keys(), VehicleGlb._fix(j)); j.mass = snappedf(clampf(b.size.x * b.size.y * b.size.z * 125.0, 700.0, 7000.0), 50); j.torque = snappedf(j.mass * 0.2, 10); note = ". ".join(g.notes) + "."; return j
func _places_again(j: Dictionary) -> void:
	var p := VehicleGlb.places(VehicleFiles.DIR.path_join(j.id) + "/model.glb", j)
	for k in p: j[k] = p[k]
## Another .glb for the truck that is open.
func use_model(file: String) -> void:
	var w := VehicleFiles.bring_model(d.id, file)
	if w != "": say("That model cannot be used: " + w); return
	_step("model"); d.erase("kit"); d.model = "model.glb"; d = _guessed(d); page = "Model"; apply(); var n := note; show_edit(); say(n)

# ---------- working on one
func open(folder: String) -> void:
	var j = VehicleFiles.json(FileAccess.get_file_as_string(VehicleFiles.DIR.path_join(folder) + "/truck.json"))
	if not j is Dictionary: show_list("It cannot be opened"); return
	is_new = false; begin(j)
func begin(j: Dictionary, n := "") -> void:
	if j.is_empty(): show_list("It cannot be copied"); return
	d = j; saved = "" if is_new else VehicleFiles.neat(d); start = VehicleFiles.start_of(d.id) if not is_new else {}
	if start.is_empty(): start = d.duplicate(true)
	undo_.clear(); redo_.clear(); _last = ""; page = ""; _spin = false; spec = {}; note = ""; apply()
	if spec.is_empty(): show_list("It cannot be opened: " + note); return
	var r := TruckLibrary.Reader.new(); var s := r.take(start.duplicate(true), VehicleFiles.DIR.path_join(d.id)); first_nums = VehicleNumbers.of(s) if r.wrong == "" else nums; show_edit(); say(n if n != "" else "Up and down picks a line, left and right changes it.")
## Puts the changes on the table: reads `d` like any truck.json, and builds the truck from it.
func apply() -> void:
	var r := TruckLibrary.Reader.new(); var s := r.take(d.duplicate(true), VehicleFiles.DIR.path_join(d.id))
	if r.wrong != "": say("Not possible: " + r.wrong)
	else:
		spec = s; nums = VehicleNumbers.of(spec); _show_id = DRAFT; _show_spec(spec)
		if card: card.show_truck(spec, nums, first_nums)
	refresh()
func refresh() -> void:
	for r: VehicleRow in rows: if is_instance_valid(r): r.show_value(value(r.path), is_changed(r.path)); r.queue_redraw()
	if is_instance_valid(_undo_btn): _undo_btn.disabled = undo_.is_empty(); _redo_btn.disabled = redo_.is_empty()
	_mark()
func say(s: String) -> void: note = s; if is_instance_valid(_note): _note.text = s
func show_edit() -> void:
	_fresh_page("edit"); var list := pages.names(); if not page in list: page = list[0]
	_panel(Rect2(20, 16, 580, 868)); _text(menu._col(40, 24, 540), d.name, 27, Color(1, 0.86, 0.6)).clip_text = true
	var g := GridContainer.new(); g.columns = 5; g.position = Vector2(36, 66); g.add_theme_constant_override("h_separation", 6); g.add_theme_constant_override("v_separation", 6); menu.holder.add_child(g)
	for p in list:
		var b := _btn(g, p, func(): _focus = ""; page = p; show_edit(), true, 15, 104); b.alignment = HORIZONTAL_ALIGNMENT_CENTER; b.set_meta("tab", p)
		if p == page: var s: StyleBoxFlat = menu.theme.get_stylebox("normal", "Button").duplicate(); s.bg_color = Color(0.36, 0.26, 0.12); s.border_color = AMB; s.border_width_bottom = 3; b.add_theme_stylebox_override("normal", s)
	var lines := ceili(list.size() / 5.0); var y := 66 + lines * 50 + 8; var v := _scroll(Rect2(34, y, 554, 688 - y)); pages.fill(v, page)
	_help_title = _text(menu.holder, "", 19, AMB); _help_title.position = Vector2(40, 700); _help = _text(menu.holder, "", 17, INK, 540); _help.position = Vector2(40, 726); _help.size = Vector2(540, 70)
	_note = _text(menu.holder, note, 16, SOFT, 540); _note.position = Vector2(40, 796); _note.size = Vector2(540, 24); _note.clip_text = true
	var h := HBoxContainer.new(); h.position = Vector2(36, 832); h.add_theme_constant_override("separation", 6); menu.holder.add_child(h)
	_undo_btn = _btn(h, "Undo", undo, true, 16); _redo_btn = _btn(h, "Redo", redo, true, 16); _btn(h, "Test drive", test, true, 16); _btn(h, "Save", save, true, 16); _btn(h, "Back", back, true, 16)
	card = VehicleCard.new(); card.position = Vector2(1236, 16); card.size = Vector2(344, 868); menu.holder.add_child(card); card.set_anchors_preset(Control.PRESET_TOP_RIGHT); card.position = Vector2(menu.holder.size.x - 364 if menu.holder.size.x > 100 else 1236, 16); card.size = Vector2(344, 868); card.show_truck(spec, nums, first_nums)
	var keys := _text(menu.holder, _keys(), 14, Color(1, 1, 1, 0.75), 300); keys.position = Vector2(620, 842); keys.size = Vector2(maxf(menu.holder.size.x, 1600.0) - 620 - 384, 40); keys.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var to: Control = null
	for r in rows: if r.path == _focus: to = r
	if to == null and rows.size() > 0: to = rows[0]
	if to == null: for b in g.get_children(): if b.get_meta("tab") == page: to = b
	refresh(); to.grab_focus(); _follow.call_deferred(to)
## Scrolls to the line that has the focus, once the page has its size.
func _follow(c: Control) -> void:
	await get_tree().process_frame
	if not is_instance_valid(c): return
	var s: Node = c
	while s and not s is ScrollContainer: s = s.get_parent()
	if s: s.ensure_control_visible(c)
func _keys() -> String: return "Drag: look around   Wheel: zoom   Page Up, Down: pages   F5: test drive" if not main.using_pad else "Right stick: look.  LB / RB: next page.  %s: put back.  %s: undo.  Start: test drive" % [main.say("", "X"), main.say("", "Y")]
func focused(r: VehicleRow) -> void:
	_focus = r.path
	if is_instance_valid(_help): _help_title.text = ("%s: %s" % [r.get_meta("group"), r.title if "/" in r.path and r.path.get_slice("/", 0) in ["piece", "look"] else r.title.to_lower()]) if page in ["Places", "Model"] and r.get_meta("group", "") != "" else r.title; _help.text = r.help + pages.also(r.path, value(r.path))
	_mark()
func _row() -> VehicleRow: var f := get_viewport().gui_get_focus_owner(); return f if f is VehicleRow else null
func _turn_page(way: int) -> void: var l := pages.names(); page = l[posmod(l.find(page) + way, l.size())]; _focus = ""; main.snd.click.play(); show_edit()

# ---------- values
## A path is where a number stands in the truck.json, like "kit/width" or "hitch/rear/1".
static func dig(o, path: String):
	for k in path.split("/"):
		if o is Dictionary and o.has(k): o = o[k]
		elif o is Array and k.is_valid_int() and int(k) < o.size(): o = o[int(k)]
		else: return null
	return o
const AUTO := ["eye", "cable", "headlamp", "roof_light", "hitch", "cargo", "spin", "hull"]      # a kit truck works these out by itself until somebody moves them
func value(path: String, from = null) -> float:
	if pages.special(path): return float(pages.read(path, d if from == null else from))
	var v = dig(d if from == null else from, path)
	if pages.palette_of(path).size() > 0: return float(pages.nearest(path, v if v != null else _standard(path)))
	if v == null: v = _standard(path)
	return float(v) if v is float or v is int else 0.0
func _standard(path: String):
	var k := path.get_slice("/", 0); var n := path.get_slice("/", 1)
	if k == "kit": return VehicleKit.NUMBERS[n][2] if VehicleKit.NUMBERS.has(n) else VehicleKit.CHOICES[n][2] if VehicleKit.CHOICES.has(n) else [VehicleKit.COLOURS[n][1].r, VehicleKit.COLOURS[n][1].g, VehicleKit.COLOURS[n][1].b]
	if k in AUTO: return dig(_auto(k), path.trim_prefix(k + "/"))
	if TruckLibrary.NUMBERS.has(k) and TruckLibrary.NUMBERS[k].size() > 2: return TruckLibrary.NUMBERS[k][2]
	return 0.0
## What the game uses now for a place, in the measure of the truck.json.
func _auto(k: String):
	var up: float = float(d.get("drop", 0.0))
	var p := func(v: Vector3) -> Array: return [snappedf(v.x, 0.001), snappedf(v.y - up, 0.001), snappedf(v.z, 0.001)]
	match k:
		"hitch": return {"front": p.call(spec.hitch.front), "rear": p.call(spec.hitch.rear)}
		"cargo":
			var o := {}
			for q in spec.cargo: o[q] = {"at": p.call(spec.cargo[q].at), "size": [spec.cargo[q].size.x, spec.cargo[q].size.y]}
			return o
		"hull": return spec.hull.map(func(h): return {"size": [h.size.x, h.size.y, h.size.z], "at": p.call(h.at)})
		"spin": return [spec.spin.x, spec.spin.y, spec.spin.z]
	return p.call(spec[k])
func is_changed(path: String) -> bool:
	if path.get_slice("/", 0) in AUTO and dig(start, path) == null: return d.has(path.get_slice("/", 0))
	return absf(value(path) - value(path, start)) > 0.0005
## Remembers how it was. Many small moves of the same slider count as one step.
func _step(key: String) -> void:
	var now := Time.get_ticks_msec()
	if key != _last or now - _last_time > 900 or undo_.is_empty(): undo_.append(d.duplicate(true))
	if undo_.size() > 200: undo_.pop_front()
	redo_.clear(); _last = key; _last_time = now
func put(path: String, v) -> void:
	_step(path)
	if pages.special(path): pages.write(path, int(v)); _stale = true; pages.after(path); return
	var k := path.get_slice("/", 0); var all := pages.palette_of(path)
	if all.size() > 0: v = pages.colour_value(path, int(v))
	elif v is float and (v == floorf(v) and absf(v) < 1e6) and (path in ["price", "paint", "mass", "torque"] or VehicleKit.CHOICES.has(path.get_slice("/", 1)) or k == "comes_with"): v = int(v)
	elif v is float: v = ("%.4f" % v).to_float()      # exactly what the file will say
	if k in AUTO and not d.has(k): d[k] = _auto(k)
	var box = d; var keys := path.split("/")
	for i in keys.size() - 1:
		if box is Dictionary and not box.has(keys[i]): box[keys[i]] = {}
		box = box[int(keys[i])] if box is Array else box[keys[i]]
	if box is Array: box[int(keys[-1])] = v
	else: box[keys[-1]] = v
	_stale = true; pages.after(path)
## Back to how this one value was when the truck was made.
func reset(path: String) -> void:
	if path == "" or not is_changed(path): return
	_last = ""; var k := path.get_slice("/", 0)
	if pages.special(path): put(path, float(pages.read(path, start)))
	elif k in AUTO and not start.has(k): _step(path); d.erase(k)
	elif dig(start, path) == null and path.count("/") <= 1:
		_step(path)
		if not "/" in path: d.erase(path)
		elif d.has(k): d[k].erase(path.get_slice("/", 1))
	else:
		var v = dig(start, path)
		if pages.palette_of(path).size() > 0: _step(path); _raw(path, v)      # the exact colour, also when it is not one of ours
		else: put(path, v if v != null else _standard(path))
	_last = ""; main.snd.click.play(); pages.after(path); apply()
func _raw(path: String, v) -> void:
	if "/" in path: d.get_or_add(path.get_slice("/", 0), {})[path.get_slice("/", 1)] = v.duplicate() if v is Array else v
	else: d[path] = v
func undo() -> void:
	if undo_.is_empty(): return
	redo_.append(d); d = undo_.pop_back(); _after_undo()
func redo() -> void:
	if redo_.is_empty(): return
	undo_.append(d); d = redo_.pop_back(); _after_undo()
func _after_undo() -> void:
	_last = ""; main.snd.click.play(); if not page in pages.names(): page = pages.names()[0]
	apply()
	if pages.shape(page) != _shape: show_edit()
	else: pages.texts()
var _shape := ""                # which lines the page has. When that changes it has to be drawn again
func save() -> bool:
	var why := VehicleFiles.save(d)
	if why != "": say("It could not be saved: " + why); return false
	if is_new or not FileAccess.file_exists(VehicleFiles.DIR.path_join(d.id) + "/start.json"): VehicleFiles.keep_start(start)
	is_new = false; saved = VehicleFiles.neat(d); _put_draft(); main.snd.chime.play(); say("Saved. You find it in the garage under \"Your own trucks\"."); return true
func ask(q: String, answers: Array) -> void:
	_fresh_page("ask"); menu._shade(0.45); _panel(Rect2(500, 300, 600, 110 + answers.size() * 58)); var v := menu._col(540, 326, 520); _text(v, q, 24, INK, 520); var first: Button
	for a in answers: var b := _btn(v, a[0], a[1], true, 20); if first == null: first = b
	first.grab_focus()

# ---------- the truck on the table
func _present(id: String) -> void:
	if mode in ["list", "new"] and Truck.TRUCKS.has(id): _show_id = id; _show_spec(Truck.TRUCKS[id])
func _put_draft() -> void: if not spec.is_empty(): spec.guest = true; Truck.TRUCKS[DRAFT] = spec
func _show_spec(s: Dictionary) -> void:
	var t := s.duplicate(); t.guest = true; Truck.TRUCKS[DRAFT] = t
	if truck == null: truck = Truck.new(); truck.freeze = true; truck.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC; add_child(truck); truck.top_level = true
	var was := truck.wheels.map(func(w): return w.length)
	truck.setup(main, DRAFT, {}, main.PAINTS[clampi(int(s.paint), 0, main.PAINTS.size() - 1)], 0.0); truck.collision_layer = 0; truck.collision_mask = 0; truck.lights_on = page == "Places" and _focus.begins_with("headlamp") or page == "Places" and _focus.begins_with("roof_light")
	for i in 4: truck.wheels[i].length = _rest() if was.is_empty() or mode != "edit" else clampf(was[i], 0.0, truck.travel)
	if mode != "edit": nums = VehicleNumbers.of(t)
func _rest() -> float: return truck.travel * 0.58
func _process(dt: float) -> void:
	if mode == "test": _test_step(); return
	if mode != "" and menu.page != "vehicles": leave(true); return      # something else took over the screen, like a friend's game that just started
	if mode == "" or truck == null: return
	_time += dt
	if _stale: _stale = false; if mode == "edit": apply()
	# the springs work while you set them up
	var move := mode == "edit" and (page == "Wheels" and (_focus in ["travel", "ride", "lift", ""] or _focus.begins_with("kit/arch"))); _raise = move_toward(_raise, 0.42 if move else 0.0, dt * 0.7); var k := 1.0 - exp(-dt * 6.0)
	for i in truck.wheels.size():
		var w := truck.wheels[i]; var want := _rest()
		if move: var a := sin(_time * 1.5 + (0.0 if i in [0, 3] else PI)); want = lerpf(_rest(), truck.travel if a > 0.0 else 0.03, absf(a))
		w.length = lerpf(w.length, want, k)
	if truck.wheels.size() == 4: truck.global_transform = Transform3D(Basis(Vector3.UP, VehicleYard.TURN), yard.top() + Vector3.UP * (truck.radius + _rest() - truck.wheels[0].hard.y + _raise))
	if _jacks == null or not is_instance_valid(_jacks): _jacks = VehicleYard.jacks(); add_child(_jacks)
	_jacks.visible = _raise > 0.02
	if _jacks.visible:
		for i in 4: var j: Node3D = _jacks.get_child(i); var under := truck.global_transform * Vector3(-0.42 if i % 2 == 0 else 0.42, -0.12, (-1.0 if i < 2 else 1.0) * maxf(truck.spec.base * 0.5 - truck.radius - 0.25, 0.3)); j.global_position = Vector3(under.x, yard.top().y, under.z); j.scale.y = maxf(under.y - yard.top().y, 0.05)
	var jx: float = main.axis(JOY_AXIS_RIGHT_X, 0.15) if main.using_pad else 0.0; var jy: float = main.axis(JOY_AXIS_RIGHT_Y, 0.15) if main.using_pad else 0.0
	if jx != 0.0 or jy != 0.0: yaw -= jx * dt * 2.4; pitch = clampf(pitch + jy * dt * 1.4, -0.12, 1.3); _spin = false
	if main.using_pad: dist = clampf(dist * (1.0 + dt * (main.axis(JOY_AXIS_TRIGGER_LEFT, 0.1) - main.axis(JOY_AXIS_TRIGGER_RIGHT, 0.1))), 3.2, 16.0)
	if _spin: yaw += dt * 0.28
	var wide: float = get_viewport().get_visible_rect().size.x; var size_ := clampf((nums.get("long", 4.6) + 1.2) / 5.8, 0.75, 1.8); var far := dist * size_; var c: Vector3 = yard.top() + Vector3.UP * (nums.get("top", 1.8) * 0.45 + _raise * 0.5)
	var from: Vector3 = c + Vector3(sin(yaw + VehicleYard.TURN) * cos(pitch), sin(pitch), cos(yaw + VehicleYard.TURN) * cos(pitch)) * far; from.y = maxf(from.y, VehicleYard.ground(main.world, from) + 0.25 if yard.solid else main.world.height(from.x, from.z) + 0.25); cam.global_position = from; cam.look_at(c)
	var left := 610.0 if mode == "edit" else 735.0 if mode == "list" else 675.0; var right := 370.0 if mode == "edit" else 10.0; var seen: float = get_viewport().get_visible_rect().size.y; cam.h_offset = -((left + wide - right) * 0.5 - wide * 0.5) / seen * 2.0 * far * tan(deg_to_rad(cam.fov * 0.5))
	main.world.tree_mat.set_shader_parameter("target", c)
	if _ball: _ball.visible = page == "Weight" and mode == "edit"
	_marks.global_transform = truck.global_transform; _hear(dt)

# ---------- marks: the middle of the weight, and the place that is being moved
static func mark_mat(c: Color) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = c; m.no_depth_test = true; m.disable_fog = true; m.render_priority = 10; return m
func _mark() -> void:
	if not is_instance_valid(_marks) or spec.is_empty(): return
	for c in _marks.get_children(): c.free()
	_ball = null
	if mode != "edit": return
	if page == "Weight":
		var at := Vector3(0, spec.weight_height, spec.weight_back); var g: float = nums.ground; var bad: bool = nums.tip < 40.0; var col := Color(1, 0.35, 0.2) if bad else Color(1, 0.72, 0.2); var m := mark_mat(col); var thin := mark_mat(Color(col, 1.0).darkened(0.25)); _ball = Node3D.new(); _marks.add_child(_ball)
		var s := SphereMesh.new(); s.radius = 0.085; s.height = 0.17; s.material = m; var i := MeshInstance3D.new(); i.mesh = s; i.position = at; _ball.add_child(i); var h: float = spec.track * 0.5
		TruckModel.rod(_ball, at, Vector3(0, g, at.z), 0.009, m)      # straight down, and out to the tires: the flatter that triangle, the steadier
		for sd in [-1.0, 1.0]: TruckModel.rod(_ball, at, Vector3(sd * h, g, at.z), 0.012, thin)
		TruckModel.rod(_ball, Vector3(-h, g, at.z), Vector3(h, g, at.z), 0.012, thin)
	elif page == "Places":
		var k := _focus.get_slice("/", 0); var spots := []
		if k == "hitch": spots = [spec.hitch[_focus.get_slice("/", 1)]] if spec.hitch.has(_focus.get_slice("/", 1)) else []
		elif k == "headlamp": spots = [spec.headlamp, spec.headlamp * Vector3(-1, 1, 1)]
		elif k in ["eye", "cable", "roof_light"]: spots = [spec[k]]
		elif k == "cargo" and spec.cargo.has(_focus.get_slice("/", 1)): var c: Dictionary = spec.cargo[_focus.get_slice("/", 1)]; _frame(c.at + Vector3.UP * 0.25, Vector3(c.size.x, 0.5, c.size.y), Color(0.4, 0.85, 1.0))
		for p in spots:
			var s := SphereMesh.new(); s.radius = 0.06; s.height = 0.12; s.material = mark_mat(Color(0.4, 0.85, 1.0)); var i := MeshInstance3D.new(); i.mesh = s; i.position = p; _marks.add_child(i)
			if k in ["eye", "headlamp", "roof_light"]: TruckModel.rod(_marks, p, p + Vector3(0, 0, -0.6), 0.008, s.material)
		truck.lights_on = k in ["headlamp", "roof_light"]
	elif page == "Model":
		if _focus.begins_with("piece/"):
			var b := pages.piece_box(_focus.trim_prefix("piece/")); if b.size.length() > 0.0: _frame(b.get_center() + Vector3.UP * float(d.drop), b.size + Vector3.ONE * 0.02, Color(0.4, 0.85, 1.0))
		elif _focus == "" or _focus.begins_with("fix") or _focus.begins_with("hull"): for h in spec.hull: _frame(h.at, h.size, Color(1, 0.72, 0.2))
	if page != "Places": truck.lights_on = false
func _frame(at: Vector3, size: Vector3, c: Color) -> void:
	var m := mark_mat(c); var h := size * 0.5
	for ax in 3:
		for a in [-1.0, 1.0]:
			for b in [-1.0, 1.0]: var p := Vector3.ZERO; p[(ax + 1) % 3] = a * h[(ax + 1) % 3]; p[(ax + 2) % 3] = b * h[(ax + 2) % 3]; var q := p; p[ax] = -h[ax]; q[ax] = h[ax]; TruckModel.rod(_marks, at + p, at + q, 0.007, m)

# ---------- listening to the engine
func listen(what: String) -> void: sound = "" if what == sound else what; _sound_time = 0.0
func _hear(dt: float) -> void:
	if _engine == null:
		if sound == "" or spec.is_empty(): return
	var kind := SoundBank.engine_named(spec.get("sound")) if not spec.is_empty() else ""
	if _engine == null or _engine.kind != kind and kind != "": 
		if _engine: _engine.hub.queue_free()
		_engine = EngineSound.new(kind).start(self)
	_sound_time += dt; var rpm := 800.0; var gas := 0.0
	match sound:
		"medium": rpm = 2100.0 + sin(_sound_time * 1.3) * 150.0; gas = 0.42
		"pull": rpm = lerpf(1300.0, 4400.0, clampf(fmod(_sound_time, 5.0) / 4.4, 0.0, 1.0)); gas = 1.0 if fmod(_sound_time, 5.0) < 4.5 else 0.1
	if _sound_time > 12.0: sound = ""
	_engine.run(dt, rpm, gas, sound != "")

# ---------- the test drive
func test() -> void:
	if mode != "edit": return
	if main.net.on or not _alone: say("The test drive works when you play alone. Leave the game with your friends first, then open the editor again."); return
	if main.net.haul.seat: say("Get off the trailer first."); return
	if _stale: _stale = false; apply()
	mode = "test"; listen(""); _put_draft(); menu.page = ""; menu.holder.queue_free(); menu.holder = null; get_tree().paused = false; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; truck.visible = false; _marks.visible = false; if _jacks: _jacks.visible = false
	_own_truck = main.truck
	test_truck = Truck.new(); test_truck.process_mode = Node.PROCESS_MODE_PAUSABLE; main.add_child(test_truck); test_truck.setup(main, DRAFT, {}, main.PAINTS[clampi(int(spec.paint), 0, main.PAINTS.size() - 1)], 0.0); test_truck.crashed.connect(func(s: float): main.snd.crash.volume_db = clampf(-19 + s * 2.6, -19, -3); main.snd.crash.play())
	main.truck = test_truck; main.state = "test"; main.cam.make_current(); go_to(0); main.hud.toast("Test drive", "Nothing here costs you anything. %s brings you back to the editor" % main.say("Esc", "Start"), 5.0)
func go_to(i: int) -> void:
	lane = posmod(i, VehicleYard.STARTS.size()); var s := yard.start(lane); test_truck.damage = 0.0; TruckModel.dent(test_truck.body_node, 0.0)
	test_truck.place(s[0] + Vector3.UP * (float(-nums.ground) + 0.12), s[1], s[2]); test_truck.throttle = 0.0; test_truck.brake = 0.0; test_truck.steer_in = 0.0; main.cam_yaw = 0.0; main.cam_pitch = 0.0; main.cam_pos = test_truck.global_position + Vector3(0, 3, 8); main.cam_look = test_truck.global_position
func test_key(k: Key) -> void:
	match k:
		KEY_ESCAPE, KEY_TAB:
			if k == KEY_TAB and main.using_pad: go_to(lane - 1)
			else: end_test()
		KEY_F5: end_test()
		KEY_R: go_to(lane); main.snd.click.play()
		KEY_LAUNCH0: go_to(lane + 1); main.snd.click.play()
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6: go_to(int(k) - int(KEY_1)); main.snd.click.play()
func _test_step() -> void:
	test_truck.fuel = 1.0; var p := test_truck.global_position
	if Vector2(p.x - VehicleYard.MID.x, p.z - VehicleYard.MID.z).length() > 90.0 or p.y < -10.0: go_to(0); main.hud.toast("Back at the field", "The test drive stays close to it")
	if test_truck.flooded or test_truck.dead(): go_to(lane)
func line() -> String:
	var t := "%s.   " % VehicleYard.STARTS[lane][0]; var over := test_truck.global_basis.y.y < 0.35
	return t + ("Rolled over. " if over else "") + ("Esc: editor   R: again   1 to 6: other places" if not main.using_pad else "Start: editor   D-pad down: again   left, right: other places")
func end_test() -> void:
	if mode != "test": return
	main.truck = _own_truck; test_truck.queue_free(); test_truck = null; _own_truck = null; main.state = _from; truck.visible = true; _marks.visible = true; cam.make_current(); main.hud._left = 0.0; show_edit()
