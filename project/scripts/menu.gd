class_name Menu
extends Control
## Title, pause, garage and map screens.
var main
var page := ""
var holder: Control
var map_rect: Control

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE
	var th := Theme.new(); th.default_font_size = 20
	for s in [["normal", Color(0.13, 0.16, 0.14, 0.94)], ["hover", Color(0.55, 0.33, 0.1)], ["pressed", Color(0.4, 0.24, 0.08)], ["focus", Color(0.55, 0.33, 0.1)], ["disabled", Color(0.1, 0.12, 0.11, 0.7)]]:
		var b := StyleBoxFlat.new(); b.bg_color = s[1]; b.set_corner_radius_all(5); b.set_content_margin_all(11); b.content_margin_left = 18; b.content_margin_right = 18; th.set_stylebox(s[0], "Button", b)
	th.set_color("font_color", "Button", Color(0.96, 0.93, 0.85)); th.set_color("font_disabled_color", "Button", Color(0.6, 0.6, 0.55)); th.set_color("font_color", "Label", Color(0.96, 0.93, 0.85))
	theme = th
	var a := InputEventJoypadButton.new(); a.button_index = JOY_BUTTON_A; a.device = -1; InputMap.action_add_event("ui_accept", a)      # Godot leaves this out
	pad_mode()
func is_open() -> bool: return page != ""
## On a controller the mouse pointer hides, and only the focused button lights up.
func pad_mode() -> void:
	theme.set_stylebox("hover", "Button", theme.get_stylebox("normal" if main.using_pad else "focus", "Button"))
	if is_open(): Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if main.using_pad else Input.MOUSE_MODE_VISIBLE
	if main.using_pad and holder and get_viewport().gui_get_focus_owner() == null and _buttons().size() > 0: _buttons()[-1].grab_focus()
func pad_button(b: JoyButton) -> void:
	if page == "vehicles" and b != JOY_BUTTON_B: main.vehedit.pad(b); return      # vehicle editor
	if b == JOY_BUTTON_B or b == JOY_BUTTON_START or (b == JOY_BUTTON_BACK and page == "map"): back()
	elif page == "map" and b == JOY_BUTTON_A: map_rect.mark(map_rect.aim)
	elif page == "map" and b == JOY_BUTTON_X: map_rect.clear()
func _buttons() -> Array: return holder.find_children("*", "Button", true, false)
## Buying something redraws the page: stay on the same button.
func _refocus(i: int) -> void:
	if i >= 0 and i < _buttons().size(): _buttons()[i].grab_focus()
func _open(p: String) -> int:
	var was := _buttons().find(get_viewport().gui_get_focus_owner()) if p == page and holder else -1
	page = p
	if holder: holder.queue_free()
	holder = Control.new(); holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT); add_child(holder); get_tree().paused = p != "title" and not main.net.on; pad_mode()
	Input.stop_joy_vibration(main.pad)
	return was
func back() -> void:
	if page == "title": return
	if PacksPage.back(self): return      # map packs
	if page == "credits": show_sound(); return
	if page == "triggers": show_help(); return
	if page == "vehicles": main.vehedit.back(); return      # vehicle editor
	if page == "own_trucks": show_garage(); return
	if page in ["help", "sound"] and main.state == "title": show_title(); return
	if page in ["help", "log", "sound"]: show_pause(); return
	if page == "trailers": show_garage(); return
	if page == "saves" or page == "together" or page == "big":
		if page == "together": _keep_fields()
		if main.state == "title": show_title()
		else: show_pause()
		return
	page = ""; holder.queue_free(); holder = null; get_tree().paused = false; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
func _shade(a: float) -> void:
	var c := ColorRect.new(); c.color = Color(0.03, 0.045, 0.04, a); c.set_anchors_and_offsets_preset(PRESET_FULL_RECT); holder.add_child(c)
func _label(p: Node, s: String, sz := 20, c := Color(0.96, 0.93, 0.85)) -> Label:
	var l := Label.new(); l.text = s; l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", c); p.add_child(l); return l
func _btn(p: Node, s: String, f: Callable, on := true) -> Button:
	var b := Button.new(); b.text = s; b.disabled = not on; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.pressed.connect(func(): main.snd.click.play(); f.call()); p.add_child(b); return b
func _col(x: float, y: float, w: float) -> VBoxContainer:
	var v := VBoxContainer.new(); v.position = Vector2(x, y); v.custom_minimum_size.x = w; v.add_theme_constant_override("separation", 9); holder.add_child(v); return v

func show_title() -> void:
	_open("title"); main.state = "title"
	var g := TextureRect.new(); var gt := GradientTexture2D.new(); var gr := Gradient.new(); gr.set_color(0, Color(0.03, 0.05, 0.04, 0.88)); gr.set_color(1, Color(0.03, 0.05, 0.04, 0)); gt.gradient = gr; g.texture = gt; g.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE); g.custom_minimum_size.x = 780; g.stretch_mode = TextureRect.STRETCH_SCALE; holder.add_child(g)
	var v := _col(90, 70, 360); v.add_theme_constant_override("separation", 4); var top := HBoxContainer.new(); top.add_theme_constant_override("separation", 22); v.add_child(top); _label(top, "HOLLOW RIDGE", 82, Color(1, 0.86, 0.6)); _label(top, "4x4", 58, Color(1, 0.6, 0.22)); v.custom_minimum_size.x = 420; _label(v, "Find your own way up.", 22)
	var s := Control.new(); s.custom_minimum_size.y = 24; v.add_child(s)
	var used: bool = main.used(main.slot)
	if main.world.bare: _btn(v, "Big map: draw trails", main.roads.open)
	var b := _btn(v, "Drive around the big map", _go) if main.world.bare else _btn(v, "Keep driving   (Save %d)" % main.slot if used else "Start driving", func(): _go() if used else _play_slot(main.slot)); b.grab_focus()
	if main.world.bare: v.get_child(b.get_index() - 1).grab_focus()
	if not main.world.bare: _btn(v, "Play together", show_together); _btn(v, "Saves and new game", show_saves)
	if main.updater and main.updater.state != "":
		var u: Updater = main.updater; var ub := _btn(v, "Get version %s" % u.version, func(): u.start(); show_title(), u.state in ["found", "failed"])
		if u.state == "loading":
			var tick := Timer.new(); tick.wait_time = 0.2; tick.autostart = true; ub.add_child(tick); tick.timeout.connect(func(): ub.text = "Getting version %s   %d%%" % [u.version, roundi(u.progress() * 100)])
		if u.note != "": _label(v, u.note, 18, Color(1, 0.75, 0.5))
	_btn(v, "Controls", show_help); _btn(v, "Sound", show_sound)
	if not main.world.bare: _btn(v, "Map editor", show_maps); _btn(v, "Report a problem", report); _btn(v, "Vehicle editor", func(): main.vehedit.enter())
	if main.world.bare: _btn(v, "Back to the normal map", main.change_map.bind(""))
	elif BigWorld.exists(BigWorld.MAP): _btn(v, "Big map", show_big)
	_btn(v, "Quit", func(): get_tree().quit())
	var ver := _label(holder, "Version " + main.net.version(), 16, Color(1, 1, 1, 0.55)); ver.set_anchors_and_offsets_preset(PRESET_BOTTOM_LEFT); ver.position += Vector2(24, -34)
func _go() -> void:
	page = ""; holder.queue_free(); holder = null; main.play()
	if main.world.bare: main.hud.toast("The big map", "Tab: draw roads    F8: fly    %s: map" % main.say("M", "Back"), 7.0)
	elif main.save.trails.is_empty(): main.hud.toast("Welcome to Hollow Ridge", "Go anywhere. The map (%s) shows what is going on and what it pays" % main.say("M", "Back"), 7.0)
func _play_slot(n: int) -> void:
	main.open_slot(n); _go()
## Five saves. A new game only ever goes in an empty one.
func show_saves() -> void:
	_open("saves"); _shade(0.82); var v := _col(120, 80, 900); _label(v, "Saves", 44, Color(1, 0.86, 0.6)); _label(v, "Pick a save to drive it, or an empty one to start a new game.", 20)
	var first: Button = null
	for n in range(1, main.SLOTS + 1):
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 9); v.add_child(row)
		var now: bool = main.state == "play" and n == main.slot; var b: Button
		if main.used(n):
			var s: Dictionary = main.peek(n); var day := Time.get_datetime_dict_from_unix_time(FileAccess.get_modified_time(main.path(n)) + int(Time.get_time_zone_from_system().bias) * 60)
			var when: String = "Driving now" if now else "Last played %s %d" % [["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"][day.month - 1], day.day]
			b = _btn(row, "Save %d   %s\n%s   $%d   Trails %d of %d   Places %d of %d" % [n, when, Truck.TRUCKS[Truck.known(s.truck)].name, int(s.money), s.trails.size(), main.world.data.trails.size(), s.found.size(), main.world.data.landmarks.size()], back if now else _play_slot.bind(n))
			if not now: _delete_btn(row, n)
		else: b = _btn(row, "Save %d   Empty\nStart a new game here" % n, _play_slot.bind(n))
		b.custom_minimum_size.x = 640; b.add_theme_font_size_override("font_size", 18)
		if first == null or n == main.slot: first = b
	_btn(v, "Back", back); first.grab_focus()
## Takes two presses. Moving off the button calls it off.
func _delete_btn(p: Node, n: int) -> void:
	var b := Button.new(); b.text = "Delete"; b.custom_minimum_size.x = 250; p.add_child(b)
	b.focus_exited.connect(func(): b.text = "Delete")
	b.pressed.connect(func():
		main.snd.click.play()
		if b.text == "Delete": b.text = "Press again to delete"
		else: main.delete_slot(n); show_saves())
func show_help() -> void:
	var was := _open("help"); _shade(0.82); var v := _col(120, 80, 800); _label(v, "Controls", 44, Color(1, 0.86, 0.6))
	var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 44); g.add_theme_constant_override("v_separation", 7); v.add_child(g)
	for r in [["", "Keyboard", "Controller"], ["Gas / brake and reverse", "W / S", "Right / left trigger"], ["Steer", "A / D", "Left stick"], ["Gentle pedal", "Hold Shift", "Half trigger"], ["Handbrake", "Space", "A"], ["2H / 4H / 4L", "T", "Right bumper"], ["Lockers", "L", "Left bumper"], ["Manual gearbox: up / down", "Q / Z", "Tap right / left bumper"], ["Winch: hook, then hold", "F  (X lets go)", "X  (B lets go)"], ["Load, unload, start a trail", "E", "B"], ["Garage, at camp", "Tab", "D-pad left"], ["Map", "M", "Back"], ["Repair, hold", "V", "Right stick click"], ["Pour fuel, hold", "B", "Left stick click"], ["Lights", "H", "D-pad up"], ["Flip over / get towed", "R", "D-pad down"], ["Camera", "C, mouse to look", "Y, right stick"], ["Full screen", "F11", ""], ["Pause", "Esc", "Start"]]:
		for i in 3: _label(g, r[i], 19, Color(1, 0.7, 0.35) if r[0] == "" else Color(0.96, 0.93, 0.85))
	_trailer_help()
	_label(v, "Climbing tip: use 4L and feather the gas. Spinning wheels grip less.", 19, Color(0.75, 0.85, 0.65)); v = _col(980, 150, 460); _label(v, "Options", 30, Color(1, 0.7, 0.35)); var o := GridContainer.new(); o.columns = 2; o.add_theme_constant_override("h_separation", 10); o.add_theme_constant_override("v_separation", 8); v.add_child(o); _btn(o, "Fuel: %s" % (("on" if main.upkeep.fuel_on() else "off") + ("  (host)" if main.net.on and not main.net.hosting else "")), _flip_fuel, not main.net.on or main.net.hosting); _btn(o, "Gearbox: %s" % ("manual" if main.settings.get("manual") == true else "automatic"), _flip_gears); _btn(o, "Radio calls: %s" % ["off", "on, without the beep", "on"][int(main.settings.radio)], _flip_radio); _btn(o, "Trail guide: %s" % ("on" if main.signs.guide.on() else "off"), _flip_guide); _btn(o, "Trigger feel", show_triggers); _btn(o, "Controller rumble: %s" % ("on" if main.settings.rumble else "off"), _flip_rumble); _btn(v, "Back", back).grab_focus(); _refocus(was)
## One slider for each kind of sound. Up and down picks one, left and right moves it.
func show_sound() -> void:
	_open("sound"); _shade(0.6); var v := _col(120, 110, 760); _label(v, "Sound", 44, Color(1, 0.86, 0.6)); _label(v, "The changes are heard right away.", 19, Color(0.75, 0.85, 0.65)); var first: HSlider
	for k in Volume.KINDS:
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 24); v.add_child(row); var l := _label(row, k, 22); l.custom_minimum_size = Vector2(230, 38); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var s := HSlider.new(); s.min_value = 0; s.max_value = 100; s.step = 5; s.value = Volume.of(main.settings, k) * 100.0; s.custom_minimum_size = Vector2(380, 38); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; s.focus_mode = Control.FOCUS_ALL; row.add_child(s)
		var n := _label(row, "%d%%" % s.value, 22); n.custom_minimum_size.x = 80; n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; s.set_meta("kind", k)
		s.value_changed.connect(func(x): n.text = "%d%%" % x; Volume.put(main.settings, k, x / 100.0))
		s.focus_entered.connect(func(): l.add_theme_color_override("font_color", Color(1, 0.6, 0.22))); s.focus_exited.connect(func(): l.add_theme_color_override("font_color", Color(0.96, 0.93, 0.85)))
		if first == null: first = s
	var low := HBoxContainer.new(); low.add_theme_constant_override("separation", 14); v.add_child(low); _btn(low, "Back", back); _btn(low, "Reset all", func(): main.settings.sound = {}; Volume.apply(main.settings); show_sound()); _btn(low, "Credits", show_credits); first.grab_focus()
	holder.tree_exiting.connect(main.keep_settings)
## How the triggers give gas, with a live picture. Left and right moves the slider that is lit.
func show_triggers() -> void:
	_open("triggers"); _shade(0.82); var v := _col(120, 60, 800); _label(v, "Trigger feel", 44, Color(1, 0.86, 0.6)); _label(v, "For the gas and the brake on a controller. Changes work right away.", 19, Color(0.75, 0.85, 0.65)); var first: Button
	var ready := HBoxContainer.new(); ready.add_theme_constant_override("separation", 14); v.add_child(ready)
	for k in Pedals.READY:
		var b := _btn(ready, k, func(): main.settings.pedals = Pedals.READY[k].duplicate(); show_triggers()); if first == null: first = b
	for k in Pedals.KNOBS:
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 24); v.add_child(row); var l := _label(row, k[1], 22); l.custom_minimum_size = Vector2(230, 34); l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var s := HSlider.new(); s.min_value = k[3]; s.max_value = k[4]; s.step = 0.05; s.value = Pedals.of(main.settings, k[0]); s.custom_minimum_size = Vector2(380, 34); s.size_flags_vertical = Control.SIZE_SHRINK_CENTER; s.focus_mode = Control.FOCUS_ALL; row.add_child(s)
		var n := _label(row, Pedals.words(k[0], s.value), 22); n.custom_minimum_size.x = 90; n.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; _label(v, k[2], 17, Color(0.75, 0.85, 0.65))
		s.value_changed.connect(func(x): n.text = Pedals.words(k[0], x); Pedals.put(main.settings, k[0], x))
		s.focus_entered.connect(func(): l.add_theme_color_override("font_color", Color(1, 0.6, 0.22))); s.focus_exited.connect(func(): l.add_theme_color_override("font_color", Color(0.96, 0.93, 0.85)))
	_btn(v, "Back", back); var dial := Pedals.Dial.new(); dial.main = main; _col(1010, 150, 540).add_child(dial); first.grab_focus(); holder.tree_exiting.connect(main.keep_settings)
## Who made the sounds. The engine-sim notice in it must stay with the game.
func show_credits() -> void:
	_open("credits"); _shade(0.85); var v := _col(120, 60, 1100); _label(v, "Sound credits", 40, Color(1, 0.86, 0.6)); var box := ScrollContainer.new(); box.custom_minimum_size = Vector2(1100, 640); box.follow_focus = true; box.focus_mode = Control.FOCUS_NONE; v.add_child(box)
	var l := _label(box, FileAccess.get_file_as_string("res://sfx/CREDITS.md").replace("# ", "").replace("#", ""), 17); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 1070; _btn(v, "Back", back).grab_focus()
## Opens a page on GitHub with the facts filled in. The player writes the rest and sends it. Nothing about the computer or its owner goes along.
func report() -> void: OS.shell_open(report_link())
func report_link() -> String:
	var p: Vector3 = main.truck.global_position; var g: int = main.signs.guide.cur; var on: String = main.signs.trails[g].name if g >= 0 and main.state != "title" else "no trail"
	var facts := "What went wrong?\n\n\nWhat were you doing just before?\n\n\n---\nVersion %s\nTruck: %s, damage %d%%\nPlace: %d, %d on %s\nTogether: %s\nMap packs: %d" % [ProjectSettings.get_setting("application/config/version"), main.truck.spec.name if not main.truck.spec.has("own") else "own build", roundi(main.truck.damage * 100), roundi(p.x), roundi(p.z), on, "yes, %d players" % main.net.players.size() if main.net.on else "no", main.world.data.get("packs", []).size()]
	return "https://github.com/azguart1/Hollow-ridge-4x4/issues/new?title=%s&body=%s" % ["Problem: ".uri_encode(), facts.uri_encode()]
func _flip_fuel() -> void: main.settings.fuel = not main.settings.fuel; main.keep_settings(); main.net.set_hour(main.hour); show_help()
func _flip_gears() -> void: main.settings.manual = not main.settings.get("manual") == true; main.keep_settings(); show_help()
func _flip_radio() -> void: main.settings.radio = (int(main.settings.radio) + 2) % 3; main.keep_settings(); show_help()
func _flip_guide() -> void: main.settings.guide = not main.signs.guide.on(); main.keep_settings(); show_help()
func _trailer_help() -> void:
	var v := _col(980, 452, 560); _label(v, "Trailer and second truck", 24, Color(1, 0.86, 0.6)); var g := GridContainer.new(); g.columns = 3; g.add_theme_constant_override("h_separation", 26); g.add_theme_constant_override("v_separation", 7); v.add_child(g)
	for r in [["", "Keyboard", "Controller"], ["Hitch", "G", "D-pad right"], ["Unhitch", "G", "Hold D-pad right"], ["Ramps", "J", "D-pad right"], ["Straps", "K", "D-pad right"], ["Switch trucks", "N", "Hold D-pad right"]]:
		for i in 3: _label(g, r[i], 19, Color(1, 0.7, 0.35) if r[0] == "" else Color(0.96, 0.93, 0.85))
	_label(v, "Load up: lower the ramps, drive on slowly in 4L,\nstop with all four wheels on the deck, strap down.\nBring a second truck: in the garage, leave this one\noutside and pick another. Then switch between them.", 18, Color(0.75, 0.85, 0.65))
func _flip_rumble() -> void:
	main.settings.rumble = not main.settings.rumble; main.keep_settings(); show_help()
	if main.settings.rumble and main.using_pad: Input.start_joy_vibration(main.pad, 0.4, 0.4, 0.3)
func show_pause() -> void:
	_open("pause"); _shade(0.6); main.store(); var v := _col(120, 36, 380); v.add_theme_constant_override("separation", 4); _label(v, "Paused", 48, Color(1, 0.86, 0.6)); _btn(v, "Keep driving", back).grab_focus()
	if main.trail >= 0 and not main.net.held(): _btn(v, "Back to the last checkpoint", func(): main.use_checkpoint(); back())
	if main.trail >= 0 or main.net.in_run(): _btn(v, "Leave this trail", func(): main.quit_trail(); back())
	_btn(v, "Tow me back to camp", func(): main.jobs.towed(); main.quit_trail(); main.to_camp(); back())
	if main.world.bare: _btn(v, "Draw trails", main.roads.open)
	else: _btn(v, "Players" if main.net.on else "Play together", show_together); _btn(v, "Logbook", show_log)
	if not main.net.on and not main.world.bare: _btn(v, "Change save", show_saves)
	_btn(v, "Controls", show_help); _btn(v, "Sound", show_sound)
	if not main.world.bare: _btn(v, "Map editor", show_maps); _btn(v, "Report a problem", report); _btn(v, "Vehicle editor", func(): main.vehedit.enter())
	if DevTools.ON: _btn(v, "Dev tools", show_dev)
	if main.world.bare: _btn(v, "Back to the normal map", main.change_map.bind(""))
	_btn(v, "Save and quit", func(): main.store(); main.net.leave(); get_tree().quit())
	var r := _col(620, 160, 600); _label(r, "Trails", 30, Color(1, 0.7, 0.35))
	for t in main.world.data.trails:
		var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 12); r.add_child(row); row.add_child(main.signs.icon(main.signs.find(t.name), 32.0)); var d: Dictionary = main.save.trails.get(t.name, {}); _label(row, "%s  %s   %s" % ["★".repeat(int(t.stars)), t.name, "not done yet" if d.is_empty() else ["", "Bronze", "Silver", "Gold"][int(d.medal)] + (", best %d:%02d" % [int(d.time) / 60, int(d.time) % 60] if float(d.time) < 1e8 else "") + ("" if Pay.both_done(main.save, t.name) else ", one way")], 20)
	_label(r, "\nPlaces found: %d of %d\nSupply crates: %d of %d" % [main.save.found.size(), main.world.data.landmarks.size(), main.save.crates.size(), main.world.data.crates.size()], 20)
var log_page := 0
func show_dev() -> void: DevTools.show(self)
## The big map: 6 km across, being built. Roads are in, trails are drawn by hand.
func show_big() -> void:
	_open("big"); _shade(0.6); var v := _col(120, 110, 620); _label(v, "Big map", 48, Color(1, 0.86, 0.6)); _label(v, "Six kilometers across. The roads are in, the trails are yours to draw.", 20)
	_btn(v, "Draw trails", main.change_map.bind(BigWorld.MAP, true)).grab_focus(); _btn(v, "Just drive around", main.change_map.bind(BigWorld.MAP)); _btn(v, "Back", back)
func show_maps() -> void: PacksPage.show(self)      # editor/packs_page.gd
func show_log() -> void: Logbook.show(self)
func _about(s: String) -> String:
	return s.replace("Press L", "Press " + main.say("L", "Left bumper")).replace("Hold F", "Hold " + main.say("F", "X")).replace("Press H", "Press " + main.say("H", "D-pad up"))
var _shop_said := ""
func show_garage() -> void:
	var was := _open("garage"); _shade(0.74); var id: String = main.save.truck; var money := int(main.save.money)
	var v := _col(50, 40, 470); _label(v, "Garage", 44, Color(1, 0.86, 0.6)); _label(v, "$%d" % money, 28, Color(0.75, 0.9, 0.6)); _label(v, "Upgrades for the " + Truck.TRUCKS[id].name, 23, Color(1, 0.7, 0.35))
	_label(v, _shop_said if _shop_said != "" else "Minus takes a part off, free. Putting it back is free too.", 15, Color(1, 0.75, 0.4) if _shop_said != "" else Color(0.75, 0.85, 0.65)); _shop_said = ""
	for k in Truck.UPGRADES:
		var u: Dictionary = Truck.UPGRADES[k]; var lv := Shop.on(main.save, id, k); var q := Shop.next(main.save, id, k); var row := HBoxContainer.new(); row.add_theme_constant_override("separation", 6); v.add_child(row)
		var pips := "" if u.costs.size() == 1 else "   %d/%d" % [lv, u.costs.size()]; var state: String = {"full": "Installed", "locked": "Needs %s" % str(q.get("need", "")).to_lower(), "free": "Yours, put it on", "buy": "$%d" % q.cost}[q.state]
		var b := _btn(row, "%s%s   %s\n%s" % [u.name, pips, state, _about(u.about)], func(): Shop.up(main.save, id, k); main.respawn_truck(true); main.store(); show_garage(), q.state in ["free", "buy"] and money >= q.cost); b.add_theme_font_size_override("font_size", 16); b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var less := _btn(row, "−", func(): _shop_said = Shop.down(main.save, id, k); main.respawn_truck(true); main.store(); show_garage(), lv > Shop.comes(id, k)); less.custom_minimum_size.x = 52; less.alignment = HORIZONTAL_ALIGNMENT_CENTER
	var r := _col(545, 40, 520); _label(r, "Trucks", 30, Color(1, 0.7, 0.35))
	for k in VehicleFiles.game:      # players' trucks have a page of their own
		if Secrets.hidden(main.save, k): continue
		var t: Dictionary = Truck.TRUCKS[k]; var own: bool = main.save.owned.has(k)
		_btn(r, "%s   %s\n%s" % [t.name, "Driving now" if k == id else "Parked outside" if main.net.haul.parked and main.net.haul.parked.id == k else "Owned" if own else ("Free" if t.price == 0 else "$%d" % t.price), t.about], func():
			if not own: main.save.money -= t.price; main.save.owned.append(k)
			main.net.haul.pick(k); main.save.truck = k; main.respawn_truck(true); main.store(); show_garage(), k != id and (own or money >= t.price)).add_theme_font_size_override("font_size", 16)
	VehicleGarage.row(self, r); _haul_row(r)
	r = _col(1160, 40, 410); _label(r, "Paint", 30, Color(1, 0.7, 0.35)); var hb := HBoxContainer.new(); r.add_child(hb)
	for i in main.PAINTS.size():
		if i >= main.PAINTS.size() - JobLibrary.paints().size() + Logbook.paints_for(main.save, id): continue      # still to be earned with this truck
		var b := Button.new(); b.custom_minimum_size = Vector2(minf(47, 372.0 / (8 + Logbook.paints_for(main.save, id))), 46); var sb := StyleBoxFlat.new(); sb.bg_color = main.PAINTS[i]; sb.set_corner_radius_all(5); sb.set_border_width_all(2); sb.border_color = Color(0.9, 0.85, 0.7, 0.5)
		for s in ["normal", "hover", "pressed", "focus"]: b.add_theme_stylebox_override(s, sb)
		var ring: StyleBoxFlat = sb.duplicate(); ring.set_border_width_all(5); ring.border_color = Color(1, 0.6, 0.22); b.add_theme_stylebox_override("focus", ring)
		b.pressed.connect(func(): main.save.paint[id] = i; main.respawn_truck(true); main.store(); show_garage()); hb.add_child(b)
	var hurt := int(main.truck.damage * 100); var fix := hurt * 4
	_btn(r, "Repair truck   %s" % ("Good as new" if hurt == 0 else "$%d" % mini(fix, money)), func(): main.save.money -= mini(fix, money); main.truck.damage = 0.0; main.respawn_truck(true); main.store(); show_garage(), hurt > 0)
	var tank := mini(ceili((1.0 - main.truck.fuel) * Upkeep.FULL_TANK_COST), money)
	if main.upkeep.fuel_on(): _btn(r, "Fill the tank   %s" % ("Full" if main.truck.fuel > 0.98 else "$%d" % tank), func(): main.save.money -= tank; main.truck.fuel = 1.0; main.store(); show_garage(), main.truck.fuel <= 0.98)
	var packs := r
	for p in [["kits", "Repair kit", Upkeep.KIT_COST], ["cans", "Jerry can", Upkeep.CAN_COST]]:
		if p[0] == "cans" and not main.upkeep.fuel_on(): continue
		var have := int(main.save[p[0]]); _btn(packs, "%s   %d of %d   $%d" % [p[1], have, Upkeep.MOST, p[2]], func(): main.save.money -= p[2]; main.save[p[0]] = have + 1; main.store(); show_garage(), have < Upkeep.MOST and money >= p[2])
	if not main.net.on or main.net.hosting: _btn(r, "Rest until morning", func(): main.net.set_hour(7.5); main.store(); back())
	_btn(r, "Back to driving", back).grab_focus(); _refocus(was)
## The trailer and the second truck, under the list of trucks.
func _haul_row(p: Node) -> void:
	var haul: Haul = main.net.haul; var a: Button; var b: Button
	a = _btn(p, "Trailers   %s\n%s" % ["%d of %d" % [haul.owned().size(), Trailer.TRAILERS.size()], "%s is outside" % haul.mine.spec.name if haul.mine else "One for every kind of job"], show_trailers)
	if haul.parked: b = _btn(p, "Put the %s away\nIt is parked outside" % haul.parked.spec.name, func(): haul.put_away(); main.store(); show_garage())
	else: b = _btn(p, "Leave this truck outside: %s\nThen pick another truck to drive" % ("yes" if haul.leave_it else "no"), func(): haul.leave_it = not haul.leave_it; show_garage())
	for x in [a, b]: x.add_theme_font_size_override("font_size", 16)
## All the trailers: buy one, or choose which one stands outside.
func show_trailers() -> void:
	var was := _open("trailers"); _shade(0.82); var haul: Haul = main.net.haul; var money := int(main.save.money); var v := _col(90, 50, 640); _label(v, "Trailers", 44, Color(1, 0.86, 0.6)); _label(v, "$%d" % money, 28, Color(0.75, 0.9, 0.6))
	if not haul.may_change(): _label(v, "Unload yours first, then you can bring out another", 18, Color(1, 0.7, 0.35))
	for id in Trailer.TRAILERS:
		var t: Dictionary = Trailer.TRAILERS[id]; var own: bool = id in haul.owned(); var out: bool = haul.mine != null and haul.mine.id == id
		_btn(v, "%s   %s\n%s" % [t.name, "Outside now. Press to put it back at camp" if out else "Yours. Press to bring it out" if own else ("Free" if t.price == 0 else "$%d" % t.price), t.about], func():
			if own: haul.bring_out(id)
			else: haul.buy(id)
			main.store(); show_trailers(), haul.may_change() and (own or money >= t.price)).add_theme_font_size_override("font_size", 18)
	_btn(v, "Back", show_garage).grab_focus(); _refocus(was)
	var r := _col(800, 118, 640); _label(r, "How they work", 26, Color(1, 0.7, 0.35))
	for l in ["What you buy stays yours. One stands outside at a time.", "With a trailer that can take it, a load goes there instead of in your truck.", "Timber, pipes and saw logs pay 25% more on the log trailer. The boiler, the generator and the mill engine do on the lowboy.", "On soft springs, eggs and glass survive a lot more.", "The Tiller: stop next to it and press %s to sit down. By itself it is a little crawler with four wheel steering. Behind a friend's truck you steer the tail and help push." % main.say("E", "B"), "Nobody on The Tiller? It follows in your tracks by itself, and pushes in 4L.", "Park next to the service trailer and hold %s to repair or %s to fill up, for everybody. It restocks at camp." % [main.say("V", "the right stick"), main.say("B", "the left stick")]]:
		var x := _label(r, l, 20); x.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; x.custom_minimum_size.x = 640
## Hosting, joining and the list of players.
var name_box: LineEdit
var address_box: LineEdit
func _field(p: Node, title: String, value: String, hint: String, most: int) -> LineEdit:
	_label(p, title, 20, Color(1, 0.7, 0.35)); var e := LineEdit.new(); e.text = value; e.placeholder_text = hint; e.max_length = most; e.custom_minimum_size = Vector2(0, 46); p.add_child(e); return e
func _keep_fields() -> void:
	if is_instance_valid(name_box):
		var nm := name_box.text.strip_edges(); main.settings.name = nm if nm != "" else "Driver"; main.settings.address = address_box.text.strip_edges(); main.keep_settings()
func show_together() -> void:
	var was := _open("together"); _shade(0.82); var net: Net = main.net; var v := _col(120, 80, 640); _label(v, "Play together", 44, Color(1, 0.86, 0.6))
	if net.on:
		name_box = null
		_label(v, "%d of %d players" % [net.players.size(), Net.MAX], 22, Color(1, 0.7, 0.35))
		for id in net.players: _label(v, "%s%s   %s" % [net.players[id].name, "  (host)" if id == 1 else "", Truck.TRUCKS[net.players[id].truck].name], 22, net.color(id))
		_btn(v, "Keep driving", _go).grab_focus(); _btn(v, "Stop hosting" if net.hosting else "Leave this game", func(): net.leave(); show_together())
		if net.hosting:
			var r := _col(840, 150, 640); _label(r, "How friends join", 30, Color(1, 0.7, 0.35)); _label(r, "Same house: they type  %s" % _home_address(), 20)
			if net.deaf != "": var bad := _label(r, net.deaf, 22, Color(1, 0.5, 0.4)); bad.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; bad.custom_minimum_size.x = 620
			_label(r, "Over the internet: start playit, with a UDP tunnel\nto local port %d, and send them the playit address." % Net.PORT, 20)
			_label(r, "Who knocked", 24, Color(1, 0.7, 0.35))
			for l in net.report.knocks(): _wrap(r, l, 20)
			_copy_btn(r)
	else:
		name_box = _field(v, "Your name", main.settings.name, "Driver", 16); _label(v, "", 8)
		var h := _btn(v, "Host a game", _host); _label(v, "", 8)
		address_box = _field(v, "Your friend's address", main.settings.address, "name.ply.gg:12345", 80)
		_btn(v, "Paste address", func(): address_box.text = DisplayServer.clipboard_get().strip_edges().left(80))
		_btn(v, "Join", func(): _keep_fields(); net.join(main.settings.address); show_together(), net.joining <= 0.0)
		_btn(v, "Back", back); h.grab_focus()
		if net.note != "":
			var r := _col(840, 150, 640); _wrap(r, net.note, 22, Color(1, 0.75, 0.5))
			if net.joining <= 0.0 and net.report.ending != "" and not net.report.hosting:
				_label(r, "What happened", 24, Color(1, 0.7, 0.35))
				for l in net.report.notes.slice(-9, -1): _wrap(r, l.strip_edges(), 17)
				_copy_btn(r)
	_refocus(was)
func _wrap(p: Node, s: String, sz := 20, c := Color(0.96, 0.93, 0.85)) -> void: var l := _label(p, s, sz, c); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size.x = 640
## Everything that happened, for a friend to read.
func _copy_btn(p: Node) -> void:
	var b := _btn(p, "Copy report", func(): DisplayServer.clipboard_set(main.net.report.text())); b.pressed.connect(func(): b.text = "Copied. Paste it in a message")
func _host() -> void:
	_keep_fields()
	if main.net.host(): joined()
	else: show_together()
func _home_address() -> String:
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10."): return a
	return "this PC's local address"
func net_changed() -> void:
	if page == "together":
		if not main.net.on: _keep_fields()
		show_together()
	elif page == "title" and main.state == "title": show_title()
	elif is_open() and page != "title": get_tree().paused = not main.net.on
## We are in: straight to driving.
func joined() -> void:
	name_box = null
	if is_open(): _go()
func show_map() -> void:
	_open("map"); _shade(0.86); map_rect = MapView.new(); map_rect.main = main; map_rect.set_anchors_and_offsets_preset(PRESET_FULL_RECT); holder.add_child(map_rect)
