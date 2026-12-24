class_name DevTest
extends Node
## Checks for the dev tools: -- --dev, pictures: --devpics=FOLDER
var main
var bot: TestDriver
var fails := 0
func ok(what: String, good: bool, more := "") -> void: print("CHECK %s   %s  %s" % ["ok" if good else "FAIL", what, more]); fails += int(not good)
func secs(s: float) -> void: for k in int(s * 120): await get_tree().physics_frame
func press(b: String) -> bool:
	for x in main.menu._buttons(): if x.text.begins_with(b) and not x.disabled: x.pressed.emit(); return true
	return false
func run() -> void:
	get_window().content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP      # 1600 x 900 without a window too
	main.new_game(); main.menu._go(); await secs(1.0); var m: Menu = main.menu
	if bot.arg("devpics") != "": await pictures(); get_tree().quit(); return
	main._key(KEY_F9); ok("F9 opens the page", m.page == "dev"); m.back(); m.show_pause(); press("Tools"); ok("so does the pause menu, under Tools", m.page == "tools" and press("Dev tools") and m.page == "dev")
	var c := int(main.save.money); press("+$10,000"); press("+$1,000"); ok("money", int(main.save.money) == c + 11000 and m.page == "dev", "$%d" % int(main.save.money)); press("Back to $0"); ok("and none", int(main.save.money) == 0)
	ok("the No-Roll trucks are there, and only those", DevTools.secret_trucks() == ["k10_no_roll", "yj_no_roll"], str(DevTools.secret_trucks())); var at: Vector3 = main.truck.global_position
	press("YJ No-Roll"); await secs(1.5); ok("drive one at once, right here", main.truck.id == "yj_no_roll" and not m.is_open() and main.save.owned.has("yj_no_roll") and main.truck.global_position.distance_to(at) < 3.0 and main.truck.global_basis.y.y > 0.9, "%s %.1f m" % [main.truck.id, main.truck.global_position.distance_to(at)])
	m.show_garage(); GaragePage.part = 1; m.show_garage(); ok("it shows in the garage", m._buttons().any(func(b): return b.text.begins_with("YJ No-Roll"))); m.back(); main.save.truck = "ridgeback"; main.respawn_truck(true); await secs(1.0)
	# every place on every list
	for which in 3:
		var bad := []; var n := 0; var far := 0.0
		for q in DevTools.spots(main, which):
			for g in q.go:
				DevTools.jump(main, g[1], g[2], which < 2); await secs(0.6); n += 1; var t: Truck = main.truck; var d := Jobs.flat(t.global_position, g[1]); far = maxf(far, d); var gap: float = t.global_position.y - main.world.height(t.global_position.x, t.global_position.z)
				if t.global_basis.y.y < 0.75 or main.world.water_depth(t.global_position - Vector3.UP * 0.8) > 0.6 or d > 40.0 or t.linear_velocity.length() > 6.0 or gap < -0.4 or gap > 4.0: bad.append("%s %s up %.2f off %.0f m gap %.1f" % [q.name, g[0], t.global_basis.y.y, d, gap])
				if which == 0 and main.how_here(q.tag if q.tag >= 0 else 0) == "" and g[0] == "End" or which == 0 and main.near_start() < 0: bad.append("%s %s cannot be started from here (%.1f m from the board)" % [q.name, g[0], main.starts.map(func(s): return s.distance_to(t.global_position)).min()])
		ok("%s: we land well everywhere" % ["trails", "side trails", "places"][which], bad.is_empty(), "%d spots, at most %.0f m off  %s" % [n, far, str(bad.slice(0, 6))])
	# the map, back, and awkward places
	DevTools.jump(main, DevTools._camp(main), PI); await secs(0.5); at = main.truck.global_position; m.show_dev(); press("Pick a spot"); ok("the map opens for it", m.page == "map" and m.map_rect.jumping); var S: SideTrails = main.side; var to_: Vector3 = S.point(20, 30); m.map_rect.mark(Vector2(to_.x + World.HALF, to_.z + World.HALF) / (World.HALF * 2)); await secs(0.6)
	ok("a click takes us there", not m.is_open() and Jobs.flat(main.truck.global_position, to_) < 20.0 and main.waypoint == null, "%.0f m" % Jobs.flat(main.truck.global_position, to_)); m.show_dev(); press("Back to where I was"); await secs(0.6); ok("and back again", Jobs.flat(main.truck.global_position, at) < 12.0, "%.0f m" % Jobs.flat(main.truck.global_position, at)); m.show_map(); ok("the map itself is as always", not m.map_rect.jumping); m.back()
	var rng := RandomNumberGenerator.new(); rng.seed = 5; var bad2 := []
	for k in 40:
		var p := Vector3(rng.randf_range(-World.HALF, World.HALF), 0, rng.randf_range(-World.HALF, World.HALF)); DevTools.jump(main, p, 0.0); await secs(0.5); var t: Truck = main.truck
		if main.world.water_depth(t.global_position - Vector3.UP * 0.8) > 0.6 or t.global_basis.y.y < 0.6 or t.global_position.y < main.world.height(t.global_position.x, t.global_position.z): bad2.append("%s to %s up %.2f ground %.2f deep %.1f" % [str(p.round()), str(DevTools.good(main, p).round()), t.global_basis.y.y, main.world.normal(t.global_position.x, t.global_position.z).y, main.world.water_depth(t.global_position)])
	ok("anywhere on the map, lake and cliffs too", bad2.size() <= 1, "%d of 40 %s" % [bad2.size(), str(bad2)])
	# with a trailer, and out of a trail run
	main.save.money = 99999; DevTools.jump(main, DevTools._camp(main), PI); await secs(0.5); var haul: Haul = main.net.haul; haul._make_mine(Trailer.TRAILERS.keys()[0]); await secs(1.0); haul.mine.hitch(main.truck) if haul.mine.has_method("hitch") else null; await secs(0.5)
	if haul.mine.tow == main.truck: var g: Array = DevTools.spots(main, 0)[2].go[0]; DevTools.jump(main, g[1], g[2]); await secs(1.5); ok("the trailer comes along", haul.mine.tow == main.truck and haul.mine.global_position.distance_to(main.truck.global_position) < 14.0, "%.0f m" % haul.mine.global_position.distance_to(main.truck.global_position))
	else: print("      no trailer hitched, not tried")
	# to the title and on again
	main.begin_trail(2); main.save.money = 4321; main.truck.throttle = 1.0; m.show_pause(); ok("few buttons in the pause menu", m._buttons().size() <= 10, "%d" % m._buttons().size()); press("Main menu"); await secs(0.5); ok("Main menu goes to the title and saves", m.page == "title" and main.state == "title" and main.trail < 0 and int(main.peek(main.slot).money) == 4321 and main.truck.throttle == 0.0 and main.truck.linear_velocity.length() < 3.0)
	press("Keep driving"); await secs(0.5); ok("and driving goes on", main.state == "play" and not m.is_open() and int(main.save.money) == 4321)
	m.show_pause(); press("Settings"); press("Trigger feel"); m.back(); ok("back goes one page back", m.page == "settings"); press("Sound"); m.back(); ok("from Sound too", m.page == "settings"); press("Controls"); m.back(); m.back(); ok("then to the pause menu", m.page == "pause"); press("Tools"); press("Map editor"); m.back(); ok("Map editor goes back to Tools", m.page == "tools"); m.back(); m.back()
	# the garage: nothing over anything else, with the long names of a controller too, and the wheels stay on the ground
	var look := MenuTest.new(); look.main = main; add_child(look)      # menu_test.gd looks at the other pages
	for pad in [false, true]:
		var bad3 := []
		for id in Truck.TRUCKS:
			main.using_pad = pad; main.save.truck = id; main.respawn_truck(true); main.save.owned.append(id)
			for k in Truck.UPGRADES: main.save.have.get_or_add(id, {})[k] = Truck.UPGRADES[k].costs.size(); main.save.up.get_or_add(id, {})[k] = Truck.UPGRADES[k].costs.size()
			m.show_garage(); await get_tree().process_frame; await get_tree().process_frame
			for b in m._buttons().filter(func(x): return x.text == "−" and not x.disabled).size():
				var less: Array = m._buttons().filter(func(x): return x.text == "−" and not x.disabled); less[mini(b, less.size() - 1)].pressed.emit(); await get_tree().process_frame; await get_tree().process_frame
				for w in main.truck.wheels: var up_: float = w.node.global_position.y - main.truck.radius - main.world.height(w.node.global_position.x, w.node.global_position.z); if absf(up_) > 0.15: bad3.append("%s wheel %.2f off the ground" % [id, up_])
				bad3.append_array(look.look_over().map(func(x): return id + " " + x))
		ok("the garage fits and the truck stands on its wheels, %s" % ("controller" if pad else "keyboard"), bad3.is_empty(), "%d %s" % [bad3.size(), str(bad3.slice(0, 3))]); m.back()
	main.using_pad = false; main.save.truck = "ridgeback"; main.respawn_truck(true); await secs(1.0)
	main.begin_trail(1); m.show_pause(); await secs(0.0); await get_tree().process_frame; await get_tree().process_frame; var low := 0.0; for b in m._buttons(): low = maxf(low, b.get_global_rect().end.y)
	ok("the pause menu fits, on a trail too", low < 892.0, "%.0f of 900" % low); m.back(); m.show_dev(); await get_tree().process_frame; ok("a controller has a button to start on", get_viewport().gui_get_focus_owner() is Button); m.back()
	DevTools.jump(main, DevTools._camp(main), PI); ok("a trail run ends when we jump away", main.trail < 0)
	print("DEV DONE ", fails, " failed"); get_tree().quit(int(fails > 0))
func pictures() -> void:
	var snap := func(n: String) -> void:
		for k in 5: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(bot.arg("devpics") + "/dev_%s.png" % n)
	main.save.money = 12500
	main.menu.show_pause(); await snap.call("pause"); main.menu.show_dev(); await snap.call("page"); DevTools._all = 1; main.menu.show_dev(); await snap.call("side"); DevTools.on_map(main.menu); await snap.call("map"); print("PICS")
