class_name QaTest
extends Node
## Odd cases found while hunting for bugs. Alone: -- --qa (or --qa=pages, =saves, =dev, =long)   Two players: -- --qa2=host --port=N and -- --qa2=127.0.0.1:N --port=N
var main
var bot: TestDriver
var fails := 0
var who := ""
func ok(what: String, good: bool, more := "") -> void: print("%sCHECK %s   %s  %s" % [who, "ok" if good else "FAIL", what, more]); fails += int(not good)
func secs(s: float) -> void: for k in int(s * 120): await get_tree().physics_frame
func frames(n: int) -> void: for k in n: await get_tree().process_frame
func press(b: String) -> bool:
	for x in main.menu._buttons(): if x.text.begins_with(b) and not x.disabled: x.pressed.emit(); return true
	return false
func run() -> void:
	var only := bot.arg("qa")
	if only in ["1", "pages"]: await pages()
	if only in ["1", "saves"]: await saves()
	if only in ["1", "dev"]: await dev()
	if only in ["1", "long"]: await long()
	print("QA DONE ", fails, " failed"); get_tree().quit(int(fails > 0))

# ---------- every page: inside the screen, nothing over anything else, no text cut off, a button lit for the controller
func messy(page: String) -> Array:
	await frames(3); var bad := []; var screen: Rect2 = main.menu.get_global_rect(); var all: Array = main.menu.holder.find_children("*", "Control", true, false).filter(func(c): return c.is_visible_in_tree() and (c is Button or c is Label and c.text.strip_edges() != "" or c is LineEdit or c is HSlider))
	var scrolls := func(c: Node) -> bool:
		while c != main.menu.holder:
			if c is ScrollContainer: return true
			c = c.get_parent()
		return false
	for i in all.size():
		var c: Control = all[i]; var r := c.get_global_rect(); var name_ := "%s '%s'" % [page, (c.text if "text" in c else "slider").left(28).replace("\n", "/")]
		if scrolls.call(c): continue
		if c is Label and c.autowrap_mode == TextServer.AUTOWRAP_OFF: r.size = c.get_minimum_size()
		elif c is Label: r.size.y = minf(r.size.y, c.get_combined_minimum_size().y)      # its words, not the room kept for more of them
		if r.position.x < -1 or r.position.y < -1 or r.end.x > screen.end.x + 1 or r.end.y > screen.end.y + 1: bad.append("%s outside %s" % [name_, str(r)])
		if c is Button and c.clip_text:
			for l in c.text.split("\n"): var w: float = c.get_theme_font("font").get_string_size(l, 0, -1, c.get_theme_font_size("font_size")).x; if w > c.size.x - 35.0: bad.append("%s cut off by %.0f: %s" % [name_, w - c.size.x + 36.0, l])
		for k in i:
			var d: Control = all[k]
			if scrolls.call(d) or d.is_ancestor_of(c) or c.is_ancestor_of(d): continue
			var q := d.get_global_rect(); if d is Label and d.autowrap_mode == TextServer.AUTOWRAP_OFF: q.size = d.get_minimum_size()
			elif d is Label: q.size.y = minf(q.size.y, d.get_combined_minimum_size().y)
			var o := r.intersection(q); if o.size.x > 3.0 and o.size.y > 3.0: bad.append("%s over '%s' by %s" % [name_, (d.text if "text" in d else "slider").left(28).replace("\n", "/"), str(o.size.round())])
	var f := get_viewport().gui_get_focus_owner(); if f == null or not main.menu.is_ancestor_of(f): bad.append(page + ": nothing is lit")
	return bad
func pages() -> void:
	var m: Menu = main.menu; main.new_game()
	for pad in [false, true]:
		main.using_pad = pad; var bad := []; m.show_title()
		for q in [["title", m.show_title], ["help from title", m.show_help], ["sound", m.show_sound], ["triggers", m.show_triggers], ["credits", m.show_credits], ["together", m.show_together], ["saves", m.show_saves], ["big", m.show_big], ["maps", m.show_maps]]: q[1].call(); bad.append_array(await messy(q[0]))
		main.net.note = "Your friend's game answered, but we did not get in: the player list never came through. Try again. If it keeps happening, both send each other the report."; m.show_together(); bad.append_array(await messy("together, failed")); main.net.note = ""
		main.play(); m.page = ""; await secs(1.0)
		for truck in ["ridgeback", "homesteader", "yj_no_roll"]:
			main.save.truck = truck; main.save.owned = Truck.TRUCKS.keys(); main.save.money = 99999999; main.respawn_truck(true)
			for q in [["pause", m.show_pause], ["settings", func(): PausePage.settings(m)], ["tools", func(): PausePage.tools(m)], ["help", m.show_help], ["garage", m.show_garage], ["trailers", m.show_trailers], ["own trucks", func(): VehicleGarage.show(m)], ["log 0", func(): m.log_page = 0; m.show_log()], ["log 1", func(): m.log_page = 1; m.show_log()], ["log 2", func(): m.log_page = 2; m.show_log()], ["log 3", func(): m.log_page = 3; m.show_log()], ["log 4", func(): m.log_page = 4; m.show_log()], ["dev 0", func(): DevTools._all = 0; m.show_dev()], ["dev 1", func(): DevTools._all = 1; m.show_dev()], ["dev 2", func(): DevTools._all = 2; m.show_dev()], ["import", func(): PacksPage.show_import(m)], ["combine", func(): CombinePage.show(m)]]: q[1].call(); bad.append_array(await messy(q[0] + " " + truck))
		main.save.truck = "ridgeback"; main.respawn_truck(true); main.net.haul.buy_for_test(); main.net.haul.leave_it = true; main.net.haul.pick("homesteader"); main.save.truck = "homesteader"; main.respawn_truck(true); m.show_garage(); bad.append_array(await messy("garage, one outside")); main.net.haul.put_away(); main.save.truck = "ridgeback"; main.respawn_truck(true)
		main.net.host(); for k in 5: main.net.players[100 + k] = {"name": "WWWWWWWWWWWWWWWW", "truck": "yj_no_roll", "up": {}, "paint": 0, "tag": "t%d" % k, "card": ""}
		m.show_together(); bad.append_array(await messy("hosting")); main.trail = 1; main.gates = main.gates_of(1); main.gate = 0; m.show_pause(); bad.append_array(await messy("pause, hosting on a trail")); main.net.leave(); main.end_trail()
		ok("every page fits, %s" % ("controller" if pad else "keyboard"), bad.is_empty(), "%d\n   %s" % [bad.size(), "\n   ".join(bad.slice(0, 60))])
	m.show_pause(); m.back(); var haul: Haul = main.net.haul; haul.leave_it = true; haul.pick("homesteader"); main.save.truck = "homesteader"; main.respawn_truck(true); await secs(0.5); haul.mine.follow(main.truck); haul.parked.place(main.truck.global_position + Vector3(6, 0.3, 0), 0.0); haul.mine.ramps_down = true; await secs(0.5); var s := haul._hint(); var wide := ThemeDB.fallback_font.get_string_size(s, 0, -1, Hud.fit(s)).x
	ok("the longest line at the bottom is not cut off or over the dials", wide <= 864.0 and "hold" in s, "%.0f wide: %s" % [wide, s]); main.using_pad = false

# ---------- saves: old ones, damaged ones
func write(n: int, s: String) -> void: var f := FileAccess.open(main.path(n), FileAccess.WRITE); f.store_string(s); f.close()
func saves() -> void:
	var m: Menu = main.menu; var S := "ridgeback"
	var old := {
		"0.4": {"money": 1500, "truck": S, "owned": [S, "scout"], "up": {S: {"tires": 3, "engine": 1}}, "paint": {S: 2}, "found": ["Old Mill"], "crates": [1, 2], "trails": {"Timber Run": {"medal": 2, "time": 300.0}}, "damage": 0.2, "hour": 14.0},
		"0.8": {"money": 1500, "truck": "homesteader", "owned": [S, "homesteader"], "up": {S: {"lift": 1}}, "paint": {}, "found": [], "crates": [], "trails": {}, "damage": 0.0, "hour": 9.0, "kits": 2, "cans": 0, "fuel": {S: 0.4}},
		"0.10": {"money": 9, "truck": S, "owned": [S, "xj"], "up": {}, "paint": {}, "found": [], "crates": [], "trails": {}, "damage": 0.0, "hour": 23.0, "kits": 2, "cans": 0, "fuel": {}, "trailer": {"own": true, "hitched": true, "loaded": true, "spot": [0, 0.8, 0, 0, 0, 0, 1]}, "parked": {"truck": "xj", "damage": 0.1}},
		"0.12": {"money": 9, "truck": S, "owned": [S], "up": {}, "paint": {}, "found": [], "crates": [], "trails": {}, "sides": {main.side.list[0].name: 2}, "damage": 0.0, "hour": 9.0, "kits": 2, "cans": 0, "fuel": {}, "trailer": {}, "parked": {}, "recent": [["side", "x"]], "paid": [5], "jobs": {"side": 2}, "mastery": {S: 4}, "earned": 500, "flags": [], "board": []},
		"odd": {"money": "lots", "truck": 7, "owned": {}, "up": [1], "paint": {S: "red"}, "found": 3, "crates": null, "trails": {"Timber Run": 5}, "damage": null, "hour": "noon", "kits": [], "fuel": {S: "full"}, "trailers": [3, "none"], "parked": 4, "recent": [1], "paid": ["a"], "mastery": {S: null}, "earned": "x", "board": [4, {}], "jobs": {"side": "x"}, "sides": {"x": []}, "ways": {"x": 3}}}
	for k in old:
		write(0, JSON.stringify(old[k])); main.slot = 0; m.show_title(); m.show_saves(); m._open("title"); m._play_slot(0); await secs(1.0); var s: Dictionary = main.save; var full: Dictionary = main.fresh(); var bad := []
		for q in full: if not s.has(q) or typeof(s[q]) != typeof(full[q]) and not (s[q] is float and full[q] is int): bad.append("%s is %s" % [q, str(s.get(q)).left(30)])
		m.show_garage(); m.show_trailers(); for p in 5: m.log_page = p; m.show_log()
		m.show_map(); await frames(3); m.show_pause(); m.back(); main.store(); var again: Dictionary = main.peek(0); if int(again.money) != int(s.money): bad.append("money after saving %s" % again.money)
		if k != "odd" and int(s.money) != int(old[k].money): bad.append("money %s" % s.money)
		ok("a save from %s loads and plays" % k, bad.is_empty() and main.state == "play" and main.truck.wheels.size() == 4, str(bad)); m.show_title()
	# the PC goes off while the file is being written: half a file, or an empty one
	for cut in [0, 300]:
		main.slot = 0; main.new_game(); main.save.money = 7777; main.store(); main.save.money = 8888; main.store(); var whole := FileAccess.get_file_as_string(main.path(0)); write(0, whole.left(cut)); m.show_title()
		ok("a save cut off after %d letters still shows its progress" % cut, int(main.peek(0).money) in [7777, 8888], "$%d" % int(main.peek(0).money)); main.open_slot(0); ok("and loads", int(main.save.money) in [7777, 8888], "$%d" % int(main.save.money))
	main.delete_slot(0); ok("a deleted save is really gone", not main.used(0) and int(main.peek(0).money) == int(Pay.D.start), "$%d" % int(main.peek(0).money)); main.new_game()

# ---------- dev tools and what is one step back
func dev() -> void:
	var m: Menu = main.menu; main.new_game(); m._open("title"); m._go(); await secs(1.0); var haul: Haul = main.net.haul
	m.show_pause(); press("Tools"); press("Dev tools"); m.back(); ok("Dev tools goes back to Tools", m.page == "tools", m.page); m.back(); m.back(); main._key(KEY_F9); m.back(); ok("opened with F9 it goes back to driving", not m.is_open(), m.page)
	m.show_pause(); press("Tools"); press("Dev tools"); press("Pick a spot"); m.back(); ok("from its map back to Dev tools", m.page == "dev", m.page); if m.is_open(): press("Close")
	ok("Close closes it", not m.is_open(), m.page); if m.is_open(): m.page = ""; m.holder.queue_free(); m.holder = null; get_tree().paused = false
	m.show_pause(); press("Tools"); press("Dev tools"); press("Camp"); ok("jumping from it goes on driving", not m.is_open() and not get_tree().paused, m.page)
	# the No-Roll truck is parked outside, and we ask for it
	main.save.owned.append("yj_no_roll"); haul.leave_it = true; haul.pick("yj_no_roll"); main.save.truck = "yj_no_roll"; main.respawn_truck(true); await secs(0.5); haul.swap(); await secs(0.2); ok("two trucks outside", main.truck.id == "ridgeback" and haul.parked != null and haul.parked.id == "yj_no_roll")
	DevTools.drive(main, "yj_no_roll"); await secs(0.5); ok("there is only one of it", main.truck.id == "yj_no_roll" and (haul.parked == null or haul.parked.id != "yj_no_roll"), str(haul.parked)); if haul.parked: haul.put_away()
	# with a rescue truck or a load on our own trailer, and sitting on The Tiller
	main.save.money = 99999; haul._make_mine("tiller" if Trailer.TRAILERS.has("tiller") else Trailer.TRAILERS.keys()[2]); await secs(1.0); var p: Vector3 = haul.seat_at(haul.mine) if haul.mine.spec.has_seat else haul.mine.global_position; main.truck.place(Vector3(p.x + 4.0, main.world.height(p.x + 4.0, p.z) + 1.0, p.z), 0.0); await secs(1.5); var sat: bool = haul.sit_key(); await secs(0.5); var on: bool = haul.seat != null
	DevTools.jump(main, main.pt(2, 40), 0.0); await secs(0.5); ok("teleporting off The Tiller", haul.seat == null and Jobs.flat(main.truck.global_position, main.pt(2, 40)) < 20.0 and not main.truck.handbrake or not on, "%s %s" % [sat, on])
	# nothing jumps when the garage closes
	var worst := 0.0; var note := ""
	for id in Truck.TRUCKS:
		for lv in [0, 9]:
			main.save.truck = id; main.save.up[id] = {}; for k in Truck.UPGRADES: main.save.up[id][k] = mini(lv, Truck.UPGRADES[k].costs.size())
			m.show_garage(); main.respawn_truck(true); await frames(3); var y: float = main.truck.global_position.y; m.back(); var most := 0.0
			for k in 200: await get_tree().physics_frame; most = maxf(most, absf(main.truck.global_position.y - y))
			if most > worst: worst = most; note = "%s %d" % [id, lv]
	ok("closing the garage moves no truck", worst < 0.12, "%.2f m, %s" % [worst, note]); main.save.truck = "ridgeback"; main.respawn_truck(true)
	# every way to stop the game
	main.save.money = 1212; main.slot = 0; m.show_pause(); main._notification(NOTIFICATION_WM_CLOSE_REQUEST); ok("closing the window on the pause page saves", int(main.peek(0).money) == 1212); m.back()

# ---------- two players
## The whole game twice in one program, each with its own world and its own network: -- --qa2=both --real
static var second := false
static var left := 1
static func second_game(main: Node) -> Node:
	second = true; var v := SubViewport.new(); v.name = "Two"; v.own_world_3d = true; v.size = Vector2i(1600, 900); v.render_target_update_mode = SubViewport.UPDATE_DISABLED; main.get_tree().root.add_child(v); main.get_tree().set_multiplayer(MultiplayerAPI.create_default_interface(), v.get_path())
	var m2: Node = load("res://main.tscn").instantiate(); m2.name = main.name; v.add_child(m2); m2.slot = 9; return m2
func both() -> void:
	left = 2; var m2 := second_game(main); await secs(1.0); var q := QaTest.new(); q.main = m2; q.bot = m2.bot; m2.add_child(q); q.duo.call_deferred(false, "127.0.0.1:%d" % Net.PORT); duo(true, "")
func duo(host: bool, address: String) -> void:
	who = "Host: " if host else "Ben:  "; var net: Net = main.net; var m: Menu = main.menu; var haul: Haul = net.haul; main.settings.name = "Sam" if host else "Ben"; main.new_game(); main.save.owned = Truck.TRUCKS.keys(); main.jobs.quiet = true
	var until := func(f: Callable, s: float) -> bool: return await bot.until(f, s)
	var stage := [0]; var sync := func() -> void: stage[0] += 1; net.rpc("_test_step", stage[0]); var in_time: bool = await bot.until(func(): return net.test_step >= stage[0], 90.0); if not in_time: ok("step %d together" % stage[0], false); await secs(0.4)
	var put := func(x: float, z: float) -> void: main.truck.place(Vector3(x, main.world.height(x, z) + 1.0, z), PI)
	var there := func() -> bool: return net.on and net.ghosts.size() == 1 and net.ghosts.values()[0].visible
	var meet := func() -> bool:
		if not host:
			for k in 200:
				net.join(address); if await until.call(func(): return net.on or net.joining <= 0.0, 20.0) and net.on: break
		return await until.call(there, 1300.0)
	m._open("title"); m._go()
	if host: net.host()
	ok("both are in", await meet.call()); var other: int = net.ghosts.keys()[0]; var g := func() -> Truck: return net.ghosts.get(other)
	# dev tools: money is only mine, a swap and a jump are seen by the friend
	await sync.call(); var had := int(main.save.money); if host: DevTools.money(main, 10000)
	await secs(1.0); ok("money goes to one player only", int(main.save.money) == had + (10000 if host else 0), "$%d" % int(main.save.money)); await sync.call()
	if not host: put.call(60, -118); await secs(1.0); DevTools.drive(main, "yj_no_roll")
	await secs(2.0); ok("the friend sees the No-Roll truck", (g.call().id if host else main.truck.id) == "yj_no_roll"); await sync.call(); if not host: DevTools.jump(main, main.pt(2, 60), 0.0)
	await secs(2.0); ok("and where it went", Jobs.flat((g.call() if host else main.truck).global_position, main.pt(2, 60)) < 20.0); await sync.call()
	# a trailer with the friend on it
	if host: main.save.money = 99999; haul._make_mine("car_hauler"); put.call(60, -118); await secs(1.0); haul.mine.follow(main.truck); haul.tell()
	await until.call(func(): return haul.trailers().size() == 1, 10.0); await secs(1.5); ok("one trailer", haul.trailers().size() == 1)
	var strap := func() -> void: haul._strap(haul.mine, other, Transform3D(Basis.IDENTITY, Vector3(0, haul.mine.top + main.net.ghosts[other].stands() - 0.05, 0.1))); haul.tell()
	if host: strap.call()
	ok("strapped", await until.call(func(): return haul.rider(haul.trailers()[0]) == (g.call() if host else main.truck), 6.0)); await sync.call()
	if not host: await secs(1.0); var p0: Vector3 = main.truck.global_position; DevTools.jump(main, main.pt(4, 60), 0.0); await secs(0.5); ok("no teleport off a friend's trailer", haul.riding() and main.truck.global_position.distance_to(p0) < 2.0, "riding %s, moved %.2f m, trailer %s" % [haul.riding(), main.truck.global_position.distance_to(p0), haul.trailers()[0].linear_velocity if haul.trailers().size() > 0 else null])
	await sync.call(); if host: DevTools.jump(main, main.pt(2, 90), 0.0)
	await secs(2.0); ok("a teleport brings trailer and friend", Jobs.flat(main.truck.global_position, main.pt(2, 90)) < 35.0 and Jobs.flat(g.call().global_position, main.pt(2, 90)) < 35.0 and haul.rider(haul.trailers()[0]) != null, "%.0f and %.0f m" % [Jobs.flat(main.truck.global_position, main.pt(2, 90)), Jobs.flat(g.call().global_position, main.pt(2, 90))]); await sync.call()
	if host: DevTools.jump(main, DevTools._camp(main), PI)
	await secs(2.0); await sync.call()
	# the friend opens the garage while strapped on: new paint, a part, another truck
	if not host: m.show_garage(); main.save.paint[main.save.truck] = 2; main.respawn_truck(true); m.back(); await secs(1.5); ok("the garage takes us off the trailer", not haul.riding() and not main.truck.freeze)
	else: await secs(2.5); ok("and the owner's trailer is empty", haul.mine.load == 0); ok("the new paint is seen", g.call().paint == main.PAINTS[2])
	await sync.call(); if not host: Shop.put(main.save, main.save.truck, "lift", 2); main.respawn_truck(true)
	await secs(1.5); if host: ok("the lift is seen", int(g.call().up.get("lift", 0)) == 2 and g.call().wheels.size() == 4)
	await sync.call(); if not host: haul.pick("xj"); main.save.truck = "xj"; main.respawn_truck(true); await secs(1.0); put.call(66, -112)
	await secs(2.0); if host: ok("the other truck is seen", g.call().id == "xj")
	# the owner brings out another trailer, and straps the friend on again
	await sync.call(); if host: main.save.trailers = ["car_hauler", "lowboy"]; haul.bring_out("lowboy"); await secs(0.5); put.call(60, -118); await secs(0.5); haul.mine.follow(main.truck); haul.tell()
	await secs(2.0); await sync.call(); if host: strap.call()
	await secs(2.0); ok("strapped on the other trailer, on both screens", haul.rider(haul.trailers()[0]) == (g.call() if host else main.truck) and (host or main.truck.freeze), "number %d" % haul.trailers()[0].serial); await sync.call()
	# the friend goes to the main menu from the trailer, drives on, and joins again
	if not host:
		main.save.money = 5150; m.show_pause(); press("Main menu"); ok("Main menu asks once while friends are there", net.on and m.page == "pause"); press("Press again"); await secs(1.0)
		ok("the title, alone, saved", m.page == "title" and main.state == "title" and not net.on and int(main.peek(main.slot).money) == 5150 and net.ghosts.is_empty() and haul.trailers().is_empty()); ok("on our own wheels", not main.truck.freeze and main.truck.global_basis.y.y > 0.8 and main.truck.global_position.y - main.world.height(main.truck.global_position.x, main.truck.global_position.z) < 2.0)
		press("Keep driving"); await secs(1.0); main.truck.handbrake = false; ok("Keep driving drives on", main.state == "play" and not get_tree().paused and int(main.save.money) == 5150)
	else: ok("the friend is gone, and the trailer empty", await until.call(func(): return net.ghosts.is_empty(), 20.0) and haul.mine.load == 0 and net.players.size() == 1)
	if host: net.test_step = 0
	stage[0] = 0; net.test_step = 0; ok("in again", await meet.call()); other = net.ghosts.keys()[0]; await sync.call(); ok("trailer and truck are there again", haul.trailers().size() == 1 and there.call())
	# one of us was on a trail alone when the group starts another one
	if host: if haul.mine.tow: haul.mine.unhitch(); haul.tell()
	await sync.call()
	if host: DevTools.jump(main, main.pt(3, 12), 0.0); main.begin_trail(3); await secs(0.5)
	await sync.call(); if not host: main.truck.place(main.starts[1] + Vector3.UP, 0.0); await secs(0.5); net.press(main.near_start())
	await until.call(func(): return net.run.state == "gather", 10.0); await secs(0.5); if host: net.press(-1)
	await until.call(func(): return net.run.state == "go", 15.0); await secs(1.0); ok("both are on the group's trail", main.trail == 1 and net.racing() and main.gates == main.gates_of(1), "trail %d" % main.trail); await sync.call()
	# through all the gates, paid in full, both of us
	var ride := func() -> void:
		var stop := Time.get_ticks_msec() + 90000
		while main.trail >= 0 and Time.get_ticks_msec() < stop:
			if net.racing() and not net.run.here.has(net.me()): main.truck.place(main.rp(main.trail, main.gates[main.gate]) + Vector3.UP * 1.2, 0.0)
			await secs(0.4)
	var info: Dictionary = main.world.data.trails[1]; var cash := int(main.save.money); await ride.call(); await secs(1.0); ok("both get gold and money", Pay.medal_of(main.save, info.name, false) == 3 and int(main.save.money) > cash and Pay.medal_of(main.save, info.name, true) == 0, "+$%d medal %d" % [int(main.save.money) - cash, Pay.medal_of(main.save, info.name, false)]); await sync.call()
	# the other way, started from the far end
	cash = int(main.save.money); var far: Vector3 = main.pt(1, info.pts.size() - 6); if not host: main.truck.place(far + Vector3.UP, 0.0); await secs(0.5); net.press(main.near_start())
	await until.call(func(): return net.run.state == "gather", 10.0); await secs(0.5); if host: net.press(-1)
	await until.call(func(): return net.run.state == "go", 15.0); await secs(1.0); ok("both drive it backward", main.rev and main.trail == 1 and Jobs.flat(main.truck.global_position, far) < 60.0); await ride.call(); await secs(1.0); ok("and it is done both ways", Pay.both_done(main.save, info.name) and int(main.save.money) > cash, "+$%d" % (int(main.save.money) - cash)); await sync.call()
	# the friend teleports out of a run, and is not pulled back
	if host: main.truck.place(main.starts[2] + Vector3.UP, 0.0); await secs(0.5); net.press(main.near_start())
	await until.call(func(): return net.run.state == "gather", 10.0); await secs(0.5); if not host: net.press(-1)
	await until.call(func(): return net.run.state == "count", 15.0); await secs(2.7); if not host: DevTools.jump(main, main.pt(5, 60), 0.0)
	await secs(3.0)
	if not host: ok("jumping out of the countdown stays out", main.trail < 0 and not net.in_run() and Jobs.flat(main.truck.global_position, main.pt(5, 60)) < 40.0, "%.0f m" % Jobs.flat(main.truck.global_position, main.pt(5, 60)))
	else: ok("the other one drives on alone", main.trail == 2 and net.run.who == [1])
	await sync.call()
	# the friend goes to the main menu in the middle of a run, and comes back: not on the trail until they say so
	if not host: main.truck.place(main.starts[2] + Vector3.UP, 0.0); await secs(0.5); net.press(main.near_start()); ok("joins the run late", await until.call(func(): return main.trail == 2, 10.0)); await secs(1.0); m.show_pause(); press("Main menu"); press("Press again"); await secs(1.0); ok("Main menu ends the trail", main.trail < 0 and main.state == "title"); press("Keep driving"); await secs(0.5)
	else: await until.call(func(): return net.run.who.size() == 2, 20.0); ok("alone on the trail again", await until.call(func(): return net.ghosts.is_empty() and net.run.who == [1], 30.0) and main.trail == 2)
	stage[0] = 0; net.test_step = 0; ok("in a third time", await meet.call()); other = net.ghosts.keys()[0]; await sync.call(); await secs(1.0); if not host: ok("who left the trail is not put back on it", main.trail < 0, "trail %d" % main.trail)
	if host: main.quit_trail()
	elif main.trail >= 0: main.quit_trail()
	await secs(1.0); await sync.call()
	# a twist that only the friend drives
	if host: main.jobs.board.append(JobLibrary.clean({"id": 4242, "type": "twist", "kind": "night", "at": Jobs.arr(main.starts[0]), "to": Jobs.arr(main.starts[0]), "from": "", "dest": main.world.data.trails[0].name, "par": 3.0, "stars": 1, "seed": 1, "step": 0, "helps": 0, "assist": false, "done": false, "who": [], "eyes": [], "conds": ["night"], "data": {"trail": 0}})); main.jobs.board[-1].age = main.jobs.now; main.jobs.share()
	ok("the twist is on both boards", await until.call(func(): return not main.jobs.twist_on(0).is_empty(), 5.0))
	if not host: main.jobs.track(4242); await secs(0.6); main.truck.place(main.starts[0] + Vector3.UP, 0.0); await secs(0.5); net.press(main.near_start()); await secs(0.6); net.press(-1); await until.call(func(): return main.trail == 0, 15.0); ok("by night", main.twist == "night"); await ride.call(); await secs(1.0)
	await sync.call(); ok("a twist the friend finished is off the board", main.jobs.twist_on(0).is_empty()); await sync.call()
	# the host goes to the main menu while the friend is in the garage
	if host: await secs(1.0); main.to_title(); await secs(1.0); ok("the host is at the title", main.state == "title" and not net.on)
	else:
		main.to_camp(); await secs(0.5); m.show_garage(); ok("the friend plays on alone", await until.call(func(): return not net.on, 20.0) and main.state == "play" and main.net.ghosts.is_empty() and haul.trailers().is_empty()); await secs(0.5); ok("the open garage stops the game now", get_tree().paused and m.page == "garage"); m.back(); await secs(0.5); ok("and goes on after it", main.truck.global_basis.y.y > 0.9 and not get_tree().paused)
	await secs(2.0); print(who, "QA2 DONE ", fails, " failed"); left -= 1; if left <= 0: get_tree().quit()

# ---------- an evening in one go
func long() -> void:
	var m: Menu = main.menu; main.new_game(); m._open("title"); m._go(); main.jobs.quiet = true; await secs(1.0); var count := func() -> Array: return [int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT)), OS.get_static_memory_usage() / 1048576]
	var round_ := func() -> void:
		for q in [m.show_pause, m.show_garage, m.show_trailers, m.show_log, m.show_help, m.show_sound, m.show_triggers, m.show_dev, m.show_map, m.show_maps]: q.call(); await frames(2)
		m._open("pause"); m.back(); main.respawn_truck(true); DevTools.jump(main, main.pt(1, 40), 0.0); await frames(2); main.net.host(); main.menu.show_together(); await frames(2); main.to_title(); await frames(2); m._go(); main.begin_trail(1); await frames(2); main.quit_trail(); await frames(2)
	for k in 3: await round_.call()
	var a: Array = count.call(); for k in 25: await round_.call()
	var b: Array = count.call(); ok("nothing piles up", b[0] - a[0] < 20 and b[1] - a[1] < 5 and b[2] - a[2] < 250 and b[3] - a[3] < 25, "nodes, left over, objects, MB: %s then %s" % [str(a), str(b)])
