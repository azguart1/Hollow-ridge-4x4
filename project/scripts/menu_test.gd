class_name MenuTest
extends Node
## Checks that every menu page fits, with the names of a keyboard and of a controller: -- --menus (one page: --only=garage), pictures: --menupics=FOLDER --as=after
var main
var bot: TestDriver
var fails := 0
func ok(what: String, good: bool, more := "") -> void: print("CHECK %s   %s  %s" % ["ok" if good else "FAIL", what, more]); fails += int(not good)
func frames(n: int) -> void: for k in n: await get_tree().process_frame

## A save in the middle of the game, so that the pages have something to show.
func fill() -> void:
	main.slot = 1; main.new_game(); var s: Dictionary = main.save; s.money = 8450; s.earned = 31200; s.kits = 2; s.cans = 1; s.crates = [1, 3, 4, 7]; s.owned = ["ridgeback", "homesteader"]; s.jobs = {"supply": 9, "timber": 4, "trail": 5}; s.mastery = {"ridgeback": 24, "homesteader": 3}
	var W: Dictionary = main.world.data; for i in 7: s.found.append(W.landmarks[i].name)
	for i in 3: s.trails[W.trails[i].name] = {"time": 312.0 + i * 95, "medal": 3 - i, "by": {"ridgeback": 3 - i, "homesteader": i}}
	for i in 9: s.sides[main.side.list[i * 3].name] = 3 if i % 2 else 1; if i % 2: s.ways[main.side.list[i * 3].name] = {"on": 1, "back": 1}
	s.up = {"ridgeback": {"engine": 1, "tires": 2, "lift": 1, "winch": 1, "lights": 1}}; s.have = {"ridgeback": {"engine": 2, "tires": 2, "lift": 1, "winch": 1, "lights": 1}}
	main.truck.damage = 0.34; main.respawn_truck(true); main.truck.fuel = 0.55; main.hour = 10.5; for k in [2, 3]: var d := VehiclePresets.make(k); VehicleFiles.save(d); _built.append(d.id)
	main.store(); var t := FileAccess.get_file_as_string(main.path(1))
	for q in [[2, "homesteader", 1210], [4, "ridgeback", 15900]]: var d: Dictionary = JSON.parse_string(t); d.truck = q[1]; d.money = q[2]; FileAccess.open(main.path(q[0]), FileAccess.WRITE).store_string(JSON.stringify(d))
var _built := []
func wipe() -> void:
	for id in _built: VehicleFiles.remove(id)
	for n in range(0, main.SLOTS + 1): if main.used(n): DirAccess.remove_absolute(ProjectSettings.globalize_path(main.path(n)))
func saves_here() -> bool: return not VehicleFiles.folders().is_empty() or range(1, main.SLOTS + 1).any(func(n): return main.used(n))

func run() -> void:
	if saves_here(): print("Saves exist here, not testing"); get_tree().quit(); return
	var m: Menu = main.menu; fill(); m._go(); await frames(5); var only := bot.arg("only"); var states := {"as it is": func(): pass, "with everything": rich, "with nothing": poor}
	for how in states:
		screen(1600 if how != "with everything" else 2150)      # an ordinary and a very wide one
		states[how].call()
		for pad in [false, true]:
			for q in pages():
				if only != "" and not only in q[0]: continue
				main.using_pad = pad; q[1].call(); await frames(4); var bad := look_over(); var lost := unreached(); var lit := get_viewport().gui_get_focus_owner(); if lit is Button and lit.has_meta("tab") and int(lit.get_meta("tab")) != {"garage": GaragePage.part, "trailers": TrailersPage.part, "help": SettingsPages.part, "log": m.log_page}.get(m.page, 0) or q[0].begins_with("garage_") and GaragePage.part == 0 or q[0] == "logbook_side_trails" and m.log_page != 4: bad.append("the wrong section shows")
				ok("%s, %s, %s" % [q[0], how, "controller" if pad else "keyboard"], bad.is_empty() and lost.is_empty(), "" if bad.is_empty() and lost.is_empty() else "%d %s  not reached: %s" % [bad.size(), str(bad.slice(0, 4)), str(lost.slice(0, 4))])
			main.using_pad = false; if main.state == "title": m._go()
	screen(1600); if only == "" or only == "ways": await ways()
	wipe(); print("MENUS DONE ", fails, " failed"); get_tree().quit(int(fails > 0))
## The menus are laid out 900 high. How wide depends on the screen.
var wide := 1600.0
func screen(w: int) -> void:
	var q := get_window(); wide = w; q.content_scale_size = Vector2i(w, 900); q.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
func rich() -> void:
	var s: Dictionary = main.save; s.money = 9999999; s.earned = 99999999; s.secrets = ["k10_no_roll", "yj_no_roll"]; s.owned = VehicleFiles.game.keys(); s.kits = Upkeep.MOST; s.cans = Upkeep.MOST; s.trailers = Trailer.TRAILERS.keys()
	for id in Truck.TRUCKS: s.mastery[id] = 999; s.have[id] = {}; s.up[id] = {}; for k in Truck.UPGRADES: s.have[id][k] = Shop.most(k); s.up[id][k] = Shop.most(k)
	for t in main.world.data.trails: s.trails[t.name] = {"time": 5999.0, "medal": 3, "by": {"ridgeback": 3}}
	for l in main.world.data.landmarks: if not s.found.has(l.name): s.found.append(l.name)
	for t in main.side.list: s.sides[t.name] = 3; s.ways[t.name] = {"on": 9, "back": 9}
	s.flags = JobLibrary.SPOTS.keys(); main.net.haul.leave_it = true; main.net.haul.pick("yj"); s.truck = "yj"; main.truck.damage = 0.0; main.truck.fuel = 1.0; main.respawn_truck(true); main.store(); main.begin_trail(1)
func poor() -> void: main.quit_trail(); main.net.haul.put_away(); main.new_game(); main.save.money = 0; main.truck.damage = 1.0; main.truck.fuel = 0.0; main.net.note = "Could not join. The address did not answer. Is the game running there, and is the address right?"

## Where the letters of a label or a button really are.
func words_at(c: Control) -> Rect2:
	var r := c.get_global_rect()
	if c is Label:
		if c.autowrap_mode != TextServer.AUTOWRAP_OFF: return Rect2(r.position, Vector2(r.size.x, maxf(c.get_line_count() * float(c.get_line_height()), 1.0)))
		var w := 0.0; for l in c.text.split("\n"): w = maxf(w, c.get_theme_font("font").get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x)
		if c.clip_text: w = minf(w, r.size.x)
		var x: float = r.position.x if c.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT else r.end.x - w if c.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else r.get_center().x - w * 0.5
		return Rect2(x, r.position.y, w, r.size.y)
	var size_: Vector2 = c.get_theme_font("font").get_multiline_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")); var box: StyleBox = c.get_theme_stylebox("normal"); return Rect2(r.position.x + (box.content_margin_left if c.alignment == HORIZONTAL_ALIGNMENT_LEFT else (r.size.x - size_.x) * 0.5), r.position.y + box.content_margin_top, size_.x, size_.y)
## Everything that is over something else, cut off, or off the screen, also with the longest line of help showing.
func look_over() -> Array:
	var h: Control = main.menu.holder; var bad := _look(h)
	for c in MenuKit._stops(main.menu):
		c.mouse_entered.emit()
		for l in h.find_children("*", "Label", true, false): if l.autowrap_mode != TextServer.AUTOWRAP_OFF and l.is_visible_in_tree() and l.text != "":
			var end: float = words_at(l).end.y; if l.name == "Says" and end > 896.0 or l.get_line_count() * l.get_line_height() > l.size.y + 30.0 and l.name != "Says": bad.append("too long: " + l.text)
	return bad + _look(h).filter(func(x): return not x in bad)
func _look(h: Control) -> Array:
	var bad := []; var all := []; var screen := Rect2(0, 0, wide, 900)
	for c in h.find_children("*", "Control", true, false):
		if not c.is_visible_in_tree() or not (c is Label and c.text != "" or c is BaseButton or c is LineEdit or c is HSlider or c is ProgressBar or c is TrailSigns.Icon or c is PanelContainer): continue
		var r: Rect2 = words_at(c) if c is Label else c.get_global_rect(); var up_: Node = c.get_parent(); var out := false
		while up_ != h:
			if up_ is ScrollContainer: var see: Rect2 = up_.get_global_rect(); out = out or not see.intersects(r); r = r.intersection(see)
			up_ = up_.get_parent()
		if out: continue
		if not screen.encloses(r): bad.append("off the screen: %s %s" % [_name(c), r])
		if r.position.x < 520.0 and r.end.x > 520.0 and h.has_node("Says"): bad.append("out of the strip: %s %s" % [_name(c), r])
		if c is Button and c.text != "" and words_at(c).end.x > c.get_global_rect().end.x - 4.0: bad.append("words too long: " + c.text)
		if c is Label and c.clip_text and c.get_theme_font("font").get_string_size(c.text, HORIZONTAL_ALIGNMENT_LEFT, -1, c.get_theme_font_size("font_size")).x > c.size.x + 1.0 and c.get_parent() is Button: bad.append("words cut: " + c.text)
		all.append([c, r])
	for i in all.size():
		for j in range(i + 1, all.size()):
			var a: Control = all[i][0]; var b: Control = all[j][0]; var ra: Rect2 = all[i][1]
			if a.is_ancestor_of(b):
				if not a is Button or not b is Label: continue
				ra = words_at(a)
			if ra.grow(-1.0).intersects((all[j][1] as Rect2).grow(-1.0)): bad.append("over each other: %s and %s" % [_name(a), _name(b)])
	return bad
func _name(c: Control) -> String: return c.text.left(40) if c is Label or c is Button else str(c.get_class())
## What a controller cannot get to.
func unreached() -> Array:
	var at := get_viewport().gui_get_focus_owner()
	if at == null: return ["nothing is lit"]
	var seen := {at: true}; var todo := [at]
	while todo.size() > 0:
		var c: Control = todo.pop_back()
		for side in ([SIDE_TOP, SIDE_BOTTOM] if c is Slider or c is LineEdit else [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]):
			var o := c.find_valid_focus_neighbor(side)
			if o and not seen.has(o): seen[o] = true; todo.append(o)
	return MenuKit._stops(main.menu).filter(func(c): return not seen.has(c)).map(_name)
## The ways between the pages: everything that could be reached before still can, and B goes one page back.
func press(b: String) -> bool:
	for x in main.menu._buttons(): if x.text.begins_with(b) and not x.disabled: x.grab_focus(); x.pressed.emit(); await frames(3); return true
	return false
func ways() -> void:
	var m: Menu = main.menu; main.net.note = ""; main.to_title(); await frames(3); ok("few buttons on the title", m._buttons().size() <= 8, "%d" % m._buttons().size())
	for w in [["Play together", "together"], ["Saves", "saves"], ["Big map", "big"], ["Settings", "settings"], ["Tools", "tools"]]: await press(w[0]); var there := m.page; m.back(); await frames(2); ok("title to %s and back" % w[0], there == w[1] and m.page == "title", "%s, %s" % [there, m.page])
	for w in [["Settings", "Controls", "help"], ["Settings", "Options", "options"], ["Settings", "Sound", "sound"], ["Settings", "Trigger feel", "triggers"], ["Tools", "Map editor", "maps"], ["Tools", "Vehicle editor", "vehicles"]]:
		for from in ["title", "pause"]:
			if from == "title" and main.state != "title": main.to_title()
			elif from == "pause" and main.state == "title": m.show_title(); m._go(); m.show_pause()
			await frames(2); await press(w[0]); var a := m.page; await press(w[1]); var b := m.page; m.back(); await frames(2); var c := m.page; m.back(); await frames(2); ok("%s, %s, %s and back" % [from, w[0], w[1]], b == w[2] and c == a and m.page == from, "%s, %s, %s, %s" % [a, b, c, m.page])
	m.show_title(); await frames(2); ok("no dev tools on the title", not await press("Dev tools")); m._go(); await frames(3)
	# the garage: every section by its button, and each does its work
	main.save.money = 50000; main.truck.damage = 0.5; main.truck.fuel = 0.2; main.save.kits = 0; main.respawn_truck(true); m.show_garage(); await frames(3)
	var step := func(k: String, s: String) -> Button: return m._buttons().filter(func(b): return b.get_meta("part", "") == k and b.text == s)[0]
	step.call("engine", "+").pressed.emit(); await frames(3); ok("plus buys a part", Shop.on(main.save, main.save.truck, "engine") == 1 and int(main.save.money) == 50000 - 600); ok("tires 2 wait for lift", step.call("tires", "+").disabled == false); step.call("engine", "−").pressed.emit(); await frames(3); ok("minus takes it off, plus puts it back for nothing", Shop.on(main.save, main.save.truck, "engine") == 0); step.call("engine", "+").pressed.emit(); await frames(3); ok("and it cost nothing", int(main.save.money) == 49400 and Shop.on(main.save, main.save.truck, "engine") == 1)
	await press("Trucks"); await press("Homesteader"); ok("a truck can be bought and driven", main.save.truck == "homesteader" and main.save.owned.has("homesteader") and int(main.save.money) == 44900, "$%d" % int(main.save.money)); await press("Leave this truck"); ok("one can be left outside", main.net.haul.leave_it); await press("1985 K10"); ok("and stands there", main.net.haul.parked != null and main.save.truck == "ridgeback"); await press("Put the"); ok("and is put away", main.net.haul.parked == null)
	await press("Paint"); m._buttons().filter(func(b): return b.get_meta("paint", -1) == 2)[0].pressed.emit(); await frames(3); ok("paint", main.save.paint.ridgeback == 2)
	main.truck.damage = 0.5; main.truck.fuel = 0.2; await press("Repair and"); await press("Repair the"); ok("repair", main.truck.damage == 0.0); await press("Fill"); ok("fuel", main.truck.fuel == 1.0); await press("Repair kit"); await press("Jerry"); ok("supplies", main.save.kits == 1 and main.save.cans >= 1)
	await press("Trailers"); ok("trailers", m.page == "trailers"); await press("Trail Runner"); ok("one can be bought", "Trail Runner" in main.net.haul.owned().map(func(k): return Trailer.TRAILERS[k].name)); m.back(); await frames(2); ok("B goes back to the garage", m.page == "garage"); await press("Rest until"); ok("rest", absf(main.hour - 7.5) < 0.05 and not m.is_open())
func pictures(dir: String) -> void:
	if saves_here(): print("Saves exist here, no pictures"); get_tree().quit(); return
	get_window().mode = Window.MODE_WINDOWED; get_window().size = Vector2i(1600 if bot.arg("wide") == "" else int(bot.arg("wide")), 900); var m: Menu = main.menu; fill(); m._go(); main.hud._left = 0.0; if bot.arg("how") in ["rich", "poor"]: call(bot.arg("how"))      # --how=rich or poor, --hands=pad
	if bot.arg("hands") == "pad": main.using_pad = true
	await frames(3); await still()
	var only := bot.arg("only"); var snap := func(n: String, open: Callable) -> void:
		if only != "" and not only in n: return
		open.call(); await frames(6); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [dir, n, bot.arg("as") if bot.arg("as") != "" else "after"]); print("PIC ", n)
	for q in pages():
		if q[0] == "title": q[1].call(); await still()
		await snap.call(q[0], q[1])
	wipe(); print("PICS"); get_tree().quit()
## The world as a picture behind the pages: drawing it again for each page takes minutes without a graphics card.
var _back: TextureRect
func still() -> void:
	var v := get_viewport(); v.disable_3d = false; main.menu.visible = false; if main.state == "play": main.menu.show_pause()      # so that the dashboard is gone
	if _back: _back.visible = false
	await frames(3); await RenderingServer.frame_post_draw; var pic := ImageTexture.create_from_image(v.get_texture().get_image()); v.disable_3d = true; main.menu.visible = true
	if _back == null: _back = TextureRect.new(); main.menu.get_parent().add_child(_back); main.menu.get_parent().move_child(_back, 0)
	_back.texture = pic; _back.visible = true; print("STILL")
## Every page: its name, and how to get there.
func pages() -> Array:
	var m: Menu = main.menu; var net: Net = main.net; var up_: Updater = main.updater; var out := [["pause", m.show_pause], ["settings", func(): PausePage.settings(m)], ["tools", func(): PausePage.tools(m)]]
	for i in 4: out.append(["garage" + ["", "_trucks", "_paint", "_repair"][i], func(): m.show_garage(); GaragePage.part = i; m.show_garage()])
	out.append(["own_trucks", func(): VehicleGarage.show(m)])
	for i in 2: out.append(["trailers" + ["", "_how_they_work"][i], func(): m.show_trailers(); TrailersPage.part = i; m.show_trailers()])
	for i in 3: out.append(["controls" + ["", "_on_the_trail", "_trailer"][i], func(): m.show_help(); SettingsPages.part = i; m.show_help()])
	out.append_array([["options", m.show_options], ["sound", m.show_sound], ["trigger_feel", m.show_triggers], ["credits", m.show_credits], ["saves", m.show_saves], ["play_together", m.show_together]])
	for i in 5: out.append(["logbook_" + ["trails", "objectives", "trucks", "places", "side_trails"][i], func(): m.log_page = i; m.show_log()])
	out.append(["play_together_hosting", func(): m._host(); m.show_together()])
	out.append(["title", func(): net.leave(); main.to_title()])
	for q in [["title_new_version", "found", ""], ["title_failed_download", "failed", "The download did not arrive whole. Try again."]]: out.append([q[0], func(): up_.version = "0.24"; up_.state = q[1]; up_.note = q[2]; m.show_title()])
	out.append(["title_settings", func(): up_.state = ""; up_.note = ""; PausePage.settings(m)]); out.append(["big_map", m.show_big]); return out
