class_name PausePage
## The pause menu: few buttons in three groups, the rest one step away in Settings and Tools. One line at the bottom says what the lit button does, and a card on the right how things stand.
const TITLE := Color(1, 0.86, 0.6)
const AMB := Color(1, 0.7, 0.35)
const SOFT := Color(0.75, 0.85, 0.65)
const WIDE := 400.0

## The strip on the left with its title. Gives back where the buttons go, the line for what they do, and which button was lit if the page was open already.
static func _strip(m: Menu, page: String, title: String, under: String) -> Array:
	var was := m._open(page); m._shade(0.3)
	var s := ColorRect.new(); s.color = Color(0.045, 0.06, 0.05, 0.93); s.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE); s.offset_right = 520; m.holder.add_child(s)
	var e := ColorRect.new(); e.color = Color(0.93, 0.55, 0.16); e.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE); e.offset_left = 520; e.offset_right = 523; m.holder.add_child(e)
	var v := m._col(60, 56, WIDE); v.add_theme_constant_override("separation", 7); m._label(v, title, 50, TITLE); m._label(v, under, 18, SOFT); _gap(v, 12)
	var say := m._label(m.holder, "", 18, SOFT); say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; say.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); say.offset_left = 62; say.offset_right = 62 + WIDE; say.offset_top = -92; say.offset_bottom = -24; say.name = "Says"; return [v, say, was]
static func _gap(v: Node, high: float) -> void: var g := Control.new(); g.custom_minimum_size.y = high; v.add_child(g)
static func _add(m: Menu, to: Array, text: String, what: String, f: Callable) -> Button:
	var b := m._btn(to[0], text, f); b.focus_entered.connect(func(): to[1].text = what); b.mouse_entered.connect(func(): to[1].text = what); return b

static func show(m: Menu) -> void:
	var main: Node = m.main; main.store(); var bare: bool = main.world.bare; var on: bool = main.net.on
	var a := _strip(m, "pause", "Paused", "The big map" if bare else "The proving ground" if main.world.flat and not on else ("Playing together: %d" % main.net.players.size() if on else "Save %d" % main.slot) + ("   The big map" if main.world.big else "")); var v: Node = a[0]
	var first := _add(m, a, "Keep driving", "Back to the wheel.", m.back)
	if main.trail >= 0 and not main.net.held(): _add(m, a, "Back to the last checkpoint", "Puts the truck at the last checkpoint. It counts as help, so the medal gets smaller.", func(): main.use_checkpoint(); m.back())
	if main.trail >= 0 or main.net.in_run(): _add(m, a, "Leave this trail", "Stops this trail run. You stay where you are.", func(): main.quit_trail(); m.back())
	if main.pen and not bare and main.pen.on(): _add(m, a, "Finish the trail", "Keeps the trail you are drawing by driving.", func(): m.back(); main.pen.finish())
	_add(m, a, "Tow me back to camp", "Takes you and the truck to camp.", func(): main.jobs.towed(); main.quit_trail(); main.to_camp(); m.back())
	_gap(v, 14)
	if bare:
		if main.pen.on(): _add(m, a, "Finish the trail", "Keeps the trail you are driving in.", func(): m.back(); main.pen.finish())
		else: _add(m, a, "Start a trail here", "Draws a trail by driving it.", func(): m.back(); main.pen.start())
		_add(m, a, "Fly and draw", "Fly over the map: draw, change, name and share your trails.", main.roads.open)
	else:
		_add(m, a, "Players" if on else "Play together", "Who is in the game, and how to join." if on else "Drive with friends: start a game or join one.", m.show_together); if not main.world.flat: _add(m, a, "Logbook", "Trails, objectives, trucks and places: what you have done and what is left.", m.show_log)
	_add(m, a, "Settings", "Controls, sound, and how the triggers feel.", func(): settings(m))
	if not bare or DevTools.ON: _add(m, a, "Tools", "Map editor, vehicle editor, testing tools, and reporting a problem." if not main.world.big else "Drawing trails, testing tools, and reporting a problem.", func(): tools(m))
	_gap(v, 14)
	if bare: _add(m, a, "Back to the normal map", "Leaves the big map.", main.change_map.bind(""))
	if main.world.flat: _add(m, a, "Leave the proving ground", "Back to the normal map and your own truck.", func(): var no: String = RockYard.open.leave(); if no != "": a[1].text = no)
	var ends: String = "" if not on else " It also ends the game for your friends." if main.net.hosting else " You leave your friends' game."
	var out := _add(m, a, "Main menu", "Saves, then goes to the title screen." + ends, func(): pass); out.pressed.connect(func():
		if main.net.on and out.text == "Main menu": out.text = "Press again to leave your friends"; return
		main.to_title())
	out.focus_exited.connect(func(): out.text = "Main menu")
	_add(m, a, "Save and quit", "Saves, then closes the game." + ends, func():
		if main.pen: main.pen.finish()
		main.store(); main.net.leave(); m.get_tree().quit())
	first.grab_focus()
	if not bare: _card(m)

static func settings(m: Menu) -> void:
	var a := _strip(m, "settings", "Settings", "They count for every save")
	var first := _add(m, a, "Controls", "All the keys and buttons.", m.show_help); _add(m, a, "Options", "Fuel, gearbox, radio, trail guide and rumble.", m.show_options); _add(m, a, "Sound", "A slider for each kind of sound.", m.show_sound); _add(m, a, "Trigger feel", "How a controller's triggers give gas and brake.", m.show_triggers)
	_gap(a[0], 14); _add(m, a, "Back", "One page back.", m.back); first.grab_focus()
static func tools(m: Menu) -> void:
	var main: Node = m.main; var a := _strip(m, "tools", "Tools", "Build, test and report"); var first: Button
	if main.world.flat: pass
	elif not main.world.big: first = _add(m, a, "Map editor", "Build your own rocks, mud, trails and hills, and draw trails on the big map.", m.show_maps); _add(m, a, "Vehicle editor", "Build your own trucks and trailers.", func(): main.vehedit.enter())
	elif not main.world.bare and main.state != "title":
		first = _add(m, a, "Draw a trail by driving it", "Starts where you are. %s does the same." % main.say("P", "D-pad left"), func(): m.back(); m.back(); if not main.pen.on(): main.pen.start())
		if main.roads.can_open(): _add(m, a, "Fly and draw", "Fly over the map: draw, change, name and share your trails.", main.roads.open)
	if DevTools.ON and main.state != "title": var d := _add(m, a, "Dev tools", "Money, test trucks and teleporting. F9 opens it too.", m.show_dev); first = first if first else d
	var r := _add(m, a, "Report a problem", "Opens a page in your browser with the facts filled in.", m.report); first = first if first else r
	_gap(a[0], 14); _add(m, a, "Back", "One page back.", m.back); first.grab_focus()

## How things stand: the truck, and how much of the map is done.
static func _card(m: Menu, name_ := "") -> void:
	var main: Node = m.main; var t: Truck = main.truck; var W: Dictionary = main.world.data; var save: Dictionary = main.save
	var p := PanelContainer.new(); var sb := StyleBoxFlat.new(); sb.bg_color = Color(0.045, 0.06, 0.05, 0.86); sb.set_corner_radius_all(8); sb.set_content_margin_all(24); p.add_theme_stylebox_override("panel", sb); p.mouse_filter = Control.MOUSE_FILTER_IGNORE; m.holder.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT); p.offset_left = -440; p.offset_right = -56; p.offset_top = 60
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); p.add_child(v); m._label(v, name_ if name_ != "" else t.spec.name, 28, TITLE)
	if name_ != "": _pair(m, v, "Truck", t.spec.name)
	_pair(m, v, "Money", "$%d" % int(save.money), Color(0.75, 0.9, 0.6)); _pair(m, v, "Time of day", "%d:%02d" % [int(main.hour), int(fmod(main.hour, 1.0) * 60)])
	_bar(m, v, "Damage", t.damage, Color(0.9, 0.25, 0.15) if t.damage > 0.5 else AMB)
	if main.upkeep.fuel_on(): _bar(m, v, "Fuel", t.fuel, Color(0.9, 0.25, 0.15) if t.fuel < 0.2 else Color(0.45, 0.8, 0.45))
	_gap(v, 8); m._label(v, "Done so far", 21, AMB)
	if W.trails.size() > 0 or not main.world.big and not main.world.flat: _pair(m, v, "Big trails", "%d of %d" % [save.trails.size(), W.trails.size()])
	if main.side.list.size() > 0 or not main.world.big and not main.world.flat: _pair(m, v, "Side trails", "%d of %d" % [main.side.count(), main.side.list.size()])
	_pair(m, v, "Places found", "%d of %d" % [save.found.size(), W.landmarks.size()]); _pair(m, v, "Supply crates", "%d of %d" % [save.crates.size(), W.crates.size()])
	if main.trail >= 0: _gap(v, 8); m._label(v, W.trails[main.trail].name, 21, AMB); _pair(m, v, "Checkpoints", "%d of %d" % [main.gate, main.gates.size()])
static func _pair(m: Menu, v: Node, what: String, s: String, c := Color(0.96, 0.93, 0.85)) -> void:
	var h := HBoxContainer.new(); v.add_child(h); var l := m._label(h, what, 19, SOFT); l.size_flags_horizontal = Control.SIZE_EXPAND_FILL; m._label(h, s, 19, c)
static func _bar(m: Menu, v: Node, what: String, share: float, c: Color, wide := 336.0) -> void:
	_pair(m, v, what, "%d%%" % roundi(share * 100.0)); var b := ColorRect.new(); b.color = Color(0, 0, 0, 0.55); b.custom_minimum_size = Vector2(wide, 8); v.add_child(b); var f := ColorRect.new(); f.color = c; f.size = Vector2(wide * clampf(share, 0.0, 1.0), 8); b.add_child(f)
