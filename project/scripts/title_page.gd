class_name TitlePage
## The title screen, and the page of the big map. Everything that is not playing sits one step away in Settings and Tools, as in the pause menu.
static func show(m: Menu) -> void:
	var main: Node = m.main; main.state = "title"; var bare: bool = main.world.bare; var used: bool = main.used(main.slot)
	var a := PausePage._strip(m, "title", "HOLLOW RIDGE", ""); var v: VBoxContainer = a[0]; v.get_child(0).add_theme_font_size_override("font_size", 56); v.get_child(1).free()
	var under := HBoxContainer.new(); under.add_theme_constant_override("separation", 14); v.add_child(under); v.move_child(under, 1); m._label(under, "4x4", 34, Color(1, 0.6, 0.22)); var line := m._label(under, "Find your own way up.", 20, MenuKit.SOFT); line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if main.updater and main.updater.state != "": _newer(m, a)
	var first: Button
	if bare:
		first = PausePage._add(m, a, "Draw trails by driving them", "Drive around the big map. Press %s to start a trail." % main.say("P", "D-pad left"), m._go); PausePage._add(m, a, "Draw trails while flying", "Fly over the big map and click your trails on the ground.", main.roads.open); PausePage._gap(v, 14); PausePage._add(m, a, "Back to the normal map", "Leaves the big map.", main.change_map.bind(""))
	elif main.world.flat:
		first = PausePage._add(m, a, "Test trucks", "The proving ground: %d rows, from easy to \"I bet you can't\"." % RockYard.ROWS.size(), m._go); PausePage._add(m, a, "Test together", "Start a game or join one.", m.show_together); PausePage._gap(v, 14); PausePage._add(m, a, "Back to the normal map", "Leaves the proving ground.", main.change_map.bind(""))
	else:
		first = PausePage._add(m, a, "Keep driving" if used else "Start driving", "Goes on with Save %d." % main.slot if used else "Starts a new game.", func(): m._go() if used else m._play_slot(main.slot))
		PausePage._add(m, a, "Play together", "Drive with friends: start a game or join one.", m.show_together); PausePage._add(m, a, "Saves and new game", "Five saves. Pick one, or start over in an empty one.", m.show_saves)
		if main.world.big: PausePage._gap(v, 14); PausePage._add(m, a, "Back to the normal map", "The same save, on the other map.", main.change_map.bind(""))
		elif BigWorld.exists(BigWorld.MAP): PausePage._gap(v, 14); PausePage._add(m, a, "Big map", "Six kilometers across. Draw your own trails on it, or play on it.", m.show_big)
		if not main.world.big and not (main.updater and main.updater.note != ""): PausePage._add(m, a, "Proving ground", "%d rows to find out what every truck can do. Nothing there touches your save." % RockYard.ROWS.size(), RockYard.start.bind(main))
	PausePage._gap(v, 14); PausePage._add(m, a, "Settings", "Controls, options, sound, and how the triggers feel.", func(): PausePage.settings(m))
	if not bare and not main.world.flat: PausePage._add(m, a, "Tools", "Map editor, vehicle editor, and reporting a problem." if not main.world.big else "Reporting a problem.", func(): PausePage.tools(m))
	PausePage._gap(v, 14); PausePage._add(m, a, "Quit", "Closes the game.", func(): m.get_tree().quit()); first.grab_focus()
	if used and not bare and not main.world.flat: PausePage._card(m, "Save %d" % main.slot + (", the big map" if main.world.big else ""))
	var ver := m._label(m.holder, "Version " + main.net.version(), 16, MenuKit.DIM); ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT); ver.offset_left = 62; ver.offset_top = -36; ver.offset_bottom = -12; MenuKit.link(m)
## A newer version is out: the one bright button on the page.
static func _newer(m: Menu, a: Array) -> void:
	var u: Updater = m.main.updater; var b := PausePage._add(m, a, "Get version %s" % u.version, "A newer version is out. Your saves stay.", func(): u.start(); m.show_title()); b.disabled = not u.state in ["found", "failed"]
	for q in [["normal", Color(0.24, 0.45, 0.2)], ["disabled", Color(0.16, 0.28, 0.14)]]: var s: StyleBoxFlat = m.theme.get_stylebox(q[0], "Button").duplicate(); s.bg_color = q[1]; b.add_theme_stylebox_override(q[0], s)
	if m.main.using_pad: b.add_theme_stylebox_override("hover", b.get_theme_stylebox("normal"))
	b.add_theme_color_override("font_disabled_color", MenuKit.INK)
	if u.state == "loading":
		var tick := Timer.new(); tick.wait_time = 0.2; tick.autostart = true; b.add_child(tick); tick.timeout.connect(func(): b.text = "Getting version %s   %d%%" % [u.version, roundi(u.progress() * 100)])
	if u.note != "": MenuKit.para(m, a[0], u.note, 17, Color(1, 0.75, 0.5))
	PausePage._gap(a[0], 14)
## The big map: 6 km across, being built. Roads are in, trails are drawn by hand.
static func big(m: Menu) -> void:
	var a := PausePage._strip(m, "big", "Big map", "Six kilometers across"); var first := PausePage._add(m, a, "Draw trails by driving them", "Straight to driving. Press %s to start a trail." % m.main.say("P", "D-pad left"), m.main.change_map.bind(BigWorld.MAP, false, true)); PausePage._add(m, a, "Draw trails while flying", "Fly over the big map and click your trails on the ground.", m.main.change_map.bind(BigWorld.MAP, true))
	PausePage._gap(a[0], 14); PausePage._add(m, a, "Play on it", "Money, objectives and places to find, with your own save.", m.main.change_map.bind(BigWorld.MAP, false, true, true))
	PausePage._gap(a[0], 14); PausePage._add(m, a, "Back", "One page back.", m.back); first.grab_focus(); MenuKit.link(m)
