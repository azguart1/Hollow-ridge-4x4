class_name BigPlayTest
extends Node
## Playing on the big map: -- --bigplay runs all checks (--only=save,places,camp,jobs,do,map,trails,mode for some of them).
## -- --bigplay=spots drives up to every hill spot. -- --bigplay=drive (with a window, at real speed) drives down roads with objectives going on and counts slow frames. -- --bigplay=FOLDER (without --headless) saves pictures.
## Two games: -- --bigplay=host --port=N, wait for READY, then -- --bigplay=join --port=N. The second one starts on the normal map and has to be moved.
var main
var bot: TestDriver
var bad := 0
var w: World
func ok(nm: String, good: bool, note := "") -> void:
	if not good: bad += 1
	print("CHECK %s %s  %s" % ["ok  " if good else "FAIL", nm, note])
func ticks(k: int) -> void: for i in k: await get_tree().physics_frame
func frames(k: int) -> void: for i in k: await get_tree().process_frame
func soon(f: Callable, secs: float) -> bool:
	var stop := Time.get_ticks_msec() + int(secs * 1000)
	while Time.get_ticks_msec() < stop:
		if f.call(): return true
		await get_tree().process_frame
	return f.call()
func want(p: String) -> bool: return bot.arg("only") == "" or p in bot.arg("only").split(",")
func finish(nm: String) -> void: print("%s DONE %d bad" % [nm, bad]); get_tree().quit(int(bad > 0))
func idle() -> void: var t: Truck = main.truck; t.throttle = 0.0; t.brake = 0.0; t.steer_in = 0.0; t.handbrake = false; t.winching = false
static func flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()

func run(how: String) -> void:
	w = main.world
	if how in ["host", "join", "hostsmall", "joinbig"]: await duo(how); return
	if how == "normal": main.menu._go(); bot.active = true; main.jobs.quiet = true; await soon(func(): return main.jobs.known(), 200.0); ok("the normal map still has its mud", w.mud.thick(-323.0, 39.0) + w.mud.thick(-333.98, 41.27) > 0.1 and w.mud.blocks.size() > 500); ok("and its places, trails and rocks", w.data.landmarks.size() > 12 and main.side.list.size() == 52 and main.obstacles.data.rocks.size() > 10000 and JobLibrary.SPOTS.has("porch")); range_(); finish("NORMAL"); return
	if not w is BigWorld or w.bare: print("CHECK FAIL no big map to play on"); print("BIGPLAY DONE 1 bad"); get_tree().quit(1); return
	print("Loading, ms: ", w.took if w is BigWorld else {}); print("Memory %d MB, picture memory %d MB" % [OS.get_static_memory_usage() / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
	if how == "spots": main.menu._go(); await spots(); return
	if how == "drive": await cruise(); return
	if how != "1": await pictures(how); return
	if want("save"): saves()
	main.menu._go(); bot.active = true; main.jobs.quiet = true; await frames(3)
	if want("places"): await places()
	if want("camp"): await camp()
	if want("jobs"): await jobs()
	if want("do"): await do()
	if want("map"): await pages()
	if want("trails"): await trails()
	finish("BIGPLAY")

# ---------- the save
func saves() -> void:
	var plain: Dictionary = main.fresh(); var old := plain.duplicate(true); old.erase("maps"); old.money = 5150; old.found = ["Fire Lookout"]; old.crates = [3.0, 7.0]; old.trails = {"Timber Run": {"medal": 3, "time": 99.0}}; old.sides = {"Lazy Dog": 2}; old.ways = {"Lazy Dog": {"on": 1, "back": 1}}; old.board = [{"id": 5}]; old.trailer = {"own": true}; old.parked = {"truck": "xj"}; old.flags = ["porch"]; old = JSON.parse_string(JSON.stringify(old))
	var read := func(d: Dictionary, map: String) -> Dictionary: var s: Dictionary = JSON.parse_string(JSON.stringify(d)); MapSave.enter(s, map, plain); return s
	var same := func(a, b) -> bool: return JSON.stringify(a, "", true) == JSON.stringify(b, "", true)
	var a: Dictionary = read.call(old, ""); var back := MapSave.disk(a, ""); ok("an old save on the normal map comes back the same", MapSave.KEYS.all(func(k): return same.call(back[k], old[k])) and back.money == 5150 and not back.has(MapSave.HOME))
	var b: Dictionary = read.call(old, "bigx"); ok("on another map its things start empty, money stays", b.found == [] and b.trails == {} and b.board == [] and b.parked == {} and b.money == 5150)
	b.found.append("Mesa Tower"); b.crates.append(1); b.money += 400; b.sides["New"] = 1; b.up = {"ridgeback": {"lift": 1}}; var d := MapSave.disk(b, "bigx"); ok("the normal map's things are not touched", MapSave.KEYS.all(func(k): return same.call(d[k], old[k])) and d.money == 5550 and d.up.ridgeback.lift == 1 and not d.has(MapSave.HOME)); ok("writing does not change what we play with", b.found == ["Mesa Tower"] and b.has(MapSave.HOME))
	var c: Dictionary = read.call(d, "bigx"); ok("and the other map's come back", c.found == ["Mesa Tower"] and c.crates.size() == 1 and c.sides.New == 1); var n: Dictionary = read.call(d, ""); ok("back on the normal map: its own, with the new money", n.found == ["Fire Lookout"] and n.sides == {"Lazy Dog": 2.0} and n.money == 5550 and n.maps.bigx.found == ["Mesa Tower"])
	n.found.append("Radio Mast"); var c2: Dictionary = read.call(MapSave.disk(n, ""), "bigx"); ok("maps do not mix after going back and forth", c2.found == ["Mesa Tower"] and MapSave.disk(c2, "bigx").found.size() == 2); var third: Dictionary = read.call(MapSave.disk(c2, "bigx"), "other"); ok("a third map starts empty and keeps the second", third.found == [] and MapSave.disk(third, "other").maps.bigx.found == ["Mesa Tower"])
	for q in [["maps", 5], ["maps", {"bigx": "no", "": {}, "y": {"found": 7, "trails": []}}]]: var e := old.duplicate(true); e[q[0]] = q[1]; var x: Dictionary = read.call(e, "y"); if not (x.found == [] and x.trails == {} and x.money == 5150 and MapSave.disk(x, "y").found == ["Fire Lookout"]): ok("a damaged list of maps does no harm", false, str(q))
	ok("damaged lists of maps do no harm", true)
	# through the real file
	var f := FileAccess.open(main.path(0), FileAccess.WRITE); f.store_string(JSON.stringify(old)); f.close(); main._load(); ok("an old file opens on the big map", int(main.save.money) == 5150 and main.save.found == [] and main.save.has(MapSave.HOME)); main.save.found.append(w.data.landmarks[0].name); main.save.money = 777; main.truck.damage = 0.0; main.store()
	var g: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(main.path(0))); ok("the file keeps both", g.found == ["Fire Lookout"] and g.trails.has("Timber Run") and g.maps[main.map_id].found == [w.data.landmarks[0].name] and int(g.money) == 777 and g.parked.truck == "xj" and not g.has(MapSave.HOME)); var p: Dictionary = main.peek(0); ok("the saves page counts this map", p.found.size() == 1 and p.trails.is_empty())
	main.new_game(); ok("a new game starts clean", main.save.found.is_empty() and int(main.save.money) == int(Pay.D.start))

# ---------- places
func places() -> void:
	var by := {}; var wrong := []; var P: Dictionary = JobLibrary.PLACES.landmarks; var road := func(p: Vector3) -> float:
		var best := 1e9
		for r in w.roads(): for q in r.pts: best = minf(best, Vector2(q[0] - p.x, q[2] - p.z).length())
		return best
	for l in w.data.landmarks:
		var p := Vector3(l.pos[0], l.pos[1], l.pos[2]); var r: String = w.region_at(p); by[r] = by.get(r, 0) + 1; var most := 0.0
		for k in 8: most = maxf(most, absf(w.height(p.x + cos(k * TAU / 8) * 5.0, p.z + sin(k * TAU / 8) * 5.0) - w.height(p.x, p.z)))
		if l.kind != "dock" and (w.water_depth(p) > 0.0 or most > 3.0) or road.call(p) < 14.0 or not P.has(l.name) or w.trees_at(p, 6.0): wrong.append("%s %.1f %.0f" % [l.name, most, road.call(p)])
	ok("places stand dry, level and off the road", wrong.is_empty(), str(wrong)); ok("every region has one or more", by.size() == 12 and w.data.landmarks.size() >= 18, str(by)); ok("their names are not used on the normal map", not w.data.landmarks.any(func(l): return l.name in ["Fire Lookout", "Radio Mast", "Hunter's Camp", "Old Trapper's Cabin"])); ok("all of them stand in the world", w.landmark_nodes.size() == w.data.landmarks.size() and w.crate_nodes.size() == w.data.crates.size() and w.crate_nodes.size() > 25)
	var l: Dictionary = w.data.landmarks[2]; var m0 := int(main.save.money); main.look.jump(l.pos[0] + 12.0, l.pos[2]); await soon(func(): return main.save.found.has(l.name), 3.0); ok("finding one pays once", main.save.found.has(l.name) and int(main.save.money) == m0 + int(Pay.D.place), l.name); await ticks(120); ok("the truck stands there on solid ground", absf(main.truck.global_position.y - w.height(main.truck.global_position.x, main.truck.global_position.z)) < 2.5)
	var c: Node3D = w.crate_nodes[4]; m0 = int(main.save.money); main.truck.place(c.position + Vector3(2.5, 1.2, 0), 0.0); await ticks(30); ok("a crate pays once", int(main.save.money) == m0 + int(Pay.D.crate) and not c.visible)

# ---------- camp
func camp() -> void:
	idle(); main.save.money = 5000; main.save.up = {}; main.respawn_truck(true); await ticks(240); var t: Truck = main.truck; var p := t.global_position; await ticks(240); ok("sits still at camp", t.global_position.distance_to(p) < 0.05 and main.at_camp() and t.global_basis.y.y > 0.97); main.menu.show_garage(); ok("the garage opens", main.menu.page == "garage"); main.menu.back()
	var q: Vector3 = main.upkeep.pump(); t.fuel = 0.2; t.place(Vector3(q.x - 3.0, w.height(q.x - 3.0, q.z + 3.0) + 1.2, q.z + 3.0), PI); await ticks(200); ok("the pump works", main.upkeep.can_do("pump"), "%.1f m" % flat(t.global_position, q)); t.fuel = 1.0
	main.save.money = 60000; var h: Haul = main.net.haul; h.buy_for_test(); await ticks(300); ok("the trailer stands at camp", h.mine != null and flat(h.mine.global_position, Vector3(w.data.camp[0], 0, w.data.camp[2])) < 30.0 and h.mine.global_basis.y.y > 0.95 and absf(h.mine.global_position.y - w.height(h.mine.global_position.x, h.mine.global_position.z)) < 2.0)
	main.save.owned.append("homestead" if Truck.TRUCKS.has("homestead") else Truck.TRUCKS.keys()[1]); h.leave_it = true; h.pick(main.save.owned[-1]); main.save.truck = main.save.owned[-1]; main.respawn_truck(true); await ticks(300); ok("a second truck stands there too", h.parked != null and h.parked.global_basis.y.y > 0.95 and absf(h.parked.global_position.y - w.height(h.parked.global_position.x, h.parked.global_position.z)) < 2.0)
	main.look.jump(900.0, -300.0); await ticks(400); ok("and does not fall through while we are far away", absf(h.parked.global_position.y - w.height(h.parked.global_position.x, h.parked.global_position.z)) < 2.0 and absf(h.mine.global_position.y - w.height(h.mine.global_position.x, h.mine.global_position.z)) < 2.0); main.new_game(); await ticks(60)

# ---------- objectives
func jobs() -> void:
	var J: Jobs = main.jobs; var t0 := Time.get_ticks_msec(); J.now = 0.0; var there := await soon(func(): return J.known(), 120.0); ok("the places are known", there, "%d stops after %.1f s" % [J.stops.size(), (Time.get_ticks_msec() - t0) / 1000.0])
	var P: int = JobLibrary.PLACES.posts.size() + JobLibrary.PLACES.landmarks.values().filter(func(l): return l.stop).size(); ok("every stop has a spot", J.stops.size() == P, "%d of %d" % [J.stops.size(), P])
	var g := J.ground; var far := 0
	for id in J.stops: far += int(g.reach(J.stops[id].at) and not w.trees_at(J.stops[id].at, 4.0))
	ok("stops can be driven to, clear of trees", far == J.stops.size())
	var r := range_(); var seen: Dictionary = r[0]; var pays: Array = r[1]; var slow: float = r[2]; ok("there is something to do from everywhere", r[3] < 7, "%d times nothing" % r[3])
	ok("four kinds of objectives come up", seen.has("rescue") and seen.has("supply") and seen.has("reach") and seen.has("scout")); ok("pay stays in bounds", pays[0][0] >= 50 and pays[-1][0] <= 4500); ok("looking for one is quick", slow < 900.0, "%.0f ms" % slow)
## What comes up and what it pays, from many spots. -- --bigplay=normal prints the same for the normal map, to compare.
func range_() -> Array:
	var J: Jobs = main.jobs; var g := J.ground
	var seen := {}; var pays := []; var slow := 0.0; var rng := RandomNumberGenerator.new(); var none := 0; var froms := [Vector3(w.data.camp[0], 0, w.data.camp[2])]
	for r in (w.info.regions if w is BigWorld else []): froms.append(Vector3(r.at[0], 0, r.at[1]))
	for k in int(bot.arg("seeds")) if bot.arg("seeds") != "" else 130:
		rng.seed = k; var from: Vector3 = g.on(froms[k % froms.size()].x, froms[k % froms.size()].z); var u := Time.get_ticks_usec(); var j := J.fresh_one(rng, from); slow = maxf(slow, (Time.get_ticks_usec() - u) / 1000.0)
		if j.is_empty(): none += 1; continue
		seen[j.type] = seen.get(j.type, 0) + 1; pays.append([J.quote(j), j.type, snappedf(j.par, 0.1), roundi(flat(Jobs.vec(j.at), from))])
	pays.sort(); var by := {}
	for p in pays: by[p[1]] = by.get(p[1], []) + [p[0] / maxf(p[2], 0.1)]
	for k in by: print("  %s: $%d a par minute" % [k, by[k].reduce(func(a, b): return a + b, 0.0) / by[k].size()])
	print("  kinds ", seen, "  pay from ", pays[0], " middle ", pays[pays.size() / 2], " to ", pays[-1], "  longest search %.0f ms" % slow)
	return [seen, pays, slow, none]

# ---------- doing them
## An objective of one kind close to here.
func make(type: String, kind := "", from := Vector3.INF) -> Dictionary:
	var J: Jobs = main.jobs; var rng := RandomNumberGenerator.new(); J._last = []
	for k in 200: rng.seed = 500 + k; var j := J.offer(type, main.truck.global_position if from == Vector3.INF else from, 250.0, 1100.0, rng); if not j.is_empty() and (kind == "" or j.kind == kind): return j
	return {}
func put(p: Vector3, off := Vector3.ZERO) -> void: idle(); main.truck.place(Vector3(p.x + off.x, w.height(p.x + off.x, p.z + off.z) + 1.0, p.z + off.z), 0.0, w.normal(p.x + off.x, p.z + off.z)); await ticks(150)
func do() -> void:
	var J: Jobs = main.jobs; main.new_game(); J.quiet = true; await soon(func(): return J.known(), 120.0); J.wipe(); main.to_camp(); await ticks(60); main.save.cans = 3; main.save.kits = 3
	var j := make("supply"); J.add(j, false); if j.is_empty() or JobLibrary.CARGO[j.data.cargo].trailer: ok("a supply run", false, str(j)); return
	var m0 := int(main.save.money); var pay := J.quote(j); await put(Jobs.vec(j.at)); J.press(); await ticks(30); var L: JobSupply = J.of(j); ok("the load gets on the truck", L.mine_(J.job(j.id)) > 0, J.hint()); await put(Jobs.vec(j.to)); J.press(); await ticks(60); ok("a supply run pays", int(main.save.money) >= m0 + pay * 0.8, "$%d for %.1f minutes" % [int(main.save.money) - m0, j.par]); J.wipe()
	j = make("rescue", "fuel"); J.add(j, false); m0 = int(main.save.money); await ticks(200); var v: Victim = J.victims[j.data.vic]; var at := v.global_position; ok("the stranded truck stands on the ground", absf(at.y - w.height(at.x, at.z)) < 2.0 and v.global_basis.y.y > 0.8, "%.0f m away" % flat(at, main.truck.global_position))
	await put(at, Vector3(4.5, 0, 0)); main.upkeep.step(0.1, false, false)
	for k in 600: main.upkeep.step(1.0 / 60.0, false, true); await get_tree().process_frame; if int(main.save.money) > m0: break
	ok("a rescue pays", int(main.save.money) > m0, "+$%d" % (int(main.save.money) - m0)); J.wipe(); J.fell()
	j = make("rescue", "stuck"); if not j.is_empty(): J.add(j, false); await ticks(400); v = J.victims[j.data.vic]; ok("a stuck one too", absf(v.global_position.y - w.height(v.global_position.x, v.global_position.z)) < 2.0); J.wipe()
	j = make("reach"); J.add(j, false); m0 = int(main.save.money); if ok_job("reach", j): await put(Jobs.vec(j.at)); J.press(); await ticks(60); ok("a flag pays and stays", int(main.save.money) > m0 and main.save.flags.has(j.dest), "+$%d %s" % [int(main.save.money) - m0, j.dest]); J.wipe()
	main.hour = 11.0; j = make("scout"); J.add(j, false); m0 = int(main.save.money); if ok_job("scout", j): await put(Jobs.vec(j.at)); J.press(); await ticks(60); ok("a photo pays", int(main.save.money) > m0, "+$%d" % (int(main.save.money) - m0)); J.wipe()
	j = make("rescue", "tow"); if ok_job("tow", j): var s := J.where(Jobs.vec(j.at)); ok("the radio can say where", s != "", s); J.add(j, false)
	j = make("supply"); J.add(j, false); main.bot.active = false; main.store(); var keep: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(main.path(0))); var n := J.board.size(); main._load(); J.load_board(); ok("objectives come back with the save", J.board.size() == n and n == 2 and keep.board.is_empty() and keep.maps[main.map_id].board.size() == 2, "%d" % J.board.size()); main.bot.active = true; J.wipe(); main.new_game()
func ok_job(nm: String, j: Dictionary) -> bool:
	if j.is_empty(): ok("there is one: " + nm, false)
	return not j.is_empty()

# ---------- pages, and the way between the maps
func pages() -> void:
	var m: Menu = main.menu
	for p in [m.show_map, m.show_garage, m.show_pause, m.show_log, m.show_help, m.show_dev, m.show_saves]: p.call(); await frames(3)
	for k in 5: m.log_page = k; m.show_log(); await frames(2)
	m.log_page = 0; m.show_pause(); m.back(); var has := func(s: String) -> bool: return m._buttons().any(func(b): return b.text.begins_with(s))
	main.to_title(); ok("the title offers playing, saves and the way back", has.call("Keep driving") or has.call("Start driving")); ok("and the normal map and playing together", has.call("Back to the normal map") and has.call("Play together") and has.call("Saves")); m._go(); main.waypoint = null; m.show_map(); await frames(2); m.map_rect.mark(Vector2(0.62, 0.4)); m.back(); ok("a click on the map sets a marker and does not take us there", main.waypoint != null and main.at_camp())
	main.look.jump(-300.0, 420.0); await ticks(200); main._key(KEY_P); ok("P draws a trail while playing", main.pen.on()); main._key(KEY_P); ok("and opens its page", m.page == "pen"); m.back(); main.pen.throw(); m.show_pause(); var low := 0.0; await frames(3)
	for b in m._buttons(): low = maxf(low, b.get_global_rect().end.y)
	ok("the pause menu fits", low < 812.0, "%.0f" % low); PausePage.tools(m); ok("Tools has the ways to draw", has.call("Draw a trail by driving it") and has.call("Drawing screen") and not has.call("Map editor")); m.back(); m.back(); main.to_camp(); await ticks(60)
	main.waypoint = null; var e := InputEventKey.new(); e.physical_keycode = KEY_F8; e.pressed = true; main._unhandled_input(e); ok("no flying while playing", not main.look.flying); ok("the drawing screen is there", main.roads != null); await main.roads.open(); ok("and opens", main.roads.on and main.state == "roads"); main.roads.close(); main.play(); await frames(3)
	main.truck.fuel = 0.5; await frames(5); ok("fuel counts here", main.truck.fuel <= 0.5); main.truck.fuel = 1.0
	var lake := Vector3(-250, 0, 2600); lake.y = w.height(lake.x, lake.z); main.truck.place(lake + Vector3.UP, 0.0); await ticks(700); ok("floods in the lake", main.truck.flooded); main.recover(); await ticks(240); ok("a tow brings it to a road", w.water_depth(main.truck.global_position) <= 0.05 and not main.truck.flooded and main.truck.global_basis.y.y > 0.8); main.to_camp(); await ticks(60)

# ---------- finished trails, when the map has some (--map=FOLDER)
func trails() -> void:
	var S: SideTrails = main.side; print("  %d side trails, %d big trails, %d rocks, %d logs, %d mud squares" % [S.list.size(), w.data.trails.size(), main.obstacles.data.rocks.size(), main.obstacles.data.fixed.size(), w.mud.blocks.size()])
	if S.list.is_empty(): ok("fine without any trails", S.count() == 0 and main.near_start() == -1); return
	await soon(func(): return main.signs.known and main.jobs.known(), 120.0); ok("who meets whom is known", main.signs.known); var a: Dictionary = S.list[0]; main.new_game(); main.jobs.quiet = true; main.jobs.wipe(); var m0 := int(main.save.money); main.truck.freeze = true
	for k in range(0, a.pts.size(), 2): main.truck.move_to = null; main.truck.global_position = S.point(0, k) + Vector3.UP; for q in 14: await get_tree().physics_frame
	main.truck.freeze = false; ok("riding one pays", main.save.sides.get(a.name, 0) == 1 and int(main.save.money) > m0, "%s +$%d" % [a.name, int(main.save.money) - m0]); var n := 0; var rng := RandomNumberGenerator.new()
	for k in 60: rng.seed = k; main.jobs._last = []; var i := k % S.list.size(); n += int(not main.jobs.offer("side", S.point(i, 0) + Vector3(200, 0, 0), 250.0, 1100.0, rng).is_empty())
	ok("objectives send us to them", n > 5, "%d of 60" % n); var o: Obstacles = main.obstacles
	if o.data.rocks.size() > 0: var r: Array = o.data.rocks[0]; main.truck.place(Vector3(r[1] + 9.0, w.height(r[1] + 9.0, r[3]) + 1.0, r[3]), 0.0); await ticks(20); ok("rocks are solid", _hits(Vector3(r[1], r[2], r[3])))
	if w.mud.blocks.size() > 0:
		var deep := 0.0
		for k in w.mud.blocks: for x in 8: for z in 8: deep = maxf(deep, w.mud.thick(k.x * 16.0 - w.half + x * 2, k.y * 16.0 - w.half + z * 2))
		ok("there is mud in the mud squares", deep > 0.05, "%.2f m" % deep)
	if w.data.mud_kinds.size() > 0: ok("thick puddles of the map stand full", w.mud.soups.size() > 0 and w.mud.soups.keys().all(func(k): var x: float = (k.x + 0.5) * World.S - w.half; var z: float = (k.y + 0.5) * World.S - w.half; return w.river.level_at(Vector3(x, 0, z)) >= w.mud.soups[k] - 0.001), "%d squares" % w.mud.soups.size())
	main.menu.show_map(); await frames(3); ok("the map draws them", main.menu.map_rect._lines.size() == main.signs.trails.size()); main.menu.back(); main.new_game()
func _hits(p: Vector3) -> bool: var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 5.0, p - Vector3.UP * 0.5, 1); var r := w.get_world_3d().direct_space_state.intersect_ray(q); return not r.is_empty() and r.collider.get_meta("kind", "") == "rock"

# ---------- hill spots: a truck finds its own way up
func fine(a: Vector2, b: Vector2) -> PackedVector3Array:
	var lo := a.min(b) - Vector2(90, 90); var n := Vector2i(((a.max(b) + Vector2(90, 90)) - lo) / 2.0); var s := AStarGrid2D.new(); s.region = Rect2i(Vector2i.ZERO, n); s.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES; s.update()
	for z in n.y:
		for x in n.x:
			var q := lo + Vector2(x, z) * 2.0; var g := 1.0 / maxf(w.normal(q.x, q.y).y, 0.1); g = sqrt(g * g - 1.0); if g > 0.85 or w.lake_at(q.x, q.y) > w.height(q.x, q.y) + 0.4: s.set_point_solid(Vector2i(x, z))
			else: s.set_point_weight_scale(Vector2i(x, z), 1.0 + g * g * 16.0)
	for t in (w as BigWorld).trees_in(lo.x, lo.y, maxf(n.x, n.y) * 2.0):
		var c := (Vector2(t[0], t[2]) - lo) / 2.0
		for dz in range(-1, 2): for dx in range(-1, 2): var k := Vector2i(c.round()) + Vector2i(dx, dz); if s.is_in_boundsv(k) and (Vector2(k) - c).length() < 1.05: s.set_point_solid(k)
	var i := Vector2i((a - lo) / 2.0); var j := Vector2i((b - lo) / 2.0); s.set_point_solid(i, false); s.set_point_solid(j, false); var out := PackedVector3Array()
	for c in s.get_id_path(i, j): var q := lo + Vector2(c) * 2.0; if out.is_empty() or out[-1].distance_to(Vector3(q.x, w.height(q.x, q.y), q.y)) > 3.6: out.append(Vector3(q.x, w.height(q.x, q.y), q.y))
	return out
func spots() -> void:
	var T := JobsTest.new(); T.main = main; T.bot = bot; add_child(T); T.begin(); main.jobs.quiet = true; var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(World.map_folder + "/jobs/spots.json"))
	for s in raw.spots:
		if bot.arg("list") != "" and not s.id in bot.arg("list").split(","): continue
		var way := fine(Vector2(s.foot[0], s.foot[1]), Vector2(s.at[0], s.at[1])); var got := "no way"; var top := 0.0
		for i in range(1, way.size()): top = maxf(top, (way[i].y - way[i - 1].y) / maxf(Vector2(way[i].x - way[i - 1].x, way[i].z - way[i - 1].z).length(), 0.1))
		for built in [false, true]:
			if way.size() < 5: break
			main.save.up = {"ridgeback": {"engine": 2, "tires": 2, "lift": 1, "lockers": 1} if built else {}}; main.respawn_truck(false); main.truck.locked = built; main.truck.damage = 0.0; main.truck.fuel = 1.0; var d := way[1] - way[0]; T.put(way[0], atan2(-d.x, -d.z)); await ticks(90); var secs := await T.drive(way, 5.0, 7.0, 200.0, false)
			got = "stuck at %s" % main.truck.global_position.round()
			if secs > 0.0: got = "%s made it in %d s" % ["built" if built else "stock", secs]; break
		print("SPOT %s  %d m, steepest %d degrees: %s" % [s.id, Ground.length(way), rad_to_deg(atan(top)), got])
	finish("SPOTS")

# ---------- how smooth it is
var _times := PackedFloat32Array(); var _last := 0; var _clock := false
func _count() -> void:
	while _clock: await get_tree().process_frame; var t := Time.get_ticks_usec(); _times.append((t - _last) / 1000.0); _last = t
func cruise() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); main.menu._go(); var T := JobsTest.new(); T.main = main; T.bot = bot; add_child(T); T.begin(); await soon(func(): return main.jobs.known(), 120.0); main.jobs.quiet = false; main.settings.fuel = false
	for q in [["Timber Highway", 300], ["Dune Highway", 300], ["Granite Road", 260], ["Mesa Road", 260]]:
		var road: Array = w.roads().filter(func(r): return r.name == q[0])
		if road.is_empty(): continue
		var way := PackedVector3Array()
		for p in road[0].pts.slice(0, q[1]): way.append(Vector3(p[0], p[1], p[2]))
		main.look.jump(way[0].x, way[0].z); T.put(way[0], atan2(way[0].x - way[2].x, way[0].z - way[2].z)); await ticks(120); (w as BigWorld).slowest.clear(); _times.clear(); _last = Time.get_ticks_usec(); _clock = true; _count(); var secs := await T.drive(way, 8.0, 19.0, 150.0); _clock = false; await frames(2)
		var a := Array(_times); a.sort(); var over := a.filter(func(x): return x > 33.0).size(); print("DRIVE %s  %.0f m in %.0f s, put back %d times.  %d frames, middle %.1f ms, 99 of 100 under %.1f, worst %.1f, over 33 ms: %d.  own code %s" % [q[0], Ground.length(way), secs, T.helps, a.size(), a[a.size() / 2], a[int(a.size() * 0.99)], a[-1], over, str((w as BigWorld).slowest)])
	print("  objectives ", main.jobs.board.map(func(j): return j.type)); print("  memory %d MB, video %d MB" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576]); finish("CRUISE")

# ---------- pictures
func pictures(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir); main.menu._go(); bot.active = true; main.jobs.quiet = true; main.hour = 11.0; await soon(func(): return main.jobs.known(), 200.0); main.hud._left = 0.0; var J: Jobs = main.jobs
	var snap := func(nm: String) -> void: await frames(4); await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(dir + "/" + nm + ".png"); print("shot ", nm)
	var look := func(nm: String, p: Vector3, off: Vector3) -> void:
		if not (bot.arg("only") == "" or bot.arg("only") in nm): return
		main.set_process(false); main.hud.visible = false; main.hud.set_process(false); var c: Camera3D = main.cam; c.global_position = p + off; c.global_position.y = maxf(c.global_position.y, w.height(c.global_position.x, c.global_position.z) + 1.5); c.look_at(p + Vector3.UP * 2.0); (w as BigWorld).settle(c.global_position); await snap.call(nm); main.set_process(true); main.hud.set_process(true)
	if bot.arg("only") in ["", "map"]:
		for k in 5: var j := J.fresh_one(); if not j.is_empty(): J.add(j, false)
		for k in [2, 5, 9, 14]: main.save.found.append(w.data.landmarks[k].name)
		main.menu.show_map(); await snap.call("map"); main.menu.show_pause(); await snap.call("pause"); PausePage.tools(main.menu); await snap.call("tools"); main.menu.log_page = 3; main.menu.show_log(); await snap.call("log_places"); main.menu.log_page = 0; main.menu.show_log(); await snap.call("log_trails"); main.menu.show_saves(); await snap.call("saves"); main.menu.back(); main.menu.back(); await snap.call("play"); main.to_title(); await snap.call("title"); main.menu.show_big(); await snap.call("bigpage"); main.menu.back(); main.menu._go()
	var c0 := Vector3(w.data.camp[0], w.data.camp[1], w.data.camp[2]); await look.call("camp", c0, Vector3(16, 9, 26))
	for l in w.data.landmarks: var r: float = l.get("rot", 0.6); await look.call("place_" + l.name.replace(" ", "_"), Vector3(l.pos[0], w.height(l.pos[0], l.pos[2]), l.pos[2]), Vector3(sin(r + 0.5), 0.35, cos(r + 0.5)) * 22.0)
	for id in J.stops.keys().slice(0, 4): await look.call("stop_" + id, J.stops[id].at, Vector3(10, 6, 14))
	print("PICTURES DONE, memory %d MB, video %d MB" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576]); get_tree().quit()

# ---------- two games
static var _stage := 0          # the one who joins starts over on the other map in the middle of this
var _pace := 0                  # both have to run at the speed of the clock
func _process(_dt: float) -> void:
	if _pace == 0: return
	var left := _pace + 16 - Time.get_ticks_msec(); _pace = maxi(Time.get_ticks_msec(), _pace + 16)
	if left > 0: OS.delay_msec(left)
func duo(how: String) -> void:
	var net: Net = main.net; var hosts := how.begins_with("host"); main.settings.name = "Sam" if hosts else "Ben"; _pace = Time.get_ticks_msec(); var J: Jobs = main.jobs; J.quiet = true
	if hosts:
		main.menu._go(); bot.active = true; idle(); await soon(func(): return J.known(), 120.0); ok("host starts", net.host()); await frames(30); var l := {}
		if how == "host":
			l = w.data.landmarks[0]; main.look.jump(l.pos[0] + 12.0, l.pos[2]); await ticks(60); var v := J.offer("rescue", main.truck.global_position, 250.0, 1100.0, RandomNumberGenerator.new())
			for k in 40: if v.is_empty(): v = J.offer("rescue", main.truck.global_position, 250.0, 1100.0)
			J.add(v, false); ok("a rescue is out there", J.board.size() == 1)
		print("READY"); ok("the friend gets in", await soon(func(): return net.ghosts.size() == 1 and net.ghosts.values()[0].visible, 240.0)); if net.ghosts.is_empty(): finish("BIGPLAY HOST"); return
		var g: Truck = net.ghosts.values()[0]; var c := Vector3(w.data.camp[0], 0, w.data.camp[2]); print("  the friend is %.0f m from camp" % flat(g.global_position, c)); ok("the friend stands on our ground", absf(g.global_position.y - w.height(g.global_position.x, g.global_position.z)) < 3.0 and flat(g.global_position, c) < 60.0)
		if how == "host": ok("the friend finds a place we are not at", await soon(func(): return net.ghosts.size() > 0 and flat(net.ghosts.values()[0].global_position, Vector3(w.data.landmarks[5].pos[0], 0, w.data.landmarks[5].pos[2])) < 40.0, 200.0))
		await soon(func(): return net.players.size() == 1, 90.0); ok("the friend is gone again", net.players.size() == 1); await soon(func(): return false, 14.0); finish("BIGPLAY HOST"); return
	_stage += 1; var to := "127.0.0.1:%d" % Net.PORT; var big := how == "join"
	if _stage == 1:
		ok("starts on the other map", w.big != big); main.menu._go(); await frames(5); main.save.money = 4321; main.save.found = ["Fire Lookout"]; main.store(); main.menu.show_together()
		for k in 40: net.join(to); await soon(func(): return net.joining <= 0.0, 40.0); await frames(120)      # until the host is there. Then the map changes, and this starts again
		ok("the host was there", false); finish("BIGPLAY JOIN"); return
	if _stage > 2: ok("moved only once", false); finish("BIGPLAY JOIN"); return
	ok("moved to the host's map", w.big == big and not w.bare); ok("and joins by itself", await soon(func(): return net.on, 90.0), net.note); if not net.on: finish("BIGPLAY JOIN"); return
	bot.active = true; idle(); ok("driving", await soon(func(): return main.state == "play" and not main.menu.is_open(), 5.0)); ok("the money came along", int(main.save.money) == 4321, str(main.save.money)); ok("the friend is there", await soon(func(): return net.ghosts.size() == 1 and net.ghosts[1].visible, 30.0))
	if big:
		ok("places found are kept for each map", main.save.found.is_empty() and main.save[MapSave.HOME].found == ["Fire Lookout"]); await soon(func(): return J.known(), 120.0); ok("the same objectives", await soon(func(): return J.board.size() == 1 and J.victims.size() == 1, 20.0)); var G: Truck = net.ghosts[1]; ok("the host stands on our ground too", absf(G.global_position.y - w.height(G.global_position.x, G.global_position.z)) < 3.0)
		var l: Dictionary = w.data.landmarks[5]; main.look.jump(l.pos[0] + 12.0, l.pos[2]); ok("finding a place pays us", await soon(func(): return main.save.found.has(l.name) and int(main.save.money) == 4321 + int(Pay.D.place), 15.0)); await soon(func(): return false, 3.0)
		var P := MudNet.unpack(MudNet.pack([[-3050.5, 2999.25, 0.3, 0.16, 1.0, 0.5]], w.half), w.half); ok("ruts far out keep their place", absf(P[0][0] + 3050.5) < 0.05 and absf(P[0][1] - 2999.25) < 0.05)
	else: ok("our own places are back", main.save.found.is_empty() or main.save.found == ["Fire Lookout"]); await soon(func(): return false, 10.0)      # long enough for the host to see us
	main.store(); net.leave(); ok("leaving keeps us here", not net.on and main.world == w and main.state == "play"); await soon(func(): return false, 2.0)
	if big:
		Net._stamps[World.map_folder] = "other"; net.join(to); await soon(func(): return net.joining <= 0.0 and net.note != "Connecting...", 40.0); ok("another version of the map is turned away with a reason", not net.on and "version" in net.note and "map" in net.note, net.note); Net._stamps.clear()
	finish("BIGPLAY JOIN")
